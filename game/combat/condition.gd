extends Node2D
## One phase per combatant, never per slot. Waiting or re-sorting preserves the breath.
var role_id=-1
var phase=0.
var strain=0.
var tired=0.
var toxin=0.
var idle=1.
var air=0.
var focus=1.
var mouth=Vector2.ZERO
var side=1.
var vapour=0.
var pose=Vector4.ZERO
var clock=0.
var mist=preload("res://combat/breath.gdshader")

func _init():
	material=ShaderMaterial.new()
	material.shader=mist
	z_index=1

func update_pose(stage,i,snow,dt):
	var pl=stage.player
	var a=get_parent()
	var b=stage.battle
	var role=b.R(i)
	var id=b.Brole[i].rnum
	var r=pl.response.records.get(i)
	var hidden=r!=null and r.age<0.
	var hp=r.old if hidden else role.CurrentHP
	var injury=r.injury if hidden else role.Hurt
	var poison=r.toxin if hidden else role.Poison
	var health=clampf(float(hp)/maxi(1,role.MaxHP),.0,1.)
	var hurt=maxf(smoothstep(.0,90.,injury)*.88,1.-smoothstep(.01,.5,health))
	var fatigue=1.-smoothstep(3.,46.,role.PhyPower)
	var venom=0. if poison<=0 else .26+.74*smoothstep(0.,70.,poison)
	var beast=a.spec.mode=="beast"
	var casting=pl.active and a==pl.current
	var out=r!=null and r.fatal and r.age>=0.
	var target=0. if casting or i==stage.director.moved else 1.
	if r!=null and r.age>=0. and r.code=="hp":target=smoothstep(6.,27.,r.age)
	if id!=role_id:
		role_id=id
		phase=fposmod(float(id)*2.39996,TAU)
		strain=hurt
		tired=fatigue
		toxin=venom
		idle=target
	var mix0=1.-exp(-dt*.086)
	if not out:
		strain=lerpf(strain,hurt,mix0)
		tired=lerpf(tired,fatigue,mix0)
		toxin=lerpf(toxin,venom,mix0)
	idle=move_toward(idle,target,dt/(9. if idle>target else 15.))
	var calm=0. if out else idle
	var during=pl.active and a not in stage.director.engaged
	focus=move_toward(focus,.35 if during else 1.,dt*.075)
	var effort=maxf(tired,strain*.81)
	phase=fposmod(phase+dt*(.043+.009*sin(id*25.)+.089*effort+.014*toxin),TAU)
	clock+=dt
	var rise=sin(phase)+.21*sin(phase*2.-.82)
	var stagger=smoothstep(.61,.96,strain)*(.6+.4*sin(clock*.043+id))
	var lean=(strain*22.+tired*9.+stagger*8.+sin(phase-.72)*(1.3+3.*effort))
	var lower=strain*22.+tired*11.+stagger*6.-rise*(2.9+6.2*effort)
	side=signf(a.direction.x)
	pose=Vector4(side*lean,lower,side*strain*9.,strain*12.+tired*5.+2.*effort*sin(phase-1.1))*calm
	if beast:pose*=.44
	var charge=0.
	if casting and not beast and role.MaxMP>0 and not pl.impacts.is_empty() and pl.impacts[0].brushwork.num>0:
		var t=pl.elapsed-pl.phase_start-a.takeoff
		charge=smoothstep(.46,.91,float(role.CurrentMP)/role.MaxMP)*smoothstep(-16.,-2.,t)*(1.-smoothstep(.0,6.,t))
	var mat=a.material_body
	mat.set_shader_parameter("bearing",pose)
	mat.set_shader_parameter("condition",Vector4(toxin*(0. if out else 1.),strain,charge,pl.elapsed*.29 if casting else phase))
	var blade=(a.current.get("weapon",false) and (a.tip-a.grip).length_squared()>1600.)
	var grip=(a.grip-a.body.position)/a.body.scale
	var tip=(a.tip-a.body.position)/a.body.scale
	mat.set_shader_parameter("held_line",Vector4(grip.x,grip.y,tip.x,tip.y) if blade and (calm>.0 or charge>.0) else Vector4.ZERO)
	var factor=focus*calm*clampf(pl.scale.x*2.3,.42,1.)
	air=toxin*factor
	vapour=(.39 if snow else .0)+.73*tired+.17*strain
	vapour*=factor
	if beast or out:
		air=0.
		vapour=0.
	visible=air>.02 or vapour>.03
	if not visible:return
	var face=Vector2(side*19.,-319.)
	if a.current.has("bones"):
		face=a.body.position+Vector2(a.current.bones[2][0],a.current.bones[2][1])*a.body.scale
	mouth=face+Vector2(side*21.+pose.x+pose.z,14.+pose.y+pose.w)
	material.set_shader_parameter("clock",clock+id*23.)
	material.set_shader_parameter("facing",side)
	queue_redraw()

func _draw():
	# Exhale after the inhale crest. Thin vapour fades away from the face.
	var u=fposmod(phase-1.29,TAU)/3.4
	if vapour>.02 and u<1.:
		var center=mouth+Vector2(side*(16.+63.*u),-9.-34.*u)
		var size=Vector2(54.+84.*u,24.+54.*u)
		draw_rect(Rect2(center-size*.5,size),Color(.98,.992,1.,vapour*sin(PI*u)*.72))
	if air>.02:
		for j in 2:
			var v=fposmod(clock*.012+role_id*.27+j*.47,1.)
			var size=Vector2(89.+24.*v,102.+81.*v)
			var center=Vector2((1. if j==1 else -1.)*(70.+19.*sin(clock*.051+j*3.)),-89.-151.*v)
			draw_rect(Rect2(center-size*.5,size),Color(.61,.89,.19,air*sin(PI*v)*.62))
