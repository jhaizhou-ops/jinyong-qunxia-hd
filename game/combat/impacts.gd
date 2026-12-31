extends RefCounted
## Point contacts, pressure wakes and debris are generated in the coordinates of the strike.
## Only a single time parameter is used so that repeated seeks are deterministic.
const HOT=Color("ffb845")
const WHITE=Color("fff6dd")
const MIST=Color("95eaff")
const DARK=Color("15142a")
const ROSE=Color("ff679d")
var plumes=[]
var leaves=[]


func clear():
	plumes.clear()
	leaves.clear()


func bloom(f,center:Vector2,dt:float,tone:Color,number:int,span:float,drift:Vector2):
	if dt<=0. or dt>39.:return
	for i in number:
		var x=dt-.52*float(i%9)
		if x<=0. or x>32.:continue
		var angle=i*2.39996+sin(i*7.14)*.23
		var v=Vector2.from_angle(angle)
		var u=1.-exp(-.143*x)
		var p=center+v*span*(.42+.58*absf(cos(i*9.23)))*u+drift*u+Vector2(.46*x*sin(i),x*(x*.35-6.7))
		var fade=smoothstep(0.,3.,x)*(1.-smoothstep(12.,32.,x))
		var col=tone.lerp(WHITE,.13+.49*absf(sin(i*7.)))
		var roll=cos(i*8.+x*.2)
		var tip=v.rotated(.58*sin(x*.14+i))
		leaves.append([p,tip,roll,fade,col,span*.088*(.46+.5*absf(sin(i*3.41)))])
		if i%6==0:f.field(0,p,Vector2(34.,21.),tip.angle(),.32*fade,col)

func split(f,k:int,size:float,dt:float,energy:float):
	if dt<0. or dt>=33.:return
	var w=size*(1. if f.primary else .86)
	var u=1.-exp(-dt*.27)
	var life=smoothstep(0.,2.,dt)*(1.-smoothstep(8.,27.,dt))
	var base=f.target_feet
	plumes.append([k,w,dt,base,energy])
	if life<.004:return
	var hot=k==7
	var stone=k==10
	var frost=k==6
	var ink=k==9
	var water=k==8
	var col={6:MIST,7:HOT,8:Color("6adce5"),9:Color("9b78c0"),10:Color("c7ab84"),11:Color("a8dd5f")}[k]
	var dark={6:Color("0f4278"),7:Color("a31c04"),8:Color("095b65"),9:Color("130e21"),10:Color("392f28"),11:Color("163624")}[k]
	if hot:
		var height=(.26+.45*u)*w
		var broad=(.18+.39*u)*w
		# The hot front lifts out of the landing point. Dust rolls sideways at a lower depth.
		var root=base-Vector2(0,height*.66)+Vector2(f.dir.x*dt*1.9,0.)
		f.field(15,root,Vector2(broad,height),f.dir.x*.12,energy*life*.94,Color("ffb039"),Color("b23213"),4)
		f.field(10,root-Vector2(0,height*.54),Vector2(broad,height*.62),0.,life*.65,Color("a06f42"),Color("231e26"),0)
		for j in 3:
			var h=sin(j*4.2+1.3)
			var start=base+Vector2(h*broad*.38,-54.)
			var drift=Vector2(h*.83,-.48)*height*u
			f.ribbon(start,start+drift*.65+Vector2(0.,31.),start+drift,6.,life*.67,HOT)
		return
	var n=8 if f.primary else 3
	for i in n:
		var local=dt-float(i%3)*1.28
		if local<0.:continue
		var g=1.-exp(-local*.24)
		var h=sin(i*13.8+1.2)
		var radial=Vector2(cos(i*2.4),.36*sin(i*2.4))
		var lift=((.24 if hot else .19)+.146*(h+1.))*g+.0063*local
		var p=base+radial*w*(.18+.17*g)*g-Vector2(0.,w*lift)
		var wind=Vector2(f.dir.x*.61,minf(-.18,f.dir.y*.17))*minf(w*.15,local*6.)
		var phase=life*energy*(.49+.32*absf(h))*(1.-smoothstep(13.+i*.4,27.,dt))
		var r=w*(.154+.067*absf(h))*(.52+.48*u+.009*local)
		var front=0 if i%2==0 else 4
		if stone or frost:
			var s=base+radial*w*(.13+.32*g)-Vector2(0.,local*2.1)
			f.field(10,s,Vector2(r*1.63,r*.78),h*.23,phase*.84,col,dark,front)
		else:
			var where=p+wind*.57
			if ink:where=f.dest+radial*w*.26*g+wind-Vector2(0,local*2.)
			f.field(12 if water else 11,where,Vector2(r*1.19,r*1.69),h*.52,phase,col,dark,front)
		if not frost and not stone:
			var v=Vector2(h*.27,-.37-.17*cos(i*3.33))*w*g
			var end=base+v+wind
			f.ribbon(base+radial*23.,end+radial*94.,end+v*.31,7. if hot else 5.,phase*.62,col)
	if dt<6.:
		f.field(0,base-Vector2(0,41),Vector2(.74,.29)*w,0.,energy*life,col,dark,0)

func strike(f):
	if f.age<0. or f.age>24. or f.code in [0,1,36]:return
	if not f.primary and not f.brushwork.focus:return
	var t=f.age
	var axis=f.dir
	var end=f.dest
	var col=f.tint.lerp(WHITE,.28)
	var pull=f.code in [5,6]
	var edge=f.code in [11,13,14,20,24,25,28,29,34,35,37,42,43,45,46,47,48,49,50,51]
	if f.code in [7,10,46,49]:axis=Vector2(f.axis.x*.32,.91).normalized()
	if pull:axis=-axis
	var tail=1.-smoothstep(1.,11.,t)
	var u=1.-exp(-t*.246)
	var size=1. if f.primary else .65
	var v=axis.orthogonal()
	if t<6.:
		var flank=axis.orthogonal()
		var pre=1.-smoothstep(0.,5.8,t)
		var length=(36.+u*99.)*size
		var center=end+axis*length*.24
		f.ribbon(center-axis*length*.66,center,center+axis*length,13.,pre*.88,col)
		for j in [-1.,1.]:
			var n=flank*j
			var peak=center+n*length*.73
			f.ribbon(center-axis*11.,peak,peak+axis*length*.37,7.,pre*.75,WHITE)
	if not edge and not pull and t<10.:
		f.field(9,end+axis*147.*u,Vector2(117.,176.)*size*(.43+u),axis.angle(),tail*.81,col)
	# A transmitted, narrowing shock on the far side, no closed outline.
	for i in (6 if edge else 11):
		var d=t-i%3*.65
		if d<=0.:continue
		var rate=1.-exp(-d*.25)
		var flare=(1.-smoothstep(1.,10.+i%4,d))
		var height=sin(i*7.35+f.seed)*(.33 if edge else .94)
		var n=axis.rotated(height)
		var p=end+n*rate*size*(99.+103.*absf(cos(i*37.1)))
		var tailpos=end.lerp(p,rate*.68)
		f.ribbon(tailpos,tailpos.lerp(p,.45)+v*height*22.,p,(3.+i%3)*size,flare*.71,col)
	if t<10. and not pull:
		var a=end+axis*146.*u*size
		for j in 3:
			var b=v*(42.+j*27.)*u*size
			f.ribbon(a-b-axis*57.,a+axis*37.,a+b-axis*57.,3.+j,tail*.44,col)
	if not f.primary:return
	for i in 4:
		var rad=axis.rotated((i-1.5)*.81)
		var p=f.target_feet+(rad*Vector2(1.,.38))*193.*u
		var amount=.41*smoothstep(.1,4.,t)*(1.-smoothstep(6.,23.,t))
		f.field(10,p-Vector2(0.,t*1.8),Vector2(91.+t*2.6,45.+t),rad.y*.21,amount,Color("c1ac88"),Color("473d32"),0)

func paint(f):
	var g=f.pigment
	for q in leaves:
		var tip=q[1]*q[5]
		var edge=tip.orthogonal()*(.16+.54*absf(q[2]))
		var root=q[0]-tip
		var middle=q[0]+tip*.31
		var end=q[0]+tip
		var a=q[3]
		var c=q[4]
		# A folded petal with a bright lip and a darker reverse side.
		var ridge=middle+tip*.41+edge*.16
		var p0=root.lerp(middle,.74)+edge*.92
		var p1=middle+edge
		var p2=end+edge*.53
		var p3=end-edge*.52
		var p4=middle-edge*.84
		g.draw_colored_polygon([root,p0,p1,p2,ridge,p3,p4],Color(c.darkened(.21),a))
		g.draw_colored_polygon([root,p0,p1,p2,ridge],Color(c,a*.94))
		g.draw_polyline([p1,p2,ridge,p3],Color(WHITE,.68*a),1.24,true)
	for plume in plumes:
		var k=plume[0]
		var w=plume[1]
		var dt=plume[2]
		var foot=plume[3]
		var fade=1.-smoothstep(13.,31.,dt)
		var ice=k==6
		var stone=k==10
		var rock=Color("68462e") if stone else Color("31739d")
		if ice or stone:
			for i in (12 if f.primary else 6):
				var local=dt-(i%5)*.87
				if local<=.1:continue
				var u=1.-exp(-local*.38)
				var v=Vector2.from_angle(i*2.4)
				var normal=v*Vector2(1.,.32)
				var p=foot+normal*w*.13
				var end=foot+normal*w*(.13+.4*u)
				g.draw_line(p,p.lerp(end,.54)+v.orthogonal()*5.,Color(DARK,fade*.82),4.,true)
				g.draw_line(p.lerp(end,.54)+v.orthogonal()*5.,end,Color(rock,fade*.81),2.,true)
				if not ice:continue
				var axis=Vector2(.34*normal.x+sin(i*5.926)*.67,-1.).normalized()
				var length=w*(.17+.53*absf(cos(i*17.1)))*u*(1.-smoothstep(11.+i*.42,29.,local))
				if length<1.:continue
				var root=p+normal*w*.21*u
				var tip=root+axis*length
				var side=axis.orthogonal()*w*(.019+i%4*.008)*u*fade
				if side.length()<.25:continue
				var core=root.lerp(tip,.23+.24*absf(sin(i*1.67)))
				g.draw_colored_polygon([root,core+side,tip,core-side],Color("326ba9")*Color(1,1,1,fade*.83))
				g.draw_colored_polygon([root,core-side,tip],Color("72d9fb")*Color(1,1,1,fade*.72))
				g.draw_line(core-side,tip,Color(WHITE,.92*fade),2.6,true)
				g.draw_line(core+side,tip,Color(MIST,.74*fade),1.3,true)
		for j in (37 if f.primary else 11):
			var t=dt-j%7*.38
			if t<0.:continue
			var u=1.-exp(-.167*t)
			var n=Vector2.from_angle(j*2.3996+f.seed)
			var p=foot+n*w*(.14+.4*u)*Vector2(1.,.46)+f.dir*41.*u
			var lift=t*(.038+.04*absf(sin(j*7.1)))-.0037*t*t
			if lift<0.:continue
			p.y-=lift*w
			var a=fade*(1.-smoothstep(.0,1.,maxf(0.,t-13.)*.15))
			if a<.02:continue
			if ice or stone:
				var v=Vector2.from_angle(n.angle()+t*.17)*(3.+j%6*1.95)*w*.0028
				var edge=v.orthogonal()*.56
				g.draw_colored_polygon([p-v,p+edge,p+v*.9,p-edge],Color(rock,a))
				g.draw_colored_polygon([p-v,p+edge,p+v*.4],Color(WHITE if ice else Color("d4a06e"),.87*a))
			else:
				var col=WHITE if k in [7,8] else (DARK if k==9 else Color("a0d859"))
				g.draw_line(p,p+n*4.,Color(col,a),1.1+j%4,true)

