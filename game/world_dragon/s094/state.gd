extends "res://world_dragon/province.gd"
# Chapter 372 writes an upper layer, not a D event. Never place a second
# permanent NPC on the standing/recovery slot.
const PATIENT_MODEL := "res://world/actors/npc_f038-lie.glb"
var patient:Node3D

func v2_actor_paths(npc_cfg) -> Array:
 var paths:=super.v2_actor_paths(npc_cfg)
 if v2_active:paths.append(actor_path(PATIENT_MODEL))
 return paths

func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var host=get_parent()
 if not host or not host.has_method("_kernel_walk") or not host.core:return
 var s=host.core.save
 var sick=s.sdata(94,2,19,37)==5156
 if sick and not is_instance_valid(patient):
  var cfg={"models":{"f038-lie":PATIENT_MODEL},"placements":[{"key":"bedside","ev":-1,"model":"f038-lie","name":"石破天","gx":36.85,"gz":18.735,"yaw":6.0214,"height":.872,"lift":.61,"hide_pics":[2578]}]}
  var people=preload("res://world/npc_placer.gd").place(self,cfg,main_vp.get_node("Actors"))
  patient=people.bedside.node
  _apply_uniforms()
  if cam_main and not init:update_camera()
 if is_instance_valid(patient):patient.visible=sick
 var open=sick or s.ddata(94,3,5)==5152
 geo_nodes.tester.transform=Transform3D.IDENTITY
 for mi in geo_nodes.tester.get_children():
  if mi is MeshInstance3D:mi.scale=Vector3(1,1,.132 if open else 1.)
 geo_nodes.dynbook.visible=s.sdata(94,2,21,34)==4866
 shadow_dirty=true
