extends RefCounted
## Call once per active quality preset, before presenting the first scene.
const Stage := preload("res://v2/warm/stage.gd")

static func prepare(host: Node, lite: bool) -> void:
	if not is_instance_valid(host) or not host.is_inside_tree() or DisplayServer.get_name() == "headless":
		return
	var tree := host.get_tree()
	if OS.get_environment("V2_WAR_BANK")!="0":
		preload("res://v2/warm/terrain.gd").begin(host)
	var stage := Stage.new()
	stage.lite = lite
	stage.lite_assets = lite or OS.has_feature("lite_assets") or OS.has_feature("kys_app")
	stage.interactive = false
	stage.fit_window = false
	stage.render_size = Vector2i(160, 128)
	host.add_child(stage)
	var resident = host.get("v2_world")
	if is_instance_valid(resident):
		var travel := preload("res://v2/warm/travel.gd").new()
		stage.add_child(travel)
		# Keep generated StandardMaterial shaders alive across the title and
		# edition changes. These two tiny swatches contain no game textures.
		resident.travel_swatches = travel.swatches
	# The benchmark disables the automatic render loop. A post-draw signal alone
	# would never resume it. Allow pending skinned mesh updates before submitting.
	for i in 2:
		if "--disable-render-loop" in OS.get_cmdline_args():
			await tree.process_frame
			if not is_instance_valid(stage) or not stage.is_inside_tree():
				return
			RenderingServer.force_draw(false, 1.0/60.0)
		else:
			await RenderingServer.frame_post_draw
			if not is_instance_valid(stage) or not stage.is_inside_tree():
				return
	# Remove the private stage before the caller measures or draws its first scene.
	stage.free()
