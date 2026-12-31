extends RefCounted
## Shared speaking surface for scene dialogue, history, handover and the
## stand-alone sheet. It only reads the line and never advances a scene.
const Acting=preload("res://play/story/performance.gd")

# Map body and portrait have different identities: occupants can share a chair.
# The stable guest key survives a seat change and stays on each history line.
const GUEST_ROOT="res://play/guren/"
const GUEST_CAP=12
static var guests={}
static var guest_index=null

static func guest_face(key:String, model:String):
	var id=key if not key.is_empty() else model
	if guests.has(id):
		var hit=guests[id]
		guests.erase(id)
		guests[id]=hit
		return hit
	var image=Image.new()
	var ok=false
	if key.is_valid_int():
		if guest_index==null:
			guest_index={}
			if FileAccess.file_exists(GUEST_ROOT+"guests.json"):
				var index=JSON.parse_string(FileAccess.get_file_as_string(GUEST_ROOT+"guests.json"))
				if index is Dictionary:guest_index=index
		if guest_index.has(key):
			var data=Acting.Art._read_portrait(GUEST_ROOT+"guests.bin",guest_index[key])
			ok=not data.is_empty() and image.load_webp_from_buffer(data)==OK
	if not ok:
		# The guide, old replay lines, and still unpainted future guests.
		if model not in ["PandaGuide","PandaSeated","DongRider"]:return null
		var raw=FileAccess.get_file_as_bytes(GUEST_ROOT+model+".bin")
		if preload("res://combat/frame_codec.gd").decode(image,raw)!=OK:return null
	if guests.size()>=GUEST_CAP:guests.erase(guests.keys()[0])
	var portrait=Acting.Art.texture(image)
	guests[id]=portrait
	return portrait

static func picture(entry,pack):
	if entry.has("guest"):
		return guest_face(entry.get("guest_key",""),entry.guest)
	if entry.get("head",-1)<0:return null
	var pose=Acting.portrait(entry.get("pose",""))
	return pose if pose else Acting.Art.face(entry.head,pack,entry.get("role",-1))   ## role：game.face_role 覆盖表给的独立头像人物号

static func listener(u,pic,at,size):
	# Fade the portrait itself. A rectangular wash would darken the scenery
	# outside the shoulders and leave a visible seam when the roles swap.
	var dims=pic.get_size()
	dims*=size/maxf(dims.x,dims.y)
	at+=(Vector2.ONE*size-dims)*.5
	var dim=Color(.61,.69,.72)
	for row in [[0.,.78,1.,1.],[.78,1.,1.,0.]]:
		var uv=PackedVector2Array([Vector2(0,row[0]),Vector2(1,row[0]),Vector2(1,row[1]),Vector2(0,row[1])])
		var corners=PackedVector2Array()
		for p in uv:corners.append(at+dims*p)
		var a=Color(dim,row[2])
		var b=Color(dim,row[3])
		u.draw_primitive(corners,PackedColorArray([a,a,b,b]),uv,pic)

# Grade only the live set, beneath both portraits and the text. A scripted
# pan uses the same grade before the speakers appear.
static func light_set(u,light):
	if not light or not u.game.view or u.game.view.has_method("project_cell"):return
	var canvas=Rect2(-u.position/u.scale,u.get_viewport_rect().size/u.scale)
	var night=light=="night"
	var grade=Color("6687bc") if night else Color("ffb688")
	u.draw_texture_rect(u.game.view.lens_vp.get_texture(),canvas,false,grade)
	if night:u.Binding.wash(u,canvas,Color("06123954"),Color("080c245c"),false)
	else:u.Binding.wash(u,canvas,Color("cf552214"),Color("291d499e"),false)

static func paint(u,entry,leaf,large,place,review=""):
	var pack=u.game.pack
	var head=entry.get("head",-1)
	var pic=picture(entry,pack)
	var other=picture(entry.get("partner",{}),pack)
	var duet=pic!=null and other!=null
	var actor=Acting.physical(pack,head) if pic and head>=0 else -1
	var hero=actor in [0,1000] or (pack=="dragon" and head in [244,245,246,247,248])
	var right=entry.get("side",int(not hero))==1
	var w=u.W
	var h=u.H
	var tall=u.tall
	# Pagination and actions belong to the viewport, regardless of the
	# speaker, text width, font size or number of portraits.
	var footer_y=h-90.
	var fs=(29 if tall else 27)+(4 if large else 0)
	var count=5 if tall else 3
	var y=h-((235 if tall else 174)+count*(fs+9))
	var size=minf(w*.56,h*.37) if tall else minf(w*.38,h*.69)
	if entry.has("guest") or entry.get("guren_hero",false):size=minf(w*.39,h*.28) if tall else minf(w*.312,h*.532)
	if duet:size=minf(w*.46,h*.34) if tall else minf(w*.35,y-40.)
	# Reserve the full text width for signs and receipts. A paired exchange
	# keeps both faces above the name rule so its text column never swaps.
	var tx=49.
	var tw=w-99.
	if not tall:
		if duet or not pic:
			tw=minf(w*.72,1024.)
			tx=(w-tw)*.5
		else:
			if not right:tx=size+42
			tw=w-size-104.
	var lines=[]
	for chunk in entry.get("parts",[entry.text]):
		var text=chunk
		while text.contains("．．．．．．．"):text=text.replace("．．．．．．．","……")
		while text.contains("…………"):text=text.replace("…………","……")
		var split=u.wrap_lines(text,tw,fs)
		# Keep the opening thought together. Move its final question
		# intact when the normal wrap would strand a word on page two.
		if entry.get("waking",false) and not tall and split.size()==4:
			count=4
			y-=fs+9
			var cut=text.rfind("．")+1
			if cut>0 and split.back().length()<7:
				var question=text.substr(cut)
				var lead=u.wrap_lines(text.left(cut),tw,fs)
				if lead.size()==3 and u.wrap_lines(question,tw,fs).size()==1:
					split=lead+[question]
		for i in range(0,split.size(),count):lines.append(split.slice(i,i+count))
	if not lines:lines.append([])
	leaf=lines.size()-1 if leaf<0 else mini(leaf,lines.size()-1)
	var accent=entry.get("accent",u.CELADON)
	var tone=Color("091b25")
	var canvas=Rect2(-u.position/u.scale,u.get_viewport_rect().size/u.scale)
	var ny=y+(56 if tall else 37)
	# Anchor to the last clear line beside the copy. The lower third of
	# every bust, including the listener, sits within the same ink wash.
	var framed=pack=="dragon" and head==260
	var beside_name=tall and pic!=null and not duet and not framed
	var bottom=footer_y-16.
	if duet:bottom=ny-26.
	elif beside_name:bottom=ny+34.
	elif tall:bottom=y+16.
	var ink_top=y+24.
	if pic and not framed:ink_top=minf(ink_top,bottom-size*.32)
	light_set(u,entry.get("light",""))
	u.Binding.wash(u,Rect2(canvas.position.x,ink_top-154,canvas.size.x,154),Color(tone,0.),Color(tone,.94),false)
	u.draw_rect(Rect2(canvas.position.x,ink_top,canvas.size.x,canvas.end.y-ink_top),Color(tone,.94))
	u.Binding.wash(u,Rect2(canvas.position.x,canvas.position.y,canvas.size.x,130),Color("020e18b2"),Color("020e1800"),false)
	u.draw_rect(Rect2(canvas.position.x,canvas.position.y,canvas.size.x,17-canvas.position.y),Color("051116"))
	var chapter=entry.get("chapter","") if review.is_empty() else review
	var pose=entry.get("pose","")
	if entry.get("turn",false):
		pose="gravity0" if leaf>0 else "release0"
		pic=Acting.portrait(pose)
	if pic:
		var inset=12. if right else 13.
		if tall:inset=18.
		if duet:inset=7.
		var target=Rect2(w-size-inset if right else inset,bottom-size,size,size)
		if duet:
			var at=Vector2(inset if right else w-size-inset,target.position.y)
			listener(u,other,at,size)
		elif not tall and not u.game.still_panels and pose=="gravity0" and leaf>0:
			target.position.y+=minf(13.,size*.025)
		if framed:
			# 小小豬 signs with a 16:10 painting. The shared portrait bank
			# packs it into a square. Show it as a framed print, without
			# the breathing, rim light and shoulder fade used for people.
			u.motion_layer.clear_face()
			var width=size-44.
			var frame=Rect2(target.end-Vector2(width+22.,width*.625+30.),Vector2(width,width*.625))
			u.draw_rect(frame.grow(13),u.INK)
			u.draw_texture_rect(pic,frame,false)
			u.Binding.edge(u,frame.grow(10),16.)
		else:
			u.draw_actor(pic,target,head,true)
			u.motion_layer.emote("loss" if pose=="gravity0" else entry.get("mood",""))
	else:u.motion_layer.clear_face()
	# Keep the caption above the listener when a second portrait is present.
	var cap_x=(w-264.)*.5 if duet and not tall else 0.
	u.Binding.seal(u,Vector2(cap_x+42,39),"傳" if review.is_empty() else "閱",23)
	u.txt(place,cap_x+91,57,28,u.IVORY,186,0,true)
	if chapter and chapter!=place:u.txt(chapter,cap_x+91,91,19,u.GOLD,191,0,true)
	var who=entry.get("who","")
	if who.is_empty():who="江湖"
	var title=Acting.TITLES.get(actor,"少俠" if hero and who!="少俠" else "")
	if title==who:title=""
	# In portrait, use the free end of the name rule. The paragraph below
	# continues to use the full width, independent of the speaker's side.
	var label_w=tw
	if beside_name:label_w=w-size-tx-42.
	var title_w=minf(108.,u.brush.get_string_size(title,0,-1,20).x) if title else 0.
	var suffix=title_w+22. if title else 0.
	var name_w=label_w-suffix
	var length=minf(name_w,u.brush.get_string_size(who,0,-1,39).x)
	var label_x=tx+tw-length-suffix if beside_name and not right else tx
	u.txt(who,label_x,ny,39,u.GOLD,name_w,0,true)
	if title:u.txt(title,label_x+length+22,ny+4,20,accent,title_w)
	u.Binding.rule(u,tx,ny+35,tw,true)
	for j in lines[leaf].size():
		var row=lines[leaf][j]
		var highlight=entry.get("highlight",false) or "俠之大者" in row or "這書你就拿去吧" in row
		u.txt(row,tx,ny+68+(fs+9)*j,fs,u.GOLD if highlight else u.IVORY,tw)
	if lines.size()>1:u.txt("%d / %d"%[leaf+1,lines.size()],49,footer_y+36,20,u.MUTE,95)
	return {"page":leaf,"pages":lines.size(),"end":w-50.,"y":footer_y}
