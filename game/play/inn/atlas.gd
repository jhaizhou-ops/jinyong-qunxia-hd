extends "res://play/inn/surface.gd"

var points=[]
var location=-1
var map_box=Rect2()
var zoom=1.
var center_uv=Vector2(.5,.5)
var listing=0
var show_list=false
var marks=[]
var geography={}
func terrain(id):
	if geography.has(id):return geography[id]
	var sc=s.Rscene[id]
	var snow=0
	var peaks=0
	var woods=0
	var water=0
	var desert=0
	var dry=0
	for x in range(maxi(0,sc.MainEntranceX1-14),mini(480,sc.MainEntranceX1+15)):
		for y in range(maxi(0,sc.MainEntranceY1-14),mini(480,sc.MainEntranceY1+15)):
			var tile=KysMap.Earth[x*480+y]
			var obj=KysMap.Building[x*480+y]
			if tile>=786 and tile<=1014:snow+=1
			if obj>=2388 and obj<=2428:peaks+=1
			if obj>=2000 and obj<=2326:woods+=1
			if tile in [62,242,244,300,302]:desert+=1
			if tile==64:dry+=1
			if (tile>=358 and tile<=362) or (tile>=506 and tile<=670) or (tile>=1016 and tile<=1022):water+=1
	var tags=[]
	if snow>64:tags.append("雪原")
	if desert>40 or (desert>20 and dry>380):tags.append("沙海")
	if peaks>0:tags.append("山嶺")
	if woods>5:tags.append("林地")
	if water>45:tags.append("近水")
	if not tags:tags.append("平野")
	geography[id]=" · ".join(tags)
	return geography[id]
const LANDMARKS=[40,0,15,11,33,43,28,29,55,75,74,72,78,61,60,70,49,64,68,35]

static var chart_pack=""
# Keep the shared chart for normal travel. A visible chart and the road's
# paper transition still need it even if the world cache is being retired.
static func trim_chart(active_ui) -> void:
	if is_instance_valid(active_ui) and (active_ui.world or active_ui.page=="map"):
		return
	atlas=null
	chart_pack=""

func _prepare_chart() -> void:
	if chart_pack!=game.pack:
		atlas=null
		chart_pack=game.pack
	# A fallback decoded before the bank was ready must yield to its copy.
	if game.get("v2_world"):
		var resident=game.v2_world.chart(game.pack=="dragon")
		if resident:atlas=resident
	if not atlas:
		var im=Image.new()
		if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://play/travel/dragon/atlas.bin" if game.pack=="dragon" else "res://play/inn/atlas.bin"))==OK:
			atlas=Art.texture(im)

func prepare_map():
	_prepare_chart()
	points.clear()
	for id in s.Rscene.size():
		var sc=s.Rscene[id]
		if sc.MainEntranceX1>0 and core.map.CheckCanEnter(id):points.append(id)
	if world or not place in points:
		var nearest=INF
		for id in points:
			var d=uv(id).distance_to(uv(-1))
			if d<nearest:
				location=id
				nearest=d
		if game.inn_pin in points:location=game.inn_pin
	elif not location in points:location=place
	listing=maxi(0,points.find(location)/5)
	show_list=false
	preload("res://play/quest/ui.gd").map_prepared(self)

func uv(id):
	var x=s.Mx if id<0 else s.Rscene[id].MainEntranceX1
	var y=s.My if id<0 else s.Rscene[id].MainEntranceY1
	return Vector2(479.5-x,y+.5)/480.

func map_xy(coord):
	return map_box.get_center()+(coord-center_uv)*map_box.size*zoom

func pan(delta):
	var limit=Vector2.ONE*(.5/zoom)
	center_uv=(center_uv-delta/map_box.size/zoom).clamp(limit,Vector2.ONE-limit)

func magnify(p,ratio):
	var old=zoom
	zoom=clampf(zoom*ratio,1,6)
	center_uv+=(p-map_box.get_center())/map_box.size*(1./old-1./zoom)
	pan(Vector2.ZERO)

func select_point(id,recenter=false):
	cue("focus")
	location=id
	listing=maxi(0,points.find(id)/5)
	if recenter:
		center_uv=uv(id)
		pan(Vector2.ZERO)
		show_list=false

func map_tap(p):
	var found=[]
	for id in points:
		var d=map_xy(uv(id)).distance_to(p)
		if d<(32 if touch else 18):found.append([d,id])
	found.sort_custom(func(a,b):return a[0]<b[0])
	if found.is_empty():return
	if found.size()>1 and found[1][0]-found[0][0]<9 and zoom<4.:
		magnify(p,2.)
		tip("已放大相鄰地點，點選地名")
	else:
		select_point(found[0][1])

func map_action(id):
	if id.begins_with("site"):
		select_point(int(id.substr(4)),true)
		return
	match id:
		"plus":
			var point=map_xy(uv(location))
			magnify(map_box.get_center(),1.55)
			if map_box.has_point(point):
				center_uv=uv(location)
				pan(Vector2.ZERO)
		"minus":magnify(map_box.get_center(),.65)
		"fit":
			zoom=1.
			pan(Vector2.ZERO)
		"catalog":show_list=not show_list
		"quest":preload("res://play/quest/ui.gd").toggle(self)
		"prev","next":
			if points.size()>5:cue("page")
			listing=posmod(listing+(1 if id=="next" else -1),ceili(points.size()/5.))
		"pin":
			game.inn_pin=-1 if game.inn_pin==location else location
			tip("已撤下標記" if game.inn_pin<0 else "已標記　"+names.scene[location])
		"visit":
			if world:depart(location)

func depart(_site):
	pass # Implemented by the travelling view.

func route_summary():return ""
func draw_chart_path():pass

func atlas_bounds():
	var size=minf(W-98,H-541) if tall else minf(H-155,W-548)
	var mx=(W-size)*.5 if tall else (W-470-size)*.5
	var my=130. if tall else (H+88-size)*.5
	return Rect2(mx,my,size,size)

func paint_map():
	if world:
		draw_rect(Rect2(-position/scale,get_viewport_rect().size/scale),INK)
		draw_texture_rect(Art.ink,Rect2(0,-bleed(),W,H+bleed()),false)
	header("江湖輿圖","天下行旅" if world else "身在  ·  "+place_name,"行旅" if world else "返回")
	
	map_box=atlas_bounds()
	var size=map_box.size.x
	var my=map_box.position.y
	Binding.edge(self,map_box.grow(6),22.)
	draw_texture_rect_region(atlas,map_box,Rect2((center_uv-Vector2.ONE*(.5/zoom))*atlas.get_size(),atlas.get_size()/zoom))
	if world:draw_chart_path()
	marks.clear()
	var labels=[]
	var reserved=[]
	var pins=[40,70,12,93,69,95,103,104,105,76,4,67,75,16,74,60,33,80,97,98] if game.pack=="dragon" else LANDMARKS
	var quest=preload("res://play/quest/ui.gd").paint_map_mark(self)
	for id in [location,quest,game.inn_pin,place]+pins:
		if not id in points or id in marks:continue
		marks.append(id)
		var pos=map_xy(uv(id))
		if not map_box.grow(-5).has_point(pos):continue
		var selected=id==location
		var marked=id==game.inn_pin
		var color=GOLD if selected else (RED if marked else IVORY)
		Binding.disc(self,pos,6 if selected or marked else 4.5,INK)
		Binding.disc(self,pos,4 if selected or marked else 2.5,color)
		if selected or marked:
			Binding.arc(self,pos,10,0,TAU,32,INK,4)
			Binding.arc(self,pos,10,0,TAU,32,color,2)
		if not selected and not marked:
			if zoom<1.7 and (not id in pins or labels.size()>=10):continue
			if zoom>=1.7 and labels.size()>=int(10+zoom*2):continue
		var title=names.scene[id]
		var fs=23 if selected else 19
		var w=fs*title.length()+18
		for offset in [Vector2(14,-17),Vector2(-w-14,-17),Vector2(-w*.5,15),Vector2(-w*.5,-48)]:
			var r=Rect2(pos+offset,Vector2(w,34))
			if not map_box.encloses(r) or reserved.any(func(prev):return prev.intersects(r.grow(6))):continue
			labels.append([id,r,title,fs,color])
			reserved.append(r)
			break
	var here=map_xy(uv(-1 if world or not place in points else place))
	if map_box.grow(-5).has_point(here):
		Binding.disc(self,here,7,IVORY)
		Binding.disc(self,here,5,Color("bb4433"))
	for l in labels:
		var r=l[1]
		Binding.tag(self,r,l[0]==location)
		mid(l[2],r.position.x,r.get_center().y,r.size.x,l[3],l[4],true)
		hits["site"+str(l[0])]=r
	var sx=50. if tall else W-475.
	var sw=W-100 if tall else 420.
	var sy=my+size+19 if tall else 128.
	var bottom=H-118
	var controls=sy if tall else bottom-98
	var guide_on=preload("res://play/quest/ui.gd").on()
	for i in 5:
		btn(["minus","plus","fit","catalog","quest"][i],["－","＋","全圖","收起" if show_list else "地名","指引"][i],sx+i*sw/5,controls,sw/5,74,1 if i==3 or (i==4 and guide_on) else 0,30 if i<2 else 23)
	var sc=s.Rscene[location]
	var top=sy+101 if tall else sy+34
	txt(names.scene[location],sx,top+15,34,GOLD,sw-168)
	side("%03d · %03d"%[sc.MainEntranceX1,sc.MainEntranceY1],sx,top+16,sw,23,IVORY)
	line(sx,top+62,sw)
	var pinned=game.inn_pin==location
	var pintext="未標記" if game.inn_pin<0 else names.scene[game.inn_pin]
	if not tall:
		Binding.disc(self,Vector2(sx+9,top+103),6,Color("cd5749"))
		txt("所在",sx+28,top+103,22,MUTE)
		Binding.arc(self,Vector2(sx+162,top+103),9,0,TAU,32,GOLD,2.)
		txt("選中",sx+182,top+103,22,MUTE)
		txt("行旅標記　　"+pintext,sx,top+153,24,CELADON,sw)
		txt("地貌　　"+terrain(location),sx,top+202,22,GOLD,sw)
		if not preload("res://play/quest/ui.gd").paint_map_note(self,sx,top+252,sw,false):
			txt("雙指縮放，拖動看圖" if touch else "滾輪縮放，拖動看圖",sx,top+252,22,MUTE,sw)
			txt(route_summary() if world else "離開場景後可循路前往",sx,top+288,22,MUTE,sw)
	else:
		txt("朱點　所在　　　　行旅標記　"+pintext,sx,top+100,24,MUTE,sw)
		if not preload("res://play/quest/ui.gd").paint_map_note(self,sx,top+148,sw,true):
			txt(("地貌　"+terrain(location))+("　　"+route_summary() if world else ""),sx,top+148,23,GOLD,sw)
	btn("pin","撤下標記" if pinned else "標記此地",sx,bottom,sw*.5,82,1 if world else 2)
	if world:btn("visit","進入" if route_summary()=="已在入口" else "前往",sx+sw*.52,bottom,sw*.48,82,2)
	elif s.Rscene[place].ExitX[0]>=0:btn("walkOut","走出客棧" if game.pack=="original" and place==40 else "前往出口",sx+sw*.52,bottom,sw*.48,82,1)
	if show_list:
		var r=Rect2(map_box.get_center()-Vector2(227,258),Vector2(454,516))
		panel(r)
		hits.clear()
		for i in 5:
			var j=listing*5+i
			if j>=points.size():break
			var a=points[j]
			var site=s.Rscene[a]
			var ry=r.position.y+15+i*76
			if a==location:Binding.mark(self,Rect2(r.position.x+15,ry,421,75))
			else:line(r.position.x+30,ry+74,390)
			txt(names.scene[a],r.position.x+34,ry+37,26,GOLD if a==location else IVORY)
			side("%03d · %03d"%[site.MainEntranceX1,site.MainEntranceY1],r.position.x,ry+37,400,20)
			target("site"+str(a),Rect2(r.position.x+16,ry,408,76))
		btn("prev","上頁",r.position.x+12,r.end.y-93,120,78,0)
		btn("catalog","%d / %d"%[listing+1,ceili(points.size()/5.)],r.position.x+148,r.end.y-93,142,78)
		btn("next","下頁",r.end.x-134,r.end.y-93,120,78,0)
