## Title remains the last painting of the intro. UI is drawn at native resolution.
extends Control
const Bind=preload("res://play/folio/binding.gd")
const Art=preload("res://play/battle_art.gd")
const ART="res://play/title/return.png"
const LINE="你我出走半生，歸來仍是少年"
signal selected
signal focused
signal settings
var choices=Control.new()
var reveal:Tween
var first:Button
var audio_button:Button
var has_focus_once=false
var scroll
var safe:Rect2
var cover:Rect2
var portrait=false
var entries=[]
var unit=1.
var center=Vector2.ZERO
var selected_index=0
var major=2   ## 大字项个数（新的人生两项；有「繼續上次」时 3 项），其后为小字项
var quote_y=0.
var warm=Color("3e2518")
var red=Color("972c1d")

func present(items:Array,hold:bool):
	Art.prepare()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	scroll=load(ART) if ResourceLoader.exists(ART) else Art.texture(Image.load_from_file(ART))
	add_child(choices)
	choices.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	choices.draw.connect(_ornament)
	choices.mouse_filter=MOUSE_FILTER_IGNORE
	for i in items.size():
		var entry=items[i]
		var b=Button.new()
		b.text=entry[0]
		b.mouse_default_cursor_shape=CURSOR_POINTING_HAND
		b.add_theme_font_override("font",Art.display)
		for state in ["normal","hover","pressed","focus","hover_pressed"]:
			b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
		b.focus_entered.connect(_focus_choice.bind(i))
		b.mouse_entered.connect(b.grab_focus)
		if entry[1]==null:
			audio_button=b
			b.pressed.connect(settings.emit)
		else:b.pressed.connect(_select.bind(entry[1]))
		choices.add_child(b)
		entries.append(b)
	first=entries[0]
	for i in entries.size():
		var b=entries[i]
		b.focus_neighbor_top=b.get_path_to(entries[posmod(i-1,entries.size())])
		b.focus_neighbor_bottom=b.get_path_to(entries[(i+1)%entries.size()])
	resized.connect(_fit)
	get_window().focus_exited.connect(func():touched=-1;contact=-1)
	_fit()
	if hold:
		choices.hide()
		reveal=create_tween()
		reveal.tween_interval(3.5)
		reveal.tween_callback(_show_choices)
		reveal.tween_property(choices,"modulate:a",1.,.5)
	else:
		first.grab_focus()
		choices.modulate.a=.65
		create_tween().tween_property(choices,"modulate:a",1.,.32).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)

## 标题横幅（16:9）。画面宽高比 ≥1.55：等比放大铺满整屏，只从右侧裁、上下按 .34 分，书法题字完整，不拉伸、不留边；
## 更窄（iPhone Duo 内屏 1.42、iPad 4:3、各种竖屏）：上下排，横幅占顶部全宽，菜单在下方墨色上。
static func stacked(dim)->bool:
	return dim.x<dim.y*1.55

static func art_rect(dim)->Rect2:
	if stacked(dim):return Rect2(0,0,dim.x,dim.x*9./16.)
	var art_w=maxf(dim.x,dim.y*16./9.)
	var r=Rect2(0,0,art_w,art_w*9./16.)
	r.position.y=(dim.y-r.size.y)*.34
	return r

func _fit():
	touched=-1
	contact=-1
	safe=Bind.safe_area(size)
	var w=safe.size.x
	var h=safe.size.y
	portrait=stacked(size)
	cover=art_rect(size)
	## 次要项（第 3 项起）每行最多 3 个、等宽等距：读取存档、声音设置、重看片头并列一行；开发模式多出的项换行
	var minor=maxi(0,entries.size()-major)
	var per=3 if minor>=3 else 2
	var extra=maxi(0,ceili(minor/float(per))-1)
	if portrait:
		## 横幅下方留给菜单的高度不足 42% 时，菜单压到横幅底部渐隐进墨色的那段（最多横幅高的 22%）
		var overlap=clampf(h*.42-(h-cover.size.y),0.,cover.size.y*.22)
		var available=h-cover.size.y+overlap
		unit=minf(w/644.,available/(553.+extra*109))
		center=safe.get_center()
		center.y=cover.end.y-overlap+available*.51
		quote_y=center.y-(264.+extra*52)*unit
	else:
		unit=minf(w/1170.,h/705.)
		center=Vector2(clampf(cover.size.x*.267,safe.position.x+unit*237,w*.39),safe.position.y+h*.625)
		quote_y=maxf(cover.position.y+cover.size.y*.405,safe.position.y+h*.355)
	if not portrait:
		unit=minf(unit,(safe.end.y-quote_y-18.)/(306.+79.*extra))
	var main_w=(521. if portrait else 405.)*unit
	var step=(115. if portrait else 79.)*unit
	var start=quote_y+unit*(82 if portrait else 43)
	var pairs=per==3
	for i in entries.size():
		var b=entries[i]
		var wide=i<major
		var k=i-major
		var row=i if wide else major+k/per
		var cell=main_w/per
		var ww=main_w if wide else cell*.98
		var xx=center.x-main_w*.5+(0. if wide else (k%per)*cell+cell*.01)
		var yy=start+row*step+((18 if portrait else 9)*unit if not wide else 0.)
		b.size=Vector2(ww,step*.95).round()
		b.position=Vector2(xx,yy).round()
		b.add_theme_font_size_override("font_size",maxi(13,roundi(unit*((38 if portrait else 31) if wide else (24 if portrait and pairs else (28 if portrait else (22 if pairs else 25)))))))
		b.add_theme_color_override("font_color",Bind.PAPER if portrait else warm)
		for state in ["focus","hover","pressed","hover_pressed"]:
			b.add_theme_color_override("font_"+state+"_color",Bind.GOLD if portrait else red)
	choices.queue_redraw()
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Bind.INK)
	if portrait:Bind.hills(self,Rect2(Vector2.ZERO,size),.63,Vector2(.1,.2))
	draw_texture_rect(scroll,cover,false)
	if portrait:
		var h=cover.size.y*.22
		## 菜单压到横幅上时（Duo 内屏、iPad 横放），渐隐提前到题句上方就落成纯墨色，字都在墨色上
		var solid=minf(cover.end.y,quote_y-44*unit)
		Bind.wash(self,Rect2(0,solid-h,size.x,h),Color(Bind.INK,0),Bind.INK,false)
		if solid<cover.end.y:draw_rect(Rect2(0,solid,size.x,cover.end.y-solid),Bind.INK)
		Bind.wash(self,Rect2(0,cover.end.y,size.x,size.y-cover.end.y),Bind.INK,Color(Bind.INK,.3),false)
	else:
		Bind.wash(self,Rect2(0,quote_y-34*unit,cover.size.x*.55,size.y-quote_y+34*unit),Color("fff1da45"),Color("fff1da00"))
	var fs=maxi(13,roundi((27 if portrait else 23)*unit))
	draw_string(Art.display,Vector2(center.x-277*unit,quote_y+fs*.34),LINE,1,554*unit,fs,Bind.GOLD if portrait else Color("783a24"))
	## 版本号：右下角，玩家看得出自己是哪一版（12-20 jhz 定，从 1.1 起计）
	var vs=maxi(12,roundi(16*unit))
	var vpos=safe.end-Vector2(18*unit,14*unit)
	draw_string(Art.display,Vector2(vpos.x-300*unit,vpos.y),"v"+str(ProjectSettings.get_setting("application/config/version","1.0.0")),HORIZONTAL_ALIGNMENT_RIGHT,300*unit,vs,Color(Bind.GOLD,.72) if portrait else Color("783a24c0"))

func _ornament():
	var c=Bind.GOLD if portrait else red
	for i in entries.size():
		var r=entries[i].get_rect()
		if i==selected_index:
			if portrait:choices.draw_texture_rect(Art.strokes[1],r,false,Color(1,1,1,.85))
			else:choices.draw_texture_rect(Art.strokes[0],r,false,Color(.84,.53,.31,.20))
			for side in [-1,1]:
				var p=r.get_center()+Vector2(side*r.size.x*.417,0)
				Bind.diamond(choices,p,5.6*unit,c)
				choices.draw_line(p+Vector2(side*7*unit,0),p+Vector2(side*21*unit,0),c,1.2,true)
		if i==major:
			var p=Vector2(center.x,r.position.y-5*unit)
			for side in [1,-1]:
				Bind.wash(choices,Rect2(p,Vector2(r.size.x*side,1.4*unit)),Color(c,.65),Color(c,0))
			Bind.diamond(choices,p,4.3*unit,c)

func _show_choices():
	choices.modulate.a=0.
	choices.show()
	first.grab_focus()
var touched=-1
var contact=-1
var origin=Vector2.ZERO
func _input(event):
	if reveal and reveal.is_running() and event.is_pressed():
		get_viewport().set_input_as_handled()
		reveal.kill()
		_show_choices()
		choices.modulate.a=1.
		return
	if not choices.visible or not visible:return
	if event is InputEventScreenTouch or event is InputEventScreenDrag:
		if event.device==InputEvent.DEVICE_ID_EMULATION:return
		get_viewport().set_input_as_handled()
		if event is InputEventScreenDrag:
			if event.position.distance_to(origin)>18:touched=-1
		elif event.pressed:
			if contact>=0:touched=-1;return
			origin=event.position
			contact=event.index
			touched=-1
			for i in entries.size():
				if entries[i].get_rect().has_point(event.position):
					touched=i
					entries[i].grab_focus()
					break
		elif event.index==contact:
			contact=-1
			if not event.canceled and touched>=0 and entries[touched].get_rect().has_point(event.position):
				entries[touched].pressed.emit()
			touched=-1
func _focus_choice(i):
	selected_index=i
	choices.queue_redraw()
	if has_focus_once:focused.emit()
	has_focus_once=true
func _select(action:Callable):
	if is_queued_for_deletion():return
	selected.emit()
	hide()
	queue_free()
	action.call()
