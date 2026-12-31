extends "res://world/scene_view.gd"
## A single, private World3D. Only the camera defaults and the uniform schema
## come from 052. No exported geometry, actor files, texture stores or playback.
const Geo := preload("res://v2/warm/geometry.gd")
const BRIDGE := "res://world/s052"
const COAST := "res://world_dragon/s070"
const METAL := preload("res://play/story/metal.gdshader")
const CENTER := Vector3(28, 1, 28)
var _pixel: ImageTexture
var _next := 0

func _ready() -> void:
	set_process(false)
	set_process_unhandled_input(false)
	v2_active = true
	data_dir = BRIDGE
	data = JSON.parse_string(FileAccess.get_file_as_string(BRIDGE + "/scene.json"))
	view = {"water": {"line": -0.887}, "sun": {"target": [28,1,28], "half": 3.0}}
	S = {"x": CENTER.x, "y": CENTER.y, "z": CENTER.z, "angle": 0.2, "elev": 0.38, "span": 8.5}
	data.uniforms.shadowRes = 96
	data.uniforms.player = {"v3": [28,0,28]}
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.55, 0.65, 0.4, 1.0))
	img.generate_mipmaps()
	_pixel = ImageTexture.create_from_image(img)
	tex["_black"] = _pixel
	for entry in data.tex:
		tex[entry.id] = _pixel
	# Inherit the main MSAA setting, transparent mask/reflection, 2x cutaway,
	# unpacked depth targets and the HDR-to-LDR post-processing chain.
	_build_viewports()
	refl_vp.size = Vector2i(80,64)
	mask_vp.size = Vector2i(48,72)
	var packed := lite_assets and OS.get_environment("NOMOBILEMESH") == ""
	var full := Geo.surface(false, true, true)
	var standard := Geo.surface(true, true, true) if packed else full
	_surface(standard)
	_surface(Geo.surface(packed, false, false))
	# 046 g5 and g6 retain full precision even in mesh_mobile.
	if packed:
		_surface(full)
	_place(standard, _mat("sun_basic", sun_mats), L_SUN)
	var metal := ShaderMaterial.new()
	metal.shader = METAL
	_place(Geo.surface(false, true, true, false, 86.0), metal, L_MAIN | L_THRU)
	# Dragon 012 uses the same cloud shader on two vertex formats. The
	# mobile pack remaps picture meshes to half floats while an unpacked
	# LITE preview still uses the original full-precision vertices.
	var cloud:=ShaderMaterial.new()
	cloud.shader=preload("res://v2/surfaces/cloud.gdshader")
	cloud.set_shader_parameter("cloud_sheet",_pixel)
	_place(full,cloud,L_MAIN | L_THRU)
	if packed:
		_place(standard,cloud,L_MAIN | L_THRU)
	for depth in [false,true]:
		var smoke:=ShaderMaterial.new()
		smoke.shader=V2.program(V2.SMOKE)
		smoke.set_shader_parameter("depth_only",depth)
		_place(standard,smoke,(L_AUX|L_THRU_D) if depth else (L_MAIN|L_THRU))
	_mist(standard)
	_mist(Geo.surface(packed, false, true))
	_sprites(packed)
	_water(BRIDGE, standard)
	# Both the 070 coast and 077 pool have no UV stream. Use one format
	# per asset tier. The UV-bearing water planes use the bridge layout.
	_water(COAST, Geo.surface(packed, false, true))
	if packed:
		# Native Dragon assets retain full precision at either quality.
		# 077 has sun-only meshes as well as UV-less water.
		_mist(full)
		_place(full,_mat("sun_basic",sun_mats),L_SUN)
		_water(BRIDGE,full)
		_water(COAST,Geo.surface(false,false,true))
	data_dir = BRIDGE
	_actors()
	_build_post()
	for child in get_children():
		if child is CanvasLayer:
			# Exercise the root canvas blit too. A hidden CanvasLayer leaves
			# its pipeline cold. Only ever draw a black pixel behind the cover.
			child.layer = -64
			var blit := child.get_child(0) as TextureRect
			blit.set_anchors_and_offsets_preset(Control.PRESET_TOP_LEFT)
			blit.size = Vector2.ONE
			blit.modulate = Color.BLACK
	_apply_uniforms()
	update_camera()
	# No history is available on the first frame. Let each cutaway actually draw.
	for mat in thru_mats:
		mat.set_shader_parameter("fade", _pixel)
		mat.set_shader_parameter("player", CENTER + Vector3.UP * 3.0)

	# Submit interface primitives during the same two frames. Keep the
	# tiny canvas behind the opaque cover, with no focus or scene input.
	var panel:=CanvasLayer.new()
	panel.layer=-70
	add_child(panel)
	for turn in [false,true]:
		var sample=preload("res://v2/warm/folio.gd").new()
		sample.turn=turn
		sample.pixel=_pixel
		panel.add_child(sample)
	preload("res://combat/places/prepare.gd").attach(self,packed)

func _cell() -> Transform3D:
	var col := _next % 6
	var row := floori(_next / 6.0)
	_next += 1
	return Transform3D(Basis.IDENTITY, CENTER + Vector3((col-2.5)*0.51, (row-1.0)*0.53, 0))

func _place(mesh: Mesh, material: Material, layers: int) -> void:
	_instance(mesh, _cell(), material, layers, main_vp)

func _surface(mesh: Mesh) -> void:
	var pose := _cell()
	_instance(mesh, pose, _mat("surface_main", scene_mats), L_MAIN, main_vp)
	_instance(mesh, pose, _mat("surface_main", thru_mats), L_THRU, main_vp)
	_instance(mesh, pose, _mat("surface_main", refl_mats), L_REFL, main_vp)
	# Exercise all three shared colour programs in every active vertex format.
	data_dir = "res://world/s015"
	var indoor := _mat("surface_main", scene_mats)
	_instance(mesh, _cell(), indoor, L_MAIN | L_THRU | L_REFL, main_vp)
	data_dir = "res://world_dragon/s028"
	_instance(mesh, _cell(), _mat("surface_main", scene_mats), L_MAIN | L_THRU | L_REFL, main_vp)
	data_dir = BRIDGE
	_instance(mesh, pose, _mat("surface_aux", scene_mats), L_AUX, main_vp)
	_instance(mesh, pose, _mat("surface_aux", thru_mats), L_THRU_D, main_vp)
	_instance(mesh, pose, _mat("surface_shadow", sun_mats), L_SUN, main_vp)

func _mist(mesh: Mesh) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = 1
	mm.set_instance_transform(0, _cell())
	for channel in [["basic_main", L_MAIN | L_THRU], ["basic_aux", L_AUX | L_THRU_D]]:
		var node := MultiMeshInstance3D.new()
		node.layers = channel[1]
		var mat := _mat(channel[0], scene_mats)
		mat.set_shader_parameter("color", Vector3.ONE)
		node.material_override = mat
		node.multimesh = mm
		node.extra_cull_margin = 10.0
		main_vp.add_child(node)

func _sprites(packed: bool) -> void:
	var points := Geo.surface(packed, false, false, true)
	data_dir = "res://world/s046"
	var dust := _mat("points_main", scene_mats)
	dust.set_shader_parameter("color", Vector3.ONE)
	dust.set_shader_parameter("size", 3.0)
	dust.set_shader_parameter("opacity", 0.8)
	dust.set_shader_parameter("map", _pixel)
	dust.set_shader_parameter("useMap", true)
	_place(points, dust, L_MAIN | L_THRU)
	data_dir = "res://world/s070"
	var flies := _mat("custom10_main", scene_mats)
	flies.set_shader_parameter("scale", 3.0)
	_place(points, flies, L_MAIN | L_THRU)
	data_dir = "res://world/s031"
	for shader in ["custom11_main", "custom12_main"]:
		_place(points, _mat(shader, scene_mats), L_MAIN | L_THRU)

func _water(source: String, mesh: Mesh) -> void:
	data_dir = source
	var pose := _cell()
	for channel in [["custom0_main", L_MAIN | L_THRU], ["custom0_aux", L_AUX | L_THRU_D]]:
		var mat := _mat(channel[0], scene_mats)
		mat.set_shader_parameter("shore", _pixel)
		mat.set_shader_parameter("waveTex", _pixel)
		if source == COAST:
			mat.set_shader_parameter("waterFocus", Vector2(28,28))
			mat.set_shader_parameter("swellRate", 1.0)
		custom_mats.append([mat, 0])
		_instance(mesh, pose, mat, channel[1], main_vp)

func _actors() -> void:
	hero = Skeleton3D.new()
	var rig := hero as Skeleton3D
	rig.add_bone("root")
	rig.position = CENTER - Vector3.UP
	main_vp.add_child(rig)
	var body := MeshInstance3D.new()
	body.mesh = Geo.actor(true, false, _pixel)
	body.skeleton = NodePath("..")
	body.skin = rig.create_skin_from_rest_transforms()
	body.position = Vector3.UP
	rig.add_child(body)
	_dress(rig, [], true)
	var extras := Node3D.new()
	main_vp.add_child(extras)
	for compressed in [false, true]:
		var actor := MeshInstance3D.new()
		actor.mesh = Geo.actor(false, compressed, _pixel)
		actor.transform = _cell()
		extras.add_child(actor)
	_dress(extras, [], false)
