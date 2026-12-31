extends "res://combat/filament.gd"
## One foreground composition per cast. The paintings and individual
## contacts remain on their own layers, behind these moving edges.
const MAIN=[1,18,19,20,22,23,24,25,26,28,29,49,57,58,60,61,92]
const EXTRA={97:197,107:207,11:111}
var t=0.
var start:Vector2
var at:Vector2
var feet:Vector2
var d:Vector2
var n:Vector2
var side=1.
var move=-1
var load_at=0.
var light_pos:Vector2
var lamp=0.
var hue:Color
var home:Vector2
static func accepts(f):
	if f.brushwork.item>=0:return false
	if f.sequence:return f.logical_magic in EXTRA
	return f.brushwork.num in MAIN

func sample(f):
	reset()
	queue_redraw()
	move=EXTRA.get(f.logical_magic,-1) if f.sequence else f.brushwork.num
	t=f.age
	if t>36.:return
	d=f.dir
	if d.length_squared()<.1:d=f.caster.direction.normalized()
	side=signf(d.x) if absf(d.x)>.001 else 1.
	n=d.orthogonal()*side
	at=f.dest
	feet=f.target_feet
	home=f.caster.home
	start=f.effect_contact if f.caster.style not in [2,3] else home+f.cast_tip
	if f.sequence:start=f.sequence.start
	if start.distance_to(home)>830. or start.distance_to(home)<6.:start=f.caster.contact
	if move in [1,18,25,92]:brightness*=.63
	if move in [20,58,61,207]:brightness*=.8
	load_at=-clampf(f.hit-f.caster.takeoff,7.,32.)
	if t<load_at-14.:return
	lamp=0.
	match move:
		25:golden_dragon()
		61:nine_breaks()
		20,58:taiji(move==58)
		26:embroidery()
		60:bixie()
		24:parting()
		28,29:draw_in(move==29)
		92:daybreak()
		18:tusks()
		22:spring()
		19:sun_finger()
		49:paired(f)
		23:atlas()
		57:mountain()
		1:fist()
		197:reverse()
		207,111:lunar(move==111)
	if lamp>f.light:
		f.light=lamp
		f.lamp=light_pos
		f.tint=hue

func shine(p,c,a):
	if a>lamp:
		light_pos=p
		hue=c
		lamp=a*brightness

func beat(a,b,c,e):
	return gate(a,b,c,e,t)

func golden_dragon():
	var u=smoothstep(-36.,-24.,t)
	var climb=smoothstep(-28.,-10.,t)
	var dive=pow(smoothstep(-12.,1.,t),1.5)
	var neck=start.lerp(at,u).lerp(at-Vector2(side*40.,256.),climb).lerp(at,dive)
	var charge=beat(-38.,-27.,-2.,5.)
	# Segmented whiskers whip forward as the head pitches down.
	for j in [-1.,1.]:
		var v=Vector2(j*.93,.37)
		var root=neck+v*41.
		var tip=root+Vector2(j*(201.+89.*climb),-127.+76.*sin(j+t*.18))
		stroke(root,root+Vector2(253.*j,168.-dive*275.),tip,14.,GOLD,charge)
		stroke(tip,tip+Vector2(j*43.,-51.),tip-Vector2(j*68.,24.),6.,RED,charge*.8)
	for i in 14:
		var q=fract01(.026*t+i/14.)
		var p=start.lerp(neck,q)+n*69.*sin(q*TAU-t*.13)*sin(PI*q)
		var axis=Vector2.from_angle(d.angle()+1.16*cos(q*TAU-t*.13))
		var cross_axis=axis.orthogonal()
		stroke(p-axis*52.-cross_axis*41.,p+axis*31.,p-axis*52.+cross_axis*41.,13.,GOLD,sin(q*PI)*charge*.87,7)
	shine(neck,GOLD,charge)
	var release=beat(-2.,2.,8.,27.)
	for i in 18:
		var v=Vector2.from_angle(TAU*i/18.)*Vector2(1.,.43)
		var r=glide((t-i%3)/17.)
		var p=feet+v*(195.+i%4*60.)*r
		stroke(feet+v*48.,p-v*90.,p+Vector2.UP*(r*r*(56.+24.*(i%5))),24.,GOLD,release*.85,7)
	arc(feet,375.*glide(t/18.),-.38,5.9,.45,26.,GOLD,release)
	shards(at,d,t,Color("ff863d"),24,549.,1.62)

func nine_breaks():
	# Successive blade entries define the fan; crossing cuts sever the lattice.
	var prev=Vector2.ZERO
	for i in 9:
		var x=i-4
		var a=side*x*.301
		var root=at-Vector2(sin(a)*423.,cos(a)*272.)
		var q=t+absf(x)*2.31
		var open=gate(-26.,-17.,-10.,1.,q)
		if i:dart(prev,root,7.,ICE,open*.8)
		star(root,Vector2(sin(a),cos(a)),49.,PEARL,open)
		prev=root
		var cut=gate(-6.,-.1,3.,12.,q)
		var v=(at-root).normalized()
		var tip=at+v*glide(q/9.)*277.
		dart(root.lerp(at,smoothstep(-1.,8.,q)),tip,38.-3.*absf(x),ICE,cut)
	for i in 3:
		var axis=d.rotated([.75,-.87,.13][i])
		var q=t-i*2.
		var a=gate(-3.,1.,4.,15.,q)
		var extent=461.-i*53.
		stroke(at-axis*extent*(1.-glide(q/15.)),at+axis.orthogonal()*(130.-i*78.),at+axis*extent*glide((q+3.)/7.),28.,PEARL if i!=2 else GOLD,a)
	shards(at,d,t,ICE,27,437.,2.6)
	shine(at,ICE,beat(-4.,.0,6.,17.))

func taiji(blade):
	var u=smoothstep(-19.,1.,t)
	var push=glide(t/18.)
	var p=start.lerp(at,u)
	var power=beat(-25.,-12.,7.,26.)
	var angle=1.1+u*3.8+push*2.
	if blade:
		# The sword draws a tilted wheel and then cuts across its own centre.
		for i in 3:
			var turn=angle+i*TAU/3.
			var r=(169.+i*45.)*(.46+.54*u)+85.*push
			arc(p,r,turn,3.94,.57,23.-i*5.,ICE if i==1 else PEARL,power,-side*.76)
		var v=d.rotated(-side*.89)
		dart(at-v*395.,at+v*468.*glide((t+4.)/7.),47.,PEARL,beat(-4.,0.,3.,11.))
		shards(at,v,t,ICE,14,408.,.36)
	else:
		# An S seam opens into two separate eddies after transfer of force.
		var r=113.+u*101.+push*91.
		for k in 2:
			var a=angle+k*PI
			var v=Vector2.from_angle(a)*r
			var c=JADE if k==0 else GOLD
			arc(p,r,a,PI,.87,26.,c,power)
			var eye=p+v*Vector2(.5,.435)
			arc(eye,r*.5,a,PI,.87,18.,c,power)
			star(eye,v.normalized(),45.,c,power*.82)
			for j in 3:arc(p,r*(1.1+.082*j),a-.17*j,2.,.87,8.,c,power*.59)
		arc(feet,397.*push,1.6,5.96,.4,21.,JADE,beat(0.,5.,10.,24.))
	shine(p,JADE,power*.88)

func embroidery():
	# Stitch from the hand to each needle eye. Petals open only after entry.
	for j in 9:
		var k=(j*5)%9
		var a=k*TAU/9.+.27
		var q=t+17.-j*1.63
		var u=smoothstep(0.,9.,q)
		var v=Vector2.from_angle(a)
		var p=at+v*78.
		var mid=start.lerp(p,.54)+v*(265.-167.*u)
		var head=start.lerp(mid,u).lerp(mid.lerp(p,u),u)
		var silk=gate(.1,3.,11.,19.,q)
		stroke(start.lerp(head,smoothstep(8.,17.,q)),start.lerp(mid,u),head,6.5,PINK,silk)
		dart(head-d*89.,head+d*21.,8.,PEARL,silk)
		var open=glide((t+3.-k%3*1.7)/17.)
		var tip=p+v*open*(145.+41.*(j%2))
		var glow=gate(-1.,4.,10.,25.,t-j%3)
		for sign0 in [-1.,1.]:
			stroke(p,p.lerp(tip,.65)+v.orthogonal()*sign0*58.*open,tip,13.,PINK if j%2 else RED,glow)
		star(tip,v,32.,GOLD,glow*.72)
	shine(at,PINK,beat(-2.,1.,8.,24.))

func bixie():
	var prior=start
	for i in 5:
		var q=t+16.-i*4.
		var end=at+Vector2(side*(1. if i%2 else -1.)*(220.-i*17.),(i-2.)*91.)
		var a=gate(-1.,2.,4.,11.,q)
		var v=(end-prior).normalized()
		var p=prior.lerp(end,glide(q/5.))
		dart(prior,p,28.,RED,a)
		dart(prior+n*18.,p,8.,PINK,a*.9)
		star(p,v,75.,PINK,a)
		shards(end,v,q-3.,RED,7,157.,.48,float(i))
		prior=end
	var line=Vector2(side,-.76).normalized()
	dart(at-line*391.,at+line*491.,62.,PINK,beat(-1.,1.,5.,13.))

func parting():
	# Two wings fold into one palm, then independent quills lose lift.
	var lift=smoothstep(-24.,-6.,t)
	var fold=glide((t+6.)/10.)
	var spread=beat(-29.,-14.,6.,29.)
	var p=start.lerp(at,.43+.57*fold)+Vector2.UP*(91.*lift*(1.-fold))
	for i in 16:
		var sign0=-1. if i%2 else 1.
		var k=i/2
		var root=p+Vector2(sign0*47.,-34.)
		var v=Vector2(sign0*(344.-k*26.),-181.+k*46.)
		var fall=glide((t-1.-k*.67)/31.)
		var dest=root+v*(.4+.6*lift)*(1.-.79*fold)+Vector2(sign0*179.,214.+k*11.)*fall+d*fall*127.
		var m=root.lerp(dest,.56)+Vector2(0.,-109.+k*6.)*(1.-fold)
		stroke(root.lerp(dest,fall*.7),m,dest,20.,INDIGO if k%2 else Color("db9bff"),spread*.86)
		if fall>0.:dart(dest-v*.17,dest,9.,PEARL,spread*.69)
	shine(p,INDIGO,spread*.86)

func draw_in(ocean):
	var back=home-Vector2(0,219.)
	var delta=t+21.
	var c=JADE if ocean else INDIGO
	var a=beat(-28.,-17.,9.,28.)
	var center=at.lerp(back,smoothstep(-11.,14.,t))
	if ocean:
		for i in 7:
			var q=fract01(delta*.029+i/7.)
			var fan=(-1. if i%2 else 1.)*(1.-q)
			var root=at+n*224.*fan
			var p=root.lerp(back,q)
			var mid=root.lerp(p,.57)+Vector2(0.,(-160.+i*37.)*sin(q*PI))
			stroke(root,mid,p,29.,c if i%2 else ICE,a*sin(PI*q))
			shards(back,-d,t-i*1.2,JADE,4,97.,1.8)
		arc(feet,299.*(1.-smoothstep(-6.,13.,t)),t*.1,5.88,.44,18.,ICE,a)
	else:
		# Logarithmic in-spiral, with the stars visibly consumed at the core.
		for i in 5:
			var angle=i*TAU/5.-t*.088
			var prev=at+Vector2.from_angle(angle)*324.
			for j in 14:
				var u=(j+1.)/14.
				var p=at+Vector2.from_angle(angle-4.*u)*298.*pow(1.-u,1.32)
				stroke(prev,prev.lerp(p,.5),p,16.+u*12.,INDIGO,a*(.56+u*.39),4)
				prev=p
			var z=fract01(i*.33+t*.052)
			star(at+Vector2.from_angle(angle-4.*z)*298.*pow(1.-z,1.32),d,45.,PINK,a)
		for i in 4:
			var q=smoothstep(-10.+i*3.,13.+i*3.,t)
			var root=at+Vector2.from_angle(i*PI*.5+t*.13)*108.*(1.-q)
			var p=root.lerp(back,q)
			stroke(root,root.lerp(p,.5)+n*sin(i*3.4+t*.08)*62.,p,25.,INDIGO if i%2 else PINK,a)
	shine(center,c,a)

func daybreak():
	var u=glide((t+17.)/18.)
	var a=beat(-19.,-9.,5.,22.)
	var center=start.lerp(at,u)
	for j in 9:
		var theta=j*TAU/9.+t*.027
		var v=Vector2.from_angle(theta)
		var r=(135.+37.*sin(j*17.+t*.17))*(.46+u*.54)
		var r2=r*(1.+glide(t/16.))
		var tip=center+v*r2
		stroke(center+v.rotated(-.65)*r*.54,tip+v.orthogonal()*r*.73,tip,31.,RED,a)
		dart(tip-v*75.,tip+v*86.,17.,GOLD,a)
		star(tip,v,48.,GOLD,a*.81)
	arc(center,139.*u,t*.21,6.22,1.,31.,GOLD,a)
	shards(at,d,t,GOLD,25,486.,PI)
	shine(center,GOLD,a*1.1)

func tusks():
	var a=beat(-17.,-8.,5.,21.)
	var u=glide((t+14.)/17.)
	for s in [-1.,1.]:
		var root=at+Vector2(s*89.,-85.)
		var knee=at+Vector2(181.*s,240.)
		var tip=at+Vector2(s*(160.+128.*u),-257.*u)
		stroke(root,knee,tip,47.,GOLD,a)
		stroke(root,knee+Vector2(s*34.,0.),tip,9.,PEARL,a)
		for j in 3:
			var k=t-j*3.
			arc(feet,glide(k/16.)*(317.+j*70.),PI*.5,PI*s,.42,25.,GOLD,gate(-.1,4.,10.,22.,k))
	shards(feet,Vector2.UP,t,GOLD,22,356.,1.49)

func spring():
	var q=glide((t+9.)/10.)
	var p=start.lerp(at,q)
	var a=beat(-17.,-8.,1.,11.)
	for i in 5:
		var u=glide((t+19.-i*1.6)/10.)
		var surge=glide((t+9.-i*1.35)/9.)
		arc(p-d*(i*28.),(155.-97.*u+143.*surge),.1,TAU-.16,.35,14.,JADE,a, n.angle())
	for s in [-1.,1.]:
		var z=smoothstep(-10.,1.,t)
		var front=home.lerp(feet,z)+d*156.*glide(t/10.)
		var tail=home.lerp(front,smoothstep(-2.,11.,t))
		stroke(tail,tail.lerp(front,.55)+n*s*103.*z,front,18.,JADE,beat(-9.,-3.,1.,12.)*.74)
	shards(at,d,t,JADE,24,365.,.9)
	shine(p,JADE,a)

func sun_finger():
	var u=glide((t+7.)/8.)
	var a=beat(-13.,-7.,2.,12.)
	var tip=start.lerp(at,u)+d*181.*glide(t/5.)
	star(start,d,103.,GOLD,beat(-17.,-8.,-3.,1.))
	dart(start,tip,25.,GOLD,a)
	dart(start,tip,7.,PEARL,a)
	for j in 3:
		var q=t+6.-j*2.
		arc(start.lerp(at,.21+j*.28),31.+glide(q/9.)*44.,-.71,6.17,.29,7.,GOLD,gate(0.,2.,6.,11.,q),n.angle())
	star(at,n,122.,GOLD,beat(-1.,1.,4.,12.))
	shards(at,d,t,GOLD,15,383.,.28)
	shine(tip,GOLD,a)

func paired(f):
	for j in 2:
		var v=1. if j==0 else -1.
		var c=PINK if j==0 else ICE
		var source=f.caster.position+f.caster.tip if j==0 else f.caster.position+f.caster.breakdown.other_tip
		if source.distance_to(home)>627. or source.distance_to(home)<118.:source=f.caster.contact
		var q=t+21.-j*5.
		var u=glide(q/19.)
		var a=gate(.0,6.,23.,35.,q)
		for k in 23:
			var z=lerpf(u*smoothstep(15.,27.,q),u,k/22.)
			var p=source.lerp(at,z)+n*v*101.*sin(TAU*z)
			var tangent=at-source+n*v*101.*TAU*cos(TAU*z)
			edge(p,tangent.orthogonal().normalized()*(3.+26.*sin(PI*k/22.)),c,a,k/22.,k>0)
		var axis=d.rotated(v*.79)
		dart(at-axis*218.,at+axis*252.,28.,c,beat(-2.,1.,7.,17.))
		shards(at,axis,t,c,13,334.,.5)

func atlas():
	var a=beat(-28.,-13.,10.,28.)
	var old=start
	for i in 13:
		var angle=TAU*i/13.-1.56
		var v=Vector2.from_angle(angle)
		var q=t+25.-i*1.45
		var gather=glide((t-i*.43)/14.)
		var point=at+v*(228.+61.*sin(i*2.68))*(1.-gather)
		var star0=old.lerp(point,glide(q/4.))
		star(star0,v,48.+i%3*18.,GOLD,a*smoothstep(.0,3.,q))
		dart(old,star0,8.,GOLD,a)
		if q>0.:old=point
	shards(at,d,t-4.,GOLD,29,446.,PI)

func mountain():
	var a=beat(-12.,-4.,5.,19.)
	var v=Vector2(.45*side,.89)
	var top=at-v*474.
	var head=top.lerp(feet,glide((t+11.)/14.))
	dart(top,head,96.,Color("d9845f"),a)
	for j in [-1.,1.]:
		dart(top+n*65.*j,head+n*24.*j,12.,GOLD,a)
	for i in 9:
		var dir=Vector2.from_angle(i*TAU/9.)*Vector2(1.,.5)
		var root=feet
		for k in 4:
			var next=root+dir.rotated(sin(i*9.8+k)*.49)*glide(t/13.)*94.
			dart(root,next,16.-3.*k,GOLD,beat(0.,2.,9.,27.))
			root=next
	shards(feet,Vector2.UP,t,GOLD,25,329.,1.29)

func fist():
	# Silence before a single, blunt break in the air. No magic circle.
	var a=beat(-2.,.1,3.,10.)
	for j in [-1.,1.]:
		stroke(at-d*256.+n*j*209.,at+d*124.+n*j*138.,at+d*124.,48.,PEARL,a)
		for i in 5:
			var q=t-i*.46
			dart(at-d*(210.+13.*i)+n*j*i*29.,at+d*(211.+i*12.)*glide(q/4.),17.,PEARL,a*.78)
	star(at,d,173.,PEARL,a)
	shards(at,d,t,PEARL,34,508.,.87)
	shine(at,PEARL,a*1.13)

func reverse():
	var u=smoothstep(-24.,1.,t)
	var a=beat(-26.,-14.,8.,23.)
	for j in [-1.,1.]:
		var c=GOLD if j>0. else JADE
		var angle=(4.*u-2.*glide(t/13.))*j
		var center=at.lerp(start,.5)+n*j*sin(u*PI)*102.
		var r=maxf(172.,at.distance_to(start)*.49)
		arc(center,r,angle,4.46,.69,29.,c,a,d.angle())
		var v=Vector2(cos(angle),.69*sin(angle)).rotated(d.angle())
		star(center+v*r,d,81.,c,a)
		stroke(center+v*r,center-d*j*r,at+d*r*glide(t/12.),19.,c,a*.85)

func lunar(claw):
	var u=glide((t+18.)/20.)
	var a=beat(-20.,-9.,7.,26.)
	var center=at+Vector2(29.*side,-203.)
	if not claw:
		for i in 4:
			arc(center,152.+i*5.,-1.37-t*.024,4.91,1.,29.-i*6.,ICE if i else PEARL,a)
		for j in 9:
			var v=Vector2.from_angle(PI*j/8.)
			var root=center+v*148.
			stroke(root,root+v*174.,at,14.,INDIGO,gate(-14.,-4.,3.,19.,t+j*.6))
	else:
		# First the claw crosses the intervening space. The five cuts reach
		# the target on the contact beat, then continue down the body.
		u=glide((t+4.)/13.)
		a=beat(-5.,.0,6.,19.)
		for j in 5:
			var root=at+Vector2(side*(j-2)*68.,-335.+absf(j-2)*41.)
			var tip=at+Vector2(side*(j-2)*44.,161.)*u
			stroke(root,root.lerp(tip,.5)+Vector2(side*111.,0.),root.lerp(tip,u),29.,PEARL,a)
			dart(tip,tip-d*72.,18.,ICE,beat(0.,3.,7.,18.))
	shards(at,Vector2.UP,t,ICE,22,271.,PI)
	shine(center,ICE,a*.87)
