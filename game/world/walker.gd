class_name Walker
extends RefCounted
## 主角行走（逐句搬自场景线 walk.js 的通用部分）：可走格、禁切角、洪泛寻路、拉直路径、键盘与点地移动。
## 剧情事件、开箱、对话不在这里：格子变化经 cell_changed 交给内核（kys-core）按原版规则判断。

const WALK_SPEED := 4.48
const RUN_SPEED := 7.60
const DIRS := [1, -1, 64, -64]

var _needs_check := false
var walkable: String:
	set(value):
		walkable = value
		_needs_check = true
var hero := {"x": 0.0, "z": 0.0, "run": false, "look": null, "running": false, "intent": null, "drive": null, "driveW": 0.0}
var trail := []
var _planned := []   # 剧情 walk_from_to 直接设置 trail，仍按原脚本演出
var goal = null
var axes := Vector2i.ZERO     # 键盘方向（右为 +x，下为 +z）
var stick := Vector2.ZERO     # 触屏摇杆的连续方向（同上屏幕方向，360°）；非零时代替 axes
var cross: Callable = func(_cell): return false   # 进新格时调用；返回 true 则停步（内核要处理事件）
var avoid: Callable = func(): return []   # 点击寻路尽量绕开的 HD 格号（游戏层给：生效的剧情踩格）；绕不开可穿过
var hard: Callable = func(): return []    # 点击寻路绝不经过的 HD 格号（游戏层给：出口、跳转）；只有终点本身放行

func _init(walk: String, entry: Array) -> void:
	walkable = walk
	hero.x = float(entry[0])
	hero.z = float(entry[1])

static func id(x: float, z: float) -> int:
	return roundi(x) + 64 * roundi(z)

func here() -> int:
	return id(hero.x, hero.z)

func walk_ok(i: int) -> bool:
	return i >= 0 and i < 4096 and walkable[i] == "1" and not _standing.has(i)

func legal(x: float, z: float) -> bool:
	return x >= -.5 and x < 63.5 and z >= -.5 and z < 63.5 and walk_ok(id(x, z))

func flood(i: int, block := {}) -> Dictionary:
	var par := PackedInt32Array()
	par.resize(4096)
	par.fill(-1)
	var q := [i]
	par[i] = i
	var a := 0
	while a < q.size():
		for k in DIRS:
			var j: int = q[a] + k
			if absi(q[a] % 64 - j % 64) <= 1 and walk_ok(j) and par[j] < 0 and not block.has(j):
				par[j] = q[a]
				q.append(j)
		a += 1
	return {"q": q, "parent": par}

## 身体在格内保留肩宽。可走格间始终留有中心线，单格门洞仍能通过。
## 偏在格子边缘的坐客还需按模型位置留出距离。只在事件同步时重建。
const BODY := .25
const CORNER := .23
const SEPARATION := .68
var _offset_people := PackedVector2Array()
var _stops := {}
var _standing := {}

## 有些场景把人画在通行格上。仅在仍能到达其余所有格、也能靠近每位人物时，
## 才让这批在场人物临时占位。不能把单格过道、剧情踩格或出口堵住。
func _reserve(cells: Dictionary) -> void:
	_standing = {}
	if cells.is_empty():
		return
	var wall := {}
	for c in hard.call():
		wall[c] = true
	var before := flood(here(), wall)
	_standing = cells
	var after := flood(here(), wall)
	for c in before.q:
		if after.parent[c] >= 0:
			continue
		if not cells.has(c):
			_standing = {}
			return
		var reachable := false
		for d in DIRS:
			if adjacent(c, c + d) and after.parent[c + d] >= 0:
				reachable = true
				break
		if not reachable:
			_standing = {}
			return

func set_people(positions: PackedVector2Array, standing := {}, anchors := {}) -> void:
	_needs_check = true
	_reserve(standing)
	_offset_people.clear()
	_stops.clear()
	for p in positions:
		var center := p.round()
		if legal(center.x, center.y):
			# 坐像可能前伸超过半格。以原有阻挡格为基准，在前排仍保留调查位。
			if not anchors.has(p) or p.distance_squared_to(anchors[p]) > 1.:
				continue
			center = anchors[p]
		if (p - center).length_squared() < .01:
			continue
		_offset_people.append(p)
		# 靠桌坐客有时只离相邻格中心半格。把落脚点往外挪，格号与交互朝向不变。
		for dir in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
			var shift := clampf((p - center).dot(dir) - .22, .0, .48)
			if shift <= 0. or (anchors.has(p) and (p - center).dot(dir) <= .5):
				continue
			# 正好跨两格的长凳，通道两端都要避开，避免中途切进椅背。
			for side in [-1, 0, 1]:
				var q: Vector2 = center + dir + dir.orthogonal() * side
				if absf((q - p).cross(dir)) > .56 or not legal(q.x, q.y):
					continue
				var c := id(q.x, q.y)
				var old := _stop(c)
				var next := Vector2(old[0], old[1])
				var back: Vector2 = q + dir
				var limit := .48 if anchors.has(p) and legal(back.x, back.y) else .23
				var remaining := minf(shift, limit) - (next - q).dot(dir)
				next += dir * maxf(remaining, .0)
				_stops[c] = [next.x, next.y]
	if _stops.has(here()):
		var pt: Array = _stops[here()]
		if not can(hero.x, hero.z, hero.x, hero.z):
			hero.x = pt[0]
			hero.z = pt[1]

func _stop(c: int) -> Array:
	return _stops.get(c, [float(c % 64), float(c >> 6)])

## 按行裁剪整段移动扫过的区域，避免抽样漏掉墙角。出口/剧情格只看脚下中心。
func _sweep(x: float, z: float, u: float, v: float, pad: float, block: Dictionary) -> bool:
	var r := .5 + pad
	var low := minf(z, v)
	var high := maxf(z, v)
	var slope := (u - x) / (v - z) if v != z else 0.
	for row in range(ceili(low - r), floori(high + r) + 1):
		var a := x if z == v else x + (maxf(low, row - r) - z) * slope
		var b := u if z == v else x + (minf(high, row + r) - z) * slope
		for col in range(ceili(minf(a, b) - r), floori(maxf(a, b) + r) + 1):
			if pad == 0.:
				if block.has(col + row * 64):
					return false
			elif not legal(col, row):
				# 圆形肩部在斜行时允许贴着墙角通过。按运动法向投影，排除方框多算的角。
				var dx := u - x
				var dz := v - z
				var normal := absf((col - x) * dz - (row - z) * dx)
				var shoulder := maxf(pad * maxf(absf(dx), absf(dz)), CORNER * sqrt(dx * dx + dz * dz))
				if normal > .5 * (absf(dx) + absf(dz)) + shoulder:
					continue
				# 读旧档、刚关门或剧情出生在门扇上，允许从已有接触中退出。
				var depth := maxf(absf(x - col), absf(z - row))
				var away_x := absf(x - col) == depth and (u - x) * (x - col) > 0.
				var away_z := absf(z - row) == depth and (v - z) * (z - row) > 0.
				if depth > r or (depth > 0. and not away_x and not away_z) or (x == u and z == v):
					return false
	return true

func can(x: float, z: float, u: float, v: float) -> bool:
	if not _sweep(x, z, u, v, BODY, {}):
		return false
	if not _offset_people.is_empty():
		var start := Vector2(x, z)
		var end := Vector2(u, v)
		for p in _offset_people:
			var closest := Geometry2D.get_closest_point_to_segment(p, start, end)
			if closest.distance_squared_to(p) < SEPARATION * SEPARATION:
				if start.distance_squared_to(p) >= end.distance_squared_to(p) or (end - start).dot(start - p) < 0.:
					return false
	return true

func _clear(x: float, z: float, u: float, v: float, block: Dictionary) -> bool:
	return block.is_empty() or _sweep(x, z, u, v, .0, block)

static func adjacent(a: int, b: int) -> bool:
	return b >= 0 and b < 4096 and absi(a % 64 - b % 64) + absi((a >> 6) - (b >> 6)) == 1

func near_cell(cell: int) -> bool:
	return adjacent(here(), cell)

## 点击寻路（点地面、点人物、带路、前往出口）：出口、跳转格（hard）始终当墙，只有点的就是它时放行（迁移线实走：退路穿过出口会被带出场景）；
## 剧情踩格（avoid）先当墙找路，能到同样近的终点就走这条，绕不开才穿过去。终点格本身、主角脚下那格不算。键盘、摇杆直走（move）不受影响。
## 原版没有点击寻路，踩不踩机关由玩家决定（测试线报告第 10.3 节：点人物先踩上伏击，原定对话没发生）。
func route(x: float, z: float, box_cell := -1) -> Array:
	var i := here()
	var j := id(x, z)
	## 出口、跳转格：任何路线里都当墙（一踩就离开场景），只有点的就是它时放行
	var wall := {}
	for c in hard.call():
		if c != i and c != j:
			wall[c] = true
	var block := wall.duplicate()
	for c in avoid.call():
		if c != i and c != j:
			block[c] = true
	if block.size() == wall.size():
		return _smooth(_plan(flood(i, wall), x, z, box_cell), i, x, z, box_cell, wall)
	var safe := _plan(flood(i, block), x, z, box_cell)
	if safe.end >= 0 and safe.best <= 1e-3:   ## 目标旁 / 点到的格本身绕开也能到：不用再算原路线
		return _smooth(safe, i, x, z, box_cell, block)
	var full := _plan(flood(i, wall), x, z, box_cell)   ## 退路：剧情踩格可以穿过，出口跳转仍当墙；到不了就停在最近可达点
	if full.end < 0:
		return []
	if safe.end >= 0 and safe.best <= full.best + 1e-3:
		return _smooth(safe, i, x, z, box_cell, block)
	return _smooth(full, i, x, z, box_cell, wall)

## 选终点：有目标格（人物、箱子）取它旁边第一个可达格；否则（或目标旁暂时到不了，如蜘蛛洞要先打掉拦路的蜘蛛）取离点击处最近的可达格
func _plan(f: Dictionary, x: float, z: float, box_cell: int) -> Dictionary:
	var best := INF
	var end := -1
	if box_cell >= 0:
		for c in f.q:
			if adjacent(c, box_cell):
				return {"f": f, "end": c, "best": 0.0}
	for c in f.q:
		var d := Vector2(c % 64 - x, (c >> 6) - z).length()
		if d < best:
			best = d
			end = c
	return {"f": f, "end": end, "best": best}

func _smooth(pl: Dictionary, i: int, x: float, z: float, box_cell: int, block: Dictionary) -> Array:
	var end: int = pl.end
	if end < 0:
		return []
	var par: PackedInt32Array = pl.f.parent
	var j := id(x, z)
	var steps := []
	if box_cell < 0 and j == end and legal(x, z) and can(x, z, x, z):
		steps.append([x, z])
	var c := end
	while c != i:
		steps.append(_stop(c))
		c = par[c]
	steps.append(_stop(i))
	var path := []
	var p := [hero.x, hero.z]
	while steps.size():
		var k := 0
		while k < steps.size() and not (can(p[0], p[1], steps[k][0], steps[k][1]) and _clear(p[0], p[1], steps[k][0], steps[k][1], block)):
			k += 1
		if k == steps.size():
			return []  # 无法安全抵达的边缘落点不能强行连线
		p = steps[k]
		path.append(p)
		steps.resize(k)
	return path

func cancel() -> void:
	goal = null
	trail = []

func go(x: float, z: float, box_cell := -1) -> void:
	hero.look = null
	trail = route(x, z, box_cell)
	_planned = trail
	_needs_check = false
	goal = box_cell if box_cell >= 0 else null

## angle：相机方位角（键盘方向随镜头转）；unlock(cell)：走到目标事件旁时调用
func move(dt: float, angle: float, unlock: Callable = func(_c): pass) -> void:
	var dx: float = stick.x if stick != Vector2.ZERO else float(axes.x)
	var dz: float = stick.y if stick != Vector2.ZERO else float(axes.y)
	var speed := RUN_SPEED if hero.running else WALK_SPEED
	var dw: float = hero.driveW if hero.drive != null else 0.0
	var vx := 0.0
	var vz := 0.0
	if dx or dz:
		var r := Vector2(dx, dz).length()
		vx = speed * (dx * cos(angle) + dz * sin(angle)) / r
		vz = speed * (-dx * sin(angle) + dz * cos(angle)) / r
		if dw:
			vx = vx * (1 - dw) + hero.drive[0] * dw
			vz = vz * (1 - dw) + hero.drive[1] * dw
		hero.intent = [(dx * cos(angle) + dz * sin(angle)) / r, (-dx * sin(angle) + dz * cos(angle)) / r]
	elif trail.size():
		var sx: float = trail[0][0] - hero.x
		var sz: float = trail[0][1] - hero.z
		var hh := Vector2(sx, sz).length()
		if hh > 1e-6:
			hero.intent = [sx / hh, sz / hh]
	else:
		hero.intent = null
	var t: float
	if dx or dz:
		t = dt * Vector2(vx, vz).length()
	elif dw:
		t = dt * (speed * (1 - dw) + Vector2(hero.drive[0], hero.drive[1]).length() * dw)
	else:
		t = dt * speed
	var dist := 0.0
	while t > 1e-6:
		var ppx: float = hero.x
		var ppz: float = hero.z
		var d := minf(.057, t)
		if dx or dz:
			hero.look = null
			var v := Vector2(vx, vz).length()
			if v == 0:
				v = 1
			var X := d * vx / v
			var Z := d * vz / v
			for ab in [[X, Z], [X, 0.0], [0.0, Z]]:
				if absf(ab[0]) + absf(ab[1]) > 1e-6 and can(hero.x, hero.z, hero.x + ab[0], hero.z + ab[1]):
					hero.x += ab[0]
					hero.z += ab[1]
					break
		elif trail.size():
			var u: float = trail[0][0]
			var w: float = trail[0][1]
			# 踩格事件可能改变后方的门或人物，不能再沿旧路径穿过去。
			if _needs_check and is_same(trail, _planned):
				_needs_check = false
				var prev := [hero.x, hero.z]
				for point in trail:
					if not can(prev[0], prev[1], point[0], point[1]):
						cancel()
						hero.intent = null
						return
					prev = point
			var sx: float = u - hero.x
			var sz: float = w - hero.z
			var hh := Vector2(sx, sz).length()
			d = minf(hh, d)
			if hh <= d:
				hero.x = u
				hero.z = w
				trail.pop_front()
			else:
				hero.x += sx * d / hh
				hero.z += sz * d / hh
		else:
			break
		dist += Vector2(hero.x - ppx, hero.z - ppz).length()
		t -= d
		if id(ppx, ppz) != here() and cross.call(here()):
			hero.run = false
			hero.intent = null
			return
	hero.run = dist > 1e-8 or (dw > 0 and (dx or dz or trail.size() > 0))
	if goal != null and not trail.size():
		var b: int = goal
		goal = null
		if near_cell(b):
			unlock.call(b)
