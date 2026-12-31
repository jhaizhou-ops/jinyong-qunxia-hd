extends "res://world_dragon/shared_art.gd"
const Builder=preload("res://world_dragon/prop_builder.gd")
var items: Array=[]
var fixed_nodes: Dictionary={}
const PROP_MESHES := {
	"chest":"res://v2/surfaces/prop_chest.res",
	"lid":"res://v2/surfaces/prop_lid.res",
	"gate":"res://v2/surfaces/prop_gate.res",
	"case":"res://v2/surfaces/prop_case.res",
	"slats":"res://v2/surfaces/prop_slats.res",
	"sticks":"res://v2/surfaces/prop_sticks.res",
	"corridor":"res://v2/surfaces/gateway_corridor.res",
	"rock_end":"res://v2/surfaces/prop_rock_end.res"
}

func _v2_prop_path(kind:String) -> String:
	return PROP_MESHES.get(kind,"")

func v2_prop_paths() -> Array:
	var result:=[]
	var layout:Dictionary=view if not view.is_empty() else JSON.parse_string(FileAccess.get_file_as_string(data_dir+"/view.json"))
	for spec in layout.get("objects",[]):
		var path:=_v2_prop_path(spec.kind)
		if not path.is_empty() and path not in result:result.append(path)
	return result

func _build_scene_meshes() -> void:
	super._build_scene_meshes()
	var channels = [["surface_main",scene_mats,L_MAIN],["surface_aux",scene_mats,L_AUX],["surface_shadow",sun_mats,L_SUN],["surface_main",thru_mats,L_THRU],["surface_aux",thru_mats,L_THRU_D]]
	if view.has("water"):channels.append(["surface_main",refl_mats,L_REFL])
	var mats=channels.map(func(q):return _mat(q[0],q[1]))
	for spec in view.get("objects",[]):
		var node=Node3D.new()
		node.name="prop_"+str(int(spec.ev))+"_"+spec.kind
		main_vp.add_child(node)
		var path:=_v2_prop_path(spec.kind) if v2_active else ""
		var mesh=load(path) if not path.is_empty() else Builder.new().shape(spec.kind)
		for j in channels.size():_instance(mesh,Transform3D.IDENTITY,mats[j],channels[j][2],node)
		var xf=Transform3D(Basis(Vector3.UP,float(spec.get("yaw",0))),Vector3(spec.x,ground(spec.x,spec.z),spec.z))
		var off=spec.get("offset",[0,0,0])
		node.transform=xf.translated_local(Vector3(off[0],off[1],off[2]))
		items.append({"node":node,"spec":spec,"xf":node.transform,"amt":0.0,"goal":0.0})
func apply_event_pics(pics:Dictionary,init:=false)->void:
	var first:=not _synced
	super.apply_event_pics(pics,init)
	var owner_app=get_parent()
	if owner_app and owner_app.has_method("_kernel_walk") and owner_app.core:
		var state=owner_app.core.save
		for row in fixed_nodes.values():
			var pic_value=int(state.sdata(state.CurScene,1,int(row.gz),int(row.gx)))/2
			row.node.visible=_is_present(pic_value,row.hide_pics)
		if data_dir.ends_with("/s002"):
			geo_nodes["prop0"].visible=state.sdata(2,1,27,27)>0
		if fixed_nodes:shadow_dirty=true
	for o in items:
		var pic=1 if o.spec.ev<0 else int(pics.get(int(o.spec.ev),-1))
		if o.spec.kind=="seal":
			var app=get_parent()
			if app and app.has_method("_kernel_walk") and app.core:
				var s=app.core.save
				o.node.visible=s.ddata(s.CurScene,int(o.spec.ev),0)==1
				shadow_dirty=true
			continue
		if o.spec.has("layer_cell"):
			var app=get_parent()
			if app and app.has_method("_kernel_walk") and app.core:
				var s=app.core.save
				o.node.visible=s.sdata(s.CurScene,1,int(o.spec.z),int(o.spec.x))==int(o.spec.layer_cell)
				shadow_dirty=true
			continue
		# 同一事件可由道具变成人物。只在指定贴图阶段保留道具，局部刷新时保持旧状态。
		if o.spec.has("only_pic") and not pics.has(int(o.spec.ev)) and not pics.has(str(int(o.spec.ev))):
			continue
		var shown:bool=pic>0 and (not o.spec.has("only_pic") or pic==int(o.spec.only_pic))
		if o.node.visible!=shown:
			o.node.visible=shown
			shadow_dirty=true
		if o.spec.has("after"):
			o.goal=1.0 if pic==int(o.spec.after) else 0.0
			if first:o.amt=o.goal
			_pose(o)
func _pose(o):
	o.node.transform=o.xf*Transform3D(Basis(Vector3.UP if o.spec.kind=="slats" else Vector3.RIGHT,-1.53*(1-pow(1-o.amt,3))),Vector3.ZERO)
	shadow_dirty=true
func advance(dt:float)->void:
	for o in items:
		if o.amt!=o.goal:
			o.amt=move_toward(o.amt,o.goal,dt*1.54)
			_pose(o)
	super.advance(dt)

# 建筑层常驻人物没有 D 事件，不能靠 cast 的事件图号预测。
var _fixed_cast:Dictionary={}
func v2_actor_paths(npc_cfg) -> Array:
	var paths:=super.v2_actor_paths(npc_cfg)
	if v2_active:
		_load_fixed_cast()
		for slot in _fixed_cast.get("placements",[]):
			if slot.get("model")==null:continue
			var path:=actor_path(_fixed_cast.models[slot.model])
			if path not in paths:paths.append(path)
	return paths

func _load_fixed_cast() -> void:
	var path:=data_dir+"/fixed.json"
	if _fixed_cast.is_empty() and FileAccess.file_exists(path):
		_fixed_cast=JSON.parse_string(FileAccess.get_file_as_string(path))

func _build_actors() -> void:
	super._build_actors()
	_load_fixed_cast()
	if not _fixed_cast.is_empty():
		fixed_nodes=preload("res://world/npc_placer.gd").place(self,_fixed_cast,main_vp.get_node("Actors"))

func _rec(t:float)->void:
	super._rec(t)
	if data_dir.ends_with("/s007") and walker:
		var app=get_parent()
		if app and app.has_method("_kernel_walk") and app.core and app.core.save.ddata(7,4,5)<=0:
			for i in range(8,31):
				if mesh_nodes.has(i):mesh_nodes[i].visible=false

func _ready() -> void:
	super._ready()
	if data_dir=="res://world_dragon/s094":
		walker=preload("res://world_dragon/entry_walker.gd").new(walker.walkable,data.db.entry)
