extends Node
## Per-stage score. Time is read from the combat presenter, never from combat RNG.
## Panned voices share a single safety limiter; no change to the user's master volume.
signal triggered(cue,pan,db)
const ROOT="res://combat/audio/"
const MATERIAL=["grass","snow","stone","silk","stone","stone","water","earth"]
const Clips=preload("res://play/jianghu/clip_bank.gd")
const CAP=24
const LEAD=4
const PEAK={"dragon":"dragon_land","dugu":"dugu_break","rose":"brocade","tai":"dantian","yang":"yang_sun","stars":"starburst"}
static var index=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"foley.json"))
static var score=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"score.json"))
static var signature_index=JSON.parse_string(FileAccess.get_file_as_string(ROOT+"signature.json"))
static var cache={}
var category=[0.,0.,0.,0.]
var effect_level=2
var music_level=2
var peak=""
var support=false
var sheet={}
var soft_lock={}
var previous_key=""
var repeat_run=0
var channels=[]
var buses=[]
var voices=[]
var bed:AudioStreamPlayer
var active=false
var plan=[]
var cursor=0
var hero=""
var repeats={}
var serial=0
var used={}
var fallen={}
var lead_hit=false
var last_hit=-100.
var last_death=-100.
var action=0
var emitted={}
var kind=""
var origin:Vector2
var target:Vector2
var direction:float
var depth=0.
var rate=1.
var clock=0.
var motion=0
var last_step=-1.
var resolve_at=0.
var ambient=-20.
var focus=0.
var ended=false
var strings:FileAccess
var source:FileAccess

func bus(name,send):
	AudioServer.add_bus()
	var number=AudioServer.bus_count-1
	AudioServer.set_bus_name(number,name)
	AudioServer.set_bus_send(number,send)
	buses.append(name)
	return number

var pending_clips:=[]
var music:AudioStreamPlayer
func open(field,track=-1):
	if active:
		ended=false
		return
	active=true
	music=preload("res://combat/audio/underscore.gd").new()
	add_child(music)
	music.start(track)
	source=FileAccess.open(ROOT+"foley.bin",FileAccess.READ)
	strings=FileAccess.open(ROOT+"signature.bin",FileAccess.READ)
	var master="Wulin"+str(get_instance_id())
	var id=bus(master,"Master")
	var glue=AudioEffectCompressor.new()
	glue.threshold=-8.
	glue.ratio=2.6
	glue.attack_us=850.
	glue.release_ms=114.
	glue.mix=.78
	AudioServer.add_bus_effect(id,glue)
	var limit=AudioEffectHardLimiter.new()
	limit.ceiling_db=-1.4
	limit.release=.1
	AudioServer.add_bus_effect(id,limit)
	for i in 9:
		var channel=master+"_"+str(i)
		var n=bus(channel,master)
		var pan=AudioEffectPanner.new()
		pan.pan=(i-4)*.166
		AudioServer.add_bus_effect(n,pan)
		channels.append(channel)
	for i in CAP:
		var player=AudioStreamPlayer.new()
		player.max_polyphony=1
		add_child(player)
		voices.append({"node":player,"score":0,"since":-100.,"length":0.,"level":-40.})
	bed=AudioStreamPlayer.new()
	add_child(bed)
	bed.bus="Master"
	var tag="cold" if field in [0,16,17,18,25] else "grove" if field in [4,14,24] else "wind"
	var loop=clip(tag,0)
	bed.stream=loop
	bed.volume_db=-48.
	bed.play()
	# The bed and both music stems must start on this tick. Common strike
	# sounds can fill the cache during the intro. play() still fetches any
	# immediately requested clip synchronously at its original sample time.
	for name in ["sleeve","swing","thud","cut","pierce","pulse","scatter","dust","grass","earth","stone"]:
		for i in index[name].size():pending_clips.append([name,i])

func clip(key,i):
	var extra=signature_index.has(key)
	var row=signature_index[key][0] if extra else index[key][i]
	var offset=-1-int(row[0]) if extra else int(row[0])
	if cache.has(offset):return cache[offset]
	# Streams held by playing voices remain valid when evicted.
	if cache.size()>=86:cache.erase(cache.keys()[0])
	var bank=strings if extra else source
	var stream=Clips.read(bank,row,48000,true,key in ["grove","cold","wind"])
	cache[offset]=stream
	return stream

func _exit_tree():
	if not active:return
	bed.stop()
	music.close()
	bed.stream=null
	for item in voices:
		item.node.stop()
		item.node.stream=null
	for i in range(buses.size()-1,-1,-1):
		var n=AudioServer.get_bus_index(buses[i])
		if n>0:AudioServer.remove_bus(n)
	active=false

func _process(delta):
	if not active:return
	var dt=delta/maxf(Engine.time_scale,.01)
	clock+=dt
	if not pending_clips.is_empty() and clock>0.05:
		for i in mini(4,pending_clips.size()):
			var cue=pending_clips.pop_front()
			clip(cue[0],cue[1])
	if not buses.is_empty():
		var master=AudioServer.get_bus_index(buses[0])
		if master>0:AudioServer.set_bus_volume_db(master,[-80.,-7.,0.,2.][effect_level]+category[2])
	focus=maxf(0.,focus-dt)
	music.score(dt,self,get_parent())
	var floor_db=-59. if ended or not get_parent().sound_enabled else ambient+category[1]-7.*smoothstep(.0,.21,focus)
	bed.volume_db=move_toward(bed.volume_db,floor_db,dt*(91. if floor_db<bed.volume_db else 38.))
	for item in voices:
		var node=item.node
		if not node.playing:continue
		var gain=item.level
		if item.score<LEAD and focus>.0:gain-=minf(5.,focus*22.) if item.score<3 else 1.1
		if not get_parent().sound_enabled:gain=-64.
		node.volume_db=move_toward(node.volume_db,gain,dt*154.)

func pan_at(pos:Vector2):
	var pl=get_parent()
	var px=pl.get_global_transform_with_canvas()*pos
	var view=pl.get_viewport_rect().size
	return clampf((px.x/maxf(view.x,1.)-.5)*1.59,-.66,.66)

func play(name:String,pos:Vector2,level:float,priority:int=2,pitch=1.,spread=0.):
	if not active or not get_parent().sound_enabled:return
	# In fast forward preserve the attack and end accents, omit excess grace notes.
	if priority<=1 and (rate>=3. or (rate>=1.45 and emitted.get(name,-1.)+.074>clock)):return
	emitted[name]=clock
	var pan=clampf(pan_at(pos)+spread,-.66,.66)
	var which=int(repeats.get(name,0))
	repeats[name]=which+1
	var wave=clip(name,0 if signature_index.has(name) else which%index[name].size())
	var best
	var rank=INF
	for item in voices:
		if not item.node.playing:
			best=item
			rank=INF
			break
		var life=(clock-item.since)/maxf(.001,item.length)
		var value=item.score*1.3-clampf(life,.0,1.)*2.3+item.level*.026
		if life<.16:continue
		if value<rank:
			best=item
			rank=value
	if best==null or (rank!=INF and rank>priority*1.3):return
	var player=best.node
	var jitter=.0 if signature_index.has(name) or name.begins_with("star") or name in ["clear_pool","filament","brocade","flute","halo","sutra","pluck","lowstring"] else .026
	var tune=pitch*(1.+jitter*sin((serial+which)*2.39996))
	var speed_db=clampf((rate-1.)*2.5,.0,5.5)
	var attenuation=depth*(.8 if priority>=4 else 2.7)
	# A metal edge and tuned resonances cut through dense action at lower levels.
	var trim=0.
	if name in ["ring","steel","thin","chime","bell","nick","wire","guard"]:trim=1.7
	if name in ["grip","sleeve","rake","rime","arc","slice"]:trim=1.2
	if name in ["petals","brocade","clear_pool","halo","sutra","glint"]:trim=1.5
	if name in ["effort","lowstring"]:trim=2.5
	var gain=level-attenuation-speed_db-trim
	best.length=wave.get_length()/tune
	best.level=gain
	best.score=priority
	best.since=clock
	player.stream=wave
	player.bus=channels[clampi(roundi(pan/.166)+4,0,8)]
	player.pitch_scale=tune
	player.volume_db=gain-(3. if priority<=2 and focus>0. else 0.)
	player.play()
	triggered.emit(name,pan,gain)

func foot(unit,pos,ground,finish=false):
	if not active or ended or clock-last_step<(.087 if finish else .154):return
	last_step=clock
	motion+=1
	var tag=MATERIAL[ground] if ground>=0 and ground<MATERIAL.size() else "earth"
	var force=-20. if finish else -24.5
	var side0=.05 if motion%2 else -.05
	play("sole",pos,force-(4.5 if tag=="water" else 0.),2,.79 if finish else .93+side0)
	play(tag,pos,force-(3. if tag in ["grass","water","snow"] else 6.5),2,.73 if finish else 1.0+side0)
	if motion%3==0 and not finish:play("sleeve",pos,-27.,1,.91)

func add(time,name,gain,travel=.0,priority=2,pitch=1.,spread=.0):
	plan.append([time,name,gain,travel,priority,pitch,spread])

func begin(pl):
	if not active or pl.impacts.is_empty():return
	serial+=1
	plan.clear()
	cursor=0
	used.clear()
	fallen.clear()
	lead_hit=false
	last_hit=-100.
	last_death=-100.
	var f=pl.impacts[0]
	action=pl.named_magic
	support=action<0 and pl.named_item<0
	var table="utility" if support else pl.pack+("_items" if pl.named_item>=0 else "")
	var number=f.code if support else pl.named_item if pl.named_item>=0 else action
	var key=table+"/"+str(number)
	repeat_run=repeat_run+1 if previous_key==key else 0
	previous_key=key
	sheet=score[table].get(str(number),{})
	if sheet.is_empty():
		push_warning("No combat score for "+key)
		sheet={"peak":"palm","body":"thud","notes":[]}
	hero=sheet.peak if PEAK.has(sheet.peak) else ""
	peak=PEAK.get(hero,sheet.peak)
	kind=sheet.body
	origin=pl.current.home
	target=f.target_feet
	direction=1. if target.x>=origin.x else -1.
	depth=clampf((.69-pl.scale.x)/.38,0.,1.)
	resolve_at=pl.phase_start+pl.cue_shift+pl.contact_frame
	var first=-resolve_at
	var release=pl.current.takeoff
	if f.sequence:
		release=maxf(release,f.hit-clampf(f.flight+4.+absf(f.sequence.swing)*.043,5.,19.))
	var wind=clampf(release-pl.contact_frame,first+1.,-3.)
	var approach=-maxf(5.,f.flight+3.)
	add(first,"sleeve",-23. if support else -20.,0.,2,.88+.06*(serial%3))
	if not support and (serial%6==1 or hero in ["dragon","yang","tai"]) and pl.named_item<0:
		add(maxf(first+1.,wind-9.),"effort",-26. if hero=="" else -22.,0.,1,.88)
	if f.code==33 and f.brushwork.num==30:
		hero="six"
		peak="through"
		kind="pierce"
		var timing=preload("res://combat/meridians.gd")
		add(maxf(first+1.,-49.),"gather",-10.,.0,3)
		for j in 6:
			add(timing.FIRE[j],"pulse"+str(j),[-10.,-15.,-10.,-14.,-17.,-14.][j],.04+.085*j,3 if j in [0,2] else 2,1.,direction*[-.22,.22,-.05,.33,.11,-.17][j])
		add(-12.,"edge",-13.,.62,3,1.08)
		add(6.,"jade",-17.5,1.,2,.667)
	elif hero!="":signature(first)
	else:
		var longest=1.
		for event in sheet.notes:
			if event[0].is_valid_int():longest=maxf(longest,-float(event[0]))
		for event in sheet.notes:
			var tick=0.
			match event[0]:
				"a":tick=first+1.
				"r":tick=wind
				"f":tick=approach
				_:
					tick=float(event[0])
					if tick<0.:tick*=minf(1.,(resolve_at-2.)/longest)
			var travel=event[5]
			if travel<0.:
				travel=0. if event[0] in ["a","r"] else clampf(1.+tick/maxf(13.,longest*1.21),0.,1.)
			var priority=1 if event[3]<=-14.5 else 2 if tick>0. else 3
			add(tick,event[1],event[3]-(1.6 if support else .0),travel,priority,event[2],event[4]*direction)
	if not support and pl.named_item<0:
		match f.brushwork.num:
			1,18,22,25,57,92:add(1.,"shock",-12.5,1.,3,.91)
			20,23,28,29,58:add(maxf(first+1.,-26.),"undertow_hd",-14.,.44,2,.94)
			19,26,49,60,61:add(maxf(first+1.,-10.),"edge",-16.,.69,2,1.23)
			24:add(maxf(first+1.,-27.),"jade",-18.,.31,2,.5)
		if f.sequence and action in [97,107,11]:add(maxf(first+1.,-27.),"undertow_hd",-12.,.43,2,.78 if action==107 else 1.17)
		# Answer gestures are tied to the leading impact only. The existing
		# hit mixer owns all secondary body contacts, including fast play.
		var gesture=preload("res://combat/repertoire.gd").resolve(f)
		match gesture:
			6:
				for j in 3:add(2.+4.*j,"pulse"+str([0,3,1][j]),-19.-j,1.,1,.73,.12*direction*(j-1))
			12:add(-5.,"shiver",-17.,.74,2,1.26)
			21:add(5.,"vacuum",-16.,.65,1,.79)
			35,48,233,310:add(4.,"fissure",-15.,1.,2,.87)
			39:add(-3.,"jade",-18.,.81,2,.83)
			54:add(4.,"hiss",-16.,1.,2,1.18)
			67:add(3.,"icewind",-19.,1.,1,1.43)
			73,87:add(-2.,"bamboo",-14.,.89,2,1.14)
			83:
				for j in 4:add(-7.+j*4.7,"star"+str([2,4,3,6][j]),-19.+.6*j,.61+j*.1,1,1.,.18*direction*(j-1))
			91:add(3.,"shock",-10.,1.,3,.77)
			214:add(6.,"rime",-16.,1.,2,1.12)
			218:add(1.,"through",-15.,1.,3,1.25)
			228:add(2.,"shock",-12.,1.,3,1.04)
			250,259:
				for j in 3:add(-4.+j*4.,"chop",-17.,.88,1,1.19-.12*j)
			253:add(3.,"cleave",-14.,1.,2,.88)
			257,296:add(2.,"windbell",-16.,1.,1,.86)
			268:add(5.,"swivel",-13.,.86,2,1.2)
			270:add(-2.,"through",-16.,1.,2,1.21)
			276:add(2.,"water",-15.,1.,2,1.14)
			282:add(1.,"chain",-13.,1.,2,.82)
			289,298,304:add(-11.,"undertow_hd",-15.,.41,2,.88)
			294:add(4.,"jade",-16.,1.,2,1.19)
			313:add(-5.,"hiss",-18.,.52,1,1.46)
	plan.sort_custom(func(x,y):return x[0]<y[0])

func signature(first):
	match hero:
		"dragon":
			add(first+1.,"dragon_in",-9.,.0,3)
			add(-36.,"dragon_sky",-7.6,.38,4,.94+.034*(serial%3))
			add(-14.,"draft",-10.,.77,2,.92)
		"dugu":
			add(first+1.,"dugu_draw",-12.5,.0,3)
			for j in 9:
				var spread=direction*(-1. if j%2 else 1.)*(.16+.018*j)
				add([-26.,-23.,-19.,-14.,-12.,-9.,-6.,-4.,-2.][j],"dugu_arc",[-14.,-21.,-19.,-15.,-21.,-19.,-16.,-21.,-12.][j],.12+.1*j,2 if j in [0,3,6,8] else 1,1.+.039*j,spread)
		"rose":
			add(maxf(first+2.,-41.),"filament",-10.,0.,3)
			add(-26.,"sleeve",-17.,0.,2,1.18)
			for i in 7:
				var d=direction*[-.3,.23,-.17,.35,-.25,.11,.4][i]
				var tone=["stitch","needle","stitch","dart","needle_flash","stitch","needle"][i]
				add([-19.,-16.,-13.,-11.,-8.,-5.,-3.][i],tone,-13.5 if i%3==0 else -18.,.06+i*.15,2 if i%3==0 else 1,.94+.042*i,d)
			add(5.,"petals",-10.5,1.,3,1.03,.26*direction)
			add(13.,"windbell",-18.,1.,1,.93,-.29*direction)
		"tai":
			add(first,"cloud_in",-9.,0.,3,1.,-.25*direction)
			add(-19.,"backwash",-11.,.28,3,1.11,.36*direction)
			add(-10.,"soft",-14.,.74,2,.87,-.29*direction)
			add(4.,"clear_pool",-10.5,1.,3)
		"yang":
			add(first,"yang_draw",-9.,0.,3)
			for i in 3:add(-17.+i*5.,"flare",-16.+i*1.8,.18+i*.28,2,1.+i*.09,.25*(i-1))
		"stars":
			add(maxf(first,-44.),"orbit",-15.,.1,3)
			for i in 7:
				var point=[-.42,-.25,-.13,.0,.17,.42,.34][i]*direction
				add(-37.+i*4.35,"star"+str(i),-15.+i*.4,.32+i*.08,2 if i in [0,3,6] else 1,1.,point)
			add(-14.,"reverse",-12.,.86,3)
			add(9.,"star3",-16.,.83,2,1.,.42*direction)
			add(15.,"star0",-20.,.75,1,1.,-.43*direction)

func tick(pl):
	if not active:return
	rate=maxf(.25,pl.rate*Engine.time_scale)
	var t=pl.elapsed-resolve_at
	while cursor<plan.size() and t+.05>=plan[cursor][0]:
		var e=plan[cursor]
		cursor+=1
		if (rate>2.1 and e[4]<3 and t-e[0]>3.) or (rate>=1.8 and e[4]==1 and e[1] in ["dugu_arc","needle","needle_flash","stitch","dart"]):continue
		play(e[1],origin.lerp(target,e[3]),e[2],e[4],e[5],e[6])
	if not pl.response.resolved:return
	if support:
		if t>=0. and not lead_hit:
			lead_hit=true
			play(peak,target,-8.5,4)
		return
	var due=[]
	var losses=[]
	for victim in pl.response.records.values():
		if victim.age<0.:continue
		if not used.has(victim.slot):
			used[victim.slot]=true
			if victim.value>0 and victim.code in ["hp","drain"]:due.append(victim)
		if victim.fatal and victim.age>=victim.tear and not fallen.has(victim.slot):
			fallen[victim.slot]=true
			losses.append(victim)
	if due.size()>1:due.sort_custom(func(x,y):return x.time<y.time or (x.time==y.time and x.fx.primary and not y.fx.primary))
	for j in due.size():
		var v=due[j]
		var p=v.actor.home
		var body=kind
		var drive=clampf((v.weight-.75)*3.5,-2.5,2.6)
		var compact=clock-last_hit<.085
		if not lead_hit:
			lead_hit=true
			focus=.26 if hero!="" or v.strong else .14
			var headroom=-6. if hero!="" else -7.5
			if peak in ["rime","thin","steel","coin","clack","cross","sting","bell","ring","board","arc","flick","filament"]:headroom-=1.8
			play(peak,p,headroom+drive*.44,5,1.+sin(repeat_run*1.73)*.044 if hero=="" else 1.)
			if hero=="six":play("shock",p,-13.5,3,1.26)
			if hero=="rose":play("needle_flash",p,-16.,3,.92)
			if hero=="stars":play("chime",p,-13.,3)
			if peak!=body:play(body,p,(-11.2 if hero!="" else -10.)+drive*.57,4,.94 if v.strong else 1.)
			if v.strong and peak not in ["dragon_land","yang_sun","blast","break","ground","boulder","thunder","dantian"]:
				play("land",p,-12.,3)
		elif j<3:
			var db=-11. if not compact else -16.
			if hero=="six":play("through",p,db-2.,2,1.+.067*used.size())
			if hero=="rose":
				play("stitch",p,db-.8,2,1.04)
				if not compact:play("petals",p,db-3.,2,1.14)
			elif hero=="yang" or v.fx.code==89:play("flare",p,db,2,.83)
			elif hero=="stars":play("star"+str((v.slot+serial)%7),p,db,2)
			play(body,p,db+drive*.43,3,1.1 if compact else .94)
		last_hit=clock
	for j in mini(2,losses.size()):
		var r=losses[j]
		var one=clock-last_death>.32
		if one:
			play("scatter",r.actor.home,-8. if pl.response.terminal else -12.,3,.91)
			play("motes",r.actor.home,-14.,2,.87)
		else:play("dust",r.actor.home,-17.,1)
		last_death=clock
	if not lead_hit and t>=0. and pl.response.records.is_empty():
		play("gust" if hero=="" else peak,target,-15.,3)
		lead_hit=true


# These actions settle synchronously inside the battle loop. They must never
# introduce an await, use gameplay RNG, or play when a prompt is cancelled.
func utility(key:String,pos:Vector2,item_name=""):
	if not active:return
	var lock=1.85 if key=="auto_rest" else .36 if key in ["rest","toxin"] else .12
	if soft_lock.get(key,-10.)+lock>clock:return
	soft_lock[key]=clock
	match key:
		"status":play("paper",pos,-21.,1,1.17)
		"auto":play("token",pos,-19.,2,1.26)
		"manual":play("clack",pos,-21.,2,.81)
		"wait":play("token",pos,-15.,2,.86)
		"auto_rest":
			play("soft",pos,-27.,1,.87)
			play("breath",pos,-30.,1,.94)
		"rest":
			play("breath",pos,-17.,2,.86)
			play("lowstring",pos,-21.,1,1.18)
		"toxin":play("hiss",pos,-24.,1,.78)
		"item":
			var form="pill"
			var suffix=item_name.strip_edges().right(1)
			if suffix!="":
				if suffix in "酒湯液粥":form="drink"
				elif suffix in "膏膠散":form="apply"
				elif suffix not in "丹丸":form="herb"
			match form:
				"drink":
					play("bottle",pos,-13.,2)
					play("sip",pos,-15.,2)
				"apply":
					play("jar",pos,-16.,2)
					play("mend",pos,-12.,2)
				"herb":
					play("leafwrap",pos,-13.,2)
					play("soft",pos,-17.,1)
				_:
					play("jar",pos,-12.,2)
					play("dew" if "毒" in item_name else "rise",pos,-18.,2)
		"level_up":play("rise",pos,-13.,2)
		"practice":play("paper",pos,-15.,2)
		"win":play("halo",pos,-15.,2)
		"loss":play("lowstring",pos,-16.,2,.82)
