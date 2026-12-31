extends "res://world_dragon/objects.gd"

func _build_actors() -> void:
 super._build_actors()
 for p in _cast.placements:
  if int(p.ev) >= 8 and int(p.ev) <= 23:
   p.yaw = 4.71239+atan2(35.-float(p.gx),40.-float(p.gz))
   p.height = minf(p.height,1.94)
  if int(p.ev) in [0,1]:p.yaw=0.
