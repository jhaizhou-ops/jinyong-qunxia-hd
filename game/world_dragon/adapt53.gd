extends "res://world_dragon/objects.gd"
## Optional high-detail meshes exported only for the Dragon adaptation set.
## Consolidate static additions. Keep animated items, pivots and state ownership in objects.gd.
@export var joined: Mesh
@export var joined_kinds: String
@export var furniture: Dictionary

func _v2_prop_path(kind:String) -> String:
	if furniture.has(kind):return furniture[kind].resource_path
	return super._v2_prop_path(kind)

func _build_scene_meshes() -> void:
	var source: Array = view.get("objects", [])
	var baked := joined_kinds.split(",", false)
	if joined:
		view.objects = source.filter(func(o): return int(o.ev) >= 0 or o.has("layer_cell") or not baked.has(o.kind))
	super._build_scene_meshes()
	view.objects = source
	for o in items:
		if not v2_active and furniture.has(o.spec.kind):
			for child in o.node.get_children():
				if child is MeshInstance3D:
					child.mesh = furniture[o.spec.kind]
	if joined:
		for plane in [[scene_mats,L_MAIN],[sun_mats,L_SUN],[thru_mats,L_THRU],[thru_mats,L_THRU_D],[refl_mats,L_REFL]]:
			if plane[1] == L_REFL and not view.has("water"):
				continue
			var index := 1 if plane[1] == L_THRU_D else 0
			_instance(joined,Transform3D.IDENTITY,plane[0][index],plane[1],main_vp)
		_instance(joined,Transform3D.IDENTITY,scene_mats[1],L_AUX,main_vp)
