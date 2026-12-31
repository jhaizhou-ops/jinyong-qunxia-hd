extends "res://combat/implements.gd"
# Additional paths unique to Dragon. The same number in DOS may be a
# completely different style. Selection is always via the logical magic ID.
func dragon_hand():
	var q=t+flight
	match key:
		202: # Free wandering. Two air currents overtake the palm and lift away.
			for i in 3:
				var u=clampf((q-i*2.)/flight,0.,1.)
				var a=beat(-flight,-5.,5.,19.)
				var p=start.lerp(at,u)+n*(i-1)*94.*sin(u*PI)+d*roll*192.
				var k=(i-1)*44.
				for s in [-1.,1.]:
					var v=Vector2(side*s,sin(t*.51+i)*.61).normalized()
					var b=p+v*112.+Vector2.UP*(51.+k)
					stroke(p-d*68.,b-d*64.,b,13.,PEARL,a)
				light(p,MIST,a*.78)
		203:
			for i in 5:
				var v=radial(i,5,-1.57)
				var root0=at+v*204.
				var p=sweep(start,start.lerp(root0,.54)+v*133.,root0,q-i*1.16,flight*.79,13.,LIME)
				var a=gate(-4.,0.,7.,16.,t-i)
				var hook=p.lerp(at,glide((t+3.-i)/11.))
				stroke(root0,root0-v.rotated(.85)*126.,hook,18.,LIME,a)
				fin(hook+v*41.,hook,v.orthogonal()*14.,JADE_DARK,a)
				star(hook,v,31.,VIOLET,a)
		206:
			# Throw the two families of strands at different speeds, then cinch.
			var u=arrive
			var p=start.lerp(at,u)
			var a=beat(-flight,-3.,6.,22.)
			var r=clampf(sin(PI*.76*u),0.,1.)*(267.-115.*roll)
			for j in range(-3,4):
				for k in [-1.,1.]:
					var v=Vector2(k,.84).normalized()
					var pos=p+v.orthogonal()*j*r*.28
					var w=r*(1.-.037*j*j)
					stroke(pos-v*w,pos-d*94.*(1.-roll),pos+v*w,7.,IVORY if k>0 else JADE,a,8)
			for j in 4:
				var v=radial(j,4,.76)
				dart(p+v*r,p+v*r*1.83,11.,GOLD,a)
		207:
			for i in 4:
				var a=gate(.0,4.,flight+3.,flight+16.,q-i*1.7)
				var u=clampf((q-i*1.7)/flight,0.,1.)
				var p=start.lerp(at,u)+Vector2.DOWN*32.*i
				var r=171.-roll*107.
				stroke(p-d*r,p+n*r*cos(t*.19+i),p+d*r,21.-i*3.,MIST,a)
				stroke(p+d*r,p-n*r*cos(t*.19+i),p-d*r,8.,JADE,a*.81)
		209:
			# A sand-coloured lower shelf, a cold leading edge and a falling cornice.
			for j in 4:
				var u=glide((q-j*2.)/flight)
				var p=start.lerp(at,u)+Vector2.DOWN*(j-1.)*43.
				var a=beat(-flight,-2.,7.,19.)
				var tip=p+d*(159.+roll*134.)
				stroke(p-d*176.,p+Vector2.UP*154.,tip,32.,IVORY if j>1 else MIST,a)
				if j==0:shards(at,d,t,PEARL,23,279.,1.13)
		210:
			for i in 6:
				var v=radial(i*5,6,.17)
				var p=at+v*(96.+i%2*78.)
				var c=[ROSE,IVORY,VIOLET][i%3]
				sweep(start,p+v.orthogonal()*183.,p,q-i*.95,flight,16.,c)
				blossom(p,54.+i%3*15.,t+2.-i*1.35,c,5)
		212:
			# Sword-palm: broad strokes first; a rain of detached petals follows.
			for i in 5:
				var k=i-2.
				var p=at+n*k*67.
				var v=d.rotated(-.26*k)
				sweep(start,p+v.orthogonal()*k*98.,p+v*144.,q-i,flight+4.,22.,ROSE if i%2 else IVORY)
			for i in (16 if lite else 35):
				var k=t+7.-i%11
				var v=Vector2.from_angle(i*2.39996)
				var p=at+v*glide(k/15.)*(128.+i%7*25.)+Vector2.DOWN*maxf(0.,k*k*.27)
				leaf(p,v.rotated(t*.12),10.+i%4*3.,ROSE if i%3 else IVORY,gate(0.,3.,16.,25.,k))
		214:
			# Five hooked branches lock together, then fracture outwards.
			for i in 5:
				var v=radial(i,5)
				var pivot=at+v*141.
				var grip=pivot+v.orthogonal()*103.
				var a=beat(-12.,-2.,7.,18.)
				var retreat=glide((t-5.)/13.)
				var p=grip.lerp(at,arrive*.74)+v*retreat*174.
				stroke(pivot+v*113.,grip,p,23.,ICE,a)
				blossom(pivot,41.,t+4.-i,PEARL,5)
				shards(pivot,v,t-5.,ROSE,6,137.,.71)
		218:
			# The pebble takes the direct line; air cones stay where it passed.
			var u=pow(arrive,1.8)
			var p=start.lerp(at,u)+d*glide(t/6.)*224.
			var a=beat(-flight,-4.,1.,8.)
			star(start,d,74.,IVORY,beat(-flight-6.,-flight,-flight+2.,0.))
			dart(start.lerp(p,smoothstep(.0,7.,t)),p,19.,JADE,a)
			fin(p-d*28.,p+d*13.,n*15.,INK,a,.66)
			star(p,d,62.,PEARL,a)
			for j in 3:
				var m=t+flight*(1.-sqrt(.24+j*.31))
				arc(start.lerp(at,.24+j*.31),glide(m/10.)*93.,0.,TAU,.32,11.,MIST,gate(.0,1.,4.,10.,m),n.angle())
			shards(at,d,t,IVORY,19,335.,.27)
			light(p,JADE,a)
		220:talon(true)
		222:
			var p=start.lerp(at,arrive)
			for i in 5:
				var x=(i-2.)*41.
				var h=[98.,165.,194.,173.,133.][i]
				var a=beat(-flight,-3.,2.,13.)
				var base=p+Vector2(side*x,29.-absf(x)*.32)
				var tip=base+Vector2(-side*x*.22,-h*glide(q/8.))
				stroke(base,tip+right*17.,tip,31.,GOLD,a)
			arc(p,136.,-.36,3.86,.78,26.,AMBER,beat(-9.,.0,3.,12.))
			shards(at,d,t,GOLD,19,323.,.74)
		224:
			# The peak descends from above, in contrast to the horizontal Vajra palm.
			for i in 4:
				var k=t+11.-i*1.78
				var p=at+Vector2.DOWN*(glide(k/11.)*346.-267.+i*25.)
				var a=gate(.0,2.,13.,22.,k)
				peak(p,(147.+i*64.)*glide(k/5.),IVORY,a)
				arc(p,133.+i*55.,.0,TAU,.39,14.,GOLD,a)
			shards(foot,Vector2.UP,t,GOLD,24,338.,1.27)
		296:
			# Luohan: crossed forearms, then binding rings driven into the ground.
			var a=beat(-flight-8.,-flight+1.,2.,13.)
			for i in 12:
				var v=radial(i,12,.25)
				dart(root+v*97.,root+v*225.,11.,IVORY,a)
			arc(root,142.,0.,TAU,1.,14.,GOLD,a*.78)
			for sign0 in [-1.,1.]:
				var p=at+Vector2(113.*sign0,-135.)
				var v=Vector2(-sign0,.88)
				sweep(start,p-v*139.,p+v*235.,q,flight+3.,36.,GOLD)
			for i in 3:
				var k=t-i*2.
				var p=at+Vector2.DOWN*(glide((k+4.)/15.)*273.-143.+i*36.)
				arc(p,228.-glide(k/13.)*104.,k*.16,6.24,.36,20.,IVORY,gate(-3.,1.,8.,21.,k))
			shards(foot,Vector2.UP,t-5.,GOLD,13,168.,1.4)
			light(at,GOLD,leave)
