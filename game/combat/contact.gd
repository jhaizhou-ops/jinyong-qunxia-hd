extends Node2D
## Victim-local accents, independent from the large travelling technique.
## Pure time functions keep the same marks on frame seeks and slow motion.
const WARM=Color("ffe6ab")
const COOL=Color("a6ecff")
const SEAL=Color("a82f25")
var age=-1.
var axis=Vector2.RIGHT
var angle=0.
var tint=WARM
var gain=1.
var lethal=false
var kind=""
var phase=0.
var small=false
var compact=false
var fall=217.
var fracture=7.

func sweep(a,b,c,w,color,alpha):
	if alpha<.01:return
	var points=PackedVector2Array()
	var shades=PackedColorArray()
	var triangles=PackedInt32Array()
	for i in 17:
		var t=i/16.
		var center=a.lerp(b,t).lerp(b.lerp(c,t),t)
		var normal=(b-a).lerp(c-b,t).normalized().orthogonal()
		var width=w*pow(maxf(.0,sin(t*PI)),.76)
		for j in 3:
			points.append(center+normal*(j-1.)*width)
			shades.append(Color(color,alpha*(1. if j==1 else .0)))
		if i<16:
			var k=i*3
			triangles.append_array(PackedInt32Array([k,k+1,k+3,k+3,k+1,k+4,k+1,k+2,k+4,k+4,k+2,k+5]))
	RenderingServer.canvas_item_add_triangle_array(get_canvas_item(),triangles,points,shades)

func glimmer(at,r,c,a):
	if a<.01 or r<1.:return
	draw_circle(at,r*.26,Color(c,.25*a),true,-1.,true)
	var forward=Vector2.from_angle(angle)
	for v in [forward,forward.orthogonal()*.57]:
		sweep(at-v*r,at,at+v*r,4.6,c,a)
	draw_circle(at,r*.075,Color(Color.WHITE,a))

func _draw():
	if age<0. or age>=fracture+59.:return
	var t=age
	var v=Vector2.from_angle(angle)
	var n=v.orthogonal()
	var power=clampf(gain,.44,1.25)
	var w=1.-smoothstep(.8,6.,t)
	var length=(172. if kind=="edge" else 119.)*power
	if kind=="point":length*=.66
	if compact and (not lethal or t<fracture):
		# A single coloured strike and directional sparks stay legible even
		# where several contact times coincide. Avoid stacking white stars.
		if t<6.:
			draw_line(-v*length,v*length,Color(tint,.85*w),6.,true)
			draw_line(-n*length*.62,n*length*.62,Color(WARM,.69*w),3.,true)
		if t<17.:
			var u=1.-exp(-t*.19)
			var alpha=1.-smoothstep(5.,17.,t)
			for i in 5:
				var ray=axis.rotated(phase+TAU*i/5.)
				var p=(axis*42.+ray*(75.+i*13.))*u+Vector2.DOWN*t*t*.17
				draw_line(p-ray*29.*alpha,p,Color(tint if i%2 else WARM,alpha),3.8,true)
		return
	if w>.01:
		# Dark counterstroke keeps the hit readable in snow or flame.
		sweep(-v*length,v*12.,v*length,18.,Color("5d3524"),.73*w)
		sweep(-v*length,Vector2.ZERO,v*length,8.,Color.WHITE,w)
		sweep(-n*length*.68,Vector2.ZERO,n*length*.68,6.,tint,w)
		glimmer(Vector2.ZERO,102.*w*power,Color.WHITE,w)
	var rise=1.-exp(-maxf(.0,t)*.25)
	if kind=="edge" and t<12.:
		var center=axis*rise*24.
		var start=center-v*160.*power+n*47.
		var end=center+v*211.*power+n*34.
		var alpha=1.-smoothstep(2.,12.,t)
		sweep(start,center-n*82.,end,14.,SEAL,.87*alpha)
		sweep(start,center-n*72.,end,6.,WARM,alpha)
	elif kind=="blunt" and t<14.:
		for j in [-1.,1.]:
			var normal=axis.orthogonal()
			var at=axis*(74.+53.*j)*rise
			var edge=normal*(45.+131.*rise)*power
			sweep(at-edge-axis*67.,at+axis*97.,at+edge-axis*67.,12.-j*3.,tint,1.-smoothstep(3.,14.,t))
	elif kind=="point" and t<11.:
		var end=axis*188.*rise
		sweep(-axis*68.,end*.36,end,8.,COOL,1.-smoothstep(2.,11.,t))
		glimmer(end,37.,tint,1.-smoothstep(3.,11.,t))
	if t<30.:
		for j in (10 if small else 24):
			var dt=t-(j%5)*.54
			if dt<0.:continue
			var a=1.-smoothstep(3.,13.+j%16,dt)
			var direction=axis.rotated(sin(phase+j*13.8)*(1.38 if kind!="point" else .63))
			var red=kind=="edge" and j%3==0
			if j%5==0:direction=-direction
			if kind=="edge":direction=direction.lerp(v,.41).normalized()
			var radius=(123.+125.*absf(cos(j*.71+phase)))*power
			var drift=direction*radius*(1.-exp(-dt*.181))
			var p=drift+Vector2(0.,.42*dt*dt-4.6*dt)
			var tail=direction*radius*.43*exp(-dt*.15)-Vector2(0.,8.-dt)
			var hue=SEAL if red else (Color.WHITE if j%4==1 else tint)
			if kind=="frost":
				var facet=Vector2.from_angle(dt*.18+j*7.31)*(7.+j%9)
				draw_colored_polygon([p-facet,p+facet.orthogonal()*.46,p+facet],Color(COOL,a))
			else:
				draw_line(p-tail,p,Color(hue,a),a*(2.6+j%4)+.15,true)
				if red:draw_circle(p,4.*a,Color(hue,a))
				if j%6==1:glimmer(p,26.*a,hue,a)
	if not lethal or t<fracture:return
	# Dust and flecks skim the ground as pieces land, then wink out.
	for j in (22 if small else 56):
		var dt=t-fracture-j%14*.78
		if dt<=0.:continue
		var v0=Vector2.from_angle(j*2.3999+phase)
		var shift=1.-exp(-dt*.078)
		var land=14.+j%17
		var amount=smoothstep(0.,2.,dt)*(1.-smoothstep(land+1.,land+14.,dt))
		if amount<.01:continue
		var x=(axis.x*155.+v0.x*269.)*shift
		var y=fall+v0.y*89.*shift+axis.y*84.*shift
		var height=maxf(0.,(land-dt)*(.42*dt+5.6))
		var dot_at=Vector2(x,y-height)
		if dt>=land:
			draw_circle(Vector2(x,y),5.*amount,Color(.05,.04,.06,amount*.4))
			dot_at.y-=maxf(.0,3.*(dt-land)-.44*pow(dt-land,2.))
		if j%6==1:glimmer(dot_at,26.*amount,WARM,amount)
		else:draw_line(dot_at-v0*6.,dot_at+v0*3.,Color(WARM if j%2==0 else tint,amount),2.7,true)
