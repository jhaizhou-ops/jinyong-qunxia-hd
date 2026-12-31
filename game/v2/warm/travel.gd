extends SubViewport
## Compile travel formats in the same two frames as the scene stage. No map
## archive, gameplay state, or live actor is required, even on an edition switch.
const Geo = preload("res://v2/warm/geometry.gd")
const Traveller = preload("res://play/travel/traveller.gd")
const ROOT = "res://play/travel/relief/"
var swatches: Array[StandardMaterial3D] = []

func _ready() -> void:
	own_world_3d = true
	size = Vector2i(64, 48)
	msaa_3d = Traveller.travel_msaa()
	render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var camera := Camera3D.new()
	camera.projection = Camera3D.PROJECTION_ORTHOGONAL
	camera.keep_aspect = Camera3D.KEEP_WIDTH
	camera.size = 8.
	camera.environment = Environment.new()
	camera.environment.background_mode = Environment.BG_COLOR
	camera.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	camera.environment.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	add_child(camera)
	camera.look_at_from_position(Vector3(0, 7, 10), Vector3.ZERO, Vector3.UP)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-40, -47, 0)
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
	sun.shadow_enabled = true
	add_child(sun)
	var ground := PlaneMesh.new()
	var card := QuadMesh.new()
	var brush := _surface(true)
	_simple(ground, preload(ROOT+"earth.gdshader"))
	_simple(ground, preload(ROOT+"sea.gdshader"))
	_simple(ground, preload(ROOT+"frontier.gdshader"))
	_simple(card, preload(ROOT+"vapour.gdshader"))
	var landmark := _simple(card, preload(ROOT+"landmark.gdshader"))
	landmark.set_shader_parameter("extent", Vector3(1, 1, .2))
	_simple(brush, preload(ROOT+"crests.gdshader"))
	_simple(brush, preload(ROOT+"breakers.gdshader"))
	_simple(brush, preload(ROOT+"junk.gdshader"), true)
	_simple(brush, preload(ROOT+"solid.gdshader"))
	_batch(brush, preload(ROOT+"solid.gdshader"))
	# District rock 15 and voyage scatter 36/37 lack UVs. Their batches
	# already enter the tree at the village but first draw at the coast.
	_batch(_surface(false), preload(ROOT+"solid.gdshader"))
	_batch(card, preload(ROOT+"grove.gdshader"))
	_actor()

# Match both vertex layouts of TravelBank.read_mesh().
func _surface(brush: bool) -> ArrayMesh:
	var data := Geo._base(brush, false)
	data[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	data[Mesh.ARRAY_CUSTOM0] = PackedByteArray([90,100,80,0, 90,100,80,0, 90,100,80,0])
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, data, [], {}, Mesh.ARRAY_FORMAT_CUSTOM0)
	return mesh

func _simple(mesh: Mesh, program: Shader, shadow := false) -> ShaderMaterial:
	var part := MeshInstance3D.new()
	part.mesh = mesh
	var mat := ShaderMaterial.new()
	mat.shader = program
	part.material_override = mat
	if not shadow:
		part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	return mat

func _batch(mesh: Mesh, program: Shader) -> void:
	var batch := MultiMesh.new()
	batch.transform_format = MultiMesh.TRANSFORM_3D
	batch.mesh = mesh
	batch.instance_count = 1
	batch.set_instance_transform(0, Transform3D.IDENTITY)
	var part := MultiMeshInstance3D.new()
	part.multimesh = batch
	var mat := ShaderMaterial.new()
	mat.shader = program
	part.material_override = mat
	add_child(part)

func _actor() -> void:
	var rig := Skeleton3D.new()
	rig.add_bone("root")
	add_child(rig)
	var pixel := ImageTexture.create_from_image(Image.create(4, 4, false, Image.FORMAT_RGBA8))
	var mesh := Geo.actor(true, false, pixel)
	for hair in [false, true]:
		var part := MeshInstance3D.new()
		part.mesh = mesh
		part.skeleton = NodePath("..")
		part.skin = rig.create_skin_from_rest_transforms()
		var mat := Traveller.travel_material(hair, pixel)
		part.material_override = mat
		swatches.append(mat)
		rig.add_child(part)
