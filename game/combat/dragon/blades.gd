extends "res://combat/dragon/hands.gd"

func lightning(a,b,q):
	var intensity=gate(-2.,1.,3.,11.,q)
	var prior=a
	var cross_axis=(b-a).normalized().orthogonal()
	for j in 12:
		var u=(j+1.)/12.
		var tip=a.lerp(b,u)+cross_axis*sin(j*14.59+floor(q*.42))*sin(u*PI)*49.
		dart(prior,tip,20.-u*9.,MIST,intensity)
		if j%3==1:
			var twig=tip+cross_axis*85.*sin(j*2.71)
			stroke(tip,twig,twig+Vector2.DOWN*58.,7.,INDIGO,intensity)
		prior=tip

func dragon_sword():
	var q=t+flight
	match key:
		228:
			var v=start.lerp(at,pow(arrive,1.86))
			lightning(start,v,t+6.)
			lightning(at+Vector2(-side*77.,-391.),at,t+.4)
			lightning(at+Vector2(side*221.,-337.),at,t-3.)
			shards(at,d,t,MIST,16,313.,1.82)
			light(at,MIST,beat(-3.,0.,3.,9.))
		229:
			# One point splitting three ways only in the last third.
			var fork=start.lerp(at,.58)
			sweep(start,start.lerp(fork,.5),fork,q,flight*.64,27.,PEARL)
			for j in 3:
				var v=d.rotated((j-1)*.69)
				var p=at+n*(j-1)*91.
				sweep(fork,p,p+v*196.,q-flight*.58-j*.83,flight*.54,25.,ICE,9.)
				star(p,v,63.,PEARL,gate(-2.,1.,4.,12.,t-j))
		232:
			# Thirteen unaligned cuts appear within moving banks of mist.
			for i in 13:
				var a=i*2.4
				var v=Vector2.from_angle(a)
				var k=t+12.-i*1.65
				var p=at+v*119.+Vector2.DOWN*43.*sin(i*1.78)
				sweep(p-v*172.,p+n*sin(i)*158.,p+v*194.,k+3.,7.,16.,MIST if i%3 else PEARL,6.)
				for j in 3:
					var pos=p+v*29.*j+Vector2.UP*glide(k/13.)*106.
					dart(pos-d*92.,pos+d*133.,63.,MIST,gate(0.,4.,6.,16.,k)*.126)
		233:
			# All five mountain swords close from above in sequence.
			for j in 5:
				var v=Vector2.from_angle(-1.57+(j-2.)*.51)
				var k=t-(2-absf(j-2.))*1.97
				var p=at+v*351.
				var tip=p.lerp(at,glide((k+8.)/10.))
				var a=gate(-15.,-8.,2.,11.,k)
				fin(tip+v*201.,tip,v.orthogonal()*26.,GOLD,a)
				dart(tip+v*234.,tip-v*39.,27.,IVORY,a)
				shards(at,-v,k,GOLD,6,199.,.8)
			light(at,GOLD,leave)
		236:
			var u=clampf(q/flight,0.,1.)
			var a=beat(-flight,-2.,4.,19.)
			for j in 3:
				var last=start
				for i in 31:
					var x=u*i/30.
					var p=start.lerp(at,x)+n*sin(PI*x)*sin(TAU*x+t*.16+j*.71)*152.
					var w=sin(PI*i/31.)*(16.-4.*j)
					edge(p,(p-last).normalized().orthogonal()*w,MIST if j else PEARL,a,i/30.,i>0)
					last=p
				arc(at,147.+j*43.,t*.16+j*2.,3.75,.62,13.,PEARL,leave*.71,.49*side)
		241:
			# Two severe strokes. The back cut catches the tip of the first.
			var v=Vector2(side*.33,1.).normalized()
			cleave(at,v,326.,43.,t+3.,47.,INDIGO)
			cleave(at,v.rotated(-1.37*side),283.,-121.,t-2.,36.,PEARL)
			light(at,INDIGO,leave)
		243:
			var prev=Vector2.ZERO
			for i in 7:
				var k=t-i*1.32
				var a=gate(-19.,-8.,8.,22.,k)
				var u=smoothstep(-17.,4.,k)
				var v=radial(i,7,.44+u*2.8)
				var p=at.lerp(root,.54*sin(u*PI))+v*Vector2(254.,187.)*(1.-glide((k-2.)/14.))
				if i:dart(prev,p,9.,INDIGO,a)
				star(p,v,75.,MIST,a)
				prev=p
			sweep(at,root-Vector2.DOWN*291.,root,t+17.,12.,17.,INDIGO)
			sweep(root,at+Vector2.DOWN*177.,at+d*147.,t+6.,9.,29.,MIST)

func dragon_saber():
	var q=t+flight
	match key:
		250:
			# Repeated chops. Small wood splinters track the direction of the blow.
			for i in 6:
				var k=t+7.-i*2.48
				var v=Vector2(side*(.41 if i%2 else -.47),1.).normalized()
				var p=at+right*(i-3.)*38.
				sweep(p-v*198.,p+right*71.,p+v*209.,k+4.,7.,28.,AMBER,5.)
				for j in 3:
					var dir=Vector2.from_angle(-.45-2.24*fract01(i*3.61+j*.312))
					var end=p+dir*glide(k/13.)*(182.+j*34.)+Vector2.DOWN*maxf(0.,k*k*.49)
					fin(end-dir*39.,end,dir.orthogonal()*6.,IVORY,gate(.0,2.,8.,15.,k))
		251:
			for j in 6:
				var v=radial(j,6)
				var k=t+12.-j*2.1
				var p=at+v*glide(k/11.)*247.
				sweep(start,at+v.orthogonal()*185.,p,k,11.,21.,MIST)
				dart(p,p.lerp(at,glide((k-8.)/8.)),26.,ICE,gate(6.,10.,14.,22.,k))
		252:
			var p=at-d*82.
			for j in [-1.,1.]:
				var v=Vector2(j,-.44)
				stroke(p+v*219.,p+v*124.+Vector2.DOWN*87.,p,25.,VIOLET,beat(-11.,-3.,2.,13.))
				star(p+v*61.,v,62.,RED,beat(-8.,-2.,1.,7.))
			cleave(at,Vector2.DOWN,291.,129.*side,t,56.,VIOLET)
		253:
			# A forward ridge-line rising cut, heel turn, chopping return.
			var ridge=at+Vector2(-side*79.,-204.)
			var tip=sweep(start,at-d*166.,ridge,q,flight*.83,34.,IVORY,11.)
			star(tip,d,59.,GOLD,beat(-flight,-6.,-2.,3.))
			cleave(at,Vector2(side*.79,1.).normalized(),284.,-114.,t,59.,GOLD,14.)
			var end=foot+right*169.
			sweep(ridge+right*55.,at+right*157.,end,t+4.,11.,27.,AMBER,12.)
			light(at,AMBER,leave)
			shards(foot,right,t+1.,IVORY,14,254.,.45)
		254:
			for s in [-1.,1.]:
				var c=GOLD if s>0. else JADE
				var p=at+n*s*138.
				sweep(start,start.lerp(p,.64)+n*s*224.,p,q,flight,31.,c)
				sweep(p,p+d*226.,at-n*s*104.,t+1.,9.,32.,c)
				dart(p,at-n*s*176.,14.,IVORY,leave)
		256:
			for i in 3:
				var v=radial(i,3,-1.57)
				var k=t-i*2.
				var p=at+v*246.
				var b=at+v.rotated(TAU/3.)*246.
				sweep(start,p-d*137.,p,q-i*1.42,flight,17.,GOLD)
				sweep(p,p.lerp(b,.5)+v.rotated(PI/3.)*129.,b,k+2.,7.,28.,AMBER,13.)
				star(p,v,56.,IVORY,gate(-4.,2.,7.,21.,k))
		257:
			# Stop the edge and return along the spine. Open a lotus at ground level.
			var point=at-d*81.
			sweep(start,at-n*172.,point,q,flight,37.,GOLD,10.)
			sweep(point,point+n*185.,start,t+1.,12.,16.,IVORY,10.)
			for j in 9:
				var k=j-4.
				var v=Vector2.from_angle(-PI*.5+k*.274)
				var tip=foot+v*glide((t+4.-absf(k))/13.)*(367.-absf(k)*17.)
				for s in [-1.,1.]:stroke(foot,foot.lerp(tip,.59)+v.orthogonal()*s*56.,tip,14.,GOLD,leave)
			light(at,GOLD,leave)
		258:
			for j in [-1.,1.]:
				var p=at+right*j*276.
				var k=t-2.*j
				sweep(p+Vector2.UP*207.,at+right*j*181.,at-d*103.,k+9.,11.,39.,BLOOD)
				dart(p,at-right*j*207.,17.,RED,gate(-1.,1.,4.,12.,k))
			shards(at,d,t,RED,19,291.,1.64)
		259:
			for j in 5:
				var index=(j*3)%5-2.
				var v=Vector2(side,.78+index*.32).normalized()
				var p=at+Vector2.DOWN*index*57.
				var k=t+7.-j*3.
				sweep(p-v*269.,p+n*79.,p+v*228.,k+5.,9.,36.,AMBER,6.)
				shards(p,v,k,GOLD,6,183.,.36)
		261:
			var p=at+Vector2.UP*188.
			var a=beat(-16.,-5.,4.,17.)
			arc(p,85.*glide(q/8.),.22,6.18,1.,24.,AMBER,a)
			for s in [-1.,1.]:
				for i in 7:
					var v=Vector2(s*(213.-i*17.),-175.+i*39.)
					var end=p+v*glide((q-i*.78)/8.)
					stroke(p,p+right*s*92.+Vector2.UP*116.,end,17.,GOLD,a)
			cleave(at,Vector2(side*.81,.65).normalized(),261.,141.,t,35.,AMBER)
		262:
			# A second counter-cut follows the first and closes over the same centre.
			for j in [0,1]:
				var v=right*(1.-2.*j)
				var c=ROSE if j else MIST
				var k=t-j*5.
				var p=at+v*182.
				sweep(start,start.lerp(p,.31)-n*246.,p,q-j*3.,flight,17.,c)
				cleave(at,v.rotated(.76-1.52*j),271.,133.,k,32.,c)
		264:
			for j in 3:
				var a=gate(-12.,-4.,3.,17.,t-j*2.)
				var p=start.lerp(at,glide((q-2.*j)/flight))
				arc(p,106.+j*32.,-t*.126+j*2.,4.36,.79,20.,MIST if j else IVORY,a,-.68*side)
			cleave(at,d.rotated(.86*side),234.,-114.,t-4.,29.,PEARL)
		265:
			var v=Vector2(side*.61,-1.).normalized()
			cleave(at,v,252.,-139.,t+2.,38.,AMBER)
			for j in 11:
				var base=foot+right*33.*(j-5.)
				var h=157.+173.*absf(sin(j*1.88))
				var k=t-absf(5.-j)*1.17
				sweep(base,base+right*71.-Vector2.DOWN*h*.45,base+Vector2.UP*h,k+2.,12.,26.,RED)
				shards(base,Vector2.UP,k,AMBER,4,274.,.38,j)
