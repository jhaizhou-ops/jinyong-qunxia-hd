extends "res://world_dragon/province.gd"

# Both 309 and 590 write picture 7040 to event 70. Only D[2] tells
# the two recruits apart. Never rewrite the saved event or the global sprite.
const RECRUIT := "104-70"
var _standby := {}

func _add_cast(pics: Dictionary) -> void:
	if int(pics.get(70,pics.get("70",-1))) == 3520:
		var app = get_parent()
		if app and app.has_method("_kernel_walk") and app.core:
			var action: int = app.core.save.ddata(104,70,2)
			if action == 983 or action == 985:
				_select_recruit(action)
	super._add_cast(pics)

func _select_recruit(action: int) -> void:
	var who := "霍都" if action == 985 else "宋青書"
	if npc_ev.has(RECRUIT):
		var current: Dictionary = npc_ev[RECRUIT]
		if current.name == who: return
		current.node.hide()
		_standby[current.name] = current
		npc_ev.erase(RECRUIT)
		_plist = null
		shadow_dirty = true
	if _standby.has(who):
		npc_ev[RECRUIT] = _standby[who]
		_standby.erase(who)
		return
	for p in _cast.get("placements", []):
		if p.key == RECRUIT:
			p.name = who
			p.model = "p3-3508" if action == 985 else "p3-3520"
			return
