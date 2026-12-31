extends Node2D
## Optional presenter for KysBattle (DOS). No save writes or combat RNG calls.
const Dragon=preload("res://combat/dragon/library.gd")
var pack="original"
const Fighter=preload("res://combat/fighter.gd")
const Art=preload("res://combat/technique.gd")
signal started(request_data)
signal settled(cycles)
var scene_ref
var delegate
var units={}
var impacts=[]
var victims=[]
var elapsed=0.
var limit=0.
var fps=60.
var current
var heal=false
var pending=false
var active=false
var generation=0
var named_magic=-1
var named_item=-1
var unit_at={}
var no_bank=[]
var voice=preload("res://combat/voice.gd").new()
var feedback_sound=preload("res://combat/hit_sound.gd").new()
var sound_sent=false
var cue_shift=0.
var sound_enabled=true
var legacy_audio=false
var mix=preload("res://combat/audio/mixer.gd").new()

const Warm=preload("res://combat/release/warm.gd")
var guards
var preparing

## 小蝦米（头像 0）打名字带「掌」的武功时，画面用双推掌那套（动作 0），规则、特效、时机仍按拳掌（动作 1）。
const PALMS={"original":[5,7,8,10,11,13,14,15,16,17,24,25],"dragon":[3,5,6,7,8,9,12,13,21,22,24,25,26]}
func cels(head:int,mode:int)->int:
	return 0 if head==0 and mode==1 and named_magic in PALMS.get(pack,[]) else -1

func anticipate(req):
	var b=scene_ref.get_ref()
	if b==null:return
	var slot=req.bnum
	var role=b.Brole[slot]
	var head=int(b.R(slot).HeadNum)
	var mode=0
	if named_magic>=0 and named_magic<b.save.Rmagic.size():
		var skill=b.save.Rmagic[named_magic]
		if skill.AmiNum==req.effect:mode=int(skill.MagicType)
	var face=clampi(role.Face,0,3)
	if pack=="dragon":
		if Dragon.actor(head,role.rnum)<0:return
		mode=Dragon.style(head,mode,role.rnum)
		head=Dragon.actor(head,role.rnum)
		if named_magic>=0:
			# Direction may change after the caster steps up to the new tile.
			var closest=10000
			var when=10000
			for i in b.BRoleAmount:
				var other=b.Brole[i]
				if other.Dead!=0 or other.Team==role.Team:continue
				var at=req.area[other.X*64+other.Y]
				var rank=absi(other.X-b.Ax)+absi(other.Y-b.Ay)
				if at<=0 or at>when or (at==when and rank>=closest):continue
				when=at
				closest=rank
				var dif=Vector2i(other.X-role.X,other.Y-role.Y)
				if absi(dif.x)>=absi(dif.y):face=0 if dif.x<0 else 3
				else:face=2 if dif.y<0 else 1
	if head<0 or (head<1000 and not Fighter.catalog.packs.has(str(head))):return
	preparing=Warm.new()
	var open_hand=cels(head,mode)
	preparing.pose(head,mode if open_hand<0 else open_hand,face)
	preparing.start(true)
	while preparing and not preparing.done():await get_tree().process_frame
	if preparing:preparing.finish()
	preparing=null

func scored():
	return battlefield and sound_enabled and not legacy_audio

var tail_ticks=0.

func _init():
	add_child(mix)
	add_child(voice)
	add_child(feedback_sound)

# The game stage leaves room between depth rows for each actor's local
# underlays and foreground strokes. The single-move theatre keeps its framing.
var battlefield=false
var response=preload("res://combat/hit_response.gd").new()
var awaiting_damage=false
var empty_followup=false
var tile_projector: Callable
var phase_start=0.
var contact_frame=0.
var last_cycles=0
var visible_bounds=Rect2()
var rate=1.

func bind(battle,project:Callable=Callable()):
	assert(scene_ref==null)
	scene_ref=weakref(battle)
	if battle.has_signal("support_performed"):battle.support_performed.connect(_support)
	delegate=battle.presenter
	battle.presenter=self
	tile_projector=project
	sync_units()

func unbind():
	for batch in [preparing,guards]:
		if batch:batch.discard()
	preparing=null
	guards=null
	cancel()
	if scene_ref!=null:
		var battle=scene_ref.get_ref()
		if battle!=null:
			if battle.has_signal("support_performed") and battle.support_performed.is_connected(_support):battle.support_performed.disconnect(_support)
			if battle.presenter==self:battle.presenter=delegate
	scene_ref=null
	delegate=null
	for id in units: units[id].queue_free()
	units.clear()

func _support(key,slot,item):
	if not scored() or not mix.active or scene_ref==null:return
	var b=scene_ref.get_ref()
	if b==null or slot<0 or slot>=b.BRoleAmount:return
	var r=b.Brole[slot]
	var label=""
	if item>=0 and delegate and delegate.get("game")!=null:label=delegate.game.names.item[item]
	var pos=project_cell(r.X,r.Y)
	if key=="rest" and (r.Auto!=0 or r.Team!=0):
		if visible_bounds.has_area() and not visible_bounds.has_point(pos):return
		key="auto_rest"
	mix.utility(key,pos,label)

func _exit_tree():
	unbind()

func project_cell(x:int,y:int):
	if tile_projector.is_valid():return tile_projector.call(x,y)
	return Vector2(144.*(y-x),72.*(x+y))

func sync_units():
	var battle=scene_ref.get_ref()
	if not battle:return
	unit_at.clear()
	# Turn order changes slots. Match the surviving performers by character
	# identity and consume one actor per entry, including repeated enemies.
	var roster={}
	for actor in units.values():
		if not roster.has(actor.identity):roster[actor.identity]=[]
		roster[actor.identity].append(actor)
	units.clear()
	for slot in battle.BRoleAmount:
		var role=battle.Brole[slot]
		if role.Dead!=0 or (battlefield and response.removed.has(role.rnum)):continue
		var head=int(battle.R(slot).HeadNum)
		var original_head=head
		if pack=="dragon":head=Dragon.actor(head,role.rnum)
		if head<0 or (head<1000 and not Fighter.catalog.packs.has(str(head))):
			head=original_head
			if not no_bank.has(head):no_bank.append(head)
			continue
		# The DOS turn list may reorder slots between requests. Recheck the occupant.
		var pos=project_cell(role.X,role.Y)
		var face=clampi(role.Face,0,3)
		if roster.has(role.rnum) and not roster[role.rnum].is_empty():
			units[slot]=roster[role.rnum].pop_front()
		else:
			var actor=Fighter.new()
			actor.identity=role.rnum
			add_child(actor)
			units[slot]=actor
		var a=units[slot]
		if a.head!=head or a.face!=face or a.keyframes.is_empty() or a.style!=int(Fighter.bank(head).keys()[0]):
			a.setup(head,-1,face,pos,20.,3,-1,true)
		a.clear_impact()
		a.home=pos
		a.sample(-99.)
		a.z_index=2+(role.X+role.Y)*(10 if battlefield else 1)
		a.react(Vector2.ZERO,-1.,0.,0.)
		a.light(pos,Color.WHITE,0.,0.)
		unit_at[role.X*64+role.Y]=slot
	for group in roster.values():
		for actor in group:
			actor.hide()
			actor.queue_free()

func cancel():
	generation+=1
	awaiting_damage=false
	response.clear()
	voice.stop()
	for fx in impacts:
		fx.visible=false
		fx.queue_free()
	impacts.clear()
	victims.clear()
	active=false
	if pending:
		pending=false
		settled.emit(last_cycles)

# The kernel still rolls and settles the second strike. If the first hit
# removed every defender from this same area there is nothing left to animate.
func spent_followup(req):
	if not battlefield or not active or not response.resolved or response.records.is_empty():return false
	if named_magic<0 or impacts.is_empty() or impacts[0].logical_magic!=named_magic:return false
	if units.get(req.bnum)!=current:return false
	var b=scene_ref.get_ref()
	if b.R(req.bnum).AttTwice<=0:return false
	for r in response.records.values():
		if not r.fatal:return false
		var victim=b.Brole[r.slot]
		if req.area[victim.X*64+victim.Y]<=0:return false
	for i in b.BRoleAmount:
		var other=b.Brole[i]
		if other.Dead!=0 or other.Team==b.Brole[req.bnum].Team or b.R(i).CurrentHP<=0:continue
		if req.area[other.X*64+other.Y]>0:return false
	return true

# Decode only the first visible pose of each distinct performer. The job
# receives frame records, never the battle, and overlaps audio setup. Join
# before sync_units() so the first frame and the presentation clock stay exact.
func _opening_guards():
	if not battlefield or not scene_ref:return null
	var battle=scene_ref.get_ref()
	if not battle:return null
	var batch=Warm.new()
	var selected:={}
	for slot in battle.BRoleAmount:
		var role=battle.Brole[slot]
		if role.Dead!=0:continue
		var head=int(battle.R(slot).HeadNum)
		if pack=="dragon":head=Dragon.actor(head,role.rnum)
		if head<0 or (head<1000 and not Fighter.catalog.packs.has(str(head))):continue
		var face:=clampi(role.Face,0,3)
		var key:=Vector2i(head,face)
		if selected.has(key):continue
		selected[key]=true
		batch.pose(head,-1,face,true)
	batch.start(true)
	return batch

func request(req:Dictionary):
	match req.type:
		"battle_begin":
			var opening=_opening_guards()
			if scored():mix.open(req.field,int(req.get("music",-1)))
			if opening:opening.finish()
			response.removed.clear()
			named_magic=-1
			named_item=-1
			show()
			sync_units()
			if battlefield:
				guards=Warm.new()
				var heads:={}
				for actor in units.values():heads[actor.head]=true
				for head in heads:
					for face in 4:guards.pose(head,-1,face,true)
				guards.start()
		"magic_name":
			named_magic=int(req.get("magic",-1))
			named_item=int(req.get("item",-1))
		"magic_animation":
			empty_followup=spent_followup(req)
			if empty_followup:
				named_magic=-1
				named_item=-1
				return null
			var extra=tail_ticks if named_magic<0 else minf(tail_ticks,12.)
			if battlefield and is_inside_tree():
				await anticipate(req)
				if not scene_ref:return null
			var ok=begin(req)
			named_magic=-1
			named_item=-1
			if ok:
				var turn=generation
				if battlefield and awaiting_damage:
					# AttackAction immediately follows this request with CalHurtRole
					# and hurt_numbers. Only run the wind-up before yielding to it.
					while active and generation==turn and elapsed<response.first-.05:
						await get_tree().process_frame
				else:
					await settled
					while turn==generation and active and elapsed<limit+extra and not battlefield:
						await get_tree().process_frame
				return null
		"hurt_numbers":
			if empty_followup:
				empty_followup=false
				return null
			if battlefield and awaiting_damage and active:
				awaiting_damage=false
				response.resolve(self,scene_ref.get_ref(),req.numbers)
				var turn=generation
				await settled
				if generation!=turn:return null
		"battle_move":
			cancel()
			sync_units()
		"battle_end":
			if scored():mix.utility("win" if req.get("win",false) else "loss",transform.affine_inverse()*get_viewport_rect().size*.5)
			mix.ended=true
			cancel()
			hide()
	if delegate!=null:return await delegate.request(req)
	return null

func begin(req:Dictionary):
	cancel()
	sync_units()
	var battle=scene_ref.get_ref()
	var slot=int(req.bnum)
	if battle==null or not units.has(slot):return false
	var visual=int(req.effect)
	var magic=named_magic
	var item=named_item
	if pack=="dragon":
		if magic>=0:
			var rec=Dragon.magic(magic)
			visual=int(rec.get("visual",visual))
			magic=int(rec.get("classic",-1))
		if item>=0:item=int(Dragon.score.items.get(str(item),-1))
	if not Fighter.catalog.effects.has(str(visual)) and (pack!="dragon" or not Dragon.sheets.has(str(visual))):return false
	var role=battle.Brole[slot]
	var row=battle.R(slot)
	var mode=0
	if named_magic>=0 and named_magic<battle.save.Rmagic.size():
		var move=battle.save.Rmagic[named_magic]
		if move.AmiNum==req.effect:mode=move.MagicType
	var targets=[]
	var earliest=100000
	var latest=0
	var preferred=Vector2i(battle.Ax,battle.Ay)
	heal=named_magic<0 and named_item<0 and req.effect in [0,36]
	for i in req.area.size():
		var time=int(req.area[i])
		if time<=0:continue
		var x=i>>6
		var y=i&63
		earliest=mini(earliest,time)
		latest=maxi(latest,time)
		var victim=unit_at.get(i,-1)
		if victim>=0 and ((battle.Brole[victim].Team==role.Team)!=heal):victim=-1
		var distance=absi(x-role.X)+absi(y-role.Y)
		var rank=absi(x-preferred.x)+absi(y-preferred.y)+(128 if victim<0 else 0)
		targets.append([x,y,distance,victim,rank,time])
	if targets.is_empty():return false
	# One origin for the flight. The kernel may schedule the closest
	# defender last. Always launch at the first real contact, then fan out.
	if (pack=="dragon" or magic==30) and named_magic>=0 and battlefield:
		targets.sort_custom(func(a,b):
			if (a[3]<0)!=(b[3]<0):return a[3]>=0
			if a[3]>=0 and a[5]!=b[5]:return a[5]<b[5]
			return a[4]<b[4])
	else:targets.sort_custom(func(a,b):return a[4]<b[4])
	current=units[slot]
	if pack=="dragon":mode=Dragon.style(row.HeadNum,mode,role.rnum)
	contact_frame=Fighter.catalog.effects[str(visual)].settle_frame if visual<=52 else Dragon.sheets[str(visual)].hit
	var aim=int(targets[0][2])
	var facing=clampi(role.Face,0,3)
	if pack=="dragon" and battlefield and named_magic>=0 and aim>0:
		var delta_cell=Vector2i(targets[0][0]-role.X,targets[0][1]-role.Y)
		if absi(delta_cell.x)>=absi(delta_cell.y):facing=0 if delta_cell.x<0 else 3
		else:facing=2 if delta_cell.y<0 else 1
	current.setup(current.head,mode,facing,current.home,contact_frame,aim,visual,false,cels(current.head,mode))
	# Area values are already randomized by KysBattle. Use their differences once.
	phase_start=-current.start
	limit=phase_start+contact_frame+2.*(latest-earliest)
	last_cycles=roundi(limit*.5)
	if not scored():voice.configure(visual,current.custom,magic,item)
	sound_sent=false
	elapsed=0.
	# Do not repeat the lead painting across every occupied tile. Keep
	# a few spatially separated echoes. Every victim still owns its hit,
	# time, lighting, status, number, ground disturbance and death.
	var population=0
	for row0 in targets:
		if row0[3]>=0:population+=1
	var dense=battlefield and population>=7 and not heal
	var accents=[]
	var budget=3 if population>12 else 4
	for i in targets.size():
		var t=targets[i]
		var at=project_cell(t[0],t[1])
		if visible_bounds.has_area() and not visible_bounds.grow(520.).has_point(at): continue
		var delay=(t[5]-earliest)*2.
		var fx=Art.new()
		add_child(fx)
		# Shadows, characters, contact sparks and transmitted waves are separate layers.
		fx.z_index=1+(t[0]+t[1])*(10 if battlefield else 1)
		fx.field_level=1. if i==0 or targets.size()<=3 else .64
		var target_height=units[t[3]].impact_height if t[3]>=0 else 217.
		fx.logical_magic=named_magic
		fx.floor_only=battlefield and i>0 and t[3]<0
		if dense and t[3]>=0:
			var near=false
			for point in accents:
				if point.distance_squared_to(at)<390.*390.:
					near=true
					break
			fx.local_only=i>0 and (near or accents.size()>=budget)
			if not fx.local_only:accents.append(at)
		fx.setup(current,at,visual,delay,i==0,target_height,pack=="dragon")
		fx.brushwork.num=magic
		fx.brushwork.item=item
		fx.brushwork.extent=targets.size()
		fx.brushwork.focus=t[3]>=0
		if battlefield:
			# Keep the original area and all its delays. Empty tiles are drawn by the
			# floor pass and never generate a second airburst on an ally.
			if i>0 and t[3]>=0:
				fx.emphasis=(.44 if population>12 else .52) if dense else (.73 if targets.size()<9 else .55)
				fx.field_level=minf(fx.field_level,fx.emphasis)
				fx.modulate.a=fx.emphasis
			if i==0 and t[3]<0 and targets.size()>1:
				fx.emphasis=.72
		if i>0 and not impacts.is_empty():
			impacts[0].brushwork.route.append([at,delay,t[3]>=0,target_height])
		impacts.append(fx)
		if t[3]>=0 and t[3]!=slot:
			victims.append([units[t[3]],delay,fx])
	cue_shift=impacts[0].delay if not impacts.is_empty() else 0.
	if pack=="dragon" and battlefield and named_magic>=0 and not impacts.is_empty():
		var lead=impacts[0]
		lead.formation=preload("res://combat/dragon/formation.gd").new()
		lead.add_child(lead.formation)
		lead.formation.configure(lead,impacts)
	if battlefield:
		awaiting_damage=named_magic>=0
		response.begin(self,battle,req)
	active=true
	pending=true
	if scored():mix.begin(self)
	started.emit(req)
	paint_clock()
	return true

func paint_clock():
	var t=elapsed-phase_start
	if t>=cue_shift-12. and not sound_sent:
		sound_sent=true
		if sound_enabled and not scored():voice.play((t+12.-cue_shift)/60.)
	# Keep the casting gesture through a delayed main cell without extending the DOS event.
	var body_tick=t
	if cue_shift>0. and not impacts.is_empty() and (impacts[0].formation or impacts[0].brushwork.num==30):
		# Stretch anticipation only. Keep hand speed and contact timing intact.
		var from=current.start
		var until=current.takeoff
		body_tick=t-cue_shift
		if body_tick<until:
			body_tick=lerpf(from,until,clampf((t-from)/maxf(.1,until+cue_shift-from),0.,1.))
	elif impacts.size()>1 and impacts[0].delay>0. and t>current.takeoff:
		var hold=impacts[0].delay
		var useful=maxf(1.,contact_frame-current.takeoff)
		body_tick=t-hold if t>contact_frame+hold else current.takeoff+(t-current.takeoff)*useful/(useful+hold)
	if impacts and impacts[0].brushwork.num==30 and current.head==53:
		var gap=0.
		for r in victims:gap=maxf(gap,r[1]-cue_shift)
		if body_tick>contact_frame-6.:
			# The last finger is still driving through the rear rank.
			body_tick-=minf(gap*.84,(body_tick-contact_frame+6.)*.68)
	current.sample(body_tick)
	if impacts and battlefield and delegate and delegate.get("preferences")!=null:
		impacts[0].simplified=delegate.director.daylight.engine_lite
		impacts[0].light_limit=.55 if delegate.preferences.values[2]==1 else 1.
	var top=null
	for fx in impacts:
		fx.sample(t)
		if top==null or fx.light>top.light:top=fx
	if not impacts.is_empty() and impacts[0].formation:impacts[0].formation.advance()
	if impacts and impacts[0].master:
		var lead=impacts[0]
		var stroke=lead.master
		var front=current.z_index
		for hit in victims:front=maxi(front,hit[0].z_index)
		stroke.z_as_relative=false
		stroke.z_index=front+6
	if top:current.light(top.lamp,top.tint,top.light,top.dim)
	for entry in victims:
		var a=entry[0]
		var f=entry[2]
		var dt=t-entry[1]-contact_frame
		var kick=0.
		var flash=0.
		if not battlefield and not heal and f.leading_time>=0. and f.leading_push>0.:
			kick=18.*(1.-exp(-1.1*f.leading_time))*f.leading_push
			flash=f.leading_push*.31
		if not battlefield and not heal and dt>=0.:
			kick=32.*(1.-exp(-dt*1.1))*exp(-dt*.16)
			flash=1.-smoothstep(0.,7.,dt)
		a.position=a.home
		a.react(f.dir,dt,kick,0. if heal or battlefield else 1.)
		a.light(f.lamp,f.tint,f.light,f.dim,flash*f.path_fx.flash_gain,f.legend)
	if battlefield:response.sample(self)
	if scored():mix.tick(self)

func _process(delta):
	if guards and guards.done() and guards.finish(5):guards=null
	if not active:return
	var gen=generation
	var step=delta*fps*rate
	if battlefield:
		elapsed=response.advance(elapsed,step)
	else:elapsed+=step
	paint_clock()
	var finish=response.finish if battlefield else limit
	if pending and not awaiting_damage and elapsed>=finish:
		pending=false
		settled.emit(last_cycles)
		if gen!=generation:return
	if elapsed>=finish+(2. if battlefield else 52.):
		cancel()
		sync_units()
