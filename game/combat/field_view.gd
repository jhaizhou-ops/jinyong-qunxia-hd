extends RefCounted
## Presentation only. Grid positions, action clocks and damage come from KysBattle.
const Binding=preload("res://play/folio/binding.gd")
const Arena=preload("res://combat/arena.gd")
const PITCH=202.
var screen=Vector2(1280,720)
var anchor=Vector2(640,378)
const FRIEND=Color("85ead5")
const FOE=Color("ff9a78")
const GOLD=Color("ffdd98")
const INK=Color("101c20")
var daylight=preload("res://combat/release/illumination.gd").new()
var floor_view=Arena.new()
var life=preload("res://combat/field_life.gd").new()
var target=Vector2.ZERO
var previous=Vector2.ZERO
var zoom=.5
var old_zoom=.5
var duration=1.
var travel=1.
var casting=false
var secondaries=[]
var engaged=[]
var attacker=-1
var actor_name=""
var focus=0.
var names=JSON.parse_string(FileAccess.get_file_as_string("res://core/data_dos/names.json")).role
var panel=false
# Replay diagnostics run on demand. Layout already checks every candidate
# against these rectangles as it places it.
var actual_overlap:int:
	get:
		var overlaps:=0
		for j in label_boxes.size():
			var box:Rect2=label_boxes[j]
			for k in j:
				if box.intersects(label_boxes[k]):overlaps+=1
		return overlaps
var damage_overlap=0
var vitals=preload("res://combat/vitals.gd").new()
var label_boxes=[]
var info_area=Rect2()
var plate_cache={}
var placed_bars={}
var placed_names={}
var status_queue=[]
var damage_slots={}
var reserved_boxes=[]
var header_rect=Rect2()
var counter_area=Rect2()
var counter_text=""
var touch_tags={}
var hit_boxes=[]
var moved=-1
var shot=1
var wide=false
var idle=0.
var arc=0.
const STEADY_SCALE=.30
var steady_scale=STEADY_SCALE
var manual_view=false

static func cell(x:int,y:int):
	return Vector2(y-x,(x+y)*.5)*PITCH

static func inverse(point:Vector2):
	return Vector2i(roundi((point.y-.5*point.x)/PITCH),roundi((point.y+.5*point.x)/PITCH))

func setup(stage):
	## 两版都用游戏当前的人名表：里面的主角名是玩家起的名字（game._apply_hero_name），原版原先直读 names.json，战斗里主角又变回「徐小俠」（12-20 玩家反馈）
	var game_names=stage.get("game")
	if game_names and game_names.get("names"):names=game_names.names.role
	stage.add_child(floor_view)
	stage.player.battlefield=true
	stage.player.add_child(life)

func begin(stage,field):
	if stage.get("underlay") and stage.underlay.owner_ref:floor_view.source=stage.underlay.owner_ref.get_ref()
	if stage.game is Node and stage.game.has_method("_battle"):
		floor_view.context=stage.battle.save.CurScene
	floor_view.configure(stage.battle,field,stage.get("pack")=="dragon")
	daylight.configure(floor_view,field)
	life.bind(stage,floor_view,field,PITCH)
	overview(stage,true)

func name_of(stage,i):
	var r=stage.battle.Brole[i].rnum
	if r>=0 and r<names.size():return str(names[r]).strip_edges()
	return ""

func aim(stage,box,max_zoom,time,instant=false):
	screen=stage.extent
	anchor=screen*.5+Vector2(0.,18.)
	var play=Rect2(Vector2(stage.safe.x,stage.safe.y),screen-Vector2(stage.safe.x+stage.safe.z,stage.safe.y+stage.safe.w))
	if panel:
		if stage.touch:
			var reserve=452. if screen.x-stage.safe.x-stage.safe.z<1114. else 234.
			if stage.ui_box and stage.ui_box.is_visible_in_tree():reserve=stage.ui_box.size.y+12.
			play.size.y-=reserve
		else:play.size.x-=stage.CommandPanel.W+24.
	stage.gestures.reset()
	var width=play.size.x-(58. if panel else 108.)
	var height=play.size.y-(105. if panel and stage.touch else 140.)
	zoom=minf(max_zoom,minf(width/box.size.x,maxf(130.,height)/box.size.y))
	target=box.get_center()+(screen*.5-play.get_center())/zoom
	# Start from the visible frame, including any manual pinch or pan.
	var pl=stage.player
	old_zoom=maxf(.01,pl.scale.x)
	previous=pl.transform.affine_inverse()*anchor
	if panel and not instant:
		var distance=previous.distance_to(target)*minf(zoom,old_zoom)
		var change=absf(log(zoom/old_zoom))
		time=clampf(9.+.023*distance+16.*change,10.,41.)
	travel=1. if instant else .0
	duration=maxf(1.,time)
	arc=.0
	idle=.0
	if instant:apply_frame(stage)

func apply_frame(stage):
	stage.camera=target
	stage.scale_by=zoom
	stage.player.scale=Vector2.ONE*zoom
	stage.player.position=anchor-target*zoom

# A finger already on the field owns the framing until it is released.
# Preserve the current interpolation sample instead of finishing a zoom
# underneath a stationary fingertip.
func hold_frame(stage):
	if not panel or travel>=1.:return
	previous=stage.camera
	target=stage.camera
	old_zoom=stage.scale_by
	zoom=stage.scale_by
	travel=1.
	arc=0.

func bounds(at):
	return Rect2(at-Vector2(218,449),Vector2(436,534))

func actor_bounds(a):
	var rect=bounds(a.home)
	return rect.expand(a.home-Vector2(0.,a.crown+36.))

# The scale belongs to the player for the entire battle. Keep a subject still
# inside the inset, and pan only when a panel or the screen edge hides it.
func steady_frame(stage,feet,instant=false):
	screen=stage.extent
	anchor=screen*.5+Vector2(0.,18.)
	var play=Rect2(Vector2(0.,stage.safe.y+61.),screen-Vector2(0.,stage.safe.y+61.))
	if panel and stage.ui_box and stage.ui_box.is_visible_in_tree():
		play=stage.gestures.frame(stage)
	zoom=steady_scale
	old_zoom=zoom
	arc=0.
	idle=0.
	previous=stage.camera
	var subject=feet-Vector2(0.,182.)
	var half=play.size*.5
	var margin=Vector2(155.,267.)*zoom+Vector2(20.,16.)
	var room=(half-margin).max(Vector2.ZERO)
	var desired=subject+(anchor-play.get_center())/zoom
	var delta=(desired-previous)*zoom
	target=previous
	if instant or absf(delta.x)>room.x or absf(delta.y)>room.y:
		target=desired if instant else desired-delta.clamp(-room*.55,room*.55)/zoom
	duration=clampf(10.+.025*previous.distance_to(target)*zoom,10.,32.)
	travel=1. if instant or previous.is_equal_approx(target) else 0.
	if instant:apply_frame(stage)

func navigate_steady(stage,a,b,amount):
	# Keep the point under the fingers fixed, even when a panel changes size.
	var world=stage.player.transform.affine_inverse()*a
	steady_scale=clampf(steady_scale*amount,.04,.80)
	var center=world+(anchor-b)/steady_scale
	var region=bounds(stage.player.units.values()[0].home)
	for actor in stage.player.units.values():region=region.merge(actor_bounds(actor))
	for c in stage.pick_cells:region=region.expand(cell(c.x,c.y))
	var shift=(anchor-stage.gestures.frame(stage).get_center())/steady_scale
	target=(center-shift).clamp(region.position,region.end)+shift
	manual_view=true
	previous=target
	zoom=steady_scale
	old_zoom=zoom
	travel=1.
	apply_frame(stage)

func overview(stage,instant=false,manual=false,unit=-1):
	casting=false
	panel=manual
	attacker=-1
	engaged.clear()
	secondaries.clear()
	if stage.player.units.is_empty():return
	if stage.preferences.values[0]==1:
		# Stay on the last action until a turn or movement needs the camera.
		if not manual and not instant and unit<0:return
		var units=stage.player.units
		var actor=units.get(unit if unit>=0 else stage.acting,units.values()[0])
		var feet=actor.home
		if manual and stage.hover in stage.pick_cells and not stage.targeting.movement:
			feet=cell(stage.hover.x,stage.hover.y)
		steady_frame(stage,feet,instant)
		return
	var box=actor_bounds(stage.player.units.values()[0])
	for a in stage.player.units.values():box=box.merge(actor_bounds(a))
	if manual and not stage.pick_cells.is_empty():
		# A short-range skill warrants a closer view. Keep every possible
		# aim and the affected actors in frame, including the ends of a line.
		if not stage.targeting.movement and stage.player.units.has(stage.acting):
			box=actor_bounds(stage.player.units[stage.acting])
			for a in stage.player.units.values():
				var offset=inverse(a.home)-stage.targeting.origin
				var extra=stage.targeting.radius if stage.targeting.area==3 else 0
				if maxi(0,absi(offset.x)-extra)+maxi(0,absi(offset.y)-extra)<=stage.targeting.span:
					box=box.merge(actor_bounds(a))
		for area in stage.pick_cells:
			var center=cell(area.x,area.y)
			var extend=1.
			if stage.targeting.area==3:extend+=minf(2.,stage.targeting.radius)
			elif stage.targeting.area in [1,2]:extend+=stage.targeting.span
			var corner=Vector2(PITCH,PITCH*.5)*extend
			box=box.merge(Rect2(center-corner,corner*2.))
	# Establish the surrounding courtyard at the start. Action framing still
	# keeps the caster and occupied cells at fighting distance.
	if instant and not manual:
		box=box.grow_individual(404.,290.,404.,233.)
		if floor_view.site and not floor_view.venue.direct:
			var margin=clampf(1.-maxf(box.size.x/7600.,box.size.y/4300.),.0,1.)
			box=box.grow_individual(620.,830.,620.,312.) if margin>.43 else box.grow_individual(306.,334.,306.,169.)
	var distance=stage.camera.distance_to(box.get_center())*stage.scale_by
	aim(stage,box,.77,clampf(24.+.036*distance,24.,51.),instant)

func action(stage,req):
	var pl=stage.player
	moved=-1
	panel=false
	casting=true
	attacker=int(req.bnum)
	actor_name=name_of(stage,attacker)
	engaged=[pl.current]
	secondaries.clear()
	var steady=stage.preferences.values[0]==1
	var box=actor_bounds(pl.current)
	var first=pl.phase_start+pl.contact_frame+pl.cue_shift
	for v in pl.victims:
		if v[0] not in engaged:engaged.append(v[0])
		if not steady:box=box.merge(actor_bounds(v[0]))
		first=minf(first,pl.phase_start+pl.contact_frame+v[1])
	for fx in pl.impacts:
		fx.surface_id=life.ground(inverse(fx.target_feet)) if life.configured else -1
		if fx.floor_only:continue
		if not fx.primary:secondaries.append(fx)
		if not steady:box=box.merge(fx.envelope()).merge(bounds(fx.target_feet))
	var main=pl.impacts[0]
	var area=pl.impacts.size()>5
	wide=area
	if steady:
		shot=0
		steady_frame(stage,pl.victims[0][0].home if pl.victims else main.target_feet)
		duration=minf(duration,maxf(first-1.,14.))
		return
	if main.formation:box=box.merge(main.formation.bounds())
	shot=2 if area or main.formation or main.brushwork.num in [25,26,58,88] else 1
	if pl.heal or pl.named_item>=0 or (pl.named_magic<0 and not area):shot=0
	if pl.victims.size()>=7:
		# Include neighbours already at the edge of a group shot. Never zoom
		# out for an isolated spectator on the other side of the field.
		var vicinity=box.grow(220.)
		for actor in pl.units.values():
			if vicinity.has_point(actor.home):
				box=box.expand(actor.home-Vector2(0.,actor.crown+12.))
				box=box.expand(actor.home)

	# Reach the shot before the earliest occupied cell is hit, even when the
	# main effect fires later than some of the secondary figures.
	var pan=stage.camera.distance_to(box.get_center())*(stage.scale_by+.53)*.5
	var lead=clampf(24.+pan*.048,14.,minf(52.,maxf(first-1.,14.)))
	if shot==0:box=box.grow(105.)
	aim(stage,box,.57 if shot==0 else .65 if area else .69,lead)
	# Use the existing wind-up, reserving tighter shots for longer beats.
	var room=clampf(first-1.,14.,58.)
	duration=minf(room,maxf(duration,32.*absf(log(zoom/old_zoom))))
	zoom=minf(zoom,maxf(.38,old_zoom*exp(.033*duration)))
	arc=smoothstep(220.,1050.,pan)*[.0,.065,.105][shot]

func update(stage,delta):
	var pl=stage.player
	var on=pl.active and not pl.impacts.is_empty()
	if casting and not on and stage.figures.is_empty() and not pl.preparing:
		idle+=delta*60.
		if idle>14.:overview(stage)
	# Cap only the camera interpolation step after a long frame. The
	# damage schedule remains on the unmodified presentation clock.
	travel=minf(1.,travel+minf(delta,.043)*60./duration)
	var q=smoothstep(.0,1.,travel)
	# A constant-rate middle with short eased shoulders limits peak zoom speed.
	var blend=clampf((travel-.085)/.83,.0,1.)
	if travel<.17:blend=travel*travel/(.34*.83)
	elif travel>.83:blend=1.-(1.-travel)*(1.-travel)/(.34*.83)
	# Longer handoffs pull back through the middle of the pan. Use time
	# already available in the wind-up and lock framing across all arrivals.
	# Equal perceived steps at both ends of a long pull-back. Cross the
	# distance while the field is wide, not at the tightest magnification.
	var ratio=zoom/maxf(.01,old_zoom)
	stage.scale_by=old_zoom*pow(ratio,blend)*(1.-arc*sin(q*PI))
	var u=q*sqrt(ratio)
	stage.camera=previous.lerp(target,u/maxf(.001,1.-q+u))
	var pulse=0.
	var shock=0.
	var offset=Vector2.ZERO
	var lead=pl.impacts[0] if on else null
	var power=0.
	var dim=0.
	var lamp=Vector2.ZERO
	var color=Color.WHITE
	var center=anchor
	var active_weight=0.
	if on:
		var age=lead.age
		var group=pl.impacts.size()>5
		active_weight=smoothstep(0.,10.,pl.elapsed)*(1.-smoothstep(pl.limit+5.,pl.limit+32.,pl.elapsed))
		dim=lead.dim
		power=lead.light
		lamp=lead.lamp
		color=lead.tint
		for fx in secondaries:
			dim=maxf(dim,fx.dim*.78)
			if fx.light>power+.13:
				lamp=fx.lamp
				power=fx.light
				color=fx.tint
		var reaction=pl.response
		var impact_age=pl.elapsed-reaction.stop_at
		if reaction.heavy>0. and impact_age>=0.:
			# Short directional damped recoil, with only one impulse per cast.
			var dt=impact_age+reaction.stuck
			var force=1.19 if reaction.terminal else clampf(reaction.heavy*.9,.41,1.09)
			shock=force*(1.-smoothstep(0.,11.,dt))
			pulse=shock*(.022 if reaction.terminal else .012)
			offset=(-lead.dir*cos(dt*1.13)+Vector2.UP*sin(dt*1.68)*.53)*shock*3.9
			if reaction.terminal and stage.preferences.values[0]!=1:
				var resolve=smoothstep(.0,5.,dt)*(1.-smoothstep(10.,39.,impact_age))
				pulse+=resolve*.041
				dim=maxf(dim,resolve*.96)
				stage.camera+=((lead.dest-target)*.044)*resolve
		if lead.brushwork.num==30 and shot>0 and casting:
			# Push toward the extended hand, glide once along the line.
			var intake=smoothstep(0.,.82,travel)*(1.-smoothstep(-24.,-4.,age))
			var follow=smoothstep(-17.,9.,age)*(1.-smoothstep(10.,34.,age))
			var last=lead.dest
			for other in secondaries:
				if other.brushwork.focus and other.target_feet.distance_to(pl.current.home)>last.distance_to(pl.current.home):last=other.dest
			stage.camera+=(pl.current.home+pl.current.emission-target)*.114*intake+(last-target)*.087*follow
			stage.scale_by*=1.+.077*intake+.021*follow
		elif lead.master and shot>0 and casting and not wide:
			var punch=lead.brushwork.num in [1,18,22,25,57,92]
			var inhale=smoothstep(-26.,-8.,age)*(1.-smoothstep(-7.,4.,age))
			var turn=smoothstep(.0,9.,age)*(1.-smoothstep(10.,29.,age))
			var drag=lead.brushwork.num in [28,29]
			var pull=-.056 if drag else .046
			stage.camera+=(lead.dest-target)*pull*turn
			stage.scale_by*=1.+(.041 if punch else .021)*inhale+(.032 if drag else -.013)*turn
		elif wide and casting and shot==2:
			var gather=smoothstep(0.,1.,q)*(1.-smoothstep(-24.,0.,age))
			var settle=smoothstep(0.,19.,age)*(1.-smoothstep(pl.limit+2.,pl.limit+30.,pl.elapsed))
			var amplitude=.42 if pl.victims.size()>=7 else 1.
			stage.scale_by*=1.+amplitude*(-.068*gather+.038*settle)
			stage.camera+=(pl.current.home-target)*.061*gather+(lead.dest-target)*.034*settle
		if lead.formation and shot==2 and lead.brushwork.num!=30:
			# One small breath for the whole volley, never a jump per target.
			var ensemble=lead.formation
			var strength=ensemble.weight*(.53 if pl.victims.size()>=7 else 1.)
			var inhale=smoothstep(-18.,-4.,age)*(1.-smoothstep(-4.,3.,age))
			var exhale=smoothstep(-2.,6.,age)*(1.-smoothstep(7.,30.+ensemble.tail,age))
			stage.scale_by*=1.+strength*(.028*inhale-.034*exhale)
			stage.camera+=(ensemble.middle-stage.camera)*strength*exhale*.053
			dim=maxf(dim,strength*(inhale*.91+exhale*.76))
		if pl.victims.size()>=7:
			# Keep reflected local light on each victim, but avoid swinging
			# the screen bloom between successive distant secondary targets.
			power=minf(.83,power)
		focus=active_weight*(.93 if group else .77)
	else:
		focus=0.
	if stage.preferences.values[1]==1 or stage.preferences.values[0]==1:
		offset=Vector2.ZERO
		shock=0.
		pulse=0.
	if stage.preferences.values[2]==1:
		shock*=.21
		power*=.34
		dim*=.63
	pl.scale=Vector2.ONE*stage.scale_by*(1.+pulse)
	pl.position=anchor-stage.camera*pl.scale+offset
	if panel and stage.controls_open() and stage.gestures.zoom>1.:
		var midpoint=stage.gestures.frame(stage).get_center()
		pl.position=midpoint+(pl.position-midpoint)*stage.gestures.zoom+stage.gestures.offset
		pl.scale*=stage.gestures.zoom
	var wake_gain=0.
	if on:
		center=pl.transform*lead.dest
		if lead.brushwork.num==30 and lead.master:
			center=pl.transform*lead.master.tip
			stage.lens.set_shader_parameter("wake_origin",(pl.transform*lead.master.muzzle)/screen)
			wake_gain=lead.master.brightness*smoothstep(-23.,-14.,lead.age)*(1.-smoothstep(lead.master.tail_time+2.,lead.master.tail_time+12.,lead.age))
			if stage.preferences.values[2]==1:dim*=.85
		lamp=pl.transform*lamp
		stage.lens.set_shader_parameter("source",center/screen)
		stage.lens.set_shader_parameter("radius",lead.radius*pl.scale.x)
		stage.lens.set_shader_parameter("direction",lead.dir)
	stage.lens.set_shader_parameter("wake_gain",wake_gain)
	stage.post.visible=(shock>.001 or power>.001) and stage.preferences.resolution!=2
	stage.lens.set_shader_parameter("shock",shock*.83)
	stage.lens.set_shader_parameter("strength",minf(.79,power*(.42 if floor_view.bright else .68)))
	floor_view.illuminate(pl,PITCH,stage.clock,center,lamp,color,minf(power,1.),maxf(dim,focus*.81))
	daylight.lights(pl,floor_view)
	for i in pl.units:
		var actor=pl.units[i]
		daylight.subject(actor,stage,i)
		var passive=on and actor not in engaged
		if floor_view.site and floor_view.venue.direct:floor_view.site.actor_depth(actor,screen,PITCH,actor in engaged or stage.picking)
		var opacity=1.
		if passive:
			for key in engaged:
				if not is_instance_valid(key):continue
				var rel=actor.position-key.home
				if rel.y>0. and rel.y<401. and absf(rel.x)<213.:
					var occlusion=(1.-smoothstep(75.,220.,absf(rel.x)))*(1.-smoothstep(262.,416.,rel.y))
					opacity=minf(opacity,1.-active_weight*occlusion*.69)
		actor.material_body.set_shader_parameter("presence",opacity)
		var shade=focus if passive else 0.
		if on and pl.victims.size()>=7 and actor!=pl.current:
			var hit=pl.response.records.get(i)
			if hit:
				# Give the moving wave a visible leading edge in a crowd.
				var highlight=smoothstep(-7.,1.,hit.age)*(1.-smoothstep(4.,16.,hit.age))
				shade=active_weight*(.52-.48*highlight)
		actor.material_body.set_shader_parameter("shade_back",shade)

func shadows(stage):
	var pl=stage.player
	if not pl.visible:return
	for i in pl.units:
		var a=pl.units[i]
		var shadow=pl.response.shadow(i)
		if shadow<=.01:continue
		var pos=pl.transform*(a.position+Vector2.DOWN*a.foot_lift)
		if not Rect2(Vector2(-145,-90),screen+Vector2(290,180)).has_point(pos):continue
		daylight.contact(stage,a,shadow)
		stage.draw_set_transform(pos,0.,Vector2(1.,.34)*pl.scale)
		if a==pl.current and pl.active or i==moved or (panel and i==(stage.inspected if stage.inspected>=0 else stage.acting)):
			var tint=FRIEND if stage.battle.Brole[i].Team==0 else FOE
			Binding.arc(stage,Vector2.ZERO,120.,0.,TAU,48,Color(tint,.84),5.)
	if stage.picking or stage.preview_cross:
		for slot in stage.targeting.hits:
			if not pl.units.has(slot):continue
			var at=pl.transform*pl.units[slot].home
			stage.draw_set_transform(at,0.,Vector2(1.,.41)*pl.scale)
			Binding.arc(stage,Vector2.ZERO,137.,0.,TAU,45,Color("ffbc6d"),7.)
	if not pl.active or pl.impacts.is_empty():return
	var key=pl.impacts[0]
	if key.formation:return
	# Let the cells pulse along the floor. Affected people own the full sprites.
	for fx in pl.impacts:
		if not fx.floor_only:continue
		var t=fx.age
		if t< -5. or t>13.:continue
		var at=pl.transform*fx.target_feet
		if not Rect2(Vector2(-99,-87),screen+Vector2(198,174)).has_point(at):continue
		stage.draw_set_transform(at,0.,pl.scale*Vector2(1.,.46))
		var alpha=smoothstep(-5.,1.,t)*(1.-smoothstep(1.,13.,t))
		for j in 4:
			Binding.disc(stage,Vector2.ZERO,118.-j*23.,Color(key.tint,alpha*.047))

func occupied(rect:Rect2,boxes:Array) -> bool:
	for other in boxes:
		if rect.intersects(other):return true
	return false

func top_of(actor):
	if not actor.fit.is_empty():
		# A stable anatomical cap avoids tracking a raised blade or flapping cape.
		return actor.crown+13.
	# Pose texture bounds include weapons; limit the extent to avoid following
	# the tip of a raised sword or a single stray opaque pixel.
	var body=actor.body
	var mat=actor.material_body
	var origin=mat.get_shader_parameter("origin")
	var factor=mat.get_shader_parameter("scale_art")
	var beast=actor.spec.mode=="beast"
	var h=(origin.y*factor*body.scale.y-body.position.y) if origin!=null and factor!=null else 410.
	return clampf(h,182. if beast else 382.,339. if beast else 458.)

func plate_point(stage,i):
	if plate_cache.has(i):return plate_cache[i]
	var a=stage.player.units[i]
	var top=stage.player.transform*(a.home+Vector2.UP*top_of(a))
	if i==moved:top=stage.player.transform*(a.position+Vector2.UP*top_of(a))
	return top-Vector2(0.,6.)

func stamp(stage,box,word,ink):
	var cv=stage.overlay
	Binding.tag(cv,box)
	var font=stage.font if stage.font_available else ThemeDB.fallback_font
	cv.draw_string(font,box.position+Vector2(0,14.),word,HORIZONTAL_ALIGNMENT_CENTER,box.size.x,14,ink)

func place(stage,rect,shifts):
	for y in shifts:
		var candidate=Rect2(rect.position+Vector2(0.,y),rect.size)
		if not info_area.encloses(candidate):continue
		if panel and not stage.map_area().encloses(candidate):continue
		if occupied(candidate,label_boxes) or occupied(candidate,hit_boxes):continue
		if occupied(candidate,reserved_boxes):continue
		if panel and (candidate.intersects(stage.touch_toggle()) or (stage.can_restore() and candidate.intersects(stage.restore_box()))):continue
		return candidate
	return Rect2()

func label(stage,i,pt):
	var cv=stage.overlay
	var pl=stage.player
	var a=pl.units[i]
	var record=pl.response.records.get(i)
	if record and record.fatal and record.age>26.:return
	var role=stage.battle.Brole[i]
	var enhanced=stage.preferences.values[3]==1
	var team=FRIEND if role.Team==0 else FOE
	if enhanced:team=Color("80eeff") if role.Team==0 else Color("ffb754")
	var select=panel and i==(stage.inspected if stage.inspected>=0 else stage.acting)
	var near=not stage.touch and not stage.lock_hover and stage.get_local_mouse_position().distance_to(pt+Vector2.UP*pl.scale.x*a.impact_height*.9)<maxf(19.,77.*pl.scale.x)
	var aiming=stage.picking or stage.preview_cross
	var forecast=stage.targeting.forecast
	var marked=aiming and forecast.rows.has(i)
	var chosen=aiming and (forecast.focus==i or (stage.targeting.hits.size()==1 and i==stage.targeting.hits[0]))
	var key=select or near or i==moved or chosen
	var width=roundf(clampf(PITCH*pl.scale.x*.71,36.,82.))
	if key:width=maxf(width,78.)
	var center=plate_point(stage,i)
	var strength=1. if not casting or a in engaged or near else .31
	if marked:width=maxf(width,49. if chosen else 35.)
	var height=10. if enhanced else 8. if marked or key else 6.
	var done=role.Acted==1 and not casting
	var pad=11. if done else 3.
	# Keep the name and the life bar together even as a wave of hits arrives.
	var compact=pl.units.size()>7 and not key
	var name=name_of(stage,i)
	var pitch=floorf(PITCH*pl.scale.x)-1.
	var sz=(16 if stage.touch else 15) if compact else 20 if key or stage.touch else 18
	if compact:
		width=minf(width,maxf(29.,pitch-13.-pad))
		while sz>13 and stage._text_size(name,sz)+4.>pitch:sz-=1
	var detail=""
	if key and not casting and not marked:
		var hp=stage.battle.R(i)
		detail="%d/%d"%[maxi(0,hp.CurrentHP),hp.MaxHP]
	var bounds=info_area.intersection(stage.map_area()) if panel else info_area
	if not bounds.has_area() or pt.y<bounds.position.y or center.y>bounds.end.y or center.x<bounds.position.x or center.x>bounds.end.x:return
	var area=Rect2()
	var desired=Rect2()
	var length=stage._text_size(name,sz)
	var inset=2. if compact else 5.
	var span=length+2.*inset
	var row=sz+3. if compact else sz+5.
	var reserve=0.
	if pl.active and pl.response.total>=7 and record and record.code=="hp":
		reserve=26. if pitch<66. else 30.
	if not detail.is_empty():span+=stage._text_size(detail,sz-2)+10.
	for attempt in 2:
		var wide=maxf(width+13.+pad,span)
		if reserve>0.:wide=maxf(wide,minf(59.,pitch))
		var top=Vector2(center.x-wide*.5,center.y-height*.5-row-2.-reserve).round()
		top.x=clampf(top.x,bounds.position.x,bounds.end.x-wide)
		top.y=clampf(top.y,bounds.position.y,bounds.end.y-height-row-5.-reserve)
		desired=Rect2(top,Vector2(wide,height+row+5.+reserve))
		area=place(stage,desired,[0,-6,6,-12,12,-18,18,-26,26,-34,34,-42,42])
		if area.has_area() or detail.is_empty():break
		detail=""
		span=length+10.
	if not area.has_area() and reserve>0.:
		desired=desired.grow_individual(0.,-reserve,0.,0.)
		reserve=0.
		area=place(stage,desired,[0,-7,7,-14,14,-24,24,-36,36])
	if not area.has_area():
		if bounds.has_area():
			for dx in [-1.,1.]:
				var side=desired
				side.position.x+=dx*(side.size.x+2.)
				area=place(stage,side,[0,-18,18,-36,36])
				if area.has_area():break
		if not area.has_area():return
	if reserve>0.:
		damage_slots[i]=Rect2(area.position,Vector2(area.size.x,reserve))
		reserved_boxes.append(damage_slots[i])
		area=area.grow_individual(0.,-reserve,0.,0.)
	if absf(area.get_center().x-center.x)>width*.6:
		var end=Vector2(clampf(center.x,area.position.x,area.end.x),area.end.y-5.)
		cv.draw_line(end,center,Color(team,.75),1.3,true)
	var bar=Rect2(area.position+Vector2((area.size.x-width+13.-pad)*.5,row+2.),Vector2(width,height))
	var box=Rect2(area.position+Vector2((area.size.x-span)*.5,0.),Vector2(span,row))
	placed_bars[i]=bar
	placed_names[i]=box
	label_boxes.append(area)
	if stage.touch:touch_tags[i]=[bar,box]
	var alpha=maxf(.78,strength)
	if record and record.fatal:alpha*=1.-smoothstep(11.,24.,record.age)
	if compact or (record and record.fatal):
		var font=stage.font if stage.font_available else ThemeDB.fallback_font
		var start=(box.position+Vector2(inset,sz)).round()
		cv.draw_string_outline(font,start,name,0,-1,sz,5,Color(INK,alpha))
		cv.draw_string(font,start,name,0,-1,sz,Color(team.lerp(Binding.PAPER,.32),alpha))
	else:
		Binding.tag(cv,box,false,alpha)
		var start=box.position+Vector2(5.,sz)
		stage._word(start,name,sz,Color(team,alpha))
		if detail!="":stage._word(start+Vector2(length+10.,0.),detail,sz-2,Binding.PAPER)
	vitals.bar(stage,i,bar,team,1. if enhanced else strength)
	if marked:
		if not forecast.drain:forecast.draw_bar(cv,i,bar,false)
		else:forecast.draw_bar(cv,i,Rect2(bar.position+Vector2(0.,4.),Vector2(width,3.)),false)
		if chosen:Binding.outline(cv,bar.grow(1.5),GOLD,1.3)
	if done:
		var end=bar.end+Vector2(5.,-height*.5)
		Binding.strokes(cv,[end-Vector2(3,1),end+Vector2(0,2),end+Vector2(5,-4)],Color(GOLD,.85),1.8,true)
	status_queue.append([i,pt,area,key])

func status(stage,i,pt,area,key):
	var pl=stage.player
	var cv=stage.overlay
	var a=pl.units[i]
	var record=pl.response.records.get(i)
	var r=stage.battle.R(i)
	if record and record.fatal and record.age>=0.:return
	var hidden=record!=null and record.age<0.
	var poison=record.toxin if hidden else r.Poison
	var wound=record.injury if hidden else r.Hurt
	var tags=[]
	if poison>0:tags.append(["毒",Color("c1ec70")])
	if wound>0:tags.append(["傷",Color("ff986a")])
	if key or (not casting and pl.units.size()<=7):
		if r.AttTwice>0:tags.append(["雙",GOLD])
		if r.Knowledge>KysBattle.MIN_KNOWLEDGE:tags.append(["學",FRIEND])
	if tags.is_empty() or (casting and a not in engaged):return
	# In the flurry, delay badges until each number has cleared that
	# particular victim. HP and the actual hit remain visible throughout.
	if casting and record and pl.response.total>=7 and record.age>=0. and record.age<36.:return
	# Lower left of the body if clear. Shift to the plate if another unit's
	# head would be hidden, and shorten the list before covering a number.
	var count=mini(tags.size(),3 if key else 2)
	var point=pt+Vector2(-clampf(117.*pl.scale.x,25.,69.)-20.*count,-clampf(66.*pl.scale.x,22.,60.))
	var crowded=false
	for j in pl.units:
		if i==j:continue
		var head=plate_point(stage,j)+Vector2.DOWN*21.
		if Rect2(point-Vector2(12.,15.),Vector2(count*20.+24.,57.)).has_point(head):
			crowded=true
			break
	var badge=Rect2()
	while count>0:
		var size=Vector2(20.*count,19.)
		if not crowded:badge=place(stage,Rect2(point,size),[0,-12,12])
		if not badge.has_area():badge=place(stage,Rect2(area.position-Vector2(size.x+2.,5.),size),[0,-11])
		if badge.has_area():break
		count-=1
	if count==0:return
	label_boxes.append(badge)
	for j in count:stamp(stage,Rect2(badge.position+Vector2(20*j,0.),Vector2(19.,19.)),tags[j][0],tags[j][1])

func next_in_round(stage,x):
	if not stage.controls_open() or stage.ui_box.mode!="menu":return
	var end=screen.x-stage.safe.z-20. if stage.touch else stage.touch_toggle().position.x-12.
	if stage.can_restore():end=stage.restore_box().position.x-12.
	if stage.touch:end-=stage._text_size(stage.gestures.direct.text(stage),18)+38.
	if x+104.>end:return
	var list=[]
	var b=stage.battle
	for i in range(stage.acting+1,b.BRoleAmount):
		if b.Brole[i].Dead!=0 or b.Brole[i].Acted==1:continue
		list.append(i)
		if list.size()>=3:break
	if list.is_empty():return
	stage._word(Vector2(x,43),"接續",16,GOLD)
	x+=48.
	for i in list:
		var name=name_of(stage,i)
		var w=stage._text_size(name,16)+19.
		if x+w>end:break
		Binding.tag(stage.overlay,Rect2(x,20,w-4.,32))
		stage._word(Vector2(x+7.,42),name,16,FRIEND if b.Brole[i].Team==0 else FOE)
		x+=w

func damage(stage):
	var cv=stage.overlay
	var pl=stage.player
	var age=stage.clock-stage.float_clock
	for pair in stage.figures:
		if not pl.units.has(pair[0]):continue
		var target_actor=pl.units[pair[0]]
		var anchor=pl.transform*(target_actor.home-Vector2(0,target_actor.crown*.92))
		var sz=29 if stage.figures.size()>=4 else 34
		var text=("+" if pl.heal else "")+str(pair[1])
		var font=vitals.digits(stage)
		var w=ceilf(font.get_string_size(text,0,-1,sz).x)+14.
		var box=Rect2(Vector2(clampf(anchor.x-w*.5,5.,screen.x-5.-w),clampf(anchor.y-32.-age*1.35,80.,screen.y-61.)),Vector2(w,sz+7))
		var original=box
		var placed=false
		for off in [0,-1,1,-2,2,-3,3,-4,4]:
			box.position.y=original.position.y+off*(sz+10.)
			if box.position.y<78. or box.end.y>screen.y-15.:continue
			if not occupied(box,hit_boxes) and not occupied(box,label_boxes):
				placed=true
				break
		if not placed:
			box=original
			damage_overlap+=1
		hit_boxes.append(box)
		if box.position.distance_to(original.position)>8.:
			cv.draw_line(box.get_center(),anchor,Color(GOLD,.54),1.3,true)
		vitals.paint(cv,font,box,text,sz,FRIEND if pl.heal else GOLD,1.-smoothstep(19.,26.,age),false,false)

func hud(stage):
	var cv=stage.overlay
	var pl=stage.player
	var battle=stage.battle
	damage_overlap=0
	plate_cache.clear()
	placed_bars.clear()
	placed_names.clear()
	status_queue.clear()
	damage_slots.clear()
	reserved_boxes.clear()
	counter_text=""
	counter_area=Rect2()
	var left=stage.safe.x+6.
	var top=stage.safe.y+(73. if stage.controls_open() else 6.)
	info_area=Rect2(left,top,screen.x-left-stage.safe.z-6.,screen.y-top-stage.safe.w-11.)
	label_boxes.clear()
	touch_tags.clear()
	hit_boxes.clear()
	if not stage.summary.is_empty():
		stage.draw_result(screen)
		return
	var base=Vector2(15.+stage.safe.x,13.+stage.safe.y)
	var title=stage.title
	var width=stage._text_size(title,20)
	var info="第 %d 回合"%stage.display_round()
	var span=width+stage._text_size(info,17)+45.
	var height=50. if stage.touch else 40.
	var header=Rect2(base,Vector2(span,height))
	Binding.tag(cv,header)
	stage._word(base+Vector2(14,height*.5+7),title,20,GOLD)
	stage._word(base+Vector2(30+width,height*.5+6),info,17,Color("efe4ca"))
	label_boxes.append(header)
	if stage.preferences.ready_to_open:
		stage.preferences.draw_chip(cv,Vector2(header.end.x+2.,base.y-1.))
		label_boxes.append(stage.preferences.chip)
		span+=stage.preferences.chip.size.x+4.
	if not pl.visible:return
	if not stage.controls_open():
		label_boxes.append(stage.playback_box().grow(2.))
		if stage.auto_playing:label_boxes.append(stage.playback_box(true).grow(2.))
	if not stage.caption.is_empty():
		var w=stage._text_size(stage.caption,28)
		var n=stage._text_size(actor_name,18)
		var x=maxf(base.x+span+24.,screen.x*.5-(w+n+26.)*.5)
		var y=base.y
		if x+w+n+43.>screen.x-stage.safe.z:
			y+=height+6.
			x=maxf(base.x+17.,(screen.x-w-n-26.)*.5)
		var team=FRIEND if attacker>=0 and battle.Brole[attacker].Team==0 else FOE
		var heading=Rect2(x-17,y,w+n+60.,48.)
		header_rect=heading
		label_boxes.append(heading)
		Binding.tag(cv,heading)
		stage._word(Vector2(x,y+30.),actor_name,18,team)
		stage._word(Vector2(x+n+26.,y+34.),stage.caption,28,Color("fff0c2"))
	cv.draw_set_transform(Vector2(0,stage.safe.y))
	next_in_round(stage,span+base.x+16.)
	cv.draw_set_transform(Vector2.ZERO)
	for i in pl.units:plate_cache[i]=plate_point(stage,i)
	if pl.active and pl.response.resolved:
		if pl.response.total>=7 and not stage.caption.is_empty():
			# Reserve a fixed lane before laying out floating numbers. A
			# growing digit count must never send the running total to another row.
			var width0=maxf(252.,stage._text_size("命中 88 人   傷害 888888",19)+24.)
			var tag=Rect2(header_rect.end.x+6.,header_rect.position.y,width0,header_rect.size.y)
			if tag.end.x>screen.x-stage.safe.z-10.:
				tag.position=Vector2(maxf(left,header_rect.end.x-width0),header_rect.end.y+3.)
				tag.size.y=32.
			if not occupied(tag,label_boxes):
				label_boxes.append(tag)
				counter_area=tag
	var priority=stage.inspected if stage.inspected>=0 else stage.acting
	var order=[]
	if stage.picking or stage.preview_cross:
		var focus_slot=stage.targeting.forecast.focus
		if pl.units.has(focus_slot):order.append(focus_slot)
	if panel and pl.units.has(priority) and priority not in order:order.append(priority)
	if stage.picking or stage.preview_cross:
		for i in stage.targeting.hits:
			if pl.units.has(i) and i not in order:order.append(i)
	if casting and pl.active:
		if pl.units.has(attacker) and attacker not in order:order.append(attacker)
		var victims=pl.response.records.keys()
		if victims.size()>=7:victims.sort_custom(func(a,b):return plate_cache[a].y<plate_cache[b].y)
		for slot in victims:
			if slot not in order:order.append(slot)
	for i in pl.units:
		if i not in order:order.append(i)
	for i in order:label(stage,i,pl.transform*pl.units[i].position)
	if pl.active and pl.response.resolved:
		vitals.numbers(stage,self)
		reserved_boxes.clear()
		if counter_area.has_area() and vitals.damage_count>0:
			counter_text="命中 %d 人   傷害 %d"%[vitals.damage_count,vitals.hp_total]
			Binding.tag(cv,counter_area)
			var start=counter_area.position+Vector2(12.,counter_area.size.y*.5+6.)
			stage._word(start,"命中 %d 人"%vitals.damage_count,18,Binding.MIST)
			var divider=start+Vector2(93.,-6.)
			cv.draw_line(divider+Vector2.UP*9.,divider+Vector2.DOWN*9.,Color(GOLD,.42),1.)
			stage._word(start+Vector2(104.,0.),"傷害",17,Binding.MIST)
			var total=str(vitals.hp_total)
			var number_font=vitals.digits(stage)
			var advance=number_font.get_string_size(total,0,-1,22).x
			cv.draw_string(number_font,Vector2(counter_area.end.x-advance-11.,start.y+1.),total,0,-1,22,GOLD)
	elif not stage.figures.is_empty():damage(stage)
	for item in status_queue:status(stage,item[0],item[1],item[2],item[3])
	vitals.between_turns(stage,self)
	if stage.picking or stage.preview_cross:
		for id in stage.targeting.hits:
			if not pl.units.has(id):continue
			if stage.targeting.forecast.rows.has(id):
				if id==stage.targeting.forecast.focus:
					var feet=pl.transform*pl.units[id].home
					if stage.map_area().has_point(feet):
						cv.draw_set_transform(feet,0.,Vector2(1.,.45))
						var r=maxf(21.,pl.scale.x*135.)
						Binding.arc(cv,Vector2.ZERO,r,0.,TAU,48,GOLD,2.6)
						if stage.touch and stage.gestures.direct.active(stage) and stage.gestures.direct.who==id:
							Binding.arc(cv,Vector2.ZERO,r+5.+sin(stage.clock*.15),0.,TAU,48,Color("fff3c6"),2.3)
						cv.draw_set_transform(Vector2.ZERO)
				continue
			var pt=plate_point(stage,id)-Vector2(0.,13.)
			pt.y=maxf(68.,pt.y)
			if not stage.map_area().has_point(pt):continue
			var accent=FRIEND if stage.targeting.aid else Color("ffc068")
			cv.draw_primitive([pt-Vector2(8,9),pt+Vector2(8,-9),pt+Vector2(0,3)],[accent],[])
	plate_cache.clear()
