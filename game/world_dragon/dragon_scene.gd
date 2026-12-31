extends "res://world/scene_view.gd"
## 苍龙逐日。沿用正式场景渲染器与行走器，只在此内容包里处理独立纹理和事件联动。
const STORE := "res://world_dragon/texstore/"

func v2_texture_plan() -> Array:
	var plan:=[]
	for t in data.tex:
		if t.get("rt",false):
			continue
		var path: String = STORE + t.store + ".res" if t.has("store") else data_dir + "/tex/%s.res" % t.id
		# Match the shared content-addressed atlas, never a scene number.
		# Data maps without a mip chain and edition-only drawings stay intact.
		if v2_active and lite_assets and t.mips and t.has("store"):
			var compact:String="res://world/texstore_mobile/"+t.store+".res"
			if ResourceLoader.exists(compact):path=compact
			elif V2.native_store(data_dir):
				var native:String="res://world/dragon_mobile/texstore/"+t.store+".res"
				if ResourceLoader.exists(native):path=native
		if v2_active:path=V2.texture_path(data_dir,data.uniforms,t.id,path,lite_assets)
		if not path.is_empty():plan.append([t,path])
	if v2_active:V2.append_atlas(plan,data_dir,lite_assets)
	return plan

func _load_textures() -> void:
	if v2_active:
		_load_plan(v2_texture_plan())
		return
	for entry in v2_texture_plan():
		var t=entry[0]
		var image := load(entry[1]) as Image
		if t.mips and not image.has_mipmaps():
			image.generate_mipmaps()
		tex[t.id] = ImageTexture.create_from_image(image)
	tex["_black"] = ImageTexture.create_from_image(Image.create(1,1,false,Image.FORMAT_RGBA8))

var _motion: Array = []
var _synced := false

# Keep event geometry alive after the staging cache is released.
var _open_mesh := {}
func v2_variant_paths() -> Array:
	var layout:Dictionary=view if not view.is_empty() else JSON.parse_string(FileAccess.get_file_as_string(data_dir+"/view.json"))
	var paths:=[]
	for item in layout.get("switches",[]):
		if item.has("variant"):paths.append(data_dir+"/"+item.variant+".res")
	return paths

func _build_actors() -> void:
	super._build_actors()
	if v2_active:
		for path in v2_variant_paths():
			_open_mesh[path]=v2_held[path] if v2_held.has(path) else load(path)
	for rule in view.get("motion", []):
		var i := int(rule.mesh)
		if mesh_nodes.has(i):
			var node: Node3D = mesh_nodes[i]
			_motion.append({"node":node,"rule":rule,"goal":0.0,"amount":0.0})

func apply_event_pics(pics: Dictionary, init := false) -> void:
	super.apply_event_pics(pics,init)
	_sync_layers()
	var app = get_parent()
	var save = app.core.save if app and app.has_method("_kernel_walk") and app.core else null
	for item in _motion:
		var r:Dictionary = item.rule
		var match_value := false
		if r.has("cell"):
			if save == null:
				continue
			match_value = save.sdata(save.CurScene,1,int(r.cell[1]),int(r.cell[0])) == 0
		elif r.has("use"):
			if save == null:
				continue
			match_value = save.ddata(save.CurScene,int(r.use),3) == 0
		else:
			var e := int(r.ev)
			if not pics.has(e) and not pics.has(str(e)):
				continue
			match_value = int(pics.get(e,pics.get(str(e)))) == int(r.pic)
		item.goal = 1.0 if match_value else 0.0
		if not _synced or r.has("show"):
			item.amount = item.goal
			_position_part(item)
	if not init:
		_synced = true

func _position_part(item: Dictionary) -> void:
	var node: Node3D = item.node
	var r: Dictionary = item.rule
	var f := 1.0 - pow(1.0 - float(item.amount),3.0)
	if r.has("show"):
		node.visible = (f > 0.5) == bool(r.show)
	elif r.has("drop"):
		node.position.y = -float(r.drop)*f
		node.visible = f < 0.999
	else:
		var axis := Vector3.UP if r.get("axis","x")=="y" else Vector3.RIGHT
		var base := _xf(data.meshes[int(r.mesh)].matrix)
		# 节点各通道的子实例已持有世界矩阵，围绕其局部铰链旋转。
		node.transform = base * Transform3D(Basis(axis,float(r.angle)*f),Vector3.ZERO) * base.affine_inverse()
	shadow_dirty = true

func advance(dt: float) -> void:
	for item in _motion:
		if item.amount != item.goal:
			item.amount = move_toward(item.amount,item.goal,dt*1.64)
			_position_part(item)
	super.advance(dt)

# 读档或跨图时，游戏总控的快照已是当前剧情态；不能再用初始地图等候下一次变化。
# 以正式内核的当前通行表为基础，只对苍龙原档使用的空标记按 SubScene::isBuilding 处理。
func _ready() -> void:
	super._ready()
	var game=get_parent()
	if not walker or not game or not game.has_method("_kernel_walk") or not game.core:
		return
	var state=game.core.save
	var scene_id:int=state.CurScene
	if data_dir != "res://world_dragon/s%03d" % scene_id:
		return
	var now:PackedByteArray=game._kernel_walk()
	for j in 4096:
		if now[j]==0:
			var x:=j%64
			var z:=j/64
			var tile:int=state.sdata(scene_id,1,z,x)
			if tile==-2 or tile==15000:
				var event:int=state.sdata(scene_id,3,z,x)
				var floor_id:int=state.sdata(scene_id,0,z,x)/2
				if (event<0 or state.ddata(scene_id,event,0)==0) and floor_id not in [179,180,181,261,511,662,663,664,665,674]:
					now[j]=1
		now[j]+=48
	walker.walkable=now.get_string_from_ascii()

# 历史关卡把开门、暗道与木板移动记录在 S 层。直接读取内核当前层，兼容跨图事件和读档。
var _rest_mesh := {}
func _sync_layers() -> void:
	if not view.has("switches"):
		return
	var game=get_parent()
	if not game or not game.has_method("_kernel_walk") or not game.core:
		return
	var s=game.core.save
	for change in view.switches:
		var idx:=int(change.mesh)
		var gate:Node3D=mesh_nodes[idx]
		var opened:bool=s.sdata(s.CurScene,int(change.get("layer",1)),int(change.z),int(change.x))==0
		# Some entrances retain a blocking event after the wall tile is cleared.
		# Do not uncover a passage until the save permits both conditions.
		if opened and change.has("require_free_event"):
			opened = s.ddata(s.CurScene,int(change.require_free_event),0) != 1
		if change.has("shift"):
			gate.position=Vector3(change.shift[0],change.shift[1],change.shift[2]) if opened else Vector3.ZERO
		elif change.has("variant"):
			if not _rest_mesh.has(idx):
				_rest_mesh[idx]=gate.get_child(0).mesh
			var path:String=data_dir+"/"+change.variant+".res"
			var mesh:Mesh=_rest_mesh[idx]
			if opened:mesh=_open_mesh[path] if _open_mesh.has(path) else load(path)
			for instance in gate.get_children():
				if instance is MeshInstance3D:
					instance.mesh=mesh
		else:
			gate.visible=not opened
		shadow_dirty=true
