extends "res://combat/filament.gd"
## Hand and school strokes. Every clock is relative to an occupied cell's
## original damage tick. The projection never uses the gameplay random stream.
const MIST=Color("83dfef")
const AMBER=Color("ff8435")
const BLOOD=Color("ee2846")
const LIME=Color("a5f948")
const VIOLET=Color("c67cff")
const ROSE=Color("ff96bc")
const INK=Color("112134")
const IVORY=Color("ffefbf")
const JADE_DARK=Color("11645d")
var t=0.
var key=0
var start:Vector2
var root:Vector2
var home:Vector2
var at:Vector2
var foot:Vector2
var d:Vector2
var n:Vector2
var right:Vector2
var side=1.
var wind=0.
var flight=0.
var arrive=0.
var leave=0.
var roll=0.
var reach=0.
var glow=0.
var glint:Vector2
var tone:Color
var paper:Node2D
var pts=PackedVector2Array()
var inks=PackedColorArray()
var faces=PackedInt32Array()

func _ready():
	paper=Node2D.new()
	paper.show_behind_parent=true
	paper.draw.connect(paint)
	add_child(paper)

func paint():
	if faces.size():RenderingServer.canvas_item_add_triangle_array(paper.get_canvas_item(),faces,pts,inks)

func triangle(a,b,c,color,opacity):
	if opacity<.018:return
	var j=pts.size()
	var tint=Color(color,clampf(opacity*sqrt(brightness),0.,1.))
	pts.append(a);pts.append(b);pts.append(c)
	faces.append(j);faces.append(j+1);faces.append(j+2)
	inks.append(tint);inks.append(tint);inks.append(tint)

func fin(a,b,bend,color,opacity,ratio=.36):
	var p=a.lerp(b,ratio)
	triangle(a,p+bend,b,color,opacity)
	triangle(a,p-bend*.71,b,color.darkened(.35),opacity)

func leaf(p,v,r,color,opacity):
	var x=v*r
	var h=x.orthogonal()
	fin(p-x,p+x,h*.44,color,opacity,.48)
	dart(p-x,p+x,2.7,color.lightened(.35),opacity)

func light(p,c,a):
	if a>glow:
		glow=a
		glint=p
		tone=c

func beat(a,b,c,e):
	return gate(a,b,c,e,t)
func curve(a,b,c,u):
	return a.lerp(b,u).lerp(b.lerp(c,u),u)
func radial(index,total,rotation=.0):
	return Vector2.from_angle(rotation+TAU*index/float(total))

# Truncate the actual quadratic at both ends. The sword's leading edge
# and the fading wake stay on the same path through a bend or reversal.
func sweep(a,b,c,q,span,width,color,life=9.,gain=1.):
	var u=clampf(q/span,0.,1.)
	var v=clampf((q-life)/span,0.,1.)
	var p=curve(a,b,c,u)
	if u-v>.001:
		var from=curve(a,b,c,v)
		var mid=a.lerp(b,v).lerp(b.lerp(c,v),u)
		var strength=gain*gate(0.,minf(2.,span*.44),span,span+life,q)
		stroke(from,mid,p,width,color,strength)
		if width>24. and not lite:
			var cross0=(p-from).normalized().orthogonal()*width
			stroke(from-cross0*.81,mid-cross0*.67,p,width*.127,color,strength*.74,10)
	return p

var straight_seven := false

func begin_line(f):
	# Only Chang Jingzhi's Dragon move 23. Keep the shared DOS alias and
	# Zong Weixia's two-fist choreography independent of the role bank.
	straight_seven = f.dragon_magic == 23 and f.caster.identity == 168 and f.caster.spec.mode == "fist"
	reset()
	pts.clear();inks.clear();faces.clear()
	queue_redraw()
	if paper:paper.queue_redraw()
	t=f.age
	if t>35.:return false
	home=f.caster.home
	at=f.dest
	foot=f.target_feet
	root=home-Vector2(0.,f.caster.impact_height)
	d=f.dir
	if d.length_squared()<.1:d=f.caster.direction.normalized()
	side=-1. if d.x<0. else 1.
	right=Vector2(side,0.)
	n=d.orthogonal()*side
	start=f.effect_contact
	if f.caster.current.get("weapon",false) or f.caster.style in [2,3]:start=home+f.cast_tip
	if f.sequence:start=f.sequence.start
	if key==279:start=f.caster.position+f.caster.tip
	if (start-home).length()>659. or (start-home).length()<37.:start=f.caster.contact
	# A fully extended weapon can reach past an adjacent target.
	if (at-start).dot(d)<29.:start=home+f.caster.emission
	if (at-start).dot(d)<19.:start=root.lerp(at,.64)
	reach=start.distance_to(at)
	flight=clampf(f.hit-f.caster.takeoff,6.,21.)
	if f.sequence:flight=clampf(f.hit-f.sequence.release,5.,21.)
	arrive=clampf(1.+t/flight,0.,1.)
	wind=beat(-flight-13.,-flight-2.,-flight*.5,1.)
	leave=beat(-1.,2.,9.,25.)
	roll=glide(t/16.)
	glow=0.
	return t>=-flight-16.

func end_line(f):
	if glow*brightness>f.light:
		f.light=glow*brightness
		f.tint=tone
		f.lamp=glint

func palm_form():
	match key:
		2: # Long fist. Sections snap out from the preceding knuckle.
			for j in 3:
				var a=start.lerp(at,j/3.)
				var b=start.lerp(at,(j+1.)/3.)
				var q=t+(3.-j)*flight/3.
				var p=sweep(a,a.lerp(b,.5)-n*22.,b,q,flight/3.,23.+7.*j,MIST,6.)
				arc(p,(29.+j*11.)*glide(q/5.),.7,4.94,.47,12.,MIST,gate(0.,2.,5.,10.,q),n.angle())
			shards(at,d,t,MIST,13,298.,.37)
		3: # Low rising strike. A squat bronze bell resonates upwards.
			var p=foot.lerp(at,glide((t+4.)/6.))
			for j in 4:
				var q=t-2.*j
				var h=glide(q/14.)
				arc(p-Vector2(0,h*134.),104.+105.*h-j*14.,.45,5.5,.36,17.,GOLD,gate(0.,2.,6.,18.,q))
			for s in [-1.,1.]:
				sweep(start,foot+right*s*95.,at+Vector2.UP*156.,t+flight,flight+6.,31.,GOLD)
			light(p,GOLD,leave)
		4:snake(false)
		5: # Sinking poison pustules cling to the palm print.
			for j in 13:
				var v=radial(j,13)
				var q=t-j%5
				var k=glide(q/15.)
				var p=at+v*k*(108.+j%4*23.)+Vector2.DOWN*k*k*104.
				var a=gate(0.,2.,6.,21.,q)
				fin(p-v*16.,p+v*19.,v.orthogonal()*10.,JADE_DARK,a)
				arc(p,12.+j%4*2.,j*.62,4.9,.91,5.,LIME,a)
			light(at,LIME,leave)
		6: # Seven opposed internal shocks, with an inward rebound at the caster.
			if straight_seven:
				# A short compression front travels on the axis of the extended fist.
				# Never connect the hand to the torso or fan out sharpened curves.
				var pulse=beat(-flight,-flight+2.,-1.,3.)
				var center=start.lerp(at,arrive)
				var rad=36.+arrive*38.
				arc(center,rad,0.,TAU,.42,11.,GOLD,pulse*.83,d.angle()+PI*.5)
				light(center,AMBER,pulse*.74)
				shards(start,d,t+flight,GOLD,8,75.,.54,4)
			else:
				for i in 3:
					var v=n*(i-1)*118.
					sweep(start,start.lerp(at,.49)+v,at,t+flight-i*1.15,flight,23.,AMBER if i else MIST,9.)
			for j in 7:
				var q=t-j*2.
				var u=glide(q/8.)
				var v=radial(j*3,7,-.6)
				var c=[AMBER,JADE,RED,ICE,PEARL,GOLD,VIOLET][j]
				var r=87.+j*21.
				var a=gate(-1.,1.,5.,12.,q)
				var center=at+v*23.
				for sign0 in [-1.,1.]:
					var b=v.orthogonal()*sign0
					stroke(center+b*r*u,center-v*r*u,center-b*r*u*.43,27.,c,a)
				dart(center-v*152.*u,center+v*244.*u,31.,c,a)
				star(center,v,65.,c,a)
				if not straight_seven:sweep(start,root+n*j*7.,root-d*83.,q+flight,8.,11.,c,5.,.54)
				light(center,c,a*.89)
		7:
			for j in 3:
				var u=glide((t+flight-j*1.24)/flight)
				var p=start.lerp(at,u)
				var a=beat(-flight,-flight+3.,4.,14.)
				var r=119.*(1.-u)+43.+roll*156.
				arc(p,r,j*TAU/3.+t*.23,2.63,.93,24.,AMBER if j==0 else GOLD,a)
			shards(at,d,t,AMBER,15,267.,1.3)
		8:
			# The soft cold palm wraps and seals. Do not repeat the glacial spikes of 13.
			for j in 4:
				var q=t+flight-j*1.18
				var v=glide(q/(flight+3.))
				var p=start.lerp(at,v)
				var r=46.+v*98.-47.*roll
				var theta=t*.18+j*1.57
				var tip=p+Vector2(cos(theta),sin(theta)*.5)*r+Vector2.DOWN*(j*49.-68.)
				stroke(p-d*49.,p+n*sin(theta)*261.,tip,21.,MIST,beat(-flight,-2.,1.,11.))
				arc(at+Vector2.DOWN*(j*49.-68.),r,theta,5.62,.46,14.,ICE,gate(-4.,2.,12.,24.,t-j*.94))
			light(at,ICE,leave)
		9:talon(false)
		11:
			var edge0=at-d*42.
			dart(start,edge0,46.,AMBER,beat(-flight,-4.,1.,6.))
			for i in 7:
				var v=radial(i,7,.26)*Vector2(1.,.41)
				var p=foot+v*glide(t/7.)*(150.+i%3*53.)
				fin(foot,p,v.orthogonal()*12.,INK,leave)
				dart(foot,p,13.,AMBER,leave)
				shards(p,Vector2.UP,t-3.,GOLD,4,137.,1.26,i)
			stroke(at-d*64.-n*150.,at+d*105.,at-d*64.+n*150.,31.,GOLD,beat(0.,2.,4.,11.))
		12:
			# One cold needle closes on the meridian from two flanks.
			for s in [-1.,1.]:
				var q=t+flight
				var p=sweep(start,start.lerp(at,.63)+n*132.*s,at,q,flight,17.,VIOLET,10.)
				dart(p-d*69.,p+d*24.,9.,PEARL,beat(-flight,-3.,0.,5.))
			for i in 5:
				var v=radial(i,5)
				sweep(at+v*187.,at+v.rotated(.51)*66.,at,t+4.-i*.4,8.,18.,VIOLET)
			star(at,Vector2.UP,92.,VIOLET,leave)
		15:
			# Six changes of sun, with successive coronae at the points of contact.
			for j in 6:
				var v=radial(j,6,-1.57)
				var q=t+(j%3-1)*2.
				var k=glide((q+flight)/flight)
				var p=at+v*(125.+glide(q/14.)*58.)
				var c=GOLD if j%2 else RED
				var head=sweep(start,start.lerp(p,.47)+v*172.,p,q+flight,flight,26.,c)
				var a=gate(-1.,2.,7.,18.,q)
				arc(p,52.*k,t*.1+j,5.26,.97,19.,c,a)
				dart(p-v*39.,p+v*107.,11.,GOLD,a)
				light(head,c,a)
		16:
			for i in 8:
				var v=radial(i,8,PI*.125)
				var tip=at+v*glide((t-i%2)/13.)*(182.+i%3*31.)
				var b=at.lerp(tip,.52)+v.orthogonal()*(28.-i%3*23.)
				fin(at,tip,v.orthogonal()*21.,JADE_DARK,leave*.83)
				stroke(at,b,tip,17.,MIST,leave)
				for s in [-1.,1.]:dart(b,b+v.rotated(.64*s)*77.,8.,ICE,beat(3.,6.,11.,19.))
			light(at,MIST,leave)
		17:
			for i in 9:
				var u=i/8.
				var q=t+flight-u*flight*.68
				var p=start.lerp(at,glide(q/flight))+n*sin(q*.58)*34.
				var a=gate(0.,3.,flight,flight+6.,q)
				arc(p,23.-u*12.,0.,TAU,.82,11.,LIME if i==0 else MIST,a)
			for i in 5:
				var v=radial(i,5)
				sweep(at,at+v.rotated(.68)*196.,at+v*144.,t-.9*i,11.,13.,MIST)
		21:
			# Hollow fist. The forward edge deliberately leaves the centre empty.
			var c=start.lerp(at,arrive)
			for j in 3:
				var r=72.+j*31.+roll*124.
				arc(c,r,t*.1+j*2.,5.36,.84,18.-j*3.,PEARL,beat(-flight,-2.,3.,15.)*(.88-.16*j),d.angle())
				sweep(at+n*r,at-d*r,at-n*r,t-j*3.,11.,17.,MIST,8.)
		27:
			for j in 11:
				var q=t+12.-j*.77
				var v=radial(j,11)
				var a=gate(.0,2.,11.,23.,q)
				var p=at+v*183.*(1.-glide(q/9.))+Vector2.DOWN*glide((q-9.)/14.)*231.
				dart(p,p-v*53.,12.,LIME,a)
				leaf(p,v,9.,JADE_DARK,a)
			arc(foot,201.*roll,-.27,5.72,.36,11.,LIME,leave*.58)
		91:
			start=home+right*38.+Vector2.UP*331.
			# A travelling pressure front, with three delayed echoes.
			for i in 4:
				var q=t+flight-i*3.
				var u=clampf(q/flight,0.,1.)
				var p=start.lerp(at,u)+d*glide((q-flight)/8.)*105.
				var r=(74.+u*147.)*(1.-i*.113)
				var a=gate(0.,4.,flight+2.,flight+11.,q)
				arc(p,r,-1.63,3.26,.44,31.,GOLD if i%2 else AMBER,a,n.angle())
				stroke(p-n*r,p+d*r*.78,p+n*r,12.,PEARL,a*.73)
			shards(foot,d,t,IVORY,27,418.,1.14)

func snake(blade):
	var k=t+flight
	var a=beat(-flight,-flight+3.,3.,13.)
	for i in 2:
		var q=clampf((k-i*3.)/flight,0.,1.)
		var prior=start
		for j in 23:
			var u=q*j/22.
			var p=start.lerp(at,u)+n*sin(PI*u)*sin(u*TAU+i*.71)*(151. if blade else 113.)
			var v=(p-prior).normalized()
			edge(p,v.orthogonal()*(1.+sin(PI*j/24.)*23.),GOLD if blade else Color("d4ec74"),a*(1.-.53*i),j/22.,j>0)
			prior=p
	var surge=glide((t+2.)/7.)
	for sign0 in [-1.,1.]:
		var tip=at+d*214.*surge+n*sign0*76.*surge
		if blade:
			fin(at,tip,n*13.,GOLD,leave)
			dart(at,tip,15.,GOLD,leave)
		else:stroke(at,tip+n*sign0*71.,at+d*246.*surge,17.,JADE,leave)
	shards(at,d,t,GOLD if blade else Color("d4ec74"),11,178.,.49)

func talon(dragon):
	for j in 5:
		var q=t+9.-j*.67
		var k=(j-2)*44.
		if dragon:
			var v=radial(j,5,-PI*.5)
			var p=at+v*(269.-glide(q/12.)*213.)
			stroke(at+v*253.,p+v.orthogonal()*191.,p,34.,GOLD,gate(0.,4.,14.,23.,q))
			dart(p,p-v*76.,14.,IVORY,gate(4.,8.,13.,18.,q))
		else:
			var root0=at+Vector2(side*(k-67.),-208.+absf(k))
			var tip=at+Vector2(side*(k*.67+74.),126.)
			sweep(root0,at+right*(k+127.),tip,q,10.,29.,IVORY,10.)
			shards(tip,Vector2.DOWN,q-9.,GOLD,5,146.,.43,j*.71)
