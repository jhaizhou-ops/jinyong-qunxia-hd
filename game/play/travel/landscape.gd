extends "res://play/inn/stage.gd"

const Routes=preload("res://play/travel/routes.gd")
const WATER=Color("a9f9ed")
const TravelBank=preload("res://play/travel/relief/bank.gd")
static var active_bank
var Bank
var scenic_ids=[27,28,40]
var traveller
var canvas=TextureRect.new()
var lens=ShaderMaterial.new()
var study=-1
var orbit=.0
var orbit_target=.0
var study_blend=0.
var roof_on=true
var vista=false
var vista_amount=0.
var restore_view=[]
var mist_full=false
var closeness=1.
var elevation=.74
var study_angle=.72
var paper_mix=0.
var texture_bounds
var routes
var edge_active=false
var edge_water=false
var position_grid
var eye
var aim
var px=48.
var pitch=.7
var view_zoom=0.
var requested_zoom=0.
var following=true
var clock=0.
var preview={}
var itinerary={}
var remaining=[]
var picked=-1
var target_marks={}
var near_door=-1
var dock_hint=""
var transit=0.
var speed=1
var look=Vector2.ZERO

func load_field():
	var dragon=game.pack=="dragon"
	if dragon:scenic_ids=[27,93,40]
	var resident=game.get("v2_world") if OS.get_environment("V2_DISABLE")!="1" else null
	if is_instance_valid(resident) and resident.is_inside_tree():
		Bank=resident.acquire(dragon)
		traveller=resident.attach(self,Bank)
	else:
		if active_bank==null or active_bank.dragon!=dragon:
			active_bank=TravelBank.new(dragon)
		Bank=active_bank
		traveller=preload("res://play/travel/relief/world_view.gd").new()
		traveller.Bank=Bank
		add_child(traveller)
	lens.shader=preload("res://play/travel/relief/lens.gdshader")
	lens.set_shader_parameter("cheap",float(traveller.low_power))
	canvas.texture=traveller.get_texture()
	canvas.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	canvas.mouse_filter=Control.MOUSE_FILTER_IGNORE
	canvas.show_behind_parent=true
	canvas.material=lens
	add_child(canvas)
	refit()

func refit():
	texture_bounds=Rect2(-inset/scale,get_viewport_rect().size/scale)
	traveller.set_extent(get_viewport_rect().size)
	canvas.size=texture_bounds.size
	canvas.position=texture_bounds.position

func update_field(dt):
	clock+=dt
	var k=1.-exp(-dt*9.)
	view_zoom=lerpf(view_zoom,requested_zoom,k)
	if absf(view_zoom-requested_zoom)<.003:view_zoom=requested_zoom
	vista_amount=lerpf(vista_amount,1. if vista else 0.,1.-exp(-dt*3.4))
	traveller.ridge_view=vista
	traveller.panorama= vista_amount
	var focus_rate=1.-exp(-dt*(3.7 if vista or vista_amount>.06 else 9.))
	var base=clampf(minf(W,H)/8.38,61.,103.)
	pitch=lerpf(.679,.765,clampf(view_zoom,0.,1.))
	var accent=traveller.regional
	pitch=lerpf(pitch,lerpf(.635,.598,clampf(view_zoom,0.,1.)),accent)
	px=base*pow(.264,minf(view_zoom,1.))
	px*=pow(.5,smoothstep(1.,1.53,view_zoom))
	paper_mix=smoothstep(1.18,1.77,view_zoom)
	study_blend=lerpf(study_blend,1. if study>=0 else 0.,k)
	if vista:
		var home=-1.62 if study==40 else -.68
		orbit_target=clampf(orbit_target,home-.58,home+.58)
		study_angle=clampf(study_angle,.17,.67)
	orbit=lerp_angle(orbit,orbit_target,focus_rate)
	var desired=asin(pitch)
	var immediate=desired
	if study<0:
		desired=maxf(desired,traveller.clearance(position_grid))
		immediate=desired
		if remaining:
			if traveller.on_trail and not vista and vista_amount<.025:
				desired=maxf(desired,anticipate_rise(asin(pitch)))
			else:
				desired=maxf(desired,traveller.clearance(Routes.chart(remaining[0])))
				immediate=desired
	elevation=lerpf(elevation,study_angle if study>=0 else desired,focus_rate)
	if study<0:elevation=maxf(elevation,immediate-.058)
	if study>=0:
		var layout=Bank.info[study]
		aim=layout.center
		var preferred=minf(W*.78,H*.79)/layout.span*closeness
		if Bank.dragon:
			var extent=traveller.print_size(study)
			preferred=minf(W*.61/extent.x,H*.56/extent.y)*closeness
			# Headroom follows the silhouette of each print, not a generic roof.
			aim.y-=(extent.y*.5-extent.z)/maxf(.4,sin(elevation))
		var distant=W/(6.25 if study==40 else 21.8)*closeness*(1.39 if tall else 1.)
		aim=aim.lerp((layout.center if Bank.dragon else Vector2(194.43,220.46)) if study==40 else Vector2(179.6,242.8),vista_amount)
		actor_target=exp(lerpf(log(preferred),log(distant),vista_amount))
	elif following:
		aim=position_grid
		if near_door>=0 and not itinerary and remaining.is_empty() and not edge_active and position_grid==Routes.chart(routes.here()):
			aim=position_grid.lerp(Bank.info[near_door].center,.37)
			if traveller.chart_exterior and traveller.art_index.has(near_door):
				var site=Bank.info[near_door]
				var frame=traveller.print_size(near_door)
				var above=frame.y-frame.z
				var slope=maxf(.55,sin(elevation))
				var room=.354*H/px
				var crown=site.center.y+(room-above)/slope
				aim.y=maxf(position_grid.y-.285*H/(px*slope),minf(aim.y,crown))
	eye=eye.lerp(aim,1.-exp(-dt*10.))
	px=exp(lerpf(log(px),log(actor_target),study_blend))
	if texture_bounds.size!=get_viewport_rect().size/scale:refit()
	if Bank.dragon and study>=0 and not vista and not roof_on and show_preview(dt):return
	release_preview()
	var on=paper_mix<.999
	traveller.render_target_update_mode=SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
	canvas.visible=on
	lens.set_shader_parameter("journey_light",(1.-smoothstep(0.,.025,vista_amount))*smoothstep(12.,45.,px) if study<0 and traveller.use_detail else 0.)
	var near_focus=.32 if study<0 else 1.
	lens.set_shader_parameter("focus",lerpf(near_focus,.16,smoothstep(.15,1.1,view_zoom))*(1.-.86*vista_amount))
	if on:
		var human=clampf(.57*pow(76./px,.6),.15,.84)
		traveller.travel_clock=float(speed)
		traveller.place_player(position_grid,edge_water if edge_active else bool(s.InShip),dt,human)
		var angle=orbit
		if Bank.dragon and not vista and vista_amount<.025:angle=0.
		traveller.sync_camera(eye,px,angle,elevation,texture_bounds.size.x,study,roof_on,dt)

var actor_target=80.
func point(g):
	return traveller.project(g)*texture_bounds.size+texture_bounds.position

func reverse(p):
	return traveller.pick((p-texture_bounds.position)/texture_bounds.size)

func spot(id):
	var sc=s.Rscene[id]
	return Vector2(479-sc.MainEntranceX1,sc.MainEntranceY1)

func linework(path,from,chart=false):
	if path.size()<=from:return
	var coords=PackedVector2Array()
	var marks=PackedInt32Array()
	var projected=PackedVector2Array()
	var window=Rect2(-8,-8,W+16,H+16)
	var bounds=map_box.grow(-4)
	var prev=Vector2.ZERO
	for j in range(from,path.size()):
		var g=Routes.chart(path[j])
		var p=map_xy((g+Vector2(.5,.5))/480.) if chart else point(g)
		if chart and not bounds.has_point(p):
			prev=Vector2.ZERO
			continue
		if not chart and window.has_point(p):
			marks.append(j)
			projected.append(p)
		# Keep crossing segments, even when neither end lies on screen.
		if prev!=Vector2.ZERO and (chart or window.intersects(Rect2(prev,p-prev).abs(),true)):
			coords.append(prev)
			coords.append(p)
		prev=p
	if path.size()-from<2:return
	for i in range(0,coords.size(),2):
		draw_line(coords[i],coords[i+1],Color("132827bc"),6 if chart else 7,true)
	for i in range(0,coords.size(),2):
		draw_line(coords[i],coords[i+1],Color("ffdf94"),2.2 if chart else 3,true)
	if chart and preview.sea:
		for j in range(1,path.size()):
			if not routes.wet(path[j]):continue
			var a=map_xy((Routes.chart(path[j-1])+Vector2(.5,.5))/480.)
			var b=map_xy((Routes.chart(path[j])+Vector2(.5,.5))/480.)
			if bounds.has_point(a) and bounds.has_point(b):
				draw_line(a,b,WATER,2.8,true)
	if chart:return
	for i in marks.size():
		var j=marks[i]
		var p=projected[i]
		var alpha=sin(clock*7-j*.91)*.5+.5
		var color=WATER if routes.wet(path[j]) else GOLD
		Binding.disc(self,p,4+alpha*2,INK)
		Binding.disc(self,p,2.5+alpha*2,color)

func draw_chart_path():
	if preview:linework(preview.path,0,true)

func draw_path():
	if itinerary:
		linework(itinerary.path,maxi(0,itinerary.path.size()-remaining.size()-1))
	elif picked>=0 and preview:
		linework(preview.path,0)
	elif remaining:
		var dot=point(Routes.chart(remaining.back()))
		Binding.arc(self,dot,15.,0,TAU,32,GOLD,2.)
		Binding.disc(self,dot,4.,IVORY)

func paint_world():
	target_marks.clear()
	if paper_mix>0:
		draw_rect(texture_bounds,Color(INK,paper_mix))
		var end=atlas_bounds()
		var width=lerpf(minf(W,H)*3.4,end.size.x,smoothstep(1.17,1.94,view_zoom))
		var t=smoothstep(1.17,1.94,view_zoom)
		var origin=Vector2(W,H)*.5-(eye+Vector2(.5,.5))/480.*width
		var rect=Rect2(origin.lerp(end.position,t),Vector2.ONE*width)
		draw_texture_rect(atlas,rect,false,Color(1,1,1,paper_mix))
	if study>=0 or view_zoom>1.18 or study_blend>.2:return
	draw_path()
	var foot=point(position_grid)
	draw_sites(foot,1.)

func study_controls():
	if vista and mist_full:return
	var width=minf(W-(218. if study in scenic_ids else 36.),575.)
	Binding.band(self,Rect2(19,18,width,84))
	txt(("嵩山曉嵐" if study!=40 else ("洛陽望嶽" if Bank.dragon else "客棧望嶽")) if vista else names.scene[study],46,60,33,GOLD,width*.39)
	if study in scenic_ids:btn("vista","回看院落" if vista else "遠眺山河",W-193,18,174,84,1,23)
	var guide="拖動旋轉　雙指縮放" if touch else "拖動旋轉　滾輪縮放"
	if Bank.dragon and roof_on and not vista:guide="雙指縮放　探看內部" if touch else "滾輪縮放　探看內部"
	side(guide,width*.4,60,width*.57,22,MUTE)
	var y=H-113
	btn("leaveStudy","‹ 返回",20,y,150,83,1)
	if vista:
		btn("quiet","隱藏介面",W*.5-105,y,210,83,1)
	elif Bank.dragon:
		btn("roof","探看內部" if roof_on else "查看外貌",W*.5-120,y,240,83,1)
	elif traveller.compounds.has(study) and traveller.compounds[study].roof:
		var inside=not Bank.info[study].roofs.is_empty()
		var label=("揭瓦看院" if roof_on else "合上屋頂") if inside else ("探看內部" if roof_on else "查看外貌")
		btn("roof",label,W*.5-120,y,240,83,1)
	btn("goSite","進入" if near_door==study else "前往",W-188,y,168,83,2)

func draw_sites(foot,opacity):
	var reserved=[]
	for id in [picked,game.inn_pin,near_door]+points:
		if id<0 or target_marks.has(id) or not id in points or not Bank.info.has(id):continue
		var anchor=point(spot(id))
		if not Rect2(0,100,W,H-155).has_point(anchor):continue
		var active=(id==picked or id==game.inn_pin or id==near_door)
		var w=names.scene[id].length()*24+40.
		var top=point(Bank.info[id].center)
		var pos=top-Vector2(w*.5,maxf(px*(.80+Bank.info[id].span*.61),74.))
		if Bank.dragon and Bank.info[id].has("print_key"):
			var shape=traveller.print_size(id)
			var crown=top.y-(shape.y-shape.z)*px
			pos.y=crown-61.
			if pos.y<109. and px>35.:
				var flank=top.x-(shape.x*.42*px+w)
				if flank<12.:flank=top.x+shape.x*.42*px
				pos=Vector2(flank,maxf(114.,crown+8.))
		pos.x=clampf(pos.x,12.,W-w-12.)
		if pos.y<109 and px>35:pos.x=clampf(pos.x-px*(Bank.info[id].span*.58+1.5),12,W-w-12)
		pos.y=maxf(111,pos.y)
		var r=Rect2(pos,Vector2(w,46))
		if not active and reserved.any(func(q):return q.intersects(r.grow(5))):continue
		if r.grow(19).has_point(foot-Vector2(0,px)):
			r.position.x=clampf(foot.x+w*.13,16,W-w-16)
		if reserved.any(func(q):return q.intersects(r.grow(3))):continue
		reserved.append(r)
		if absf(anchor.x-foot.x)>px*.45 or anchor.y<foot.y-px*1.65 or anchor.y>foot.y+px*2.:
			draw_line(r.get_center(),anchor,Color(.95,.82,.5,.74*opacity),1.6,true)
			Binding.disc(self,anchor,6.,GOLD)
			Binding.disc(self,anchor,3.,INK)
		Binding.tag(self,r,active)
		mid(names.scene[id],r.position.x+7,r.get_center().y,w-14,23,GOLD if active else IVORY,true)
		target_marks[id]=anchor
		hits["door"+str(id)]=r.grow(5)

# Camera prediction is read-only. Cache half-cell samples, indexed by world
# coordinate (terrain is immutable); never hold a route after user takeover.
var trail_angles={}
func trail_angle(cell):
	if trail_angles.has(cell):return trail_angles[cell]
	if trail_angles.size()>=192:trail_angles.clear()
	var angle=traveller.clearance(cell)
	trail_angles[cell]=angle
	return angle

func anticipate_rise(base_angle):
	var here=Routes.chart(routes.here())
	var distance=position_grid.distance_to(here)
	var lead=4.5 if speed<=1 else 6.5
	var result=base_angle
	var prev=here
	# Continuous easing over the upcoming slope; no instantaneous pitch jump
	# on the tick that puts an obstacle at the head of the tile queue.
	for n in mini(remaining.size()+1,8):
		var cell=here if n==0 else Routes.chart(remaining[n-1])
		if n>0:
			distance+=.5
			var angle=trail_angle((prev+cell)*.5)
			result=maxf(result,lerpf(base_angle,angle,1.-smoothstep(1.05,lead,distance)))
			distance+=.5
		if distance>lead:break
		result=maxf(result,lerpf(base_angle,trail_angle(cell),1.-smoothstep(1.05,lead,distance)))
		prev=cell
	return result

# The Dragon locations have their own finished HD scenes. Open them as a
# read-only diorama on demand. No kernel, saved coordinates or input driver.
var room_preview
var preview_site=-1
var preview_span=0.
func release_preview():
	if not room_preview:return
	canvas.texture=traveller.get_texture()
	canvas.material=lens
	room_preview.queue_free()
	room_preview=null
	preview_site=-1

func show_preview(dt):
	if room_preview and preview_site!=study:release_preview()
	if not room_preview:
		var path="res://world_dragon/s%03d.tscn"%study
		if not ResourceLoader.exists(path):return false
		var room=load(path).instantiate()
		room.interactive=false
		room.fit_window=false
		room.render_size=traveller.size
		# Isolate the scene's own CanvasLayer and prevent any inherited
		# gameplay event handlers from receiving click/keyboard input.
		var window=SubViewport.new()
		window.size=traveller.size
		window.own_world_3d=true
		window.gui_disable_input=true
		window.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		window.add_child(room)
		add_child(window)
		if room.hero:room.hero.hide()
		preview_site=study
		room_preview=window
		preview_span=room.S.span
		canvas.material=null
		canvas.texture=window.get_texture()
	var scene=room_preview.get_child(0)
	scene.S.angle=orbit
	scene.S.elev=clampf(elevation,.38,1.34)
	scene.S.span=clampf(preview_span/closeness,12.,112.)
	scene.S.time+=dt
	scene.set_u("tick",scene.S.time)
	scene.set_u("dt",dt)
	scene.update_camera()
	traveller.render_target_update_mode=SubViewport.UPDATE_DISABLED
	return true
