## 大地图与场景内行走、入口、出口、跳转、踩格与调查触发、点地寻路、开局。
## 真值：kys-pascal bin-pas/kys_main.pas 的 Walk / CanWalk / CheckEntrance / CheckCanEnter / WalkInScene /
## CanWalkInScene / CheckEvent1 / CheckEvent3 / FindWay / Moveman / Start / InitialRole。
##
## 原文是「轮询输入的主循环」。这里把一次输入拆成一次调用，由表现层按玩家操作调：
##   key(face)  走一步（方向键按下一次；0 上=x-1，1 右=y+1，2 左=y-1，3 下=x+1，与原文 MFace/SFace 相同）
##   action()   调查面前的事件格（回车/空格）
##   find_path(x, y)  点地行走：返回从当前位置到目标的格子序列（原文 FindWay + Moveman），表现层逐格调 walk_to_next()
## 持续按住方向键时原文第 2–4 帧不走（起步延迟），那是手感，由表现层决定多久调一次 key()。
## 场景贴图动画（事件格 CurrentPic 每 200 毫秒 +2）由表现层每 200 毫秒调一次 scene_anim_tick()。
##
## 发给表现层的请求（除 KysEvent 已有的外）：
##   {type:"enter_scene", scene}      进入场景（表现层加载该场景的 HD-2D 场景、播入场音乐、显示场景名）
##   {type:"leave_scene", scene}      离开场景回大地图（播出场音乐）
##   {type:"autosave"}                原文进场景时自动存到第 11 槽（SaveR(11)）；由游戏决定存到哪
##   {type:"roll_attributes"}         开局掷属性：返回 true = 接受，false = 重掷
class_name KysMap
extends RefCounted

const MAP := 480
## 以下由内容包的 kysmod.ini 设定（KysCore._load_static）；初值 = kys-pascal 缺省
static var BEGIN_SCENE := 70
static var BEGIN_EVENT := 691
static var BEGIN_SX := 20
static var BEGIN_SY := 19

## 大地图（resource/*.002）。原文 Buildx 读的是 buildy.002、Buildy 读 buildx.002，照原文
static var Earth := PackedInt32Array()
static var Surface := PackedInt32Array()
static var Building := PackedInt32Array()
static var Buildx := PackedInt32Array()
static var Buildy := PackedInt32Array()

var save: KysSave
var event: KysEvent
var presenter
var Entrance := PackedInt32Array()  ## [x*480+y] -> 场景号，-1 = 不是入口（原文 LoadR 按场景表重建）
var path_x := PackedInt32Array()     ## 点地行走路线（原文 linex/liney，下标 0 是终点）
var path_y := PackedInt32Array()
var path_step := -1                  ## 原文 nowstep
var path_goto := -1                  ## 原文 gotoEntrance / gotoevent：走到后转向的朝向
var Cx := 0
var Cy := 0


static func load_static(dir: String) -> void:
	Earth = _read16(dir + "/earth.002")
	Surface = _read16(dir + "/surface.002")
	Building = _read16(dir + "/building.002")
	Buildx = _read16(dir + "/buildy.002")
	Buildy = _read16(dir + "/buildx.002")


static func _read16(path: String) -> PackedInt32Array:
	var b := FileAccess.get_file_as_bytes(path)
	var a := PackedInt32Array()
	a.resize(b.size() / 2)
	for k in a.size():
		a[k] = b.decode_s16(k * 2)
	return a


func _init(p_save: KysSave, p_event: KysEvent, p_presenter) -> void:
	save = p_save
	event = p_event
	presenter = p_presenter
	rebuild_entrance()


func _ui(req: Dictionary):
	if presenter == null:
		return null
	return await presenter.request(req)


## LoadR：按场景表登记大地图入口
func rebuild_entrance() -> void:
	Entrance.resize(MAP * MAP)
	Entrance.fill(-1)
	for i in save.Rscene.size():
		var sc: KysRecords.Scene = save.Rscene[i]
		if sc.MainEntranceX1 >= 0 and sc.MainEntranceX1 < MAP and sc.MainEntranceY1 >= 0 and sc.MainEntranceY1 < MAP:
			Entrance[sc.MainEntranceX1 * MAP + sc.MainEntranceY1] = i
		if sc.MainEntranceX2 >= 0 and sc.MainEntranceX2 < MAP and sc.MainEntranceY2 >= 0 and sc.MainEntranceY2 < MAP:
			Entrance[sc.MainEntranceX2 * MAP + sc.MainEntranceY2] = i


static func _m(a: PackedInt32Array, x: int, y: int) -> int:
	if x < 0 or x >= MAP or y < 0 or y >= MAP:
		return 0
	return a[x * MAP + y]


static func _face_step(face: int) -> Vector2i:
	match face:
		0: return Vector2i(-1, 0)
		1: return Vector2i(0, 1)
		2: return Vector2i(0, -1)
		3: return Vector2i(1, 0)
	return Vector2i.ZERO


# ---------------------------------------------------------------- 大地图
## CanWalk：能否走到大地图 (x, y)；顺带按地面决定是否乘船（原文对目标格设 InShip，走不走得过去都设）
func CanWalk(x: int, y: int) -> bool:
	save.InShip = int(water_tile(_m(Earth, x, y)))
	return can_step_on(x, y)


## Read-only terrain checks for long-distance previews. CanWalk retains its DOS side effect.
static func water_tile(e: int) -> bool:
	return (e >= 358 and e <= 362) or (e >= 506 and e <= 670) or (e >= 1016 and e <= 1022)


static func can_step_on(x: int, y: int) -> bool:
	if x <= 0 or x >= MAP - 1 or y <= 0 or y >= MAP - 1:
		return false
	var i := x * MAP + y
	var e := Earth[i]
	return Buildx[i] == 0 and e != 838 and (e < 612 or e > 670)


func CheckCanEnter(snum: int) -> bool:
	var sc: KysRecords.Scene = save.Rscene[snum]
	var r := sc.EnCondition == 0
	if sc.EnCondition == 2:  ## 队中有人轻功超过 70
		for i in 6:
			if save.TeamList[i] >= 0 and save.Rrole[save.TeamList[i]].Speed > 70:
				r = true
	return r


## CheckEntrance：面前是入口且满足条件则进入场景
func CheckEntrance() -> bool:
	var d := _face_step(save.MFace)
	var x := save.Mx + d.x
	var y := save.My + d.y
	var snum := _m(Entrance, x, y) if x >= 0 and y >= 0 else -1
	if snum < 0:
		return false
	if not CheckCanEnter(snum):
		return false
	await event.darkScene()
	save.CurScene = snum
	event.SFace = save.MFace
	save.MFace = 3 - save.MFace
	save.Sx = save.Rscene[snum].EntranceX
	save.Sy = save.Rscene[snum].EntranceY
	await _ui({"type": "autosave"})
	await _scene_begin(0)
	return true


# ---------------------------------------------------------------- 场景
func CanWalkInScene(x: int, y: int) -> bool:
	var s := save.CurScene
	if s < 0 or x < 0 or y < 0:
		return false
	var r := save.sdata(s, 1, x, y) == 0
	var e := save.sdata(s, 3, x, y)
	if e >= 0 and r and save.ddata(s, e, 0) == 1:
		r = false
	var g := save.sdata(s, 0, x, y)
	if (g >= 358 and g <= 362) or g == 522 or g == 1022 or (g >= 1324 and g <= 1330) or g == 1348:
		r = false
	return r


## 寻路用：两格高度差不超过 10
func CanWalkInScene2(x1: int, y1: int, x: int, y: int) -> bool:
	return absi(save.sdata(save.CurScene, 4, x, y) - save.sdata(save.CurScene, 4, x1, y1)) <= 10 and CanWalkInScene(x, y)


## CheckEvent1：调查面前的事件格（事件第 2 项 = 「调查」事件号）
func CheckEvent1() -> bool:
	var d := _face_step(event.SFace)
	var x := save.Sx + d.x
	var y := save.Sy + d.y
	var r := false
	var e := save.sdata(save.CurScene, 3, x, y)
	if e >= 0:
		save.CurEvent = e
		var ev1 := save.ddata(save.CurScene, e, 2)
		if ev1 >= 0:
			Cx = save.Sx
			Cy = save.Sy
			await event.callEvent(ev1)
			r = true
	save.CurEvent = -1
	return r


## CheckEvent3：踩到的事件格（事件第 4 项 = 「踩上」事件号，须 > 0）；返回是否执行了事件
func CheckEvent3() -> bool:
	var e := save.sdata(save.CurScene, 3, save.Sx, save.Sy)
	if e >= 0 and save.ddata(save.CurScene, e, 4) > 0:
		save.CurEvent = e
		Cx = save.Sx
		Cy = save.Sy
		var script_id := save.ddata(save.CurScene, e, 4)
		await event.callEvent(script_id)
		if KysFix.on and KysEvent.MOD_VERSION == 0 and save.CurScene == 77 and script_id == 566:
			# F14：566 自行清除脚下的触发号，另外两条路也不再提示。
			for slot in POND_LANDINGS:
				if save.ddata(77, slot, 4) == 566:
					save.set_ddata(77, slot, 4, -1)
		save.CurEvent = -1
		return true
	return false


## F14：万鳄岛东岸三处石路入口，HD 坐标 x=38，表中为闲置事件号 → z。
const POND_LANDINGS := {15: 26, 16: 30, 17: 34}


func restore_original_events() -> void:
	if not KysFix.on or KysEvent.MOD_VERSION != 0:
		return
	match save.CurScene:
		39:
			# F13：363 解谜后清掉迎客使和石壁前的读者。以此兼容旧档和已放书的进度。
			# 只接续白万剑原来的 341，绝不覆盖 345 战后留下的 346。
			if save.ddata(39, 9, 2) == 341 and save.ddata(74, 0, 2) == -1 and save.ddata(74, 7, 2) == -1:
				save.set_ddata(39, 9, 2, 345)
		77:
			# F14：初始空槽为 0，看过后为 -1，随原有 S/D 存档保存。
			for slot in POND_LANDINGS:
				var z: int = POND_LANDINGS[slot]
				if save.ddata(77, slot, 4) != 0 or save.sdata(77, 3, z, 38) != -1:
					continue
				# 先定位空槽，避免 modifyEvent 清除默认旧坐标 (0,0) 的事件。
				save.set_ddata(77, slot, 9, 38)
				save.set_ddata(77, slot, 10, z)
				event.modifyEvent(77, slot, 0, 0, -1, -1, 566, -1, -1, -1, 0, 38, z)


## WalkInScene 进入部分；open = 1 为新游戏开场（主角放到初始坐标并执行开场事件）
func _scene_begin(open: int) -> void:
	save.Where = 1
	save.CurEvent = -1
	var s := save.CurScene
	restore_original_events()
	for i in 200:
		var a6 := save.ddata(s, i, 6)
		var a7 := save.ddata(s, i, 7)
		if a7 < a6:
			save.set_ddata(s, i, 5, a7 + save.ddata(s, i, 8) * 2 % (a6 - a7 + 2))
	if open == 1:
		save.Sx = BEGIN_SX
		save.Sy = BEGIN_SY
		Cx = save.Sx
		Cy = save.Sy
		event.SceneRolePic = 3445
		save.CurEvent = BEGIN_EVENT
		await event.callEvent(BEGIN_EVENT)
		save.CurEvent = -1
	await _ui({"type": "enter_scene", "scene": save.CurScene})
	await CheckEvent3()
	await _scene_loop_top()


## WalkInScene 每轮开头：越界夹紧、出口、跳转；离开循环时黑屏并播出场音乐
func _scene_loop_top() -> void:
	while true:
		if save.Where != 1:
			await _scene_leave()
			return
		save.Sx = clampi(save.Sx, 0, 63)
		save.Sy = clampi(save.Sy, 0, 63)
		var sc: KysRecords.Scene = save.Rscene[save.CurScene]
		for k in 3:
			if save.Sx == sc.ExitX[k] and save.Sy == sc.ExitY[k]:
				save.Where = 0
				await _scene_leave()
				return
		if save.Sx == sc.JumpX1 and save.Sy == sc.JumpY1 and sc.JumpScene >= 0:
			await event.darkScene()
			var pre := save.CurScene
			save.CurScene = sc.JumpScene
			if save.Rscene[pre].MainEntranceX1 != 0:
				save.Sx = save.Rscene[save.CurScene].EntranceX
				save.Sy = save.Rscene[save.CurScene].EntranceY
			else:
				save.Sx = save.Rscene[save.CurScene].JumpX2
				save.Sy = save.Rscene[save.CurScene].JumpY2
			path_step = -1
			await _ui({"type": "enter_scene", "scene": save.CurScene})
			await CheckEvent3()
			continue  ## 原文跳转后本轮继续处理输入；新场景的出口检查在下一轮开头，与这里再查一遍等价
		return


func _scene_leave() -> void:
	path_step = -1
	await event.darkScene()
	await _ui({"type": "leave_scene", "scene": save.CurScene})


## 场景贴图动画一拍（原文 200 毫秒一次）
func scene_anim_tick() -> void:
	if save.Where != 1:
		return
	var s := save.CurScene
	for i in 200:
		var a6 := save.ddata(s, i, 6)
		var a7 := save.ddata(s, i, 7)
		if a7 < a6:
			var p := save.ddata(s, i, 5) + 2
			if p > a6:
				p = a7
			save.set_ddata(s, i, 5, p)


# ---------------------------------------------------------------- 输入
## 方向键走一步
func key(face: int) -> void:
	path_step = -1
	if save.Where == 0:
		save.MFace = face
		var d := _face_step(face)
		if CanWalk(save.Mx + d.x, save.My + d.y):
			save.Mx += d.x
			save.My += d.y
		await CheckEntrance()
	elif save.Where == 1:
		event.SFace = face
		var d := _face_step(face)
		if CanWalkInScene(save.Sx + d.x, save.Sy + d.y):
			save.Sx += d.x
			save.Sy += d.y
		await CheckEvent3()
		await _scene_loop_top()


## 调查面前（场景内）
func action() -> bool:
	if save.Where != 1:
		return false
	var r := await CheckEvent1()
	await _scene_loop_top()
	return r


# ---------------------------------------------------------------- 连续行走的表现层（HD 场景）
## HD 场景里主角连续移动、可斜走，不按格子一步一步走。主角每进一个新格，表现层调一次这里，
## 内核按原文的「走一步之后」处理：踩格事件、出口、跳转。返回 true = 有事发生（执行了事件、离开或换了场景），表现层应停步。
func enter_cell(sx: int, sy: int, face: int) -> bool:
	if save.Where != 1:
		return false
	var scene0 := save.CurScene
	save.Sx = sx
	save.Sy = sy
	event.SFace = face
	var ran := await CheckEvent3()
	await _scene_loop_top()
	return ran or save.Where != 1 or save.CurScene != scene0


## 同步预判：主角进入 (sx, sy) 后内核会不会有事（踩格事件、出口、跳转）。表现层的行走回调不能等待，先用它决定要不要停步
func would_trigger(sx: int, sy: int) -> bool:
	if save.Where != 1 or sx < 0 or sy < 0 or sx > 63 or sy > 63:
		return false
	var e := save.sdata(save.CurScene, 3, sx, sy)
	if e >= 0 and save.ddata(save.CurScene, e, 4) > 0:
		return true
	var sc: KysRecords.Scene = save.Rscene[save.CurScene]
	for k in 3:
		if sx == sc.ExitX[k] and sy == sc.ExitY[k]:
			return true
	return sx == sc.JumpX1 and sy == sc.JumpY1 and sc.JumpScene >= 0


## 调查：面向 face 调查面前一格（原文回车键）
func investigate(face: int) -> bool:
	if save.Where != 1:
		return false
	event.SFace = face
	return await action()


## 调试：直接进入某场景的入口（跳过大地图），与原文「从大地图入口进场景」的后半段相同
func debug_enter_scene(snum: int) -> void:
	save.CurScene = snum
	save.Sx = save.Rscene[snum].EntranceX
	save.Sy = save.Rscene[snum].EntranceY
	await _scene_begin(0)


# ---------------------------------------------------------------- 点地行走
## FindWay：从 (x1, y1) 广度优先，返回 PathCost（-1 = 走不到）
func FindWay(x1: int, y1: int) -> PackedInt32Array:
	var size := MAP if save.Where == 0 else 64
	var cost := PackedInt32Array()
	cost.resize(size * size)
	cost.fill(-1)
	var Xinc := [0, 0, 1, -1, 0]
	var Yinc := [0, -1, 0, 0, 1]
	var xl := PackedInt32Array([x1])
	var yl := PackedInt32Array([y1])
	var sl := PackedInt32Array([0])
	cost[x1 * size + y1] = 0
	var cur := 0
	var bg := [0, 0, 0, 0, 0]
	while cur < xl.size():
		var cx: int = xl[cur]
		var cy: int = yl[cur]
		var cs: int = sl[cur]
		for i in range(1, 5):
			var nx: int = cx + Xinc[i]
			var ny: int = cy + Yinc[i]
			if save.Where == 1:
				if nx < 0 or nx > 63 or ny < 0 or ny > 63:
					bg[i] = 3
				elif cost[nx * size + ny] >= 0:
					bg[i] = 2
				elif not CanWalkInScene2(cx, cy, nx, ny):
					bg[i] = 1
				else:
					bg[i] = 0
			else:
				bg[i] = _map_grid(nx, ny, cost)
		for i in range(1, 5):
			if bg[i] == 0 or bg[i] == 4 or bg[i] == 5 or bg[i] == 7:
				var nx: int = cx + Xinc[i]
				var ny: int = cy + Yinc[i]
				xl.append(nx)
				yl.append(ny)
				sl.append(cs + 1)
				cost[nx * size + ny] = cs + 1
				if xl.size() > 4096:
					return cost
		cur += 1
		if save.Where == 0 and cx - save.Mx > 22 and cy - save.My > 22:
			break
	return cost


func _map_grid(nx: int, ny: int, cost: PackedInt32Array) -> int:
	if nx < 0 or nx > MAP - 1 or ny < 0 or ny > MAP - 1:
		return 3
	if Entrance[nx * MAP + ny] >= 0:
		return 6
	if cost[nx * MAP + ny] >= 0:
		return 2
	if Buildx[nx * MAP + ny] > 0:
		return 1
	var sf := Surface[nx * MAP + ny]
	if sf >= 1692 and sf <= 1700:
		return 1
	var e := Earth[nx * MAP + ny]
	if e == 838 or (e >= 612 and e <= 670):
		return 1
	if (e >= 358 and e <= 362) or (e >= 506 and e <= 670) or (e >= 1016 and e <= 1022):
		if nx == save.ShipY and ny == save.ShipX:
			return 4
		var h := sf / 2
		if (h >= 863 and h <= 872) or (h >= 852 and h <= 854) or (h >= 858 and h <= 860):
			return 0
		return 5
	return 0


## Moveman：由 PathCost 回溯路线（下标 0 = 终点）
func Moveman(cost: PackedInt32Array, x2: int, y2: int) -> void:
	var size := MAP if save.Where == 0 else 64
	var n := cost[x2 * size + y2]
	path_x.resize(maxi(n + 1, 1))
	path_y.resize(maxi(n + 1, 1))
	if n > 0:
		var Xinc := [0, 0, 1, -1, 0]
		var Yinc := [0, -1, 0, 0, 1]
		path_x[0] = x2
		path_y[0] = y2
		for a in range(1, n + 1):
			for i in range(1, 5):
				var tx: int = path_x[a - 1] + Xinc[i]
				var ty: int = path_y[a - 1] + Yinc[i]
				if tx >= 0 and ty >= 0 and tx < size and ty < size and cost[tx * size + ty] == cost[path_x[a - 1] * size + path_y[a - 1]] - 1:
					path_x[a] = tx
					path_y[a] = ty
					break


## 点地：设好路线（原文鼠标左键）。点到入口/事件格时走到旁边最近的格子，到达后转向它
func find_path(ax: int, ay: int) -> int:
	path_goto = -1
	if save.Where == 0:
		var cost := FindWay(save.Mx, save.My)
		if _m(Buildy, ax, ay) > 0 and _m(Entrance, ax, ay) < 0:
			var bx := _m(Buildx, ax, ay)
			var by := _m(Buildy, ax, ay)
			ax = bx
			ay = by
			for i1 in range(ax - 3, ax + 1):
				for i2 in range(ay - 3, ay + 1):
					if i1 >= 0 and i2 >= 0 and _m(Entrance, i1, i2) >= 0 and _m(Buildx, i1, i2) == ax and _m(Buildy, i1, i2) == ay:
						ax = i1
						ay = i2
						break
		if _m(Entrance, ax, ay) >= 0:
			ax = _goto_neighbor(cost, ax, ay, MAP)
			ay = _goto_y
		cost = FindWay(save.Mx, save.My)
		Moveman(cost, ax, ay)
		path_step = cost[ax * MAP + ay] - 1 if ax >= 0 and ay >= 0 and ax < MAP and ay < MAP else -1
	elif save.Where == 1:
		if ax < 0 or ax > 63 or ay < 0 or ay > 63:
			return -1
		var cost := FindWay(save.Sx, save.Sy)
		if save.sdata(save.CurScene, 3, ax, ay) >= 0:
			if absi(ax - save.Sx) + absi(ay - save.Sy) == 1:
				if ax < save.Sx: event.SFace = 0
				if ax > save.Sx: event.SFace = 3
				if ay < save.Sy: event.SFace = 2
				if ay > save.Sy: event.SFace = 1
				await CheckEvent1()
				path_step = -1
				await _scene_loop_top()
				return path_step
			elif not CanWalkInScene(ax, ay):
				ax = _goto_neighbor(cost, ax, ay, 64)
				ay = _goto_y
		Moveman(cost, ax, ay)
		path_step = cost[ax * 64 + ay] - 1
	return path_step


var _goto_y := 0


func _goto_neighbor(cost: PackedInt32Array, ax: int, ay: int, size: int) -> int:
	var minstep := 4096
	for i in 4:
		var d := _face_step(i)
		var x1 := ax + d.x
		var y1 := ay + d.y
		if x1 < 0 or y1 < 0 or x1 >= size or y1 >= size:
			continue
		var st := cost[x1 * size + y1]
		if st >= 0 and minstep > st:
			path_goto = i
			minstep = st
	_goto_y = ay
	if path_goto >= 0:
		var d := _face_step(path_goto)
		_goto_y = ay + d.y
		var gx := ax + d.x
		path_goto = 3 - path_goto
		return gx
	return ax


## 点地行走前进一格（原文 walking = 2 的一轮）；返回 false = 已走完或被挡
func walk_to_next() -> bool:
	if save.Where == 0:
		if path_step < 0:  ## 原文走完后本轮仍照常检查入口
			if path_goto >= 0:
				save.MFace = path_goto
				path_goto = -1
			await CheckEntrance()
			return false
		var nx := path_x[path_step]
		var ny := path_y[path_step]
		if KysBattle.sgn(nx - save.Mx) < 0:
			save.MFace = 0
		elif KysBattle.sgn(nx - save.Mx) > 0:
			save.MFace = 3
		elif KysBattle.sgn(ny - save.My) > 0:
			save.MFace = 1
		else:
			save.MFace = 2
		var ok := absi(save.Mx - nx) + absi(save.My - ny) == 1 and CanWalk(nx, ny)
		if ok:
			save.Mx = nx
			save.My = ny
		path_step -= 1
		await CheckEntrance()
		return ok
	elif save.Where == 1:
		if path_step < 0:  ## 原文走完后本轮仍照常检查踩格事件
			if path_goto >= 0:
				event.SFace = path_goto
				path_goto = -1
				await CheckEvent1()
			await CheckEvent3()
			await _scene_loop_top()
			return false
		var nx := path_x[path_step]
		var ny := path_y[path_step]
		if KysBattle.sgn(ny - save.Sy) < 0:
			event.SFace = 2
		elif KysBattle.sgn(ny - save.Sy) > 0:
			event.SFace = 1
		elif KysBattle.sgn(nx - save.Sx) > 0:
			event.SFace = 3
		else:
			event.SFace = 0
		var ok := absi(save.Sx - nx) + absi(save.Sy - ny) == 1
		if ok:
			save.Sx = nx
			save.Sy = ny
		path_step -= 1
		await CheckEvent3()
		await _scene_loop_top()
		return ok
	return false


# ---------------------------------------------------------------- 开局与读档
## 新游戏（原文 Start 菜单 0 → InitialRole → WalkInScene(1)）：读初始存档、掷属性（表现层可重掷）、进初始场景执行开场事件。
## 取名在表现层做：DOS 存档的名字是 Big5 字节，内核不改名字字段（见规则文档）。
func new_game(data_dir: String) -> void:
	save.load_files(data_dir, 0)
	rebuild_entrance()
	save.Where = 3
	while true:
		roll_attributes()
		var ok = await _ui({"type": "roll_attributes"})
		if ok == null or ok:
			break
	save.CurScene = BEGIN_SCENE
	save.CurEvent = -1
	await _scene_begin(1)


## InitialRole 的掷属性（MODVersion 0 的原版部分）
func roll_attributes() -> void:
	var r: KysRecords.Role = save.Rrole[0]
	r.MaxHP = 25 + KysRand.random(26)
	r.CurrentHP = r.MaxHP
	r.MaxMP = 25 + KysRand.random(26)
	r.CurrentMP = r.MaxMP
	r.MPType = KysRand.random(2)
	r.IncLife = 1 + KysRand.random(10)
	r.Attack = 25 + KysRand.random(6)
	r.Speed = 25 + KysRand.random(6)
	r.Defence = 25 + KysRand.random(6)
	r.Medcine = 25 + KysRand.random(6)
	r.UsePoi = 25 + KysRand.random(6)
	r.MedPoi = 25 + KysRand.random(6)
	r.Fist = 25 + KysRand.random(6)
	r.Sword = 25 + KysRand.random(6)
	r.Knife = 25 + KysRand.random(6)
	r.Unusual = 25 + KysRand.random(6)
	r.HidWeapon = 25 + KysRand.random(6)
	r.Aptitude = 1 + KysRand.random(100)


## 读档后进入（原文 Start 菜单 1：在场景内则先 WalkInScene(0)）
func after_load() -> void:
	# KysFix F15：进场及自动存档前补学，仅修改已装备且未学会的秘籍。
	for book in KysMenu.STARTERS:
		KysMenu.learn_starter(event, book)
	rebuild_entrance()
	save.CurEvent = -1
	if save.Where == 1:
		await _scene_begin(0)
