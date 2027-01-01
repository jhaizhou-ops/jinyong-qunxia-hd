## 游戏里的战斗舞台：内核 KysBattle 开打时由 game.gd 建立，盖在场景上方；打完自行收起。
## 正式战场由 field_view.gd 取景，arena.gd 按内核地块编号绘制地面。
## 出招演出用战斗线的适配器 game/combat/battle_player.gd（bind 到这场 KysBattle，只读，不改随机数与存档）。
## 本节点处理战斗专有的请求（选队、菜单、走位、伤害数字），其余转给游戏总控 game.gd（对话、升级提示等）。
extends Node2D

const Player = preload("res://combat/battle_player.gd")
const Actor = preload("res://combat/fighter.gd")
const Director = preload("res://combat/field_view.gd")
const AIR = preload("res://combat/air.gdshader")
const LABEL := Color("ffdb94")
const Binding=preload("res://play/folio/binding.gd")

var preferences=preload("res://combat/release/preferences.gd").new()
var passage
var underlay=preload("res://combat/release/suspension.gd").new()

func _exit_tree():
	preferences.save_settings()
	underlay.restore()

var pack := "original"
var battle: KysBattle
var game   ## 游戏总控（其余请求转给它）
var title := ""
var player = Player.new()
var director = Director.new()
var lens := ShaderMaterial.new()
var overlay := Node2D.new()
var font: Font = FontFile.new()
var font_available := false
var camera := Vector2(640, 360)
var scale_by := .73
var caption := ""
var summary := ""
var result_at=0.
var result_dismissed=false
var awards={}
var settlement=preload("res://combat/settlement.gd").new()
var empty_choice=Vector2i(-1,-1)
var empty_until=0.
var last_round=1
var last_technique={}
var training_slot=-1
var training_rank=-1
var speed_index=0
const SPEEDS=[1.,1.5,2.]
var auto_playing=false
var take_back=false
var playback_press=-1
var playback_origin=Vector2.ZERO
var touch=OS.has_feature("mobile")   ## 电脑默认键鼠，碰屏幕再切触屏（12-21）
var extent=Vector2(1280,720)
var safe=Vector4.ZERO
var post:ColorRect
var bg:ColorRect
var feedback=""
var tip_time=0.
var requested_foe=-1
var gestures=preload("res://play/battle_gestures.gd").new()
static var preferred_input=-1
var figures := []
var float_clock := 0.0
var last_activity := 1
var last_places := {}
var clock := 0.0

func setup(p_battle: KysBattle, p_game, p_title: String) -> void:
	battle = p_battle
	game = p_game
	title = p_title
	battle.request_manual = _check_auto
	battle.support_performed.connect(_support_notice)
	battle.presenter = self   ## 适配器 bind 时把它记作下一层，再把自己挂成内核的表现层


func _support_notice(kind,slot,_item):
	if kind not in ["item","toxin","rest"]:return
	var id=battle.Brole[slot].rnum
	var v=director.vitals
	# Rest signals before recovery. Poison and pills signal after changing HP.
	var hp=battle.R(slot).CurrentHP
	var prior=hp if kind=="rest" else v.last_hp.get(id,hp)
	v.support[id]=[kind,clock,prior]

func _ready() -> void:
	preload("res://combat/release/pipeline_warm.gd").attach(self)
	var kai = load("res://fonts/wenkai.ttf")  ## 按导入资源加载：导出包不带原始 ttf，按路径读文件会读不到
	if kai:
		font = kai
		font_available = true
	if not font_available:
		font=preload("res://play/battle_art.gd").book_type()
		font_available=true
	bg = ColorRect.new()
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.size = Vector2(1280, 720)
	bg.color = Color(0.05, 0.07, 0.05)
	bg.z_index = -10
	add_child(bg)
	director.setup(self)
	gestures.direct.setup(self)
	pick_layer.z_index = 1
	pick_layer.draw.connect(_draw_pick)
	add_child(pick_layer)
	add_child(player)
	player.started.connect(_start_action)
	post = ColorRect.new()
	post.size = Vector2(1280, 720)
	post.z_index = 2000
	post.mouse_filter = Control.MOUSE_FILTER_IGNORE
	lens.shader = AIR
	post.material = lens
	add_child(post)
	overlay.z_index = 2010
	overlay.draw.connect(_hud)
	add_child(overlay)
	player.tail_ticks = 16.0
	player.pack = pack
	player.bind(battle, Director.cell)
	preferences.install(self)
	var pad = get_node_or_null("/root/Pad")
	if pad:
		pad.changed.connect(_on_pad_changed)
	if pad and pad.active and not (game and game.get("touch_forced")):
		touch = false
	elif preferred_input>=0 and not OS.has_feature("mobile"):
		touch=preferred_input==1
	get_viewport().size_changed.connect(resize_stage)
	resize_stage()


func controls_open():
	return ui_box!=null and ui_box.is_visible_in_tree() and not _answered

func map_area():
	if controls_open():return gestures.frame(self)
	return Rect2(Vector2.ZERO,extent)

func resize_stage():
	playback_press=-1
	preferences.cancel_pointer()
	var actual=get_viewport_rect().size
	if actual.x<1. or actual.y<1.:return
	var narrow=touch and actual.x/actual.y<1.2
	var factor=minf(actual.x/768.,actual.y/1050.) if narrow else minf(actual.x/1280.,actual.y/720.)
	extent=actual/factor
	scale=Vector2.ONE*factor
	safe=Vector4(0.,Binding.top_inset(actual)/factor,0.,0.)   ## 满屏展示（jhz 2026-12-17）；只有竖屏顶部按钮让出灵动岛（12-19）
	preferences.queue_redraw()
	bg.size=extent
	post.size=extent
	director.floor_view.size=extent
	gestures.clear()
	if controls_open():ui_box.layout()
	if player.active and not player.impacts.is_empty():
		director.action(self,{"bnum":director.attacker})
	elif not player.units.is_empty():director.overview(self,true,controls_open())
	else:
		director.screen=extent
		director.anchor=extent*.5+Vector2(0.,18.)
	overlay.queue_redraw()

func _pad_active() -> bool:
	var pad = get_node_or_null("/root/Pad")
	return pad != null and pad.active

func _on_pad_changed() -> void:
	if game and game.get("touch_forced"):
		return
	if _pad_active() and touch:
		set_touch(false)

func set_touch(value):
	if OS.has_feature("mobile") and not _pad_active():value=true
	if touch==value:return
	touch=value
	preferred_input=1 if touch else 0
	resize_stage()

func touch_toggle():
	if touch:return Rect2()
	return Rect2(extent.x-safe.z-CommandPanel.W-158.,safe.y+11.,132.,43.)

func restore_box():
	if touch:return Rect2(extent.x-safe.z-145.,safe.y+11.,128.,62.)
	var btn=touch_toggle()
	return Rect2(btn.position-Vector2(138.,0.),Vector2(124.,btn.size.y))

func can_restore():
	return director.manual_view if preferences.values[0]==1 else gestures.zoom>1.

func restore_camera():
	director.manual_view=false
	director.steady_scale=Director.STEADY_SCALE
	director.overview(self,false,true)

func follow_cursor():
	if preferences.values[0]==1 and hover in pick_cells:
		director.steady_frame(self,Director.cell(hover.x,hover.y))

func next_target(step):
	gestures.direct.forget()
	targeting.cycle_aim(self,step)
	follow_cursor()

func near_unit(pt):
	var best=INF
	var key=-1
	for i in player.units:
		var gap=pt.distance_to(player.transform*(player.units[i].home-Vector2(0.,player.units[i].impact_height*.91)))
		if gap<best and gap<190.*player.scale.x:
			best=gap
			key=i
	return key

func inspect_at(pt):
	var id=near_unit(pt)
	if id<0:return
	ui_box.slot=id
	inspected=id
	ui_box.queue_redraw()

func playback_box(resume=false):
	var first=118. if boosted() else 92.   ## 有金手指加成时倍速框多一个「金」字，加宽
	var size=Vector2(152. if resume else first,62. if touch else 43.)
	return Rect2(Vector2(extent.x-safe.z-17.-size.x-(first+12. if resume else 0.),extent.y-safe.w-17.-size.y),size)

## 金手指「战斗速度」由 game._battle 设在 Engine.time_scale 上（只加快画面时间）；实际倍速 = V 档 player.rate × 它
func boosted() -> bool:
	return Engine.time_scale>1.001

func rate_label() -> String:
	var r:float=SPEEDS[speed_index]*Engine.time_scale
	var t:=("%.2f"%r).rstrip("0").rstrip(".")
	return ("金 " if boosted() else "")+t+"×"

func playback_action(index):
	if index==1 and auto_playing:
		take_back=not take_back
	elif index==0:
		speed_index=(speed_index+1)%SPEEDS.size()
		player.rate=SPEEDS[speed_index]

func playback_input(ev):
	if ev is InputEventKey and ev.pressed and not ev.echo:
		if ev.keycode==KEY_V:playback_action(0)
		elif ev.keycode==KEY_ESCAPE and auto_playing:playback_action(1)
		else:return false
		return true
	if ev is InputEventMouseButton:
		if ev.device==InputEvent.DEVICE_ID_EMULATION or ev.button_index!=MOUSE_BUTTON_LEFT:return false
		var p=make_input_local(ev).position
		if not ev.pressed:return false
		if playback_box().has_point(p):playback_action(0)
		elif auto_playing and playback_box(true).has_point(p):playback_action(1)
		else:return false
		return true
	if ev is InputEventScreenDrag and ev.index==0 and playback_press>=0:
		var pos=make_input_local(ev).position
		if pos.distance_to(playback_origin)>16. or not playback_box(playback_press==1).has_point(pos):
			playback_press=-1
		return true
	if ev is InputEventScreenTouch and ev.index!=0 and ev.pressed:
		playback_press=-1
	if ev is InputEventScreenTouch and ev.index==0:
		var p=make_input_local(ev).position
		var idx=0 if playback_box().has_point(p) else 1 if auto_playing and playback_box(true).has_point(p) else -1
		if ev.pressed:
			playback_origin=p
			playback_press=idx
		else:
			if playback_press>=0 and playback_press==idx and not ev.canceled and playback_origin.distance_to(p)<=16.:playback_action(idx)
			playback_press=-1
		return idx>=0
	return false

func _input(ev):
	# 用回真鼠标按键、键盘或手柄：切回键鼠/手柄布局（触屏转出的模拟鼠标不算；手机上仅手柄可切出触屏布局）
	if touch and not (game and game.get("touch_forced")):
		var is_pad_key = ev is InputEventKey and ev.pressed and not ev.echo and ev.has_meta("pad") and _pad_active()
		var is_desktop_input = not OS.has_feature("mobile") and ((ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode!=KEY_F10) or (ev is InputEventMouseButton and ev.pressed and ev.device!=InputEvent.DEVICE_ID_EMULATION))
		if is_pad_key or is_desktop_input:
			set_touch(false)
	if preferences.consume(ev):
		get_viewport().set_input_as_handled()
		return
	if not summary.is_empty():
		var accept=ev is InputEventScreenTouch and ev.pressed
		accept=accept or (ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT)
		accept=accept or (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_ESCAPE])
		if accept:
			get_viewport().set_input_as_handled()
			if clock-result_at>=22.:result_dismissed=true
		return
	if not controls_open():
		if playback_input(ev):get_viewport().set_input_as_handled()
		return
	if ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		get_viewport().set_input_as_handled()
		if not touch:
			if not ev is InputEventScreenTouch or not ev.pressed:return
			set_touch(true)
		gestures.touch(self,make_input_local(ev))
	elif ev is InputEventMouse and touch and ev.device==InputEvent.DEVICE_ID_EMULATION:
		get_viewport().set_input_as_handled()
	elif ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode==KEY_F10 and not OS.has_feature("mobile"):
		get_viewport().set_input_as_handled()
		set_touch(not touch)

func _wait_ticks(ticks: float) -> void:
	var start := clock
	while clock - start < ticks - .001:
		await get_tree().process_frame


func _start_action(req) -> void:
	last_activity = battle.BattleRound
	director.action(self,req)
	if player.named_magic >= 0:
		caption = game.names.magic[player.named_magic] if pack=="dragon" else Actor.catalog.magic[str(player.named_magic)].name
		# Only announce an earned rank. A preview or a cancelled choice earns nothing.
		if training_rank>0 and training_slot==req.bnum and magic_index>=0 and magic_index<10 and battle.Brole[req.bnum].Auto==0:
			var r=battle.R(req.bnum)
			var level=1+int(r.MagLevel[magic_index]/100)
			if r.Magic[magic_index]==player.named_magic and level>training_rank:
				caption+="  ·  升至 %d 級"%level
				training_rank=level
	elif player.named_item >= 0:
		caption = "暗器"
	else:
		caption = {30: "用毒", 36: "解毒", 0: "醫療"}.get(req.effect, "出招")


func _remember() -> void:
	for i in player.units:
		last_places[battle.Brole[i].rnum] = player.units[i].home


func request(req: Dictionary):
	if req.type in ["level_up","practice"] and player.scored():
		player.mix.utility(req.type,player.transform.affine_inverse()*extent*.5)
	match req.type:
		"team_select":
			## 剧情同行（warsta.TeamMate 且不在队里）会自动上场，交给选人面板作说明
			var mates := []
			if battle and battle.warsta:
				for i in 6:
					var r: int = battle.warsta.TeamMate[i]
					if r > 0 and not battle.event.inTeam(r):mates.append(r)
			req["mates"] = mates
			return await game.request(req)
		"team_mode_menu":
			auto_playing=true
			return true
		"battle_menu":
			return await _ask_menu(req)
		"guren_rush":
			var rush=preload("res://play/guren/rush.gd").new()
			rush.z_index=2050
			add_child(rush)
			await rush.play(self,req)
			rush.queue_free()
			_remember()
			return null
		"select_magic":
			return await _ask_magic(req)
		"select_aim":
			return await _ask_cell(req, false)
		"select_director":
			return await _ask_cell(req, true)
		"battle_item":
			return await _ask_item(req)
		"confirm_attack":
			var info=magic_data(magic_index)
			targeting.configure(self,{"area":2,"step":info[1]},false)
			preview_cross=true
			pick_layer.queue_redraw()
			_demo_value=true
			var accepted=await _ask_list("確認出招",["出招","返回"],[true,false],[],"confirm")
			if accepted:last_technique[battle.Brole[acting].rnum]=magic_index
			return accepted
		"status":
			inspected=acting
			if not game.demo_auto:await _ask_list("人物狀態",["返回"],[false],[],"status")
			inspected=-1
			return null
		"battle_begin":
			settlement.begin(battle)
			for slot in battle.BRoleAmount:
				director.vitals.last_hp[battle.Brole[slot].rnum]=battle.R(slot).CurrentHP
			_remember()
			director.begin(self,req.field)
			preferences.begin()
			if underlay.owner_ref:
				var source=underlay.owner_ref.get_ref()
				if source and source.get("lens_vp") and source.get("cam_main"):
					passage=preload("res://combat/places/passage.gd").new()
					passage.prepare(source,self)
					preferences.launch_at=clock+6.
			var intro=clock
			for frame in 7:
				await get_tree().process_frame
				preload("res://play/battle_art.gd").preheat(2)
			_ui_ready()
			preload("res://combat/release/type_cache.gd").new().begin(self,ui_box)
			for i in player.units:
				if battle.Brole[i].Team!=0:continue
				await get_tree().process_frame
				preload("res://play/battle_art.gd").face(battle.R(i).HeadNum,pack,battle.Brole[i].rnum)
			await _wait_ticks(maxf(0.,(34. if passage else 25.)-(clock-intro)))
			return null
		"battle_move":
			last_activity = battle.BattleRound
			caption = ""
			var index := int(req.bnum)
			if player.units.has(index):
				var unit = player.units[index]
				var pt = last_places.get(battle.Brole[index].rnum, unit.home)
				var role=battle.Brole[index]
				var manual=role.Team==0 and role.Auto==0
				director.overview(self,false,manual,index)
				director.moved=index
				# One continuous clock. Slow rendering never adds a whole frame per tile.
				var route=[pt]
				for step in req.path:route.append(player.project_cell(step[0],step[1]))
				if route.size()>1:
					var gait=preload("res://combat/release/stride.gd").new()
					gait.configure(unit,route,role.Face,battle.R(index).Speed,manual)
					var begin=clock
					while clock-begin<gait.total-.01:
						var at=gait.sample(clock-begin)
						gait.contact(self,at)
						await get_tree().process_frame
					gait.settle()
					gait.contact(self,unit.home,true)
				director.moved=-1
				_remember()
			return null
		"hurt_numbers":
			if player.battlefield and player.response.resolved:
				_remember()
				caption=""
				return null
			figures = req.numbers
			float_clock = clock
			await _wait_ticks(26.)
			figures = []
			_remember()
			caption = ""
			return null
		"exp_got":
			awards[int(req.rnum)]=int(req.exp)
			settlement.credit(battle,int(req.rnum),int(req.exp))
			return await game.request(req)
		"level_up":
			# Level changes appear together in the report, including multiple levels.
			settlement.note(battle,int(req.rnum))
			if settlement.start.has(int(req.rnum)):return null
			return await game.request(req)
		"practice":   ## 修炼有成：内核一直有这条消息，原先没画出来（12-24 玩家反馈战后不提示武功升级）
			settlement.practice(battle,game.names,int(req.rnum),int(req.item),int(req.times))
			return null
		"battle_end":
			settlement.finish(battle)
			player.sync_units()
			player.show()
			director.overview(self)
			summary = "戰鬥勝利" if req.get("win", false) else "戰鬥失利"
			overlay.queue_redraw()
			result_at=clock
			var length=clampf(135.+settlement.credited.size()*21.,135.,265.)+settlement.studied.size()*40.
			while not result_dismissed and (clock-result_at<length or (not auto_playing and not game.demo_auto and game is Node)):
				await get_tree().process_frame
			if passage:await passage.restore(self)
			return null
	return await game.request(req)


# ================================================================ 玩家操作（原版 BattleMenu / SelectMagic / SelectAim / SelectDirector / MenuItem）
const MENU_WORDS := ["移動", "攻擊", "用毒", "解毒", "醫療", "物品", "等待", "狀態", "休息", "自動"]
const CommandPanel=preload("res://play/battle_touch.gd")
var ui_box
var targeting=preload("res://play/battle_target.gd").new()
var command=0
var magic_index=-1
var item_index=-1
var inspected=-1
var preview_cross=false
var epoch=0
var ui_title: Label
var _answer = null
var _answered := false
signal menu_sound(which,db)
signal answered
var picking := false        ## 正在选格
var pick_cells := {}        ## 可选格 Vector2i -> true
var pick_dir := false       ## 选方向（点人物四周）
var hover := Vector2i(-99, -99)
var acting := -1
var lock_hover := false
var policy := KysManualPolicy.new()
var pick_layer := Node2D.new()   ## 可选格在地面之上、人物之下


func _ui_ready() -> void:
	if ui_box:
		return
	var mount=Control.new()
	mount.position=Vector2(extent.x-CommandPanel.W-14.,16.)
	mount.size=Vector2(CommandPanel.W,CommandPanel.H)
	mount.mouse_filter=Control.MOUSE_FILTER_IGNORE
	mount.z_index=2020
	add_child(mount)
	ui_box=CommandPanel.new()
	mount.add_child(ui_box)
	ui_box.setup(self)
	ui_title=ui_box.title
	mount.hide()


func _set_answer(v) -> void:
	if _answered:
		return
	if ui_box and ui_box.is_visible_in_tree():
		var back=v==null or (v is int and v<0) or ui_box.mode=="status" or (v is bool and not v)
		ui_box.note("back" if back else "set" if ui_box.mode in ["pick","confirm"] else "open")
	_answered = true
	_answer = v
	answered.emit()


func _wait_answer():
	epoch+=1
	_answered = false
	_answer = null
	if (picking or preview_cross) and requested_foe>=0:
		var target=requested_foe
		requested_foe=-1
		if touch and player.units.has(target):
			if gestures.direct.target_cell(self,target)==gestures.direct.NONE:
				if picking:targeting.refresh(self,gestures.direct.NONE)
				gestures.direct.hint(self,"此招無法命中所選人物")
			else:gestures.direct.actor_preview(self,target,false)
	if game.demo_auto:
		_demo_pick.call_deferred(epoch)
	await answered
	ui_box.get_parent().visible = false
	picking = false
	preview_cross=false
	inspected=-1
	pick_cells = {}
	pick_layer.queue_redraw()
	return _answer


## 按钮列表：labels 显示文字，values 对应返回值，disabled 为不可选的序号
func _show_list(title_text:String,labels:Array,values:Array,disabled:=[],kind:="dialog"):
	_ui_ready()
	var stay=touch and director.panel and requested_foe>=0 and kind in ["book","pick","confirm"]
	var old_mid=gestures.frame(self).get_center()
	var pinch=gestures.zoom
	var pan=gestures.offset
	gestures.clear()
	playback_press=-1
	empty_until=0.
	feedback=""
	ui_box.present(title_text,labels,values,disabled,kind)
	if stay:
		director.hold_frame(self)
		gestures.zoom=pinch
		gestures.offset=pan+(old_mid-gestures.frame(self).get_center())*(1.-pinch)
	elif touch or kind in ["pick","confirm"]:director.overview(self,false,true)


var _demo_value = null   ## 演示：策略算出的答案（_demo_pick 用）


func _ask_list(title_text: String, labels: Array, values: Array, disabled := [], kind:="dialog"):
	_show_list(title_text, labels, values, disabled,kind)
	return await _wait_answer()


## Eight complete rounds without movement or a cast can otherwise run in a
## tight loop with no UI requests. Only a player choice changes auto mode.
func _check_auto() -> bool:
	if take_back:
		if player.scored():player.mix.utility("manual",player.transform.affine_inverse()*extent*.5)
		take_back=false
		auto_playing=false
		last_activity=battle.BattleRound
		return true
	if battle.BattleRound - last_activity <= 8:
		return false
	last_activity = battle.BattleRound
	var any_auto := false
	for i in battle.BRoleAmount:
		var role = battle.Brole[i]
		if role.Team == 0 and role.Dead == 0 and role.Auto != 0:
			any_auto = true
			break
	if not any_auto:
		return false
	player.cancel()
	player.sync_units()
	director.overview(self,true,true)
	caption = ""
	_demo_value = true
	var choice = await _ask_list("八回合未交手", ["返回手動", "繼續自動"], [true, false])
	if choice==true:auto_playing=false
	return choice == true


func _ask_menu(req: Dictionary):
	last_activity = battle.BattleRound
	# Turn order can be different from spawn order before the first manual input.
	# Refresh actors before computing the active cell and the team colours.
	if player.active:player.cancel()
	player.sync_units()
	_remember()
	acting = int(req.bnum)
	requested_foe=-1
	training_rank=-1
	if not touch:director.overview(self,false,true)
	policy.battle = battle
	var mask: int = req.mask
	var dis := []
	for i in 10:
		if mask & (1 << i) == 0:
			dis.append(i)
	_demo_value = policy.menu(acting, mask) if game.demo_auto else null
	var who: String = game.names.role[int(req.rnum)]
	magic_index=-1
	item_index=-1
	var r = await _ask_list(who,MENU_WORDS,range(10),dis,"menu")
	command=int(r) if r!=null else -1
	if command in [7,9] and player.scored() and player.units.has(acting):
		player.mix.utility("status" if command==7 else "auto",player.units[acting].home)
	return command


func _ask_magic(req: Dictionary):
	var r: KysRecords.Role = battle.save.Rrole[int(req.rnum)]
	var labels := []
	var values := []
	if battle.can_call(acting) and int(req.rnum)==0:
		labels.append("江湖有故人　絕招")
		values.append(KysBattle.REUNION)
	for i in 10:
		if r.Magic[i] > 0:
			labels.append("%s　%d 級" % [game.names.magic[r.Magic[i]], r.MagLevel[i] / 100 + 1])
			values.append(i)
	labels.append("取消")
	values.append(-1)
	_demo_value = policy.magic(int(req.rnum)) if game.demo_auto else null
	# A deliberate enemy tap can go straight to the only available skill.
	# Keep the book when several techniques are available or when the aim
	# was cancelled. The ordinary attack command always shows the full book.
	var choice
	if requested_foe>=0 and touch and values.size()==2:
		choice=values[0]
	else:
		choice=await _ask_list("選擇武學",labels,values,[],"book")
	magic_index=-1 if choice==null else int(choice)
	training_slot=acting
	training_rank=1+int(r.MagLevel[magic_index]/100) if magic_index>=0 and magic_index<10 else -1
	return magic_index


func _ask_item(req: Dictionary):
	var s := battle.save
	var labels := []
	var values := []
	for i in KysSave.MAX_ITEM_AMOUNT:
		var inum: int = s.ItemNumber[i]
		if inum >= 0 and s.ItemAmount[i] > 0 and s.Ritem[inum].ItemType in [3, 4]:
			labels.append("%s　× %d" % [game.names.item[inum], s.ItemAmount[i]])
			values.append(inum)
	labels.append("取消")
	values.append(null)
	_demo_value = null
	var choice=await _ask_list("隨身物品",labels,values,[],"pack")
	item_index=-1 if choice==null else int(choice)
	return choice


## 选格：可选格 = 步数内且 Bfield[3] 可选（与内核 SelectAim 的确认条件相同）；选方向：人物四周四格
func _ask_cell(req:Dictionary,direction:bool):
	_ui_ready()
	acting=int(req.bnum)
	targeting.configure(self,req,direction)
	_show_list("選擇方向" if direction else ("選擇落腳點" if command==0 else "選擇目標"),["確認","返回"],[true,null],[],"pick")
	picking=true
	if game.demo_auto:
		_demo_value=policy.director(acting) if direction else policy.aim(acting,int(req.step))
	var answer=await _wait_answer()
	if answer==null:return null
	if command==1 and magic_index>=0:last_technique[battle.Brole[acting].rnum]=magic_index
	var result:Vector2i=hover if answer is bool else answer
	if direction:result=targeting.oriented(result)
	return [result.x,result.y]


func magic_data(index):
	if index==KysBattle.REUNION:return [3,KysBattle.CALL_RANGE,KysBattle.CALL_RADIUS,0]
	if acting<0 or index<0:return [-1,0,0,0]
	var role=battle.R(acting)
	var m=battle.save.Rmagic[role.Magic[index]]
	var level=clampi(int(role.MagLevel[index]/100)+1,1,10)
	return [m.AttAreaType,m.MoveDistance[level-1],m.AttDistance[level-1],KysBattle.level_cost(m.NeedMP,level)]

func role_traits(r):
	var list=[]
	if r==battle.save.Rrole[0] and battle.save.guren_skill:list.append("江湖有故人")
	if r.AttTwice>0:list.append("左右互搏")
	if r.Knowledge>KysBattle.MIN_KNOWLEDGE:list.append("全隊武常")
	if r.DefPoi>=99:list.append("抗毒極高")
	return "  ·  ".join(list)

func book_hint(index):
	if index==KysBattle.REUNION:return "射程 7　方圓 2　體力 10　每戰一次"
	var info=magic_data(index)
	var role=battle.R(acting)
	var cost=info[3]
	var budget=cost*(2 if role.AttTwice>0 else 1)
	var times="×2" if role.AttTwice>0 else ""
	var suffix="  半徑%d"%info[2] if info[0]==3 else ""
	if role.CurrentMP<budget:
		var m=battle.save.Rmagic[role.Magic[index]]
		var level=KysBattle.usable_level(role.CurrentMP,m.NeedMP,1+int(role.MagLevel[index]/100))
		if level==0:return "內力不足  ·  無法發揮招式威力"
		if role.CurrentMP<cost:return "內力不足  ·  本次降至 %d 級"%level
		return "內力 %d%s  ·  次擊可能降級"%[cost,times]
	var combo=""
	for pair in KysBattle.MatchList:
		if role.Equip[0]>=0 and role.Equip[0]==pair[0] and role.Magic[index]==pair[1]:
			combo=" 配合"
			break
	return "%s  射程%d%s  內力%d%s%s"%[targeting.ZONES[info[0]],info[1],suffix,cost,times,combo]

func selection_detail(index):
	if index==null or index<0:return ""
	if ui_box.mode=="pack":
		var item=battle.save.Ritem[index]
		if item.ItemType==4:return "暗器    投擲距離 %d 格"%(int(battle.R(acting).HidWeapon/15)+1)
		var list=[]
		for pair in [["生命",item.AddCurrentHP],["內力",item.AddCurrentMP],["體力",item.AddPhyPower],["中毒",item.AddPoi]]:
			if pair[1]!=0:list.append("%s %+d"%[pair[0],pair[1]])
		return "    ".join(list.slice(0,2)) if not list.is_empty() else "藥品"
	return book_hint(index)

func selection_name():
	if command==1 and magic_index==KysBattle.REUNION:return "江湖有故人"
	if command==1 and magic_index>=0:return game.names.magic[battle.R(acting).Magic[magic_index]]
	if command==5 and item_index>=0:return game.names.item[item_index]
	return MENU_WORDS[clampi(command,0,9)]

func hint(i,locked):
	if not locked:return CommandPanel.HELP[i]
	var role=battle.R(acting)
	match i:
		0:return "本回合沒有剩餘步數"
		1:return "體力不足 10" if role.PhyPower<10 else "尚未習得武功"
		2:return "未習得用毒" if role.UsePoi==0 else "體力不足 30"
		3:return "未習得解毒" if role.MedPoi==0 else "體力不足 50"
		4:return "未習得醫療" if role.Medcine==0 else "體力不足 50"
	return "本回合無法使用"

func target_details():return targeting.details(self)

func go_back():
	if picking:_set_answer(null)
	elif ui_box.mode=="book":_set_answer(-1)
	elif ui_box.mode in ["pack","status"]:_set_answer(null)
	elif ui_box.mode=="dialog":_set_answer(false)
	elif ui_box.mode=="confirm":_set_answer(false)
	elif ui_box.mode=="menu" and battle.Brole[acting].Acted==2:_set_answer(-1)

func _point_at(pos):
	var cell=_cell_at(pos)
	if pick_dir:
		var exact=player.transform*player.project_cell(cell.x,cell.y)
		if pos.distance_to(exact)>39.*player.scale.x:
			var slot=near_unit(pos)
			if slot>=0 and slot!=acting:
				var row=battle.Brole[slot]
				var diff=Vector2i(row.X,row.Y)-targeting.origin
				if diff.x==0 or diff.y==0:cell=targeting.origin+diff
		return targeting.oriented(cell)
	# Keep exact grid centres unambiguous. A click on an upper body above
	# another grid cell targets the figure when it is closer than that cell.
	if command==0:return cell
	var k=player.scale.x
	var center=player.transform*player.project_cell(cell.x,cell.y)
	if pos.distance_to(center)<39.*k:return cell
	var best=INF
	for i in player.units:
		var role=battle.Brole[i]
		var foot=player.transform*player.units[i].home
		var delta=(pos-foot)/k
		var target=Vector2i(role.X,role.Y)
		if target not in pick_cells or absf(delta.x)>87. or delta.y>1. or delta.y< -376.:continue
		var score=(delta+Vector2.DOWN*181.).length()
		if score<best:
			cell=target
			best=score
	return cell

func confirm_empty():
	if command!=1 or not targeting.hits.is_empty():return true
	if empty_choice==hover and clock<empty_until:return true
	empty_choice=hover
	empty_until=clock+115.
	feedback="此處沒有敵人，再次確認將空招"
	tip_time=empty_until
	ui_box.queue_redraw()
	return false

func confirm_cell():
	if not picking or not targeting.enabled:return
	if not confirm_empty():return
	_set_answer(hover)

func display_round():
	return last_round if summary!="" else battle.BattleRound

func draw_result(screen):
	settlement.draw(self,screen)

## 方向键移选格光标。战场是斜 45° 的菱形格，格子的四个邻格在屏幕上都是斜的；按格轴走，按「上」光标会往右上斜走（12-20 Windows 玩家：差了 45 度）。
## 改成按屏幕方向走：在八个邻格（含斜邻）里挑屏幕上最接近所按方向、又在可选范围里的那一格，「上」就是屏幕正上（格上 x-1、y-1）。
## 选方向（四向招式）仍只在四个邻格里挑，按屏幕方向取最近的那一个。
const STEPS=[Vector2i(-1,-1),Vector2i(1,1),Vector2i(1,-1),Vector2i(-1,1),Vector2i(-1,0),Vector2i(1,0),Vector2i(0,-1),Vector2i(0,1)]
func _cursor(key):
	gestures.direct.forget()
	var want={KEY_UP:Vector2.UP,KEY_DOWN:Vector2.DOWN,KEY_LEFT:Vector2.LEFT,KEY_RIGHT:Vector2.RIGHT}[key]
	var from=targeting.origin if pick_dir else hover
	var best=null
	var score=.3   ## 与所按方向夹角超过约 72° 的不要
	for step in (STEPS.slice(4) if pick_dir else STEPS):
		var c=from+step
		if c not in pick_cells:continue
		var d=(player.transform.basis_xform(Director.cell(c.x,c.y)-Director.cell(from.x,from.y))).normalized()
		var dot=d.dot(want)+(0.001 if step.x==step.y or step.x==-step.y else 0.)   ## 同分时取正对屏幕方向的斜步
		if dot>score:
			score=dot
			best=c
	if best!=null:targeting.refresh(self,best)
	elif hover not in pick_cells:targeting.refresh(self,targeting.origin)
	follow_cursor()

func _cell_at(screen: Vector2) -> Vector2i:
	var l: Vector2 = player.transform.affine_inverse() * screen
	return Director.inverse(l)


func _notification(what):
	if preferences and is_inside_tree() and preferences.stage:
		if what==NOTIFICATION_APPLICATION_PAUSED:preferences.background(true)
		elif what==NOTIFICATION_APPLICATION_RESUMED:preferences.background(false)
		elif OS.has_feature("mobile"):
			if what==NOTIFICATION_APPLICATION_FOCUS_OUT:preferences.background(true)
			elif what==NOTIFICATION_APPLICATION_FOCUS_IN:preferences.background(false)
	if what in [NOTIFICATION_APPLICATION_FOCUS_OUT,NOTIFICATION_APPLICATION_PAUSED] and gestures!=null:
		playback_press=-1
		if preferences:preferences.cancel_pointer()
		gestures.clear()
		if ui_box:ui_box.release_press()

func _unhandled_input(ev:InputEvent)->void:
	if preferences.locked:return
	if not ui_box or not ui_box.is_visible_in_tree() or _answered:return
	if ev is InputEventMouse:
		ev=make_input_local(ev)
		if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
			if not touch and touch_toggle().has_point(ev.position):
				get_viewport().set_input_as_handled()
				set_touch(not touch)
				return
			if restore_box().has_point(ev.position) and can_restore():
				restore_camera()
				return
		if gestures.mouse(self,ev):return
	if ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
		get_viewport().set_input_as_handled()
		go_back()
		return
	if ev is InputEventKey and ev.pressed:
		var key=ev.keycode
		if ev.echo and key not in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:return
		get_viewport().set_input_as_handled()
		if key in [KEY_PAGEUP,KEY_PAGEDOWN] and (picking or preview_cross):
			ui_box.inspect_step(-1 if key==KEY_PAGEUP else 1)
		elif key==KEY_ESCAPE:
			go_back()
		elif key in [KEY_SPACE,KEY_ENTER,KEY_KP_ENTER]:
			if picking:
				confirm_cell()
			else:ui_box.activate(ui_box.selected)
		elif key in [KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT]:
			if picking:_cursor(key)
			elif ui_box.mode=="menu":ui_box.cycle({KEY_UP:-2,KEY_DOWN:2,KEY_LEFT:-1,KEY_RIGHT:1}[key])
			elif key in [KEY_LEFT,KEY_RIGHT]:ui_box.turn(-1 if key==KEY_LEFT else 1)
			else:ui_box.cycle(-1 if key==KEY_UP else 1)
		elif key in [KEY_MINUS,KEY_PLUS] and picking:   ## 手柄 LT/RT：上一个、下一个目标
			next_target(-1 if key==KEY_MINUS else 1)
		elif key==KEY_TAB:
			if picking:
				next_target(-1 if ev.shift_pressed else 1)
			elif ui_box.mode=="status":ui_box.turn(-1 if ev.shift_pressed else 1)
			else:ui_box.cycle(-1 if ev.shift_pressed else 1)
		elif key>=KEY_0 and key<=KEY_9 and not ev.echo:
			var i=posmod(key-KEY_1,10)
			if ui_box.mode=="menu":ui_box.activate(i)
			elif ui_box.mode in ["book","pack"] and i<5 and i+ui_box.page*5<ui_box.retreat:ui_box.activate(i+ui_box.page*5)
		return
	if ev is InputEventMouseButton and ev.pressed and ui_box.mode=="status" and ev.button_index==MOUSE_BUTTON_LEFT:
		inspect_at(ev.position)
	if not picking:return
	if ev is InputEventMouseMotion:
		if touch:return
		if not map_area().has_point(ev.position):return
		var cell=_point_at(ev.position)
		if cell in pick_cells and cell!=hover:targeting.refresh(self,cell)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index==MOUSE_BUTTON_LEFT:
		if not map_area().has_point(ev.position):return
		var cell=_point_at(ev.position)
		if cell in pick_cells:
			get_viewport().set_input_as_handled()
			targeting.refresh(self,cell)
			if not touch:confirm_cell()


## 演示：停顿后按固定策略作答（选格时先把光标移到答案上再确认，录屏看得见）
func _demo_pick(generation:int) -> void:
	await get_tree().create_timer(game.demo_delay * 0.6).timeout
	if generation!=epoch or _answered:return
	var v = _demo_value
	if picking:
		if v == null:
			_set_answer(null)
			return
		targeting.refresh(self,Vector2i(v[0],v[1]))
		pick_layer.queue_redraw()
		await get_tree().create_timer(game.demo_delay * 0.6).timeout
		if generation==epoch and not _answered:_set_answer(hover)
		return
	_set_answer(v)


func _draw_pick() -> void:
	if picking or preview_cross:targeting.draw(self)


# The kernel is suspended while the command menu waits. Reuse the overlay's
# draw list only for an unchanged, settled menu. Actor poses, lights, shadows,
# the command panel and all game/presentation clocks keep updating normally.
var _menu_drawn: Array = []

func _menu_state() -> Array:
	if not controls_open() or ui_box.mode!="menu" or picking or preview_cross:return []
	if not player.visible or player.active or not player.response.records.is_empty():return []
	if director.travel<1. or director.casting or director.moved!=-1:return []
	if not figures.is_empty() or caption!="" or summary!="" or clock<tip_time:return []
	if not director.vitals.support.is_empty() or not director.vitals.changes.is_empty():return []
	var mouse=get_local_mouse_position() if not touch and not lock_hover else Vector2.INF
	var state=[epoch,acting,inspected,touch,mouse,extent,safe,map_area(),gestures.zoom,
		player.transform,director.panel,preferences.ready_to_open,preferences.values[3],
		title,display_round(),gestures.direct.text(self)]
	for i in player.units:
		var actor=player.units[i]
		var slot=battle.Brole[i]
		var r=battle.R(i)
		# Low health pulses even at rest. Damage, recovery and poison use their
		# own clocks and must redraw through the last sample.
		if r.CurrentHP*4<=r.MaxHP:return []
		state.append([i,slot.rnum,slot.Team,slot.Acted,slot.Dead,r.CurrentHP,r.MaxHP,r.Poison,
			r.Hurt,r.AttTwice,r.Knowledge,actor.position,actor.home,actor.impact_height,
			director.top_of(actor)])
	# The upcoming turn list also considers slots without a visible actor.
	if player.units.size()!=battle.BRoleAmount:
		for i in range(acting+1,battle.BRoleAmount):
			if player.units.has(i):continue
			var slot=battle.Brole[i]
			state.append([i,slot.rnum,slot.Team,slot.Acted,slot.Dead])
	return state

func _process(delta: float) -> void:
	if preferences.locked:return
	var speed=SPEEDS[speed_index] if summary=="" and not controls_open() else 1.
	clock += minf(delta, .08) * 60.*speed
	if battle and summary.is_empty() and battle.BattleResult==0:last_round=battle.BattleRound
	if not player.active and not caption.is_empty():
		caption = ""
	director.update(self,delta*speed)
	if passage and passage.visible:passage.tick(self)
	if touch and controls_open():gestures.update(self)
	queue_redraw()
	if _menu_drawn.is_empty() or _menu_drawn!=_menu_state():overlay.queue_redraw()
	if picking or preview_cross:   ## 与 _draw_pick 同条件：十字武功走「確認出招」不算选格，漏了它镜头一动范围就留在原处（12-26 苍龙玩家）
		pick_layer.queue_redraw()


func _draw() -> void:
	director.shadows(self)


var widths={}
func _text_size(value: String, size: int) -> float:
	# Fixed fonts for this stage. Keep measurement local and bounded.
	if not widths.has(size):widths[size]={}
	var row=widths[size]
	if row.has(value):return row[value]
	var f: Font = font if font_available else ThemeDB.fallback_font
	if row.size()>=128:row.clear()
	var width=f.get_string_size(value,HORIZONTAL_ALIGNMENT_LEFT,-1,size).x
	row[value]=width
	return width


func _word(p: Vector2, value: String, size: int, color: Color) -> void:
	var f: Font = font if font_available else ThemeDB.fallback_font
	overlay.draw_string_outline(f, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, 5, Color(.01, .035, .04, .94))
	overlay.draw_string(f, p, value, HORIZONTAL_ALIGNMENT_LEFT, -1, size, color)


func panel_switch(box,label,reset):
	var center=box.get_center()
	var c=center-Vector2(42.,0.)
	var ink=Color("eace95")
	Binding.tag(overlay,box)
	if reset:
		Binding.arc(overlay,c,9.,-.56,4.51,28,ink,1.7)
		Binding.strokes(overlay,[c+Vector2(3.,-13.),c+Vector2(-2.,-9.),c+Vector2(3.,-5.)],ink,1.6,true)
	elif touch:
		Binding.outline(overlay,Rect2(c-Vector2(11.,7.),Vector2(22.,15.)),ink,1.3)
		for j in 4:
			for k in 2:overlay.draw_rect(Rect2(c+Vector2(-8.+j*4.7,-4.+k*3.9),Vector2(2.5,2.)),ink)
		overlay.draw_line(c+Vector2(-5.,5.),c+Vector2(5.,5.),ink,1.3)
	else:
		Binding.outline(overlay,Rect2(c-Vector2(6.,10.),Vector2(13.,21.)),ink,1.5)
		overlay.draw_line(c+Vector2(-2.,7.),c+Vector2(3.,7.),ink,1.6)
	var sz=19 if touch else 17
	var f=ui_box.display
	var point=center+Vector2(13.-f.get_string_size(label,0,-1,sz).x*.5,(f.get_ascent(sz)-f.get_descent(sz))*.5)
	overlay.draw_string(f,point.round(),label,0,-1,sz,ink)

func _hud() -> void:
	if battle != null:
		director.hud(self)
	if not controls_open() and summary=="" and player.visible:
		for i in (2 if auto_playing else 1):
			var rect=playback_box(i==1)
			var label=rate_label()   ## 合成后的实际倍速（V 档 × 金手指战斗速度）
			if not touch:label+="   V"
			if i==1:label="下回合接手" if take_back else "切回手動"
			var gold=i==0 and boosted()
			Binding.tag(overlay,rect,gold)
			var size=22 if touch else 17
			_word(rect.get_center()+Vector2(-_text_size(label,size)*.5,size*.35),label,size,Color("f6d794") if gold else LABEL)
	if controls_open():
		if touch:
			var guide=gestures.direct.text(self)
			if guide!="":
				var right=restore_box().position.x-9. if can_restore() else extent.x-safe.z-16.
				var width=_text_size(guide,18)+32.
				if right-width>_text_size(title,20)+_text_size("第 99 回合",17)+94.:
					var box=Rect2(right-width,safe.y+16.,width,40.)
					Binding.tag(overlay,box)
					_word(box.position+Vector2(16.,27.),guide,18,Color("f6d794"))
		var rect=touch_toggle()
		var label="觸控模式"
		for info in [[rect,label],[restore_box(),"重置視角"]]:
			if not info[0].has_area() or (info[1]=="重置視角" and not can_restore()):continue
			panel_switch(info[0],info[1],info[1]=="重置視角")
		if feedback!="" and clock<tip_time:
			var w=_text_size(feedback,20)
			var center=Vector2(extent.x*.5,ui_box.get_parent().position.y-46.) if touch else Vector2(map_area().get_center().x,extent.y-54.)
			Binding.tag(overlay,Rect2(center-Vector2(w*.5+19.,27.),Vector2(w+38.,53.)))
			_word(center-Vector2(w*.5,-7.),feedback,20,LABEL)
	_menu_drawn=_menu_state()


func review_state() -> Array:
	return [director.actual_overlap, director.damage_overlap]
