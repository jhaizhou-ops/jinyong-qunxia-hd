extends "res://world_dragon/province.gd"

# 伏地姿势的高度是躯干厚度。按实际模型长轴折算，保留内核事件格，避开邻格人物。
func _build_actors() -> void:
 super._build_actors()
 for p in _cast.get("placements", []):
  if p.key == "047-11-c011-yellowfall" and p.model == "c011-yellowfall" and is_equal_approx(p.height, 1.12):
   p.height = 0.665
   p.yaw = 4.69
   p.dx = 0.42
   p.dz = 0.035
  if p.key == "047-9-f038-lie":
   p.dz = -0.24
  if p.key == "047-10-c011-brownfall":
   p.dx = 0.29
   p.dz = -0.14
  if p.key == "047-12-c011-greylie":
   p.yaw = 4.81
   p.dx = 0.42
   p.dz = 0.29
