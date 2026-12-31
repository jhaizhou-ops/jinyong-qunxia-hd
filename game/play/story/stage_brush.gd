extends RefCounted
## Camera-scaled details. Time is local to the gesture and does not consume RNG.
const HONEY=Color("ffcf74")
const JADE=Color("9ef4df")
const FOAM=Color("ddeff0")

static func glint(layer,pt,r,color,a):
	if a<=.01:return
	for j in [4.,2.,1.]:
		layer.draw_circle(pt,r*j,Color(color,a*.71/(j*j)),true,-1.,true)

static func paint(layer,s):
	var p=s.p
	var t=s.phase
	var r=s.unit
	var a=s.hit
	var from=s.point
	match s.kind:
		"transfer","spirit","light":
			var flow=s.kind=="transfer"
			var source=from+Vector2(0,.03*r)
			var active=s.strength
			for i in 35:
				var g=fposmod(.68*t+i*.618,1.)
				var side=-1. if i%2 else 1.
				var x=sin(g*3.7+i*13.8+t*2.3)
				var width=.38 if s.kind=="spirit" else .71
				var delta=Vector2(width*x*(1.-g*.64),.25-1.24*g)
				if flow:
					delta=Vector2(.67-1.43*g,.16*g+side*.32*sin(PI*g+i*.27))
				elif s.kind=="light":
					delta=Vector2((1.19-.78*g)*x,1.15-2.7*g)
				var tint=JADE if (i%3==0 or (flow and t<.4)) else HONEY
				glint(layer,source+delta*r,(.006+.008*absf(x))*r,tint,active*sin(g*PI))
		"palm","splash":
			var palm=s.kind=="palm"
			var center=s.fighter.home
			layer.draw_set_transform(center,0.,Vector2(1.,.28))
			for i in 5:
				layer.draw_circle(Vector2.ZERO,r*(.62-.08*i),Color(.03,.075,.08,.12*s.fighter.modulate.a),true,-1.,true)
			layer.draw_set_transform(Vector2.ZERO)
			for i in 34:
				var g=fposmod(i*.618+.07,1.)
				var f=(p-(.42 if palm else .11)-.116*g)/(.43 if palm else .65)
				if f<0. or f>1.:continue
				var v=sin(3.7*i)
				var rise=(1.7+2.3*g)
				var offs=Vector2(v*(.44+f)*1.17,-rise*f*(1.-f)+.25*g)
				var speed=Vector2(v,rise*(2.*f-1.))
				if palm:
					offs=Vector2(signf(s.dest.x-s.source.x)*(.68+f*2.34),v*(.12+f*.49))
					speed=Vector2(signf(s.dest.x-s.source.x)*3.2,v)
				var pos=(s.source if palm else from)+offs*r
				var tint=HONEY if palm else FOAM
				layer.draw_line(pos,pos-speed*r*.026,Color(tint,.85*sin(PI*f)),r*(.008+.013*g),true)
		"dig","soil":
			debris(layer,s,from,Color("aa744a"))
		"draw":
			if s.released:debris(layer,s,s.point+Vector2.DOWN*r*.43,Color("aba18c"))
		"meal":
			for i in 14:
				var g=fposmod(t*1.94+i*.618,1.)
				var pt=from+Vector2((i%2-.5)*.39+.13*sin(g*3.+i),-.77*g)*r
				glint(layer,pt,r*.009,HONEY,sin(PI*g)*s.strength*.77)

static func debris(layer,s,origin,tint):
	for i in 15:
		var v=sin(i*7.1)
		var g=fposmod(i*.618+.013,1.)
		var t=(s.p-(.49 if s.kind=="draw" else .4)-.08*g)/(.34+.18*g)
		if t<=0. or t>=1.:continue
		var at=origin+Vector2(v*(.09+.8*t),-(1.16+1.34*g)*t*(1.-t)+.11*v)*s.unit
		var r=s.unit*(.012+.024*g)
		layer.draw_colored_polygon([at-Vector2(r,0),at+Vector2(0,r*.6),at+Vector2(r,-r)],Color(tint,sin(t*PI)))
