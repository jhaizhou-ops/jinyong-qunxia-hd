extends RefCounted
## Effects use the DOS attack clock. All motion and articulation can be sought without history.
const Wash=preload("res://combat/wash.gdshader")
const GOLD=Color("ffbd4e")
const SUN=Color("ffe597")
const CYAN=Color("67eafe")
const WHITE=Color("fffcf3")
const RED=Color("ff433c")
const JADE=Color("50fbb8")
const IRIS=Color("ca92ff")
const ROSE=Color("ff8cbb")
const INK=Color("2d1634")
static var tiles={}
var layers=[]
var used=0
var num=-1
var item=-1
var extent=1
var focus=true
var route=[]
var t
var age
var hit
var origin
var foot
var end
var sign_x
var forward
var across
var amp
var phase
var code

static func cel(k:int):
	if not tiles.has(k):
		var group=floori(k/6.)
		var page=Image.new()
		var name=["long","elements","spirits"][group]
		var plate=preload("res://combat/release/plates.gd").read(name+str(k%6))
		if plate:
			tiles[k]=ImageTexture.create_from_image(plate)
			return tiles[k]
		var err=preload("res://combat/frame_codec.gd").decode(page,FileAccess.get_file_as_bytes("res://combat/art/"+name+".bin"))
		assert(err==OK)
		var size=page.get_width()/2
		for i in 6:
			var img=page.get_region(Rect2i(Vector2i(i%2,i/2)*size,Vector2i.ONE*size))
			img.fix_alpha_edges()
			img.generate_mipmaps()
			tiles[group*6+i]=ImageTexture.create_from_image(img)
	return tiles[k]

func brush(f,k:int,p:Vector2,sz:float,opacity:float,turn=0.,side=1.,fade=0.,power=.4,dye=Color.WHITE,z=5):
	# These flying silhouettes stop at contact. The post-contact performance is scheduled by legend.gd.
	if age>=0. or opacity<=.008 or sz<2. or fade>1.1:return
	if used>=layers.size():
		var b=Sprite2D.new()
		b.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		b.material=ShaderMaterial.new()
		b.material.shader=Wash
		f.add_child(b)
		layers.append(b)
	var b=layers[used]
	used+=1
	b.visible=true
	b.z_index=z
	b.texture=cel(k)
	b.position=p
	b.rotation=turn
	b.scale=Vector2(side,1)*sz/b.texture.get_width()
	var m=b.material
	m.set_shader_parameter("intensity",clampf(opacity,0.,1.))
	m.set_shader_parameter("clock",t)
	m.set_shader_parameter("flow",Vector2(.74,-.21) if k<6 else Vector2(.08,-.7))
	m.set_shader_parameter("ash",fade)
	m.set_shader_parameter("luminosity",power)
	m.set_shader_parameter("dye",Vector3(dye.r,dye.g,dye.b))

func finish():
	for i in range(used,layers.size()):layers[i].visible=false

func contact(f,p:Vector2,col:Color,strength:float,r=130.):
	if strength<.01:return
	f.field(0,p,Vector2(r,r*.74),forward.angle(),strength*.67,col)
	f.light=maxf(f.light,strength)
	f.lamp=p

func burst(f,k:int,sz:float,dt:float,color=Color.WHITE,energy=.86):
	f.impact.split(f,k,sz,dt,energy)
	if dt>0. and dt<7.:contact(f,end,f.tint.lerp(color,.15),.84*(1.-smoothstep(0.,7.,dt)),125.)

func blades(f,number,angle,petal=0.,size=1.,delay=0.):
	# Individual jian blades fly guard first into formation, then tip first through the target.
	var dt=age+delay
	if dt< -23. or dt>14.:return
	var fan=sin(number*5.8)
	var unfold=smoothstep(-23.,-12.,dt)
	var press=pow(smoothstep(-9.,1.,dt),2.)
	var trail=1.-smoothstep(1.,11.,dt)
	var a=trail*unfold
	if a<.01:return
	var d=Vector2.from_angle(angle+.32*(1.-unfold)*sign_x)
	var tip=end-d*((305.+fan*63.)*(1.-press)-maxf(0.,dt)*18.)*size+across*petal*(1.-press)
	var hilt=tip-d*size*(168.+fan*22.)*unfold
	var side=d.orthogonal()*size
	var col=GOLD.lerp(CYAN,.42+.38*fan)
	f.ribbon(hilt.lerp(tip,-.9),hilt,tip,19.*size,a*.34,col)
	f.ribbon(hilt,hilt.lerp(tip,.5),tip,9.*size,a,WHITE)
	for s in [-1.,1.]:
		f.ribbon(hilt+side*4.*s,hilt.lerp(tip,.46)+side*6.*s,tip,3.*size,a,col)
		f.ribbon(hilt,hilt+side*21.*s,hilt+side*24.*s+d*12.,5.*size,a,GOLD)
	f.ribbon(hilt-d*38.*size,hilt-d*15.*size,hilt,5.*size,a,SUN)
	f.field(0,tip,Vector2(55.,42.)*size,d.angle(),a*.81,col)

func dragon(f):
	# Launch from the palm, rise into a coiled silhouette, then dive. The muzzle reaches the target on the contact tick.
	f.tint=GOLD
	var dt=t-f.caster.takeoff
	if dt<0.:return
	var wind=smoothstep(0.,12.,dt)
	var fall=pow(smoothstep(-11.,0.,age),1.7)
	var ax=Vector2(sign_x,0)
	var apex=origin.lerp(end,.74)-Vector2(0.,minf(215.,maxf(165.,end.y-origin.y+79.)))
	var jaw=origin.lerp(apex,wind).lerp(end,fall)+forward*clampf(age,0.,5.)*9.
	var width=(166.+226.*wind+42.*fall)*(.90 if f.caster.head==69 else 1.)
	var turn=clampf(atan2(end.y-apex.y,absf(end.x-apex.x)),0.,.86)*sign_x*smoothstep(-11.,-3.,age)
	var beat=0 if dt<4. else 1 if dt<9. else 2 if age< -17. else 3 if age< -8. else 4 if age< -4. else 5
	var pivots=[Vector2(.43,-.01),Vector2(.41,-.15),Vector2(.36,-.31),Vector2(.41,-.18),Vector2(.42,-.08),Vector2(.43,-.08)]
	var center=jaw-(pivots[beat]*width*Vector2(sign_x,1)).rotated(turn)
	var fade=smoothstep(-2.,3.,age)
	var strength=smoothstep(.1,4.,dt)*(1.-fade)
	brush(f,beat,center,width,strength,turn,sign_x,fade,.64)
	# Streamers connect the back of the crest to the palm. They detach before the head dives.
	var tail=origin.lerp(apex,smoothstep(-9.,1.,age))
	for j in 9:
		var bow=Vector2(-sign_x*(75.+j*9.),sin(t*.18+j*2.7)*55.+66.)
		var neck=center+Vector2(-sign_x*width*.08,sin(j*4.+t*.21)*46.)
		f.ribbon(tail,tail.lerp(neck,.42)+bow,neck,10. if j==1 else 3.+j%4,strength*.37,SUN if j%3==0 else GOLD)
	if age<0.:contact(f,jaw,GOLD,strength*.83,103.)
	burst(f,7,392.,age,Color("ffeaae"),.83)
	if age>=0. and age<20.:
		for j in 5:
			var dir=Vector2.from_angle(-.38-j*.62)
			var wake_origin=foot+dir*clampf(age-4.,0.,14.)*18.
			var tip=foot+dir*(1.-exp(-.18*age))*(257.+j%2*70.)
			var alpha=1.-smoothstep(3.,17.,age)
			f.ribbon(wake_origin,wake_origin.lerp(tip,.52)+forward*92.,tip,11.,alpha*.62,GOLD)
			f.field(0,tip,Vector2(87.,37.),dir.angle(),alpha*.55,SUN)
	if age>=0.:
		for i in 7:
			var v=Vector2.from_angle(PI+(i+.1)*.48)
			f.ribbon(foot,foot+v*175.-Vector2(0,130.),foot+v*300.*(1.-exp(-age*.19)),7.,1.-smoothstep(2.,18.,age),GOLD)

func current(f):
	# Draw continuous streamlines in world space. Each filament leaves the victim and terminates in the palm.
	var sea=code==6
	var poison=num==27 or (num<0 and f.caster.head==46)
	var col=CYAN if sea else (Color("b4e672") if poison else IRIS)
	f.tint=col
	var gate=smoothstep(-2.,5.,t)*(1.-smoothstep(-1.,13.,age))
	if gate<.005:return
	var hand=f.caster.contact
	var chord=hand-end
	var v=chord.normalized().orthogonal()
	var b=clampf(t/6.,0.,1.)
	var hiss=1.-smoothstep(-6.,3.,age)
	var count=11 if sea else 8
	for j in count:
		var a=sin(j*2.39)
		var offset=Vector2(a*92.,cos(j*2.39)*138.)
		var at=end+offset*(1.-.43*f.q)
		var u=fposmod(t*(.043+.004*(j%3))+j*.327,1.)
		var wave=(47. if sea else 27.)*sin(j*4.+t*.17)+a*58.
		var p=at.lerp(hand,u)+v*wave*sin(PI*u)
		var w=maxf(0.,u-.31)
		var pre=at.lerp(hand,w)+v*wave*sin(PI*w)
		var m=.5*(u+w)
		var ctrl=at.lerp(hand,m)+v*wave*sin(PI*m)
		var bright=gate*sin(PI*u)*b
		f.ribbon(pre,ctrl,p,9.5 if sea else 6.,bright*.86,col)
		f.ribbon(pre+v*4.,ctrl+v*3.,p,2.2,bright,WHITE)
		f.field(0,p,Vector2(38.,19.),chord.angle(),bright*.65,col)
		if j%2==0:
			f.ribbon(at,at.lerp(hand,.46)+v*wave,hand,4.,.32*gate*b,col)
			var h=at.lerp(hand,.16+.17*sin(j+t*.18))
			f.field(13,h,Vector2(122.,53.),chord.angle(),.80*gate*hiss,col,Color("0c1533"))
		if j<3:
			f.field(11,end+offset*.6+chord.normalized()*36.*sin(t*.17+j),Vector2(79.,118.),a*.39,gate*.76*hiss,col,INK)
	contact(f,hand,col,gate*(.48+.5*f.q),156.)
	if age>=0.:
		for i in 4:
			var drift=Vector2(sin(i*7.31)*72.,-age*5.+i*21.)
			f.field(10,hand+drift,Vector2(68.,83.),.0,gate*.33,col,INK)

func pulse(f,n,col,dt,reach,twist):
	var power=smoothstep(-12.,-3.,dt)*(1.-smoothstep(0.,13.,dt))
	if power<.01:return
	for j in n:
		var ray=Vector2.from_angle(j*TAU/n+t*.028*twist)
		var y=ray*Vector2(1.,.65)*reach
		var u=clampf((dt+11.)/11.,0.,1.)
		var a=end+y*(1.-u*.4)
		var b=end+y*(1.-u)
		if dt>0.:b=end-ray*minf(132.,dt*13.)
		f.ribbon(a,a.lerp(b,.5)+ray.orthogonal()*twist*47.,b,8.,power*.75,col)

func needles(f,k,col):
	if t<f.caster.takeoff or age>=7.:return
	var width=59. if k<5 else 194.
	for i in k:
		var dt=age+i%5*1.4
		var u=smoothstep(-10.,0.,dt)
		var w=sin(i*15.61+1.2)
		var target=end+across*w*46.
		var s=origin+across*w*width*sin(PI*u)
		var tip=s.lerp(target,u)
		var a=smoothstep(-13.,-8.,dt)*(1.-smoothstep(0.,6.,dt))
		if a<.01:continue
		var blade=(tip-s).normalized()
		f.ribbon(tip-blade*106.,tip-blade*23.,tip,3.8,a,col)
		f.field(0,tip,Vector2(39.,16.),blade.angle(),a*.86,col)
		if code==44:
			var root=origin.lerp(s,.5)
			f.ribbon(root,root.lerp(tip,.58)+across*w*98.,tip,2.9,a*.68,RED)

func petals(f,at,col,n,life):
	f.impact.bloom(f,at,life,col,n,171.,f.dir*48.)

func music(f):
	var lift=smoothstep(-2.,4.,t)*(1.-smoothstep(0.,9.,age))
	if lift<.01:return
	for j in 6:
		var u=fposmod(t*.032+j*.18,1.)
		var p=origin.lerp(end,u)
		var rad=48.+119.*u
		var v=across*rad
		var a=lift*sin(u*PI)
		f.ribbon(p-v,p+forward*rad*1.3,p+v,6.,a*.73,JADE if j%2 else GOLD)
		f.ribbon(p-v*.84,p+forward*rad*1.16,p+v*.84,2.4,a*.59,WHITE)
	if code==50:petals(f,end,JADE,21,age+8.)

func seal(f,kind):
	var dt=age
	var a=smoothstep(-12.,-6.,dt)*(1.-smoothstep(-2.,1.,dt))
	if a<.01:return
	var launch=origin if f.caster.style==1 else f.caster.home+f.cast_tip
	var u=clampf(1.+dt/maxf(3.,f.flight),0.,1.)
	var p=launch.lerp(end,u)
	if kind==12:p.y-=sin(PI*u)*63.
	var side=sign_x
	var rot=atan2(forward.y,absf(forward.x))*side
	var face=rot*.72 if kind in [12,14,15] else 0.
	var size=lerpf(96.,327.,smoothstep(-9.,-1.,dt))
	brush(f,kind,p-forward*size*.13,size,a*.93,face,side,smoothstep(-3.,1.,dt),.34)
	contact(f,p,f.tint,.62*a)

func rays(f):
	# Pulsed sword qi from the actual fingertip. A line-area cast shares its six paths.
	for j in 6:
		var dt=age+(5-j)*3.3
		if dt< -10. or dt>8.:continue
		var q=clampf((dt+8.)/8.,0.,1.)
		var fade=smoothstep(-10.,-7.,dt)*(1.-smoothstep(.1,7.,dt))
		var col=[Color("82eeff"),GOLD,ROSE,JADE,IRIS,RED][j]
		var h=across*(j-2.5)*64.
		var point=origin.lerp(end,q)+h*sin(PI*q)*.48
		f.ribbon(origin,origin.lerp(point,.49)+h*q,point,22.,fade*.38,col)
		f.ribbon(origin,origin.lerp(point,.49)+h*q,point,5.6,fade,col)
		contact(f,point,col,fade*.93,114.)
		if dt>0.:
			var far=end+forward*(95.+dt*19.)
			f.ribbon(end,end.lerp(far,.48)-h*.1,far,7.,fade,col)
			f.field(0,end,Vector2(93.,161.),forward.angle(),fade*.68,col)

func sword_school(f):
	var school=num-31 if num>=31 and num<=41 else f.caster.head
	var hue=[JADE,Color("a6e396"),CYAN,ROSE,SUN,Color("ee8059"),WHITE,IRIS,GOLD,Color("97cbff"),Color("78ffe4")][posmod(school,11)]
	if num==33:burst(f,6,273.,age,hue,.6)
	elif num==34 or (num<0 and f.caster.head==83):petals(f,end,ROSE,21,age+5.)
	elif num==35 or (num<0 and f.caster.head==85):burst(f,10,273.,age)
	elif num==41 or (num<0 and f.caster.head==76):
		pulse(f,2,JADE,age,175.,2.3)
	elif num==89 or (num<0 and f.caster.head==86):petals(f,end,JADE,20,age+8.)
	var a=1.-smoothstep(0.,10.,age)
	var tip=f.caster.home+f.cast_tip
	if t<0. or age>10.:return
	for j in 3:
		var side=across*(j-1)
		var u=clampf(1.+(age+2.*j)/9.,0.,1.)
		var p=tip.lerp(end,u)
		f.ribbon(tip.lerp(p,smoothstep(-4.,6.,age)),tip.lerp(p,.45)+side*48.,p+side*9.,6.,a*.73,hue)

func area(f):
	# Every peripheral cell has its own arrival. Draw a leading edge across the actual affected footprint.
	if route.is_empty():return
	for i in route.size():
		var tile=route[i]
		var dt=age+f.delay-tile[1]
		if dt< -12. or dt>14.:continue
		var pos=tile[0]
		var edge=pos-foot
		var a=smoothstep(-12.,-2.,dt)*(1.-smoothstep(.1,12.,dt))
		var dir=edge.normalized()
		var hy=dir.orthogonal()
		var u=clampf((dt+10.)*.091,0.,1.)
		var h=pos-Vector2(0.,26.)+dir*(u-.94)*110.
		var col=f.tint.lerp(WHITE,.31)
		f.ribbon(h-hy*67.,h+dir*18.,h+hy*67.,7.,a*.61,col)
		if tile[2] or i%3==0:
			var p=pos-Vector2(0.,188.)
			var bridge=origin.lerp(p,u)
			var side=across*37.*sin(i*5.23)
			var tail=origin.lerp(bridge,.42+.57*smoothstep(-2.,9.,dt))
			f.ribbon(tail,tail.lerp(bridge,.52)+side,bridge,5.,a*.52,f.tint)

func satellite(f):
	# No additional dragon, sword array, or body-sized explosion per grid cell.
	var dt=age
	var a=smoothstep(-5.,0.,dt)*(1.-smoothstep(2.,19.,dt))
	if a<=.006:return
	var victim=focus
	var strength=.95 if victim else .39
	var col=f.tint
	f.light=a*strength
	f.lamp=end
	f.field(0,foot,Vector2(152.,74.)*(1.+f.span*.038),0.,a*strength,col,f.DARK,0)
	var d=Vector2.from_angle(f.seed)
	var top=end if victim else foot-Vector2(0.,68.)
	if victim:
		f.field(0,top,Vector2(147.,117.),0.,a*.82,col)
		if code in [8,18,17,2] and num not in [4,5,77]:
			burst(f,6,250.,dt,Color.WHITE,.65)
		elif (code in [7,31,49,52] or num==92) and num not in [9,14,18,19,46,86,88,91]:burst(f,7,248.,dt,Color.WHITE,.65)
		elif code in [46,24,47,25,33,44,50]:
			f.ribbon(top-d*164.,top,top+d*159.,15.,a*.91,WHITE)
		else:pulse(f,5,col,dt,124.,.7)
	for j in (11 if victim else 3):
		var v=Vector2.from_angle(j*2.4+f.seed)
		var p=top+v*(19.+minf(137.,maxf(0.,dt)*14.))
		f.ribbon(p,p+v*16.,p+v*(38.+j*3.),5.,a*strength,col)


func accents(f):
	var k=f.caster.head
	# Shared effect numbers keep the DOS timing. Resolve the actual move before adding its identifying gesture.
	if num==83 or (num<0 and k==34 and code==27):
		music(f)
		return
	if num==91 or (num<0 and k==13 and f.caster.style==4):
		var mouth=f.caster.home-Vector2(0.,318.)
		for j in 6:
			var u=smoothstep(0.,hit,t-j*2.3)
			var p=mouth.lerp(end,u)
			var v=across*(45.+u*205.)
			f.ribbon(p-v,p+forward*201.*u,p+v,14.,sin(PI*u)*.94,GOLD)
		burst(f,10,399.,age)
		return
	match code:
		0,36:
			var hue=ROSE if code==0 else JADE
			for j in 7:
				var z=fposmod(t*.027+j*.143,1.)
				var root=foot+Vector2(105.*sin(7.2*j),0.)
				var tip=root+Vector2(37.*cos(j*19.+z*4.),-z*389.)
				var tail=root.lerp(tip,.55)
				f.ribbon(tail,tail.lerp(tip,.52)+Vector2(sin(j)*32.,0),tip,5.,amp*sin(PI*z)*.78,hue)
				f.field(0,tip,Vector2(42.,42.),.0,amp*sin(PI*z)*.65,hue)
			f.field(10,foot-Vector2(0.,48.+176.*f.q),Vector2(115.,152.),0.,.48*amp,hue,INK)
			petals(f,end,ROSE if code==0 else CYAN,22,age+11.)
		1,2,8,17:
			burst(f,6,[305.,464.,387.,260.][[1,2,8,17].find(code)],t*.47 if code==2 and age<0. else age+hit*.47 if code==2 else age,Color("c3cfff") if code==17 else Color.WHITE)
			if code==8 and age> -3.:f.field(11,end+Vector2(0.,-3.*age),Vector2(134.,164.),0.,amp*.54,JADE,Color("05274c"))
			if code==17:needles(f,1,IRIS)
		3:pass
		4:burst(f,7,426.,age)
		5,6:current(f)
		7:dragon(f)
		9:
			seal(f,13)
			burst(f,10,514.,age)
		10:
			var w=1.-smoothstep(0.,11.,age)
			var h=end+Vector2(0.,clampf(age,-8.,6.)*26.)
			if age> -10.:
				f.ribbon(h-Vector2(41.*sign_x,352.),h,h+Vector2(18.*sign_x,151.),54.,w*.82,SUN)
				f.field(7,h,Vector2(42.,301.),-.13*sign_x,w,GOLD,INK)
			burst(f,10,536.,age)
		11:
			if num==42:petals(f,end,ROSE,58,age+13.)
			elif num==44:burst(f,6,329.,age)
			elif num==80 or k==32:burst(f,9,301.,age,Color("8585bc"))
			elif num==87 or k==56:
				petals(f,end,JADE,22,age+7.)
				f.arc(end,.23,187.,88.,3.1,-2.55,14.,amp*.7,JADE)
			elif num==63 or k==37:pulse(f,5,RED,age,157.,-1.)
			else:pulse(f,3,SUN,age,103.,.63)
		12:
			if f.caster.spec.mode=="beast":burst(f,10,214.,age)
			elif num==1 or k==0:burst(f,10,263.,age,Color.WHITE,.66)
			else:pulse(f,3,GOLD,age,91.,.3)
		13:burst(f,9,416.,age+4.,Color("6769a2"))
		14:seal(f,14)
		15:
			seal(f,12)
			burst(f,8,329.,age,Color("97ffb3"))
		16:
			var prev=Vector2.ZERO
			var points=[[-184,-77],[-133,-4],[-53,-50],[-67,-125],[41,-156],[121,-124],[190,-135]]
			for j in 7:
				var p=end+Vector2(points[j][0]*sign_x,points[j][1])*(1.-smoothstep(-10.,0.,age))
				if j>0:f.ribbon(prev,prev.lerp(p,.5),p,3.1,amp*.77,SUN)
				prev=p
				if j%2==0:blades(f,j,(end-p).angle(),0.,.63,5.-j)
		18:
			if num==4 or k==61:seal(f,15)
			elif num in [5,77] or k in [47,87]:burst(f,11,337.,age)
			else:burst(f,6,330.,age)
		19:
			var dt=t-f.caster.takeoff
			var h=origin.lerp(end,clampf(dt/f.flight,0.,1.))
			var a=smoothstep(-1.,1.,dt)*(1.-smoothstep(-1.,5.,age))
			f.ribbon(origin,origin.lerp(h,.44),h,7.,a,SUN)
			contact(f,h,SUN,.84*a,85.)
			pulse(f,6,SUN,age,140.,.45)
		20:burst(f,10,199.,age,Color.WHITE,.58)
		21,28:
			if t>1.:
				for j in 2:
					var p=f.lamp+Vector2.from_angle(.15*t+j*PI)*86.
					f.ribbon(f.lamp,p+Vector2.from_angle(.15*t+j*PI+1.3)*106.,p,9.,amp*.72,WHITE if j==0 else JADE)
			if code==28:burst(f,8,368.,age,Color.WHITE,.63)
		22:
			if num==51 or k==51:blades(f,2,forward.angle()+.28,44.,.88)
			elif num==9 or k==12:
				for j in 3:
					var p=end+across*(j-1)*29.
					f.ribbon(p-forward*103.-Vector2(0.,85.),p,p+forward*91.+Vector2(0.,79.),10.,amp,GOLD)
			else:burst(f,7,344.,age)
		23:
			if item<0:needles(f,3,IRIS)
		24:sword_school(f)
		25:
			for i in 3:blades(f,i,PI*.5+.19*(i-1),44.*(i-1),.91,9.-i*4.)
		26:
			if num==92:
				for j in 9:
					var a=j*TAU/9.+t*.033
					var p=end+Vector2.from_angle(a)*188.*(1.-smoothstep(-9.,0.,age))
					f.field(1,p,Vector2.ONE*62.,a,amp*.93,GOLD)
				burst(f,7,458.,age)
			elif num==88 or k==62:
				for j in 5:
					var h=origin.lerp(end,f.q)+Vector2.from_angle(j*TAU/5.+.12*t)*101.*sin(PI*f.q)
					if age<0.:f.arc(h,t*.23,56.,44.,.1,5.7,10.,amp*.9,GOLD)
			elif num in [50,59]:blades(f,1,forward.angle(),24.,1.)
			else:pass
		27:
			if num==14:
				for i in 7:
					var a=(i-3)*.46
					var p=end+Vector2(sin(a),-cos(a))*172.*(1.-smoothstep(-6.,3.,age))
					brush(f,16,p,203.,amp*.67,a,sign_x,smoothstep(0.,14.,age),.31)
			elif num==78:burst(f,10,310.,age)
			elif not f.caster.custom:pulse(f,4,GOLD,age,134.,1.1)
		29:pass
		30:
			if item<0:needles(f,7,JADE)
			burst(f,11,315.,age,Color.WHITE,.63)
		31:
			# Six separate jets travel from the two hands, never six copies of a palm at the target.
			f.tint=GOLD
			for i in 6:
				var dt=age+(5-i)*1.63
				var scale_f=smoothstep(-10.,-6.,dt)*(1.-smoothstep(0.,4.,dt))
				var h=across*(i-2.5)*46.
				var u=clampf(1.+dt/7.,0.,1.)
				var p=origin.lerp(end,u)+h*sin(PI*u)
				var v=origin.lerp(p,smoothstep(-2.,4.,dt))
				f.ribbon(v,v.lerp(p,.5)+h*.43,p,12.,scale_f*.85,SUN if i%2 else GOLD)
				f.field(0,p,Vector2(69.,55.),forward.angle(),scale_f*.78,GOLD)
			burst(f,7,265.,age)
		32:
			for i in 7:
				var dt=age+i*3.
				var col=[IRIS,JADE,RED,CYAN,GOLD,ROSE,WHITE][i]
				var p=end+Vector2.from_angle(i*TAU/7.)*85.
				var u=smoothstep(-6.,0.,dt)
				var a=smoothstep(-8.,-4.,dt)*(1.-smoothstep(0.,6.,dt))
				f.ribbon(origin,origin.lerp(p,.6)+across*sin(i*8.)*116.,origin.lerp(p,u),12.,a,col)
				f.field(0,p,Vector2.ONE*105.,0.,u*a,col)
		33:rays(f)
		34:
			if k==33 or num==81:
				for i in 7:
					var offset=(i-3)*31.
					for v in [Vector2(1,.5),Vector2(-1,.5)]:
						var p=foot+v*offset
						var u=Vector2(-v.x,v.y)*93.
						f.ribbon(p-u,p,p+u,2.,amp*.63,GOLD)
			else:pulse(f,4,RED,age,154.,1.72)
		35:
			if k==44 or num==82:
				for v in [-1.,1.]:blades(f,2,forward.angle()+v*.67,v*50.,.76)
			else:burst(f,10,255.,age)
		37:
			if k==98 or num==84:burst(f,11,301.,age)
			else:
				for j in 2:blades(f,j,forward.angle()+(j-.5)*1.89,0.,.94,j*6.)
		38:burst(f,8,353.,age)
		39:
			if num==86:burst(f,10,409.,age)
			else:
				f.tint=IRIS
				var push=smoothstep(-6.,0.,age)
				var palm=origin.lerp(end,push)
				var side=forward.orthogonal()
				for j in 6:
					var jitter=sin(j*7.9+t*.14)
					var tail=origin+side*27.*jitter
					var band=tail.lerp(palm,.5)+side*37.*sin(j*4.)
					if age<3.:f.ribbon(tail,band,palm,12.,amp*.66,IRIS)
					var lift=end+forward*maxf(0.,age)*(5.+j)+Vector2(0.,jitter*62.-maxf(0.,age)*4.)
					if age>=0.:f.field(11,lift,Vector2(93.,151.),forward.angle(),.65*(1.-smoothstep(0.,21.,age)),IRIS,INK)
				if age>=0.:burst(f,9,323.,age)
				petals(f,end,IRIS,29,age+9.)
				brush(f,16,origin.lerp(end,smoothstep(-6.,0.,age)),216.,smoothstep(-8.,-4.,age)*(1.-smoothstep(-2.,1.,age)),sign_x*.97,sign_x,.0,.1,Color(.48,.38,1.))
		40:
			if num==16:burst(f,6,421.,age)
			else:burst(f,8,457.,age)
		41:pulse(f,2,WHITE,age,249.,3.4)
		42:
			if num==10:pulse(f,4,JADE,age,198.,2.)
			elif num==64:burst(f,8,298.,age)
			else:petals(f,end,CYAN,17,age+5.)
		43:burst(f,6,262.,age)
		44:
			# Silk, needle impacts and the unfolding flower share one layered animation.
			pass
		45:pulse(f,5,CYAN,age,177.,2.6)
		46:
			for j in 9:
				var theta=(j-4)*.39*sign_x
				blades(f,j,PI*.5+theta,25.*(j-4),.89,absf(j-4)*2.15)
			burst(f,10,414.,age)
		47:
			if num==52 or k==6:
				blades(f,0,1.44,0.,1.47)
				burst(f,6,335.,age)
			else:
				petals(f,end,ROSE,32,age+11.)
				for j in 2:blades(f,j,forward.angle()+(j-.5)*1.38,0.,.89,j*8.)
		48:pulse(f,4,CYAN,age,181.,.67)
		49:
			burst(f,7,320.,age)
		50:music(f)
		51:
			needles(f,9,RED)
			petals(f,end,RED,22,age+5.)
		52:burst(f,7,344.,age)


func direct(f):
	used=0
	t=f.now
	hit=f.hit
	age=f.age
	code=f.code
	forward=f.dir
	across=forward.orthogonal()
	sign_x=f.axis.x
	origin=f.effect_contact
	foot=f.target_feet
	end=f.dest
	amp=smoothstep(0.,minf(7.,hit*.33),t)*(1.-smoothstep(1.,16.,age))
	if not f.primary:
		f.dim*=.68
		f.light=0.
		satellite(f)
		finish()
		return true
	if f.primary and not route.is_empty() and f.delay>0. and f.now+f.delay>=f.caster.takeoff and f.now<6.:
		var rise=smoothstep(0.,6.,f.now+f.delay-f.caster.takeoff)*(1.-smoothstep(0.,6.,f.now))
		for j in 6:
			var v=Vector2.from_angle(TAU*j/6.+(f.now+f.delay)*.067)
			f.ribbon(origin+v*95.,origin+v.orthogonal()*73.,origin,7.,rise*.78,f.tint)
		contact(f,origin,f.tint,rise*.76)
	var separate=specialty(f)
	var composed=code in [5,6,7,9,10,15,16,19,31,32,33,39,44,46] or num in [14,91,92]
	if not composed and not separate and t>=f.caster.takeoff and age<38.:accents(f)
	if f.primary:area(f)
	finish()
	return separate or code in [5,6,7,9,10,15,16,19,26,31,32,33,39,44,46] or num in [83,91,51,9,92,88,16,14] or (num<0 and ((f.caster.head==13 and f.caster.style==4) or (f.caster.head in [12,51] and code==22) or (f.caster.head==34 and code==27)))


func missile(f):
	# IDs are item slots, separate from skill IDs. Spin and trails use local elapsed time only.
	if f.now<f.caster.takeoff or age>=0.:return
	var p=f.loc
	var g=f.pigment
	var d=forward
	var v=across
	var rot=(t-f.caster.takeoff)*.43
	if item==100 or code==3:
		d=Vector2(.13*sign_x,1.).normalized()
		v=d.orthogonal()
	if item==96:
		g.draw_colored_polygon([p-v*12.,p+d*19.,p+v*11.,p-d*15.+v*5.],Color("6e5648"))
		g.draw_line(p-v*11.,p+d*18.,Color("c5b7a2"),4.,true)
	elif item==97:
		g.draw_arc(p,19.,0.,TAU,32,GOLD,11.,true)
		g.draw_arc(p,22.,rot,rot+2.1,18,WHITE,4.,true)
		for j in 4:
			var u=Vector2.from_angle(rot+j*PI*.5)
			g.draw_line(p+u*8.+u.orthogonal()*8.,p+u*8.-u.orthogonal()*8.,SUN,3.,true)
	elif item==99:
		g.draw_circle(p,14.,Color("833325"))
		g.draw_circle(p-v*4.,9.,GOLD)
		g.draw_circle(p-v*6.-d*3.,4.,WHITE)
	elif item==101 or code==4:
		g.draw_circle(p,23.,Color("342724"))
		g.draw_arc(p,19.,rot,rot+2.4,24,Color("c29666"),4.,true)
		g.draw_line(p-v*17.,p-v*33.-d*11.,SUN,4.,true)
		g.draw_circle(p-v*33.-d*11.,5.,WHITE)
	elif item==102:
		for j in 5:
			var u=Vector2.from_angle(rot+TAU*j/5.)
			g.draw_colored_polygon([p-u.orthogonal()*8.,p+u.orthogonal()*8.,p+u*35.],Color("cce288"))
	elif item in [103,104,105]:
		var col={103:GOLD,104:CYAN,105:RED}[item]
		for j in range(-1,2):
			var pt=p+v*j*15.
			g.draw_line(pt+d*35.,pt-d*34.,Color("2a1a26") if item==105 else WHITE,3.,true)
			g.draw_line(pt-d*32.,pt-d*47.,col,5.,true)
	else:
		g.draw_colored_polygon([p+d*52.,p+v*10.,p-d*30.,p-v*9.],GOLD if code==3 else WHITE)
		g.draw_line(p,p-d*50.,Color("802332"),6.,true)


func specialty(f):
	var who=f.caster.head
	var sinuous=num in [69,77,78] or num<0 and who in [87,97,25] and f.caster.style==4
	var beast=num in [75,76,84] or num<0 and who in [100,101,98,102]
	var staff=num in [70,71,73,80,82,85,86,87] or num<0 and who in [15,32,44,56,71,88,91,93]
	if not sinuous and not beast and not staff and not num in [4,5,10,16,21,72] and code!=41:return false
	var col=GOLD
	var path=clampf(1.+age/7.,0.,1.)
	var stage=smoothstep(-9.,-4.,age)*(1.-smoothstep(1.,9.,age))
	if sinuous:
		var poison=num==77 or num<0 and who in [25,87]
		f.tint=JADE if poison else GOLD
		if age>=0.:burst(f,11 if poison else 10,240.,age,Color.WHITE,.64)
		if age>=-4. and age<8.:
			var top=end+forward*maxf(0.,age*8.)
			f.ribbon(end-across*102.,top+forward*54.,end+across*127.,8.,stage*.92,f.tint)
		return true
	if beast:
		var bite=who==100 or num==75
		var fang=end+Vector2(0.,88.)
		var base=f.caster.position+Vector2(sign_x*(127. if bite else 153.),-81.)
		if stage>.01:
			for j in [-1.,1.]:
				var v=across*j
				var jaw=fang+v*(1.-smoothstep(-6.,1.,age))*83.
				var p=base.lerp(jaw,path)
				var hue=WHITE if bite else JADE
				f.ribbon(base.lerp(p,.36+.61*smoothstep(0.,6.,age)),base.lerp(p,.78)+v*44.,p,6.,stage*.64,hue)
				if age> -3.:f.ribbon(jaw+v*45.,jaw+forward*37.,jaw-v*11.,11.,stage*.86,hue)
			contact(f,fang,WHITE,.61*stage)
		if age>=0.:burst(f,10 if bite else 11,222.,age,Color.WHITE,.63)
		return true
	if staff:
		var giant=who==44 or num==82
		var staff_head=f.caster.home+f.cast_tip
		if staff_head.distance_to(f.caster.home)>522. or (staff_head-origin).dot(forward)< -28.:staff_head=origin
		if num==87 or who==56:col=JADE
		if num==80 or who==32:col=GOLD
		f.tint=col
		if giant:
			for j in [-1.,1.]:
				var edge=across*j
				var gap=103.*(1.-path)
				var center=staff_head.lerp(end,path)
				var h=center+edge*gap
				f.ribbon(h-forward*129.+edge*23.,h+edge*36.,h+forward*94.-edge*44.,14.,stage,WHITE)
				f.ribbon(h-forward*113.,h+edge*31.,h+forward*95.-edge*32.,5.,stage,RED)
			return true
		var thrust=who in [32,88,93,91] or num==71
		var sweep=across*(0. if thrust else 114.)*sign_x
		var point=staff_head.lerp(end,path)+sweep*sin(path*PI)
		var base=staff_head.lerp(point,smoothstep(0.,8.,age)*.97)
		f.ribbon(base,base.lerp(point,.56)+sweep*.73,point,14.,stage*.68,col)
		f.ribbon(base+across*6.,base.lerp(point,.56)+sweep*.69,point,3.3,stage,WHITE)
		if not thrust:f.ribbon(end-sweep*.88,end+forward*86.,end+sweep*.88,11.,stage*path,col)
		contact(f,point,col,.68*stage)
		if who==56:petals(f,end,JADE,15,age+4.)
		elif who==32:burst(f,9,291.,age)
		else:burst(f,10,258.,age,Color.WHITE,.65)
		return true
	if num==72:
		var point=origin.lerp(end,path)-Vector2(0.,sin(PI*path)*119.)
		contact(f,point,RED,stage,93.)
		if age>=0.:burst(f,7,369.,age)
		return true
	if num==4:
		pass
		return true
	if num==5 or num==16:
		var hue=JADE if num==5 else CYAN
		var u=clampf(1.+age/f.flight,0.,1.)
		var pos=origin.lerp(end,u)
		for j in 3:
			var v=across*float(j-1)*33.
			f.ribbon(origin.lerp(pos,smoothstep(0.,4.,age)),origin.lerp(pos,.45)+v,pos,8.,stage,hue)
		contact(f,pos,hue,stage*.83)
		burst(f,11 if num==5 else 6,356.,age)
		return true
	# Empty Fist borrows the opponent's momentum, then returns the opposing wave.
	var feather=code==41
	var lead=origin.lerp(end,path)
	var color=CYAN if feather else JADE
	for i in [-1.,1.]:
		var offset=across*i*(108. if feather else 61.)*path
		var start=origin.lerp(lead,.94*smoothstep(1.,9.,age))
		f.ribbon(start,start.lerp(lead,.56)+offset,lead,10.,stage*.78,color)
		var drift=forward*(41.+8.*age)*i
		if age> -2.:f.ribbon(end-offset+drift,end-drift,end+offset+drift,6.,stage*.75,WHITE)
	contact(f,lead,color,stage*.59,97.)
	return true

