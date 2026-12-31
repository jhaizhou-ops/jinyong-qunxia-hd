extends "res://world_dragon/adapt53.gd"
# The original valley paints the fruit directly onto two separate boughs.
var harvest_state:=Vector2.ZERO
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var before=harvest_state
 for e in [3,2]:
  if pics.has(e) or pics.has(str(e)):
   harvest_state[3-e]=0.0 if int(pics.get(e,pics.get(str(e))))==2366 else 1.0
 if init or before!=harvest_state:
  set_u("harvest",harvest_state)
  shadow_dirty=true
