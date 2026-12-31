extends "res://world/scene_view.gd"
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
