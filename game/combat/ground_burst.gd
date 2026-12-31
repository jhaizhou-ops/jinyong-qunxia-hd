extends Node2D
const Binding=preload("res://play/folio/binding.gd")
## Local marks sit below the fighters. Airborne pieces share the target's depth row.
const PATCH=preload("res://combat/ground_wake.gdshader")
enum {GRASS,SNOW,PAVING,RUG,SLATE,ROCK,WATER,EARTH}
enum {PRESS,FROST,FIRE,CUT,PIERCE,SCUFF}
var clock=0.
var launch=0.
var serial=0
var kind=0
var mode=0
var scale_fx=1.
var axis=Vector2.RIGHT
var parts=[]
var cracks=[]
var crack_mat:ShaderMaterial
const FISSURE=preload("res://combat/release/fissure.gdshader")
var patch=ShaderMaterial.new()
var air=Node2D.new()
var duration=92.
var radius=0.
var priority=false
var layer_map
var cell
var pitch

func plane(v):
	return Vector2(v.x,v.y*.5)

func setup(tex,grid,step,at,heading,ground,style,power,main,seed0):
	layer_map=grid
	cell=at
	pitch=step
	position=Vector2(at.y-at.x,(at.y+at.x)*.5)*step
	z_index=-1
	kind=ground
	mode=style
	priority=main
	scale_fx=power
	axis=Vector2(heading.x,heading.y*2.).normalized()
	if axis.is_zero_approx():axis=Vector2.RIGHT
	var rng=RandomNumberGenerator.new()
	rng.seed=seed0
	radius=step*(2.12 if kind==WATER else 1.75)*power
	var cloth=ColorRect.new()
	cloth.mouse_filter=Control.MOUSE_FILTER_IGNORE
	cloth.size=Vector2(2.,1.)*radius
	cloth.position=-cloth.size*.5
	patch.shader=PATCH
	patch.set_shader_parameter("materials",tex)
	patch.set_shader_parameter("tile",Vector2(cell))
	patch.set_shader_parameter("flow",axis)
	patch.set_shader_parameter("radius",radius/step)
	patch.set_shader_parameter("amount",clampf(power,.45,1.15)*(.84 if main else .68))
	patch.set_shader_parameter("salt",rng.randf_range(1.,91.))
	patch.set_shader_parameter("floor_id",kind)
	patch.set_shader_parameter("mode",mode)
	cloth.material=patch
	add_child(cloth)
	move_child(cloth,0)
	air.z_index=5+(at.x+at.y)*10
	air.draw.connect(spray)
	add_child(air)
	var hard=kind in [PAVING,SLATE,ROCK]
	if mode==SCUFF:duration=40.
	elif kind==WATER:duration=56.
	elif mode==FROST:
		for i in (10 if main else (3 if power<.49 else 6)):
			var dir=axis.rotated(rng.randf_range(-2.6,2.6))
			fissure(rng,dir,radius*rng.randf_range(.34,.74),true)
	elif hard and mode==PRESS and power>=.91:
		for i in 7:
			fissure(rng,axis.rotated(TAU*(i+rng.randf_range(-.29,.29))/7.),radius*rng.randf_range(.38,.78),false)
	elif hard and mode==CUT:
		fissure(rng,axis,radius*.74,false)
		fissure(rng,-axis,radius*.49,false)
	var count=roundi((48 if main else 19)*power)
	if kind in [GRASS,RUG]:count=roundi(count*.74)
	if mode in [SCUFF,PIERCE]:count=mini(count,8)
	for i in count:
		var dir=axis.rotated(rng.randf_range(-1.42,1.42) if i%3 else rng.randf_range(-PI,PI))
		if mode==PIERCE:dir=axis.rotated(rng.randf_range(-.36,.36))
		var speed=rng.randf_range(.36,.97)
		var rest=plane(dir*radius*speed)
		var initial=rest*rng.randf_range(.07,.27)
		var span=rng.randf_range(20.,40.)
		var height=rng.randf_range(29.,166.)*power
		var size=rng.randf_range(3.6,10.1)*sqrt(power)
		var color=Color("ab804d").lerp(Color("efc68c"),rng.randf())
		var shape=0
		if kind==GRASS and i%3!=0:
			shape=1
			color=[Color("769032"),Color("b8bb48"),Color("d6a236"),Color("59712b")][i%4]
			size*=2.17
			span*=1.49
		elif kind==SNOW or kind==WATER:
			shape=2
			size*=.84
			color=Color("a3d6ef").lerp(Color("ffffff"),rng.randf())
			if kind==SNOW:span*=1.27
		elif kind==RUG:
			shape=3
			color=Color("d3542e").lerp(Color("ffd283"),rng.randf())
			height*=.71
		elif hard:
			color=Color("433f3d").lerp(Color("b2a28f"),rng.randf())
			height*=.71
		if mode==FROST and i%2==0 and kind!=WATER:
			color=Color("79dbff")
			shape=4
		if mode==FIRE and i%2==0 and kind!=WATER:
			color=Color("ff942d")
			shape=5
			span*=1.48
		parts.append([initial,rest,span,height,size,color,shape,rng.randf_range(0.,TAU),rng.randf_range(1.,12.) if main else rng.randf_range(.0,5.)])
	layer_map=null
	if not cracks.is_empty():
		crack_mat=ShaderMaterial.new()
		crack_mat.shader=FISSURE
		material=crack_mat


func fissure(rng,dir,length0,frozen):
	var here=Vector2.ZERO
	var width=4.2 if frozen else 5.1
	for j in 9:
		var next=dir*length0*(j+1)/9.+dir.orthogonal()*length0*rng.randf_range(-.045,.045)
		var xy=cell+Vector2i((Vector2(next.y-next.x,next.y+next.x)*.5/pitch).round())
		if xy.x<0 or xy.x>63 or xy.y<0 or xy.y>63 or layer_map[xy.x*64+xy.y]!=kind:break
		cracks.append([plane(here),plane(next),width*(1.-j*.098),float(j)*.87])
		if j in [2,4,6] or (frozen and j in [3,5,7]):
			for side in ([-1.,1.] if frozen else [1. if rng.randf()<.5 else -1.]):
				var branch=next+dir.rotated(side*.72)*length0*rng.randf_range(.1,.28)
				cracks.append([plane(next),plane(branch),width*.42,j*.87+1.2])
		here=next

func sample(t):
	clock=t
	patch.set_shader_parameter("clock",t)
	if crack_mat:crack_mat.set_shader_parameter("tick",t)
	if t<85. or air.visible:
		air.visible=t<85.
		air.queue_redraw()
	if mode==SCUFF:modulate.a=1.-smoothstep(22.,40.,clock)

# Bake all branching segments of a tile into one indexed submission.
# Vertex animation preserves their staggered growth and terrain clipping.
func _draw():
	if cracks.is_empty():return
	var points=PackedVector2Array()
	var indices=PackedInt32Array()
	var shades=PackedColorArray()
	var offsets=PackedVector2Array()
	for line in cracks:
		var p:Vector2=line[0]
		var end:Vector2=line[1]
		var h:float=line[2]
		var start:float=line[3]
		if not p.is_finite() or not end.is_finite() or not is_finite(start) or not is_finite(h) or h<=0.:
			continue
		var run:=end-p
		if not run.is_finite() or run.length_squared()<1e-6:continue
		var normal:=run.normalized().orthogonal()
		for rim in 2:
			var n=normal*(maxf(.6,h*.34) if rim else h)
			var mid=Vector2.DOWN*h*.9 if rim else Vector2.ZERO
			var tail=n if rim else n*.59
			var j=points.size()
			var data=Color(start/12.,float(mode==FROST),float(rim),1.)
			# UV is axial travel only: keep width and highlight offset fixed.
			# Explicit indices avoid triangulating a nearly zero-length tip.
			points.append(p+mid-n)
			points.append(p+mid+n)
			points.append(end+mid+tail)
			points.append(end+mid-tail)
			offsets.append(Vector2.ZERO)
			offsets.append(Vector2.ZERO)
			offsets.append(run)
			offsets.append(run)
			for corner in 4:shades.append(data)
			indices.append_array(PackedInt32Array([j,j+1,j+2,j,j+2,j+3]))
	if indices.size():RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),indices,points,shades,offsets)

func spray():
	for p in parts:
		var t=clock-p[8]
		var u=t/p[2]
		if u<0. or u>=1.42:continue
		var shape=p[6]
		var r=p[4]
		var angle=p[7]+u*(4.+p[7])
		var g=p[0].lerp(p[1],1.-pow(1.-minf(1.,u),2.))
		var h=maxf(.0,4.*u*(1.-u))*p[3]
		if u>1. and shape==0:h=maxf(.0,4.*(u-1.)*(1.28-u))*p[3]
		if shape==5:h=u*p[3]*1.48
		var a=1.-smoothstep(.79 if shape in [3,5] else 1.03,1.41,u)
		var c=Color(p[5],a)
		if shape in [0,1] and r>4.:Binding.disc(air,g,r*.91,Color(.06,.044,.028,.24*a*(1.-minf(h/160.,1.))))
		var v=g-Vector2.DOWN*h
		if shape in [1,3,5]:v.x+=sin(8.*u+p[7])*u*21.
		var ray=Vector2.from_angle(angle)*r
		var cross=ray.orthogonal()
		if shape==1:
			var fold=cross*(.14+.34*absf(cos(angle*1.27)))
			var mid=v+cross*.1
			air.draw_primitive([v-ray,mid-fold,v+ray,mid+fold],[c],[])
			air.draw_primitive([v-ray,mid-fold,v+ray],[c.darkened(.32)],[])
			air.draw_line(v-ray*1.24,v+ray*.78,c.lightened(.38),1.15,true)
		elif shape==2:
			var stretch=Vector2(p[1].x*.032,(2.*u-1.)*r*1.35)
			air.draw_line(v-stretch,v,c,r*.61,true)
			Binding.disc(air,v,r*.64,Color(Color.WHITE,a))
		elif shape==3 or shape==5:
			if shape==5:Binding.disc(air,v,r*1.45,Color(1.,.28,.034,a*.23))
			air.draw_line(v-ray*1.75,v+ray,c,r*.37,true)
			air.draw_line(v,v+ray*.63,Color(1.,.91,.58,a),1.35,true)
		else:
			if shape==4:ray*=1.76
			air.draw_primitive([v-ray,v+cross*.68,v+ray,v-cross*.49],[c],[])
			air.draw_primitive([v-ray,v+cross*.68,v+ray],[c.lightened(.59 if shape==4 else .31)],[])
