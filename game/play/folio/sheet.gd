extends "res://play/inn/surface.gd"
## Modal presentation. Values and ordering are owned by the original caller.
const KEYS=["MaxHP","MaxMP","Aptitude","Attack","Defence","Speed","Fist","Sword","Knife","Unusual","HidWeapon","Medcine","UsePoi","MedPoi"]
const NAMES=["生命","內力","資質","攻擊","防禦","輕功","拳掌","御劍","耍刀","特殊","暗器","醫療","用毒","解毒"]
var previous=[]
var values=[]
var copy=""
var options=[]
var speaker=""
var head=-1
var leaf=0
var total=1
var down_at=Vector2.ZERO
var finger=-1
var home=Rect2()
var narration=false

func _ready():
	prepare_style()
	resize()
	get_viewport().size_changed.connect(resize)
	get_window().focus_exited.connect(abort)
	hide()
func abort():
	finger=-1
	clear_press()
	queue_redraw()
func resize():
	layout()
	abort()
	leaf=0
func open(host,text,opts,mode,who,portrait):
	game=host
	if mode not in ["roll","talk"] or (mode=="talk" and portrait<0):motion_layer.clear_face()
	motion_layer.enter(mode,host.still_panels)
	page=mode
	copy=text
	speaker=who
	head=portrait
	narration=opts.is_empty()
	options=["繼續"] if narration else opts
	abort()
	leaf=0
	total=1
	focus="op0" if mode!="ask" or options.size()<2 else "op"+str(options.size()-1)
	hits.clear()
	if mode=="roll":
		values=KEYS.map(func(k):return host.core.save.Rrole[0].get(k))
	show()
	queue_redraw()
func finish(index):
	if not visible:return
	if page=="roll":previous=values.duplicate() if index==1 else []
	hide()
	abort()
	game._close_box(index)
func choose(id):
	if id=="prev":
		if leaf>0:cue("page")
		leaf=maxi(0,leaf-1)
		queue_redraw()
	elif id=="next" or (narration and leaf+1<total):
		if leaf+1<total:cue("page")
		leaf=mini(total-1,leaf+1)
		queue_redraw()
	elif id.begins_with("op"):finish(int(id.substr(2)))
	elif narration:finish(0)
func _input(ev):
	if not visible:return
	get_viewport().set_input_as_handled()
	if ev is InputEventKey and ev.pressed and not ev.echo:
		match ev.keycode:
			KEY_TAB,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT:
				var prior=focus
				next_focus(ev.keycode,ev.shift_pressed)
				if focus!=prior:cue("focus")
			KEY_ENTER,KEY_KP_ENTER,KEY_SPACE:choose(focus if hits.has(focus) else ("op0" if total==1 else "next"))
			KEY_R:
				if page=="roll":finish(1)
			KEY_ESCAPE:
				if page!="roll":finish(options.size()-1)
		queue_redraw()
	elif ev is InputEventMouseMotion:
		hover=at((ev.position-inset)/scale)
		queue_redraw()
	elif ev is InputEventMouseButton or ev is InputEventScreenTouch:
		if ev.device==InputEvent.DEVICE_ID_EMULATION:return
		if ev is InputEventMouseButton and ev.button_index!=MOUSE_BUTTON_LEFT:
			if ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed and page!="roll":finish(options.size()-1)
			return
		var key=ev.index if ev is InputEventScreenTouch else 999
		var p=(ev.position-inset)/scale
		if ev.pressed:
			if finger!=-1:abort();return
			finger=key
			down_at=p
			held=at(p)
		elif finger==key:
			var selection=held
			abort()
			if ev is InputEventScreenTouch and ev.canceled:return
			if p.distance_to(down_at)<18 and selection==at(p):choose(selection)
		queue_redraw()

func _draw():
	hits.clear()
	if page=="roll":roll()
	elif page in ["end","defeat"]:ending()
	else:dialogue()

func backdrop():
	var canvas=Rect2(-position/scale,get_viewport_rect().size/scale)
	draw_rect(canvas,INK)
	Binding.hills(self,canvas,1.,Vector2(.24,.16))
	Binding.wash(self,canvas,Color("091e2408"),Color("061622c9"),not tall)
	Binding.edge(self,Rect2(15,14,W-30,H-28),27.)

func roll():
	backdrop()
	var x=56. if tall else W*.41
	var w=W-x-54
	var base=clampf(H*.29,288.,465.) if tall else H*.5-322
	var area=Rect2(x-23,base,w+46,H-base-32 if tall else 644)
	panel(area,false)
	var picture=Art.face(game.core.save.Rrole[0].HeadNum,game.pack)
	var side_size=base*.79 if tall else minf(x-74.,H*.62)
	if picture:
		var pos=Vector2(W-side_size-43.,base-side_size) if tall else Vector2((x-side_size)*.5,H*.48-side_size*.44)
		draw_actor(picture,Rect2(pos,Vector2.ONE*side_size),game.core.save.Rrole[0].HeadNum)
	var nx=56. if tall else 68.
	var ny=base*.56 if tall else H-149.
	Binding.seal(self,Vector2(nx,ny-25),"俠客",20)
	txt("初入江湖",nx+49,ny,40,IVORY,(W-side_size-150 if tall else x-154),0,true)
	txt("蒼龍逐日" if game.pack=="dragon" else "金庸群俠傳",nx,ny+64,25,GOLD,-1,0,true)
	var row=(area.size.y-192.)/6.6
	txt("人物資質",x+12,base+52,32,GOLD)
	side("與上次比較" if previous else "初始屬性",x,base+53,w-8,22,CELADON)
	Binding.rule(self,x,base+94,w,true)
	for i in values.size():
		var attr=i<3
		var ww=w/(3. if attr else 2.)
		var cx=x+ww*(i if attr else (i-3)%2)
		var cy=base+100+row*(.78 if attr else (2.18+floori((i-3)/2.)*.78))
		var delta=values[i]-previous[i] if previous else 0
		if attr:
			mid(NAMES[i],cx,cy-19,ww,22,MUTE)
			mid(values[i],cx,cy+20,ww,36,GOLD)
			if i<2:draw_line(Vector2(cx+ww,cy-30),Vector2(cx+ww,cy+38),LINE)
		else:
			txt(NAMES[i],cx+17,cy,23,IVORY)
			side(values[i],cx,cy,ww-83,25,GOLD)
			line(cx+16,cy+row*.36,ww-31)
		if delta:
			side("%+d"%delta,cx,cy+(22 if attr else 0),ww-12,18,CELADON if delta>0 else RED)
	var by=area.end.y-99
	btn("op1","重新擲點",x,by,w*.42,82,1)
	btn("op0","踏入江湖",x+w*.46,by,w*.54,82,2)

func ending():
	backdrop()
	var won=page=="end"
	var x=50. if tall else W*.46
	var w=W-x-52
	var cy=H*(.64 if tall else .52)
	Binding.wash(self,Rect2(-position/scale,get_viewport_rect().size/scale),Color("081b2400"),Color("081b24b8"),not tall)
	mid(copy,x,cy-90,w,57,GOLD, true)
	Binding.rule(self,x+w*.16,cy-29,w*.68,true)
	mid("你我出走半生，歸來仍是少年" if won else "勝敗乃兵家常事，來日再戰",x,cy+22,w,27,IVORY,true)
	btn("op0","回到標題",x+w*.24,cy+86,w*.52,83,2)

func dialogue():
	# A system notice with no location should not invent a time or place.
	if not game.view and not game.inn:
		var canvas=Rect2(-position/scale,get_viewport_rect().size/scale)
		Binding.wash(self,canvas,Color("183536"),INK,false)
		Binding.edge(self,Rect2(15,14,W-30,H-28),27.)
	if narration:
		var entry={"head":head,"role":game.face_role(head),"who":speaker,"text":copy}
		entry.light=Dialogue.Acting.light(game.pack,game.view_scene,game.story_route.active)
		var place=game.names.scene[game.view_scene] if game.view_scene>=0 else "江湖行旅"
		var frame=Dialogue.paint(self,entry,leaf,game.large_dialogue,place)
		total=frame.pages
		leaf=frame.page
		if leaf>0:btn("prev","上頁",frame.end-371,frame.y,140,73,0,22)
		if leaf+1<total:btn("next","下頁",frame.end-221,frame.y,221,73,1,24)
		else:btn("op0","繼續",frame.end-221,frame.y,221,73,1,24)
		return
	var per=1 if tall and options.size()>2 else (3 if options.size()>3 else options.size())
	var h=mini(H-60,(409 if tall else 309)+maxi(0,ceili(float(options.size())/per)-1)*80)
	var w=minf(W-60,822. if per<=2 else 1100.)
	var x=(W-w)*.5
	var y=(H-h)*.5
	if game.view or game.inn:shade()
	home=Rect2(x,y,w,h)
	Binding.prompt(self,home)
	var tx=x+44
	var tw=w-(tx-x)-44
	motion_layer.clear_face()
	var fs=(28 if tall else 26)+(4 if game.large_dialogue else 0)
	var lines=wrap_lines(copy,tw,fs)
	var amount=(4 if game.large_dialogue else 5) if tall else (2 if game.large_dialogue else 3)
	total=maxi(1,ceili(lines.size()/float(amount)))
	leaf=clampi(leaf,0,total-1)
	mid("提示" if options.size()==1 else "請選擇",tx,y+51,tw,32,GOLD)
	if total>1:side("%d / %d"%[leaf+1,total],tx,y+51,tw,21,MUTE)
	for i in amount:
		var at_line=leaf*amount+i
		if at_line<lines.size():mid(lines[at_line],tx,y+(131 if tall else 122)+i*(fs+10),tw,fs,IVORY)
	# The last page may show both Back and all choices on the bottom row.
	var reserve=153. if total>1 and leaf>0 else 0.
	var bw=minf(255.,(w-68-reserve)/per)
	if total>1 and leaf>0:btn("prev","上頁",x+32,y+h-101,147,79,0)
	if leaf<total-1:
		btn("next","下頁",x+w-251,y+h-101,219,79,2)
		return
	for i in options.size():
		var col=i%per
		var row=i/per
		var by=y+h-101-(ceili(options.size()/float(per))-1-row)*80
		btn("op"+str(i),options[i],x+(w+reserve-per*bw)*.5+col*bw,by,bw,79,2 if i==0 else 1,24)
