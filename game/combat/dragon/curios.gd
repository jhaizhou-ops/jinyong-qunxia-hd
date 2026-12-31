extends "res://combat/dragon/blades.gd"

func lance(red):
	# A red-tasseled spear changes line on withdrawal. The central spear
	# stays level, dropping the back end only as the point accelerates.
	var u=pow(arrive,1.92)
	var v=(at-start).normalized()
	var across=v.orthogonal()
	var a=beat(-flight,-flight*.52,4.,13.)
	var bend=sin(PI*u)*sin(u*7.)*93. if red else 0.
	var tip=start.lerp(at,u)+across*bend+v*glide(t/7.)*(187. if red else 262.)
	var direction=(v+across*cos(u*7.)*.41*(1.-roll)).normalized() if red else v
	var width=direction.orthogonal()
	var butt=tip-direction*minf(338.,tip.distance_to(start))
	stroke(start,start.lerp(tip,.52)+across*bend*.78,tip,16. if red else 11.,GOLD if red else MIST,a*.87)
	var socket=tip-direction*83.
	fin(butt,tip,width*12.,Color("bc7f54") if red else JADE_DARK,a,.73)
	fin(socket,tip,width*18.,IVORY if red else PEARL,a,.25)
	dart(socket-direction*73.,tip,18.,PEARL,a)
	if red:
		for j in 8:
			var w=(j-3.5)*11.
			var tail=socket-direction*(81.+j*7.)+width*(w+29.*sin(t*.27+j))
			stroke(socket,tail+width*w,tail,13.,BLOOD,a,9)
		var reverse=at+d*201.
		sweep(reverse,at+n*179.,at-d*132.,t-3.,8.,27.,AMBER)
		shards(at,-d,t-6.,RED,13,234.,.6)
	else:
		dart(start,tip,16.,MIST,a)
		for j in 3:
			var q=t+5.-j*2.
			arc(at+d*(j-1)*105.,glide(q/9.)*96.,-.5,6.24,.34,13.,MIST,gate(-1.,1.,6.,14.,q),n.angle())
		shards(at,d,t,IVORY,17,315.,.19)
	light(tip,AMBER if red else MIST,a*.88)

func bells():
	# A travelling slack wave, followed by a taut line and the bell's rebound.
	var r=glide(t/11.)
	var a=beat(-flight,-flight*.48,10.,20.)
	var p=start.lerp(at,arrive)+Vector2.UP*127.*sin(arrive*PI)
	p+=d*sin(PI*r)*92.-n*103.*r
	var rewind=smoothstep(5.,21.,t)
	p=p.lerp(start,rewind)
	var length=p.distance_to(start)
	var slack=minf(86.,length*.31)*(1.-arrive)+minf(length*.22,67.)*r
	var prior=start
	for j in 32:
		var u=j/31.
		var y=slack*lerpf(sin(u*TAU*1.23-arrive*4.),-.84,r)
		var pos=start.lerp(p,u)+n*sin(PI*u)*y
		edge(pos,(pos-prior).normalized().orthogonal()*12.,PEARL,a,u,j>0)
		prior=pos
	var axis=d.rotated(sin(t*.4)*.36)
	var flank=axis.orthogonal()
	var base=p+axis*32.
	triangle(p-axis*27.,base+flank*34.,base-flank*34.,GOLD,a)
	fin(p-axis*13.,base,flank*38.,GOLD,a,.76)
	arc(p,26.,PI,PI,.97,12.,IVORY,a,axis.angle()-PI*.5)
	dart(base-flank*38.,base+flank*38.,11.,IVORY,a)
	star(base+axis*11.,axis,28.,GOLD,a)
	for j in 3:
		var q=t-j*3.15
		var u=glide(q/15.)
		arc(at,u*244.,-.27,5.94,.83,12.,GOLD,gate(0.,3.,6.,16.,q))
	light(p,GOLD,a)

func mink():
	var q=t+flight
	var u=clampf(q/flight,0.,1.)
	var a=beat(-flight,-flight+2.,3.,11.)
	var center=start.lerp(at,u)+Vector2.UP*sin(u*PI)*148.+d*glide(t/9.)*157.
	var v=(at-start+Vector2.UP*441.*cos(u*PI)).normalized()
	v=v.lerp(d,glide(t/6.)).normalized()
	var down=v.orthogonal()*side
	var leap=sin(q*.57)
	var old=center-v*124.
	# The white tail flexes separately from the back and the feet tuck in.
	for j in 12:
		var z=j/11.
		var x=lerpf(-124.,63.,z)
		var p=center+v*x-down*(sin(PI*z)*14.+sin(9.*z-t*.47)*27.*pow(1.-z,2.))
		var width=6.+15.*sin(PI*z)+5.*cos(z*15.)
		fin(old-v*13.,p+v*14.,down*width,PEARL,a)
		old=p
	var head=center+v*57.-down*4.
	fin(head-v*23.,head+v*28.,down*19.,PEARL,a)
	triangle(head-v*15.,head-v*23.-down*24.,head+v*3.-down*8.,IVORY,a)
	var eye=head+v*7.-down*6.
	triangle(eye-v*4.,eye+down*4.,eye+v*4.,INK,a)
	for j in [-1.,1.]:
		var foot0=center+v*j*28.
		var paw=foot0+down*24.+v*(22.+leap*19.)*j
		fin(foot0,paw,down*7.,IVORY,a)
	var end=center-v*103.
	stroke(start,start.lerp(end,.52)+Vector2.UP*72.,end,12.,MIST,a*.83)
	shards(end,-v,t+flight-2.,JADE,7,113.,.56)
	light(center,JADE,a)
	shards(at,d,t,JADE,12,167.,1.02)

func implement_dragon():
	var q=t+flight
	match key:
		268,270:lance(key==268)
		274:
			var v=Vector2(side,.81).normalized()
			for j in 4:
				var p=at-v*67.+v.orthogonal()*(j-1.5)*71.
				dart(p-v*183.,p+v*136.,19.,PEARL,gate(-7.,-2.,2.,9.,t+j*1.5))
				sweep(start,at+n*223.,p+d*136.,q-j*2.,flight+2.,16.,JADE,9.)
		276:
			var cast=clampf(q/flight,0.,1.)
			var tug=glide((t-2.)/10.)
			var hook=start.lerp(at,cast)+Vector2.UP*187.*sin(PI*cast)-d*139.*tug
			var a=beat(-flight,-3.,9.,21.)
			stroke(start,start.lerp(hook,.64)+Vector2.DOWN*135.*(1.-tug),hook,6.,PEARL,a)
			arc(hook,46.,-1.,4.38,.94,14.,MIST,a,d.angle())
			dart(hook-n*41.,hook-n*75.-d*11.,13.,PEARL,a)
			shards(foot,-d,t,MIST,19,213.,1.41)
		277:
			for s in [-1.,1.]:
				var k=t+s*3.
				var u=smoothstep(-8.,3.,k)
				var p=at+n*(1.-u*2.)*134.*s
				arc(p,173.,s*(k*.18-.41),s*4.1,.74,32.,AMBER if s>0 else ICE,gate(-7.,-2.,4.,16.,k),s*.63)
				dart(p+d*s*171.,p-d*s*201.,15.,IVORY,gate(-1.,1.,4.,9.,k))
		279:bells()
		281:
			# The brush writes a single downstroke, then a horizontal seal.
			var p=at+Vector2.UP*216.
			var ink=glide((t+8.)/11.)
			var tip=p.lerp(foot,ink)
			var a=beat(-10.,-5.,7.,18.)
			fin(p,tip,right*32.,INK,a)
			dart(p,tip,26.,ICE,a)
			sweep(start,at-n*153.,tip,q,flight,13.,MIST)
			dart(at-right*176.,at+right*149.,15.,IVORY,leave)
			star(tip,d,76.,MIST,a)
		282:
			for j in 3:
				var v=radial(j,3,-1.57)
				var b=v.rotated(TAU/3.)
				var u=1.-glide((t+3.)/15.)*.49
				var p=at+v*296.*u
				var end=at+b*296.*u
				var a=beat(-9.,-4.,9.,21.)
				star(p,v,86.,GOLD,a)
				for i in 14:
					var pos=p.lerp(end,i/14.)
					var axis=(end-p).normalized()
					arc(pos,12.,0.,TAU,.45+.41*(i%2),6.,GOLD,a,axis.angle())
				sweep(p,p+v.orthogonal()*199.,at,t+7.-j*2.,11.,16.,GOLD)
		283:
			var drop=glide((t+13.)/16.)
			var p=at+Vector2(0.,-373.+drop*491.)
			var a=beat(-17.,-9.,7.,21.)
			dart(p-Vector2.DOWN*293.,p,49.,MIST,a)
			for j in range(-2,3):
				var tip=p+right*j*29.+Vector2(0.,-absf(j)*38.)
				stroke(p-Vector2.DOWN*155.,tip+right*j*59.,tip,19.,IVORY,a)
			arc(foot,311.*roll,0.,TAU,.42,22.,MIST,leave)
			shards(foot,Vector2.UP,t,MIST,23,286.,1.4)
		284:
			var sword=Vector2(.78*side,-.73).normalized()
			var blade=Vector2(.54*side,.91).normalized()
			cleave(at,sword,334.,17.,t+4.,27.,PEARL,9.)
			cleave(at,blade,318.,116.,t-3.,47.,AMBER,8.)
			star(at,d,122.,IVORY,leave)
		286:
			for j in 3:
				var k=t-j*3.7
				var v=Vector2.from_angle((j-1)*.63+PI*.5)
				var p=at-v*279.
				sweep(p,p.lerp(foot,.41)+right*31.,foot,k+7.,9.,29.,JADE,8.)
				shards(foot,-v,k,JADE,9,186.,.93)
		313:mink()
