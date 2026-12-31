## 片头《还差一个》（docs/片头-还差一个/一曲归来）。正式启动先播，播完或跳过后由 game.gd 接 _title(true)。
## 文件：opening.ogv 一份全平台共用（jhz 定 0.4 档：1280×720 24fps Theora + Vorbis，约 5.0 Mbps，58 MB）；母片见上述目录的实机子目录。
## 跳过（jhz：不要一碰界面就跳过）：只认右上角「跳過」按钮（skip_button.gd）、Esc、手柄返回键；点画面、回车、空格都不跳。
## 首次启动与「重看片頭」相同。播放到第 2237 帧（93.208 秒，片头线定的交接点）即交还。
extends VideoStreamPlayer

signal done
const FILE := "res://play/opening/opening.ogv"
const HANDOFF := 2237.0 / 24.0
var _left := false
var _skipped := false   ## 玩家跳过（按键、点击、触摸）
var _button: Control
const Bind := preload("res://play/folio/binding.gd")


static func path() -> String:
	return FILE if ResourceLoader.exists(FILE) else ""


## 播放到交还点或被跳过；文件缺失或解不开时立即返回（不挡进游戏）
func run() -> void:
	var p := path()
	if p == "":
		return
	stream = load(p)
	expand = true
	if OS.has_feature("mobile"):   ## 片头是 16:9 影片：手机、平板播放期间锁横屏，播完交回系统自动旋转（按当时的拿法）
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL   ## 自己握键盘焦点，按键不被下层残留焦点的按钮接走
	get_viewport().gui_release_focus()
	grab_focus.call_deferred()
	_button = preload("res://play/opening/skip_button.gd").new()
	_button.modulate.a = 0.0
	add_child(_button)
	_button.skip.connect(_skip)
	var fade := create_tween()   ## 片头开始约 1 秒后淡入，常驻
	fade.tween_interval(1.0)
	fade.tween_property(_button, "modulate:a", 1.0, 0.5)
	_fit()
	get_viewport().size_changed.connect(_fit)   ## 转屏、拖窗口、iPhone Duo 开合时重新铺满
	finished.connect(_leave)
	play()
	if not is_playing():
		return
	await done


## 等比铺满（cover）：按影片宽高比放大到盖住整个窗口，居中，只裁溢出的边；不拉伸、不留黑边
func _fit() -> void:
	var screen := get_viewport_rect().size
	var film := Vector2(16.0, 9.0)
	var tex := get_video_texture()
	if tex and tex.get_width() > 0 and tex.get_height() > 0:
		film = Vector2(tex.get_size())
	var k := maxf(screen.x / film.x, screen.y / film.y)
	size = film * k
	position = (screen - size) * 0.5
	if _button:   ## 按钮跟着屏幕走、不跟影片：按屏幕安全区放右上角（本节点已为铺满偏移，减回去）
		var safe: Rect2 = Bind.safe_area(screen)
		var pts := maxf(1.0, DisplayServer.window_get_size().y / maxf(DisplayServer.screen_get_scale(), 1.0))
		var min_h := 44.0 * screen.y / pts   ## 命中区不小于 44pt
		var h := maxf(maxf(min_h, 52.0), screen.y * 0.075)
		var w := h * 2.3
		var margin := maxf(18.0, screen.y * 0.035)
		_button.size = Vector2(w, h)
		_button.position = Vector2(safe.end.x - margin - w, safe.position.y + margin) - position


func _process(_dt: float) -> void:
	if not _left and is_playing() and stream_position >= HANDOFF:
		_leave()


## 点画面不跳（防误触），只吞掉；键盘只认 Esc，手柄认返回键与 ui_cancel；其余按键也吞掉，不漏到下层
func _gui_input(ev: InputEvent) -> void:
	if ev is InputEventMouseButton or ev is InputEventScreenTouch:
		accept_event()
	elif _is_skip_key(ev):
		accept_event()
		_skip()
	elif ev is InputEventKey or ev is InputEventJoypadButton:
		accept_event()


func _unhandled_input(ev: InputEvent) -> void:
	if _is_skip_key(ev):
		get_viewport().set_input_as_handled()
		_skip()


func _is_skip_key(ev: InputEvent) -> bool:
	if ev is InputEventKey:
		return ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE
	if ev is InputEventJoypadButton:
		return ev.pressed and (ev.button_index == JOY_BUTTON_BACK or ev.is_action_pressed("ui_cancel"))
	return false


func _skip() -> void:
	_skipped = true
	_leave()


func _leave() -> void:
	if _left:
		return
	_left = true
	stop()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)
	done.emit.call_deferred()
