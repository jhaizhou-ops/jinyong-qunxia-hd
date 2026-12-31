extends "res://play/inn/appraisal.gd"

signal answered(value)
var scene_score=preload("res://play/story/score.gd").new()
var scene_event=-1
var talking={}
var history=[]
var review_from=""
var review_index=-1
var text_page=0
var pages=1
var modal=""
var modal_text=""
var modal_yes=""
var pending_slot=-1
var journal=[]
var entered_count=0
var revealed=false
var auto_read=false
var auto_time=0.
var waiting=false
var choice_yes=""
var choice_no=""
var use_slot=-1
var people=[]
var friends = preload("res://play/guren/fellowship.gd").new()
var hover_event=-1
var locked=-1
var pointer=Vector2(-100,-100)
var hint_age=0.

var labels={}
var party_before=[]

func person_name(id):
	if friends.valid(id):return friends.members[id].person.name
	if game.pack=="original" and place==20 and id>=5 and id<=12 and s.ddata(20,id,2) in [409,410]:return "蜂箱"
	if game.pack=="original" and place==40:
		match id:
			1:return "掌櫃"
			2:return "店小二"
			3:return "令狐沖" if revealed or s.ddata(place,3,2)==243 else "藍衫客"
			6:return "木箱"
			0:return "告示"
		return "酒客"
	return labels.get(id,"調查")

# Rebuild from the live event layer. Events move or become interactable after scripts.
func build_people():
	people.clear()
	labels.clear()
	var anchors={}
	if not classic:
		# 可拾取物不单独起名，统一按默认「調查」（12-21 玩家反馈：以前一律写「木箱」，硝石、草药也叫木箱；jhz 定统一叫調查）
		var path=v.data_dir+"/presence.json"
		if FileAccess.file_exists(path):
			for a in JSON.parse_string(FileAccess.get_file_as_string(path)):
				if a.get("name"):labels[int(a.ev)]=str(a.name).split("（")[0]
		for a in v.npc_ev.values():
			if a.node.visible:labels[a.ev]=a.name
		for a in v._presence_list():
			for node in a.nodes:
				if node.visible:
					anchors[int(a.ev)]=node.position+Vector3.UP*1.08
					break
	for z in 64:
		for x in 64:
			var id=s.sdata(place,3,z,x)
			if id<0 or id>=200 or not enabled(id):continue
			var p=Vector3(x,v.ground(x,z)+.74,z)
			if anchors.has(id):p=anchors[id]
			if game.pack=="original" and place==40 and id==3:p=Vector3(32.5,2.05,18.5)
			people.append({"id":id,"cell":x+64*z,"pos":p})

	friends.bind_people(self)

func enabled(id):
	if id>=0 and id==friends.guard_event:return false
	if id>=friends.FIRST:return friends.valid(id)
	return core.event.scripts.has(s.ddata(place,id,2)) or core.event.scripts.has(s.ddata(place,id,3))

func screen(p):
	var q=v.project_cell(p) if classic else v.cam_main.unproject_position(p)
	return (q*get_viewport_rect().size/Vector2(v.render_size)-inset)/scale

func candidates(pos,far=false):
	var result=[]
	for e in people:
		if not enabled(e.id):continue
		var p=screen(e.pos)
		if not Rect2(5,8,W-10,H-16).has_point(p):continue
		var d=(p-pos)*Vector2(1,.72)
		var radius=clampf(get_viewport_rect().size.x/scale.x/v.S.span*.63,36.,89.)
		var reach=radius+(14 if touch else 0)
		if not far and friends.valid(e.id):
			var guest=friends.members[e.id]
			# Keep the little face tappable, but never capture a tap on the path under it.
			if guest.has("home") and pos.y>=screen(guest.actor.position).y-2:continue
			reach=maxf(31. if touch else 18.,reach*.68)
		if far or d.length()<=reach:
			result.append([d.length(),e.id])
	result.sort_custom(func(a,b):return a[0]<b[0])
	return result.map(func(a):return a[1])

func approach(id):
	if not enabled(id):return
	var w=v.walker
	for e in people:
		if e.id!=id:continue
		v.focus=null
		locked=id
		hover_event=-1
		w.axes=Vector2i.ZERO
		v._held.clear()
		if friends.valid(id):friends.approach(self,id)
		else:w.go(e.cell%64,e.cell/64,e.cell)
		if w.trail.is_empty() and not w.near_cell(e.cell) and not (friends.valid(id) and w.here()==e.cell):
			w.cancel()
			locked=-1
			tip("路被擋住了，換一側試試")
		return

func paint_hud():
	if game.busy:return
	var px=16.
	var py=18.
	var wide=218 if not tall else 188
	var ht=84 if touch else 66
	Binding.band(self,Rect2(px,py,wide,ht))
	Binding.disc(self,Vector2(px+34,py+ht*.5),19.,Color("9f4234d8"))
	mid("客" if "客棧" in place_name else "境",px+16,py+ht*.5,36,24)
	mid(place_name,px+57,py+ht*.5,wide-62,29,GOLD)
	travel_bar()
	var id=locked if locked>=0 else hover_event
	if id<0 and friends.members and not v.walker.hero.run:id=friends.nearest(self)
	if game.pack=="original" and place==40 and id<0 and hint_age<5.5 and enabled(2) and s.ddata(40,2,2)==233:id=2
	for e in people:
		if e.id!=id or not enabled(id):continue
		var point=screen(e.pos)
		if point.y<0 or point.x<8 or point.x>W-8 or point.y>H-10:continue
		var p=Vector2(clampf(point.x,85,W-85),maxf(py+ht+39,point.y-clampf(W/v.S.span*1.18,68,119)))
		var flank=point.y-p.y<60
		if flank:
			p.x+=-148 if p.x>W-250 else 148
			p.y=clampf(point.y,py+ht+38,H-43)
		var r=Rect2(p-Vector2(72,24),Vector2(144,48))
		Binding.tag(self,r)
		mid(person_name(id),r.position.x,p.y,144,24,IVORY,true)
		if flank:
			var dx=signf(point.x-p.x)
			draw_primitive([p+Vector2(dx*72,-7),p+Vector2(dx*72,7),p+Vector2(dx*84,0)],[GOLD],[])
		else:draw_primitive([p+Vector2(-7,25),p+Vector2(7,25),p+Vector2(0,33)],[GOLD],[])
		hits["npc"+str(id)]=r.grow(6)
	if game.pack=="original" and place==40 and v.walker.trail.is_empty() and (v.walker.hero.z>29. or v.walker.hero.x<20.):
		btn("hall","走進大堂",W*.5-107 if touch else W-241,H-161,214,88,1)
	if hint_age<7. and v.walker.trail.is_empty():
		mid("左下滑動行走　右下輕觸確認　雙指調整視角" if touch else preload("res://play/pad.gd").hint("點選人物交談　　空格調查　　Tab 切換目標　　Shift 疾行"),5,H-42,W-10,23,IVORY,true)
	if v.focus!=null or absf(v.az-PI/4.)>.01 or absf(v.width-home_span())>.1:
		btn("reset","復位",26,py+ht+12,135,79,1,23)

## 默认视角对齐原版 DOS：320 像素宽、菱形 36×18 → 320/(36/√2)=12.57 格；scene_view.update_camera 按 16:10 内含适配（横屏保 DOS 竖向、竖屏保 DOS 横向），横竖屏同一个值
const DOS_SPAN=320.*sqrt(2.)/36.
func home_span():
	return DOS_SPAN

func face_event():
	var step=[-64,1,-1,64][core.event.SFace]
	var c=v.walker.here()+step
	if c<0 or c>=4096:return -1
	return s.sdata(place,3,c/64,c%64)

func before_action(face):
	core.event.SFace=face
	scene_event=face_event()
	locked=-1
	entered_count=team().size()
	party_before=Array(s.TeamList)
	var h=v.walker.hero
	var d=[Vector2.UP,Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN][face]
	h.look=[h.x+d.x,h.z+d.y]
	game.last_dir=d
	talking={}
	auto_read=false

func offerable():
	return scene_event>=0 and face_event()==scene_event and core.event.scripts.has(s.ddata(place,scene_event,3))

func buying_wine():
	return game.pack=="original" and place==40 and scene_event==2 and s.ddata(place,2,3)==234

func after_action():
	if not v or not is_inside_tree():return
	if team().size()>entered_count:
		for j in team():
			var id=s.TeamList[j]
			if not id in party_before:
				slot=j
				go("party")
				tip(names.role[id]+"已加入同行")
				return
	if offerable():
		if not talking:
			talking={"who":person_name(scene_event),"head":-1,"text":"可從行囊中選取物品。"}
			pages=1
		go("offer")
		text_page=pages-1
	else:
		go("hud")

func deliver(id):
	if not offerable() or amount(id)<=0:
		tip("請先走到對方身旁")
		go("hud")
		return
	if buying_wine() and amount(174)<10:
		cue("deny")
		tip("銀兩不足，燒刀子需十兩")
		return
	var old=amount(id)
	var back=page
	var serial=game.presentation_count
	go("hud")
	auto_read=false
	await game._run_kernel(func():await core.menu.UseItem(id))
	if not is_inside_tree() or game.inn!=self:return
	if amount(id)==old and game.presentation_count==serial and offerable():
		go(back)
		cue("deny")
		tip("對方沒有收下，物品仍在行囊中")
	else:
		after_action()

func accepts(type):
	return (world or v.interactive) and type in ["talk","shop","ask","notice","item_notice","select_member","confirm","status"]

func respond(q):
	match q.type:
		"shop":
			shop_request=q
			shop_selection=0
			waiting=true
			go("shop")
			return await answered
		"select_member":
			return slot if q.purpose.ends_with("_to") else use_slot
		"status":return null
		"confirm":
			var item=s.Ritem[q.item]
			var body="修煉此書須自宮，無法復原。" if q.purpose=="self_castrate" else "將從"+names.role[q.get("from",item.User)]+"手中轉交「"+item_name(q.item)+"」。"
			return 1 if await question(body,"繼續","取消") else 0
		"ask":
			var options=game.story_route.choice(q.text,amount(174))
			if not options:options=[q.text,"是","暫不"]
			return 0 if await question(options[0],options[1],options[2]) else 1
		"item_notice":
			var n=int(q.count)
			var msg=("獲得  " if n>0 else "失去  ")+item_name(q.item)+"  × "+str(absi(n))
			if n>0 and amount(q.item)==0:
				msg="行囊已滿，未能收下"+item_name(q.item)
			var special=scene_score.reward(self,q)
			if not special:tip_item(msg,item_pic(q.item,true))
			history.append({"who":"行囊","text":msg,"head":-1})
			if history.size()>100:history.pop_front()
			if special:
				scene_score.enqueue(self,q.item)
			await scene_score.after_receipt(self,q)
			return null
		"notice","talk":
			var head=int(q.get("head",-1))
			var body=q.get("text","") if q.type=="talk" else game._notice_text(q)
			var who=game._speaker(head)
			if game.pack=="original" and place==40 and head==35:
				if q.get("talk")==777 or "我令狐沖" in body:revealed=true
				who=person_name(3)
			elif game.pack=="original" and head in [105,106]:who="掌櫃" if head==105 else "店小二"
			elif game.pack=="original" and place==40 and head in [79,90,93]:who="酒客"
			elif (game.pack=="original" and head==200) or who=="":who=labels.get(scene_event,place_name)
			who=game.story_route.speak_as(head,who)
			# 蒼龍的旁白模式不帶人物頭像。沿用原句，僅把明示的說話人移至名牌。
			if game.pack=="dragon" and q.type=="talk" and q.get("style",-1)==2:
				var speaker=str(body).get_slice("：",0)
				who="旁白"
				head=-1
				if speaker in ["嫖客","眾人","明教眾人"] and "：" in body:
					who=speaker
					if speaker=="嫖客":
						who={83:"海沙幫少主",84:"汪幫主"}.get(game.core.event.running_event,speaker)
					body=str(body).trim_prefix(speaker+"：").strip_edges()
			if q.type=="talk":scene_score.begin(self,q)
			else:scene_score.line_id=-1
			var beat=scene_score.plan.cue if q.type=="talk" else []
			if game.pack=="original" and head==200:head=-1
			## 对白头像覆盖（game.FACE_ROLES）按剧本原始头像号查：查到就用 Codex 的独立战斗头像，不再走下面借脸的替换
			var role=game.face_role(head)
			# Keep the script's speaker ID for matching. The borrowed blindfolded
			# Five Poisons portrait doesn't fit either of these other roles.
			if game.pack=="dragon" and head==201 and role<0:
				if who=="村民":head=207
				elif who=="金龍幫眾":head=203
			talking={"head":head,"role":role,"who":who,"text":body,"pose":beat[3] if beat else "","mood":beat[2] if beat else ""}
			if q.type=="talk":scene_score.remember(self,talking)
			history.append(talking)
			if history.size()>100:history.pop_front()
			text_page=0
			auto_time=0.
			waiting=true
			go("talk")
			await answered
			if q.type=="talk":await scene_score.after_dialogue(self,beat)
	return null

func question(body,yes,no):
	auto_read=false
	waiting=true
	modal_text=body
	choice_yes=yes
	choice_no=no
	go("question")
	focus="no"
	return await answered

func answer(value):
	if not waiting:return
	waiting=false
	go("hud")
	answered.emit(value)

func advance_text():
	if not auto_read:cue("page")
	auto_time=0.
	if text_page+1<pages:
		text_page+=1
		held=""
	else:answer(true)

func paint_talk():
	var past=page=="review"
	var entry=history[review_index] if past else talking
	var label="上文  %d / %d"%[review_index+1,history.size()] if past else ""
	var frame=Dialogue.paint(self,entry,text_page,message_large,place_name,label)
	pages=frame.pages
	text_page=frame.page
	var end_x=frame.end
	var y=frame.y
	if past:
		btn("older","上頁" if text_page>0 else "上一句",end_x-509,y,144,73,0,22)
		btn("newer","下頁" if text_page+1<pages else "下一句",end_x-360,y,144,73,0,22)
		btn("back","返回",end_x-211,y,211,73,1,24)
	elif page=="offer":
		# A repeated tap on Continue must never spend silver or offer an item.
		btn("review","回看",end_x-509,y,133,73,0,22)
		btn("offer","買酒 · 十兩" if buying_wine() else "出示物品",end_x-371,y,140,73,2,22)
		btn("back","告辭",end_x-221,y,221,73,1,24)
	else:
		btn("review","回看",end_x-509,y,133,73,0,22)
		btn("auto","暫停" if auto_read else "自動",end_x-371,y,140,73,0,22)
		btn("more","下頁" if text_page+1<pages else "繼續",end_x-221,y,221,73,1,24)

func paint_shop():
	header("小寶商店","銀兩  %d"%amount(174),"離開")
	var stock=s.RShop[shop_request.shop]
	var width=W-112 if tall else W*.46
	var left=56.
	var top=141.
	var step=minf(94.,(H-top-149)/5)
	for j in shop_request.goods.size():
		var n=shop_request.goods[j]
		var y=top+j*step
		var line_r=Rect2(left,y,width,step-3)
		var cy=line_r.get_center().y
		if j==shop_selection:Binding.mark(self,line_r)
		else:line(left+10,line_r.end.y,width-10)
		art(item_pic(stock.Item[n]),Rect2(left+17,cy-33,66,66))
		txt(item_name(stock.Item[n]),left+94,cy,26,IVORY,width-242)
		side("%d 兩"%stock.Price[n],left,cy,width-19,24,GOLD if amount(174)>=stock.Price[n] else RED)
		target("goods"+str(j),line_r)
	var idx=shop_request.goods[shop_selection]
	var cost=stock.Price[idx]
	var item=stock.Item[idx]
	var x=left if tall else left+width+71
	var w=W-55-x
	var y=top+5*step+18 if tall else top
	var height=H-y-161
	var size=minf(304.,height-143)
	line(x,y-10,w)
	mid(item_name(item),x,y+31,w,34,GOLD)
	item_origin=Rect2(x+(w-size)*.5,y+62,size,size)
	art(item_pic(item,true),item_origin)
	target("examine",item_origin)
	inspect_button()
	mid(Goods.intro(game.pack,item),x,y+size+87,w,23,IVORY)
	var most=shop_most()
	shop_count=clampi(shop_count,1,maxi(1,most))
	var total=cost*shop_count
	var stock_line="庫存 %d　　持有 %d"%[stock.Amount[idx],amount(item)]
	if most>=1:stock_line+="　　買後餘額 %d 兩"%(amount(174)-total)
	mid(stock_line,x,y+size+130,w,22,MUTE)
	line(55,H-149,W-110)
	if most>=1:
		# 数量：－ / 件数 / ＋ / 最多；合计随数量实时写在「買下」上
		var by=H-131
		btn("minus","－",55,by,66,88,0,32)
		Binding.band(self,Rect2(125,by+6,84,76))
		mid(str(shop_count),125,by+44,84,32,GOLD if shop_count>1 else IVORY)
		btn("plus","＋",213,by,66,88,0,32)
		btn("most","最多" if tall else "最多 · %d"%most,287,by,92 if tall else 150,88,0,23)
		btn("purchase",("買下 ×%d · %d 兩"%[shop_count,total]) if shop_count>1 else "買下  ·  %d 兩"%cost,W-332 if tall else W-372,by,277 if tall else 317,88,2,24 if tall else 26)
	else:
		txt("還差 %d 兩"%(cost-amount(174)),55,H-87,24,RED,W-373)
		side("銀兩不足",55,H-86,W-110,25,RED)

## 当前货品最多能买几件：库存与银两（单价整除）取小；买不起为 0
func shop_most():
	var stock=s.RShop[shop_request.shop]
	var idx=shop_request.goods[shop_selection]
	var price=stock.Price[idx]
	var can=stock.Amount[idx] if price<=0 else mini(stock.Amount[idx],amount(174)/price)
	return maxi(0,can)

func shop_step(delta):
	var most=shop_most()
	if most<1:return
	shop_count=clampi(shop_count+delta,1,most)

func paint_prompt():
	shade()
	var w=minf(W-60,722.)
	var lines=wrap_lines(modal_text,w-91,26)
	var height=266+maxi(1,lines.size())*37
	var r=Rect2((W-w)*.5,(H-height)*(.66 if tall else .5),w,height)
	Binding.prompt(self,r)
	mid(place_name if page=="question" else "請確認",r.position.x,r.position.y+59,w,31,GOLD)
	for i in lines.size():
		mid(lines[i],r.position.x+32,r.position.y+124+37*i,w-64,26)
	btn("no",choice_no if page=="question" else "取消",W/2.-242,r.end.y-110,212,82)
	btn("yes",choice_yes if page=="question" else modal_yes,W/2.+12,r.end.y-110,234,82,2)

func prompt(action,body,yes):
	cue("prompt")
	modal=action
	modal_text=body
	modal_yes=yes
	go("confirm")
	focus="no"
