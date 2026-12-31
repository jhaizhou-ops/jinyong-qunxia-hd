extends RefCounted
## The opening in the protagonist's room. Play on top of the walker's
## current idle, leaving world position, facing and foot locks untouched.
var code:int
var beat:int
var p:=0.
var view
var saved:Dictionary
var rig
var mix
var rustle=false

func _init(u,number,iteration):
	code=number
	beat=iteration
	view=u.v
	rig=view.h3
	mix=u.game.ensemble
	saved={"width":view.width,"az":view.az,"el":view.el,"focus":view.focus}
	rig.story_pose=pose

func finish():
	if code==6890 and is_instance_valid(mix):mix.waking_damp=0.
	if rig and rig.story_pose==pose:rig.story_pose=Callable()
	if is_instance_valid(view):
		view.width=saved.width
		view.el=saved.el
		view.az=saved.az
		view.focus=saved.focus
		view.shadow_dirty=true
	rig=null

func gate(a,b,c,d):
	return smoothstep(a,b,p)*(1.-smoothstep(c,d,p))

func sample(t,u,material):
	p=t
	view.shadow_dirty=true
	var first=code==6890
	if first:
		# Let the existing sleeve and foot sounds come forward as the room recedes.
		mix.waking_damp=gate(.015,.17,.29,.81)
		if p>.64 and not rustle:
			rustle=true
			mix.foley.play("robe",2,.91,-5.)
	var close=gate(.0,.34,.585,.98) if first else (.17*gate(.0,.43,.62,1.) if code==6934 else 0.)
	var h=view.walker.hero
	var az=saved.az+(.085 if first else -.08)*close
	var axis=Vector2(cos(az),-sin(az))
	var span=lerpf(saved.width,5.7 if u.tall else 8.4,close)
	var center=Vector2(h.x,h.z)-axis*(.045*span)
	var height=view.ground(h.x,h.z)+1.11
	var f=saved.focus
	if f and f.has("stage_height"):
		center=Vector2(f.x,f.z).lerp(center,close)
		height=lerpf(f.stage_height,height,close)
	view.focus={"x":center.x,"z":center.y,"stage_height":height}
	view.width=span
	view.az=az
	view.el=lerpf(saved.el,.52,close)
	if material:
		var focus=view.cam_main.unproject_position(rig.wp("Head"))/Vector2(view.render_size)
		material.set_shader_parameter("focus",focus)
		material.set_shader_parameter("moment",p)

func pose(a):
	# A short nod and glance only. Keep the authored shoulders, hands and feet.
	var look=gate(.01,.38,.54,.99)
	if code==6890:
		a.turn_bone(a.B.Head,a._fwd().cross(Vector3.UP),-.16*look)
	else:
		a.turn_bone(a.B.Head,Vector3.UP,look*(-.37 if code==6934 else (.24 if beat==0 else -.14)))
