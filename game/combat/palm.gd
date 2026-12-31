extends Node2D
const Impulse=preload("res://combat/impulse.gdshader")
const AMBER=Color(1,.69,.24)
const HONEY=Color(1,.87,.52)
const WHITE=Color(1,.98,.83)
const BLACK=Color(.015,.03,.047)
# The second fan is a deflection of the first hit, not a new strike.
const TIMES=[0.,2.,20.]
var PALM=[Vector2(164,-271),Vector2(174,-229)]
const CUP=[Vector2(48,-265),Vector2(-2,-162)]
const CONTACT=[0.,20.]
var follow_from=[]
var grip=Vector2.ZERO
var release_points=[]
var flight: float
var launch: Vector2
var direction: Vector2
var fired: float
var power: float
var DIRS=[-.65, -2.87, .39]
const SIZES=[310.,279.,375.]
var OFFS=[Vector2(-29,-286),Vector2(-63,-262),Vector2(-32,-217)]
var lamp=Vector2.ZERO
var light=0.
var nodes=[]
var sparks=[]
var front: Node2D
var floor_fx: Node2D
var time: float
var source: Vector2
var target: Vector2
var recoil: Vector2
var orb: Vector2
var radius: float
var feet: Array
var phase: int

func facing(actor):
	var east=actor.direction.x
	PALM=[]
	follow_from=[]
	for i in [5,12]:
		var c=actor.extra[i][0].cup
		PALM.append(Vector2(c[0],c[1]))
		c=actor.extra[i-1][0].cup
		follow_from.append(Vector2(c[0],c[1]))
	if east<0:
		for j in 3:
			DIRS[j]=PI-DIRS[j]
			OFFS[j].x*=-1
	if actor.direction.y<0:
		DIRS[2]=Vector2(east,-.47).angle()

func _ready():
	floor_fx=Node2D.new()
	floor_fx.draw.connect(ground)
	add_child(floor_fx)
	front=Node2D.new()
	front.z_index=8
	var gl=CanvasItemMaterial.new()
	gl.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	front.material=gl
	front.draw.connect(flow)
	add_child(front)
	for i in 16:
		var b=ColorRect.new()
		b.size=Vector2(2,2)
		b.pivot_offset=Vector2.ONE
		var mat=ShaderMaterial.new()
		mat.shader=Impulse
		mat.set_shader_parameter("seed",3.46+i*22.08)
		mat.set_shader_parameter("kind",3 if i==13 else (0 if i==0 else (1 if i<4 or i>=14 else 2)))
		b.material=mat
		b.z_index=7 if i==0 or i>=13 else 0
		add_child(b)
		nodes.append(b)
	var rng=RandomNumberGenerator.new()
	rng.seed=2709
	for i in 3:
		var group=[]
		for j in (360 if i==2 else (170 if i==0 else 110)):
			var big=j%9==0
			var angle=DIRS[i]+rng.randfn(0.,.66 if j%4 else 1.86)
			var speed=rng.randf_range(.40,1.16)*SIZES[i]*(.78+.22*cos(angle-DIRS[i]))
			var w=rng.randf_range(.85,2.68)*(2.54 if big else 1.)
			group.append([Vector2.from_angle(angle)*speed,w,rng.randf_range(12.,33.),rng.randf_range(-.6,3.),rng.randf_range(-.55,.55),rng.randf(),big])
		sparks.append(group)

func field(i, pos, scale_xy, angle, age, strength):
	var node=nodes[i]
	node.visible=strength>.001
	if not node.visible: return
	node.position=pos-Vector2.ONE
	node.scale=scale_xy
	node.rotation=angle
	node.material.set_shader_parameter("age",age)
	node.material.set_shader_parameter("strength",strength)

func sample(t: float,a: Vector2,b: Vector2,r: Vector2, contacts: Array, duration: float, elapsed: float):
	feet=contacts
	time=t
	source=a
	target=b
	recoil=r
	flight=duration
	phase=0 if t<6. else 1
	var impact=CONTACT[phase]
	var contact=b+OFFS[phase*2]
	fired=elapsed-(impact-flight)
	launch=a+PALM[phase]
	direction=(contact-launch).normalized()
	# Contact is made by the foremost surface of the sphere, not its center.
	var stop=contact-direction*(41.+phase*8.) if flight>1. else contact-direction*22.
	# Build pressure between the hands. The pose switches on the release tick.
	var charge=smoothstep(-12. if phase==0 else 6.,impact-flight-1.,t)
	var airborne=fired>=0.
	power=charge if t<impact else 0.
	var q=clampf(fired/flight,0.,1.)
	orb=launch.lerp(stop,q) if airborne else source+(grip if grip!=Vector2.ZERO else CUP[phase])
	radius=(29.+phase*6.)*(.5+.5*charge)
	var size=Vector2.ONE*radius
	if airborne:
		# Linear center of motion. Length shows velocity; no ease-out at contact.
		size*=Vector2(1.34,1.13) if flight>1. else Vector2(1.14,.91)
	else:
		size*=1.-.22*smoothstep(-2.8,0.,fired)
	field(0,orb,size*4.,direction.angle(),t,power*(1.12 if airborne else .86))
	var age_since_hit=maxf(0.,fired-flight)
	var back=launch-direction*(55. if flight>1. else 28.)
	back=back.lerp(orb,.82*smoothstep(-.35,1.65,age_since_hit))
	var tail_power=.81*(1.-smoothstep(-.35,1.65,age_since_hit)) if airborne else 0.
	field(13,(back+orb)*.5,Vector2(orb.distance_to(back)*.5,radius*2.6),direction.angle(),t,tail_power)
	light=.87*power
	lamp=orb
	release_points.clear()
	for i in 3:
		var age=t-TIMES[i]
		var entry=b+OFFS[i]
		var across=[Vector2(40.,-12.),Vector2(-8.,0.),Vector2(67.,20.)][i]*Vector2(signf(b.x-a.x),1.)
		var loc=entry+across*smoothstep(0.,3.8,age)
		release_points.append(loc)
		if i!=1:
			# Front contact stays small. The transmitted fan takes the far side.
			var onset=(1.-smoothstep(.5,5.,age)) if age>=0. else 0.
			field(14 if i==0 else 15,entry,Vector2(157.,189.),DIRS[i],age,onset*.71)
		var amp=0. if age<0. else exp(-age*.21)*(1.29 if i==2 else (.97 if i==0 else .43))
		if amp>light: lamp=loc
		light+=amp
		field(i+1,loc,Vector2.ONE*SIZES[i],DIRS[i],age,(.72 if i==1 else 1.) if age>=0 and age<16 else 0.)
	for j in 9:
		var dt=t-20.-j%4
		var qd=maxf(dt,0.)
		var p=b+Vector2((1. if j%2==0 else -1.)*(43.+(1.-exp(-qd*.097))*(124.+20.*j)),(j%3-1)*35.-qd*1.4)
		field(4+j,p,Vector2(94.+qd*3.,43.+1.9*qd),.1*sin(j),dt,.84*smoothstep(0.,5.,dt)*(1.-smoothstep(6.,35.,dt)))
	floor_fx.queue_redraw()
	front.queue_redraw()

func ground():
	floor_fx.draw_set_transform(Vector2.ZERO,0.,Vector2(1.,.33))
	for f in feet:
		for j in 9:
			floor_fx.draw_circle(f/Vector2(1.,.33),48.-j*4.,Color(BLACK,.083),true,-1.,true)
func streak(p: Vector2,v: Vector2,width: float,c: Color,alpha: float):
	if alpha<.008: return
	var tail=p-v
	var w=v.normalized().orthogonal()*width*.57
	if width>1.55 and absf(w.cross(v))>.01:
		front.draw_circle(p,width*2.12,Color(AMBER,alpha*.067),true,-1.,true)
		front.draw_circle(p,width*1.29,Color(AMBER,alpha*.16),true,-1.,true)
		front.draw_colored_polygon(PackedVector2Array([tail-v*.55,p+w,p-w]),Color(c,alpha))
		front.draw_circle(p,width*.57,Color(WHITE,alpha*.94),true,-1.,true)
	else:
		front.draw_line(tail,p,Color(c,alpha),width,true)

func trace_particle(pt,dt: float) -> Vector2:
	var s=1.-exp(-dt*.139)
	return pt[0].rotated(pt[4]*s*.47)*s+Vector2(0.,dt*dt*.155)

func flow():
	if release_points.size()!=3: return
	air_currents(time)
	var t=time
	for i in 3:
		var age=t-TIMES[i]
		if age<0. or age>35.: continue
		var center=release_points[i]
		for pt in sparks[i]:
			var dt=age-pt[3]
			if dt<0. or dt>pt[2]: continue
			var pos=trace_particle(pt,dt)
			var last=trace_particle(pt,maxf(0.,dt-(1.05 if pt[6] else .74)))
			var life=1.-smoothstep(3.,pt[2],dt)
			var alpha=life*(.74+.26*cos(dt*.78+pt[5]*43.))
			if i!=1: alpha*=.46+.54*smoothstep(9.,107.,pos.length())
			var c=(AMBER if pt[5]>.25 else Color(.57,.84,.96)).lerp(WHITE,pt[5]*life)
			if pt[6] and pt[5]>.78:
				var f=pow(maxf(0.,cos(dt*.73+pt[5]*78.)),6.)*life
				for v in [Vector2(26.,-4.),Vector2(2.,14.)]:
					front.draw_line(center+pos-v*f,center+pos+v*f,Color(WHITE,f),1.9,true)
			streak(center+pos,(pos-last)+Vector2(.3,0.),pt[1]*(.33+.67*life),c,alpha)
			if pt[6] and dt<16.:
				var h=pos.normalized()
				var side=h.orthogonal()
				var tip=center+pos
				var size=pt[1]*1.45*(1.-smoothstep(4.,16.,dt))
				for j in 6:
					var z=pt[5]*94.+j*51.
					var v=tip+(h*cos(z)+side*sin(3.7*z))*(.6+dt*.23)*size
					streak(v,h*size*(1.1+sin(z)),maxf(.4,size*(.34+.26*cos(z))),HONEY,alpha*.92)
		# Split highlights trail the expanding front.
		for j in 16:
			var angle=DIRS[i]+1.4*sin(73.*j+5.*i)
			var rad=SIZES[i]*(.72+.36*sin(j*3.7))
			var f=1.-exp(-age*.204)
			var tip=Vector2.from_angle(angle)*rad*f
			var a=(1.-smoothstep(1.,9.,age))*.56
			streak(center+tip,tip*(.42+.30*cos(j)),1.65,HONEY,a)
	draw_pulse()

func draw_pulse():
	if fired<0.:
		if power<.04: return
		# Close spirals gather into the palm as the stance sinks.
		for j in 6:
			var last=orb
			for i in 22:
				var u=i/21.
				var h=j*2.40+time*.23+u*3.75
				var p=orb+Vector2(cos(h),.60*sin(h)).rotated(.83*j)*radius*(.54+u*1.47)
				if i>0: streak(p,p-last,2.3*(1.-u),HONEY,power*(1.-u)*.7)
				last=p
		return
	if fired>=flight+1.65: return
	if fired<1.75:
		var start=source+(follow_from[phase] if follow_from.size()==2 else CUP[phase])
		var push=launch-start
		for j in 7:
			var dv=push.normalized().orthogonal()*(j-3.)*5.
			var at=launch+dv
			streak(at,push*(.56-.05*sin(j)),2.8 if j%2==0 else 1.1,WHITE,(1.-fired/1.75)*.52)
	var fraction=clampf(fired/flight,0.,1.)
	var after=maxf(0.,fired-flight)
	var amp=(1.-smoothstep(-.35,1.65,after))
	var normal=direction.orthogonal()
	var tip=orb-direction*6.
	# Rear of the wake starts inside the sleeve, then peels free of the palm.
	var back=launch-direction*(42. if flight>1. else 24.)
	back=back.lerp(tip,.14*fraction+.78*smoothstep(-.35,1.65,after))
	for j in 14:
		var w=sin(7.15*j)*(.26+.74*absf(cos(3.17*j)))
		var lateral=normal*radius*w
		var tail=back.lerp(tip,.18+.17*sin(j*1.47+time*.39))
		var end=tip+lateral*.83
		var begin=tail+lateral*(.45+.35*sin(j))
		var v=end-begin
		var col=Color(.52,.86,1.) if j%3==1 else HONEY
		streak(end,v*.61,(3.2 if j%4==0 else 1.3),col,amp*.44)
	# Slivers of compressed air separate along both sides of the wake.
	for j in 4:
		var side=1. if j%2==0 else -1.
		var p=back+normal*side*(12.+j)
		wind(p,direction.angle(),tip.distance_to(back),side*(11.+4.*j),.38+.29*fraction+.02*j,2.8-.44*j,amp*.47,WHITE)

# Compressed air curves away from the arm and uncoils beyond the impact.
func wind(p: Vector2, angle: float, length_px: float, bend: float, age: float, width: float, opacity: float, col: Color):
	if age<=.005 or age>=.995 or length_px<34.: return
	var axis=Vector2.from_angle(angle)
	var perp=axis.orthogonal()
	var head=1.-pow(1.-age,2.9)
	var tail=age*age
	var strength=sin(PI*age)*opacity
	var points=PackedVector2Array()
	var weights=PackedFloat32Array()
	for i in 37:
		var u=i/36.
		var s=lerpf(tail,head,u)
		var here=p+axis*s*length_px+perp*bend*sin(PI*s)
		points.append(here)
		weights.append(sin(PI*u))
	for layer in 2:
		var left=PackedVector2Array()
		var right=PackedVector2Array()
		for j in points.size():
			var normal=(points[mini(j+1,36)]-points[maxi(0,j-1)]).normalized().orthogonal()
			var diff=normal*maxf(.03,weights[j]*width*(1.75 if layer==0 else .5))
			left.append(points[j]+diff)
			right.append(points[j]-diff)
		right.reverse()
		left.append_array(right)
		front.draw_colored_polygon(left,Color(col,strength*(.14 if layer==0 else 1.)))

func air_currents(t):
	var mist=Color(.58,.89,1.)
	if fired<0.:
		for j in 4:
			var angle=-.27+j*1.57
			var length_px=117.+j*11.
			var start=orb-Vector2.from_angle(angle)*length_px
			wind(start,angle,length_px,-40.-j*4.,1.+fired/(8.+j*.6),2.7,.61,mist if j%2 else HONEY)
	for i in 3:
		var o=release_points[i]
		var a=t-TIMES[i]
		var axis=DIRS[i]
		for j in 5:
			var sign_y=1. if j%2==0 else -1.
			var loc=o-Vector2.from_angle(axis)*(54.+5.*j)
			wind(loc,axis+sign_y*(.24+.14*j),SIZES[i]*(1.07-.02*j),sign_y*(46.+6.*j),(a-j*.88)/13.,3.4-.55*j,.52, mist if j%2 else WHITE)
			wind(loc,axis+sign_y*(.21+.14*j),SIZES[i]*(1.1-.02*j),sign_y*(39.+6.*j),(a-j*.71)/12.,1.5,.73,HONEY)
	for j in 3:
		var offset=Vector2(-205.+56.*j,2.-j*17.)
		wind(target+offset, .09*j-.12,486.-j*35.,-68.+j*10.,(t-20.-2.8*j)/16.,3.8-1.1*j,.33, mist)
