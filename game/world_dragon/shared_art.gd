extends "res://world_dragon/dragon_scene.gd"
## 仅引用经逐格核对的已导入场景资源。NPC、镜头参数、内核数据和动态状态按苍龙独立读取。
@export var art_dir: String

func v2_texture_plan() -> Array:
	if not v2_active or art_dir==data_dir or V2.province(data_dir):return super.v2_texture_plan()
	assert(V2.art_for(data_dir)==art_dir)
	return _original_textures(art_dir)

func _load_textures() -> void:
	if v2_active:
		_load_plan(v2_texture_plan())
		return
	for t in data.tex:
		if t.get("rt",false):
			continue
		var file: String = "res://world/texstore/%s.res" % t.store if t.has("store") else art_dir+"/tex/%s.res" % t.id
		if view.get("local_geometry",false):
			file = STORE+t.store+".res"
		var img := load(file) as Image
		if view.has("mask_rect") and t.id == data.uniforms.contacts.tex:
			img = img.duplicate()
			var r:Array = view.mask_rect
			var sx := img.get_width()/64.0
			var sy := img.get_height()/64.0
			img.fill_rect(Rect2i(roundi(r[0]*sx),roundi(r[1]*sy),roundi(r[2]*sx),roundi(r[3]*sy)), Color(0,0,0,1))
			if img.has_mipmaps():
				img.generate_mipmaps()
		if view.has("newfloor") and t.id==data.uniforms.contacts.tex:
			img=img.duplicate()
			var r:=img.get_width()/64
			for j in view.newfloor:
				var x:=int(j)%64*r
				var z:=int(j)/64*r
				var col:=img.get_pixel(x,z)
				img.fill_rect(Rect2i(x-r/2,z-r/2,r,r),Color(.839,maxf(col.g,.396),maxf(col.b,.145),1))
			if img.has_mipmaps():img.generate_mipmaps()
		if t.mips and not img.has_mipmaps():
			img.generate_mipmaps()
		tex[t.id] = ImageTexture.create_from_image(img)
	tex["_black"] = ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))

func _mat(shader: String, list: Array) -> ShaderMaterial:
	if v2_active:return super._mat(shader,list)
	var saved := data_dir
	data_dir = art_dir
	var mat := super._mat(shader,list)
	data_dir = saved
	return mat

func _build_scene_meshes() -> void:
	if v2_active:
		# Patched geometry is already in the loading plan for every pass.
		super._build_scene_meshes()
		return
	var saved := data_dir
	if not view.get("local_geometry",false):
		data_dir = art_dir
	super._build_scene_meshes()
	data_dir = saved
	for geo in view.get("patches",[]):
		var changed := load(data_dir + "/" + geo + ".res") as Mesh
		for index in mesh_nodes:
			if data.meshes[index].geo==geo:
				for part in mesh_nodes[index].get_children():
					if part is MeshInstance3D:
						part.mesh = changed

func _build_actors() -> void:
	if not data.uniforms.has("heroExposure"):
		data.uniforms["heroExposure"] = 1.11
	super._build_actors()
	# 历史场景只有平面主角。使用项目统一的 v16 角色，地面和相机由本景参数控制。
	if hero == null and ResourceLoader.exists(art_dir+"/shaders/hero3d_main.gdshader"):
		var inst: Node3D = (load("res://world/actors/xiaoxiami_v16.glb") as PackedScene).instantiate()
		main_vp.get_node("Actors").add_child(inst)
		_dress(inst,[],true)
		var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/actors/xiaoxiami_v16.json"))
		h3 = Hero3D.new(inst,info,ground)
		h3.sole_uniform = func(i,v): set_u("sole%d" % i,v)
		var ex := float(data.db.entry[0])
		var ez := float(data.db.entry[1])
		inst.position = Vector3(ex,ground(ex,ez),ez)
		inst.rotation.y = PI / 4
		h3.yaw = PI / 4
		h3.mixer_update(0.0)
		h3._commit()
		hero = inst

func _rec_setup() -> void:
	var saved := data_dir
	data_dir = art_dir
	super._rec_setup()
	data_dir = saved
