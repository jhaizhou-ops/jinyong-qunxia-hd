extends "res://world_dragon/province.gd"
# 326/353 reveal the entrance; 343 moves the wood one tile north.
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var host=get_parent()
 if not host or not host.has_method("_kernel_walk") or not host.core:return
 var s=host.core.save
 var moved=s.sdata(95,1,47,12)==2712
 geo_nodes.dynsteps.visible=s.sdata(95,0,48,12)==986 and moved
 for it in items:
  if it.spec.kind!="sticks" or int(it.spec.ev)!=10:continue
  it.node.transform=it.xf
  if moved:
   it.node.position+=Vector3(0,ground(12,47)-ground(12,48),-1)
   it.node.visible=true
 shadow_dirty=true
