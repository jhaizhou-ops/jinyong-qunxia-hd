extends "res://combat/weapon_lines.gd"

func implement():
	var q=t+flight
	match key:
		69:
			for s in [-1.,1.]:
				var u=glide((q-2.+s)/flight)
				var pivot=at+n*s*(202.-129.*roll)
				var tip=start.lerp(pivot,u)
				var a=gate(0.,4.,flight+4.,flight+15.,q-s*1.5)
				var v=d.rotated(s*.49)
				stroke(start.lerp(at,roll),tip-d*94.,tip,18.,BLOOD,a)
				arc(tip,v.length()*77.,v.angle()-s*.61,3.84*s,.86,21.,RED,a)
				dart(tip+v*49.,tip-n*s*104.,13.,PEARL,a)
		70:
			var p=at+Vector2.UP*237.
			var u=glide((t+7.)/9.)
			var end=p.lerp(foot,u)
			dart(p+Vector2.UP*104.,end,47.,AMBER,beat(-8.,0.,4.,12.))
			for i in 3:
				var a=gate(-2.,2.,6.,21.,t-i*3.)
				arc(foot,glide((t-i*3.)/14.)*(329.-i*51.),.0,TAU,.4,23.,GOLD,a)
			shards(foot,Vector2.UP,t,GOLD,18,290.,1.42)
		71:
			# Rotating the wrist changes which end of the pole hits first.
			var p=start.lerp(at,arrive)
			var v=Vector2.from_angle(q*.225*side)
			var a=beat(-flight,-1.,3.,14.)
			for s in [-1.,1.]:
				dart(p,p+v*173.*s,12.,PEARL,a)
				arc(p,171.,v.angle()+(PI if s>0 else 0.),-side*1.82,.94,26.,ICE,a)
		72:
			var p=start.lerp(at,arrive)-Vector2.DOWN*132.*sin(arrive*PI)
			var a=beat(-flight,-4.,0.,5.)
			star(p,d,74.,RED,a)
			for j in 9:
				var v=radial(j,9)
				var root0=at+v*221.*glide((t-j*.46)/11.)
				var alpha=gate(-1.,3.,9.,23.,t-j*.32)
				fin(root0-v*95.,root0,v.orthogonal()*14.,BLOOD,alpha)
				dart(root0-v*115.,root0,12.,RED,alpha)
		73:
			var low=foot+Vector2.UP*33.
			cleave(low,right,237.,-88.,t,31.,IVORY,6.)
			shards(foot,right,t,Color("e8af6c"),17,186.,.66)
		77,78:lash(key==77)
		82:
			for s in [-1.,1.]:
				var v=d.rotated(s*(.14+.96*(1.-glide((t+8.)/8.))))
				var pivot=at-d*103.
				var a=beat(-10.,-4.,3.,11.)
				fin(pivot,pivot+v*283.,v.orthogonal()*17.,MIST,a)
				dart(pivot-d*97.,pivot+v*291.,21.,PEARL,a)
				shards(at,n*s,t,GOLD,9,219.,.4)
		83:music(true)
		87:
			# Trip at the ankle, turn the stick, then snap up beneath the guard.
			var ankle=foot-Vector2(0.,38.)
			sweep(start,ankle-right*249.,ankle+right*125.,q,flight,29.,JADE,7.)
			sweep(ankle+right*125.,at-right*203.,at+Vector2.UP*176.,t,8.,33.,LIME)
			for i in 19:
				var k=t-i%5
				var v=radial(i,19)*Vector2(1.,.45)
				var p=ankle+v*glide(k/13.)*247.+Vector2.UP*207.*sin(PI*clampf(k/25.,0.,1.))
				leaf(p,Vector2.from_angle(i+t*.18),16.,JADE,gate(0.,3.,13.,24.,k))
		88:
			var palette=[GOLD,PEARL,AMBER,Color("a1d7f1"),VIOLET]
			for j in 5:
				var u=glide((q-1.53*j)/flight)
				var k=t-j*.87
				var p=start.lerp(at,u)+radial(j,5)*sin(u*PI)*279.
				p+=radial(j,5)*glide(k/12.)*216.
				var a=gate(-flight,-5.,3.,17.,k)
				arc(p,76.,k*.28,6.06,.67,22.,palette[j],a,j*.69)
				for tooth in 6:
					var v=radial(tooth,6,t*.22)
					fin(p+v*48.,p+v.rotated(.27)*94.,v.orthogonal()*11.,palette[j],a)

func lash(toxic):
	var a=beat(-flight,-4.,4.,14.)
	var p=at if toxic else foot-Vector2(0.,14.)
	var tip=start.lerp(p,arrive)+d*glide(t/10.)*166.
	var prev=start
	for i in 25:
		var u=i/24.
		var kink=sin((u-arrive)*8.)*sin(u*PI)
		var wave=(1.-smoothstep(-flight,3.,t))*kink
		var pt=start.lerp(tip,u)+n*wave*(159. if toxic else 236.)
		var dir=(pt-prev).normalized()
		var c=JADE if toxic else GOLD
		edge(pt,dir.orthogonal()*(13.-u*7.),c,a,u,i>0)
		if i%3==2:fin(pt,pt-dir*24.,dir.orthogonal()*7.,c,a)
		prev=pt
	if toxic:
		for j in 3:
			var k=t-j*1.5
			arc(at+Vector2.UP*(j-1)*54.,182.-glide(k/16.)*128.,k*.23,5.1,.44,14.,JADE,gate(.0,3.,11.,20.,k))
	else:
		for j in (16 if lite else 35):
			var k=t-j%5
			var u=clampf(k/22.,0.,1.)
			var v=Vector2(sin(j*3.79)*1.3,-absf(cos(j*1.48)))
			var pos=foot+v*glide(u)*236.+Vector2.DOWN*189.*u*u
			fin(pos,pos+right*23.,Vector2.UP*6.,GOLD,sin(u*PI))
