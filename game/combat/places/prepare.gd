extends RefCounted
## Synthetic WAR draw formats only. No scene JSON, actor banks, save, combat
## state, sound or RNG. Everything is owned by the two-frame warm stage.
const Surface = preload("res://v2/surfaces/bind.gd")
const RECTS = [
	preload("res://combat/arena.gdshader"), preload("res://combat/places/passage.gdshader"),
	preload("res://combat/air.gdshader"), preload("res://combat/breath.gdshader"),
	preload("res://combat/ground_wake.gdshader"), preload("res://combat/brocade.gdshader"),
	preload("res://combat/impulse.gdshader"), preload("res://combat/wash.gdshader"),
	preload("res://combat/matter.gdshader"), preload("res://combat/dragon/sky.gdshader"),
	preload("res://play/battle_paper.gdshader"), preload("res://play/battle_loupe.gdshader")
]
const SKIN = preload("res://combat/skin.gdshader")
const TRAILS = preload("res://combat/release/trails.gdshader")
const PIECE = preload("res://combat/set_piece.gdshader")
const TRIANGLES = [
	preload("res://combat/filament.gdshader"), preload("res://combat/release/fissure.gdshader"),
	preload("res://combat/silk.gdshader")
]
static var submitted:=false
static var glow:CanvasItemMaterial

class Marks extends Node2D:
	func _draw() -> void:
		draw_circle(Vector2(4,4),2.,Color.WHITE,true,-1.,true)
		var points:=PackedVector2Array([Vector2(1,1),Vector2(3,1),Vector2(1,3)])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),PackedInt32Array([0,1,2]),points,
			PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE]))
		draw_line(Vector2(1,1),Vector2(6,6),Color.WHITE,1.4,true)
		draw_rect(Rect2(0,0,5,5),Color.WHITE)
		draw_primitive(PackedVector2Array([Vector2(1,1),Vector2(3,1),Vector2(1,3)]),PackedColorArray([Color.WHITE]),PackedVector2Array())


class Stroke extends Node2D:
	func _draw() -> void:
		var corners:=PackedVector2Array([Vector2(0,1),Vector2(3,1),Vector2(0,3)])
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),PackedInt32Array([0,1,2]),corners,
			PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE]),PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN]))

static func _material(shader:Shader) -> ShaderMaterial:
	var mat:=ShaderMaterial.new()
	mat.shader=shader
	return mat

static func _fields(stage) -> void:
	# The cellblock adds full RGBA float channels, with neither indices nor
	# normals. Submit precisely that stream to the existing three cameras.
	var cell=preload("res://combat/places/cellblock.gd").new()
	cell.st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 3:cell.st.set_custom_format(i,SurfaceTool.CUSTOM_RGBA_FLOAT)
	cell.face(Vector3.ZERO,Vector3.RIGHT*.2,Vector3.UP*.2,Vector3.BACK,4)
	var wall=cell.st.commit()
	var xf=stage._cell()
	# The warm stage includes both colour programs before the first depth
	# pass. Select the same three programs as the actual Dragon cellblock.
	var passes := {
		Surface.color_path(Surface.PROFILES["res://world_dragon/s082"]): stage.L_MAIN,
		Surface.BASE + Surface.PATHS.surface_aux + ".gdshader": stage.L_AUX,
		Surface.BASE + Surface.PATHS.surface_shadow + ".gdshader": stage.L_SUN,
	}
	for mat in stage.scene_mats + stage.sun_mats:
		var path: String = mat.shader.resource_path
		if not passes.has(path):continue
		stage._instance(wall,xf,mat,passes[path],stage.main_vp)
		passes.erase(path)
		if passes.is_empty():break
	assert(passes.is_empty(), "Missing cellblock warm passes: " + str(passes))
	if stage.lite:
		# Battle preferences scale main colour only. This uses a different
		# framebuffer format from the exploration camera on Metal.
		var reduced=stage._vp(Vector2i(32,32))
		reduced.scaling_3d_scale=.78
		reduced.msaa_3d=Viewport.MSAA_2X
		var eye=stage._cam(reduced,stage.L_MAIN,Color.BLACK)
		eye.transform=stage.cam_main.transform
		eye.size=stage.cam_main.size
	# The projecting and receiving passes have different MSAA settings.
	var arrays:=preload("res://v2/warm/geometry.gd")._base(true,true)
	arrays[Mesh.ARRAY_NORMAL]=PackedVector3Array([Vector3.BACK,Vector3.BACK,Vector3.BACK])
	arrays[Mesh.ARRAY_COLOR]=PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE])
	var mesh:=ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,arrays)
	for projected in [false,true]:
		var target:=SubViewport.new()
		target.size=Vector2i(16,16)
		target.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		target.own_world_3d=true
		target.use_hdr_2d=not projected
		target.transparent_bg=true
		if not projected:
			if stage.lite:target.scaling_3d_scale=.78
			else:target.msaa_3d=Viewport.MSAA_2X
		stage.add_child(target)
		var camera:=Camera3D.new()
		camera.position=Vector3(1,1,1)
		target.add_child(camera)
		camera.look_at(Vector3.ZERO)
		camera.projection=Camera3D.PROJECTION_ORTHOGONAL
		camera.size=1.
		var mat:=_material(PIECE)
		mat.set_shader_parameter("projected",projected)
		stage._instance(mesh,Transform3D.IDENTITY,mat,1,target)

static func _canvas(stage) -> void:
	var target:=SubViewport.new()
	target.size=Vector2i(16,16)
	target.render_target_update_mode=SubViewport.UPDATE_ALWAYS
	target.disable_3d=true
	stage.add_child(target)
	# Keep a reference to the shared built-in additive program. Without it
	# the engine discards this variant between casts.
	if not glow:
		glow=CanvasItemMaterial.new()
		glow.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	for material in [null,glow]:
		var ink:=Marks.new()
		ink.material=material
		target.add_child(ink)
	for shader in RECTS:
		var tile:=ColorRect.new()
		tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
		tile.size=Vector2(5,5)
		tile.material=_material(shader)
		if shader==RECTS[0]:
			tile.material.set_shader_parameter("in_scene",true)
			tile.material.set_shader_parameter("pitch",1.)
		target.add_child(tile)
	for shader in TRIANGLES:
		var stroke:=Stroke.new()
		stroke.material=_material(shader)
		target.add_child(stroke)
	# Actor grid, shattered fragments and indexed motion trails use distinct
	# vertex layouts, even when the fragment program is identical.
	var grid:=QuadMesh.new()
	grid.size=Vector2(4,4)
	var meshes:=[grid]
	for indexed in [false,true]:
		var a:=[]
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX]=PackedVector2Array([Vector2(0,1),Vector2(3,1),Vector2(0,3)])
		a[Mesh.ARRAY_TEX_UV]=PackedVector2Array([Vector2.ZERO,Vector2.RIGHT,Vector2.DOWN])
		a[Mesh.ARRAY_COLOR]=PackedColorArray([Color.WHITE,Color.WHITE,Color.WHITE])
		if indexed:a[Mesh.ARRAY_INDEX]=PackedInt32Array([0,1,2])
		var mesh:=ArrayMesh.new()
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,a)
		meshes.append(mesh)
	for i in meshes.size():
		var node:=MeshInstance2D.new()
		node.position=Vector2(5,5)
		node.mesh=meshes[i]
		node.texture=stage._pixel
		node.material=_material(TRAILS if i==2 else SKIN)
		if i<2:node.material.set_shader_parameter("dims",Vector2(4,4))
		target.add_child(node)

static func attach(stage,_packed:bool) -> void:
	# WAR mesh formats do not vary with the exploration asset tier.
	_fields(stage)
	_canvas(stage)
	submitted=true
