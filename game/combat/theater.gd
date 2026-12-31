extends Node2D
## Standalone, seeded review arena. Uses unmodified KysBattle area generation.
const Player=preload("res://combat/battle_player.gd")
const Actor=preload("res://combat/fighter.gd")
const Air=preload("res://combat/air.gdshader")
const Ground=preload("res://combat/ground.gdshader")
const PAPER=Color("ffe6ac")
const OFFWHITE=Color("deeee4")
const CELADON=Color("97d8c2")
const CENTER=Vector2(640,380)
const MODES=["单体","直线","十字","方阵"]
const FACES=["右上","右下","左上","左下"]
var index=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/repertoire.json"))
var player=Player.new()
var scene
var core
var entry
var shot=43
var facing=1
var time=0.
var start=0.
var finish=0.
var base=Vector2.ZERO
var zoom=1.
var pitch=1.
var pause=false
var mute=false
var sound=false
var clock=0.
var light=ShaderMaterial.new()
var lens=ShaderMaterial.new()
var hud=Node2D.new()
var font:Font=load("res://fonts/wenkai.ttf")
var stage=Sprite2D.new()
var controls=Control.new()
var pick=OptionButton.new()
var timeline=HSlider.new()
var status
var output=OS.get_environment("SERIES")
var recording=false
var overlay=false
var headroom=0.
var closing=false

func _ready():
	get_window().content_scale_size=Vector2i(1280,800)
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	get_window().size=Vector2i(1280,800)
	var im=Image.new()
	preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes("res://combat/art/garden.bin"))
	im.convert(Image.FORMAT_RGBA8)
	stage.texture=ImageTexture.create_from_image(im)
	stage.position=Vector2(640,400)
	stage.scale=Vector2.ONE*1.84
	light.shader=Ground
	light.set_shader_parameter("lawn",true)
	light.set_shader_parameter("center",Vector2(540,441))
	stage.material=light
	add_child(stage)
	stage.z_index=-5
	add_child(player)
	player.set_process(false)
	player.sound_enabled=false
	var post=ColorRect.new()
	post.size=Vector2(1280,800)
	post.z_index=220
	post.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.shader=Air
	post.material=lens
	add_child(post)
	hud.z_index=230
	hud.draw.connect(labels)
	add_child(hud)
	core=KysCore.new("res://core/data_dos",self)
	scene=core.event.battle_factory.call()
	core.save.Where=1
	core.save.CurScene=0
	recording=output!=""
	if recording:
		controls.free()
		pick.free()
		timeline.free()
		DirAccess.make_dir_recursive_absolute(output)
		call_deferred("record_views" if OS.get_environment("QUAD")!="" else "record")
	else:
		if get_tree().current_scene==self:get_tree().auto_accept_quit=false
		menu()
		choose(43)

func _notification(what):
	if what==NOTIFICATION_WM_CLOSE_REQUEST and not recording and not closing and is_inside_tree():
		if get_tree().current_scene!=self:return
		closing=true
		pause=true
		player.voice.stop()
		player.voice.stream=null
		# Allow the audio mixer to release the active sample before destroying the viewport.
		await get_tree().create_timer(.32,true,false,true).timeout
		get_tree().quit()

func _exit_tree():
	player.voice.stop()
	player.voice.stream=null
	player.unbind()
	scene=null
	if core:
		core.event.battle_factory=Callable()
		core.event.api=null
		KysEvent.inst=null
		KysSave.inst=null
		KysCore._cache.clear()

func request(_x):return null

func make_button(x,w,title,fn):
	var b=Button.new()
	b.text=title
	b.focus_mode=Control.FOCUS_NONE
	b.position=Vector2(x,739)
	b.size=Vector2(w,41)
	b.pressed.connect(fn)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	controls.add_child(b)
	return b

func menu():
	controls.z_index=231
	controls.size=Vector2(1280,800)
	controls.mouse_filter=Control.MOUSE_FILTER_IGNORE
	controls.theme=Theme.new()
	controls.theme.default_font=font
	controls.theme.default_font_size=17
	for type in ["Button","OptionButton"]:
		for state in ["normal","pressed","hover","hover_pressed"]:
			var plate=StyleBoxFlat.new()
			plate.bg_color=Color("1e3936") if state=="normal" else Color("375952")
			plate.set_corner_radius_all(5)
			plate.content_margin_left=12.
			plate.content_margin_right=12.
			controls.theme.set_stylebox(state,type,plate)
			controls.theme.set_color("font_color",type,OFFWHITE)
	add_child(controls)
	timeline.position=Vector2(35,703)
	timeline.size=Vector2(1210,23)
	timeline.step=1.
	timeline.value_changed.connect(func(v):set_pause(true);seek(v))
	timeline.focus_mode=Control.FOCUS_NONE
	controls.add_child(timeline)
	make_button(35,86,"上一式",func():choose(shot-1))
	make_button(130,86,"下一式",func():choose(shot+1))
	pick.position=Vector2(226,739)
	pick.size=Vector2(320,41)
	pick.fit_to_longest_item=false
	pick.get_popup().max_size=Vector2i(510,540)
	pick.get_popup().add_theme_font_override("font",font)
	pick.get_popup().add_theme_font_size_override("font_size",17)
	for row in index:pick.add_item("%03d　%s  ·  %s"%[pick.item_count,row.title,row.actor])
	pick.item_selected.connect(choose)
	controls.add_child(pick)
	var face=make_button(560,99,"右下",func():pass)
	face.pressed.connect(func():
		facing=posmod(facing+1,4)
		face.text=FACES[facing]
		choose(shot))
	status=make_button(668,82,"暂停",func():set_pause(not pause))
	make_button(759,82,"重播",func():restart())
	var speed=make_button(850,107,"原速",func():pass)
	speed.pressed.connect(func():
		pitch=.5*pitch if pitch>.26 else 1.
		speed.text={1.:"原速",.5:"半速",.25:"四分之一"}[pitch]
		player.voice.stop())
	var cover=make_button(966,138,"显示命中格",func():pass)
	cover.pressed.connect(func():
		overlay=not overlay
		cover.text="隐藏命中格" if overlay else "显示命中格"
		queue_redraw())
	var audio=make_button(1113,132,"关闭声音",func():pass)
	audio.pressed.connect(func():
		mute=not mute
		if mute:player.voice.stop()
		audio.text="播放声音" if mute else "关闭声音")

func set_pause(v):
	pause=v
	player.voice.stop()
	status.text="播放" if v else "暂停"

func restart():
	sound=false
	player.voice.stop()
	if not recording:set_pause(false)
	seek(start)

func choose(n):
	shot=posmod(n,index.size())
	if not recording:pick.select(shot)
	entry=index[shot]
	var mode=int(entry.area)
	var effect=int(entry.effect)
	var role=int(entry.role)
	var grid=[Vector2i(-1,0),Vector2i(0,1),Vector2i(0,-1),Vector2i(1,0)][facing]
	var side=Vector2i(-grid.y,grid.x)
	var origin=Vector2i(30,30)
	var center=origin+grid*(4 if mode==1 else 3)
	var positions=[origin,center]
	if mode==3:positions.append_array([center+Vector2i(1,-1),center-Vector2i(1,-1)])
	if mode==1:positions.append(center-grid*2)
	if mode==2:positions.append_array([origin-grid*3,origin-side*3,origin+side*3])
	player.unbind()
	KysRand.srand(7)
	scene.BRoleAmount=positions.size()
	var opponents=[1,4,12,46,24,48]
	opponents.erase(role)
	for i in positions.size():
		scene.InitialBRole(i,role if i==0 else opponents[i-1],int(i>0),positions[i].x,positions[i].y)
		scene.Brole[i].Face=facing if i==0 else 3-facing
	scene.Bx=origin.x
	scene.By=origin.y
	scene.Ax=center.x
	scene.Ay=center.y
	scene.SetAminationPosition(origin.x,origin.y,center.x,center.y,mode,4 if mode==1 else 3,1)
	scene.PlayActionAmination(0,int(entry.style))
	var cells=scene._layer_list(4)
	var before=KysRand.count
	var stride=214. if mode!=0 else 155.
	player.bind(scene,func(x,y):return Vector2((y-x)*stride,(x+y-60)*stride*.5))
	player.named_magic=int(entry.magic)
	player.named_item=int(entry.item)
	var ok=player.begin({"type":"magic_animation","bnum":0,"effect":effect,"area":cells})
	assert(ok and player.no_bank.is_empty())
	assert(player.impacts.size()==Array(cells).filter(func(z):return z>0).size())
	assert(player.current.head==int(entry.key))
	assert(player.current.face==facing)
	assert(KysRand.count==before)
	var rect=Rect2(player.current.home,Vector2.ZERO)
	for u in player.units.values():rect=rect.expand(u.home)
	for f in player.impacts:rect=rect.expand(f.target_feet)
	# Fit projected endpoints and the entire motif, including the space above the target.
	var frame=Rect2(rect.position-Vector2(214.,472.),rect.size+Vector2(428.,554.))
	for fx in player.impacts:
		if fx.primary or fx.brushwork.focus:frame=frame.merge(fx.envelope())
	base=frame.get_center()
	zoom=minf(1.125,minf(1140./frame.size.x,597./frame.size.y))
	start=-player.phase_start-13.
	finish=player.limit-player.phase_start+42.
	if not recording:
		timeline.min_value=start
		timeline.max_value=finish
	restart()

func seek(at):
	time=clampf(at,start,finish)
	player.elapsed=player.phase_start+time
	player.paint_clock()
	var key=player.impacts[0]
	var peak=0.
	for fx in player.impacts:
		if fx.light>key.light+.27 and fx.brushwork.focus:key=fx
		if fx.age>=0. and fx.brushwork.focus:
			peak=maxf(peak,fx.path_fx.shock*(1.-smoothstep(.1,11.,fx.age)))
	var push=1.+.061*smoothstep(start,player.contact_frame,time)*(1.-smoothstep(finish-39.,finish,time))+.027*peak
	player.scale=Vector2.ONE*(zoom*push)
	player.position=CENTER-base*player.scale+Vector2(4.3*cos(time*2.05),3.9*sin(time*1.85))*peak
	light.set_shader_parameter("lamp",player.transform*key.lamp-Vector2(100,-41))
	light.set_shader_parameter("hue",Vector3(key.tint.r,key.tint.g,key.tint.b))
	light.set_shader_parameter("power",key.light)
	light.set_shader_parameter("dim",key.dim)
	lens.set_shader_parameter("radius",key.radius*zoom)
	lens.set_shader_parameter("direction",key.dir)
	lens.set_shader_parameter("source",(player.transform*key.dest)/Vector2(1280.,800.))
	lens.set_shader_parameter("shock",peak)
	lens.set_shader_parameter("strength",minf(.86,key.light*.61+key.dim*.24))
	if not recording:timeline.set_value_no_signal(time)
	hud.queue_redraw()
	queue_redraw()

func _process(dt):
	if recording or pause or entry==null:return
	clock+=dt
	if time>=finish:restart()
	if time>=player.cue_shift-12. and not sound:
		sound=true
		if pitch==1. and not mute:player.voice.play((time+12.-player.cue_shift)/60.)
	seek(time+minf(.05,dt)*60.*pitch)

func _draw():
	if entry==null:return
	if overlay:
		for f in player.impacts:
			var p=player.transform*f.target_feet
			var dx=Vector2(138.,0.)*zoom
			var dy=Vector2(0.,69.)*zoom
			var a=.22+.54*exp(-absf(f.age)*.21)
			draw_colored_polygon([p-dx,p-dy,p+dx,p+dy],Color(f.tint,a*.42))
			draw_polyline([p-dx,p-dy,p+dx,p+dy,p-dx],Color(f.tint,a),1.5,true)
	for actor in player.units.values():
		var off=Vector2(0.,actor.foot_lift)
		draw_set_transform(player.transform*(actor.position+off),0.,Vector2(1.,.28)*zoom)
		for j in 7:draw_circle(Vector2.ZERO,130.-j*12.,Color(.01,.02,.03,.083),true,-1.,true)

func label(at,s,size,col,align=HORIZONTAL_ALIGNMENT_LEFT,width=-1.):
	hud.draw_string_outline(font,at,s,align,width,size,5,Color(.015,.033,.034,.76))
	hud.draw_string(font,at,s,align,width,size,col)

func labels():
	if entry==null:return
	var floor=733 if recording else 692
	hud.draw_rect(Rect2(0,floor,1280,800-floor),Color("0d201fee"))
	hud.draw_line(Vector2(0,floor),Vector2(1280,floor),Color("48645a"),1.)
	var shape=MODES[int(entry.area)]
	label(Vector2(38,47),"演武    /    "+("暗器" if entry.item>=0 else "武学"),19,CELADON)
	label(Vector2(36,96),entry.title,38,PAPER)
	label(Vector2(736,49),"%s      ·      %s      ·      %d 格"%[entry.actor,shape,player.impacts.size()],21,OFFWHITE,HORIZONTAL_ALIGNMENT_RIGHT,502)
	if recording:
		label(Vector2(38,774),"招式演示     /     "+FACES[facing],18,CELADON)
		label(Vector2(640,775),"%03d    /    %03d"%[shot+1,index.size()],19,OFFWHITE,HORIZONTAL_ALIGNMENT_RIGHT,600)
		hud.draw_line(Vector2(0,floor),Vector2(1280.*(time-start)/(finish-start),floor),PAPER,3.)

func _unhandled_key_input(event):
	if not event is InputEventKey or not event.pressed or recording:return
	match event.keycode:
		KEY_UP:choose(shot-1)
		KEY_DOWN:choose(shot+1)
		KEY_SPACE:set_pause(not pause)
		KEY_R:restart()
		KEY_LEFT:set_pause(true);seek(roundf(time)-1.)
		KEY_RIGHT:set_pause(true);seek(roundf(time)+1.)

func record():
	var book=FileAccess.open(output+"/timeline.tsv",FileAccess.WRITE)
	var selected=OS.get_environment("EXHIBIT")
	var picks=range(index.size()) if selected.is_empty() else Array(selected.split(","))
	var total=0
	var step=2 if OS.get_environment("HD60")=="" else 1
	var dry=OS.get_environment("SAMPLE")!=""
	var angles=[1] if not dry else [0,1,2,3]
	for n in picks:
		for ang in angles:
			facing=ang
			choose(int(n))
			print(shot," ",entry.title," ",facing," ",player.impacts.size()," ",player.victims.size()," ",start," ",finish)
			book.store_line("%d\t%d\t%d\t%d\t%s\t%d\t%d\t%d"%[total,shot,entry.key,entry.effect,entry.title,-start-12+player.cue_shift,player.impacts.size(),player.victims.size()])
			book.flush()
			var poses=range(int(start),int(finish),step)
			if dry:poses=[int(start),int(player.current.takeoff),int(player.contact_frame+player.impacts[0].delay-5),int(player.contact_frame+player.impacts[0].delay+6),int(finish)]
			for tick in poses:
				seek(tick)

				await RenderingServer.frame_post_draw
				var shot_image=get_viewport().get_texture().get_image()
				if dry:shot_image.resize(560,350,Image.INTERPOLATE_LANCZOS)
				if shot_image.save_jpg(output+"/%06d.jpg"%total,.94)!=OK:get_tree().quit(1);return
				total+=1
	book.close()
	print("RECORDED ",picks.size()," x ",angles.size()," / ",total)
	get_tree().quit()


func record_views():
	# Render actual actor facings and area cells. The four presentations are sampled
	# against each direction's own main impact, without changing the combat clock.
	var subset=OS.get_environment("EXHIBIT")
	var ids=range(index.size()) if subset.is_empty() else Array(subset.split(","))
	var probe=OS.get_environment("PROBE")!=""
	var step=2
	var book=FileAccess.open(output+"/views.tsv",FileAccess.WRITE)
	var count=0
	hud.visible=false
	for id in ids:
		for ang in [2,0,3,1]:
			facing=ang
			choose(int(id))
			var fx=player.impacts[0]
			var impact=roundi(player.contact_frame+fx.delay)
			var lo=int(start)-impact
			var hi=int(finish)-impact
			var ticks=range(lo,hi,step)
			if probe:ticks=[lo,-20,-13,-7,-2,5,11,21,hi]
			var dir=output+"/%03d-%d"%[int(id),ang]
			DirAccess.make_dir_recursive_absolute(dir)
			var zero=player.current.home
			var vector=fx.target_feet-zero
			assert(vector.normalized().dot(Actor.AXES[ang].normalized())>.999)
			assert(fx.dir.dot(vector.normalized())>.999)
			var slopes={}
			var max_layers=0
			var hit_on_screen=true
			for tick in ticks:
				seek(impact+tick)
				var pos=player.transform*fx.dest
				hit_on_screen=hit_on_screen and Rect2(0.,0.,1280.,800.).has_point(pos)
				assert(absf(fx.age-tick)<.02)
				max_layers=maxi(max_layers,fx.legend.live)
				for name in fx.legend.motifs:slopes[name]=true
				await RenderingServer.frame_post_draw
				var im=get_viewport().get_texture().get_image()
				if probe:im.resize(504,315,Image.INTERPOLATE_LANCZOS)
				else:im.resize(680,425,Image.INTERPOLATE_BILINEAR)
				var path=dir+"/%03d.jpg"%(tick+160)
				if im.save_jpg(path,.94)!=OK:get_tree().quit(1);return
				count+=1
			assert(hit_on_screen)
			book.store_line("%s\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%d\t%s"%[str(int(id)),ang,lo,hi,impact,player.impacts.size(),player.victims.size(),max_layers,vector.x,vector.y,",".join(slopes.keys())])
			book.flush()
		print("view ",id," ",entry.title," ",count)
	book.close()
	print("VIEWS complete ",ids.size()," x 4 = ",ids.size()*4," / ",count)
	get_tree().quit()

