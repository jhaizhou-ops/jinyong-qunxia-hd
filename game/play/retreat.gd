extends CanvasLayer
## 安卓的「返回」（自动加载 Retreat，2026-12-21）：屏幕边缘往里滑、或导航栏返回键。
## 引擎默认一收到就关游戏（application/config/quit_on_go_back），走路时划到屏幕边就退出（玩家反馈）；这里接管：
## - 有东西可退：当 Esc 用，退一层（各界面的 Esc 本来就是「返回／取消」，手柄 B 键走的也是它）；战斗、剧情里永远不退出游戏。
## - 没得退了（标题、片头、场景、大地图、启动页）：底部提示一句，WINDOW 秒内再返回一次才退出，退出前按切后台的规矩存进自动存档。
## 安卓全屏时第一下边缘滑动只叫出系统栏，紧接着的第二下才是「返回」（12-21 模拟器实测），所以玩家感觉是「连着划就退了」。
## 能不能退出由当前场景的 can_leave() 说了算；没有这个方法、或返回 false 的一律当 Esc，宁可不退也不误退。
## 自动加载早于挂资源包，这里不引用别的脚本和贴图，只用工程默认字体；配色同 play/folio/binding.gd
const INK := Color("0a1b23eb")
const HAIR := Color("d3b87d62")
const PAPER := Color("fff1d5")
const WINDOW := 2.0
const TEXT := "再返回一次，退出遊戲"

var _until := 0            ## 提示有效到（毫秒）；0 = 没在提示
var _note: Control
var _fade: Tween


func _ready() -> void:
	layer = 128
	process_mode = Node.PROCESS_MODE_ALWAYS
	_note = Control.new()
	_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_note.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_note.modulate.a = 0.0
	_note.draw.connect(_paint)
	add_child(_note)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_GO_BACK_REQUEST:
		_back()
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		_until = 0   ## 切出去再回来不接着算


func _back() -> void:
	var scene := get_tree().current_scene
	if scene == null or not scene.has_method("can_leave") or not scene.can_leave():
		_until = 0
		_escape()
		return
	var now := Time.get_ticks_msec()
	if now < _until:
		if scene.has_method("_background_save"):
			scene._background_save()
		get_tree().quit()
		return
	_until = now + int(WINDOW * 1000)
	if _fade: _fade.kill()
	_note.modulate.a = 1.0
	_note.queue_redraw()
	_fade = create_tween().set_ignore_time_scale(true)
	_fade.tween_interval(WINDOW - 0.3)
	_fade.tween_property(_note, "modulate:a", 0.0, 0.3)


func _escape() -> void:
	for down in [true, false]:
		var e := InputEventKey.new()
		e.keycode = KEY_ESCAPE
		e.physical_keycode = KEY_ESCAPE
		e.pressed = down
		e.device = 16   ## 同 pad.gd：引擎自带 ui_* 动作只认键盘设备
		e.set_meta("pad", true)   ## 不是真键盘：不把手柄、触屏布局切走
		Input.parse_input_event(e)


func _paint() -> void:
	var font := _note.get_theme_default_font()
	var view := _note.get_viewport_rect().size
	var size := maxi(22, roundi(minf(view.x, view.y) * .04))
	var wide: float = font.get_string_size(TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size).x
	var box := Vector2(wide + size * 2.4, size * 2.3)
	var rect := Rect2(Vector2((view.x - box.x) / 2, view.y * .91 - box.y), box)
	_note.draw_rect(rect, INK)
	_note.draw_rect(rect, HAIR, false, maxf(1.5, size * .06))
	_note.draw_string(font, rect.position + Vector2(size * 1.2, size * 1.5), TEXT, HORIZONTAL_ALIGNMENT_LEFT, -1, size, PAPER)
