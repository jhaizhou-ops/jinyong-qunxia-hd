extends RefCounted
## Named releases. All times are relative to this cell's original DOS contact.
## The same path is sampled in either direction of time, including scrubbing.
const ICE=Color("59cfff")
const SNOW=Color("e6fdff")
const GOLD=Color("ffb433")
const HONEY=Color("ffe58a")
const RED=Color("fe4b32")
const VIOLET=Color("be82ff")
const GREEN=Color("a9e541")
const JADE=Color("52edbb")
const NIGHT=Color("172438")
const PALMS=[0,2,3,4,7,11,12,15,19,90,92]
const COLD=[8,13,16,17,33,44,79]
const VENOM=[5,27,28,76,77,84]
const EDGES=[31,35,36,37,38,39,45,48,51,54,55,59,62,63,64,67,69,82]
const MISSILES=[72,93,94,95,96,97,98,99,100,101,102]
# Repertoire shot numbers for the ten DOS items. Never confuse an item with magic.
const THROWN={96:93,97:94,98:95,99:96,100:97,101:98,102:99,103:100,104:101,105:102}
var active=false
var shock=1.
var flash_gain=1.
var move=-1
var polygons=[]
var s
var f
var t:float
var p:Vector2
var foot:Vector2
var start:Vector2
var d:Vector2
var n:Vector2
var side:float
var span:float
var u:float
var col:Color
var scale:float
var lift:Vector2

func select(fx):
	polygons.clear()
	shock=1.
	flash_gain=1.
	var b=fx.brushwork
	move=THROWN.get(b.item,b.num)
	active=fx.palm==null and (move in PALMS or move in COLD or move in VENOM or move in EDGES or move in MISSILES)

func compose(state,fx):
	s=state
	f=fx
	t=s.dt
	p=s.at
	foot=s.tile
	d=s.d
	n=s.n
	side=s.side
	lift=n if n.y<0. else -n
	start=s.source
	if f.caster.spec.mode=="whip":start=s.hand
	span=maxf(1.,f.hit+f.delay-f.caster.takeoff)
	u=s.unit(1.+t/span)
	scale=1. if s.is_lead else .61
	s.theme="path"+str(move)
	trace()
	s.tint=col
	f.tint=col
	var fade=1.-smoothstep(27.,42.,t)
	var power=smoothstep(-span-9.,-span+2.,t)*fade
	f.dim=maxf(f.dim,.88*power)*scale
	f.light=minf(1.56,maxf(f.light,.39*power))*fade
	s.accent=s.age(-.15,2.,9.,33.)*minf(1.,.65+shock*.45)
	s=null
	f=null

func trace():
	if not s.is_lead:
		echo()
	elif move in COLD:cold()
	elif move in VENOM:venom()
	elif move in EDGES:weapon()
	elif move in MISSILES:missile()
	else:palm()

func feel(color,weight=1.,element=0):
	col=color
	s.reaction=element
	shock=weight*scale
	flash_gain=minf(1.,weight*.71)*scale

func gate(a,b,c,e,clock=null):
	return s.window(a,b,c,e,t if clock==null else clock)

func aura(at,color,gain,r=140.):
	s.illuminate(f,at,color,gain,r)

func image(pack,k,at,sz,w,open,decay,turn=0.,dye=Color.WHITE,z=5,mode=1,flip=0.):
	s.ink(f,pack,k,at,sz,w,z,mode,open,decay,turn,side if flip==0. else flip,dye,.81,.32)

func mote(at,r,c,a):
	if a>.01:f.field(0,at,Vector2.ONE*r,0.,a,c)

func facet(at,tip,width,c,a):
	if a<.015 or width<.24 or tip.distance_squared_to(at)<1.:return
	var h=(tip-at).normalized().orthogonal()*width
	var mid=at.lerp(tip,.36)
	polygons.append([[at,mid+h,tip],Color(c.darkened(.34),a)])
	polygons.append([[at,mid-h,tip],Color(c.lightened(.44),a)])
	polygons.append([[mid-h,mid-h*.71,tip],Color(SNOW,a)])

func paint(canvas):
	# Facets are triangles or convex strips. Index them explicitly so that the
	# tessellator never subtracts two large, almost equal world coordinates.
	if polygons.is_empty():return
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	var indices=PackedInt32Array()
	for pair in polygons:
		var offset=points.size()
		for v in pair[0]:
			points.append(v)
			colors.append(pair[1])
		for i in range(2,pair[0].size()):
			indices.append_array(PackedInt32Array([offset,offset+i-1,offset+i]))
	RenderingServer.canvas_item_add_triangle_array(canvas.get_canvas_item(),indices,points,colors)

func curve(a,b,c,x):
	return a.lerp(b,x).lerp(b.lerp(c,x),x)

# Subdivide a quadratic exactly. The bright front moves along the stroke,
# and its tail follows the same curve instead of shrinking toward the centre.
func stroke(a,b,c,lo,hi,w,alpha,color):
	var x=s.unit(lo)
	var y=s.unit(hi)
	if y-x<.008 or alpha<.008:return
	var first=curve(a,b,c,x)
	var last=curve(a,b,c,y)
	var mid=first+(b-a).lerp(c-b,x)*(y-x)
	f.ribbon(first,mid,last,w,alpha,color)
	if w<11.:return
	var v=(last-first).orthogonal().normalized()
	var depth=v.dot(mid-first)
	var edge=v*signf(depth)*w
	for j in [-1.,1.]:
		f.ribbon(first+edge*j*.44,mid+edge*j*1.61,last+edge*j*.31,2.2,alpha*.64,color)

func lash(a,b,c,time,duration,w,color,delay=9.):
	stroke(a,b,c,(time-delay)/duration,time/duration,w,gate(0.,1.5,duration,duration+delay,time),color)

func ellipse(center,r,angle,sweep,w,a,c,rot=0.):
	if a<.01 or absf(sweep)<.02:return
	var count=ceili(absf(sweep)/1.48)
	for j in count:
		var delta=sweep/count
		var h=angle+delta*j
		var x=(Vector2.from_angle(h)*r).rotated(rot)
		var y=(Vector2.from_angle(h+delta)*r).rotated(rot)
		var m=(Vector2.from_angle(h+delta*.5)*r).rotated(rot)/cos(delta*.5)
		f.ribbon(center+x,center+m,center+y,w,a,c)

func prep(kind=0):
	var clock=t+span
	var power=gate(-10.,-2.,1.,6.,clock)
	if power<.01:return
	var a=f.caster.contact if clock<0. else start
	if f.caster.style in [2,3] and clock<0.:
		a=f.src
		var grip=f.caster.position+f.caster.grip
		f.ribbon(grip,grip.lerp(a,.53),a,8.,power,col)
	if kind==1:
		for j in [-1.,1.]:f.ribbon(a-d*117.+n*j*43.,a-d*52.,a,6.,power,col)
	elif kind==2:
		ellipse(a,Vector2(68.,38.)*(1.16-.6*power),clock*.14,4.8,7.,power*.85,col)
	else:
		f.ribbon(a-n*47.,a+d*23.,a+n*47.,6.,power,col)
	aura(a,col,power*.82,134.)

func echo():
	# Secondary targets retain their own arrival clock. No extra launch from the caster.
	if move==92:
		feel(Color("ff8421"),.91,1)
		s.burn(f,foot,.87,335.,t,Color.WHITE)
		s.spray(f,p,Vector2.UP,GOLD,14,191.,t,1.19)
	elif move in [8,13]:
		feel(ICE,.8,2)
		if move==8:
			spiral_wrap(p,113.,t,ICE,3)
			image("music",2,p,Vector2(307.,216.),gate(-3.,2.,6.,20.),s.growth((t+3.)/7.),smoothstep(4.,20.,t),d.angle())
		else:
			s.rocks(f,1,foot,308.,.88,t)
			s.spray(f,p,Vector2.UP,ICE,9,212.,t-5.)
	elif move in [4,12,19]:
		feel([JADE,VIOLET,GOLD][[4,12,19].find(move)],.56,4 if move==12 else 0)
		lash(p-d*169.,p+n*(64. if move==4 else 0.),p+d*121.,t+3.,6.,13.,col)
		if move==4:ellipse(p,Vector2(112.,57.),t*.19,4.6,9.,gate(-1.,3.,7.,19.),col)
		else:s.spray(f,p,d,col,9,189.,t,.5)
	else:
		feel(GOLD if move==59 else ICE,.76)
		var v=d.rotated({45:side*1.18,48:-side*.74,51:side*2.75,59:side*.31}.get(move,0.))
		var tip=p+v*(s.unit((t+5.)/10.)-.5)*339.
		s.blade(f,tip-v*216.,tip,0,gate(-7.,-2.,2.,11.),6,s.growth((t+7.)/7.),smoothstep(3.,12.,t),col.lightened(.57))
		s.spray(f,p,v,col,10,238.,t,.76)
	aura(p,col,gate(-2.,0.,3.,13.)*.86)

func spiral_wrap(at,r,time,hue,count):
	for j in count:
		var k=time-j*1.6
		var q=s.growth((k+2.)/13.)
		var pos=at+Vector2(0.,(j-(count-1)*.5)*r*.43)
		var a=gate(-2.,2.,10.,28.,k)
		ellipse(pos,Vector2(r*(1.44-q*.62),r*.34),j*1.47+q*2.3,5.8*q,7.-j*.39,a,hue,.17*sin(j*1.6))

func flakes(at,count,time,reach,c,bearing=Vector2.UP):
	for j in count:
		var k=time-j%6*.48
		var v=bearing.rotated(sin(j*6.817)*1.62)
		var a=gate(0.,2.,7.,20.+j%13,k)
		if a<.02:continue
		var pos=at+v*reach*(.38+.64*absf(sin(j*31.)))*s.growth(k/25.)+Vector2(0.,.53*k*k)
		var h=Vector2.from_angle(j*2.1+k*.15)*(3.+j%5*2.9)
		facet(pos-h,pos+h,h.length()*.48,c,a)
		if j%4==0:mote(pos,48.,c,a*.77)


func cold():
	var ice=Color("75e7ff")
	feel(ice,.84,2)
	var a=gate(-2.,1.,6.,25.)
	var opened=s.growth(t/14.)
	var fade=smoothstep(11.,32.,t)
	var wind=gate(-span-1.,-span*.58,.0,12.)
	match move:
		8:
			# Soft palms: the first breath runs ahead of the second, then folds back.
			feel(Color("a1e5ff"),.44,2)
			prep(2)
			for j in [-1.,1.]:
				var v=s.unit((t+span-(j+1.)*3.)/maxf(1.,span-(j+1.)*3.))
				var mid=start.lerp(p,.48)+Vector2(0.,j*156.)
				var tip=curve(start,mid,p,v)
				stroke(start,mid,p,v-.67+s.growth(t/17.),v,19.,wind*.85,col)
				image("music",0,tip,Vector2(377.,148.),wind*.8,v*2.,smoothstep(1.,12.,t),d.angle()+j*(1.-v)*.55,Color(.47,.86,1.5),4,2)
			spiral_wrap(p,169.,t,col,4)
			image("music",2,p+d*opened*52.,Vector2(551.,408.),a*.9,opened*1.5,fade,d.angle())
			for j in 14:
				var k=t-j*.53
				var v=Vector2.from_angle(j*2.4+k*.12)
				var tip=p+v*Vector2(167.,128.)+d*83.*s.growth(k/24.)
				f.ribbon(tip-v.orthogonal()*34.,tip,tip+v.orthogonal()*47.,4.,gate(0.,3.,12.,29.,k),SNOW)
		13:
			# Heavy shock front drives a fault out of the ground, then branches.
			feel(ICE,1.18,2)
			prep(1)
			var lead=start.lerp(p,u)
			image("vista",2,p-Vector2(0.,73.),Vector2(932.,522.),gate(-15.,-1.,6.,28.)*.8,s.growth((t+17.)/17.),smoothstep(5.,27.,t),0.,SNOW,0)
			for j in [-1.,1.]:
				var a0=lead+n*j*67.*u
				image("sacred",1,a0,Vector2.ONE*198.,wind,u*2.,smoothstep(0.,8.,t),side*.8,Color(.24,.79,1.64))
				lash(start,start.lerp(p,.56)+n*j*95.,p+n*j*39.,t+span,span,21.,ICE)
			s.floor_wash(f,2,foot,a,739.,Color.WHITE,t)
			for j in range(-2,3):
				var v=Vector2(j*101.,absf(j)*9.)
				s.rocks(f,1,foot+v,(474.-absf(j)*83.),.91,t-absf(j)*3.1)
			for j in 9:
				var k=t-absf(j-4.)*.89
				var base=foot+Vector2((j-4.)*32.,0.)
				var h=Vector2((j-4.)*37.,-277.-124.*cos(j*1.61))
				facet(base,base+h*s.growth(k/11.),21.,ICE,gate(.0,2.,9.,25.,k)*.89)
			flakes(p,37,t-7.,287.,ice)
		16:
			feel(Color("60b2d3"),.76,2)
			prep(1)
			# An inward, cold palm print. Branches grow away from the pressure point.
			var mark=start.lerp(p,u*u)
			var edge=gate(-span,-span*.42,8.,28.)
			image("sacred",1,mark,Vector2.ONE*(211.+175.*u),edge,u*1.8,smoothstep(6.,26.,t),side*.48,Color(.25,.76,1.64),6)
			for j in [-1.,1.]:
				stroke(start,start.lerp(p,.45)+lift*j*153.,p,u-.55+opened,u,14.,wind,col)
			for j in 6:
				var v=Vector2.from_angle(j*PI/3.+.28+.17*sin(j*8.))
				var length=212.-j%3*36.
				var k=t-.4*j
				var q=s.growth(k/14.)
				var base=p+v*61.*q
				var h=base+v*length*q
				var alpha=gate(0.,3.,12.,29.,k)
				facet(base,h,8.,col,alpha)
				f.ribbon(base,base.lerp(h,.6),h,6.,alpha,SNOW)
				for m in [1.,-1.]:
					for i in [1,2,3]:
						var b=base.lerp(h,i*.2)
						var c=b+v.rotated(m*(.85+.29*sin(i*1.51+j)))*(98.-14.*i)*s.growth((k-i*1.6)/9.)
						facet(b,c,5.,ice,alpha)
						f.ribbon(b,b.lerp(c,.51),c,3.,alpha,SNOW)
				mote(h,39.,ICE,alpha*.71)
				var tip=h+v.rotated(.65)*38.
				f.ribbon(h,tip,tip+v*39.,3.,alpha,ICE)
			f.field(3,p,Vector2(183.,183.),0.,a*.84,col,Color("071532"),4)
			flakes(p,21,t-13.,147.,col,d)
		17:
			feel(Color("70ffbc"),.49,5)
			prep(2)
			for j in 8:
				var v=lift*(j-3.5)
				stroke(start,start.lerp(p,.53)+v*45.,p+v*7.,opened,u,5.,wind,JADE if j%3==1 else SNOW)
			# Silk winds from the ankles to the chest, splits and falls in strips.
			var center=p+Vector2(0.,37.)
			var bloom=gate(-1.,5.,14.,35.)
			image("music",2,center,Vector2(308.,448.),bloom,opened*1.54,fade,.0,Color(.42,1.31,.83))
			for j in 17:
				var k=t-j*.57
				var q=s.growth(k/6.)
				var split=s.growth((k-11.)/12.)
				var y=147.-j*20.+split*(95.+59.*sin(j*7.1))
				var r=(63.+79.*sin((j+.5)*PI/14.))*q
				for m in [-1.,1.]:
					var a0=center+Vector2(m*split*145.,y-28.-55.*cos(j*4.1+m))
					var b=center+Vector2(m*(r+split*88.),y+51.*sin(j*1.7+m))
					var a1=gate(.0,2.,11.,24.,k)
					f.ribbon(a0,b+Vector2(0.,67.),b,6.,a1,JADE if j%3==0 else SNOW)
					f.ribbon(b,b.lerp(a0,.62)+Vector2(0.,33.),a0+Vector2(0.,83.),4.,a1,SNOW)
					if j%3==0:mote(b,51.,JADE,a1)
			f.field(3,center,Vector2(131.,213.),0.,bloom*.61,GREEN,NIGHT)
			flakes(center,29,t-13.,190.,JADE)
		33:
			# Lifting edge throws a comb of ice into the air.
			prep()
			var low=foot-d*109.-Vector2(0.,12.)
			var end=p+Vector2(128.*side,-251.)
			stroke(start,low,p,opened,u*u,27.,wind,col)
			image("thrust",1,low.lerp(p, s.unit(u*u+opened)) + Vector2(0.,-72.*opened),Vector2(256.,510.),gate(-8.,-2.,3.,14.)*.91,s.growth((t+8.)/11.),smoothstep(3.,14.,t),-PI*.5+.37*side,SNOW,5,1,1.)
			lash(low,p+Vector2(91.*side,17.),end,t+4.,9.,38.,SNOW,13.)
			for j in 8:
				var k=t-j*.8
				var v=Vector2((j-2.)*32.*side,-344.+sin(j*1.71)*83.)
				var root=foot+Vector2((j-3.5)*28.,0.)
				var x=s.growth(k/14.)
				var base=root+v*s.growth((k-5.)/15.)
				var tip=root+v*x
				facet(base,tip,16.,ICE,gate(.0,2.,8.,17.,k))
				f.ribbon(base,base.lerp(tip,.4),tip,7.,a,col)
			image("music",2,p+Vector2(71.*side,-132.)*opened,Vector2(361.,509.),a,opened*2.,fade,.35*side)
			flakes(p,29,t-2.,326.,SNOW)
		44:
			# Horizontal point; the narrow ice fracture runs through the target.
			prep(1)
			var v=(p-start).normalized()
			var tip=start.lerp(p,u*u)+v*opened*211.
			var length=minf(371.,start.distance_to(tip)+14.)
			s.blade(f,tip-v*length,tip,0,gate(-span,-1.,4.,13.),6,s.unit(u*2.),smoothstep(2.,14.,t),Color(.63,.92,1.3))
			f.ribbon(tip-v*length,tip-v*length*.37,tip,14.,wind,col)
			lash(start,p,p+v*264.,t+span,span+6.,20.,SNOW,11.)
			image("vista",2,p-Vector2(0.,57.),Vector2(754.,391.),gate(-14.,-2.,2.,27.)*.77,s.growth((t+15.)/15.),smoothstep(1.,27.,t),0.,SNOW,0)
			for j in 15:
				var k=t-j%4
				var h=v.rotated(sin(13.7*j)*.58)
				var end=p+h*(237.+65.*sin(j*1.74))*s.growth(k/13.)
				facet(end-h*98.,end,9.,col,gate(0.,2.,6.,18.,k))
			s.spray(f,p,v,SNOW,31,347.,t,.49)
		79:
			feel(SNOW,1.27,2)
			prep(1)
			var front=start.lerp(p,u*u*u)
			image("vista",2,front,Vector2(658.,463.)*(.55+.45*u),wind,u*2.,smoothstep(-2.,14.,t),0.,SNOW,4)
			for j in 6:
				var k=t+span*.8-j*span*.16
				var place=f.caster.home.lerp(foot,(j+1.)/6.)
				s.rocks(f,1,place,156.+j*39.,.64,k if j==5 else k*1.7)
			for j in [-1.,1.]:
				var q=p+Vector2(j*153.*opened,63.)
				f.field(3,q,Vector2(234.,187.),.2*j,a,SNOW,Color("426184"))
			flakes(p,46,t,297.,SNOW,d)
	aura(p,col,a,258.)


func venom():
	var ready=gate(-span,-span*.48,1.,12.)
	var a=gate(-1.,3.,10.,33.)
	var open=s.growth(t/13.)
	var fade=smoothstep(11.,35.,t)
	match move:
		5:
			# A poisonous palm deposits a seal which spreads through branching veins.
			feel(GREEN,.83,5)
			prep(1)
			var hit=start.lerp(p,u)
			for j in [-1.,1.]:
				var q=hit+n*j*49.*u
				image("sacred",1,q,Vector2.ONE*(134.+126.*u),gate(-span,-1.,6.,15.),u*1.8,smoothstep(5.,15.,t),side*.66,Color(.58,1.28,.28))
				lash(start,start.lerp(q,.6)+n*j*62.,q,t+span,span,12.,JADE)
			for j in 9:
				var v=Vector2.from_angle(j*2.39996)
				var k=t-j%4
				var end=p+v*(169.+74.*sin(j*5.11))
				var elbow=p.lerp(end,.54)+v.orthogonal()*39.
				lash(p,elbow,end,k,9.,6.,GREEN,18.)
				lash(elbow,elbow+v*21.,end-v.orthogonal()*66.,k-5.,7.,3.,JADE,12.)
				mote(end,37.,GREEN,gate(4.,10.,14.,29.,k)*.56)
			image("weather",3,p,Vector2(467.,475.),a*.65,open,fade,.0,Color(.77,.93,.4),4)
		27:
			# Poison travels outward, corrodes the target's channels and drains into the soil.
			feel(Color("dbd843"),.28,5)
			prep(2)
			var q=smoothstep(.4,1.,u)
			for j in [-1.,1.]:
				var b=start.lerp(p,.53)+n*j*139.
				var tip=curve(start,b,p,q)
				image("weather",3,tip,Vector2(286.,261.),ready*.61,u*2.,smoothstep(1.,11.,t),0.,Color(1.,.83,.35))
				stroke(start,b,p,q-.42+open,q,14.,ready,col)
			for j in 12:
				var k=t-j%5
				var axis=Vector2.from_angle(j*TAU/12.)
				var h=p+axis*(168.-s.growth(k/12.)*132.)
				var falling=s.growth((k-7.)/22.)
				var end=h+Vector2(46.*sin(j*8.1)*falling,falling*210.)
				var gain=gate(-9.,-1.,10.,29.,k)
				f.ribbon(h+axis*53.,h+axis.orthogonal()*65.,end,8.,gain,GREEN)
				mote(end,66.,col,gain)
			image("weather",3,foot-Vector2(0.,38.),Vector2(532.,181.),a,open,fade,0.,Color(.81,.73,.33),0)
			f.field(3,p,Vector2(134.,188.),0.,a*.91,GREEN,Color("272100"))
		28:
			# Steal from the foe. Bridges contract toward the caster in displaced orbits.
			feel(VIOLET,.53,4)
			prep(2)
			var center=start.lerp(p,.73)
			image("weather",2,center,Vector2(534.,423.),gate(-29.,-13.,-4.,19.)*.69,s.growth((t+30.)/17.),smoothstep(-3.,19.,t),0.,Color(.79,.52,.84),0)
			for j in 21:
				var v=Vector2.from_angle(j*2.4)
				var a0=p+v*Vector2(228.,182.)
				var b=center+v.orthogonal()*163.
				var k=t+span-(j%7)*2.7
				var flight=maxf(7.,span-(j%7)*2.7)
				var travel=s.unit(k/flight)
				var h=curve(a0,b,start,travel)
				var gain=gate(0.,5.,flight-2.,flight+4.,k)
				stroke(a0,b,start,travel-.29+open,travel,6.,gain,col)
				mote(h,48.+j%4*11.,col,gain)
				facet(h-Vector2(0.,15.),h+Vector2(0.,15.),3.,SNOW,gain)
			var core=gate(-17.,-.5,3.,22.)
			image("spiral",0,start,Vector2.ONE*(268.-131.*open),core,s.growth((t+20.)/13.),fade,0.,Color(.84,.4,1.42),5,0)
			s.spray(f,start,-d,VIOLET,26,193.,t,1.83)
			aura(start,col,core*1.26,227.)
		76:
			feel(Color("c4ea9a"),.36,5)
			# The web flies as one bundle. Radial strands anchor before cross threads grow.
			var v=u*u*u
			var h=start.lerp(p,v)-Vector2(0.,72.*sin(v*PI))
			stroke(start,start.lerp(p,.52)+Vector2.UP*112.,p,v-.43+open,v,8.,ready,col)
			mote(h,101.,GREEN,ready)
			for j in 9:
				var radial=Vector2.from_angle(j*TAU/9.+.15)
				var next=radial.rotated(TAU/9.)
				var k=t-j%3*.53
				var r=242.*s.growth((k+1.)/8.)
				var q=p+radial*r*(1.+.15*sin(j*8.))
				f.ribbon(p,p.lerp(q,.54),q,5.,a,SNOW)
				mote(q,48.,col,a)
				for ring in 4:
					var size=(.25+ring*.18)*s.growth((k-2.-ring*1.2)/7.)*218.
					var first=p+radial*size
					var end=p+next*size
					f.ribbon(first,first.lerp(end,.5).lerp(p,.24),end,4.,a,SNOW)
			image("weather",3,p,Vector2(321.,343.),a*.74,open,fade,0.,Color(.73,.87,.44),4)
		77:
			feel(JADE,.84,5)
			prep()
			var swing=smoothstep(.24,1.,u)
			var b=start.lerp(p,.42)+lift*394.
			var h=curve(start,b,p,swing)
			stroke(start,b,p,open,swing,23.,ready,JADE)
			stroke(start,b+lift*23.,p,open,swing,7.,ready,GREEN)
			image("precious",0,h,Vector2(434.,318.),ready*.94,u*1.7,smoothstep(.0,14.,t),0.,Color(.63,1.17,.84))
			var v=(p-b).normalized()
			lash(p-v*221.,p+v*115.,p+v*186.-lift*124.,t+3.,6.,23.,JADE)
			s.spray(f,p,v,GREEN,36,331.,t,.81)
			image("weather",3,p+v*open*134.,Vector2(344.,209.),a*.7,open,fade,v.angle())
		84:
			feel(Color("c3bc60"),.97,5)
			var q=smoothstep(.58,1.,u)
			var h=start.lerp(p,q)+Vector2(0.,sin(q*PI)*79.)
			image("jade",2,h,Vector2(366.,241.),gate(-9.,-3.,1.,11.)*.79,q*2.,smoothstep(-1.,11.,t),0.,Color(.62,.83,.46))
			for j in [-1.,1.]:
				var end=p+n*j*53.
				var v=d.rotated(-j*.34)
				var tip=h+n*j*53.+v*open*61.
				facet(tip-v*161.,tip,22.,HONEY,gate(-8.,-3.,3.,12.))
				lash(start,start.lerp(end,.57)+n*j*124.,end,t+span*.38,span*.38,14.,col)
				mote(end,89.,GREEN,a)
				s.spray(f,end,d,GREEN,9,133.,t,.64)
			spiral_wrap(p,162.,t,col,3)
	if move!=28:aura(p,col,a,196.)


func palm():
	var release=t+span
	feel(GOLD)
	var a=gate(-1.,1.,6.,19.)
	var q=s.growth(t/11.)
	var fade=smoothstep(6.,23.,t)
	var wind=gate(-span,-span*.42,.0,11.)
	match move:
		0:
			feel(HONEY,.61)
			lash(start,start.lerp(p,.8),p+d*33.,t+span,span+1.,11.,HONEY,4.)
			image("impact",0,p+d*q*27.,Vector2(239.,156.),a,q*2.,fade,d.angle())
			s.spray(f,p,d,col,13,167.,t,.74)
		90:
			feel(Color("f4b180"),.73)
			# High kick lifts into contact. Heel sweeps down on withdrawal.
			var b=start.lerp(p,.57)+Vector2(0.,168.)
			var sweep=smoothstep(.44,1.,u)
			if t< -6.:
				var heel=f.src
				f.ribbon(heel-d*139.+lift*95.,heel-d*64.,heel,18.,wind,col)
			stroke(start,b,p,sweep-.49+q,sweep,21.,wind,HONEY)
			lash(p-Vector2(side*89.,-152.),p,p+Vector2(74.*side,-152.),t+5.,9.,24.,HONEY)
			image("impact",0,p-Vector2(0.,54.*q),Vector2(171.,314.),a,q*1.7,fade)
			s.spray(f,p,Vector2(.27*side,-.96),col,22,256.,t,.88)
		2:
			feel(Color("86cdec"),.89)
			prep(1)
			var top=start.lerp(p,.45)+Vector2(0.,-109.)
			var hit=curve(start,top,p,u*u)
			var v=(p-top).normalized()
			for j in 3:
				var x=s.unit(u*u-j*.093)
				stroke(start,top+n*(j-1)*49.,p,x-.58+q,x,13.-j,wind,col)
			image("music",0,hit,Vector2(429.,172.),wind,u*2.,smoothstep(0.,14.,t),v.angle(),Color(.45,.93,1.14),5,2)
			for j in 3:
				var k=t-j*3.
				var pos=p+v*s.growth(k/14.)*143.
				ellipse(pos,Vector2(143.,46.)*s.growth(k/11.),.24,5.61,8.,gate(0.,3.,6.,17.,k),SNOW,v.angle()+PI*.5)
			s.spray(f,p,v,col,19,216.,t,.82)
		3:
			feel(HONEY,.93)
			prep(1)
			for j in [-1.,1.]:
				lash(start+n*j*45.,start.lerp(p,.59)+n*j*51.,p+n*j*31.,t+span,span,18.,col,7.)
				var v=Vector2(j*.6,-.82)
				s.spray(f,p,v,GOLD,14,247.,t,.76)
			image("sacred",3,foot-Vector2(0.,84.*q),Vector2(542.,341.),gate(-1.,6.,13.,29.),q,smoothstep(12.,32.,t),0.,Color(1.25,.98,.68),0)
			for j in 7:
				var v=Vector2.from_angle(-2.94+j*.456)
				var tip=foot+v*q*249.
				f.ribbon(foot,foot.lerp(tip,.6)+Vector2(0.,-91.),tip,7.,a,col)
		4:
			feel(Color("fbd06d"),.7)
			prep()
			var b=start.lerp(p,.56)+Vector2(0.,168.)
			stroke(start,b,p,q,u,19.,wind,col)
			image("jade",2,curve(start,b,p,u),Vector2(334.,272.),gate(-span,-2.,6.,17.),u*1.57,fade)
			for j in [-1.,1.]:
				lash(p-d*92.,p+lift*j*187.,p+d*134.,t+3.,7.,17.,col)
				s.spray(f,p+n*j*43.,d,col,9,157.,t,.47)
		7:
			feel(Color("ffd073"),.86)
			prep(2)
			var mark=start.lerp(p,u)+d*q*43.
			for j in [-1.,1.]:
				var b=start.lerp(p,.5)+lift*j*173.
				stroke(start,b,p,q,u,19.,wind,HONEY)
				var v=Vector2.from_angle(t*.11+j*PI*.5)
				var r=213.-117.*q
				var k=gate(-span,-2.,7.,23.)
				f.ribbon(mark+v*r,mark+v.orthogonal()*r*1.84,mark-v*r,18.,k,col)
			image("spiral",0,mark,Vector2.ONE*(424.-119.*q),gate(-span,-1.,8.,27.),u,smoothstep(7.,27.,t),0.,Color(1.3,.77,.38),4,0)
			for j in 16:
				var v=Vector2.from_angle(j*2.4)
				var k=t-5.-j%3
				var x=mark+v*239.*s.growth(k/15.)
				f.ribbon(mark,x+v.orthogonal()*76.,x,5.,gate(0.,2.,7.,16.,k),HONEY)
		11:
			feel(Color("ff9544"),1.23)
			prep(1)
			var h=start.lerp(p,u*u)+Vector2(0.,117.*q)
			image("sacred",1,h,Vector2.ONE*(226.+138.*u),gate(-span,-2.,4.,16.),u*1.6,smoothstep(3.,16.,t),side*.63,Color(1.2,.75,.51))
			lash(start,start.lerp(p,.5),p,t+span,span,29.,col)
			s.rocks(f,0,foot,491.,.92,t-3.)
			for j in [-1.,1.]:
				lash(p,foot,foot+Vector2(j*253.,0.),t,10.,21.,GOLD)
			s.spray(f,p,Vector2.DOWN,HONEY,28,219.,t,.97)
		15:
			# Six bright palm changes unfold fanwise. Each carries its own short sun.
			feel(Color("ff9e42"),.94,1)
			prep(2)
			for j in 6:
				var handed=1. if j%2==0 else -1.
				var k=release-j*1.69
				var length=maxf(3.,span-j*1.69)+j*1.23
				var x=s.unit(k/length)
				var b=start.lerp(p,.54)+lift*handed*(308.-j*49.)
				var h=curve(start,b,p,x)+d*92.*s.growth((k-length)/10.)
				var amp=gate(0.,3.,length,length+9.,k)
				stroke(start,b,p,x-.43+s.growth((k-length)/11.),x,14.,amp,GOLD)
				image("sacred",2,h,Vector2.ONE*(146.-8.*j),amp,x*2.,smoothstep(length,length+8.,k))
				var v=Vector2.from_angle(PI*j/3.-1.38)
				var point=p+v*179.*s.growth((k-length)/11.)
				image("sacred",1,point,Vector2.ONE*(152.-j*7.),gate(0.,3.,8.,17.,k-length),s.growth((k-length)/5.),smoothstep(6.,18.,k-length),v.angle()+PI*.5,Color(1.51,.74,.37))
				s.spray(f,p,v,GOLD,7,264.,k-length,.36)
		92:
			# Heat wells up from the centre. Multiple cells ignite on their own clocks.
			feel(Color("ff7d32"),1.25,1)
			prep(2)
			var axis=f.caster.home+Vector2.UP*177.
			for j in 9:
				var v0=Vector2.from_angle(j*TAU/9.-PI*.5)
				var at=axis+v0*Vector2(232.,204.)*(1.-smoothstep(.32,.89,u))
				var fade0=gate(-span-6.,-span+3.,-span*.52,-span*.09)
				image("sacred",2,at,Vector2.ONE*128.,fade0,s.growth((release+6.)/8.),smoothstep(.41,.88,u),0.,Color.WHITE,4)
				f.ribbon(at+v0*74.,at,axis,5.,fade0,GOLD)
			var v0=smoothstep(.55,1.,u)
			var sun=axis.lerp(p,v0)
			image("sacred",2,sun,Vector2.ONE*(287.+q*229.),gate(-span*.67,-3.,4.,18.),v0*1.75,fade)
			s.floor_wash(f,1,foot,a,815.,Color.WHITE,t)
			s.burn(f,foot,1.,584.,t,Color.WHITE)
			for j in 12:
				var ray=Vector2.from_angle(j*TAU/12.)
				lash(p,p+ray.rotated(.32)*176.,p+ray*339.,t-j%4,8.,12.,GOLD)
		12,19:
			var sun=move==19
			feel(GOLD if sun else VIOLET,.67 if sun else .33,1 if sun else 4)
			prep(2 if not sun else 1)
			var v=(p-start).normalized()
			var tip=start.lerp(p,u)+v*q*(246. if sun else 31.)
			var edge=gate(-span-2.,-1.,3.,12.)
			s.blade(f,tip-v*298.,tip,3,edge,6,u*2.,smoothstep(3.,13.,t),col)
			if sun:
				image("sacred",2,start,Vector2.ONE*187.,gate(-14.,-6.,1.,9.),s.growth((t+15.)/9.),smoothstep(-1.,10.,t))
				f.ribbon(start.lerp(tip,q),start.lerp(tip,.69+.31*q),tip,21.,edge,GOLD)
				for j in 3:
					var x=t-j*2.
					var at=p+v*122.*s.growth(x/12.)
					ellipse(at,Vector2(29.,129.-j*18.)*s.growth(x/7.),0.,TAU,5.,gate(0.,2.,5.,14.,x),HONEY,v.angle())
				s.spray(f,p,v,HONEY,27,324.,t,.35)
				for j in [-1.,1.]:
					f.ribbon(p,p+n*j*81.,p+n*j*189.*q,7.,a,SNOW)
			else:
				for j in [-1.,1.]:stroke(start,start.lerp(p,.4)+n*j*104.,p,q,u,8.,wind,VIOLET)
				image("weather",2,p,Vector2(215.,339.),a*.86,q,fade)
				for j in 7:
					var v0=Vector2.from_angle(j*TAU/7.)
					lash(p+v0*196.,p+v0*83.+v0.orthogonal()*91.,p,t-1.,9.,9.,col)
	aura(p,col,a*1.12,193.)


# Sweep a sharpened, two-sided band along an actual blade path. Different
# curvature on the inner and outer edges keeps the blade broad at the belly.
func sweep(a,b,c,clock,duration,width,hue,tail=12.):
	var lo=s.unit((clock-tail)/duration)
	var hi=s.unit(clock/duration)
	var w=gate(0.,1.7,duration,duration+tail,clock)
	if hi-lo<.02 or w<.01:return
	stroke(a,b,c,lo,hi,width,w,hue)
	var normal=(c-a).normalized().orthogonal()
	if normal.dot(b-a)<0.:normal=-normal
	for j in 4:
		var extra=normal*(j-1.5)*width*.45
		stroke(a+extra*.14,b+extra*2.4,c+extra*.39,lo,hi,4.-j*.44,w*.75,hue)
	var tip=curve(a,b,c,hi)
	mote(tip,width*4.2,hue,w)

func pierce(a,b,clock,duration,size,hue,kind=0):
	var v=(b-a).normalized()
	var q=s.unit(clock/duration)
	var point=a.lerp(b,q*q)+v*151.*s.growth((clock-duration)/7.)
	var w=gate(0.,duration*.63,duration+1.,duration+12.,clock)
	if w<.01:return
	# Unsheathe only as much blade as the travelling front has already cleared.
	var length=minf(size,a.distance_to(point)+12.)
	s.blade(f,point-v*length,point,kind,w,5,q*1.83,smoothstep(duration+2.,duration+12.,clock),hue.lightened(.41))
	f.ribbon(point-v*length,point-v*length*.43,point,14.,w,hue)
	mote(point,137.,hue,w)

func weapon():
	feel(GOLD)
	var wind=gate(-span,-span*.57,.0,13.)
	var a=gate(-2.,2.,8.,25.)
	var q=s.growth(t/12.)
	var fade=smoothstep(7.,26.,t)
	var right=Vector2(side,0.)
	var up=Vector2.UP
	var low=foot+up*58.
	var v=(p-start).normalized()
	var release=t+span
	match move:
		31:
			# Broken low feint before the sword turns upwards.
			feel(Color("c4a1e9"),.63)
			prep()
			var b=low-d*153.
			lash(start,b+up*39.,b,release,span*.53,11.,col)
			sweep(b,low+right*154.,p+up*155.,t+6.,9.,21.,col)
			pierce(b,p,t+6.,6.,261.,col)
			s.spray(f,p,up+right*.32,col,17,211.,t,.49)
		35:
			# The low cut at the root of the mountain sends a shear through the earth.
			feel(Color("ffb352"),1.07)
			prep()
			image("scroll",1,p+up*53.,Vector2(722.,416.),gate(-13.,-1.,5.,22.)*.8,u,fade,0.,Color("f7d5a1"),0)
			var line=low+up*62.
			sweep(start,line+up*14.,line+right*254.,release,span+3.,31.,col)
			for j in range(-2,3):
				var k=t-j*1.51
				var pos=foot+right*91.*j
				if j%2==0:s.rocks(f,0,pos,241.-21.*absf(j),.92,k)
				lash(pos,pos+up*124.,pos+up*207.+right*59.,k,7.,9.,col)
			flakes(line,19,t,161.,Color("c88c4c"),right)
		36:
			feel(JADE,.6)
			prep()
			# A glancing note becomes two delayed, thinner resonance curves.
			image("vista",0,p+up*82.,Vector2(743.,417.),gate(-16.,-4.,5.,29.)*.79,u*1.76,fade,0.,Color("9ffade"),0)
			for j in 3:
				var k=t-j*3.7
				var offset=up*(j-1)*63.
				sweep(start,p+offset+up*(114.-j*96.),p+right*(278.-j*34.)+offset,k+span,span+4.,19.-j*3.,col,10.)
				image("music",0,p+offset+right*s.growth(k/13.)*101.,Vector2(429.,106.),gate(-3.,1.,5.,19.,k),s.growth((k+4.)/8.),smoothstep(4.,19.,k),-.16*side,JADE,4,2)
				s.spray(f,p+offset,right,JADE,8,177.,k,.39)
		37:
			feel(Color("ffe79c"),.99)
			prep()
			# One high, oblique chop splits into two curling edges.
			var b=p+up*288.-right*137.
			lash(start,start.lerp(b,.43)+up*52.,b,release,span*.55,14.,GOLD)
			sweep(b,p+right*145.,foot+right*103.,t+6.,10.,37.,GOLD)
			image("thrust",0,p+right*79.*q,Vector2(361.,539.),gate(-9.,-2.,4.,18.),s.growth((t+9.)/11.),smoothstep(3.,18.,t),.81*side,Color.WHITE)
			for j in [-1.,1.]:
				lash(p,p+right*j*167.,p+right*j*212.+up*123.,t,8.,13.,col)
			s.spray(f,p,Vector2(.53*side,.85),col,28,287.,t,.57)
		38:
			feel(Color("8dc1ff"),1.,2)
			prep(1)
			pierce(start,p,release,span,476.,col)
			for j in [-1.,1.]:
				var edge=lift*j
				lash(start+edge*76.,p-d*137.+edge*112.,p+d*161.+edge*21.,release,span+3.,15.,ICE)
				var pos=p+edge*(123.-91.*q)
				image("music",2,pos,Vector2(421.,165.),gate(-7.,-2.,5.,19.),s.growth((t+8.)/10.),fade,d.angle(),Color(.59,.78,1.24))
				s.spray(f,p,edge,col,15,219.,t,.44)
		39:
			feel(Color("66e5d2"),.71)
			prep(1)
			# Successive points follow one line. Three different depths, a single damage event.
			for j in 3:
				var edge=lift*(1.-j)*49.
				pierce(start+edge*.29,p+edge,release-j*3.3,span,336.-j*37.,col)
				var k=t-j*3.3
				s.spray(f,p+edge,d,SNOW,11,267.,k,.25)
				ellipse(p+edge+d*62.*s.growth(k/10.),Vector2(33.,127.)*s.growth((k+2.)/7.),.1,5.7,6.,gate(-1.,2.,5.,13.,k),JADE,d.angle())
		45:
			feel(Color("f9c276"),.89)
			prep()
			lash(start,p+lift*166.,p,release,span,17.,col)
			# Six changes of slope, three pressure marks to a turn.
			for j in 6:
				var k=t+4.-j*2.41
				var sign1=1. if j%2==0 else -1.
				var at=p+up*(181.-j*67.)
				var r=right*(161.+17.*j)*sign1
				sweep(at-r,at+up*38.,at+r-up*41.,k,6.,17.,col,8.)
				var tip=at+r*(s.growth(k/7.)*2.-1.)
				s.blade(f,tip-r,tip,0,gate(0.,2.,6.,14.,k),5,s.growth(k/4.),smoothstep(6.,14.,k),HONEY)
				for m in 3:
					var x=at+r*(m-1)*.76
					lash(x-up*47.,x,x+up*55.+right*sign1*53.,k-m*1.6,4.,11.,HONEY,7.)
				s.spray(f,at,r.normalized(),GOLD,9,199.,k-3.,.68)
		48:
			feel(Color("90ffc1"),.83)
			prep(1)
			image("scroll",1,p+up*112.,Vector2(861.,467.),gate(-18.,-5.,7.,30.)*.96,u*1.7,fade,0.,Color("c4e8c6"),0)
			for j in [0,1,-1]:
				var edge=right*j*153.
				var k=t-absf(j)*4.-j
				var tip=p+edge+up*(243.-absf(j)*113.)
				lash(start,p+edge*.54,p+edge*.6,k+span,span,13.,col)
				var base=foot+edge*.71
				var sword=base.lerp(tip,s.growth((k+3.)/11.))
				var w=gate(-3.,2.,7.,19.,k)
				s.blade(f,base,sword,0,w,6,s.growth((k+3.)/9.),smoothstep(7.,19.,k),Color(.64,1.26,.83))
				f.ribbon(base,base.lerp(sword,.52),sword,14.,w,col)
				mote(sword,99.,JADE,w)
				s.spray(f,p+edge,up,col,13,227.,k,.32)
		51:
			feel(Color("a1a5ff"),.83)
			prep()
			# Incoming edge glances off a displaced pivot and returns from behind.
			var pivot=p-n*122.
			sweep(start,start.lerp(pivot,.71),pivot,release,span*.62,17.,col)
			var far=p+d*151.+n*97.
			sweep(pivot,p+d*336.-n*166.,far,t+6.,7.,21.,VIOLET)
			pierce(far,p,t+1.,4.,258.,col)
			for entry in s.cells:
				if not entry[2]:continue
				var back=entry[0]-Vector2(0.,217.)
				var delay=entry[1]-f.delay
				var clock=t-delay+12.
				lash(p,p.lerp(back,.61)+(back-p).orthogonal()*.17,back,clock,12.,14.,VIOLET,10.)
			for j in 5:
				var theta=j*TAU/5.+.66
				var k=t-j*1.39
				var x=Vector2.from_angle(theta)
				var at=p+x*251.*s.growth((k+2.)/10.)
				lash(p,p+x.rotated(.71)*137.,p+x*255.,k+2.,9.,13.,VIOLET,10.)
				s.blade(f,at-x*205.,at,0,gate(-2.,3.,7.,16.,k),5,s.growth((k+2.)/8.),smoothstep(6.,16.,k),Color(.82,.68,1.48))
				mote(at,85.,VIOLET,gate(-2.,3.,6.,16.,k))
		54:
			feel(Color("ffd454"),.92)
			prep()
			var b=start.lerp(p,.5)-lift*102.
			image("jade",2,p+up*42.,Vector2(501.,396.),gate(-13.,-3.,5.,22.),u,fade)
			sweep(start,b+lift*297.,b,release,span*.53,17.,col)
			sweep(b,b-lift*122.,p,t+span*.51,span*.51,24.,GOLD)
			for j in [-1.,1.]:
				var tip=p+d*q*129.+n*j*54.
				pierce(b,tip,t+3.,4.,203.,GOLD)
				s.spray(f,p,d.rotated(j*.51),GOLD,13,233.,t,.31)
		55:
			feel(SNOW,.72)
			prep(1)
			# Short parry, a restrained pause, then the point threads the opening.
			var stop=start.lerp(p,.31)
			var high=stop+lift*minf(61.,start.distance_to(p)*.24)
			sweep(start,stop-lift*137.,high,release,span*.54,19.,ICE)
			s.spray(f,stop,-v,HONEY,13,162.,t+span*.55,.94)
			pierce(high,p,t+5.,5.,287.,SNOW)
			lash(high,high.lerp(p,.52),p,t+5.,5.,14.,col)
			s.spray(f,p,(p-high).normalized(),ICE,26,271.,t,.31)
			for j in [-1.,1.]:
				lash(p,p-d*111.,p-d*117.+lift*j*179.,t,7.,10.,ICE)
		59:
			feel(HONEY,.89)
			prep()
			var a0=p-right*201.+up*93.
			sweep(start,a0,p+right*242.,release,span+3.,23.,col)
			image("sacred",3,foot+up*94.,Vector2(482.,282.),gate(-2.,8.,14.,31.),q,fade,0.,HONEY,0)
			for j in 5:
				var edge=Vector2.from_angle(-2.84+j*.64)
				var k=t-absf(j-2.)*1.7
				var tip=foot+edge*302.*s.growth((k+1.)/12.)
				s.blade(f,foot,tip,0,gate(0.,5.,10.,23.,k),5,s.growth(k/7.),smoothstep(8.,24.,k),HONEY)
				mote(tip,74.,col,gate(0.,4.,8.,21.,k))
		62:
			feel(Color("ffc253"),.87)
			prep()
			sweep(start,p+up*301.,foot+right*79.,release,span+4.,33.,col)
			var edge=Vector2(.32*side,.95)
			var tip=p+edge*(s.growth((t+5.)/12.)*380.-139.)
			s.blade(f,tip-edge*302.,tip,2,gate(-6.,-1.,4.,14.),6,s.growth((t+6.)/7.),smoothstep(3.,14.,t))
			f.ribbon(tip-edge*383.,tip-edge*199.+right*53.,tip,27.,a,col)
			s.rocks(f,0,foot,272.,.8,t-3.)
			s.spray(f,low,right,col,18,212.,t-2.,.61)
		63:
			feel(Color("ff3633"),.9,6)
			prep()
			var b=p+right*147.+up*35.
			sweep(start,p-d*97.,b,release,span+1.,28.,RED)
			sweep(b,p+right*99.-up*198.,p-right*127.-up*57.,t,8.,31.,RED,15.)
			image("thrust",2,p+up*27.,Vector2(423.,525.),gate(-7.,-2.,4.,17.),u,fade,.09*side,Color(1.,.36,.21))
			image("xieyi",2,p+right*104.*q,Vector2(482.,218.),a,q,fade,-.13*side,RED)
			for j in 19:
				var k=t-j%6
				var v0=right.rotated(sin(j*7.2)*.73)
				var h=p+v0*(117.+164.*absf(cos(j*5.)))*s.growth(k/17.)+Vector2(0.,k*k*.55)
				facet(h-v0*34.,h,5.,RED,gate(0.,2.,8.,19.,k))
		64:
			feel(Color("ffda77"),.79)
			prep()
			image("weather",1,start.lerp(p,u)+right*q*48.,Vector2(467.,544.),gate(-17.,-6.,6.,24.)*.76,u*2.,fade,0.,Color(.91,.89,.65),4)
			for j in 5:
				var k=t+span-j*4.
				var h=p+up*(j-2)*67.
				var a0=h-right*206.
				var end=h+right*242.
				sweep(start if j==0 else a0,h+Vector2(0.,157.-j*64.),end,k,10.,21.-j,col,10.)
				s.spray(f,h,right,HONEY,7,243.,k-8.,.46)
		67:
			feel(Color("a4e4ff"),.95)
			prep()
			var pivot=p-d*131.+lift*97.
			sweep(start,pivot-lift*213.,pivot,release,span*.56,13.,col)
			sweep(pivot,p+lift*111.,p+right*233.-up*61.,t+8.,11.,29.,HONEY)
			sweep(p+right*208.,p-lift*119.,p-right*173.+up*124.,t+1.,9.,17.,ICE)
			image("music",2,p-d*q*63.,Vector2(667.,269.),gate(-9.,0.,8.,26.),s.growth((t+9.)/10.),fade,-.27*side)
			flakes(p,31,t,253.,SNOW,-right)
		69,82:
			var hook=move==69
			feel(Color("ff5f42") if hook else HONEY,.81 if hook else 1.04)
			prep()
			for j in [-1.,1.]:
				var outer=p+lift*j*167.+d*113.
				if hook:
					sweep(start,p+lift*j*322.,outer,release,span*.83,16.,RED)
					sweep(outer,outer+d*65.-lift*j*189.,p-d*114.,t+4.,8.,22.,RED)
					image("thrust",2,p+lift*j*77.-d*83.*q,Vector2(179.,302.),a,q*2.,fade,d.angle()+PI+j*.54,Color.WHITE,5,1,1.)
					s.spray(f,p,-d,RED,11,197.,t,.71)
				else:
					var hinge=start.lerp(p,u)-d*111.
					var axis=d.rotated(j*(.81-1.34*smoothstep(-6.,3.,t)))
					var show=gate(-12.,-4.,4.,16.)
					facet(hinge,hinge+axis*341.,24.,Color("bbcbd6"),show)
					f.ribbon(hinge,hinge+axis*189.,hinge+axis*341.,7.,show,SNOW)
					image("impact",0,p,Vector2(212.,167.),a*.57,q,fade)
					lash(outer,p,p-lift*j*117.,t+3.,5.,17.,GOLD)
					s.spray(f,p,lift*j,GOLD,16,237.,t,.58)
	aura(p,col,a,206.)



func missile():
	var a=gate(-1.,1.,7.,21.)
	var release=t+span
	var open=s.growth(t/12.)
	var fade=smoothstep(5.,22.,t)
	var axis=(p-start).normalized()
	var h=start.lerp(p,u)
	var air=gate(-span,-span*.64,-.5,3.)
	var spin=release*.46
	match move:
		93:
			# Stone thrown close to the ground. The pieces drop with gravity.
			feel(Color("ffc784"),.97)
			var b=start.lerp(p,.5)+Vector2.UP*146.
			var tip=curve(start,b,p,u)
			stroke(start,b,p,u-.41+open,u,12.,air,col)
			facet(tip-d*26.,tip+d*29.,23.,Color("9b7859"),air)
			s.rocks(f,0,foot,273.,.74,t-4.)
			image("impact",0,p,Vector2(274.,203.),a*.76,open*2.,fade,d.angle())
			flakes(p,24,t,185.,Color("bc9269"),(p-b).normalized())
		94:
			feel(HONEY,.59)
			var tip=h+lift*114.*sin(u*PI)
			stroke(start,start.lerp(p,.5)+lift*231.,p,u-.57+open,u,7.,air,GOLD)
			var rad=Vector2(36.,15.+17.*absf(cos(spin)))
			ellipse(tip,rad,spin,TAU,12.,air,GOLD,d.angle())
			mote(tip,109.,col,air)
			# Three ripples trace the edge deflecting back out, edge first.
			for j in 3:
				var k=t-j*2.9
				var q=s.growth(k/14.)
				ellipse(p,Vector2(204.,126.)*q,.3*j,TAU,8.,gate(0.,2.,6.,17.,k),GOLD,-side*.62)
			image("spiral",0,p,Vector2(362.,241.),a*.68,open,fade,-side*.62,HONEY,4,0)
			var end=p+lift*178.-d*173.
			lash(p,p+lift*207.,end,t,9.,12.,GOLD)
			s.spray(f,p,lift,HONEY,15,232.,t,.49)
		95:
			feel(Color("bedbff"),.78)
			prep(1)
			var tip=h+axis*53.*open
			s.blade(f,tip-axis*225.,tip,2,gate(-span,-span*.69,6.,16.),6,u*2.,smoothstep(4.,17.,t),SNOW)
			stroke(start,h.lerp(start,.49),tip,open,.99,12.,gate(-span,-1.,2.,11.),ICE)
			for j in [-1.,1.]:
				lash(p,p+axis*81.,p+axis*214.+n*j*76.,t,5.,11.,col)
			s.spray(f,p,axis,HONEY,23,249.,t,.42)
		96:
			feel(Color("ffc159"),.49)
			var b=start.lerp(p,.48)+Vector2.UP*211.
			var tip=curve(start,b,p,u)
			mote(tip,93.,col,air)
			facet(tip-n*19.,tip+n*19.,21.,Color("ba6f29"),air)
			stroke(start,b,p,u-.48+open,u,8.,air,GOLD)
			image("sacred",3,p,Vector2(361.,279.),a,s.growth((t+1.)/8.),fade,0.,Color(1.35,.97,.66))
			for j in 8:
				var v=Vector2.from_angle(TAU*j/8.)
				var end=p+v*(151.+21.*(j%2))
				lash(p,p+v.rotated(.47)*179.,end,t,9.,8.,HONEY)
				mote(end,65.,col,gate(5.,9.,10.,22.))
		97:
			feel(Color("ffe343"),.76)
			var mid=start.lerp(p,.51)
			var b1=start.lerp(mid,.46)-lift*118.
			var b2=mid.lerp(p,.47)+lift*135.
			var x=s.unit(u*2.)
			var y=s.unit(u*2.-1.)
			var tip=curve(start,b1,mid,x) if u<.5 else curve(mid,b2,p,y)
			var v=(b1-start).lerp(mid-b1,x).normalized() if u<.5 else (b2-mid).lerp(p-b2,y).normalized()
			stroke(start,b1,mid,u*2.-1.17+open,x,12.,air,col)
			stroke(mid,b2,p,y-1.14+open,y,14.,gate(-span*.5,-1.,1.,10.),GOLD)
			s.blade(f,tip-v*164.,tip,3,gate(-span,-4.,3.,11.),6,u*2.,smoothstep(1.,11.,t),GOLD,2.1)
			for j in [-1.,1.]:
				var dest=p+v.rotated(j*.49)*213.
				lash(p,p+v*147.,dest,t,7.,17.,GOLD)
				facet(dest-v*114.,dest,11.,GOLD,gate(3.,7.,9.,16.))
			s.spray(f,p,v,col,18,218.,t,.8)
		72,98:
			var bomb=move==98
			feel(Color("ff8b28") if bomb else Color("fc3932"),1.26 if bomb else .75,1)
			var b=start.lerp(p,.47)+Vector2.UP*(283. if bomb else 49.)
			var tip=curve(start,b,p,u)
			stroke(start,b,p,u-.38+open,u,11.,air,col)
			f.field(1,tip,Vector2.ONE*53.,0.,air,col,NIGHT)
			if bomb:
				s.spray(f,tip,-d,GOLD,8,106.,release,.63)
				s.burn(f,foot,.96,532.,t,Color.WHITE)
				s.floor_wash(f,1,foot,a,631.,Color.WHITE,t)
				flakes(p,28,t,317.,Color("af733b"))
				for j in 6:
					var v=Vector2.from_angle(TAU*j/6.+.42)
					var at=p+v*216.*open
					f.field(3,at,Vector2(124.,118.),.0,gate(2.,9.,14.,29.)*.75,GOLD,Color("37261f"),0)
			else:
				# Delayed internal heat: two distinct beats centred at chest height.
				for j in 2:
					var k=t-j*8.
					var size=217.+j*143.
					image("impact",j,p,Vector2.ONE*size,gate(-1.,3.,5.,13.,k),s.growth((k+1.)/6.),smoothstep(4.,13.,k),0.,Color(1.42,.42,.33))
					for i in 5:
						var v=Vector2.from_angle(i*TAU/5.+j*.64)
						lash(p+v*156.,p+v.rotated(.77)*129.,p,k+4.,6.,11.,RED)
					s.spray(f,p,Vector2.UP,RED,13,143.+92.*j,k,2.53)
		99:
			feel(GREEN,.56,5)
			for j in range(-2,3):
				var v=Vector2(j*88.*side,34.*absf(j))
				var tip=h+v*u+Vector2.UP*(133.+j*22.)*sin(u*PI)
				var k=t-absf(j)
				var at=tip+Vector2(0.,(177.-v.y+49.*sin(j*2.71+.38))*smoothstep(1.,12.,k))
				var w=gate(-span,-span*.54,9.,23.,k)
				for i in 4:
					var spike=Vector2.from_angle(i*PI*.5+spin*(1.-open)+.73)
					facet(at-spike*6.,at+spike*48.,8.,Color("c6ec73"),w)
				mote(at,60.,GREEN,w)
				image("weather",3,at,Vector2(143.,118.+41.*cos(j*5.2)),gate(-1.,4.,12.,27.,k)*.57,s.growth(k/9.),smoothstep(10.,28.,k))
				if j%2==0:stroke(start,start.lerp(at,.51)+Vector2.UP*258.,at,u-.37,u,5.,air,GREEN)
		100:
			feel(Color("ffc24b"),.42,5)
			# A fan of needles folds back to different points in three waves.
			prep(2)
			for j in 13:
				var x=j-6.
				var k=release+j%3*(-2.8)
				var q=s.unit(k/span)
				var end=p+n*19.*x+d*54.*sin(j*8.19)
				var b=start.lerp(end,.53)+lift*x*62.
				var tip=curve(start,b,end,q)
				var v=(b-start).lerp(end-b,q).normalized()
				var w=gate(0.,4.,span+1.,span+8.,k)
				stroke(start,b,end,q-.31+s.growth((k-span)/7.),q,4.,w,HONEY)
				s.blade(f,tip-v*103.,tip,3,w,6,q*2.,smoothstep(span+1.,span+8.,k),GOLD)
				var after=k-span
				mote(end,56.,GOLD,gate(0.,1.,2.,8.,after)*.59)
				s.spray(f,end,v,GOLD,4,132.+j*10.,after,.62)
				var recoil=end+v.rotated(sin(j*5.31)*1.42)*s.growth(after/14.)*158.
				facet(recoil-v*23.,recoil,4.,HONEY,gate(0.,2.,8.,19.,after))
		101:
			feel(ICE,.63,2)
			prep(1)
			var tip=start.lerp(p,u*u)+axis*57.*open
			s.blade(f,tip-axis*217.,tip,3,gate(-span,-6.,3.,12.),6,u*2.,smoothstep(4.,13.,t),SNOW,1.38)
			f.ribbon(start.lerp(tip,open),start.lerp(tip,.76+.24*open),tip,10.,gate(-span,-span*.5,2.,11.),ICE)
			# Ice grows from the pinhole, then shatters along the needle's axis.
			image("music",2,p+axis*79.*open,Vector2(334.,169.),a*.82,open,fade,axis.angle(),Color(.63,.94,1.3))
			for j in 13:
				var v=axis.rotated(sin(j*5.43)*1.93)
				var k=t-j%4
				var r=(113.+103.*absf(cos(j*1.77)))*s.growth(k/12.)
				var x=p+v*s.growth((k-9.)/13.)*139.
				facet(x,x+v*r,11.+6.*sin(j*4.),ICE,gate(0.,3.,11.,21.,k))
				f.ribbon(x,x+v*r*.6,x+v*r,4.,a,SNOW)
			flakes(p,23,t-10.,201.,SNOW,axis)
		102:
			feel(Color("d12b58"),.58,6)
			prep(1)
			var b=start.lerp(p,.55)-lift*113.
			var tip=curve(start,b,p,u*u)
			var v=(b-start).lerp(p-b,u*u).normalized()
			stroke(start,b,p,u*u-.41+open,u*u,9.,gate(-span,-span*.5,2.,11.),RED)
			s.blade(f,tip-v*174.,tip,3,gate(-span,-6.,4.,12.),6,u*1.6,smoothstep(2.,13.,t),Color(1.3,.12,.32),1.43)
			image("weather",2,p,Vector2(339.,394.),a*.89,open,fade,.0,Color(.8,.14,.34))
			image("xieyi",2,p+v*65.*open,Vector2(438.,226.),a*.94,open,fade,v.angle(),RED)
			for j in 12:
				var k=t-j%5
				var ray=Vector2.from_angle(j*2.4)
				var h0=p+ray*(121.+sin(j*7.9)*84.)
				lash(p,p.lerp(h0,.54)+ray.orthogonal()*55.,h0,k,9.,6.,col)
				facet(h0,h0+Vector2(0.,51.*open),4.,RED,gate(6.,11.,16.,26.,k))
	aura(p,col,a*.92,179.)
