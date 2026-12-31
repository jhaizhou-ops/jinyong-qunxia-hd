extends Node2D
## A single moving composition behind the fighters. All times are relative to
## the first occupied cell, including turns in which the selected tile is empty.
const GOLD=Color("ffd578")
const PEARL=Color("fff4cb")
const BLUE=Color("5995ef")
const RED=Color("fc5823")
const INK=Color("13223c")
const INNER=[54,55,56,62,64,65,89,96,100,102,103]
const GRAND=[53,60,63,73,74,75,78,79,83,87,92,94,95,99,101,104,209]
var f
var order=[]
var middle:Vector2
var tail=0.
var weight=0.
var reach=0.
var k=0
var magic=0
var age=0.
var sky:ColorRect
var origin:Vector2
var end:Vector2
var at:Vector2
var col:Color
var side=1.
var progress=0.
var power=0.
var wake=0.
var attack=0.
var length=0.
var bridge=[]
var points=PackedVector2Array()
var colors=PackedColorArray()
var indices=PackedInt32Array()
const EDGE=[-1.,-.38,.12,.29,1.]
const COVERAGE=[0.,.22,.93,.47,0.]
static var topology={}

func configure(source,impacts):
	f=source
	magic=f.logical_magic
	k=f.code
	side=f.axis.x
	at=f.target_feet
	end=f.dest
	middle=end
	z_as_relative=false
	z_index=0
	weight=1. if k in INNER or magic in [26,43,47,49,84,92,102,103,105,106,108] else .78 if k in GRAND else .33
	# The nearest travelling front feeds the next one. Simultaneous hits
	# fork from the hand. Empty cells and friends never receive a flare.
	if k in [65,103]:
		sky=ColorRect.new()
		sky.mouse_filter=Control.MOUSE_FILTER_IGNORE
		sky.size=Vector2(1310.,705.) if k==103 else Vector2(963.,583.)
		sky.material=ShaderMaterial.new()
		sky.material.shader=preload("res://combat/dragon/sky.gdshader")
		sky.material.set_shader_parameter("stars",k==103)
		sky.material.set_shader_parameter("side",side)
		add_child(sky)
		sky.show_behind_parent=true
	var total=1
	for other in impacts:
		if other.primary or not other.brushwork.focus:continue
		var dt=other.delay-f.delay
		tail=maxf(tail,dt)
		middle+=other.dest
		total+=1
		reach=maxf(reach,at.distance_to(other.target_feet))
		var best=f
		var distance=end.distance_to(other.dest)
		for seen in order:
			if seen.delay+3.>other.delay:continue
			var metric=other.dest.distance_to(seen.dest)
			if metric<distance:
				best=seen
				distance=metric
		var gap=other.delay-best.delay
		order.append(other)
		bridge.append([other.dest,dt,best.dest,gap,other.dir])
	middle/=total
	if total>1:weight=maxf(weight,.71)
	length=clampf(reach*.72+266.,260.,653.)

func bounds():
	var summit=785. if k in [55,56,62,74,89,92,96,101,103] or magic==103 else 608.
	var box=Rect2(f.caster.home-Vector2(268.,summit),Vector2(536.,summit+63.))
	if k in [55,74,89,92,103]:box=box.merge(Rect2(at-Vector2(452.,853.),Vector2(904.,955.)))
	return box

func window(t,a,b,c,d):
	return smoothstep(a,b,t)*(1.-smoothstep(c,d,t))

func advance():
	age=f.age
	side=f.axis.x
	col=f.tint
	origin=f.caster.home-Vector2(0.,207.)
	var lead=f.sequence.release if f.sequence else f.caster.takeoff
	progress=clampf((f.now-lead)/maxf(1.,f.hit-lead),0.,1.)
	power=window(f.now,f.caster.start-1.,maxf(lead,f.caster.start+1.),lead+1.,lead+11.)
	wake=window(age,-7.,1.,6.+tail,26.+tail)
	attack=window(age,-10.,1.,6.,27.)
	if magic in [26,47,103,105,106]:classic()
	if sky:
		var center=origin.lerp(end,.51 if k==103 else progress)-Vector2(0.,92.)
		sky.position=center-sky.size*.5
		sky.material.set_shader_parameter("clock",age)
		sky.material.set_shader_parameter("energy",maxf(power,attack))
	queue_redraw()

# Translucent brushstroke. Accent, body and ragged hem have independent
# colours. Batch the full volley into one mesh to avoid per-segment calls.
func brush(p:Vector2,q:Vector2,r:Vector2,width:float,tone:Color,alpha:float,grain=0.,steps=18):
	if alpha<.006 or width<.1:return
	var base=points.size()
	if not topology.has(steps):
		var shape=PackedInt32Array()
		for j in steps:
			for h in 4:
				var idx=j*5+h
				shape.append_array(PackedInt32Array([idx,idx+5,idx+1,idx+1,idx+5,idx+6]))
		topology[steps]=shape
	var corners=topology[steps]
	for idx in corners:indices.append(idx+base)
	for j in steps+1:
		var u=j/float(steps)
		var v=1.-u
		var normal=(q-p).lerp(r-q,u).normalized().orthogonal()
		var b=p*v*v+2.*q*u*v+r*u*u
		var wobble=.063*sin(j*1.3+grain)+.038*sin(j*4.1-grain+age*.22)
		var band=width*(.008+pow(maxf(0.,sin(PI*u)),.67))*(1.+wobble)
		for h in 5:
			var scale0=EDGE[h]
			points.append(b+normal*band*(scale0+wobble))
			var c=tone if h!=2 else tone.lerp(PEARL,.78)
			colors.append(Color(c,alpha*COVERAGE[h]))

func loop_arc(p,r,flat,phase,sweep,width,tone,alpha):
	var count=ceili(absf(sweep)/1.86)
	for i in count:
		var angle=phase+sweep*i/count
		var half=.5*sweep/count
		var b=Vector2(r,r*flat)
		brush(p+Vector2.from_angle(angle)*b,p+Vector2.from_angle(angle+half)*b/cos(half),p+Vector2.from_angle(angle+half*2.)*b,width,tone,alpha,i,15)

func ground():
	if wake<.01:return
	var u=clampf((age+6.)/(23.+tail),0.,1.)
	var pressure=1.-pow(1.-u,2.4)
	var center=at.lerp(middle+Vector2(0.,214.),pressure)
	var rad=length*(.19+pressure)
	var tint=col
	if k==89:tint=RED
	if k in [64,96,54]:
		rad=length*(1.15-.88*pressure)
		tint=BLUE
	if k in [53,79,87,104]:tint=Color("c9694c")
	var alpha=.62*wake*weight
	if k in [61,80,93,97] or magic in [17,49,18]:return
	if k in [58,99,209] or magic==105:
		for i in 7:
			var ray=Vector2.from_angle(i*TAU/7.+.2)
			var q=center+ray*Vector2(1.,.43)*rad
			var s=ray.orthogonal()*rad*Vector2(.18,.09)
			brush(center,q+s,q,14.,tint,alpha)
			brush(center,q-s,q,19.,tint,alpha)
		return
	if k in [73,74,83,92] or magic in [26,103,106]:
		for i in 12:
			var dir=Vector2.from_angle(2.4*i)*Vector2(1.,.46)
			var tip=center+dir*rad*(1.+.29*cos(i*8.))
			brush(center+dir*rad*.24,tip+Vector2(35.,6.),tip,19.,tint,alpha)
		return
	if k==100:
		for sign0 in [-1.,1.]:
			var far=Vector2(rad*sign0,0.)
			brush(center-far,center+Vector2(rad*.36,rad*.68*sign0),center+far,28.,col,alpha)
			brush(center-far,center+Vector2(-rad*.36,rad*.4*sign0),center+far,12.,PEARL,alpha*.83)
		return
	if k==89:
		for j in 3:
			var ray=Vector2.from_angle(j*TAU/3.-PI*.5)
			for sign0 in [-1.,1.]:
				var q=center+ray*Vector2(1.,.44)*rad
				brush(center,q+ray.orthogonal()*Vector2(.29,.19)*rad*sign0,q,33.,RED,wake*.72)
		return
	if magic in [85,87,88] or k in INNER or not order.is_empty():
		for i in 3:
			var shift=i*2.094+pressure*(1.2 if k not in [64,54] else -1.2)
			loop_arc(center,rad,.46,shift,2.14,27.,tint,alpha)
			loop_arc(center,rad*.91,.46,shift-.5,1.64,5.,PEARL,alpha*.92)

func cascade():
	for i in bridge.size():
		var link=bridge[i]
		var dst=link[0]
		var dt=age-link[1]
		var source=f.caster.home+f.caster.emission if f.palm else f.effect_contact
		var start=link[2] if link[3]>=5. else source
		var flight=clampf(link[3],6.,17.) if link[3]>=5. else 11.
		var gain=window(dt,-flight-1.,-flight*.56,.0,9.)
		if gain<=.005:continue
		var u=smoothstep(-flight,0.,dt)
		var v=maxf(0.,u-.81)
		var dev=Vector2(side*(53. if i%2 else -53.),-134.)
		if k in [62,96,54,100]:dev=Vector2(110.*side,165. if i%2 else -204.)
		if k in [53,77,80,86,93,95,101] or magic in [26,43,49,105]:dev=Vector2(side*16.,-19.)
		if k in [73,83,89,102]:
			start+=Vector2(0,171)
			dev=Vector2(0,180)
		var x=start.lerp(dst,v)+dev*(4.*v*(1.-v))
		var y=start.lerp(dst,u)+dev*(4.*u*(1.-u))
		var q=(x+y)*.5+dev*2.*(u-v)*(u-v)
		brush(x,q,y,21.,col,gain*.81,i)
		brush(x,q+dev*.33,y,6.,PEARL,gain*.71,i+32.)
		if k==103:
			brush(x,q,y,4.,BLUE,gain)
		if k in [89,62,96,58] or magic==105:
			for j in 5:
				var s=lerpf(v,u,(j+1.)/5.)
				var p=start.lerp(dst,s)+dev*4.*s*(1.-s)
				var tangent=(dst-start+dev*(4.-8.*s)).normalized()
				var normal=tangent.orthogonal()
				p+=normal*29.*sin(i+j*2.57+age*.42)
				brush(p-tangent*41.,p+normal*23.,p+tangent*21.,16.,col,gain*.83,j,9)

func mirage():
	var hero=f.caster
	var pose=hero.keyframes[hero.primary]
	var im=hero.textures[int(pose.pic)]
	var uv=Vector2(pose.anchor[0],pose.anchor[1])
	# Both images use the actor's measured release pose, weapon and facing.
	var amount=maxf(power,attack)
	var step=sin(PI*progress)
	for j in [-1.,1.]:
		var foot=hero.home.lerp(at,progress)
		foot+=Vector2(j*(171.+step*122.),j*32.)*(1.-smoothstep(.0,16.,age))
		var bind=hero.correction(str(int(pose.pic)))
		var scale0=Vector2.ONE*hero.spec.get("scale",1.)*bind[0]
		foot.y+=bind[1]-pose.dy*scale0.y
		draw_texture_rect(im,Rect2(foot-uv*scale0,im.get_size()*scale0),false,Color(.55,1.1,1.25,.58*amount))

func _draw():
	points.clear()
	colors.clear()
	indices.clear()
	if not is_instance_valid(f):return
	if magic==49:return # The six streams already span the complete line.
	if k==100:mirage()
	if f.sequence:
		if f.sequence.k in INNER:inner()
		if k in GRAND:signature()
	if weight>.68 or not order.is_empty():ground()
	if not order.is_empty():cascade()
	if not indices.is_empty():
		RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,colors)

func inner():
	var s=f.sequence
	var p=origin
	var u=s.rise
	var wind=clampf((f.now-f.caster.start)/maxf(1.,s.release-f.caster.start),0.,1.)
	var to=s.start
	var n=Vector2(side,0.)
	match k:
		54: # Two bands fold over each other and return along the opposite bank.
			for sign0 in [-1.,1.]:
				var hue=Color("e39d53") if sign0<0. else Color("43fff4")
				var axis=n*sign0
				var off=Vector2(0.,136.*sign0)
				var pole=p+axis*224.-off*.5
				brush(p+off,pole+axis*178.,to-off*.16,61.,hue,power)
				if attack>.01:
					var flank=end+axis*(313.-u*125.)
					brush(end+off*2.,flank+axis*136.,end-off*2.,54.,hue,attack)
					brush(flank+off,flank-axis*311.,end-axis*312.-off*.3,21.,hue,attack)
		55: # Three tiers of unfolding lotus petals supporting the monk.
			for j in 13:
				var w=(j-6.)/6.
				var rise=smoothstep(.06+absf(w)*.28,.83+absf(w)*.14,wind)
				var root0=p+Vector2(w*47.,119.)
				var tip=root0+Vector2(362.*sin(w*1.47),-523.+344.*w*w)*rise
				for sign0 in [-1.,1.]:
					var delta=tip-root0
					brush(root0,(tip+root0)*.5+delta.orthogonal()*sign0*.23,tip,28.,GOLD if j%2 else col,power*.92,j)
			for j in 7:
				var y=end+Vector2(sin(j*1.61)*41.*side,129.-j*46.)
				var pulse=window(age-j*.94,-4.,0.,2.,11.)
				brush(y-Vector2(165.,0),y-Vector2(0,26),y+Vector2(165.,0),14.,col,pulse)
		56: # Sun disc above Wudang, cold blue mountains beneath it.
			var sun=p+Vector2(-side*83.,-246.-wind*96.)
			for j in 27:
				var ray=Vector2.from_angle(j*TAU/27.)
				brush(sun+ray*87.,sun+ray*153.,sun+ray*(206.+47.*cos(j*7.)+wind*35.),8.,GOLD,power*.8,j,9)
			loop_arc(sun,107.,1.,.7,TAU,15.,PEARL,power)
			for j in 7:
				var x=(j-3.)*51.
				brush(at+Vector2(x*.48,9.),end+Vector2(x*1.36,54.),end+Vector2(x*1.71,-240.-u*176.+absf(x)),19.,GOLD,attack*.95,j)
		62: # Six streams rise helically. The feet remain visible between bands.
			for j in 6:
				var q=(age+18.)*.091+j*TAU/6.
				var spot=p+Vector2(cos(q)*332.,sin(q)*148.+175.)
				brush(spot,p+Vector2(381.*sin(q),-97.),to,35.,col,power,j)
				var top=end+Vector2(346.*cos(q+1.1),-367.+88.*sin(q+1.1))
				brush(at+Vector2(166.*cos(q),44.*sin(q)),end+Vector2(-298.*sin(q),-36.),top,37.,GOLD if j%2 else col,attack*.81,j)
		64: # The circulation runs backwards, contracting from the outer channels.
			for j in 8:
				var a=-j*PI*.25-wind*2.25
				var v=Vector2.from_angle(a)
				var b=p+v*(174.+83.*(1.-wind))
				brush(b,p+v.orthogonal()*334.,p+v.orthogonal()*62.,31.,Color("c98aff"),power,j)
				brush(end+v*(347.-u*92.),end-v.orthogonal()*285.,end+v*36.,26.,Color("b277f8") if j%2 else Color("fa487b"),attack,j)
		65: # Two nearly dry edges follow the bank of mist.
			var c=p.lerp(end,progress)
			for j in [-1.,1.]:
				brush(c-n*347.+Vector2(0.,j*63.),c+Vector2(0.,-118.*j),c+n*321.+Vector2(0.,j*28.),12.,col,maxf(power,attack)*.47)
		89: # The three sacred flames are split from a single stem.
			for j in [-1.,0.,1.]:
				var tip=p+Vector2(j*(176.+wind*97.),-301.+124.*absf(j))
				brush(p+Vector2(0,177),p+Vector2(j*69.,-70.),tip,57.,RED,power*.91)
				brush(tip+Vector2(-36.,93.),tip+Vector2(67.,-44.),tip-Vector2(8.,119.),38.,GOLD,power*.84)
				var peak=end+Vector2(j*233.,-386.+121.*absf(j))
				brush(peak,end+Vector2(j*92.,-87.),at,63.,Color("ff5638"),attack*.77)
		96: # Cold hooked streamers with nine distinct needle tips.
			for j in 9:
				var a=-PI+j*PI/8.
				var v=Vector2.from_angle(a)
				var q=p+Vector2(v.x*326.,v.y*372.)*wind
				brush(q,q-v.orthogonal()*117.,to,21.,col,power,j)
				var tip=end+v*72.
				var far=end+v*(398.-147.*u)
				brush(far,far+v.orthogonal()*141.,tip,29.,Color("91dfff"),attack,j)
				brush(far+v*75.,far+v*22.,far-v*46.,13.,PEARL,attack,j)
		100: # Two empty silhouettes cross, refract and merge.
			for sign0 in [-1.,1.]:
				var pole=origin+Vector2(sign0*211.,-100.)
				brush(origin+Vector2(0.,119.),pole*2.-origin,to,34.,col,power)
				brush(end+Vector2(0.,139.),end+Vector2(sign0*(580.-357.*u),-39.),end+Vector2(0.,-283.),41.,col,attack)
		102: # Gold and jade coalesce at the dantian then separate at the target.
			for j in 2:
				var half=Vector2(0.,1. if j==0 else -1.)
				var tone=GOLD if j==0 else Color("6fd8c0")
				var q=p+Vector2(0.,58.)
				loop_arc(q,143.,.83,j*PI+wind*2.,PI,36.,tone,power)
				brush(q-half*46.,q+half*222.,to,26.,tone,power)
				brush(end-n*311.,end+half*(288.+141.*u),end+n*311.,34.,tone,attack)
		103: # The sky is revealed from the sleeve, with a distant band of starlight.
			var c=p.lerp(end,.47)-Vector2(0,104.)
			var level=maxf(power,attack)
			for j in 57:
				var q=c+Vector2(side*465.*cos(j*5.71),157.*sin(j*39.)-65.)
				q.y-=.32*(q.x-c.x)*side
				var lit=level*(.57+.38*sin(age*.16+j))
				var r=Vector2(2.,4.+(j%5)*2.)*lit
				brush(q-r,q,q+r,4.,PEARL,lit,j,6)

func signature():
	var s=f.sequence
	var p=origin
	var n=f.dir.orthogonal()
	if k in [53,104]:
		for i in 5:
			var w=i-2.
			var tip=s.start+Vector2(side*w*15.,w*23.)
			brush(p+Vector2(-side*201.,154.+w*36.),p+Vector2(-side*107.,-308.+w*44.),tip,21.,col,power*.86,i)
	elif k in [92,101,77]:
		for i in 5:
			var root0=s.start+n*(i-2.)*17.
			var tip=p+Vector2((i-2.)*116.,-482.+absf(i-2.)*64.)
			brush(root0,root0.lerp(tip,.43)+n*66.,tip,17.,col,power*.75,i)
	elif k in [58,209,99]:
		for i in 8:
			var v=Vector2.from_angle(i*TAU/8.+side*.44)
			brush(p+v*253.,p+v.orthogonal()*204.,s.start,19.,col,power*.84,i)
	elif k in [73,74,83,63,75]:
		for i in 5:
			var w=i-2.
			brush(p+Vector2(w*92.,213.),p+Vector2(w*71.,-252.),s.start,25.,GOLD,power*.62,i)

func classic():
	# Only extend the leading pose. The original release, contact and art
	# textures still belong to the shared move; never clone them per victim.
	var l=f.legend
	var here=-f.z_index+1
	var wind=smoothstep(-f.hit-3.,-f.hit*.4,age)
	var mantle=window(age,-f.hit-4.,-f.hit*.56,-9.,4.)
	var dissolve=smoothstep(-10.,5.,age)
	match magic:
		103:
			# Rear the elephant first; the jade dragon then clears its tusks.
			var lift=smoothstep(-38.,-15.,age)
			var crown=origin+Vector2(-side*81.,-75.-lift*149.)
			l.ink(f,"soul",1,crown,Vector2(719.,565.),mantle*.92,here,1,wind,dissolve,0.,side,Color("ffdc94"),.88,.15)
			l.ink(f,"precious",0,crown+Vector2(side*165.,-75.),Vector2(527.,303.),mantle*.73,here,2,lift,dissolve,0.,side)
		26:
			# Wind follows the long descending neck, revealing it against pale floors.
			var press=window(age,-34.,-20.,-9.,6.)
			l.ink(f,"xieyi",3,end-Vector2(0.,181.),Vector2(777.,632.),press*.66,here,2,wind,dissolve,0.,side)
		106:
			# A solar corona silhouettes the caster while the nine fires separate.
			l.ink(f,"spiral",1,origin-Vector2(0.,71.),Vector2.ONE*636.,mantle*.68,here,0,wind,dissolve,0.,side,Color("ffc073"),.55,.14)
		47:
			l.ink(f,"xieyi",1,origin,Vector2(566.,497.),mantle*.82,here,2,wind,dissolve,0.,side)
		105:
			l.ink(f,"silk",0,origin+Vector2(-side*85.,-93.),Vector2(394.,436.),mantle*.56,here,1,wind,dissolve,-side*.37,side)
