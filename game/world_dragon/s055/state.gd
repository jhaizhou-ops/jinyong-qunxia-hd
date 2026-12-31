extends "res://world_dragon/shared_art.gd"
# Scene 55 has paired meshes for the front wings and the trapdoor.
var inner:=0.0
var target:=0.0
var first_load:=true
func _sync_layers()->void:
 super._sync_layers()
 var host=get_parent()
 if not host or not host.has_method("_kernel_walk") or not host.core:return
 var s=host.core.save
 var front_open=s.sdata(55,1,47,30)==0
 mesh_nodes[7].visible=not front_open
 mesh_nodes[8].visible=front_open
 var down=s.sdata(55,1,22,13)==0
 mesh_nodes[15].visible=not down
 mesh_nodes[16].visible=down
 target=1. if s.sdata(55,1,30,29)==0 else 0.
 if first_load:inner=target
 first_load=false
 _slide()
func _slide():
 mesh_nodes[12].position=Vector3(-inner*inner*(3.-2.*inner),0.,-.209*clampf(inner*6.,0.,1.))
 shadow_dirty=true
func advance(dt:float)->void:
 if target!=inner:
  inner=move_toward(inner,target,dt*1.56)
  _slide()
 super.advance(dt)
