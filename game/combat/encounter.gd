extends Node2D
## Standalone, read-only host for a real DOS battle in a standard review arena.
const Player=preload("res://combat/battle_player.gd")
const Actor=preload("res://combat/fighter.gd")
const FIELD=preload("res://combat/ground.gdshader")
const AIR=preload("res://combat/air.gdshader")
const CENTER=Vector2(640,345)
const LABEL=Color("ffdb94")
var core
var battle
var player=Player.new()
var patch=Sprite2D.new()
var light=ShaderMaterial.new()
var lens=ShaderMaterial.new()
var overlay=Node2D.new()
var font:Font=load("res://fonts/wenkai.ttf")
var font_available=false
var camera=Vector2(640,360)
var scale_by=.73
var rank=0
var caption=""
var figures=[]
var float_clock=0.
var counter=0
var recording=""
var finished=false
var summary=""
var stamps=[]
var stride={}
var last_places={}
var marker=0
var clock=0.
var center_from=Vector2.ZERO
var center_to=Vector2.ZERO
var from_zoom=.7
var to_zoom=.7
var transition=1.

func _ready():
	get_window().content_scale_size=Vector2i(1280,720)
	get_window().content_scale_mode=Window.CONTENT_SCALE_MODE_VIEWPORT
	recording=OS.get_environment("ENCOUNTER_DIR")
	if recording!="":
		DirAccess.make_dir_recursive_absolute(recording)
		player.sound_enabled=false
		RenderingServer.frame_post_draw.connect(capture)
	font_available=font!=null
	var im=Image.new()
	preload("res://combat/frame_codec.gd").decode(im,FileAccess.get_file_as_bytes("res://combat/art/garden.bin"))
	patch.texture=ImageTexture.create_from_image(im)
	patch.position=Vector2(640,360)
	patch.scale=Vector2.ONE*1.84
	light.shader=FIELD
	light.set_shader_parameter("lawn",true)
	light.set_shader_parameter("center",Vector2(540,441))
	patch.material=light
	add_child(patch)
	add_child(player)
	player.started.connect(start_action)
	var post=ColorRect.new()
	post.size=Vector2(1280,720)
	post.z_index=200
	post.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.shader=AIR
	post.material=lens
	add_child(post)
	overlay.z_index=210
	overlay.draw.connect(hud)
	add_child(overlay)
	core=KysCore.new("res://core/data_dos",self)
	core.save.Where=1
	core.save.CurScene=0
	for i in 6:core.save.TeamList[i]=i if i<2 else -1
	KysRand.srand(7)
	battle=core.event.battle_factory.call()
	player.tail_ticks=16.
	player.bind(battle)
	var result=await battle.Battle(2,1)
	player.sync_units()
	player.show()
	track()
	summary="战斗胜利" if result else "战斗失利"
	print("RESULT ",result," actions ",battle.action_count," casts ",rank," rng ",KysRand.count," frames ",counter)
	await wait_ticks(48.)
	if recording!="":
		var file=FileAccess.open(recording+"/sound.json",FileAccess.WRITE)
		file.store_string(JSON.stringify(stamps))
		file.close()
		finished=true
		get_tree().quit()
	else:
		finished=true
		overlay.queue_redraw()

func _exit_tree():
	if recording!="" and RenderingServer.frame_post_draw.is_connected(capture):
		RenderingServer.frame_post_draw.disconnect(capture)
	if core:
		core.event.battle_factory=Callable()
		core.event.api=null
		KysEvent.inst=null
		KysSave.inst=null
		KysCore._cache.clear()

func capture():
	if finished:return
	var img=get_viewport().get_texture().get_image()
	img.resize(960,540,Image.INTERPOLATE_BILINEAR)
	var err=img.save_jpg(recording+"/%05d.jpg"%counter,.94)
	if err!=OK:get_tree().quit(1)
	counter+=1

func wait_ticks(ticks):
	var start=clock
	while clock-start<ticks-.001:
		await get_tree().process_frame

func track(force:bool=false):
	if player.units.is_empty():return
	var rect=Rect2(player.units.values()[0].position,Vector2.ZERO)
	for unit in player.units.values():
		rect=rect.expand(unit.position)
	to_zoom=clampf(minf(1120./(rect.size.x+470.),572./(rect.size.y+535.)),.27,.94)
	var field=Rect2(rect.position-Vector2(235.,462.),rect.size+Vector2(470.,535.))
	for fx in player.impacts:
		if fx.primary or fx.brushwork.focus:field=field.merge(fx.envelope())
	to_zoom=minf(to_zoom,minf(1120./field.size.x,563./field.size.y))
	center_to=field.get_center()
	from_zoom=scale_by
	center_from=camera
	transition=0.
	if force:
		from_zoom=to_zoom
		center_from=center_to
		camera=center_to
		scale_by=to_zoom
		transition=1.

func start_action(req):
	rank+=1
	track()
	if player.named_magic>=0:
		caption=Actor.catalog.magic[str(player.named_magic)].name
	elif player.named_item>=0:caption="暗器"
	else:caption={30:"用毒",36:"解毒",0:"医疗"}.get(req.effect,"出招")
	var id=player.voice.selected
	stamps.append([counter+int(round((player.phase_start-12.+player.cue_shift)*.5)),id])
	print("ACTION ",rank," ",player.current.head," / ",caption," effect ",req.effect," slots ",player.impacts.size()," frame ",counter)

func remember():
	for i in player.units:
		last_places[battle.Brole[i].rnum]=player.units[i].home

func request(req):
	match req.type:
		"team_select":return null
		"battle_menu":return 9
		"team_mode_menu":return true
		"battle_begin":
			remember()
			track(true)
			await wait_ticks(25.)
		"battle_move":
			caption=""
			var index=int(req.bnum)
			if player.units.has(index):
				var unit=player.units[index]
				var pt=last_places.get(battle.Brole[index].rnum,unit.home)
				track()
				for step in req.path:
					var next=player.project_cell(step[0],step[1])
					var begin=clock
					while clock-begin<5.9:
						var u=(clock-begin)/6.
						unit.position=pt.lerp(next,u)-Vector2(0.,sin(u*PI)*13.)
						await get_tree().process_frame
					pt=next
				unit.position=unit.home
				remember()
		"hurt_numbers":
			figures=req.numbers
			float_clock=clock
			await wait_ticks(26.)
			figures=[]
			remember()
			caption=""
		"ask":return 0
		"shop":return -1
	return null

func _process(delta):
	if finished:return
	clock+=minf(delta,.08)*60.
	transition=minf(1.,transition+delta*4.6)
	var s=smoothstep(0.,1.,transition)
	camera=center_from.lerp(center_to,s)
	scale_by=lerpf(from_zoom,to_zoom,s)
	var offset=Vector2.ZERO
	var active=player.active and not player.impacts.is_empty()
	var fx=player.impacts[0] if active else null
	var pulse=0.
	if fx and not player.heal and fx.age>=0.:
		pulse=fx.path_fx.shock*(1.-smoothstep(0.,12.,fx.age))
		offset=Vector2(cos(1.85*fx.age),sin(1.58*fx.age))*pulse*4.2
	player.scale=Vector2.ONE*(scale_by+.02*pulse)
	player.position=CENTER-camera*player.scale+offset
	if fx:
		var pos=player.transform*fx.lamp
		light.set_shader_parameter("lamp",pos-Vector2(100,-81))
		light.set_shader_parameter("hue",Vector3(fx.tint.r,fx.tint.g,fx.tint.b))
		lens.set_shader_parameter("radius",fx.radius*scale_by)
		lens.set_shader_parameter("source",(player.transform*fx.dest)/Vector2(1280.,720.))
		lens.set_shader_parameter("direction",fx.dir)
	lens.set_shader_parameter("shock",pulse)
	lens.set_shader_parameter("strength",minf(.85,fx.light*.73) if fx else 0.)
	light.set_shader_parameter("power",fx.light if fx else 0.)
	light.set_shader_parameter("dim",fx.dim if fx else 0.)
	queue_redraw()
	overlay.queue_redraw()

func _draw():
	for a in player.units.values():
		draw_set_transform(player.transform*a.position,0.,Vector2(1.,.28)*scale_by)
		for j in 8:draw_circle(Vector2.ZERO,135.-11.*j,Color(.01,.02,.035,.084),true,-1.,true)

func word(p,value,size,color):
	var f=font if font_available else ThemeDB.fallback_font
	overlay.draw_string_outline(f,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,5,Color(.01,.035,.04,.94))
	overlay.draw_string(f,p,value,HORIZONTAL_ALIGNMENT_LEFT,-1,size,color)

func hud():
	if battle==null:return
	word(Vector2(35,53),"杀阎基    /    第 %d 回合"%battle.BattleRound,24,LABEL)
	if not summary.is_empty():
		word(Vector2(567,66),summary,33,LABEL)
	elif not caption.is_empty():
		word(Vector2(558,65),caption,33,LABEL)
	for slot in player.units:
		var u=player.units[slot]
		var role=battle.Brole[slot]
		var p=player.transform*u.position+Vector2(-43,57)
		p.y=minf(678.,p.y)
		var c=Color("69e3ce") if role.Team==0 else Color("ff9575")
		var who=Actor.catalog.packs[str(u.head)].name
		var row=battle.R(slot)
		overlay.draw_rect(Rect2(p,Vector2(86,6)),Color("142328"))
		overlay.draw_rect(Rect2(p,Vector2(86.*maxi(row.CurrentHP,0)/maxi(1,row.MaxHP),5)),c)
		word(p+Vector2(0.,28.),who,17,c)
	for pair in figures:
		if player.units.has(pair[0]):
			var p=player.transform*(player.units[pair[0]].home-Vector2(0,388.))
			p.y=maxf(96.,p.y-(clock-float_clock)*1.42)
			word(p,str(pair[1]),36,Color("ffceb5"))
