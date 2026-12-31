extends "res://play/inn/surface.gd"
## Real buttons keep keyboard traversal, press cancellation and accessibility.
var list=Control.new()
var search=LineEdit.new()
var all_rows=[]
var touched=null
var pressed_index=-1
var back_button=Button.new()
var older=Button.new()
var newer=Button.new()
var heading=""
var entries=[]
var start=0
var limit=1
var cols=1
var pressed_at=Vector2.ZERO
var drag=false
var saves=false
var world_list=false
var right=0.
var left=0.
var top=0.
var bottom=0.
var back_action:Callable

func _ready():
	prepare_style()
	add_child(list)
	add_child(search)
	search.placeholder_text="查找地名或座標"
	search.clear_button_enabled=true
	search.add_theme_font_override("font",Art.display)
	search.add_theme_font_size_override("font_size",23)
	search.add_theme_color_override("font_color",IVORY)
	search.add_theme_color_override("font_placeholder_color",MUTE)
	search.add_theme_stylebox_override("normal",Binding.style(Color("0c242de8"),LINE,1,10))
	search.add_theme_stylebox_override("focus",Binding.style(Color.TRANSPARENT,GOLD,1,10))
	search.text_changed.connect(filter_rows)
	search.text_submitted.connect(func(_term):
		if not entries.is_empty():list.get_child(0).grab_focus())
	get_window().focus_exited.connect(end_drag)
	for b in [back_button,older,newer]:
		add_child(b)
		prepare(b)
	back_button.pressed.connect(back)
	older.pressed.connect(turn.bind(-1))
	newer.pressed.connect(turn.bind(1))
	get_viewport().size_changed.connect(resize)
	hide()

func prepare(b):
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for key in ["normal","focus","pressed","hover","disabled","hover_pressed"]:
		b.add_theme_stylebox_override(key,StyleBoxEmpty.new())
		b.add_theme_color_override("font_color" if key=="normal" else "font_"+key+"_color",Color.TRANSPARENT)
	b.add_theme_font_size_override("font_size",1)
	b.focus_entered.connect(queue_redraw)
	b.focus_exited.connect(queue_redraw)
	b.mouse_entered.connect(b.grab_focus)
	b.button_down.connect(queue_redraw)
	b.button_up.connect(queue_redraw)
	b.clip_text=true

func display(host,title,items):
	game=host
	motion_layer.reset()
	motion_layer.enter("index",host.still_panels)
	heading=title
	saves=title=="讀取存檔"
	world_list=title=="江湖行旅"
	start=0
	entries=items.duplicate()
	var last=entries.pop_back()
	back_button.text=last[0]
	back_action=last[1]
	older.text="上一頁"
	newer.text="下一頁"
	all_rows=entries.duplicate()
	search.clear()
	search.visible=not saves and entries.size()>12
	show()
	filter_rows("")

func filter_rows(term):
	start=0
	entries=all_rows.filter(func(row):return term.strip_edges().is_empty() or term.strip_edges() in row[0])
	for b in list.get_children():
		list.remove_child(b)
		b.queue_free()
	for row in entries:
		var b=Button.new()
		b.text=row[0]
		prepare(b)
		b.pressed.connect(choose.bind(row[1]))
		list.add_child(b)
	end_drag()
	resize()

func back():choose(back_action,"back")
func choose(fn,sound="set"):
	if not visible or drag:return
	game.ensemble.cue(sound)
	hide()
	fn.call()

func resize():
	if not visible:return
	layout()
	end_drag()
	search.position=Vector2(52,127) if tall else Vector2(W-659,34)
	search.size=Vector2(W-108 if tall else 410,65)
	left=50. if tall else W*.382
	right=W-56
	top=215. if tall else 136.
	bottom=H-141.
	cols=1 if saves or entries.size()<=5 else (2 if tall or W<1450 else 3)
	limit=cols*maxi(1,floori((bottom-top)/(100. if saves else 83.)))
	start=start/limit*limit
	reflow()
func turn(step):
	if entries.size()<=limit:return
	start=posmod(start/limit+step,ceili(entries.size()/float(limit)))*limit
	game.ensemble.cue("page")
	reflow()
func reflow():
	var n=maxi(1,limit/cols)
	var height=minf((bottom-top)/n,115.)
	for j in entries.size():
		var b=list.get_child(j)
		var i=j-start
		b.visible=i>=0 and i<limit
		if not b.visible:continue
		b.size=Vector2((right-left)/cols-9,height-4)
		b.position=Vector2(left+i%cols*(right-left)/cols,top+i/cols*height)
	back_button.position=Vector2(W-220,28)
	back_button.size=Vector2(174,78)
	older.visible=entries.size()>limit
	newer.visible=older.visible
	older.position=Vector2(left,H-125)
	newer.position=Vector2(right-154,H-125)
	older.size=Vector2(154,79)
	newer.size=older.size
	if search.has_focus():pass
	elif entries.is_empty():back_button.grab_focus()
	else:list.get_child(start).grab_focus()
	queue_redraw()
func _input(ev):
	if not visible:return
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_ESCAPE:
				if search.has_focus() or search.text!="":
					search.release_focus()
					filter_rows("")
					search.clear()
				else:back()
			KEY_F:
				if search.visible and (ev.ctrl_pressed or ev.meta_pressed):search.grab_focus()
				else:return
			KEY_PAGEUP:turn(-1)
			KEY_PAGEDOWN:turn(1)
			_:return
		get_viewport().set_input_as_handled()
	elif ev is InputEventMouseButton and ev.pressed:
		drag=false
		if ev.button_index==MOUSE_BUTTON_RIGHT:back()
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_UP,MOUSE_BUTTON_WHEEL_DOWN]:turn(-1 if ev.button_index==MOUSE_BUTTON_WHEEL_UP else 1)
	elif ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		if ev.device==InputEvent.DEVICE_ID_EMULATION:return
		var pos=(ev.position-inset)/scale
		if pressed_index<0 and search.visible and search.get_rect().has_point(pos):return
		get_viewport().set_input_as_handled()
		if ev is InputEventScreenDrag:
			if pressed_index==ev.index and ev.position.distance_to(pressed_at)>16:drag=true
		elif ev.pressed:
			if pressed_index!=-1:end_drag();return
			pressed_index=ev.index
			pressed_at=ev.position
			for b in list.get_children()+[back_button,older,newer]:
				if b.visible and b.get_rect().has_point(pos):
					touched=b
					b.grab_focus()
					break
		elif ev.index==pressed_index:
			if not ev.canceled:
				if drag:
					if absf(ev.position.y-pressed_at.y)>45:turn(1 if ev.position.y<pressed_at.y else -1)
				elif is_instance_valid(touched) and touched.get_rect().has_point(pos):
					touched.pressed.emit()
			end_drag()

func end_drag():
	touched=null
	pressed_index=-1
	drag=false
func foot(b):
	Binding.action(self,b.get_rect(),0,b.has_focus(),b.button_pressed)
	mid(b.text,b.position.x,b.get_rect().get_center().y,b.size.x,25,GOLD)
func _draw():
	var canvas=Rect2(-position/scale,get_viewport_rect().size/scale)
	draw_rect(canvas,INK)
	Binding.hills(self,canvas,.93,Vector2(.21,.12))
	Binding.wash(self,canvas,Color("07192418"),Color("081921ed"),not tall)
	Binding.wash(self,canvas,Color("07182200"),Color("071822bc"),not tall)
	Binding.edge(self,Rect2(16,15,W-32,H-30))
	Binding.seal(self,Vector2(54,44),"江湖")
	txt(heading,102,68,40,IVORY,W-340)
	Binding.rule(self,52,111,W-108,true)
	foot(back_button)
	var legend="選擇一段旅程" if saves else ("選擇目的地" if world_list else "選擇場景")
	if tall:
		if not search.visible:txt(legend,55,157,24,CELADON)
	else:
		txt(legend,62,H-144,32,GOLD,left-106,0,true)
		txt("兩版進度分開保存" if saves else ("蒼龍逐日" if world_list else "開發模式"),63,H-91,23,IVORY,left-105,0,true)
	if not entries:
		mid("尚無存檔" if saves else "沒有符合的地點",left,H*.49,right-left,37,GOLD)
		mid("開始新旅程後，可在選單中記錄進度" if saves else "請換個地名或清除搜尋內容",left,H*.49+68,right-left,23,MUTE)
	for j in range(start,mini(entries.size(),start+limit)):
		var b=list.get_child(j)
		var r=b.get_rect()
		var active=b.has_focus()
		if active:Binding.mark(self,r)
		if b.button_pressed:draw_rect(r,Color("b09a6230"))
		var pieces=b.text.split("　")
		var cy=r.get_center().y
		var x=r.position.x+27
		var w=r.size.x-52
		if saves:
			var label="蒼龍逐日" if "蒼龍" in pieces[0] else "原版"
			txt(pieces[1],x,cy-16,29,GOLD if active else IVORY,w-145)
			if pieces[0]!="":side(label,x,cy-15,w,21,CELADON)   ## 资料夹、备份这类操作不属于哪一版
			var info=pieces[2] if pieces.size()>2 else "自動記錄"
			txt(info,x,cy+21,20,MUTE,w)
		else:
			txt(pieces[0],x,cy,27,GOLD if active else IVORY,w-(118 if pieces.size()>1 else 0))
			if pieces.size()>1:side(pieces[1],x,cy,w,19,MUTE)
		line(r.position.x+15,r.end.y,r.size.x-18)
	if older.visible:
		foot(older)
		foot(newer)
		mid("%d   /   %d"%[start/limit+1,ceili(entries.size()/float(limit))],left+155,H-86,right-left-310,23,MUTE)
