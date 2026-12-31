extends Node2D
## The pupil exists only during this event. Project the original actor pack's feet
## and sword sockets from the actual stage mark, independent of grid/collision.
const Fighter=preload("res://combat/fighter.gd")
var student
var pupil
var trail=[]
var pass_no=0
var moving=false
var radius=0.
var phase=0.
var heading=0
var age=0.
var can_skip=false
var short=false
func arrange(u):
	var side=34.97 if u.v.walker.hero.x>16.5 else 35.66
	var cfg={"models":{"guest":"res://play/story/disciple.scn"},
		"placements":[{"model":"guest","key":"pupil","ev":3,"gx":17.45,"gz":side,"height":2.28,"yaw":3.51}]}
	var v=u.v
	if ResourceLoader.exists(v.actor_path(cfg.models.guest)):
		student=NpcPlacer.place(v,cfg,v.main_vp.get_node("Actors")).pupil.node
		v._apply_uniforms()
		v.shadow_dirty=true
	pupil=Fighter.new()
	add_child(pupil)
	pupil.setup(35,2,2,Vector2.ZERO,8.)
	pupil.sample(-99.)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	sync(u,0.)
func sync(u,dt):
	var v=u.v
	if is_instance_valid(student):
		student.visible=pass_no==0 or (pass_no==2 and not moving)
		pupil.visible=not student.visible
		if student.visible:
			queue_redraw()
			return
	var ground=Vector3(18.,v.ground(18.,36.75),36.75)
	var foot=u.screen(ground)
	var height=foot.distance_to(u.screen(ground+Vector3.UP*2.19))
	position=u.inset+foot*u.scale
	scale=u.scale
	radius=height
	pupil.scale=Vector2.ONE*height/maxf(1.,pupil.crown)
	age+=dt
	if moving:
		var a=sin(phase*PI)
		pupil.home=Vector2(1,.25)*radius*a*(.41 if heading==1 else -.31)
		pupil.sample(lerpf(pupil.start-1.,maxf(18.,pupil.settle+10.),phase))
		if not u.game.still_panels and phase>.12 and phase<.91:
			var tip=pupil.position+pupil.tip*pupil.scale
			trail.append([tip,age])
	while trail.size()>0 and age-trail[0][1]>.13:trail.pop_front()
	queue_redraw()

func strike(u):
	pass_no+=1
	heading=1 if pass_no==1 else 0
	pupil.setup(35,2,heading,Vector2.ZERO,7.)
	phase=0.
	moving=true
	if not u.game.still_panels:u.v.width=8.3 if not u.tall else 6.8
	var speed=.91 if pass_no==1 else .72
	var sound=false
	can_skip=true
	while phase<1. and not short:
		await get_tree().process_frame
		phase=minf(1.,phase+get_process_delta_time()/speed)
		if not sound and phase>.28:
			sound=true
			u.game.ensemble.foley.play("draw",2,1.22 if pass_no==1 else 1.55,-3.)
	can_skip=false
	moving=false
	pupil.home=Vector2.ZERO
	pupil.sample(-99.)
	trail.clear()
	queue_redraw()

func _draw():
	if not pupil or not pupil.visible:return
	var v=pupil.position
	draw_set_transform(v,0.,Vector2(1.,.35))
	for i in 6:draw_circle(Vector2.ZERO,radius*(.34-i*.035),Color(.04,.08,.05,.093),true,-1.,true)
	draw_set_transform(Vector2.ZERO)
	for i in range(1,trail.size()):
		var t=1.-clampf((age-trail[i][1])/.13,0.,1.)
		var a=trail[i-1][0]
		var b=trail[i][0]
		draw_line(a,b,Color(.38,.87,.85,t*.34),radius*.065*t+1.,true)
		draw_line(a,b,Color(.99,1.,.89,t),radius*.018*t+.7,true)


func dismiss():
	if is_instance_valid(student):
		student.hide()
		student.queue_free()
	hide()
	queue_free()
