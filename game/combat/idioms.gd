extends RefCounted
## Named imagery in projected coordinates. Kept separate from the shared weapon,
## contact, weather and draw clocks in legend.gd.
const RICE=Color("f9f1d9")
const SEAL=Color("e13612")
const TEAL=Color("73eacc")
const MOON=Color("cadffa")
const GOLD=Color("ffcd68")
const ROSE=Color("ffabb9")
const NIGHT=Color("152325")

func compose(s,f):
	var id=s.id
	if id==83 or (id<0 and s.who==34 and s.art==27):
		sound(s,f,true)
		return true
	if id==89:
		pines(s,f)
		return true
	if not s.is_lead and id in [6,9,14,18,19,46,86,88,91]:
		small_impulse(s,f)
		return true
	if not s.is_lead:return false
	if id==21 or s.art==41:
		empty_fist(s,f)
		return true
	if id==56 or s.art==50:
		sound(s,f,false)
		return true
	if id==41:
		tai_sword(s,f)
		return true
	if id==50:
		free_wind(s,f)
		return true
	if id in [47,65] or (s.art==37 and s.who not in [98,102]):
		twin(s,f,id==65)
		return true
	if s.id==43 or s.art==13:
		brush(s,f,false)
		return true
	if s.id==80 or (s.id<0 and s.who==32 and s.art==11):
		brush(s,f,true)
		return true
	return false

func brush(s,f,verdict):
	s.theme="verdict" if verdict else "ink"
	s.tint=Color("e0ac6c") if verdict else Color("dddfce")
	s.reaction=0
	var t=s.dt
	var dir=s.d
	var sign1=s.side
	var off=s.at
	var weapon=f.caster.home+f.cast_tip
	var launch=weapon
	var path=(off-launch)
	var angle=dir.angle() if sign1>0. else (-dir).angle()
	var arc=sin(PI*s.unit(1.+t/9.))
	var speed=s.unit(1.+t/9.)
	var point=launch.lerp(off,speed)+Vector2(0.,-71.*arc)
	var swell=s.age(-14.,-4.,6.,34.)
	if swell<=.001:return
	var ground=s.tile-Vector2(0.,5.)
	# A rice-paper halo separates the ink from the dark lawn. It tears at the
	# brush edge, exposing the underlying actor as the wet wash dries.
	for j in 3:
		var n=t+8.-j*2.4
		var size=Vector2(598.-j*62.,423.+j*57.)*(.49+.51*s.growth(n/11.))
		var center=off+Vector2((j-1)*113.*sign1,-25.*j-n*.82)
		s.ink(f,"xieyi",3,center,size,.73*swell,0,1,s.growth((n+3.)/14.),smoothstep(7.,34.,n),j*.47-.63,sign1,RICE,.89,.0)
	if not verdict:
		var mist=off-Vector2(40.*sign1,58.)+Vector2(sign1*2.6*t,-1.66*t)
		s.ink(f,"scroll",0,mist,Vector2(886.,564.),swell,0,2,smoothstep(-9.,5.,t),smoothstep(12.,34.,t),0.,sign1,RICE,.94,0.)
		# Sword edge loads the brush and releases a long, raking stroke.
		var painted=launch.lerp(point,.51)+Vector2(0.,-24.)
		s.ink(f,"xieyi",0,painted,Vector2(maxf(105.,launch.distance_to(point)*1.43),213.),s.age(-11.,-6.,.0,14.),5,2,speed,smoothstep(0.,13.,t),path.angle()+.24,1.,NIGHT,1.,0.)
		var offset=dir*(21.+s.growth(t/16.)*132.)
		s.ink(f,"xieyi",1,off+offset*.56+Vector2(0.,-2.7*t),Vector2(491.,383.),s.age(-6.,1.,5.,19.),6,1,smoothstep(-6.,4.,t),smoothstep(9.,27.,t),sign1*.46,sign1,NIGHT,1.,0.)
		var tip=off+dir*(113.+s.growth(t/16.)*132.)
		var ray=Vector2(0.,-153.)
		var a=s.age(-3.,1.,6.,14.)
		f.ribbon(off-dir*267.+ray*.37,off+dir*72.-ray*.96,tip+ray*.29,6.,a*.90,RICE)
		f.ribbon(off-dir*171.+ray*.22,off+dir*68.-ray*.90,tip+ray*.27,2.,a*.82,GOLD)
	else:
		# Actual tip approaches first. A vermilion downward stroke crosses
		# the black counterstroke only after contact.
		var gather=s.age(-12.,-5.,.0,7.)
		s.ink(f,"xieyi",2,point,Vector2(225.,161.),gather,4,2,speed,smoothstep(1.,8.,t),angle,sign1,NIGHT,.95,0.)
		s.ink(f,"xieyi",0,off+Vector2(0.,-27.),Vector2(386.,383.),swell,5,2,smoothstep(-5.,.0,t),smoothstep(9.,26.,t),-.22*sign1,sign1,NIGHT,1.,0.)
		s.ink(f,"xieyi",0,off,Vector2(481.,212.),s.age(-1.,3.,12.,30.),6,2,smoothstep(-1.,6.,t),smoothstep(9.,31.,t),1.39*sign1,sign1,SEAL,1.,0.)
		var lift=smoothstep(.0,9.,t)
		var hook=off+Vector2(sign1*99.,120.)+Vector2(sign1*31.,-7.)*lift
		s.ink(f,"xieyi",1,hook,Vector2(183.,105.),s.age(2.,7.,11.,23.),6,2,lift,smoothstep(11.,23.,t),sign1*1.56,sign1,SEAL,.96,0.)
		f.ribbon(launch,launch.lerp(point,.64),point,6.,gather*.83,SEAL)
		s.illuminate(f,point,SEAL,gather*.67,90.)
	var flood=s.age(-2.,3.,12.,28.)
	var scale=s.growth((t+2.)/11.)
	var pos=off+dir*113.*scale-Vector2(0.,79.*scale)
	s.ink(f,"xieyi",2,pos,Vector2(455.,236.)*(.42+.68*scale),flood*.77,4,2,scale,smoothstep(7.,32.,t),angle+.32*sign1,sign1,NIGHT,.95,0.)
	s.ink(f,"xieyi",2,ground,Vector2(671.,192.)*(.5+.5*scale),s.age(0.,5.,15.,32.),0,0,scale,smoothstep(15.,35.,t),0.,sign1,NIGHT,.96,0.)
	s.illuminate(f,point,s.tint,.52*s.age(-9.,-.1,2.,14.),135.)

func drops(s,f):
	if s.dt<0. or s.dt>34.:return
	var g=f.pigment
	var vermilion=s.theme=="verdict"
	for j in 67:
		var dt=s.dt-float(j%9)*.44
		if dt<0.:continue
		var q=s.d.rotated(sin(j*39.5)*1.41)
		var span=(132.+214.*absf(sin(j*5.3)))*(1.-exp(-dt*.168))
		var p=s.at+q*span+Vector2(0.,.36*dt*dt-5.7*dt)
		var fade=1.-smoothstep(6.,18.+j%13,dt)
		var r=(1.2+j%6)*fade
		if r<.42:continue
		var c=SEAL if vermilion and j%3!=0 else Color("101414")
		if j%3==0:g.draw_circle(p,r*1.38,Color(RICE,.43*fade),true,-1.,true)
		g.draw_line(p,p-q*36.*exp(-dt*.17),Color(c,fade),r*.96,true)
		g.draw_circle(p,r,Color(c,fade),true,-1.,true)

# Keep the blossom or instrument upright while the carrier wave changes direction.
func sound(s,f,lute):
	var v=s.d
	var normal=s.n
	var t=s.dt
	var start=s.hand if lute else s.source
	var finish=s.at
	var c=GOLD if lute else Color("82ebde")
	s.theme="strings" if lute else "flute"
	s.tint=c
	if s.is_lead:
		var haze=s.age(-24.,-12.,2.,28.)
		if lute:
			s.ink(f,"scroll",3,finish+Vector2(0.,-79.),Vector2(794.,516.),.61*haze,0,2,smoothstep(-24.,-8.,t),smoothstep(0.,31.,t),0.,s.side,Color("ebe3c9"),.84)
			var chord=finish-start
			s.ink(f,"music",1,start.lerp(finish,.48),Vector2(chord.length()*1.25,386.),s.age(-20.,-9.,1.,17.),4,2,smoothstep(-19.,-6.,t),smoothstep(-1.,19.,t),chord.angle(),1.,Color.WHITE,.51)
		else:
			# Peach Blossom Island. A few petals carried on the flute's breath.
			var key=finish+Vector2(-49.*s.side,-116.)+v*36.*s.growth(t/16.)
			s.ink(f,"seasons",0,key,Vector2(680.,458.),.97*haze,0,2,smoothstep(-22.,-3.,t),smoothstep(7.,27.,t),0.,s.side,Color.WHITE,.85)
			s.ink(f,"music",0,start.lerp(finish,smoothstep(-15.,5.,t)),Vector2(591.,393.),s.age(-17.,-6.,.0,20.),4,2,smoothstep(-16.,-3.,t),smoothstep(0.,20.,t),v.angle(),1.,Color.WHITE,.57)
			f.impact.bloom(f,finish,t+5.,ROSE,33,208.,v*121.)
		for j in (7 if lute else 4):
			var u=s.unit((t+19.-j*(2. if lute else 3.4))/15.)
			var p=start.lerp(finish+v*114.,u)
			var a=sin(u*PI)
			var w=normal*(24.+u*143.)
			f.ribbon(p-w,p+v*124.*u,p+w,6.,a*.94,c)
			f.ribbon(p-w,p+v*104.*u,p+w,2.4,a,RICE)
	else:
		s.ink(f,"music",1,finish,Vector2(343.,195.),s.age(-6.,2.,6.,15.),4,2,smoothstep(-8.,.0,t),smoothstep(1.,15.,t),v.angle(),1.,RICE,.55)
	var pulse=s.age(-2.,3.,6.,17.)
	for m in 3:
		var h=finish+v*(s.growth(t/16.)*139.-42.*m)
		var side=normal*(125.-12.*m)
		f.ribbon(h-side,h+v*164.,h+side,8.,pulse*.78,c)
	if lute:s.rocks(f,2,s.tile,359. if s.is_lead else 248.,.73,t)
	else:
		for i in 4:
			var z=finish+v*31.*i
			var u=s.growth((t+5.-i*1.7)/11.)
			var sep=normal*(116.+13.*i)*u
			f.ribbon(z-sep,z+v*103.*u,z+sep,7.,s.age(-6.,-1.,4.,18.)*.81,TEAL)
	s.illuminate(f,finish,c,pulse*.81,155.)

func free_wind(s,f):
	s.theme="butterfly"
	s.tint=Color("93eaff")
	var t=s.dt
	var lift=s.age(-22.,-8.,5.,28.)
	var gate=s.growth((t+13.)/15.)
	var p=s.source.lerp(s.at,gate)-Vector2(0.,92.*sin(PI*gate))
	s.ink(f,"precious",1,p+Vector2(0.,-64.),Vector2(576.,398.),lift*.78,0,4,s.growth((t+18.)/14.),smoothstep(2.,24.,t),0.,s.side,Color.WHITE,.65)
	for j in 7:
		var v=Vector2.from_angle(2.4*j)
		var flight=s.unit((t+13.-j*.93)/23.)
		var drop=s.growth((t-j*.36)/19.)
		var center=p+v*(37.+(1.-flight)*71.+drop*168.)-Vector2(0.,82.*drop)
		var fade=s.window(-16.,-9.,4.,28.,t-j*.42)
		var scale1=84.+37.*cos(j*77.)
		var flap=.33+.67*absf(cos(j*1.7+t*.27))
		s.ink(f,"wings",2,center,Vector2(flap,1.)*scale1,fade,5,1,fade*2.,smoothstep(8.,33.,t),v.x*.47,1.,Color.WHITE,.93,.32)
	s.slash(f,s.at,s.d.rotated(-.48*s.side),472.,1,t,5,.84,MOON)
	s.spray(f,s.at,s.d,MOON,23,215.,t,1.72)

func tai_sword(s,f):
	s.tint=Color("9dfae9")
	s.theme="returning arc"
	var t=s.dt
	var p=s.source.lerp(s.at,s.unit(1.+t/9.))
	var a=s.age(-15.,-6.,5.,24.)
	for j in [-1.,1.]:
		var u=s.unit((t+15.)/24.)
		var sign1=s.side*j
		var bow=s.n*sign1*(102.+92.*s.growth((t+8.)/12.))
		var tip=p+bow*cos(PI*u)+s.d*151.*sin(PI*u)
		var tail=p-bow*sin(PI*u)
		f.ribbon(tail,p+bow*1.77,tip,12.,a,s.tint if j==1. else RICE)
		f.ribbon(tail+s.d*11.,p+bow*1.42,tip,4.,a*.96,RICE)
		s.ink(f,"music",0,tip,Vector2(252.,146.),a*.71,4,2,u*3.,smoothstep(4.,22.,t),s.d.angle()+j*.5,1.,RICE if j==1. else Color(1.82,1.,.53),.61)
	s.slash(f,s.at,s.d,359.,1,t,5,.86,TEAL)
	if t>=0.:s.rocks(f,2,s.tile,281.,.72,t)

func pines(s,f):
	var t=s.dt
	var u=s.unit(1.+t/11.)
	var heading=s.d
	var normal=s.n
	s.theme="pine gust"
	s.tint=Color("b3df91")
	var gate=s.age(-16.,-7.,6.,27.)
	if s.is_lead:
		s.ink(f,"seasons",1,s.at+Vector2(64.*s.side,-114.),Vector2(665.,451.),.94*gate,0,2,smoothstep(-17.,-3.,t),smoothstep(3.,27.,t),0.,s.side,Color.WHITE,.96,.36)
		s.ink(f,"scroll",2,s.at+Vector2(41.*s.side,-31.),Vector2(626.,417.),gate*.56,0,2,u,smoothstep(3.,26.,t),0.,s.side,Color(.47,.74,.59))
	else:
		s.ink(f,"music",0,s.at,Vector2(311.,151.),gate*.75,5,2,u,smoothstep(4.,19.,t),heading.angle(),1.,Color("cdff7d"))
	for i in (31 if s.is_lead else 13):
		var dt=t-i%8*.68
		var x=s.unit((dt+14.)/29.)
		var pos=s.source.lerp(s.at,x)+normal*(sin(i*7.24)*166.*x)+heading*177.*x*x
		var k=heading.rotated(.31*sin(x*7.+i*1.23))
		var end=pos+k*(37.+jitter(i)*22.)
		f.ribbon(pos-k*17.,pos+normal*4.,end,3.4,sin(x*PI),s.tint if i%4 else GOLD)
func jitter(j):
	return sin(j*27.72)

func twin(s,f,opposed):
	s.theme="twin blades"
	s.tint=MOON if not opposed else GOLD
	for j in [-1.,1.]:
		var dt=s.dt+(j+1.)*3.6
		var v=s.d.rotated(j*(.76 if opposed else .52)*s.side)
		var c=GOLD if (j<0.)==opposed else MOON
		var pos=s.at+v.orthogonal()*j*53.*(1.-s.growth((dt+8.)/12.))
		var p=s.source.lerp(pos,s.unit(1.+dt/9.))+s.n*j*124.*sin(PI*s.unit(1.+dt/9.))
		var w=s.window(-14.,-6.,1.,11.,dt)
		s.blade(f,p-v*235.,p,2 if opposed else 0,.87*w,4,w,smoothstep(1.,13.,dt),c,1.2)
		s.slash(f,pos,v,398.,0 if j>0. else 1,dt,5,.76,c)

func empty_fist(s,f):
	var t=s.dt
	var gap=s.growth((t+11.)/12.)
	var center=s.hand.lerp(s.at,gap)
	var lift=s.age(-13.,-6.,5.,27.)
	var direction=s.d
	s.theme="hollow"
	s.tint=MOON
	for j in [-1.,1.]:
		var n=s.n*j
		var u=s.unit((t+13.+j*2.)/19.)
		var end=center+n*(71.+91.*s.growth(t/9.))+direction*(u-.48)*237.
		var root=center-direction*162.*(1.-s.growth(t/17.))
		var bend=root.lerp(end,.51)+n*154.
		f.ribbon(root,bend,end,21.,lift*.51,MOON)
		f.ribbon(root+n*16.,bend+n*24.,end,5.,lift*.88,RICE)
		for i in 7:
			var alpha=s.window(-6.,-1.,8.,24.,t-i*.45)
			var v=Vector2.from_angle(i*TAU/7.)
			var p=center+v*(62.+123.*s.growth((t+4.)/19.))
			f.field(9,p,Vector2(47.,100.),v.angle(),.63*alpha,MOON)
	s.ink(f,"music",0,center,Vector2(493.,382.),lift*.66,5,2,gap,smoothstep(6.,24.,t),direction.angle(),1.,Color(.84,.89,1.12))
	s.illuminate(f,center,MOON,lift*.78,153.)

func small_impulse(s,f):
	var t=s.dt
	var id=s.id
	var col=GOLD if id in [6,9,14,18,91,88] else TEAL
	var wave=s.age(-7.,-1.,2.,16.)
	var tip=s.at
	var n=s.n
	var d=s.d
	s.tint=col
	s.theme="echo"
	if id==9:
		for j in 3:
			var p=tip+n*(j-1)*29.
			f.ribbon(p-d*107.-n*91.,p,p+d*87.+n*54.,9.,wave,col)
	elif id==88:
		s.ink(f,"precious",2,tip,Vector2(213.,173.),wave,4,0,s.growth((t+7.)/8.),smoothstep(.0,12.,t),t*.13)
	elif id==14:
		s.ink(f,"sacred",1,tip,Vector2.ONE*209.,wave,4,1,s.growth((t+8.)/7.),smoothstep(1.,15.,t),d.angle()+PI*.5)
	elif id==18:
		s.rocks(f,0,s.tile,293.,.71,t)
	elif id==86:
		s.ink(f,"music",0,tip,Vector2(343.,201.),wave,5,2,s.growth((t+7.)/9.),smoothstep(3.,14.,t),d.angle(),1.,TEAL)
	elif id==46:
		s.ink(f,"wings",1,tip,Vector2(239.,171.),wave*.8,5,2,s.growth((t+8.)/9.),smoothstep(3.,15.,t),0.,s.side)
	else:
		for j in (7 if id==6 else 4):
			var u=s.unit((t+6.-j*1.33)/13.)
			var p=tip+d*(u-.5)*171.
			var v=n*(75.+44.*u)
			f.ribbon(p-v,p+d*94.,p+v,6.,sin(PI*u)*.93,col)
	s.spray(f,tip,d,col,11,129.,t,1.17)
	s.illuminate(f,tip,col,wave*.64,121.)
