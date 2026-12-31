extends "res://world_dragon/adapt53.gd"
# Only the single old sliding stone is superseded. Preserve chest rules.
func _build_actors()->void:
 super._build_actors()
 _motion=_motion.filter(func(it):return not (it.rule.has("drop") and int(it.rule.get("ev",-1))==3 and int(it.rule.get("mesh",-1))==2))
var gate_fx=preload("res://world/s014/stone_effect.gd").new()
func _build_scene_meshes()->void:
 super._build_scene_meshes()
 if v2_active:gate_fx=preload("res://v2/gateways/stone.gd").new()
 gate_fx.bind(self)
func begin_stone_gate(events:Array):
 gate_fx.begin_stone_gate(events)
func _process(dt:float)->void:
 gate_fx.tick(dt)
 super._process(dt)
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 gate_fx.apply_event_pics(pics,init)
