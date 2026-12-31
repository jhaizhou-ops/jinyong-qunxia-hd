## 战斗（原版回合制）。真值：kys-pascal bin-pas/kys_battle.pas（原 DOS《金庸群侠传》1:1 复刻），逐函数移植，
## 函数名与原文一致；只保留改状态与耗随机数的部分，画面改为向表现层发请求。
## 全局量（Bfield、Brole、Bx/By、Ax/Ay……）在 kys-pascal 中是全局变量，这里是本对象的成员。
## random(n) 用 KysRand（与 kys-pascal 的 FPC random 逐值一致）。
class_name KysBattle
extends RefCounted

## Only a notification of committed actions without a magic animation. No UI response.
signal support_performed(action: String, slot: int, item: int)

## 以下常数由内容包的 kysmod.ini 设定（KysCore._load_static）；初值 = kys-pascal 缺省
static var MAX_PHYSICAL_POWER := 100
static var MAX_HP := 999
static var MAX_MP := 999
static var MAX_LEVEL := 30
static var LIFE_HURT := 10
static var POISON_HURT := 10
static var MED_LIFE := 4
static var MIN_KNOWLEDGE := 80
static var MAX_WEAPON_MATCH := 7
static var EXP_RATE := 1.0
static var MAX_ADD_PRO := 0  ## 1 = 升级时攻防轻固定取最大值（苍龙）；0 = 随机（原版）

## 原版常量表（list/*.bin，由原版 exe 抽出）
static var LevelUpList := PackedInt32Array()
static var MatchList := []  ## [[兵器, 武功, 加攻击], ...]
static var EffectList := PackedInt32Array()
static var LeaveList := PackedInt32Array()  ## 离队表（list/leave.bin）：第 i 项角色的离队事件为 950 + 2i
static var MaxProList := {}  ## 43..58 -> 上限（kysmod.ini [constant] MaxProListN）
static var warsta_bytes := PackedByteArray()
static var warfld_idx := PackedByteArray()
static var warfld_grp := PackedByteArray()

var save: KysSave
var event: KysEvent
var presenter

## 对拍记录：func(tag, bnum) -> void；action_count 与对照程序的行动计数一致
var snapshot_logger := Callable()
var action_count := 0
## Optional UI input between rounds. With no presenter request the original
## auto choices, RNG and turn order are untouched.
var request_manual := Callable()

## TBattleRole
class BRole:
	var rnum := 0
	var Team := 0
	var Y := 0
	var X := 0
	var Face := 0
	var Dead := 0
	var Step := 0
	var Acted := 0
	var Pic := 0
	var ShowNumber := 0
	var ExpGot: int = 0:
		set(v): ExpGot = KysRecords.s16(v)
	var Auto := 0
	var RealSpeed := 0
	var RealProgress := 0
	var AutoMode := 0

	func copy() -> BRole:
		var b := BRole.new()
		for f in ["rnum", "Team", "Y", "X", "Face", "Dead", "Step", "Acted", "Pic", "ShowNumber", "ExpGot", "Auto", "RealSpeed", "RealProgress", "AutoMode"]:
			b.set(f, get(f))
		return b

var Brole: Array = []
var BRoleAmount := 0
var BattleResult := 0
var BattleRound := 0
# A virtual command, never an eleventh item in the ten-entry DOS record.
const REUNION := 10
const CALL_RANGE := 7
const CALL_RADIUS := 2
var called_friends := false

func can_call(i:int) -> bool:
	return save.guren_skill and not called_friends and i>=0 and i<BRoleAmount and Brole[i].Team==0 and Brole[i].rnum==0 and Brole[i].Dead==0 and R(i).PhyPower>=10

func reunion_damage(i:int,j:int) -> int:
	var hero=R(i)
	var foe=R(j)
	return clampi(175+hero.Attack+int(hero.Fist*.65)+int(hero.Level*3)-int(foe.Defence*.64)-int(hero.Hurt*.65),90,520)

func call_friends(i:int) -> bool:
	if not can_call(i):return false
	CalCanSelect(i,1,CALL_RANGE)
	# No preview roll, no extra skill experience or second cast from AttTwice.
	var choice=await _ui({"type":"select_aim","bnum":i,"step":CALL_RANGE,"area":3,"range":CALL_RADIUS})
	if choice==null or not can_call(i):return false
	var x=int(choice[0])
	var y=int(choice[1])
	if x<0 or x>63 or y<0 or y>63 or absi(x-Bx)+absi(y-By)>CALL_RANGE or bf(3,x,y)<0:return false
	var hits=[]
	for j in BRoleAmount:
		var other=Brole[j]
		if other.Team==Brole[i].Team or other.Dead!=0 or R(j).CurrentHP<=0:continue
		if maxi(absi(other.X-x),absi(other.Y-y))<=CALL_RADIUS:hits.append(j)
	if hits.is_empty():return false
	Ax=x
	Ay=y
	called_friends=true
	Brole[i].Acted=1
	R(i).PhyPower-=10
	SetAminationPosition(Bx,By,Ax,Ay,0,0)
	for j in BRoleAmount:Brole[j].ShowNumber=-1
	for j in hits:_set4(Brole[j].X,Brole[j].Y,1)
	PlayActionAmination(i,1)
	var results=[]
	for j in hits:
		var foe=R(j)
		var amount=mini(foe.CurrentHP,reunion_damage(i,j))
		foe.CurrentHP-=amount
		foe.Hurt=mini(99,foe.Hurt+int(amount/LIFE_HURT))
		Brole[j].ShowNumber=amount
		Brole[i].ExpGot=mini(32767,Brole[i].ExpGot+(amount if foe.CurrentHP==0 else int(amount/2)))
		results.append([j,amount])
	await _ui({"type":"guren_rush","bnum":i,"numbers":results})
	Brole[i].Pic=0
	return true
var CurrentBattle := 0
var warsta: KysRecords.WarData
## Bfield[层][x][y]：0 地面 1 建筑 2 人物 3 可选 4 攻击范围 5 未用 6 首次移动可达 7 敌人身旁
var Bfield := PackedInt32Array()
var Bx := 0
var By := 0
var Ax := 0
var Ay := 0


func _init(p_save: KysSave, p_event: KysEvent, p_presenter) -> void:
	save = p_save
	event = p_event
	presenter = p_presenter
	Bfield.resize(8 * 64 * 64)
	for i in 201:
		Brole.append(BRole.new())


func _ui(req: Dictionary):
	if presenter == null:
		return null
	return await presenter.request(req)


static func random(n: int) -> int:
	return KysRand.random(n)


static func sgn(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)


func bf(l: int, x: int, y: int) -> int:
	var k := (l * 64 + x) * 64 + y
	if k < 0 or k >= Bfield.size():
		push_error("Bfield 越界 %d,%d,%d" % [l, x, y])
		return 0
	return Bfield[k]


func set_bf(l: int, x: int, y: int, v: int) -> void:
	var k := (l * 64 + x) * 64 + y
	if k < 0 or k >= Bfield.size():
		push_error("Bfield 越界 %d,%d,%d" % [l, x, y])
		return
	Bfield[k] = KysRecords.s16(v)


func fill_layer(l: int, v: int) -> void:
	for k in range(l * 4096, (l + 1) * 4096):
		Bfield[k] = v
	if l == 4:
		_l4_dirty.clear()
		_l4_tracked = v == 0


## 性能：攻击范围层（第 4 层）只由 SetAminationPosition 写；记下写过的格子，下次只清这些格子而不是整层 4096 格。
## AI 每次行动要试几千个落点×攻击点，整层清零曾占战斗耗时的大头。结果与整层清零逐值相同。
var _l4_dirty := PackedInt32Array()
var _l4_tracked := false


func _set4(x: int, y: int, v: int) -> void:
	var k := (4 * 64 + x) * 64 + y
	Bfield[k] = KysRecords.s16(v)
	_l4_dirty.append(k)


func R(bnum: int) -> KysRecords.Role:
	return save.Rrole[Brole[bnum].rnum]


# ---------------------------------------------------------------- Battle
## Battle：返回是否胜利
func Battle(battlenum: int, getexp: int) -> bool:
	BattleResult = 0
	called_friends=false
	CurrentBattle = battlenum
	BattleRound = 1
	if InitialBField():
		var SelectTeamList := await SelectTeamMembers()
		for i in 6:
			var x: int = warsta.TeamX[i]
			var y: int = warsta.TeamY[i]
			if SelectTeamList & (1 << i) > 0:
				InitialBRole(BRoleAmount, save.TeamList[i], 0, x, y)
				BRoleAmount += 1
		for i in 6:
			var x: int = warsta.TeamX[i]
			var y: int = warsta.TeamY[i] + 1
			if warsta.TeamMate[i] > 0 and not event.inTeam(warsta.TeamMate[i]):
				InitialBRole(BRoleAmount, warsta.TeamMate[i], 0, x, y)
				BRoleAmount += 1
	save.Where = 2
	await _ui({"type": "battle_begin", "id": battlenum, "field": warsta.BFieldNum, "music": warsta.MusicNum})
	for i in BRoleAmount:
		Brole[i].AutoMode = 1
	await BattleMainControl()
	RestoreRoleStatus()
	if BattleResult == 1 or (BattleResult == 2 and getexp != 0):
		await AddExp()
		await CheckLevelUp()
		await CheckBook()
	save.Where = 1
	await _ui({"type": "battle_end", "win": BattleResult == 1})
	return BattleResult == 1


## InitialBField：读战斗设定与战场；有自动队友则不选人（返回 false）
func InitialBField() -> bool:
	warsta = KysRecords.WarData.new()
	warsta.deserialize(warsta_bytes, CurrentBattle * KysRecords.WarData.SIZE)
	var fieldnum := warsta.BFieldNum
	var offset := 0
	if fieldnum != 0:
		offset = warfld_idx.decode_s32((fieldnum - 1) * 4)
	for k in 2 * 64 * 64:
		Bfield[k] = warfld_grp.decode_s16(offset + k * 2)
	for i1 in 64:
		for i2 in 64:
			set_bf(2, i1, i2, -1)
	BRoleAmount = 0
	var result := true
	for i in 6:
		var x: int = warsta.TeamX[i]
		var y: int = warsta.TeamY[i]
		if warsta.AutoTeamMate[i] >= 0:
			InitialBRole(BRoleAmount, warsta.AutoTeamMate[i], 0, x, y)
			BRoleAmount += 1
	if BRoleAmount > 0:
		result = false
	for i in 20:
		var x: int = warsta.EnemyX[i]
		var y: int = warsta.EnemyY[i]
		if warsta.Enemy[i] >= 0:
			InitialBRole(BRoleAmount, warsta.Enemy[i], 1, x, y)
			BRoleAmount += 1
	return result


func InitialBRole(i: int, rnum: int, team: int, x: int, y: int) -> void:
	if i >= 0 and i < 200:
		var b: BRole = Brole[i]
		b.rnum = rnum
		b.Team = team
		b.Y = y
		b.X = x
		if team == 0:
			b.Face = 2
		if team != 0:
			b.Face = 1
		b.Dead = 0
		b.Step = 0
		b.Acted = 0
		b.ExpGot = 0
		b.Auto = 0
		b.RealSpeed = 0
		b.RealProgress = random(7000)


## SelectTeamMembers：表现层返回参战位掩码（第 i 位 = 队伍第 i 人）
func SelectTeamMembers() -> int:
	var members := []
	for i in 6:
		if save.TeamList[i] >= 0:
			members.append(save.TeamList[i])
	var r = await _ui({"type": "team_select", "team": members})
	if r == null:
		var mask := 0
		for i in 6:
			if save.TeamList[i] >= 0:
				mask |= 1 << i
		return mask
	return int(r)


func BattleMainControl() -> void:
	Bx = Brole[0].X
	By = Brole[0].Y
	var i := 0
	while BattleResult == 0:
		CalMoveAbility()
		ReArrangeBRole()
		ClearDeadRolePic()
		for j in BRoleAmount:
			Brole[j].Acted = 0
			Brole[j].ShowNumber = 0
		fill_layer(4, 0)
		if request_manual.is_valid() and (await request_manual.call()) == true:
			for j in BRoleAmount:
				if Brole[j].Team == 0 and Brole[j].Dead == 0:
					Brole[j].Auto = 0
		i = 0
		var tempBrole: BRole = BRole.new()
		while i < BRoleAmount and BattleResult == 0:
			save.x50[28005] = i
			if Brole[i].Dead == 0:
				Bx = Brole[i].X
				By = Brole[i].Y
				if Brole[i].Team == 0 and Brole[i].Auto == 0:
					if Brole[i].Acted == 0:
						tempBrole = Brole[i].copy()
					var choice := await BattleMenu(i)
					match choice:
						0:
							await MoveRole(i)
						1:
							await Attack(i)
						2:
							await UsePoison(i)
						3:
							await MedPoison(i)
						4:
							await Medcine(i)
						5:
							await BattleMenuItem(i)
						6:
							Wait(i)
						7:
							await _ui({"type": "status"})
						8:
							Rest(i)
						9:
							if await TeamModeMenu(i):
								for j in BRoleAmount:
									if Brole[j].Team == 0 and Brole[j].Dead == 0:
										Brole[j].Auto = sgn(Brole[j].AutoMode)
						_:
							if tempBrole.rnum == Brole[i].rnum:
								set_bf(2, tempBrole.X, tempBrole.Y, i)
								set_bf(2, Brole[i].X, Brole[i].Y, -1)
								Brole[i] = tempBrole
				else:
					await AutoBattle(i)
					Brole[i].Acted = 1
			else:
				Brole[i].Acted = 1
			ClearDeadRolePic()
			BattleResult = BattleStatus()
			if Brole[i].Acted == 1:
				i += 1
		BattleRound += 1
		CalPoiHurtLife()


## ReArrangeBRole：按轻功加随机数冒泡排序（交换整条记录），重建人物层
func ReArrangeBRole() -> void:
	for i1 in range(0, BRoleAmount - 1):
		for i2 in range(i1 + 1, BRoleAmount):
			var a: int = save.Rrole[Brole[i1].rnum].Speed * 10 + random(10)
			var b: int = save.Rrole[Brole[i2].rnum].Speed * 10 + random(10)
			if a < b:
				var temp = Brole[i1]
				Brole[i1] = Brole[i2]
				Brole[i2] = temp
	for i1 in 64:
		for i2 in 64:
			set_bf(2, i1, i2, -1)
	for i in BRoleAmount:
		if Brole[i].Dead == 0:
			set_bf(2, Brole[i].X, Brole[i].Y, i)
		else:
			set_bf(2, Brole[i].X, Brole[i].Y, -1)


## CalMoveAbility：步数 = (轻功 + 装备加成) / 15，上限 15
func CalMoveAbility() -> void:
	for i in BRoleAmount:
		var r: KysRecords.Role = R(i)
		var addspeed := 0
		if r.Equip[0] >= 0:
			addspeed += save.Ritem[r.Equip[0]].AddSpeed
		if r.Equip[1] >= 0:
			addspeed += save.Ritem[r.Equip[1]].AddSpeed
		Brole[i].Step = (r.Speed + addspeed) / 15
		if Brole[i].Step > 15:
			Brole[i].Step = 15


## BattleStatus：0 继续 1 胜 2 负
func BattleStatus() -> int:
	var sum0 := 0
	var sum1 := 0
	for i in BRoleAmount:
		if Brole[i].Team == 0 and Brole[i].Dead == 0:
			sum0 += 1
		if Brole[i].Team == 1 and Brole[i].Dead == 0:
			sum1 += 1
	var result := 0
	if sum0 > 0 and sum1 > 0:
		result = 0
	if sum0 >= 0 and sum1 == 0:
		result = 1
	if sum0 == 0 and sum1 > 0:
		result = 2
	return result


## BattleMenu：玩家角色的行动菜单（表现层返回选项 0~9，-1 取消）
func BattleMenu(bnum: int) -> int:
	action_count += 1
	if snapshot_logger.is_valid():
		snapshot_logger.call("manual_auto", bnum)
	var r = await _ui({"type": "battle_menu", "bnum": bnum, "rnum": Brole[bnum].rnum, "mask": MenuMask(bnum)})
	return 9 if r == null else int(r)


## 菜单可选项（原文 BattleMenu 的 MenuStatus）：第 i 位 = 第 i 项可选。0 移动 1 攻击 2 用毒 3 解毒 4 医疗 5 物品 6 等待 7 状态 8 休息 9 自动
func MenuMask(bnum: int) -> int:
	var r: KysRecords.Role = R(bnum)
	var m := 0x3E0
	if can_call(bnum):m |= 2
	if Brole[bnum].Step > 0:
		m |= 1
	if r.PhyPower >= 10:
		for i in 10:
			if r.Magic[i] > 0:
				m |= 2
				break
	if r.UsePoi > 0 and r.PhyPower >= 30:
		m |= 4
	if r.MedPoi > 0 and r.PhyPower >= 50:
		m |= 8
	if r.Medcine > 0 and r.PhyPower >= 50:
		m |= 16
	return m


## TeamModeMenu：设定各队友自动方式（表现层可修改 AutoMode；默认确认）
func TeamModeMenu(bnum: int) -> bool:
	var r = await _ui({"type": "team_mode_menu", "bnum": bnum})
	return true if r == null else bool(r)


# ---------------------------------------------------------------- 移动
## MoveRole：玩家移动
func MoveRole(bnum: int) -> void:
	CalCanSelect(bnum, 0, Brole[bnum].Step)
	if await SelectAim(bnum, Brole[bnum].Step):
		await MoveAmination(bnum)


## SelectAim：玩家选目标格（表现层返回 [x, y] 或 null）
## 原文进入时光标在自己脚下，先算一次范围预览（面攻击会消耗随机数）；确认时要求在步数内且 Bfield[3] 可选。
## 原版玩家每挪一次光标还会再预览一次（再耗随机数）；内核只保留进入时这一次（随机数按 jhz「怎么方便怎么来」）。
func SelectAim(bnum: int, step: int, area_type: int = 0, area_range: int = 0) -> bool:
	Ax = Bx
	Ay = By
	SetAminationPosition(Bx, By, Ax, Ay, area_type, step, area_range)
	var r = await _ui({"type": "select_aim", "bnum": bnum, "step": step, "area": area_type, "range": area_range})
	if r == null:
		return false
	var x := int(r[0])
	var y := int(r[1])
	if x < 0 or x > 63 or y < 0 or y > 63 or absi(x - Bx) + absi(y - By) > step or bf(3, x, y) < 0:
		return false
	Ax = x
	Ay = y
	return true


## SelectDirector：玩家选方向（线形武功）
func SelectDirector(bnum: int, step: int) -> bool:
	var r = await _ui({"type": "select_director", "bnum": bnum, "step": step})
	if r == null:
		return false
	Ax = int(r[0])
	Ay = int(r[1])
	return true


## MoveAmination：沿 Bfield[3] 的步数回溯路线，从 (Bx,By) 走到 (Ax,Ay)
func MoveAmination(bnum: int) -> bool:
	var result := absi(Ax - Bx) + absi(Ay - By) > 0
	if bf(3, Ax, Ay) > 0:
		var Xinc := [0, 1, -1, 0, 0]
		var Yinc := [0, 0, 0, 1, -1]
		var n := bf(3, Ax, Ay)
		var linebx := PackedInt32Array()
		var lineby := PackedInt32Array()
		linebx.resize(n + 1)
		lineby.resize(n + 1)
		linebx[0] = Bx
		lineby[0] = By
		linebx[n] = Ax
		lineby[n] = Ay
		var a := n - 1
		while a >= 0:
			var seekError := true
			for i in range(1, 5):
				var tempx: int = linebx[a + 1] + Xinc[i]
				var tempy: int = lineby[a + 1] + Yinc[i]
				if bf(3, tempx, tempy) == bf(3, linebx[a + 1], lineby[a + 1]) - 1:
					linebx[a] = tempx
					lineby[a] = tempy
					seekError = false
					if bf(7, tempx, tempy) == 0 or (bf(7, tempx, tempy) == 1 and tempx == Ax and tempy == Ay):
						break
			if seekError:
				return false
			a -= 1
		a = 1
		var path := []
		while true:
			if Brole[bnum].Step == 0 or (Bx == Ax and By == Ay):
				break
			if sgn(linebx[a] - Bx) > 0:
				Brole[bnum].Face = 3
			elif sgn(linebx[a] - Bx) < 0:
				Brole[bnum].Face = 0
			elif sgn(lineby[a] - By) < 0:
				Brole[bnum].Face = 2
			else:
				Brole[bnum].Face = 1
			if bf(2, Bx, By) == bnum:
				set_bf(2, Bx, By, -1)
			Bx = linebx[a]
			By = lineby[a]
			if bf(2, Bx, By) == -1:
				set_bf(2, Bx, By, bnum)
			path.append([Bx, By])
			a += 1
			Brole[bnum].Step -= 1
		Brole[bnum].X = Bx
		Brole[bnum].Y = By
		Brole[bnum].Acted = 2  ## 2 表示移动过
		await _ui({"type": "battle_move", "bnum": bnum, "path": path})
	return result


## SeekPath2：从 (x,y) 广度优先，Bfield[3] 记步数；mode 0 仅走空格，身旁有敌只影响等长路线的选择
func SeekPath2(x: int, y: int, step: int, myteam: int, mode: int) -> void:
	var Xinc := [0, 1, -1, 0, 0]
	var Yinc := [0, 0, 0, 1, -1]
	var Xlist := [x]
	var Ylist := [y]
	var steplist := [0]
	var curgrid := 0
	var Bgrid := [0, 0, 0, 0, 0]
	while curgrid < Xlist.size():
		var curX: int = Xlist[curgrid]
		var curY: int = Ylist[curgrid]
		var curstep: int = steplist[curgrid]
		if curstep < step:
			for i in range(1, 5):
				Bgrid[i] = 0
				var nextX: int = curX + Xinc[i]
				var nextY: int = curY + Yinc[i]
				if nextX < 0 or nextX > 63 or nextY < 0 or nextY > 63:
					Bgrid[i] = 4
				elif bf(3, nextX, nextY) >= 0:
					Bgrid[i] = 5
				elif bf(1, nextX, nextY) > 0:
					Bgrid[i] = 1
				elif bf(2, nextX, nextY) >= 0 and Brole[bf(2, nextX, nextY)].Dead == 0:
					if Brole[bf(2, nextX, nextY)].Team == myteam:
						Bgrid[i] = 2
					else:
						Bgrid[i] = 3
				elif _is_water(bf(0, nextX, nextY)):
					Bgrid[i] = 6
				elif bf(6, nextX, nextY) < 0:
					Bgrid[i] = 8
				else:
					Bgrid[i] = 0
				for j in range(1, 5):
					## KysFix F9：原文边界写成 < 63（同函数出界判断是 > 63），第 63 行/列上的敌人不算「身旁有敌」。修正为 <= 63
					var nnX: int = nextX + Xinc[j]
					var nnY: int = nextY + Yinc[j]
					var lim := 64 if KysFix.on else 63
					if nnX >= 0 and nnX < lim and nnY >= 0 and nnY < lim:
						var b2 := bf(2, nnX, nnY)
						if b2 >= 0 and Brole[b2].Dead == 0 and Brole[b2].Team != myteam:
							set_bf(7, nextX, nextY, 1)
			if mode == 0:
				## KysFix F17：双方都能从敌人身旁经过。仅 Pascal 对拍保留贴敌停步。
				if KysFix.on or curstep == 0 or 3 not in Bgrid:
					for i in range(1, 5):
						if Bgrid[i] == 0:
							Xlist.append(curX + Xinc[i])
							Ylist.append(curY + Yinc[i])
							steplist.append(curstep + 1)
							set_bf(3, curX + Xinc[i], curY + Yinc[i], curstep + 1)
			else:
				for i in range(1, 5):
					if Bgrid[i] == 0 or Bgrid[i] == 2 or Bgrid[i] == 3:
						Xlist.append(curX + Xinc[i])
						Ylist.append(curY + Yinc[i])
						steplist.append(curstep + 1)
						set_bf(3, curX + Xinc[i], curY + Yinc[i], curstep + 1)
		curgrid += 1


static func _is_water(e: int) -> bool:
	var v := e / 2
	return (v >= 179 and v <= 190) or v == 261 or v == 511 or (v >= 224 and v <= 232) or (v >= 662 and v <= 674)


## CalCanSelect：mode 0 移动范围；1 曼哈顿距离内；2 有人的格
func CalCanSelect(bnum: int, mode: int, step: int) -> void:
	if mode == 0:
		fill_layer(3, -1)
		fill_layer(7, 0)
		if Brole[bnum].Acted == 0:
			fill_layer(6, 0)
		set_bf(3, Brole[bnum].X, Brole[bnum].Y, 0)
		SeekPath2(Brole[bnum].X, Brole[bnum].Y, step, Brole[bnum].Team, mode)
		if Brole[bnum].Acted == 0:
			for k in 4096:
				Bfield[6 * 4096 + k] = Bfield[3 * 4096 + k]
	if mode == 1:
		for i1 in 64:
			for i2 in 64:
				set_bf(3, i1, i2, -1)
				if absi(i1 - Brole[bnum].X) + absi(i2 - Brole[bnum].Y) <= step:
					set_bf(3, i1, i2, 0)
	if mode == 2:
		for i1 in 64:
			for i2 in 64:
				set_bf(3, i1, i2, -1)
				if bf(2, i1, i2) >= 0:
					set_bf(3, i1, i2, 0)


# ---------------------------------------------------------------- 武功攻击
## Attack：玩家用武功（表现层选武功栏与目标）
func Attack(bnum: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var i := -1
	var mnum := 0
	var level := 0
	while true:
		var sel = await _ui({"type": "select_magic", "rnum": rnum})
		i = -1 if sel == null else int(sel)
		if i < 0:
			break
		if i==REUNION:
			if not can_call(bnum):return
			if await call_friends(bnum):return
			continue
		mnum = r.Magic[i]
		level = r.MagLevel[i] / 100 + 1
		var m: KysRecords.Magic = save.Rmagic[mnum]
		match m.AttAreaType:
			0, 3:
				var step: int = m.MoveDistance[level - 1]
				CalCanSelect(bnum, 1, step)
				if await SelectAim(bnum, step, m.AttAreaType, m.AttDistance[level - 1]):
					Brole[bnum].Acted = 1
			1:
				if await SelectDirector(bnum, m.MoveDistance[level - 1]):
					Brole[bnum].Acted = 1
			2:
				SetAminationPosition(Bx, By, Ax, Ay, m.AttAreaType, m.MoveDistance[level - 1], m.AttDistance[level - 1])
				if await _ui({"type": "confirm_attack"}) != false:
					Brole[bnum].Acted = 1
		if Brole[bnum].Acted == 1:
			# KysFix F10. The DOS cursor rebuilt layer 4 after moving. The Godot
			# preview is read-only, so commit exactly once at the accepted aim.
			# A cross is already built before its confirmation dialog.
			if KysFix.on and m.AttAreaType in [0, 1, 3]:
				SetAminationPosition(Bx, By, Ax, Ay, m.AttAreaType, m.MoveDistance[level - 1], m.AttDistance[level - 1])
			break
	await AttackActionI(bnum, i, mnum, level)


## AttackAction(bnum, i, mnum, level)：左右互搏打两次；每次武功等级 +1~2
func AttackActionI(bnum: int, i: int, mnum: int, level: int) -> void:
	var r: KysRecords.Role = R(bnum)
	if Brole[bnum].Acted == 1:
		for i1 in range(0, sgn(r.AttTwice) + 1):
			r.aset(&"MagLevel", i, r.MagLevel[i] + random(2) + 1)
			if r.MagLevel[i] > 999:
				r.aset(&"MagLevel", i, 999)
			var m: KysRecords.Magic = save.Rmagic[mnum]
			if m.UnKnow[4] > 0:
				await event.callEvent(m.UnKnow[4])
			else:
				await AttackAction(bnum, mnum, level)


func AttackAction(bnum: int, mnum: int, level: int) -> void:
	await _ui({"type": "magic_name", "magic": mnum})
	PlayActionAmination(bnum, save.Rmagic[mnum].MagicType)
	await _ui({"type": "magic_animation", "bnum": bnum, "effect": save.Rmagic[mnum].AmiNum, "area": _layer_list(4)})
	Brole[bnum].Pic = 0
	CalHurtRole(bnum, mnum, level)
	await _ui({"type": "hurt_numbers", "mode": save.Rmagic[mnum].HurtType, "numbers": _show_numbers()})


func _layer_list(l: int) -> PackedInt32Array:
	return Bfield.slice(l * 4096, (l + 1) * 4096)


func _show_numbers() -> Array:
	var out := []
	for i in BRoleAmount:
		if Brole[i].ShowNumber >= 0:
			out.append([i, Brole[i].ShowNumber])
	return out


## SetAminationPosition：计算攻击范围层 Bfield[4]（面攻击带随机延迟）
func SetAminationPosition(bx: int, by: int, ax: int, ay: int, mode: int, step: int, rng: int = 0) -> void:
	if _l4_tracked:
		for k in _l4_dirty:
			Bfield[k] = 0
		_l4_dirty.clear()
	else:
		fill_layer(4, 0)
	match mode:
		0:
			_set4(ax, ay, 1)
		3:
			for i1 in range(maxi(ax - rng, 0), mini(ax + rng, 63) + 1):
				for i2 in range(maxi(ay - rng, 0), mini(ay + rng, 63) + 1):
					_set4(i1, i2, (absi(i1 - bx) + absi(i2 - by)) * 1 + random(24) + 1)
		1:
			var i := 1
			var i1 := sgn(ax - bx)
			var i2 := sgn(ay - by)
			if i1 > 0:
				step = mini(63 - bx, step)
			if i2 > 0:
				step = mini(63 - by, step)
			if i1 < 0:
				step = mini(bx, step)
			if i2 < 0:
				step = mini(by, step)
			if i1 == 0 and i2 == 0:
				step = 0
			while i <= step:
				_set4(bx + i1 * i, by + i2 * i, i * 2)
				i += 1
		2:
			for i1 in range(maxi(bx - step, 0), mini(bx + step, 63) + 1):
				_set4(i1, by, absi(i1 - bx) * 2)
			for i2 in range(maxi(by - step, 0), mini(by + step, 63) + 1):
				_set4(bx, i2, absi(i2 - by) * 2)


## PlayActionAmination：只保留朝向与动作帧（Pic）的计算
func PlayActionAmination(bnum: int, mode: int) -> void:
	var Ax1 := Ax
	var Ay1 := Ay
	for i in BRoleAmount:
		if Brole[i].Team != Brole[bnum].Team and Brole[i].Dead == 0 and bf(4, Brole[i].X, Brole[i].Y) > 0:
			Ax1 = Brole[i].X
			Ay1 = Brole[i].Y
			break
	var d1 := Ax1 - Bx
	var d2 := Ay1 - By
	var dm := absi(d1) - absi(d2)
	if d1 != 0 or d2 != 0:
		if dm >= 0:
			Brole[bnum].Face = 0 if d1 < 0 else 3
		else:
			Brole[bnum].Face = 2 if d2 < 0 else 1
	var r: KysRecords.Role = R(bnum)
	if r.AmiFrameNum[mode] > 0:
		var beginpic := 0
		for i in 5:
			if i >= mode:
				break
			beginpic += r.AmiFrameNum[i] * 4
		beginpic += Brole[bnum].Face * r.AmiFrameNum[mode]
		var endpic: int = beginpic + r.AmiFrameNum[mode] - 1
		if beginpic < 0 or beginpic > endpic:
			endpic = 0
		Brole[bnum].Pic = endpic


## Pure resource terms shared with the aiming preview. Keep integer division.
static func level_cost(need: int, level: int) -> int:
	return need * ((level + 1) / 2)


static func usable_level(mp: int, need: int, level: int) -> int:
	if need > 0 and mp < level_cost(need, level):
		level = mp / need * 2
	return mini(level, 10)


## CalHurtRole：扣体力内力，对范围内敌人结算伤害/吸内力/中毒
func CalHurtRole(bnum: int, mnum: int, level: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var m: KysRecords.Magic = save.Rmagic[mnum]
	r.PhyPower = r.PhyPower - 3
	level = usable_level(r.CurrentMP, m.NeedMP, level)
	r.CurrentMP = r.CurrentMP - level_cost(m.NeedMP, level)
	for i in BRoleAmount:
		Brole[i].ShowNumber = -1
		if bf(4, Brole[i].X, Brole[i].Y) != 0 and Brole[bnum].Team != Brole[i].Team and Brole[i].Dead == 0:
			var r2: KysRecords.Role = save.Rrole[Brole[i].rnum]
			if m.HurtType == 0:
				var hurt := CalHurtValue(bnum, i, mnum, level)
				Brole[i].ShowNumber = hurt
				r2.CurrentHP = r2.CurrentHP - hurt
				r2.Hurt = r2.Hurt + hurt / LIFE_HURT
				if r2.Hurt > 99:
					r2.Hurt = 99
				Brole[bnum].ExpGot = Brole[bnum].ExpGot + hurt / 2
				if r2.CurrentHP <= 0:
					Brole[bnum].ExpGot = Brole[bnum].ExpGot + hurt / 2
				if Brole[bnum].ExpGot < 0:
					Brole[bnum].ExpGot = 32767
			if m.HurtType == 1:
				var a := random(5)
				var b := random(5)
				var hurt: int = m.HurtMP[level - 1] + a - b
				Brole[i].ShowNumber = hurt
				r2.CurrentMP = r2.CurrentMP - hurt
				if r2.CurrentMP <= 0:
					r2.CurrentMP = 0
				r.CurrentMP = r.CurrentMP + hurt
				Brole[bnum].ExpGot = Brole[bnum].ExpGot + hurt
				r.MaxMP = r.MaxMP + random(hurt / 2)
				if r.MaxMP > MAX_MP:
					r.MaxMP = MAX_MP
				if r.CurrentMP > r.MaxMP:
					r.CurrentMP = r.MaxMP
			var addpoi: int = (r.AttPoi + equip_add(r, &"AddAttPoi")) / 5 + m.Poison * level / 2 * (100 - r2.DefPoi) / 100   ## KysFix F23：兵器带毒
			if addpoi + r2.Poison > 99:
				addpoi = 99 - r2.Poison
			if addpoi < 0:
				addpoi = 0
			if r2.DefPoi >= 99:
				addpoi = 0
			r2.Poison = r2.Poison + addpoi


## CalHurtValue：武学常识、拳剑刀特、内伤折扣、兵器配合、距离衰减
## Return attack, defence and distance percentage without rolling or writing.
## A projected injury allows previewing the second strike of 左右互搏.
func damage_terms(bnum1: int, bnum2: int, mnum: int, level: int, injury: int = -1) -> Vector3i:
	var k1 := 0
	var k2 := 0
	for i in BRoleAmount:
		var ri: KysRecords.Role = save.Rrole[Brole[i].rnum]
		if Brole[i].Team == Brole[bnum1].Team and Brole[i].Dead == 0 and ri.Knowledge > MIN_KNOWLEDGE:
			k1 += ri.Knowledge
		if Brole[i].Team == Brole[bnum2].Team and Brole[i].Dead == 0 and ri.Knowledge > MIN_KNOWLEDGE:
			k2 += ri.Knowledge
	var rnum1: int = Brole[bnum1].rnum
	var rnum2: int = Brole[bnum2].rnum
	var r1: KysRecords.Role = save.Rrole[rnum1]
	var r2: KysRecords.Role = save.Rrole[rnum2]
	var m: KysRecords.Magic = save.Rmagic[mnum]
	var mhurt := 0
	if level > 0:
		mhurt = m.Attack[level - 1]
	var att: int = r1.Attack + k1 * 3 / 2 + mhurt / 3
	var def: int = r2.Defence * 2 + k2 * 3
	match m.MagicType:
		1:
			att += r1.Fist
			def += r2.Fist
		2:
			att += r1.Sword
			def += r2.Sword
		3:
			att += r1.Knife
			def += r2.Knife
		4:
			att += r1.Unusual
			def += r2.Unusual
	att = att * (100 - r1.Hurt / 2) / 100
	def = def * (100 - (r2.Hurt if injury < 0 else injury) / 2) / 100
	if r1.Equip[0] >= 0:
		att += save.Ritem[r1.Equip[0]].AddAttack
		for i in MAX_WEAPON_MATCH:
			if r1.Equip[0] == MatchList[i][0] and mnum == MatchList[i][1]:
				att += MatchList[i][2] * 2 / 3
				break
	if r1.Equip[1] >= 0:
		att += save.Ritem[r1.Equip[1]].AddAttack
	if r2.Equip[0] >= 0:
		def += save.Ritem[r2.Equip[0]].AddDefence
	if r2.Equip[1] >= 0:
		def += save.Ritem[r2.Equip[1]].AddDefence
	## KysFix F23：装备的拳掌、御剑、耍刀、特殊加成按本招类别，与装备攻防同处相加（不改人物基础值，卸下即失效）
	if m.MagicType >= 1 and m.MagicType <= 4:
		var skill: StringName = [&"AddFist", &"AddSword", &"AddKnife", &"AddUnusual"][m.MagicType - 1]
		att += equip_add(r1, skill)
		def += equip_add(r2, skill)
	var dis := absi(Brole[bnum1].X - Brole[bnum2].X) + absi(Brole[bnum1].Y - Brole[bnum2].Y)
	if dis > 10:
		dis = 10
	return Vector3i(att, def, 100 - (dis - 1) * 3)


## KysFix F23（jhz 12-20「要生效」）：已装备物品的某项 Add* 之和，只在战斗计算时叠加。原文装备只算攻防轻，关闭 KysFix 时返回 0
func equip_add(r: KysRecords.Role, field: StringName) -> int:
	if not KysFix.on:
		return 0
	var n := 0
	for slot in 2:
		var id: int = r.Equip[slot]
		if id >= 0 and id < save.Ritem.size():
			n += int(save.Ritem[id].get(field))
	return n


func CalHurtValue(bnum1: int, bnum2: int, mnum: int, level: int) -> int:
	var terms := damage_terms(bnum1, bnum2, mnum, level)
	var a := random(20)
	var b := random(20)
	var result := terms.x - terms.y + a - b
	a = random(10)
	b = random(10)
	result = maxi(result, terms.x / 10 + a - b)
	result = result * terms.z / 100
	if result <= 0 or level <= 0:
		result = random(10) + 1
	if result > 9999:
		result = 9999
	return result


## CalHurtValue2：AI 估分用（能打死的 ×1.5；吸内力按 HurtMP×1.5）
func CalHurtValue2(bnum1: int, bnum2: int, mnum: int, level: int) -> int:
	var result := CalHurtValue(bnum1, bnum2, mnum, level)
	if result >= save.Rrole[Brole[bnum2].rnum].CurrentHP:
		result = result * 3 / 2
	var m: KysRecords.Magic = save.Rmagic[mnum]
	if m.HurtType == 1:
		result = (m.HurtMP[level - 1] * 3) / 2
	return result


# ---------------------------------------------------------------- 回合结算
## CalPoiHurtLife：本回合行动过的中毒者掉血（最少留 1）
func CalPoiHurtLife() -> void:
	for i in BRoleAmount:
		Brole[i].ShowNumber = -1
		var r: KysRecords.Role = R(i)
		if r.Poison > 0 and Brole[i].Dead == 0 and Brole[i].Acted == 1:
			r.CurrentHP = r.CurrentHP - r.Poison / POISON_HURT - 1
			support_performed.emit("toxin",i,-1)
			if r.CurrentHP <= 0:
				r.CurrentHP = 1


## ClearDeadRolePic：生命 ≤0 者阵亡，重建人物层
func ClearDeadRolePic() -> void:
	for i in BRoleAmount:
		if R(i).CurrentHP <= 0:
			Brole[i].Dead = 1
			set_bf(2, Brole[i].X, Brole[i].Y, -1)
	for i in BRoleAmount:
		if Brole[i].Dead == 0:
			set_bf(2, Brole[i].X, Brole[i].Y, i)


## Wait：本人移到队尾（玩家菜单「等待」）
func Wait(bnum: int) -> void:
	support_performed.emit("wait",bnum,-1)
	Brole[bnum].Acted = 0
	Brole[BRoleAmount] = Brole[bnum].copy()
	for i in range(bnum, BRoleAmount):
		Brole[i] = Brole[i + 1].copy()
	for i in BRoleAmount:
		if Brole[i].Dead == 0:
			set_bf(2, Brole[i].X, Brole[i].Y, i)
		else:
			set_bf(2, Brole[i].X, Brole[i].Y, -1)


## RestoreRoleStatus：战后我方回半血、内力 1/20、体力 1/10；敌方全复原
func RestoreRoleStatus() -> void:
	for i in BRoleAmount:
		var r: KysRecords.Role = R(i)
		if Brole[i].Team == 0:
			r.CurrentHP = r.CurrentHP + r.MaxHP / 2
			if r.CurrentHP <= 0:
				r.CurrentHP = 1
			if r.CurrentHP > r.MaxHP:
				r.CurrentHP = r.MaxHP
			r.CurrentMP = r.CurrentMP + r.MaxMP / 20
			if r.CurrentMP > r.MaxMP:
				r.CurrentMP = r.MaxMP
			r.PhyPower = r.PhyPower + MAX_PHYSICAL_POWER / 10
			if r.PhyPower > MAX_PHYSICAL_POWER:
				r.PhyPower = MAX_PHYSICAL_POWER
		else:
			r.Hurt = 0
			r.Poison = 0
			r.CurrentHP = r.MaxHP
			r.CurrentMP = r.MaxMP
			r.PhyPower = MAX_PHYSICAL_POWER * 9 / 10


## AddExp：个人所得 + 战斗经验按我方存活人数平分（上限 65535）
## 金手指「经验倍数」（jhz 2026-12-17 定：给玩家选，不改原版升级表）：战后个人经验与平分经验都乘这个数，仍按原版封顶 65535。
## 默认 1 = 原版；对拍不设，读数不变。
static var EXP_MULT := 1


func AddExp() -> void:
	var pmax := 65535
	var amount := CalRNum(0)
	for i in BRoleAmount:
		var r: KysRecords.Role = R(i)
		var basicvalue: int = Brole[i].ExpGot * EXP_MULT
		r.Exp = mini(r.Exp + basicvalue, pmax)
		r.ExpForBook = mini(r.ExpForBook + basicvalue / 5 * 4, pmax)
		r.ExpForItem = mini(r.ExpForItem + basicvalue / 5 * 3, pmax)
		if amount > 0:
			basicvalue = warsta.ExpGot / amount
		else:
			basicvalue = 0
		basicvalue = roundi(basicvalue * EXP_RATE) * EXP_MULT
		if Brole[i].Team == 0 and Brole[i].Dead == 0:
			r.Exp = mini(r.Exp + basicvalue, pmax)
			r.ExpForBook = mini(r.ExpForBook + basicvalue / 5 * 4, pmax)
			r.ExpForItem = mini(r.ExpForItem + basicvalue / 5 * 3, pmax)
			await _ui({"type": "exp_got", "rnum": Brole[i].rnum, "exp": Brole[i].ExpGot * EXP_MULT + basicvalue})


func CheckLevelUp() -> void:
	for i in BRoleAmount:
		var r: KysRecords.Role = R(i)
		while (r.Exp & 0xFFFF) >= (LevelUpList[r.Level - 1] & 0xFFFF) and r.Level < MAX_LEVEL:
			r.Exp = r.Exp - LevelUpList[r.Level - 1]
			r.Level = r.Level + 1
			await LevelUp(i)


## LevelUp：生命 +IncLife*3+0~5；资质决定三围加点；技能各 +1~3；属性截到上限
func LevelUp(bnum: int) -> void:
	var r: KysRecords.Role = R(bnum)
	r.MaxHP = r.MaxHP + r.IncLife * 3 + random(6)
	r.MaxHP = mini(r.MaxHP, MAX_HP)
	r.CurrentHP = r.MaxHP
	var add: int = r.Aptitude / 15 + 1
	if MAX_ADD_PRO == 0:
		add = random(add) + 1
	r.MaxMP = r.MaxMP + (9 - add) * 3
	r.MaxMP = mini(r.MaxMP, MAX_MP)
	r.CurrentMP = r.MaxMP
	r.Attack = r.Attack + add
	r.Speed = r.Speed + add
	r.Defence = r.Defence + add
	for i in range(46, 55):
		if r.dget(i) > 0:
			r.dset(i, r.dget(i) + random(3) + 1)
	for i in range(43, 59):
		r.dset(i, mini(r.dget(i), MaxProList[i]))
	r.PhyPower = MAX_PHYSICAL_POWER
	r.Hurt = 0
	r.Poison = 0
	if Brole[bnum].Team == 0:
		await _ui({"type": "level_up", "rnum": Brole[bnum].rnum})


## CheckBook：修炼秘笈（升武功等级或吃属性）、炼制物品
func CheckBook() -> void:
	for i in BRoleAmount:
		var rnum: int = Brole[i].rnum
		var r: KysRecords.Role = save.Rrole[rnum]
		var inum: int = r.PracticeBook
		if inum >= 0:
			var it: KysRecords.Item = save.Ritem[inum]
			var mlevel := 0
			var mnum: int = it.Magic
			if mnum > 0:
				for i1 in 10:
					if r.Magic[i1] == mnum:
						mlevel = r.MagLevel[i1] / 100 + 1
						break
			var p := 0
			var times := 0
			var ap: int = 7 - r.Aptitude / 15
			if mnum > 0:
				while mlevel < 10:
					var needexp: int = mlevel * it.NeedExp * ap
					if mlevel == 0:
						needexp = it.NeedExp * ap
					if r.ExpForBook >= needexp and mlevel < 10:
						r.ExpForBook = r.ExpForBook - needexp
						if mnum > 0:
							await event.oldLearnMagic(rnum, mnum, 1)
							mlevel += 1
							times += 1
						p += 1
						if p >= 10 or mlevel > 10:
							break
					else:
						break
				if times > 0:
					EatOneItem(rnum, inum, times)
					await _ui({"type": "practice", "rnum": rnum, "item": inum, "times": times})
			else:
				times = r.ExpForBook / maxi(1, it.NeedExp * ap)
				if times > 0:
					r.ExpForBook = r.ExpForBook - it.NeedExp * ap * EatOneItem(rnum, inum, times)
					await _ui({"type": "practice", "rnum": rnum, "item": inum, "times": times})
			if r.ExpForItem >= it.NeedExpForItem and it.NeedExpForItem > 0 and Brole[i].Team == 0:
				p = 0
				for i2 in 5:
					if it.GetItem[i2] >= 0:
						p += 1
				p = random(p)
				var needitem: int = it.NeedMaterial
				if it.GetItem[p] >= 0:
					var needitemamount: int = it.NeedMatAmount[p]
					var itemamount := 0
					for i2 in KysSave.MAX_ITEM_AMOUNT:
						if save.ItemNumber[i2] == needitem:
							itemamount = save.ItemAmount[i2]
							break
					if needitemamount <= itemamount:
						await event.addItem(it.GetItem[p], 1 + random(5))
						event.addItemWithoutHint(needitem, -needitemamount)
						r.ExpForItem = 0


## EatOneItem（kys_main.pas）：按物品加属性 times 次（各项截到上限），返回实际次数
const _ROLELIST := [17, 18, 20, 21, 40, 41, 42, 43, 44, 45, 46, 47, 48, 49, 50, 51, 52, 53, 54, 55, 56, 58, 57, 19]


## 只加属性的秘笈（Magic<=0）对此人是否还有任何可加之处：与 EatOneItem 同样的封顶算法，只算不改（同行页修炼进度用，12-19 九阴真经属性全满却一直显示「战后可结算」）
static func book_has_gain(r: KysRecords.Role, it: KysRecords.Item) -> bool:
	var add := []
	add.resize(24)
	for i in 23:
		add[i] = it.dget(45 + i)
	if add[1] + r.dget(18) > MAX_HP:
		add[1] = MAX_HP - r.dget(18)
	if add[6] + r.dget(42) > MAX_MP:
		add[6] = MAX_MP - r.dget(42)
	for i in range(7, 23):
		if add[i] != 0 and add[i] + r.dget(_ROLELIST[i]) > MaxProList.get(_ROLELIST[i], 32767):
			add[i] = MaxProList.get(_ROLELIST[i], 32767) - r.dget(_ROLELIST[i])
		if add[i] != 0 and add[i] + r.dget(_ROLELIST[i]) < 0:
			add[i] = -r.dget(_ROLELIST[i])
	if add[0] + r.dget(17) > add[1] + r.dget(18):
		add[0] = add[1] + r.dget(18) - r.dget(17)
	if add[3] + r.dget(21) > MAX_PHYSICAL_POWER:
		add[3] = MAX_PHYSICAL_POWER - r.dget(21)
	if add[5] + r.dget(41) > add[6] + r.dget(42):
		add[5] = add[6] + r.dget(42) - r.dget(41)
	for i in 23:
		if i != 4 and i != 21 and add[i] != 0:
			return true
	if add[4] == 2 and r.dget(40) != 2:
		return true
	if add[21] == 1 and r.dget(58) != 1:
		return true
	return false


func EatOneItem(rnum: int, inum: int, times: int = 1, display: int = 1) -> int:
	var r: KysRecords.Role = save.Rrole[rnum]
	var it: KysRecords.Item = save.Ritem[inum]
	var addvalue := []
	addvalue.resize(24)
	for i in 23:
		if i != 4 and i != 21:
			addvalue[i] = it.dget(45 + i) * times
		else:
			addvalue[i] = it.dget(45 + i)
	addvalue[23] = -(addvalue[0] / LIFE_HURT)
	if -addvalue[23] > r.dget(19):
		addvalue[23] = -r.dget(19)
	if addvalue[1] + r.dget(18) > MAX_HP:
		addvalue[1] = MAX_HP - r.dget(18)
	if addvalue[6] + r.dget(42) > MAX_MP:
		addvalue[6] = MAX_MP - r.dget(42)
	if addvalue[1] + r.dget(18) < 0:
		addvalue[1] = -r.dget(18)
	if addvalue[6] + r.dget(42) < 0:
		addvalue[6] = -r.dget(42)
	for i in range(7, 23):
		if addvalue[i] != 0:
			if addvalue[i] + r.dget(_ROLELIST[i]) > MaxProList[_ROLELIST[i]]:
				addvalue[i] = MaxProList[_ROLELIST[i]] - r.dget(_ROLELIST[i])
			if addvalue[i] + r.dget(_ROLELIST[i]) < 0:
				addvalue[i] = -r.dget(_ROLELIST[i])
	if addvalue[0] + r.dget(17) > addvalue[1] + r.dget(18):
		addvalue[0] = addvalue[1] + r.dget(18) - r.dget(17)
	if addvalue[2] + r.dget(20) < 0:
		addvalue[2] = -r.dget(20)
	if addvalue[3] + r.dget(21) > MAX_PHYSICAL_POWER:
		addvalue[3] = MAX_PHYSICAL_POWER - r.dget(21)
	if addvalue[5] + r.dget(41) > addvalue[6] + r.dget(42):
		addvalue[5] = addvalue[6] + r.dget(42) - r.dget(41)
	var p := 0
	for i in 24:
		if i != 4 and i != 21 and addvalue[i] != 0:
			p += 1
	if addvalue[4] == 2 and r.dget(40) != 2:
		p += 1
	if addvalue[21] == 1 and r.dget(58) != 1:
		p += 1
	var result := times
	if it.ItemType == 2 and it.Magic <= 0:
		result = 0
		for i in 23:
			if it.dget(45 + i) != 0 and i != 4 and i != 21:
				result = maxi(result, ceili(absf(float(addvalue[i]) / it.dget(45 + i))))
		result = mini(times, result)
		if p == 0:
			result = 0
	## 原文属性只在 display <> 0 分支里加（所有调用处 display 都是 1）
	if display != 0:
		for i in 24:
			if i != 4 and i != 21 and addvalue[i] != 0:
				r.dset(_ROLELIST[i], r.dget(_ROLELIST[i]) + addvalue[i])
			if i == 4 and addvalue[i] == 2:
				if r.dget(_ROLELIST[i]) != 2:
					r.dset(_ROLELIST[i], 2)
			if i == 21 and addvalue[i] == 1:
				if r.dget(_ROLELIST[i]) != 1:
					r.dset(_ROLELIST[i], 1)
	return result


func CalRNum(team: int) -> int:
	var result := 0
	for i in BRoleAmount:
		if Brole[i].Team == team and Brole[i].Dead == 0:
			result += 1
	return result


# ---------------------------------------------------------------- 其他行动
## BattleMenuItem：玩家用物品（表现层选物品；吃药或暗器）
func BattleMenuItem(bnum: int) -> void:
	var r = await _ui({"type": "battle_item", "bnum": bnum})
	if r == null:
		return
	var inum := int(r)
	var it: KysRecords.Item = save.Ritem[inum]
	if it.ItemType == 3:
		EatOneItem(Brole[bnum].rnum, inum)
		support_performed.emit("item",bnum,inum)
		event.addItemWithoutHint(inum, -1)
		Brole[bnum].Acted = 1
	elif it.ItemType == 4:
		await UseHiddenWeapon(bnum, inum)


## UsePoison：用毒（AI 选防毒最低且未满毒的敌人）
func UsePoison(bnum: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var step: int = r.UsePoi / 15 + 1
	if step > 15:
		step = 15
	CalCanSelect(bnum, 1, step)
	var sel := false
	if Brole[bnum].Team == 0 and Brole[bnum].Auto == 0:
		sel = await SelectAim(bnum, step)
	else:
		var minDefPoi: int = MaxProList[49]
		for i in BRoleAmount:
			if Brole[i].Dead == 0 and Brole[i].Team != Brole[bnum].Team:
				var ri: KysRecords.Role = R(i)
				if ri.DefPoi <= minDefPoi and ri.Poison < 99 and bf(3, Brole[i].X, Brole[i].Y) >= 0:
					minDefPoi = ri.DefPoi
					sel = true
					Ax = Brole[i].X
					Ay = Brole[i].Y
	if bf(2, Ax, Ay) >= 0 and sel:
		Brole[bnum].Acted = 1
		r.PhyPower = r.PhyPower - 3
		var bnum1 := bf(2, Ax, Ay)
		if Brole[bnum1].Team != Brole[bnum].Team:
			var r1: KysRecords.Role = R(bnum1)
			var addpoi: int = r.UsePoi / 3 - r1.DefPoi / 4
			if addpoi < 0:
				addpoi = 0
			if addpoi + r1.Poison > 99:
				addpoi = 99 - r1.Poison
			r1.Poison = r1.Poison + addpoi
			Brole[bnum1].ShowNumber = addpoi
			Brole[bnum if KysFix.on else bnum1].ExpGot += addpoi  ## KysFix F3：原文把用毒经验记给了中毒的敌人
			SetAminationPosition(Bx, By, Ax, Ay, 0, 0)
			PlayActionAmination(bnum, 0)
			await _ui({"type": "magic_animation", "bnum": bnum, "effect": 30, "area": _layer_list(4)})
			Brole[bnum].Pic = 0


## Medcine：医疗（AI 直接用当前 Ax,Ay）
func Medcine(bnum: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var step := mini(r.Medcine / 15 + 1, 15)
	CalCanSelect(bnum, 1, step)
	var sel := false
	if Brole[bnum].Team == 0 and Brole[bnum].Auto == 0:
		sel = await SelectAim(bnum, step)
	else:
		if bf(3, Ax, Ay) >= 0:
			sel = true
	if bf(2, Ax, Ay) >= 0 and sel:
		Brole[bnum].Acted = 1
		r.PhyPower = r.PhyPower - 5
		var bnum1 := bf(2, Ax, Ay)
		if Brole[bnum1].Team == Brole[bnum].Team:
			var addlife := EffectMedcine(rnum, Brole[bnum1].rnum)
			Brole[bnum1].ShowNumber = addlife
			Brole[bnum if KysFix.on else bnum1].ExpGot += addlife  ## KysFix F7：经验归施术者（jhz 定：医疗、解毒的经验施术者得、被治者不得）
			SetAminationPosition(Bx, By, Ax, Ay, 0, 0)
			PlayActionAmination(bnum, 0)
			await _ui({"type": "magic_animation", "bnum": bnum, "effect": 0, "area": _layer_list(4)})
			Brole[bnum].Pic = 0


## MedPoison：解毒
func MedPoison(bnum: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var step := mini(r.MedPoi / 15 + 1, 15)
	CalCanSelect(bnum, 1, step)
	var sel := false
	if Brole[bnum].Team == 0 and Brole[bnum].Auto == 0:
		sel = await SelectAim(bnum, step)
	else:
		if bf(3, Ax, Ay) >= 0:
			sel = true
	if bf(2, Ax, Ay) >= 0 and sel:
		Brole[bnum].Acted = 1
		r.PhyPower = r.PhyPower - 5
		var bnum1 := bf(2, Ax, Ay)
		if Brole[bnum1].Team == Brole[bnum].Team:
			var minuspoi := EffectMedPoison(rnum, Brole[bnum1].rnum)
			Brole[bnum1].ShowNumber = minuspoi
			Brole[bnum if KysFix.on else bnum1].ExpGot += minuspoi  ## KysFix F7：经验归施术者
			SetAminationPosition(Bx, By, Ax, Ay, 0, 0)
			PlayActionAmination(bnum, 0)
			await _ui({"type": "magic_animation", "bnum": bnum, "effect": 36, "area": _layer_list(4)})
			Brole[bnum].Pic = 0


## EffectMedcine（kys_main.pas）
func EffectMedcine(role1: int, role2: int) -> int:
	var r1: KysRecords.Role = save.Rrole[role1]
	var r2: KysRecords.Role = save.Rrole[role2]
	var addlife: int = r1.Medcine * MED_LIFE * (10 - r2.Hurt / 15) / 10
	if r2.Hurt - r1.Medcine > 20:
		addlife = 0
	var minushurt: int = addlife / LIFE_HURT
	if minushurt > r2.Hurt:
		minushurt = r2.Hurt
	r2.Hurt = r2.Hurt - minushurt
	if r2.Hurt < 0:
		r2.Hurt = 0
	if addlife > r2.MaxHP - r2.CurrentHP:
		addlife = r2.MaxHP - r2.CurrentHP
	r2.CurrentHP = r2.CurrentHP + addlife
	return addlife


## EffectMedPoison（kys_main.pas）
func EffectMedPoison(role1: int, role2: int) -> int:
	var r2: KysRecords.Role = save.Rrole[role2]
	var minuspoi: int = save.Rrole[role1].MedPoi
	if minuspoi > r2.Poison:
		minuspoi = r2.Poison
	r2.Poison = r2.Poison - minuspoi
	return minuspoi


## UseHiddenWeapon：暗器（自动时挑伤害最大的暗器）
func UseHiddenWeapon(bnum: int, inum: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var step: int = r.HidWeapon / 15 + 1
	CalCanSelect(bnum, 1, step)
	var sel := false
	var eventnum: int = -1 if inum < 0 else save.Ritem[inum].UnKnow7
	if eventnum > 0:
		await event.callEvent(eventnum)
		return
	if Brole[bnum].Team == 0 and Brole[bnum].Auto == 0:
		sel = await SelectAim(bnum, step)
	else:
		if bf(3, Ax, Ay) >= 0:
			sel = true
	if bf(2, Ax, Ay) >= 0 and sel and Brole[bf(2, Ax, Ay)].Team != Brole[bnum].Team:
		if Brole[bnum].Team == 0 and Brole[bnum].Auto != 0:
			inum = -1
			var maxhurt := 0
			for i in KysSave.MAX_ITEM_AMOUNT:
				if save.ItemAmount[i] > 0 and save.ItemNumber[i] >= 0:
					var it: KysRecords.Item = save.Ritem[save.ItemNumber[i]]
					if it.ItemType == 4 and it.AddCurrentHP < maxhurt:
						maxhurt = it.AddCurrentHP
						inum = save.ItemNumber[i]
		if Brole[bnum].Team != 0:
			inum = -1
			var maxhurt := 0
			for i in 4:
				if r.TakingItemAmount[i] > 0 and r.TakingItem[i] >= 0:
					var it: KysRecords.Item = save.Ritem[r.TakingItem[i]]
					if it.ItemType == 4 and it.AddCurrentHP < maxhurt:
						## KysFix F5：原文此处取的是背包 RItemList[i] 的物品威力，应为身上这件
						maxhurt = it.AddCurrentHP if KysFix.on else save.Ritem[save.ItemNumber[i]].AddCurrentHP
						inum = r.TakingItem[i]
		if inum >= 0:
			Brole[bnum].Acted = 1
			if Brole[bnum].Team == 0:
				event.addItemWithoutHint(inum, -1)
			else:
				event.roleAddItem(rnum, inum, -1)
			var bnum1 := bf(2, Ax, Ay)
			if Brole[bnum1].Team != Brole[bnum].Team:
				var r1: KysRecords.Role = R(bnum1)
				var it: KysRecords.Item = save.Ritem[inum]
				var hurt: int = r.HidWeapon / 2 - it.AddCurrentHP / 3 - r1.HidWeapon
				hurt = maxi(hurt * (r1.Hurt / 33 + 1), 1 + random(10))
				r1.CurrentHP = r1.CurrentHP - hurt
				Brole[bnum1].ShowNumber = hurt
				Brole[bnum if KysFix.on else bnum1].ExpGot += hurt  ## KysFix F3：原文把暗器经验记给了被打的敌人
				r1.Hurt = mini(r1.Hurt + hurt / LIFE_HURT, 99)
				r1.Poison = mini(r1.Poison + it.AddPoi * (100 - r1.DefPoi) / 100, 99)
				SetAminationPosition(Bx, By, Ax, Ay, 0, 0)
				await _ui({"type": "magic_name", "item": inum})
				PlayActionAmination(bnum, 0)
				await _ui({"type": "magic_animation", "bnum": bnum, "effect": it.AmiNum, "area": _layer_list(4)})
				Brole[bnum].Pic = 0


## Rest：休息，按剩余步数恢复
func Rest(bnum: int) -> void:
	support_performed.emit("rest",bnum,-1)
	Brole[bnum].Acted = 1
	var r: KysRecords.Role = R(bnum)
	var k: int = 5 + Brole[bnum].Step
	r.CurrentHP = mini(r.CurrentHP + k * r.MaxHP / 200, r.MaxHP)
	r.CurrentMP = mini(r.CurrentMP + k * r.MaxMP / 200, r.MaxMP)
	r.PhyPower = mini(r.PhyPower + k * MAX_PHYSICAL_POWER / 200, MAX_PHYSICAL_POWER)


# ---------------------------------------------------------------- AI
func AutoBattle(bnum: int) -> void:
	action_count += 1
	if snapshot_logger.is_valid():
		snapshot_logger.call("before", bnum)
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var b: BRole = Brole[bnum]
	if (b.Team == 0 and b.AutoMode == 2) or b.Team != 0:
		if b.Acted != 1 and r.CurrentHP < r.MaxHP / 5:
			if random(100) < 70:
				if r.Medcine >= 50 and r.PhyPower >= 50 and random(100) < 50:
					if KysFix.on:  ## KysFix F2：原文漏设目标，治疗落在上一次行动残留的 Ax/Ay 上（注释本意「对自身医疗」）
						Ax = Bx
						Ay = By
					await Medcine(bnum)
				else:
					AutoUseItem(bnum, 45)
		if b.Acted != 1 and r.CurrentMP < r.MaxMP / 5:
			if random(100) < 60:
				AutoUseItem(bnum, 50)
		if b.Acted != 1 and r.PhyPower < 20:
			if random(100) < 80:
				AutoUseItem(bnum, 48)
	if (b.Team == 0 and b.AutoMode == 2) or b.Team != 0:
		if b.Acted != 1 and r.Medcine > 50 and r.PhyPower >= 70:
			if random(100) < 50:
				var res := NearestMoveByPro(bnum, 1, 0, 17, -1, 1)
				Ax = res[0]
				Ay = res[1]
				if res[2] != -1:
					await MoveAmination(bnum)
					Ax = res[2]
					Ay = res[3]
					await Medcine(bnum)
		if b.Acted != 1 and r.MedPoi > 50 and r.PhyPower >= 70:
			if random(100) < 50:
				var res := NearestMoveByPro(bnum, 1, 0, 20, 1, 2)
				Ax = res[0]
				Ay = res[1]
				if res[2] != -1:
					await MoveAmination(bnum)
					Ax = res[2]
					Ay = res[3]
					await MedPoison(bnum)
		if b.Acted != 1 and r.UsePoi > r.Attack and r.PhyPower >= 60:
			if random(100) < 50:
				var res := NearestMoveByPro(bnum, 0, mini(r.UsePoi / 15 + 1, 15), 49, -1, 0)
				Ax = res[0]
				Ay = res[1]
				if res[2] != -1:
					await MoveAmination(bnum)
					Ax = res[2]
					Ay = res[3]
					await UsePoison(bnum)
	if ((b.Team == 0 and (b.AutoMode == 1 or b.AutoMode == 2)) or b.Team != 0) and b.Acted != 1 and r.HidWeapon > 0 and r.PhyPower >= 30:
		var hasNoMagic := true
		for i1 in 10:
			if r.Magic[i1] > 0:
				hasNoMagic = false
				break
		if r.HidWeapon > r.Attack or hasNoMagic:
			var res := NearestMoveByPro(bnum, 0, 1, 17, -1, 0)
			Ax = res[0]
			Ay = res[1]
			if res[2] != -1:
				await MoveAmination(bnum)
				Ax = res[2]
				Ay = res[3]
				await UseHiddenWeapon(bnum, -1)
	if (b.Team == 0 and (b.AutoMode == 1 or b.AutoMode == 2)) or b.Team != 0:
		if b.Acted != 1 and r.PhyPower >= 10:
			CalCanSelect(bnum, 0, b.Step)
			var cur := [-1, -1, -1, -1, -1, 0, 0]  ## Bx1, By1, Ax1, Ay1, mnum, maxhurt, level
			var p := -1
			for i1 in 10:
				var mnum: int = r.Magic[i1]
				if mnum > 0:
					var m: KysRecords.Magic = save.Rmagic[mnum]
					var level: int = r.MagLevel[i1] / 100 + 1
					if r.CurrentMP < m.NeedMP * ((level + 1) / 2):
						level = r.CurrentMP / m.NeedMP * 2
					if level > 10:
						level = 10
					if level <= 0:
						level = 1
					var t := TryMoveAttack(bnum, mnum, level)
					if t[4] > cur[5]:
						cur = [t[0], t[1], t[2], t[3], mnum, t[4], level]
						p = i1
			if cur[5] > 0:
				Ax = cur[0]
				Ay = cur[1]
				await MoveAmination(bnum)
				Ax = cur[2]
				Ay = cur[3]
				var mnum: int = cur[4]
				var level: int = cur[6]
				var m: KysRecords.Magic = save.Rmagic[mnum]
				SetAminationPosition(Bx, By, Ax, Ay, m.AttAreaType, m.MoveDistance[level - 1], m.AttDistance[level - 1])
				b.Acted = 1
				await AttackActionI(bnum, p, mnum, level)
	if b.Acted != 1:
		if (b.Team == 0 and (b.AutoMode == 1 or b.AutoMode == 2)) or b.Team != 0:
			var res := NearestMove(bnum)
			Ax = res[0]
			Ay = res[1]
			await MoveAmination(bnum)
		Rest(bnum)


## AutoUseItem：AI 吃药，list 为物品属性字下标（45 生命 48 体力 50 内力）
func AutoUseItem(bnum: int, lst: int) -> void:
	var rnum: int = Brole[bnum].rnum
	var r: KysRecords.Role = save.Rrole[rnum]
	var temp := 10
	var p := -1
	if Brole[bnum].Team != 0:
		for i in 4:
			if r.TakingItem[i] >= 0:
				if save.Ritem[r.TakingItem[i]].dget(lst) > temp:
					temp = save.Ritem[r.TakingItem[i]].dget(lst)
					p = i
	else:
		for i in KysSave.MAX_ITEM_AMOUNT:
			if save.ItemAmount[i] > 0 and save.Ritem[save.ItemNumber[i]].ItemType == 3:
				if save.Ritem[save.ItemNumber[i]].dget(lst) > temp:
					temp = save.Ritem[save.ItemNumber[i]].dget(lst)
					p = i
	if p >= 0:
		var inum: int = r.TakingItem[p] if Brole[bnum].Team != 0 else save.ItemNumber[p]
		EatOneItem(rnum, inum)
		support_performed.emit("item",bnum,inum)
		if Brole[bnum].Team != 0:
			event.roleAddItem(rnum, r.TakingItem[p], -1)
		else:
			event.addItemWithoutHint(save.ItemNumber[p], -1)
		Brole[bnum].Acted = 1


## TryMoveAttack：遍历可移动格与可攻击点，估算总伤害；返回 [Mx1, My1, Ax1, Ay1, tempmaxhurt]
func TryMoveAttack(bnum: int, mnum: int, level: int) -> Array:
	var step: int = Brole[bnum].Step
	var Mx1 := -1
	var My1 := -1
	var Ax1 := -1
	var Ay1 := -1
	var tempmaxhurt := -1
	var aimHurt := PackedInt32Array()
	aimHurt.resize(4096)
	aimHurt.fill(-1)
	var m: KysRecords.Magic = save.Rmagic[mnum]
	var AttAreaType: int = m.AttAreaType
	var distance: int = m.MoveDistance[level - 1]
	var rng: int = m.AttDistance[level - 1]
	var myteam: int = Brole[bnum].Team
	for curX in 64:
		for curY in 64:
			var v3 := bf(3, curX, curY)
			if v3 >= 0 and v3 <= step:
				var dis := 0
				match AttAreaType:
					0:
						dis = distance
					1:
						dis = 1
					2:
						dis = 0
					3:
						dis = distance
				for i1 in range(maxi(curX - dis, 0), mini(curX + dis, 63) + 1):
					var dis0 := absi(i1 - curX)
					for i2 in range(maxi(curY - dis + dis0, 0), mini(curY + dis - dis0, 63) + 1):
						if AttAreaType != 3:
							SetAminationPosition(curX, curY, i1, i2, AttAreaType, distance, rng)
						var temphurt := 0
						if (AttAreaType == 0 or AttAreaType == 3) and aimHurt[i1 * 64 + i2] >= 0:
							if aimHurt[i1 * 64 + i2] > 0:
								var a := random(5)
								var b := random(5)
								temphurt = aimHurt[i1 * 64 + i2] + a - b
						else:
							for i in BRoleAmount:
								if Brole[i].Team != myteam and Brole[i].Dead == 0 and ((AttAreaType != 3 and bf(4, Brole[i].X, Brole[i].Y) > 0) or (AttAreaType == 3 and absi(i1 - Brole[i].X) <= rng and absi(i2 - Brole[i].Y) <= rng)):
									temphurt += CalHurtValue2(bnum, i, mnum, level)
							aimHurt[i1 * 64 + i2] = temphurt
						if temphurt > tempmaxhurt:
							tempmaxhurt = temphurt
							Mx1 = curX
							My1 = curY
							Ax1 = i1
							Ay1 = i2
	return [Mx1, My1, Ax1, Ay1, tempmaxhurt]


func NearestMove(bnum: int) -> Array:
	var res := NearestMoveByPro(bnum, 0, 1, 0, 0, 0)
	return [res[0], res[1]]


## NearestMoveByPro：按某项属性挑目标（或最近的敌人），返回 [Mx1, My1, Ax1, Ay1]
func NearestMoveByPro(bnum: int, TeamMate: int, KeepDis: int, Prolist: int, MaxMinPro: int, mode: int) -> Array:
	CalCanSelect(bnum, 0, Brole[bnum].Step)
	var myteam: int = Brole[bnum].Team
	var mindis := 9999
	var step: int = Brole[bnum].Step
	var tempPro := 0
	if MaxMinPro < 0:
		tempPro = 10000
	var sel := false
	if KeepDis < 0:
		KeepDis = 0
	var Mx1 := Bx
	var My1 := By
	var aimX := -1
	var aimY := -1
	if MaxMinPro != 0 and Prolist >= 0 and Prolist <= 90:
		for i in BRoleAmount:
			var ri: KysRecords.Role = R(i)
			if ((TeamMate == 0 and myteam != Brole[i].Team) or (TeamMate != 0 and myteam == Brole[i].Team)) and Brole[i].Dead == 0 and ri.dget(Prolist) * sgn(MaxMinPro) > tempPro * sgn(MaxMinPro):
				if absi(Brole[i].X - Bx) + absi(Brole[i].Y - By) <= KeepDis + step:
					var check := false
					match mode:
						0:
							check = true
						1:
							if ri.CurrentHP < ri.MaxHP * 2 / 3:
								check = true
						2:
							if ri.Poison > 33:
								check = true
					if check:
						aimX = Brole[i].X
						aimY = Brole[i].Y
						tempPro = ri.dget(Prolist)
						sel = true
	if not sel and mode == 0:
		for i in BRoleAmount:
			if ((TeamMate == 0 and myteam != Brole[i].Team) or (TeamMate != 0 and myteam == Brole[i].Team)) and Brole[i].Dead == 0:
				var tempdis := absi(Brole[i].X - Bx) + absi(Brole[i].Y - By)
				if tempdis < mindis:
					mindis = tempdis
					aimX = Brole[i].X
					aimY = Brole[i].Y
	KeepDis = mini(KeepDis, absi(Bx - aimX) + absi(By - aimY) + step)
	mindis = 9999
	if aimX > 0 or (KysFix.on and aimX == 0):  ## KysFix F4：哨兵是 -1，原文 >0 漏掉了 x=0 列的目标
		for curX in 64:
			for curY in 64:
				if bf(3, curX, curY) >= 0:
					var tempdis := absi(curX - aimX) + absi(curY - aimY)
					if tempdis < mindis and tempdis >= KeepDis:
						mindis = tempdis
						Mx1 = curX
						My1 = curY
	return [Mx1, My1, aimX, aimY]
