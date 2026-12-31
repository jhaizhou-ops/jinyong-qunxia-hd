extends "res://combat/filament.gd"
# One pulse train, in grid order. t=0 is the first occupied cell's real hit.
# Shaoshang, Shangyang, Zhongchong, Guanchong, Shaochong, Shaoze.
const DYE=[Color("ff5928"),Color("20f9bf"),Color("249dff"),Color("ffb547"),Color("cbfaff"),Color("b67aff")]
const WEIGHT=[68.,43.,85.,61.,28.,51.]
const OFFSET=[-137.,80.,-21.,159.,-85.,48.]
const FIRE=[-22.,-18.,-14.,-20.,-12.,-16.]
const LAND=[0.,2.,5.,1.,3.,4.]
# The photographed wrists are not the tips of the index fingers.
const TIPS=[Vector2(41,-21),Vector2(41,-6),Vector2(-37,-24),Vector2(-46,-1)]
const SECOND=[Vector2(-22,-5),Vector2(-15,15),Vector2(8,7),Vector2(18,9)]
var route=[]
var times=[]
var t=0.
var muzzle:Vector2
var forward:Vector2
var across:Vector2
var tip:Vector2
var hue:Color
var tail_time=0.
var pulse=0.
var reflections=[]
var breath=0.
var range_px=0.
var close=0.
var support=Vector2.ZERO
# All four strands follow the same path. Preserve double precision for
# the width and opacity until each strand applies its own modulation.
var centerline:=PackedVector2Array()
var normals:=PackedVector2Array()
var widths:=PackedFloat64Array()
var opacity:=PackedFloat64Array()

func prepare(f):
	route=[f.dest]
	times=[0.]
	var rest=[]
	for row in f.brushwork.route:
		if row[2] and row[1]>f.delay:rest.append(row)
	rest.sort_custom(func(a,b):return a[1]<b[1])
	for row in rest:
		if row[1]-f.delay<=times[-1]:continue
		route.append(row[0]-Vector2(0.,row[3] if row.size()>3 else f.caster.impact_height))
		times.append(row[1]-f.delay)
	tail_time=times[-1]
	forward=f.dir
	across=forward.orthogonal()*signf(forward.x)
	var a=f.caster
	var long_reach=a.head==53 and a.style==1 and a.flight>1.
	if long_reach:support=SECOND[a.face]
	muzzle=f.effect_contact+(TIPS[a.face] if long_reach else Vector2.ZERO)
	range_px=muzzle.distance_to(route[0])
	close=1.-smoothstep(130.,640.,range_px)

func sample(f):
	if route.is_empty():prepare(f)
	reset()
	queue_redraw()
	reflections.clear()
	t=f.age
	if t>tail_time+32.:return
	var a=f.caster
	var palm=a.contact
	if a.head==53 and a.style==1 and a.current.get("action","")=="伏身双指前指":
		palm+=TIPS[a.face]
	var from_time=a.start-f.hit-minf(f.delay,11.)
	breath=gate(from_time,from_time+11.,-22.,-7.,t)
	var current=palm.lerp(muzzle,smoothstep(-23.,-21.,t))
	var foot=a.home
	if breath>.001:
		# Rising two-handed intake, then alternating releases from the two fingers.
		for j in 6:
			var tone=DYE[j]
			var sign0=-1. if j%2 else 1.
			var charge=gate(from_time+float(j),from_time+11.+j,FIRE[j]-4.,FIRE[j]+1.,t)
			var radius=(1.-smoothstep(from_time,-20.,t))*175.+34.
			var u=Vector2.from_angle(t*.051+j*TAU/6.)
			var start=foot+Vector2(u.x*radius*1.43,u.y*radius*.56-80.)
			var mid=foot.lerp(current,.57)+Vector2(sign0*radius*1.27,u.y*radius)
			stroke(start,mid,current,9.+j*.79,tone,charge*.94)
			var v=forward.rotated((j-2.5)*.41)
			dart(current+v*radius,current,8.,tone,charge)
		arc(foot,190.,t*.081,4.9,.43,7.,ICE,breath*.68)
		arc(foot,146.,-t*.11,4.5,.43,5.,GOLD,breath*.55)
	var firelight=gate(-33.,-23.,-10.,2.,t)
	star(current,forward.rotated(-.31),115.,ICE,firelight)
	star(current,forward.rotated(.85),53.,GOLD,firelight*.94)
	# Short range leaves less room forward. Let the six currents unfurl
	# to either side of the wrist before their tips knife into the line.
	for j in 6:
		var born=FIRE[j]
		var len0=(106.+close*99.)*glide((t-born+9.)/10.)
		var bloom=gate(born-9.,born-3.,born+2.,born+9.+close*7.,t)
		var angle=(j-2.5)*.49*(1.-.47*smoothstep(born,born+10.,t))
		var v=forward.rotated(angle)
		var q=current+v*len0
		var foil=gate(born-2.,born+2.,born+6.,born+13.,t)*close
		if foil>0.:
			# Pull each free end back into the close-range strike; do not
			# let a short cast hover inside the first target.
			var tip0=q.lerp(route[0],smoothstep(born+3.,-1.,t))
			stroke(current,current.lerp(tip0,.52)+v.orthogonal()*62.,tip0,24.,DYE[j],foil*.71)
		stroke(current,current.lerp(q,.49)+v.orthogonal()*len0*.29,q,WEIGHT[j]*.44,DYE[j],bloom*.9)
		if not lite:shards(current,v,t-born,DYE[j],3,len0,.28,j)
	if t>=-25. and t<2.:
		var r=glide((t+25.)/22.)
		for j in 2:
			arc(muzzle+forward*(20.+r*48.),49.+r*118.,j*PI+.4+r,2.45,.38,8.,ICE if j==1 else GOLD,sin(PI*r)*.82,across.angle())
	tip=current
	hue=ICE
	pulse=breath*.83
	for j in [3,5,0,1,4,2]:flight(j)
	for i in route.size():impact(i)
	f.lamp=tip
	f.tint=hue
	f.light=clampf(pulse,0.,1.24)
	f.dim=gate(from_time,from_time+13.,tail_time+1.,tail_time+29.,t)*1.25
	f.radius=maxf(0.,t)*23.
	if t<0.:f.loc=tip

# Interpolate along actual victim heights and the original grid's delay clock.
func path(j,clock,source):
	var lag=LAND[j]
	var side=OFFSET[j]
	var depart=FIRE[j]*(1.-.54*close)
	var progress=clampf((clock-depart)/(lag-depart),0.,1.)
	var end=route[0]
	if clock<lag:
		var u=progress*(.91+.09*progress)
		var k=sin(PI*u)
		var turn=side*k*(1.24-.36*u)
		match j:
			1:turn+=sin(3.9*PI*u)*34.*k
			2:turn-=13.*sin(PI*u*2.)
			4:turn*=.58
			5:turn+=47.*k*sin(PI*(u*2.4+.75))
		return source.lerp(end,u)+across*(turn*clampf(range_px/590.,.55,1.)+side*.069*u)
	var q=clock-lag
	for i in range(1,route.size()):
		if q<=times[i]:
			var u=(q-times[i-1])/(times[i]-times[i-1])
			return route[i-1].lerp(route[i],u)+across*side*(.069+.31*sin(PI*u))
	q-=tail_time
	return route[-1]+forward*(370.+34.*j)*glide(q/11.)+across*side*(.069+.75*glide(q/14.))

func flight(j:int):
	var tone=DYE[j]
	var life=t-FIRE[j]*(1.-.54*close)
	var gone=t-tail_time-LAND[j]
	if life<0. or gone>19.:return
	var start=muzzle+(support if j in [4,5] else Vector2.ZERO)
	var head=path(j,t,start)
	var speed=(head-path(j,t-.15,start)).normalized()
	if speed.length_squared()<.1:speed=forward
	var energy=gate(0.,2.,19.+tail_time,44.+tail_time,life)*(1.-smoothstep(1.,19.,gone))
	if energy<.005:return
	var length=minf(life,13.+(4. if j in [0,2] else 0.))
	var steps:=18 if lite else 32
	var w=WEIGHT[j]*clampf(range_px/520.,.60,1.)*(1.13 if j==2 else 1.)
	var tail=t-length
	if centerline.size()!=steps+1:
		centerline.resize(steps+1)
		normals.resize(steps+1)
		widths.resize(steps+1)
		opacity.resize(steps+1)
	var prev:Vector2=path(j,tail-.1,start)
	for k in steps+1:
		var u:=float(k)/steps
		var p:Vector2=path(j,tail+length*u,start)
		centerline[k]=p
		normals[k]=(p-prev).normalized().orthogonal()
		prev=p
		var shape:=pow(maxf(.0,sin(PI*pow(u,2.18))),.58)
		var curl:=sin(12.*u+j*1.71-t*.24)*.15+sin(22.*u+t*.13)*.08
		widths[k]=w*(.03+shape*(1.+curl))
		opacity[k]=energy*(.15+.85*smoothstep(.0,.43,u))
	for strand in (1 if lite else 4):
		for k in steps+1:
			var u:=float(k)/steps
			var p:=centerline[k]
			var axis:=normals[k]
			var width:=widths[k]
			var alpha:=opacity[k]
			if strand==3:
				# A broad coloured sheath curls behind the white edge. It is
				# part of the same trajectory, not a straight decal across it.
				p+=axis*w*(.24*sin(7.*u-t*.32)+.15)*sin(u*PI)
				width*=2.36
				alpha*=.235
			elif strand:
				var wind=sin(10.*u+strand*2.9+float(j)-t*.19)
				p+=axis*w*(wind*.72+(.24 if strand==1 else -.33))*sin(PI*u)
				width*=.143 if strand==1 else .087
				alpha*=.45
			edge(p,axis*width,tone,alpha,u,k>0)
	# Broad leading edge. End this spear on the same time as the tip,
	# including at point blank range.
	var reach=minf(71.+w*.97,head.distance_to(start)*.35)
	dart(head-speed*reach,head+speed*8.,w*.69,tone,energy*.83,.55)
	dart(head-speed*reach*.66,head+speed*19.,w*.12,PEARL,energy*.71,.63)
	if j==2 or j==0:
		if gone<7.:
			tip=head
			hue=tone
			pulse=energy*1.13
			reflections.append([head,tone,energy])
	if not lite:
		for i in 6:
			var h=fract01(i*.383+j*.31+t*.031)
			var pos=path(j,t-h*length,start)+across*sin(i*4.42+j)*h*58.
			dart(pos-forward*(7.+19.*h),pos,4.,tone,energy*(1.-h)*.85)

func impact(i):
	var q=t-times[i]
	if q<0. or q>29.:return
	var p=route[i]
	var gain=1. if i==0 or i==route.size()-1 else .7
	for j in 6:
		var dt=q-LAND[j]
		var a=gate(-.1,.8,2.,10.,dt)*gain
		var angle=(j-2.5)*.49
		var v=forward.rotated(angle)
		var point=p+across*OFFSET[j]*.075
		dart(point-v*31.,point+v*(159.+36.*j)*glide(dt/7.),23.,DYE[j],a)
		shards(point,forward,dt,DYE[j],6,256.+j*15.,.92,j*.51)
	star(p,forward,165.,ICE,gate(-.1,1.,4.,10.,q)*gain)
	var g=gate(0.,1.,6.,19.,q)*gain
	if g>.01:
		# Two separated bow shocks open around the body, normal to the shot.
		for sign0 in [-1.,1.]:
			var length=(74.+156.*glide(q/19.))*gain
			var mid=p+forward*glide(q/18.)*86.
			stroke(mid+across*length*sign0-forward*92.,mid+across*length*.56*sign0+forward*65.,mid,19.,ICE if sign0>0 else GOLD,g*.91)
		if i==route.size()-1:
			for j in 6:
				var v=forward.rotated((j-2.5)*.24)
				var dt=q-LAND[j]
				var edge0=p+v*(143.+53.*j)*glide(dt/10.)
				dart(edge0-v*117.*(1.-smoothstep(5.,15.,dt)),edge0,26.,DYE[j],gate(1.,5.,9.,16.,dt)*.82)
		if g>pulse*.85:
			pulse=g*1.19
			tip=p
			hue=ICE
