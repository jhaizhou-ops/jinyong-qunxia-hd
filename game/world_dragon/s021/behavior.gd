extends "res://world_dragon/objects.gd"

# 448 opens the six stones, 440 restores the pool. Use the current saved layer even on reload.
func apply_event_pics(pics: Dictionary, init := false) -> void:
 super.apply_event_pics(pics,init)
 var game=get_parent()
 if not game or not game.has_method("_kernel_walk") or not game.core:return
 var saved=game.core.save
 var open=true
 for x in range(41,47):
  open=open and saved.sdata(21,0,25,x)==990
 if geo_nodes.has("crossing"):
  geo_nodes.crossing.visible=open
  shadow_dirty=true
