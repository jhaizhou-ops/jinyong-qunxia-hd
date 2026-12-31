extends MeshInstance2D
## A single reusable bust per active surface. No screen captures or gameplay RNG.
const Turn=preload("res://play/folio/turn.gdshader")
const Portrait=preload("res://play/folio/portrait.gdshader")
static var relief:ArrayMesh
var sheet=ShaderMaterial.new()
var portrait=ShaderMaterial.new()
var clock=1.
var face_time=1.
var duration=.16
var lift=0.
var last=""
var last_id=-1
var reduced=false
var flow=1.
var travel=1.
var origin=Rect2()
var target=Rect2()

static func build():
	var verts=PackedVector2Array()
	var idx=PackedInt32Array()
	for y in 25:
		for x in 25:
			verts.append(Vector2(x/24.,y/24.))
			if x==24 or y==24:continue
			var a=y*25+x
			idx.append_array([a,a+1,a+25,a+1,a+26,a+25])
	var data=[]
	data.resize(Mesh.ARRAY_MAX)
	data[Mesh.ARRAY_VERTEX]=verts
	data[Mesh.ARRAY_TEX_UV]=verts
	data[Mesh.ARRAY_INDEX]=idx
	relief=ArrayMesh.new()
	relief.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES,data)

func _ready():
	if not relief:build()
	mesh=relief
	sheet.shader=Turn
	portrait.shader=Portrait
	material=portrait
	hide()
	set_process(false)

func clear_face():
	if visible:
		hide()
		texture=null
		last_id=-1

func reset():
	clear_face()
	stop_turn()
	last=""

func stop_turn():
	clock=duration
	if get_parent().material==sheet:get_parent().material=null

func enter(to,less=false):
	reduced=less
	if to==last:return
	var old=last
	last=to
	if to in ["hud","road","external",""]:
		stop_turn()
		return
	if reduced or (old in ["talk","review","offer"] and to in ["talk","review","offer"]):
		stop_turn()
		return
	# Avoid re-flashing when a chain of clicks overtakes the animation.
	clock=0. if clock>=duration else duration*.54
	duration=.18 if to in ["party","inspect","roll"] else .145
	flow=-1. if (old in ["details","save","load","inspect","treat","confirm"] or (old=="bag" and to=="party")) else 1.
	lift=11. if to in ["menu","talk","ask","question"] else 0.
	get_parent().material=sheet
	sheet.set_shader_parameter("direction",flow)
	refresh()
	set_process(true)

func emote(mood):
	if visible:
		portrait.set_shader_parameter("emotion",{"strike":1.,"loss":-1.,"reveal":.7,"quiet":-.6,"teach":-.24,"part":-.36,"warm":.38}.get(mood,0.))

func show_face(pic,r,id,speech=false):
	if not speech:emote("")
	if not pic:clear_face();return
	var sz=pic.get_size()
	sz*=minf(r.size.x/sz.x,r.size.y/sz.y)
	var next=Rect2(r.get_center()-sz*.5,sz)
	if next!=target:
		var related=last in ["party","details"] and texture==pic
		travel=0. if related and visible and not reduced else 1.
		origin=Rect2(position,scale)
		target=next
	if texture!=pic or not visible:
		travel=1.
		face_time=1. if reduced else 0.
		portrait.set_shader_parameter("phase",fposmod(float(id)*2.399,TAU))
		portrait.set_shader_parameter("direction",1. if last_id<=id else -1.)
		last_id=id
		texture=pic
		set_process(true)
	portrait.set_shader_parameter("age",face_time)
	portrait.set_shader_parameter("motion",0. if reduced else 1.)
	portrait.set_shader_parameter("speaking",1. if speech else 0.)
	if travel>=1.:
		position=target.position
		scale=target.size
	else:set_process(true)
	show()

func refresh():
	var t=clampf(clock/duration,0.,1.)
	sheet.set_shader_parameter("phase",1.-pow(1.-t,1.75))
	sheet.set_shader_parameter("lift",lift*pow(1.-t,3.))

func _process(dt):
	if travel<1.:
		travel=minf(1.,travel+dt/.175)
		var e=1.-pow(1.-travel,3.)
		position=origin.position.lerp(target.position,e)
		scale=origin.size.lerp(target.size,e)
	if visible and face_time<.56:
		face_time+=dt
		portrait.set_shader_parameter("age",face_time)
	if clock<duration:
		clock+=dt
		refresh()
		if clock>=duration:stop_turn()
	if clock>=duration and travel>=1. and (not visible or face_time>=.56):set_process(false)
