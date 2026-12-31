extends "res://world_dragon/dragon_scene.gd"
# Candidate scene actors arrive after the initial material upload. Only refresh
# the projection if the scene acquired new actors; do not re-render every frame.
func _add_cast(pics: Dictionary) -> void:
	var previous := npc_ev.size()
	super._add_cast(pics)
	if npc_ev.size()!=previous:
		update_camera()
		shadow_dirty=true
		sun_vp.render_target_update_mode=SubViewport.UPDATE_ONCE
