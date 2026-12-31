extends Control
## 首次运行载入页（线3 12-18）：片头放完或被跳过、预热还没做完时显示。进度条按预热实际完成项计算，做完自动离开。
## 底图：江上孤舟（GPT 生成，jhz 12-18 定 B），warm_bg.gdshader 里雾飘、水光、缓推；文字与进度条在下方淡雾里，墨色
var warm
var bar_v := 0.0   ## 画出来的进度（向目标平滑追近，不超过实际）
var target := 0.0
var label := Label.new()
var bg := TextureRect.new()
var mat := ShaderMaterial.new()
var _t := 0.0
var _bar: Control
const INK := Color(0.24, 0.17, 0.11)

func bind(w) -> void:
	warm = w
	target = float(w.done) / maxf(1.0, float(w.total))
	bar_v = target
	w.progressed.connect(func(d, t): target = float(d) / maxf(1.0, float(t)))
	w.step_started.connect(_on_step)

## 阻塞步骤开始前：换成正在做的事，进度条直接到位（不再平滑追），接下来停住的那几秒画面就是这一帧
func _on_step(text: String) -> void:
	label.text = text
	bar_v = target
	_bar.queue_redraw()

func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	preload("res://play/battle_art.gd").prepare()
	mat.shader = preload("res://play/warm_bg.gdshader")
	mat.set_shader_parameter("art", preload("res://play/warm_bg.webp"))
	bg.material = mat
	bg.texture = preload("res://play/warm_bg.webp")   ## 只为占位尺寸，画面由着色器按铺满裁切取样
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.set_anchors_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	_bar = Control.new()
	_bar.set_anchors_preset(PRESET_FULL_RECT)
	_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_bar.draw.connect(_draw_bar)
	add_child(_bar)
	label.text = "初次啟程，正在整理行囊……"
	label.add_theme_font_override("font", load("res://fonts/wenkai.ttf"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.add_theme_color_override("font_color", Color(INK, 0.85))
	add_child(label)

func _process(dt: float) -> void:
	bar_v = minf(target, bar_v + dt * 0.6)
	_t += dt
	var s := size
	var ia := 1536.0 / 1024.0
	var sa := s.x / maxf(1.0, s.y)
	var cs := Vector2(1.0, sa / ia) if sa > ia else Vector2(ia / sa, 1.0)
	mat.set_shader_parameter("cover_scale", cs)
	## 竖屏只露出图的一窄条：中心挪到 0.6（小船在 0.62–0.72），不越出图边
	var half := 0.5 / cs.x
	mat.set_shader_parameter("focus", Vector2(clampf(0.6, half, 1.0 - half), 0.5))
	mat.set_shader_parameter("t", _t)
	if _bar:
		_bar.queue_redraw()

## 排版：尺寸一变就排（第一帧就要排好，阻塞步骤停住时画面上就是这一帧）
func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED:
		var s := size
		label.add_theme_font_size_override("font_size", maxi(18, roundi(minf(s.x, s.y) * 0.04)))
		label.size = Vector2(s.x, s.y * 0.1)
		label.position = Vector2(0, s.y * 0.76)

## 进度条：底图之上单独一层
func _draw_bar() -> void:
	var w := size.x * 0.36
	var r := Rect2(Vector2((size.x - w) * 0.5, size.y * 0.88), Vector2(w, maxf(2.0, size.y * 0.004)))
	_bar.draw_rect(r, Color(INK, 0.15))
	_bar.draw_rect(Rect2(r.position, Vector2(r.size.x * bar_v, r.size.y)), Color(INK, 0.7))

## 做完：进度条走满再淡出
func leave() -> void:
	target = 1.0
	while bar_v < 1.0:
		await get_tree().process_frame
	var tw := create_tween()
	tw.tween_property(self, "modulate:a", 0.0, 0.4)
	await tw.finished
	queue_free()
