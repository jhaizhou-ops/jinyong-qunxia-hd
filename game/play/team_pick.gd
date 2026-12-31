## 战前选参战人物（jhz 12-19「原版战斗前可以选出战人物……补上」）。规则照 kys-pascal SelectTeamMembers：
## 默认一个都不选；「全員參戰」在未全选时全选、已全选时全清；至少选一人才能「開始戰鬥」；没有取消（原版无退出键）。
## 战斗设定带自动队友（AutoTeamMate）的场次内核不发此请求；剧情同行（warsta.TeamMate，不在队里的）自动上场，这里只作说明。
## 返回位掩码：第 i 位 = 队伍第 i 栏参战（同内核 SelectTeamMembers）。
extends Node2D

signal done(mask: int)

const Art = preload("res://play/battle_art.gd")
const Bind = preload("res://play/folio/binding.gd")

var game
var mask := 0
var slots := []            ## 队伍栏位号（有人的）
var rows := []             ## 每人一个切换按钮
var all_btn := Button.new()
var go_btn := Button.new()
var page_rect := Rect2()
var portrait := false
var note := ""
var root_box := Control.new()

func open(g, mates: Array = []) -> void:
	game = g
	Art.prepare()
	texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	var s = game.core.save
	for i in 6:
		if s.TeamList[i] >= 0: slots.append(i)
	if not mates.is_empty():
		note = "　".join(mates.map(func(r): return game.names.role[r])) + "　依劇情同行，自動上場"
	add_child(root_box)
	for i in slots:
		var b := Button.new()
		b.toggle_mode = true
		Bind.button(b, 23)
		var r = s.Rrole[s.TeamList[i]]
		b.icon = Art.face(r.HeadNum, game.pack, s.TeamList[i])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 76)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.set_meta("slot", i)
		b.pressed.connect(func(): _toggle(i))
		root_box.add_child(b)
		rows.append(b)
	all_btn.text = "全員參戰"
	Bind.button(all_btn, 24)
	all_btn.pressed.connect(_all)
	root_box.add_child(all_btn)
	go_btn.text = "開始戰鬥"
	Bind.button(go_btn, 26)
	go_btn.pressed.connect(_go)
	root_box.add_child(go_btn)
	get_viewport().size_changed.connect(_layout)
	_layout()
	_refresh()
	(rows[0] if rows else all_btn).grab_focus()

func _layout() -> void:
	var safe = Bind.safe_area(get_viewport_rect().size)
	portrait = safe.size.y > safe.size.x
	var ratio = minf(safe.size.x / (720. if portrait else 1216.), safe.size.y / (1120. if portrait else 704.))
	scale = Vector2.ONE * ratio
	position = safe.position
	var area = safe.size / ratio
	var cols := 1 if portrait or slots.size() <= 1 else 2
	var row_h := 104.0
	var n_rows := ceili(slots.size() / float(cols))
	var w := minf(area.x - 44, 960. if cols == 2 else 640.)
	var h := 128 + n_rows * (row_h + 12) + (40 if note != "" else 0) + 112
	page_rect = Rect2((area - Vector2(w, h)) * .5, Vector2(w, h))
	var x0 := page_rect.position.x + 32
	var y0 := page_rect.position.y + 112
	var cw := (w - 64 - 12 * (cols - 1)) / cols
	for k in rows.size():
		rows[k].position = Vector2(x0 + (k % cols) * (cw + 12), y0 + (k / cols) * (row_h + 12))
		rows[k].size = Vector2(cw, row_h)
	var by := page_rect.end.y - 100
	var bw := (w - 64 - 16) * .5
	all_btn.position = Vector2(x0, by)
	all_btn.size = Vector2(bw, 76)
	go_btn.position = Vector2(x0 + bw + 16, by)
	go_btn.size = Vector2(bw, 76)
	queue_redraw()

func _refresh() -> void:
	var s = game.core.save
	for b in rows:
		var i: int = b.get_meta("slot")
		var r = s.Rrole[s.TeamList[i]]
		var on := mask & (1 << i) != 0
		b.button_pressed = on
		b.text = "%s　等級 %d%s\n生命 %d/%d　內力 %d/%d" % [game.names.role[s.TeamList[i]], r.Level, "　· 參戰" if on else "", r.CurrentHP, r.MaxHP, r.CurrentMP, r.MaxMP]
	go_btn.disabled = mask == 0
	go_btn.add_theme_color_override("font_color", Bind.GOLD if mask else Color(Bind.MIST, .5))
	all_btn.text = "全員取消" if mask == _full() else "全員參戰"
	queue_redraw()

func _full() -> int:
	var m := 0
	for i in slots: m |= 1 << i
	return m

func _toggle(i: int) -> void:
	mask ^= 1 << i
	_refresh()

func _all() -> void:
	mask = 0 if mask == _full() else _full()
	_refresh()

func _go() -> void:
	if mask == 0: return
	done.emit(mask)

func _draw() -> void:
	draw_rect(Rect2(-position / scale, get_viewport_rect().size / scale), Color("031016c8"))
	Bind.paper(self, page_rect)
	var p := page_rect.position + Vector2(36, 62)
	draw_string(Art.display, p, "選擇參戰人物", 0, -1, 34, Bind.GOLD)
	var n := 0
	for i in slots:
		if mask & (1 << i): n += 1
	draw_string(Art.display, p + Vector2(0, 34), "已選 %d / %d　·　至少一人" % [n, slots.size()], 0, -1, 20, Bind.MIST)
	Bind.rule(self, p.x, p.y + 44, page_rect.size.x - 72, true)
	if note != "":
		draw_string(Art.display, Vector2(p.x, page_rect.end.y - 122), note, 0, page_rect.size.x - 72, 20, Bind.JADE)

## 方向键 / 手柄十字键在按钮间移焦点（Node2D 下引擎找不到邻居，按屏幕位置自己找）
func _input(ev) -> void:
	for pair in [["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN], ["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT]]:
		if ev.is_action_pressed(pair[0], true):
			get_viewport().set_input_as_handled()
			_move(pair[1])
			return

func _move(dir: Vector2) -> void:
	var from = get_viewport().gui_get_focus_owner()
	var all := rows + [all_btn, go_btn]
	if from == null or not from in all:
		all[0].grab_focus()
		return
	var start: Vector2 = from.get_global_rect().get_center()
	var best := INF
	var dest = null
	for b in all:
		if b == from or b.disabled: continue
		var d: Vector2 = b.get_global_rect().get_center() - start
		var dist := d.dot(dir)
		if dist <= 1: continue
		var score := dist + absf(d.cross(dir)) * 2.7
		if score < best:
			best = score
			dest = b
	if dest: dest.grab_focus()
