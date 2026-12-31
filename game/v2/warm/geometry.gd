extends RefCounted
## Match import_scene.gd / mobile_mesh.gd. All three custom attributes exist,
## even on point and water meshes whose shaders read only a subset.
static func surface(mobile: bool, uv: bool, indexed: bool, point := false, kind := 1.0) -> ArrayMesh:
	var arrays := _base(uv, indexed)
	var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if mobile and not point else 0
	var values := [Vector3(0.6, 0.7, 0.5), Vector3(kind, 0, 1), Vector3(0, 0, 1)]
	for channel in 3:
		var value: Vector3 = values[channel]
		var shift: int = Mesh.ARRAY_FORMAT_CUSTOM0_SHIFT + channel * Mesh.ARRAY_FORMAT_CUSTOM_BITS
		if mobile:
			flags |= Mesh.ARRAY_CUSTOM_RGBA_HALF << shift
			var bytes := PackedByteArray()
			bytes.resize(24)
			for i in 3:
				for component in 3:
					bytes.encode_half(8 * i + 2 * component, value[component])
			arrays[Mesh.ARRAY_CUSTOM0 + channel] = bytes
		else:
			flags |= Mesh.ARRAY_CUSTOM_RGB_FLOAT << shift
			arrays[Mesh.ARRAY_CUSTOM0 + channel] = PackedVector3Array([value, value, value]).to_byte_array().to_float32_array()
	var mesh := ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_POINTS if point else Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	return mesh

static func _base(uv: bool, indexed: bool) -> Array:
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array([
		Vector3(-0.19, -0.18, 0), Vector3(0, 0.22, 0.01), Vector3(0.19, -0.18, 0)])
	if uv:
		arrays[Mesh.ARRAY_TEX_UV] = PackedVector2Array([Vector2.ZERO, Vector2(0.5, 1), Vector2.RIGHT])
	if indexed:
		arrays[Mesh.ARRAY_INDEX] = PackedInt32Array([0, 1, 2])
	return arrays

## Static NPCs have tangents, with or without attribute compression. The hero
## has an additional color channel and a skinned vertex stream (four weights).
static func actor(skinned: bool, compressed: bool, pigment: Texture2D) -> ArrayMesh:
	var arrays := _base(true, true)
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array([Vector3.BACK, Vector3.BACK, Vector3.BACK])
	arrays[Mesh.ARRAY_TANGENT] = PackedFloat32Array([1,0,0,1, 1,0,0,1, 1,0,0,1])
	if skinned:
		arrays[Mesh.ARRAY_COLOR] = PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE])
		arrays[Mesh.ARRAY_BONES] = PackedInt32Array([0,0,0,0, 0,0,0,0, 0,0,0,0])
		arrays[Mesh.ARRAY_WEIGHTS] = PackedFloat32Array([1,0,0,0, 1,0,0,0, 1,0,0,0])
	var mesh := ArrayMesh.new()
	var flags := Mesh.ARRAY_FLAG_COMPRESS_ATTRIBUTES if compressed else 0
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays, [], {}, flags)
	var skin_material := StandardMaterial3D.new()
	skin_material.albedo_texture = pigment
	mesh.surface_set_material(0, skin_material)
	return mesh
