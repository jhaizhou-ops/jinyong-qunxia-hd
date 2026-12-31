extends "res://world/s014/stone_effect.gd"
## Reuse the event, restore and timing rules. The baked meshes already
## carry the pivots, so the five existing passes share one phase value.
func bind(scene):
	host=scene
	for geo in ["g2","g3"]:
		var group:Node3D=host.geo_nodes[geo]
		gate_nodes.append(group)
		for part in group.get_children():
			if part is MeshInstance3D:
				if part.material_override not in gate_mats:
					gate_mats.append(part.material_override)
	assert(gate_mats.size()==5)
	for mat in gate_mats:
		mat.set_shader_parameter("gate_phase",0.)
