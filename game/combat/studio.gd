extends Control
const Duel=preload("res://combat/duel.gd")
const Fighter=preload("res://combat/fighter.gd")
const Voice=preload("res://combat/voice.gd")
const AMBER=Color("eec984")
const PAPER=Color("f1eee1")
const MUTE=Color("a0b5ae")
const HAIR=Color("35504a")
const MOVE=["行功","拳掌","剑法","刀法","奇门"]
const EFFECT=["回春","寒气","冰晶","金蛇锥","霹雳弹","吸星化功","北冥","降龙","冰蚕","龙象","玄铁","斜斩","重击","泼墨","落雁","蛤蟆","七星","冰裂","寒掌","阳光","轮刃","太极拳","飞焰","暗器","金弧","三青峰","掌印","掌风","太极剑","金蛇","毒雾","六阳","七伤","六脉","细斩","重斩","解毒","双斩","双劲","黯然","冰火","空明","刀罡","三绝","葵花","双弧","独孤","玉女","苗家","霹雳刀","玉箫","辟邪","火焰筒"]
var cat=Fighter.catalog
var options=[]
var actors=OptionButton.new()
var effects=OptionButton.new()
var track=HSlider.new()
var scenes=[]
var voice=Voice.new()
var nameplate
var caption
var status
var play
var play_speed=1.
var flip=1
var distance=3
var direction=-1
var running=true
var tick=0.
var start=0.
var end=0.
var mute=false
var sounded=false
var font:Font=load("res://fonts/wenkai.ttf")
var fx_only=false
var view_controls=[]
var show_fx=true
var demos=JSON.parse_string(FileAccess.get_file_as_string("res://combat/data/shots.json"))

func slab(color:Color):
	var style=StyleBoxFlat.new()
	style.bg_color=color
	style.set_corner_radius_all(5)
	style.content_margin_left=12
	style.content_margin_right=12
	return style

func box(x,y,w,h,c):
	var b=ColorRect.new()
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.color=c
	add_child(b)
	return b

func text_at(x,y,w,h,value,pts,ink):
	var l=Label.new()
	l.position=Vector2(x,y)
	l.size=Vector2(w,h)
	l.text=value
	l.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	l.add_theme_font_size_override("font_size",pts)
	l.add_theme_color_override("font_color",ink)
	l.clip_text=true
	add_child(l)
	return l

func button(x,y,w,h,label,fn):
	var b=Button.new()
	b.text=label
	b.position=Vector2(x,y)
	b.size=Vector2(w,h)
	b.pressed.connect(fn)
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	add_child(b)
	return b

func menu(b,x,y,w):
	b.position=Vector2(x,y)
	b.size=Vector2(w,44)
	b.fit_to_longest_item=false
	b.get_popup().max_size=Vector2i(600,500)
	b.get_popup().add_theme_font_override("font",font)
	b.get_popup().add_theme_font_size_override("font_size",16)
	b.add_theme_stylebox_override("normal",slab(Color("203734")))
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	add_child(b)

func _ready():
	get_window().content_scale_size=Vector2i(1280,720)
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	get_window().content_scale_aspect=Window.CONTENT_SCALE_ASPECT_KEEP
	theme=Theme.new()
	theme.default_font=font
	theme.default_font_size=17
	theme.set_stylebox("normal","Button",slab(Color("1e3533")))
	theme.set_stylebox("hover","Button",slab(Color("33504a")))
	theme.set_stylebox("pressed","Button",slab(Color("475e4b")))
	theme.set_color("font_color","Button",PAPER)
	box(0,0,1280,720,Color("0f2121"))
	for i in 4:
		var viewport=SubViewport.new()
		viewport.size=Vector2i(880,720)
		viewport.disable_3d=true
		viewport.render_target_update_mode=SubViewport.UPDATE_ALWAYS
		add_child(viewport)
		var d=Duel.new()
		viewport.add_child(d)
		d.scale=Vector2.ONE*880./1080.
		var panel=TextureRect.new()
		panel.texture=viewport.get_texture()
		panel.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
		panel.position=Vector2(i%2*441,int(i/2)*361)
		panel.size=Vector2(439,359)
		add_child(panel)
		var label=text_at(panel.position.x+18,panel.position.y+12,150,27,["左上  NW","右上  NE","左下  SW","右下  SE"][i],15,Color("d3dfcc"))
		scenes.append([d,viewport,panel,label])
	add_child(voice)
	box(880,0,1,720,HAIR)
	text_at(910,19,338,32,"金庸群侠传    /    战斗演武",16,AMBER)
	nameplate=text_at(909,55,340,56,"",32,PAPER)
	caption=text_at(912,114,343,28,"",15,MUTE)
	box(910,156,337,1,HAIR)
	text_at(910,171,300,28,"人物与招式",15,MUTE)
	for k in cat.packs:
		var rec=cat.packs[k]
		var name=rec.name
		if int(k) in [79,80]:name=rec.roles[1][1]
		for s in rec.list:
			actors.add_item("F%03d   %s   ·   %s"%[int(k),name,MOVE[int(s)]])
			options.append([int(k),int(s),int(rec.list[s]),name])
	menu(actors,910,205,337)
	actors.item_selected.connect(select_actor)
	text_at(910,262,175,26,"技能动效",15,MUTE)
	for i in 53:
		effects.add_item("%03d   %s"%[i,EFFECT[i]])
	menu(effects,910,294,198)
	effects.item_selected.connect(select_effect)
	var follow=button(1118,294,129,44,"配套试演",func():demo(effects.selected))
	follow.tooltip_text="切换到该特效的示例人物和招式"
	text_at(910,351,132,28,"视角",15,MUTE)
	for i in 5:
		var b=button(910+i*69,383,61,38,["四向","左上","右上","左下","右下"][i],func():view(i-1))
		view_controls.append(b)
	var dist=button(910,434,105,40,"距离  3 格",func():pass)
	dist.pressed.connect(func():
		distance=distance%3+1
		dist.text="距离  %d 格"%distance
		reload_scene())
	var clean=button(1025,434,105,40,"隐藏特效",func():pass)
	clean.pressed.connect(func():
		show_fx=not show_fx
		clean.text="隐藏特效" if show_fx else "显示特效"
		seek(tick))
	var audio=button(1140,434,107,40,"静音",func():pass)
	audio.pressed.connect(func():
		mute=not mute
		audio.text="打开声音" if mute else "静音"
		if mute:voice.stop())
	box(910,497,337,1,HAIR)
	status=text_at(910,511,337,27,"",15,AMBER)
	track.position=Vector2(912,549)
	track.size=Vector2(333,25)
	track.step=1.
	add_child(track)
	track.value_changed.connect(func(value):pause_now();seek(value))
	play=button(910,587,105,42,"暂停",toggle)
	button(1025,587,105,42,"重播",restart)
	var speed=button(1140,587,107,42,"1 倍速",func():pass)
	speed.pressed.connect(func():
		play_speed=play_speed*.5 if play_speed>.26 else 1.
		speed.text={1.:"1 倍速",.5:"半速",.25:"四分之一"}[play_speed]
		voice.stop())
	button(910,644,164,42,"上一招",func():cycle(-1))
	button(1084,644,163,42,"下一招",func():cycle(1))
	select_actor(options.find_custom(func(a):return a[0]==5 and a[1]==1))
	select_effect(27)
	view(-1)

func pause_now():
	running=false
	play.text="播放"
	voice.stop()

func toggle():
	if running:pause_now()
	else:
		running=true
		play.text="暂停"

func restart():
	sounded=false
	voice.stop()
	seek(start)
	running=true
	play.text="暂停"

func select_actor(i):
	actors.select(i)
	select_effect(options[i][2])

func select_effect(i):
	effects.select(i)
	reload_scene()

func demo(i):
	var combo=demos[i]
	var idx=options.find_custom(func(a):return a[0]==int(combo[0]) and a[1]==int(combo[1]))
	actors.select(idx)
	select_effect(i)

func cycle(delta):
	select_actor(posmod(actors.selected+delta,options.size()))

func reload_scene():
	var row=options[actors.selected]
	var id=effects.selected
	var shots=cat.effects[str(id)]
	var labels=[]
	for m in shots.magic:
		if m in cat.packs[str(row[0])].roles[1 if row[0] in [79,80] else 0][2]:labels.append(cat.magic[str(int(m))].name)
	var info="　".join(labels) if labels else EFFECT[id]+" · 自选演示"
	nameplate.text=row[3]+"   "+MOVE[row[1]]
	caption.text="%s    ·    %d / 110"%[info,actors.selected+1]
	for i in 4:
		var d=scenes[i][0]
		d.setup(row[0],row[1],[2,0,3,1][i],id,distance)
	start=scenes[0][0].start_frame
	end=start+scenes[0][0].duration
	track.set_block_signals(true)
	track.min_value=start
	track.max_value=end
	track.set_block_signals(false)
	voice.configure(id,scenes[0][0].actor.custom,scenes[0][0].fx.brushwork.num)
	restart()

func view(which):
	direction=which
	for i in 4:
		var line=scenes[i]
		var on=which<0 or which==i
		line[1].render_target_update_mode=SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED
		line[2].visible=on
		line[3].visible=which<0
		line[2].position=Vector2(i%2*441,int(i/2)*361) if which<0 else Vector2.ZERO
		line[2].size=Vector2(439,359) if which<0 else Vector2(880,720)
	for i in 5:
		view_controls[i].add_theme_color_override("font_color",AMBER if i==which+1 else PAPER)
	seek(tick)

func _process(delta):
	if not running:return
	tick+=minf(delta,.05)*60.*play_speed
	if tick>end:restart()
	if not sounded and tick>=-12.:
		sounded=true
		if not mute and play_speed==1. and tick<0.:voice.play((tick+12.)/60.)
	seek(tick)

func seek(value):
	tick=clampf(value,start,end)
	for line in scenes:
		if not line[2].visible:continue
		var d=line[0]
		d.seek(tick)
		d.fx.visible=show_fx
		d.enemy.visible=show_fx
		if not show_fx:
			d.actor.light(Vector2.ZERO,Color.WHITE,0.,0.)
			d.ground.set_shader_parameter("power",0.)
			d.ground.set_shader_parameter("dim",0.)
			d.ground.set_shader_parameter("flash",0.)
			d.lens.set_shader_parameter("strength",0.)
			d.lens.set_shader_parameter("shock",0.)
			d.reset_lens()
	track.set_value_no_signal(tick)
	status.text="第 %03d 帧    /    命中 %03d    ·    60 帧/秒"%[roundi(tick-start),int(scenes[0][0].hit-start)]

func _unhandled_key_input(event):
	if not event.pressed:return
	match event.keycode:
		KEY_SPACE:toggle()
		KEY_R:restart()
		KEY_LEFT:pause_now();seek(roundf(tick)-1.)
		KEY_RIGHT:pause_now();seek(roundf(tick)+1.)
		KEY_UP:cycle(-1)
		KEY_DOWN:cycle(1)
