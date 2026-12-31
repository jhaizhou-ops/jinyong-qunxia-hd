## 剧情指令。真值：kys-pascal（原 DOS《金庸群侠传》1:1 复刻）bin-pas/kys_event.pas 的 instruct_N。
## 方法名沿用脚本里的指令名（ModifyEvent 等），注释标出对应的 instruct 编号。
## 演出（对话、提示、动画、行走、音乐、商店界面）向表现层发请求并 await：presenter.request({type: ...})。
## 对拍时表现层是无界面策略（立即返回）；随机数用 KysRand（与 kys-pascal 的 FPC random 逐值一致）。
class_name KysEvent
extends RefCounted

static var inst: KysEvent = null

var save: KysSave
var presenter
var api: KysScriptApi
var scripts := {}  ## 事件号 -> 生成的脚本类
var talk_contents := PackedStringArray()  ## 对话编号 -> 文字（talkutf8.txt）
var battle_factory := Callable()  ## func() -> KysBattle
var battle_override := Callable()  ## 对拍注入：func(battle_id, getexp) -> bool（true=胜）

## 场景表现层状态（kys-pascal 全局变量，不进存档）
var SFace := 0
var running_event := -1  ## 正在执行的剧情脚本号（嵌套时为最内层）；只供表现层按事件定制显示，不参与规则
var SStep := 0
var SceneRolePic := 0
var ExitSceneMusicNum := 0

## 以下由内容包的 kysmod.ini 设定（KysCore._load_static）；初值 = kys-pascal 缺省
static var SOFTSTAR_BEGIN_TALK := 2547
static var SOFTSTAR_NUM_TALK := 18
static var MAX_PHYSICAL_POWER := 100
static var MONEY_ID := 174
static var BEGIN_WALKPIC := 2501
static var MOD_VERSION := 0  ## kys-pascal MODVersion：0 原版，12 苍龙逐日


func _init(p_save: KysSave, p_presenter) -> void:
	save = p_save
	presenter = p_presenter
	api = KysScriptApi.new(self)


func _ui(req: Dictionary):
	if presenter == null:
		return null
	return await presenter.request(req)


## 执行一个事件（kys_main.pas CallEvent 的脚本部分）
func callEvent(event_id: int) -> bool:
	var script = scripts.get(event_id)
	if script == null:
		return false
	var outer := running_event
	running_event = event_id
	var r: int = await script.run(api)
	running_event = outer
	## KysFix F11（原版剧情坑）：冰火岛踩格脚本 67 每踩一次都把光明顶事件 94 重置成谢逊对话 109，109 每谈一次给灵蛇岛 73/2 的触发脚本号 +1；
	## 原意只 +1（胡青牛 95 再 +1，正好 106→108 紫衫龙王），来回踩就加过头，紫衫龙王永不触发。修正：67 跑过一次就清掉冰火岛 72/3 的踩格触发
	if KysFix.on and MOD_VERSION == 0 and event_id == 67 and save.ddata(72, 3, 4) == 67:
		save.set_ddata(72, 3, 4, -1)
	await _ui({"type": "event_end"})
	return r == 0


# ---------------------------------------------------------------- 对话与提示
## instruct_1：按对话编号显示
func oldTalk(talknum: int, headnum: int, dismode: int) -> void:
	var text := talk_contents[talknum] if talknum >= 0 and talknum < talk_contents.size() else ""
	await _ui({"type": "talk", "text": text, "head": headnum, "style": dismode, "talk": talknum})


## 脚本 Talk("文字", 头像, 样式, 对话号)：只显示，不改状态
func newTalk(text: String, headnum: int, dismode: int, talknum: int) -> void:
	await _ui({"type": "talk", "text": text, "head": headnum, "style": dismode, "talk": talknum})


# ---------------------------------------------------------------- 物品
## ReArrangeItem(sort=0)：合并同类、保持首次出现顺序、清掉数量为 0 的
func ReArrangeItem() -> void:
	var item := []
	var amount := {}
	for i in KysSave.MAX_ITEM_AMOUNT:
		var n := save.ItemNumber[i]
		if n >= 0 and save.ItemAmount[i] > 0:
			if amount.get(n, 0) == 0:
				item.append(n)
				amount[n] = save.ItemAmount[i]
			else:
				amount[n] += save.ItemAmount[i]
	for i in KysSave.MAX_ITEM_AMOUNT:
		if i < item.size():
			save.ItemNumber[i] = item[i]
			save.ItemAmount[i] = KysRecords.s16(amount[item[i]])
		else:
			save.ItemNumber[i] = -1
			save.ItemAmount[i] = 0


## instruct_32：加减物品（不提示）
func addItemWithoutHint(inum: int, amount: int) -> void:
	if amount == 0:
		return
	var i := 0
	while i < KysSave.MAX_ITEM_AMOUNT and save.ItemNumber[i] >= 0:
		if save.ItemNumber[i] == inum:
			var a := KysRecords.s16(save.ItemAmount[i] + amount)
			if a < 0 and amount >= 0:
				a = 32767
			if a < 0 and amount < 0:
				a = 0
			save.ItemAmount[i] = a
			break
		i += 1
	if i < KysSave.MAX_ITEM_AMOUNT and save.ItemNumber[i] < 0:
		save.ItemNumber[i] = KysRecords.s16(inum)
		save.ItemAmount[i] = KysRecords.s16(amount)
	ReArrangeItem()
	if amount < 0 and KysFix.on:
		_trim_users(inum)


## KysFix F19：装备件数变少（剧情拿走、交给别人），装着的人比件数多时，从最后装备的人起卸下多出的，记进 unequipped 供界面提示。
## 原文件数归零后照样装在身上。F28：秘笈同理，多出的人停修，已学会的武功与修炼经验不动
var unequipped := []   ## [[角色号, 物品号], ...]，界面读完清空

func _trim_users(inum: int) -> void:
	var users := KysMenu.users_of(save, inum)
	if users.is_empty():
		return
	var it: KysRecords.Item = save.Ritem[inum]
	var p: int = it.EquipType
	if p < 0 or p > 1:
		p = 0
	var have := KysMenu.held(save, inum)
	while users.size() > have:
		var r := KysMenu.yielder(save, inum, users)
		if it.ItemType == 2:
			save.Rrole[r].PracticeBook = -1
		else:
			save.Rrole[r].aset(&"Equip", p, -1)
		users.erase(r)
		unequipped.append([r, inum])
		it.User = users.back() if users else -1


## instruct_2：加减物品并提示
func addItem(inum: int, amount: int) -> void:
	addItemWithoutHint(inum, amount)
	await _ui({"type": "item_notice", "item": inum, "count": amount})


## instruct_18 / instruct_43：背包里有没有（只看编号，不看数量）
func haveItemBool(inum: int) -> bool:
	for i in KysSave.MAX_ITEM_AMOUNT:
		if save.ItemNumber[i] == inum:
			return true
	return false


## instruct_31：银两是否足够
func checkEnoughMoney(moneynum: int) -> bool:
	for i in KysSave.MAX_ITEM_AMOUNT:
		if save.ItemNumber[i] == MONEY_ID and save.ItemAmount[i] >= moneynum:
			return true
	return false


## instruct_4
func isUsingItem(inum: int) -> bool:
	return inum == save.CurItem


## instruct_50（>128 分支）：五样物品都有
func checkHave5Item(i1: int, i2: int, i3: int, i4: int, i5: int) -> bool:
	var p := 0
	for x in [i1, i2, i3, i4, i5]:
		p += 1 if haveItemBool(x) else 0
	return p == 5


# ---------------------------------------------------------------- 场景事件
## instruct_3：修改事件；-2 表示不改（场景/事件号为 -2 取当前）
func modifyEvent(s: int, e: int, a2: int, a3: int, a4: int, a5: int, a6: int, a7: int, a8: int, a9: int, a10: int, x: int, y: int) -> void:
	var list := [s, e, a2, a3, a4, a5, a6, a7, a8, a9, a10, x, y]
	instruct_3(list)


func instruct_3(list: Array) -> void:
	if list[0] == -2:
		list[0] = save.CurScene
	if list[1] == -2:
		list[1] = save.CurEvent
	if list[11] == -2:
		list[11] = save.ddata(list[0], list[1], 9)
	if list[12] == -2:
		list[12] = save.ddata(list[0], list[1], 10)
	## 清旧格；苍龙逐日（MODVersion 12）改的不是当前场景时不清（kys-pascal 注释：迁就苍龙剧本里的写法）
	if not ((MOD_VERSION == 12 or MOD_VERSION == 31) and list[0] != save.CurScene):
		save.set_sdata(list[0], 3, save.ddata(list[0], list[1], 10), save.ddata(list[0], list[1], 9), -1)
	for i in 11:
		if list[2 + i] != -2:
			save.set_ddata(list[0], list[1], i, list[2 + i])
	save.set_sdata(list[0], 3, save.ddata(list[0], list[1], 10), save.ddata(list[0], list[1], 9), list[1])


## instruct_17：改场景某层某格
func setSubMapLayerData(s: int, layer: int, x: int, y: int, v: int) -> void:
	if s == -2:
		s = save.CurScene
	save.set_sdata(s, layer, y, x, v)


## instruct_26：事件的三个触发号各加一个数
func add3EventNum(s: int, e: int, add1: int, add2: int, add3: int) -> void:
	if s == -2:
		s = save.CurScene
	save.set_ddata(s, e, 2, save.ddata(s, e, 2) + add1)
	## KysFix F27：苍龙灵鹫宫石室 12/19 从 624 起每读一幅石壁加 1，第六幅到 630（八荒六合功）；第七幅只有隔墙才读得到，
	## 再加就成了 631（天山折梅手，本是书架 12/23 的）。到 630 为止
	if KysFix.on and MOD_VERSION == 12 and s == 12 and e == 19 and save.ddata(12, 19, 2) == 631:
		save.set_ddata(12, 19, 2, 630)
	save.set_ddata(s, e, 3, save.ddata(s, e, 3) + add2)
	save.set_ddata(s, e, 4, save.ddata(s, e, 4) + add3)


## instruct_27：播放事件（或主角）贴图动画；事件的贴图最后停在 endpic
func playAnimation(e: int, beginpic: int, endpic: int) -> void:
	await _ui({"type": "animation", "event": e, "begin": beginpic, "end": endpic})
	if e == -1:
		var i := beginpic
		while true:
			SceneRolePic = i / 2
			i += 1
			if i > endpic:
				break
	else:
		var i := beginpic
		while true:
			save.set_ddata(save.CurScene, e, 5, i)
			save.set_ddata(save.CurScene, e, 6, i)
			save.set_ddata(save.CurScene, e, 7, i)
			i += 1
			if i > endpic:
				break


## instruct_44：两个事件同时播动画（-1 取当前事件）
func play2Amination(e1: int, b1: int, end1: int, e2: int, b2: int, end2: int) -> void:
	if e1 == -1:
		e1 = save.CurEvent
	var cs := save.CurScene
	save.set_sdata(cs, 3, save.ddata(cs, e1, 10), save.ddata(cs, e1, 9), e1)
	if e2 == -1:
		e2 = save.CurEvent
	save.set_sdata(cs, 3, save.ddata(cs, e2, 10), save.ddata(cs, e2, 9), e2)
	await _ui({"type": "animation2", "events": [[e1, b1, end1], [e2, b2, b2 + end1 - b1]]})
	var i := 0
	while true:
		save.set_ddata(cs, e1, 5, b1 + i)
		save.set_ddata(cs, e2, 5, b2 + i)
		i += 1
		if i > end1 - b1:
			break


## instruct_44e：三个事件同时播动画
func play3Amination(e1: int, b1: int, end1: int, e2: int, b2: int, e3: int, b3: int) -> void:
	var cs := save.CurScene
	save.set_sdata(cs, 3, save.ddata(cs, e1, 10), save.ddata(cs, e1, 9), e1)
	save.set_sdata(cs, 3, save.ddata(cs, e2, 10), save.ddata(cs, e2, 9), e2)
	save.set_sdata(cs, 3, save.ddata(cs, e3, 10), save.ddata(cs, e3, 9), e3)
	await _ui({"type": "animation2", "events": [[e1, b1, end1], [e2, b2, b2 + end1 - b1], [e3, b3, b3 + end1 - b1]]})
	var i := 0
	while true:
		save.set_ddata(cs, e1, 5, b1 + i)
		save.set_ddata(cs, e2, 5, b2 + i)
		save.set_ddata(cs, e3, 5, b3 + i)
		i += 1
		if i > end1 - b1:
			break


## instruct_38：整层替换贴图
func changeSubMapPic(s: int, layer: int, oldpic: int, newpic: int) -> void:
	if s == -2:
		s = save.CurScene
	for i1 in 64:
		for i2 in 64:
			if save.sdata(s, layer, i1, i2) == oldpic:
				save.set_sdata(s, layer, i1, i2, newpic)


## instruct_55：当前场景某事件的主动触发号是否等于某值
func checkEventID(e: int, value: int) -> bool:
	return save.ddata(save.CurScene, e, 2) == value


## instruct_60：某事件的三个贴图之一等于 pic
func checkSubMapPic(s: int, e: int, pic: int) -> bool:
	if s == -2:
		s = save.CurScene
	return save.ddata(s, e, 5) == pic or save.ddata(s, e, 6) == pic or save.ddata(s, e, 7) == pic


## instruct_61：十四天书是否都放好（11~24 号事件贴图为 4664）
func check14BooksPlaced() -> bool:
	for i in range(11, 25):
		if save.ddata(save.CurScene, i, 5) != 4664:
			return false
	return true


## instruct_39
func openSubMap(s: int) -> void:
	save.Rscene[s].EnCondition = 0


## instruct_54：打开全部场景（0~100），再设四个特例
func openAllSubMap() -> void:
	for i in range(0, 101):
		if i < save.Rscene.size():
			save.Rscene[i].EnCondition = 0
	save.Rscene[2].EnCondition = 2
	save.Rscene[38].EnCondition = 2
	save.Rscene[75].EnCondition = 1
	save.Rscene[80].EnCondition = 1


# ---------------------------------------------------------------- 主角在场景中的位置与表现
## instruct_19：设主角位置（注意 x/y 与 Sx/Sy 交叉）
func oldSetScenePosition(x: int, y: int) -> void:
	save.Sx = KysRecords.s16(y)
	save.Sy = KysRecords.s16(x)
	await _ui({"type": "set_scene_position", "x": x, "y": y})


## instruct_25：镜头移动（不改存档）
func subMapViewFromTo(x1: int, y1: int, x2: int, y2: int) -> void:
	await _ui({"type": "view_from_to", "x1": x1, "y1": y1, "x2": x2, "y2": y2})


## instruct_30：主角先沿第一坐标再沿第二坐标走到终点
func walkFromTo(x1: int, y1: int, x2: int, y2: int) -> void:
	await _ui({"type": "walk_from_to", "x1": x1, "y1": y1, "x2": x2, "y2": y2})
	var s := KysUtil.sign_i(x2 - x1)
	if s > 0:
		SFace = 1
	if s < 0:
		SFace = 2
	s = KysUtil.sign_i(y2 - y1)
	if s > 0:
		SFace = 3
	if s < 0:
		SFace = 0
	save.Sx = KysRecords.s16(y2)
	save.Sy = KysRecords.s16(x2)
	SStep = 0


## instruct_40：主角朝向
func setTowards(director: int) -> void:
	SFace = director
	await _ui({"type": "set_towards", "towards": director})


func lightScene() -> void:  ## instruct_13
	await _ui({"type": "light_scene"})


func darkScene() -> void:  ## instruct_14
	await _ui({"type": "dark_scene"})


func changeMainMapMusic(musicnum: int) -> void:  ## instruct_8
	ExitSceneMusicNum = musicnum


func playMusic(musicnum: int) -> void:  ## instruct_66
	await _ui({"type": "music", "id": musicnum})


func playWave(soundnum: int) -> void:  ## instruct_67
	await _ui({"type": "wave", "id": soundnum})


# ---------------------------------------------------------------- 询问与战斗
func _ask(text: String) -> bool:
	return await _ui({"type": "ask", "text": text}) == 0


func askBattle() -> bool:  ## instruct_5
	return await _ask("是否與之戰鬥？")


func askJoin() -> bool:  ## instruct_9
	return await _ask("是否要求加入？")


func askRest() -> bool:  ## instruct_11
	return await _ask("是否需要住宿？")


## instruct_6：战斗；getexp 为原版「失败是否也得经验」
func tryBattle(battlenum: int, getexp: int) -> bool:
	if battle_override.is_valid():
		return await battle_override.call(battlenum, getexp)
	var b: KysBattle = battle_factory.call()
	return await b.Battle(battlenum, getexp)


## instruct_15：战败死亡
func dead() -> void:
	save.Where = 4
	await _ui({"type": "game_over"})


# ---------------------------------------------------------------- 队伍
## instruct_10：加入，同时得到其身上物品
func join(rnum: int) -> void:
	for i in 6:
		if save.TeamList[i] < 0:
			save.TeamList[i] = rnum
			var r: KysRecords.Role = save.Rrole[rnum]
			for i1 in 4:
				if r.TakingItem[i1] >= 0 and r.TakingItemAmount[i1] <= 0:
					r.aset(&"TakingItemAmount", i1, 1)
				if r.TakingItem[i1] >= 0 and r.TakingItemAmount[i1] > 0:
					await addItem(r.TakingItem[i1], r.TakingItemAmount[i1])
					r.aset(&"TakingItem", i1, -1)
					r.aset(&"TakingItemAmount", i1, 0)
			break


## instruct_16
func inTeam(rnum: int) -> bool:
	for i in 6:
		if save.TeamList[i] == rnum:
			return true
	return false


## instruct_20
func teamIsFull() -> bool:
	for i in 6:
		if save.TeamList[i] < 0:
			return false
	return true


## instruct_21：离队，其余依次前移
func leaveTeam(rnum: int) -> void:
	var newlist := [-1, -1, -1, -1, -1, -1]
	var p := 0
	for i in 6:
		if save.TeamList[i] != rnum:
			newlist[p] = save.TeamList[i]
			p += 1
	for i in 6:
		save.TeamList[i] = newlist[i]


## instruct_59：除主角外全部离队
func allLeave() -> void:
	## KysFix F12（原版设计坑）：原文只清空队伍名单，在队的人从此消失（如石破天在队时读武林帖 932，再也拿不到《侠客行》）。
	## 修正：在离队表里的队友逐个走其离队事件（950 + 2i，同菜单离队：说一句、回原处、可再招入队），其余照原文清掉
	if KysFix.on:
		var members := []
		for i in range(1, 6):
			if save.TeamList[i] >= 0:
				members.append(save.TeamList[i])
		for r in members:
			var k := KysBattle.LeaveList.find(r)
			var script = scripts.get(KysMenu.BEGIN_LEAVE_EVENT + k * 2) if k >= 0 else null
			if script != null:
				await script.run(api)
	for i in range(1, 6):
		save.TeamList[i] = -1


## instruct_42：队中有女性
func checkFemaleInTeam() -> bool:
	for i in 6:
		if save.TeamList[i] >= 0 and save.Rrole[save.TeamList[i]].Sexual == 1:
			return true
	return false


## instruct_12：住宿。原文内伤 > 33 或中毒者不恢复、恢复者内伤中毒各减 33；KysFix F18 改为一律回满并清零内伤、中毒
func rest() -> void:
	for i in 6:
		var rnum := save.TeamList[i]
		if rnum >= 0:
			var r: KysRecords.Role = save.Rrole[rnum]
			## KysFix F18（jhz 12-20 定：住宿直接回好，不用麻烦玩家）：生命、内力、体力回满，内伤、中毒清零，不再按内伤 > 33 拒绝
			if KysFix.on:
				r.CurrentHP = r.MaxHP
				r.CurrentMP = r.MaxMP
				r.PhyPower = MAX_PHYSICAL_POWER
				r.Hurt = 0
				r.Poison = 0
				continue
			## KysFix F8（jhz 定：中毒可以住宿，住宿去除中毒）：原文中毒者不能住宿，分支里的「中毒 -33」因此是空操作
			if not (r.Hurt > 33 or (r.Poison > 0 and not KysFix.on)):
				r.CurrentHP = r.MaxHP
				r.CurrentMP = r.MaxMP
				r.PhyPower = MAX_PHYSICAL_POWER
				r.Hurt = r.Hurt - 33
				if r.Hurt < 0:
					r.Hurt = 0
				r.Poison = 0 if KysFix.on else r.Poison - 33
				if r.Poison < 0:
					r.Poison = 0


## instruct_22：队伍内力归零
func zeroAllMP() -> void:
	for i in 6:
		if save.TeamList[i] >= 0:
			save.Rrole[save.TeamList[i]].CurrentMP = 0


# ---------------------------------------------------------------- 角色属性
func setRoleUsePoison(rnum: int, v: int) -> void:  ## instruct_23
	save.Rrole[rnum].UsePoi = v


## instruct_28：品德在 [e1, e2]
func checkRoleMorality(rnum: int, e1: int, e2: int) -> bool:
	var r: KysRecords.Role = save.Rrole[rnum]
	return r.Ethics >= e1 and r.Ethics <= e2


## instruct_29：武力在 [r1, r2]
func checkRoleAttack(rnum: int, r1: int, r2: int) -> bool:
	var r: KysRecords.Role = save.Rrole[rnum]
	return r.Attack >= r1 and r.Attack <= r2


## instruct_33：学会武功（已会则加一级 100，上限 999）
func oldLearnMagic(rnum: int, magicnum: int, dismode: int) -> void:
	var r: KysRecords.Role = save.Rrole[rnum]
	for i in 10:
		if r.Magic[i] <= 0 or r.Magic[i] == magicnum:
			if r.Magic[i] > 0:
				r.aset(&"MagLevel", i, r.MagLevel[i] + 100)
			r.aset(&"Magic", i, magicnum)
			if r.MagLevel[i] > 999:
				r.aset(&"MagLevel", i, 999)
			break
	if dismode == 0:
		await _ui({"type": "notice", "kind": "learn_magic", "role": rnum, "magic": magicnum})


## instruct_34：资质增加（上限 100）
func addIQ(rnum: int, iq: int) -> void:
	var r: KysRecords.Role = save.Rrole[rnum]
	if r.Aptitude + iq <= 100:
		r.Aptitude = r.Aptitude + iq
	else:
		iq = 100 - r.Aptitude
		r.Aptitude = 100
	if iq > 0:
		await _ui({"type": "notice", "kind": "iq", "role": rnum, "value": iq})


## instruct_35：设武功栏（栏位越界则放第一个空栏）
func setRoleMagic(rnum: int, magiclistnum: int, magicnum: int, exp: int) -> void:
	var r: KysRecords.Role = save.Rrole[rnum]
	if magiclistnum < 0 or magiclistnum > 9:
		for i in 10:
			if r.Magic[i] <= 0:
				r.aset(&"Magic", i, magicnum)
				r.aset(&"MagLevel", i, exp)
				return
		if KysFix.on:  ## KysFix F6：原文「10 格已满则覆盖第 0 格」因循环变量判断写错从不执行（原版剧情不触发）
			r.aset(&"Magic", 0, magicnum)
			r.aset(&"MagLevel", 0, exp)
	else:
		r.aset(&"Magic", magiclistnum, magicnum)
		r.aset(&"MagLevel", magiclistnum, exp)


## instruct_36：主角性别（>255 时读 x50[0x7000]）
func checkRoleSexual(sexual: int) -> bool:
	if sexual > 255:
		return save.x50[0x7000] == 0
	return save.Rrole[0].Sexual == sexual


## instruct_37：主角品德增减（0~100）
func addMorality(ethics: int) -> void:
	var r: KysRecords.Role = save.Rrole[0]
	r.Ethics = r.Ethics + ethics
	if r.Ethics > 100:
		r.Ethics = 100
	if r.Ethics < 0:
		r.Ethics = 0


## instruct_41：给角色身上加物品（4 格），数量 ≤0 的格清空
func roleAddItem(rnum: int, inum: int, amount: int) -> void:
	var r: KysRecords.Role = save.Rrole[rnum]
	var p := 0
	for i in 4:
		if r.TakingItem[i] == inum:
			r.aset(&"TakingItemAmount", i, r.TakingItemAmount[i] + amount)
			p = 1
			break
	if p == 0:
		for i in 4:
			if r.TakingItem[i] == -1:
				r.aset(&"TakingItem", i, inum)
				r.aset(&"TakingItemAmount", i, amount)
				break
	for i in 4:
		if r.TakingItemAmount[i] <= 0:
			r.aset(&"TakingItem", i, -1)
			r.aset(&"TakingItemAmount", i, 0)


func addSpeed(rnum: int, v: int) -> void:  ## instruct_45（无上限）
	save.Rrole[rnum].Speed = save.Rrole[rnum].Speed + v
	await _ui({"type": "notice", "kind": "speed", "role": rnum, "value": v})


func addMaxMP(rnum: int, v: int) -> void:  ## instruct_46：内力上限增加并回满
	var r: KysRecords.Role = save.Rrole[rnum]
	r.MaxMP = r.MaxMP + v
	r.CurrentMP = r.MaxMP
	await _ui({"type": "notice", "kind": "mp", "role": rnum, "value": v})


func addAttack(rnum: int, v: int) -> void:  ## instruct_47
	save.Rrole[rnum].Attack = save.Rrole[rnum].Attack + v
	await _ui({"type": "notice", "kind": "attack", "role": rnum, "value": v})


func addMaxHP(rnum: int, v: int) -> void:  ## instruct_48：生命上限增加并回满
	var r: KysRecords.Role = save.Rrole[rnum]
	r.MaxHP = r.MaxHP + v
	r.CurrentHP = r.MaxHP
	await _ui({"type": "notice", "kind": "hp", "role": rnum, "value": v})


func setMPType(rnum: int, v: int) -> void:  ## instruct_49
	save.Rrole[rnum].MPType = v


func setSexual(rnum: int, v: int) -> void:  ## instruct_63
	save.Rrole[rnum].Sexual = v


## instruct_56：声望增加；跨过 200 时小村出现武林帖事件
func addFame(repute: int) -> void:
	var r: KysRecords.Role = save.Rrole[0]
	r.Repute = r.Repute + repute
	if r.Repute > 200 and r.Repute - repute <= 200:
		instruct_3([70, 11, 0, 11, 0x3A4, -1, -1, 0x1F20, 0x1F20, 0x1F20, 0, 18, 21])


func showMorality() -> void:  ## instruct_52
	await _ui({"type": "notice", "kind": "ethics", "value": save.Rrole[0].Ethics})


func showFame() -> void:  ## instruct_53
	await _ui({"type": "notice", "kind": "repute", "value": save.Rrole[0].Repute})


# ---------------------------------------------------------------- 特殊剧情
## instruct_51：软体娃娃随机一句
func askSoftStar() -> void:
	await oldTalk(SOFTSTAR_BEGIN_TALK + KysRand.random(SOFTSTAR_NUM_TALK), 0x72, 0)


## instruct_57：高昌迷宫劈门
func breakStoneGate() -> void:
	await playAnimation(-1, 3832 * 2, 3844 * 2)
	await play3Amination(2, 3845 * 2, 3873 * 2, 3, 3874 * 2, 4, 3903 * 2)


## instruct_58：武林大会 15 场车轮战
func fightForTop() -> void:
	var headarray := [8, 21, 23, 31, 32, 43, 7, 11, 14, 20, 33, 34, 10, 12, 19, 22, 56, 68, 13, 55, 62, 67, 70, 71, 26, 57, 60, 64, 3, 69]
	for i in 15:
		var p := KysRand.random(2)
		var s1 := KysRand.random(2) * 4
		var s2 := KysRand.random(2)
		await oldTalk(2854 + i * 2 + p, headarray[i * 2 + p], s1 + s2)
		if not await tryBattle(102 + i * 2 + p, 0):
			await dead()
			break
		await darkScene()
		await lightScene()
		if i % 3 == 2:
			await oldTalk(2891, 70, 4)
			rest()
			await darkScene()
			await lightScene()
	## KysFix F1：失败画面 instruct_15 置 Where=4，原文判 <>3，输了也播胜利对白、给神杖；本意是「没输」
	if (save.Where < 3) if KysFix.on else (save.Where != 3):
		for t in [2884, 2885, 2886, 2887, 2888]:
			await oldTalk(t, 0, 3)
		await oldTalk(2889, 0, 1)
		await addItem(0x8F, 1)


## instruct_62：通关动画
func backHome(e1: int, b1: int, end1: int, e2: int, b2: int, end2: int) -> void:
	SceneRolePic = -1
	await play2Amination(e1, b1, end1, e2, b2, end2)
	save.Where = 3
	await _ui({"type": "ending"})


## instruct_64：小宝商店。表现层返回所选货品序号（-1 不买），并把购买数量写回请求的 count（批量购买，缺省 1）。
## 买 n 件与逐件买 n 次结果相同：单价 × n 一次扣银两、物品一次入包 n 件、库存减 n；数量夹在 1 与库存之间
func shop() -> void:
	var shopnum := KysRand.random(5)
	var lst := []
	var sh: KysRecords.Shop = save.RShop[shopnum]
	for i in 5:
		if sh.Amount[i] > 0:
			lst.append(i)
	await oldTalk(0xB9E, 0x6F, 0)
	if lst.size() >= 1:
		var req := {"type": "shop", "shop": shopnum, "goods": lst, "count": 1}
		var menu = await _ui(req)
		menu = -1 if menu == null else int(menu)
		if menu >= 0:
			menu = lst[menu]
			var count := clampi(int(req.get("count", 1)), 1, maxi(1, sh.Amount[menu]))
			var price: int = sh.Price[menu] * count
			if checkEnoughMoney(price):
				await addItem(sh.Item[menu], count)
				addItemWithoutHint(MONEY_ID, -price)
				sh.aset(&"Amount", menu, sh.Amount[menu] - count)
				await oldTalk(0xBA0, 0x6F, 0)
			else:
				await oldTalk(0xB9F, 0x6F, 0)
