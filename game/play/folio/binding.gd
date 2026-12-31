extends RefCounted
## Shared painting primitives. All geometry is in the host's logical coordinates.
const Art=preload("res://play/battle_art.gd")
const GOLD=Color("f2d192")
const JADE=Color("9ce0ce")
const VERMILION=Color("aa4231")
const PAPER=Color("fff1d5")
const INK=Color("0a1b23")
const MIST=Color("bfd2cc")
const HAIR=Color("d3b87d62")

# Rebuilding even one polygon for an animated HUD can stall the render
# thread. Quads and triangles use immediate primitives. Round markers share
# one small antialiased mask, with colour and size supplied at draw time.
static var _disc:ImageTexture

static func disc(n,p,r,c):
	if not _disc:
		var mask=Image.create(96,96,false,Image.FORMAT_RGBA8)
		for y in 96:
			for x in 96:
				var a=clampf(47.5-Vector2(x-47.5,y-47.5).length(),0.,1.)
				mask.set_pixel(x,y,Color(1.,1.,1.,a))
		mask.generate_mipmaps()
		_disc=ImageTexture.create_from_image(mask)
	var half=Vector2.ONE*(r*48./47.)
	n.draw_texture_rect(_disc,Rect2(p-half,half*2.),false,c)

static func arc(n,p,r,begin,end,count,c,width):
	var dir=Vector2.from_angle(begin)
	var step=Vector2.from_angle((end-begin)/(count-1.))
	var prev=p+dir*r
	for i in range(1,count):
		dir=Vector2(dir.x*step.x-dir.y*step.y,dir.x*step.y+dir.y*step.x)
		var next=p+dir*r
		n.draw_line(prev,next,c,width,true)
		prev=next

static func strokes(n,points,color,width,aa=true):
	for i in range(1,points.size()):
		n.draw_line(points[i-1],points[i],color,width,aa)

static func outline(n,r,c,width):
	var p=r.position
	var b=r.end
	var half=width*.5
	n.draw_line(Vector2(p.x-half,p.y),Vector2(b.x+half,p.y),c,width)
	n.draw_line(Vector2(p.x-half,b.y),Vector2(b.x+half,b.y),c,width)
	n.draw_line(Vector2(p.x,p.y+half),Vector2(p.x,b.y-half),c,width)
	n.draw_line(Vector2(b.x,p.y+half),Vector2(b.x,b.y-half),c,width)

static func wash(n,r,a,b,across=true):
	var p=r.position
	var x=Vector2(r.size.x,0)
	var y=Vector2(0,r.size.y)
	n.draw_primitive([p,p+x,p+x+y,p+y],[a,b,b,a] if across else [a,a,b,b],[])

static func diamond(n,p,t,c):
	var d=Vector2.DOWN*t
	var u=Vector2.RIGHT*t
	n.draw_primitive([p-u,p-d,p+u,p+d],[c],[])

static func rule(n,x,y,w,accent=false):
	var a=Color(GOLD,.62 if accent else .26)
	wash(n,Rect2(x,y,w,1.4),a,Color(GOLD,.05))
	if accent:diamond(n,Vector2(x+4,y+1),3.4,GOLD)

static func edge(n,r,corner=23.,tone=GOLD):
	outline(n,r,Color(tone,.59),1.25)
	var size=corner/24.
	for u in [-1,1]:
		for v in [-1,1]:
			var x=Vector2(u*size,0)
			var y=Vector2(0,v*size)
			var p=r.get_center()-Vector2(u,v)*(r.size*.5-Vector2.ONE*5.)
			strokes(n,[p+x*corner/size,p+x*13,p+x*13+y*5,p+x*5+y*5,p+x*5+y*13,p+y*13,p+y*24],tone,1.25,true)
			diamond(n,p+10*(x+y),2.1*size,tone)

static func hills(n,r,opacity=.5,anchor=Vector2(.26,.19)):
	var dims=Art.ink.get_size()
	var area=r.size/maxf(r.size.x/dims.x,r.size.y/dims.y)
	n.draw_texture_rect_region(Art.ink,r,Rect2((dims-area)*anchor,area),Color(1,1,1,opacity))

# The painted ends keep their proportions on both short names and long prompts.
# Stretch only the quiet centre of the stroke. Input rectangles stay unchanged.
static func band_tip(size:Vector2)->float:
	return minf(size.x*.22,size.y*.75)

static func band(n,r,tone=Color("84778bdd"),red=false):
	if not Art.strokes:Art.prepare()
	var tex=Art.strokes[0 if red else 1]
	var size=tex.get_size()
	var end=band_tip(r.size)
	var cap=size.x*.18
	var source=Rect2(0,0,cap,size.y)
	var dest=Rect2(r.position,Vector2(end,r.size.y))
	n.draw_texture_rect_region(tex,dest,source,tone)
	source.position.x=size.x-cap
	dest.position.x=r.end.x-end
	n.draw_texture_rect_region(tex,dest,source,tone)
	source.position.x=cap
	source.size.x=size.x-2.*cap
	dest.position.x=r.position.x+end
	dest.size.x=r.size.x-2.*end
	n.draw_texture_rect_region(tex,dest,source,tone)

static func tag(n,r,marked=false,alpha=1.):
	var pad=minf(11.,r.size.y*.2)
	var tone=Color("8d4038") if marked else Color("756775")
	band(n,r.grow_individual(pad,3.,pad,3.),Color(tone,alpha*.86),marked)

static func prompt(n,r):
	# Preserve the dry edges when a portrait layout stacks several choices.
	var tex=Art.strokes[1]
	var size=tex.get_size()
	var box=r.grow_individual(19.,12.,19.,12.)
	var x=[0.,size.x*.18,size.x*.82,size.x]
	var y=[0.,size.y*.28,size.y*.72,size.y]
	var dx=[box.position.x,box.position.x+129.,box.end.x-129.,box.end.x]
	var dy=[box.position.y,box.position.y+69.,box.end.y-69.,box.end.y]
	for i in 3:
		for j in 3:
			var source=Rect2(x[i],y[j],x[i+1]-x[i],y[j+1]-y[j])
			var dest=Rect2(dx[i],dy[j],dx[i+1]-dx[i],dy[j+1]-dy[j])
			n.draw_texture_rect_region(tex,dest,source,Color("645565ee"))
	var w=minf(r.size.x*.38,235.)
	n.draw_texture_rect(Art.strokes[2],Rect2(r.get_center().x-w*.5,r.position.y+81.,w,21.),false,Color(1,1,1,.67))

static func paper(n,r,illustrated=true,live=false):
	var full=r.size.y>=460
	if live and illustrated:
		# Let the room or world map show through the ink. Keep enough contrast
		# for text even on snow, without painting a second horizon over it.
		wash(n,r,Color("081c24ac"),Color("06151edd"),false)
	else:
		n.draw_rect(r,Color("091c24fa"))
	if illustrated and not live:
		hills(n,r,.53 if full else .34)
		wash(n,r,Color("0a202b50"),Color("07151ee4"))
		wash(n,r,Color("0d242d29"),Color("0619229e"),false)
	if full:
		outline(n,r.grow(-6),Color("edca8a2b"),1.)
	edge(n,r,26. if full else (19. if illustrated else 12.))

static func seal(n,p,word,fs=20):
	var r=Rect2(p,Vector2(fs*1.48,fs*word.length()+fs*.52))
	n.draw_set_transform(p,-.043)
	r.position=Vector2.ZERO
	n.draw_rect(r,VERMILION)
	outline(n,r.grow(-2.3),Color("f6dfaba9"),1.)
	for j in word.length():
		n.draw_string(Art.display,Vector2(0,fs*(1.09+j)),word[j],1,r.size.x,fs,PAPER)
	n.draw_set_transform(Vector2.ZERO)

static func gauge(n,r,fraction,color):
	var length=r.size.x*clampf(fraction,0.,1.)
	n.draw_rect(r.grow(1.5),Color("06141a"))
	n.draw_rect(r,Color("36505a"))
	if length>0.:
		var ink=Rect2(r.position,Vector2(length,r.size.y))
		wash(n,ink,color.darkened(.33),color)
		n.draw_rect(Rect2(r.position,Vector2(length,1.6)),Color(PAPER,.58))
		n.draw_line(ink.end,ink.end-Vector2(0,r.size.y),PAPER,1.3)
	diamond(n,Vector2(r.position.x-4,r.get_center().y),3.,color)

static func mark(n,r,accent=GOLD):
	wash(n,r,Color("27675fb5"),Color("29696421"))
	rule(n,r.position.x+2.,r.end.y-1.,r.size.x-4)
	diamond(n,Vector2(r.position.x+9.,r.get_center().y),4.2,accent)

static func action(n,r,kind,active=false,pressed=false):
	var area=r.grow(-4 if not pressed else -7)
	if kind==2:
		n.draw_texture_rect(Art.strokes[0],area,false,Color("fff4da") if pressed else Color.WHITE)
	elif kind==1:
		band(n,area,Color.WHITE if active else Color("c5dfdcec"))
	if active:
		for side in [-1.,1.]:
			diamond(n,area.get_center()+Vector2(side*(area.size.x*.5-12),0),4.,INK if kind==2 else GOLD)
	if pressed:band(n,area,Color("473c4a69"))


## 界面排版区（dim = 调用方的整幅尺寸）。jhz 2026-12-17 定满屏展示；2026-12-19 补：竖屏顶部按钮避开灵动岛 / 刘海 / 挖孔。
## 所以只让出竖屏的顶部系统安全边距，左右、底部和横屏仍到边；画面与底色照旧铺满整屏（各界面的底色按整幅画，不按此区）
static func safe_area(dim):
	var top=top_inset(dim)
	return Rect2(0,top,dim.x,dim.y-top)

## 竖屏顶部被系统占去的高度（换算到 dim 的坐标）；电脑、横屏、没有遮挡的屏为 0
## 12-21：安卓沉浸模式下引擎给的安全区只算挖孔（GodotIO.getDisplaySafeArea 只取 displayCutout），有的机型还是 0；
## 再取系统报的挖孔/刘海矩形，顶栏放到顶部那块挖孔下沿以下（状态栏图标与挖孔同一行，一起让开）。不靠固定像素。
static func top_inset(dim):
	if not OS.has_feature("mobile") or dim.y<=dim.x:return 0.
	var screen=Vector2(DisplayServer.screen_get_size())
	if screen.y<=0:return 0.
	var top=0.
	var rect=DisplayServer.get_display_safe_area()
	if rect.has_area():top=rect.position.y
	for c in DisplayServer.get_display_cutouts():
		if c.position.y<screen.y*.1:top=maxf(top,c.end.y+screen.y*.008)   ## 只认贴着顶边的那块，下沿再留一点
	top=maxf(top,android_status_bar())
	var px=clampf(top*dim.y/screen.y,0.,dim.y*.12)
	if px!=_logged:   ## 诊断：顶部让出多少、依据是什么（写进日志，真机反馈时可查）
		_logged=px
		print("kys_safe 竖屏顶部让出 %.0f（安全区 %s 挖孔 %s 状态栏 %.0f 屏幕 %s）"%[px,rect,DisplayServer.get_display_cutouts(),_status_bar,screen])
	return px
static var _logged:=-1.

## 安卓状态栏高度（像素，系统资源 status_bar_height）：有的机型沉浸模式下状态栏照样浮在画面上、挖孔却不报（12-21 玩家截图：时间、信号、电量压在顶栏上）。
## 经引擎的 AndroidRuntime 插件读，读一次记住；读不到为 0
static var _status_bar:=-1.
static func android_status_bar()->float:
	if _status_bar>=0.:return _status_bar
	_status_bar=0.
	if OS.get_name()=="Android" and Engine.has_singleton("AndroidRuntime"):
		var activity=Engine.get_singleton("AndroidRuntime").getActivity()
		if activity:
			var res=activity.getResources()
			var id=res.getIdentifier("status_bar_height","dimen","android")
			if id>0:_status_bar=float(res.getDimensionPixelSize(id))
	return _status_bar

static func style(bg,stroke=Color.TRANSPARENT,px=0,margin=0):
	var s=StyleBoxFlat.new()
	s.bg_color=bg
	s.border_color=stroke
	s.set_border_width_all(px)
	s.set_content_margin_all(margin)
	return s

static func button(b,fs=24):
	b.add_theme_font_override("font",Art.display)
	b.add_theme_font_size_override("font_size",fs)
	for state in ["normal","hover","pressed","hover_pressed","focus","disabled"]:
		var chosen=state in ["pressed","hover_pressed"]
		var active=state in ["hover","focus"]
		var bg=Color("1e514e") if chosen else (Color("235353bd") if active else Color("102c348c"))
		b.add_theme_stylebox_override(state,style(bg,GOLD if active else HAIR,1,4))
		b.add_theme_color_override("font_color" if state=="normal" else "font_"+state+"_color",GOLD if active or chosen else PAPER)
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
