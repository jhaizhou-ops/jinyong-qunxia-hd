extends "res://combat/dragon/sequence.gd"
## Dragon-only variants where the original magic table points at another
## school's finished move. Keep its contact clock and shared painting bank.
const VARIANTS={
	20:["e7af58",1.02,"edge",81,5],
	29:["98e0ff",.92,"edge",96,3],
	50:["ffd67a",.86,"edge",66,6],
	56:["f29c65",.97,"edge",117,3],
	76:["83ebed",.78,"point",148,1],
	82:["ffda8c",1.18,"blunt",141,3],
	91:["ff6834",.97,"blunt",62,3],
	94:["fcdfa4",1.07,"internal",122,3],
	100:["8bedd4",1.15,"internal",116,2],
}
var skill:int
func setup(f):
	skill=f.logical_magic
	var style=VARIANTS[skill]
	f.tint=Color(style[0])
	plan={"kind":style[2],"power":style[1],"point":9.}
	sheet={"frames":[]}
	k=-skill
	side=f.axis.x
	swing=style[3]
	count=style[4]
	radius=210.*plan.power
	dest=f.dest
	palm=f.caster.style in [0,1] or not f.caster.keyframes[f.caster.primary].get("weapon",false)
	start=f.caster.home+(f.caster.travel_anchor if palm else f.cast_tip)
	normal=Vector2(-f.dir.y,f.dir.x)*side
	f.hit=f.caster.catalog.effects[str(f.code)].settle_frame
	f.legend.reaction=1 if skill==91 else 3 if plan.kind=="edge" else 4

func drive(f):
	return -f.dir if skill in [20,76] else f.dir

func cut(f):
	return Vector2(side*.71,-.71 if skill==20 else .71)

func deliver(f):
	var v=f.tint
	var p=f.loc
	var u=progress
	var offset=normal*swing*sin(PI*u)
	match skill:
		20:
			var q=p-offset
			f.legend.ink(f,"dragon",0,q,Vector2(377.,224.),gust,5,2,smoothstep(0.,.46,u),smoothstep(-2.,9.,a),0.,side,Color("ffdcb1"))
			for j in 5:
				f.ribbon(start,q-offset,p+normal*(j-2.)*23.,11.,gust,v)
		29:
			for j in [-1.,0.,1.]:
				var tip=p+offset*j
				f.ribbon(start.lerp(tip,.24),tip-f.dir*137.+offset*j,tip,14.,gust,v)
				f.ribbon(tip-f.dir*86.,tip-f.dir*52.,tip,8.,gust,WHITE)
		50,56:
			for j in count:
				var n=Vector2.from_angle(j*TAU/count) if skill==56 else normal*(j-2.5)*.42
				var q=p+n*swing*sin(u*PI)
				f.ribbon(start,q-f.dir*116.,q,9.,gust,v)
				f.ribbon(q+normal*92.,q+f.dir*54.,q-normal*54.,18.,gust,v)
		76:
			var hook=p-Vector2(0,swing*sin(u*PI))
			f.ribbon(start,start.lerp(hook,.67)-Vector2(0.,116.),hook,4.,gust,WHITE)
			f.ribbon(hook,hook+Vector2(side*53.,31.),hook+Vector2(0.,46.),12.,gust,v)
			glints.append([hook,31.,WHITE,gust])
		82:
			for j in 3:
				var radial=Vector2.from_angle(j*TAU/3.)
				var q=p+radial*(122.+41.*sin(PI*u))
				f.ribbon(start,q-f.dir*168.,q,22.,gust,v)
				f.ribbon(q+radial.orthogonal()*107.,q+radial*71.,q-radial.orthogonal()*107.,14.,gust,WHITE)
		91:
			var q=p+Vector2(0.,163.*u)
			f.field(15,q,Vector2(206.,92.),f.dir.angle(),gust,v)
			f.ribbon(start,q-f.dir*52.+Vector2(0.,93.),q,52.,gust,v)
		94:
			for j in [-1.,0.,1.]:
				var q=p+offset*j
				f.ribbon(start,q-offset*j*2.,q,24.,gust,v)
				glints.append([q,67.,WHITE,gust])
		100:
			for j in [-1.,1.]:
				var q=p+offset*j
				f.ribbon(start,q+offset*j,q,31.,gust,WHITE if j>0. else v)
				f.ribbon(q-normal*j*85.,q-f.dir*45.,q,8.,gust,WHITE)

func impact(f):
	var v=f.tint
	var p=dest
	var ground=f.target_feet
	var open=smoothstep(-9.,3.,a)
	var leave=smoothstep(8.,30.,a)
	match skill:
		20:
			for j in 5:
				var n=Vector2.from_angle(j*TAU/5.-.9)
				var q=p+n*(242.-rise*166.)
				f.ribbon(p+n*267.,q+n.orthogonal()*136.,q,27.,stage,v)
				glints.append([q,52.,v,stage])
			f.field(8,p,Vector2.ONE*(251.-135.*rise),0.,stage,v)
		29,56:
			for j in 3:
				var n=Vector2.from_angle(j*TAU/3.-PI*.5)
				var q=p+n*206.
				if skill==29:
					shard(q,p-n*91.,13.,stage,v)
					f.ribbon(q+n*59.,p,p-n*121.,16.,stage,v)
				else:
					var tangent=n.orthogonal()
					f.ribbon(p+tangent*213.,q+n*132.,p-tangent*213.,29.,stage,v)
				glints.append([q,51.,v,stage])
		50:
			for j in 6:
				var w=window(a-j*1.42,-4.,1.,5.,13.)
				var axis=Vector2(side*(1. if j%2 else -1.),.76).normalized()
				var q=p+Vector2(0,j*35.-83.)
				f.ribbon(q-axis*202.,q+Vector2(side*97.,-94.),q+axis*204.,28.,w,v)
		76:
			var q=p-f.dir*91.*rise
			f.ribbon(start,start.lerp(q,.67)-Vector2(0.,47.),q,5.,stage,WHITE)
			f.legend.ink(f,"earth",2,p+Vector2(0.,96.),Vector2(443.,404.),stage*.82,4,1,open,leave,0.,-side)
			f.field(12,ground,Vector2(312.,108.),0.,stage,v)
		82:
			for j in 3:
				var n=Vector2.from_angle(j*TAU/3.)
				var q=p+n*(236.-rise*81.)
				f.ribbon(q,p+n.rotated(1.04)*232.,p+n.rotated(2.094)*(236.-rise*81.),31.,stage,v)
				glints.append([q,93.,WHITE,stage])
			f.legend.ink(f,"precious",2,p,Vector2.ONE*384.,stage*.83,0,4,open,leave,0.,side)
		91:
			for j in [-1.,0.,1.]:
				var base=ground+Vector2(j*121.,-60.-rise*(128.-absf(j)*46.))
				f.field(2,base,Vector2(134.,297.),j*.22,stage,v)
			f.legend.ink(f,"spiral",1,ground,Vector2(613.,253.),stage*.91,0,0,open,leave)
		94:
			f.legend.ink(f,"sacred",3,ground-Vector2(0.,98.),Vector2(552.,358.),stage*.87,0,1,open,leave,0.,side)
			for j in 7:
				var x=88.*sin(j*2.4)
				var q=p+Vector2(x,128.-rise*(337.+129.*cos(j)))
				f.ribbon(ground+Vector2(x*1.3,0.),p+Vector2(x*2.,0.),q,18.,stage,v)
				glints.append([q,34.,WHITE,stage])
		100:
			f.legend.ink(f,"music",0,p,Vector2(566.,333.),stage*.83,0,2,open,leave,0.,side)
			for j in [-1.,1.]:
				var q=p+Vector2(0,j*171.)
				f.ribbon(q,p+Vector2(side*271.*j,0.),p-Vector2(0,j*171.),35.,stage,v if j>0. else WHITE)
			f.field(14,p,Vector2.ONE*241.,0.,stage,v)

func highlights(f,charge):
	if charge<.01:return
	var p=f.caster.home-Vector2(0.,212.)
	var open=smoothstep(f.caster.start,release,t)
	if skill==94:
		f.legend.ink(f,"precious",1,p-Vector2(0.,61.),Vector2(713.,461.),charge*.98,-f.z_index+1,4,open,0.,0.,side)
	elif skill==100:
		f.legend.ink(f,"scroll",3,p,Vector2(479.,444.),charge*.91,-f.z_index+1,1,open,0.,0.,side,Color("d4ede8"))
	elif skill==91:
		f.field(2,p,Vector2(132.,225.),0.,charge,f.tint,INK,-f.z_index+1)
