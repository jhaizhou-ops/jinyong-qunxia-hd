## App 启动页（外置资源包线，2026-12-18）：App 本体的主场景（project.godot 里 run/main_scene.kys_app），编辑器和整包导出不经过这里。
## 有资源包：挂主包、按版本叠补丁 → 进 res://play/game.tscn（片头、标题照旧由 game.gd 放）。
## 没有可用资源包：先播 App 自带的片头，再显示提示页「行囊未至」（标题画作底、墨色金边面板、纸色字），
##   写明本平台放哪；放错份、压缩包、没下载完、读不了各给一句话和办法。放好后自动发现（每 2 秒、回到 App 时）→「行囊已至」过渡 → 进游戏（不再重播片头）。
## jhz 12-18：提示页只带一张底图（标题画压小，launcher/backdrop.webp），文案要有江湖味，安卓申请权限前先讲清为什么。
## 测试参数（godot … -- …）：--shot <png> 若干秒后存一张画面并退出；--shot-delay <秒>（默认 2）；
##   --shot-transition <png> 过渡画面出现时存一张；--no-opening 不播片头（同 game.gd）；--probe <res 路径> 挂包后报该文件大小和 MD5
extends Control

const Packs := preload("res://launcher/packs.gd")
const BACKDROP := preload("res://launcher/backdrop.webp")
const OPENING := "res://play/opening/opening.ogv"
const GAME_SCENE := "res://play/game.tscn"
const DOWNLOAD_URL := "https://jy.pinrule.com/download"   ## 下载页（12-19 上线），按平台加锚点，见 _download_url()
const MANAGE := "android.permission.MANAGE_EXTERNAL_STORAGE"

## 配色同游戏界面（play/folio/binding.gd：墨青底、金边、纸色字）
const INK := Color("091c24e0")
const GOLD := Color("d9b56f")
const PAPER := Color("f1e6cc")
const WARN := Color("f0a585")
const MUTED := Color("b8ab90")

var plan := {}
var content: Control
var panel: PanelContainer
var bg: TextureRect
var title_label: Label
var body: RichTextLabel
var buttons: HFlowContainer
var veil: ColorRect
var last_sig := ""
var leaving := false
var seen := {}   ## 读不出的 .pck 上次看到的大小：还在变 = 正在拷贝进来，不当坏包
var copying := false
var pick_note := ""   ## 手动选的文件不能用的原因；单独记着，免得从选择器回来时的自动重扫把它冲掉
var play_anyway := false   ## 只有缺贴图的旧电脑份时，玩家点了「暫且照玩」


func _ready() -> void:
	get_window().title = Packs.NAME
	preload("res://play/letters.gd").restore()
	preload("res://play/share_log.gd").start()
	preload("res://play/crash_note.gd").check()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_shot_hook()
	if await _try_start(false):
		return
	if not OS.get_cmdline_user_args().has("--no-opening"):
		await _play_opening()
		if await _try_start(true):   ## 片头期间放好了包
			return
	_build()
	_refresh()
	var t := Timer.new()
	t.wait_time = 2.0
	t.autostart = true
	t.timeout.connect(_poll)
	add_child(t)


## 有可用主包就挂上并进游戏；返回 true = 已进游戏。opening_done：片头已在本页放过，game.gd 不再重播
func _try_start(opening_done: bool, transition := false, extra := "") -> bool:
	plan = Packs.scan(PackedStringArray([extra]) if extra != "" else PackedStringArray())
	if plan.main.is_empty():
		return false
	if Packs.defective(plan.main) and not play_anyway:   ## 先不挂：玩家能直接换掉文件，换好后自动进
		print("kys_launcher：缺贴图的旧电脑份 ", plan.main.path)
		return false
	var bad := Packs.mount(plan)
	if bad != "":
		plan["failed"] = bad
		print("kys_launcher：挂包失败 ", bad)
		return false
	var names := []
	for m in plan.patches:
		names.append(m.path.get_file())
	print("kys_launcher：主包 %s（%s %s），补丁 %d 个 %s" % [plan.main.path, plan.main.flavor, plan.main.version, plan.patches.size(), names])
	var args := OS.get_cmdline_user_args()
	var pi := args.find("--probe")   ## 验证用：挂包后报某个文件的大小和 MD5（核对补丁、App 优先是否生效）
	if pi >= 0 and pi + 1 < args.size():
		var f := args[pi + 1]
		print("kys_launcher：探针 %s 大小 %d MD5 %s" % [f, FileAccess.get_file_as_bytes(f).size(), FileAccess.get_md5(f)])
	leaving = true
	if opening_done:
		Engine.set_meta("kys_opening_played", true)
	if transition:
		await _arrive()
	get_tree().change_scene_to_file.call_deferred(GAME_SCENE)
	return true


func _recheck() -> void:
	last_sig = ""
	_poll()


func _poll() -> void:
	if leaving or plan.has("failed"):
		return   ## 挂过一个坏包后 res:// 状态不干净，只能请玩家重开
	var sig := _dir_signature()
	if sig == last_sig:
		if copying:
			_refresh()   ## 大小停了：拷完了还读不出，才说是坏包
		return
	last_sig = sig
	if await _try_start(true, true):
		return
	_refresh()


func _notification(what: int) -> void:
	if (what == NOTIFICATION_APPLICATION_FOCUS_IN or what == NOTIFICATION_APPLICATION_RESUMED) and panel:
		last_sig = ""
		_poll()


## 安卓返回（play/retreat.gd）：启动页没有可退的层，正在进游戏时不理
func can_leave() -> bool:
	return not leaving


## 各位置的文件名和大小：没变就不重读包目录
func _dir_signature() -> String:
	var s := ""
	for d in Packs.search_dirs():
		var da := DirAccess.open(d)
		if da == null:
			continue
		for n in da.get_files():
			var p := d.path_join(n)
			s += "%s:%d;" % [p, FileAccess.get_size(p) if p.get_extension().to_lower() == "pck" else 0]
	for p in Packs.picked_paths():
		s += p + ";"
	return s


# ———————— 片头（App 自带，没有资源包时也能先播；跳过只认右上角按钮和 Esc，同 play/opening/opening.gd） ————————

func _play_opening() -> void:
	if not ResourceLoader.exists(OPENING):
		return
	var v := VideoStreamPlayer.new()
	v.stream = load(OPENING)
	v.expand = true
	v.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var black := ColorRect.new()
	black.color = Color.BLACK
	black.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(black)
	add_child(v)
	if OS.has_feature("mobile"):   ## 播放期间锁横屏，播完交回系统自动旋转（同 play/opening/opening.gd）
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR_LANDSCAPE)
	var skip := Button.new()
	skip.text = "跳過"
	_style_button(skip)
	skip.set_anchors_and_offsets_preset(PRESET_TOP_RIGHT)
	skip.position = Vector2(-150, 28)
	skip.modulate.a = 0.0
	v.add_child(skip)
	create_tween().tween_interval(1.0).finished.connect(func(): create_tween().tween_property(skip, "modulate:a", 0.85, 0.6))
	var done := [false]
	var stop := func(): done[0] = true
	skip.pressed.connect(stop)
	v.finished.connect(stop)
	v.play()
	while not done[0]:
		await get_tree().process_frame
		if Input.is_action_just_pressed("ui_cancel"):
			done[0] = true
	v.stop()
	v.queue_free()
	black.queue_free()
	if OS.has_feature("mobile"):
		DisplayServer.screen_set_orientation(DisplayServer.SCREEN_SENSOR)


# ———————— 提示页 ————————

func _build() -> void:
	bg = TextureRect.new()
	bg.texture = BACKDROP
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_SCALE
	bg.texture_filter = TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(bg)
	content = Control.new()
	content.mouse_filter = MOUSE_FILTER_PASS
	add_child(content)
	panel = PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = INK
	sb.border_color = GOLD
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(6)
	sb.set_content_margin_all(22)
	sb.shadow_color = Color(0, 0, 0, 0.35)
	sb.shadow_size = 14
	panel.add_theme_stylebox_override("panel", sb)
	content.add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	panel.add_child(col)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 34)
	title_label.add_theme_color_override("font_color", GOLD)
	col.add_child(title_label)
	var line := ColorRect.new()
	line.color = Color(GOLD, 0.45)
	line.custom_minimum_size = Vector2(0, 1)
	col.add_child(line)
	body = RichTextLabel.new()
	body.bbcode_enabled = true
	body.fit_content = true
	body.scroll_active = false
	body.add_theme_font_size_override("normal_font_size", 19)
	body.add_theme_font_size_override("bold_font_size", 19)
	body.add_theme_color_override("default_color", PAPER)
	body.add_theme_constant_override("line_separation", 4)
	col.add_child(body)
	buttons = HFlowContainer.new()
	buttons.add_theme_constant_override("h_separation", 14)
	buttons.add_theme_constant_override("v_separation", 12)
	col.add_child(buttons)
	veil = ColorRect.new()
	veil.color = Color(0, 0, 0, 0)
	veil.mouse_filter = MOUSE_FILTER_IGNORE
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(veil)
	resized.connect(_layout)
	panel.minimum_size_changed.connect(_layout, CONNECT_DEFERRED)   ## 文字换行后高度才定，跟着收紧面板
	_layout()


## 设计尺寸横屏 1280×720（面板在左下留白处，避开题字）、竖屏 600×1067（面板在下半），整体等比缩放
func _layout() -> void:
	if content == null:
		return
	var w := size
	var portrait := w.y > w.x
	var design := Vector2(600, 1067) if portrait else Vector2(1280, 720)   ## 竖屏设计尺寸小一档：手机上字大约 20%
	## 底图铺满（裁边不变形）：横屏居中；竖屏偏右取景，露出人物而不是半截题字
	var tex := BACKDROP.get_size()
	var cover := maxf(w.x / tex.x, w.y / tex.y)
	bg.size = tex * cover
	bg.position = Vector2((w.x - bg.size.x) * (0.8 if portrait else 0.5), (w.y - bg.size.y) * 0.5)
	var s := minf(w.x / design.x, w.y / design.y)
	content.size = design
	content.scale = Vector2(s, s)
	content.position = (w - design * s) / 2
	## 字号（设计尺寸下）：竖屏正文 23 ≈ 屏幕短边 3.8%（负责人 12-18：手机正文至少短边 3.5%～4%）；横屏正文 19
	var px := _body_px()
	title_label.add_theme_font_size_override("font_size", 40 if portrait else 34)
	body.add_theme_font_size_override("normal_font_size", px)
	body.add_theme_font_size_override("bold_font_size", px)
	for b in buttons.get_children():
		b.add_theme_font_size_override("font_size", px)
	## 横屏：题字和印章在左上（设计尺寸 y 约 95～250），面板放在题字下方偏左，题字、印章完整露出；竖屏：面板占下大半，可盖住人物
	var top := 330.0 if portrait else 272.0
	panel.custom_minimum_size = Vector2(564 if portrait else 700, 0)
	panel.position = Vector2(18 if portrait else 40, top)
	panel.scale = Vector2.ONE
	panel.reset_size()
	var room := design.y - top - 16
	var h := panel.get_combined_minimum_size().y
	if h > room:   ## 文字多（几条提示叠在一起）时整块缩小，按钮不出画面
		panel.scale = Vector2.ONE * (room / h)


func _body_px() -> int:
	return 23 if size.y > size.x else 19


func _refresh() -> void:
	var p := OS.get_name()
	var want := Packs.preferred_flavor()
	var share := "「%s」" % Packs.flavor_name(want)
	if not plan.main.is_empty() and not plan.has("failed"):
		_refresh_defective()
		return
	title_label.text = "行囊未至"
	var t := "少俠且慢，江湖畫卷尚在途中。\n請把[b]資源包[/b]放到下面所說之處，便可啟程。\n資源包是單個 .pck 檔，[b]不用解壓、不用改名[/b]。\n"
	## 出了什么岔子：一句话加办法
	var notes := PackedStringArray()
	if plan.has("failed"):
		notes.append("資源包「%s」展開時出了岔子，多半沒有下載完整。請重新下載，換掉它，再重新打開遊戲。" % plan.failed.get_file())
	for m in plan.wrong:
		notes.append("放進來的「%s」是%s，與本機的畫卷格式不合。請改下載%s。" % [m.path.get_file(), Packs.flavor_name(m.flavor), share])
	for a in plan.archives:
		notes.append("找到壓縮包「%s」，畫卷還捲著呢——請先解壓，把裡面的 .pck 檔放進來。" % a.get_file())
	for a in plan.partial:
		notes.append("這個檔案「%s」還在路上（尚未下載完），稍候片刻，下載完便好。" % a.get_file())
	copying = false
	for a in plan.broken:
		var size := FileAccess.get_size(a)
		if seen.get(a, -1) != size:
			copying = true
			notes.append("這個檔案「%s」正在放進來，稍候片刻。" % a.get_file())
		else:
			notes.append("這個檔案「%s」殘缺不全，多半沒有下載完整，請重新下載。" % a.get_file())
		seen[a] = size
	if pick_note != "":
		notes.append(pick_note)
	for n in notes:
		t += "[color=#%s]%s[/color]\n" % [WARN.to_html(false), n]
	var steps := PackedStringArray()
	match p:
		"macOS":
			steps.append("下載%s資源包（%s）。" % [share, "Apple 晶片的 Mac 用手機份" if want == "mobile" else "Intel 晶片的 Mac 用電腦份"])
			if Packs.translocated():
				steps.append("[color=#%s]此刻 App 是在「下載」裡直接打開的，macOS 讓它在隔離處運行，看不見旁邊的資源包。[/color]請先把「%s」[b]拖進「應用程式」[/b]（或任一資料夾），資源包放在它旁邊，再重新打開。" % [WARN.to_html(false), Packs.app_bundle().get_file()])
			else:
				steps.append("放進「[b]%s[/b]」所在的資料夾（%s），與它並排。" % [Packs.app_bundle().get_file(), _tilde(Packs.app_parent_dir())])
			steps.append("放好即可，不必重開遊戲。（也可放在 %s）" % _tilde(OS.get_data_dir().path_join(Packs.NAME)))
		"iOS":
			var dev := "iPad" if OS.get_model_name().begins_with("iPad") else "iPhone"
			steps.append("下載%s資源包。" % share)
			steps.append("打開「檔案」App →「[b]我的%s[/b]」→「[b]%s[/b]」，把資源包移到這裡。" % [dev, Packs.NAME])
			steps.append("回到遊戲點「我已放好，重新檢查」。")
		"Android":
			steps.append("用瀏覽器下載%s資源包，一般會存進「[b]下載[/b]」（Download）資料夾。" % share)
			if not _android_granted():
				steps.append("點「允許讀取資源包」，在系統頁打開「[b]允許存取所有檔案[/b]」：遊戲只在原處讀這一個檔案，不碰別的，也不另存。")
			steps.append("放好後點「我已放好，重新檢查」，或點「手動選擇資源包」。")
		"Windows":
			steps.append("下載%s資源包。" % share)
			if Packs.temp_run():
				steps.append("[color=#%s]此刻遊戲是在壓縮包裡直接打開的，Windows 每次都把它放進新的臨時資料夾運行，旁邊放不了資源包。[/color]請先把壓縮包[b]全部解壓[/b]，資源包放在解壓出來的「%s」旁邊，再從那裡打開。" % [WARN.to_html(false), OS.get_executable_path().get_file()])
			else:
				steps.append("放進遊戲程式所在的資料夾，與「[b]%s[/b]」並排（%s）。" % [OS.get_executable_path().get_file(), OS.get_executable_path().get_base_dir()])
			steps.append("也可以放在「[b]下載[/b]」資料夾，或 %s。放好即可，不必重開遊戲。" % OS.get_data_dir().path_join(Packs.NAME).replace("/", "\\"))
		_:
			steps.append("下載%s資源包。" % share)
			steps.append("放進遊戲程式所在的資料夾，與「[b]%s[/b]」並排（%s）。" % [OS.get_executable_path().get_file(), OS.get_executable_path().get_base_dir()])
			steps.append("放好即可，不必重開遊戲。")
	var num := ["一", "二", "三", "四"]
	for i in steps.size():
		t += "\n%s、%s" % [num[i], steps[i]]
	t += "\n[font_size=%d][color=#%s]日後的補丁也放在同一處，啟動時自動套用。[/color][/font_size]" % [_body_px() - 3, MUTED.to_html(false)]
	body.text = t

	for c in buttons.get_children():
		c.queue_free()
	var mobile := p in ["iOS", "Android"]
	if mobile:
		_button("我已放好，重新檢查", _recheck, true)
	else:
		_button("打開資料夾", _open_folder, true)
	if p == "Android" and not _android_granted():
		_button("允許讀取資源包", func(): OS.request_permission(MANAGE))
	if p == "Android":
		_button("手動選擇資源包", _pick)
	if p == "iOS":
		_button("打開「檔案」App", func(): OS.shell_open("shareddocuments://" + OS.get_user_data_dir()))
	_button("下載資源包", func(): OS.shell_open(_download_url()))
	if panel:
		_layout.call_deferred()


## 找到的是缺贴图的旧电脑份：请玩家重下，也可以先照玩
func _refresh_defective() -> void:
	title_label.text = "畫卷有缺"
	var t := "這份資源包是修正前的舊版，缺了一批貼圖，進遊戲後地面、草木會發白。\n[color=#%s]%s[/color]\n" % [WARN.to_html(false), _tilde(plan.main.path)]
	t += "\n一、點「重新下載」，下載「%s」資源包（檔名、版本號與舊的相同）。" % Packs.flavor_name(plan.main.flavor)
	t += "\n二、[b]刪掉上面這份舊的[/b]，把新的放到同一處。"
	t += "\n三、放好即可，不必重開遊戲。App 不用重裝，存檔不受影響。"
	copying = false
	for a in plan.broken:   ## 新包正在拷进来：大小停了还读不出才说是坏的
		var now := FileAccess.get_size(a)
		var moving: bool = seen.get(a, -1) != now
		copying = copying or moving
		t += "\n[color=#%s]「%s」%s[/color]" % [WARN.to_html(false), a.get_file(), "正在放進來，稍候片刻。" if moving else "殘缺不全，多半沒有下載完整，請重新下載。"]
		seen[a] = now
	body.text = t
	for c in buttons.get_children():
		c.queue_free()
	_button("重新下載", func(): OS.shell_open(_download_url()), true)
	_button("打開資料夾", func(): OS.shell_show_in_file_manager(plan.main.path))
	_button("暫且照玩", func():
		play_anyway = true
		_recheck())
	_layout.call_deferred()


func _button(text: String, call: Callable, primary := false) -> void:
	var b := Button.new()
	b.text = text
	_style_button(b, primary)
	b.add_theme_font_size_override("font_size", _body_px())
	b.pressed.connect(call)
	buttons.add_child(b)


func _style_button(b: Button, primary := false) -> void:
	b.add_theme_font_size_override("font_size", 19)
	b.custom_minimum_size = Vector2(0, 46)
	b.mouse_default_cursor_shape = CURSOR_POINTING_HAND
	for state in ["normal", "hover", "pressed", "focus"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = Color("8a3a22e8") if primary else Color("10303ce0")
		if state == "hover" or state == "focus":
			sb.bg_color = sb.bg_color.lightened(0.12)
		if state == "pressed":
			sb.bg_color = sb.bg_color.darkened(0.15)
		sb.border_color = GOLD
		sb.set_border_width_all(1)
		sb.set_corner_radius_all(4)
		sb.content_margin_left = 20
		sb.content_margin_right = 20
		b.add_theme_stylebox_override(state, sb)
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(c, PAPER)


## 「行囊已至」：放好包后自动发现，提示一下再淡入游戏
func _arrive() -> void:
	if panel == null:
		return
	title_label.text = "行囊已至"
	body.text = "畫卷已展開，這就啟程……"
	for c in buttons.get_children():
		c.queue_free()
	_layout()
	_transition_shot()
	await get_tree().create_timer(1.2).timeout
	await create_tween().tween_property(veil, "color:a", 1.0, 0.6).finished


## 下载页按平台锚点定位：#ios #android #harmony #mac #windows #linux（iPhone、iPad 都是 iOS；鸿蒙移植版的系统名含 harmony）
func _download_url() -> String:
	var n := OS.get_name().to_lower()
	var anchor := "linux"
	if n == "ios":
		anchor = "ios"
	elif n == "android":
		anchor = "android"
	elif n.contains("harmony"):
		anchor = "harmony"
	elif n == "macos":
		anchor = "mac"
	elif n == "windows":
		anchor = "windows"
	return DOWNLOAD_URL + "#" + anchor


func _tilde(path: String) -> String:
	var home := OS.get_environment("HOME")
	return "~" + path.substr(home.length()) if home != "" and path.begins_with(home) else path


func _open_folder() -> void:
	match OS.get_name():
		"macOS":
			if Packs.translocated():
				var d := OS.get_data_dir().path_join(Packs.NAME)
				DirAccess.make_dir_recursive_absolute(d)
				OS.shell_open(d)
			else:
				OS.shell_show_in_file_manager(Packs.app_bundle())
		"Windows":
			if Packs.temp_run():   ## 临时目录每次都换，打开固定的备选位置
				var d := OS.get_data_dir().path_join(Packs.NAME)
				DirAccess.make_dir_recursive_absolute(d)
				OS.shell_open(d)
			else:
				OS.shell_show_in_file_manager(OS.get_executable_path())
		_:
			OS.shell_open(OS.get_executable_path().get_base_dir())


# ———————— 安卓 ————————

func _android_granted() -> bool:
	return OS.get_name() != "Android" or OS.get_granted_permissions().has(MANAGE)


## 系统文件选择器（备用）：选中的包记下来，以后启动照样读
func _pick() -> void:
	DisplayServer.file_dialog_show("選擇資源包（.pck）", OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS), "", false,
		DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(), _picked)


func _picked(ok: bool, paths: PackedStringArray, _filter: int) -> void:
	print("kys_launcher：选择器返回 ", ok, " ", paths)
	if not ok or paths.is_empty():
		return
	var real := _real_path(paths[0])
	## 能换成真实路径（有「所有文件」权限、文件在手机存储里）就用真实路径：下次启动照样读得到，读得也快；换不了就直接读 content:// 地址
	var use := real if _android_granted() and FileAccess.file_exists(real) else paths[0]
	var m := Packs.read_manifest(use)
	pick_note = _pick_trouble(use, real.get_file() if real != "" else "你選的檔案", m)
	print("kys_launcher：手动选包 %s（%s），所有文件权限 %s，%s" % [use, real, _android_granted(), "可用" if pick_note == "" else pick_note])
	if pick_note == "":
		Packs.remember_picked(use)
		last_sig = ""
		if await _try_start(true, true, use):
			return
		if plan.main.is_empty():   ## 选的是补丁，主包还没有
			pick_note = "「%s」是補丁，還要有資源包本體才能啟程。" % real.get_file()
	_refresh()


## 选中的文件为什么不能用；"" = 能用
func _pick_trouble(path: String, name: String, m: Dictionary) -> String:
	if not m.is_empty():
		if m.get("kind") == "patch" or Packs.supports(m.get("flavor", "")):
			return ""
		return "你選的「%s」是%s，與本機的畫卷格式不合。請改下載「%s」。" % [name, Packs.flavor_name(m.get("flavor", "")), Packs.flavor_name(Packs.preferred_flavor())]
	match Packs.why_not(path):
		"unreadable":
			return "「%s」打不開。請把它移到「下載」資料夾，再選一次。" % name
		"archive":
			return "你選的「%s」是壓縮包，畫卷還捲著呢——請先解壓，再選裡面的 .pck 檔。" % name
		"damaged":
			return "你選的「%s」殘缺不全，多半沒有下載完整，請重新下載。" % name
	return "你選的「%s」不是資源包。資源包的檔名以 .pck 結尾，約 3 GB。" % name


## 选择器给的 content:// 地址对应的真实路径；"" = 问不到。
## 手机内部存储的文件，路径就写在地址里；别的来源（媒体库、「下载」等）地址只有编号，打开它看系统指向哪个文件
func _real_path(uri: String) -> String:
	if uri.begins_with("/"):
		return uri
	var key := "com.android.externalstorage.documents/document/primary%3A"
	var i := uri.find(key)
	if i >= 0:
		var root := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).get_base_dir()   ## /storage/emulated/0
		return root.path_join(uri.substr(i + key.length()).uri_decode())
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"):
		return ""
	var resolver = Engine.get_singleton("AndroidRuntime").getActivity().getContentResolver()
	var fd = resolver.openFileDescriptor(JavaClassWrapper.wrap("android.net.Uri").parse(uri), "r")
	if fd == null:
		return ""
	var link = JavaClassWrapper.wrap("android.system.Os").readlink("/proc/self/fd/%d" % int(fd.getFd()))
	fd.close()
	if link == null:
		return ""
	## 同一个文件，系统内部可能报成 /data/media/0/… 或 /mnt/user/0/emulated/0/…，换回普通路径
	return RegEx.create_from_string("^(/data/media|/mnt/[a-z_]+/\\d+/emulated)/(?=\\d+/)").sub(str(link), "/storage/emulated/")


# ———————— 测试截图 ————————

func _shot_hook() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shot")
	if i < 0 or i + 1 >= args.size():
		return
	var out := args[i + 1]
	var j := args.find("--shot-delay")
	var t := Timer.new()   ## 挂在根节点上：换场景进游戏后照样触发
	t.one_shot = true
	t.autostart = true
	t.process_mode = Node.PROCESS_MODE_ALWAYS   ## 游戏会暂停场景树、改时间倍率，截图计时不受影响
	t.ignore_time_scale = true
	t.wait_time = float(args[j + 1]) if j >= 0 and j + 1 < args.size() else 2.0
	t.set_meta("packs", Packs)   ## 回调用静态函数：启动页切到游戏后被释放，绑在它身上的匿名函数会跟着失效
	t.timeout.connect(Callable(Packs, "shoot").bind(t, out))
	get_tree().root.add_child.call_deferred(t)


func _transition_shot() -> void:
	var args := OS.get_cmdline_user_args()
	var i := args.find("--shot-transition")
	if i < 0 or i + 1 >= args.size():
		return
	await get_tree().create_timer(0.3).timeout
	await RenderingServer.frame_post_draw
	get_tree().root.get_texture().get_image().save_png(args[i + 1])
	print("kys_launcher：过渡截图 ", args[i + 1])
