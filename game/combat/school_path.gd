extends "res://combat/force_path.gd"
## Explicitly selected variations. Other moves retain their existing timing and imagery.
const HAND=[1,6,9,18,22,23,30]
const EDGE=[34,40,46,47,49,52,53,58,60,65]
const TOOL=[70,71,75,78,81,86,88]
const ROSE=Color("ff91b9")
const SILVER=Color("b7dbfa")
var stones=[]
var lateral:Vector2

func select(fx):
	super.select(fx)
	stones.clear()
	if fx.dragon_magic in [53,57,96]:active=true
	if fx.palm==null and (move in HAND or move in EDGE or move in TOOL):active=true

func trace():
	lateral=Vector2(side,0.)
	if f.dragon_magic in [53,57,96]:
		# These entries used the unrelated low sword, Dharma sword or
		# thousand-hand palm. Keep local contacts, not the other school's delivery.
		feel(Color("ffdb90") if f.dragon_magic!=53 else GOLD,.92)
		f.lamp=p
		f.light=gate(-2.,1.,4.,13.)*.78
		if not s.is_lead:
			s.spray(f,p,d,col,12,208.,t,.87)
			if f.dragon_magic==96:ellipse(p,Vector2(158.,52.),0.,TAU,14.,gate(.0,3.,9.,19.),col)
			else:sweep(p-d*143.,p+n*77.,p+d*199.,t+2.,7.,22.,col)
		return
	if move in HAND:
		match move:
			1:tiger()
			6:seven()
			9:claw()
			18:elephant()
			22:toad()
			23:scripture()
			30:meridians()
	elif move in EDGE:edge_form()
	elif move in TOOL:tools()
	else:super.trace()

func paint(canvas):
	super.paint(canvas)
	for stone in stones:
		var pos=stone[0]
		var white=stone[1]
		var alpha=stone[2]
		var r=stone[3]
		canvas.draw_set_transform(pos,0.,Vector2(1.,.73))
		canvas.draw_circle(Vector2(1.,4.),r*1.07,Color("0a1113",alpha*.85),true,-1.,true)
		canvas.draw_circle(Vector2.ZERO,r,Color("ffe6ae" if white else "a79f7c",alpha),true,-1.,true)
		canvas.draw_circle(Vector2.ZERO,r*.88,Color("d5d9c8" if white else "08121c",alpha),true,-1.,true)
		canvas.draw_circle(Vector2(-.19,-.21)*r,r*.64,Color("fff9eb" if white else "263745",alpha),true,-1.,true)
		canvas.draw_arc(Vector2.ZERO,r*.69,-2.67,-1.34,10,Color(SNOW,alpha*.79),2.,true)
	if not stones.is_empty():canvas.draw_set_transform(Vector2.ZERO)

func tiger():
	feel(HONEY,1.13)
	prep(1)
	var x=start.lerp(p,u*u)
	var after=s.growth(t/11.)
	# The white tiger stays with the fists until the shoulders drive through.
	var at=x+d*after*117.
	image("plume",1,at,Vector2(452.,379.)*(.53+.49*u),gate(-span-3.,-1.,3.,16.),s.growth((t+span+3.)/6.),smoothstep(2.,16.,t),0.,Color(.89,.89,.94),4,2)
	for j in [-1.,1.]:
		var end=p+n*j*41.
		lash(start+n*j*31.,start.lerp(end,.62)+n*j*49.,end,t+span,span,19.,GOLD)
		var k=t-(j+1.)*1.4
		image("impact",0,end+d*s.growth(k/10.)*67.,Vector2(295.,241.),gate(-1.,2.,4.,15.,k)*.85,s.growth((k+1.)/6.),smoothstep(3.,14.,k),d.angle())
		s.spray(f,end,d.rotated(j*.38),HONEY,13,258.,k,.52)
	aura(at,GOLD,gate(-span,0.,4.,14.),184.)

func seven():
	feel(Color("ff9257"),1.12)
	# Seven kinds of force share one punch. The rebounds begin inside the target.
	var k=minf(8.,span)
	if s.is_lead:
		prep(1)
		var emit=start.lerp(p,s.unit(1.+t/k))
		image("music",0,emit,Vector2(429.,214.),gate(-k,-1.,1.,10.),s.growth((t+k)/k),smoothstep(1.,10.,t),d.angle(),Color(1.57,.77,.29),5,2)
		lash(start,start.lerp(p,.49),p,t+k,k,26.,GOLD)
		image("impact",0,p,Vector2(349.,279.),gate(-1.,1.,3.,10.),s.growth((t+1.)/4.),smoothstep(2.,10.,t))
	for j in 7:
		var h=t-j*1.96
		var v=[d,-lift,lift,-d,lift*.83+d*.52,-lift*.8+d*.62,d][j]
		var color=[GOLD,RED,ICE,VIOLET,JADE,HONEY,RED][j]
		var x=s.growth(h/8.)
		var strength=gate(0.,1.,4.,13.,h)
		var push=p+v*(61.+x*169.)*scale
		if j==3 or j==5:
			lash(p+v*191.*scale,p+v.orthogonal()*126.*scale,p,h,5.,16.*scale,color)
		else:
			lash(p,p+v*83.*scale,push,h,4.,21.*scale,color)
		var width=(69.+114.*x)*scale
		var r=v.orthogonal()*width
		f.ribbon(push-r-v*77.,push+v*94.,push+r-v*77.,16.*scale,strength,color)
		mote(push,76.,color,strength*.63)
		var end=p+v*(64.+144.*x)*scale
		var bend=end+v.orthogonal()*123.*scale
		var back=end-v.orthogonal()*123.*scale
		f.ribbon(bend-v*52.,end+v*62.,back-v*52.,13.*scale,strength*.92,color)
		if s.is_lead:
			image("music",0,end,Vector2(274.,148.),strength*.85,x,smoothstep(3.,14.,h),v.angle(),color,4,2,1.)
			s.spray(f,end,v,color,7,137.,h,.56)
		if j==6:
			s.spray(f,p,d,GOLD,24 if s.is_lead else 9,312.*scale,h,1.26)
			if s.is_lead:image("impact",1,p+d*65.*x,Vector2(393.,335.),strength*.63,x,smoothstep(3.,14.,h),d.angle(),Color(1.19,.63,.41))
	aura(p,col,gate(-1.,1.,4.,19.),177.)

func claw():
	feel(Color("ffcf6a"),.89)
	var up=Vector2.UP
	var reach=minf(12.,span)
	if s.is_lead:
		prep()
		var h=s.unit((t+reach)/reach)
		var b=start.lerp(p,.58)+up*293.
		var bird=curve(start,b,p,h*h)
		image("wings",0,bird,Vector2(498.,372.)*(.56+.52*h),gate(-reach-4.,-reach*.43,.0,13.),s.growth((t+reach+4.)/10.),smoothstep(.0,13.,t),.16*side,Color.WHITE,4,2)
		stroke(start,b,p,h*h-.43,h*h,14.,gate(-reach,-4.,1.,7.),HONEY)
	# The talons rake down and curl back toward the wrist.
	for j in [-1.,0.,1.]:
		var from=p+(-lateral*96.+up*218.+lateral*j*92.)*scale
		var root=p+lateral*j*48.*scale
		var to=root+(lateral*74.-up*137.)*scale
		var k=t-j*.76
		sweep(from,root+lateral*46.,to,k+4.,7.,16.*scale,GOLD,11.)
		lash(to,to-up*31.-lateral*76.,root-up*88.,k-2.,6.,11.*scale,HONEY)
		var mark=gate(-1.,2.,8.,19.,k)
		facet(from.lerp(root,.19),to,15.*scale,Color("b85226"),mark*.96)
		f.ribbon(from,root,to,9.*scale,mark,HONEY)
		s.spray(f,root,Vector2(.36*side,.93),GOLD,8,184.*scale,k,.5)
	aura(p,col,gate(-3.,1.,4.,13.))

func elephant():
	feel(Color("f1a348"),1.23)
	if s.is_lead:
		prep(2)
		var wind=gate(-span,-span*.45,.0,12.)
		var drop=smoothstep(-11.,1.,t)
		var front=p+Vector2.UP*(222.-251.*drop)-d*123.*(1.-drop)
		image("soul",1,front,Vector2(624.,486.)*(.57+.5*u),gate(-12.,-3.,2.,12.),s.growth((t+12.)/11.),smoothstep(1.,13.,t),0.,Color.WHITE,4,2)
		var bend=start.lerp(p,.53)+Vector2.UP*331.
		var h=s.unit(1.+(t+7.)/minf(14.,maxf(span-7.,4.)))
		var head=curve(start,bend,p,h)
		image("precious",0,head,Vector2(463.,334.),gate(-21.,-13.,-9.,-3.),h*2.,smoothstep(-8.,-3.,t),.12*side,Color(1.41,1.07,.71),5,2)
		stroke(start,bend,p,h-.62,h,14.,wind,JADE)
		for j in [-1.,1.]:
			var at=foot+lateral*j*135.
			lash(p+Vector2.UP*136.,p+lateral*j*131.,at,t+4.,8.,23.,GOLD)
			s.rocks(f,0,at,351.,.83,t-3.)
	s.rocks(f,0,foot,486.*scale,.91,t)
	s.floor_wash(f,1,foot,gate(0.,4.,11.,29.)*.72,783.*scale,SNOW,t)
	s.spray(f,foot,Vector2.UP,HONEY,21,266.*scale,t,1.34)
	aura(p,col,gate(-4.,.0,5.,17.),218.)

func toad():
	feel(Color("9fe946"),1.14)
	var k=minf(span,8.)
	var x=s.unit((t+k)/k)
	var pre=gate(-span-5.,-k,-2.,5.)
	var q=s.growth(t/11.)
	if s.is_lead:
		var base=f.caster.home+Vector2.UP*67.
		var pos=base.lerp(foot,x*x)+Vector2.UP*(86.+79.*sin(x*PI))
		var tight=smoothstep(-span-5.,-k,t)
		var width=437.+77.*tight-137.*sin(PI*x)
		var height=321.-91.*tight+202.*x
		image("jade",0,pos,Vector2(width,height),gate(-span-6.,-k,1.,15.),tight,smoothstep(1.,16.,t),0.,Color(.91,1.13,.73),5,2)
		for j in [-1.,1.]:
			var a=base+lateral*j*193.
			f.ribbon(a,base-lateral*j*13.-Vector2.UP*37.,start,10.,pre,JADE)
			lash(start,base.lerp(foot,.53)+n*j*67.,p,t+k,k,21.,col)
		aura(pos,col,pre,183.)
	var at=foot+d*q*96.
	for j in 3:
		var h=t-j*2.73
		var rad=234.*scale*s.growth(h/13.)
		ellipse(at+Vector2.UP*(38.+j*31.),Vector2(rad,rad*.37),.35,5.56,10.,gate(.0,2.,6.,19.,h),JADE)
	s.spray(f,p,d,col,19,253.*scale,t,.66)
	aura(p,col,gate(-2.,1.,4.,16.))

# Broken brush paths emerge from a stone relief. Their visible tips become the
# impact paths, with a shared seal on the lead cell and short marks elsewhere.
const GLYPH=[
	[[-120,-139],[-143,-46],[-215,2]],
	[[-151,-57],[-155,49],[-158,157]],
	[[-65,-105],[19,-119],[147,-122]],
	[[-56,-75],[-28,-47],[-11,-14]],
	[[137,-94],[106,-39],[77,-16]],
	[[-87,9],[35,-8],[184,-10]],
	[[44,-176],[65,90],[-98,166]],
	[[38,6],[113,105],[203,142]]]
func scripture():
	feel(Color("ffd37b"),1.07,7)
	var rise=gate(-29.,-9.,6.,31.)
	var center=p+Vector2.UP*83.
	if s.is_lead:
		prep(2)
		image("scroll",1,center,Vector2(921.,562.),rise*.89,s.growth((t+28.)/17.),smoothstep(7.,31.,t),0.,Color("f7ddad"),0)
		var echo=gate(-19.,-6.,3.,22.)
		image("xieyi",1,center,Vector2(604.,509.),echo*.82,s.growth((t+20.)/18.),smoothstep(4.,25.,t),0.,NIGHT,4,1,1.)
		for j in GLYPH.size():
			var m=GLYPH[j]
			var a=center+Vector2(m[0][0],m[0][1])
			var b=center+Vector2(m[1][0],m[1][1])
			var c=center+Vector2(m[2][0],m[2][1])
			var k=t+22.-j*2.25
			var q=s.growth(k/5.)
			var erode=s.growth((t-5.-j*.84)/15.)
			var root=curve(a,b,c,erode)
			if q>erode:
				var last=root
				for m0 in 8:
					var pt=curve(a,b,c,lerpf(erode,q,(m0+1.)/8.))
					var cross=(pt-last).normalized().orthogonal()*(10.+j%3*3.+3.*sin(m0*.71))*(.18+.82*sin(PI*(m0+.66)/8.4))
					if last.distance_squared_to(pt)>.2:
						polygons.append([[last-cross,last+cross,pt+cross,pt-cross],Color("46270e",rise*.93)])
					last=pt
			stroke(a,b,c,erode,q,9.+j%3*2.,rise*.88,GOLD)
			var tip=curve(a,b,c,q)
			mote(tip,82.,HONEY,gate(0.,2.,5.,10.,k))
			if j%2==0:
				lash(start,start.lerp(a,.48)+n*(j-3.)*46.,a,k+6.,7.,8.,GOLD)
			var v=(c-b).normalized()
			lash(c,c+v*115.,p+v*277.,t-j*.64,10.,11.,GOLD)
	for j in 3:
		var v=d.rotated(j*TAU/3.)
		var k=t-j*2.
		lash(p-v*153.,p+v.orthogonal()*42.,p+v*199.,k+3.,6.,20.*scale,HONEY)
		s.spray(f,p,v,GOLD,9,243.*scale,k,.77)
	aura(p,col,gate(-4.,1.,6.,18.),195.)

func meridians():
	# The lead owns one continuous set of six trajectories. Each secondary
	# cell still has its own contact and reflected light, even on a miss.
	feel(ICE,.92)
	f.lamp=p
	f.radius=clampf(t*17.,0.,230.)
	f.light=gate(-2.,.5,4.,16.)*.88
	col=ICE.lerp(HONEY,.47*gate(-1.,1.,3.,6.))

# The two tips follow different paths. Blades grow from the actual release,
# including the second weapon socket, rather than appearing at full length.
func moving_edge(a,b,c,x,length,kind,hue,width=1.):
	var tip=curve(a,b,c,x)
	var tangent=(b-a).lerp(c-b,x).normalized()
	var hilt=tip-tangent*minf(length,a.distance_to(tip)+9.)
	var gain=gate(.0,.21,.88,1.11,x)
	s.blade(f,hilt,tip,kind,gain,5,s.unit(x*3.),smoothstep(.84,1.13,x),hue,width)
	f.ribbon(hilt,hilt.lerp(tip,.63),tip,10.,gain,hue)

func edge_form():
	match move:
		34,40:flower_edge()
		46:geese()
		47,49,65:paired()
		52:heaven()
		53:dipper()
		58:circle_sword()
		60:haste()

func flower_edge():
	var plum=move==34
	feel(SILVER if plum else HONEY,.67)
	prep()
	var release=span+t
	if plum:
		# Guard closes against an incoming sword, then the diagonal counter opens.
		var pivot=start.lerp(p,.47)
		var b=pivot+lift*151.
		sweep(start,pivot-lift*165.,b,release,span*.57,18.,SILVER)
		s.spray(f,pivot,-d,HONEY,13,141.,t+span*.46,.82)
		var end=p+lateral*136.-Vector2.UP*116.
		sweep(b,p+lateral*73.+Vector2.UP*27.,end,t+7.,10.,21.,SNOW,11.)
		image("seasons",2,p-Vector2(0.,76.),Vector2(587.,416.),gate(-9.,1.,8.,28.),s.growth((t+9.)/14.),smoothstep(10.,27.,t),0.,Color.WHITE,0,2)
		for j in 5:
			var v=Vector2.from_angle(j*TAU/5.-1.56)
			lash(p,p+v.rotated(.53)*174.,p+v*147.,t-j*.67,7.,8.,SNOW)
		f.impact.bloom(f,p,t,SNOW,31,181.,d*81.)
	else:
		# The long descending cut separates two leaves of the orchid.
		var top=p+Vector2.UP*184.-lateral*69.
		lash(start,start.lerp(top,.67)+Vector2.UP*112.,top,release,span*.58,14.,col)
		sweep(top,p+lateral*45.,foot+lateral*94.,t+5.,10.,27.,HONEY)
		var root=foot-Vector2(0.,72.)
		image("music",3,root+Vector2.UP*151.,Vector2(438.,501.),gate(-3.,4.,12.,30.),s.growth((t+3.)/15.),smoothstep(8.,30.,t),0.,Color.WHITE,4)
		for j in [-1.,1.]:
			var v=lateral*j
			lash(root,root+Vector2.UP*269.+v*33.,p+Vector2.UP*107.+v*193.,t-2.,11.,13.,JADE,14.)
			s.spray(f,p,v+Vector2.UP*.46,HONEY,11,221.,t-5.,.46)
	aura(p,col,gate(-3.,1.,4.,14.),166.)

func geese():
	feel(Color("e2c398"),.78)
	var duration=minf(span,11.)
	var h=s.unit(1.+t/duration)
	var b=start.lerp(p,.57)+Vector2.UP*(152.*scale)
	if s.is_lead:prep()
	var origin=start if s.is_lead else p-d*177.+Vector2.UP*117.
	if not s.is_lead:b=origin+Vector2.UP*53.
	var pos=curve(origin,b,p,h)
	var flight=gate(-duration-3.,-duration*.51,0.,11.)
	image("wings",1,pos+Vector2.UP*21.,Vector2(583.,327.)*scale,flight,s.growth((t+duration+3.)/8.),smoothstep(-1.,11.,t),0.,Color.WHITE,5,2)
	stroke(origin,b,p,h-.6,h,19.*scale,flight,HONEY)
	for j in [-1.,0.,1.]:
		var shift=lateral*j*79.*scale
		var v=Vector2(side*.41,.91)
		var x=p+shift
		lash(x-v*209.*scale,x+lateral*29.,x+v*142.*scale,t+4.-absf(j)*2.8,7.,19.*scale,SNOW)
		var k=t-absf(j)*2.8
		image("music",2,x+v*s.growth(k/12.)*96.,Vector2(229.,89.)*scale,gate(-3.,1.,4.,15.,k),s.growth((k+4.)/7.),smoothstep(4.,15.,k),v.angle(),HONEY,5,2,1.)
		s.spray(f,x,v,SILVER,9,156.*scale,t-absf(j)*2.,.59)
	if s.is_lead:f.impact.bloom(f,p,t+1.,HONEY,22,176.,d*78.)
	aura(pos,col,flight*.86)
	aura(p,SNOW,gate(-1.,1.,4.,17.))

func paired():
	var release=t+span
	var power=gate(-span,-6.,2.,12.)
	var q=s.growth(t/11.)
	var sabre=move==65
	var couple=move==49
	feel(GOLD if sabre else ROSE if couple else ICE,1.06 if sabre else .68)
	prep(0 if sabre else 1)
	for j in [-1.,1.]:
		var v=lift*j
		var color=(ROSE if couple else GOLD) if j<0. else SILVER
		if sabre:
			# Paired sabres split out from the line of the chop, then shear back.
			var outer=p-d*58.+v*225.
			var middle=start.lerp(outer,.47)+v*111.
			var edge=p+d*131.-v*112.
			stroke(start,middle,outer,q,u*1.66,14.,power,color)
			var h=s.unit((t+6.)/10.)
			var bend=p+d*79.
			moving_edge(outer,bend,edge,h,262.,2,color,1.23)
			sweep(outer,bend,edge,t+6.,10.,32.,color)
			var axis=(edge-outer).normalized()
			facet(p-axis*245.,p+axis*228.,21.,color,gate(-1.,1.,5.,15.)*.91)
			f.ribbon(p-axis*245.,p+d*61.,p+axis*228.,19.,gate(-1.,1.,5.,13.),color)
			s.spray(f,p,(edge-outer).normalized(),GOLD,17,312.,t,.59)
		elif couple:
			# One weapon descends, the lower blade joins it from beneath.
			var a=start if j>0. else f.caster.home+f.caster.follow_tip
			if a.distance_to(f.caster.home)>702.:a=start
			var time=release if j>0. else t+7.
			var length=span if j>0. else 7.
			var b=a.lerp(p,.53)+v*(119. if j>0. else 241.)
			var x=s.unit(time/length)
			var mark=curve(a,b,p,x)
			stroke(a,b,p,x-.68+q,x,18.,gate(0.,3.,length,length+10.,time),color)
			if time>0. and t<0.:moving_edge(a,b,p,x,184.,0,color)
			if time>0.:mote(mark,83.,color,power*smoothstep(0.,3.,time))
			var angle=(p-b).angle()
			var tip=p+(p-b).normalized()*q*169.
			image("music",0,tip,Vector2(369.,153.),gate(-3.,1.,4.,17.),s.growth((t+4.)/7.),smoothstep(4.,17.,t),angle,color,5,2,1.)
			lash(p,p+d*158.+v*216.,p-d*51.+v*94.,t,11.,13.,color,11.)
		else:
			# A single thrust divides symmetrically, converging on one point.
			var b=start.lerp(p,.5)+v*248.-d*91.
			var x=u
			stroke(start,b,p,x-.89+q,x,26.,power,color)
			var center=curve(start,b,p,x)
			var direction=(b-start).lerp(p-b,x).normalized()
			image("music",0,center-direction*76.,Vector2(304.,121.),power*.89,x*2.,smoothstep(1.,12.,t),direction.angle(),color,4,2,1.)
			if t<0.:moving_edge(start,b,p,x,201.,0,color)
			var end=p+d*247.-v*48.
			var flight=gate(-2.,1.,5.,16.)
			f.ribbon(start+v*52.,p+v*224.,p+d*121.,17.,flight,color)
			lash(p,p+d*97.-v*37.,end,t,6.,13.,color)
			s.spray(f,p,d,color,19,283.,t,.39)
	if couple:
		image("sacred",3,foot+Vector2.UP*88.,Vector2(545.,315.),gate(-1.,7.,16.,33.),q,smoothstep(13.,34.,t),0.,Color("ffb8ed"),0)
		f.impact.bloom(f,p,t,ROSE,35,221.,d*55.)
	elif sabre:
		image("impact",0,p,Vector2(422.,303.),gate(-1.,2.,4.,17.)*.85,q*1.62,smoothstep(3.,16.,t),d.angle())
	else:
		s.blade(f,p-d*117.,p+d*(72.+167.*q),0,gate(-1.,1.,5.,15.),6,q*2.,smoothstep(3.,15.,t),SNOW)
	aura(p,col,gate(-3.,1.,5.,16.),197.)

func heaven():
	# A hard, narrow thrust breaks the line, and long cross-cuts propagate
	# into the victim cells on their actual clocks.
	feel(Color("a8deff"),1.16)
	if s.is_lead:
		prep(1)
		var k=minf(11.,span)
		var v=(p-start).normalized()
		var x=s.unit(1.+t/k)
		var tip=start.lerp(p,x)+v*s.growth(t/8.)*268.
		var length=minf(517.,tip.distance_to(start)+19.)
		var w=gate(-k,-1.,2.,13.)
		s.blade(f,tip-v*length,tip,0,w,6,x*2.,smoothstep(3.,14.,t),Color(.67,.93,1.5),1.35)
		f.ribbon(tip-v*length,tip-v*length*.49,tip,35.,w,ICE)
		image("music",0,tip-v*length*.45,Vector2(length*1.4,218.),w*.85,x*2.,smoothstep(4.,14.,t),v.angle(),ICE,5,2,1.)
		for hand in [-1.,1.]:
			var b=p+n*hand*307.+d*68.
			sweep(p,p+d*196.+n*hand*153.,b,t,9.,19.,SILVER)
			var end=p+n*hand*181.*s.growth(t/11.)
			var wing=n*hand
			var high=p+wing*316.*s.growth(t/9.)
			var phase=gate(0.,3.,7.,18.)
			facet(p+wing*17.,high,23.,SILVER,phase)
			f.ribbon(p-d*68.,end-d*84.,high,19.,phase,ICE)
			s.spray(f,end,wing,SILVER,19,156.,t-4.,.65)
		for j in [-1.,1.]:
			lash(start+n*j*67.,start.lerp(p,.47)+n*j*87.,p,t+k,k,13.,SNOW)
		for row in s.cells:
			if row[2]:
				var other=row[0]+Vector2.UP*217.
				var offset=row[1]-f.delay
				var a=other if offset<0. else p
				var b=p if offset<0. else other
				var dt=t-minf(offset,0.)
				lash(a,a.lerp(b,.5),b,dt,maxf(3.,absf(offset)),19.,ICE)
	for j in [-1.,1.]:
		var v=Vector2(side*.38*j,-1.).normalized()
		var q=gate(-2.,.5,3.,13.)*scale
		var tip=p+v*263.*scale*s.growth((t+2.)/6.)
		var root=p-v*181.*scale
		facet(root,tip,10.,ICE,q)
		f.ribbon(root,p,tip,18.*scale,q,SNOW)
		s.spray(f,p,d+v*.39,SILVER,17 if s.is_lead else 7,282.*scale,t,.53)
	aura(p,col,gate(-1.,1.,5.,14.),214.)

# The bowl closes back to its first star. The handle lights in three steps.
const STARS=[[-256,-176],[-196,-41],[-44,-81],[-69,-206],[67,-254],[199,-247],[302,-313]]
func dipper():
	feel(Color("ffe699"),.85)
	prep(1)
	var z=gate(-span,-12.,4.,28.)
	image("vista",0,p+Vector2.UP*118.,Vector2(1078.,583.),z*.53,s.growth((t+span)/17.),smoothstep(6.,24.,t),0.,Color(.43,.53,.83),0)
	var prev=start
	for j in 7:
		var h=t+span-j*2.13
		var at=p+Vector2(side*STARS[j][0],STARS[j][1])
		var k=t-(6-j)*1.57
		var v=(p-at).normalized()
		var w=gate(0.,2.,span-j*2.13,span-j*2.13+14.,h)
		stroke(prev,prev.lerp(at,.52),at,s.growth(k/12.),h/3.,6.,w,HONEY)
		if j==3:
			var base=p+Vector2(side*STARS[0][0],STARS[0][1])
			stroke(at,at.lerp(base,.5),base,s.growth(k/12.),h/3.,6.,w,HONEY)
		var point=p+Vector2(side*(j-3.)*38.,sin(j*1.44)*49.)
		var hit=(point-at).normalized()
		var tip=at.lerp(point,s.growth((k+2.)/8.))+hit*112.*s.growth((k-3.)/9.)
		var root=tip-hit*minf(207.,34.+tip.distance_to(at))
		s.blade(f,root,tip,0,w,5,s.growth(h/4.),smoothstep(1.,10.,k),Color(1.31,1.06,.61))
		for axis in [Vector2.UP,Vector2.RIGHT]:
			f.ribbon(tip-axis*42.,tip,tip+axis*42.,6.,w,SNOW)
		mote(tip,83.,GOLD,w*(1.-smoothstep(-1.,5.,k)))
		lash(at,at.lerp(point,.5),point,k+2.,8.,13.,GOLD,7.)
		s.spray(f,point,v,HONEY,8,183.,k-4.,.65)
		prev=at
	aura(p,col,gate(-3.,2.,11.,23.)*.63,164.)

func circle_sword():
	# Keep the fish, but let one continuous sword line pull their orbits.
	feel(JADE,.64)
	prep(2)
	var q=s.growth(t/14.)
	var w=gate(-13.,-4.,9.,29.)
	var center=start.lerp(p,u)
	lash(start,start.lerp(p,.62)+lift*107.,p,t+span,span,14.,JADE)
	for j in [-1.,1.]:
		var theta=side*(.48+PI*smoothstep(-9.,16.,t))+(PI if j<0. else 0.)
		var r=119.+87.*q
		var v=Vector2.from_angle(theta)
		var edge=center+v*r
		var color=JADE if j<0. else SNOW
		image("plume",3,edge,Vector2.ONE*(158.+57.*q),w*.92,s.growth((t+14.)/11.),smoothstep(8.,28.,t),theta-.76,Color(.57,1.17,1.) if j<0. else Color(1.82,1.12,.62),4,1,1.)
		ellipse(center,Vector2.ONE*r,theta-2.7*side,side*2.7,19.,w,color)
		image("music",0,edge,Vector2(358.,135.),w*.81,s.growth((t+12.)/12.),smoothstep(7.,27.,t),theta+PI*.5,color,4,2,1.)
		if j>0.:
			var tangent=-v.orthogonal()*side
			s.blade(f,edge-tangent*174.,edge+tangent*73.,0,w,6,s.growth((t+12.)/9.),smoothstep(8.,27.,t),SNOW)
			mote(edge+tangent*73.,147.,JADE,w)
		lash(p+v*183.,p+v.orthogonal()*114.,p,t-4.,12.,12.,color)
	f.field(4,center,Vector2.ONE*(72.+44.*q),0.,w*.89,SNOW,Color("102337"),4)
	s.spray(f,p,d,JADE,23,253.,t-11.,.66)
	aura(center,col,w*.94,178.)

func haste():
	feel(Color("ff4c70"),.69,6)
	prep()
	# Three changes of line, each a short cut followed by a pause.
	for j in 3:
		var k=t+(2-j)*6.
		var v=[lift,d,(d-lift).normalized()][j]
		var a=p-v*188.-d*54.
		var b=p+v*215.+d*57.
		var w=gate(-5.,-2.,1.,9.,k)
		lash(start,start.lerp(a,.5)-v*53.,a,k+9.,5.,8.,ROSE)
		sweep(a,p,b,k+3.,5.,17.,col,7.)
		var x=s.unit((k+3.)/5.)
		var tip=a.lerp(b,x)
		s.blade(f,tip-v*159.,tip,3,w,6,s.growth((k+5.)/4.),smoothstep(0.,9.,k),ROSE)
		facet(a,b,9.,RED,gate(-1.,1.,6.,17.,k))
		image("xieyi",2,p+v*101.*s.growth(k/11.),Vector2(298.,99.),gate(-1.,2.,6.,17.,k)*.81,s.growth(k/5.),smoothstep(4.,17.,k),v.angle(),RED)
		s.spray(f,p,v,ROSE,14,211.,k,.34)
	aura(p,col,gate(-5.,.0,3.,14.))



func tools():
	match move:
		70,71:rod()
		75:jaws()
		78:whip()
		81:board()
		86:antler()
		88:wheels()

func rod():
	var stamp=move==70
	feel(Color("ffb643") if stamp else SILVER,1.03 if stamp else .77)
	prep(1)
	var travel=(p-start).normalized()
	var w=gate(-span,-4.,1.,12.)
	var x=u*u
	var tip=start.lerp(p,x)
	var slide=s.growth(t/11.)
	if stamp:
		# One thrust along the vajra axis. The hub compresses on impact and
		# leaves two pressure fronts. It does not keep spinning on the enemy.
		var depth=1.-smoothstep(-3.,2.,t)
		var mark=tip+travel*53.*slide
		image("precious",2,mark,Vector2(216.+116.*depth,324.+76.*x),gate(-span,-3.,3.,14.),x*2.,smoothstep(3.,15.,t),travel.angle(),Color.WHITE)
		stroke(start,start.lerp(p,.5),p,slide,x,23.,w,GOLD)
		for j in 2:
			var k=t-j*4.
			var shift=s.growth(k/16.)
			var a=p+travel*173.*shift
			var rad=236.*shift
			ellipse(a,Vector2(rad*.27,rad),.32,5.91,12.,gate(.0,3.,7.,18.,k),HONEY,travel.angle())
			s.spray(f,p,travel,GOLD,21,281.,k,.69)
		s.floor_wash(f,0,foot,gate(2.,7.,11.,27.)*.76,484.,HONEY,t-3.)
	else:
		# Long shaft: the point punches through, the two side edges pull back.
		tip+=travel*144.*slide
		var root=start.lerp(tip,slide*.73)
		f.ribbon(root,root.lerp(tip,.53),tip,17.,w,SNOW)
		facet(tip-travel*minf(147.,tip.distance_to(start)),tip,16.,SNOW,w)
		image("music",0,tip-travel*61.,Vector2(292.,112.),w,x*2.,smoothstep(0.,12.,t),travel.angle(),ICE,4,2,1.)
		for j in [-1.,1.]:
			var outer=p+n*j*151.
			lash(p+travel*99.,outer+travel*166.,outer-travel*159.,t-1.,8.,16.,SILVER)
			s.spray(f,p,d,ICE,11,227.,t,.41)
			s.spray(f,outer,-travel,HONEY,11,183.,t-7.,.67)
			var edge=p+travel*149.
			var tip2=edge.lerp(outer-travel*113.,s.growth(t/12.))
			facet(edge,tip2,14.,ICE,gate(1.,5.,7.,17.))
			mote(tip2,74.,ICE,gate(2.,6.,9.,17.))
	aura(p,col,gate(-3.,1.,5.,14.),186.)

func jaws():
	feel(Color("78decb"),1.11)
	var open=gate(-12.,-6.,0.,12.)
	var fast=smoothstep(-11.,0.,t)
	var snap=smoothstep(-4.,1.,t)
	var drag=s.growth((t-2.)/12.)
	var snout=f.caster.home+f.caster.registered_point(f.caster.keyframes[0],2)+Vector2(side*27.,d.y*39.)
	var jaw=p+Vector2.DOWN*62.
	var tip=snout.lerp(jaw,fast)-d*91.*drag
	var facing=(jaw-snout).normalized()
	if facing.dot(d)<.4:facing=d
	for j in [-1.,1.]:
		var offset=lift*j
		var hinge=tip-facing*(58.+134.*fast)+offset*27.
		var end=tip+facing*71.+offset*(76.+63.*fast-121.*snap)
		var b=hinge.lerp(end,.52)+offset*67.
		stroke(hinge,b,end,drag*.82,1.,16.,open,JADE)
		for i in 7:
			var x=(i+.53)/7.
			var tooth=curve(hinge,b,end,x)
			var length=33.+j*3.+13.*sin(1.39*i)
			facet(tooth,tooth-offset*length+facing*13.,11.,SNOW,open)
		lash(snout,snout.lerp(jaw,.62)+offset*123.,jaw,t+11.,11.,8.,ICE)
		s.spray(f,jaw,lateral*j,JADE,19,279.,t,.94)
	image("earth",2,foot-d*77.*drag-Vector2(0.,43.),Vector2(501.,205.),gate(0.,4.,10.,26.)*.84,s.growth(t/8.),smoothstep(7.,27.,t))
	for j in [-1.,1.]:
		lash(snout,foot.lerp(snout,.4)+Vector2.UP*21.,foot+lateral*j*154.,t+10.,11.,13.,JADE)
	aura(tip,col,open*.88,169.)

func whip():
	feel(Color("f7c86e"),.82)
	var low=foot-d*94.-Vector2(0.,33.)
	var strike=gate(-span,-7.,2.,12.)
	# A rolling kink travels down the lash and straightens as the tip overtakes it.
	var x=smoothstep(.0,.91,u)
	var tip=start.lerp(low,x)+Vector2.UP*(186.*sin(PI*x))
	tip=tip.lerp(p,smoothstep(.82,1.,u))+d*158.*s.growth(t/12.)
	var last=start
	for j in range(1,23):
		var h=j/22.
		var offset=sin(PI*h)*(1.-u*u)*sin(8.7*h-10.*u)*173.
		var next=start.lerp(tip,h)+lift*offset
		facet(last,next,6.-h*3.,Color("ae6539"),strike)
		if j%3==0:mote(next,39.-h*18.,GOLD,strike)
		last=next
	mote(tip,83.,HONEY,strike*.76)
	sweep(low,p+lateral*116.,p+Vector2.UP*187.+d*89.,t+4.,6.,24.,GOLD)
	for j in range(7):
		var k=t-j*1.1
		var q=s.growth((k+3.)/19.)
		var spot=foot+lateral*(j-2.6)*78.*q-Vector2(0.,51.+q*(133.+72.*sin(j*1.1)))
		var w=gate(-3.,4.,11.,32.,k)
		f.field(3,spot,Vector2(162.,131.)*q,.22*j,w*.94,col,Color("845025"))
		s.spray(f,spot,Vector2.UP,GOLD,6,114.,k-3.)
	image("earth",0,foot-Vector2(0.,41.),Vector2(453.,131.),gate(-3.,3.,7.,23.)*.78,s.growth((t+4.)/8.),smoothstep(7.,22.,t),0.,HONEY,0)
	aura(tip,col,gate(-3.,0.,5.,16.),214.)

# The four connected white stones lose their last liberty at the centre. Black stones
# remain on their intersections as the captured chain lifts off the board.
const WHITE_CHAIN=[[-1,0],[-2,0],[-1,1],[-2,1],[0,-2],[2,2],[2,3],[3,-1]]
const BLACK_WALL=[[-3,0],[-3,1],[-2,2],[-1,2],[0,1],[-2,-1],[-1,-1],[1,2],[2,-1],[1,-2],[1,0]]
func board():
	feel(HONEY,.68)
	var origin=foot+Vector2.UP*84.
	var x=Vector2(side*63.,29.)
	var y=Vector2(-side*63.,29.)
	var w=gate(-span-8.,-3.,15.,34.)
	# An opaque disc is drawn in pigment, retaining a dark edge under the lamp.
	for j in range(-3,4):
		for pair in [[x,y],[y,x]]:
			var at=origin+pair[0]*j
			var edge=pair[1]*3.
			stroke(at-edge,at,at+edge,0.,s.growth((t+span+8.-absf(j))/11.),4.,w*.84,HONEY)
	var rows=BLACK_WALL+WHITE_CHAIN+[[0,0]]
	var count=rows.size()
	for j in count:
		var white=j>=BLACK_WALL.size() and j<count-1
		var target=origin+x*rows[j][0]+y*rows[j][1]
		var final=j==count-1
		var delay=0. if final else minf(span*.63,1.6+float(j%6)*.59)
		var k=t+delay
		var travel=span-delay
		var q=s.unit(1.+k/travel)
		var at=curve(start,start.lerp(target,.48)+Vector2.UP*(241.+(j%4)*38.),target,q)
		var alpha=gate(-travel,-travel*.67,20.,34.,k)
		var captive=white and j<BLACK_WALL.size()+4
		if captive:
			var elapsed=t-1.-j%4
			at+=Vector2((j%3-1)*47.,-166.-j%2*52.)*s.growth(elapsed/13.)
			alpha*=1.-smoothstep(3.,17.,elapsed)
			mote(at,84.,SNOW,gate(-1.,3.,5.,16.,elapsed))
		if alpha>.01:stones.append([at,white,alpha,22. if not final else 31.])
		if final:
			stroke(start,start.lerp(target,.48)+Vector2.UP*299.,target,q-.54+s.growth(t/9.),q,10.,w,HONEY)
			mote(at,119.,GOLD,gate(-span,-4.,-.33,4.))
		else:mote(target,49.,JADE if white else GOLD,gate(0.,2.,3.,10.,k))
	for v in [x,y,-x,-y]:
		lash(origin,origin+v*1.8,origin+v*3.,t,6.,12.,GOLD)
	image("impact",0,origin,Vector2(297.,157.),gate(0.,2.,4.,13.)*.82,s.growth(t/5.),smoothstep(4.,14.,t),0.,HONEY,4)
	aura(origin,col,gate(-1.,1.,3.,14.)*.72)

func antler():
	feel(Color("73ebbc"),.86,5)
	if s.is_lead:
		prep(1)
		var bend=start.lerp(p,.41)+Vector2.UP*211.
		var x=s.unit(1.+t/minf(12.,span))
		var tip=curve(start,bend,p,x)
		image("precious",0,tip+Vector2.UP*65.,Vector2(487.,361.),gate(-16.,-6.,2.,15.),s.growth((t+16.)/11.),smoothstep(1.,14.,t),.0,Color(.66,1.13,.83),4,2)
		lash(start,start.lerp(p,.63),p,t+span,span,19.,JADE)
		for row in s.cells:
			if row[2]:
				var other=row[0]+Vector2.UP*217.
				var dt=t-row[1]+f.delay
				lash(start,start.lerp(other,.62)+lift*122.,other,dt+7.,7.,13.,JADE)
	for j in [-1.,1.]:
		var v=lateral*j
		var end=p+(v*205.+Vector2.UP*214.)*scale
		var b=p+v*158.*scale
		lash(p,b,end,t,8.,21.*scale,JADE,16.)
		mote(end,87.,HONEY,gate(6.,10.,12.,22.))
		for m in 3:
			var h=curve(p,b,end,m*.22+.35)
			var tip=h+(Vector2.UP*(113.-m*13.)-v*43.)*scale
			lash(h,h-v*33.,tip,t-2.-m*1.4,6.,14.*scale,HONEY,13.)
			facet(h,h.lerp(tip,s.growth((t-2.-m*1.4)/7.)),9.*scale,HONEY,gate(2.,6.,12.,21.))
		s.spray(f,p,v,JADE,13,209.*scale,t,.69)
	aura(p,col,gate(-2.,1.,5.,18.))

func wheels():
	feel(Color("ffc354"),.89)
	if s.is_lead:
		prep()
		var targets=[[p,0.]]
		for entry in s.cells:
			if entry[2]:targets.append([entry[0]+Vector2.UP*217.,entry[1]-f.delay])
		for j in 5:
			var aim=targets[j%targets.size()]
			var tone=[GOLD,SNOW,Color("ec8651"),Color("849eba"),Color("bbac9c")][j]
			var from=start
			var dest=aim[0]
			var h=t-aim[1]-floori(float(j)/targets.size())*2.2
			var time=clampf(span+aim[1]-j*1.13,5.,18.)
			if h< -time or h>19.:continue
			var x=s.unit(1.+h/time)
			var b=from.lerp(dest,.48)+n*[51.,-237.,252.,-341.,346.][j]
			var center=curve(from,b,dest,x)
			var gain=gate(-time,-time*.62,8.,18.,h)
			var rot=.29*side*(h+time)
			if h>0.:
				var v=(dest-b).normalized()
				var turn=dest+v*183.+Vector2.UP*91.
				center=curve(dest,turn,from,s.unit(h/18.))
				stroke(dest,turn,from,(h-6.)/18.,h/18.,8.,gain,tone)
			else:stroke(from,b,dest,x-.36,x,9.,gain,tone)
			# Foreshorten in flight. Spin only around a moving hub.
			var tilt=.58+.29*absf(cos(h*.19+j))
			image("precious",2,center,Vector2(188.,188.*tilt),gain,s.growth((h+time)/4.),smoothstep(11.,19.,h),rot,tone,6,0,1.)
			ellipse(center,Vector2(76.,76.*tilt),rot,5.46,6.,gain,tone)
			mote(center,83.,tone,gain*.74)
	var edge=gate(-2.,1.,4.,13.)
	for j in [-1.,1.]:
		s.spray(f,p,lift*j,col,15,221.*scale,t,.8)
		lash(p-d*89.,p+lift*j*166.,p+d*167.,t+3.,7.,14.*scale,HONEY)
	aura(p,col,edge*.86)

