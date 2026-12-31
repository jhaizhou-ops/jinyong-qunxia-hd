extends "res://combat/lineage.gd"

# The direction of each cut is independent of the viewing quadrant.
func cleave(p,v,extent,bend,time,width,c,tail=9.):
	var n0=v.orthogonal()
	var tip=sweep(p-v*extent,p+n0*bend,p+v*extent,time+4.,8.,width,c,tail)
	if time>=-4. and time<5.:
		var along=(v*extent+n0*bend*(-time*.25)).normalized()
		dart(tip-along*133.,tip+along*23.,width*.32,IVORY,gate(-4.,-2.,1.,5.,time))
	if time>=0.:shards(p,v,time,c,7,extent*.84,.64,bend*.02)

func blossom(p,r,q,c,petals):
	var a=gate(-.5,2.,11.,22.,q)
	if a<.01:return
	for j in petals:
		var v=radial(j,petals,-.9)
		var tip=p+v*glide(q/11.)*r
		var b=p.lerp(tip,.59)
		var w=v.orthogonal()*r*.38
		fin(p,tip,w*.7,c,a*.49,.65)
		for s in [-1.,1.]:stroke(p,b+w*s,tip,7.,c,a,7)
	star(p,right,r*.37,IVORY,a)

func geese():
	for i in 5:
		var q=t+15.-i*1.8
		var u=clampf(q/12.,0.,1.)
		var r=(i+1)/2
		var k=(-1. if i%2 else 1.)*r
		var p=start.lerp(at,u)+n*k*73.*sin(u*PI)+Vector2.UP*183.*sin(PI*u)
		var a=gate(0.,2.,11.,14.,q)
		var axis=(at-start+Vector2.UP*575.*cos(u*PI)).normalized()
		for j in [-1.,1.]:
			var back=p-axis*52.+axis.orthogonal()*j*(58.+19.*sin(i+q*.69))
			fin(p,back,axis*11.,IVORY,a*.93)
			stroke(p,back.lerp(p,.49)-axis*25.,back,8.,GOLD,a,7)
		if t>0.:
			var fall=glide((t-i*1.35)/22.)
			var pos=at+right*(k*89.+27.*cos(t*.34+i))+Vector2.DOWN*(289.*fall-87.)
			leaf(pos,Vector2.from_angle(i*1.26+fall*3.),22.,IVORY,gate(.0,3.,14.,26.,t-i))

func peak(p,r,c,a):
	# Broken ridgeline. Leave the centre of the figure unobscured.
	if r<1. or a<.01:return
	var top=p+Vector2.UP*r
	for flank in [-1.,1.]:
		var old=top
		for i in 7:
			var u=(i+1.)/7.
			var step0=Vector2(flank*(u*.33+sin(i*4.7+flank)*.043),u)
			var next=top+step0*r
			var opacity=a*(1.-u*.85)
			triangle(old,next,next-right*flank*r*.14,JADE_DARK,opacity*.37)
			dart(old,next,13.,c,opacity*.87)
			old=next

func peaks(count,c):
	for j in count:
		var k=j-(count-1.)*.5
		var q=t-absf(k)*4.-k
		var p=foot+right*151.*k
		var height=(444.-106.*absf(k))*glide((q+3.)/11.)
		var a=gate(-2.,3.,9.,21.,q)
		peak(p,height,c,a)
		var top=p+Vector2.UP*height
		stroke(p-n*49.,top.lerp(p,.39)+right*39.,top,27.,c,a)
		shards(top,Vector2.UP,q-4.,c,9,129.,1.31,j)

func blade_form():
	var q=t+flight
	match key:
		31:
			# Drop under the guard, reverse the edge at ankle height.
			var low=foot-Vector2(0.,33.)-right*144.
			sweep(start,home+right*101.,low,q,flight*.75,25.,VIOLET)
			sweep(low,foot+right*186.,at-right*65.+Vector2.UP*145.,t+5.,9.,43.,VIOLET,11.)
			arc(foot,195.*roll,.35,3.63,.38,18.,VIOLET,leave,0.)
		32:
			for j in 3:
				var r=241.-j*39.
				var v=d.rotated(.94-j*.85)
				var p=at-v*r
				sweep(start,at-d*224.+n*171.*(j-1.),p,q-j*1.7,flight*.76,13.,JADE)
				dart(p,at+v*125.*glide((t+4.)/7.),23.,JADE,gate(-6.,-1.,4.,11.,t-j*2.))
			shards(at,d,t,JADE,11,239.,.6)
		34:
			# Concealed point behind a white, folding defensive screen.
			for i in 6:
				var p=at+d.rotated(-1.9+.66*i)*147.
				var v=(at-p).normalized()
				arc(p,91.*glide((q-i*.9)/9.),v.angle()-.86,2.31,.81,12.,PEARL,gate(-12.,-5.,1.,16.,t-i))
			dart(at-d*260.,at+d*219.,16.,IVORY,beat(-2.,0.,4.,11.))
		35:
			peak(foot,399.*glide(q/9.),GOLD,beat(-12.,-4.,3.,10.))
			cleave(at,Vector2.DOWN,271.,61.*side,t,51.,GOLD)
			for i in 8:
				var v=radial(i,8)*Vector2(1.,.5)
				fin(foot,foot+v*287.*roll+n*sin(i)*38.,v.orthogonal()*15.,INK,leave)
		36:
			for j in 5:
				var k=j-2.
				var v=Vector2(side,-.64+k*.24).normalized()
				var p=at+Vector2.DOWN*k*44.
				sweep(start,p-n*143.,p+v*250.,q-j*1.24,flight+4.,18.,JADE,9.)
				shards(p,v,t-k*1.6,PEARL,5,211.,.32)
		37:
			var p=at-Vector2(61.*side,201.)
			sweep(start,p-right*147.,p,q,flight*.64,19.,GOLD)
			cleave(at,Vector2(side,.94).normalized(),288.,-117.*side,t,45.,GOLD)
			dart(at+d*125.,at-d*211.,23.,IVORY,beat(3.,6.,8.,17.))
		38:
			# Three cold pressure fronts advance and interlock like a gate.
			for j in 3:
				var k=t+flight-2.*j
				var p=start.lerp(at,glide(k/flight))
				var v=n*(119.+j*51.)
				var a=gate(0.,4.,flight+4.,flight+15.,k)
				for s in [-1.,1.]:
					var tip=p+v*s
					fin(tip,p+d*85.,d*17.,ICE,a*.62)
					dart(tip,p+d*85.,22.,MIST,a)
			light(at,ICE,leave)
		39:
			var old=at
			for i in 7:
				var v=radial(i,7)
				var k=t+13.-i
				var p=at+v*(252.-128.*glide(k/12.))
				var a=gate(0.,2.,13.,24.,k)
				if i:dart(old,p,8.,MIST,a)
				star(p,v,39.,JADE,a)
				dart(p,p-v*glide((k-8.)/7.)*161.,14.,PEARL,a)
				old=p
		40:
			for i in 2:
				var k=t-i*4.
				var v=Vector2(side,.58-i*.98).normalized()
				cleave(at,v,219.,(i*2.-1.)*157.,k,22.,ROSE if i==1 else IVORY)
			for i in 8:
				var a=glide((t-i*.51)/19.)
				leaf(at+radial(i,8)*208.*a+Vector2.DOWN*176.*a,radial(i,8,a*2.),16.,ROSE,leave)
		41:
			for j in 2:
				var k=q-j*3.
				var p=start.lerp(at,smoothstep(0.,flight,k))
				var r=glide(k/10.)*138.
				arc(p,r,1.59*j+t*.125,4.6,.66,18.,JADE if j else PEARL,beat(-flight,-4.,2.,13.),side*(.5-j))
			sweep(at-d*171.,at+n*182.,at+d*202.,t+4.,8.,21.,PEARL)
		46:geese()
		48:peaks(3,JADE)
		51:
			var pivot=at+n*207.
			sweep(start,at-d*236.,pivot,q,flight*.81,21.,INDIGO)
			sweep(pivot,at+right*265.,at-d*185.,t+4.,9.,34.,VIOLET)
			for j in 5:
				var p=at+radial(j,5,t*.05)*glide((t+1.)/8.)*196.
				star(p,d,57.,VIOLET,leave)
				dart(p,at,7.,PEARL,leave)
		52:
			# A single light blade opens a seam; two fans fall away from it.
			var v=Vector2(.39*side,.92)
			cleave(at,v,348.,-35.*side,t,64.,PEARL,12.)
			for sign0 in [-1.,1.]:
				var r=v.orthogonal()*sign0*161.*roll
				fin(at-v*222.+r*.43,at+v*205.+r,r*.14,ICE,leave)
				dart(at-v*222.+r*.43,at+v*205.+r,16.,ICE,leave)
			light(at,ICE,leave)
		54:snake(true)
		55:
			# Descending pick, flat parry, then thrust through the opening.
			cleave(at,Vector2(side,.85).normalized(),203.,53.,t+5.,23.,PEARL,5.)
			cleave(at,right,191.,-42.,t,26.,MIST,6.)
			var p=at+d*319.*glide((t-2.)/7.)
			dart(at-d*153.,p,22.,PEARL,beat(1.,4.,6.,16.))
		56:music(false)
		62:
			var p=foot+Vector2.UP*102.
			for i in 3:
				var v=Vector2.from_angle(.73+i*.76)
				cleave(p,v,173.,22.,t-i*3.,24.,LIME if i!=1 else IVORY,6.)
				shards(p,v,t-i*3.,LIME,4,126.,.93)
		64:
			for i in 7:
				var k=t+13.-i*2.68
				var p=start.lerp(at,glide(k/10.))+Vector2.DOWN*(i-3.)*34.
				var r=glide(k/7.)*(224.-i*14.)
				arc(p,r,side*(k*.34+i),4.72,.42,19.,GOLD,gate(.0,3.,9.,17.,k),-.31*side)
		65:
			for j in [-1.,1.]:
				var a=at+right*j*282.
				sweep(a-n*183.,at+n*214.*j,at-right*j*141.,t+9.-j*2.,10.,39.,AMBER if j>0. else PEARL)
				shards(at,-d*j,t-j*2.,GOLD,12,241.,.86)
		67:
			# The falling snow follows the return stroke, not an ice explosion.
			var v=Vector2(side,-.54).normalized()
			cleave(at,v,280.,162.*side,t-2.,38.,MIST)
			cleave(at,v.rotated(.89*side),217.,-79.*side,t+4.,22.,PEARL)
			for j in (14 if lite else 32):
				var fall=fract01(j*.641+t*.018)
				var p=at+Vector2(291.*sin(j*2.74+fall*.6),451.*fall-231.)
				dart(p,p+Vector2(12.*side,16.),7.,PEARL,beat(-12.,-4.,6.,26.)*sin(PI*fall))

func music(lute):
	if lute:
		# Seven plucked strings bow and snap back one after the other.
		for j in 7:
			var p=at+Vector2.DOWN*(j-3.)*39.
			var q=t+14.-j*2.35
			var cant=sin(q*1.41)*exp(-maxf(q,0.)*.129)*112.
			var a=gate(-1.,2.,8.,20.,q)
			var tip=p+right*263.
			stroke(p-right*263.,p+Vector2.DOWN*cant,tip,13.,MIST if j%2 else IVORY,a)
			star(p+Vector2.DOWN*cant*.5,right,39.,IVORY,a)
		return
	for j in 4:
		var q=t+flight-j*2.7
		var u=clampf(q/flight,0.,1.)
		var p=start.lerp(at,u)+n*111.*sin(u*TAU)
		arc(p,35.+61.*u,t*.19+j,4.28,.41,11.,JADE,gate(0.,4.,flight,flight+8.,q),n.angle())
		blossom(at+radial(j,4,.34)*139.,69.,t-j*1.46,ROSE,5)
