extends "res://world_dragon/objects.gd"

# 伏地姿势的高度是躯干厚度。按实际模型长轴折算，保留内核事件格，避开邻格人物。
func _build_actors() -> void:
 super._build_actors()
 for p in _cast.get("placements", []):
  if p.key == "001-24" and p.model == "dr-lying001" and is_equal_approx(p.height, 1.225):
   p.height = 0.538
   p.dz = -0.34
  if p.key == "001-23":
   p.dz = 0.18
  if p.key in ["001-25", "001-28"]:
   p.dx = 0.22
   p.dz = 0.18
  if p.key == "001-20" and p.model == "f035-v6":
   p.height = 1.84
   p.dx = 0.47
   p.dz = -0.48
   p.yaw = 1.57

# 740 的最后一个平移目标仍是北窗。林平之出场后，把厅中对峙留在对白框上方。
func _follow(dt:float) -> void:
 if focus == null or focus.has("stage_height") or not npc_ev.has("001-23") or not npc_ev["001-23"].node.visible:
  super._follow(dt)
  return
 var previous=focus
 var zoom=width
 width=clampf(width,16.0,22.0)
 var front=width*(.217 if npc_ev.has("001-24") and npc_ev["001-24"].node.visible else .148)
 focus={"x":22.0+sin(az)*front,"z":19.0+cos(az)*front}
 super._follow(dt)
 width=zoom
 focus=previous
