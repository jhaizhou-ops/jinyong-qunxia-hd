extends Control
## Probe the existing sheet, text, edge and portrait drawing paths with a tiny
## target behind the first-run cover. No real names, input, stats or RNG.
const Motion=preload("res://play/folio/motion.gd")
var pixel:Texture2D
var turn:=false

func _ready():
	size=Vector2(40,40)
	mouse_filter=Control.MOUSE_FILTER_IGNORE
	if turn:
		var face=Motion.new()
		add_child(face)
		face.enter("roll")
		face.show_face(pixel,Rect2(8,8,12,12),0)
		face.set_process(false)
		for shader in story_passes():
			var tile:=ColorRect.new()
			tile.size=Vector2(4,4)
			tile.mouse_filter=Control.MOUSE_FILTER_IGNORE
			var mat:=ShaderMaterial.new()
			mat.shader=shader
			if shader==preload("res://play/travel/relief/lens.gdshader"):
				mat.set_shader_parameter("focus",1.)
			else:
				mat.set_shader_parameter("painting" if shader==PLATE else "scene_plate",pixel)
			tile.material=mat
			add_child(tile)

const PLATE=preload("res://play/story/painting.gdshader")
func story_passes() -> Array:
	return [preload("res://play/travel/relief/lens.gdshader"),preload("res://play/story/awakening.gdshader"),preload("res://play/story/stage_light.gdshader"),PLATE]

func _draw():
	var area:=Rect2(2,2,28,25)
	var ink:=Color.BLACK
	draw_rect(area,ink)
	draw_texture_rect(pixel,area,false,ink)
	draw_rect(area,ink,false,1.)
	draw_polyline(PackedVector2Array([Vector2(5,4),Vector2(11,6),Vector2(8,15)]),ink,1.25,true)
	draw_line(Vector2(0,1),Vector2(20,1),ink)
	draw_colored_polygon(PackedVector2Array([Vector2(2,3),Vector2(8,5),Vector2(2,11)]),ink)
	var frame:=StyleBoxFlat.new()
	frame.set_border_width_all(1)
	frame.bg_color=ink
	frame.border_color=ink
	draw_style_box(frame,area)
	draw_string(ThemeDB.fallback_font,Vector2(1,13),"1",HORIZONTAL_ALIGNMENT_LEFT,-1,12,ink)
