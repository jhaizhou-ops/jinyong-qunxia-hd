extends RefCounted
## Exploration only. An automatic fallback belongs to one live view. Only
## a player's explicit choice is retained across saves, editions and launches.
const Probe := preload("res://v2/surface_probe.gd")
const LOG_PATH := "user://scene_render.log"
var manual := false
var revision := 0
var sample: Callable = Probe.check

static func report(scene: String, reason: String, asset := "", detail := {}) -> void:
	# No save data, personal identifiers, absolute paths or screenshots.
	var row := {
		"time":Time.get_datetime_string_from_system(true), "scene":scene,
		"gpu":RenderingServer.get_video_adapter_name(),
		"driver":RenderingServer.get_current_rendering_driver_name(),
		"renderer":RenderingServer.get_current_rendering_method(),
		"system":OS.get_name(), "engine":Engine.get_version_info().string,
		"reason":reason,
	}
	if asset.begins_with("res://"):row.asset=asset
	if not detail.is_empty():row.sample=detail
	var append := FileAccess.file_exists(LOG_PATH) and FileAccess.get_size(LOG_PATH)<65536
	var file := FileAccess.open(LOG_PATH, FileAccess.READ_WRITE if append else FileAccess.WRITE)
	if file:
		file.seek_end()
		file.store_line(JSON.stringify(row))

func toggle(game) -> void:
	var view = game.view
	var live: bool = is_instance_valid(view) and view.has_method("set_surface_compat")
	var enable: bool = not view.surface_compat if live else not manual
	revision += 1
	if live and not view.set_surface_compat(enable):
		report(view.data_dir,"switch_failed")
		game._toast("場景模式切換失敗")
		return
	manual = enable
	game._save_pref("view","scene_compat",manual)
	if live:report(view.data_dir,"manual_safe" if enable else "manual_standard")

func _current(game, view, token:int) -> bool:
	return (revision==token and is_instance_valid(game) and is_instance_valid(view)
		and game.view==view and view.is_inside_tree() and not view.is_queued_for_deletion())

func monitor(game, view) -> void:
	var token := revision
	if not _current(game,view,token):return
	if view._color_bind_failed:
		report(view.data_dir,"material_binding_failed")
		if not view.set_surface_compat(true):
			game.scene_render_warning(view)
			return
	if view.missing_geometry:
		game.scene_render_warning(view)
		return
	if not view.lite or DisplayServer.get_name()=="headless":return
	await verify(game,view,token)

func verify(game,view,token:int) -> void:
	var first: Dictionary = await sample.call(view)
	if not _current(game,view,token) or not first.failed:return
	# Ignore incomplete first frames, resizes and transient occlusion.
	var second: Dictionary = await sample.call(view)
	if not _current(game,view,token) or not second.failed:return
	report(view.data_dir,second.reason,"",second)
	if not view.surface_compat and view.set_surface_compat(true):
		var after: Dictionary = await sample.call(view)
		if not _current(game,view,token):return
		if not after.failed:
			report(view.data_dir,"auto_safe","",after)
			game._toast("已切換場景相容模式")
			return
		report(view.data_dir,"safe_still_empty","",after)
	game.scene_render_warning(view)
