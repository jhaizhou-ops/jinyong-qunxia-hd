extends RefCounted
## Art is assembled from independent layers with a common contact clock. No input changes to the actor or the core.
const Pigment=preload("res://combat/brocade.gdshader")
const Silk=preload("res://combat/silk.gdshader")
const SUN=Color("ffe588")
const GOLD=Color("ffba38")
const WHITE=Color("fff7cd")
const CYAN=Color("6aeaff")
const PLUM=Color("c199ff")
const JADE=Color("55f6b0")
const RED=Color("ff4037")
const ROSE=Color("ff6195")
const INK=Color("180c2d")
const EMBER=Color("ff7722")
const MOON=Color("d6e8ff")
static var cache={}
var pieces=[]
var live=0
var petal_surface
var geometry=[]
var corolla=0
var t=0.
var dt=0.
var cast=0.
var id=-1
var art=0
var item=-1
var who=-1
var side=1.
var at=Vector2.ZERO
var tile=Vector2.ZERO
var source=Vector2.ZERO
var hand=Vector2.ZERO
var d=Vector2.ZERO
var n=Vector2.ZERO
var tint=GOLD
var reaction=0
var accent=0.
var theme=""
var is_lead=true
var area=false
var cells=[]
var metric=0
var material_names=[]
var motifs=[]
var studio_ink=preload("res://combat/idioms.gd").new()
var peak=0.

static func texture(name:String,frame:int):
	if not cache.has(name):cache[name]=[null,null,null,null]
	if cache[name][frame]==null:
		var plate=preload("res://combat/release/plates.gd").read("legend_"+name+str(frame))
		if plate:
			cache[name][frame]=ImageTexture.create_from_image(plate)
			return cache[name][frame]
		var path="res://combat/art/legend_"+name+".bin"
		var im=Image.new()
		var err=preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes(path))
		assert(err==OK,path)
		var width=im.get_width()/2
		var height=im.get_height()/2
		var frames=[]
		for i in 4:
			var crop=im.get_region(Rect2i((i%2)*width,(i/2)*height,width,height))
			crop.convert(Image.FORMAT_RGBA8)
			crop.generate_mipmaps()
			frames.append(ImageTexture.create_from_image(crop))
		cache[name]=frames
	return cache[name][frame]

func window(a,b,c,e,u):
	return smoothstep(a,b,u)*(1.-smoothstep(c,e,u))
func age(a,b,c,e):
	return window(a,b,c,e,dt)
func unit(u):
	return clampf(u,0.,1.)
func growth(u):
	return 1.-pow(1.-unit(u),3.)
func axis(v):
	return Vector2(v.x*side,v.y)
func ink(f,name:String,k:int,pos:Vector2,size:Vector2,amt:float,z:int,mode=0,appear=1.,decay=0.,angle=0.,flip=1.,dye=Color.WHITE,coverage=.69,spark=.48):
	if amt<=.009 or appear<=0. or decay>=1. or size.x<3. or size.y<3.:return
	if live==pieces.size():
		var node=Sprite2D.new()
		node.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		node.material=ShaderMaterial.new()
		node.material.shader=Pigment
		f.add_child(node)
		pieces.append(node)
	var node=pieces[live]
	live+=1
	node.visible=true
	node.z_index=z
	node.texture=texture(name,k)
	node.position=pos
	node.scale=Vector2(flip,1.)*size/node.texture.get_size()
	node.rotation=angle
	var m=node.material
	var paper=0
	if name=="scroll":paper=3
	if name=="xieyi":paper=2 if k==3 else 4 if dye.r>dye.g*2. else 1
	m.set_shader_parameter("paper",paper)
	var cell=name+"/"+str(k)
	if cell not in motifs:motifs.append(cell)
	m.set_shader_parameter("tick",t)
	m.set_shader_parameter("mode",mode)
	m.set_shader_parameter("open",unit(appear))
	m.set_shader_parameter("decay",unit(decay))
	m.set_shader_parameter("level",amt*f.emphasis)
	m.set_shader_parameter("dye",Vector3(dye.r,dye.g,dye.b))
	m.set_shader_parameter("opacity",coverage)
	m.set_shader_parameter("spark",spark)
	m.set_shader_parameter("grain",float(k)*5.394+posmod(name.hash(),127)*.137)
	if name not in material_names:material_names.append(name)
	metric+=1

func floor_wash(f,k,p,v,r,c,a,layer=0):
	# Keep the hot centre on contact. Let the local material take over the afterglow.
	if f.surface_id>=0 and k in [1,2]:
		v*=1.-smoothstep(3.,16.,a)*(.83 if f.surface_id in [2,4,5] else 1.)
	ink(f,"spiral",k,p,Vector2(r,r*.43),v,layer,0,growth((a+11.)/16.),smoothstep(14.,41.,a),0.,1.,c,.45,.37)

func illuminate(f,pos,c,w,sz=160.):
	if w<=.006:return
	f.field(0,pos,Vector2(sz,sz*.82),0.,w*.4,c)
	if peak<=w:
		f.lamp=pos
		peak=w
		f.light=maxf(f.light,w)
func burn(f,p,v,r,phase_tick,col):
	if phase_tick<0. or phase_tick>=38.:return
	var u=growth(phase_tick/12.)
	var open=smoothstep(-1.,5.,phase_tick)
	var fall=smoothstep(11.,34.,phase_tick)
	var levels=[1.,3.4,7.8,14.]
	for j in 4:
		var stage=window(levels[j]-2.9,levels[j]+.3,levels[j]+(2. if j<2 else 5.),levels[j]+(7. if j<3 else 21.),phase_tick)
		if f.surface_id>=0 and j==3:stage*=1.-smoothstep(7.,18.,phase_tick)*.84
		var center=p+Vector2(0.,-r*(.20+.055*j)*u-phase_tick*1.7)
		ink(f,"impact",j,center,Vector2.ONE*r*(.56+.52*u+.18*fall),stage*v*(.93 if j==2 else .76),5 if j<3 else 0,1,open,fall,0.,side,col,.87,.46)
func rocks(f,k,pos,size,gain,time,ink_color=Color.WHITE):
	if time<0. or time>42.:return
	# Only attacks that break ground throw rock slabs. Other movements get
	# a light, directional wake or a different response at the target.
	if k==0 and (f.surface_id in [0,1,3,6] or art in [16,32,46] or id in [1,14,23,45,70,78,87,88,91] or item==102):
		var fade=window(.0,3.,9.,25.,time)
		if fade<=.001:return
		var u=growth(time/15.)
		for j in [-1.,1.]:
			var v=Vector2(j,.14*j)
			var p=pos+v*size*u*.43-Vector2(0.,2.6*time)
			f.field(10,p,Vector2(.36,.12)*size,j*.18,fade*.56,tint,Color("38352c"),0)
			f.ribbon(pos.lerp(p,u*.61),pos.lerp(p,.64)-Vector2(0.,52.),p,6.,fade*.73,tint)
		return
	var rise=growth(time/12.)
	var trail=smoothstep(10.,36.,time)
	var height=size*(.45+.49*rise)
	var anchor=pos-Vector2(0.,height*.32+time*.84)
	ink(f,"earth",k,anchor,Vector2(size*(.76+.28*rise+.19*trail),height),gain*window(.0,2.,12.,37.,time),4,1,rise,trail,0.,side,ink_color,.82,.39)
func spray(f,p:Vector2,bearing:Vector2,col:Color,count:int,speed:float,phase_tick:float,fan:float=1.5):
	if phase_tick<0. or phase_tick>37.:return
	for j in count:
		var elapsed=phase_tick-(j%7)*.61
		if elapsed<=0.:continue
		var w=window(0.,1.,4.+j%5,14.+j%17,elapsed)
		if w<.012:continue
		var v=bearing.rotated(fan*sin(61.8*j+f.seed)+.22*sin(j*.71))
		var velocity=speed*(.49+.51*absf(sin(j*51.22)))
		var last=p+velocity*v*(1.-exp(-.126*maxf(0.,elapsed-2.7)))
		var tip=p+velocity*v*(1.-exp(-.126*elapsed))
		var fall=Vector2(0.,.34*elapsed*elapsed)
		f.ribbon(last+fall*.78,tip.lerp(last,.43)+fall*.87,tip+fall,2.+j%5,w*.87,WHITE if j%6==0 else col)
		if j%7==0:f.field(0,tip+fall,Vector2.ONE*(24.+j%37),0.,w*.74,col)

func add_petal(f,center:Vector2,angle:float,opening:float,length:float,width:float,lift:float,roll:float,peel:float,alpha:float,index:int,mult:Color):
	if alpha<.01 or length<1.:return
	if petal_surface==null:
		petal_surface=Node2D.new()
		petal_surface.material=ShaderMaterial.new()
		petal_surface.material.shader=Silk
		petal_surface.z_index=8
		petal_surface.draw.connect(render_petals)
		f.add_child(petal_surface)
		RenderingServer.canvas_item_set_custom_rect(petal_surface.get_canvas_item(),true,Rect2(-20000,-20000,40000,40000))
	var sweep=lerpf(.13,1.72+lift,opening)+peel*.84
	var twist=roll+peel*sin(index*7.624)*4.44
	geometry.append([Vector4(center.x,center.y,angle,sweep),Vector4(twist,length,width,index),
		Vector4(mult.r,mult.g,mult.b,alpha),5 if peel<.12 else 3,index%4])
	corolla+=1

static var shells={}
static func shell(i,steps):
	var key=i*10+steps
	if shells.has(key):return shells[key]
	var points=PackedVector2Array()
	var indices=PackedInt32Array()
	var uv=PackedVector2Array()
	for row in steps+1:
		for j in 5:
			var k=points.size()
			points.append(Vector2(i,steps))
			uv.append(Vector2(j*.25,1.-row/float(steps)))
			if row<steps and j<4:indices.append_array(PackedInt32Array([k,k+1,k+5,k+1,k+6,k+5]))
	shells[key]=[indices,points,uv]
	return shells[key]

func render_petals():
	if geometry.is_empty():return
	var canvas=petal_surface.get_canvas_item()
	var shapes=PackedVector4Array()
	shapes.resize(120)
	for i in geometry.size():
		var q=geometry[i]
		for j in 3:shapes[i*3+j]=q[j]
		var model=shell(i,q[3])
		RenderingServer.canvas_item_add_triangle_array(canvas,model[0],model[1],PackedColorArray([Color.WHITE]),model[2],PackedInt32Array(),PackedFloat32Array(),texture("silk",q[4]).get_rid())
	petal_surface.material.set_shader_parameter("shells",shapes)

func blossom(f,small:bool):
	var size=.57 if small else 1.
	var heart=at+Vector2(0.,-24.*growth((dt+1.)/15.))
	var cord=age(-20.,-12.,0.,10.)
	if small:
		for j in 5:
			var x=dt+(j%3)*1.7
			var u=unit(1.+x/11.)
			var pulse=window(-14.,-8.,-.2,5.,x)
			var end=hand.lerp(at,u)+n*(j-2.)*47.*sin(PI*u)
			var start=hand.lerp(end,smoothstep(-1.,6.,x))
			f.ribbon(start,start.lerp(end,.58)+n*(j-2.)*38.,end,3.8,pulse,ROSE)
			blade(f,end-d*145.,end,3,.86*pulse,6,u*2.,smoothstep(-1.,4.,x),Color("ffc8bd"))
		
	var origin=hand
	if not small:
		# Needles reach the heart at three distinct instants. No bud appears before the first needle.
		for i in 13:
			var theta=i*TAU/13.
			var ray=Vector2.from_angle(theta)
			var pulse=dt+(i%3)*2.
			var fly=unit(1.+pulse/11.)
			var release=window(-13.,-10.,1.,6.,pulse)
			if release<=.01:continue
			var target=at+ray*(21.+i%5*7.)
			var bend=n*(sin(theta)*142.+cos(theta*3.)*64.)
			var tip=origin.lerp(target,fly)+bend*sin(PI*fly)
			var pre=maxf(0.,fly-.12)
			var axis0=(tip-origin.lerp(target,pre)-bend*sin(PI*pre)).normalized()
			var tail=origin.lerp(tip,smoothstep(0.,6.,pulse))
			var knee=tail.lerp(tip,.49)+bend*(.37+.55*(1.-fly))
			f.ribbon(tail,knee,tip,6.,release*.53,Color("e70040"))
			f.ribbon(tail+n*2.,knee+n*2.,tip,2.3,release*.82,ROSE)
			if i%3==0 and pulse<0.:
				ink(f,"steel",3,tip-axis0*96.,Vector2.ONE*204.,release,7,5,1.,0.,axis0.angle()+PI*.5,1.,Color("ffcdc5"),.43)
			f.ribbon(tip-axis0*77.,tip-axis0*31.,tip,4.2,release,WHITE)
			if pulse>=0.:spray(f,target,ray,GOLD,4,76.,pulse,.73)
		floor_wash(f,3,tile,age(-15.,0.,13.,39.)*.81,837.,Color("ffad8a"),dt)
		for k in 5:
			var origin2=hand+Vector2(0.,-24.)
			var u=unit((dt+21.-k*.77)/15.)
			var tip=origin2.lerp(at,u)+n*(k-2)*45.*sin(PI*u)
			var tail=origin2.lerp(tip,smoothstep(-6.,4.,dt))
			f.ribbon(tail,tail.lerp(tip,.57)+n*53.*cos(t*.25+k*3.),tip,5.4,cord*.62,RED)
	if dt< -4. or dt>50.:return
	var hue=Color("ff5286")
	var wind=smoothstep(10.,38.,dt)
	# Petal bases remain joined until their own strand breaks. The outer whorl opens last and releases first.
	for layer in ([1] if small else [2,1,0]):
		var count=[9,13,17][layer]
		for j in count:
			var phase=j*TAU/count+.88*layer+.14*sin(11.*j)
			var v=Vector2.from_angle(phase)
			var phase_tick=dt+3.5-layer*3.3-j%3*1.07
			var hinge=smoothstep(-1.,9.4,phase_tick)
			var life=dt-(19.-layer*2.)-float(j%6)*.92
			var p=unit(life/25.)
			var alpha=smoothstep(-1.,2.5,phase_tick)*(1.-smoothstep(9.,25.,life))
			if alpha<.01:continue
			var r=size*(106.+layer*71.+19.*sin(phase*6.))
			var length=r*(.20+.80*growth((phase_tick+.35)/9.))*(1.-.81*growth(p*1.49))
			var point=heart+v*(size*(18.+layer*7.)*hinge)
			point+=v*r*.91*growth(p*1.6)+v.orthogonal()*size*112.*p
			point+=Vector2(side*(p*118.+sin(j*3.+8.*p)*28.*p),p*p*253.-p*165.)*size
			var rotate=phase+sin(j*2.8)*.09+sin(7.*p+j)*p
			var dye=[Color(1.,.94,.85),Color(1.,.81,.98),Color(.97,.57,.71)][layer]
			add_petal(f,point,rotate,hinge,length,length*(.39+.071*layer),.12*sin(j*8.),.24*cos(j*12.6),p,alpha,layer*23+j,dye)
			if j%3==0 and p>0.:
				f.ribbon(heart.lerp(point,.74),heart.lerp(point,.86)+n*42.,point,3.,alpha*.6,hue)
	# Temporal painted keyframes, a stable central anchor and an animated stamen crown.
	var radius=size*(54.+213.*growth((dt+4.)/19.))
	for i in 4:
		var w=window(-4.+i*3.7,-1.+i*3.7,1.+i*3.7 if i<3 else 17.,4.+i*3.7 if i<3 else 27.,dt)
		ink(f,"flower",i,heart,Vector2.ONE*radius,w,9,0,smoothstep(-4.,2.,dt),smoothstep(16.,28.,dt),0.,1.,Color.WHITE,.97,.15)
	if not small:
		for i in 29:
			var v=Vector2.from_angle(i*2.4)
			var root=heart+v*22.
			var tip=heart+v*(31.+53.*absf(sin(i*10.)))*growth((dt-i%4)/10.)
			var a=age(1.,8.,15.,25.)
			f.ribbon(root,root.lerp(tip,.49)+v.orthogonal()*12.,tip,2.2,a*.81,GOLD)
			if i%4==0:f.field(0,tip,Vector2.ONE*26.,0.,a*.75,WHITE,INK,10)
		for j in 8:
			var v=Vector2.from_angle(.27+j*.7854)
			spray(f,heart,v,ROSE,6,361.,dt-11.-j%4,.51)
	illuminate(f,heart,hue,(1.-wind)*1.2,198.*size)

func slash(f,p,v,s,form,dt0,depth,gain=1.,hue=Color.WHITE):
	if dt0< -10. or dt0>21.:return
	var a=window(-10.,-3.,2.,20.,dt0)
	var fly=growth((dt0+10.)/11.)
	var follow=growth(maxf(0.,dt0)/16.)
	var width=s*(.39+.61*fly+.13*follow)
	var angle=v.angle()
	var q=p-v*(width*.21+185.*(1.-fly)-152.*follow)
	ink(f,"thrust",form,q,Vector2(width*.74,width),gain*a,depth,1,fly,smoothstep(1.,20.,dt0),angle,1.,hue,.34,.59)
	var spark=q+v*width*.23
	if dt0>=0.:spray(f,spark,v,tint,12,.52*s,dt0,1.2)
	if dt0<8.:illuminate(f,spark,tint,a*.72,width*.37)
func blade(f,hilt,tip,type,energy,z,show,breakup,hue=Color.WHITE,thick=1.):
	var length=hilt.distance_to(tip)
	var point=hilt.lerp(tip,.50)
	var a=(tip-hilt).angle()+PI*.5
	ink(f,"steel",type,point,Vector2(length*thick,length)*1.07,energy,z,1,show,breakup,a,1.,hue,.92,.37)

func constellation(f,number:int):
	var doom=number==9
	tint=CYAN if doom else GOLD
	var lit=age(-26.,-13.,5.,26.)
	if lit<=.01:return
	var sign1=1. if side>0. else -1.
	var center=at
	var moon=at-Vector2(0.,167.)
	var fan=age(-25.,-12.,7.,29.)
	var length=400. if doom else 340.
	var spread=423. if area else 301.
	ink(f,"vista",0,at-Vector2(0.,137.),Vector2(1175.,639.),.66*lit,0,1,smoothstep(-26.,-7.,dt),smoothstep(4.,31.,dt),0.,sign1,Color(.68,.79,.94),.72,.24)
	floor_wash(f,0,tile,lit*.66,spread*2.45,MOON,dt)
	var prev=Vector2.ZERO
	var stars=[Vector2(-352,-198),Vector2(-264,-77),Vector2(-141,-103),Vector2(-93,-206),Vector2(32,-257),Vector2(170,-239),Vector2(299,-307)]
	for j in number:
		var index=j-(number-1.)*.5
		var order=absf(index)
		var a=sign1*index*.301
		var local=dt+order*2.31
		var appear=smoothstep(-24.+order*.69,-12.+order*.91,dt)
		var fly=pow(unit((local+9.)/9.),2.)
		var through=growth(local/11.)
		var emerge=1.-smoothstep(2.,16.,local)
		if appear*emerge<.01:continue
		var v=Vector2(sin(a),cos(a))
		var target=at+Vector2(sign1*index*32.,-absf(index)*13.)
		var stand=at-Vector2(v.x*spread,v.y*272.) if doom else at+axis(stars[j])
		if not doom:v=(target-stand).normalized()
		var point=stand+Vector2(0.,16.*sin(t*.23+j))*appear
		if j>0 and not doom:
			f.ribbon(prev,prev.lerp(point,.5),point,4.,(1.-fly)*lit,GOLD)
		prev=point
		var tip=point.lerp(target,fly)+v*(through*133.)
		var size=(length-order*36.)*(.44+.48*appear)*(.94 if doom else .71)
		var hilt=tip-v*size
		var col=WHITE if j%3==0 else CYAN
		var fade=smoothstep(1.,15.,local)
		var full=appear*emerge
		blade(f,hilt,tip,0,full*.91,5 if j%2==0 else 4,appear,fade,Color.WHITE if doom else Color(1.7,1.3,.63),1.15)
		f.ribbon(hilt-v*(145.*fly),hilt,tip,24.,full*(.24+.49*fly),col)
		f.field(0,tip,Vector2(85.,54.),v.angle(),full*.86,col)
		if local>=0.:
			spray(f,target,v,col,9,224.,local,1.1)
			f.field(7,target,Vector2(32.,218.),v.angle()+PI*.5,.56*emerge,col)
	if dt>0.:rocks(f,0,tile,527.,.7,dt)
	if not doom:
		for j in 7:
			var star=at+axis(stars[j])
			var s0=window(-27.,-19.,-5.,6.,dt-j*.63)
			for v0 in [Vector2.RIGHT,Vector2.DOWN]:
				f.ribbon(star-v0*39.,star,star+v0*39.,5.,s0,WHITE)
			f.field(0,star,Vector2.ONE*76.,0.,s0,GOLD)
func iron(f):
	tint=EMBER
	var heavy=art==10
	var ready=age(-16.,-7.,3.,19.)
	var u=pow(unit((dt+10.)/10.),2.)
	var through=growth(dt/9.)
	var shaft=Vector2(.22*side,.98)
	var top=at-shaft*191.
	var tip=top.lerp(tile-Vector2(0.,37.),u)+shaft*through*54.
	var size=389.+220.*u
	if not heavy:tint=CYAN
	blade(f,tip-shaft*size,tip,1 if heavy else 0,ready,5,smoothstep(-17.,-7.,dt),smoothstep(2.,16.,dt),Color.WHITE,1.31)
	if ready>.01:
		f.ribbon(tip-shaft*612.,tip-shaft*277.,tip,38.,ready*.66,tint)
		for i in 2:
			var v=shaft.orthogonal()*(i*2.-1.)
			f.ribbon(tip-shaft*430.+v*39.,tip-shaft*215.+v*(34.+sin(.22*t)*23.),tip,7.,ready,GOLD if heavy else WHITE)
		illuminate(f,tip,tint,.92*ready,170.)
	var strike=age(-1.,5.,15.,42.)
	floor_wash(f,1,tile,strike,932.,Color.WHITE,dt-4.)
	if dt>=0.:
		rocks(f,0 if heavy else 1,tile,650.,.98,dt)
		for sign2 in [-1.,1.]:
			var p=tile+Vector2(sign2*261.*growth(dt/14.),-25.)
			spray(f,p,Vector2(sign2*.71,-.69),tint,22,314.,dt-1.,1.1)
			rocks(f,0 if heavy else 1,p,289.,.79,dt-6.)
func zen(f):
	# Two opposed, separately animated koi follow S-shaped water paths through the same centre.
	tint=Color("55f5db")
	var is_blade=art==28
	var rise=age(-17.,-6.,7.,31.)
	var arrive=growth((dt+maxf(4.,f.flight))/maxf(4.,f.flight))
	var knot=source.lerp(at,arrive)
	var open=growth(dt/13.)
	var base=(112.+86.*open)*rise
	var depth=unit((dt+12.)/31.)
	var theta=PI*(.12+.88*depth)
	for j in 2:
		var sign2=j*2.-1.
		var col=JADE if j==0 else WHITE
		var v=Vector2.from_angle(theta*side)*sign2
		var mid=knot+v*base
		var knee=knot+v.orthogonal()*base*1.37
		var head=knot+v*base*.68+v.orthogonal()*.38*base
		var angle=(-v.orthogonal()).angle()
		ink(f,"plume",3,mid,Vector2.ONE*(83.+1.12*base),rise*.93,4+j,1,smoothstep(-16.,-6.,dt),smoothstep(9.,27.,dt),angle+.74,1.,Color(1.87,1.19,.67) if j else Color(.65,1.23,1.),.86,.39)
		f.ribbon(knot-v*base,knee,mid,32.,rise*.79,col)
		f.ribbon(knot,knot+v.orthogonal()*base*.60,head,17.,rise*.9,col)
		f.field(0,head,Vector2.ONE*87.,0.,rise*.74,col)
		if dt>=0.:rocks(f,2,tile+Vector2(sign2*169.*open,0.),372.,.64,dt-3.-j*2.)
	if rise>.01:
		f.field(4,knot,Vector2.ONE*(79.+61.*open),d.angle(),.82*rise,WHITE,Color("091622"),6)
		f.field(14,knot,Vector2.ONE*base*1.41,0.,rise*.77,CYAN)
	if is_blade:slash(f,at,d,446.,1,dt,6,.83)
	if dt>0.:floor_wash(f,0,tile,rise*.53,672.,Color("96faf9"),dt)
func couple(f):
	tint=ROSE if id==49 or who==59 else CYAN
	var rise=age(-24.,-13.,4.,23.)
	for j in 2:
		var v=n*(j*2.-1.)
		var k=0 if j==0 else 1
		var u=dt+float(1-j)*10.
		var fly=unit(1.+u/12.)
		var start=source if j==0 else f.caster.home+f.caster.follow_tip
		if start.distance_to(f.caster.home)>725.:start=source
		var pos=start.lerp(at,fly)+v*166.*sin(PI*fly)+d*growth(u/12.)*121.
		var a=window(-14.,-9.,1.,16.,u)
		var dir=(d+v*.79*cos(fly*PI)).normalized()
		var hue=Color(1.8,.77,1.12) if j==0 else Color.WHITE
		blade(f,pos-dir*249.,pos,0,a*.82,6,fly*2.,smoothstep(0.,14.,u),hue)
		slash(f,at,(d-v*.66).normalized(),418.,3 if j==0 else 1,u,5,.73,hue)
		f.ribbon(start.lerp(pos,smoothstep(-1.,9.,u)),start.lerp(pos,.55)+v*(177.-102.*fly),pos,19.,a*.73,ROSE if j==0 else CYAN)
		if dt>0.:spray(f,at,v,ROSE if j==0 else CYAN,22,299.,dt-j*3.,1.52)
	ink(f,"sacred",3,tile-Vector2(0.,92.),Vector2(567.,337.),.88*age(-1.,10.,17.,37.),0,1,growth(dt/14.),smoothstep(13.,36.,dt),0.,1.,Color("ffb3dd"))
	if dt>=0.:f.impact.bloom(f,at,dt,ROSE,38,234.,d*65.)

func winter(f,rank):
	reaction=2
	tint=Color("67d7ff")
	var sweep=age(-17.,-6.,12.,37.)
	var cold=age(-3.,7.,23.,45.)
	if is_lead:
		var show=age(-24.,-8.,1.,32.)
		var range_len=tile.distance_to(f.caster.home)
		# Strata erupt from the ground along the path. Never freeze a victim before contact.
		var steps=5 if rank>=2 else 3
		if rank>=2 and id not in [16,17]:
			ink(f,"vista",2,at-Vector2(0.,101.),Vector2(970.,526.),show*.83,0,1,smoothstep(-24.,-4.,dt),smoothstep(0.,30.,dt),0.,side,MOON,.77,.33)
		for i in steps:
			var u=(i+1.)/steps
			var time=dt+(steps-1-i)*3.65
			var point=f.caster.home.lerp(tile,u)
			if time< -1. or time>25.:continue
			var w=window(-1.,3.,10.,25.,time)
			var radius=247.+u*144.
			f.field(12,point-Vector2(0.,27.),Vector2(radius*.63,radius*.29),.0,w*.83,CYAN,Color("0678ac"),0)
			if i<steps-1:rocks(f,1,point,radius,.45+.25*u,time)
		for i in 37:
			var v=fposmod(i*.189+dt*.038,1.)
			var p=at+Vector2((v-.5)*938.*side,294.*cos(i*19.51)+v*132.-118.)
			var trail=Vector2(47.+sin(i*3.)*39.,19.)
			f.ribbon(p-trail,p-trail*.55,p,3.5,show*.64,MOON)
	if id==16:
		tint=Color("95dbe1")
		ink(f,"music",2,at+Vector2(0,-61.),Vector2(619.,521.),age(-19.,-6.,12.,33.)*.91,0,1,smoothstep(-20.,-5.,dt),smoothstep(7.,28.,dt),.0,side,Color(.71,.84,1.31))
		for j in 2:
			var drift=n*(j*2.-1.)*113.
			var u=unit(1.+(dt+j*4.)/7.)
			var x=hand.lerp(at,u)+drift*sin(PI*u)
			ink(f,"sacred",1,x,Vector2.ONE*(174.+66.*u),age(-14.,-5.,0.,8.)*.84,5,2,u*2.,smoothstep(.0,8.,dt),.93*side,side,Color(.33,.9,1.84))
	if id==17:
		reaction=5
		tint=Color("97ffe1")
		var center=at-Vector2(0.,37.)
		var v=age(-13.,-2.,8.,28.)
		ink(f,"music",2,center,Vector2(382.,491.),v*.86,5,2,smoothstep(-14.,0.,dt),smoothstep(9.,28.,dt),d.angle(),1.,Color(.57,1.36,.97))
		for j in 10:
			var edge=n*(j-4.5)*17.
			var u=unit((dt+13.+j*.5)/15.)
			var target=hand.lerp(at,u)
			f.ribbon(hand.lerp(at,smoothstep(-1.,12.,dt)),hand.lerp(target,.61)+edge*2.3,target+edge*.23,4.,v,WHITE)
	if dt<0.:return
	var strength=.90 if is_lead else .59
	var width=(520. if rank>=2 else 369.)*strength
	floor_wash(f,2,tile,cold*.93,width*1.69,Color.WHITE,dt)
	rocks(f,1,tile,width,1.,dt,Color(.79,.96,1.))
	for i in [-1.,1.]:
		var pos=tile+Vector2(i*141.*strength,16.)
		if rank>=2 and id!=17:rocks(f,1,pos,width*.73,.75,dt-3.-i*1.5)
		var top=pos-Vector2(0.,359.*growth(dt/10.))
		f.ribbon(pos,pos.lerp(top,.57)+Vector2(-i*41.,0.),top,7.,cold*.8,WHITE)
		spray(f,at+Vector2(i*37.,4.),Vector2(i*.7,-.83),CYAN,11,315.,dt-11.,1.21)
	illuminate(f,at,MOON,cold,268.)

func lightning(f,intense):
	tint=Color("9b9bff")
	reaction=3
	var cloud=age(-23.,-7.,4.,32.)
	if is_lead:
		var horizon=source.lerp(at,.61)-Vector2(0.,264.)
		for i in 3:
			var p=horizon+Vector2((i-1.)*316.+27.*sin(t*.06+i),-27.+52.*cos(i*2.26))
			ink(f,"vista",3,p,Vector2(797.,442.),cloud*(.48+.29*cos(t*.54+i)),0,4,smoothstep(-26.,-8.,dt),smoothstep(3.,31.,dt),0.,side,Color(.82,.84,1.),.79,.59)
	floor_wash(f,1,tile,age(-7.,4.,13.,34.)*.87,654.,Color(.49,.61,1.96),dt)
	var apex=at-Vector2(0.,519.)
	for j in (6 if is_lead else 2):
		var time=dt+2.-j*2.4
		var w=window(-6.,0.,2.,11.,time)
		if w<=.001:continue
		var r=Vector2((j-2.4)*125.,-30.+42.*sin(j*.62))
		var start=apex+r
		var drop=tile+Vector2(74.*sin(j*7.),-70.-j%3*38.)
		var path=drop-start
		var rot=path.angle()-PI*.5
		var center=start.lerp(drop,.5)
		ink(f,"weather",0,center,Vector2(path.length()*.51,path.length()*1.12),w*(.96 if j==1 else .61),4 if j%3 else 0,3,smoothstep(-6.,1.,time),smoothstep(1.,11.,time),rot,1.,MOON,.19)
		if time>=0.:illuminate(f,drop,tint,w,255.)
	if dt>=0.:
		rocks(f,0,tile,360.,.78,dt)
		spray(f,at,Vector2.UP,tint,27,357.,dt,2.41)
func tide(f,pull):
	var sea=art==6
	var venom=id==27 or id<0 and who==46
	var shade=Color("62e7ce") if sea else (Color("abe555") if venom else Color("be86ff"))
	if not pull:shade=CYAN
	reaction=5 if venom else 4 if pull else 1
	tint=shade
	var swell=age(-29.,-12.,3.,27.)
	var near=tile if not pull else f.caster.home
	var front=hand if pull else at
	var other=at if pull else hand
	var sweep=(front-other).normalized()
	var m=front.lerp(other,.42)
	if sea:
		var u=unit((dt+26.)/27.)
		var jump=at.lerp(hand,u)+Vector2(0.,-161.*sin(PI*u))
		ink(f,"soul",3,jump,Vector2(474.,388.)*(.87+.22*sin(PI*u)),age(-30.,-15.,-6.,13.)*.94,4,2,smoothstep(-30.,-14.,dt),smoothstep(-6.,13.,dt),0.,-side,Color.WHITE,.91,.34)
		ink(f,"vista",1,m+Vector2(0.,79.),Vector2(741.,460.),swell*.67,0,1,smoothstep(-31.,-7.,dt),smoothstep(-2.,25.,dt),0.,-side,Color.WHITE,.81,.27)
	elif pull:
		var bridge=at.lerp(hand,smoothstep(-23.,4.,dt))
		var center=bridge+Vector2(.0,34.)
		ink(f,"weather",3 if venom else 2,center,Vector2(425.,411.),swell*.85,4,1,smoothstep(-29.,-13.,dt),smoothstep(1.,21.,dt),.0,-side,Color.WHITE,.85,.23)
		if not venom:
			# Stars collapse into the palm on different orbits.
			for j in 23:
				var theta=j*2.3999
				var orb=Vector2.from_angle(theta)
				var u=unit((dt+29.-j%8)/(27.-j%5))
				var p=at+orb*Vector2(262.,231.)
				var h=p.lerp(hand,u)+orb.orthogonal()*sin(PI*u)*154.
				var tail=p.lerp(hand,maxf(0.,u-.15))+orb.orthogonal()*sin(PI*maxf(0.,u-.15))*154.
				f.ribbon(tail,tail.lerp(h,.51)+orb*18.,h,6.,swell*.82,shade)
				f.field(0,h,Vector2.ONE*(31.+j%4*12.),0.,swell,WHITE)
	else:
		ink(f,"vista",1,hand.lerp(at,unit(1.+dt/15.)),Vector2(541.,393.),age(-17.,-6.,3.,22.),5,2,smoothstep(-19.,-4.,dt),smoothstep(1.,22.,dt),.1*side,side)
	floor_wash(f,0,near,age(-19.,-5.,6.,29.)*.65,524.,shade,dt+4.)
	for j in 8:
		var v=fposmod(.045*t+.138*j,1.)
		var knee=other.lerp(front,.48)+sweep.orthogonal()*sin(t*.14+j*3.1)*157.
		var h=other*(1.-v)*(1.-v)+2.*knee*(1.-v)*v+front*v*v
		var ink0=Color("065677") if sea else INK
		f.field(13,h,Vector2(159.,69.),sweep.angle()+.33*cos(t*.09+j*5.),swell*.62,shade,ink0,5)
	illuminate(f,front,shade,swell*1.12,153.)
	if dt>=0.:
		if sea or not pull:rocks(f,2,near,457.,.73,dt)
		else:spray(f,hand,-d,shade,26,193.,dt,3.)

func dragon(f):
	tint=GOLD
	reaction=1
	var surge=growth((dt+36.)/11.)
	var lift=smoothstep(-28.,-11.,dt)
	var fall=pow(unit(1.+dt/10.),1.8)
	var high=209. if d.y<0. else 303.
	var crown=at-Vector2(side*(72.-107.*lift),high)
	var p=hand.lerp(at+Vector2(side*58.,-79.),surge).lerp(crown,lift)
	p=p.lerp(at+Vector2(0.,55.),fall)
	var w=(224.+304.*surge+103.*lift+37.*fall)
	var crest=age(-37.,-27.,-4.,2.)
	if dt<4.:
		for i in 4:
			var b=[-37.,-26.,-17.,-9.][i]
			var e=[-26.,-17.,-9.,3.][i]
			var show=window(b-1.,b+1.,e-1.,e+1.,dt)
			var jaw=[Vector2(.381,-.054),Vector2(.233,-.246),Vector2(.006,-.212),Vector2(.210,.122)][i]
			var where=p-axis(jaw)*w
			ink(f,"dragon",i,where,Vector2.ONE*w,show*1.09,6,2,smoothstep(-38.,-32.,dt),smoothstep(-1.,4.,dt),0.,side,Color.WHITE,.94,.35)
		# The advancing head pulls the pressure wake up, then the wake breaks from the wrist.
		for i in 12:
			var k=sin(i*9.71+t*.24)
			var tail=hand.lerp(at-Vector2(side*216.,high*.78),smoothstep(-21.,-1.,dt))
			var neck=p+Vector2(-side*(74.+35.*k),46.+k*65.)
			var knee=tail.lerp(neck,.57)+Vector2(-side*(66.+i*6.),139.*k)
			f.ribbon(tail,knee,neck,6.+i%5,crest*.44,EMBER if i%2 else GOLD)
		for i in 7:
			var u=fposmod(t*.056+i*.15,1.)
			var s=hand.lerp(at-Vector2(side*135.,high*.77),smoothstep(-18.,-2.,dt))
			var pos=s.lerp(p,u)-Vector2(side*97.*sin(PI*u),83.*sin(TAU*u+i*.6))
			f.field(2,pos,Vector2(53.,84.)*sin(PI*u),d.angle()-.72,crest*.33,GOLD,Color("a82c07"),0)
		illuminate(f,p,GOLD,crest*1.11,241.)
	if dt>=-12.:
		for j in [-1.,1.]:
			var u=smoothstep(-11.,1.,dt)
			var start=at+Vector2(side*j*263.,-high*.68)
			var point=start.lerp(tile,u)+Vector2(side*j*73.,0.)
			f.ribbon(start,start.lerp(point,.42)+Vector2(j*46.,0.),point,9.,age(-10.,-3.,.0,6.),GOLD)
	floor_wash(f,1,tile,age(-9.,6.,13.,37.)*.77,921.,Color("ffdda0"),dt)
	if dt>=0.:
		burn(f,tile,.96,651.,dt,Color("fff7b0"))
		for j in [-1.,1.]:
			var edge=tile+Vector2(j*297.*growth(dt/19.),0.)
			spray(f,edge,Vector2(j*.58,-.76),GOLD,13,357.,dt-3.,1.14)
			var powder=f.surface_id==1
			var hue=Color("e9f7ff") if powder else Color("f99425")
			var low=Color("84a8bd") if powder else Color("692c15")
			var strength=.83 if f.surface_id<0 or powder else .32
			f.field(10,edge-Vector2(0.,65.),Vector2(167.,89.),j*.22,age(2.,8.,16.,36.)*strength,hue,low,0)
		illuminate(f,at,EMBER,age(-1.,2.,11.,27.)*1.25,297.)

func apparition(f,atlas,k,hue,span,height,initial,apex,weight=1.):
	var ready=age(initial,apex,3.,18.)
	if ready<=.001:return
	var leave=smoothstep(0.,17.,dt)
	var w=smoothstep(initial,apex,dt)
	var launch=pow(unit(1.+dt/8.),1.7)
	var gather=hand.lerp(at,.48)-Vector2(0.,height)
	var pos=hand.lerp(gather,w).lerp(at,launch)+d*177.*leave
	var scale_by=.57+.43*w+.19*leave
	var cr=Color.WHITE
	ink(f,atlas,k,pos,Vector2.ONE*span*scale_by,ready*weight,5,2,w,smoothstep(-1.,17.,dt),0.,side,cr,.94,.18)
	for i in 5:
		var offset=n*sin(i*2.39)*110.
		var tail=hand.lerp(pos,smoothstep(-9.,7.,dt))
		f.ribbon(tail,tail.lerp(pos,.49)+offset,pos+offset*.6,6.,ready*.51,hue)
	illuminate(f,pos,hue,ready*.86,174.)
func lion(f):
	tint=GOLD
	var mouth=f.caster.home-Vector2(0.,323.)
	var anchor=mouth.lerp(at,.48)-Vector2(0.,50.)
	var ready=age(-19.,-8.,2.,22.)
	var live_pos=mouth.lerp(anchor,growth((dt+19.)/13.))+d*96.*growth(dt/12.)
	var span=388.+201.*smoothstep(-19.,3.,dt)
	ink(f,"soul",0,live_pos,Vector2.ONE*span,ready*.82,5,6,smoothstep(-20.,-9.,dt),smoothstep(0.,23.,dt),0.,side,Color.WHITE,.95,.24)
	# Flame locks grow from the cheek and brow, then shear away along
	# the sound front. The centre stays clear to preserve the expression.
	for i in 27:
		var a=TAU*i/27.+.058*sin(i*14.83)
		var pulse=sin(i*3.69-dt*.39)
		var axis0=Vector2.from_angle(a+.059*pulse)
		var fan=axis0.orthogonal()
		var base=live_pos+axis0*span*.291
		var end=live_pos+axis0*span*(.48+.062*sin(8.15*i)+.088*pulse)+d*growth(dt/12.)*143.
		var knee=base.lerp(end,.61)+fan*(43.*sin(a-1.67)+29.*cos(i*.716+dt*.22))
		f.ribbon(base,knee,end,17.+i%4*3.,ready*(.54+.27*pulse),GOLD if i%3==0 else EMBER)
		if i%3==0:f.ribbon(base+fan*17.,knee+fan*31.,end,5.,ready*.67,SUN)
	illuminate(f,live_pos,GOLD,ready,193.)
	for j in 6:
		var z=dt+12.-j*3.8
		var u=unit(z/19.)
		var r=61.+u*313.
		var p=live_pos.lerp(at+d*216.,u)
		var fade=sin(PI*u)
		f.ribbon(p-n*r-d*76.,p+d*164.,p+n*r-d*76.,17.,fade*.87,SUN)
		f.ribbon(p-n*r-d*114.,p+d*127.,p+n*r-d*114.,4.,fade*.56,GOLD)
	rocks(f,0,tile,509.,.74,dt)
func divine(f):
	tint=GOLD
	var ready=age(-24.,-9.,3.,26.)
	var shrine=hand.lerp(at,.48)-Vector2(0.,151.)
	var phase=smoothstep(-23.,-11.,dt)
	var extent=620.+73.*phase
	ink(f,"sacred",0,shrine+Vector2(0.,71.*(1.-phase)),Vector2.ONE*extent,ready*.82,0,1,phase,smoothstep(1.,24.,dt),0.,side,Color.WHITE,.89,.19)
	floor_wash(f,0,tile,ready,966.,WHITE,dt)
	for j in 11:
		var a=(j-5)*.311
		var start=shrine+Vector2(sin(a)*349.,-cos(a)*223.+115.)
		var time=dt+absf(j-5)*1.9
		var u=pow(unit((time+8.)/8.),1.85)
		var p=start.lerp(at+Vector2(j*4.-20.,0.),u)
		var fade=window(-24.,-11.,-1.,6.,time)
		ink(f,"sacred",1,p,Vector2.ONE*(155.+49.*(1.-u)),fade*.81,4,1,phase,smoothstep(-1.,7.,time),a*.7*(1.-u),side,Color("ffdc9a"),.74,.21)
		f.ribbon(start,start.lerp(p,.48)-Vector2(0.,74.),p,7.,u*fade*.79,GOLD)
	if dt>=0.:
		rocks(f,0,tile,520.,.91,dt)
		burn(f,tile,.69,482.,dt,WHITE)

func suns(f,number):
	reaction=1
	tint=EMBER
	var rise=age(-24.,-13.,1.,17.)
	var center=at-Vector2(0.,113.)
	var span=334. if area else 228.
	for j in number:
		var idx=j-(number-1.)*.5
		var v=Vector2.from_angle(-PI*.5+idx*(.52 if number>6 else .68))
		var t0=dt+absf(idx)*2.9
		var u=pow(unit((t0+10.)/10.),1.5)
		var start=center+v*Vector2(span,span*.72)
		var p=start.lerp(at,u)
		var fade=window(-25.,-13.,0.,6.,t0)
		var h=130.+47.*absf(cos(j*4.61))
		ink(f,"sacred",2,p,Vector2.ONE*h,fade*.91,4,0,smoothstep(-21.,-11.,t0),smoothstep(-1.,4.,t0),0.,1.,Color.WHITE,.9,.21)
		f.ribbon(start,start.lerp(p,.32)+v.orthogonal()*79.,p,12.,u*fade,GOLD)
		if j%3==0:f.field(0,p,Vector2.ONE*244.,0.,.49*fade,GOLD)
	if dt>=0.:
		burn(f,tile,.97,562.,dt,Color.WHITE)
		floor_wash(f,1,tile,age(-3.,4.,13.,35.),813.,WHITE,dt)
	illuminate(f,center,EMBER,rise,283.)
func six(f):
	tint=CYAN
	var launch=hand
	var fan=age(-29.,-18.,2.,16.)
	var open=1.-smoothstep(-13.,4.,dt)
	for j in 6:
		var col=[Color("5ff5ff"),GOLD,Color("fb7cbe"),JADE,Color("b683ff"),RED][j]
		var time=dt+(5-j)*3.3
		var u=unit(1.+time/7.)
		var v=Vector2.from_angle(d.angle()+side*(-.86+j*.344))
		var h=Vector2.from_angle(j*TAU/6.+.25)
		var source0=launch-d*16.+h*86.*open
		var w=window(-14.,-7.,1.,12.,time)
		var mid=launch.lerp(at,.52)+n*(j-2.5)*97.
		var target=at+n*float(j-2.5)*13.
		var head=launch*(1.-u)*(1.-u)+mid*2.*(1.-u)*u+target*u*u+d*growth(time/11.)*283.
		var tail=launch.lerp(head,smoothstep(.0,13.,time))
		var gate=(1.-smoothstep(.0,14.,time))
		var knee=tail.lerp(head,.48)+n*(j-2.5)*103.*u*gate
		if w>.01:
			f.ribbon(tail,knee,head,49.,w*.44,col)
			f.ribbon(tail,knee,head,17.,w,col)
			f.ribbon(tail+n*12.,knee+n*15.,head,5.,w*.88,col)
			f.field(0,head,Vector2(121.,78.),d.angle(),w*.87,col)
			var aim=(head-mid).normalized() if u>.68 else (mid-launch).normalized()
			blade(f,head-aim*244.,head,0,w*.74,6,u*1.8,smoothstep(0.,6.,time),Color(col.r*2.4,col.g*1.2,col.b),.71)
		if time<0.:
			var a=minf(fan,1.-smoothstep(-9.,-2.,time))
			blade(f,source0-v*91.,source0+v*135.,0,a*.86,4,fan,.0,Color(col.r*2.4,col.g*1.2,col.b),.75)
		if time>0.:spray(f,target,d,col,9,281.,time,1.63)
	if dt>=0.:
		rays(f,at,37,319.,dt,CYAN)
		# Six Meridians pierces and continues down the line. No frost at the feet.
		for j in 6:
			var v=d.rotated((j-2.5)*.16)
			var end=at+v*296.*growth(dt/11.)
			var start=at.lerp(end,growth(dt/20.))
			var c=[CYAN,GOLD,ROSE,JADE,PLUM,RED][j]
			f.ribbon(start,start.lerp(end,.64)+n*14.,end,9.,age(.0,2.,8.,22.),c)
		slash(f,at,d,517.,1,dt-3.,6,.69)
	illuminate(f,launch,CYAN,fan*.69,156.)

func dark_palm(f):
	tint=PLUM
	reaction=4
	var rise=age(-25.,-12.,-1.,23.)
	var pos=hand.lerp(at,.41)-Vector2(0.,95.)
	# An eagle unfurls over the practitioner, then its feathers follow the heel of the hand.
	var push=pow(unit(1.+dt/6.),1.28)
	var shadow=pos.lerp(at,push)+d*growth(dt/17.)*147.
	var size=Vector2(634.,526.)*(.53+.47*smoothstep(-24.,-7.,dt))
	ink(f,"soul",2,shadow,size,rise*.93,0,4,smoothstep(-26.,-9.,dt),smoothstep(-1.,19.,dt),0.,side,Color.WHITE,.95,.19)
	var palm=hand.lerp(at,push)
	ink(f,"sacred",1,palm,Vector2.ONE*(131.+132.*push),age(-8.,-3.,1.,9.)*.88,6,1,smoothstep(-9.,-3.,dt),smoothstep(0.,9.,dt),side*1.01,side,Color(.57,.46,1.73),.61,.31)
	ink(f,"weather",2,at+d*67.*growth(dt/11.),Vector2(657.,548.),age(-3.,5.,13.,36.)*.93,4,2,growth((dt+2.)/10.),smoothstep(9.,37.,dt),0.,side,Color.WHITE,.79)
	if dt>0.:
		for i in 13:
			var v=Vector2.from_angle(i*2.39)
			var tail=at+v*57.*growth(dt/18.)
			var tip=at+v*(160.+i%5*34.)*growth(dt/18.)+d*74.*growth(dt/9.)
			f.ribbon(tail,tail.lerp(tip,.55)+v.orthogonal()*78.,tip,12.,age(-1.,3.,6.,24.),PLUM)
		spray(f,at,d,PLUM,38,335.,dt,2.12)
	illuminate(f,palm,PLUM,rise,220.)

func dojo(f):
	# Keep the stable silhouette of the school stroke. Let the pressure wave, debris and response vary independently.
	var cut=art in [11,13,14,20,24,25,29,34,35,37,42,43,45,48,49,50,51]
	var grade=0
	var slant=.75
	var vigor=1.
	var phantom=""
	var stone=false
	var count=1
	var tall=false
	var ice=false
	var cherry=false
	var scene=false
	var iron=false
	var point=false
	var flame=false
	var spin=false
	var label=f.caster.keyframes[f.caster.primary].action
	match id:
		31:slant=-1.06;grade=3
		32:slant=.94;grade=1;count=3
		33,44:slant=-.65;grade=1;ice=true
		34:slant=-.82;grade=1;count=2
		42:slant=-.83;grade=3;cherry=true;count=2
		35:slant=1.34;stone=true;tall=true
		36:slant=.13;count=2;scene=true
		37:slant=1.14;count=2;tall=true
		38:slant=.21;grade=3;point=true
		39:slant=.30;grade=1;count=3;point=true
		40:slant=-1.18;grade=1
		41:slant=.89;grade=1
		43:slant=.35;grade=3;vigor=1.22
		45:slant=.68;grade=0;count=3
		46:slant=-.61;grade=1;phantom="crane";scene=true
		47,65:slant=.83;count=2;grade=1
		48:grade=1;slant=1.35;scene=true;count=3
		50:slant=-.78;grade=1
		51:slant=.84;grade=3;count=2
		54:grade=0;phantom="viper";slant=-.64
		55:grade=1;slant=.54;count=2
		56:grade=1;slant=.48;count=2
		59:slant=.91;tall=true;point=true
		60:grade=2;slant=1.12;count=3
		62:slant=1.18;grade=0;stone=true;vigor=.77
		63:slant=.55;grade=2;vigor=1.07
		64:slant=.14;spin=true;count=3
		66:slant=.31;grade=2;flame=true
		67:slant=.47;count=2;ice=true
		68:slant=1.28;grade=1;iron=true;vigor=1.24
		89:slant=.41;grade=1;count=2
		_:
			grade=1 if art in [14,24,25,37,43,45,48,49,50] else 2 if art in [11,34,51] else 3 if art==13 else 0
			point="刺" in label
			count=2 if art in [24,37,42,43,45,48,49,50,51] else 1
			ice=art==43
			scene=art==25
			iron=art==49
			flame=art==22
			if art==14:phantom="crane"
			if art==29:phantom="viper"
			if art==20:slant=1.21
			if art==51:cherry=true
			if art==42:slant=.42;ice=true
	var code_color=[GOLD,CYAN,RED,PLUM][grade]
	tint=JADE if id in [32,36] else ROSE if cherry else code_color
	reaction=2 if ice else 3 if iron else 1 if flame else 6 if cherry else 0
	var prep=age(-20.,-9.,2.,26.)
	if iron:lightning(f,true)
	if scene and (id==48 or art==25):
		ink(f,"scroll",1,at-Vector2(0.,115.),Vector2(856.,461.),.93*prep,0,1,smoothstep(-18.,-4.,dt),smoothstep(4.,27.,dt),0.,side,Color("cbebe3"),.91,.18)
	elif id==36:
		ink(f,"vista",0,at-Vector2(0.,88.),Vector2(737.,431.),.75*prep,0,1,smoothstep(-16.,-4.,dt),smoothstep(5.,25.,dt),0.,side,Color("abfff6"),.82,.14)
	if id==31:
		# A low, broken feint, then the late rising point.
		for j in 4:
			var rise=unit((dt+11.-j)/10.)
			var tip=source.lerp(at,rise)+Vector2(0.,192.*sin(PI*rise))
			var axis1=Vector2(side*cos(rise),-sin(rise))
			blade(f,tip-axis1*(184.+15.*j),tip,0,.74*age(-12.,-6.,0.,11.),4,rise*2.,smoothstep(.0,12.,dt),Color("abaca8"))
	if id==32:
		for w in [-1.,1.]:
			var edge=at+Vector2(109.*w,24.+27.*w)
			ink(f,"vista",0,edge,Vector2(407.,339.-52.*w),.55*prep,0,1,smoothstep(-17.,-3.,dt+w*2.),smoothstep(4.,26.,dt),0.,w,Color("5deeab"),.69)
			spray(f,edge,Vector2.UP,JADE,11,161.,dt+4.,.81)
		for i in 3:
			var mid=source.lerp(at,unit(1.+(dt+i*3.)/8.))
			ink(f,"music",0,mid+n*(i-1)*45.,Vector2(407.,123.),.59*prep,4,2,smoothstep(-12.,.0,dt+i*3.),smoothstep(.0,15.,dt+i*3.),d.angle(),1.,JADE)
	if id==34:
		ink(f,"seasons",2,at-Vector2(0.,72.),Vector2(581.,407.),prep*.97,0,2,smoothstep(-16.,.0,dt),smoothstep(6.,24.,dt),0.,side)
		f.impact.bloom(f,at,dt+3.,MOON,32,189.,d*104.)
	if id==40:
		ink(f,"music",3,at-Vector2(0.,68.),Vector2.ONE*448.,.85*prep,4,1,smoothstep(-12.,1.,dt),smoothstep(4.,26.,dt),0.,side)
		f.impact.bloom(f,at,dt,WHITE,19,156.,d*76.)
	if id==51:
		var path=smoothstep(-17.,.0,dt)
		var center=source.lerp(at,path)
		for j in 5:
			var v=Vector2.from_angle(-2.48+.43*j)
			var strike_at=center+v*(163.-101.*path)
			blade(f,strike_at+v*139.,strike_at,0,prep*.83,4,path*2.,smoothstep(1.,15.,dt),Color("9baafd"))
	if id==60:
		for i in 5:
			var lead=dt+3.*i
			var gate=window(-10.,-4.,2.,11.,lead)
			var strike_at=source.lerp(at,unit(1.+lead/7.))+n*(i-2)*34.
			var tail=source.lerp(strike_at,smoothstep(1.,10.,lead))
			f.ribbon(tail,tail.lerp(strike_at,.55)+n*sin(i*7.)*68.,strike_at,5.,gate,RED)
			blade(f,strike_at-d*96.,strike_at,3,gate*.87,6,gate,smoothstep(0.,9.,lead),ROSE)
	if id==63:
		for i in 3:
			var p=source.lerp(at,unit(1.+(dt+i*2.)/9.))
			var r=Vector2(327.,147.+31.*i)
			ink(f,"xieyi",2,p+n*(i-1)*52.,r,age(-10.,-2.,4.,19.),4,2,smoothstep(-9.,-1.,dt),smoothstep(3.,17.,dt),d.angle(),1.,RED,.91,.0)
	if id==45:
		for j in 6:
			var u=unit((dt+16.-j*1.4)/14.)
			var p=source.lerp(at,u)+n*sin(u*PI*2.+j*.18)*76.
			f.ribbon(p-d*94.,p+n*.51*(j-3)*12.,p+d*83.,8.,sin(PI*u),WHITE)

	if spin:
		ink(f,"weather",1,at+d*79.*growth(dt/17.),Vector2(476.,569.),age(-16.,-5.,6.,27.)*.85,4,1,smoothstep(-14.,-5.,dt),smoothstep(3.,27.,dt),0.,side)
	if phantom=="crane":apparition(f,"wings",1,WHITE,530.,88.,-18.,-8.)
	if phantom=="viper":apparition(f,"jade",2,GOLD,426.,133.,-17.,-7.)
	if cherry:
		f.impact.bloom(f,at,dt+4.,ROSE,47,211.,d*121.)
		if id==42:
			for j in 3:
				var u=dt-j*3.
				var p=at+Vector2.from_angle(j*2.094-.41)*141.*growth((u+1.)/9.)
				ink(f,"flower",j+1,p,Vector2.ONE*(109.+84.*growth(u/12.)),window(-1.,6.,11.,27.,u)*.78,5,0,growth((u+2.)/9.),smoothstep(9.,26.,u),0.,1.,Color(1.,.78,.93))
	if ice:
		if id==67 or art==42:
			ink(f,"music",2,source.lerp(at,smoothstep(-14.,4.,dt)),Vector2(641.,365.),prep*.9,4,2,smoothstep(-15.,-4.,dt),smoothstep(0.,19.,dt),d.angle(),1.,MOON)
			spray(f,at,d,MOON,37,282.,dt,1.5)
		else:winter(f,1)
	if flame:
		apparition(f,"plume",0,EMBER,499.,119.,-14.,-5.)
		burn(f,tile,.73,461.,dt,Color.WHITE)
	if stone:rocks(f,0,tile,358.,.88,dt)
	for j in count:
		var sign1=1. if j%2==0 else -1.
		var local=dt+(count-1-j)*minf(8.,f.hit*.27)
		var vec=Vector2(side*cos(slant*sign1),sin(slant*sign1))
		var heading=Vector2(absf(vec.y)*side,-cos(slant)*sign1).normalized().rotated(d.angle()-Vector2(side,.5).angle())
		if point:heading=d
		var pass_point=at+n*(j-(count-1)*.5)*53.
		if point and id in [38,59]:
			for step in [-1,1]:
				var path=growth((local+10.)/12.)
				var end=source.lerp(pass_point,path)+d*growth(local/11.)*143.+n*step*63.*path
				var v=window(-11.,-5.,2.,11.,local)
				blade(f,end-d*369.,end,0,.93*v,5,path*1.8,smoothstep(2.,12.,local),Color(.65,.94,1.55) if id==38 else Color(1.73,1.31,.74))
			if id==38:ink(f,"music",2,at,Vector2(436.,233.),age(-12.,1.,8.,19.)*.65,4,2,growth((dt+12.)/12.),smoothstep(4.,21.,dt),d.angle(),1.,Color.WHITE)
			else:ink(f,"sacred",3,tile-Vector2(0.,92.),Vector2(481.,293.),age(-4.,7.,13.,33.)*.81,0,1,growth((dt+4.)/13.),smoothstep(9.,31.,dt))
		if point or tall:
			var progress=unit(1.+local/6.)
			var tip=source.lerp(pass_point,progress)+d*175.*growth(local/10.)
			var v=window(-8.,-3.,1.,10.,local)
			var dir=(pass_point-source).normalized()
			if tall:dir=Vector2(.28*side,1.).normalized()
			blade(f,tip-dir*(343.+126.*v),tip,0,v,6,progress*2.,smoothstep(.0,10.,local),Color(1.83,1.24,.68) if grade==0 else Color.WHITE,.94)
			f.ribbon(tip-dir*417.,tip-dir*97.,tip,13.,v*.94,tint)
		if id in [32,34,40,45,51]:
			var h=source.lerp(pass_point,unit(1.+local/7.))+d*159.*growth(local/14.)
			var direction=d.rotated(side*(j-.5)*.34)
			if id==40:direction=Vector2(side*.61,-.79)
			if id==34:direction=Vector2(side*.75,.66)
			if id==32:direction=d.rotated((j-1)*side*.56)
			var m=window(-9.,-4.,.0,10.,local)
			f.ribbon(h-direction*252.,h-direction*83.-n*31.,h+direction*51.,14.,m,WHITE)
			if id==45:blade(f,h-direction*261.,h,0,m*.76,5,unit(1.+local/7.)*1.5,smoothstep(0.,10.,local))
		elif not point or j>0:
			var color=Color(.58,1.14,.69) if id==32 else Color(1.54,.53,.73) if cherry else Color.WHITE
			slash(f,pass_point,heading,clampf(475.*vigor-j*29.,269.,640.),grade,local,5+j%2,.83 if count>1 else .97,color)
	if dt>=0. and not flame and not ice:
		spray(f,at,d,tint,19 if count<2 else 31,311.,dt,1.04)

func rays(f,p,num,dist,dt0,hue):
	for i in num:
		var v=Vector2.from_angle(i*TAU/num+sin(i*81.42)*.23)
		var x=dt0-(i%5)*.62
		var u=growth(x/11.)
		var a=window(0.,3.,8.,22.,x)
		var pos=p+v*(.51+.49*absf(cos(i*39.)))*dist*u
		var tail=p.lerp(pos,growth((x-1.)/21.))
		f.ribbon(tail,tail.lerp(pos,.6)+v.orthogonal()*25.,pos,7.+i%4,a*.81,hue)
		if i%3==0:f.field(0,pos,Vector2.ONE*52.,0.,a*.65,hue)
func fist(f):
	var yield_power=1. if id not in [0,90] else .70
	var local=dt
	if f.arrival_time()<f.hit-3. and t<f.hit*.5:local=t-f.arrival_time()
	tint=GOLD
	if id==6 or art==32:
		tint=PLUM
		for j in 7:
			var x=dt+(6-j)*3.1
			var v=Vector2.from_angle(j*TAU/7.)
			var c=[RED,EMBER,GOLD,JADE,CYAN,PLUM,ROSE][j]
			var a=window(-8.,-4.,0.,9.,x)
			var p=at+v*119.*(1.-growth((x+7.)/8.))
			ink(f,"thrust",j%4,p,Vector2(199.,249.),a*.74,5,1,smoothstep(-8.,-1.,x),smoothstep(1.,10.,x),v.angle()+PI,1.,c)
			illuminate(f,p,c,a,79.)
		rays(f,at,37,305.,dt,WHITE)
		rocks(f,0,tile,394.,.75,dt)
		return
	if id==19 or art==19:
		var show=age(-14.,-5.,2.,12.)
		var p=hand.lerp(at,unit(1.+dt/f.flight))
		var tail=hand.lerp(p,smoothstep(0.,10.,dt))
		f.ribbon(tail,tail.lerp(p,.52),p,9.,show,GOLD)
		ink(f,"sacred",2,hand,Vector2.ONE*(119.+39.*show),show,6,0,smoothstep(-17.,-7.,dt),smoothstep(-5.,2.,dt))
		blade(f,p-d*327.,p,3,age(-6.,-1.,1.,7.),5,growth((dt+5.)/5.),smoothstep(0.,6.,dt))
		rays(f,at,32,297.,dt,WHITE)
		illuminate(f,p,GOLD,show,129.)
		return
	if id in [10,21] or art in [38,41]:
		tide(f,false)
		if id==21 or art==41:
			for j in 2:
				var v=Vector2.from_angle(j*PI+.57)
				slash(f,at,v,386.,1,dt+j*4.,5,.68)
		return
	if id==9 or (id<0 and art==22 and who==12):
		apparition(f,"wings",0,GOLD,491.,88.,-18.,-9.)
		for i in 3:slash(f,at+n*(i-1)*56.,d,278.,0,dt+i*1.3,6,.76)
		return
	if id in [2,3,7,11] or art in [26,27]:
		var sacred=id==3 or who==96
		var grounded=id==11 or who==67
		var ready=age(-13.,-5.,3.,22.)
		var path=unit(1.+dt/f.flight)
		var p=hand.lerp(at,path)+d*75.*growth(dt/9.)
		var a=age(-10.,-2.,1.,12.)
		if grounded:
			ink(f,"sacred",1,p,Vector2.ONE*(103.+224.*growth((dt+10.)/10.)),a*.94,5,1,smoothstep(-12.,-1.,dt),smoothstep(-1.,13.,dt),side*.91,side,Color(.96,.85,.81))
		else:
			for j in [-1.,1.]:
				var tangent=n*j
				var tip=p+tangent*39.
				f.ribbon(hand.lerp(p,smoothstep(-1.,9.,dt)),hand.lerp(p,.64)+tangent*124.,tip,13.,a*.87,GOLD)
		if sacred:ink(f,"sacred",3,tile-Vector2(0.,89.),Vector2(467.,266.),age(-1.,7.,13.,31.),0,1,growth(dt/11.),smoothstep(12.,30.,dt))
		elif grounded:rocks(f,0,tile,465.,.99,dt)
		elif id==2:ink(f,"music",0,p,Vector2(493.,223.),ready*.94,4,2,smoothstep(-14.,-3.,dt),smoothstep(2.,22.,dt),d.angle(),1.,Color(.6,.91,1.18))
		else:floor_wash(f,0,tile,ready*.7,533.,Color.WHITE,dt)
		rays(f,at,17,211.,dt,SUN)
	else:
		var size=333. if f.caster.spec.mode=="kick" else 395.
		if id==1:
			apparition(f,"plume",1,WHITE,391.,47.,-11.,-4.,.86)
			rays(f,at,21,244.,dt,GOLD)
		var x=local
		var u=growth((x+3.)/9.)
		ink(f,"impact",0,at+d*47.*u,Vector2(size*1.37,size*.96)*yield_power,window(-3.,1.,4.,15.,x)*.89,6,0,u,smoothstep(2.,16.,x),d.angle(),1.,Color.WHITE,.48)
		spray(f,at,d,GOLD,22,281.,x,1.3)
		if id not in [0,90]:rocks(f,0,tile,338.,.69,dt)

func venom(f):
	tint=Color("b3ef69")
	reaction=5
	var mode=3
	if item==104:tint=CYAN;reaction=2
	elif item==105:tint=PLUM;mode=2
	var col=Color.WHITE if item!=104 else Color(.21,1.,1.62)
	var beam=age(-13.,-4.,1.,19.)
	for j in 5:
		var u=unit((dt+10.+j*.7)/10.)
		var v=Vector2.from_angle(j*2.4)
		var p=hand.lerp(at,u)+v*sin(PI*u)*(37.+j*9.)
		var a=window(-12.,-6.,-.5,4.,dt+j*.26)
		if item in [103,104,105] or item<0 and id<0 and art==30:
			blade(f,p-d*156.,p,3,a*.83,6,u*2.,smoothstep(-1.,4.,dt),tint)
		else:
			f.field(13,p,Vector2(111.,33.),d.angle(),a*.67,tint,INK)
		f.ribbon(p-d*155.,p-d*51.+v*34.,p,6.,a,tint)
	if item==104:rocks(f,1,tile,359.,.79,dt)
	else:
		ink(f,"weather",mode,at-Vector2(0.,dt*4.),Vector2(471.,485.)*(.47+.53*growth(dt/14.)),age(-2.,6.,15.,39.)*.84,5,1,growth((dt+3.)/13.),smoothstep(9.,38.,dt),0.,side,col,.82,.23)
		if dt>=0.:spray(f,at,Vector2.UP,tint,19,192.,dt,2.31)
	if item==103:
		for j in 13:
			var v=Vector2.from_angle(j*2.4)
			var u=dt+j%7-1.
			var p=at+v*(75.+sin(j*19.)*37.)*(1.-smoothstep(-5.,6.,u))
			blade(f,p+v*189.,p,3,window(-13.,-5.,3.,12.,u),6,smoothstep(-17.,-5.,u),smoothstep(1.,12.,u),GOLD)
	if item==102:rocks(f,0,tile,266.,.73,dt)
	if item==105:f.impact.bloom(f,at,dt,Color("a02755"),41,227.,d*88.)
	illuminate(f,at,tint,beam*.67,197.)
func support(f):
	tint=JADE if art==36 else Color("ffab93")
	reaction=7
	var u=smoothstep(-19.,8.,dt)
	var a=age(-25.,-8.,15.,39.)
	var pos=tile-Vector2(0.,75.+69.*u)
	ink(f,"sacred",3,pos,Vector2(539.,334.)*(.51+.49*u),a*.94,5,1,u*1.3,smoothstep(12.,36.,dt),.0,side,Color(.59,1.3,1.22) if art==36 else Color("ffb1ba"),.79,.3)
	floor_wash(f,3 if art==0 else 0,tile,a*.62,628.,tint,dt+4.)
	for i in 26:
		var y=fposmod(t*.024+i*.298,1.)
		var v=Vector2(144.*sin(i*7.44+y*2.),-y*458.)
		var p=tile+v
		var w=sin(PI*y)*a
		f.ribbon(p+Vector2(9.*sin(i),74.),p+Vector2(10.*sin(i*3.),26.),p,4.,w,tint)
		if i%2==0:f.field(0,p,Vector2.ONE*57.,0.,w*.77,tint)
	illuminate(f,pos,tint,a,267.)

func tools(f):
	if id==91 or (id<0 and who==13):
		lion(f)
	elif id==92:
		suns(f,9)
	elif id==88 or (id<0 and who==62):
		tint=GOLD
		for j in 5:
			var local=dt+j*2.
			var u=unit(1.+local/12.)
			var v=Vector2.from_angle(j*TAU/5.+t*.17)
			var pos=hand.lerp(at,u)+v*161.*sin(PI*u)
			var w=window(-16.,-9.,1.,9.,local)
			var center=pos+d*132.*growth(local/8.)
			ink(f,"precious",2,center,Vector2(205.,161.),w,6,0,u*2.,smoothstep(.0,9.,local),.17*side+local*.19,1.,Color.WHITE,.93,.27)
			for m in 8:
				var x=Vector2.from_angle(m*PI*.25+t*.39)
				f.ribbon(center+x*64.,center+x*103.,center+x.rotated(.33)*105.,7.,w,GOLD)
		rocks(f,0,tile,456.,.91,dt)
	elif id==81 or (id<0 and who==33):
		tint=WHITE
		var show=age(-17.,-9.,4.,26.)
		var e=Vector2(172.,85.)
		var q=Vector2(-172.,85.)
		var z=tile-Vector2(0.,95.*growth((dt+14.)/20.))
		for j in 9:
			var k=(j-4)*.25
			for axis1 in [e,q]:
				var v=q if axis1==e else e
				var p=z+axis1*k
				f.ribbon(p-v,p,p+v,4.,show*.62,GOLD)
			for u in 3:
				var finish=z+e*k+q*((j*3+u*5)%9-4)*.25
				var t0=dt+j*.72+u*.42
				var path=unit((t0+12.)/12.)
				var pos=hand.lerp(finish,path)-Vector2(0.,sin(PI*path)*146.)
				var color=WHITE if (u+j)%2 else Color("6162bb")
				f.field(1,pos,Vector2(34.,23.),0.,show,color)
		# The last two stones fall diagonally across the intersection.
		var arrival=growth((dt+11.)/12.)
		for sign1 in [-1.,1.]:
			var q0=at+Vector2(108.*sign1,49.*sign1)
			var pos=hand.lerp(q0,arrival)-Vector2(0.,sin(PI*arrival)*117.)
			var c0=Color("b29878") if sign1<0 else Color.WHITE
			ink(f,"impact",0,pos,Vector2(152.,95.),age(-3.,2.,4.,17.)*.72,5,0,arrival,smoothstep(4.,14.,dt),0.,1.,c0,.37)
			f.field(1,pos,Vector2(51.,35.),0.,show,Color("493956") if sign1<0 else WHITE)
	elif id==77 or (id<0 and who==25):
		venom(f)
		apparition(f,"precious",0,JADE,451.,68.,-13.,-5.,.8)
	elif id==78 or (id<0 and who==87):
		tint=GOLD
		ink(f,"weather",1,hand.lerp(at,smoothstep(-15.,2.,dt)),Vector2(493.,533.),age(-16.,-4.,6.,27.)*.89,4,1,smoothstep(-19.,-6.,dt),smoothstep(4.,26.,dt),0.,side)
		rocks(f,0,tile,421.,.82,dt)
	elif id==73 or (id<0 and who==93):
		tint=GOLD
		var time=unit(1.+dt/8.)
		var impact=source.lerp(at,time)
		var dust=age(-8.,.0,5.,19.)
		for j in 4:
			var pos=impact+n*(j-1.5)*16.
			f.ribbon(source.lerp(pos,smoothstep(.0,7.,dt)),pos-d*85.+n*13.,pos+d*31.,12.,dust,GOLD)
		rocks(f,0,tile,366.,.89,dt)
		ink(f,"impact",0,at,Vector2(413.,241.),age(-3.,2.,5.,15.)*.86,5,0,growth((dt+3.)/6.),smoothstep(1.,15.,dt),d.angle())
	elif id==87 or (id<0 and who==56):
		tint=JADE
		var u=unit(1.+dt/8.)
		var p=source.lerp(at,u)
		ink(f,"jade",3,p-Vector2(0.,118.),Vector2(595.,433.),age(-12.,-4.,4.,26.)*.89,5,2,u,smoothstep(3.,25.,dt),.14*side,side)
		f.impact.bloom(f,at,dt+4.,JADE,33,239.,d*135.)
		if id==87:
			for j in [-1.,1.]:
				var end=at+d*(104.+119.*growth(dt/12.))+n*(j*81.)
				var trail=source.lerp(end,smoothstep(0.,16.,dt))
				f.ribbon(trail,trail.lerp(end,.5)+n*107.*j,end,11.,age(-8.,.0,4.,16.),JADE)
		rocks(f,0,tile,337.,.64,dt)
	elif id in [69,82] or (id<0 and who in [44,97]):
		tint=RED
		for j in [-1.,1.]:slash(f,at,d.rotated(.84*j),388.,2,dt,6,.85)
		rays(f,at,24,247.,dt,EMBER)
	elif id in [72,74] or art in [4,52]:
		tint=EMBER
		reaction=1
		burn(f,tile,.95,524. if art==52 else 581.,dt,Color.WHITE)
		if art==52:
			for j in 5:
				var time=dt+j*3.
				var z=tile.lerp(f.caster.home,j*.148)
				ink(f,"earth",3,z-Vector2(0.,122.),Vector2(211.,321.),window(-5.,5.,7.,23.,time)*.73,5,1,growth((time+4.)/11.),smoothstep(5.,23.,time),0.,side,Color.WHITE,.87,.35)
		else:floor_wash(f,1,tile,age(-1.,5.,11.,30.)*.86,711.,Color.WHITE,dt)
	elif id in [75,76,84] or (id<0 and who in [98,100,101,102]):
		tint=JADE if who!=100 else WHITE
		if who==100:rocks(f,2,tile,441.,.85,dt)
		else:
			ink(f,"weather",3,at+Vector2(0.,72.),Vector2.ONE*418.,age(-3.,5.,9.,31.)*.83,4,1,growth((dt+5.)/12.),smoothstep(7.,28.,dt))
			reaction=5
		if who==101:
			for j in 12:
				var u=Vector2.from_angle(j*TAU/12.)
				f.ribbon(at+u*184.,at+u.orthogonal()*13.,at,3.,age(-2.,5.,11.,27.)*.84,WHITE)
	else:
		tint=GOLD
		var w=age(-10.,-5.,1.,15.)
		var u=unit(1.+dt/7.)
		var p=source.lerp(at,u)
		f.ribbon(source,source.lerp(p,.48),p,21.,w*.85,SUN)
		f.field(13,p,Vector2(204.,74.),d.angle(),w*.81,GOLD,INK)
		if id in [85,86] or who in [15,71]:
			if id==85 or (id<0 and who==15):
				ink(f,"precious",3,at+Vector2(0.,-92.),Vector2(593.,493.),age(-15.,-3.,9.,26.),0,2,smoothstep(-13.,-3.,dt),smoothstep(3.,27.,dt),0.,side)
				f.impact.bloom(f,at,dt+4.,GOLD,25,204.,d*55.)
			else:apparition(f,"precious",0,JADE,536.,104.,-21.,-8.)
		if id==71:
			blade(f,p-d*386.,p,0,w,5,u*1.6,smoothstep(.0,9.,dt))
			spray(f,at,d,WHITE,33,296.,dt,.67)
		elif id==70:
			ink(f,"precious",2,p,Vector2(302.,212.),w*.85,4,0,u,smoothstep(1.,13.,dt),dt*.19,side)
			rocks(f,0,tile,327.,.71,dt)
		elif id==85:floor_wash(f,0,tile,age(-3.,4.,10.,26.)*.65,446.,GOLD,dt)
		elif id==86:rays(f,at,19,247.,dt,JADE)
		else:rocks(f,0,tile,391.,.85,dt)
		rays(f,at,21,243.,dt,GOLD)

func satellite(f):
	if art==44:
		theme="silk"
		tint=ROSE
		reaction=6
		blossom(f,true)
	elif id in [8,13,16,17,33,44,79,104] or art in [1,2,8,17,43]:
		theme="frost"
		winter(f,1)
	elif art==49:
		theme="lightning"
		lightning(f,true)
	elif id in [9,51,52,59,61] or art in [46,24,33,25,14]:
		theme="steel"
		var x=dt
		var v=(tile-f.caster.home).normalized()
		if art==46 or id==52:v=Vector2(.17*side,.99)
		var tip=at-v*271.*(1.-pow(unit(1.+dt/9.),1.7))+v*growth(dt/7.)*126.
		blade(f,tip-v*293.,tip,0,age(-14.,-5.,1.,10.)*.94,5,growth((dt+15.)/8.),smoothstep(1.,12.,dt))
		spray(f,at,v,CYAN,12,228.,dt,1.21)
		if art==46:rocks(f,0,tile,258.,.69,dt)
	elif art in [7,9,22,26,31,32,40,52] and id!=91:
		tint=GOLD
		theme="eruption"
		reaction=1
		burn(f,tile,.89,298.,dt,WHITE)
	else:
		theme="shock"
		slash(f,at,d,296.,1 if f.tint.b>.66 else 0,dt,5,.78)
		rocks(f,0 if id!=22 else 2,tile,267.,.77,dt)
func calligraphy(f):
	# Gathering is tied to the current hand until the release socket is locked. Area attacks show a single shared canopy.
	var leads=f.now+f.delay
	var warm=window(f.caster.start,.1,maxf(3.,f.hit*.33),f.hit+5.,leads)
	if warm<=.005:return
	var p=f.caster.contact
	var w=.56 if id in [0,1,90] else .91
	var breath=clampf((leads-f.caster.start)/maxf(1.,f.hit-f.caster.start),0.,1.)
	for i in 7:
		var a=TAU*i/7.
		var v=Vector2.from_angle(a+.49*sin(leads*.08+i))
		var x=fposmod(.027*leads+i*.233+1.,1.)
		var tail=p+v*151.*(1.-x)
		var head=tail.lerp(p,minf(1.,x+.33))
		f.ribbon(tail,tail.lerp(head,.54)+v.orthogonal()*41.*(1.-x),head,3.6,warm*w*sin(PI*x)*.76,tint)
		f.field(0,head,Vector2.ONE*32.,0.,warm*.61,tint)
	if area and id in [14,18,23,26,52,61,68,91,92]:
		var gain=window(-8.,10.,f.hit*.72,f.hit+14.,leads)
		var under=f.caster.home
		ink(f,"spiral",3 if id==26 else 0,under,Vector2(515.,226.),gain*.65,0,0,breath*2.4,smoothstep(f.hit*.64,f.hit+13.,leads),0.,1.,tint,.41,.27)
	illuminate(f,p,tint,.66*warm*w,147.)

func perform(f):
	live=0
	metric=0
	corolla=0
	peak=0.
	geometry.clear()
	material_names.clear()
	motifs.clear()
	if petal_surface!=null:petal_surface.queue_redraw()
	for node in pieces:node.visible=false
	var b=f.brushwork
	t=f.now
	dt=f.age
	id=b.num
	item=b.item
	who=f.caster.head
	art=f.code
	is_lead=f.primary
	area=b.extent>1
	at=f.dest
	tile=f.target_feet
	hand=f.effect_contact
	source=f.caster.home+f.cast_tip if f.caster.style in [2,3] else hand
	if not f.caster.custom and f.caster.head==80:source=f.src
	d=f.dir
	n=d.orthogonal()
	side=f.axis.x
	cast=t-f.caster.takeoff
	cells=b.route
	reaction=0
	accent=0.
	tint=f.tint
	if dt>=49.:return
	if f.palm!=null:
		theme="wudang"
		return
	if not is_lead and not b.focus:return

	theme="verse"
	if f.path_fx.active:
		f.path_fx.compose(self,f)
		return
	if studio_ink.compose(self,f):pass
	elif not is_lead:satellite(f)
	elif art==44:
		theme="silk"
		tint=ROSE
		reaction=6
		blossom(f,false)
	elif art==7:
		theme="dragon"
		dragon(f)
	elif art in [46,16]:
		theme="sword array"
		constellation(f,9 if art==46 else 7)
	elif art==33:
		theme="six"
		six(f)
	elif art==39 and id!=86 and who!=71:
		theme="eagle"
		dark_palm(f)
	elif art==47:
		if id==52 or who==6:iron(f)
		else:couple(f)
	elif art in [21,28]:
		theme="taiji"
		zen(f)
	elif art==10:
		theme="iron"
		iron(f)
	elif art in [5,6]:
		theme="current"
		tide(f,true)
	elif art in [0,36]:support(f)
	elif art==30 or id==5 or (id<0 and who==47 and art==18):venom(f)
	elif art==3:
		var u=unit((dt+11.)/11.)
		var p=hand.lerp(at,u)-Vector2(0.,sin(PI*u)*86.)
		blade(f,p-d*192.,p,3,age(-12.,-5.,1.,6.),6,u*2.,smoothstep(-1.,6.,dt),GOLD,1.69)
		ink(f,"music",0,p,Vector2(263.,106.),age(-13.,-4.,1.,11.),5,2,u*2.,smoothstep(2.,13.,dt),d.angle(),1.,Color(1.8,1.0,.21))
		rays(f,at,18,237.,dt,GOLD)
	elif art==23:
		tint=GOLD if item in [97,99] else CYAN
		if item==98:
			var tip=hand.lerp(at,unit(1.+dt/7.))
			blade(f,tip-d*266.,tip,2,age(-9.,-4.,0.,6.)*.87,5,growth((dt+10.)/6.),smoothstep(.0,7.,dt))
		elif item==96:rocks(f,0,tile,236.,.62,dt)
		elif item==97:floor_wash(f,0,tile,age(-3.,3.,7.,21.)*.88,419.,GOLD,dt)
		elif item==99:ink(f,"sacred",3,at,Vector2(224.,177.),age(-3.,5.,10.,26.)*.83,5,1,growth((dt+3.)/9.),smoothstep(5.,25.,dt))
		rays(f,at,14,193.,dt,tint)
		ink(f,"impact",0,at,Vector2(339.,217.),age(-1.,3.,6.,16.)*.76,5,0,growth((dt+1.)/6.),smoothstep(1.,14.,dt))
	elif art==9:
		theme="elephant"
		apparition(f,"soul",1,GOLD,647.,102.,-31.,-14.)
		rocks(f,0,tile,607.,1.,dt)
		floor_wash(f,1,tile,age(-4.,5.,14.,31.)*.78,815.,WHITE,dt)
		rays(f,at,29,291.,dt,GOLD)
	elif art==15:
		theme="toad"
		tint=JADE
		apparition(f,"jade",0,JADE,454.,98.,-16.,-6.)
		rocks(f,2,tile,488.,.85,dt)
	elif id==4 or (id<0 and art==18 and who==61):
		apparition(f,"jade",2,GOLD,363.,92.,-14.,-6.)
		slash(f,at,d,363.,0,dt,6,.81)
	elif id==14:
		theme="buddha"
		divine(f)
	elif art==31:
		theme="six suns"
		suns(f,6)
	elif id in [8,13,16,17,79] or art in [1,2,8,17,43] or art==18 and (id<0 and who not in [25,87,47]):
		theme="frost"
		if art==17:
			tint=PLUM
			reaction=4
			blade(f,hand,at,3,age(-9.,-4.,.0,9.),5,smoothstep(-12.,.0,dt),smoothstep(0.,9.,dt),PLUM)
			ink(f,"weather",2,at,Vector2(331.,528.),age(-5.,6.,11.,32.)*.91,4,1,growth((dt+5.)/14.),smoothstep(9.,31.,dt))
			spray(f,at,d,PLUM,27,209.,dt,1.11)
		else:winter(f,1 if art==1 or id==8 else 2)
	elif art==40:
		tint=CYAN
		reaction=3
		ink(f,"scroll",1,at-Vector2(0.,61.),Vector2(845.,504.),age(-25.,-10.,6.,28.)*.76,0,1,smoothstep(-26.,-7.,dt),smoothstep(5.,31.,dt),0.,side,Color(.78,.81,.71))
		lightning(f,false)
		rocks(f,2,tile,510.,.86,dt)
	elif art in [4,52] or id in [69,70,71,72,73,74,75,76,77,78,80,81,82,83,84,85,86,87,88,91,92] or (id<0 and f.caster.style==4 and who!=53) or f.caster.spec.mode=="beast":
		theme="tools"
		tools(f)
	elif id>=31 and id<=68 or id==89 or (id<0 and f.caster.style in [2,3]):
		theme="school"
		dojo(f)
	else:
		theme="fist"
		fist(f)
	if is_lead and theme not in ["ink","verdict"]:calligraphy(f)
	if petal_surface!=null:petal_surface.queue_redraw()
	f.tint=tint
	if is_lead or b.focus:
		var w=window(-minf(27.,f.hit),-6.,11.,43.,dt)
		f.dim=maxf(f.dim,.93*w)
		accent=age(-.3,2.,7.,35.)
		f.light=minf(1.63,maxf(f.light,.65*w))
	if dt>=43.:f.light=0.

