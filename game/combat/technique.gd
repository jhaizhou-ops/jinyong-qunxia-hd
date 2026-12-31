extends Node2D
## One impact instance per affected tile, local clock in 60 Hz ticks.
const Fog=preload("res://combat/matter.gdshader")
const Palm=preload("res://combat/palm.gd")
const GOLD=Color("ffbc42")
const JADE=Color("5feedd")
const ICE=Color("64cafa")
const FIRE=Color("ff7323")
const WHITE=Color("fffae1")
const RED=Color("ec3940")
const LILAC=Color("a68bff")
const DARK=Color("161426")
const TONES=[Color("ff80af"),ICE,ICE,GOLD,FIRE,LILAC,ICE,FIRE,ICE,FIRE,FIRE,RED,GOLD,Color("8094bf"),RED,JADE,GOLD,ICE,ICE,GOLD,GOLD,Color("b5f5ff"),FIRE,LILAC,GOLD,ICE,FIRE,GOLD,JADE,GOLD,Color("aadb55"),FIRE,LILAC,JADE,RED,RED,ICE,RED,WHITE,FIRE,GOLD,GOLD,GOLD,JADE,FIRE,ICE,FIRE,ICE,WHITE,FIRE,ICE,RED,FIRE]
const BLEED=[11,12,13,14,15,16,17,28,29,33,34,35,37,41,42,43,47,48,50,51]
var path_fx=preload("res://combat/school_path.gd").new()
var legend=preload("res://combat/legend.gd").new()
var impact=preload("res://combat/impacts.gd").new()
var brushwork=preload("res://combat/brushwork.gd").new()
const Dragon=preload("res://combat/dragon/library.gd")
const Repertoire=preload("res://combat/repertoire.gd")
var dragon_magic=-1
var logical_magic=-1
const Signature=preload("res://combat/signatures.gd")
var master
var light_limit=1.
var simplified=false
var formation
var sequence
var code:int
var caster
var dest:Vector2
var dir:Vector2
var axis:Vector2
var loc:Vector2
var src:Vector2
var lamp:Vector2
var light=0.
var tint:Color
var now:float
var hit:float
var age:float
var q:float
var target_feet:Vector2
var pool=[]
var count=0
var strokes=[]
var pigment:Node2D
var glow:Node2D
var palm
var seed=0.
var dim=0.
var force=0.
var span=0.
var delay=0.
var flight=0.
var travel=0.
var primary=true
var field_level=1.
var floor_only=false
var local_only=false
var surface_id=-1
var emphasis=1.
var radius=0.

var cast_tip=Vector2.ZERO
var effect_contact=Vector2.ZERO
var ribbons=[]
var leading_time=-1000.
var leading_push=0.
var leading_location=Vector2.ZERO

func arrival_time():
	if caster.custom and code in [21,27]:return 0.
	if is_hand_strike():return caster.takeoff+flight
	if code in [18,27] and not caster.custom and caster.spec.mode not in ["whip","music"]:return caster.takeoff+flight
	return hit

func is_hand_strike():
	return caster.style==1 and not caster.custom and code in [11,12,34] and caster.spec.mode!="beast"

func ribbon(tail:Vector2,knee:Vector2,head:Vector2,width:float,alpha:float,hue:Color):
	if alpha<=.004 or tail.distance_squared_to(head)<9.:return
	ribbons.append([tail,knee,head,width,alpha,hue])

var trail_pass
func submit_trails():
	if trail_pass==null:
		if ribbons.is_empty():return
		trail_pass=preload("res://combat/release/trails.gd").new()
		glow.add_child(trail_pass)
	trail_pass.submit(ribbons)

func strike():
	# Freeze the launch socket at release. A changing recovery pose cannot steer a flying strike.
	var start=effect_contact
	var end=dest
	if caster.spec.mode=="kick" and now>10.:
		var finish=caster.keyframes[4]
		start=caster.home+caster.registered_point(finish,int(finish.hand))+caster.direction*12.
		var f=clampf(1.+age/flight,0.,1.)
		if age<0. and age>=-flight:
			var p=start.lerp(end,f)
			for j in 5:
				var side=dir.orthogonal()*sin(j*5.7)
				ribbon(start+side*12.,start.lerp(p,.56)+side*31.,p,9.,.61,GOLD)
			field(0,p,Vector2.ONE*89.,0.,.91,GOLD)
			lamp=p
			light=maxf(light,.9)
	var dt=now-caster.takeoff
	var u=clampf(dt/flight,0.,1.)
	var mid=start.lerp(end,u)
	var side=(end-start).normalized().orthogonal()
	var power=smoothstep(-.66,.3,dt)*(1.-smoothstep(flight,flight+2.3,dt))
	if power>.01:
		var base=start.lerp(mid,.2+.8*smoothstep(flight,flight+2.,dt))
		for j in 8:
			var drift=sin(j*2.4+dt*.13)
			var w=side*drift
			ribbon(base+w*23.,base.lerp(mid,.55)+w*47.,mid+w*13.,6.+j%3,power*.69,WHITE if j%2 else GOLD)
		field(0,mid,Vector2(83.,52.),dir.angle(),power*.96,GOLD)
		lamp=mid
		light=maxf(light,.8*power)
	if leading_time>=0. and leading_time<10.:
		for j in 10:
			var h=Vector2.from_angle(dir.angle()+sin(8.3*j)*1.38)
			var distance=(56.+(j%4)*21.)*(1.-exp(-leading_time*.5))
			ribbon(end+h*distance*.17,end+h*distance*.64+side*9.,end+h*distance,6.,leading_push*.77,GOLD)
		field(0,end,Vector2(148.,96.),dir.angle(),leading_push*1.03,GOLD)
	# The release is a body blow. Leave a short pressure wake instead of a sword crescent.
	if age> -4.:
		var p=dest+dir*clampf(age,0.,6.)*10.
		field(0,p,Vector2(143.,106.),dir.angle(),smoothstep(-4.,0.,age)*(1.-smoothstep(1.,8.,age)),GOLD)

func foot_sweep():
	var a=now-caster.takeoff
	if a<0. or a>8.:return
	var root=caster.home
	var lead=caster.emission
	var point=root+lead
	var side=signf(lead.x)
	var pivot=root+Vector2(0.,-188.)
	var factor=smoothstep(-.1,.22,a)*(1.-smoothstep(.8,7.,a))
	var s=pivot+Vector2(side*45.,131.)
	var ctrl=pivot+Vector2(300.*side,48.)
	for j in 6:
		var spread=sin(j*7.1)*10.
		ribbon(s+Vector2(0.,j*6.),ctrl+Vector2(side*spread,j*4.),point+Vector2(side*spread,j*1.3),13. if j==0 else 3.4,factor*(.86 if j==0 else .41),Color("b3eeff"))
	field(0,point,Vector2.ONE*87.,0.,factor*.73,ICE)


func setup(actor,point:Vector2,id:int,start_delay=0.,is_primary=true,target_height=217.,dragon=false):
	caster=actor
	dragon_magic=logical_magic if dragon else -1
	cast_tip=preload("res://combat/prop_points.gd").for_pose(actor)
	code=id
	primary=is_primary
	delay=start_delay
	dir=(point-actor.home).normalized()
	if dir.length_squared()<.1:dir=actor.direction.normalized()
	axis=Vector2(1 if dir.x>=0. else -1,1 if dir.y>=0. else -1)
	target_feet=point
	dest=point-Vector2(0,target_height)
	if dragon and logical_magic in preload("res://combat/dragon/variation.gd").VARIANTS:
		sequence=preload("res://combat/dragon/variation.gd").new()
		sequence.setup(self)
	elif id>52:
		sequence=preload("res://combat/dragon/sequence.gd").new()
		sequence.setup(self)
	else:
		tint=TONES[id]
		hit=actor.catalog.effects[str(id)].settle_frame
	seed=code*17.87+point.x*.015+point.y*.03
	flight=clampf(actor.home.distance_to(point)/106.,1.,8.)
	if primary:flight=actor.flight
	if floor_only or local_only:return
	if id==27 and caster.custom and primary:
		palm=Palm.new()
		palm.facing(actor)
		add_child(palm)
		return
	pigment=Node2D.new()
	pigment.z_index=5
	pigment.draw.connect(paint)
	add_child(pigment)
	glow=Node2D.new()
	glow.z_index=7
	var mat=CanvasItemMaterial.new()
	mat.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	glow.material=mat
	glow.draw.connect(sparkle)
	add_child(glow)

func field(mode:int,at:Vector2,r:Vector2,rot:float,alpha:float,c:Color,base=DARK,layer=4):
	if alpha<.005 or r.x<.5 or r.y<.5:return
	if count==pool.size():
		var v=ColorRect.new()
		v.size=Vector2(2.,2.)
		v.pivot_offset=Vector2.ONE
		v.mouse_filter=Control.MOUSE_FILTER_IGNORE
		v.material=ShaderMaterial.new()
		v.material.shader=Fog
		add_child(v)
		pool.append(v)
	var b=pool[count]
	count+=1
	b.visible=true
	b.z_index=layer
	b.position=at-Vector2.ONE
	b.rotation=rot
	b.scale=r
	var m=b.material
	m.set_shader_parameter("mode",mode)
	m.set_shader_parameter("intensity",alpha*field_level)
	m.set_shader_parameter("ink",Vector3(base.r,base.g,base.b))
	m.set_shader_parameter("light_tone",Vector3(c.r,c.g,c.b))
	m.set_shader_parameter("age",now)
	m.set_shader_parameter("seed",seed+float(count)*3.57)

func sample(tick:float):
	if local_only:
		now=tick-delay
		age=now-hit
		lamp=dest
		radius=158.
		light=emphasis*smoothstep(-2.,.5,age)*(1.-smoothstep(1.,10.,age))
		dim=0.
		legend.accent=light
		return
	_render(tick)
	if primary and not floor_only:
		if not master:
			if code==33 and brushwork.num==30:master=preload("res://combat/meridians.gd").new()
			elif Signature.accepts(self):master=Signature.new()
			elif Repertoire.resolve(self)>=0:master=Repertoire.new()
			if master:
				master.z_index=9
				add_child(master)
		if master:
			master.brightness=light_limit
			master.lite=simplified
			master.sample(self)
	if not floor_only and glow:submit_trails()

func _render(tick:float):
	if floor_only:
		now=tick-delay
		age=now-hit
		lamp=target_feet
		light=0.
		dim=0.
		return
	if sequence:
		sequence.sample(self,tick)
		return
	tint=TONES[code]
	path_fx.select(self)
	legacy(tick)
	legend.perform(self)
	light*=emphasis
	dim*=emphasis

func legacy(tick:float):
	now=tick-delay
	ribbons.clear()
	impact.clear()
	leading_time=now-arrival_time()
	leading_push=exp(-.23*leading_time) if leading_time>=0. and arrival_time()<hit else 0.
	age=now-hit
	span=maxf(age,0.)
	force=exp(-span*.176) if age>=0. else 0.
	dim=smoothstep(-12.,0.,now)*(1.-smoothstep(3.,27.,age))
	radius=365.*(1.-exp(-span*.18))
	if palm:
		palm.grip=caster.grip
		palm.sample(now-clampf(age,0.,3.),caster.position,target_feet,target_feet,[],flight,now)
		lamp=palm.lamp
		light=palm.light
		if age>=0.:radius=palm.SIZES[2]*(1.-exp(-.14*maxf(0.,age-3.)))
		return
	src=caster.contact
	if caster.current.get("weapon",false):
		src=caster.position+caster.tip
		if absf(now-caster.takeoff)<=1. and caster.style in [2,3,4]:src=caster.home+cast_tip
	if caster.spec.mode=="beast":src=caster.position+Vector2(115.*axis.x,-120.)
	if caster.head==80:src=caster.home+cast_tip
	var lead=caster.home+caster.travel_anchor
	effect_contact=lead
	if caster.head==80:effect_contact=src
	if caster.style==4 and caster.head in [15,32,34,56,62,71,88,91]:effect_contact=caster.home+cast_tip
	if caster.spec.mode=="beast":effect_contact=caster.home+Vector2(106.*axis.x,-117.)
	if caster.head==101:
		effect_contact=caster.home+Vector2(122.*axis.x,-98.)
	if caster.head==7 and caster.style==2:
		effect_contact=caster.home+caster.registered_point(caster.keyframes.back(),15)
		if now>=0. and now<6.:
			var v=effect_contact
			src=v
	if is_hand_strike():
		effect_contact=caster.home+caster.emission
		
	count=0
	strokes.clear()
	q=clampf((now+3.)/(hit+3.),0.,1.)
	travel=clampf((age+flight)/flight,0.,1.)
	var power=smoothstep(caster.start,-.5,now)*(1.-smoothstep(-3.,0.,age))
	lamp=dest
	light=force*.91+.24*power
	loc=dest
	# A move with a dedicated path owns the entire stroke, including the wind-up.
	# Do not leave the original projectile, hit flash or a stale pooled sprite behind.
	if path_fx.active:
		brushwork.used=0
		brushwork.finish()
		for node in pool:node.visible=false
		leading_push=0.
		light=0.
		pigment.queue_redraw()
		glow.queue_redraw()
		return
	if primary and code not in [0,1,3,4,23,30,36]:
		if age<0. and now<3.:
			var burst=power*(1.-smoothstep(-1.,3.,now)) if not is_hand_strike() else 0.
			field(0,src,Vector2.ONE*109.,0.,burst*.51,tint)
			if caster.style in [0,1] and not caster.custom and not is_hand_strike() and caster.spec.mode not in ["beast","whip"] and code in [8,17,18,27,38,40]:
				field(1,src,Vector2.ONE*42.,0.,burst*.71,tint)
		local_trail()
	if brushwork.num in [43,80] or code==13 or (code==11 and caster.head==32 and brushwork.num<0):
		for i in range(count,pool.size()):pool[i].visible=false
		pigment.queue_redraw()
		glow.queue_redraw()
		return
	var exclusive=brushwork.direct(self)
	impact.strike(self)
	if exclusive:
		if primary and age>=0.:
			field(0,dest,Vector2.ONE*(166.+force*62.),0.,force*.21,tint)
			field(0,target_feet,Vector2(312,104),0.,force*.21,tint,DARK,0)
		for i in range(count,pool.size()):pool[i].visible=false
		pigment.queue_redraw()
		glow.queue_redraw()
		return
	match code:
		0:
			var lift=smoothstep(0.,hit+14.,now)
			loc=dest+Vector2(0,-163.*lift)
			field(0,loc,Vector2(67.,115.),0.,dim*.53,Color("ffabb9"))
		1,2,8,17: frost()
		3,4,23,30: hidden()
		5,6: thunder()
		7,10,22,46,52: flames()
		9,26,31,39: eruption()
		11,12,13,14,20,24,25,29,34,35,37,42,43,45,47,48,49,50,51: cuts()
		15,18,27,32,38,40: pressure()
		16,33,41: constellation()
		19,44:
			var hi=1.-smoothstep(3.,20.,age)
			var l=470.*smoothstep(-4.,hit-4.,now)
			field(7,target_feet-Vector2(0,l-35.),Vector2(182 if code==44 else 120,l),0.,hi,tint,DARK,0)
			field(14,target_feet,Vector2(148,54)*(1.+span*.05),0.,dim,tint,DARK,0)
			if code==44:flame(dest,age+6.,.85)
			light+=dim*.52
		21,28: taiji()
		36:
			for i in 3:
				var rad=74.+fmod(maxf(0.,now)+i*6.,18.)*12.
				field(10,target_feet-Vector2(0.,rad*.49),Vector2(107.,85.),0.,dim*.33,JADE,DARK,0)
	if code not in [0,36]:
		field(0,dest,Vector2.ONE*(175.+force*83.),0.,force*.29,tint)
		field(0,target_feet,Vector2(320,119),0.,force*.18,tint,DARK,0)
	for i in range(count,pool.size()):pool[i].visible=false
	pigment.queue_redraw()
	glow.queue_redraw()

func local_trail():
	var dt=now-caster.takeoff
	var weight=smoothstep(-4.,1.,dt)*(1.-smoothstep(2.,10.,dt))
	if weight<=.01:return
	if caster.spec.mode=="kick":
		foot_sweep()
	elif caster.head==7 and caster.style==2:
		var tip=caster.position+caster.tip
		ribbon(caster.contact,caster.contact.lerp(tip,.6),tip,10.,weight*.88,ICE)
		field(0,tip,Vector2.ONE*68.,0.,weight,GOLD)
	elif caster.head==59:
		for blade in [caster.tip,caster.breakdown.other_tip]:
			field(0,caster.position+blade,Vector2.ONE*89.,0.,weight*.73,ICE)
	elif caster.spec.mode=="beast":
		arc(src,dir.angle() if dir.x>0. else PI-dir.angle(),104.,49.,-1.65,2.67,11.,weight*.6,JADE)
	elif caster.current.get("weapon",false) and caster.grip.distance_to(caster.tip)>70.:
		var p=caster.position+caster.grip
		var edge=src-p
		var sweep=edge.angle()
		if axis.x<0.:sweep=PI-sweep
		var label=caster.current.action
		var thrust="刺" in label or "点" in label or (caster.breakdown.index==2 and caster.style==2 and caster.head in [0,5,6,7,19,35,51,68,84,95])
		if thrust:
			var extension=edge.normalized()*42.
			ribbon(p+edge*.31,p+edge*.78,src+extension,8.,weight*.76,ICE)
		if not thrust and (caster.head not in [1,3,4,59,80,25,87,97,62] or caster.current.has("replacement")):
			arc(p,sweep,edge.length(),edge.length()*.86,-1.4,1.42,12.,weight*.62,WHITE)
		field(0,src,Vector2.ONE*58.,0.,weight*.74,tint)
	elif caster.spec.mode=="music":
		for j in 4:
			var r=30.+j*17.+dt*11.
			field(14,src,Vector2(r,r*.62),-.28,weight*.65,GOLD)

func sphere(origin:Vector2,to:Vector2,when:float,color:Color,size=1.,duration=5.):
	var f=clampf(1.+when/duration,0.,1.)
	if when>=0. or when< -duration-4.:return
	var a=smoothstep(-duration-4.,-duration,when)
	var p=origin.lerp(to,f)
	var w=origin.lerp(p,f*.31)
	var r=p-w
	field(1,p,Vector2(105.,81.)*size,r.angle(),a,color)
	field(0,p,Vector2.ONE*170.*size,0.,a*.54,color)
	if r.length()>2.:field(7,(p+w)*.5,Vector2(54.*size,r.length()*.65),r.angle()-PI*.5,a*.72,color)
	lamp=p
	light=maxf(light,a*.85)

func pressure():
	var origin=effect_contact
	if code in [18,27] and not caster.custom:
		# One release per actual strike. The deflected fans are local to the contact.
		var at=now-caster.takeoff-flight
		if caster.spec.mode in ["whip","music"]:
			origin=src
			at=age
		sphere(origin,dest,at,tint,1.,flight)
		if at>=0. and age<0.:
			var gate=smoothstep(0.,5.,at)*(1.-smoothstep(-4.,0.,age))
			for i in 3:
				var side=Vector2.from_angle(dir.angle()+i*2.095+now*.06)
				var edge=dest+side*95.*clampf(-age*.073,0.,1.)
				field(0,edge,Vector2(80.,23.),side.angle(),gate*.66,tint)
			field(0,dest,Vector2.ONE*(106.+57.*q),0.,gate*.63,tint)
		for j in 3:
			var dt=at-j*2.1
			if dt<0. or dt>14.:continue
			var v=Vector2.from_angle(dir.angle()+1.65*(j-1))
			var p=dest+v*(1.-exp(-dt*.19))*135.
			field(1,p,Vector2(99.,73.)*(1.-dt/15.),v.angle(),1.-dt/14.,tint)
			field(14,p,Vector2.ONE*(34.+dt*15.),0.,1.-dt/14.,tint)
		if at>=0.:
			lamp=dest
			light=maxf(light,exp(-at*.15))
		if caster.head==34:
			for j in 5:
				field(14,dest,Vector2(106.,200.)*(.3+.86*q),q*.68+j*.2,dim*.42,GOLD)
		return
	match code:
		15:
			origin=caster.home+Vector2(107.*axis.x,-108.)
			for i in 5:
				var p=origin.lerp(dest,q)+Vector2(22.*sin(now*.37+i),105.-53.*i)
				var r=(64.+i*19.)*(1.+span*.044)
				field(14,p,Vector2(r,r*.36),sin(now*.21+i)*.28,dim,WHITE)
		18,27:
			var col=ICE if code==18 else GOLD
			for j in 3:
				var dt=age+float(2-j)*6.
				var end=dest+Vector2((j-1)*49.*axis.x,(j-1)*63.)
				sphere(origin,end,dt,col,.81+j*.09,flight)
				if dt>=0. and dt<10.:
					field(0,end,Vector2.ONE*148.,0.,exp(-.28*dt),col)
					field(14,end,Vector2.ONE*(39.+dt*22.),0.,1.-dt*.1,col)
		32:
			sphere(origin,dest,age+7.,FIRE,1.,flight)
			sphere(origin,dest,age,LILAC,1.14,flight)
			flame(dest,age+7.,.58)
		38,40:
			var a=FIRE if code==40 else WHITE
			sphere(origin,dest,age+8.,a,.97,flight)
			sphere(origin,dest,age,ICE if code==40 else GOLD,1.17,flight)
			if code==40:flame(dest,age+8.,.76)
	if age>=0.:
		for i in 3:
			var r=(110.+i*29.)*(1.-exp(-.46*(age+1.)))
			field(14,dest+dir*(i*37.),Vector2(r,r*1.25),dir.angle(),force,tint)

func taiji():
	var r=clampf(1.+age/maxf(flight,3.),0.,1.)
	var origin=caster.home+caster.emission
	if code==21 and caster.custom:
		if now<0.:
			sphere(origin,dest,now,WHITE,.72,flight)
		elif now<6.:
			var fade=1.-smoothstep(1.,6.,now)
			field(14,dest,Vector2.ONE*(86.+now*17.),0.,fade,JADE)
			field(0,dest,Vector2.ONE*176.,0.,fade,WHITE)
			lamp=dest
			light+=fade
		if now<6.:origin=dest
		else:origin=caster.position+caster.grip if age< -flight else caster.position+caster.lead
		r=clampf(1.+age/flight,0.,1.)
	if code==28 and caster.style==2:
		# Coil at the tip, then drive the seal along the thrust. Cache the release anchor.
		var from_tip=caster.home+cast_tip
		var anchor=caster.home+caster.emission
		origin=anchor.lerp(from_tip,.86)
		r=clampf(1.+age/maxf(flight,3.),0.,1.)
		if age<2. and now>0.:
			var end=origin.lerp(dest,r)
			var tail=origin.lerp(dest,maxf(0.,r-.54))
			for j in 4:
				var bend=dir.orthogonal()*sin(j*PI*.51+now*.18)*77.
				ribbon(tail,tail.lerp(end,.5)+bend,end,5.6,dim*.73,JADE)
	var scale_f=(.53+.47*r)*(1.+.022*span)
	var p=origin.lerp(dest,r)
	var amp=smoothstep(6.,11.,now)*(1.-smoothstep(0.,10.,age)) if code==21 else smoothstep(0.,5.,now)*(1.-smoothstep(0.,10.,age))
		# The two currents cross at the blade, separate around the target and disappear downrange.
	var fork=dir.orthogonal()
	var run=smoothstep(-4.,10.,age)
	var gate=amp*(1.-smoothstep(0.,10.,age))
	for sign1 in [-1.,1.]:
		var col=JADE if sign1>0 else Color("fae7b9")
		var z=fork*sign1*(71.+85.*run)*scale_f
		var h=p+dir*(73.+run*155.)*scale_f
		var base=p-dir*96.*scale_f
		var middle=p+z*.95
		ribbon(base,base+z*1.42,middle,19.,gate*.9,col)
		ribbon(middle,h+z*.81,h,11.,gate*.89,col)
		ribbon(middle-z*.15,h+z*.66,h,3.,gate*.69,WHITE)
		var eye=middle.lerp(h,.22)
		field(0,eye,Vector2(56.,32.),dir.angle(),gate*.86,col)
	if age< -2.:
		field(4,p,Vector2.ONE*90.*scale_f,dir.angle(),amp*.62*(1.-smoothstep(-9.,-2.,age)),Color("fff7cf"),Color("0d1b2c"))
	field(0,p,Vector2.ONE*166.,0.,amp*.29,JADE)
	if code==28:arc(dest,-.74,183.,101.,-1.3,3.1,15.,smoothstep(-2.,0.,age)*(1.-smoothstep(1.,10.,age)),GOLD)
	lamp=p
	light+=amp*.51

func frost():
	var v=smoothstep(-5.,hit,now)
	if code==8:sphere(effect_contact,dest,age,ICE,1.17,flight+1.)
	if code==17:sphere(effect_contact,dest,age,Color("878aff"),.66,flight)
	if code==2:
		for j in 5:
			var x=(j+1)/6.
			var u=now-x*11.
			var base=caster.home.lerp(target_feet,x)
			field(3,base,Vector2(95,55),0.,smoothstep(0.,5.,u)*(1.-smoothstep(2.,19.,u))*.72,WHITE,ICE,0)
	var start=0. if code in [8,17] else -hit
	var dt=age-start
	for j in 7:
		var pos=target_feet+Vector2((j-3)*42.,-28.-absf(sin(j*14.+dt*.095))*104.)
		field(3,pos,Vector2(128.,91.),j*.92,smoothstep(0.,7.,dt)*(1.-smoothstep(6.,28.,age))*.72,Color("b3f8ff"),Color("214769"),0)
	light+=.35*v*(1.-smoothstep(1.,13.,age))

func hidden():
	var release=caster.takeoff
	var x=clampf((now-release)/(hit-release),0.,1.)
	loc=effect_contact.lerp(dest,x)
	if code==3:loc=effect_contact.lerp(dest,x)-Vector2(0.,sin(PI*x)*86.)
	if code==4:loc-=Vector2(0.,133.*sin(PI*x))
	if age<0. and now>=release and (brushwork.item>=0 or not (code==30 and caster.head in [17,25])):
		field(0,loc,Vector2.ONE*98.,0.,.94,tint)
		field(7,loc-dir*51.,Vector2(26.,73.),dir.angle()+PI*.5,.74,tint)
	if code==4:
		field(7,dest,Vector2(74.,228.),0.,force*.66,GOLD)
		field(10,target_feet-Vector2(0.,114.+span*7.),Vector2(210,266),0.,.71*smoothstep(1.,6.,age)*(1.-smoothstep(8.,29.,age)),Color("8e5d33"),Color("291411"),0)
	if code==3 and age>=0.:
		for j in 8:
			var rot=j*PI*.25+age*.036
			var v=Vector2.from_angle(rot)*minf(177.,28.+span*13.)
			field(1,dest+v,Vector2(65,24),rot,1.-smoothstep(4.,14.,age),RED)
	if code==30 and caster.head in [17,25] and brushwork.item<0:
		var p=effect_contact.lerp(dest,x)
		var wake=clampf(x-.29,0.,1.)
		var behind=effect_contact.lerp(dest,wake)
		for j in 9:
			var drift=Vector2(sin(6.9*j+now*.06),cos(j*13.))*27.
			var point=p.lerp(behind,j*.115)+drift
			field(3,point,Vector2(52.,48.),j,smoothstep(-1.,6.,now)*(1.-smoothstep(-4.,9.,age))*.85,Color("bfee63"),Color("125d42"))
	if code==30:
		var alpha=smoothstep(-1.,5.,age)*(1.-smoothstep(14.,32.,age))
		for i in 6:
			var p=dest+Vector2.from_angle(i*2.24)*(74.+span*2.)-Vector2(0,span*3.)
			field(3,p,Vector2(155,185),i,alpha,Color("afc34c"),Color("2a1649"),4)
		field(11,dest-Vector2(0,span*3.),Vector2(126.,173.),0.,alpha*.76,Color("e1ff96"),DARK,6)

func thunder():
	var f=1.-smoothstep(3.,15.,age)
	for i in 5:
		var pos=dest+Vector2((i-2)*138.,-319.+sin(i*14.+now*.074)*28.)
		field(3,pos,Vector2(284.,153.),.12*cos(i),dim,Color("8578dc"),Color("171636"),0)
	if code==6:flame(dest,age+2.,1.04)
	light+=.54*dim*f*absf(cos(now*.72))

func flame(p:Vector2,dt:float,s:float):
	if dt<0. or dt>=31.:return
	var f=smoothstep(0.,3.,dt)*(1.-smoothstep(7.,26.,dt))
	var r=s*(.66+.52*(1.-exp(-dt*.19)))
	for i in 5:
		var e=(i-2)*1.
		var mid=p+Vector2(e*51.*r,-dt*3.6+24.*absf(e)+sin(i*3.8)*34.)
		field(2,mid,Vector2(128.,203.-25.*absf(e))*r,e*.31,f,Color("ffab23"),Color("d21e08"),0 if i in [0,1,2] else 4)
	field(3,p-Vector2(0,126.+dt*4.1),Vector2(178.,155.)*r,.2,smoothstep(5.,15.,dt)*(1.-smoothstep(16.,31.,dt))*.81,Color("754239"),Color("261a24"),0)
	light=maxf(light,1.25*f)

func flames():
	match code:
		7:
			# A twisting descending shaft precedes a grounded plume.
			var p=dest-Vector2(0.,360.*(1.-q))
			var rise=clampf((now-caster.takeoff)/maxf(1.,hit*.58-caster.takeoff),0.,1.)
			if rise>0. and age<0.:
				var hand=caster.home+caster.emission
				for j in 8:
					var u=rise*(j+1.)/8.
					var bend=Vector2(42.*sin(TAU*u)*axis.x,-164.*sin(PI*u))
					var knot=hand.lerp(p,u)+bend
					field(2,knot,Vector2(47.+u*37.,79.),sin(u*5.)*axis.x,smoothstep(0.,.14,rise)*(1.-smoothstep(.71,1.,rise)),GOLD,Color("b4280b"))
					lamp=knot
					light=maxf(light,.79)
			for j in 7:
				field(2,p+Vector2(42.*sin(now*.38+j*.54),-j*55.),Vector2(135.,188.),.19*sin(j*.9),dim*smoothstep(.36,.73,rise),FIRE,Color("a91800"),0)
			flame(dest,age+2.,1.04)
		10:
			for j in 10:
				var ang=j*TAU/10.
				var p=target_feet+Vector2(cos(ang)*193.,sin(ang)*81.-110.)
				var f=smoothstep(float(j)*1.8,14.+j*1.8,now)*(1.-smoothstep(1.,21.,age))
				field(2,p,Vector2(129.,181.),.08*sin(ang),f,FIRE,Color("d73709"),0 if j>=5 else 4)
		22:
			for i in 3:
				flame(dest+Vector2((i-1)*70.,i*-44.),age+10.-i*4.,.48)
		46:
			arc(dest,.75,201.,117.,-1.55,3.,28.,dim,GOLD)
			flame(dest,age+2.,1.11)
		52:
			var line=dest-effect_contact
			for i in 11:
				var u=i/10.
				var p=effect_contact.lerp(dest,u)+Vector2(0,sin(i*1.7+now*.48)*19.*u)
				var f=smoothstep(u*hit-6.,u*hit,now)*(1.-smoothstep(-1.+u*8.,10.+u*8.,age))
				field(2,p,Vector2(57.+u*68.,125.),line.angle()-PI*.5,f,FIRE,Color("bc2a0d"))
			flame(dest,age,.9)

func eruption():
	var full=code==9 or code==39
	var dt=age+(11. if full else 3.)
	var amount=smoothstep(0.,4.,dt)*(1.-smoothstep(14.,31.,dt))
	if code==39:sphere(effect_contact,dest,age,GOLD,1.1,flight)
	if code==26:arc(dest,.48,163.,119.,-1.7,2.65,25.,dim,FIRE)
	if full:
		var y=minf(334.,dt*18.)
		field(2,target_feet-Vector2(0,y*.52),Vector2(130.,y*.91),0.,amount,FIRE,Color("b42309"),0)
		for j in 9:
			var pos=target_feet+Vector2.from_angle(j*2.4)*Vector2(154.,62.)*smoothstep(0.,9.,dt)-Vector2(0,y)
			field(3,pos,Vector2(146.,111.),j,amount,Color("ffaf47"),Color("722823"),0)
	flame(target_feet-Vector2(0,110.),dt,1.19 if full else 1.01)

func constellation():
	if code==16:
		for i in 7:
			var p=dest+Vector2.from_angle(i*TAU/7.+q*1.55)*Vector2(140.,200.)*(1.-q*.69)
			field(0,p,Vector2.ONE*66.,0.,dim*1.3,GOLD)
	if code==33:
		for j in 6:
			var u=clampf((now+4.-j*2.)/(hit-6.),0.,1.)
			var p=effect_contact.lerp(dest,u)+Vector2(0.,sin(PI*u)*(j-2.5)*46.)
			field(0,p,Vector2.ONE*51.,0.,dim,Color.from_hsv(j*.138,.66,1.))
	if code==41:
		for i in 2:field(7,dest,Vector2(33.,240.+i*70.),i*PI*.5,dim*1.28,GOLD)

func arc(center:Vector2,rotation:float,rx:float,ry:float,angle:float,sweep:float,width:float,alpha:float,col:Color,kind=0):
	if alpha>.012:strokes.append([center,rotation,rx,ry,angle,sweep,width,alpha,col,kind])

# eft024 shares the original white-gold crescent. Vary plane, spacing and pressure by sword action.
func sword_path():
	match caster.head:
		0: return [[-.88,6.,GOLD,18.],[.07,0.,GOLD,33.]]
		24: return [[.1,8.,GOLD,27.],[-.52,0.,GOLD,34.]]
		35: return [[-.63,10.,GOLD,14.],[.71,6.,WHITE,17.],[.03,0.,GOLD,31.]]
		36: return [[.47,8.,GOLD,29.],[-.93,0.,GOLD,23.]]
		77: return [[.96,7.,WHITE,21.],[-.96,0.,GOLD,30.]]
		78: return [[-.21,7.,GOLD,26.],[.19,0.,GOLD,32.]]
		81: return [[1.33,8.,GOLD,21.],[1.25,0.,GOLD,41.]]
		82: return [[.05,6.,GOLD,42.],[-.16,0.,WHITE,13.]]
		83: return [[.72,8.,GOLD,34.],[.13,0.,GOLD,29.]]
		84: return [[-.82,6.,GOLD,19.],[.39,0.,WHITE,14.]]
		85: return [[-1.05,8.,GOLD,27.],[.21,0.,GOLD,35.]]
		86: return [[1.12,10.,GOLD,23.],[-.94,5.,WHITE,16.],[1.1,0.,GOLD,30.]]
		90: return [[-.84,7.,GOLD,42.],[-1.07,0.,WHITE,15.]]
		95: return [[.83,7.,GOLD,22.],[-.28,0.,GOLD,22.]]
	return [[-1.31,8.,GOLD,36.],[.10,0.,GOLD,40.]]

func cuts():
	if is_hand_strike():
		strike()
		return
	var list=[]
	match code:
		11:list=[[-.79,0.,RED,13.]]
		12:list=[[.86,0.,GOLD,18.]]
		13:list=[[-.48,0.,Color("26213c"),44.]]
		14:list=[[.24,0.,RED,35.]]
		20:list=[[.93,0.,GOLD,27.]]
		24:list=sword_path()
		25:list=[[-1.35,9.,ICE,16.],[-1.52,4.,ICE,23.],[-1.7,0.,WHITE,21.]]
		29:list=[[-.60,0.,GOLD,11.]]
		34:list=[[.33,0.,RED,8.]]
		35:list=[[1.19,6.,RED,15.],[-.47,0.,RED,14.]]
		37:list=[[-.46,8.,RED,12.],[.85,0.,GOLD,20.]]
		42:list=[[.02,13.,GOLD,39.],[-.74,0.,GOLD,36.]]
		43:list=[[.98,9.,RED,12.],[-.98,4.,RED,11.],[.0,0.,WHITE,12.]]
		45:list=[[.66,10.,ICE,13.],[-.79,0.,ICE,21.]]
		47:list=[[-.86,12.,ICE,29.],[.93,0.,ICE,33.]]
		48:list=[[.76,9.,ICE,32.],[-.71,0.,GOLD,35.]]
		49:list=[[.84,11.,ICE,26.],[1.15,0.,FIRE,41.]]
		50:list=[[.99,9.,ICE,19.],[-.98,0.,GOLD,25.]]
		51:list=[[.0,18.,RED,15.],[-.71,9.,WHITE,19.],[.0,0.,RED,14.]]
	for i in list.size():
		var entry=list[i]
		var dt=age+entry[1]
		var a=smoothstep(-8.,-3.,dt)*(1.-smoothstep(.1,8.,dt))
		var r=entry[0]
		var label=caster.keyframes[caster.primary].action
		var center=dest
		if code==24:
			var vert=34. if "低" in label or "削" in label else -24. if "挑" in label else 0.
			center+=Vector2((i-1)*axis.x*23.,vert+20.*(i*2.-list.size()+1.))
		if code==51:center.y+=(i-1)*115.
		if code==50:center.x+=(i*2-1)*87.*axis.x
		if code==43:center+=Vector2([-78.,78.,0.][i],[-34.,-34.,98.][i])
		var path=clampf((dt+7.)/7.,0.,1.)
		if code in [11,13,14,20,24,25,29,34,35,37,42,43,45,47,48,49,50,51]:
			var start=caster.home+cast_tip if caster.style in [2,3] else effect_contact
			if caster.head==1 and caster.style==3 and i==1:start=caster.home+caster.follow_tip
			if code==47 and caster.head==59:
				start=caster.home+(caster.measured_tip if i==0 else caster.follow_tip)
				var trail=clampf(path-.36,0.,1.)
				var bow=Vector2(-axis.x*47.,56.*(1. if i==0 else -1.))
				var p=start.lerp(center,path)
				if dt<0. and a>.012:
					for j in 4:
						ribbon(start.lerp(center,trail),start.lerp(center,(path+trail)*.5)+bow*(1.+.36*j),p,12. if j==0 else 3.4,a*.67,ICE)
				a*=smoothstep(-7.,-3.,dt)
			center=start.lerp(center,path) if dt<0. else center+dir*minf(dt,12.)*5.1
		var rad=201. if entry[3]>20 else 167.
		var width=entry[3]
		var ry=96. if entry[3]>18 else 48.
		if code==24 and caster.head in [84,95,0] and i==1:
			r=atan2(dir.y,absf(dir.x))
			rad=243.
			ry=24.
			field(7,center,Vector2(33.,272.),dir.angle()-PI*.5,a*.68,GOLD)
		if code==24 and caster.head in [78,82,85]:
			rad=233.
			ry=69.
		if code in [11,12,34] and caster.style==1:
			center+=dir*(dt*2.)
			r=atan2(dir.y,absf(dir.x))
			ry=27.
			rad=107.
			field(0,center,Vector2(126.,85.),dir.angle(),a*.96,tint)
		if code==11 and caster.head==56:
			r=.13
			rad=219.
			ry=50.
		if code==35 and caster.head==44:r=.73 if i==0 else -.73
		if code==35 and caster.head==88:
			ry=17.
			r=atan2(dir.y,absf(dir.x))
		if a<=.015 or path<=.005:continue
		# Advance along a cut, then erode the trailing edge. End points separate at contact.
		var edge=Vector2(cos(r)*axis.x,sin(r))
		var bow=edge.orthogonal()*axis.x
		var main=entry[2]
		if code==24:
			var school=brushwork.num
			main={32:JADE,33:ICE,34:Color("ffafa3"),35:GOLD,36:Color("f6b86b"),37:WHITE,38:Color("b4afff"),39:Color("98daff"),40:Color("f9ccd8"),41:JADE,89:Color("9fe8ad")}.get(school,main)
		var phase=clampf((dt+6.)/9.,0.,1.)
		var tail=clampf((dt-.1)/8.,0.,1.)
		var low=center+edge*rad*(tail*2.-1.)
		var high=center+edge*rad*(phase*2.-1.)
		var sweep=bow*ry*(1.-tail)*phase
		var knee=low.lerp(high,.55)+sweep
		if code==29:knee+=bow*58.*sin(dt*.37)
		if code==13:
			arc(center-bow*ry*.76,r,rad,ry,2.94,-2.77*phase,width,a,entry[2],1)
		else:
			ribbon(low,knee,high,width*.83,a*.92,main)
			for strand in 3:
				var gap=bow*(strand-1.)*(7.+sin(dt*.4+strand)*6.)
				ribbon(low+gap,knee+gap*1.68,high+gap*.18,2.7,a*.58,main)
			var flare=1.-smoothstep(0.,7.,dt)
			field(0,high,Vector2(72.,48.),edge.angle(),a*.53*flare,main)
		if a>.12:
			field(0,center,Vector2(121.,43.),r*axis.x,.37*a,main)
			lamp=center
			light=maxf(light,a*.8)
	if code==49:field(0,dest,Vector2(96.,141.),0.,force*.52,ICE)

func stroke(layer:Node2D,entry,wide:float,col:Color,alpha:float):
	var top=PackedVector2Array()
	var bottom=PackedVector2Array()
	var n=48
	var before=Vector2.ZERO
	var m=Vector2(axis.x,1.)
	
	for j in n+1:
		var u=float(j)/n
		var angle=entry[4]+entry[5]*u
		var local=Vector2(cos(angle)*entry[2],sin(angle)*entry[3])
		var norm=Vector2(cos(angle)*entry[3],sin(angle)*entry[2]).normalized()
		if entry[9]==2:
			local=Vector2((2.*u-1.)*entry[2],sin(11.*u+now*.32)*entry[3])
			norm=Vector2.UP
		var width=pow(maxf(.0,sin(PI*u)),.86)*wide*entry[6]*.5
		var p=entry[0]+local.rotated(entry[1])*m
		var v=norm.rotated(entry[1])*m*width
		top.append(p+v)
		bottom.append(p-v)
		if j>0 and entry[9]==2:
			layer.draw_line(before,p,Color(col,alpha),maxf(.2,width),true)
		before=p
	if entry[9]==2:return
	# Adjacent strips stay valid even when an ellipse is edge-on.
	var points=PackedVector2Array()
	var colors=PackedColorArray()
	for j in n+1:
		points.append(top[j])
		points.append(bottom[j])
		colors.append(Color(col,alpha))
		colors.append(Color(col,alpha))
	var indices=PackedInt32Array()
	for j in n:
		var k=2*j
		indices.append_array(PackedInt32Array([k,k+1,k+2,k+1,k+3,k+2]))
	RenderingServer.canvas_item_add_triangle_array(layer.get_canvas_item(),indices,points,colors)

func paint():
	if sequence:
		sequence.paint(self)
		return
	if palm or caster==null:return
	if path_fx.active:
		path_fx.paint(pigment)
		if not impact.leaves.is_empty():impact.paint(self)
		return
	impact.paint(self)
	if legend.theme in ["ink","verdict"]:legend.studio_ink.drops(legend,self)
	if not primary:return
	for e in strokes:
		var dark=e[9]==1
		stroke(pigment,e,1.16,Color("060d26") if dark else e[8].darkened(.28),e[7]*.95)
		stroke(pigment,e,.78,e[8],e[7])
	if code in [11,20,35,42,49,51] and brushwork.num not in [80,87] and age>=0. and age<16.:
		for j in (10 if code!=13 else 24):
			var a=age-j%4*.44
			if a<0.:continue
			var v=Vector2.from_angle(dir.angle()+sin(j*7.6)*.92)*(.39+.61*absf(cos(j*9.93)))*266.
			var p=dest+v*(1.-exp(-.155*a))+Vector2(0.,.39*a*a)
			var fade=1.-smoothstep(3.,14.+j%11,a)
			var c=Color("231830") if code==13 else Color("aa1221")
			var r=fade*(1.6+j%5)
			if r<.45:continue
			pigment.draw_line(p,p-v*.086,Color(c,fade),r*.95,true)
			pigment.draw_circle(p,r,Color(c,fade),true,-1.,true)
	if code in [3,4,23,30] and now>caster.takeoff and age<0. and (brushwork.item>=0 or not (code==30 and caster.head in [17,25])):
		brushwork.missile(self)

func flash(at:Vector2,r:float,col:Color,a:float):
	if a<.01 or r<.1:return
	# Tiny triangles lose signed area when triangulated in large map coordinates.
	glow.draw_set_transform(at)
	for j in 4:
		var axis1=Vector2.from_angle(j*PI*.5-.18+sin(seed)*.59)
		var edge=axis1.orthogonal()*r*.075
		glow.draw_colored_polygon([-edge,edge,axis1*r*(.55 if j%2 else 1.)],Color(col,a))
	glow.draw_circle(Vector2.ZERO,r*.12,Color(WHITE,a),true,-1.,true)
	glow.draw_set_transform(Vector2.ZERO)

func bolt(a:Vector2,b:Vector2,key:float,width:float,alpha:float,branch:bool):
	var last=a
	var normal=(b-a).orthogonal().normalized()
	for j in 19:
		var u=(j+1.)/19.
		var p=a.lerp(b,u)+normal*(sin(u*PI)*minf(58.,a.distance_to(b)*.115)*(.68*sin(j*739.54+key*j)+.83*cos(j*.641+key*1.4)+.33*sin(23.*j+key*.93)))
		for layer in 3:
			glow.draw_line(last,p,Color(WHITE if layer==2 else tint,alpha*[.096,.30,.99][layer]),width*[6.,2.5,1.][layer],true)
		if branch and j%5==2:
			bolt(p,p+Vector2(144.*sin(j*7.5+key),95.),key+float(j),width*.39,alpha*.61,false)
		last=p

func sparkle():
	if sequence:
		sequence.sparkle(self)
		return
	if caster==null:return
	if path_fx.active:
		return
	if code==13 or brushwork.num==80 or (code==11 and caster.head==32 and brushwork.num<0):
		return
	if primary and code==49 and age>=-7. and age<10.:bolt(dest-Vector2(95.*axis.x,390.),dest,roundf(now*.42),3.,dim,true)
	for e in strokes:
		var a=e[7]
		if e[9]==1:continue
		stroke(glow,e,2.4,e[8],a*.13)
		stroke(glow,e,.85,e[8],a*.34)
		stroke(glow,e,.29,WHITE,a*.94)
	if not primary:return
	if code==16 and age>=0.:flash(dest,102.,GOLD,force)
	if code in [21,28,15,36] and (code!=21 or now>7.) and (code!=28 or now>1.):
		for j in 69:
			var v=Vector2.from_angle(j*2.38+now*.079+sin(j*12.)*.17)
			var p=lamp+v*(63.+absf(cos(j*7.19))*94.+span*11.)
			glow.draw_line(p,p+v.orthogonal()*(9.+sin(j)*5.),Color(tint,dim*(.54+.37*sin(j*.54+now*.34))),2.3,true)
	if code==13 and age>-7. and age<19.:
		for i in 24:
			var theta=i*2.39+.06*now
			var v=Vector2.from_angle(theta)
			var p=dest+v*(67.+i%7*17.)
			glow.draw_line(p,p+v.orthogonal()*18.,Color(ICE,.31*dim),1.3,true)
	if primary and caster.head==13 and caster.style==4:
		for i in 3:
			var phase=smoothstep(0.,hit,now-i*3.)
			var p=(caster.home-Vector2(0,287.)).lerp(dest,phase)
			draw_wave(p,phase)
	if code==23 and age<0. and now>caster.takeoff:
		for j in 4:
			var a=now*.29+j*PI*.5
			flash(loc+Vector2.from_angle(a)*55.,26.,LILAC,dim)
	if primary and caster.spec.mode=="utility" and now>=caster.takeoff and age<6. and code not in [3,4,23]:
		for j in 44:
			var v=Vector2.from_angle(j*2.4)
			var u=clampf((now-caster.takeoff-j%8*.33)/(hit-caster.takeoff),0.,1.)
			var spring=sin(PI*u)
			var p=effect_contact.lerp(dest,u)+v*(15.+32.*sin(j*1.15))*(.14+.86*spring)
			p.y-=spring*(36.+j%5*17.)
			var c=Color("97c774") if code==30 else JADE.lerp(WHITE,absf(cos(j*.51)))
			glow.draw_line(p-dir*(3.+spring*11.),p,Color(c,dim*.54),1.1+j%3,true)
	if primary and caster.spec.mode=="needle" and age<0. and code!=44:
		for j in 16:
			var p=effect_contact.lerp(dest,q)+Vector2(0.,sin(PI*q)*132.*cos(j*4.8))
			glow.draw_line(p,p-dir*48.,Color(WHITE,dim),1.7,true)
	if primary and caster.head==12 and caster.style==1 and now>=-6. and age<4.:
		for j in 3:
			var p=effect_contact.lerp(dest,clampf((now+6.)/(hit+4.),0.,1.))+Vector2(0,j*23.-23.)
			glow.draw_line(p,p-dir*96.,Color(GOLD,dim),3.2,true)
	if primary and caster.head==33 and now>=0. and age<0.:
		for j in 9:
			var u=clampf((now-j*.9)/(hit-6.),0.,1.)
			var p=caster.contact.lerp(dest,u)+Vector2.from_angle(j*2.39)*sin(PI*u)*87.
			glow.draw_line(p-dir*16.,p,Color(WHITE,.42),4.,true)
			glow.draw_circle(p,7.,Color(WHITE,dim*.94),true,-1.,true)
	if primary and (caster.head in [25,87,97] or brushwork.num in [69,77,78]) and caster.style==4 and now>=caster.takeoff and age<5.:
		var last=caster.contact
		for j in 32:
			var u=(j+1.)/32.
			var end=last
			var progress=smoothstep(hit-11.,hit,now)
			end=caster.contact.lerp(dest,u*progress)+Vector2(0,72.*sin(10.*u-now*.35)*(1.-progress)*sin(PI*u))
			glow.draw_line(last,end,Color(tint,.84*dim),3.7-u*2.3,true)
			last=end
	if primary and code!=9 and caster.head==62 and now>=caster.takeoff and age<0.:
		var p=(caster.home+cast_tip).lerp(dest,q)
		for j in 8:
			var v=Vector2.from_angle(j*.7854+now*.42)
			glow.draw_line(p+v*53.,p+v.rotated(.48)*85.,Color(GOLD,dim),5.,true)
			glow.draw_arc(p,54.,0.,TAU,38,Color(GOLD,.24*dim),2.,true)
	if age<0.:return
	var total=60 if primary else 18
	if code in [0,36,30,1,13]:total=52
	if code in BLEED:total=48
	if code in [7,9,31,32,39,44,52]:total=89
	if code in [5,6,44,0,36]:total=18
	var cool=code in [1,2,5,8,17,18,47]
	var embers=code in [4,6,7,9,10,22,26,31,39,46,49,52]
	for j in total:
		var dt=age-float(j%9)*.36
		var alive=1.-smoothstep(3.,14.+j%21,dt)
		if dt<0. or alive<.02:continue
		var a=j*2.399+seed+.38*cos(j*18.4)
		if code in BLEED:a=dir.angle()+sin(j*7.389)*.86+(PI if j%5==0 else 0.)
		if code in [5,6]:a=dir.angle()+PI+sin(j*5.)*.58
		if embers:a=-PI*.5+sin(j*7.23)*1.61
		var u=Vector2.from_angle(a)
		var v=u*(.24+.76*absf(sin(j*31.44)))*(206.+108.*maxf(0.,u.dot(dir)))
		var base=dest if code!=0 else loc
		if code in [0,36,30,1]:
			base-=Vector2(0.,span*4.6)
			v*=.71
		if embers:base=dest+Vector2(sin(j*7.4)*91.,99.)
		var p=base+v*(1.-exp(-dt*.153))+Vector2(0.,dt*dt*(.17 if not embers else -.14))
		var c=WHITE.lerp(tint,1.-.74*alive if j%3 else .3)
		var w=(.85+j%4)*alive
		if code in [0,36,30,1,13]:w*=.62
		if embers:c=FIRE.lerp(WHITE,alive*.69)
		if j%11==0:flash(p,16.+10.*alive,c,alive*.88)
		var tail=v*exp(-dt*.15)*(.25 if cool else .155)
		glow.draw_line(p,p-tail,Color(c,alive),w,true)
		if j%5==0:glow.draw_line(p,p-tail,Color(tint,.14*alive),w*3.6,true)

func draw_wave(at:Vector2,progress:float):
	if progress<=0. or progress>=1.:return
	for j in 3:
		var r=(66.+j*21.)*progress
		var col=Color(WHITE,sin(progress*PI)*.58)
		glow.draw_arc(at,r,dir.angle()-1.06,dir.angle()+1.06,30,col,3.2-j*.8,true)

# Extents are relative to the affected floor tile, in local pixels. The same table
# serves theatre, duel and battle so a high strike is not clipped on a rear view.
func envelope():
	if sequence:return sequence.envelope(self)
	var ident=brushwork.num
	var height=538.
	var width=280.
	var lower=103.
	if primary:
		if code in [7,10,16,46,49] or ident==52:
			height={7:786.,10:896.,16:818.,46:849.,49:810.}.get(code,897.)
			width=451. if code!=46 else 557.
		elif code in [9,39,44,26,31,6,5,40,21,28,47,14] or ident in [14,91]:
			height=663.
			width=358.
		elif code in [13,50,45,24,25,18,8,15,51] or ident in [80,83,89,87]:
			height=578.
			width=340.
		if code in [7,9,31,39,44,46,49]:lower=144.
		if ident in [8,13,16,17,33,35,36,37,44,45,51,64,79,84] or brushwork.item in [101,103,104]:
			height=maxf(height,601.)
			width=maxf(width,339.)
			lower=maxf(lower,118.)
		if ident in [14,18,91,24,29] or code in [9,6,39]:
			var middle=caster.home.lerp(target_feet,.46)
			return Rect2(target_feet-Vector2(width,height),Vector2(width*2.,height+lower)).merge(Rect2(middle-Vector2(302.,686.),Vector2(604.,715.)))
	else:
		width=173.
		height=479. if code!=49 else 747.
		lower=62.
	return Rect2(target_feet-Vector2(width,height),Vector2(width*2.,height+lower))
