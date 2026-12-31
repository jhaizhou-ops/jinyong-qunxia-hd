extends RefCounted

## Display only. Keep the role's unmodified numbers and the battle engine's
## derived values (damage, remaining steps, weapon matches) independent.
const GAIN := Color("74ed94")
const LOSS := Color("ff756e")

static func bonuses(role,items) -> Vector3i:
	var total := Vector3i.ZERO
	for slot in 2:
		var id:int=role.Equip[slot]
		if id<0 or id>=items.size():continue
		var item=items[id]
		total+=Vector3i(item.AddAttack,item.AddDefence,item.AddSpeed)
	return total

## One baseline for both runs. Fit the complete group, never just the base
## value; reserve the left of the cell for its label on narrow touch panels.
static func paint(canvas:CanvasItem,font:Font,box:Rect2,base:String,bonus:int,px:int,ink:Color,tail:String="") -> void:
	var suffix:="%+d"%bonus
	var start:=0.
	var end:=0.
	var width:=0.
	var small:=0
	while true:
		small=maxi(13,px-2)
		start=font.get_string_size(base,0,-1,px).x+roundf(px*.18)
		end=start+font.get_string_size(suffix,0,-1,small).x
		width=end if tail.is_empty() else end+roundf(px*.62)+font.get_string_size(tail,0,-1,px).x
		if width<=box.size.x or px<=13:break
		px-=1
	var x:=box.end.x-width if tail.is_empty() else box.position.x
	var y:=box.get_center().y+(font.get_ascent(px)-font.get_descent(px))*.5
	canvas.draw_string(font,Vector2(x,y).round(),base,0,-1,px,ink)
	canvas.draw_string(font,Vector2(x+start,y).round(),suffix,0,-1,small,GAIN if bonus>0 else LOSS)
	if not tail.is_empty():
		canvas.draw_string(font,Vector2(x+end+roundf(px*.62),y).round(),tail,0,-1,px,ink)
