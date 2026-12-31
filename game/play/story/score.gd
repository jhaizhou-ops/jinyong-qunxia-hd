extends RefCounted
# Keys are the original pack's dialogue numbers, not substring searches or global head IDs.
const Faces=preload("res://play/battle_art.gd")
const Relic=preload("res://play/story/relic.gd")
const Practice=preload("res://play/story/practice.gd")
const Acting=preload("res://play/story/performance.gd")
var plan=Acting.new()
var pending=[]
var interlude
var repetitions={}
var stone:Node3D
var stone_home:Transform3D
var stone_age=0.

# The white stone is already authored at the last liberty on the actual
# board. Set it down on Su Xinghe's objection, only after Xuzhu speaks.
func go_move(u,route):
	if u.place!=53 or not u.v.geo_nodes.has("g32"):return
	var edition=u.game.pack
	var act=route.active
	if not ((edition=="original" and act.id==534 and act.pos==7) or (edition=="dragon" and act.id==599 and act.pos==10)):return
	if stone or int(plan.cue[1]) not in [52,115]:return
	stone=u.v.geo_nodes.g32
	stone_home=stone.transform
	stone_age=0.
	stone.show()
	if u.game.still_panels:return
	if scene<0:start_view(u)
	stone.position.y+=.33
	key="last liberty"
	shot_seconds=0.
	var board=Vector2(15.16,28.18)
	var side=Vector2(cos(u.v.az),-sin(u.v.az))
	compose(u,u.v.az,1.04,
		{"point":board+side*.77,"span":5.12,"eye":-.32,"drop":0.},
		{"point":board,"span":4.35,"eye":.62,"drop":.25})

func clear_stone():
	if is_instance_valid(stone):
		stone.transform=stone_home
		stone.hide()
	stone=null

const Painting=preload("res://play/story/painting.gd")

func after_dialogue(u,beat):
	if u.world or u.classic or beat.is_empty():return
	if Painting.after_line(u,beat):
		await illustrate(u,"go")
	else:
		var route=u.game.story_route.active
		var key=Painting.lookup(u.game.pack,route.get("id",-1),beat[0])
		if key:await illustrate(u,key)

func after_receipt(u,q):
	if u.world or u.classic or q.count<=0:return
	var route=u.game.story_route.active
	if route.is_empty() or route.owned.has(q.item) or u.amount(q.item)<=0:return
	var key=Painting.lookup(u.game.pack,route.id,"item"+str(q.item))
	if key:await illustrate(u,key)

func illustrate(u,key):
	# Scope suppression to this script run; alternative responses in another
	# playthrough must remain independent. Never touch save data or game RNG.
	var route=u.game.story_route.active
	if not route.has("illustrations"):route.illustrations={}
	if route.illustrations.has(key):return
	route.illustrations[key]=true
	interlude=preload("res://play/story/interlude.gd").new()
	interlude.kind="last_liberty" if key=="go" else "illustration"
	u.game.ui.add_child(interlude)
	await interlude.show_painting(u,key)
	interlude.queue_free()
	interlude=null

func action(u,req):
	var code=int(req.begin) if req.has("begin") else int(req.events[0][1])
	var count=repetitions.get(code,0)
	repetitions[code]=count+1
	interlude=preload("res://play/story/interlude.gd").new()
	u.game.ui.add_child(interlude)
	u.game.ui.move_child(interlude,u.get_index())
	await interlude.show_action(u,req,count)
	interlude.queue_free()
	interlude=null

var special=false
var mood=""
var scene=-1
var line_id=-1
var previous={}
var key=""
var practice
var relic=Relic.new()
var parts=[]
var chapter=""
var shot_seconds=0.
var drift=0.
var breath=0.
var last_page=0
var framing={}
var shot_focus
var pending_reframe=false

func start_view(u):
	framing.clear()
	shot_focus=null
	pending_reframe=false
	scene=u.place
	var v=u.v
	previous={"az":v.az,"el":v.el,"width":v.width,"focus":v.focus}
	key=""
	shot_seconds=0.

func begin(u,q):
	var n=int(q.get("talk",-1))
	var route=u.game.story_route
	line_id=-1
	parts=[]
	last_page=-1
	plan.resolve(u,q,route)
	if u.world or u.classic or plan.cue.is_empty():return
	var eid=route.active.id
	# 破廟三條入口共用 557。第一戰後小蝦米已移到阿紫身旁，
	# 先放開戰前回看入口的平移鏡頭，再按新站位取景。
	if u.game.pack=="original" and u.place==62 and eid==557 and n==2097:
		u.v.focus=null
	special=u.game.pack=="original" and ((u.place==81 and eid==284 and n>=941 and n<=960) or (u.place==72 and eid==65) or (u.place==75 and eid in [466,469] and n in range(1579,1594)))
	chapter=plan.chapter
	mood=plan.cue[2]
	if not special:
		plan.exchange(u,route)
		if plan.tier in ["重場","敘事"]:plan.aim(u,self)
		if plan.tier=="重場":line_id=int(plan.cue[1])
		go_move(u,route)
		if u.game.pack=="dragon" and eid==285 and int(q.head)==13 and "可惜" in q.text:
			var pivot=q.text.find("但，")
			if pivot>0:parts=[q.text.left(pivot),q.text.substr(pivot)]
		return
	if scene<0:
		start_view(u)
		if scene==81:
			practice=Practice.new()
			u.game.ui.add_child(practice)
			u.game.ui.move_child(practice,u.get_index())
			practice.arrange(u)
	line_id=n
	last_page=-1
	parts=[]
	# Pause at the exact hinge of the line, preserving every original character.
	if n==225:
		var pivot=q.text.find("但，")
		if pivot>0:parts=[q.text.left(pivot),q.text.substr(pivot)]
	if n==954:
		var pivot=q.text.find("這劍法名")
		if pivot>0:parts=[q.text.left(pivot),q.text.substr(pivot)]
	cut(u,0)

func cut(u,part):
	var n=line_id
	var group="establish"
	var lens=9.8
	var angle=.97
	var pitch=.62
	var mix=.48
	if scene==81:
		angle=1.1
		pitch=.51
		if n>=945:group="recognition";lens=8.2;angle=1.03;mix=.36
		if n==949:group="ready";lens=9.7;mix=.65;pitch=.68
		if n>=950:group="rebuke";lens=7.2;mix=.18;angle=1.12
		if n>=953:group="insight";lens=7.65;mix=.64;angle=.94
		if n>=954:group="nine";lens=9.1;pitch=.56;mix=.58;angle=1.07
		if n>=957:group="legacy";lens=7.35;angle=.97;mix=.20
		if n==959:group="farewell";lens=8.4;mix=.32
		if n>=960:group="alone";lens=10.2;mix=.84
	elif scene==72:
		angle=1.19;pitch=.54;lens=8.8
		if n==225 and part==0:group="cry";lens=6.35;mix=.16;angle=1.39
		elif n in [225,226]:group="silence";lens=5.65;mix=.12;angle=1.19;pitch=.40
		elif n==227:group="relinquish";lens=7.6;mix=.35;angle=1.04;pitch=.59
	else:
		angle=.29;pitch=.76;lens=10.9
		if n>=1584:group="question";angle=.53;lens=8.15;mix=.26
		if n>=1590:group="oath";angle=.36;lens=6.7;mix=.15;pitch=.62
		if n>=1592:group="decision";angle=.58;lens=9.2;mix=.52;pitch=.82
		if n==1593:group="trust";angle=.48;lens=7.1;mix=.22;pitch=.72
	if key==group:return
	key=group
	shot_seconds=0.
	if u.game.still_panels:return
	var v=u.v
	var actor=Vector2(16,36) if scene==81 else (Vector2(15,39) if scene==72 else Vector2(25,12))
	var hero=Vector2(v.walker.hero.x,v.walker.hero.z)
	var other=Vector2(17.45,35.66) if scene==81 else hero
	var point=actor.lerp(other,mix)
	if scene==75:
		point.x+=.65 if group=="establish" else .15
	if scene==81 and group=="alone":point=other
	if scene!=75 and absf((hero-actor).x)>.8:angle*=.48
	# Keep the original camera on its side of the actors. Use camera-space
	# framing so a narrow display can still see the space between speakers.
	var az=v.az+angle_difference(v.az,angle)
	var eye=v.ground(point.x,point.y)+1.06
	var right=Vector2(cos(az),-sin(az))
	var narrow=lens*.76
	compose(u,az,pitch,
		{"point":point-right*(lens*.04),"span":lens,"eye":eye,"drop":.117 if scene==81 else .151},
		{"point":point-right*(narrow*.025),"span":narrow,"eye":eye,"drop":.117 if scene==81 else .126})

# Remember the shot that actually won the cut, not the latest spoken line:
# a held reverse shot can outlive its cue, speaker, side and page.
func compose(u,yaw,pitch,landscape,portrait):
	pending_reframe=false
	framing={"flat":landscape,"tall":portrait,"pitch":pitch}
	breath=yaw
	_project(u)

func _project(u):
	var v=u.v
	var lens=framing.tall if u.tall else framing.flat
	var aspect=clampf(float(v.render_size.x)/maxf(1.,v.render_size.y),.01,1.6)
	drift=lens.span
	v.el=framing.pitch
	shot_focus={"x":lens.point.x,"z":lens.point.y,
		"stage_height":lens.eye-lens.drop*(drift/aspect)/cos(v.el)}
	v.focus=shot_focus
	_push(v)

func _push(v):
	var t=smoothstep(.15,4.8,shot_seconds)
	v.width=drift*(1.-t*.055)
	v.az=breath+.055*t

func reframe(u):
	if scene<0 or scene!=u.place or framing.is_empty() or u.game.still_panels:return false
	if u.world or u.classic or not u.v:return false
	if interlude and interlude.waking:
		# The temporary action owns the view and will restore our old focus.
		pending_reframe=true
		return false
	var v=u.v
	# A manual pan, interlude or a different director owns its own focus.
	if not is_same(v.focus,shot_focus):return false
	_project(u)
	# The new projection is already active. Do not ease from a focus height
	# computed for the old aspect, even for the first rendered frame.
	v.S.span=v.width
	v.S.angle=v.az
	v.S.elev=v.el
	v.S.x=shot_focus.x
	v.S.z=shot_focus.z
	v.S.y=shot_focus.stage_height
	return true

func update(u,dt):
	if is_instance_valid(stone) and stone_age<.51 and not u.game.still_panels:
		stone_age+=dt
		var fall=clampf((stone_age-.24)/.27,0.,1.)
		stone.position.y=stone_home.origin.y+.33*(1.-fall*fall)
		u.v.shadow_dirty=true
		if stone_age>=.51:u.game.ensemble.foley.play("stone1",2,1.66,-3.)
	if u.page=="relic":
		relic.update(u,dt)
		return
	if scene<0 or u.page not in ["talk","hud"]:return
	if interlude and interlude.waking:return
	if pending_reframe:
		pending_reframe=false
		reframe(u)
	shot_seconds+=dt
	plan.linger+=dt
	if not u.game.still_panels and not key.is_empty():
		_push(u.v)
	if practice:practice.sync(u,dt)
	if u.page=="talk" and last_page!=u.text_page:
		last_page=u.text_page
		if special and line_id==225:cut(u,last_page)
		u.queue_redraw()

func release_view(u):
	framing.clear()
	shot_focus=null
	pending_reframe=false
	clear_stone()
	if scene>=0 and is_instance_valid(u.v):
		u.v.width=previous.width
		u.v.az=previous.az
		u.v.el=previous.el
		u.v.focus=previous.focus
	if is_instance_valid(practice):practice.dismiss()
	practice=null
	scene=-1
	line_id=-1
	key=""
	special=false
	parts.clear()
	plan.reset()

func finish(u):
	repetitions.clear()
	release_view(u)
	pending.clear()
	relic.close()

func reward(u,q):
	return not u.world and u.game.story_route.acquired(u,q)

func enqueue(u,id):
	var route=u.game.story_route
	route.active.claimed[id]=true
	pending.append({"item":id,"actor":-1,"magic":-1,"notes":[],"event":route.active.id})

func record_training(u,actor,magic):
	var route=u.game.story_route
	var book=int(route.rewards.manuals.get(str(magic),-1))
	for gift in pending:
		if gift.item==book:
			if gift.notes.size()<4:gift.notes.push_front(u.names.role[actor]+"　學會　"+u.names.magic[magic])
			return
	pending.append({"item":book,"actor":actor,"magic":magic,"notes":[],"event":route.active.id})

func can_merge(q):
	if pending.is_empty():return false
	return q.get("kind","") in ["learn_magic","iq","attack","speed","hp","mp"] and pending[-1].notes.size()<4

func merge_notice(u,q):
	var text=u.game._notice_text(q)
	var receipt=pending[-1]
	if q.kind=="learn_magic":
		var state=u.game.story_route.active
		if state.has("shown") and u.s.Rrole[q.role].Magic.has(q.magic):state.shown[q.magic]=true
		var bible=int(u.game.story_route.rewards.manuals.get(str(q.magic),-1))
		for gift in pending:
			if gift.item==bible:
				receipt=gift
				break
	if receipt.notes.size()<4:receipt.notes.append(text)
	u.history.append({"who":"傳功","text":text,"head":-1})
	if u.history.size()>100:u.history.pop_front()

func flush(u):
	if pending.is_empty():return
	if u.s.Where!=1 or not u.is_inside_tree():pending.clear();return
	if u.game.fade_rect and u.game.fade_rect.modulate.a>.9:
		await u.game._fade(0.)
	if practice:practice.dismiss();practice=null
	u.note_time=0.
	u.auto_read=false
	while not pending.is_empty():
		var gift=pending.pop_front()
		u.waiting=true
		u.go("relic")
		relic.open(u,gift)
		await u.answered
		relic.close()

func rehearse(u):
	if not practice:return
	await practice.strike(u)

# Save only identifiers and text, never textures or a live reference to the
# director. After event_end the last line can still be shown in offer/history.
func remember(u,entry):
	if not plan.cue:return
	var route=u.game.story_route.active
	if u.game.pack=="original" and u.place==70 and route.get("id")==691 and route.get("pos")==0:
		entry.waking=true
	entry.light=Acting.light(u.game.pack,u.place,u.game.story_route.active)
	entry.side=plan.side
	entry.accent=plan.hue
	if line_id>=0:entry.chapter=chapter
	if parts:
		entry.parts=parts.duplicate()
		entry.turn=entry.head==13 and "可惜" in entry.text
	if special and u.place==81:
		entry.pose={945:"release2",950:"gravity1",953:"gravity2",955:"release2",958:"release2",959:"release1"}.get(line_id,entry.pose)
		entry.highlight=line_id in [953,955]
	if special and u.place==75:entry.pose={1590:"gravity3",1593:"release3"}.get(line_id,entry.pose)
	if plan.pair and not special:
		var opposite=plan.pair[1-plan.side]
		entry.partner={"head":opposite,"pose":plan.seen[opposite]}
