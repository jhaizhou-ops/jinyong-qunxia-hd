extends "res://world_dragon/dragon_scene.gd"
# The book is on a fixed coffin. Its event has no initial picture.
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var host=get_parent()
 if host and host.has_method("_kernel_walk") and host.core:
  var current=host.core.save
  var visible_now=current.ddata(18,2,2)==229
  if geo_nodes.dynbook.visible!=visible_now:
   geo_nodes.dynbook.visible=visible_now
   shadow_dirty=true
