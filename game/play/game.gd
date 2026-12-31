## 游戏总控：逻辑内核（core/，原版规则）+ 场景线的 HD 场景（world/sNNN.tscn）+ 对话框等界面。
## 本文件就是内核的「表现层」：实现内核的 request() 请求清单（docs/kys-core-rules.md 第 7 节）。
##
## 坐标：HD 场景的格子 (x, z) = 原版场景坐标 (Sy, Sx)，格子编号 x + 64z。
## 行走：HD 主角连续移动；每进一个新格调内核 KysMap.enter_cell()（踩格事件、出口、跳转）；空格/回车或点事件格 = 调查。
## 原版大地图使用连续行旅，未重建的原版场景回退到 DOS 图层。苍龙逐日沿用独立的场景入口。
##
## 命令行（godot --path game -- …）：--scene N 直接进 N 号场景入口；--slot N 读第 N 槽（1 = 原版中期存档）；
##   --demo <脚本> 按脚本自动操作并截图（验证用，见 _demo）。
extends Node

## 内容包（原版 / 苍龙逐日）：同一套内核与界面，数据、剧情、场景、美术按包取
const PACKS := {"original": "res://core/data_dos", "dragon": "res://core/data_dragon"}
const PACK_NAMES := {"original": "金庸群俠傳", "dragon": "金庸群俠傳之蒼龍逐日"}
var pack := "original"
var DATA: String = PACKS["original"]
var SAVE_DIR: String = "user://saves/original"   ## 存档按包分目录，目录里 pack.txt 记包名（读档自动认版本）

var core: KysCore
var names := {}
var default_hero := ""   ## 内容包默认主角名（_use_pack 取自数据）
var naming = null        ## 起名界面（开着时）
var v2_world := preload("res://v2/overworld.gd").new()
var v2_entry := preload("res://v2/entry.gd").new()
var v2_stream := preload("res://v2/stream.gd").new()
const V2Library = preload("res://v2/library.gd")
var view = null          ## 当前 HD 场景（world/scene_view.gd）
var view_scene := -1
var busy := false        ## 内核正在执行（事件、换场景）：冻结行走与输入
var last_cell := -1
var last_dir := Vector2(0, -1)   ## 主角最近的移动方向（HD x, z），决定调查朝向
var initial_map: KysMap
var walk_snap := PackedByteArray()   ## 进场景时内核的可走格（HD 格子编号）；之后哪格变了就同步给行走器

## 界面
var ui: CanvasLayer
var box
var panel
var panel_box: Control
var toast: Node2D
var toast_text := ""
var toast_fade: Tween
signal box_closed(value)
const Inn = preload("res://play/inn/stage.gd")
const FerryHome := preload("res://play/ferry_home.gd")
const LeaveFix := preload("res://play/leave_fix.gd")
const Cheat = preload("res://play/cheat.gd")
const Journal = preload("res://play/inn/journal.gd")
var ensemble = preload("res://play/jianghu/ensemble.gd").new()
var opening_music := false
var inn = null
var inn_pin := -1
var inn_touch := false
var touch_forced := false   ## --touch 验证用：桌面上强制触屏布局，不被键鼠切回
var large_dialogue := false
var still_panels := false
var bag_selection := {}
var last_category := 3
var ui_preferences := "user://folio.cfg"
var scene_health := preload("res://v2/scene_health.gd").new()

func toggle_scene_compat() -> void:
	scene_health.toggle(self)

func scene_compat_enabled() -> bool:
	return view.surface_compat if view and view.has_method("set_surface_compat") else scene_health.manual

func set_still_panels(value: bool):
	still_panels=value
	_save_pref("view","reduce_motion",value)

const Letters := preload("res://play/letters.gd")
func set_simplified(on: bool) -> void:
	Letters.set_simplified(on,get_tree())
	_save_pref("view","simplified",on)

## 写一项界面设置：先读回已有各项再改这一项（整份重写会把其他设置冲掉）
func _save_pref(section: String, key: String, value) -> void:
	var config:=ConfigFile.new()
	config.load(ui_preferences)
	config.set_value(section,key,value)
	if config.save(ui_preferences)!=OK:_toast("未能記住設定，本次仍生效")

## 电脑全屏（适配线 12-19）：选单「全屏」、F11、Alt+Enter（Windows/Linux）、Cmd+Ctrl+F（Mac）同一个状态，记在偏好里下次沿用。
## 用 WINDOW_MODE_FULLSCREEN（无边框全屏）而非独占全屏：Mac 上它就是系统原生全屏（独立空间，同绿色按钮），Windows/Linux 切换快、
## 切走不黑屏不改分辨率；画面仍按窗口实际像素排版，满屏自适应规则不变。手机、平板没有这项。
func can_fullscreen() -> bool:
	return not OS.has_feature("mobile") and DisplayServer.get_name() != "headless"

func is_fullscreen() -> bool:
	return DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]

var _fullscreen_pref := false
func set_fullscreen(on: bool) -> void:
	if not can_fullscreen():return
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if on else DisplayServer.WINDOW_MODE_WINDOWED)
	_remember_fullscreen()

## 记下当前是否全屏（菜单、快捷键、Mac 绿色按钮改的都记）
func _remember_fullscreen() -> void:
	var on := is_fullscreen()
	if on != _fullscreen_pref:
		_fullscreen_pref = on
		_save_pref("view","fullscreen",on)
	if inn:inn.queue_redraw()

## 全屏快捷键：在窗口这一层认（任何界面都生效）。认出后把这次按键清成空键：窗口层信号之后引擎还会把同一个事件发给各界面，
## 不清的话 Alt+Enter 会同时当成「确认」。
func _fullscreen_keys(ev: InputEvent) -> void:
	if not ev is InputEventKey or not ev.pressed or ev.echo or not can_fullscreen():return
	var mac := OS.get_name() == "macOS"
	var hit: bool = ev.keycode == KEY_F11 or (not mac and ev.alt_pressed and ev.keycode in [KEY_ENTER, KEY_KP_ENTER]) or (mac and ev.meta_pressed and ev.ctrl_pressed and ev.keycode == KEY_F)
	if not hit:return
	set_fullscreen(not is_fullscreen())
	ev.keycode = KEY_NONE
	ev.physical_keycode = KEY_NONE

## 疾行（场景里跑步）：HUD 按钮与 Shift 同一个状态；记在 user://folio.cfg，不进存档（不影响内核对拍）
var dash := false

## 切换疾行。转身或刹车动画进行中不切（同 scene_view 原 Shift 的判断），返回是否切换了
func toggle_dash() -> bool:
	if view and view.walker and "h3" in view and view.h3:
		if view.walker.hero.run or view.h3.w > .001 or view.h3.one != null:
			return false
	dash = not dash
	if view and view.walker:
		view.walker.hero.running = dash
	_save_pref("move","dash",dash)
	return true

var inn_sample := false
var road_scale := 0.0
var presentation_count := 0
var cross_log := []   ## 诊断：行走途中踩到会触发的格子时怎么处理（walkcross 打印）
var story_route=preload("res://play/story/dispatch.gd").new()

var _box_value = null
var _box_waiting := false


func _ready() -> void:
	get_window().title = "金庸群侠小传"
	add_child(v2_stream)
	add_child(v2_entry)
	add_child(v2_world)
	_use_pack("original")
	Letters.restore(ui_preferences)
	var prefs:=ConfigFile.new()
	if prefs.load(ui_preferences)==OK:
		still_panels=bool(prefs.get_value("view","reduce_motion",false))
		dash=bool(prefs.get_value("move","dash",false))
		scene_health.manual=bool(prefs.get_value("view","scene_compat",false))
		_fullscreen_pref=bool(prefs.get_value("view","fullscreen",false))
	if can_fullscreen():
		if _fullscreen_pref and not is_fullscreen():DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN)
		get_window().window_input.connect(_fullscreen_keys)
		get_window().size_changed.connect(func():   ## Mac 绿色按钮、系统菜单改的：动画里尺寸先变、模式后报，动画完再认一次
			_remember_fullscreen()
			get_tree().create_timer(1.2).timeout.connect(_remember_fullscreen))
	Cheat.apply_saved()
	_build_ui()
	add_child(ensemble)
	var args := OS.get_cmdline_user_args()
	KysRand.srand(int(Time.get_unix_time_from_system() * 1000) & 0x7fffffff)
	touch_forced = args.has("--touch")
	# 电脑默认键鼠布局，碰了屏幕再切触屏（12-21：带触屏的 Windows 笔记本原先一启动就是触屏布局，且切不回键鼠）
	inn_touch = touch_forced or OS.has_feature("mobile")
	if args.has("--journey"):
		if args.has("--dragon"):_use_pack("dragon")
		inn_sample=true
		SAVE_DIR="user://samples/journey-dragon" if pack=="dragon" else "user://samples/journey"
		_new_core(0,DATA)
		core.event.openAllSubMap()
		if pack=="dragon" and args.has("--tour-all"):
			for site in core.save.Rscene:site.EnCondition=0
		core.save.Where=0
		core.save.Mx=229 if args.has("--harbor") else 286
		core.save.My=358 if args.has("--harbor") else 221
		if args.has("--shaolin"):
			var monastery=core.save.Rscene[93 if pack=="dragon" else 28]
			core.save.Mx=monastery.MainEntranceX1
			core.save.My=monastery.MainEntranceY1+1
		_world_map()
		return
	if args.has("--yuelai"):
		inn_sample = true
		await preload("res://play/inn/sample.gd").start(self)
		return
	if args.has("--demo"):
		_demo(args[args.find("--demo") + 1])
		return
	if args.has("--scene"):
		if args.has("--dragon"):
			_use_pack("dragon")
			SAVE_DIR="user://samples/dragon-scenes"
		_start_at_scene(int(args[args.find("--scene") + 1]), int(args[args.find("--slot") + 1]) if args.has("--slot") else 0)
		return
	if args.has("--slot"):
		_load_slot(int(args[args.find("--slot") + 1]), DATA)
		return
	await _warm_begin()
	if args.has("--no-opening") or args.has("--opening-tail") or Engine.get_meta("kys_opening_played", false) or not _resume_entry().is_empty():  ## 自动化测试或外挂片头已放过（含 App 启动页没资源包时先放了片头，launcher/launcher.gd）：直接进标题
		await _warm_wait()
		_title(args.has("--opening-tail"))
		return
	var watched := await _play_opening()
	if _warm != null and not _warm.is_done:
		watched = false   ## 进了载入页：标题不再接片头尾声
	await _warm_wait()
	_title(watched)


## The disk marker covers this driver's shader cache. Each new process
## must still create its own scene, battle and map drawing pipelines.
const WARM_MARK := "user://shader_warm.cfg"


## Exploration only requests resource prefetch for a migrated destination.
## Never instantiate a neighbouring scene just to compile its own shaders.
func prewarm_scene(snum: int) -> void:
	if core == null or snum < 0 or snum >= core.save.Rscene.size() or snum == view_scene:
		return
	var target := _scene_path(snum)
	if V2Library.enabled(target.get_basename()):
		if v2_stream.request(target, snum == inn_pin):_predict_cast(snum)
		return

## 大地图上从外部看路（不改 Codex 的 play/travel/road.gd）：每 0.25 秒读一次
##   inn_pin：road.depart 点「前往」时写入的目标场景 → 预热它
##   routes.here()：主角当前格 → 走到入口 4 格内就预热
func _watch_road(road: Node) -> void:
	var last_pin := -1
	var last_cell = null
	while is_instance_valid(road) and road == inn and road.is_inside_tree():
		if inn_pin != last_pin:
			last_pin = inn_pin
			v2_stream.unpin()
			if inn_pin >= 0:
				prewarm_scene(inn_pin)
		var r = road.get("routes")
		if r != null:
			var c: Vector2i = r.here()
			if c != last_cell:
				last_cell = c
				prewarm_near(c)
		await get_tree().create_timer(0.25).timeout

## 大地图上走到某个入口附近（4 格内）就预热它
func prewarm_near(cell: Vector2i) -> void:
	var r = inn.get("routes") if inn else null
	if r == null:
		return
	for dx in range(-4, 5):
		for dy in range(-4, 5):
			var id: int = r.site_at(cell + Vector2i(dx, dy))
			if id >= 0:
				prewarm_scene(id)
## 提示画面（读档时「正在讀取進度……」；首次运行预热已改用载入页 warm_page.gd）：界面通用的水墨底（binding.paper），正中一行淡淡的文楷「初次啟程，正在整理行囊……」
class _WarmHint extends Control:
	var caption:="初次啟程，正在整理行囊……"
	func _ready() -> void:
		mouse_filter = MOUSE_FILTER_STOP
		preload("res://play/battle_art.gd").prepare()   ## 水墨底的山水墨图（battle_art.ink）在这之前不一定已载入
		var label := Label.new()
		label.text = caption
		label.set_anchors_preset(PRESET_FULL_RECT)
		label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		label.add_theme_font_override("font", load("res://fonts/wenkai.ttf"))
		label.add_theme_font_size_override("font_size", maxi(18, roundi(minf(get_viewport_rect().size.x, get_viewport_rect().size.y) * 0.04)))
		label.add_theme_color_override("font_color", Color(1.0, 0.945, 0.835, 0.62))   ## 纸色（binding.PAPER）淡六成
		add_child(label)
	func _draw() -> void:
		## 先铺一层不透明的清屏色：水墨底本身约 98% 不透明，底下正在离屏预热的大地图、战斗会透出来；不预热时底下就是清屏色，看上去完全一样
		draw_rect(Rect2(Vector2.ZERO, size), RenderingServer.get_default_clear_color())
		preload("res://play/folio/binding.gd").paper(self, Rect2(Vector2.ZERO, size), true, false)


## 首次运行预热（线3；jhz 定：片头背后开始，片头完了还没做完就进载入页「江上孤舟」，真实进度条）。
## 标记按引擎、图形设备、着色器输入与资源档位区分（render-v2 的写法）；有标记的启动只做本进程的轻预热
var _warm: Node = null
var _shield: Control = null
func _warm_key() -> String:
	var ver: String = Engine.get_version_info().string
	ver += "|explore|" + preload("res://v2/warm/signature.gd").KEY
	ver += "|" + RenderingServer.get_current_rendering_driver_name() + "|" + RenderingServer.get_video_adapter_name()
	## 12-23：v1.1.7 换包修了 A12／A13 编不过的人物着色器，这些机器存下的着色器全部作废要重编，让它们重走一次预热（版本与引擎号没变，不会自己重走）
	if OS.get_name() == "iOS" and RegEx.create_from_string("A1[23]").search(RenderingServer.get_video_adapter_name()) != null: ver += "|slots"
	ver += "|compact" if OS.has_feature("lite_assets") or OS.has_feature("kys_app") else "|local"
	return ver

func _warm_tier() -> String:
	return "lite" if (OS.has_feature("mobile") or OS.get_environment("LITE") != "") else "full"   # 两档的管线不同，各记一份

func _warm_begin() -> void:
	v2_world.prepare(pack=="dragon")
	var cfg := ConfigFile.new()
	cfg.load(WARM_MARK)
	if cfg.get_value("warm", _warm_tier(), "") == _warm_key():
		v2_entry.prepare_menu(DATA,PACKS.dragon)
		if OS.get_environment("V2_PROCESS_WARM")!="0":
			v2_world.prime_view=true
			await preload("res://v2/warm.gd").prepare(self,_warm_tier()=="lite")
		return
	_shield = Control.new()   ## 透明护板：载入页放在里面，底下预热的大地图不会露出来
	_shield.set_anchors_preset(Control.PRESET_FULL_RECT)
	_shield.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ui.add_child(_shield)
	_warm = preload("res://play/first_warm.gd").new()
	add_child(_warm)
	_warm.start(self, _shield)

## 片头完了（或被跳过、或不放片头）：预热没做完就进载入页（真实进度），做完记标记、收起护板
func _warm_wait() -> void:
	if _warm == null:
		return
	_warm.allow()
	if not _warm.is_done:
		var page = preload("res://play/warm_page.gd").new()
		page.set_anchors_preset(Control.PRESET_FULL_RECT)
		_shield.add_child(page)
		page.bind(_warm)
		await _warm.finished
		await page.leave()
	if _warm.warmed:
		var cfg := ConfigFile.new()
		cfg.load(WARM_MARK)
		cfg.set_value("warm", _warm_tier(), _warm_key())
		cfg.save(WARM_MARK)
	_warm.queue_free()
	_warm = null
	_shield.queue_free()
	_shield = null
	v2_entry.prepare_menu(DATA,PACKS.dragon)



# ================================================================ 流程
func _notification(what: int) -> void:
	if what == NOTIFICATION_OS_MEMORY_WARNING:
		Inn.trim_chart(inn)
	elif what == NOTIFICATION_APPLICATION_PAUSED:
		MapGuard.finish()
		_background_save()
		get_tree().root.propagate_notification(NOTIFICATION_OS_MEMORY_WARNING)   ## 后台占内存越少越不容易被系统回收：放掉各处可重建的缓存（同内存告警）
	elif what == NOTIFICATION_APPLICATION_RESUMED:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(RESUME_MARK))   ## 进程活着回来了，不需要续玩

## 切后台续玩（2026-12-20）：手机系统会在后台回收占内存大的进程，回来时冷启动、重播片头、回到标题。
## 进后台时，游戏空闲（不在事件、战斗、换场景中）就把当前位置存进自动存档（第 11 槽）；无论存没存，只要该版本有自动存档就留续玩标记。
## 冷启动见到标记：跳过片头，标题第一项「繼續上次」读这份自动存档。进程没被回收（RESUMED）就删标记。
const RESUME_MARK := "user://resume.cfg"

func _background_save() -> void:
	if core == null or not PACKS.has(pack) or not SAVE_DIR.begins_with("user://saves/"):
		return
	if not (is_instance_valid(view) or is_instance_valid(inn)):   ## 标题、片头、取名时不算在玩
		return
	if not busy and not _restoring_slot:
		_save_game()
	if not FileAccess.file_exists(SAVE_DIR + "/dos11_R.bin"):
		return
	var c := ConfigFile.new()
	c.set_value("resume", "pack", pack)
	c.set_value("resume", "dir", SAVE_DIR)
	c.save(RESUME_MARK)

## 安卓返回（play/retreat.gd）：此刻没有界面可退、可以问「再返回一次，退出遊戲」。剧情、战斗、弹出的面板里一律 false，返回只当 Esc
func can_leave() -> bool:
	if busy or _box_waiting or _restoring_slot or panel.visible:
		return false
	for n in ui.get_children():
		if n.get_script() in [preload("res://play/title/return.gd"), preload("res://play/opening/opening.gd")]:
			return true
	if not is_instance_valid(inn) or not inn.visible:
		return false
	if inn.page == "road":
		return inn.study < 0 and not inn.vista and not inn.overview
	return inn.page == "hud"

func _resume_entry() -> Dictionary:
	var c := ConfigFile.new()
	if c.load(RESUME_MARK) != OK:
		return {}
	var p := String(c.get_value("resume", "pack", ""))
	var d := String(c.get_value("resume", "dir", ""))
	if not PACKS.has(p) or not FileAccess.file_exists(d + "/dos11_R.bin"):
		return {}
	return {"pack": p, "dir": d}

func _use_pack(id: String) -> void:
	if pack != id:
		Inn.trim_chart(inn)
		v2_world.drop()
		v2_entry.change_pack()
		v2_world.prepare(id=="dragon")
		v2_stream.cancel()
	inn_pin = -1
	road_scale = 0.0
	inn_sample = false
	pack = id
	DATA = PACKS[id]
	SAVE_DIR = "user://saves/" + id
	names = JSON.parse_string(FileAccess.get_file_as_string(DATA + "/names.json"))
	## 默认主角名取内容包数据（0 号人物）。苍龙数据里是 1 个字的「資」：kys-pascal 以 2 字节名为「待起名」标记，
	## 不是真名，按演出线一贯写法显示「少俠」（2026-12-17 定）。
	default_hero = names.role[0] if String(names.role[0]).length() > 1 else "少俠"


## 主角名：存档里玩家起的名字（UTF-8），没有就用默认名。写进 names.role[0]，对白名牌、同行、战斗等显示都从这里取
func _apply_hero_name() -> void:
	names.role[0] = core.save.hero_name if core and core.save.hero_name != "" else default_hero


## 场景的 HD 版：按「版本 + 场景号」取。原版 world/sNNN；苍龙 world_dragon/sNNN（场景线后续做，没有就走占位）
func _scene_path(snum: int) -> String:
	if pack == "original":
		return "res://world/s%03d.tscn" % snum
	return "res://world_%s/s%03d.tscn" % [pack, snum]


## 片头（play/opening/opening.gd）：播完返回 true（标题菜单按 --opening-tail 的方式延迟淡入，接片头最后一帧的画）；
## 被跳过或没有片头文件返回 false（菜单直接出现）
func _play_opening() -> bool:
	_clear_view()
	panel.hide()
	var op = preload("res://play/opening/opening.gd").new()
	ui.add_child(op)
	ensemble.cover(true)   ## 片头自带原声：期间压住游戏配乐（重看片头时标题配乐正在放）
	await op.run()
	ensemble.cover(false)
	var watched: bool = op.stream != null and not op.get("_skipped")
	op.queue_free()
	return watched


func _title(hold := false) -> void:
	_clear_view()
	_use_pack("original")
	panel.hide()
	var title_screen := preload("res://play/title/return.gd").new()
	ensemble.title()
	title_screen.focused.connect(ensemble.cue.bind("focus"))
	title_screen.focused.connect(func():
		v2_entry.prefer(PACKS.dragon if title_screen.selected_index==title_screen.major-1 else PACKS.original))
	title_screen.selected.connect(ensemble.cue.bind("start"))
	title_screen.settings.connect(sound_settings.bind(title_screen))
	ui.add_child(title_screen)
	var choices := []
	var resume := _resume_entry()
	if not resume.is_empty():   ## 上次在后台被系统回收：第一项接着玩（见 _background_save）
		choices.append(["繼續上次", func(): DirAccess.remove_absolute(ProjectSettings.globalize_path(RESUME_MARK)); _use_pack(resume.pack); _load_slot(11, resume.dir)])
	choices += [
		["新的人生 · 原版", func(): _use_pack("original"); _new_game()],
		["新的人生 · 蒼龍逐日", func(): _use_pack("dragon"); _new_game()],
		["讀取存檔", func(): _save_picker()],
		["聲音設置", null],
		["重看片頭", func(): _title(await _play_opening())],
	]
	if OS.has_feature("development") or OS.get_cmdline_user_args().has("--dev"):
		choices.append(["讀取原版中期存檔", func(): _use_pack("original"); _load_slot(1, DATA)])
		choices.append(["高清場景調試 · 原版", func(): _scene_picker()])
	title_screen.major = 3 if not resume.is_empty() else 2
	title_screen.present(choices,hold)
	v2_stream.request(_scene_path(70))


## 读档：列出各版本的存档（自动存档第 11 槽），版本由存档目录里的 pack.txt 认出
func _save_picker() -> void:
	var items := []
	for id in PACKS:
		var dir: String = "user://saves/" + String(id)
		if FileAccess.file_exists(dir + "/dos11_R.bin"):
			var marked: String = FileAccess.get_file_as_string(dir + "/pack.txt").strip_edges() if FileAccess.file_exists(dir + "/pack.txt") else String(id)
			var pid: String = marked if PACKS.has(marked) else id
			var hero: String = FileAccess.get_file_as_bytes(dir + "/dos11_N.bin").get_string_from_utf8() if FileAccess.file_exists(dir + "/dos11_N.bin") else ""
			items.append(["%s　%s自動存檔" % [PACK_NAMES[pid], (hero + "　") if hero != "" else ""], func(): _use_pack(pid); _load_slot(11, "user://saves/" + pid)])
		for i in 3:
			var entry = Journal.read_slot(dir,i,id)
			if entry:
				var who: String = (String(entry.hero) + "　") if entry.get("hero", "") != "" else ""
				items.append(["%s　%s%s　第 %d 欄    ·    %s    ·    %d 人同行" % [PACK_NAMES[id],who,entry.location,i+1,entry.date,entry.team],func(): _use_pack(entry.edition); _load_inn(entry)])
	match SaveFolder.mode():
		"open": items.append(["　打開存檔資料夾　可拷出備份，也可放入別處的存檔", func(): open_save_folder(); _save_picker()])
		"zip":
			if SaveFolder.any(): items.append(["　備份存檔　存到手機的「下載」資料夾", func(): await backup_saves(); _save_picker()])
			items.append(["　還原存檔　選取先前備份的檔案", func(): _save_picker(); _pick_backup()])
	items.append(["返回", func(): _title()])
	_panel("讀取存檔", items)


const SaveFolder := preload("res://play/save_folder.gd")

func open_save_folder() -> void:
	if not SaveFolder.open(): _toast("打不開存檔資料夾")


## 安卓：存档打包到「下載」。游戏内选单与标题「讀取存檔」共用
func backup_saves() -> void:
	var path := SaveFolder.backup() if SaveFolder.any() else ""
	if path != "":
		await _notice("存檔已備份到手機的「下載 › %s」資料夾：\n%s\n換手機、重裝遊戲，或要把存檔傳給別人，用這個檔案即可。" % [SaveFolder.OUT, path.get_file()])
	elif SaveFolder.any():
		await _notice("備份沒有成功：寫不進「下載」資料夾，請檢查儲存空間和檔案權限。")
	else:
		await _notice("還沒有存檔，請先記錄進度。")


## 从游戏内选单进来：收起下层再弹提示，看完回选单
func backup_from_menu() -> void:
	if busy: return
	busy = true
	_cover_lower(true)
	await backup_saves()
	_cover_lower(false)
	busy = false


func _notice(text: String) -> void:
	await _choose(text, ["知道了"])


func _pick_backup() -> void:
	DisplayServer.file_dialog_show("選擇存檔備份（.zip）", SaveFolder.out_dir(), "", false, DisplayServer.FILE_DIALOG_MODE_OPEN_FILE, PackedStringArray(),
		func(ok: bool, paths: PackedStringArray, _filter: int):
			if ok and not paths.is_empty(): _restore_backup.call_deferred(paths[0]))


func _restore_backup(source: String) -> void:
	panel.hide()
	var ids := SaveFolder.stage(source)
	if ids.is_empty():
		await _notice("這個檔案不是存檔備份，或者已經損壞。現有存檔沒有動。")
	elif await _choose("還原%s的存檔？%s" % ["、".join(ids.map(func(id): return {"original": "原版", "dragon": "蒼龍逐日"}[id])),
			"\n手機上現有的這部分存檔會被換掉，換之前先自動備份一份。" if SaveFolder.any() else ""], ["還原", "取消"]) == 0:
		if SaveFolder.any() and SaveFolder.backup("-還原前") == "":
			await _notice("現有存檔備份不成功，沒有還原。請檢查儲存空間和檔案權限。")
		elif SaveFolder.commit(ids):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(RESUME_MARK))   ## 续玩标记指的是换掉的旧存档
			_toast("存檔已還原")
		else:
			await _notice("還原沒有成功，現有存檔沒有動。")
	_save_picker()


func _load_inn(entry) -> void:
	if not Journal.valid(entry.dir,entry,pack):
		if not inn:_save_picker()
		_toast("進度無法讀取，請選擇其他記錄")
		return
	inn_pin = int(entry.get("pin",-1))
	await _load_slot(1,entry.dir)


func _save_game() -> void:
	core.save.save_files(SAVE_DIR, 11)
	var f := FileAccess.open(SAVE_DIR + "/pack.txt", FileAccess.WRITE)
	f.store_string(pack)


func _scene_picker() -> void:
	var items := []
	for s in _hd_scenes():
		items.append(["%d %s" % [s, names.scene[s]], func(): _start_at_scene(s, 0)])
	items.append(["返回", func(): _title()])
	_panel("高清場景調試", items)


func _hd_scenes() -> Array:
	var out := []
	for s in names.scene.size():
		if ResourceLoader.exists(_scene_path(s)):
			out.append(s)
	return out


func _exit_tree() -> void:
	if not core:
		return
	core.event.battle_override = Callable()
	core.event.battle_factory = Callable()
	core.event.api = null
	if KysEvent.inst == core.event:
		KysEvent.inst = null
		KysCore._cache.clear()
	if KysSave.inst == core.save:
		KysSave.inst = null


func _new_core(slot: int, dir: String, first_scene: int = -1) -> void:
	_start_core(first_scene, false)
	_bind_core(slot, dir, false)


func _start_core(first_scene:int, restoring:bool) -> void:
	# A staged instance has never seen a save or run an event. Keep it until
	# the kernel has decoded the actual destination of the selected slot.
	if not restoring and (first_scene<0 or not v2_stream.is_pending(_scene_path(first_scene))):
		v2_stream.cancel()
	bag_selection.clear()
	last_category=3
	if core:
		# Release the old event/API and battle factory reference cycles on reload.
		core.event.battle_override = Callable()
		core.event.battle_factory = Callable()
		core.event.api = null
	ensemble.begin()
	opening_music = false
	if v2_entry.events.available(DATA):v2_entry.events.tables(DATA)
	core = KysCore.new(DATA, self, 0)
	_walk_cells.clear()
	v2_entry.discard()


func _bind_core(slot:int, dir:String, restoring:bool) -> void:
	# Keep only the original pack's initial S/D, before loading a save or running
	# a script. The dragon scene loader already starts from the live walk grid.
	initial_map = null
	if pack == "original":
		var base := KysSave.new()
		base.S = core.save.S.slice(0, core.save.SceneAmount * KysSave.S_SCENE * 2)
		base.D = core.save.D.slice(0, core.save.SceneAmount * KysSave.D_SCENE * 2)
		initial_map = KysMap.new(base, null, null)
	if slot != 0 or dir != DATA:
		core.save.load_files(dir, slot)
	core.map.rebuild_entrance()
	_apply_hero_name()
	core.event.battle_override = _battle
	ensemble.foley.bind_core(core,pack)
	story_route.install(self)
	v2_entry.events.begin()
	if core.save.Where==1:v2_entry.events.scene(core.save,core.save.CurScene)
	# The new game's kernel reloads slot zero before the roll sheet. Build
	# travel routes only after that reload and its entrance table are final.
	if not naming:v2_entry.prepare_routes(core.map,restoring and core.save.Where==0)


## 剧情战斗：建战斗舞台（盖在场景上方），挂战斗线的出招演出，内核按原版规则打完再收起
func _battle(battlenum: int, getexp: int) -> bool:
	if inn and not inn.world:
		await inn.scene_score.flush(inn)
		inn.scene_score.release_view(inn)
	var b := KysBattle.new(core.save, core.event, self)
	var layer := CanvasLayer.new()
	layer.layer = 5
	add_child(layer)
	var stage = preload("res://play/battle_stage.gd").new()
	var where: String = names.scene[core.save.CurScene] if core.save.CurScene >= 0 and core.save.CurScene < names.scene.size() else "野外"
	stage.setup(b, self, "%s　第 %d 戰" % [where, battlenum])
	stage.pack = pack
	layer.add_child(stage)
	ensemble.cover(true)
	stage.underlay.cover(view)
	Engine.time_scale = Cheat.battle_speed()   ## 金手指「战斗速度」：只加快画面时间，规则不变
	var r: bool = await b.Battle(battlenum, getexp)
	Engine.time_scale = 1.0
	stage.underlay.restore()
	ensemble.cover(false)
	layer.queue_free()
	return r


func _new_game() -> void:
	if view or inn:_clear_view()
	# Form input needs only the edition default. Use that time to prepare
	# resources, without starting gameplay or changing any save until confirmed.
	v2_entry.prepare(DATA)
	v2_stream.request(_scene_path(70),true)
	var chosen:=await _ask_name()
	if demo_auto or DisplayServer.get_name()=="headless":
		_new_core(0, DATA, 70)
	else:
		# Keep the submitted form in place until the first roll can be drawn.
		# No kernel, RNG call or save mutation before a name has been accepted.
		busy=true
		v2_entry.confirm()
		var pending_since:=Time.get_ticks_msec()
		while v2_entry.scripts_pending():
			if Time.get_ticks_msec()-pending_since>160:naming.hint.text="正在整理行囊……"
			await get_tree().process_frame
		if KysCore._cache.get("dir","")!=DATA:
			v2_entry.events.tables(DATA)
			await get_tree().process_frame
		_start_core(70,false)
		await get_tree().process_frame
		_bind_core(0,DATA,false)
		# Keep the locked form through story binding. The kernel reloads
		# its initial DOS state before rolling, which needs its own frame.
		await get_tree().process_frame
	v2_stream.request(_scene_path(KysMap.BEGIN_SCENE),true)
	core.save.hero_name = chosen
	_apply_hero_name()
	if not demo_auto and DisplayServer.get_name()!="headless":
		var opening:=preload("res://play/story/painting.gd").opening_path(pack,KysMap.BEGIN_EVENT,get_viewport().get_visible_rect().size)
		v2_entry.illustration.request(opening)
	await _run_kernel(func(): await core.map.new_game(DATA))
	v2_entry.release_illustration()


## 起名（同 kys-pascal：新游戏先起名，再掷属性、进开场剧情）。演示时直接用默认名，除非演示脚本用 namewait 接管
func _ask_name() -> String:
	if demo_auto and not demo_naming:
		return default_hero
	var n := preload("res://play/title/naming.gd").new()
	naming = n
	ui.add_child(n)
	n.present(default_hero)
	var v: String = await n.named
	if demo_auto or DisplayServer.get_name()=="headless":
		naming=null
		n.queue_free()
	else:
		n.field.release_focus()
		n.field.editable=false
		n.ok.disabled=true
		n.reset.disabled=true
		n.process_mode=Node.PROCESS_MODE_DISABLED
	return v


var _restoring_slot:=false

func _load_slot(slot: int, dir: String) -> void:
	if _restoring_slot:return
	var selected:="%s/dos%d_R.bin" % [dir,slot]
	if not FileAccess.file_exists(selected):
		await _say("沒有這個存檔。")
		_title()
		return
	# A new save may enter the same map. Rebind each pack to the saved
	# collision, event layers and object transforms, never the previous tween.
	_restoring_slot=true
	busy=true
	# Cover the clear colour when a title button has already closed the menu.
	# Place this under both the map and scene so it never blocks live dialogue.
	var paper:CanvasLayer
	if DisplayServer.get_name()!="headless":
		paper=CanvasLayer.new()
		paper.layer=-16
		var hint:=_WarmHint.new()
		hint.caption="正在讀取進度……"
		add_child(paper)
		paper.add_child(hint)
		hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	# Read only the destination hint in the selected DOS header. It starts
	# immutable resource IO concurrently with scripts. KysSave.load_files
	# remains authoritative for the scene, live actors and all gameplay.
	var header=FileAccess.open(selected,FileAccess.READ)
	if header and header.get_length()>=4:
		header.seek(2)
		var destination:int=header.get_16()-1
		header.close()
		if destination>=0 and destination<names.scene.size():
			v2_stream.approach(_scene_path(destination))
		elif destination==-1 and not demo_auto:
			v2_stream.cancel()
			v2_world.prepare_view(pack=="dragon")
	v2_entry.prepare(DATA)
	v2_entry.confirm()
	while v2_entry.scripts_pending():
		await get_tree().process_frame
	if is_instance_valid(view) or is_instance_valid(inn):
		_clear_view()
		# Release the old viewport before the next kernel allocates its save.
		if paper:await get_tree().process_frame
	# Keep the restore cover and input lock until the real save and cast are
	# bound. No speculative kernel or gameplay script runs on a worker.
	if paper and not core and KysCore._cache.get("dir","")!=DATA:
		# Let the cover and edition switch present before decoding static
		# tables. On fast restores both used to land in the same frame.
		await get_tree().process_frame
		v2_entry.events.tables(DATA)
		await get_tree().process_frame
	_start_core(-1, true)
	if paper:await get_tree().process_frame
	_bind_core(slot, dir, true)
	if core.save.Where==1:
		if paper:await get_tree().process_frame
		if not v2_stream.approach(_scene_path(core.save.CurScene)):v2_stream.cancel()
	else:
		v2_stream.cancel()
		if core.save.Where==0 and not demo_auto:
			v2_world.prepare_view(pack=="dragon")
			v2_world.prepare_return(Vector2i(core.save.Mx,core.save.My),road_scale)
			while v2_entry.routes_pending() or v2_world.is_preparing_view():
				await get_tree().process_frame
	ensemble.cue("load")
	LeaveFix.repair(core, pack)   ## KysFix F20：补正传送离开冰火岛卡住的老存档
	LeaveFix.siege(core, pack)    ## KysFix F21：光明顶乱序后前厅残留的六大派
	LeaveFix.yanziwu(core, pack)  ## KysFix F24：跳过无量山洞进过燕子坞客厅的老存档补开门
	LeaveFix.wudu(core, pack)     ## KysFix F25：没打门口苗人就进过五毒教的老存档补开门
	LeaveFix.women(core, pack)    ## KysFix F26：练过辟邪、葵花的女角色性别改回女
	var regained := LeaveFix.lingjiu(core, pack)   ## KysFix F27：灵鹫宫石室拿错书的老存档补八荒六合功
	await _run_kernel(func(): await core.map.after_load())
	if regained and inn:
		inn.tip_item("補回  八荒六合功  × 1", inn.item_pic(79, true))
	if is_instance_valid(paper):
		# A scene attached from process_frame may not yet have a composited
		# canvas. Allow the first full scene and UI draw before dropping paper.
		await RenderingServer.frame_post_draw
		await RenderingServer.frame_post_draw
		paper.queue_free()
	_restoring_slot=false


func _start_at_scene(s: int, slot: int) -> void:
	# Preview and scene picker entry have no naming or restore sheet to
	# separate core creation from the first commit of the live scene.
	if not core and not demo_auto and DisplayServer.get_name()!="headless":
		busy=true
		v2_stream.approach(_scene_path(s))
		_start_core(s,false)
		await get_tree().process_frame
		_bind_core(slot,DATA,false)
		await get_tree().process_frame
	else:
		_new_core(slot, DATA, s)
	if pack in ["original","dragon"] and not demo_auto:
		var sc=core.save.Rscene[s]
		if sc.MainEntranceX1>0:
			var plan=preload("res://play/travel/routes.gd")
			for dir in plan.DIRECTIONS:
				var foot=Vector2i(sc.MainEntranceX1,sc.MainEntranceY1)-dir
				if plan.inside(foot) and not plan.blocked(foot.x,foot.y,core.map.Entrance):
					core.save.Mx=foot.x
					core.save.My=foot.y
					core.save.InShip=int(KysMap.water_tile(KysMap.Earth[foot.x*plan.SIZE+foot.y]))
					break
	await _run_kernel(func(): await core.map.debug_enter_scene(s))


## 执行一段内核逻辑：期间冻结行走；结束后按内核状态同步画面
func _run_kernel(f: Callable) -> void:
	ensemble.foley.party=core.save.TeamList.duplicate()
	busy = true
	if view and view.walker:
		view.walker.cancel()
		view.walker.axes = Vector2i.ZERO
	await f.call()
	busy = false
	await _after_kernel()


func _after_kernel() -> void:
	## KysFix F19、F28：剧情拿走装备或秘笈后件数不够，多出的人已被卸下（停修），这里告诉玩家
	if core and not core.event.unequipped.is_empty():
		var lines := []
		for pair in core.event.unequipped:
			lines.append(("%s 的「%s」已停修" if core.save.Ritem[pair[1]].ItemType == 2 else "%s 的「%s」已卸下") % [names.role[pair[0]], names.item[pair[1]]])
		core.event.unequipped.clear()
		_toast("　".join(lines) + "（持有件數不足）")
	if view:
		view.focus = null
	if fade_rect and fade_rect.modulate.a > 0.0:
		_fade(0.0)
	var s := core.save
	if s.Where == 3 and ending_shown:  ## 结局演出已放完，直接回标题
		ending_shown = false
		_title()
		return
	if s.Where >= 3:
		if inn:inn.hide()
		await _box("敗北" if s.Where==4 else "江湖再會",["回到標題"],"defeat" if s.Where==4 else "end")
		_title()
		return
	if s.Where == 0:
		if inn and inn.world and inn.core==core:return
		_world_map()
		return
	if s.Where == 1:
		if view_scene != s.CurScene:
			await _show_scene(s.CurScene)
		_sync_view()


# ================================================================ 场景
func _clear_view() -> void:
	if inn:
		if not inn.world:inn.scene_score.finish(inn)
		v2_world.release(inn.get_instance_id())
		inn.hide()
		inn.process_mode = Node.PROCESS_MODE_DISABLED
		inn.queue_free()
		inn = null
	if view:
		view.queue_free()
		view = null
	view_scene = -1


func _event_pictures(snum:int) -> Dictionary:
	var pics:={}
	for e in 200:
		var pic:=core.save.ddata(snum,e,5)
		pics[e]=pic/2 if pic>=0 else -1
	return pics

func _predict_cast(snum:int) -> void:
	if core:v2_entry.events.scene(core.save,snum)
	if core and v2_stream.is_pending(_scene_path(snum)) and (pack=="dragon" or FileAccess.file_exists("res://world/s%03d/cast.json"%snum)):
		v2_stream.predict_cast(_scene_path(snum),_event_pictures(snum))

func _black_handoff() -> bool:
	return busy and not demo_auto and fade_rect!=null and fade_rect.visible and fade_rect.modulate.a>=.999 and DisplayServer.get_name()!="headless"


func _show_scene(snum: int, opening_sheet := false) -> void:
	var path := _scene_path(snum)
	var first_roll:bool=opening_music and not demo_auto and box.visible and box.page=="roll"
	var covered:=busy and not demo_auto and DisplayServer.get_name()!="headless" and (first_roll or _restoring_slot or _black_handoff())
	# Naming, rerolls or an interrupted trip may outlive the speculative
	# request. Reissue only after the kernel has committed to this scene.
	if covered and not v2_stream.is_pending(path):v2_stream.approach(path)
	_predict_cast(snum)
	if covered and v2_stream.is_pending(path) and core.save.CurScene==snum:
		# Prime the live collision snapshot before Dragon's _ready. It still
		# validates both layers on mount, including edits made by scripts.
		_kernel_walk()
	# An authorized entrance has already started fading. Keep pumping frames
	# until the same request hands off, so a late arrival never loads twice.
	if busy and v2_stream.is_pending(path) and not v2_stream.can_present(path):
		v2_stream.approach(path)
		while v2_stream.is_pending(path) and not v2_stream.can_present(path):
			await get_tree().process_frame
	_clear_view()
	panel.visible = false
	var scene = core.save.Rscene[snum]
	core.event.ExitSceneMusicNum = scene.ExitMusic
	ensemble.enter(snum, names.scene[snum], scene.EntranceMusic, pack=="dragon" and opening_music)
	opening_music = false
	# Finish the old tree and audio change before attaching the new one.
	# Opening audio already started at roll confirmation.
	if covered and not first_roll:await get_tree().process_frame
	view_scene = snum
	var show_inn := not demo_auto or (demo_inn and not opening_sheet)
	var prepared = v2_stream.take(path)
	if prepared != null:
		view = prepared
	elif ResourceLoader.exists(path):
		view = (load(path) as PackedScene).instantiate()
	elif show_inn:
		view = preload("res://play/travel/classic.gd").new()
		view.setup(core, _kernel_walk())
	else:
		_no_hd_scene(snum)
		return
	if show_inn: view.render_size = Inn.resolution(get_viewport().get_visible_rect().size)
	if scene_health.manual and view.has_method("set_surface_compat") and view.v2_phase<2:
		view.surface_compat = true
	add_child(view)
	move_child(view, 0)
	if scene_health.manual and view.has_method("set_surface_compat") and not view.surface_compat:
		view.set_surface_compat(true)
	if view.walker:
		view.walker.hero.running = dash   ## 疾行设置跨场景、跨读档、跨重启保持
		view.walker.cross = _on_cross
		view.walker.avoid = _avoid_cells   ## 点击寻路尽量绕开剧情踩格（walker.gd route）
		view.walker.hard = _exit_cells     ## 点击寻路绝不经过出口、跳转格（终点本身除外）
	view.input_hook = _on_view_input
	view.unlock_hook = _on_unlock
	# Original HD scenes carry the authored initial walk grid. Diff against
	# the initial DOS state so changes made elsewhere survive travel and reload.
	if initial_map and not view.has_method("project_cell"):
		initial_map.save.CurScene = snum
		walk_snap = _kernel_walk(initial_map)
		# 有些网页场景预先放开了守门人。先补回原版初始阻挡，之后由内核差量负责让路与复位。
		var wk: String = view.walker.walkable
		for c in 4096:
			if walk_snap[c] or wk[c] != "1":
				continue
			var ev := initial_map.save.sdata(snum, 3, c / 64, c % 64)
			if ev >= 0 and initial_map.save.ddata(snum, ev, 0) == 1:
				wk[c] = "0"
		view.walker.walkable = wk
	else:
		walk_snap = _kernel_walk()
	_close_story_doors(snum)
	if show_inn:
		# Only during a covered handoff. Draw the real geometry once before
		# attaching visitors, with no input, movement or visible partial scene.
		var guests = null
		if prepared and covered:
			var screens:Array[CanvasLayer]=[]
			for layer in view.get_children():
				if not first_roll and layer is CanvasLayer and layer.visible:
					screens.append(layer)
					layer.hide()
			var active:bool=view.interactive
			view.interactive=false
			# process_frame can fire before any pixels reach the screen when
			# confirmation arrives from input. The roll sheet covers layer 1.
			if first_roll:
				await RenderingServer.frame_post_draw
				await get_tree().process_frame
			# Actors are children of this view, even if the game is closed
			# between frames. No unparented UI or reused live rig is held.
			guests=preload("res://play/guren/fellowship.gd").new()
			guests.prop_meshes=v2_world.guest.prop_meshes
			guests.attach_scene(view,self,core.save,snum)
			# A return or restore keeps exactly one covered frame. On first
			# entry the roll sheet also covers initial prop construction.
			await get_tree().process_frame
			view.interactive=active
			for layer in screens:layer.show()
		_mount_inn(guests)
		if view.get("v2_active") and not demo_auto:
			_prepare_road_after_mount(view.get_instance_id())
			scene_health.monitor.call_deferred(self,view)
		if first_roll:
			box.hide()
			box.process_mode=Node.PROCESS_MODE_INHERIT
	elif opening_sheet:
		# Automated opening dialogue uses the stand-alone controls, but still
		# needs the same room, framing and actor positions as the playable scene.
		view.width = 10.8 if get_viewport().size.y > get_viewport().size.x else 13.8
	else:
		_toast(names.scene[snum])
	if scene.JumpScene >= 0:
		prewarm_scene(scene.JumpScene)


# Don't interrupt a cutscene or replace a live dialogue. Reload the current
# view only, without repeating a scene's entrance event or loading a save.
func scene_render_warning(source) -> void:
	while is_instance_valid(source) and view==source and is_instance_valid(inn):
		if not busy and not _box_waiting and inn.page=="hud":break
		await get_tree().process_frame
	if not is_instance_valid(source) or view!=source or not is_instance_valid(inn):return
	var message := "場景未能正常顯示。可重新載入，若仍有問題請檢查資源包。"
	var retry := await _choose(message,["重新載入場景","稍後處理"])
	if retry==0 and not busy and is_instance_valid(source) and view==source and core.save.Where==1:
		await _run_kernel(func(): await _show_scene(core.save.CurScene))

# The first map shader can take a whole frame. Start it after both the
# scene and visitors are attached. Discard a superseded scene's request.
func _prepare_road_after_mount(owner_id:int) -> void:
	await get_tree().process_frame
	if is_instance_valid(view) and view.get_instance_id()==owner_id:
		v2_world.prepare_view(pack=="dragon",Vector2i(core.save.Mx,core.save.My))


func _mount_inn(guests=null) -> void:
	inn = preload("res://play/travel/road.gd").new() if view==null else Inn.new()
	if guests:inn.friends=guests
	inn.bind(self)
	ui.add_child(inn)
	if view == null:
		_watch_road(inn)
	if fade_rect:ui.move_child(fade_rect,-1)


## 内核 → 画面：主角位置、事件贴图（场景人物在不在场）

## 剧情门格（play/story_doors.json：剧情脚本 setsubmaplayerdata 改过的建筑层格）：HD 行走图跟内核当前状态关门。
## 场景线手调的行走图可能把门画成可走（原版光明顶大门 29,47 内核开局关着、要地道 90 才拆）：玩家能提前穿门，
## 先打了 96–98 的六大派（82），之后 90 又把围攻阵摆回来，六大派打两次、前厅残留（jhz 12-20 实玩）。
## 门开时由 _sync_view 的内核差量打开。主角已经站在门里面（旧存档已穿过去）时不关，免得困住。
const STORY_DOORS := preload("res://play/story_doors.json")
func _close_story_doors(snum: int) -> void:
	var cells: Array = STORY_DOORS.data.get(pack, {}).get(str(snum), [])
	if cells.is_empty() or not view or not view.walker or core.save.CurScene != snum:
		return
	var w: Walker = view.walker
	var now := _kernel_walk()
	var wk: String = w.walkable
	var shut := []
	for c in cells:
		if wk[c] == "1" and not now[c]:
			wk[c] = "0"
			shut.append(int(c))
	if shut.is_empty():
		return
	## 关门后主角还走得到出口、跳转格或正门才关
	var sc: KysRecords.Scene = core.save.Rscene[snum]
	var outs := []
	for k in 3:
		if sc.ExitX[k] >= 0 and sc.ExitY[k] >= 0 and (sc.ExitX[k] > 0 or sc.ExitY[k] > 0): outs.append(sc.ExitY[k] + 64 * sc.ExitX[k])
	if sc.JumpScene >= 0: outs.append(sc.JumpY1 + 64 * sc.JumpX1)
	outs.append(sc.EntranceY + 64 * sc.EntranceX)
	var old := w.walkable
	w.walkable = wk
	var region := {}
	for q in w.flood(core.save.Sy + 64 * core.save.Sx).q: region[q] = true
	for o in outs:
		for d in [0, -64, 64, -1, 1]:
			if region.has(o + d):
				return
	w.walkable = old

func _sync_view() -> void:
	if view == null or view.walker == null:
		return
	var s := core.save
	var w: Walker = view.walker
	if Walker.id(w.hero.x, w.hero.z) != s.Sy + 64 * s.Sx:
		w.cancel()
		w.hero.x = float(s.Sy)
		w.hero.z = float(s.Sx)
	last_cell = w.here()
	## 剧情改了场景图层（开门、搬走障碍……）：只同步内核里变了的格子，场景线自己调过的格子不动
	var now := _kernel_walk()
	if now != walk_snap and walk_snap.size() == 4096:
		var wk: String = w.walkable
		for c in 4096:
			if now[c] != walk_snap[c]:
				wk[c] = "1" if now[c] else "0"
		w.walkable = wk
		walk_snap = now
	# Scene picture numbers are half of the DOS values. A negative value
	# always means absent and must never truncate to zero.
	var pics:=_event_pictures(s.CurScene)
	## 人物在不在场、补回家具、069/071 场景卡片与宝箱开盖，全由场景线的 apply_event_pics 按统一口径判定（2026-12-17 收进去）
	view.apply_event_pics(pics)
	if view.has_method("apply_layer_cells"):view.apply_layer_cells(func(l, x, y): return s.sdata(s.CurScene, l, y, x))   ## 剧情改图层：068 推拉门（建筑层）、021 程英显路（地面层），场景线按格值呈现
	## 事件挪位（原版 ModifyEvent 改事件坐标，如 058 衡山派事件 181 让守门弟子让开）：D[9]、D[10] 即场景格 HD [x, z]（内核事件层按 S[3][D10][D9] 存），场景线负责平移模型
	var cells := {}
	for e in 200:
		cells[e] = [s.ddata(s.CurScene, e, 9), s.ddata(s.CurScene, e, 10)]
	view.apply_event_cells(cells)
	if s.CurScene in [33,40]:preload("res://play/story/props.gd").sync(view,s,pack)
	if s.CurScene==20 and pack=="original":preload("res://play/story/apiary.gd").sync(view,s)
	if inn and not inn.world:inn.build_people()
	if view.has_method("_presence_list"):
		var occupied := PackedVector2Array()
		var standing := {}
		var anchors := {}
		for it in view._presence_list():
			for nd in it.nodes:
				if nd.visible:
					var p := Vector2(nd.position.x, nd.position.z)
					occupied.append(p)
					var c := Walker.id(p.x, p.y)
					if c < 0 or c >= 4096 or w.walkable[c] != "1":
						continue
					var cell: Array = cells[it.ev]
					var origin := Walker.id(cell[0], cell[1])
					if origin >= 0 and origin < 4096 and w.walkable[origin] == "0":
						anchors[p] = Vector2(cell[0], cell[1])
					elif c == origin and s.sdata(s.CurScene, 3, c / 64, c % 64) == it.ev and not core.map.would_trigger(c / 64, c % 64):
						standing[c] = true
		if inn and not inn.world:
			for row in inn.friends.members.values():
				if row.actor.visible and not row.has("home"):
					occupied.append(Vector2(row.actor.position.x, row.actor.position.z))
		w.set_people(occupied, standing, anchors)


# Multiple presentation callbacks ask for the same 64x64 grid on mount.
# Reuse only exact layer snapshots, never active arrays or a caller's edits.
var _walk_layers:=PackedByteArray()
var _walk_events:=PackedByteArray()
var _walk_cells:=PackedByteArray()
const Grids=preload("res://v2/walk_grids.gd")
func _kernel_walk(source: KysMap = null) -> PackedByteArray:
	var live:=source==null
	if live:source=core.map
	var state:=source.save
	var site:=state.CurScene
	# The original baseline is an S/D-only snapshot with no R records.
	# Never let a baseline query overwrite a live walk grid.
	var valid:=site>=0 and (site+1)*KysSave.S_SCENE*2<=state.S.size() and (site+1)*KysSave.D_SCENE*2<=state.D.size()
	if valid and (live or source==initial_map):
		var layers:=state.S.slice(site*KysSave.S_SCENE*2,(site+1)*KysSave.S_SCENE*2)
		var events:=state.D.slice(site*KysSave.D_SCENE*2,(site+1)*KysSave.D_SCENE*2)
		if layers==_walk_layers and events==_walk_events and not _walk_cells.is_empty():
			return _walk_cells.duplicate()
		var baked:=Grids.lookup(layers,events)
		if live:
			_walk_layers=layers
			_walk_events=events
			_walk_cells=baked.duplicate()
		if not baked.is_empty():return baked
	else:
		live=false
	var a := PackedByteArray()
	a.resize(4096)
	for hz in 64:
		for hx in 64:
			a[hx + 64 * hz] = 1 if source.CanWalkInScene(hz, hx) else 0
	if live:_walk_cells=a.duplicate()
	return a


## 点击寻路尽量绕开的格：当前场景里生效的剧情踩格（D[e][4]>0），HD 格号
func _avoid_cells() -> Array:
	var r := []
	if core == null or core.save.Where != 1:
		return r
	var s := core.save
	var sn := s.CurScene
	for e in 200:   ## 事件位只有 200 个：按 D[9]/D[10]（HD x、z）取格，再核 S 层确实是这个事件（逐格问 4096 次要约 3 毫秒）
		if s.ddata(sn, e, 4) > 0:
			var hx := s.ddata(sn, e, 9)
			var hz := s.ddata(sn, e, 10)
			if hx >= 0 and hz >= 0 and hx < 64 and hz < 64 and s.sdata(sn, 3, hz, hx) == e:
				r.append(hx + 64 * hz)
	return r


## 点击寻路绝不经过的格：本场景的出口、跳转格（HD 格号）。一踩就离开场景
func _exit_cells() -> Array:
	var r := []
	if core == null or core.save.Where != 1:
		return r
	var sc: KysRecords.Scene = core.save.Rscene[core.save.CurScene]
	for k in 3:
		if sc.ExitX[k] >= 0 and sc.ExitY[k] >= 0 and not r.has(sc.ExitY[k] + 64 * sc.ExitX[k]):
			r.append(sc.ExitY[k] + 64 * sc.ExitX[k])
	if sc.JumpScene >= 0 and not r.has(sc.JumpY1 + 64 * sc.JumpX1):
		r.append(sc.JumpY1 + 64 * sc.JumpX1)
	return r


## 画面 → 内核：主角进入新格。能不能停步要立刻回答，所以先同步预判，有事再异步交给内核
func _on_cross(cell: int) -> bool:
	if view_scene>=0 and view and view.walker:
		ensemble.step(core.save.sdata(view_scene,0,cell/64,cell%64),false,view.walker.hero.get("running",false))
	if busy:
		return true
	var hx := cell % 64
	var hz := cell / 64
	if last_cell >= 0:
		var d := Vector2(hx - last_cell % 64, hz - last_cell / 64)
		if d != Vector2.ZERO:
			last_dir = d
	last_cell = cell
	var face := _face(last_dir)
	if core.map.would_trigger(hz, hx):
		# Conditional tile events can return immediately without doing anything.
		# Preserve the exact trail (including its identity) only in that case.
		var old_view = view
		var w: Walker = view.walker
		var trail := w.trail
		var goal = w.goal
		var axes := w.axes
		var old_walk := w.walkable
		var serial := presentation_count
		_run_kernel(func(): await core.map.enter_cell(hz, hx, face))
		if inn and not busy and view == old_view and presentation_count == serial and w.here() == cell and w.walkable == old_walk:
			w.trail = trail
			w.goal = goal
			w.axes = axes
			if demo_auto: cross_log.append([cell, "当帧还原"])
			return false
		if busy:  ## 内核没在当帧结束（表现层收尾要等等）：结束后再判断，本次没触发就接着走
			_resume_walk_after(old_view, w, trail, goal, old_walk, serial, cell)
			if demo_auto: cross_log.append([cell, "等内核结束后再判断"])
		else:
			if demo_auto: cross_log.append([cell, "已触发，停步（inn=%s 同视图=%s 新请求=%d 原格=%s 可走格同=%s）" % [inn != null, view == old_view, presentation_count - serial, w.here() == cell, w.walkable == old_walk]])
		return true
	core.save.Sx = hz
	core.save.Sy = hx
	core.event.SFace = face
	return false


## 判成「本次不触发」的踩格（条件不成立、什么都没做）不该打断玩家发起的走路。
## 内核跨帧时 _on_cross 当帧判断不了，等它结束：没有表现请求、主角原地、可走格没变、还在同一场景且没开始新的走路，就还原路线与目标；
## 键盘走路按当时真实按着的方向键重算（忙时按键事件被吞，不能照搬忙之前的值）
func _resume_walk_after(old_view, w: Walker, trail: Array, goal, old_walk, serial: int, cell: int) -> void:
	var t := 0.0
	while busy and t < 10.0:
		await get_tree().process_frame
		t += get_process_delta_time()
	if busy or view != old_view or not is_instance_valid(w) or core.save.Where != 1 or presentation_count != serial:
		return
	if w.here() != cell or w.walkable != old_walk or not w.trail.is_empty() or w.goal != null or _box_waiting:
		return
	w.trail = trail
	w.goal = goal
	if view.get("_held") is Dictionary:
		var dirs := {KEY_D: Vector2i(1, 0), KEY_RIGHT: Vector2i(1, 0), KEY_A: Vector2i(-1, 0), KEY_LEFT: Vector2i(-1, 0), KEY_S: Vector2i(0, 1), KEY_DOWN: Vector2i(0, 1), KEY_W: Vector2i(0, -1), KEY_UP: Vector2i(0, -1)}
		var held: Dictionary = view.get("_held")
		var a := Vector2i.ZERO
		for k in dirs:
			held[k] = Input.is_key_pressed(k)
			if held[k]: a += dirs[k]
		w.axes = Vector2i(clampi(a.x, -1, 1), clampi(a.y, -1, 1))
	if demo_auto: cross_log.append([cell, "内核结束后还原"])


## HD 方向 → 原版朝向：0 = Sx-1（z-1），1 = Sy+1（x+1），2 = Sy-1（x-1），3 = Sx+1（z+1）
static func _face(d: Vector2) -> int:
	if absf(d.y) >= absf(d.x):
		return 0 if d.y < 0 else 3
	return 1 if d.x > 0 else 2


func _on_view_input(ev: InputEvent) -> bool:
	if busy or _box_waiting:
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_SHIFT:   ## Shift 与 HUD「疾行」按钮同一个状态
		if toggle_dash() and inn:inn.queue_redraw()
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_SPACE, KEY_ENTER, KEY_KP_ENTER]:
		_investigate(_face(_hero_dir()))
		return true
	if ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode == KEY_ESCAPE:
		_menu()
		return true
	if ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT:
		var g: Vector2 = view.pick_ground(ev.position * Vector2(view.render_size) / get_viewport().get_visible_rect().size)
		var cx := roundi(g.x)
		var cz := roundi(g.y)
		if cx >= 0 and cz >= 0 and cx < 64 and cz < 64:
			var e := core.save.sdata(core.save.CurScene, 3, cz, cx)
			if e >= 0 and core.save.ddata(core.save.CurScene, e, 2) >= 0 and not view.walker.walk_ok(cx + 64 * cz):
				## 点到可调查的事件格（人物、箱子）：走到旁边，到了再调查
				view.walker.go(g.x, g.y, cx + 64 * cz)
				return true
	return false


func _hero_dir() -> Vector2:
	var it = view.walker.hero.intent
	if it != null:
		return Vector2(it[0], it[1])
	return last_dir


func _on_unlock(cell: int) -> void:
	var w: Walker = view.walker
	if inn and not inn.world and inn.locked>=inn.friends.FIRST:
		var guest=inn.friends.near_id(inn,cell)
		if guest==inn.locked and not busy and not _box_waiting:
			inn.friends.handle(inn,guest)
		return
	## 到达那一帧内核可能正忙（上一段剧情收尾、自动存档等）：等它忙完再调查，不能静默丢掉（测试线 S2 步 294、S6c 步 741 偶发）。
	## 等待期间主角又走开、换了场景或开始了新的点选，就不再补
	if busy:
		var v = view
		var t := 0.0
		while busy and t < 10.0:
			await get_tree().process_frame
			t += get_process_delta_time()
		if busy or view != v or not is_instance_valid(w) or core.save.Where != 1 or not w.near_cell(cell) or not w.trail.is_empty() or w.goal != null or _box_waiting:
			return
	_investigate(_face(Vector2(cell % 64 - roundi(w.hero.x), cell / 64 - roundi(w.hero.z))))


func _investigate(face: int) -> void:
	if busy:
		return
	var w: Walker = view.walker
	core.save.Sx = roundi(w.hero.z)
	core.save.Sy = roundi(w.hero.x)
	var source = inn
	if source: source.before_action(face)
	await _run_kernel(func(): await core.map.investigate(face))
	if source and inn == source: source.after_action()


## 没有 HD 版的场景：占位界面，可调查不了，只能离开
func _no_hd_scene(snum: int) -> void:
	_panel("%s（第 %d 號場景，尚無 HD 版）" % [names.scene[snum], snum], [
		["離開", func(): _leave_scene_placeholder()],
		["回標題", func(): _title()],
	])


func _leave_scene_placeholder() -> void:
	var s := core.save
	var sc: KysRecords.Scene = s.Rscene[s.CurScene]
	s.Sx = sc.ExitX[0]
	s.Sy = sc.ExitY[0]
	await _run_kernel(func(): await core.map._scene_loop_top())


# Both menus delegate to MenuLeave so each pack uses its own roster and scripts.
var departing_slot := -1

func can_part(slot: int) -> bool:
	return not busy and not _box_waiting and not _restoring_slot and core.menu.leave_event(slot) >= 0


func part_with(slot: int) -> void:
	if not can_part(slot):return
	var walker: Walker = view.walker if core.save.Where == 1 and view else null
	var cell := walker.here() if walker and walker.walk_ok(walker.here()) else -1
	departing_slot = slot
	await _run_kernel(func(): await core.menu.MenuLeave())
	departing_slot = -1
	# 队友在当前场景归位，恰好占了主角脚下的格子。只让到安全的邻格，避开剧情和出口。
	if cell >= 0 and view and view.walker == walker and walker.here() == cell and not walker.walk_ok(cell):
		for step in Walker.DIRS:
			var dest: int = cell + step
			if not Walker.adjacent(cell, dest) or not walker.walk_ok(dest):continue
			var sx := dest / 64
			var sy := dest % 64
			if not core.map.CanWalkInScene(sx, sy) or core.map.would_trigger(sx, sy):continue
			core.save.Sx = sx
			core.save.Sy = sy
			last_dir = Vector2(cell % 64 - sy, cell / 64 - sx)
			core.event.SFace = _face(last_dir)
			_sync_view()
			break


func _part_prompt(slot: int) -> void:
	if can_part(slot):
		var role: int = core.save.TeamList[slot]
		if await _choose("與%s暫時分別？" % names.role[role], ["離隊", "取消"]) == 0:
			await part_with(slot)
			return
	_world_map()


## 原版和苍龙按内容包挂载行旅与舆图；脚本演示保留列表。进入场景仍由 CheckEntrance 判定。
const MapGuard := preload("res://play/map_guard.gd")

## 大地图画稳 120 帧才算没闪退；切到后台也收标记，免得系统回收被当成闪退
func _map_steady() -> void:
	for i in 120: await get_tree().process_frame
	MapGuard.finish()
	MapGuard.note("大地图画稳")

func _world_map() -> void:
	_clear_view()
	ensemble.road(core.save.InShip != 0)
	if pack in ["original","dragon"] and (not demo_auto or demo_inn):
		panel.hide()
		MapGuard.begin("进大地图")
		_mount_inn()
		_map_steady()
		return
	var items := []
	var s := core.save
	if not demo_auto:
		for slot in range(1, s.TeamList.size()):
			if can_part(slot):
				items.append(["離隊 · " + names.role[s.TeamList[slot]], _part_prompt.bind(slot)])
	for snum in s.Rscene.size():
		var sc: KysRecords.Scene = s.Rscene[snum]
		if sc.MainEntranceX1 <= 0 or not core.map.CheckCanEnter(snum):
			continue
		var tag := "　%03d · %03d" % [sc.MainEntranceX1,sc.MainEntranceY1]
		items.append(["%s%s" % [names.scene[snum], tag], func(): _walk_into(snum)])
	items.append(["金手指", func(): await open_cheat(); _world_map()])
	items.append(["回標題", func(): _title()])
	_panel("江湖行旅", items)


func _walk_into(snum: int) -> void:
	var s := core.save
	var sc: KysRecords.Scene = s.Rscene[snum]
	## 站到入口下方一格、面朝入口
	s.Mx = sc.MainEntranceX1 + 1
	s.My = sc.MainEntranceY1
	s.MFace = 0
	await _run_kernel(func(): await core.map.CheckEntrance())


func _menu() -> void:
	var v = await _choose("選單", ["存檔（第 11 槽）", "金手指", "回標題", "聲音", "取消"])
	if v == 0:
		_save_game()
		ensemble.cue("save")
		_toast("已存檔")
	elif v == 1:
		await open_cheat()
	elif v == 2:
		_title()
	elif v == 3:
		sound_settings()


func sound_settings(title_screen = null):
	if busy:return
	busy = true
	if title_screen:title_screen.choices.hide()
	if inn:inn.page="external"
	var levels = preload("res://play/jianghu/levels.gd").new()
	levels.mix = ensemble
	_cover_lower(true)
	ui.add_child(levels)
	await levels.dismissed
	_cover_lower(false)
	if title_screen:
		title_screen.choices.show()
		title_screen.audio_button.grab_focus()
	if inn:inn.page="menu"
	busy = false


## 全屏演出与面板（结局、金手指、声音设置）盖住下层期间：行旅界面与场景视图整体暂停——不跑 _process、不接输入，
## 收起后恢复。下层不必在自己的 _input 里给上层开特例（行旅界面 busy 时会吞掉全部按键与点击，结局「全劇終」曾因此退不出）。
## hide：同时隐藏行旅界面（结局这类全屏画面）
func _cover_lower(on: bool, hide := false) -> void:
	if demo_no_cover:  ## 复现用：退回修前（不暂停下层）
		if hide and inn and is_instance_valid(inn): inn.visible = not on
		return
	if on:  ## 下层若还握着键盘焦点（标题按钮、界面按钮），回车会先交给它：盖上前先让出焦点
		get_viewport().gui_release_focus()
	for n in [inn, view]:
		if n != null and is_instance_valid(n):
			n.process_mode = Node.PROCESS_MODE_DISABLED if on else Node.PROCESS_MODE_INHERIT
	if inn != null and is_instance_valid(inn) and (hide or not on):
		inn.visible = not on


## 金手指面板（play/cheat.gd）：开着时冻结行走；大地图界面也可调用
func open_cheat() -> void:
	if core == null or busy:   ## 内核执行中（剧情、换场景）不开
		return
	busy = true
	var c = Cheat.new()
	_cover_lower(true)
	ui.add_child(c)
	c.open(self)
	await c.closed
	_cover_lower(false)
	busy = false
	if view:
		_sync_view()


## 金手指「传送」：从所在处直接进某场景（站在场景入口，进场事件照常触发）
func cheat_teleport(snum: int) -> void:
	await _run_kernel(func(): await LeaveFix.leaving(core, snum))   ## KysFix F20：先按走出出口处理（出口踩格照跑，如冰火岛 67）
	core.save.Where = 1
	await _run_kernel(func(): await core.map.debug_enter_scene(snum))


# ================================================================ 内核的请求（表现层清单）
func request(req: Dictionary):
	var dialogue: bool = req.type in ["talk","ask","notice","confirm","shop"]
	# Opening scripts run before enter_scene. Bind the set before even the
	# first camera move, including direct event playback without a story route.
	if core and core.save.Where == 1 and (not view or view_scene != core.save.CurScene):
		if opening_music or dialogue or req.type in ["item_notice","walk_from_to","set_scene_position","view_from_to","animation","animation2"]:
			await _show_scene(core.save.CurScene, demo_auto and (opening_music or not demo_inn))
			_sync_view()
	# A branch can ask for input before its matching light_scene (e.g. a
	# full party at the Ancient Tomb). Never leave the dialogue behind black.
	if dialogue and view and fade_rect and fade_rect.modulate.a > 0.0:
		_sync_view()
		await _fade(0.0)
	if demo_trace:print("TRACE t=%.2f %s" % [Time.get_ticks_msec() / 1000.0, JSON.stringify(req).left(90)])
	if demo_slow_end and req.type == "event_end":  ## 复现用：剧情结束请求晚一帧返回（模拟表现层收尾要等），内核因此跨帧
		await get_tree().process_frame
	if dialogue:ensemble.spoken = true
	match req.type:
		"music":ensemble.music(int(req.id), true)
		"wave":ensemble.cue("wave%d" % int(req.id))
		_:
			var staged=inn and not inn.world
			var scored=staged and ((req.type=="item_notice" and inn.scene_score.reward(inn,req)) or (req.type=="notice" and inn.scene_score.can_merge(req)))
			if not scored:ensemble.foley.request(req)
	var result = await _present(req)
	if req.type=="shop" and not ensemble.suspended:ensemble.foley.purchasing=int(result)>=0
	if dialogue:ensemble.spoken = false
	return result


func _present(req: Dictionary):
	if req.type == "animation2" and is_instance_valid(view) and view.has_method("begin_stone_gate"):
		view.begin_stone_gate(req.get("events", []))
	if req.type != "event_end":presentation_count += 1
	if inn and not inn.world:
		var story=inn.scene_score
		if req.type=="notice" and story.can_merge(req):
			story.merge_notice(inn,req)
			return null
		if not story.pending.is_empty() and req.type in ["talk","ask","shop","event_end","leave_scene","dark_scene","ending","game_over"]:
			await story.flush(inn)
		if req.type=="event_end":story.finish(inn)
		elif req.type=="animation" and story.scene==81 and story.practice and req.event==3 and req.begin==7624:
			await story.rehearse(inn)
			return null
		elif req.type in ["animation","animation2"] and not inn.classic:
			await story.action(inn,req)
			return null
		elif req.type in ["walk_from_to","view_from_to","set_scene_position","leave_scene","ending","game_over"]:
			story.release_view(inn)
	if req.type == "select_member" and req.get("purpose") == "leave":return departing_slot
	if inn and inn.accepts(req.type):
		return await inn.respond(req)
	match req["type"]:
		"talk":
			story_route.line(int(req.get("head",-1)),req.text)
			await _say(req["text"], _speaker(int(req.get("head", -1))), int(req.get("head", -1)))
		"ask":
			return 0 if await _choose(req.get("text", ""), ["是", "否"]) == 0 else 1
		"item_notice":
			var n: int = int(req["count"])
			await _say("%s %s × %d" % ["得到" if n > 0 else "失去", names.item[int(req["item"])], absi(n)])
		"notice":
			await _say(_notice_text(req))
		"walk_from_to":  ## instruct_30：先沿 x 再沿 z（剧情坐标与 HD 格子同序）
			if view and view.walker:
				var w: Walker = view.walker
				w.cancel()
				w.hero.x = float(req["x1"])
				w.hero.z = float(req["y1"])
				w.trail = [[float(req["x2"]), float(req["y1"])], [float(req["x2"]), float(req["y2"])]]
				var t := 0.0
				while not w.trail.is_empty() and t < 20.0:
					await get_tree().process_frame
					t += get_process_delta_time()
				last_cell = w.here()
		"set_scene_position":  ## instruct_19：主角瞬移
			if view and view.walker:
				view.walker.cancel()
				view.walker.hero.x = float(req["x"])
				view.walker.hero.z = float(req["y"])
				last_cell = view.walker.here()
		"set_towards":  ## instruct_40：转身
			if view and view.walker:
				var d: Vector2 = [Vector2(0, -1), Vector2(1, 0), Vector2(-1, 0), Vector2(0, 1)][clampi(int(req["towards"]), 0, 3)]
				view.walker.hero.look = [view.walker.hero.x + d.x, view.walker.hero.z + d.y]
				last_dir = d
		"view_from_to":  ## instruct_25：镜头从 (x1,y1) 平移到 (x2,y2)，停在那里直到事件结束（剧情坐标与 HD 格子同序）
			if view:
				var a := Vector2(float(req["x1"]), float(req["y1"]))
				var b := Vector2(float(req["x2"]), float(req["y2"]))
				var dur := clampf(a.distance_to(b) * 0.06, 0.3, 3.0)
				var t := 0.0
				while t < dur:
					var p := a.lerp(b, smoothstep(0.0, 1.0, t / dur))
					view.focus = {"x": p.x, "z": p.y}
					await get_tree().process_frame
					t += get_process_delta_time()
				view.focus = {"x": b.x, "z": b.y}
				await get_tree().create_timer(0.4).timeout
		"animation", "animation2":  ## instruct_27/44：原版逐帧换事件贴图；HD 场景无逐帧模型，按原版帧数留出时长，播完同步人物在场
			var frames := 0
			if req.has("events"):
				for e in req["events"]:
					frames = maxi(frames, absi(int(e[2]) - int(e[1])) / 2 + 1)
			else:
				frames = absi(int(req["end"]) - int(req["begin"])) / 2 + 1
			await get_tree().create_timer(clampf(frames * 0.05, 0.1, 2.5)).timeout
		"dark_scene":  ## instruct_14：黑屏
			if core.save.Where==0 and inn and inn.world and inn.routes:
				var door:Vector2i=inn.routes.here()+KysMap._face_step(core.save.MFace)
				var destination:int=inn.routes.site_at(door)
				if destination>=0 and v2_stream.approach(_scene_path(destination)):_predict_cast(destination)
			elif core.save.Where==0 and view:
				# An entrance event can exit before the deferred request runs.
				if view.get("v2_active") and not demo_auto:v2_world.prepare_view(pack=="dragon",Vector2i(core.save.Mx,core.save.My))
				v2_world.prepare_return(Vector2i(core.save.Mx,core.save.My),road_scale)
			if core.save.Where==0 and view and not demo_auto and (v2_world.is_preparing_view() or v2_entry.routes_pending()):
				await _return_fade()
			else:
				await _fade(1.0)
		"light_scene":  ## instruct_13：原版亮屏前重画整个场景 → 此刻把剧情改过的人物、可走格同步到画面
			if core.save.Where == 1 and view_scene == core.save.CurScene:
				_sync_view()
				if inn and inn.scene_score.scene==81 and is_instance_valid(inn.scene_score.practice):
					view.apply_event_pics({3:-1})
			await _fade(0.0)
		"enter_scene":
			if int(req["scene"]) == 11: LeaveFix.siege(core, pack)   ## KysFix F21：进光明顶前收拾乱序残留的围攻阵（入口 81 在进场时就会触发）
			FerryHome.greet(core, pack, int(req["scene"]))   ## 从正门进燕子坞：渡船一程程迎着正门挂好（play/ferry_home.gd）
			var travelling = not ensemble.fresh and not opening_music
			if view_scene!=int(req["scene"]) or not view:await _show_scene(int(req["scene"]))
			elif demo_inn and not inn:_mount_inn()
			if travelling:
				ensemble.cue("enter" if ensemble.bed in ["inn","home","temple","market"] else "arrival")
			_sync_view()
			if inn and fade_rect and fade_rect.modulate.a>0.:await _fade(0.)
		"leave_scene":
			if core.save.Where == 0:
				ensemble.cue("leave" if ensemble.bed in ["inn","home","temple","market"] else "arrival")
				ensemble.road(core.save.InShip != 0, core.event.ExitSceneMusicNum)
			_clear_view()
			# Let queued viewports leave the tree before mounting the road.
			if _black_handoff():await get_tree().process_frame
		"autosave":
			_save_game()
			# CheckEntrance saves the outdoor state before _scene_begin.
			# Keep every write synchronous and yield only after completion.
			if _black_handoff():await get_tree().process_frame
		"roll_attributes":
			if naming:
				# The first roll follows the kernel's slot-zero load. Keep
				# the form locked until the UI can draw on a fresh frame.
				await get_tree().process_frame
				naming.queue_free()
				naming=null
				v2_entry.prepare_routes(core.map)
			var accepted: bool = await _box("",["踏入江湖","重新擲點"],"roll") == 0
			if not accepted:ensemble.cue("roll")
			if accepted:
				opening_music = true
				# The current roll remains opaque and non-interactive until
				# the opening script has a complete 3D scene to show.
				if not demo_auto and DisplayServer.get_name()!="headless":
					box.process_mode=Node.PROCESS_MODE_DISABLED
					box.show()
				var home := KysMap.BEGIN_SCENE
				ensemble.enter(home, names.scene[home], core.save.Rscene[home].EntranceMusic)
			return accepted
		"team_select":  ## 战前选参战人物（play/team_pick.gd，规则照原版 SelectTeamMembers）；演示自动推进、无窗口时全员上场
			var m := 0
			for i in 6:
				if core.save.TeamList[i] >= 0:
					m |= 1 << i
			if demo_auto or DisplayServer.get_name() == "headless":
				return m
			var pick = preload("res://play/team_pick.gd").new()
			_cover_lower(true)
			ui.add_child(pick)
			pick.open(self, req.get("mates", []))
			m = await pick.done
			pick.queue_free()
			_cover_lower(false)
			return m
		"team_mode_menu":
			return true
		"battle_begin", "battle_end":
			pass
		"ending":  ## instruct_62 通关：结局演出（结局图位 + 片尾名单 + 全劇終），演完回标题
			var ed := preload("res://play/ending/ending.gd").new()
			_cover_lower(true, true)
			ui.add_child(ed)
			_rest_view_under(ed)
			await ed.play(pack, demo_auto)
			ed.queue_free()
			_cover_lower(false)
			ending_shown = true
		"level_up":
			_toast("%s 升級" % names.role[int(req["rnum"])])
		"shop":
			var sh: KysRecords.Shop = core.save.RShop[int(req["shop"])]
			var opts := []
			for g in req["goods"]:
				opts.append("%s　%d 兩" % [names.item[sh.Item[g]], sh.Price[g]])
			opts.append("不買")
			var v: int = await _choose("小寶商店", opts)
			return -1 if v >= req["goods"].size() else v
		"game_over":
			pass
		"select_member", "battle_item", "select_magic", "select_aim", "select_director":
			return -1
		"confirm", "confirm_attack":
			return 1
	return null


## 性能（work/perf 2026-12-17）：全屏不透明的覆盖层（结局黑场）盖满画面时，底下 HD 场景的常驻子视口停画；
## 每帧渲染前检查，不透明度一小于 1 当帧恢复。场景自己的时间、行走照常推进，恢复时画面与从没停过相同
func _rest_view_under(cover: CanvasItem) -> void:
	var v = view
	if v == null or not is_instance_valid(v):
		return
	var held := []
	while is_instance_valid(cover) and cover.is_inside_tree() and is_instance_valid(v):
		var full := cover.modulate.a >= 1.0 and cover.visible
		if full and held.is_empty():
			for sv in v.find_children("*", "SubViewport", true, false):
				if sv.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
					sv.render_target_update_mode = SubViewport.UPDATE_DISABLED
					held.append(sv)
		elif not full and not held.is_empty():
			for sv in held:
				if is_instance_valid(sv):
					sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
			held.clear()
		await RenderingServer.frame_pre_draw
	for sv in held:
		if is_instance_valid(sv):
			sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS


func _speaker(head: int) -> String:
	if head < 0:
		return ""
	for i in core.save.Rrole.size():
		if core.save.Rrole[i].HeadNum == head:
			return names.role[i]
	## 不是人物的头像（软体娃娃、掌柜、南贤北丑等）：与场景界面同一张表——演出线 speak_as，
	## 开场备用对话框、演示模式也走这里，免得落到默认的「江湖」。演出线未安装（演示）时只补它用到的两个字段。
	story_route.game = self
	story_route.pack = pack
	var who: String = story_route.speak_as(head, "")
	if who == "" and pack == "original":
		## 演出线表里没有的原版三个号：105/106 场景界面原有特例，89 是白駝山歐陽克身边的女子（447、472 号剧情）
		who = {105: "掌櫃", 106: "店小二", 89: "白衣女子"}.get(head, "")
	return who


## 对白头像覆盖（负责人代 jhz 定，2026-12-18）：Codex 把共用形象的人物拆成了独立战斗头像（combat/identity，只读），
## 对白 talk() 只认头像号，这几处对白仍是原版共用脸、和战斗不一致。按「版本 + 剧情脚本号 + 头像号」换成对应人物，
## 由 Art.face(头像, 版本, 人物号) 经 identity 取独立头像。同一头像号在别处的对白不受影响
const FACE_ROLES := {
	"dragon": {
		375: {191: 451, 203: 452, 195: 453, 192: 454},   ## 关东四门：高三娘、范一飛、呂正平、風良
		332: {201: 578}, 333: {201: 578}, 334: {201: 578}, 335: {201: 578}, 336: {201: 578}, 337: {201: 578},
		338: {201: 578}, 339: {201: 578}, 340: {201: 578}, 341: {201: 578}, 342: {201: 578},   ## 金龙帮 11 人自报姓名
	},
}


func face_role(head: int) -> int:
	if core == null:
		return -1
	return int(FACE_ROLES.get(pack, {}).get(core.event.running_event, {}).get(head, -1))


func _notice_text(req: Dictionary) -> String:
	var who: String = names.role[int(req["role"])] if req.has("role") else ""
	match req.get("kind", ""):
		"learn_magic":
			var id=int(req.magic)
			var role=int(req.role)
			var technique=names.magic[id]
			if not core.save.Rrole[role].Magic.has(id):
				return "%s 武功已滿，未能習得%s" % [who,technique]
			if id in story_route.active.get("skills",{}).get(role,[]):
				return "%s 已習得 %s" % [who,technique]
			return "%s 學會 %s" % [who,technique]
		"attack": return "%s 攻擊力增加 %d" % [who, int(req["value"])]
		"speed": return "%s 輕功增加 %d" % [who, int(req["value"])]
		"mp": return "%s 內力增加 %d" % [who, int(req["value"])]
		"hp": return "%s 生命增加 %d" % [who, int(req["value"])]
		"iq": return "%s 資質增加 %d" % [who, int(req["value"])]
		"ethics": return "品德 %d" % int(req["value"])
		"repute": return "聲望 %d" % int(req["value"])
	return str(req.get("text", ""))


# ================================================================ 界面
func _build_ui() -> void:
	ui = CanvasLayer.new()
	ui.layer = 10
	add_child(ui)
	panel=preload("res://play/folio/index.gd").new()
	ui.add_child(panel)
	panel_box=panel.list
	box=preload("res://play/folio/sheet.gd").new()
	ui.add_child(box)
	toast = Node2D.new()
	toast.draw.connect(_paint_toast)
	get_viewport().size_changed.connect(toast.queue_redraw)
	ui.add_child(toast)


func _panel(title: String, items: Array) -> void:
	panel.display(self,title,items)


var fade_rect: ColorRect


# A rapid exit can race the very first decode. Keep the outgoing view
# visible until the renderer is ready. Both fade segments total 350 ms.
var _return_hint:Label
func _return_fade() -> void:
	await _fade(.62,.217)
	var start:=Time.get_ticks_msec()
	while v2_world.is_preparing_view() or v2_entry.routes_pending():
		if not _return_hint and Time.get_ticks_msec()-start>150:
			_return_hint=Label.new()
			_return_hint.text="正在展開輿圖……"
			_return_hint.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
			_return_hint.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
			_return_hint.add_theme_font_size_override("font_size",maxi(18,roundi(get_viewport().get_visible_rect().size.y*.04)))
			_return_hint.add_theme_color_override("font_color",Color("fff1d1"))
			ui.add_child(_return_hint)
			_return_hint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		await get_tree().process_frame
	if _return_hint:
		_return_hint.queue_free()
		_return_hint=null
		v2_world.prepare_return(Vector2i(core.save.Mx,core.save.My),road_scale)
	await _fade(1.,.133)

func _fade(to: float, duration:=.35) -> void:
	if fade_rect == null:
		fade_rect = ColorRect.new()
		fade_rect.color = Color.BLACK
		fade_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
		fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		fade_rect.modulate.a = 0.0
		ui.add_child(fade_rect)
		ui.move_child(fade_rect, -1 if inn else 0)
	if is_equal_approx(fade_rect.modulate.a, to):
		return
	var tw := create_tween()
	tw.tween_property(fade_rect, "modulate:a", to, duration)
	await tw.finished


func _paint_toast() -> void:
	if toast_text.is_empty():return
	var bind=preload("res://play/folio/binding.gd")
	var safe=bind.safe_area(get_viewport().get_visible_rect().size)
	var unit=clampf(minf(safe.size.x,safe.size.y)/720.,.5,4.)
	var font=bind.Art.display
	var fs=roundi(25*unit)
	var width=font.get_string_size(toast_text,0,-1,fs).x
	var center=Vector2(safe.get_center().x,safe.position.y+62.*unit)
	if is_instance_valid(inn) and inn.visible and inn.page=="menu" and not inn.tall:
		center.x=inn.position.x+(inn.W-550.)*inn.scale.x*.5
	var r=Rect2(center-Vector2(width*.5+36.*unit,31.*unit),Vector2(width+72.*unit,62.*unit))
	bind.tag(toast,r)
	toast.draw_string(font,center+Vector2(-width*.5,fs*.34),toast_text,0,-1,fs,bind.PAPER)


func _toast(t: String) -> void:
	if is_instance_valid(inn) and inn.visible and inn.page in ["hud","road"]:
		inn.tip(t)
		return
	if toast_fade:toast_fade.kill()
	toast_text=t
	ui.move_child(toast,-1)
	toast.modulate.a=1.
	toast.queue_redraw()
	toast_fade=create_tween()
	toast_fade.tween_interval(1.6)
	toast_fade.tween_property(toast,"modulate:a",0.,.6)


func _say(text: String, who := "", head := -1) -> void:
	await _box(text, [], "talk", who, head)


func _choose(text: String, options: Array) -> int:
	return int(await _box(text, options))


func _box(text: String, options: Array, mode:="ask", who:="", head:=-1):
	ui.move_child(box,-1)
	box.open(self,text,options,mode,who,head)
	_box_waiting = true
	_box_value = null
	if demo_auto:
		_demo_answer.call_deferred(options.size())
	var v = await box_closed
	box.hide()
	_box_waiting = false
	return v


func _close_box(v) -> void:
	if _box_waiting:
		_box_waiting = false
		ensemble.cue("page" if box.narration else "set")
		box_closed.emit(v)


# ================================================================ 演示与截图（验证用）
class InputProbe extends Node:
	func _input(ev):
		if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventScreenTouch:
			if ev.is_pressed(): print("PROBE _input %s" % ev.get_class())
	func _unhandled_input(ev):
		if ev is InputEventKey or ev is InputEventMouseButton or ev is InputEventScreenTouch:
			if ev.is_pressed(): print("PROBE _unhandled_input %s focus=%s hover=%s" % [ev.get_class(), get_viewport().gui_get_focus_owner(), get_viewport().gui_get_hovered_control()])

## --demo <文件>：每行一条指令。scene N | slot N | wait 秒 | hold 方向(上下左右) 秒 | goto x z | act | shot 名字 | gif 名字 帧数 间隔
## 对话框出现时自动在 1.2 秒后按继续（选择题选第一个），用于无人值守截图
var demo_auto := false
var ending_shown := false   ## 本局已放过结局演出（_after_kernel 据此不再弹「江湖再會」）
var demo_inn := false   ## 演示：开场放完后挂上正式场景界面（inn）截图用
var demo_naming := false  ## 演示：起名界面不自动跳过，由 nametype / nameok 驱动
var demo_trace := false
var demo_slow_end := false
var demo_no_cover := false  ## 演示：nocover 退回修前，对照用  ## 演示：event_end 晚一帧返回（slowend on/off）  ## 演示：逐条打印内核请求（对位演出顺序用）
var demo_dir := "user://demo"


var demo_delay := 1.2


var demo_answers := []   ## 选择题依次的答案（用完后选第一个）


func _demo_answer(n: int) -> void:
	await get_tree().create_timer(demo_delay).timeout
	var v := 0
	if n > 0 and not demo_answers.is_empty():
		v = demo_answers.pop_front()
	_close_box(v)


func _demo(path: String) -> void:
	demo_auto = true
	var shot_dir: String = OS.get_cmdline_user_args()[OS.get_cmdline_user_args().find("--out") + 1] if OS.get_cmdline_user_args().has("--out") else demo_dir
	DirAccess.make_dir_recursive_absolute(shot_dir)
	for line in FileAccess.get_file_as_string(path).split("\n", false):
		var a := line.strip_edges().split(" ", false)
		if a.is_empty() or a[0].begins_with("#"):
			continue
		## 场景已离开（进门事件把主角送走等）：跳过要用到场景的指令，直到下一个 scene
		if view == null and a[0] in ["zoom", "hold", "goto", "click", "clickgo", "act"]:
			print("SKIP %s：当前不在 HD 场景（where=%d）" % [line, core.save.Where if core else -1])
			continue
		match a[0]:
			"pack":  ## 演示：切换内容包（original / dragon）
				_use_pack(a[1])
			"cheat":  ## 演示：打开金手指面板（不等关闭）
				open_cheat()
				await get_tree().create_timer(0.3).timeout
			"cheatclose":
				for c in ui.get_children():
					if c is Cheat:
						c._close()
			"cheatset":  ## 演示：把金手指面板第 N 个数值框改成某值（等同手动输入）
				for c in ui.get_children():
					if c is Cheat:
						var boxes := c.find_children("*", "LineEdit", true, false).filter(func(x): return x.has_meta("field"))
						boxes[int(a[1])].text = a[2]
						boxes[int(a[1])].text_submitted.emit(a[2])
			"cheatpick":  ## 演示：点金手指面板里文字为某值的按钮（如 3 倍、2.0 倍）
				for c in ui.get_children():
					if c is Cheat:
						for b in c.find_children("*", "Button", true, false):
							if b.text == a[1].replace("_", " "):
								b.pressed.emit()
								break
			"evpos":  ## 调试：打印某事件模型的位置（场景线 _presence_list）
				for it in view._presence_list():
					if int(it.ev) == int(a[1]):
						print("EVPOS %s %s" % [a[1], str(it.nodes.map(func(n): return n.position))])
			"cheatscroll":  ## 演示：金手指面板滚到某高度
				for c in ui.get_children():
					if c is Cheat:
						(c.get_child(0) as ScrollContainer).scroll_vertical = int(a[1])
				await get_tree().create_timer(0.2).timeout
			"cheatstate":
				var h: KysRecords.Role = core.save.Rrole[0]
				var mg := []
				for m in 10:
					if h.Magic[m] > 0: mg.append([h.Magic[m], h.MagLevel[m]])
				print("CHEAT exp_mult=%d speed=%s ethics=%d repute=%d apt0=%d money=%d apt27=%d magic0=%s" % [KysBattle.EXP_MULT, str(Cheat.battle_speed()), h.Ethics, h.Repute, h.Aptitude, Cheat._money_of(core.save), core.save.Rrole[27].Aptitude, str(mg)])
			"musiclog":  ## 调试：逐帧记录配乐状态（ensemble 曲号、是否被战斗盖住、战斗配乐曲号），变化时打印，只读
				_music_log()
			"title":  ## 演示：显示标题画面（不选），配合录标题配乐
				_title()
			"titlepick":  ## 演示：在标题画面点某一项（文字里空格写成 _），同玩家点选；按钮未出现时最多等 30 秒
				var picked := false
				var t2 := Time.get_ticks_msec()
				while not picked and Time.get_ticks_msec() - t2 < 30000:
					for b in ui.find_children("*", "Button", true, false):
						if b.text == a[1].replace("_", " ") and b.is_visible_in_tree():
							b.pressed.emit()
							picked = true
							break
					if not picked:
						await get_tree().create_timer(0.2).timeout
				print("TITLEPICK %s %s" % [a[1], picked])
			"giveitems":  ## 演示：每类（信物/装备/秘笈/药品/暗器）各塞前 N 件（默认 6）进背包，不弹提示，配合截物品栏
				var per := int(a[1]) if a.size() > 1 else 6
				var got := [0, 0, 0, 0, 0]
				for id in core.save.Ritem.size():
					var t: int = core.save.Ritem[id].ItemType
					if t >= 0 and t < 5 and got[t] < per and id != KysEvent.MONEY_ID:
						core.event.addItemWithoutHint(id, 1)
						got[t] += 1
				print("GIVE ", got)
			"bag":  ## 演示：打开 HD 场景界面的物品栏某一类（0 信物 1 装备 2 秘笈 3 药品 4 暗器）
				inn.open_bag("hud", int(a[1]))
				await get_tree().create_timer(0.5).timeout
			"bagclose":
				inn.go("hud")
				await get_tree().create_timer(0.3).timeout
			"runhere":  ## 演示：在当前场景直接执行某事件（不改场景号），不等，配合截获得物品提示、商店
				var eid2 := int(a[1])
				_run_kernel(func(): await core.event.callEvent(eid2))
				await get_tree().create_timer(float(a[2]) if a.size() > 2 else 1.5).timeout
			"realplay":  ## 演示：on = 暂按真实玩家走（关自动演示，开场走演出线的正式对白界面）；off = 恢复自动演示
				demo_auto = a[1] != "on"
			"loadstate":  ## 演示/复现：读某目录的内核状态（如测试线 fail_XXXX），站到场景 sx sy。loadstate 目录 槽 场景 sx sy
				_new_core(int(a[2]), a[1])
				core.save.Where = 1
				core.save.CurScene = int(a[3])
				core.save.Sx = int(a[4])
				core.save.Sy = int(a[5])
				await _show_scene(core.save.CurScene)
				_sync_view()
				last_cell = view.walker.here()
				await get_tree().create_timer(1.0).timeout
				print("LOADSTATE scene=%d hero=(%.1f,%.1f)" % [core.save.CurScene, view.walker.hero.x, view.walker.hero.z])
			"realkey":  ## 真实输入：按下并松开一个键（走 Input.parse_input_event，同玩家按键）。realkey enter|space|escape
				var code: int = {"enter": KEY_ENTER, "space": KEY_SPACE, "escape": KEY_ESCAPE}[a[1]]
				for down in [true, false]:
					var k := InputEventKey.new()
					k.keycode = code
					k.physical_keycode = code
					k.pressed = down
					Input.parse_input_event(k)
					await get_tree().process_frame
				await get_tree().create_timer(0.3).timeout
			"realclick":  ## 真实输入：鼠标左键点窗口坐标 x y
				for down in [true, false]:
					var m := InputEventMouseButton.new()
					m.button_index = MOUSE_BUTTON_LEFT
					m.position = Vector2(float(a[1]), float(a[2]))
					m.global_position = m.position
					m.pressed = down
					Input.parse_input_event(m)
					await get_tree().process_frame
				await get_tree().create_timer(0.3).timeout
			"realtouch":  ## 真实输入：手机触摸点按窗口坐标 x y
				for down in [true, false]:
					var t := InputEventScreenTouch.new()
					t.index = 0
					t.position = Vector2(float(a[1]), float(a[2]))
					t.pressed = down
					Input.parse_input_event(t)
					await get_tree().process_frame
				await get_tree().create_timer(0.3).timeout
			"listbuttons":
				var txts := []
				for b in ui.find_children("*", "Button", true, false):
					if b.is_visible_in_tree(): txts.append(b.text)
				var open2 := false
				for c in ui.get_children():
					if c is Cheat: open2 = true
				print("BUTTONS 面板开=%s %s" % [open2, str(txts).left(300)])
			"guitop":  ## 诊断：列出窗口坐标 x y 下所有会接鼠标的可见控件（所在 CanvasLayer 层号、鼠标过滤）
				var pt := Vector2(float(a[1]), float(a[2])) / get_viewport().get_final_transform().get_scale()
				var hits := []
				for c in get_tree().root.find_children("*", "Control", true, false):
					if c.is_visible_in_tree() and c.mouse_filter != Control.MOUSE_FILTER_IGNORE and c.get_global_rect().has_point(pt):
						var layer = c.get_canvas_layer_node()
						hits.append("%s[%s 层%s 过滤%d 可处理%s]" % [c.name, c.get_script().resource_path.get_file() if c.get_script() else c.get_class(), layer.layer if layer else "-", c.mouse_filter, c.can_process()])
				print("GUITOP ", hits)
			"inputprobe":  ## 诊断：挂一个探针，打印真实输入事件是否到达 _input / _unhandled_input 及当时被谁接走
				var pr := InputProbe.new()
				add_child(pr)
			"nocover":
				demo_no_cover = true
			"realbutton":  ## 真实输入：用鼠标点界面上文字为某值的可见按钮中心（文字里 _ 写空格），打印是否找到
				var target: Button = null
				for b in ui.find_children("*", "Button", true, false):
					if b.text == a[1].replace("_", " ") and b.is_visible_in_tree(): target = b
				if target:
					var c2: Vector2 = target.get_global_rect().get_center() * get_viewport().get_final_transform().get_scale()
					for down in [true, false]:
						var m := InputEventMouseButton.new()
						m.button_index = MOUSE_BUTTON_LEFT
						m.position = c2
						m.global_position = c2
						m.pressed = down
						Input.parse_input_event(m)
						await get_tree().process_frame
				await get_tree().create_timer(0.4).timeout
				var open := false
				for c in ui.get_children():
					if c is Cheat: open = true
				var tab_now := -1
				for c in ui.get_children():
					if c is Cheat: tab_now = c.tab
				print("REALBUTTON %s 找到=%s 金手指面板仍开=%s 当前标签=%d busy=%s" % [a[1], target != null, open, tab_now, busy])
			"backhome":  ## 直接执行内核通关指令 instruct_62（同剧情里的 backhome，发出 ending 请求），不等
				_run_kernel(func(): await core.event.backHome(0, 0, 0, 0, 0, 0))
			"waitend":  ## 等结局走到「全劇終」等待输入（最多 120 秒），打印状态
				var t5 := Time.get_ticks_msec()
				var ed = null
				while Time.get_ticks_msec() - t5 < 120000:
					ed = null
					for c in ui.get_children():
						if c.get_script() == preload("res://play/ending/ending.gd"): ed = c
					if ed and ed._waiting and ed.find_children("*", "Label", false, false).any(func(l): return l.text == "全劇終" and l.modulate.a >= 1.0): break
					await get_tree().create_timer(0.2).timeout
				print("WAITEND 全劇終等待=%s inn可见=%s inn处理=%s busy=%s" % [ed != null and ed._waiting, inn != null and is_instance_valid(inn) and inn.visible, inn.process_mode if inn and is_instance_valid(inn) else -1, busy])
			"endstate":  ## 输入后看是否回到标题
				await get_tree().create_timer(2.5).timeout
				var title_up := false
				for c in ui.get_children():
					if c.get_script() == preload("res://play/title/return.gd"): title_up = true
				var ed_up := false
				for c in ui.get_children():
					if c.get_script() == preload("res://play/ending/ending.gd"): ed_up = true
				var info := ""
				for c in ui.get_children():
					if c.get_script() == preload("res://play/ending/ending.gd"): info += "｜#%d 等待=%s 子节点=%d 透明度=%.2f " % [c.get_index(), c._waiting, c.get_child_count(), c.modulate.a]
					if false: info = "等待=%s 透明度=%.2f busy=%s where=%d 动画数=%d 时间流速=%.2f 处理=%s" % [c._waiting, c.modulate.a, busy, core.save.Where, get_tree().get_processed_tweens().size(), Engine.time_scale, c.can_process()]
				print("ENDSTATE %s 结局仍在=%s 标题=%s %s busy=%s where=%d 动画数=%d" % [a[1] if a.size() > 1 else "", ed_up, title_up, info, busy, core.save.Where, get_tree().get_processed_tweens().size()])
			"trace":  ## 诊断：打印之后的全部内核请求
				demo_trace = true
			"slowend":
				demo_slow_end = a[1] == "on"
			"walkcross":  ## 复现：走到 HD (x,z)（同玩家点地面），报告主角最后停在哪格、离目标多远
				view.walk_to(float(a[1]), float(a[2]))
				var row := []
				for p in view.walker.trail:
					if core.map.would_trigger(roundi(p[1]), roundi(p[0])): row.append(p)
				print("WALKCROSS route=%d 点，经过会触发的格 %s" % [view.walker.trail.size(), str(row)])
				var t4 := Time.get_ticks_msec()
				await get_tree().create_timer(0.3).timeout
				await _until(func(): return (view.walker.trail.is_empty() and not busy) or Time.get_ticks_msec() - t4 > 30000)
				await get_tree().create_timer(1.5).timeout
				var h = view.walker.hero
				print("WALKCROSS target=(%s,%s) hero=(%.1f,%.1f) trail=%d busy=%s 踩格处理=%s" % [a[1], a[2], h.x, h.z, view.walker.trail.size(), busy, str(cross_log.map(func(c): return "(%d,%d)%s" % [c[0] % 64, c[0] / 64, c[1]]))])
				cross_log.clear()
			"gotalk":  ## 复现：点事件格（走到旁边后自动调查），报告是否调查、主角停在哪。gotalk 内核sx 内核sy
				var cz := int(a[1])
				var cx := int(a[2])
				var ends := presentation_count
				view.walker.go(float(cx), float(cz), cx + 64 * cz)
				if a.size() > 3 and a[3] == "busy":  ## 干扰：快到时内核正忙（到达那一帧 busy）
					await _until(func(): return view.walker.trail.size() <= 1)
					busy = true
					await get_tree().create_timer(1.0).timeout
					busy = false
				elif a.size() > 3 and a[3] == "hud":  ## 干扰：走路途中界面切回 hud（如上一段对话收尾）
					await get_tree().create_timer(0.3).timeout
					inn.go("hud")
				var t3 := Time.get_ticks_msec()
				await _until(func(): return (view.walker.trail.is_empty() and view.walker.goal == null and not busy) or Time.get_ticks_msec() - t3 > 30000)
				await get_tree().create_timer(1.5).timeout
				print("GOTALK target=(%d,%d) hero_cell=(%d,%d) near=%s busy=%s presentations=%d" % [cz, cx, view.walker.here() / 64, view.walker.here() % 64, view.walker.near_cell(cx + 64 * cz), busy, presentation_count - ends])
			"innsave":  ## 演示：存进场景界面的第 N 欄（同玩家在選單存檔），再打开读取列表
				print("INNSAVE ", Journal.store(self, int(a[1])))
				inn.open_slots("load")
				await get_tree().create_timer(0.5).timeout
			"savelist":  ## 演示：标题画面的读取存档列表
				_save_picker()
				await get_tree().create_timer(0.5).timeout
			"namewait":  ## 演示：下一次新游戏停在起名界面，由下面几条驱动
				demo_naming = true
			"nametype":  ## 演示：在起名框输入文字（同玩家打字，走同一条清洗与 5 字截断）；文字里 _ 写空格
				await _until(func(): return naming != null)
				naming.field.grab_focus()
				naming.field.text = ""
				naming.field.insert_text_at_caret(" ".join(a.slice(1)).replace("_", " "))
				naming.field.text_changed.emit(naming.field.text)   ## 玩家打字时 LineEdit 发这个信号；程序插入不发，补上
				await get_tree().create_timer(0.3).timeout
				print("NAMETYPE in=%s shown=%s value=%s count=%d" % [" ".join(a.slice(1)), naming.field.text, naming.value(), naming.graphemes(naming.value()).size()])
			"namekb":  ## 演示：模拟系统键盘高度（窗口像素），看面板是否被挡
				naming.fake_keyboard = float(a[1])
				await get_tree().create_timer(0.3).timeout
			"nameok":
				naming._confirm()
				demo_naming = false
				await get_tree().create_timer(0.5).timeout
			"innflag":  ## 演示：之后进场景挂正式场景界面（inn），不重挂当前场景（新游戏前用）
				demo_inn = true
			"talkshots":  ## 演示：对白逐页截图并逐页按继续（开场对话框 sheet 与场景界面 inn 都认），打印内核请求顺序；收满 N 句或 5 分钟停。talkshots 前缀 句数
				demo_trace = true
				var keep_delay := demo_delay
				demo_delay = 3600.0   ## 期间不自动按继续，由本命令逐页按
				var want := int(a[2])
				var got := 0
				var t0 := Time.get_ticks_msec()
				while got < want and Time.get_ticks_msec() - t0 < 300000:
					await get_tree().process_frame
					if _box_waiting and box.visible and box.page != "talk":  ## 掷属性等非对白框：同自动演示，1 秒后选第一项
						await get_tree().create_timer(1.0).timeout
						if _box_waiting and box.visible and box.page != "talk":
							_close_box(0)
						continue
					var on_sheet: bool = _box_waiting and box.visible and box.page == "talk"
					var on_inn: bool = inn != null and inn.page == "talk" and inn.waiting
					if not on_sheet and not on_inn:
						continue
					await get_tree().create_timer(0.8).timeout
					var n_pages: int = box.total if on_sheet else inn.pages
					for p in n_pages:
						await RenderingServer.frame_post_draw
						get_viewport().get_texture().get_image().save_png("%s/%s_%02d_%d.png" % [shot_dir, a[1], got + 1, p + 1])
						print("TALKSHOT %d page %d/%d %s" % [got + 1, p + 1, n_pages, "sheet" if on_sheet else "inn"])
						if on_sheet:
							box.choose("next" if box.leaf + 1 < box.total else "op0")
						else:
							inn.activate("more")
						await get_tree().create_timer(0.6).timeout
					got += 1
				demo_delay = keep_delay
				print("TALKSHOTS done=%d" % got)
			"depart":  ## 演示：大地图上点某场景出发（同玩家在地图界面选目的地），等到进入该场景或 120 秒
				var dest := int(a[1])
				for k in 5:  ## 界面忙时 depart 直接返回，隔 1 秒重试
					await _until(func(): return not busy)
					inn.depart(dest)
					await get_tree().create_timer(1.0).timeout
					print("DEPART try=%d busy=%s route=%s remaining=%d" % [k, busy, inn.preview != null and not inn.preview.is_empty(), inn.remaining.size()])
					if not inn.remaining.is_empty() or core.save.Where == 1:
						break
				var t1 := Time.get_ticks_msec()
				var arrived := func(): return (core.save.Where == 1 and core.save.CurScene == dest and not busy) or Time.get_ticks_msec() - t1 > 120000
				while not arrived.call():
					await _until(arrived)
				print("DEPART %d where=%d scene=%d" % [dest, core.save.Where, core.save.CurScene])
			"innon":  ## 演示：之后进场景挂正式场景界面（inn），并重挂当前场景
				demo_inn = true
				await _show_scene(core.save.CurScene)
				_sync_view()
				await get_tree().create_timer(1.0).timeout
			"innpress":  ## 演示：按正式场景界面上的某个按钮（如 more = 对话继续）
				inn.activate(a[1])
				await get_tree().create_timer(float(a[2]) if a.size() > 2 else 0.8).timeout
			"gotoexit":  ## 演示：走到当前场景第 1 个出口格（HD x = ExitY，z = ExitX），走出场景回大地图
				var sc = core.save.Rscene[core.save.CurScene]
				view.walk_to(float(sc.ExitY[0]), float(sc.ExitX[0]))
				await get_tree().create_timer(0.3).timeout
				await _until(func(): return view == null or (view.walker.trail.is_empty() and not busy))
			"fxprobe":  ## 调试：统计下一场战斗内核发出的 magic_animation 数与适配器实际开播（started）数，只读不改
				_fx_probe()
			"battle":  ## 演示：直接打一场（自动），打印用时
				var t0 := Time.get_ticks_msec()
				await _battle(int(a[1]), 1)
				print("BATTLE %s took %d ms at speed %s" % [a[1], Time.get_ticks_msec() - t0, str(Cheat.battle_speed())])
			"teleport":  ## 演示：金手指传送到某场景（不等）
				cheat_teleport(int(a[1]))
			"core":  ## 演示：只读入当前内容包的新游戏存档（不跑开场）
				_new_core(0, DATA)
			"runevent":  ## 演示：在某场景直接执行某事件（runevent 事件号 场景号），不等，配合 gif 录对话
				core.save.Where = 1
				core.save.CurScene = int(a[2])
				core.save.CurItem = int(a[3]) if a.size() > 3 else -1   ## 可选：当作「使用某物品」触发
				var eid := int(a[1])
				_run_kernel(func(): await core.event.callEvent(eid))
			"newgame_go":  ## 演示：开始新游戏但不等（配合 gif 录开场）
				_new_game()
			"newgame":  ## 演示：新游戏（掷属性自动接受）
				_new_game()
				await _until(func(): return not busy and (view != null or panel.visible))
				await get_tree().create_timer(1.0).timeout
			"scene_gif":  ## 进场景并立刻开始录（进门事件里的演出）：scene_gif 场景 名字 帧数 间隔
				_start_at_scene(int(a[1]), 0)
				await _until(func(): return view != null)
				view.width = 18.0
				for i in int(a[3]):
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [shot_dir, a[2], i])
					await get_tree().create_timer(float(a[4])).timeout
			"scene":
				_start_at_scene(int(a[1]), int(a[2]) if a.size() > 2 else 0)
				await _until(func(): return (view != null or (core != null and core.save.Where != 1)) and not busy and not _box_waiting)
				await get_tree().create_timer(1.0).timeout
			"wait":
				await get_tree().create_timer(float(a[1])).timeout
				await _until(func(): return not busy and not _box_waiting)
			"hold":
				var dirs := {"上": Vector2i(0, -1), "下": Vector2i(0, 1), "左": Vector2i(-1, 0), "右": Vector2i(1, 0)}
				view.walker.axes = dirs[a[1]]
				await get_tree().create_timer(float(a[2])).timeout
				view.walker.axes = Vector2i.ZERO
			"goto":
				view.walk_to(float(a[1]), float(a[2]))
				await get_tree().create_timer(0.2).timeout
				await _until(func(): return view == null or (view.walker.trail.is_empty() and not busy))
			"click":
				var cell := int(a[1]) + 64 * int(a[2])
				view.walker.go(float(a[1]), float(a[2]), cell)
				await get_tree().create_timer(0.3).timeout
				await _until(func(): return view == null or (view.walker.trail.is_empty() and not busy and not _box_waiting))
			"clickgo":  ## 点事件格后不等待（配合 gif 录下走路与对话）
				view.walker.go(float(a[1]), float(a[2]), int(a[1]) + 64 * int(a[2]))
			"zoom":
				view.width = float(a[1])
			"answer":  ## 自动应答的停留秒数
				demo_delay = float(a[1])
			"pic":  ## 调试：改当前场景某事件格的贴图（如 pic 2 0 = 让 2 号事件的人离场），随即同步画面
				core.save.set_ddata(core.save.CurScene, int(a[1]), 5, int(a[2]))
				_sync_view()
				await get_tree().create_timer(0.5).timeout
			"team":  ## 调试：直接设队伍，如 team 0,27,30
				var ids := a[1].split(",")
				for k in 6:
					core.save.TeamList[k] = int(ids[k]) if k < ids.size() else -1
			"answers":  ## 选择题答案序列，如 answers 1,0
				demo_answers = []
				for t in a[1].split(","):
					demo_answers.append(int(t))
			"act":
				_investigate(_face(_hero_dir()))
				await get_tree().create_timer(0.2).timeout
			"shot":
				await RenderingServer.frame_post_draw
				get_viewport().get_texture().get_image().save_png("%s/%s.png" % [shot_dir, a[1]])
			"gif":
				var n := int(a[2])
				var dt := float(a[3])
				for i in n:
					await RenderingServer.frame_post_draw
					get_viewport().get_texture().get_image().save_png("%s/%s_%03d.png" % [shot_dir, a[1], i])
					if i % 10 == 0 and view != null and view.walker != null:
						print("FRAME %d t=%.2f hero=(%.1f,%.1f) busy=%s box=%s" % [i, Time.get_ticks_msec() / 1000.0, view.walker.hero.x, view.walker.hero.z, busy, _box_waiting])
					await get_tree().create_timer(dt).timeout
			"gifsmall":  ## 录帧缩到 640 宽再写盘（写小图快，采样更密）：gifsmall 名字 帧数 间隔
				for i in int(a[2]):
					await RenderingServer.frame_post_draw
					var im := get_viewport().get_texture().get_image()
					im.resize(640, 360, Image.INTERPOLATE_BILINEAR)
					im.save_png("%s/%s_%04d.png" % [shot_dir, a[1], i])
					await get_tree().create_timer(float(a[3])).timeout
			"state":
				if view == null:
					print("STATE where=%d（不在 HD 场景）" % core.save.Where)
					continue
				var s := core.save
				print("STATE where=%d scene=%d sx=%d sy=%d cur_pics=%s" % [s.Where, s.CurScene, s.Sx, s.Sy, str([s.ddata(s.CurScene, 0, 5), s.ddata(s.CurScene, 1, 5)])])
				var vis := {}
				for e in view.npc_ev:
					vis[e] = view.npc_ev[e].node.visible
				print("NPC visible ", vis)
				var acts := {}
				for nm in view.npcs:
					acts[nm] = view.npcs[nm].visible
				var rs := {}
				for i in view.data.meshes.size():
					if String(view.data.meshes[i].name).begins_with("restore@") and view.mesh_nodes.has(i):
						rs[view.data.meshes[i].name] = view.mesh_nodes[i].visible
				print("ACTORS ", acts, " RESTORE ", rs)
	get_tree().quit()


## 调试：配乐状态日志（演示专用）。时间按已画帧数 / 30（--write-movie --fixed-fps 30 时即视频时间）
func _music_log() -> void:
	var last := ""
	while true:
		var battle := -1
		for n in get_tree().root.find_children("*", "AudioStreamPlayer", true, false):
			if n.get_script() == preload("res://combat/audio/underscore.gd") and n.playing:
				battle = n.track
		var where := "title" if core == null else ("scene%d" % core.save.CurScene if core.save.Where == 1 else ("map" if core.save.Where == 0 else "where%d" % core.save.Where))
		var now := "ensemble=%s suspended=%s battle=%d at=%s" % [ensemble.score_key, ensemble.suspended, battle, where]
		if now != last:
			print("MUSIC t=%.1f %s" % [Engine.get_frames_drawn() / 30.0, now])
			last = now
		await get_tree().process_frame


## 调试探针：盖在出招适配器前面计数，原样转发请求（演示专用）
class FxCounter:
	var inner
	var sent := []
	var mags := []
	var magic := -1
	func request(req: Dictionary):
		if req.type == "magic_name":
			magic = int(req.get("magic", -1))
		if req.type == "magic_animation":
			sent.append(req)
			mags.append(magic)
			magic = -1
		return await inner.request(req)


func _fx_probe() -> void:
	var stage = null
	while stage == null:
		await get_tree().process_frame
		for n in get_tree().root.find_children("*", "Node2D", true, false):
			if n.get_script() == preload("res://play/battle_stage.gd") and n.battle != null and n.battle.presenter == n.player:
				stage = n
	var b: KysBattle = stage.battle
	var c := FxCounter.new()
	c.inner = b.presenter
	b.presenter = c
	var played := []
	stage.player.started.connect(func(req): played.append(req))
	print("FXPROBE armed")
	while is_instance_valid(stage):
		await get_tree().process_frame
	var cat: Dictionary = preload("res://combat/fighter.gd").catalog.effects
	for k in c.sent.size():
		var r: Dictionary = c.sent[k]
		var hit := played.any(func(q): return q == r)
		var mn: String = names.magic[c.mags[k]] if c.mags[k] >= 0 else "-"
		print("FX bnum=%d role=%s magic=%s effect=%d in_catalog=%s played=%s" % [r.bnum, names.role[b.Brole[r.bnum].rnum], mn, r.effect, cat.has(str(r.effect)), hit])
	print("FXPROBE magic_animation=%d started=%d" % [c.sent.size(), played.size()])


func _until(cond: Callable) -> void:
	var t := 0.0
	while not cond.call() and t < 60.0:
		await get_tree().process_frame
		t += get_process_delta_time()
