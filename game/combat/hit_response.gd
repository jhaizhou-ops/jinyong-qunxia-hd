extends RefCounted
## Presentation clock in ticks (60/s). A single hold per damaging cast.
## Received HP is authoritative. Hold the display at the last visible value
## until each victim's scheduled tick, without modifying combat records.
const Contact=preload("res://combat/contact.gd")
const WHITE=Color("fffae1")
const GOLD=Color("ffd47a")
const MINT=Color("83f9c6")
const FROST=Color("a2eaff")
const ROSE=Color("ff8594")
const VIOLET=Color("d7a3ff")
var records={}
var removed={}
var resolved=false
var stop_at=0.
var finish=0.
var hold=0.
var release=0.
var slow_at=0.
var stuck=0.
var terminal=false
var elapsed=0.
var paused=false
var first=0.
var total=0
var heavy=0.
var last_trigger=-1.
var sound_at=-1.
var sound_kind="blunt"
var shatter_at=INF

func clear():
	for rec in records.values():
		if is_instance_valid(rec.mark):
			rec.mark.hide()
			rec.mark.queue_free()
	records.clear()
	resolved=false
	paused=false
	hold=0.
	release=0.
	terminal=false
	heavy=0.
	last_trigger=-1.
	sound_at=-1.
	shatter_at=INF

func begin(pl,battle,req):
	clear()
	elapsed=0.
	var magic=pl.named_magic
	var item=pl.named_item
	var effect=int(req.effect)
	var utility=magic<0 and item<0
	var gain=utility and effect==0
	var aux=utility and effect in [30,36]
	var drain=magic>=0 and battle.save.Rmagic[magic].HurtType==1
	first=pl.limit
	finish=pl.limit+12.
	var locations={}
	for k in pl.units:locations[pl.units[k].home]=k
	for fx in pl.impacts:
		if not fx.brushwork.focus:continue
		var uv=fx.target_feet
		var slot=locations.get(uv,-1)
		if slot<0:continue
		var victim=pl.units[slot]
		var role=battle.R(slot)
		var hp=role.CurrentHP
		var n=battle.Brole[slot].ShowNumber
		if gain:hp-=maxi(0,n)
		elif item>=0:hp+=maxi(0,n)
		var prior_toxin=role.Poison
		if aux:prior_toxin=clampi(prior_toxin+(n if effect==36 else -n),0,99)
		var time=pl.phase_start+pl.contact_frame+fx.delay
		first=minf(first,time)
		var code="heal" if gain else "clean" if aux and effect==36 else "poison" if aux else "drain" if drain else "hp"
		records[slot]={"id":battle.Brole[slot].rnum,"slot":slot,"old":hp,"injury":role.Hurt,"toxin":prior_toxin,"value":0,"hp":hp,
			"actor":victim,"fx":fx,"mark":null,"code":code,"time":time,"age":-1000.,"started":false,
			"fatal":false,"strong":false,"weight":.0,"dir":fx.dir,"kind":"","color":GOLD}
	total=records.size()
	if magic<0:
		var values=[]
		for k in records:values.append([k,maxi(0,battle.Brole[k].ShowNumber)])
		resolve(pl,battle,values)

static func category(fx):
	if fx.sequence:return fx.sequence.plan.kind
	var id=fx.brushwork.num
	if id in [8,13,16,17,33,44,79] or fx.brushwork.item==104:return "frost"
	if id in [12,19,26,30,38,39,52,55,60,71,80] or fx.brushwork.item in [97,98,99,100,102,103,105]:return "point"
	if id in [5,27,28,29,76,77,84]:return "internal"
	if id in [9,69,78,82,88,89] or fx.caster.style in [2,3] and id!=57:return "edge"
	return "blunt"

static func force_of(fx):
	if fx.sequence:return fx.sequence.plan.power
	var id=fx.brushwork.num
	if id in [11,13,14,18,23,25,52,57,68,79,91,92] or fx.brushwork.item==101:return 1.24
	if id in [5,8,12,17,21,26,27,28,30,60,80] or fx.brushwork.item>101:return .6
	if id in [0,90] or fx.brushwork.item>=0:return .74
	return .95

static func cut_direction(fx,dir):
	if fx.sequence:return fx.sequence.cut(fx)
	var id=fx.brushwork.num
	if id in [9,37,40,45,62,68]:return Vector2(.51*fx.axis.x,.86)
	if id in [31,33,46]:return Vector2(.68*fx.axis.x,-.74)
	if id in [35,36,42,63,67,87,89]:return Vector2(.99*fx.axis.x,.12)
	return dir.rotated(fx.axis.x*-.67)

func resolve(pl,battle,amounts):
	resolved=true
	var values={}
	for pair in amounts:values[int(pair[0])]=pair[1]
	var losers=0
	var bell=-1
	var has_contact=false
	stuck=0.
	for k in records:
		var r=records[k]
		var a=r.actor
		var fx=r.fx
		var hp=battle.R(k).CurrentHP
		r.hp=hp
		r.value=values.get(k,0)
		r.fatal=r.code=="hp" and hp<=0 and r.old>0
		# Leave time for the bloom, ice crest or heavy sword to unveil the
		# victim. Light strikes can transfer the impulse almost immediately.
		r.tear={13:15.,14:11.,18:15.,25:14.,26:20.,57:16.,68:12.,92:14.}.get(fx.brushwork.num,7.)
		if fx.sequence:
			r.tear=clampf(6.+fx.sequence.plan.power*5.,8.,14.) if fx.primary else 7.
		r.base_gain=fx.emphasis
		r.tone=maxf(.35,fx.field_level)

		if r.fatal:
			losers+=1
			shatter_at=minf(shatter_at,r.time+r.tear)
			removed[r.id]=true
		var weight=force_of(fx)
		var ratio=clampf(float(r.value)/maxi(1,battle.R(k).MaxHP),.0,1.)
		r.strong=r.fatal or (ratio>=.36 and r.code=="hp")
		r.weight=clampf(weight*(.84+ratio*.37),.36,1.43)
		r.kind=category(fx)
		if r.kind=="point":r.color=ROSE if fx.brushwork.num in [26,60] else FROST
		if r.kind=="frost":r.color=FROST
		if r.kind=="internal":r.color=VIOLET
		if fx.sequence:r.color=fx.tint.lerp(WHITE,.21)
		if r.code in ["heal","poison","clean"]:r.color=MINT
		if r.code=="drain":r.color=VIOLET
		var v=fx.sequence.drive(fx) if fx.sequence else fx.dir
		if r.code=="drain" or fx.brushwork.num in [27,28,29]:v=-v
		elif fx.brushwork.num in [11,18,37,57,62,68]:v=(v+Vector2.DOWN*1.16).normalized()
		elif fx.brushwork.num in [31,33,90]:v=(v+Vector2.UP*.94).normalized()
		r.dir=v
		var touch=a.home-Vector2(0.,a.impact_height)
		r.point=touch
		var normal=r.code=="hp" and r.value>0
		if normal:
			if not has_contact or r.time<sound_at:sound_at=r.time
			has_contact=true
			if bell<0 or fx.primary:bell=k
			var m=Contact.new()
			m.position=touch
			m.axis=v
			m.angle=cut_direction(fx,v).angle() if r.kind=="edge" else v.angle()
			m.kind=r.kind
			m.gain=r.weight*(.77 if total>2 and not fx.primary else 1.)
			m.lethal=r.fatal
			m.tint=r.color
			m.fall=a.home.y-touch.y
			m.phase=float(r.id)*.347
			m.z_index=a.z_index+7
			m.small=not fx.primary and total>2
			m.compact=fx.local_only
			pl.add_child(m)
			r.mark=m
		finish=maxf(finish,r.time+(r.tear+61. if r.fatal else 36.))
	if not has_contact:return
	var teams=[0,0]
	for i in battle.BRoleAmount:
		var unit=battle.Brole[i]
		if unit.Dead==0 and battle.R(i).CurrentHP>0:teams[unit.Team]+=1
	terminal=losers>0 and (teams[0]==0 or teams[1]==0)
	var lead=records[bell]
	stop_at=lead.time
	if terminal:
		for r in records.values():
			if r.fatal:stop_at=maxf(stop_at,r.time)
		hold=6.
		slow_at=stop_at
		for r in records.values():
			if r.fatal and r.time==stop_at:slow_at+=r.tear-1.
	elif losers>0:hold=4.
	elif lead.weight>=1.:hold=3.
	elif lead.weight>.62:hold=2.
	else:hold=1.
	heavy=lead.weight
	sound_kind=lead.kind

func advance(now,step):
	if not resolved:return minf(now+step,maxf(0.,first-.05))
	if hold>0. and now+step>=stop_at:
		step-=maxf(.0,stop_at-now)
		now=stop_at
		var pause=minf(step,hold)
		step-=pause
		stuck+=pause
		hold-=pause
		paused=true
		if hold<=.0:
			paused=false
			if terminal:release=12.
	if release>0. and now+step>=slow_at:
		step-=maxf(0.,slow_at-now)
		now=maxf(now,slow_at)
		var slow=minf(step,release)
		release-=slow
		step-=slow*.65
	return now+step

func sample(pl):
	elapsed=pl.elapsed
	if sound_at>=0. and elapsed>=sound_at:
		if not pl.scored():pl.feedback_sound.play(sound_kind,-10.+2.1*heavy,pl.sound_enabled)
		sound_at=-1.
	if elapsed>=shatter_at:
		if not pl.scored():pl.feedback_sound.play("fall",-6. if terminal else -9.,pl.sound_enabled)
		shatter_at=INF
	for r in records.values():
		var t=elapsed-r.time
		r.age=t
		if t<0.:continue
		var a=r.actor
		var fx=r.fx
		if not r.started:
			r.started=true
			last_trigger=r.time
		if r.code=="drain" and r.value>0:
			# Draw the torso towards the caster. The feet brace and relax.
			var pull=smoothstep(.0,6.,t)*(1.-smoothstep(8.,23.,t))
			a.react(r.dir,t,21.*pull,.52*pull)
			a.position=a.home+Vector2(r.dir.x,r.dir.y*.55)*6.*pull
			continue
		if r.mark==null:continue
		r.mark.fracture=r.tear
		r.mark.age=t
		if t>31. and not r.fatal:r.mark.hide()
		else:r.mark.queue_redraw()
		var scale0=maxf(pl.scale.x,.28)
		var speed=r.weight
		var intensity=minf(1.24,speed)
		var moment=minf(t,3.) if r.fatal else t
		var kick=(1.-exp(-moment*1.08))*exp(-moment*.128)*cos(moment*.265)
		var slide=kick*clampf(18.*speed/scale0,9.,42.)
		var y=-sin(minf(1.,moment/13.)*PI)*6.*speed
		a.position=a.home+Vector2(r.dir.x*slide,r.dir.y*slide*.56+y)
		a.react(r.dir,moment,58.*kick*speed,intensity)
		# Reaction ages are local. The locked hit pose retains its weapon during breakup.
		var flash=(1.-smoothstep(.65,2.7,moment+(stuck if is_equal_approx(r.time,stop_at) else .0)))*(.55+.39*intensity)
		var material=a.material_body
		material.set_shader_parameter("glint",flash)
		material.set_shader_parameter("scar",(.86 if r.kind=="edge" else 0.)*(1.-smoothstep(1.,8.,moment)))
		material.set_shader_parameter("scar_angle",r.mark.angle)
		material.set_shader_parameter("contact_at",(r.point-a.position-a.body.position)/a.body.scale)
		if r.fatal:
			var reveal=smoothstep(maxf(2.,r.tear-7.),r.tear+5.,t)
			fx.emphasis=r.base_gain*(1.-reveal*.76)
			fx.field_level=r.tone*(1.-reveal*.65)
			if t>=r.tear:
				var drive=Vector2(r.dir.x*9.2,r.dir.y*7.)*speed
				if t-r.tear<=7.:
					material.set_shader_parameter("glint",.14*(1.-smoothstep(.0,7.,t-r.tear)))
				a.fragment(t-r.tear,r.point,drive,r.id*19+fx.code,total>5)
		elif not r.fatal and t>30.:
			a.position=a.home
			a.react(Vector2.ZERO,-1.,0.,0.)

func shadow(slot):
	var r=records.get(slot)
	if r==null or not r.fatal:return 1.
	return 1.-smoothstep(1.,23.,r.age-r.tear)
