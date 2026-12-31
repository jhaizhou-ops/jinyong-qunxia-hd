extends "res://combat/dragon/curios.gd"

func inner_form():
	var q=t+flight
	match key:
		289:
			# Violet morning light spills down the slopes, then eddies uphill.
			for j in 8:
				var a=beat(-flight,-4.,2.,19.)
				var k=j-3.5
				var offset=Vector2(62.*k,-196.+43.*absf(k))
				var u=smoothstep(-flight,2.,t-j*.41)
				var p=root.lerp(at,u)+offset
				var c=ROSE if j in [0,7] else VIOLET
				stroke(p-d*164.,p+Vector2.UP*112.,p+d*203.,24.,c,a*.52)
				var v=Vector2(k*.23,-1.).normalized()
				dart(at+offset,at+offset+v*glide(q/9.)*213.,11.,c,a*.72)
			var sun=at-Vector2(0.,163.+101.*glide(q/18.))
			arc(sun,78.,PI*.95,PI,.97,16.,ROSE,beat(-13.,-5.,4.,16.))
			light(sun,VIOLET,beat(-13.,-3.,5.,18.))
		290:
			# Close a trio of tilted channels into one golden centre.
			var p=root.lerp(at,smoothstep(-flight,0.,t))
			var r=128.+107.*sin(PI*arrive)-94.*roll
			for j in 3:
				var a=gate(-flight,-3.,4.,12.,t-j)
				arc(p,r,q*.21-j*2.1,5.31,.42,17.,GOLD,a,j*PI/3.)
			shards(at,d,t-4.,IVORY,18,251.,PI)
		291:
			for j in 7:
				var pos=foot+right*(j-3.)*58.
				var k=t+7.-absf(j-3.)*2.
				var tip=pos-Vector2(0.,(459.-absf(j-3.)*73.)*glide(k/13.))
				var a=gate(-1.,2.,8.,22.,k)
				for s in [-1.,1.]:
					stroke(pos+right*s*18.,pos.lerp(tip,.56)+right*79.*sin(q*.21+s+j),tip,26.,RED if s>0. else AMBER,a)
				shards(pos,Vector2.UP,k,GOLD,5,359.,.48,j)
		294:
			# Returning breath. Ribs of light close, then a pulse rises through them.
			for i in 6:
				var k=t+8.-i*1.73
				var p=foot+Vector2.UP*(i*54.+42.)
				var a=gate(0.,3.,9.,21.,k)
				for s in [-1.,1.]:
					var start0=p+right*s*(211.-glide(k/16.)*132.)
					stroke(start0,p+Vector2.UP*107.,p,15.,IVORY,a)
			var end=foot+Vector2.UP*glide((t+4.)/18.)*477.
			dart(foot,end,45.,PEARL,leave)
			star(end,Vector2.UP,86.,GOLD,leave)
			light(end,IVORY,leave)
		298:
			# Mirror folds overlap only for a moment; no concrete weapon silhouette.
			for i in 4:
				var u=clampf((q-1.83*i)/flight,0.,1.)
				var p=root.lerp(at,u)
				for s in [-1.,1.]:
					var tilt=.62*s*cos(PI*u)
					var v=d.rotated(tilt)
					var a=gate(.0,3.,flight,flight+12.,q-i*1.83)
					var tip=p+n*s*132.*sin(u*PI)
					stroke(tip-v*157.,tip+d*87.,tip+v*164.,13.,MIST,a)
					arc(tip,69.+i*28.,i+u*TAU,2.19,.66,8.,PEARL,a,tilt)
		300:
			var a=beat(-flight,-2.,8.,21.)
			var u=smoothstep(-flight,3.,t)
			var p=root.lerp(at,u)
			for i in 2:
				var v=Vector2.from_angle(u*3.14+i*PI)
				var end=p+v*(102.+71.*sin(PI*u))
				stroke(root-v*147.,p-v.orthogonal()*174.,end,23.,IVORY if i else JADE,a)
				star(end,v,63.,JADE,a)
			var up=foot+Vector2.UP*437.*roll
			dart(foot,up,24.,JADE,leave)
			light(p,JADE,a)
		301:
			# Eight outer vectors fold inward, then six vertical currents lift.
			for j in 8:
				var v=radial(j,8,.31)*Vector2(1.,.48)
				var k=t+13.-j*.67
				var u=glide(k/16.)
				var p=foot+v*(401.-u*276.)
				dart(foot+v*413.,p,24.,JADE,gate(0.,4.,14.,26.,k))
				star(p,d,56.,GOLD,gate(6.,9.,17.,26.,k))
			for j in 6:
				var v=radial(j,6)
				var k=t-j*.82
				var p=foot+Vector2(v.x*193.,v.y*82.)
				sweep(p,p+right*123.+Vector2.UP*191.,p+Vector2.UP*469.,k+3.,15.,22.,MIST,12.)
		304:
			for j in 4:
				var a=beat(-18.,-7.,9.,23.)
				var u=smoothstep(-16.,12.,t)
				var r=314.-u*223.
				var p=at+radial(j,4,-u*5.)*r
				arc(at,r,j*PI*.5-u*5.,1.39,.78,21.,INDIGO if j%2 else BLOOD,a,-.56)
				var tip=p.lerp(root,glide((t+1.-j)/14.))
				stroke(p,p.lerp(tip,.42)+n*(j-1.5)*106.,tip,14.,VIOLET,a)
				star(tip,d,56.,ROSE,a)
		310:
			for j in 5:
				var k=t+16.-absf(2.-j)*2.71
				var v=Vector2(side*(j-2.)*.23,-1.).normalized()
				var p=foot+right*(j-2.)*86.
				var top=p+v*(491.-absf(2.-j)*74.)*glide(k/12.)
				var a=gate(0.,7.,18.,33.,k)
				peak(p,top.distance_to(p)*.74,MIST,a*.74)
				fin(p,top,v.orthogonal()*23.,JADE_DARK,a*.85)
				dart(p,top,16.,MIST,a)
				shards(top,Vector2.UP,k-12.,MIST,6,116.,1.19)
			cleave(at,Vector2.DOWN,275.,31.*side,t+1.,38.,PEARL)
