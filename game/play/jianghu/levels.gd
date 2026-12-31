extends "res://play/inn/surface.gd"

signal dismissed
var selected=0
var mix
var rect=Rect2()
var prior=[0,0,0,0]
var active=-1
var pending=-1
var pointer=-1
var rows=[]

func _ready():
	prepare_style()
	resize()
	get_viewport().size_changed.connect(resize)
	get_window().focus_exited.connect(cancel)
func cancel():
	active=-1
	pointer=-1
	clear_press()
	queue_redraw()
func resize():
	layout()
	cancel()
func _draw():
	hits.clear()
	rows.clear()
	shade()
	var width=minf(876.,W-54.)
	var height=minf(H-60,825. if tall else 604.)
	rect=Rect2((W-width)/2.,(H-height)/2.,width,height)
	panel(rect)
	var x=rect.position.x
	var y=rect.position.y
	Binding.seal(self,Vector2(x+39,y+35),"聽音")
	txt("聲音設定",x+87,y+60,36,IVORY)
	btn("close","返回",rect.end.x-179,y+21,144,78,0)
	Binding.rule(self,x+40,y+114,width-80,true)
	var gap=(height-234)/4.
	for i in 4:
		var level=pending if active==i else mix.levels[i]
		var cy=y+116+(i+.5)*gap
		var left=x+(55 if tall else 215)
		var right=rect.end.x-(58 if tall else 158)
		var span=right-left
		txt(mix.LABELS[i],x+45,cy-(27 if tall else 0),27,GOLD if selected==i else IVORY,158)
		var my=cy+(29 if tall else 0)
		var r=Rect2(left,my-4,span,8)
		Binding.gauge(self,r,level*.1,CELADON)
		for j in range(1,10):
			draw_line(Vector2(left+span*.1*j,my-6),Vector2(left+span*.1*j,my+6),Color("10272b"),2.)
		var p=Vector2(left+span*level*.1,my)
		draw_circle(p,13,INK,true,-1.,true)
		Binding.diamond(self,p,12.,GOLD if selected==i else IVORY)
		Binding.diamond(self,p,5.,INK)
		rows.append(r)
		target("level"+str(i),Rect2(left-16,my-34,span+32,68))
		btn("mute"+str(i),"靜音" if level==0 else "%d%%"%(level*10),rect.end.x-136,cy-36-(30 if tall else 0),106,72,0,23)
	line(x+40,rect.end.y-115,width-80)
	txt("拖動調整，點數值切換靜音",x+43,rect.end.y-62,21,MUTE,width-258)
	btn("reset","恢復預設",rect.end.x-203,rect.end.y-102,166,78,1,23)

func change(i,value):
	selected=i
	value=clampi(value,0,10)
	if value>0:prior[i]=value
	elif mix.levels[i]>0:prior[i]=mix.levels[i]
	if value!=mix.levels[i]:mix.adjust(i,value)
	if i==2:mix.cue("get")
	elif i==3:mix.cue("set")
	queue_redraw()

func activate(id,_pos=Vector2.ZERO):
	if id=="close":
		mix.cue("back")
		set_process_input(false)
		hide()
		queue_free()
		dismissed.emit()
	elif id=="reset":
		for i in 4:
			prior[i]=mix.DEFAULTS[i]
			mix.adjust(i,mix.DEFAULTS[i])
		mix.cue("set")
	elif id.begins_with("mute"):
		var i=int(id.right(1))
		change(i,0 if mix.levels[i] else (prior[i] if prior[i] else mix.DEFAULTS[i]))
	queue_redraw()
func update_drag(p):
	if active<0:return
	var r=rows[active]
	pending=clampi(roundi(10.*(p.x-r.position.x)/r.size.x),0,10)
	queue_redraw()
func _input(ev):
	get_viewport().set_input_as_handled()
	if ev is InputEventKey and ev.pressed:
		match ev.keycode:
			KEY_ESCAPE:activate("close")
			KEY_UP,KEY_DOWN,KEY_TAB:
				selected=posmod(selected+(-1 if ev.keycode==KEY_UP or ev.shift_pressed else 1),4)
				queue_redraw()
			KEY_LEFT,KEY_RIGHT:change(selected,mix.levels[selected]+(-1 if ev.keycode==KEY_LEFT else 1))
			KEY_SPACE,KEY_ENTER:activate("mute"+str(selected))
			KEY_R:activate("reset")
	elif ev is InputEventMouseMotion or ev is InputEventScreenDrag:
		if ev.device==InputEvent.DEVICE_ID_EMULATION:return
		var pos=(ev.position-inset)/scale
		if ev is InputEventScreenDrag and pointer!=ev.index:return
		hover=at(pos)
		update_drag(pos)
		queue_redraw()
	elif ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.device==InputEvent.DEVICE_ID_EMULATION:return
		if ev is InputEventMouseButton and ev.button_index!=MOUSE_BUTTON_LEFT:
			if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:activate("close")
			return
		var pos=(ev.position-inset)/scale
		var index=ev.index if ev is InputEventScreenTouch else 99
		if ev.pressed:
			if pointer>=0:cancel();return
			pointer=index
			held=at(pos)
			if held.begins_with("level"):
				active=int(held.right(1))
				selected=active
				update_drag(pos)
		elif index==pointer:
			if ev is InputEventScreenTouch and ev.canceled:cancel();return
			if active>=0:
				update_drag(pos)
				change(active,pending)
			elif held==at(pos):activate(held)
			cancel()
		queue_redraw()
