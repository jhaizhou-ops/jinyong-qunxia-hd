## 主菜单里改状态的规则：使用物品（剧情物品、装备、秘笈、药品）、能否装备、医疗、解毒、离队。
## 真值：kys-pascal bin-pas/kys_main.pas 的 UseItem / CanEquip / MenuMedcine / MenuMedPoison / MenuLeave。
## 画面与选人改为向表现层发请求：
##   {type:"select_member", purpose:"equip"|"practice"|"eat"|"medcine_from"|"medcine_to"|"medpoison_from"|"medpoison_to"|"leave", item}
##       -> 队伍栏序号（0..5），-1 = 取消
##   {type:"confirm", purpose:"item_in_use"|"self_castrate", item} -> 1 = 继续，0 = 取消
##   {type:"notice", text}
class_name KysMenu
extends RefCounted

static var BEGIN_LEAVE_EVENT := 950  ## 由内容包的 kysmod.ini 设定

var save: KysSave
var event: KysEvent
var battle: KysBattle  ## 借用 EatOneItem / EffectMedcine / EffectMedPoison（原文在 kys_main.pas，与战斗共用）
var presenter


func _init(p_save: KysSave, p_event: KysEvent, p_presenter) -> void:
	save = p_save
	event = p_event
	presenter = p_presenter
	battle = KysBattle.new(save, event, presenter)


func _ui(req: Dictionary):
	if presenter == null:
		return null
	return await presenter.request(req)


func _member(purpose: String, inum: int = -1) -> int:
	var r = await _ui({"type": "select_member", "purpose": purpose, "item": inum})
	return -1 if r == null else int(r)


## UseItem
func UseItem(inum: int) -> void:
	save.CurItem = inum
	var it: KysRecords.Item = save.Ritem[inum]
	match it.ItemType:
		0:  ## 剧情物品：有事件号直接调用，否则触发面前事件格的「使用物品」事件
			if it.UnKnow7 > 0:
				await event.callEvent(it.UnKnow7)
			elif save.Where == 1:
				var x: int = save.Sx
				var y: int = save.Sy
				match event.SFace:
					0: x -= 1
					1: y += 1
					2: y -= 1
					3: x += 1
				var e := save.sdata(save.CurScene, 3, x, y)
				if e >= 0:
					save.CurEvent = e
					var ev2 := save.ddata(save.CurScene, e, 3)
					if ev2 >= 0:
						await event.callEvent(ev2)
				save.CurEvent = -1
		1:  ## 装备
			var menu := 1
			## KysFix F19：同一件装备可同时装备的人数 = 背包里的件数（装备不从背包扣数）。只有人数已满时才要从别人身上转过来
			## （先转 Ritem.User 记的最后装备者，他不在队里或没装着就转队里最后一个装着的）；原文不论件数，有人用就转
			var donor := it.User
			if KysFix.on:
				donor = transfer_donor(save, inum)
			if donor >= 0:
				menu = int(await _ui({"type": "confirm", "purpose": "item_in_use", "item": inum, "from": donor}))
			if menu == 1:
				var m := await _member("equip", inum)
				if m >= 0:
					var rnum: int = save.TeamList[m]
					var p: int = it.EquipType
					if p < 0 or p > 1:
						p = 0
					if await CanEquip(rnum, inum):
						if KysFix.on:
							if save.Rrole[rnum].Equip[p] != inum and donor >= 0 and donor != rnum:
								save.Rrole[donor].aset(&"Equip", p, -1)
						elif it.User >= 0:
							save.Rrole[it.User].aset(&"Equip", p, -1)
						var cur: int = save.Rrole[rnum].Equip[p]
						if cur >= 0:
							save.Ritem[cur].User = -1
						save.Rrole[rnum].aset(&"Equip", p, inum)
						it.User = rnum
						if KysFix.on and cur >= 0 and cur != inum:   ## 换下的那件若还有别人装着，User 记回其中一人
							var others := equippers(save, cur)
							save.Ritem[cur].User = others.back() if others else -1
					else:
						await _ui({"type": "notice", "text": "此人不適合裝備此物品"})
		2:  ## 秘笈
			var menu := 1
			## KysFix F28：同一本秘笈可同时修炼的人数 = 背包里的本数，人数已满才转交；原文不论本数，有人修就转
			var donor := transfer_donor(save, inum) if KysFix.on else it.User
			if donor >= 0:
				menu = int(await _ui({"type": "confirm", "purpose": "item_in_use", "item": inum, "from": donor}))
			if menu == 1:
				var m := await _member("practice", inum)
				if m >= 0:
					var rnum: int = save.TeamList[m]
					if await CanEquip(rnum, inum):
						if KysFix.on:
							if save.Rrole[rnum].PracticeBook != inum and donor >= 0 and donor != rnum:
								save.Rrole[donor].PracticeBook = -1
						elif it.User >= 0:
							save.Rrole[it.User].PracticeBook = -1
						var cur: int = save.Rrole[rnum].PracticeBook
						if cur >= 0:
							save.Ritem[cur].User = -1
						save.Rrole[rnum].PracticeBook = inum
						it.User = rnum
						if KysFix.on and cur >= 0 and cur != inum:   ## 换下的那本若还有别人在修，User 记回其中一人
							var others := readers(save, cur)
							save.Ritem[cur].User = others.back() if others else -1
						learn_starter(event, inum, battle)
					else:
						await _ui({"type": "notice", "text": "此人不適合修煉此秘笈"})
		3:  ## 药品（战场外）
			if save.Where != 2:
				var m := await _member("eat", inum)
				if m >= 0:
					var rnum: int = save.TeamList[m]
					battle.EatOneItem(rnum, inum)
					event.addItemWithoutHint(inum, -1)
					await _ui({"type": "status", "rnum": rnum})
		## 4 暗器：战场外不处理


## KysFix F19：队伍里装着某件装备的人（按各人 Rrole.Equip 算；Ritem.User 只记最后装备的人）
static func equippers(state: KysSave, inum: int) -> Array:
	var out := []
	if inum < 0 or inum >= state.Ritem.size():
		return out
	var p: int = state.Ritem[inum].EquipType
	if p < 0 or p > 1:
		p = 0
	for i in 6:
		var r: int = state.TeamList[i]
		if r >= 0 and state.Rrole[r].Equip[p] == inum:
			out.append(r)
	return out


## KysFix F28：正在修某本秘笈的人（按各人 Rrole.PracticeBook 算）。离队的人仍占着一本（同原文），排在队里人前面
static func readers(state: KysSave, inum: int) -> Array:
	var away := []
	var team := []
	for r in state.Rrole.size():
		if state.Rrole[r].PracticeBook == inum:
			(team if state.TeamList.has(r) else away).append(r)
	return away + team


static func users_of(state: KysSave, inum: int) -> Array:
	if inum < 0 or inum >= state.Ritem.size():
		return []
	match state.Ritem[inum].ItemType:
		1: return equippers(state, inum)
		2: return readers(state, inum)
	return []


## 从正在用的人里挑一个让出来：秘笈先挑已离队的；其余先挑最后使用者（Ritem.User），他不在其中就挑队里最后一个
static func yielder(state: KysSave, inum: int, users: Array) -> int:
	if users.is_empty():
		return -1
	if state.Ritem[inum].ItemType == 2 and not state.TeamList.has(users[0]):
		return users[0]
	var last: int = state.Ritem[inum].User
	return last if users.has(last) else users.back()


static func held(state: KysSave, inum: int) -> int:
	for i in KysSave.MAX_ITEM_AMOUNT:
		if state.ItemNumber[i] == inum:
			return state.ItemAmount[i]
	return 0


## 再给一个人装备或修炼时要从谁身上转：在用的人数 < 持有件数时不用转（-1），否则按 yielder 挑
static func transfer_donor(state: KysSave, inum: int) -> int:
	var users := users_of(state, inum)
	if users.size() < held(state, inum):
		return -1
	return yielder(state, inum, users)


## KysFix F15：苍龙四本入门秘籍先学一级，CheckBook 只结算剩余等级。
const STARTERS := {112: 1, 134: 27, 166: 50, 186: 68}

static func is_starter(inum: int, it: KysRecords.Item) -> bool:
	return KysFix.on and KysEvent.MOD_VERSION == 12 and it.ItemType == 2 and it.NeedExp == 0 and STARTERS.get(inum) == it.Magic


static func learn_starter(ev: KysEvent, inum: int, effects: KysBattle = null) -> void:
	if ev == null or inum < 0 or inum >= ev.save.Ritem.size():
		return
	var state := ev.save
	var it: KysRecords.Item = state.Ritem[inum]
	var owner := it.User
	if not is_starter(inum, it) or owner < 0 or owner >= state.Rrole.size():
		return
	var role: KysRecords.Role = state.Rrole[owner]
	if role.PracticeBook != inum or role.Magic.has(it.Magic) or not ev.haveItemBool(inum):
		return
	for i in 10:
		if role.Magic[i] <= 0:
			ev.setRoleMagic(owner, i, it.Magic, 0)
			if effects == null:  # 只有实际补学的旧存档需要临时实例
				effects = KysBattle.new(state, ev, null)
			effects.EatOneItem(owner, inum)
			return


## KysFix F26：原版《金庸》辟邪劍譜（78）、葵花寶典（93）女性不能新练，已会书里武功的（老存档里已练成）照旧能续练。
## 苍龙逐日（MODVersion 12）本来就男女都能练，不拦（jhz 12-25）
static func woman_barred(state: KysSave, rnum: int, inum: int) -> bool:
	if not KysFix.on or KysEvent.MOD_VERSION == 12 or (inum != 78 and inum != 93) or state.Rrole[rnum].Sexual != 1:
		return false
	var magic: int = state.Ritem[inum].Magic
	return magic <= 0 or not state.Rrole[rnum].Magic.has(magic)


## Only the original 六脈神劍譜 gains a second reader. Keep the item's owner
## and the other practice requirements intact, including on old saves.
static func role_allowed(state: KysSave, rnum: int, inum: int) -> bool:
	var it: KysRecords.Item = state.Ritem[inum]
	if it.OnlyPracRole < 0 or it.OnlyPracRole == rnum:
		return true
	if rnum != 0:
		return false
	## 故人赠的限定秘笈，见过赠书的故人后主角也能修炼（只认原版数据，防止苍龙同号物品误放行）
	if inum == 66 and it.Magic == 30 and it.OnlyPracRole == 53 and state.guren.has("058"):   ## 小璇子 · 六脉神剑（原只限段誉）
		return true
	if inum == 79 and it.Magic == 61 and it.OnlyPracRole == 35 and state.guren.has("013"):   ## 杨牧 · 独孤九剑（原只限令狐冲，12-20 玩家反馈练不了）
		return true
	return false

## CanEquip：所需属性为负时按「不超过」判断（原文注释：对负值按原版资质的处理）
func CanEquip(rnum: int, inum: int) -> bool:
	var r: KysRecords.Role = save.Rrole[rnum]
	var it: KysRecords.Item = save.Ritem[inum]
	var result := true
	## KysFix F22：内力门槛比内力上限（MaxMP）。原文比当前内力，战后内力没回满就练不了九阳真经这类书；关闭时保留原文
	var mp := r.MaxMP if KysFix.on else r.CurrentMP
	var pairs := [[it.NeedMP, mp], [it.NeedAttack, r.Attack], [it.NeedSpeed, r.Speed], [it.NeedUsePoi, r.UsePoi],
		[it.NeedMedcine, r.Medcine], [it.NeedMedPoi, r.MedPoi], [it.NeedFist, r.Fist], [it.NeedSword, r.Sword],
		[it.NeedKnife, r.Knife], [it.NeedUnusual, r.Unusual], [it.NeedHidWeapon, r.HidWeapon], [it.NeedAptitude, r.Aptitude]]
	for pr in pairs:
		if KysBattle.sgn(pr[0]) * pr[1] < pr[0]:
			result = false
	if r.MPType < 2 and it.NeedMPType < 2 and r.MPType != it.NeedMPType:
		result = false
	if it.OnlyPracRole >= 0 and result:
		result = role_allowed(save, rnum, inum)
	var n := 0
	for i in 10:
		if r.Magic[i] > 0:
			n += 1
	if n >= 10 and it.Magic > 0:
		result = false
	for i in 10:
		if r.Magic[i] == it.Magic and r.MagLevel[i] < 900:
			result = true
			break
	if result and KysFix.on and r.Sexual == 1 and (inum == 78 or inum == 93):
		return not woman_barred(save, rnum, inum)   ## KysFix F26：女性不问自宫，也不改性别
	if (inum == 78 or inum == 93) and result and r.Sexual != 2:
		if int(await _ui({"type": "confirm", "purpose": "self_castrate", "item": inum})) == 1:
			r.Sexual = 2
		else:
			result = false
	return result


## MenuMedcine：选医者、选伤者
func MenuMedcine() -> void:
	var m := await _member("medcine_from")
	if m >= 0:
		var role1: int = save.TeamList[m]
		m = await _member("medcine_to")
		if m >= 0:
			battle.EffectMedcine(role1, save.TeamList[m])


## MenuMedPoison：选解毒者、选中毒者
func MenuMedPoison() -> void:
	var m := await _member("medpoison_from")
	if m >= 0:
		var role1: int = save.TeamList[m]
		m = await _member("medpoison_to")
		if m >= 0:
			battle.EffectMedPoison(role1, save.TeamList[m])


## KysFix F16：自由行走时允许离队。对拍仍保留原版仅限大地图的规则。
func _leave_available() -> bool:
	return event.running_event < 0 and (save.Where == 0 or (KysFix.on and save.Where == 1))


## 按内容包查离队脚本。同行页和确认后实际执行共用同一判断。
func leave_event(slot: int) -> int:
	if not _leave_available() or slot <= 0 or slot >= save.TeamList.size():
		return -1
	var role := save.TeamList[slot]
	if role <= 0:
		return -1
	var index := KysBattle.LeaveList.find(role)
	if index < 0:
		return -1
	var id := BEGIN_LEAVE_EVENT + 2 * index
	return id if event.scripts.has(id) else -1


func MenuLeave() -> void:
	if not _leave_available():
		if not KysFix.on and save.Where != 0:
			await _ui({"type": "notice", "text": "子場景不可離隊！"})
		return
	var id := leave_event(await _member("leave"))
	if id >= 0:
		await event.callEvent(id)
