## 结局演出（内核 backHome 发 ending 请求时由 game.gd 挂上）。照 kys-pascal EndAmi 的结构：
## 黑场 → 结局图（play/ending/<版本>/end.png，美术未交付时跳过）→ 片尾名单自下而上滚动（credits.json）→「全劇終」，按键或点击结束。
## 演示模式（auto）不等按键，按固定时长走完。
extends Control

signal finished
const SCROLL_SPEED := 42.0   ## 像素/秒
var auto := false
var _done := false
var _waiting := false
var roll: VBoxContainer
var font: Font = preload("res://fonts/wenkai.ttf")  ## 按导入资源加载：导出包不带原始 ttf，按路径读文件会读不到


func play(pack: String, p_auto := false) -> void:
	auto = p_auto
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	focus_mode = FOCUS_ALL   ## 自己握键盘焦点：按键先到这里，不被下层残留焦点的按钮接走
	grab_focus.call_deferred()
	var bg := ColorRect.new()
	bg.color = Color.BLACK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(bg)
	child_entered_tree.connect(_pass_mouse)
	_pass_mouse(bg)
	modulate.a = 0.0
	await create_tween().tween_property(self, "modulate:a", 1.0, 1.2).finished
	## 结局图位
	var path := "res://play/ending/%s/end.png" % pack
	if ResourceLoader.exists(path) or FileAccess.file_exists(path):
		var art := TextureRect.new()
		art.texture = load(path) if ResourceLoader.exists(path) else ImageTexture.create_from_image(Image.load_from_file(path))
		art.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		art.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		art.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		art.modulate.a = 0.0
		add_child(art)
		await create_tween().tween_property(art, "modulate:a", 1.0, 1.5).finished
		await _hold(4.0)
		await create_tween().tween_property(art, "modulate:a", 0.0, 1.2).finished
		art.queue_free()
	## 片尾名单
	var credits: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://play/ending/credits.json"))
	roll = VBoxContainer.new()
	roll.alignment = BoxContainer.ALIGNMENT_CENTER
	roll.add_theme_constant_override("separation", 10)
	roll.visible = false   ## 等排版、定位到屏幕下沿后再显示，免得第一帧闪在左上
	add_child(roll)
	var lines: Array = credits.get(pack, credits["original"])
	for i in lines.size():
		var l := Label.new()
		l.text = lines[i]
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART   ## 竖屏窄时长行（配乐出处）折行，不切出屏外
		l.add_theme_font_override("font", font)
		l.set_meta("pt", 44 if i == 0 else 28)
		l.add_theme_color_override("font_color", Color("e8d9b5") if i == 0 else Color("cfc6b0"))
		roll.add_child(l)
	roll.minimum_size_changed.connect(func(): roll.size.y = 0)   ## 折行按新宽度重算后收紧高度
	_fit()
	resized.connect(_fit)   ## 转屏、拖窗口、iPhone Duo 开合：字号与名单宽度跟着重排
	await get_tree().process_frame
	_fit()
	roll.position.y = size.y
	roll.visible = true
	## 逐帧滚动（不用补间）：中途改尺寸时终点跟着新的名单高度走
	while roll.position.y > -roll.size.y:
		await get_tree().process_frame
		roll.position.y -= SCROLL_SPEED * _unit() * get_process_delta_time()
	roll.queue_free()
	## 全劇終
	var end := Label.new()
	end.text = "全劇終"
	end.add_theme_font_override("font", font)
	end.set_meta("pt", 64)
	end.add_theme_color_override("font_color", Color("e8d9b5"))
	end.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	end.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	end.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	end.modulate.a = 0.0
	add_child(end)
	_fit()
	await create_tween().tween_property(end, "modulate:a", 1.0, 1.5).finished
	await _hold(-1.0)
	await create_tween().tween_property(self, "modulate:a", 0.0, 1.0).finished
	finished.emit()


## 停留：auto 时按秒数（-1 当 3 秒）；否则等按键/点击（有秒数时到时也走）
func _hold(seconds: float) -> void:
	if auto:
		await get_tree().create_timer(3.0 if seconds < 0 else seconds).timeout
		return
	_waiting = true
	var t := 0.0
	while _waiting and (seconds < 0 or t < seconds):
		await get_tree().process_frame
		t += get_process_delta_time()
	_waiting = false


## 字号按短边缩放（视口是实际像素，固定像素字号在 3 倍屏手机上只有约 9pt）；720 短边为 1 倍
func _unit() -> float:
	return clampf(minf(size.x, size.y) / 720.0, 0.5, 4.0)


func _fit() -> void:
	for l in find_children("*", "Label", true, false):
		if l.has_meta("pt"):
			l.add_theme_font_size_override("font_size", roundi(int(l.get_meta("pt")) * _unit()))
	if is_instance_valid(roll):
		roll.custom_minimum_size.x = size.x * 0.9   ## 左右各留 5%，文字居中（只设 size 会被容器缩回最小宽度）
		roll.size = Vector2(size.x * 0.9, 0)   ## 高度取最小（折行后的实际高度）
		roll.position.x = size.x * 0.05


## 子节点（黑底、结局图、名单、全劇終）一律不接鼠标，点击与触摸交给本节点 _gui_input（黑底曾默认 STOP 把点击吃掉）
func _pass_mouse(n: Node) -> void:
	if n is Control:
		n.mouse_filter = MOUSE_FILTER_IGNORE


func _gui_input(event: InputEvent) -> void:
	if (event is InputEventMouseButton or event is InputEventScreenTouch) and event.pressed:
		_waiting = false
		accept_event()
	elif event is InputEventKey and event.pressed and not event.echo:
		_waiting = false
		accept_event()


func _unhandled_key_input(event: InputEvent) -> void:
	if event.pressed and not event.echo:
		_waiting = false
