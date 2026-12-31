extends RefCounted
## Independent touch captures. Only the owning finger can move or release a pad.
const FREE=-1
const MOUSE=-2
const TRAVEL=62.
const DEAD=14.
const INSET=Vector2(148.,150.)
const SEAL_INSET=Vector2(153.,150.)
const Jade=preload("res://play/folio/jade.gd")
var move_id=FREE
var action_id=FREE
var start=Vector2.ZERO
var base=Vector2.ZERO
var delta=Vector2.ZERO
var action_start=Vector2.ZERO
var armed=false
var move_age=0.
var action_age=0.

func active():
	return move_id!=FREE or action_id!=FREE

func clear(u):
	if move_id!=FREE:u.steer(Vector2.ZERO)
	move_id=FREE
	action_id=FREE
	delta=Vector2.ZERO
	armed=false

func tick(dt):
	move_age=minf(move_age+dt,.3)
	action_age=minf(action_age+dt,.3)

func handle(u,ev,p):
	var finger=ev is InputEventScreenTouch or ev is InputEventScreenDrag
	# A desktop can preview the touch layout with --touch.
	if not finger:
		if not u.touch:return false
		if ev is InputEventMouseButton and ev.button_index!=MOUSE_BUTTON_LEFT:return false
	var id=ev.index if finger else MOUSE
	var button=ev is InputEventScreenTouch or ev is InputEventMouseButton
	var canceled=button and ev.canceled
	var up=button and (not ev.pressed or canceled)
	if id==move_id:
		if up:
			move_id=FREE
			delta=Vector2.ZERO
		else:
			var d=p-start
			delta=d.limit_length(TRAVEL) if d.length()>DEAD else Vector2.ZERO
		u.steer(delta/TRAVEL)
		return true
	if id==action_id:
		armed=p.distance_to(action_start)<84.
		if up:
			action_id=FREE
			var fire=armed and not canceled
			armed=false
			if fire:u.interact()
		return true
	if not button or up or u.fingers or u.mouse_active:return false
	# Keep the centre available for direct taps, long presses and camera gestures.
	var from_edge=minf(u.W*.39,296.)
	if p.y<u.H-minf(u.H*.41,305.) or minf(p.x,u.W-p.x)>from_edge:return active()
	# Visible buttons always win. In the core of either pad, an invisible
	# event or a building behind the controls must not steal a thumb.
	if u.at(p)!="":return active()
	var left=p.x<u.W*.5
	var center=Vector2(INSET.x if left else u.W-INSET.x,u.H-INSET.y)
	if p.distance_to(center)>110. and u.direct_target(p):return active()
	if left:
		if move_id!=FREE:return true
		move_id=id
		move_age=0.
		start=p
		# Leave room for the travel commands in the middle on narrow screens.
		var edge=minf(from_edge-48.,u.W*.5-224.)
		base=p.clamp(Vector2(120.,u.H-237.),Vector2(edge,u.H-120.))
		delta=Vector2.ZERO
	else:
		if action_id!=FREE:return true
		action_id=id
		action_age=0.
		action_start=p
		armed=true
	u.hint_age=10.
	return true

static func compass(u,p,d,age):
	u.draw_texture_rect(Jade.plate,Rect2(p-Vector2.ONE*120.,Vector2.ONE*240.),false)
	if d!=Vector2.ZERO:
		var a=d.angle()
		var n=d.normalized()
		var t=n.orthogonal()
		var q=p+n*82.
		var glint=Color("fff4d0f2")
		u.Binding.arc(u,p,90.,a-.27,a+.27,24,glint,3.)
		u.draw_primitive([q+n*4.7,q+t*4.9,q-n*4.7,q-t*4.9],[glint],[])
	var r=64.-4.*smoothstep(0.,.095,age)
	u.draw_texture_rect(Jade.knob,Rect2(p+d-Vector2.ONE*r,Vector2.ONE*r*2.),false)

static func seal(u,p,pressed,age):
	var push=smoothstep(0.,.095,age) if pressed else 0.
	var r=129.-9.*push
	var center=p-Vector2.DOWN*3.*(1.-push)
	var opacity=1. if pressed else .52
	u.draw_texture_rect(Jade.seal,Rect2(center-Vector2.ONE*r,Vector2.ONE*r*2.),false,Color(Color.WHITE,opacity))
	if pressed and age<.22:
		u.Binding.arc(u,p,86.+age*73.,0.,TAU,48,Color("ffe5ad",.4*(1.-age/.22)),1.5)
	var fs=roundi(41.-3.*push)
	var at=(center+Vector2(-70,fs*.34)).round()
	u.draw_string_outline(u.brush,at,"確認",1,140.,fs,4,Color("112a2b93"))
	u.draw_string(u.brush,at,"確認",1,140.,fs,Color("fff0ce",opacity))

func paint(u):
	# Warm the shared textures on the first touch HUD, before a thumb goes down.
	if not Jade.plate and (active() or u.touch):Jade.prepare()
	if not active():return
	if move_id!=FREE:compass(u,base,delta,1. if u.game.still_panels else move_age)
	if action_id!=FREE:seal(u,Vector2(u.W,u.H)-SEAL_INSET,armed,1. if u.game.still_panels else action_age)
