extends "res://world_dragon/province.gd"
# Translucent clouds use the existing picture anchors, with no false contact
# shadow, water reflection, cutaway silhouette or auxiliary depth writes.
func _build_scene_meshes() -> void:
 super._build_scene_meshes()
 var material:=ShaderMaterial.new()
 material.shader=preload("res://v2/surfaces/cloud.gdshader")
 material.set_shader_parameter("cloud_sheet",tex["t9"])
 for m in data.meshes:
  if not str(m.name).begins_with("picture-35"):continue
  for mi in geo_nodes[m.geo].get_children():
   if mi is MeshInstance3D:
    if mi.layers==L_MAIN or mi.layers==L_THRU:mi.material_override=material
    else:mi.visible=false
