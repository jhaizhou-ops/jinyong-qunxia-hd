extends Node2D

const Dialogue=preload("res://play/folio/dialogue.gd")
const Binding=preload("res://play/folio/binding.gd")
const Art=preload("res://play/battle_art.gd")
const Journal=preload("res://play/inn/journal.gd")
const SaveFolder=preload("res://play/save_folder.gd")
const GOLD=Binding.GOLD
const IVORY=Binding.PAPER
const CELADON=Binding.JADE
const MUTE=Binding.MIST
const INK=Binding.INK
const RED=Color("ffac8c")
const LINE=Binding.HAIR
const WASH=Color("081922ee")
static var brush
static var atlas
var game
var s
var core
var names
var v
var world=false
var place=-1
var place_name=""
var classic=false
var touch=false
var tall=false
var W=1280.
var H=720.
var page="hud"
# Only explicit destinations own an automatic route. Walker replaces its trail
# on cancellation or manual retargeting, even for another trip to the same cell.
var navigation_path=[]
var exit_target=null
var waiting_at_door=false
const TRAVEL_PAGES=["hud","party","details","bag","map","treat","menu","inspect"]
var hits={}
var focus=""
var hover=""
var armed=""
var held=""
var note=""
var note_pic=null   ## 提示条左侧配图（获得物品时放物品高清图），没有就只显示文字
var note_time=0.
var note_items=[]   ## 一次剧情连得多件物品时逐行列出（[文字, 配图]）；只有一件时沿用单行样式
var message_large=false
var returning_pic=null
var return_clock=0.
var return_rect=Rect2()
var motion_layer=preload("res://play/folio/motion.gd").new()
var inset=Vector2.ZERO

static func resolution(size):
	return Vector2i((size*clampf(1560./maxf(size.x,size.y),.4,1.35)).round())

func bind(owner_game):
	game=owner_game
	core=game.core
	s=core.save
	names=game.names
	v=game.view
	world=v==null
	place=-1 if world else game.view_scene
	place_name="江湖行旅" if world else names.scene[place]
	classic=not world and v.has_method("project_cell")
	touch=game.inn_touch
	message_large=game.large_dialogue
	if world: page="map"
	prepare_style()

func draw_actor(pic,box,id,talking_now=false):
	motion_layer.show_face(pic,box,id,talking_now)

func prepare_style():
	if not motion_layer.get_parent():add_child(motion_layer)
	Art.prepare()
	brush=Art.display
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS

func layout():
	returning_pic=null
	var size=get_viewport_rect().size
	var safe=Binding.safe_area(size)
	inset=safe.position
	var area=safe.size
	tall=area.y>area.x
	var factor=minf(area.x/(720. if tall else 1216.),area.y/(1120. if tall else 704.))
	scale=Vector2.ONE*maxf(.01,factor)
	position=inset
	W=area.x/scale.x
	H=area.y/scale.y
	hits.clear()
	clear_press()

func clear_press():
	armed=""
	held=""
	hover=""

func navigating():
	return waiting_at_door or (not navigation_path.is_empty() and is_same(navigation_path,v.walker.trail))

func start_navigation(dest,leaving=false):
	v.focus=null
	v._held.clear()
	v.walker.axes=Vector2i.ZERO
	v.walker.go(dest.x,dest.y)
	navigation_path=v.walker.trail
	exit_target=dest if leaving else null
	waiting_at_door=false

func stop_navigation():
	if navigating():note_time=0.
	v.walker.cancel()
	navigation_path=[]
	exit_target=null
	waiting_at_door=false

func go(to):
	returning_pic=null
	if v:
		## 回到 hud 不打断玩家点人物发起的走路（walker.goal）：剧情收尾切回 hud 曾把它连同自动调查一起取消
		var click_walk=to=="hud" and v.walker and v.walker.goal!=null and not navigating()
		if (not navigating() or not to in TRAVEL_PAGES) and not click_walk:
			stop_navigation()
		elif to=="hud" and waiting_at_door:
			start_navigation(exit_target,true)
		v.walker.axes=Vector2i.ZERO
		v._held.clear()
	## 物品提示跨对白保留、显示完为止：剧情给完东西常紧接一句对白或选择，这里一清就一帧都看不到（苍龙 33 处，如救段誉给鹤蛇八打）
	if page!=to and (note_items.is_empty() or to not in ["hud","road","talk","offer","question"]):note_time=0.
	if to not in ["talk","offer","review","party","treat","details","hud","road"]:motion_layer.clear_face()
	if to in ["hud","road","external"]:
		motion_layer.stop_turn()
	else:
		motion_layer.enter(to,game.still_panels)
	page=to
	hits.clear()
	focus=""
	clear_press()
	queue_redraw()

func cue(which="set"):
	game.ensemble.cue(which)

func tip(text,pic=null):
	note=text
	note_pic=pic
	note_time=2.1
	note_items=[]

## 获得/失去物品的提示：上一条物品提示还在屏上（宝箱连给几件）就追加一行，不覆盖
func tip_item(text,pic=null):
	if note_time<=0 or note_items.is_empty():
		tip(text,pic)
		note_items=[[text,pic]]
		return
	note_items.append([text,pic])
	note="　".join(note_items.map(func(x):return x[0]))
	note_time=2.1+.5*(note_items.size()-1)

func txt(text,x,y,fs=24,c=IVORY,w=-1.,align=HORIZONTAL_ALIGNMENT_LEFT,outline=false):
	text=str(text)
	if w>0:
		var length=brush.get_string_size(text,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x
		if length>w: fs=maxi(14,floori(fs*w/length))
	var pos=Vector2(x,y+fs*.34).round()
	if outline: draw_string_outline(brush,pos,text,align,w,fs,6,Color("081920de"))
	draw_string(brush,pos,text,align,w,fs,c)

func mid(t,x,y,w,fs=24,col=IVORY,edge=false):
	txt(t,x,y,fs,col,w,HORIZONTAL_ALIGNMENT_CENTER,edge)

func side(t,x,y,w,fs=22,col=MUTE):
	txt(t,x,y,fs,col,w,HORIZONTAL_ALIGNMENT_RIGHT)

func bar(x,y,w,ratio,col=CELADON):
	Binding.gauge(self,Rect2(x,y-3,w,7),ratio,col)

func line(x,y,w):
	Binding.rule(self,x,y,w)

func art(pic,r,alpha=1.0):
	if not pic:return
	var a=pic.get_size()
	var sz=a*minf(r.size.x/a.x,r.size.y/a.y)
	draw_texture_rect(pic,Rect2(r.get_center()-sz*.5,sz),false,Color(1,1,1,alpha))

func panel(r,ink=true):
	Binding.paper(self,r,ink,v!=null or world or page=="ask")

# Draw an inset from the same live render target. No readback or frame cache
# that can survive a room change. On the road keep the map visible underneath.
func scene_inset(r,opacity):
	if v and not classic:
		var picture=v.lens_vp.get_texture()
		var dims=picture.get_size()
		var crop=r.size/maxf(r.size.x/dims.x,r.size.y/dims.y)
		draw_texture_rect_region(picture,r,Rect2((dims-crop)*.5,crop),Color(1,1,1,opacity))

func shade():
	draw_rect(Rect2(-position/scale-Vector2.ONE, get_viewport_rect().size/scale+Vector2(2,2)),Color("03101893"))

## 竖屏让出的顶部系统安全边距（界面坐标）：内容从其下排起，铺底的纸面向上补满到屏顶
func bleed():
	return position.y/scale.y

func header(title,sub="",back="返回"):
	shade()
	panel(Rect2(20,16-bleed(),W-40,H-32+bleed()))
	Binding.seal(self,Vector2(49,43),"江湖",19)
	var receipt=tall and page=="bag" and note_time>0
	if receipt:
		txt(note,91,68,24,CELADON,W-452)
	else:txt(title,92,67,38,IVORY)
	var inspectable=page in ["bag","shop"]
	if (tall and (note_time>0 or inspectable and (navigating() or (world and get("itinerary"))))) or page=="inspect" and tall and navigating():sub=""
	var end_x=W-(351 if navigating() else 199)
	var sub_x=109+title.length()*39
	if end_x-sub_x>82:txt(sub,sub_x,70,22,CELADON,end_x-sub_x)
	btn("back",back, W-185,27,143,78,0)
	Binding.rule(self,47,109,W-94,true)

func target(id,r,highlight=null):
	hits[id]=r
	if page in ["hud","road"]:
		if focus==id or hover==id or held==id:
			var area=r if highlight==null else highlight
			Binding.band(self,area.grow(-4),Color("fff4c658" if held==id else "fff4c62c"),true)
		return
	if focus==id or hover==id:
		draw_rect(r.grow(-3),Color("ffe3a314"))
		draw_rect(r.grow(-3),GOLD,false,2.)
	if held==id:draw_rect(r.grow(-3),Color("ffe3a326"))

func btn(id,label,x,y,w,h=72,kind=1,fs=26):
	var r=Rect2(x,y,w,h)
	var hot=focus==id or hover==id
	Binding.action(self,r,kind,hot,held==id)
	var dx=0.
	if id in ["back","backMap","prev","next"] or label in ["‹","›"]:
		var a=1 if id=="next" or label=="›" else -1
		var center=Vector2(x+w*.5 if label in ["‹","›"] else x+23,y+h*.5)
		draw_polyline([center+Vector2(-a*6,-9),center+Vector2(a*3,0),center+Vector2(-a*6,9)],GOLD,2.3,true)
		dx=14
		if label in ["‹","›"]:label=""
	mid(label,x+10+dx,y+h*.5,w-20-dx,fs,INK if kind==2 else (GOLD if kind==0 else IVORY))
	hits[id]=r

func next_focus(key,reverse=false):
	if hits.is_empty():return
	var all=hits.keys()
	if not hits.has(focus) or key==KEY_TAB:
		focus=all[posmod(all.find(focus)+(-1 if reverse else 1),all.size())] if hits.has(focus) else all[-1 if reverse else 0]
		return
	var direction={KEY_RIGHT:Vector2.RIGHT,KEY_LEFT:Vector2.LEFT,KEY_DOWN:Vector2.DOWN,KEY_UP:Vector2.UP}[key]
	var start=hits[focus].get_center()
	var best=INF
	var dest=focus
	for other in hits:
		var delta=hits[other].get_center()-start
		var distance=delta.dot(direction)
		if distance<=1:continue
		var score=distance+absf(delta.cross(direction))*2.7
		if score<best:
			best=score
			dest=other
	focus=dest

func at(p):
	var keys=hits.keys()
	keys.reverse()
	for id in keys:
		if hits[id].has_point(p):return id
	return ""

## 标点避头：这些收尾标点不放行首，超宽时挂在上一行行尾（略出行宽，不重排前文）
const NO_LINE_START="，。．、！？：；）」』》〉”’…—·,.!?;:)"
func wrap_lines(text,width,fs):
	var result=[]
	var row=""
	for ch in text.replace("*","\n"):
		if ch=="\n" or (row!="" and not NO_LINE_START.contains(ch) and brush.get_string_size(row+ch,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width):
			result.append(row)
			row=""
		if ch!="\n":row+=ch
	result.append(row)
	return result

func toast():
	if note_time<=0 or (tall and page=="bag"):return
	if note_items.size()>1:return toast_items()
	var pic_w=96. if note_pic else 0.
	var width=minf(W-48,brush.get_string_size(note,HORIZONTAL_ALIGNMENT_LEFT,-1,25).x+72+pic_w)
	var y=143 if page in ["hud","road"] else 68
	if tall and page not in ["hud","road"]:
		width=minf(width,W-389.)
	var hgt=62.+(48. if note_pic else 0.)
	var r=Rect2((W-width)/2+(26 if tall and page not in ["hud","road"] else 0),y-31,width,hgt)
	Binding.tag(self,r)
	if note_pic:art(note_pic,Rect2(r.position.x+12,r.position.y+8,pic_w-8,hgt-16))
	mid(note,r.position.x+12+pic_w,r.get_center().y,width-24-pic_w,25,IVORY,true)

## 多件物品：每件一行（小图 + 文字），最多 6 行，其余并成「等 N 件」
func toast_items():
	var rows=note_items.slice(0,6)
	var more=note_items.size()-rows.size()
	var row_h=52.
	var pic_w=56.
	var width=0.
	for x in rows:width=maxf(width,brush.get_string_size(x[0],HORIZONTAL_ALIGNMENT_LEFT,-1,24).x)
	width=minf(W-48,width+72+pic_w)
	var y=143 if page in ["hud","road"] else 68
	if tall and page not in ["hud","road"]:
		width=minf(width,W-389.)
	var hgt=16.+row_h*rows.size()+(34. if more>0 else 0.)
	var r=Rect2((W-width)/2+(26 if tall and page not in ["hud","road"] else 0),y-31,width,hgt)
	Binding.tag(self,r)
	for i in rows.size():
		var top=r.position.y+8+row_h*i
		if rows[i][1]:art(rows[i][1],Rect2(r.position.x+14,top+2,pic_w-12,row_h-4))
		mid(rows[i][0],r.position.x+12+pic_w,top+row_h/2,width-24-pic_w,24,IVORY,true)
	if more>0:mid("等 %d 件" % more,r.position.x,r.end.y-24,width,20,MUTE,true)

# Only compact the keyboard HUD. The shared dialogue font keeps its spacing.
static var bar_font:FontVariation
static var bar_labels_width=[]
static var bar_group_width=[]
const BAR_LABELS=["疾行","輿圖","行囊","同行","選單"]
const BAR_KEYS=["Shift","M","B","C","Esc"]
const BAR_IDS=["dash","map","bag","party","menu"]
const KEY_GAP=8.
const DOT_GAP=18.

## HUD 按键字样：有手柄时换成手柄键（play/pad.gd）
func bar_keys():
	var pad=get_node_or_null("/root/Pad")
	if pad==null or not pad.active:return BAR_KEYS
	return BAR_IDS.map(func(id):return pad.glyph(id))

func travel_bar():
	var first=0 if v else 1
	var count=BAR_IDS.size()-first
	var step=(98. if v else 116.) if tall else (146. if touch else 134.)
	var width=step*count
	var x=W-18.-width
	var height=84. if touch else (82. if tall else 68.)
	var cy=18.+height*.5
	var band=Rect2(x,18,width,height)
	Binding.band(self,band)
	if not touch and not bar_font:
		bar_font=brush.duplicate()
		bar_font.spacing_glyph=-2
		for i in BAR_IDS.size():
			var label=bar_font.get_string_size(BAR_LABELS[i],0,-1,26).x
			bar_labels_width.append(label)
			bar_group_width.append(label+KEY_GAP+brush.get_string_size(BAR_KEYS[i],0,-1,18).x)
	var keys=bar_keys()
	var spans=bar_labels_width if tall else bar_group_width
	if keys!=BAR_KEYS and not tall and not touch:   ## 手柄字样宽度不同：按当下字样重量
		spans=[]
		for i in BAR_IDS.size():spans.append(bar_labels_width[i]+KEY_GAP+brush.get_string_size(keys[i],0,-1,18).x)
	# Measure from the solid ink, not the outermost bristles. Surplus
	# space belongs at the two ends, never between a label and its dot.
	var half_gap=0.
	var margin=0.
	if not touch:
		var space=width
		for i in range(first,BAR_IDS.size()):space-=spans[i]
		var tip=Binding.band_tip(band.size)
		half_gap=minf(DOT_GAP,(space*.5-tip)/(count-1))
		margin=space*.5-half_gap*(count-1)
	for i in range(first,BAR_IDS.size()):
		var id=BAR_IDS[i]
		var on=id=="dash" and game.dash
		var color=GOLD if on else IVORY
		var cell=step
		var highlight=null
		if i>first:Binding.diamond(self,Vector2(x,cy),2.6,Color(GOLD,.6))
		if touch:
			if on:Binding.rule(self,x+step*.24,18+height*.78,step*.52,true)
			mid(BAR_LABELS[i],x+3,cy,step-5,26,color,true)
		else:
			var start=x+(margin if i==first else half_gap)
			var span=spans[i]
			# Keep the full end caps clickable, but centre hover on the text.
			var end=start+span+(margin if i==BAR_IDS.size()-1 else half_gap)
			cell=end-x
			highlight=Rect2(start-half_gap,18,span+2.*half_gap,height)
			var baseline=Vector2(start,cy+26*.34-(10 if tall else 0)).round()
			draw_string_outline(bar_font,baseline,BAR_LABELS[i],0,-1,26,6,Color("081920de"))
			draw_string(bar_font,baseline,BAR_LABELS[i],0,-1,26,color)
			if tall:
				mid(keys[i],start,cy+15,span,16,CELADON,true)
				if on:Binding.diamond(self,Vector2(start-10,cy-10),3.,GOLD)
			else:
				side(keys[i],start,cy+2,span,18,CELADON)
				if on:Binding.rule(self,start+2,cy+18,bar_labels_width[i]-4,true)
		target(id,Rect2(x,18,cell,height),highlight)
		x+=cell
