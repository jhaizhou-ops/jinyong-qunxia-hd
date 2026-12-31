## 金手指（jhz 2026-12-17 定项；12-19 改版为方案 A：分页 + 即时生效 + 「還原本次修改」）。
## 四页：通用（经验倍数、战斗速度、银两）｜人物屬性（队伍里每个人的生命内力上限、资质、攻防轻、医毒、兵器、品性、左右互搏）
## ｜武功（每门 1～10 级、遗忘、从本包武功表添加）｜傳送。
## 原版规则不动：只改 Rrole 字段（升级、修炼规则照旧）；经验倍数走内核 KysBattle.EXP_MULT，战斗加速只改 Engine.time_scale。
## 数值上限按本包 kysmod.ini（MaxProList、MAX_HP、MAX_MP），超上限设不进。打开面板时给队伍每人和银两拍快照，「還原本次修改」整体退回。
## 只在内核空闲时可开（game.open_cheat 判 busy），战斗、剧情中进不来。
extends Node2D

const CFG := "user://cheat.cfg"
const EXP_CHOICES := [1, 2, 3, 5, 10]
const SPEED_CHOICES := [1.0, 1.5, 2.0, 3.0]
const TAB_NAMES := ["通用", "人物屬性", "武功", "傳送"]
const CATEGORIES := ["全部", "拳掌", "御劍", "耍刀", "特殊"]   ## Rmagic.MagicType 1～4；内功（北冥神功等）在数据里属「特殊」
const REPUTE_CAP := 999

signal closed

var game          ## play/game.gd
var member := 0   ## 当前选中的队伍栏位
var body: VBoxContainer


## 读设置并生效（游戏启动时调一次）
static func apply_saved() -> void:
	var c := ConfigFile.new()
	c.load(CFG)
	KysBattle.EXP_MULT = int(c.get_value("cheat", "exp_mult", 1))


static func battle_speed() -> float:
	var c := ConfigFile.new()
	c.load(CFG)
	return float(c.get_value("cheat", "battle_speed", 1.0))


static func _store(key: String, v) -> void:
	var c := ConfigFile.new()
	c.load(CFG)
	c.set_value("cheat", key, v)
	c.save(CFG)


const Art=preload("res://play/battle_art.gd")
const Bind=preload("res://play/folio/binding.gd")
var scroll=ScrollContainer.new()
var tabs=[]
var tab=0
var areas=[]
var close_btn=Button.new()
var page_rect=Rect2()
var portrait=false
var section=0
var footer=Label.new()
var revert_btn=Button.new()
var snap := {}            ## 角色号 → 打开面板时的 Role 字节
var origin := {}          ## 角色号 → 打开面板时的 Role 副本（读「原值」用）
var money_snap := 0
var picking := false      ## 武功页：false = 已会列表，true = 添加武功选择器
var search := ""
var category := 0
var picker_grid: GridContainer
var hold := {}            ## 按住连加：{fn, t, next}
var notice := ""
var notice_time := 0.0

func open(g) -> void:
	game=g
	Art.prepare()
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	add_child(scroll)
	scroll.horizontal_scroll_mode=ScrollContainer.SCROLL_MODE_DISABLED
	scroll.follow_focus=true
	var rail=scroll.get_v_scroll_bar()
	rail.add_theme_stylebox_override("scroll",Bind.style(Color("0b1c23"),Color.TRANSPARENT,0,5))
	rail.add_theme_stylebox_override("grabber",Bind.style(Color("ab965f")))
	rail.add_theme_stylebox_override("grabber_highlight",Bind.style(Bind.GOLD))
	body=VBoxContainer.new()
	body.size_flags_horizontal=Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",13)
	scroll.add_child(body)
	for i in TAB_NAMES.size():
		var b=Button.new()
		b.text=TAB_NAMES[i]
		b.toggle_mode=true
		Bind.button(b,24)
		b.pressed.connect(select.bind(i))
		tabs.append(b)
		add_child(b)
	close_btn.text="返回"
	Bind.button(close_btn,24)
	close_btn.pressed.connect(_close)
	add_child(close_btn)
	footer.add_theme_font_override("font",Art.display)
	footer.add_theme_font_size_override("font_size",20)
	footer.add_theme_color_override("font_color",Bind.MIST)
	footer.vertical_alignment=VERTICAL_ALIGNMENT_CENTER
	footer.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART   ## 提示放不下就换行，不截断（截掉尾字会把「100」读成「10」）
	add_child(footer)
	revert_btn.text="還原本次修改"
	Bind.button(revert_btn,23)
	revert_btn.pressed.connect(_revert)
	add_child(revert_btn)
	_take_snapshot()
	get_viewport().size_changed.connect(resize)
	resize()
	tabs[0].grab_focus()

func resize():
	var safe=Bind.safe_area(get_viewport_rect().size)
	portrait=safe.size.y>safe.size.x
	var ratio=minf(safe.size.x/(720. if portrait else 1216.),safe.size.y/(1120. if portrait else 704.))
	scale=Vector2.ONE*ratio
	position=safe.position
	var area=safe.size/ratio
	var size=Vector2(minf(area.x-44,1032.),minf(area.y-44,1284.))
	page_rect=Rect2((area-size)*.5,size)
	var x=page_rect.position.x+36
	var top=page_rect.position.y+100
	var w=size.x-72.
	for i in tabs.size():
		tabs[i].position=Vector2(x+w*i/tabs.size(),top)
		tabs[i].size=Vector2(w/tabs.size()-5,66)
	close_btn.position=page_rect.position+Vector2(size.x-168,19)
	close_btn.size=Vector2(131,64)
	## 竖屏：提示与「還原」放底栏；横屏、电脑高度紧，放进标题栏，内容区多出一行半
	var foot_h=74. if portrait else 0.
	scroll.position=Vector2(x,top+84)
	scroll.size=Vector2(w,size.y-(100+84+30)-(foot_h+14 if portrait else 0.))
	var rw=250. if portrait else 236.
	if portrait:
		revert_btn.position=Vector2(x+w-rw,page_rect.end.y-30-foot_h)
		revert_btn.size=Vector2(rw,foot_h)
		footer.position=Vector2(x,page_rect.end.y-30-foot_h)
		footer.size=Vector2(w-rw-16,foot_h)
	else:
		revert_btn.position=close_btn.position-Vector2(rw+14,0)
		revert_btn.size=Vector2(rw,64)
		footer.position=page_rect.position+Vector2(186,19)
		footer.size=Vector2(revert_btn.position.x-page_rect.position.x-186-14,64)
	_build()
	queue_redraw()

func select(i):
	tab=i
	for j in tabs.size():tabs[j].button_pressed=j==tab
	for entry in areas:entry[0].visible=entry[1]==tab
	scroll.scroll_vertical=0
	queue_redraw()

func _draw():
	draw_rect(Rect2(-position/scale,get_viewport_rect().size/scale),Color("031016ba"))
	Bind.paper(self,page_rect)
	var p=page_rect.position+Vector2(40,63)
	draw_string(Art.display,p,"金手指",0,-1,35,Bind.GOLD)
	if portrait:draw_string(Art.display,p+Vector2(145,-3),"調整後立即生效",0,-1,21,Bind.MIST)
	Bind.rule(self,p.x,p.y+107,page_rect.size.x-80,true)
	if portrait:Bind.rule(self,p.x,page_rect.end.y-30-74-12,page_rect.size.x-80)

func _process(dt):
	if notice_time>0.:
		notice_time-=dt
		if notice_time<=0.:_refresh_footer()
	if hold.is_empty():return
	hold.t+=dt
	if hold.t>=hold.next:
		## 按住越久步子越大：前 1.5 秒每次 1，之后每次 10
		hold.fn.call(10 if hold.t>1.5 else 1)
		hold.next+=maxf(.045,.11-hold.t*.03)

func _input(ev):
	if ev is InputEventKey and ev.pressed and ev.keycode==KEY_ESCAPE or ev is InputEventMouseButton and ev.button_index==MOUSE_BUTTON_RIGHT and ev.pressed:
		get_viewport().set_input_as_handled()
		_close()
		return
	## 键盘 −／＋（手柄 LT/RT 经 Pad 翻成 KEY_MINUS/KEY_PLUS，自带连发）：焦点在某个数值行上时加减
	if ev is InputEventKey and ev.pressed and ev.keycode in [KEY_MINUS,KEY_KP_SUBTRACT,KEY_PLUS,KEY_EQUAL,KEY_KP_ADD]:
		var f=get_viewport().gui_get_focus_owner()
		if f and f.has_meta("step"):
			get_viewport().set_input_as_handled()
			f.get_meta("step").call(-1 if ev.keycode in [KEY_MINUS,KEY_KP_SUBTRACT] else 1)
			return
	for pair in [["ui_up",Vector2.UP],["ui_down",Vector2.DOWN],["ui_left",Vector2.LEFT],["ui_right",Vector2.RIGHT]]:
		if ev.is_action_pressed(pair[0],true):
			get_viewport().set_input_as_handled()
			_move_focus(pair[1])
			return

## 方向键 / 手柄十字键移焦点。本面板根节点是 Node2D，引擎自动找邻居只在 Control 树里找，按钮之间互相找不到，所以自己按屏幕位置找：
## 该方向上最近、偏离最少的可见按钮或输入框；滚动区跟着焦点走（scroll.follow_focus）
func _move_focus(direction: Vector2):
	var from=get_viewport().gui_get_focus_owner()
	if from==null or not is_ancestor_of(from):
		tabs[tab].grab_focus()
		return
	var start=from.get_global_rect().get_center()
	var view=scroll.get_global_rect()
	var best=INF
	var dest=null
	## 第一轮先收窄：左右移动只在同一行里找（免得从页签按右掉进下面列表里离得近的一格）；
	## 在滚动区里上下移动只在滚动区里找（跟着滚到下一行，不提前跳到底栏「還原」或页签）。第一轮没有才放宽
	var row_only=direction.y==0.
	var stay_in=not row_only and scroll.is_ancestor_of(from)
	var half=from.get_global_rect().size.y*.6
	for pass_ in 2:
		if dest:break
		for b in find_children("*","Control",true,false):
			if pass_==0 and row_only and absf(b.get_global_rect().get_center().y-start.y)>half:continue
			if pass_==0 and stay_in and not scroll.is_ancestor_of(b):continue
			var r2=_focus_score(b,from,start,direction,view)
			if r2<best:
				best=r2
				dest=b
	if dest:dest.grab_focus()

func _focus_score(b,from,start,direction,view)->float:
	if not (b is Button or b is LineEdit):return INF
	if b==from or not b.is_visible_in_tree() or b.focus_mode==Control.FOCUS_NONE or (b is Button and b.disabled):return INF
	var r=b.get_global_rect()
	## 从滚动区外（页签、标题栏）出发只认滚动区里看得见的；在滚动区里走时允许走到视野外一屏内（跟着滚）
	if scroll.is_ancestor_of(b) and not (view if not scroll.is_ancestor_of(from) else view.grow(view.size.y)).intersects(r):return INF
	var delta=r.get_center()-start
	var distance=delta.dot(direction)
	if distance<=1:return INF
	return distance+absf(delta.cross(direction))*2.7

func append(control):
	body.add_child(control)
	areas.append([control,section])


func _s() -> KysSave:
	return game.core.save


func _team() -> Array:
	var out := []
	for k in 6:
		if _s().TeamList[k] >= 0:
			out.append(_s().TeamList[k])
	return out


## ---------------------------------------------------------------- 快照与还原
func _take_snapshot() -> void:
	for id in _team():
		var b := PackedByteArray()
		b.resize(KysRecords.Role.SIZE)
		_s().Rrole[id].serialize(b, 0)
		snap[id] = b
		var copy := KysRecords.Role.new()
		copy.deserialize(b, 0)
		origin[id] = copy
	money_snap = _money()

func _changes() -> int:
	var n := 0
	for id in snap:
		var now: KysRecords.Role = _s().Rrole[id]
		var was: KysRecords.Role = origin[id]
		for i in KysRecords.Role.DATA_MAP.size():
			if now.dget(i) != was.dget(i): n += 1
	if _money() != money_snap: n += 1
	return n

func _refresh_footer() -> void:
	var n := _changes()
	revert_btn.disabled = n == 0   ## 先更新，提示语显示期间也不能停在旧状态
	if notice_time > 0.:
		footer.text = notice
		footer.add_theme_color_override("font_color", Bind.GOLD)
		return
	footer.add_theme_color_override("font_color", Bind.MIST)
	if portrait:footer.text = ("已改 %d 項，可隨時還原" % n) if n else "改動立即生效"
	else:footer.text = ("調整後立即生效　·　本次已改 %d 項" % n) if n else "調整後立即生效"

func _say(t: String) -> void:
	notice = t
	notice_time = 2.4
	_refresh_footer()

func _revert() -> void:
	for id in snap:
		_s().Rrole[id].deserialize(snap[id], 0)
	var m := _money()
	if m != money_snap:
		game.core.event.addItemWithoutHint(KysEvent.MONEY_ID, money_snap - m)
	_rebuild("revert")
	_say("已還原到打開面板前")


## 重建后把焦点放回同一个控件（按 meta「fk」认）
func _rebuild(fk := "") -> void:
	_build()
	if fk == "":return
	await get_tree().process_frame
	for c in find_children("*", "Control", true, false):
		if c.has_meta("fk") and c.get_meta("fk") == fk and c.is_visible_in_tree():
			c.grab_focus()
			return


func _build() -> void:
	hold.clear()
	for c in body.get_children():
		body.remove_child(c)   ## 立即移出，换人物后旧的数值框不再被找到或改到
		c.queue_free()
	var s := _s()
	areas.clear()
	section=0
	## ---- 通用
	_section("通用（所有存檔）")
	_options("經驗倍數", EXP_CHOICES.map(func(x): return "%d 倍" % x), EXP_CHOICES.find(KysBattle.EXP_MULT),
		func(i): KysBattle.EXP_MULT = EXP_CHOICES[i]; _store("exp_mult", EXP_CHOICES[i]))
	_options("戰鬥速度", SPEED_CHOICES.map(func(x): return "%s 倍" % str(x)), maxi(0, SPEED_CHOICES.find(battle_speed())),
		func(i): _store("battle_speed", SPEED_CHOICES[i]))
	_section("本存檔")
	var money_grid := _grid()
	money_grid.add_child(_stepper("銀兩", _money, 0, 32767, func(v): game.core.event.addItemWithoutHint(KysEvent.MONEY_ID, v - _money()), money_snap, "money"))
	append(money_grid)
	var team := _team()
	member = clampi(member, 0, team.size() - 1)
	var r: KysRecords.Role = s.Rrole[team[member]]
	## ---- 人物属性
	section=1
	_faces(team)
	_attributes(team[member], r)
	## ---- 武功
	section=2
	if not picking:_faces(team)   ## 选择器里「為某某添加」已写明是谁，省下一行给武功列表
	if picking:_picker(team[member], r)
	else:_magic_list(team[member], r)
	## ---- 传送
	section=3
	_section("已開放的場景")
	var grid := GridContainer.new()
	grid.columns = 3 if portrait else 4
	var tags := _place_tags(s)
	for snum in s.Rscene.size():
		var sc: KysRecords.Scene = s.Rscene[snum]
		if sc.MainEntranceX1 <= 0 or not game.core.map.CheckCanEnter(snum):
			continue
		var b := Button.new()
		b.text = game.names.scene[snum] + ("\n" + tags[snum] if tags.has(snum) else "")   ## 副标题另起一行，不撑宽格子
		b.clip_text = true
		Bind.button(b,23)
		b.custom_minimum_size.y=72
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		var sn := snum
		b.pressed.connect(func(): _close(); game.cheat_teleport(sn))
		grid.add_child(b)
	append(grid)
	select(tab)
	_refresh_footer()


func _grid() -> GridContainer:
	var g := GridContainer.new()
	g.columns = 1 if portrait else 2
	g.add_theme_constant_override("h_separation", 28)
	g.add_theme_constant_override("v_separation", 8)
	g.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return g


## 队伍头像：人物屬性、武功两页顶上各一排，点谁改谁
func _faces(team: Array) -> void:
	var row := GridContainer.new()
	row.columns = 3 if portrait else mini(6, team.size())
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for k in team.size():
		var b := Button.new()
		b.text = game.names.role[team[k]]
		b.toggle_mode = true
		b.button_pressed = k == member
		Bind.button(b, 23)
		b.icon = Art.face(_s().Rrole[team[k]].HeadNum, game.pack, team[k])
		b.expand_icon = true
		b.add_theme_constant_override("icon_max_width", 58)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.clip_text = true
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 74
		b.set_meta("fk", "face%d_%d" % [section, k])
		var kk := k
		var sec: int = section
		b.pressed.connect(func():
			member = kk
			picking = false
			_rebuild("face%d_%d" % [sec, kk]))
		row.add_child(b)
	append(row)


## 属性分组；上限取本包 kysmod.ini：MaxProList 43..57 对应攻击……带毒，58 左右互搏（0/1）
func _attributes(id: int, r: KysRecords.Role) -> void:
	var M: Dictionary = KysBattle.MaxProList
	var was: KysRecords.Role = origin.get(id, r)
	var groups := [
		["基礎", [["生命上限", "MaxHP", 1, KysBattle.MAX_HP], ["內力上限", "MaxMP", 0, KysBattle.MAX_MP], ["資質", "Aptitude", 1, 100]]],
		["武藝", [["攻擊", "Attack", 0, M[43]], ["防禦", "Defence", 0, M[45]], ["輕功", "Speed", 0, M[44]]]],
		["醫毒", [["醫療", "Medcine", 0, M[46]], ["解毒", "MedPoi", 0, M[48]], ["用毒", "UsePoi", 0, M[47]], ["抗毒", "DefPoi", 0, M[49]], ["帶毒", "AttPoi", 0, M[57]]]],
		["兵器", [["拳掌", "Fist", 0, M[50]], ["御劍", "Sword", 0, M[51]], ["耍刀", "Knife", 0, M[52]], ["特殊", "Unusual", 0, M[53]], ["暗器", "HidWeapon", 0, M[54]]]],
		["品性", [["武學常識", "Knowledge", 0, M[55]], ["品德", "Ethics", 0, M[56]], ["聲望", "Repute", 0, REPUTE_CAP]]],
	]
	for grp in groups:
		_section(grp[0])
		var g := _grid()
		for it in grp[1]:
			var field: String = it[1]
			var setter := func(v): r.set(field, v)
			if field == "MaxHP":
				setter = func(v): r.MaxHP = v; r.CurrentHP = mini(r.CurrentHP, v)
			elif field == "MaxMP":
				setter = func(v): r.MaxMP = v; r.CurrentMP = mini(r.CurrentMP, v)
			elif field == "Repute" and id == 0:
				## 主角声望走内核 addFame（instruct_56）：跨过 200 时小村放出华山论剑请帖，直接写数值会绕过这个钩子
				setter = func(v): game.core.event.addFame(v - r.Repute)
			g.add_child(_stepper(it[0], func(): return r.get(field), it[2], it[3], setter, was.get(field), "%d_%s" % [id, field]))
		append(g)
	_section("特技")
	var row := _label("左右互搏")
	for v in 2:
		var b := Button.new()
		b.text = ["關", "開"][v]
		b.toggle_mode = true
		b.button_pressed = r.AttTwice == v
		Bind.button(b, 23)
		b.custom_minimum_size = Vector2(120, 68)
		b.set_meta("fk", "twice%d" % v)
		var vv := v
		b.pressed.connect(func():
			r.AttTwice = mini(vv, int(M.get(58, 1)))
			_rebuild("twice%d" % vv))
		row.add_child(b)


## 一个数值行：名称　[－] 数字框 [＋][MAX]　右栏「原值／上限」。按住 ± 连加；MAX 一键到上限（jhz 12-19）；
## 数字框可直接输入（键盘：走到框上按确认开始输入）；超上限、低于下限一律夹回并提示
func _stepper(t: String, get_fn: Callable, lo: int, hi: int, set_fn: Callable, was: int, fk: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_theme_constant_override("separation", 6)
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 132 if portrait else 100
	l.add_theme_color_override("font_color", Bind.MIST)
	l.add_theme_font_override("font", Art.display)
	l.add_theme_font_size_override("font_size", 22)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.clip_text = true
	row.add_child(l)
	var field := LineEdit.new()
	field.alignment = HORIZONTAL_ALIGNMENT_CENTER
	field.custom_minimum_size = Vector2(96 if portrait else 84, 64)
	field.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	field.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER
	field.select_all_on_focus = true
	field.max_length = 5
	field.add_theme_font_override("font", Art.display)
	field.add_theme_font_size_override("font_size", 26)
	field.add_theme_stylebox_override("normal", Bind.style(Color("06151c"), Bind.HAIR, 1, 6))
	field.add_theme_stylebox_override("focus", Bind.style(Color.TRANSPARENT, Bind.GOLD, 2))
	field.set_meta("fk", fk + ":field")
	field.set_meta("field", fk)
	var cap := Label.new()
	cap.custom_minimum_size.x = 64 if portrait else 56
	cap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	cap.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	cap.add_theme_font_override("font", Art.display)
	cap.add_theme_font_size_override("font_size", 16)
	var show := func():
		var v: int = get_fn.call()
		field.text = str(v)
		var changed := v != was
		field.add_theme_color_override("font_color", Bind.GOLD if changed else Bind.PAPER)
		cap.text = ("原 %d\n≤ %d" % [was, hi]) if changed else ("≤ %d" % hi)
		cap.add_theme_color_override("font_color", Bind.GOLD if changed else Color(Bind.MIST, .8))
	var apply := func(v: int):
		var c := clampi(v, lo, hi)
		if c != v:_say("%s已到%s %d" % [t, "上限" if v > hi else "下限", c])
		if c != get_fn.call():set_fn.call(c)
		show.call()
		if notice_time <= 0.:_refresh_footer()
	var step := func(d: int): apply.call(get_fn.call() + d)
	var commit := func(_x = null):
		var txt := field.text.strip_edges()
		if txt.is_valid_int():apply.call(int(txt))
		else:show.call()
	field.text_submitted.connect(commit)
	field.focus_exited.connect(commit)
	field.set_meta("step", step)
	for inc in [-1, 1]:
		var b := Button.new()
		b.text = "－" if inc < 0 else "＋"
		Bind.button(b, 28)
		b.custom_minimum_size = Vector2(64 if portrait else 58, 64)
		b.action_mode = BaseButton.ACTION_MODE_BUTTON_PRESS   ## 按下即加一次，按住再连加
		b.set_meta("fk", fk + (":minus" if inc < 0 else ":plus"))
		b.set_meta("step", step)
		var d: int = inc
		## 一次按下只算一步：鼠标、触屏会同时发 button_down 与 pressed（触屏还会再带一次模拟鼠标），按时间去重
		var once := func():
			var now := Time.get_ticks_msec()
			if now - int(b.get_meta("last", -1000)) < 150:return
			b.set_meta("last", now)
			step.call(d)
		b.button_down.connect(func():
			once.call()
			hold = {"fn": func(k): step.call(d * k), "t": 0.0, "next": .42})
		b.pressed.connect(once)
		b.button_up.connect(func(): hold.clear())
		if inc > 0:row.add_child(field)
		row.add_child(b)
	var top := Button.new()
	top.text = "MAX"
	Bind.button(top, 20)
	top.custom_minimum_size = Vector2(72 if portrait else 58, 64)
	top.set_meta("fk", fk + ":max")
	top.set_meta("step", step)
	top.pressed.connect(func():
		apply.call(hi)
		_say("%s 已設為上限 %d" % [t, hi]))
	row.add_child(top)
	row.add_child(cap)
	var gutter := Control.new()   ## 给滚动条让位，右栏上限字不被压住
	gutter.custom_minimum_size.x = 14
	row.add_child(gutter)
	show.call()
	return row


## ---------------------------------------------------------------- 武功
func _known(r: KysRecords.Role) -> int:
	var n := 0
	for m in r.Magic:
		if m > 0: n += 1
	return n

func _magic_list(id: int, r: KysRecords.Role) -> void:
	_section("已會武功 %d / 10　·　點格子直接設級" % _known(r))
	for i in 10:
		if r.Magic[i] <= 0:continue
		var mi := i
		var pips := HBoxContainer.new()
		pips.add_theme_constant_override("separation", 4)
		pips.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var name := Label.new()
		name.text = game.names.magic[r.Magic[i]]
		name.add_theme_font_override("font", Art.display)
		name.add_theme_font_size_override("font_size", 23)
		name.add_theme_color_override("font_color", Bind.PAPER)
		name.custom_minimum_size.x = 0 if portrait else 176
		name.clip_text = true
		name.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		var level: int = r.MagLevel[i] / 100 + 1
		for n in range(1, 11):
			var b := Button.new()
			b.text = str(n)
			b.toggle_mode = true
			b.button_pressed = n <= level
			Bind.button(b, 20)
			b.custom_minimum_size = Vector2(40 if portrait else 46, 60)
			b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			b.set_meta("fk", "lv%d_%d" % [i, n])
			var nn := n
			b.pressed.connect(func():
				r.MagLevel[mi] = (nn - 1) * 100
				for k in pips.get_child_count():
					(pips.get_child(k) as Button).button_pressed = k < nn
				_refresh_footer())
			pips.add_child(b)
		var forget := Button.new()
		forget.text = "遺忘"
		Bind.button(forget, 21)
		forget.custom_minimum_size = Vector2(96, 60)
		forget.set_meta("fk", "forget%d" % i)
		forget.pressed.connect(func():
			if not forget.has_meta("armed"):
				forget.set_meta("armed", true)
				forget.text = "再按確認"
				_say("再按一次「遺忘」移除《%s》，等級清零" % game.names.magic[r.Magic[mi]])
				return
			var gone: String = game.names.magic[r.Magic[mi]]
			for j in range(mi, 9):
				r.Magic[j] = r.Magic[j + 1]
				r.MagLevel[j] = r.MagLevel[j + 1]
			r.Magic[9] = 0
			r.MagLevel[9] = 0
			_rebuild("add")
			_say("已遺忘《%s》" % gone))
		forget.focus_exited.connect(func():
			if forget.has_meta("armed"):
				forget.remove_meta("armed")
				forget.text = "遺忘")
		if portrait:   ## 竖屏：名字一行，等级格与「遺忘」一行（遺忘在格子右端，键盘按右即到）
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 6)
			forget.custom_minimum_size.x = 84
			line.add_child(pips)
			line.add_child(forget)
			append(name)
			append(line)
		else:
			var line := HBoxContainer.new()
			line.add_theme_constant_override("separation", 10)
			line.add_child(name)
			line.add_child(pips)
			line.add_child(forget)
			append(line)
	if _known(r) == 0:_section("尚未習得武功")
	var add := Button.new()
	add.text = "＋　添加武功"
	Bind.button(add, 24)
	add.custom_minimum_size = Vector2(0, 74)
	add.set_meta("fk", "add")
	add.pressed.connect(func():
		picking = true
		search = ""
		_rebuild("search"))
	append(add)
	if _known(r) >= 10:_section("已滿十門，要添加請先遺忘一門")


## 添加武功：本包武功表（原版、苍龙各一张）里搜名字或按类别挑；已会的标「已會」不可再加；满十门全部不可加
func _picker(id: int, r: KysRecords.Role) -> void:
	_section("為 %s 添加武功　已會 %d / 10" % [game.names.role[id], _known(r)])
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 10)
	var box := LineEdit.new()
	box.placeholder_text = "搜尋：輸入武功名的任一字"
	box.text = search
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.custom_minimum_size.y = 68
	box.add_theme_font_override("font", Art.display)
	box.add_theme_font_size_override("font_size", 24)
	box.add_theme_color_override("font_color", Bind.PAPER)
	box.add_theme_color_override("font_placeholder_color", Color(Bind.MIST, .55))
	box.add_theme_stylebox_override("normal", Bind.style(Color("06151c"), Bind.HAIR, 1, 10))
	box.add_theme_stylebox_override("focus", Bind.style(Color("06151c"), Bind.GOLD, 2, 10))
	box.set_meta("fk", "search")
	box.text_changed.connect(func(t): search = t; _fill_picker(r))
	top.add_child(box)
	var back := Button.new()
	back.text = "完成"
	Bind.button(back, 23)
	back.custom_minimum_size = Vector2(130, 68)
	back.set_meta("fk", "done")
	back.pressed.connect(func(): picking = false; _rebuild("add"))
	top.add_child(back)
	append(top)
	var cats := HBoxContainer.new()
	cats.add_theme_constant_override("separation", 6)
	if not portrait:
		box.custom_minimum_size.x = 300
		top.remove_child(back)
		top.add_child(cats)
		top.add_child(back)
	for c in CATEGORIES.size():
		var b := Button.new()
		b.text = CATEGORIES[c]
		b.toggle_mode = true
		b.button_pressed = c == category
		Bind.button(b, 22)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 64
		b.set_meta("fk", "cat%d" % c)
		var cc := c
		b.pressed.connect(func():
			category = cc
			for k in cats.get_child_count():(cats.get_child(k) as Button).button_pressed = k == cc
			_fill_picker(r))
		cats.add_child(b)
	if portrait:append(cats)
	var total := 0
	for i in range(1, _s().Rmagic.size()):
		if i < game.names.magic.size() and str(game.names.magic[i]).strip_edges() != "": total += 1
	var note := Label.new()
	note.text = "%s武功表共 %d 門　·　內功類在「特殊」　·　點一門即加入（1 級）" % ["蒼龍" if game.pack == "dragon" else "原版", total]
	note.add_theme_font_size_override("font_size", 18)
	note.add_theme_color_override("font_color", Color(Bind.MIST, .8))
	note.add_theme_font_override("font", Art.display)
	append(note)
	picker_grid = GridContainer.new()
	picker_grid.columns = 2 if portrait else 4
	picker_grid.add_theme_constant_override("h_separation", 8)
	picker_grid.add_theme_constant_override("v_separation", 8)
	picker_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	append(picker_grid)
	_fill_picker(r)

func _fill_picker(r: KysRecords.Role) -> void:
	for c in picker_grid.get_children():
		picker_grid.remove_child(c)
		c.queue_free()
	var full := _known(r) >= 10
	var key := search.strip_edges()
	for i in range(1, _s().Rmagic.size()):
		if i >= game.names.magic.size():break
		var nm: String = str(game.names.magic[i]).strip_edges()
		if nm == "":continue
		if category > 0 and _s().Rmagic[i].MagicType != category:continue
		if key != "" and not _match(nm, key):continue
		var had: bool = r.Magic.has(i)
		var b := Button.new()
		b.text = nm + ("　已會" if had else "")
		Bind.button(b, 21)
		b.clip_text = true
		b.disabled = had or full
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y = 62
		b.set_meta("fk", "pick%d" % i)
		b.set_meta("magic", i)
		var mid := i
		b.pressed.connect(func():
			var slot := r.Magic.find(0)
			if slot < 0 or r.Magic.has(mid):return
			r.Magic[slot] = mid
			r.MagLevel[slot] = 0
			picking = false
			_rebuild("add")
			_say("已添加《%s》（1 級）" % nm))
		picker_grid.add_child(b)
	if picker_grid.get_child_count() == 0:
		var none := Label.new()
		none.text = "沒有符合的武功"
		none.add_theme_color_override("font_color", Bind.MIST)
		picker_grid.add_child(none)
	if full:_say("已滿十門，請先在武功頁遺忘一門")

## 搜尋：名字里含输入的字（连续）即算
func _match(nm: String, key: String) -> bool:
	return nm.contains(key)


## 同名场景（原版 8 个「山洞」，苍龙还有沙漠廢墟、鹿鼎山等）的区分副标题：没有现成景名数据，取大地图上离它入口最近、
## 名字唯一的场景作方位「近某地」；仍重复时按入口相对地标的方位写「近某地 · 東」，同方位再加「近」「遠」，不写数字
func _place_tags(s: KysSave) -> Dictionary:
	var names: Array = game.names.scene
	var count := {}
	for n in names: count[n] = count.get(n, 0) + 1
	var tags := {}
	var nearest := {}
	for snum in s.Rscene.size():
		var sc: KysRecords.Scene = s.Rscene[snum]
		if sc.MainEntranceX1 <= 0 or count.get(names[snum], 0) < 2:
			continue
		var best := -1
		var best_d := INF
		for u in s.Rscene.size():
			var su: KysRecords.Scene = s.Rscene[u]
			if su.MainEntranceX1 <= 0 or count.get(names[u], 0) != 1:
				continue
			var d := Vector2(su.MainEntranceX1 - sc.MainEntranceX1, su.MainEntranceY1 - sc.MainEntranceY1).length_squared()
			if d < best_d:
				best_d = d
				best = u
		if best >= 0:
			tags[snum] = "近" + names[best]
			nearest[snum] = best
	## 最近地标相同的，改按入口相对地标的方位区分（大地图上北下南：Mx 越大越西、My 越大越南，同舆图 chart=(479-Mx, My)）；
	## 同方位仍重名再按离地标远近写「近」「遠」。不写数字
	var land := {}
	for snum in tags:
		land[snum] = nearest[snum]
	var groups := {}
	for snum in tags:
		var k: String = names[snum] + tags[snum]
		if not groups.has(k): groups[k] = []
		groups[k].append(snum)
	for k in groups:
		var g: Array = groups[k]
		if g.size() < 2:
			continue
		var by_dir := {}
		for snum in g:
			var sc: KysRecords.Scene = s.Rscene[snum]
			var lm: KysRecords.Scene = s.Rscene[land[snum]]
			var east := float(lm.MainEntranceX1 - sc.MainEntranceX1)
			var south := float(sc.MainEntranceY1 - lm.MainEntranceY1)
			var sector := posmod(roundi(atan2(-south, east) / (PI / 4.0)), 8)   ## 0 东、1 东北、2 北……逆时针
			var word: String = ["東", "東北", "北", "西北", "西", "西南", "南", "東南"][sector]
			if not by_dir.has(word): by_dir[word] = []
			by_dir[word].append(snum)
		for word in by_dir:
			var same: Array = by_dir[word]
			same.sort_custom(func(x, y): return _dist2(s, x, land[x]) < _dist2(s, y, land[y]))
			for i in same.size():
				tags[same[i]] += " · " + word + ((" · " + ("近" if i == 0 else "遠")) if same.size() > 1 else "")
	return tags


func _dist2(s: KysSave, a: int, b: int) -> int:
	var x: KysRecords.Scene = s.Rscene[a]
	var y: KysRecords.Scene = s.Rscene[b]
	return (x.MainEntranceX1 - y.MainEntranceX1) ** 2 + (x.MainEntranceY1 - y.MainEntranceY1) ** 2


func _money() -> int:
	return _money_of(_s())


static func _money_of(s: KysSave) -> int:
	for i in KysSave.MAX_ITEM_AMOUNT:
		if s.ItemNumber[i] == KysEvent.MONEY_ID:
			return s.ItemAmount[i]
	return 0


func _close() -> void:
	if is_queued_for_deletion():return
	hide()
	closed.emit()
	queue_free()


func _section(t: String) -> void:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", 26)
	l.add_theme_color_override("font_color", Color(0.85, 0.72, 0.45))
	append(l)


func _label(t: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var l := Label.new()
	l.text = t
	l.custom_minimum_size.x = 167 if portrait else 316
	l.add_theme_color_override("font_color",Bind.PAPER)
	l.add_theme_font_override("font",Art.display)
	l.add_theme_font_size_override("font_size", 22)
	l.clip_text=true
	row.add_child(l)
	append(row)
	return row


## 同名场景（原版 8 个「山洞」，苍龙还有沙漠廢墟、鹿鼎山等）的区分副标题：没有现成景名数据，取大地图上离它入口最近、


func _options(t: String, labels: Array, cur: int, set_fn: Callable) -> void:
	var row := _label(t)
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.toggle_mode = true
		b.button_pressed = i == cur
		Bind.button(b,23)
		b.size_flags_horizontal=Control.SIZE_EXPAND_FILL
		b.custom_minimum_size.y=72
		b.pressed.connect(func():
			set_fn.call(i)
			for j in row.get_child_count() - 1:
				(row.get_child(j + 1) as Button).button_pressed = j == i)
		row.add_child(b)
