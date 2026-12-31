extends Node2D
## This overlay pauses only its presenter. Story globals, auto mode, tick
## rate and the DOS save are untouched. Settings live outside save slots.
const PATH="user://battle_view.cfg"
const ROWS=[
 ["鏡頭調度",["隨招","穩定"]],
 ["鏡頭震動",["開","關"]],
 ["強光閃爍",["標準","減弱"]],
 ["戰場標記",["精簡","高對比"]],
 ["繪製品質",["自動","精細","節能"]],
 ["戰鬥配樂",["關","輕","標準","強"]],
 ["招式音效",["關","輕","標準","強"]]]
const KEYS=["camera","shake","light","contrast","quality","music","effects"]
const Art=preload("res://play/battle_art.gd")
const Binding=preload("res://play/folio/binding.gd")
const TEA=Binding.GOLD
const MILK=Color("fff1cd")
const JADE=Color("97dfcd")
var values=[0,0,0,0,0,2,2]
var stage
var opened=false
var suspended=false
var locked=false
var temporary=false
var launch_at=-100.
var focus=0
var pressed=-2
var pointer=-1
var pointer_down=Vector2.ZERO
var chip=Rect2()
var writing=false
var ready_to_open=false
var resolution=-1

func install(host):
	stage=host
	z_index=3200
	host.add_child(self)
	temporary=not (host.game is Node) or OS.get_environment("KYS_COMBAT_TEST")=="1"
	var cfg=ConfigFile.new()
	if not temporary:cfg.load(PATH)
	read_settings(cfg,OS.has_feature("mobile"))
	if host.game is Node and host.game.get("ensemble")!=null:
		var levels=host.game.ensemble.levels
		for i in 4:
			# Honour the game's category mute. Keep our calibrated mix at
			# the game's default 8/10, without touching global audio buses.
			var gain=pow(float(levels[i])/8.,1.55)
			host.player.mix.category[i]=maxf(-80.,linear_to_db(gain))
	apply()

func read_settings(cfg,mobile):
	values[0]=int(mobile)
	for i in values.size():
		values[i]=clampi(int(cfg.get_value("combat",KEYS[i],values[i])),0,ROWS[i][1].size()-1)

func save_settings():
	if temporary or not writing:return
	var cfg=ConfigFile.new()
	for i in values.size():cfg.set_value("combat",KEYS[i],values[i])
	if cfg.save(PATH)!=OK:push_warning("無法儲存戰鬥顯示設定")
	writing=false

func begin():
	ready_to_open=true
	launch_at=stage.clock
	apply()

func apply():
	resolution=values[4]
	var reduced=resolution==2 or (resolution==0 and (OS.has_feature("mobile") or OS.get_environment("LITE")!=""))
	stage.director.daylight.engine_lite=reduced
	var floor_view=stage.director.floor_view
	var view=floor_view.site
	if view:
		view.main_vp.scaling_3d_scale=.78 if reduced else 1.
		view.main_vp.msaa_3d=Viewport.MSAA_2X if reduced else Viewport.MSAA_4X
	if floor_view.props:
		floor_view.props.scaling_3d_scale=.78 if reduced else 1.
		floor_view.props.msaa_3d=Viewport.MSAA_DISABLED if reduced else Viewport.MSAA_2X
	for actor in stage.player.units.values():actor.material_body.set_shader_parameter("soft_flash",float(values[2]))
	stage.player.mix.effect_level=values[6]
	stage.player.mix.music_level=values[5]

func freeze():
	var should=opened or suspended
	if should==locked:return
	locked=should
	stage.playback_press=-1
	stage.gestures.clear()
	if stage.ui_box:stage.ui_box.release_press()
	stage.player.process_mode=Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT
	if stage.ui_box:stage.ui_box.process_mode=Node.PROCESS_MODE_DISABLED if locked else Node.PROCESS_MODE_INHERIT
	pointer=-1
	pressed=-2

func cancel_pointer():
	pointer=-1
	pressed=-2

func background(flag):
	if flag and not suspended:save_settings()
	if suspended==flag:return
	suspended=flag
	freeze()
	if not flag:
		stage.call_deferred("resize_stage")
		queue_redraw()

func toggle():
	opened=not opened
	freeze()
	if not opened:save_settings()
	queue_redraw()

func cycle(i,d=1):
	values[i]=posmod(values[i]+d,ROWS[i][1].size())
	if i==0:stage.resize_stage()
	focus=i
	writing=true
	apply()
	queue_redraw()

func menu():
	var area=stage.extent-Vector2(stage.safe.x+stage.safe.z,stage.safe.y+stage.safe.w)
	var portrait=stage.touch and area.y>area.x
	var size=Vector2(minf(652. if portrait else 578.,area.x-36.),minf(832. if portrait else 628.,area.y-38.))
	return Rect2(Vector2(stage.safe.x,stage.safe.y)+((area-size)*.5).round(),size)

func row(i):
	var frame=menu()
	var h=(frame.size.y-103.)/8.
	return Rect2(frame.position+Vector2(29.,76.+i*h),Vector2(frame.size.x-58.,h-4.))

func hit(point):
	if not opened:return -1 if chip.has_point(point) else -2
	for i in 8:
		if row(i).has_point(point):return i
	return -1 if not menu().has_point(point) else -2

func consume(event):
	if suspended:return true
	if not ready_to_open or stage.summary!="":return false
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F2:
			toggle()
			return true
		if not opened:return false
		match event.keycode:
			KEY_ESCAPE:toggle()
			KEY_UP:focus=posmod(focus-1,8)
			KEY_DOWN,KEY_TAB:focus=(focus+1)%8
			KEY_LEFT,KEY_RIGHT,KEY_SPACE,KEY_ENTER,KEY_KP_ENTER:
				if focus==7:toggle()
				else:cycle(focus,-1 if event.keycode==KEY_LEFT else 1)
		queue_redraw()
		return true
	if event is InputEventMouseMotion and opened:
		var id=hit(stage.make_input_local(event).position)
		if id>=0:focus=id
		queue_redraw()
		return true
	if event is InputEventMouseButton or event is InputEventScreenTouch:
		var touch=event is InputEventScreenTouch
		if not touch and (event.device==InputEvent.DEVICE_ID_EMULATION or event.button_index!=MOUSE_BUTTON_LEFT):return opened
		var index=event.index if touch else 1000
		var point=stage.make_input_local(event).position
		var id=hit(point)
		if event.pressed:
			if pointer!=-1:
				if touch and index!=pointer:pressed=-2
				return opened
			if id==-2 and not opened:return false
			pointer_down=point
			pointer=index
			pressed=id
			return true
		if index==pointer:
			pointer=-1
			if pressed==id and not event.canceled and (not touch or point.distance_to(pointer_down)<=16.):
				if id==-1 or id==7:toggle()
				elif id>=0:cycle(id,-1 if point.x<row(id).end.x-91. else 1)
			pressed=-2
			return true
	if event is InputEventScreenDrag and event.index==pointer:
		if stage.make_input_local(event).position.distance_to(pointer_down)>16.:pressed=-2
		return true
	return opened

func draw_chip(cv,at):
	chip=Rect2(at,Vector2(55.,54.) if stage.touch else Vector2(44.,42.))
	var center=chip.get_center()
	Binding.tag(cv,chip.grow(-2.))
	var color=TEA
	for j in 3:
		var p=center+Vector2(0,(j-1)*6.)
		var q=p+Vector2([-4.,5.,-2.][j],0)
		cv.draw_line(p-Vector2(10,0),p+Vector2(10,0),color,1.5,true)
		cv.draw_circle(q,3.,color,true,-1.,true)
		cv.draw_circle(q,1.24,Color("142828"))

func text_at(p,word,size,color,center=false):
	var font=Art.display if Art.display else stage.font if stage.font_available else ThemeDB.fallback_font
	if center:p.x-=font.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x*.5
	draw_string(font,p.round(),word,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func _process(_delta):
	if not opened and stage and stage.clock-launch_at<40.:queue_redraw()

func _draw():
	if not stage:return
	if not opened:
		var age=stage.clock-launch_at
		if age<0. or age>29. or not ready_to_open or stage.controls_open() or stage.player.active:return
		var fade=smoothstep(0.,5.,age)*(1.-smoothstep(18.,26.,age))
		if fade<.01:return
		var center=stage.extent*.5
		var width=333.+56.*fade
		if Art.ink:
			draw_texture_rect(Art.strokes[0],Rect2(center-Vector2(width,75.),Vector2(width*2.,150.)),false,Color(.035,.063,.08,fade*.94))
		else:draw_rect(Rect2(center-Vector2(width,55.),Vector2(width*2.,110.)),Color(.021,.036,.041,fade*.77))
		var who=stage.title.split("　")[0]
		text_at(center+Vector2(0.,14.),who,44,Color(MILK,fade),true)
		for side in [-1.,1.]:
			var p=center+Vector2(side*(width-78.),0.)
			draw_line(p,p-Vector2(side*47.,0.),Color(TEA,fade),2.)
			draw_circle(p,3.,Color(TEA,fade))
		return
	draw_rect(Rect2(Vector2.ZERO,stage.extent),Color(.012,.023,.032,.63))
	var frame=menu()
	Binding.paper(self,frame)
	Binding.rule(self,frame.position.x+30,frame.position.y+67,frame.size.x-60,true)
	text_at(frame.position+Vector2(41,52),"戰鬥設定",32,MILK)
	text_at(frame.position+Vector2(frame.size.x-146.,49),"暫停中",20,TEA)
	for i in 8:
		var rect=row(i)
		var c=rect.get_center()
		if focus==i and i!=7:Binding.mark(self,rect)
		if i==7:
			Binding.action(self,rect,2,focus==i,pressed==i)
			text_at(c+Vector2.DOWN*8.,"繼續戰鬥",24,Binding.INK,true)
			break
		draw_line(rect.position+Vector2(0,rect.size.y),rect.end,Color(TEA,.2))
		text_at(Vector2(rect.position.x+15.,c.y+8.),ROWS[i][0],27 if frame.size.y>710. else 22,MILK)
		text_at(Vector2(rect.end.x-91.,c.y+8.),ROWS[i][1][values[i]],26 if frame.size.y>710. else 22,JADE,true)
		for side in [-1.,1.]:
			var p=Vector2(rect.end.x-91.+side*63.,c.y)
			draw_polyline([p+Vector2(-side*5.,-6.),p,p+Vector2(-side*5.,6.)],TEA,1.8,true)
