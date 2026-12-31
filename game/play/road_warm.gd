extends RefCounted
## 首次运行预热大地图（work/perf 2026-12-18）：在「初次啟程」提示下，把真的大地图（Codex 的 play/travel/road.gd，不改它）
## 挂上来画几种状态，让系统编好这些渲染管线；否则第一次进大地图首帧冻住（M5 Max 全冷 5–11 秒）。
## 为什么用真的大地图而不是只画它的 3D 视图（relief/world_view.gd）：实测只画 3D 视图编了 48 条管线，真进图仍要再编 41 条、冻 2–3 秒；
## 挂真的大地图编 81 条，之后真进图只剩 8 条、首帧 6 毫秒。
## 用一个临时内核（新开局的初始数据）给大地图读，画完连同大地图一起丢掉，game.core 还原；不调 _mount_inn（不起就近预热、不动音乐）。
## 读进来的地形数据（landscape.active_bank）留着，与正常进过一次大地图后一样常驻，第一次进大地图就不必再读。

const Routes = preload("res://play/travel/routes.gd")
const Guard := preload("res://play/map_guard.gd")

## 状态：DOS 格（与 save.Mx/My 同一坐标）、缩放 view_zoom（0 近景开阴影；1 远景换简模与无阴影）、是否行船
const START := Vector2i(286, 221)   ## 开局出村一带
const BOAT := Vector2i(274, 209)    ## 起点附近的水面

static func _states(bank) -> Array:
	var out := [
		[START, 0.0, false],   ## 开局一带：地形、树林、山石、房屋外景版画、主角、日光阴影
		[START, 1.0, false],   ## 拉远：远景简模、无阴影
		[BOAT, 0.0, true],     ## 水面上行船：水面、船
	]
	var home: Vector2 = Routes.chart(START)
	var best = null   ## 离起点最近、带山崖墨线（crests）的一块
	for k in bank.ledges:
		var c := (Vector2(k) + Vector2(0.5, 0.5)) * 16.0
		if best == null or c.distance_to(home) < best.distance_to(home):
			best = c
	if best != null:
		out.append([Routes.cell_at(best), 0.0, false])
	out.append([Vector2i(START.x, 8), 0.0, true])   ## 地图北缘：海岸、浪花、边界山（frontier / breakers）
	return out

## cover：首次运行提示（_WarmHint），大地图挂在它底下、透明度 0；它要盖在最上面
static func warm(game, cover: Control) -> bool:
	var saved = [game.core, KysSave.inst, KysEvent.inst]
	if game.v2_entry.events.available(game.DATA):game.v2_entry.events.tables(game.DATA)
	var core := KysCore.new(game.DATA, game, 0)
	core.map.rebuild_entrance()
	core.save.Where = 0
	core.save.Mx = START.x
	core.save.My = START.y
	game.core = core
	var road = preload("res://play/travel/road.gd").new()
	road.bind(game)
	road.modulate.a=0.  # A private 3D render. The lens is drawn on the warm stage.
	cover.get_parent().add_child(road)
	cover.get_parent().move_child(cover, -1)
	var step := 0
	for st in _states(road.Bank):
		step += 1
		Guard.note("整理大地图：第 %d 幅 格%s 远近%s 行船%s" % [step, st[0], st[1], st[2]])
		var cell: Vector2i = st[0]
		core.save.Mx = cell.x
		core.save.My = cell.y
		core.save.InShip = int(st[2])
		road.position_grid = Routes.chart(cell)
		road.eye = road.position_grid
		road.aim = road.position_grid
		road.requested_zoom = st[1]
		road.view_zoom = st[1]
		for f in 2:
			await RenderingServer.frame_post_draw
	road.hide()
	road.process_mode = Node.PROCESS_MODE_DISABLED
	road.queue_free()
	await RenderingServer.frame_post_draw
	core.event.battle_override = Callable()   ## 与 game._new_core 换内核时一样，断开引用环
	core.event.battle_factory = Callable()
	core.event.api = null
	game.core = saved[0]
	KysSave.inst = saved[1]   ## KysCore.new 会改这两个全局，还原成预热前的样子
	KysEvent.inst = saved[2]
	return true
