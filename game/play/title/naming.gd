## 起名：新游戏开局、掷属性和开场剧情之前（同 kys-pascal InitialRole 的顺序）。
## 规则（2026-12-17 负责人定）：最多 5 个字，按字素计（emoji、组合字各算 1 个）；简繁、生僻字、emoji 都可以；
## 去掉控制字符，首尾空格自动去掉，空白名不能确定。名字存 UTF-8（KysSave.hero_name），不受原版 Big5 10 字节限制。
## 画面沿用标题的画卷与色板，字体霞鹜文楷。手机上输入框获得焦点时系统键盘弹出，面板随键盘高度上移，横竖屏都不被挡。
extends Control
const Bind=preload("res://play/folio/binding.gd")
const Return=preload("res://play/title/return.gd")   ## 标题横幅的铺满算法与标题页共用
const ART="res://play/title/return.png"
const MAX_GRAPHEMES=5
const ZWJ="\u200d"
signal named(name: String)

var font: Font=load("res://fonts/wenkai.ttf")
var scroll: Texture2D
var panel=Panel.new()
var title=Label.new()
var field=LineEdit.new()
var hint=Label.new()
var ok=Button.new()
var reset=Button.new()
var default_name=""
var portrait=false
var fake_keyboard=0.   ## 演示与截图：模拟系统键盘高度（窗口像素）
var _guard=false

func present(p_default: String) -> void:
	default_name=p_default
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	mouse_filter=MOUSE_FILTER_STOP
	scroll=load(ART)
	panel.add_theme_stylebox_override("panel",StyleBoxEmpty.new())   ## 面板底与描边画在 _draw
	add_child(panel)
	for l in [title,hint]:
		l.add_theme_font_override("font",font)
		l.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
		panel.add_child(l)
	title.text="少俠高姓大名？"
	title.add_theme_color_override("font_color",Bind.GOLD)
	hint.add_theme_color_override("font_color",Bind.MIST)
	field.add_theme_font_override("font",font)
	field.alignment=HORIZONTAL_ALIGNMENT_CENTER
	field.add_theme_color_override("font_color",Bind.PAPER)
	field.add_theme_color_override("caret_color",Bind.GOLD)
	field.add_theme_color_override("font_placeholder_color",Color(Bind.PAPER,.35))
	field.add_theme_stylebox_override("normal",Bind.style(Color("102c34e0"),Bind.HAIR,1,10))
	field.add_theme_stylebox_override("focus",Bind.style(Color("102c34e0"),Bind.GOLD,1,10))
	field.placeholder_text=default_name
	field.text=default_name
	field.virtual_keyboard_enabled=true
	field.virtual_keyboard_type=LineEdit.KEYBOARD_TYPE_DEFAULT
	field.select_all_on_focus=true
	field.context_menu_enabled=false
	field.text_changed.connect(_on_changed)
	field.keep_editing_on_text_submit=true   ## 回车提交后仍保持编辑：空名时按回车不丢焦点，接着打字就能输入
	field.text_submitted.connect(func(_t):_confirm())
	panel.add_child(field)
	for b in [ok,reset]:
		Bind.button(b)
		b.add_theme_font_override("font",font)
		panel.add_child(b)
	ok.text="確定"
	ok.add_theme_color_override("font_disabled_color",Color(Bind.PAPER,.3))
	reset.text="用預設名"
	ok.pressed.connect(_confirm)
	reset.pressed.connect(func():set_text(default_name))
	resized.connect(_fit)
	_fit()
	_on_changed(field.text)
	field.grab_focus()
	field.caret_column=field.text.length()

## 字素切分：返回每个字素在字符串里的起点（TextServer 的字素断点，emoji 与组合字算 1 个）
static func graphemes(s: String) -> PackedStringArray:
	var out:=PackedStringArray()
	if s.is_empty():return out
	var ts=TextServerManager.get_primary_interface()
	var breaks:PackedInt32Array=ts.string_get_character_breaks(s,"zh")
	var start=0
	for end in breaks:
		out.append(s.substr(start,end-start))
		start=end
	return out

## 名字清洗：去控制字符（C0、DEL、C1），首尾空白去掉，截到 5 个字素
static func clean(s: String, trim:=true) -> String:
	var kept=""
	for c in s:
		var u=c.unicode_at(0)
		if u<0x20 or u==0x7f or (u>=0x80 and u<=0x9f):continue
		kept+=c
	if trim:kept=kept.strip_edges()
	var g=graphemes(kept)
	## 含零宽连接符（U+200D）的组合表情（如 👨‍👩‍👧）在各平台字体回退下可能画成空白：输入时去掉，由 _on_changed 提示。
	## 肤色、国旗、键帽这类不带 ZWJ 的组合能正常显示，保留
	var joined=Array(g).filter(func(x):return not x.contains(ZWJ))
	if joined.size()!=g.size():
		g=PackedStringArray(joined)
		kept="".join(g)
	if g.size()>MAX_GRAPHEMES:kept="".join(g.slice(0,MAX_GRAPHEMES))
	return kept

func set_text(t: String) -> void:
	field.text=t
	_on_changed(t)
	field.caret_column=field.text.length()

func _on_changed(t: String) -> void:
	if _guard:return
	var c=clean(t,false)
	if c!=t:
		_guard=true
		var caret=field.caret_column
		field.text=c
		field.caret_column=mini(caret,c.length())
		_guard=false
	var n=graphemes(c.strip_edges()).size()
	ok.disabled=n==0
	if t.contains(ZWJ):hint.text="組合表情暫不支援，已略去"
	else:hint.text="名字不能空白" if n==0 else "%d / %d 字　·　簡繁、生僻字、表情符號皆可"%[n,MAX_GRAPHEMES]

func value() -> String:
	return clean(field.text)

func _confirm() -> void:
	var v=value()
	if v.is_empty():
		hint.text="名字不能空白"
		field.grab_focus()
		field.edit()
		return
	DisplayServer.virtual_keyboard_hide()
	named.emit(v)

func _process(_dt):
	if not is_visible_in_tree():return
	_fit()

func _keyboard_height() -> float:
	var kb=float(DisplayServer.virtual_keyboard_get_height()) if OS.has_feature("mobile") else 0.
	kb=maxf(kb,fake_keyboard)
	if kb<=0:return 0.
	var win=Vector2(get_window().size)
	return kb*size.y/maxf(win.y,1.)   ## 窗口像素 → 本控件坐标

func _fit():
	var safe=Bind.safe_area(size)
	portrait=Return.stacked(size)
	var unit=minf(safe.size.x/(660. if portrait else 1170.),safe.size.y/(900. if portrait else 705.))
	unit=clampf(unit,.55,2.)
	var w=minf(safe.size.x-36,(600. if portrait else 640.)*unit)
	var h=330.*unit
	var x=safe.position.x+(safe.size.x-w)*.5
	var y=safe.position.y+(safe.size.y-h)*.5
	if not portrait:
		## 横屏与电脑：放在标题书法与名章下方、原主菜单那块（与 return.gd 同一套版面算法），标题完整露出
		var tu=minf(safe.size.x/1170.,safe.size.y/705.)
		var cover=Return.art_rect(size)
		var menu_x=clampf(cover.size.x*.267,safe.position.x+tu*237,safe.size.x*.39)
		var quote_y=maxf(cover.position.y+cover.size.y*.405,safe.position.y+safe.size.y*.355)
		var top=quote_y-30*tu
		var fit=minf(unit,(safe.end.y-12-top)/330.)
		if fit<unit:
			unit=fit
			w=minf(safe.size.x-36,640.*unit)
			h=330.*unit
		x=clampf(menu_x-w*.5,safe.position.x+12,safe.end.x-w-12)
		y=top
	var kb=_keyboard_height()
	var bottom=safe.end.y-18 if kb<=0 else minf(safe.end.y,size.y-kb)-14
	if y+h>bottom:y=maxf(safe.position.y+8,bottom-h)
	panel.position=Vector2(x,y).round()
	panel.size=Vector2(w,h).round()
	var fs=roundi(34*unit)
	title.add_theme_font_size_override("font_size",fs)
	title.position=Vector2(0,26*unit)
	title.size=Vector2(w,fs*1.4)
	field.add_theme_font_size_override("font_size",roundi(40*unit))
	field.position=Vector2(w*.1,88*unit)
	field.size=Vector2(w*.8,72*unit)
	hint.add_theme_font_size_override("font_size",roundi(20*unit))
	hint.position=Vector2(0,170*unit)
	hint.size=Vector2(w,30*unit)
	var bw=w*.34
	for b in [ok,reset]:b.add_theme_font_size_override("font_size",roundi(26*unit))
	reset.position=Vector2(w*.5-bw-10*unit,228*unit)
	ok.position=Vector2(w*.5+10*unit,228*unit)
	for b in [ok,reset]:b.size=Vector2(bw,64*unit)
	queue_redraw()

func _draw():
	draw_rect(Rect2(Vector2.ZERO,size),Bind.INK)
	if scroll:
		var cover=Return.art_rect(size)
		draw_texture_rect(scroll,cover,false,Color(1,1,1,.55))
		if portrait:   ## 上下排时横幅底边渐隐进墨色，不留硬边（同标题页）
			var fade=cover.size.y*.22
			Bind.wash(self,Rect2(0,cover.end.y-fade,size.x,fade),Color(Bind.INK,0),Bind.INK,false)
	draw_rect(Rect2(Vector2.ZERO,size),Color(Bind.INK,.35))
	var r=Rect2(panel.position,panel.size)
	draw_rect(r,Color(Bind.INK,.93))
	Bind.edge(self,r.grow(-6))
