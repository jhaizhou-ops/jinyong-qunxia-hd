extends "res://play/travel/landscape.gd"

var held_dirs=[]
var steering=Vector2.ZERO
var stick_on=false
var preview_start=null
var overview=false
var return_zoom=0.
var manual_block=false
var pending_arrival=false
var selected_dest=-1
var pending_pan=false
var chart_tap=-1
var buildings={}
const KEYS={KEY_W:Vector2.UP,KEY_A:Vector2.LEFT,KEY_S:Vector2.DOWN,KEY_D:Vector2.RIGHT,
	KEY_UP:Vector2.UP,KEY_LEFT:Vector2.LEFT,KEY_DOWN:Vector2.DOWN,KEY_RIGHT:Vector2.RIGHT}

func _ready():
	super._ready()
	routes=Routes.new(core)
	position_grid=Routes.chart(routes.here())
	eye=position_grid
	aim=eye
	view_zoom=game.road_scale
	requested_zoom=view_zoom
	return_zoom=view_zoom
	page="road"
	for id in points:
		var sc=s.Rscene[id]
		var key=building_at(Vector2i(sc.MainEntranceX1,sc.MainEntranceY1))
		if key>0 and (not buildings.has(key) or near_door==id):buildings[key]=id
	load_field()
	near_door=adjacent_site()
	update_field(.016)
	if game.inn_pin in points and game.inn_pin!=near_door:
		picked=game.inn_pin
		get_preview(picked)

func can_steer():
	return page=="road" and not overview and study<0

func direct_target(p):
	for id in target_marks:
		if target_marks[id].distance_to(p)<maxf(23.,px*.64):return true
	return false

func steer(direction):
	if not stick_on and direction!=Vector2.ZERO:take_over()
	stick_on=direction!=Vector2.ZERO
	steering=direction

func interact():
	if itinerary:take_over()
	elif picked>=0:depart(picked)
	elif near_door>=0:depart(near_door)
	elif remaining:take_over()
	else:tip("靠近入口或選擇地點後確認")

func go(to):
	var destination="road" if to=="hud" else to
	if destination!="road":
		held_dirs.clear()
		steering=Vector2.ZERO
		stick_on=false
		if not itinerary:remaining.clear()
		if destination in ["save","load","external"]:cancel_travel()
	super.go(destination)

func building_at(cell):
	if not routes.inside(cell):return 0
	var i=cell.x*480+cell.y
	return KysMap.Buildx[i]*480+KysMap.Buildy[i]

func adjacent_site():
	for d in Routes.DIRECTIONS:
		var id=routes.site_at(routes.here()+d)
		if id>=0 and id in points:return id
	return -1

func get_preview(id):
	if id<0:return
	if selected_dest!=id or preview_start!=routes.here():
		preview=routes.plan(id)
		preview_start=routes.here()
		selected_dest=id

func cancel_travel():
	remaining.clear()
	itinerary={}
	pending_arrival=false
	picked=-1
	manual_block=false
	speed=1
	held_dirs.clear()
	steering=Vector2.ZERO
	stick_on=false
	note_time=0.

func take_over():
	cancel_travel()
	look=Vector2.ZERO
	aim=position_grid
	following=true

func depart(id):
	if game.busy:return
	get_preview(id)
	if not preview:
		cue("deny")
		tip("此處暫時無路可達")
		return
	take_over()
	itinerary=preview
	remaining=itinerary.path.slice(1)
	game.inn_pin=id
	cue("travel")
	if page=="map":close_chart()
	else:go("road")
	pending_arrival=remaining.is_empty()
	if pending_arrival and not edge_active and position_grid==Routes.chart(routes.here()):arrive()

func arrive():
	if game.busy or page!="road" or not itinerary or overview or held!="" or mouse_active or fingers or pads.active():return
	var door=itinerary.door
	var id=itinerary.id
	var face=itinerary.face
	if routes.here()+Routes.DIRECTIONS[face]!=door or routes.site_at(door)!=id or not core.map.CheckCanEnter(id):
		cancel_travel()
		tip("入口狀態已改變")
		return
	s.MFace=face
	game.road_scale=clampf(return_zoom if requested_zoom>1. else requested_zoom,0.,1.)
	cancel_travel()
	game._run_kernel(core.map.CheckEntrance)

func direction():
	var d=steering
	if held_dirs:
		d=Vector2.ZERO
		for k in held_dirs:d+=KEYS[k]
	if d.length()<.2:return Vector2i.ZERO
	# Diagonals alternate two legal cardinal steps; no corner cutting.
	var vertical=absf(d.y)>absf(d.x)
	if minf(absf(d.x),absf(d.y))>.34:
		look+=d.abs()/maxf(.001,absf(d.x)+absf(d.y))
		vertical=look.y>look.x
		if vertical:look.y-=1.
		else:look.x-=1.
	return Vector2i(0,int(signf(d.y))) if vertical else Vector2i(-int(signf(d.x)),0)

# Only a successful Routes.step may start an edge. Until the next commitment
# we can safely traverse the previous cell, from its entry to its exit.
# Both ends lie in its closed square: even a 90-degree bend cannot cut across
# an unvalidated neighbour. The final half cell ends exactly at the centre.
var edge_t=0.
var edge_entry=Vector2.ZERO
var edge_centre=Vector2.ZERO
var edge_exit=Vector2.ZERO
var edge_rate=7.
const EPS=.000001

func begin_edge():
	if pending_arrival or page=="map" or overview or game.busy or (page!="road" and not itinerary):return false
	var before=routes.here()
	var next
	if remaining:
		next=remaining.pop_front()
	else:
		var dir=direction()
		if dir==Vector2i.ZERO:return false
		next=before+dir
	var water=s.InShip
	if not routes.step(next):
		if itinerary:cancel_travel()
		elif not manual_block and routes.site_at(next)<0:tip("前方無法通行")
		manual_block=true
		remaining.clear()
		return false
	manual_block=false
	edge_water=bool(water)
	edge_rate=9. if edge_water else 7.
	edge_entry=position_grid
	edge_centre=Routes.chart(before)
	edge_exit=(edge_centre+Routes.chart(next))*.5
	edge_t=0.
	edge_active=true
	if water==s.InShip:game.ensemble.step(KysMap.Earth[next.x*480+next.y],true,speed>1)
	near_door=adjacent_site()
	if water!=s.InShip:
		game.ensemble.road(s.InShip!=0)
		cue("board" if s.InShip else "land")
		dock_hint="登舟" if s.InShip else "上岸"
		transit=1.1
	if not remaining and itinerary:pending_arrival=true
	return true

func edge_at(t):
	var entry_length=edge_entry.distance_to(edge_centre)
	if entry_length<.5-EPS:
		# From rest, accelerate just once. Retaking control during the
		# last half step keeps the current position and never adds a cell.
		if entry_length<EPS:return edge_centre.lerp(edge_exit,t*t)
		var distance=t*(entry_length+.5)
		if distance<entry_length:return edge_entry.move_toward(edge_centre,distance)
		return edge_centre.move_toward(edge_exit,distance-entry_length)
	if edge_entry==edge_exit:
		# A real reversal passes through the centre, not a stationary chord.
		return edge_entry.lerp(edge_centre,1.-absf(1.-2.*t))
	return edge_entry.lerp(edge_exit,t)

func tick_steps(dt):
	traveller.centring=false
	var budget=dt*speed
	while budget>EPS:
		if not edge_active and not begin_edge():
			var goal=Routes.chart(routes.here())
			traveller.centring=position_grid!=goal
			position_grid=position_grid.move_toward(goal,budget*(9. if s.InShip else 7.))
			if position_grid==goal and pending_arrival:arrive()
			return
		var used=minf(budget,(1.-edge_t)/edge_rate)
		budget-=used
		edge_t=minf(1.,edge_t+used*edge_rate)
		if edge_t>=1.-EPS:
			position_grid=edge_exit
			edge_active=false
		else:
			position_grid=edge_at(edge_t)

func _process(dt):
	super._process(dt)
	dt=minf(dt,.08)
	if not game.busy:tick_steps(dt)
	transit=maxf(0.,transit-dt)
	if page=="map":
		get_preview(location)
		canvas.hide()
		traveller.render_target_update_mode=SubViewport.UPDATE_DISABLED
		return
	update_field(dt)
	if overview and view_zoom>=1.96:
		overview=false
		go("map")
		get_preview(location)

func inspect_site():
	var id=picked if picked>=0 else near_door
	if id not in Bank.info or not id in points or itinerary:return
	if Bank.info[id].center.distance_to(eye)>12.:eye=Bank.info[id].center
	study=id
	remaining.clear()
	held_dirs.clear()
	steering=Vector2.ZERO
	roof_on=true
	orbit_target=PI*.25 if Bank.dragon else (-1.05 if id==40 else .57)
	closeness=1.
	study_angle=.645 if Bank.dragon else (.715 if id==40 else .81)
	set_zoom(0.)

func set_vista():
	if study not in scenic_ids:return
	vista=not vista
	mist_full=false
	if vista:
		restore_view=[orbit_target,study_angle,closeness,roof_on]
		orbit_target=-1.62 if study==40 else -.68
		study_angle=.237 if study==40 else .22
		closeness=1.
		roof_on=true
	else:
		orbit_target=restore_view[0]
		study_angle=restore_view[1]
		closeness=restore_view[2]
		roof_on=restore_view[3]

func end_study():
	vista=false
	mist_full=false
	if study>=0 and eye.distance_to(position_grid)>12.:eye=position_grid
	study=-1
	orbit_target=0.
	roof_on=true
	following=true

func open_chart():
	cue("map")
	if page!="road" or overview:return
	prepare_map()
	chart_tap=-1
	if picked in points:location=picked
	elif itinerary:location=itinerary.id
	zoom=1.
	center_uv=Vector2(.5,.5)
	listing=maxi(0,points.find(location)/5)
	held_dirs.clear()
	steering=Vector2.ZERO
	if not itinerary:remaining.clear()
	return_zoom=clampf(requested_zoom,0.,1.)
	requested_zoom=2.
	overview=true
	hits.clear()

func close_chart():
	overview=false
	requested_zoom=return_zoom
	go("road")
	if not itinerary and game.inn_pin in points and game.inn_pin!=near_door:
		picked=game.inn_pin
		get_preview(picked)

func set_zoom(amount):
	if overview:return
	if amount>1.25:
		open_chart()
		return
	requested_zoom=clampf(amount,-.19,1.16)
	return_zoom=requested_zoom

func _draw():
	if not routes:return
	hits.clear()
	if page!="map":paint_world()
	if page=="road":
		if not game.busy and not overview:
			if study>=0:study_controls()
			else:road_controls()
		toast()
	else:
		super._draw()
		if itinerary and page in ["bag","details","party","menu","treat","inspect"]:
			btn("halt","停步",W-339,27,138,76)
		if page=="map" and itinerary:
			btn("halt","停步",W-343,27,138,76)

func road_controls():
	var ht=82. if touch else 67.
	var chip=187. if tall else 233.
	Binding.band(self,Rect2(19,18,chip,ht))
	var badge="舟" if s.InShip else "行"
	Binding.disc(self,Vector2(53,18+ht*.5),19.,Color("347a77" if s.InShip else "9c4830"))
	mid(badge,34,18+ht*.5,38,25)
	mid("%03d · %03d"%[s.Mx,s.My],73,18+ht*.5,chip-61,23,GOLD)
	travel_bar()
	var y=H-105.
	var zoom_w=108. if touch and tall else (132. if tall else 141.)
	var zoom_x=W*.5-zoom_w if touch else 22.
	Binding.band(self,Rect2(zoom_x,y,zoom_w*2,78))
	for j in 2:
		var x=zoom_x+j*zoom_w
		var label=["近景","行旅"][j]
		if (requested_zoom<.55)==(j==0):
			Binding.rule(self,x+zoom_w*.25,y+61,zoom_w*.5,true)
		mid(label,x,y+39,zoom_w,25,GOLD if (requested_zoom<.55)==(j==0) else MUTE)
		target(["near","middle"][j],Rect2(x,y,zoom_w,78))
	if (near_door>=0 or picked>=0) and not itinerary and not remaining:
		btn("study","觀景" if touch else "觀景 V",W-169,115,148,76,1,23)
	if not following:btn("center","歸位",24,116,145,79)
	if itinerary or picked>=0:
		var auto=not itinerary.is_empty()
		var target_id=itinerary.id if auto else picked
		var w=minf(672.,W-44.)
		var x=(W-w)*.5 if touch else W-w-22
		var top=y-135 if touch or tall or W<1080 else y-43
		if touch and tall:top=H-424.
		Binding.band(self,Rect2(x,top-9,w,137))
		txt(names.scene[target_id],x+26,top+34,29,GOLD,w-336)
		var desc=route_summary()
		if auto:desc="將抵達" if pending_arrival else "餘 %d 步　·　%s"%[remaining.size(),"水路" if s.InShip else "陸路"]
		txt(desc,x+26,top+82,21,MUTE,w-328)
		btn("speed" if auto else "dismiss",str(speed)+" 倍" if auto else "取消",x+w-302,top+20,119,79,0)
		btn("halt" if auto else "depart","停步" if auto else "前往",x+w-185,top+20,167,79,1 if auto else 2)
	elif near_door>=0 and following:
		var door_w=222. if touch and tall else 323.
		btn("enter","進入 "+names.scene[near_door],(W-door_w)*.5 if touch else W-347,y-96 if touch else y-4,door_w,90,2,26)
	elif hint_age<5. and not tall:
		var pad=get_node_or_null("/root/Pad")
		var tip="左下滑動行走　右下輕觸確認" if touch else ("左搖桿行走　%s 進入　%s 輿圖　%s 復位" % [pad.glyph("confirm"),pad.glyph("map"),pad.glyph("reset")] if pad and pad.active else "點地行走　滾輪縮放　右鍵拖圖")
		mid(tip,W*.5-203,H-141 if touch else H-58,406,22,IVORY,true)
	if transit>0:
		var p=point(position_grid)+Vector2(0,-maxf(81.,px*1.8)-20*(1.1-transit))
		mid(dock_hint,p.x-91,p.y,182,31,GOLD,true)
	pads.paint(self)

func route_summary():
	if not preview:return "暫無通路"
	if preview.path.size()==1:return "已在入口"
	var bits=[]
	if preview.land:bits.append("陸路 %d"%preview.land)
	if preview.sea:bits.append("水路 %d"%preview.sea)
	return "　·　".join(bits)

func back():
	if vista:
		cue("back")
		set_vista()
		return
	if study>=0:
		cue("back")
		end_study()
		return
	if page=="map":
		cue("back")
		if show_list:show_list=false
		else:close_chart()
	elif page=="road":
		cue("back" if itinerary or remaining or picked>=0 or not following else "menu")
		if itinerary or remaining or picked>=0:take_over()
		elif not following:following=true
		else:go("menu")
	else:super.back()

func map_action(id):
	if id.begins_with("site") and not show_list:
		var site=int(id.substr(4))
		if chart_tap==site and location==site:
			depart(site)
			return
		chart_tap=site
		select_point(site)
		return
	chart_tap=-1
	super.map_action(id)

func activate(id):
	if page=="road":
		if id in ["study","speed","vista","near","middle","center","roof","quiet","leaveStudy","halt","dismiss"]:cue("switch")
		if id.begins_with("door"):
			choose_door(int(id.substr(4)))
			return
		match id:
			"map":open_chart()
			"study":inspect_site()
			"leaveStudy":end_study()
			"vista":set_vista()
			"quiet":mist_full=not mist_full
			"roof":
				if not vista:roof_on=not roof_on
			"goSite":
				var dest=study
				end_study()
				depart(dest)
			"near":set_zoom(0.)
			"middle":set_zoom(1.)
			"center":following=true
			"halt","dismiss":take_over()
			"speed":speed=2 if speed==1 else 1
			"enter":depart(near_door)
			"depart":depart(picked)
			_:super.activate(id)
		return
	if id=="pin":
		cue("pin")
		map_action(id)
		if game.inn_pin<0:picked=-1
		return
	if id=="halt":
		take_over()
		tip("已停步")
	elif id=="extra" and page=="menu":
		cancel_travel()
		go("external")
		await game.open_cheat()
		if is_inside_tree() and game.inn==self:go("menu")
	else:super.activate(id)

func choose_door(id):
	if id==picked or id==near_door:
		depart(id)
		return
	cancel_travel()
	cue("pin")
	picked=id
	get_preview(id)

func tap(pos):
	if study>=0:
		if vista:mist_full=not mist_full
		return
	if page!="road":
		chart_tap=-1
		super.tap(pos)
		return
	for id in target_marks:
		if target_marks[id].distance_to(pos)<maxf(23.,px*.64):
			choose_door(id)
			return
	var cell=Routes.cell_at(reverse(pos))
	var id=routes.site_at(cell)
	if id<0:
		var anchor=building_at(cell)
		id=buildings.get(anchor,-1)
		if Bank.dragon and id>=0:
			var best=INF
			for candidate in points:
				if Bank.info[candidate].primary!=Bank.info[id].primary:continue
				var dist=spot(candidate).distance_squared_to(Routes.chart(cell))
				if dist<best:
					best=dist
					id=candidate
	if id in points:
		choose_door(id)
		return
	take_over()
	var path=routes.terrain_path(cell)
	if path.is_empty():
		cue("deny")
		tip("此處無法落腳")
		return
	remaining=path.slice(1)

func press(pos):
	if page!="road":
		super.press(pos)
		return
	pointer=pos
	anchor=pos
	held=at(pos)
	drag=false
	pending_page=page

func pan_road(diff):
	following=false
	aim=(aim-diff/Vector2(px,px*sin(elevation))).clamp(Vector2.ZERO,Vector2.ONE*479)

func motion(pos):
	if page!="road":
		super.motion(pos)
		return
	var delta=pos-pointer
	pointer=pos
	if pending_page!=page or held!="":return
	if pos.distance_to(anchor)>(16 if touch else 8):drag=true
	if not drag:return
	if study>=0:
		orbit_target-=delta.x*(.0024 if vista else .007)
		study_angle=clampf(study_angle+delta.y*(.001 if vista else .004),.17 if vista else .45,1.37)
	elif pending_pan or not touch:
		pan_road(delta)
	else:
		if not stick_on:take_over()
		stick_on=true
		steering=(pos-anchor).limit_length(55.)/55.

func release(pos):
	if page!="road":
		super.release(pos)
		return
	stick_on=false
	steering=Vector2.ZERO
	var id=held
	held=""
	if page!=pending_page or multi:return
	pending_page=""
	if drag or pos.distance_to(anchor)>19 or id!=at(pos):return
	if id!="":activate(id)
	else:tap(pos)

func pinch():
	if page=="map" and multi and not show_list and zoom>=5.95:
		var pair=fingers.values()
		if pair[0].distance_to(pair[1])>pinch_len:
			var p=(pair[0]+pair[1])*.5
			aim=((center_uv+(p-map_box.get_center())/map_box.size/zoom)*480.-Vector2(.5,.5)).clamp(Vector2.ZERO,Vector2.ONE*479)
			following=false
			return_zoom=1.
			close_chart()
			abort_input()
			return
	if page!="road":
		super.pinch()
		return
	var pts=fingers.values()
	var center=(pts[0]+pts[1])*.5
	var length=maxf(8.,pts[0].distance_to(pts[1]))
	if multi and study>=0:closeness=clampf(closeness*length/pinch_len,.77 if vista else .66,1.82)
	elif multi:
		set_zoom(requested_zoom-log(length/pinch_len)/1.1)
		pan_road(center-pointer)
	multi=true
	held=""
	stick_on=false
	steering=Vector2.ZERO
	pinch_len=length
	pointer=center

func abort_input():
	super.abort_input()
	chart_tap=-1
	held_dirs.clear()
	steering=Vector2.ZERO
	pending_pan=false
	stick_on=false

func key(ev):
	var k=ev.keycode
	if page=="map" and ev.pressed and not ev.echo and k==KEY_M:
		back()
		return true
	if page!="road":return super.key(ev)
	if study>=0:
		if ev.pressed and not ev.echo:
			match k:
				KEY_ESCAPE:
					back()
				KEY_SPACE:activate("quiet" if vista else "roof")
				KEY_F:set_vista()
				KEY_Q:orbit_target-=PI/4
				KEY_R:orbit_target+=PI/4
				KEY_ENTER:
					if mist_full:mist_full=false
					else:activate("goSite")
		return true
	if k in KEYS:
		if ev.pressed and not ev.echo:
			var prior=held_dirs.duplicate()
			take_over()
			held_dirs=prior
			if not held_dirs.has(k):held_dirs.append(k)
		elif not ev.pressed:held_dirs.erase(k)
		return true
	if not ev.pressed or ev.echo:return true
	match k:
		KEY_V:activate("study")
		KEY_B:activate("bag")
		KEY_C:activate("party")
		KEY_M:open_chart()
		KEY_Z:set_zoom(1. if requested_zoom<.5 else 0.)
		KEY_0:following=true
		KEY_ESCAPE:
			back()
		KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:
			interact()
	return true

func _input(ev):
	if game.busy or game._box_waiting or page=="external":
		super._input(ev)
		return
	if overview:
		if ev is InputEventKey and ev.pressed and ev.keycode in [KEY_ESCAPE,KEY_M]:close_chart()
		if not fingers.is_empty() or mouse_active:abort_input()
		get_viewport().set_input_as_handled()
		return
	if page in ["road","map"] and ev is InputEventMagnifyGesture:
		if study>=0:closeness=clampf(closeness*ev.factor,.66,1.82)
		elif page=="road":set_zoom(requested_zoom-log(maxf(.01,ev.factor))/1.1)
		elif not show_list:magnify((ev.position-inset)/scale,ev.factor)
		get_viewport().set_input_as_handled()
		return
	if page in ["road","map"] and ev is InputEventPanGesture:
		if study>=0:orbit_target+=ev.delta.x*.09
		elif page=="road":pan_road(-ev.delta*18.)
		elif not show_list:pan(-ev.delta*18.)
		get_viewport().set_input_as_handled()
		return
	if page in ["map","road"] and ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
		var out=ev.button_index==MOUSE_BUTTON_WHEEL_DOWN
		var p=(ev.position-inset)/scale
		if page=="road":
			set_zoom(requested_zoom+(.34 if out else -.34))
		elif not out and zoom>=5.95 and map_box.has_point(p) and not show_list:
			aim=(center_uv+(p-map_box.get_center())/map_box.size/zoom)*480.-Vector2(.5,.5)
			following=false
			return_zoom=1.
			close_chart()
		else:super._input(ev)
		get_viewport().set_input_as_handled()
		return
	if page=="road" and ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT:
		if ev.pressed:
			pending_pan=true
			press((ev.position-inset)/scale)
			held=""
		else:
			if pending_pan and not drag:back()
			pending_pan=false
		get_viewport().set_input_as_handled()
		return
	if pending_pan and ev is InputEventMouseMotion:
		motion((ev.position-inset)/scale)
		get_viewport().set_input_as_handled()
		return
	super._input(ev)
