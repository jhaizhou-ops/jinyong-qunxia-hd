extends Node
## 首次运行预热（线3；jhz 12-18 定：片头背后开始，片头完了还没好就进载入页「江上孤舟」，进度条按真实完成项走）。
## 并入 render-v2 后：着色器靠资源包里的预烘焙缓存 + render-v2 自己的预热（v2/warm.gd 搭一个不显示的小舞台画两帧，
## 把场景、人物、战场的管线建好），逐景预编作废。会占主线程的步骤一律在片头之后做，做之前先把文案和进度画出来。

const Guard := preload("res://play/map_guard.gd")

signal progressed(done: int, total: int)
signal step_started(text: String)   ## 阻塞步骤开始前：载入页据此换文案
signal finished
signal blocking_allowed

var game
var cover: Control   ## 大地图预热要压在它下面（载入页所在的护板）
var done := 0
var total := 2
var is_done := false
var warmed := false
var allow_blocking := false

func start(g, c: Control) -> void:
	game = g
	cover = c
	_run()

## 片头结束（或不放片头）：可以做会阻塞的项了
func allow() -> void:
	if not allow_blocking:
		allow_blocking = true
		blocking_allowed.emit()

func _step() -> void:
	done += 1
	progressed.emit(done, total)

## 阻塞步骤开始前：换文案、等这一帧真正画出来，停住时画面是刚更新过的进度与文案
func _announce(text: String) -> void:
	step_started.emit(text)
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw

func _run() -> void:
	await get_tree().process_frame
	if not allow_blocking:
		await blocking_allowed
	var lite: bool = OS.has_feature("mobile") or OS.get_environment("LITE") != ""
	await _announce("佈置場景……")
	await preload("res://v2/warm.gd").prepare(game, lite)
	_step()
	if Guard.tier() > 0:   ## 这台设备在这一步闪退过：不再预热，记成做完，进大地图时多等一下
		Guard.note("跳过大地图预热")
		warmed = true
	else:
		await _announce("整理大地圖……")
		Guard.begin("整理大地图：读取")
		warmed = await load("res://play/road_warm.gd").warm(game, cover)
		Guard.finish()
		Guard.note("整理大地图：完成")
	_step()
	is_done = true
	finished.emit()
