extends "res://play/inn/encounter.gd"

var pads=preload("res://play/folio/thumbs.gd").new()
var fingers={}
var anchor=Vector2.ZERO
var drag=false
var multi=false
var pending_page=""
var pinch_len=0.
var pinch_angle=0.
var start_az=0.
var press_age=0.
var chooser=[]
var chooser_pos=Vector2.ZERO
var selection=-1
var prior_text_page=0
var mouse_active=false
var last_paint=[]
var pad_walking=false

func _ready():
	layout()
	if world:prepare_map()
	else:
		build_people()
		reset_camera(true)
	get_viewport().size_changed.connect(resize)
	get_window().focus_exited.connect(abort_input)
	var pad=get_node_or_null("/root/Pad")
	if pad:pad.changed.connect(pad_changed)

## 电脑上用回真鼠标或键盘：切回键鼠布局（12-21：Windows 触屏本碰过屏幕后原先切不回）。触屏转出的模拟鼠标不算；手机与 --touch 验证不切
func real_desktop_input(ev)->bool:
	if OS.has_feature("mobile") or game.get("touch_forced"):return false
	if ev is InputEventKey:return ev.pressed and not ev.echo
	if ev is InputEventMouse and ev.device==InputEvent.DEVICE_ID_EMULATION:return false
	if ev is InputEventMouseButton:return ev.pressed
	if ev is InputEventMouseMotion:return ev.relative.length()>3.
	return false

## 拿起手柄：换成键盘式布局（不显示触屏摇杆，提示换成手柄键）；再碰屏幕由触屏输入自己切回
func pad_changed():
	var pad=get_node_or_null("/root/Pad")
	if pad and pad.active and touch:
		abort_input()
		touch=false
		game.inn_touch=false
		layout()
	queue_redraw()

func reset_camera(snap=false):
	v.az=PI/4.
	v.width=home_span()
	v.el=PI/6.   ## 原版 DOS 菱形 36×18 即俯角 30°
	v.focus=null
	if snap:
		v.S.span=v.width
		v.S.angle=v.az
		v.S.elev=v.el
		v.S.x=float(s.Sy)
		v.S.z=float(s.Sx)
		v.S.y=v.ground(s.Sy,s.Sx)+1.28
		v.update_camera()

func go(to):
	if page=="friends" and to!=page:friends.album.close()
	if page!=to:pads.clear(self)
	super.go(to)

func can_steer():
	return page=="hud" and v and v.interactive

func direct_target(p):
	return not candidates(p).is_empty()

func steer(direction):
	if direction!=Vector2.ZERO and v.walker.stick==Vector2.ZERO:
		stop_navigation()
		v.focus=null
		locked=-1
	v.walker.stick=direction

# Keyboard and touch share the same facing, quest and nearby guest rules.
func interact():
	if locked>=0:approach(locked)
	else:
		var nearby=friends.nearest(self)
		var dir=game._face(game._hero_dir())
		var cell=v.walker.here()+[-64,1,-1,64][dir]
		var actual=s.sdata(place,3,cell/64,cell%64) if cell>=0 and cell<4096 else -1
		if nearby>=0 and (actual<0 or not enabled(actual)):friends.handle(self,nearby)
		else:game._investigate(dir)

func abort_input():
	pads.clear(self)
	if page=="bag" and (held=="use" or held=="deliver" or (armed!="" and held==armed)):
		tip("操作已取消，物品未使用")
	fingers.clear()
	clear_press()
	multi=false
	drag=false
	mouse_active=false
	chooser.clear()
	pending_page=""
	if v:
		v._held.clear()
		v.walker.axes=Vector2i.ZERO

func resize():
	abort_input()
	if page=="inspect":
		exhibit_age=1.
		reset_view()
	var old_tall=tall
	layout()
	if v:
		var size=resolution(get_viewport_rect().size)
		if classic:
			v.render_size=size
			return
		var old_size=v.render_size
		v.relayout(size)   ## 尺寸规则与进场景相同（手机档高 720、光幕 1/6、镜头与切透块一起改），见 scene_view.relayout
		# A rotation may report several successive sizes. Reproject once the
		# actual render target is sized, without restarting the dialogue.
		var flipped=old_tall!=tall
		if flipped or old_size!=v.render_size:
			if not scene_score.reframe(self) and flipped and v.focus==null:
				v.S.span=home_span()
				v.width=home_span()
		v.update_camera()
	queue_redraw()

# Retain static canvas commands. Character breathing and the edge light run
# independently on the GPU. Never redraw or simulate a dose just for idle time.
func needs_paint():
	if page in ["hud","road","map","external"] or world or navigating() or (page=="inspect" and exhibit_age<.29):
		last_paint=[]
		return true
	var state=[page,focus,hover,held,armed,slot,kind,selected,offset,current,displacement,enlargement,shop_selection,shop_count,review_index,text_page,auto_read,message_large,game.still_panels,note,note_time>0,waiting_at_door,page=="menu" and game.scene_compat_enabled(),page=="menu" and game.is_fullscreen()]
	if state==last_paint:return false
	last_paint=state
	return true

var safe_check=0.
## 这些页面压暗并盖住场景，底下隔帧重画就够（省一半显卡开销，发热专项 2026-12-22）；对话、调查、行路时场景是主角，照旧每帧
const COVER_PAGES=["menu","save","load","treat","bag","party","details","map","shop","relic","friends"]
func _process(dt):
	if v and v.has_method("rest"):v.rest(2 if page in COVER_PAGES and visible and v.interactive and not navigating() else 1)
	safe_check+=dt
	if safe_check>.5 and OS.has_feature("mobile"):   ## 安全区可能在启动后才报准（安卓窗口边距晚到），变了就重排；尺寸不变时引擎不会通知
		safe_check=0.
		if absf(Binding.top_inset(get_viewport_rect().size)-inset.y)>.5:resize()
	if page=="external" and is_instance_valid(friends.celebration):return
	friends.invitation(self,dt)
	if page=="friends":friends.album.tick(self,dt)
	if pads.active():
		if game.busy or game._box_waiting or not can_steer():pads.clear(self)
		else:pads.tick(dt)
	var pad=get_node_or_null("/root/Pad")   ## 手柄左摇杆 360° 行走（play/pad.gd）；走不了时把摇杆还给菜单方向键
	if pad and not classic and not pads.active():
		if not game.busy and not game._box_waiting and can_steer():
			var w=pad.claim_walk()
			if w!=Vector2.ZERO or pad_walking:steer(w)
			pad_walking=w!=Vector2.ZERO
		elif pad_walking:
			pad_walking=false
			if v and v.walker:v.walker.stick=Vector2.ZERO
	if scene_score.scene>=0 or page=="relic":scene_score.update(self,dt)
	if page in ["road","hud","external"]:
		motion_layer.clear_face()
		motion_layer.enter(page,game.still_panels)
	if returning_pic:
		return_clock+=dt
		if return_clock>=.17:returning_pic=null
		queue_redraw()
	if page=="inspect":exhibit_age+=dt
	QuestUI.ring_sync(self,dt)
	hint_age+=dt
	if not world and not game.busy and page=="hud" and friends.members:friends.give_way(self,dt)
	note_time=maxf(0.,note_time-dt)
	if (v and not v.interactive) or (game._box_waiting and game.box.narration):
		visible=false
		return
	visible=true
	# The exit is a scene change. Never tear down a panel under the player's finger.
	if page!="hud" and exit_target!=null and navigating() and not waiting_at_door:
		var h=v.walker.hero
		if Vector2(h.x,h.z).distance_to(exit_target)<1.75:
			v.walker.cancel()
			waiting_at_door=true
	if auto_read and page=="talk":
		auto_time+=dt
		if auto_time>clampf(talking.text.length()*.12/pages,2.2,7.2):advance_text()
	## 人物誌：按住一門武功約半秒彈出「遺忘功法」（觸屏；--touch 預覽時滑鼠同樣）
	if (not fingers.is_empty() or (mouse_active and touch)) and not drag and not multi and page=="details" and pending_page=="details" and held.begins_with("magic"):
		press_age+=dt
		if press_age>.5:
			var which=int(held.substr(5))
			clear_press()
			pending_page=""
			forget_prompt(which)
	if not fingers.is_empty() and not drag and not multi and pending_page=="hud" and page=="hud" and held=="" and not game.busy:
		press_age+=dt
		if press_age>.38 and chooser.is_empty():
			var ids=candidates(anchor)
			if ids:
				chooser=ids.slice(0,4)
				chooser_pos=Vector2(clampf(anchor.x-110,22,W-240),clampf(anchor.y-73*chooser.size()-58,122,H-73*chooser.size()-24))
				selection=chooser.find(locked)
				if selection<0:selection=0
	if hover_event>=0 and not touch and page=="hud" and not locked>=0:
		var ids=candidates(pointer)
		hover_event=ids[0] if ids else -1
	if needs_paint():queue_redraw()

func _draw():
	hits.clear()
	if game.busy and not world and page not in ["talk","offer","review"]:
		Dialogue.light_set(self,Dialogue.Acting.light(game.pack,place,game.story_route.active))
	match page:
		"hud":
			paint_hud()
			friends.invitation_card(self)
			if not world and friends.members:friends.ramble.caption(self,friends.members)
			if not game.busy:pads.paint(self)
			if chooser:
				for i in chooser.size():
					var r=Rect2(chooser_pos+Vector2(0,i*73),Vector2(220,70))
					Binding.tag(self,r,selection==i)
					mid(person_name(chooser[i]),r.position.x,r.get_center().y,220,27,GOLD)
		"shop":paint_shop()
		"inspect":paint_inspection()
		"map":paint_map()
		"party":paint_party()
		"details":paint_details()
		"bag":paint_bag()
		"talk","offer","review":
			if page=="talk":friends.paint_memory(self,talking)
			elif page=="review":friends.paint_memory(self,history[review_index])
			paint_talk()
		"relic":scene_score.relic.paint(self)
		"confirm","question":paint_prompt()
		"friends":friends.paint(self)
		"menu","save","load","treat":paint_menu()
	if returning_pic:settle_item()
	if navigating() and not game.busy:
		if page=="hud":
			btn("stop","停步",W*.5-83 if touch else W-190,H-126,166,82)
		elif page in TRAVEL_PAGES:
			btn("stop","停步",W-339,27,138,76)
			if waiting_at_door and not tall and page!="menu" and note_time<=0:
				side("已到門口",W-530,65,171,21,MUTE)
	toast()

func paint_menu():
	if page=="treat":
		var patient=s.Rrole[s.TeamList[pending_slot]]
		header("醫療","選擇施術者")
		var y=H*.45
		var x=60.
		var w=W-120
		var ph=minf(285,y-162)
		draw_actor(Art.face(patient.HeadNum,game.pack),Rect2(x,y-46-ph,ph,ph),patient.HeadNum)
		var tx=x+ph+24
		var tw=W-tx-62
		txt(names.role[s.TeamList[pending_slot]],tx,y-40-ph*.77,32,GOLD,tw)
		txt("受傷 %d    中毒 %d"%[patient.Hurt,patient.Poison],tx,y-40-ph*.47,24,IVORY,tw)
		txt("生命   %d / %d"%[patient.CurrentHP,patient.MaxHP],tx,y-40-ph*.2,23,MUTE,tw)
		bar(tx+4,y-39,tw-4,float(patient.CurrentHP)/maxi(1,patient.MaxHP),RED)
		draw_team(x,y,w,158)
		var r=member()
		txt("施術   "+names.role[s.TeamList[slot]],x,y+199,24,GOLD,w*.39)
		side("醫療 %d　解毒 %d　體力 %d"%[r.Medcine,r.MedPoi,r.PhyPower],x,y+199,w,23,CELADON)
		btn("heal","醫療",W-491,H-136,205,86,2 if patient.Poison==0 else 1)
		btn("detox","解毒",W-267,H-136,205,86,2 if patient.Poison>0 else 1)
		return
	if page=="menu":
		shade()
		var width=W-62 if tall else 520.
		var ht=mini(905,H-57) if tall else 648
		var r=Rect2(W-width-30,H-ht-29,width,ht)
		panel(r)
		var x=r.position.x+36
		var w=width-72
		var y=r.position.y+27
		Binding.seal(self,Vector2(x,y+8),"行旅",19)
		txt("選單",x+45,y+33,34,IVORY)
		btn("friends","故人錄",x+131,y-4,146,73,1,25)
		btn("back","返回",r.end.x-169,y-7,136,80,0)
		line(x,y+77,w)
		var ids=["review","type","simplified","motion","scene_compat","audio","extra","title"]
		var labels=["對話回顧","對話字級","簡體字","介面動效","場景相容模式","聲音設定","金手指","回到標題"]
		var infos=[str(history.size())+" 句" if history else "尚無對話","大" if message_large else "標準","開啟" if game.Letters.simplified() else "關閉","減少" if game.still_panels else "標準","開啟" if game.scene_compat_enabled() else "自動","","",""]
		if game.can_fullscreen():   ## 电脑才有「全屏」；手机、平板不显示
			ids.insert(5,"fullscreen")
			labels.insert(5,"全屏")
			infos.insert(5,"開啟" if game.is_fullscreen() else "關閉")
		var folder={"open":"打開存檔資料夾","zip":"備份存檔"}.get(SaveFolder.mode(),"")
		if folder:
			ids.insert(ids.size()-1,"saves")
			labels.insert(labels.size()-1,folder)
			infos.insert(infos.size()-1,"")
		var gap=(ht-154.)/(ids.size()+1.)
		var top=y+95
		btn("save","記錄進度",x,top,w*.5-4,gap,2)
		btn("load","讀取進度",x+w*.5+4,top,w*.5-4,gap,1)
		for i in ids.size():
			var id=ids[i]
			var label=labels[i]
			var row=Rect2(x,top+(i+1)*gap,w,gap)
			var cy=row.get_center().y
			var info=infos[i]
			txt(label,x+14,cy,26,RED if id=="title" else IVORY)
			if info:side(info,x,cy,w-52,22,CELADON)
			draw_polyline([Vector2(x+w-28,cy-7),Vector2(x+w-20,cy),Vector2(x+w-28,cy+7)],GOLD,1.6,true)
			if id!="title":line(x+9,row.end.y,w-18)
			target(id,row)
		side("v"+str(ProjectSettings.get_setting("application/config/version","1.0.0")),x,r.end.y-13,w,18,CELADON)   ## 版本号：设置页右下角
		return
	header("記錄進度" if page=="save" else "讀取進度","獨立試玩" if game.inn_sample else game.PACK_NAMES[game.pack])
	var x=maxf(52,(W-1032.)/2)
	var width=W-2*x
	var gap=clampf((H-224)/3.,134,224)
	var top=H*.5-gap*1.5+24
	for i in 3:
		var doc=journal[i]
		var y=top+i*gap
		var r=Rect2(x,y,width,gap-13)
		var cy=r.get_center().y
		Binding.wash(self,r,Color("1d4247d1" if doc else "081d27a8"),Color("0819225b"))
		Binding.rule(self,x,r.end.y,width)
		var number=["壹","貳","叁"][i]
		mid(number,x+4,cy,78,39,GOLD if doc else MUTE)
		draw_line(Vector2(x+86,cy-32),Vector2(x+86,cy+32),LINE)
		var tx=x+109
		txt(doc.get("location",place_name) if doc else "空白記錄",tx,cy-(28 if doc else 0),30,IVORY,width-284)
		if doc:
			var who=(doc.hero+"    ·    ") if doc.get("hero","")!="" else ""
			txt("%s%s    ·    等級 %d    ·    %d 人同行"%[who,doc.date,doc.level,doc.team],tx,cy+26,22,MUTE,width-284)
		if doc or page=="save":
			var action="讀取" if page=="load" else ("覆寫" if doc else "記錄")
			Binding.action(self,Rect2(r.end.x-157,cy-39,146,78),1 if doc else 2)
			mid(action,r.end.x-157,cy,146,24,IVORY if doc else INK)
			target("slot"+str(i),r)
	mid("現有記錄將在覆寫前確認" if page=="save" else "自動存檔可從標題畫面讀取",40,top+gap*3+31,W-80,22,MUTE)

func open_slots(which):
	journal.clear()
	for i in 3:journal.append(Journal.read_slot(game.SAVE_DIR,i,game.pack))
	go(which)

func commit_save():
	var ok=Journal.store(game,pending_slot)
	cue("save" if ok else "deny")
	open_slots("save")
	tip("已記錄在第 %d 欄"%(pending_slot+1) if ok else "寫入失敗，舊記錄仍保留")

## 遺忘功法的入口（長按、右鍵、鍵盤確認都走這裡），移除本身見 company.gd forget_magic
func forget_prompt(i):
	var r=member()
	if game.busy or page!="details" or i<0 or i>=10 or r.Magic[i]<=0:
		tip("此時不能遺忘功法")
		return
	forget_index=i
	var known=0
	for m in r.Magic:
		if m>0:known+=1
	var text="確定遺忘《%s》（%d 級）？\n遺忘後等級清零，不可恢復。"%[names.magic[r.Magic[i]],r.MagLevel[i]/100+1]
	if known==1:text+="\n這是%s僅會的一門武功。"%names.role[s.TeamList[slot]]
	prompt("forget",text,"遺忘")

func confirm_action(yes):
	match modal:
		"part":
			if yes and game.can_part(slot):
				await game.part_with(slot)
				slot=0
			go("party")
		"save":
			if yes:commit_save()
			else:open_slots("save")
		"forget":
			go("details")
			if yes:
				var gone=forget_magic(forget_index)
				if gone!="":
					cue("set")
					tip("已遺忘《%s》"%gone)
			forget_index=-1
		"load":
			if yes:game._load_inn(journal[pending_slot])
			else:open_slots("load")
		"title":
			if yes:game._title()
			else:go("menu")
		"replace":
			go("bag")
			if yes:apply_item(true)

func apply_item(confirmed=false):
	if selected<0 or amount(selected)<=0:return
	if kind==3:
		if medicine_info(selected)[0]=="":
			cue("deny")
			return
	elif kind in [1,2]:
		var lim=limits(selected)
		if lim[1]!="":
			cue("deny")
			tip(lim[1])
			return
		if previous_item()>=0 and not confirmed:
			prompt("replace","將"+("中斷修煉" if kind==2 else "換下")+"「"+item_name(previous_item())+"」，改用「"+item_name(selected)+"」。","確定更換")
			return
	else:return
	use_slot=slot
	var item=selected
	var nearest=rows.find(item)
	var old=amount(item)
	var recipient=member()
	var skill=s.Ritem[item].Magic
	var learning=kind==2 and skill>0 and not recipient.Magic.has(skill)
	var vital=["CurrentHP","CurrentMP","PhyPower","Hurt","Poison","MaxHP","MaxMP","Attack","Defence","Speed"]
	var prior=vital.map(func(prop):return recipient.get(prop))
	go("hud")
	await game._run_kernel(func():await core.menu.UseItem(item))
	if game.inn!=self:return
	go("bag")
	refresh_items(item,nearest)
	if amount(item)<old or s.Ritem[item].User==s.TeamList[slot]:
		cue(["set","gear","study","medicine"][kind])
		var name_text=names.role[s.TeamList[slot]]
		var receipt=name_text+"　"+["","已裝備","修煉","服用"][kind]+item_name(item)
		if learning and recipient.Magic.has(skill):
			receipt=name_text+"　已學會"+names.magic[skill]+"第一級"
		if kind==3:
			for j in vital.size():
				var change=recipient.get(vital[j])-prior[j]
				if change:
					receipt=name_text+"　"+["生命","內力","體力","受傷","中毒","生命上限","內力上限","攻擊","防禦","輕功"][j]+(" %+d"%change)
					break
		tip(receipt)

func treat(detox):
	use_slot=slot
	slot=pending_slot
	var patient=member()
	var before=patient.CurrentHP+patient.Hurt*10000+patient.Poison*10000000
	go("hud")
	if detox:await game._run_kernel(func():await core.menu.MenuMedPoison())
	else:await game._run_kernel(func():await core.menu.MenuMedcine())
	go("party")
	var changed=before!=patient.CurrentHP+patient.Hurt*10000+patient.Poison*10000000
	cue(("detox" if detox else "heal") if changed else "deny")
	tip("已完成施術" if changed else "傷毒未變，請檢查體力與醫術")

func back():
	if page!="hud":cue("back")
	match page:
		"hud":
			if v.walker.goal!=null or v.walker.trail or locked>=0:
				cue("back")
				stop_navigation()
				locked=-1
			else:
				cue("menu")
				go("menu")
		"review":
			go(review_from)
			text_page=prior_text_page
		"inspect":close_inspection()
		"relic":scene_score.relic.advance(self)
		"shop":answer(-1)
		"question":answer(false)
		"confirm":confirm_action(false)
		"talk":auto_read=false
		"map":
			if show_list:show_list=false
			elif world:prompt("title","未記錄的進度將丟失。","回標題")
			else:go("hud")
		"details":go("party")
		"treat":
			slot=pending_slot
			go("party")
		"bag":go("details" if from_details else origin)
		"friends":
			if friends.album.key!="":
				friends.album.close()
				last_paint=[]
				queue_redraw()
				return
			var handover=friends.opening_gift
			friends.opening_gift=false
			go("hud" if handover else "menu")
		"load","save":go("menu")
		_:go("hud")

func activate(id):
	if id=="friends" and page=="menu":
		friends.opening_gift=false
		friends.reading_words=false
		friends.reading_manuals=false
		go("friends")
		return
	if page=="friends":
		match id:
			"reunionPhoto":friends.show_reunion(self)
			"friendWords":friends.toggle_words(self)
			"leafOpen","leafAgain","leafAction":friends.open_album(self)
			"leafNext":friends.next_album(self)
			"friendScroll":friends.toggle_manuals(self)
			"kitten","friendPet":friends.pet_kitten(self)
			"friendPrev":friends.turn(self,-1)
			"friendNext":friends.turn(self,1)
			"back":back()
		return
	if page=="relic":
		if id=="claim":scene_score.relic.advance(self)
		return
	if id=="":return
	returning_pic=null
	if id in ["back","backMap"]:
		back()
		return
	if page=="inspect" and id not in ["stop","halt"]:
		handle_exhibit(id,pointer)
		return
	if id in ["inspect","examine"]:
		begin_inspection()
		return
	# Actions with their own result cue shouldn't also play a generic click.
	match id:
		"no":cue("back")
		"map","menu","party","pin":cue(id)
		"dash":cue("switch")
		"older","newer","details","detailsBtn","review":cue("page")
		"plus","minus","fit","auto","type","simplified","motion","fullscreen","rolePrev","roleNext","treat":cue("switch")
		"more","heal","detox","use","deliver","visit","offer","bag","gear","train","medicine","title","part","prev","next":pass
		_:
			if id.begins_with("cat") or id.begins_with("item") or id.begins_with("person") or id.begins_with("goods"):
				cue("switch")
			elif not id.begins_with("slot") and not id.begins_with("site"):
				cue("set")
	if id=="dash":   ## HUD「疾行」：与 Shift 同一状态（game.toggle_dash，转身刹车中不切）
		game.toggle_dash()
		queue_redraw()
		return
	if page=="shop":
		if id.begins_with("goods"):shop_selection=int(id.substr(5))
		elif id=="plus":shop_step(1)
		elif id=="minus":shop_step(-1)
		elif id=="most":shop_step(shop_most()-shop_count)
		elif id=="purchase":
			shop_request.count=shop_count
			answer(shop_selection)
		return
	if id=="extra":
		go("external")
		await game.open_cheat()
		if is_inside_tree() and game.inn==self:go("map" if world else "menu")
		return
	if id=="hall":
		locked=-1
		start_navigation(Vector2(30,20))
		return
	if id=="walkOut":
		var sc=s.Rscene[place]
		var w=v.walker
		var reachable=w.flood(w.here()).q
		for i in 3:
			if sc.ExitX[i]>=0 and sc.ExitY[i]>=0 and sc.ExitY[i]+64*sc.ExitX[i] in reachable:
				go("hud")
				locked=-1
				start_navigation(Vector2(sc.ExitY[i],sc.ExitX[i]),true)
				tip("正前往出口　·　點地可改道")
				return
		tip("暫時無法走到門口")
		return
	if page=="map":
		map_action(id)
		return
	if id.begins_with("npc"):
		approach(int(id.substr(3)))
		return
	if id.begins_with("person"):
		slot=int(id.substr(6))
		if page=="bag":
			if armed==id:apply_item()
			else:armed=id
		return
	if id.begins_with("cat"):
		pick_kind(int(id.substr(3)))
		return
	if id=="questGo":
		QuestUI.journal_go(self)
		return
	if id.begins_with("item"):
		selected=int(id.substr(4))
		cached[kind]=selected
		if armed==id and origin=="offer":deliver(selected)
		else:armed=id if origin=="offer" else ""
		return
	if id.begins_with("slot"):
		pending_slot=int(id.substr(4))
		if page=="save" and not journal[pending_slot]:commit_save()
		elif page=="save":prompt("save","覆寫第 %d 欄　%s 的進度？"%[pending_slot+1,journal[pending_slot].date],"覆寫")
		else:prompt("load","讀取第 %d 欄？未記錄的進度將丟失。"%(pending_slot+1),"讀取")
		return
	match id:
		"yes","no":
			if page=="question":answer(id=="yes")
			else:confirm_action(id=="yes")
		"stop":
			stop_navigation()
			locked=-1
		"reset":reset_camera()
		"more":advance_text()
		"auto":
			auto_read=not auto_read
			auto_time=0.
		"review":
			if history.is_empty():
				tip("還沒有對話")
				return
			review_from=page
			review_index=history.size()-1
			auto_read=false
			prior_text_page=text_page
			text_page=0
			go("review")
		"older","newer":
			if id=="newer" and text_page+1<pages:text_page+=1
			elif id=="older" and text_page>0:text_page-=1
			else:
				var next=review_index+(1 if id=="newer" else -1)
				if next>=0 and next<history.size():
					review_index=next
					text_page=0 if id=="newer" else -1  # Previous line opens on its last page.
		"offer":
			if buying_wine():deliver(174)
			else:
				person_name_for_gift=person_name(scene_event)
				open_bag("offer",0)
		"deliver":deliver(selected)
		"bag":open_bag("hud",game.last_category)
		"map":
			prepare_map()
			go("map")
		"part":
			if game.can_part(slot):
				if has_method("cancel_travel"):call("cancel_travel")
				prompt("part","與"+names.role[s.TeamList[slot]]+"暫時分別？","離隊")
		"party","menu":go(id)
		"prev","next":cycle_items(1 if id=="next" else -1)
		"rolePrev","roleNext":
			var people_slots=team()
			slot=people_slots[posmod(people_slots.find(slot)+(1 if id=="roleNext" else -1),people_slots.size())]
		"details","detailsBtn":go("details")
		_ when id.begins_with("magic"):
			tip("長按這門武功可遺忘" if touch else "右鍵這門武功可遺忘，或按確認鍵")
		"train","medicine","gear":open_bag("party",{"train":2,"medicine":3,"gear":1}[id])
		"treat":
			pending_slot=slot
			go("treat")
		"heal","detox":treat(id=="detox")
		"use":apply_item()
		"save","load":open_slots(id)
		"type":
			message_large=not message_large
			game.large_dialogue=message_large
		"simplified":game.set_simplified(not game.Letters.simplified())
		"motion":
			game.set_still_panels(not game.still_panels)
			motion_layer.reduced=game.still_panels
			motion_layer.stop_turn()
		"scene_compat":game.toggle_scene_compat()
		"fullscreen":game.set_fullscreen(not game.is_fullscreen())
		"audio":game.sound_settings()
		"saves":
			if SaveFolder.mode()=="open":game.open_save_folder()
			else:game.backup_from_menu()
		"title":prompt("title","未記錄的進度將丟失。","回標題")

func tap(pos):
	if page=="relic":
		scene_score.relic.advance(self)
		return
	if page=="talk":
		advance_text()
	elif page=="review":activate("newer")
	elif page=="map":
		if show_list:show_list=false
		elif map_box.has_point(pos):map_tap(pos)
	elif page=="hud" and not game.busy:
		if QuestUI.ring_tap(self,pos):return
		var ids=candidates(pos)
		hint_age=10
		if ids:
			approach(locked if locked in ids else ids[0])
		else:
			locked=-1
			var g=v.pick_ground((pos*scale+inset)*Vector2(v.render_size)/get_viewport_rect().size)
			v.focus=null
			var door=exit_for_tap(g)
			if door>=0:v.walk_to(door%64,door/64)   ## 点在门外：走出口出去（walker 只在点的就是出口格时才放行）
			else:v.walk_to(g.x,g.y)
	else:armed=""

## 点到不可走的地方（门外、地图边、出口旁的空地）时，离最近的出口不比离场内任何可走格远、且在 4.5 格内，就当作要出门：返回那个出口格；
## 否则 -1（照旧走到离点击处最近的可走格）。点的是场内远处的墙、屋子，离场内可走格更近，不会被拽出场景。
## 12-20 安卓玩家：少林寺要点准出口那一格才出得去。
const EXIT_REACH=4.5
func exit_for_tap(g:Vector2)->int:
	var w=v.walker
	var exits=game._exit_cells()
	if exits.is_empty():return -1
	var shut={}
	for c in exits:shut[c]=true
	var inside={}   ## 场内：不经过出口能走到的格（门外的空地虽然可走，也不算场内）
	for c in w.flood(w.here(),shut).q:inside[c]=true
	var cx=roundi(g.x)
	var cz=roundi(g.y)
	if cx>=0 and cx<64 and cz>=0 and cz<64 and inside.has(cx+64*cz):return -1
	var door=-1
	var to_door=INF
	for c in exits:
		var d=Vector2(c%64-g.x,c/64-g.y).length()
		if d>=to_door:continue
		for n in [c+1,c-1,c+64,c-64]:   ## 出口要挨着场内（走得到）
			if inside.has(n):
				to_door=d
				door=c
				break
	if door<0 or to_door>EXIT_REACH:return -1
	for c in inside:
		if Vector2(c%64-g.x,c/64-g.y).length()<to_door-.5:return -1
	return door

func press(pos):
	returning_pic=null
	pointer=pos
	anchor=pos
	drag=false
	press_age=0.
	pending_page=page
	held=at(pos)
	if held!=armed:armed=""
	if page=="hud" and held=="" and not game.busy:stop_navigation()

func motion(pos):
	var delta=pos-pointer
	pointer=pos
	if pending_page!=page:return
	if chooser:
		if pos.y>=chooser_pos.y and pos.y<chooser_pos.y+chooser.size()*73:
			selection=int((pos.y-chooser_pos.y)/73)
		return
	if pos.distance_to(anchor)>(16 if touch else 8):drag=true
	if not drag:return
	armed=""
	if page=="inspect":
		if held=="object" and enlargement>1.:
			displacement+=delta
			constrain_pan()
		return
	if held!="":
		if page!="bag" and not (page=="map" and held.begins_with("site")):return
	if page=="map" and not show_list and map_box.has_point(anchor):pan(delta)
	if page=="hud" and (fingers.size()==1 or (mouse_active and touch)) and not game.busy and held=="":
		var d=(pos-anchor).normalized()
		v.walker.axes=Vector2i(d.round())
		locked=-1

func release(pos):
	var id=held
	held=""
	if page=="hud" and v and touch and not game.busy:v.walker.axes=Vector2i.ZERO
	if pending_page!=page or multi:
		chooser.clear()
		return
	pending_page=""
	if chooser:
		if selection>=0:locked=chooser[selection]
		chooser.clear()
		tip("已選中"+person_name(locked)+"，再點人物交談")
		return
	if drag or pos.distance_to(anchor)>(18 if touch else 10):
		armed=""
		if page=="inspect" and enlargement==1. and absf(pos.x-anchor.x)>56 and absf(pos.x-anchor.x)>absf(pos.y-anchor.y)*1.3:
			var dir=1 if pos.x<anchor.x else -1
			show_item(current+dir,dir)
		if page=="party" and absf(pos.x-anchor.x)>78 and absf(pos.x-anchor.x)>absf(pos.y-anchor.y)*1.5:
			activate("roleNext" if pos.x<anchor.x else "rolePrev")
		if page=="bag" and absf(pos.y-anchor.y)>65:cycle_items(1 if pos.y<anchor.y else -1)
		return
	if id!=at(pos):return
	if id!="":activate(id)
	else:tap(pos)

func pinch():
	var pts=fingers.values()
	var gap=pts[1]-pts[0]
	var midpt=(pts[1]+pts[0])*.5
	var length=maxf(gap.length(),12.)
	if not multi:
		multi=true
		held=""
		armed=""
		chooser.clear()
		if v and page=="hud":
			stop_navigation()
			v.walker.axes=Vector2i.ZERO
			start_az=v.az
		pinch_angle=gap.angle()
	elif page=="inspect":
		zoom_item(midpt,length/pinch_len)
		displacement+=midpt-pointer
		constrain_pan()
	elif page=="map" and not show_list:
		magnify(midpt,length/pinch_len)
		pan(midpt-pointer)
	elif page=="hud" and not game.busy:
		v.width=clampf(v.width*pinch_len/length,8.,34.)
		v.az=start_az+snappedf(angle_difference(pinch_angle,gap.angle()),PI/4.)
		var shift=(pointer-midpt)*v.width/W
		shift.y/=maxf(.4,sin(v.el))
		shift=shift.rotated(-v.az)
		var h=v.walker.hero
		var base=Vector2(h.x,h.z)
		var point=base if v.focus==null else Vector2(v.focus.x,v.focus.z)
		point=base+(point+shift-base).limit_length(6.)
		v.focus={"x":point.x,"z":point.y}
	pinch_len=length
	pointer=midpt

func key(ev):
	var k=ev.keycode
	if page=="hud" and not game.busy and k in [KEY_A,KEY_W,KEY_D,KEY_S,KEY_UP,KEY_DOWN,KEY_LEFT,KEY_RIGHT,KEY_Q,KEY_R,KEY_SHIFT]:
		if ev.pressed:
			if navigating() and k not in [KEY_Q,KEY_R,KEY_SHIFT]:stop_navigation()
			locked=-1
			v.focus=null
			hint_age=9
		return false
	if not ev.pressed or ev.echo:return true
	returning_pic=null
	if page=="relic":
		if k in [KEY_ENTER,KEY_KP_ENTER,KEY_ESCAPE,KEY_SPACE]:scene_score.relic.advance(self)
		return true
	if k==KEY_ESCAPE:
		back()
		return true
	if page=="friends" and k in [KEY_LEFT,KEY_RIGHT,KEY_PAGEUP,KEY_PAGEDOWN]:
		friends.turn(self,-1 if k in [KEY_LEFT,KEY_PAGEUP] else 1)
		return true
	if page=="hud":
		match k:
			KEY_B:activate("bag")
			KEY_C:activate("party")
			KEY_M:activate("map")
			KEY_0:reset_camera()
			KEY_Z:v.width=22. if v.width<18. else home_span()
			KEY_TAB,KEY_PAGEDOWN,KEY_PAGEUP:   ## 手柄 RB/LB 同 Tab
				var ids=candidates(Vector2(W,H)*.5,true)
				if ids:locked=ids[posmod(ids.find(locked)+(-1 if k==KEY_PAGEUP else 1),ids.size())]
			KEY_ENTER,KEY_SPACE,KEY_KP_ENTER:
				interact()
		return true
	if not game.busy and page in ["party","details","bag","map"] and not (page=="bag" and origin=="offer"):
		if k==KEY_B and page!="bag":
			activate("bag")
			return true
		if k==KEY_C and page not in ["party","details"]:
			activate("party")
			return true
		if k==KEY_M and page!="map" and not world:
			activate("map")
			return true
	if page=="details" and focus.begins_with("magic") and k in [KEY_ENTER,KEY_KP_ENTER,KEY_SPACE,KEY_DELETE,KEY_BACKSPACE]:
		forget_prompt(int(focus.substr(5)))
		return true
	if page in ["party","details"] and k in [KEY_PAGEUP,KEY_PAGEDOWN]:
		activate("roleNext" if k==KEY_PAGEDOWN else "rolePrev")
		return true
	if page=="shop" and k in [KEY_PLUS,KEY_EQUAL,KEY_KP_ADD,KEY_MINUS,KEY_KP_SUBTRACT,KEY_HOME,KEY_END]:
		if shop_most()<1:return true
		match k:
			KEY_MINUS,KEY_KP_SUBTRACT:activate("minus")
			KEY_HOME:shop_step(1-shop_count)
			KEY_END:activate("most")
			_:activate("plus")
		return true
	if k==KEY_I and page in ["shop","bag"] and hits.has("inspect"):
		begin_inspection()
		return true
	if page=="inspect":
		match k:
			KEY_I,KEY_BACKSPACE:back()
			KEY_LEFT,KEY_PAGEUP:handle_exhibit("earlier",pointer)
			KEY_RIGHT,KEY_PAGEDOWN:handle_exhibit("later",pointer)
			KEY_PLUS,KEY_EQUAL,KEY_KP_ADD:zoom_item(exhibit.get_center(),1.33)
			KEY_MINUS,KEY_KP_SUBTRACT:zoom_item(exhibit.get_center(),.75)
			KEY_0:reset_view()
			KEY_SPACE:handle_exhibit("zoom",pointer)
			KEY_TAB,KEY_UP,KEY_DOWN:next_focus(k,ev.shift_pressed)
			KEY_ENTER,KEY_KP_ENTER:
				if hits.has(focus):activate(focus)
				else:handle_exhibit("zoom",pointer)
		return true
	if page=="bag" and k in [KEY_PAGEUP,KEY_PAGEDOWN]:cycle_items(1 if k==KEY_PAGEDOWN else -1)
	elif page=="map" and k==KEY_M and not world:back()
	elif page=="bag" and k==KEY_B:back()
	elif page=="party" and k==KEY_C:back()
	elif k in [KEY_LEFT,KEY_RIGHT,KEY_UP,KEY_DOWN,KEY_TAB]:
		next_focus(k,ev.shift_pressed)
		cue("focus")
	elif k in [KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
		if hits.has(focus):activate(focus)
		elif page=="talk":advance_text()
		elif page=="offer":activate("offer")
		elif page=="review":activate("newer")
		elif page=="bag" and hits.has("use"):activate("use")
	return true

func _input(ev):
	if page=="external" or not visible or game._box_waiting or (v and not v.interactive):return
	if touch and real_desktop_input(ev):
		abort_input()
		touch=false
		game.inn_touch=false
		layout()
		queue_redraw()
	if game.busy and page not in ["talk","review","question","shop","inspect","relic"]:
		if is_instance_valid(friends.exit_scene):
			if (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER]) or ((ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed):
				friends.exit_scene.skip=true
		if is_instance_valid(scene_score.interlude) and scene_score.interlude.allowed:
			if (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER]) or ((ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed):
				scene_score.interlude.skip=true
		if is_instance_valid(scene_score.practice) and scene_score.practice.can_skip:
			if (ev is InputEventKey and ev.pressed and not ev.echo and ev.keycode in [KEY_ESCAPE,KEY_SPACE,KEY_ENTER]) or ((ev is InputEventScreenTouch or ev is InputEventMouseButton) and ev.pressed):
				scene_score.practice.short=true
		get_viewport().set_input_as_handled()
		return
	if ev is InputEventKey:
		if not key(ev):
			if classic:v.controls(ev)
			else:return
	elif ev is InputEventMouse and ev.device==InputEvent.DEVICE_ID_EMULATION:
		pass
	elif ev is InputEventScreenTouch or ev is InputEventScreenDrag:
		if ev.device!=InputEvent.DEVICE_ID_EMULATION:
			touch=true
			game.inn_touch=true
			var p=(ev.position-inset)/scale
			if not game.busy and can_steer() and pads.handle(self,ev,p):
				get_viewport().set_input_as_handled()
				return
			if ev is InputEventScreenTouch and (ev.canceled or not ev.pressed):
				if ev.canceled:abort_input()
				elif fingers.has(ev.index):
					fingers.erase(ev.index)
					if fingers.is_empty():
						release(p)
						multi=false
			elif ev is InputEventScreenTouch or fingers.has(ev.index):
				fingers[ev.index]=p
				if fingers.size()==2:pinch()
				elif not multi:
					if ev is InputEventScreenTouch:press(p)
					else:motion(p)
	elif ev is InputEventMouseButton or ev is InputEventMouseMotion:
		var p=(ev.position-inset)/scale
		if not game.busy and can_steer() and pads.handle(self,ev,p):
			get_viewport().set_input_as_handled()
			return
		if ev is InputEventMouseMotion:
			if mouse_active:motion(p)
			else:
				pointer=p
				hover=at(p)
				if page=="hud" and not game.busy:
					var ids=candidates(p)
					hover_event=ids[0] if ids and hover=="" else -1
		elif ev.button_index==MOUSE_BUTTON_LEFT:
			if ev.pressed:
				mouse_active=true
				press(p)
			elif mouse_active:
				mouse_active=false
				release(p)
		elif ev.pressed and ev.button_index==MOUSE_BUTTON_RIGHT:
			if page=="details" and at(p).begins_with("magic"):forget_prompt(int(at(p).substr(5)))
			else:back()
		elif ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			var step=1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1
			if page=="map" and map_box.has_point(p) and not show_list:magnify(p,exp(-step*.23))
			elif page=="hud":v.width=clampf(v.width*exp(step*.14),8.,34.)
			elif page=="inspect":
				if exhibit.has_point(p):zoom_item(p,exp(-step*.20))
				else:show_item(current+step,step)
			elif page=="bag":cycle_items(step)
			elif page=="map" and show_list:map_action("next" if step>0 else "prev")
			elif page=="shop":
				if shop_request.goods.size()>1:cue("switch")
				shop_selection=posmod(shop_selection+step,shop_request.goods.size())
			elif page=="review":activate("newer" if step>0 else "older")
	else:return
	get_viewport().set_input_as_handled()
