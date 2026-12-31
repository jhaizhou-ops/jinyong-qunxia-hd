extends RefCounted
## Scene action cues deliberately leave the player rig in its native idle.
var view
var mix
var code:int
var beat:int
var event_id:int
var kind:String
var dragon:bool
var forest:bool
var roar:bool
var linked:bool
var released:bool
var mark:Vector3
var grip:Vector3
var saved:Dictionary
var phase=0.
var p=0.

func _init(u,number,iteration):
	code=number
	beat=iteration
	view=u.v
	mix=u.game.ensemble
	event_id=int(u.game.story_route.active.get("id",-1))
	dragon=u.game.pack=="dragon"
	forest=not dragon and event_id in [37,38]
	roar=(dragon and event_id==804) or (not dragon and event_id==276)
	saved={"az":view.az,"el":view.el,"width":view.width,"focus":view.focus}

func gate(a,b,c,d):
	return smoothstep(a,b,p)*(1.-smoothstep(c,d,p))

## Each shot is measured in scene units. Project the effect from the same
## camera as the character, including the easing into and out of a close-up.
const Props=preload("res://play/story/props.gd")
const Fighter=preload("res://combat/fighter.gd")
const SPAN={"palm":7.7,"wine":4.65,"meal":5.65,"vow":5.7,"transfer":5.,"bow":5.35,"draw":5.24,"splash":6.7,"light":6.2,"lesson":6.35,"spirit":5.8}
var actor
var home:Transform3D
var blade
var was_visible=false
var fighter
var plume
var holder
var hero_at:Vector3
var visitor:Vector3
var cue:Vector3
var unit=1.
var point:Vector2
var base:Vector2
var prop:Node3D
var source:Vector2
var dest:Vector2
var sound={}
var strength=0.
var hit=0.
var slot:int
var clip_id=0
var span=5.6

func floor_at(x,z):
	return Vector3(x,view.ground(x,z),z)

func arrange(u,layer,row):
	kind=layer.kind
	released=kind=="draw" and row[2]>7912
	slot=int(row[0])
	hero_at=floor_at(view.walker.hero.x,view.walker.hero.z)
	mark=hero_at if slot<0 else floor_at(u.s.ddata(u.place,slot,9),u.s.ddata(u.place,slot,10))
	for entry in view._presence_list():
		if int(entry.ev)!=slot and not (kind=="transfer" and int(entry.ev)==2):continue
		for nd in entry.nodes:
			if not nd.visible:continue
			actor=nd
			home=nd.transform
			var box=view._reveal_box(nd)
			mark=nd.global_position+box[0] if box else nd.global_position
	span=SPAN.get(kind,5.65)
	if kind=="light":
		# Event 882 stages the four teachers at different compass points.
		# Follow its possession checks in script order without spawning an NPC.
		var teacher=50 if u.amount(112)>0 else (51 if u.amount(134)>0 else (52 if u.amount(166)>0 else 49))
		visitor=floor_at(u.s.ddata(u.place,teacher,9),u.s.ddata(u.place,teacher,10))
	if kind in ["dig","soil"]:
		var f=view.h3._fwd()
		var right=f.cross(Vector3.UP)
		var at=mark+f*.33+right*.56
		prop=Props.place(view,preload("res://play/story/spade.res"),floor_at(at.x,at.z)-Vector3.UP*.1,Basis(Vector3.UP,view.h3.inst.rotation.y)*Basis(Vector3.BACK,-.21))
	elif kind=="vow" and actor:
		prop=Props.heaven(view,mark)
		prop.hide()
	if kind=="draw":
		# Both versions set the empty-stone picture before the successful
		# two-part pull. A failed attempt leaves the sword picture in place.
		linked=released or (u.place==46 and u.s.ddata(46,0,5)==4736)
		blade=view.geo_nodes.get("g6") if u.place==46 else null
		if blade:
			was_visible=blade.visible
			blade.show()
			grip=blade.get_child(0).global_transform*Vector3(-.03,1.12,.082)
		else:grip=hero_at+Vector3.UP
	if kind in ["palm","splash"]:
		var d=u.screen(hero_at)-u.screen(mark)
		var face=(1 if d.y>0. else 0)+(2 if d.x<0. else 0)
		fighter=Fighter.new()
		layer.add_child(fighter)
		layer.texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
		fighter.setup(69 if kind=="palm" else 100,1 if kind=="palm" else 4,face,Vector2.ZERO,7.)
		if kind=="palm":
			plume=preload("res://combat/legend.gd").new()
			holder=layer
		if actor:actor.hide()
		view.shadow_dirty=true
	if kind in ["rise","daze","faint"]:return .22 if kind=="rise" else .39
	if kind=="bow":return .48 if code==6342 else .16
	if kind=="wine":return .85
	if kind=="draw":return .66 if released else (.33 if linked else .65)
	if kind=="lesson":return .19
	if kind in ["dig","soil"]:return .19
	if kind=="light":return [.42,.28,.28,.31,.48][mini(beat,4)]
	if kind=="spirit":return 1.33 if code==6820 else 1.
	return {"palm":1.85,"meal":.94,"splash":1.19,"vow":1.55,"transfer":1.18}.get(kind,1.)

func lens():
	return preload("res://play/story/stage_light.gdshader")

func sound_at(t,name,pitch=1.,gain=0.):
	if p<t or sound.has(name):return
	sound[name]=true
	mix.foley.play(name,2,pitch,gain)

func framing(u):
	if kind in ["rise","faint","daze","lesson","bow","vow","dig","soil"]:return
	var target=mark+Vector3.UP*1.07
	var az=saved.az
	var pitch=.48
	var width=span
	var motion=sin(PI*phase)
	match kind:
		"transfer":
			target=floor_at(24.,17.5)+Vector3.UP*(.96 if dragon else .92)
			az=1.16+.48*phase
			pitch=.72-.13*motion
			width=5.3-1.05*motion
		"wine":
			target=home.origin+Vector3(.07,.17,-.24) if actor else target
			width=6.3
			pitch=.67-.14*motion
			az=.35-.21*phase
		"meal":
			pitch=.89-.12*motion
			az=.31+.22*phase
			target+=Vector3.UP*.12
		"palm":
			az=.73
			pitch=.42
			target=mark.lerp(hero_at,.31+.16*smoothstep(.42,.73,p))+Vector3.UP*.97
		"spirit":
			target=mark.lerp(hero_at,.33)+Vector3.UP*1.12
			az=1.03
		"light":
			pitch=.44-.11*phase
			target=target.lerp(visitor+Vector3.UP*1.26,.5*phase)
			az+=.48*phase
		"draw":
			target=hero_at.lerp(grip,.57)+Vector3.UP*.30
			az=1.04
			width=8.2
			pitch=.50
		"splash":
			target=hero_at.lerp(mark,.58)+Vector3.UP*.68
			pitch=.68
	width*=.74 if u.tall else 1.
	# Adjacent calls form one sustained shot. Only the first opens and
	# only the last pulls back, even when the motion changes direction.
	var amount=smoothstep(.0,.17,phase)*(1.-smoothstep(.79,1.,phase))
	var prev=saved.focus
	var from=hero_at+Vector3.UP*1.32
	if prev:from=Vector3(prev.x,prev.get("stage_height",view.ground(prev.x,prev.z)+1.32),prev.z)
	var aim=from.lerp(target,amount)
	view.az=saved.az+angle_difference(saved.az,az)*amount
	view.width=lerpf(saved.width,width,amount)
	view.el=lerpf(saved.el,pitch,amount)
	view.focus={"x":aim.x,"z":aim.z,"stage_height":aim.y}

func sample(t,u,material):
	p=t
	phase=p
	match kind:
		"draw":
			if linked:phase=.4+.6*p if released else .4*p
		"light":phase=(beat+p)/5.
		"lesson","meal","transfer":phase=(beat+p)/3.
		"bow":
			if code==6316:phase=(beat+p)/2. if beat<2 else (beat-2+p)/3.
		"dig":phase=(beat+p)/6.
		"soil":phase=(2.+beat+p)/6.
	framing(u)
	view.shadow_dirty=true
	var scale=1./u.scale.x
	unit=(u.screen(mark)-u.screen(mark+view.cam_main.global_basis.x)).length()
	base=u.screen(mark)
	cue=mark+Vector3.UP*1.12
	strength=sin(phase*PI)
	hit=0.
	clip_id=0
	if kind in ["rise","daze","faint"]:
		if kind!="rise":
			mix.waking_damp=.45*smoothstep(0.,.8,p)
			if forest:sound_at(.06,"leaf",.81,-2.)
			elif roar:sound_at(.06,"gust",.72,-1.)
		return
	match kind:
		"transfer":
			clip_id=1
			cue=floor_at(24.,17.5)+Vector3.UP*(1.01)
			hit=gate(.0,.38,.5,1.)*(.61+beat*.19)
			mix.waking_damp=.58*strength
			if beat==0:sound_at(.15,"gust",.64,-3.)
			if beat==1:sound_at(.21,"heal",.64,-4.)
			if beat==2:sound_at(.31,"bell",1.31,-5.)
		"lesson":
			if beat==1:sound_at(.22,"robe",.95,-4.)
		"palm","splash":
			var palm=kind=="palm"
			var progress=gate(.12,.44,.58,.89)
			var power=smoothstep(.19,.49,p)
			var at=mark.lerp(hero_at,(.17 if palm else .32)*progress)
			var radius=unit*(1.85 if palm else .76)
			fighter.scale=Vector2.ONE*radius/maxf(fighter.crown,1.)
			fighter.home=u.screen(at)
			if not palm:
				var toward=(u.screen(hero_at)-base).normalized()
				fighter.home-=toward*unit*(.52-.24*progress)
				fighter.home.y+=unit*(.43-.17*progress)
			fighter.sample(lerpf(fighter.start-1.,fighter.takeoff,power)+smoothstep(.49,.88,p)*(fighter.settle+7.-fighter.takeoff))
			fighter.modulate.a=1. if palm else gate(.08,.25,.65,.95)
			clip_id=3 if palm else 4
			if palm:
				cue=mark.lerp(hero_at,.16+.58*smoothstep(.43,.73,p))+Vector3.UP*1.07
				hit=gate(.35,.47,.6,.84)
				sound_at(.23,"robe",.82)
				sound_at(.4,"gust",.79,2.)
				sound_at(.48,"land",.69)
			else:
				cue=at
				hit=gate(.07,.28,.51,1.)
				sound_at(.69,"drip",.78)
		"draw":
			# No floating weapon or pantomime. The socket stays occupied on
			# failure. The successful cut hands the blade to the reward panel.
			clip_id=5
			cue=grip
			if released:
				hit=.43*gate(.08,.31,.37,.69)
				sound_at(.21,"draw",.94)
				if blade and p>=.37:blade.hide()
			else:sound_at(.08,"strain",.94,-3.)
		"vow":
			clip_id=6
			hit=.43*gate(.36,.43,.45,.62)
			if prop and p>.54:prop.show()
			cue+=Vector3.UP*.23
			sound_at(.29,"draw",1.37,-2.)
			sound_at(.66,"robe",.76)
			mix.waking_damp=.81*gate(.31,.42,.76,1.)
		"wine":
			clip_id=7
			cue=home.origin+Vector3(.02,.59,-.72) if actor else cue
			hit=gate(.28,.49,.63,.92)
			sound_at(.68,"cup",1.15 if event_id==242 else .93,-5.)
		"meal":
			clip_id=8
			cue+=Vector3(-.29,.05,-.76)
			hit=gate(.02,.41,.58,.96)
			sound_at(.2,["wood2","fire","cup"][mini(beat,2)],1.26,-4.)
		"spirit","light":
			clip_id=9 if kind=="spirit" else 10
			hit=gate(.0,.34,.48,1.)*(1. if code!=6862 else .52)
			if kind=="spirit":
				cue+=Vector3.UP*.32
				sound_at(.41,"cup",1.68,-5.)
			else:
				cue=cue.lerp(visitor+Vector3.UP*1.4,smoothstep(.08,.83,phase))
				if beat in [0,4]:sound_at(.13,"bell",.78 if beat==0 else 1.21,-6.)
		"dig","soil":
			clip_id=11
			cue=prop.position
			hit=.51*gate(.38,.53,.61,1.)
		"bow":
			hit=gate(.03,.49,.57,.97)
			if code==6316:sound_at(.44,"wood0",.84+beat*.07,-6.)
	point=u.screen(cue)
	source=u.screen(mark+Vector3.UP*1.13)
	dest=u.screen(hero_at+Vector3.UP*1.13)
	if plume:dragon_palm()
	if material:
		material.set_shader_parameter("mode",clip_id)
		material.set_shader_parameter("at",view.cam_main.unproject_position(cue)/Vector2(view.render_size))
		material.set_shader_parameter("unit",unit/scale)
		material.set_shader_parameter("phase",phase)
		material.set_shader_parameter("beat",float(beat))
		material.set_shader_parameter("power",strength)
		material.set_shader_parameter("impact",hit)

func dragon_palm():
	plume.live=0
	plume.t=p*45.
	var side=1. if dest.x>=source.x else -1.
	var slide=smoothstep(.41,.78,p)
	var peak=source.lerp(dest,.26+.53*slide)+Vector2(0,-.29*unit*sin(slide*PI))
	var w=unit*(1.66+1.37*slide)
	for i in 4:
		var show=(1.-smoothstep(.11,.87,absf(10.*p-4.11-i)))*hit
		if show>.01:
			plume.ink(holder,"dragon",i,peak,Vector2.ONE*w,show*1.28,2,2,smoothstep(.32,.47,p),smoothstep(.68,.87,p),0.,side,Color.WHITE,.85,.65)
	for j in range(plume.live,plume.pieces.size()):plume.pieces[j].hide()

func finish():
	if is_instance_valid(mix):mix.waking_damp=0.
	if is_instance_valid(prop):
		if kind=="vow":prop.show()
		else:prop.hide();prop.queue_free()
	if is_instance_valid(actor):
		actor.transform=home
		actor.show()
		if kind=="vow" and is_instance_valid(view):view.apply_event_pics({slot:2619})
	if is_instance_valid(blade):
		blade.visible=was_visible and not released
	if is_instance_valid(view):
		view.width=saved.width
		view.el=saved.el
		view.az=saved.az
		view.focus=saved.focus
		view.shadow_dirty=true

func paint(layer):
	preload("res://play/story/stage_brush.gd").paint(layer,self)
