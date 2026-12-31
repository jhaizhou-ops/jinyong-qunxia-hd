extends RefCounted
## 任务指引的界面部分，挂在场景界面（play/inn）上：行囊「札記」页、舆图标点与开关、场景目标格光圈。
## 开关关闭时：行囊不出「札記」标签、舆图不标点、场景不放光圈，只留舆图上的「指引」开关按钮。
## 这里的函数都以场景界面实例 ui 为参数，调用它现成的绘制方法，inn 里只插调用点。

const Guide := preload("res://play/quest/guide.gd")
const RING_SHADER := preload("res://play/quest/ring.gdshader")
const RING_SIZE := 1.7
const JADE_MARK := Color("8fd3b9")
const Binding := preload("res://play/folio/binding.gd")
const GOLD := Binding.GOLD
const IVORY := Binding.PAPER
const CELADON := Binding.JADE
const MUTE := Binding.MIST
const INK := Binding.INK


static func on() -> bool:
	return Guide.enabled()


static func now(ui) -> Dictionary:
	return Guide.current(ui.game.pack, ui.s) if on() else {}


const FULL_HINT := "（隊伍已滿，需先讓一位同伴暫別）"


static func step_text(g: Dictionary) -> String:
	return str(g.text) + (FULL_HINT if g.get("team_full", false) else "")


static func where_name(ui, g: Dictionary) -> String:
	if g.get("scene", -1) < 0:
		return "江湖各處"
	var n: String = ui.names.scene[g.scene]
	if g.map_scene != g.scene and g.map_scene >= 0:
		n += "（由%s進入）" % ui.names.scene[g.map_scene]
	return n


# ———————————————— 開關（輿圖按鈕列的第五顆） ————————————————
static func toggle(ui) -> void:
	var v := not on()
	var ok := Guide.set_enabled(v)
	ui.cue("set")
	if v:
		map_prepared(ui)
		ui.tip("已開啟任務指引" if ok else "已開啟任務指引（未能記住，下次需重開）")
	else:
		ui.tip("已關閉任務指引")
	if ui.kind == 5 and not v:
		ui.kind = 3


## 舆图打开时：指引开启且目标可去，就先选中目标（「前往」一下即走）
static func map_prepared(ui) -> void:
	var g := now(ui)
	if g.is_empty() or not g.map_scene in ui.points:
		return
	ui.location = g.map_scene
	ui.listing = maxi(0, ui.points.find(g.map_scene) / 5)
	var limit: Vector2 = Vector2.ONE * (.5 / ui.zoom)   ## 不调 pan：舆图首次绘制前 map_box 尺寸为 0
	ui.center_uv = ui.uv(g.map_scene).clamp(limit, Vector2.ONE - limit)


## 舆图上的目标标记（在地名标签之前画，标签照常可点选）
static func paint_map_mark(ui) -> int:
	var g := now(ui)
	if g.is_empty() or not g.map_scene in ui.points:
		return -1
	var pos: Vector2 = ui.map_xy(ui.uv(g.map_scene))
	if not ui.map_box.grow(-5).has_point(pos):
		return g.map_scene
	var t := Time.get_ticks_msec() * .001
	var r := 15. + 2.5 * sin(t * 2.4)
	ui.draw_arc(pos, r, 0, TAU, 40, INK, 5, true)
	ui.draw_arc(pos, r, 0, TAU, 40, JADE_MARK, 2.4, true)
	for k in 4:
		var a := PI * .5 * k + PI * .25
		var d := Vector2(cos(a), sin(a))
		ui.draw_line(pos + d * (r + 3), pos + d * (r + 10), JADE_MARK, 2.2, true)
	return g.map_scene


## 宽屏：替换说明区两行提示；竖屏：替换「地貌」那一行。返回 true 表示已画（调用方不再画原行）
static func paint_map_note(ui, x: float, y: float, w: float, tall: bool) -> bool:
	var g := now(ui)
	if g.is_empty():
		return false
	var head := "指引　" + where_name(ui, g)
	var more: String = ui.route_summary() if ui.world else step_text(g)   ## 大地图上保留路程说明，场景里给这一步的札记
	ui.txt(head, x, y, 23, JADE_MARK, w)
	if tall:
		var lines: Array = ui.wrap_lines(more, w, 22)
		for i in mini(3, lines.size()):
			ui.txt(lines[i], x, y + 42 + i * 34, 22, MUTE, w)
	else:
		var lines: Array = ui.wrap_lines(more, w, 19)
		for i in mini(2, lines.size()):
			ui.txt(lines[i], x, y + 30 + i * 25, 19, MUTE, w)   ## 两行都要在按钮列之上
	return true


# ———————————————— 行囊「札記」 ————————————————
static func tab_count() -> int:
	return 6 if on() else 5


static func paint_journal(ui) -> void:
	var g := now(ui)
	var W: float = ui.W
	var H: float = ui.H
	var x := 64.
	var w := W - 128.
	var y := 236. if not ui.tall else 238.
	if g.is_empty():
		ui.mid("眼下沒有主線指引", 50, H * .45, W - 100, 28, MUTE)
		return
	ui.txt("眼下", x, y, 22, CELADON)
	ui.txt(g.chain, x + 74, y, 34, GOLD, w - 74)
	y += 62
	var fs := 31 if not ui.tall else 30
	for l in ui.wrap_lines(step_text(g), w, fs):
		ui.txt(l, x, y, fs, IVORY, w)
		y += fs + 17
	y += 4
	ui.txt("去處　" + where_name(ui, g), x, y, 24, CELADON, w)
	y += 46
	ui.line(x, y, w)
	y += 40
	var data := Guide.data(ui.game.pack)
	var label_y := y
	if g.total > 0:
		ui.txt("%s　%d / %d" % [g.label, g.books, g.total], x, y, 26, GOLD)
		y += 50
		var per := 7 if not ui.tall else 4
		var cw := w / per
		var i := 0
		for b in data.get("books", []):
			var got := Guide._item(ui.s, int(b.item)) or Guide._c(b.placed, ui.s, data)
			var cx := x + (i % per) * cw
			var cy := y + (i / per) * 46
			var col: Color = GOLD if got else Color(MUTE, .55)
			ui.draw_rect(Rect2(cx + 2, cy - 4, 8, 8), col)
			ui.txt(str(b.name), cx + 18, cy, 22, col, cw - 22)
			i += 1
	var same: bool = not ui.world and (g.scene == ui.place or _parent(ui, g))
	if same or g.map_scene >= 0:
		## 宽屏放在「天書」那一行右侧（底部会压住天书第二行）；竖屏放底部
		var by: float = H - 128 if ui.tall else label_y - 44
		ui.btn("questGo", "帶我過去" if same else "輿圖指路", W - 52 - 250, by, 250, 84, 2)


static func journal_go(ui) -> void:
	var g := now(ui)
	if g.is_empty():
		return
	if not ui.world and (g.scene == ui.place or _parent(ui, g)):
		ui.go("hud")
		lead(ui, g)
		return
	ui.prepare_map()
	ui.go("map")


## 带路：目标是人物 / 可调查之物就走到旁边自动调查（同点人物）；踩格事件就走上去
static func lead(ui, g: Dictionary) -> void:
	var best := -1
	var best_d := INF
	var h = ui.v.walker.hero
	for c in (hop(ui, _cells(ui, g.events)) if g.scene == ui.place else _via_cells(ui, g)):
		var d := Vector2(c % 64, c / 64).distance_to(Vector2(h.x, h.z))
		if d < best_d:
			best_d = d
			best = c
	if best < 0:
		ui.tip("目標尚未現身，四處走走看")
		return
	var e: int = ui.s.sdata(ui.place, 3, best / 64, best % 64)
	if ui.enabled(e) and not _open_jump(ui, best):
		ui.approach(e)
	else:
		ui.v.focus = null
		ui.v.walk_to(float(best % 64), float(best / 64))


## 点在光圈上：按指引带路（目标是人物 / 可调查之物就走到旁边调查，踩格就走上去）
static func ring_tap(ui, pos: Vector2) -> bool:
	var st: Dictionary = ui.get_meta("qring", {})
	if st.is_empty() or st.nodes.is_empty():
		return false
	var radius: float = clampf(ui.W / ui.v.S.span * RING_SIZE * .5, 26., 90.)
	for i in st.nodes.size():
		var n = st.nodes[i]
		if not is_instance_valid(n) or not n.visible: continue
		if (ui.screen(n.position) - pos).length() <= radius:
			var c: int = st.cells[i]
			var e: int = ui.s.sdata(ui.place, 3, c / 64, c % 64)
			if ui.enabled(e) and not _open_jump(ui, c):
				ui.approach(e)
			else:
				ui.v.focus = null
				ui.v.walk_to(float(c % 64), float(c / 64))
			return true
	return false


## 这一格是本场景已可走的跳转入口：点它就走上去（入口上压着的机关事件调查过一次就不必再调查）
static func _open_jump(ui, c: int) -> bool:
	var sc = ui.s.Rscene[ui.place]
	return sc.JumpScene >= 0 and c == sc.JumpY1 + 64 * sc.JumpX1 and ui.game.core.map.CanWalkInScene(sc.JumpX1, sc.JumpY1)


## 人在目标场景的父场景（写了 via，或目标就是本场景跳转进去的子场景，如梅莊 → 梅莊地牢、沙漠廢墟 → 高昌迷宮）
static func _parent(ui, g: Dictionary) -> bool:
	if ui.world or g.is_empty():
		return false
	return g.via_scene == ui.place or ui.s.Rscene[ui.place].JumpScene == int(g.scene)


## 父场景里光圈指哪：入口跳转格已可走就指入口；入口上压着可调查的门（调查后拆门）就指门；都不是才指 via 事件（打开通路的机关、人物）。
## 机关转动后不会消失，只看 via 会让光圈一直停在机关上；没写 via 的子场景以前在父场景里不亮光圈。
static func _via_cells(ui, g: Dictionary) -> Array:
	var sc = ui.s.Rscene[ui.place]
	if sc.JumpScene == int(g.scene) and ui.s.CurScene == ui.place:
		var jump: int = sc.JumpY1 + 64 * sc.JumpX1
		if ui.game.core.map.CanWalkInScene(sc.JumpX1, sc.JumpY1):
			return [jump]
		var door: int = ui.s.sdata(ui.place, 3, sc.JumpX1, sc.JumpY1)
		if door >= 0 and ui.s.ddata(ui.place, door, 2) > 0:
			return [jump]
	return _cells(ui, g.via_events)


## 目标在本场景却走不到（燕子塢這類島群要坐船換乘）：用渡船表（导出自剧情脚本：调查后把主角挪到别处的事件）
## 搜最多 3 程换乘，光圈先亮第一程那条船；船也到不了就亮路上第一个挡路人（_first_gate）；都没有才照旧指目标（走到最近处）
static func hop(ui, cells: Array) -> Array:
	if cells.is_empty() or ui.v == null or not is_instance_valid(ui.v) or ui.v.walker == null:
		return cells
	var w = ui.v.walker
	var key := "%d|%d|%s|%d|%d" % [ui.place, w.here(), str(cells), w.walkable.hash(), w._standing.size()]
	if _hop_key == key:
		return _hop_out
	_hop_key = key
	_hop_out = _hop(ui, w, cells)
	return _hop_out


static var _hop_key := ""
static var _hop_out := []


static func _hop(ui, w, cells: Array) -> Array:
	var fer: Dictionary = Guide.data(ui.game.pack).get("ferries", {}).get(str(ui.place), {})
	var want := {}
	for c in cells:
		want[c] = true
	var boats := []   ## [格, 落点格]
	for e in 200:
		var sid := str(ui.s.ddata(ui.place, e, 2))
		if not fer.has(sid):
			continue
		var c: int = ui.s.ddata(ui.place, e, 9) + 64 * ui.s.ddata(ui.place, e, 10)
		if ui.s.sdata(ui.place, 3, c / 64, c % 64) != e:
			continue
		boats.append([c, int(fer[sid][0]) + 64 * int(fer[sid][1])])
	var seen := {w.here(): true}
	var frontier := [[w.here(), -1]]   ## [起点格, 第一程那条船的格]
	for depth in 4:
		var next := []
		for fr in frontier:
			var region := {}
			for q in w.flood(fr[0]).q:
				region[q] = true
			for c in want:
				if region.has(c) or region.has(c - 64) or region.has(c + 64) or (c % 64 > 0 and region.has(c - 1)) or (c % 64 < 63 and region.has(c + 1)):
					return cells if fr[1] < 0 else [fr[1]]
			for b in boats:
				var c: int = b[0]
				var near: bool = region.has(c - 64) or region.has(c + 64) or (c % 64 > 0 and region.has(c - 1)) or (c % 64 < 63 and region.has(c + 1))
				if near and not seen.has(b[1]):
					seen[b[1]] = true
					next.append([b[1], c if fr[1] < 0 else fr[1]])
		frontier = next
		if frontier.is_empty():
			break
	var gate := _first_gate(ui, w, want)
	return [gate] if gate >= 0 else cells


## 目标前面站着要先说话/过招才让开的人（守门弟子、渔樵耕读……）：以「穿过挡路人次数最少」找路（挡路人格代价 1，空地 0），
## 返回路上第一个可调查（挂着调查或出示脚本）的挡路人格；没有就 -1
static func _first_gate(ui, w, want: Dictionary) -> int:
	var gates := {}
	for e in 200:
		if ui.s.ddata(ui.place, e, 0) != 1 or (ui.s.ddata(ui.place, e, 2) <= 0 and ui.s.ddata(ui.place, e, 3) <= 0):
			continue
		var c: int = ui.s.ddata(ui.place, e, 9) + 64 * ui.s.ddata(ui.place, e, 10)
		if c >= 0 and c < 4096 and ui.s.sdata(ui.place, 3, c / 64, c % 64) == e and not want.has(c):
			gates[c] = true
	if gates.is_empty():
		return -1
	var dist := {w.here(): 0}
	var first := {w.here(): -1}
	var q := [w.here()]
	var back := []   ## 代价 0 的先走（0-1 BFS：两个队列）
	while not q.is_empty() or not back.is_empty():
		var a: int = q.pop_front() if not q.is_empty() else back.pop_front()
		for d in [-64, 64, -1, 1]:
			var b: int = a + d
			if b < 0 or b >= 4096 or (d == -1 and a % 64 == 0) or (d == 1 and a % 64 == 63):
				continue
			if want.has(b):
				return first[a]
			var cost := 0
			if gates.has(b):
				cost = 1
			elif not w.walk_ok(b):
				continue
			var nd: int = dist[a] + cost
			if dist.has(b) and dist[b] <= nd:
				continue
			dist[b] = nd
			first[b] = first[a] if first[a] >= 0 or cost == 0 else b
			if cost == 0: q.push_front(b)
			else: back.append(b)
	return -1


static func _cells(ui, events: Array) -> Array:
	var r := []
	if events.is_empty():
		return r
	for z in 64:
		for x in 64:
			if ui.s.sdata(ui.place, 3, z, x) in events:
				r.append(x + 64 * z)
	return r


# ———————————————— 場景光圈 ————————————————
## 每帧由场景界面调用：每 0.4 秒重算一次目标；对白、过场时隐去
static func ring_sync(ui, dt: float) -> void:
	if ui.world or ui.classic or ui.v == null or not is_instance_valid(ui.v) or ui.v.main_vp == null:
		return
	var st: Dictionary = ui.get_meta("qring", {})
	if st.is_empty():
		st = {"t": 9.9, "cells": [], "nodes": [], "mat": null}
		ui.set_meta("qring", st)
	st.t += dt
	if st.t >= .4:
		st.t = 0.
		var g := now(ui)
		var cells := []
		if not g.is_empty() and g.scene == ui.place:
			cells = hop(ui, _cells(ui, g.events))
		elif not g.is_empty() and _parent(ui, g):
			cells = _via_cells(ui, g)
		if cells != st.cells:
			_rebuild(ui, st, cells)
	if st.nodes.is_empty():
		return
	var show: bool = not ui.game.busy and ui.page == "hud"
	for n in st.nodes:
		n.visible = show
	if show:
		_feed_light(ui, st.mat)


static func _rebuild(ui, st: Dictionary, cells: Array) -> void:
	for n in st.nodes:
		if is_instance_valid(n):
			n.queue_free()
	st.nodes = []
	st.cells = cells
	if cells.is_empty():
		return
	if st.mat == null:
		var m := ShaderMaterial.new()
		m.shader = RING_SHADER
		st.mat = m
	var mesh := PlaneMesh.new()
	mesh.size = Vector2(RING_SIZE, RING_SIZE)
	for c in cells:
		var mi := MeshInstance3D.new()
		mi.name = "QuestRing%d" % c
		mi.mesh = mesh
		mi.material_override = st.mat
		mi.layers = 1   ## L_MAIN：只进主画面（阴影、辅助缓冲、切透都不画）
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var x := float(c % 64)
		var z := float(c / 64)
		mi.position = Vector3(x, ui.v.ground(x, z) + .05, z)
		ui.v.main_vp.add_child(mi)
		st.nodes.append(mi)


## 天光：从场景主材质抄太阳阴影图、阴影矩阵与天光主光颜色（场景每帧更新阴影矩阵）
static func _feed_light(ui, m: ShaderMaterial) -> void:
	for sm in ui.v.scene_mats:
		var sun = sm.get_shader_parameter("sunMap")
		if sun == null:
			continue
		m.set_shader_parameter("sunMap", sun)
		m.set_shader_parameter("shadowMatrix", sm.get_shader_parameter("shadowMatrix"))
		for k in ["morningkey", "morningsky"]:
			var val = sm.get_shader_parameter(k)
			if val != null:
				m.set_shader_parameter(k, val)
		return
