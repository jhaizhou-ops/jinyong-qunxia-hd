extends RefCounted
## Local time in 60 Hz ticks. The moving tip, frozen release point, impact
## and grounded residue each have a different frame of reference.
const Library=preload("res://combat/dragon/library.gd")
const WHITE=Color("fff8da")
const INK=Color("151627")
const BOLTS=[77,81,83,84,101]
const FLOWERS=[58,99,209]
const FIRE=[59,87,89,94]
const PEAKS=[63,73,74,95]
const CIRCLES=[54,57,62,64,82,85,91,96,100,102,103]
const HIGH=[56,74,77,81,83,86,89,92,95,97,101]
static var textures={}
static var data:FileAccess
var plan
var sheet
var k:int
var side:float
var swing:float
var count:int
var radius:float
var draw_scale:float
var start:Vector2
var dest:Vector2
var normal:Vector2
var center:Vector2
var progress:float
var gust:float
var stage:float
var rise:float
var fade:float
var a:float
var cel:float
var reach:float
var t:float
var release:float
var palm:bool
var glints=[]
var shards=[]
var lines=[]
var sparks=[]

static func texture(rec):
	var key=int(rec[0])
	if textures.has(key):return textures[key]
	if data==null:data=FileAccess.open("res://combat/dragon/effects.bin",FileAccess.READ)
	data.seek(key)
	var image=Image.new()
	if image.load_webp_from_buffer(data.get_buffer(int(rec[1])))!=OK:
		push_error("Bad Dragon effect frame at %d"%key)
		return null
	image.generate_mipmaps()
	if textures.size()>=72:textures.erase(textures.keys()[0])
	textures[key]=ImageTexture.create_from_image(image)
	return textures[key]

func setup(f):
	k=f.code
	plan=Library.score.profiles[str(k)]
	sheet=Library.sheets[str(k)]
	side=f.axis.x
	swing=plan.bend
	count=int(plan.num)
	f.tint=Color({54:"52ecd8",55:"ffcd64",56:"ffd780",64:"ed538b",65:"c38aff",89:"ff7131",96:"79bdf6",100:"c5fbff",102:"ffbd5d",103:"8fbcff"}.get(k,plan.tone))
	f.hit=sheet.hit
	dest=f.dest
	palm=f.caster.style in [0,1] or not f.caster.keyframes[f.caster.primary].get("weapon",false)
	start=f.caster.home+(f.caster.travel_anchor if palm else f.cast_tip)
	normal=Vector2(-f.dir.y,f.dir.x)*side
	var b=sheet.bounds
	center=Vector2(b[0]+b[2],b[1]+b[3])*.5
	radius=clampf(183.*plan.power+absf(swing)*.44,130.,325.)
	var span=maxf(b[2]-b[0],b[3]-b[1])
	draw_scale=clampf((radius*2.3+(190. if k in HIGH else 0.))/span,.64,4.3)
	if k in [60,61]:
		draw_scale=.84
		center=Vector2(-36.,-86.)
	if k in [53,55,75,80,99]:draw_scale*=.78
	if k in HIGH:center.y+=64./draw_scale
	if k in [86,92,101]:center.y+=40./draw_scale
	f.legend.reaction=2 if plan.kind=="frost" else 1 if k in FIRE else 6 if k in FLOWERS else 3 if plan.kind=="edge" else 4 if k in CIRCLES else 0

func envelope(f):
	var wide=430. if f.primary else 243.
	var tall=850. if f.primary and k in HIGH else 668.
	return Rect2(f.target_feet-Vector2(wide,tall),Vector2(wide*2.,tall+142.))

func cut(f):
	if k in [86,72,78,85,93]:return Vector2(side*.59,-.81)
	if k in [59,63,73,77,81,87,92,101,104]:return Vector2(side*.34,.94)
	if k==53:return Vector2(-side*.38,.92)
	return Vector2(side,.17).normalized()

func drive(f):
	if k in [53,54,64,96,103]:return -f.dir
	if k in [56,86,93,99]:return (f.dir+Vector2.UP*1.32).normalized()
	if k in [74,77,81,83,89,92,95,101,104]:return (f.dir+Vector2.DOWN*1.41).normalized()
	return f.dir

func sample(f,tick):
	t=tick-f.delay
	a=t-f.hit
	f.now=t
	f.age=a
	f.span=maxf(a,0.)
	f.force=exp(-f.span*.159) if a>=0. else 0.
	f.count=0
	f.ribbons.clear()
	f.legend.live=0
	f.legend.geometry.clear()
	if f.legend.petal_surface:f.legend.petal_surface.queue_redraw()
	f.legend.dt=a
	f.legend.t=t
	f.legend.side=side
	f.legend.tint=f.tint
	glints.clear()
	lines.clear()
	shards.clear()
	sparks.clear()
	var n=sheet.frames.size()
	cel=plan.point+a*maxf(.45,(n-plan.point)/24.)
	if a<0.:cel=plan.point+a*maxf(.48,plan.point/maxf(1.,f.hit-2.))
	reach=clampf(f.flight+4.+absf(swing)*.043,5.,19.)
	release=minf(f.hit-2.,maxf(f.caster.takeoff,f.hit-reach))
	progress=clampf((t-release)/(f.hit-release),0.,1.)
	gust=smoothstep(release-4.,release+1.,t)*(1.-smoothstep(0.,8.,a))
	rise=1.-pow(1.-clampf((a+1.)/16.,0.,1.),3.)
	fade=1.-smoothstep(9.,32.,a)
	stage=smoothstep(-minf(plan.point+2.,13.),1.,a)*fade
	f.legend.accent=.71*stage
	f.dim=smoothstep(-6.,4.,t)*(1.-smoothstep(2.,23.,a))*.91*f.emphasis
	f.radius=radius*rise
	f.travel=progress
	f.src=f.caster.contact if palm else f.caster.position+f.caster.tip
	f.effect_contact=start
	f.loc=start.lerp(dest,progress)
	f.lamp=f.loc if f.primary else dest
	f.light=(.22*gust+.78*f.force+.18*stage)*f.emphasis
	if f.primary:
		var charge=smoothstep(f.caster.start,release,t)*(1.-smoothstep(release,release+4.,t))
		if charge>.005:
			var socket=f.src.lerp(start,smoothstep(release-2.,release,t))
			f.field(0,socket,Vector2.ONE*126.,0.,charge*.56,f.tint)
			if palm and k in [54,56,60,75,91,102]:f.field(1,socket,Vector2.ONE*(26.+48.*charge),0.,charge*.62,f.tint)
			if not palm:
				f.ribbon(f.caster.contact,(socket+f.caster.contact)*.5+normal*13.,socket,12.,charge*.86,f.tint)
		if gust>.001:deliver(f)
		if stage>.002 or a>-18. and a<0.:impact(f)
		highlights(f,charge)
	else:
		echo(f)
	for i in range(f.count,f.pool.size()):f.pool[i].visible=false
	for i in range(f.legend.live,f.legend.pieces.size()):f.legend.pieces[i].visible=false
	f.pigment.queue_redraw()
	f.glow.queue_redraw()

func route(f,u,j,total):
	var w=0. if total==1 else j*2./(total-1.)-1.
	var arch=4.*u*(1.-u)
	var p=start.lerp(dest,u)
	var spread=w*swing
	match k:
		53:return p+normal*w*(48.+58.*arch)*sin(u*2.35)-Vector2(0,63.*arch)
		54,82,85,91,100,102:return p+normal*spread*sin(TAU*u)*arch
		55,56,73,75,83:return p+Vector2(0.,arch*(108. if k in [73,83] else -48.))
		57,62,64,96,98:
			var spin=j*TAU/total+u*(9. if k!=64 else -8.)
			return p+Vector2(cos(spin)*side,sin(spin)*.6)*absf(swing)*arch*.72
		58,60,88,209:return p+normal*spread*arch+Vector2(0.,sin(u*TAU+j)*42.*arch)
		61,80,97:return p
		63,74,77,81,89,92,95,101:return p+Vector2(spread*.6,-absf(swing)*1.39)*arch
		76,90,104:return p+normal*spread*(1.-cos(TAU*u))*.5
		79:return p+normal*(absf(sin(u*PI*3.))*75.-40.)*arch
		84:return p+normal*54.*sin(u*PI*4.)*arch
		86,93:return p+Vector2(side*w*63.,107.)*arch
		103:return p+normal*arch*(w*151.-78.)
		105:return p+Vector2(0,175.*sin(TAU*u)*arch)
	return p+normal*arch*(swing*(.65+w*.51))

func deliver(f):
	# Repertoire draws a single weapon, cord or animal with the real socket.
	if k in [80,84,93,105]:return
	var strands=1 if k in [55,56,73,74,75,79,83,84,93,95,97,105] else count
	for j in strands:
		var stagger=(.37*j/maxf(1.,strands-1.)) if k in [58,59,72,81,88,92,94,98,104,209] else 0.
		var u=clampf(progress*(1.+stagger)-stagger,0.,1.)
		var v=pow(u,1.58 if k in [61,75,80,83,93] else 1.19)
		var tail=maxf(0.,v-(1. if k in [60,61,79,80,105] else .44))
		var end=route(f,v,j,strands)
		var hue=WHITE if j%2 and k in [82,86,90,100,102] else f.tint
		var width=5. if k in [60,61,80,88,97,209] else 12. if strands>2 else 22.
		var divisions=8 if k in [79,84,105] else 2
		for s in divisions:
			var x=lerpf(tail,v,s/float(divisions))
			var y=lerpf(tail,v,(s+1.)/divisions)
			var p=route(f,x,j,strands)
			var q=route(f,y,j,strands)
			var mid=route(f,(x+y)*.5,j,strands)
			f.ribbon(p,mid*2.-(p+q)*.5,q,width,gust*.92,hue)
			if k in [79,105]:lines.append([p,q,8.,Color(INK if k==79 else WHITE,gust)])
		if k in [58,209]:petal(end,16.,j*2.+v*6.,gust,Color("ffd6da"))
		elif k in [60,61,75,80,93,98,103,105]:glints.append([end,32.,hue,gust])
		elif k in [59,72,78,85,86,90,94,104]:
			var x=cut(f) if k!=90 else Vector2(side,1. if j==0 else -1.).normalized()
			f.ribbon(end-x*130.,end+f.dir*44.,end+x*100.,31.,gust,hue)
	if k in [75,102]:
		f.field(1,f.loc,Vector2.ONE*radius*.58,0.,gust*.87,f.tint)
	if k==61:
		var stone=start.lerp(dest,pow(progress,1.58))
		f.field(1,stone,Vector2.ONE*44.,0.,gust,WHITE)
		for j in 3:
			var q=clampf(progress*1.44-j*.37,0.,1.)
			var ring_pt=start.lerp(dest,.16+j*.24)
			f.field(9,ring_pt,Vector2(103.,53.)*q,f.dir.angle()+1.57,sin(q*PI)*gust,f.tint)
	if k==61 or k==80:
		f.ribbon(start,(dest+start)*.5,dest.lerp(start,1.-progress),11.,gust,WHITE)

func impact(f):
	var v=f.tint
	var ground=f.target_feet
	var p=dest
	var u=rise
	var size=radius*(1. if f.primary else .74)
	var leg=f.legend
	var open=smoothstep(-10.,6.,a)
	var dissolve=smoothstep(8.,31.,a)
	if stage>.01:
		f.field(0,p,Vector2.ONE*size*1.26,0.,stage*.43,v)
	if k in [57,62,82,85,91,96]:
		var spin=-1. if k==96 else 1.
		var flat=.35 if k in [62,91,96] else .78
		for j in count:
			var angle=spin*(a*.094+j*TAU/count)
			var r=size*(.28+.72*open)
			if k==96:r=size*(1.22-.9*u)
			var origin=p
			if k in [62,96]:origin+=Vector2(0,168.-j*326./count-u*70.)
			var turn=1. if k!=82 or j==1 else -1.
			var b=origin+ring(angle,r,flat)
			var c=origin+ring(angle+1.94*turn,r*.94,flat)
			var knee=origin+ring(angle+.97*turn,r*1.61,flat)
			var hue=WHITE if j==0 and k in [82,100,102] else v
			f.ribbon(b,knee,c,21. if count<=3 else 10.,stage*.76,hue)
			if k==57:
				glints.append([c,51.,hue,stage])
		if k==62:
			f.field(14,p,Vector2(310,390),0.,stage*.68,v)
			for j in 5:
				var h=fposmod(j*.2+.024*a,1.)
				var w=126.+h*h*216.
				var top=ground-Vector2(0,39.+h*446.)
				var arc=Vector2(w*side,-41.)
				f.ribbon(top-arc,top+Vector2(0.,142.*spin),top+arc,19.+9.*h,stage*sin(PI*h),v)
		if k==91:f.field(8,p,Vector2.ONE*size*(.42+u),0.,stage*.55,v)
	elif k==74:
		# Sumeru descends in receding layers instead of thrusting up like a sword.
		for j in 3:
			var lift=smoothstep(-8.+j*1.7,4.+j*1.7,a)
			var q=ground+Vector2(side*(j-1)*136.,-568.+lift*(154.+j*63.))
			leg.ink(f,"vista",0,q,Vector2(798.,581.)*(1.-.15*j),stage*.31,0,3,open,dissolve,0.,side if j%2 else -side,Color("ffdcb4"))
			f.ribbon(q-Vector2(148.,0.),q+Vector2(0.,144.),q+Vector2(148.,0.),23.,stage,v)
		f.field(10,ground,Vector2(415.,116.),0.,stage*.89,v,INK,0)
	elif k in PEAKS:
		for j in count:
			var w=(j-(count-1)*.5)
			var h=smoothstep(-3.,6.,a-absf(w)*1.5)
			var root=ground+Vector2(w*side*74.,w*19.)
			var height=(326.+101.*cos(j*4.))*h
			var apex=root+Vector2(w*24.,-height)
			if h>.01:
				shard(root,apex,31.*h,stage*.75,v)
				if k==95:shard(root-Vector2(0,670.-u*180.),apex+Vector2(17.,56.),17.*h,stage*.79,v)
		leg.ink(f,"earth",1 if k==95 else 0,p,Vector2(530,501),stage*.7,0,1,open,dissolve,0.,side,v)
		f.field(10,ground,Vector2(size*1.2,84.),0.,stage*.85,v,INK,0)
	elif k in FLOWERS:
		for j in count:
			var angle=TAU*j/count-1.5
			var z=clampf((a+4.-j*.42)/18.,0.,1.)
			var edge=Vector2.from_angle(angle)
			if k==99:
				var base=p+Vector2(0,105)
				shard(base,base+Vector2(edge.x*204.,-159.+edge.y*119.)*u,29.*u,stage*.67,v)
			else:
				var q=p+edge*(size*(1.-pow(1.-z,3.)))+Vector2(side*91.*z,z*z*114.)
				petal(q,13.+17.*z,angle+a*.13,stage,v)
				if k==58:petal(q+edge*16.,21.,angle-a*.09,stage,WHITE)
				else:f.ribbon(p,p+edge*184.+normal*56.,q,8.,stage*.66,WHITE)
		if k==99:leg.ink(f,"seasons",2,p+Vector2(side*51.,-43.),Vector2(617,412),stage*.98,4,2,open,dissolve,0.,side)
	elif k==89:
		for j in 3:
			var tip=p+Vector2(197.*(j-1),-353.+105.*abs(j-1))
			f.ribbon(tip,tip.lerp(p,.6)+Vector2(side*58.,0.),p,32.,stage,v)
			f.field(2,tip+Vector2(0.,31.),Vector2(86.,142.),0.,stage*.72,v)
		f.field(1,p,Vector2.ONE*(202.-116.*u),0.,stage*.89,v)
	elif k in FIRE:
		for j in count:
			var w=j-(count-1.)*.5
			var base=ground+Vector2(side*w*85.,-48.-58.*u)
			if k==94:base=p+Vector2(w*105.,-71.*u)
			if k==87:
				base.y-=51.*cos(w*2.+t*.27)
				f.field(3,base,Vector2(74.,159.),w*.29,stage*.79,v,INK,4)
				f.field(1,base-Vector2(0.,51.),Vector2.ONE*61.,0.,stage*.65,v)
			elif k==94:f.field(15,base,Vector2(210.,84.),-1.57+w*.86,stage*.84,v,INK,4)
			else:f.field(2,base,Vector2(110.,165.+u*86.),w*.31,stage*.93,v,INK,4)
			if k==94:f.ribbon(p,base-Vector2(0,212.),base+Vector2(w*147.,-94.),26.,stage,v)
		if k==59:f.field(9,p,Vector2.ONE*size*(.4+u),0.,stage,v)
	elif k in [55,56,75]:
		if k==55:
			for j in 7:
				var q=p+Vector2(sin(j*2.)*36.*side,137.-j*46.)
				glints.append([q,31.,v,stage*smoothstep(-4.,3.,a-j*.73)])
		if k==56:f.field(7,p,Vector2(341.,60.+61.*u),PI*.5,stage*.85,v)
		if k==75:leg.ink(f,"sacred",1,p,Vector2.ONE*420.,stage*.76,4,1,open,dissolve,0.,side,v)
	elif k==60:
		# Converging knots across the target's silhouette.
		for j in 6:
			var r=(j-2.5)*57.*(1.22-.46*u)
			for flip in [1.,-1.]:
				var e=Vector2(side,flip).normalized()
				var q=p+e.orthogonal()*r
				f.ribbon(q-e*221.,q+f.dir*(1.-u)*124.,q+e*221.,8.,stage*.82,v)
				glints.append([q+e*221.,34.,WHITE,stage])
	elif k in [61,80,93,97,98,105]:
		for j in count:
			var angle=j*TAU/count+a*.047
			var q=p+ring(angle,142.*(1.-u),.81) if count>1 else p
			if k==98:q=p+Vector2((j-1.5)*89.*side,87.*sin(j*1.4+a*.14))
			if k==105:q=p+Vector2(side*cos(angle)*184.,92.*sin(angle)-64.)
			if k==61:f.ribbon(p-f.dir*94.,p,p+f.dir*(120.+122.*u),11.,stage,v)
			if k==80:
				f.ribbon(p-f.dir*378.,p,p+f.dir*(101.+153.*u),18.,stage,v)
				for sign0 in [-1.,1.]:f.ribbon(p-f.dir*220.,p+normal*sign0*81.,p+f.dir*89.,7.,stage,v)
			if k==93:
				f.ribbon(p+Vector2(-side*78.,157.),p+Vector2(137.*side,-62.),p+Vector2(99.*side,-318.*u),27.,stage,v)
				f.ribbon(p-f.dir*257.,p,p+f.dir*241.*u,9.,stage,WHITE)
			if k==105:
				f.ribbon(p-f.dir*123.,p+Vector2(side*228.,-162.),q,12.,stage,v)
				f.field(1,q,Vector2.ONE*51.,0.,stage,v)
			glints.append([q,63.,v,stage])
		if k in [61,97]:f.field(9,p,Vector2(265,143)*(.3+u),f.dir.angle()+1.57 if k==61 else 0.,stage,v)
	elif k in [65,88]:
		for j in 3:
			f.field(3,p+Vector2(sin(j*7.+t*.1)*141.,81.-j*93.-u*52.),Vector2(210,152),side*j*.37,stage*.61,v)
		if k==88:
			for j in 13:
				var q=p+Vector2.from_angle(j*2.4)*size
				f.ribbon(q,q.lerp(p,.5)+normal*82.,p,6.,stage*(.54+.42*sin(j+a*.41)),WHITE)
	elif k==92:
		for j in count:
			var w=j-(count-1.)*.5
			var down=smoothstep(-9.,1.,a-absf(w)*1.61)
			var q=ground+Vector2(side*w*102.,-27.-w*w*11.-521.*(1.-down))
			var handle=q+Vector2(side*w*28.,-288.)
			shard(handle,q,18.,stage*.79,v)
			f.ribbon(handle-Vector2(0.,76.),handle.lerp(q,.4),q,16.,stage*.77,v)
			lines.append([handle-Vector2(24,0),handle+Vector2(24,0),4.,Color(WHITE,stage*.74)])
			glints.append([q,66.,v,down*stage])
	elif k in [53,72,76,78,79,86,90,104]:
		for j in count:
			var w=j-(count-1)*.5
			var axis=cut(f)
			if k==86:axis=Vector2(-side*.19,-1.).normalized()
			if k==104:axis=Vector2(side*.91,.43+w*.12).normalized()
			if k==90:axis=Vector2(side,1. if j==1 else -1.).normalized()
			var q=p+axis.orthogonal()*w*(26. if k==53 else 132. if k==86 else 51.)
			var bow=Vector2(side*minf(absf(swing),166.),0.)
			if k==86:bow=Vector2.ZERO
			if k==90:bow=axis.orthogonal()*88.
			if k==104:bow=Vector2(0.,-171.)
			if k==78:bow*=1.9
			if k==79:
				leg.ink(f,"xieyi",j,p+Vector2(w*38.,w*63.),Vector2(480,287),stage*.95,5,1,open,dissolve,0.,side,WHITE)
			else:
				var end=q+axis*size*(.21+u)
				f.ribbon(q-axis*size,q+bow,end,26. if k!=53 else 15.,stage,v if j%2==0 else WHITE)
				glints.append([end,38.,v,stage*(.29 if k==53 else 1.)])
	if k in [77,81,101] and f.primary:
		var w=Vector2(side*211.,-309.) if k!=81 else Vector2(211.*side,217.)
		f.ribbon(p-w*.61,p+Vector2(side*89.,-86.),p+w,21.,stage,v)
		if k==101:leg.ink(f,"weather",0,p-Vector2(0.,270.),Vector2(531.,383.),stage*.76,5,1,open,dissolve,0.,side,v)
	if k in BOLTS and f.primary and a>=-5. and a<=14.:
		for j in count:
			var w=j-(count-1.)*.5
			var q=p+Vector2(w*83.,0.)
			var high=q+Vector2(side*(w*49.+56.),-512.)
			if k==101:high=p+Vector2(w*273.,-383.)
			if k==81:high=p+Vector2(side*(w*141.-55.),-350.+w*100.)
			if k==84:high=p-f.dir*112.
			if k==83:high=ground
			if k==97:high+=Vector2(side*115.,135.)
			var flash=smoothstep(-5.,0.,a-j*.92)*(1.-smoothstep(1.,12.,a-j*.92))
			if flash>.04:sparks.append([high,q,roundf(t*.38)+j*3.,4.,flash,j==0])
	if f.primary and plan.power>1.07:
		f.field(9,ground,Vector2(size*1.34,size*.58)*(.15+u),0.,stage*.71,v,INK,0)

func ring(theta,r,flat):
	return Vector2(cos(theta)*side,sin(theta)*flat)*r

func petal(p,r,angle,alpha,hue):
	var tangent=Vector2.from_angle(angle)*r
	var n=tangent.orthogonal()*.48
	shards.append([[p-tangent,p+n,p+tangent*.8+n*.34,p+tangent,p-n],Color(hue,alpha)])
	lines.append([p-tangent,p+tangent*.72,2.,Color(WHITE,alpha*.72)])

func shard(p,q,width,alpha,hue):
	if width<.25 or p.distance_squared_to(q)<2.:return
	var n=(q-p).normalized().orthogonal()*width
	var mid=p.lerp(q,.34)
	shards.append([[p,mid+n,q],Color(INK,alpha*.83)])
	shards.append([[p,mid-n,q],Color(hue,alpha*.72)])
	lines.append([mid-n,q,3.,Color(WHITE,alpha)])

func paint(f):
	var canvas=f.pigment
	for piece in shards:canvas.draw_colored_polygon(piece[0],piece[1])
	for l in lines:canvas.draw_line(l[0],l[1],l[3],l[2],true)
	if cel<0. or cel>=sheet.frames.size():return
	var gain=smoothstep(-1.,1.6,cel)*(1.-smoothstep(sheet.frames.size()-2.,sheet.frames.size(),cel))
	if k in [60,61] and a<0.:gain*=progress
	if k not in [54,57,60,61,62,64,77,81,83,89,92,97,101,103]:gain*=smoothstep(-5.,-.35,a)
	if k in [62,63,64,65,76,78,87,89,92,103]:gain*=.42
	if k in [53,56,80,93,74,95,99]:gain*=.62
	if k in [54,56,65,89,96,100,102,103]:gain*=.59
	if not f.primary:gain*=.44
	if gain<.005:return
	var idx=int(cel)
	for j in 2:
		if idx+j>=sheet.frames.size():break
		var mix_weight=absf(1.-j-(cel-idx))
		if mix_weight<.015:continue
		var rec=sheet.frames[idx+j]
		var im=texture(rec)
		if not im:continue
		var zoom=draw_scale*(1. if f.primary else .74)
		var origin=dest
		if k in [60,61]:
			# Two original sequences include long left-to-right streaks in the cel.
			# Register their local x-axis with the actual release line.
			origin=start.lerp(dest,progress)
		var angle=atan2(dest.y-start.y,absf(dest.x-start.x)) if k in [60,61] else 0.
		var offset=Vector2(rec[2],rec[3])-center
		canvas.draw_set_transform(origin,side*angle,Vector2(side,1.)*zoom)
		canvas.draw_texture(im,offset,Color(Color.WHITE,gain*sqrt(mix_weight)*(.86 if k not in [54,74,101] else .62)))
	canvas.draw_set_transform(Vector2.ZERO)

func sparkle(f):
	for b in sparks:f.bolt(b[0],b[1],b[2],b[3],b[4],b[5])
	for g in glints:f.flash(g[0],g[1],g[2],g[3])
	if a<0. or a>=31.:return
	if k in [55,56,65,89,96,103,58,99,209,64,100]:return
	var n=roundi((9.+plan.power*7.) if f.primary else 6.)
	for i in n:
		var phi=i*2.39996+k
		var speed=130.+98.*cos(phi*8.41)
		var dir=Vector2.from_angle(phi)
		if k in [53,61,79,80,93]:dir=f.dir.rotated(cos(phi)*.83)
		var p=dest+dir*speed*rise+Vector2(side*a*1.9,.24*a*a-a*4.)
		var ink=WHITE if i%3==0 else f.tint
		if i%4==0:f.flash(p,11.+7.*sin(phi),ink,fade)
		else:f.glow.draw_line(p-dir*(24.-rise*16.),p,Color(ink,fade*.84),2.4,true)

func echo(f):
	# Local responses are keyed to each victim's clock. Leave the full
	# chapter (sky, apparition and floor) to the lead.
	if a< -5. or a>23.:return
	var hot=window(a,-5.,1.,5.,22.)
	var p=dest
	var v=f.tint
	var n=f.dir.orthogonal()
	var u=rise
	f.field(0,p,Vector2.ONE*173.,0.,hot*.61,v)
	if k in [58,209,99]:
		for j in 5:
			var d=Vector2.from_angle(j*TAU/5.+f.seed)
			var q=p+d*(34.+146.*u)+Vector2(0,a*a*.16)
			if k==99:shard(p+Vector2(0,96.),q,19.,hot,v)
			else:f.legend.add_petal(f,q,d.angle(),u,42.,18.,.3,j*.36,u*.81,hot,j,Color("ffbbca"))
	elif k in FIRE:
		for j in [-1.,1.]:
			f.field(2,p+Vector2(56.*j,67.-u*96.),Vector2(83.,161.),j*.36,hot,v,INK,4)
			f.ribbon(p+Vector2(-j*72.,129.),p+Vector2(j*142.,.0),p+Vector2(j*39.,-128.-54.*u),16.,hot,v)
	elif k in [55,56,83,97]:
		f.ribbon(p+Vector2(0,216.),p,p-Vector2(0.,66.+174.*u),29.,hot,v)
		for j in 3:glints.append([p-Vector2(0,j*64.-66.),51.,v,hot])
	elif k in BOLTS:
		if a<=8.:sparks.append([p+Vector2(42.*side,-304.),p,roundf(t*.33),3.,hot,false])
	elif k in [54,64,96,100,102,103,62]:
		for j in [-1.,1.]:
			var q=p+n*j*(179.-124.*u)
			f.ribbon(q-f.dir*95.,q+n*j*94.,p+f.dir*125.,18.,hot,v)
			if k==103:glints.append([q,78.,WHITE,hot])
	elif plan.kind=="edge" or plan.kind=="point":
		var axis=cut(f) if plan.kind=="edge" else f.dir
		f.ribbon(p-axis*169.,p+n*47.,p+axis*179.,18.,hot,v)
	else:
		f.field(8,p,Vector2.ONE*(68.+139.*u),0.,.72*hot,v)
	if k in [63,73,74,95]:f.legend.rocks(f,1 if k==95 else 0,f.target_feet,266.,.73,a,v)

func window(x,b,c,d,e):
	return smoothstep(b,c,x)*(1.-smoothstep(d,e,x))

func highlights(f,charge):
	var l=f.legend
	var v=f.tint
	var p=dest
	var foot=f.target_feet
	var root=f.caster.home
	var heart=root-Vector2(0.,220.)
	var open=smoothstep(f.caster.start-1.,release,t)
	var lift=smoothstep(-11.,3.,a)
	var leave=smoothstep(8.,32.,a)
	var begin=window(a,-16.,-5.,2.,18.)
	var grow=smoothstep(-6.,10.,a)
	var show=window(a,-4.,4.,13.,31.)
	var u=rise
	var behind=-f.z_index+1
	var size=Vector2.ONE
	var gild=Color("ffcd65")
	var night=Color("424178")
	var peak=maxf(charge,begin)
	match k:
		53:
			# One slashing hand opens into five curved talons. Dark roots read on snow.
			var hook=cut(f)
			for j in 5:
				var q=p+hook.orthogonal()*(j-2.)*31.
				var speed=smoothstep(-5.+j*.9,4.+j*.9,a)
				var head=q+hook*228.*speed
				var base=q-hook*196.
				var elbow=q+Vector2(side*79.,-27.)
				f.ribbon(base,elbow,head,17.,stage*.88,Color("ed274a"))
				lines.append([head-hook*99.,head,6.,Color("661024",stage*.8)])
			l.ink(f,"xieyi",2,p,Vector2(492.,385.),show*.81,0,3,grow,leave,0.,side,Color("ff4229"))
		54:
			# A pair of waves trade places through a narrow waist.
			for j in [-1.,1.]:
				var sw=side*j
				var pt=p+Vector2(sw*(223.-u*113.),j*94.)
				l.ink(f,"vista",1,pt,Vector2(491.,439.),begin*.86,0,2,lift,smoothstep(.0,18.,a),0.,-sw,Color("73ddff") if j<0. else Color("ffdc8d"))
				f.ribbon(pt+Vector2(sw*131.,-j*128.),p+Vector2(-sw*142.,-j*33.),p+Vector2(-sw*(84.+239.*u),j*88.),28.,stage,v if j<0. else gild)
			f.field(14,p,Vector2(258.-135.*u,267.),0.,stage*.94,v)
		55:
			var shrine=heart-Vector2(0.,118.+open*81.)
			l.ink(f,"sacred",0,shrine,Vector2(608.,670.),peak*.95,behind,1,open,smoothstep(-3.,19.,a),0.,side,WHITE,.96,.21)
			l.ink(f,"sacred",3,root-Vector2(0,57.),Vector2(642.,364.),peak*.82,behind,1,open,smoothstep(1.,16.,a))
			for j in [-1.,1.]:
				f.ribbon(p+Vector2(0.,202.),p+Vector2(j*171.,0.),p-Vector2(0.,226.),19.,show,v)
			l.ink(f,"sacred",3,foot-Vector2(0.,59.),Vector2(441.,213.),show*.87,0,1,grow,leave)
			f.field(7,p,Vector2(289.,54.),1.57,show*.85,v)
		56:
			var sun=heart+Vector2(-side*83.,-235.-open*93.)
			l.ink(f,"sacred",2,sun,size*282.,peak*.85,behind,1,open,smoothstep(-3.,16.,a),0.,side,Color("ffdf94"),.82,.24)
			l.ink(f,"scroll",1,heart-Vector2(0.,41.),Vector2(791.,513.),peak*.74,behind,1,open,smoothstep(-4.,14.,a),0.,side,Color("99bcc6"))
			l.ink(f,"thrust",0,p-Vector2(0.,88.*u),Vector2(477.,552.),stage*.78,0,1,lift,leave,-1.57,side)
		57:
			l.ink(f,"jade",1,start.lerp(dest,progress)-Vector2(0.,76.),Vector2(349.,263.),gust*.9,4,2,open,smoothstep(-3.,8.,a),0.,side)
			l.ink(f,"jade",2,p,Vector2(341.,314.),stage*.77,0,1,lift,leave,0.,-side)
		58,209:
			# Butterflies peel off the feints. The sword palm scatters blossom
			# downwind along cutting lines, never opening the sunflower corolla.
			if k==58:
				for j in 3:
					var off=Vector2(side*137.*(j-1),-102.+58.*sin(t*.25+j))
					var wing=.36+.64*absf(cos(t*.31+j))
					l.ink(f,"wings",2,start.lerp(p,progress)+off,Vector2(159.*wing,119.),gust*.92,6,5,1.,0.,.25*(j-1),side,Color("ffc5fc"))
			else:l.ink(f,"seasons",0,p+Vector2(0.,-108.),Vector2(629.,412.),stage*.95,0,2,lift,leave,0.,side)
			for j in 18:
				var delta=a-j%5*1.2
				var z=clampf((delta+2.)/25.,0.,1.)
				var d=Vector2.from_angle(j*2.4+.08*delta)
				var q=p+d*(64.+(189.+66.*cos(j))*(1.-pow(1.-z,3.)))+Vector2(side*z*109.,219.*z*z-88.*z)
				if k==209:q+=f.dir*142.*z
				l.add_petal(f,q,d.angle(),.75,36.+18.*sin(j),17.,.23,j*.4,z,window(delta,-3.,2.,12.,26.),j,Color("ffacde") if k==58 else Color("ffdcc3"))
		62:
			l.ink(f,"weather",1,p-Vector2(side*42.,69.*u),Vector2(631.,752.),begin*.76,0,1,lift,smoothstep(3.,21.,a),0.,side,Color("7dfff1"))
			f.field(10,foot,Vector2(358.,83.),0.,stage*.91,v,INK,0)
		64:
			l.ink(f,"weather",2,heart,Vector2(520.,596.),charge*.73,behind,3,open,0.,0.,-side,Color("ff99ac"))
			for j in 4:
				var dir=Vector2.from_angle(j*PI*.5-.09*a)
				var q=p+dir*324.*u
				f.ribbon(q,q-dir.orthogonal()*179.,p,18.,show,v)
				glints.append([p+dir*(208.-u*156.),51.,v,show])
		65:
			l.ink(f,"scroll",0,heart+Vector2(0,-78.),Vector2(705.,616.),peak*.77,behind,1,open,smoothstep(-6.,12.,a),0.,side,Color("c4a2fb"))
			l.ink(f,"weather",2,p-Vector2(0.,96.*u),Vector2(663.,398.),stage*.78,0,2,lift,leave,0.,side,Color("ffbad3"))
			for j in 19:
				var q=p+Vector2(sin(j*12.+a*.06)*302.,78.*sin(j*5.)-a*6.)
				glints.append([q,13.+9.*sin(j),Color("ffcd94"),stage])
		73:
			l.ink(f,"scroll",1,p+Vector2(0,-129.*u),Vector2(767.,444.),begin*.82,0,1,lift,smoothstep(2.,16.,a),0.,side,Color("e1c7a2"))
		74:
			l.ink(f,"scroll",0,heart-Vector2(0.,116.),Vector2(689.,646.),charge*.8,behind,1,open,0.,0.,side,Color("abd0c4"))
			l.ink(f,"sacred",1,p-Vector2(0.,279.-263.*u),Vector2(428.,481.),stage*.81,4,3,lift,leave,0.,side)
		77,81,101:
			# A flash from the actual blade, a fan of thunder sabres or a cleft cloud.
			if k==77:
				l.ink(f,"weather",0,p-Vector2(0,243.),Vector2(410.,447.),begin*.75,0,3,lift,smoothstep(0.,14.,a),0.,side,Color("ffc76d"))
				if a> -7. and a<3.:sparks.append([start,p,t*.2,3.,gust,true])
			if k==81:
				for j in [-1.,1.]:
					l.ink(f,"thrust",1,p+Vector2(j*119.,-46.),size*431.,stage*.86,4,3,lift,leave,j*.79,j)
			if k==101:
				var top=p-Vector2(0.,289.)
				l.ink(f,"steel",0,top+Vector2(0.,283.*u),Vector2(261.,681.),stage*.93,5,3,lift,leave,0.,side,Color("e5bbff"))
				l.ink(f,"weather",2,top,Vector2(744.,391.),begin*.83,0,4,lift,smoothstep(2.,14.,a),0.,side)
		78:
			l.ink(f,"thrust",2,p+Vector2(side*53.*u,21.),Vector2(531.,517.),stage*.93,4,2,lift,leave,-.56,side,Color("ffa0fc"))
		79:
			l.ink(f,"scroll",2,heart,Vector2(530.,466.),charge*.75,behind,2,open,0.,0.,side,Color("deceaa"))
			l.ink(f,"xieyi",3,p+Vector2(side*132.,-72.),Vector2(404.,366.),show*.85,4,2,grow,leave,0.,side,Color("ff4222"))
		83:
			l.ink(f,"earth",0,foot-Vector2(0.,73.),Vector2(619.,404.),stage*.84,0,1,lift,leave,0.,side)
			l.ink(f,"spiral",1,foot,Vector2(735.,332.),show*.77,behind,0,grow,leave,0.,side,Color("ffbb64"))
		86:
			for j in [-1.,1.]:
				l.ink(f,"thrust",0 if j<0. else 1,p+Vector2(j*106.,-84.*u),Vector2(289.,360.),stage*.73,4,1,lift,leave,-1.5,j)
		87:
			l.ink(f,"soul",2,p-Vector2(0,141.*u),Vector2(544.,447.),stage*.82,0,1,lift,leave,0.,side)
		89:
			# Three flame tongues meet under a single rising firebird.
			var q=heart.lerp(p,progress)+Vector2(0.,-182.-73.*sin(PI*progress))
			l.ink(f,"plume",0,q,Vector2(630.+243.*progress,431.+172.*progress),peak*.91,behind,4,open,smoothstep(-2.,14.,a),0.,side,Color("ffdbad"),.93,.37)
			l.ink(f,"earth",3,p+Vector2(0.,73.-91.*u),Vector2(487.,526.),show*.8,0,1,grow,leave,0.,side,Color("ff9651"))
			for j in 21:
				var ember=Vector2(sin(j*3.78+a*.09)*243.,148.-(j%5)*53.-a*(7.+j%6))
				f.ribbon(p+ember,p+ember+Vector2(12.,-19.),p+ember-Vector2(0.,41.),6.,stage,gild)
		90:
			for j in [-1.,1.]:
				f.ribbon(start,p+Vector2(78.*side,239.*j),p+Vector2(j*123.,-117.),11.,stage*.77,Color("ff5167") if j>0. else v)
		92:
			for j in [-1.,0.,1.]:
				var y=smoothstep(-9.+absf(j)*2.,3.+absf(j)*3.,a)
				var q=p+Vector2(j*209.,-414.+309.*y)
				l.ink(f,"steel",0 if j else 1,q,Vector2(314.,793.),stage*.99,5,3,lift,leave,-j*.24,side,Color("fff2ba"))
			l.ink(f,"earth",0,foot-Vector2(0.,68.),Vector2(627.,332.),show*.8,0,1,grow,leave,0.,side)
		94:
			l.ink(f,"thrust",0,p+Vector2(54.*side*u,-59.),size*536.,stage*.86,4,2,lift,leave,-.42,side)
		95,96:
			if k==96:
				l.ink(f,"vista",2,heart-Vector2(0.,139.),Vector2(664.,635.),charge*.83,behind,1,open,0.,0.,side)
				l.ink(f,"spiral",2,foot,Vector2(763.,327.),stage*.9,behind,0,lift,leave,0.,side)
			else:
				l.ink(f,"vista",2,p-Vector2(0.,182.),Vector2(571.,368.),begin*.8,0,3,lift,smoothstep(-2.,12.,a),0.,side)
		99:
			for j in 7:
				var q=p+Vector2(side*233.*cos(j*2.4+a*.04),182.*sin(j*2.4)-a*3.)
				glints.append([q,36.,WHITE,show])
		100:
			l.ink(f,"music",0,p,Vector2(654.,437.),stage*.69,0,2,lift,leave,0.,side,Color("d1faff"))
		102:
			f.field(14,p,Vector2.ONE*(129.+113.*u),0.,stage,v*.65)
			l.ink(f,"spiral",0,p,size*(249.+203.*u),stage*.86,4,0,lift,leave,0.,side,Color("fff7cb"))
		103:
			var point0=null
			var sky=p-Vector2(0.,105.+77.*u)
			l.ink(f,"weather",2,sky,Vector2(808.,439.),stage*.65,0,2,lift,leave,0.,side,Color("8494ff"))
			for star in [Vector2(-1.,-.39),Vector2(-.67,-.17),Vector2(-.47,.17),Vector2(-.05,.26),Vector2(.33,.69),Vector2(.91,.52),Vector2(.78,-.21),Vector2(-.05,.26)]:
				var q=sky+star.rotated(.38-u*.74)*Vector2(side,1.)*328.*(.94+.14*u)
				var strength=window(a,-13.+star.x*4.,-2.+star.x*4.,10.,24.)
				glints.append([q,66.,WHITE,strength])
				f.field(0,q,size*108.,0.,strength*.69,v)
				if point0!=null:lines.append([point0,q,3.,Color(WHITE,strength)])
				if a> -3.:f.ribbon(q,q.lerp(p,.5)+normal*78.,p,8.,show*.83,v)
				point0=q
		104:
			l.ink(f,"plume",1,p-Vector2(0,136.),Vector2(495.,389.),begin*.77,0,2,lift,smoothstep(0.,16.,a),0.,side,Color("ffb869"))
