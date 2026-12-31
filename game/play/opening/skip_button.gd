## 片头右上角「跳過」按钮（jhz：不要一碰界面就跳过，跳过按钮放右上角，做漂亮一点）。
## 点按跳过（jhz 选定）：按下、并在按钮内松开才跳；按下后滑出按钮再松手不跳。
## 样式同游戏界面：墨色半透明底、细金边、文楷「跳過」加双三角；悬停描边加亮，按下底色变深、略缩。不接键盘焦点（焦点留在片头本身）。
extends Control

signal skip
const Bind = preload("res://play/folio/binding.gd")
var font: Font = preload("res://fonts/wenkai.ttf")
var _down := false
var _hover := false


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_NONE
	mouse_entered.connect(func(): _hover = true; queue_redraw())
	mouse_exited.connect(func(): _hover = false; queue_redraw())


func _gui_input(ev: InputEvent) -> void:
	var press: bool = (ev is InputEventMouseButton and ev.button_index == MOUSE_BUTTON_LEFT) or ev is InputEventScreenTouch
	if not press:
		return
	accept_event()
	if ev.pressed:
		_down = true
	else:
		var inside: bool = Rect2(Vector2.ZERO, size).has_point(ev.position)
		if _down and inside:
			skip.emit()
		_down = false
	queue_redraw()


func _draw() -> void:
	## 命中区是整个控件（不小于 44pt）；画出来的框更小、贴合文字，常驻不抢画面
	var fs := roundi(size.y * 0.27)
	var label := "跳過"
	var tw := font.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var icon_w := fs * 0.9
	var content := tw + fs * 0.45 + icon_w
	var k := 0.97 if _down else 1.0   ## 按下略缩
	var box := Vector2(content + fs * 1.6, size.y * 0.64) * k
	var r := Rect2(Vector2(size.x - box.x, (size.y - box.y) * 0.5), box)   ## 靠右对齐，和屏幕边距一致
	draw_rect(r, Color(Bind.INK, 0.78 if _down else 0.55))
	draw_rect(r, Color(Bind.GOLD, 0.95 if (_hover or _down) else 0.5), false, 1.2)
	var x := r.get_center().x - content * 0.5
	var cy := r.get_center().y
	var ink := Color(Bind.GOLD if (_hover or _down) else Bind.PAPER, 0.95)
	draw_string(font, Vector2(x, cy + fs * 0.36), label, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	x += tw + fs * 0.45
	for i in 2:   ## 双三角 ▸▸
		var ox := x + i * icon_w * 0.46
		var h := fs * 0.34
		draw_colored_polygon(PackedVector2Array([Vector2(ox, cy - h), Vector2(ox + h * 1.05, cy), Vector2(ox, cy + h)]), ink)
