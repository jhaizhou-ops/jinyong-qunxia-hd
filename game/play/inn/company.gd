extends "res://play/inn/atlas.gd"
const EquipStats=preload("res://play/folio/equip_stats.gd")
const Treasure=preload("res://play/inn/treasures.gd")
const Goods=preload("res://play/folio/items.gd")
func item_pic(id,large=false):
	var pic=Goods.picture(game.pack,id,large)
	if pic:return pic
	if id==174 or (game.pack=="original" and id in [126,127,194]):return Treasure.get_art(id)
	return Art.icons[ICON[s.Ritem[id].ItemType]]

const TYPES=["信物","裝備","秘笈","藥品","暗器","札記"]
const QuestUI=preload("res://play/quest/ui.gd")
const ICON=[5,1,7,4,2]
var slot=0
var kind=3
var selected=-1
var offset=0
var rows=[]
var person_name_for_gift=""
var origin="hud"
var cached={}
var from_details=false
var forget_index=-1
var med_preview
var item_origin=Rect2()

func amount(id):
	var j=s.ItemNumber.find(id)
	return s.ItemAmount[j] if j>=0 else 0

func team():
	var result=[]
	for n in 6:
		if s.TeamList[n]>=0:result.append(n)
	return result

func member():
	return s.Rrole[s.TeamList[slot]]

func item_name(id):
	return names.item[id] if id>=0 else "未選"

func pick_kind(which):
	if origin=="hud":game.last_category=which
	kind=which
	armed=""
	offset=0
	refresh_items(cached.get(kind,-1))

func refresh_items(which,nearest=0):
	rows=[]
	for id in s.ItemNumber:
		if id>=0 and amount(id)>0 and s.Ritem[id].ItemType==kind:
			if origin=="offer" and s.Ritem[id].UnKnow7>0:continue
			rows.append(id)
	rows.sort()
	selected=which if which in rows else (-1 if not rows else rows[clampi(nearest,0,rows.size()-1)])
	offset=maxi(0,rows.find(selected)/5*5)
	if selected>=0:cached[kind]=selected

func open_bag(source,which):
	cue("bag")
	cached=game.bag_selection
	from_details=page=="details" and source=="party"
	origin=source
	go("bag")
	pick_kind(which)

func cycle_items(sign_dir):
	if rows.size()<=5:return
	cue("page")
	offset=posmod(offset/5+sign_dir,ceili(rows.size()/5.))*5
	selected=rows[offset]
	armed=""
	cached[kind]=selected

func draw_team(x,y,w,height):
	var slots=team()
	var dx=minf(w/slots.size(),maxf(156.,w*.28))
	var start=x
	# Single companions never stretch to a full-width portrait tile.
	if slots.size()<3:
		dx=minf(w/slots.size(),204.)
		if w-dx*slots.size()>208:
			var a=x+dx*slots.size()+28
			var end=x+w
			var r=member()
			txt("當前人物",a,y+34,21,MUTE,end-a)
			txt(names.role[s.TeamList[slot]],a,y+79,31,GOLD,end-a)
			txt("等級 %d    體力 %d"%( [r.Level,r.PhyPower] ),a,y+123,21,CELADON,end-a)
	for i in slots.size():
		var m=slots[i]
		var id=s.TeamList[m]
		var r=s.Rrole[id]
		var cell=Rect2(start+dx*i,y,dx-5,height)
		var active=slot==m
		Binding.wash(self,cell,Color("16433e45") if active else Color("08192422"),Color("276860d0") if active else Color("061822cd"),false)
		var pic=Art.face(r.HeadNum,game.pack)
		if pic:art(pic,Rect2(cell.position.x+3,y+2,dx-11,height-66))
		else:mid(names.role[id].left(1),cell.position.x,y+(height-66)*.5,cell.size.x,42,GOLD)
		mid(names.role[id],cell.position.x+4,cell.end.y-48,cell.size.x-8,23,GOLD if active else IVORY)
		mid("%d / %d"%[r.CurrentHP,r.MaxHP],cell.position.x+3,cell.end.y-22,cell.size.x-6,19,RED if r.CurrentHP<r.MaxHP*.5 else MUTE)
		if active:
			draw_line(Vector2(cell.position.x,cell.end.y),cell.end,GOLD,2.,true)
			Binding.diamond(self,Vector2(cell.get_center().x,cell.end.y),4.,GOLD)
		target("person"+str(m),cell)

func paint_party():
	header("同行","%d / 6 人"%team().size())
	if game.can_part(slot):
		btn("part","離隊",W-486,27,134,76)
	var r=member()
	var x=53. if tall else W*.388
	var w=W-x-53.
	var y=132.
	var ph=minf(H*.22,304.) if tall else H-185.
	var photo=Rect2(50,y,W-100 if tall else x-81,ph)
	var base=photo.end.y+14 if tall else y
	scene_inset(photo,.84)
	Binding.wash(self,photo,Color("081c2300"),Color("071820f4"),tall)
	var image_rect=Rect2(54,y,photo.size.x*.47,ph) if tall else Rect2(57,y+10,photo.size.x-14,ph-125)
	draw_actor(Art.face(r.HeadNum,game.pack),image_rect,r.HeadNum)
	var nx=photo.get_center().x if tall else 60
	var nw=photo.end.x-nx-9
	var ny=photo.get_center().y-23 if tall else photo.end.y-93
	mid(names.role[s.TeamList[slot]],nx,ny,nw,45,IVORY,true)
	mid("等級 %d　 資質 %d"%[r.Level,r.Aptitude],nx,ny+56,nw,24,GOLD,true)
	Binding.edge(self,photo,17.)
	draw_team(x,base,w,151)
	var t=base+187.
	for i in 2:
		var current=[r.CurrentHP,r.CurrentMP][i]
		var cap=[r.MaxHP,r.MaxMP][i]
		var bx=x+i*(w*.52)
		txt(["生命","內力"][i],bx,t,22,MUTE)
		side("%d / %d"%[current,cap],bx,t,w*.48,25,IVORY)
		bar(bx+4,t+24,w*.48-4.,float(current)/maxi(cap,1),[RED,CELADON][i])
	t+=66
	var gear=EquipStats.bonuses(r,s.Ritem)
	for i in 4:
		var bx=x+i*w*.25
		txt(["攻擊","防禦","輕功","御劍"][i],bx,t,21,MUTE)
		var raw_stat=[r.Attack,r.Defence,r.Speed,r.Sword][i]
		if i<3 and gear[i]!=0:
			EquipStats.paint(self,brush,Rect2(bx+48,t-17,w*.25-69,34),str(raw_stat),gear[i],27,GOLD)
		else:side(raw_stat,bx,t,w*.25-21,27,GOLD)
	var magic=[]
	for i in 10:
		if r.Magic[i]>0:magic.append("%s %d"%[names.magic[r.Magic[i]],r.MagLevel[i]/100+1])
	var book=r.PracticeBook
	var detail="尚未選擇" if book<0 else item_name(book)+"   "+progress(book,r)[1]
	var info=[["體況","體力 %d    受傷 %d    中毒 %d"%[r.PhyPower,r.Hurt,r.Poison]],["裝備",item_name(r.Equip[0])+"   /   "+item_name(r.Equip[1])],["武功","　".join(magic.slice(0,3)) if magic else "尚無"],["修煉",detail]]
	var gap=minf((H-155-t)/4,85.)
	for i in 4:
		t+=gap
		line(x,t-gap*.5,w)
		txt(info[i][0],x,t,22,MUTE)
		side(info[i][1],x+82,t,w-82,24,CELADON if i==3 else IVORY)
	## 属性区不当按钮：整块看不出能点，玩家连点两下会误进人物誌（12-19 玩家反馈）；人物誌只从「詳情」按钮进
	for j in 5:
		btn(["detailsBtn","treat","medicine","gear","train"][j],["詳情","醫療","用藥","換裝","修煉"][j],x+j*w/5,H-126,w/5,82,2 if j==4 else 1,25)

func paint_details():
	header("人物誌")
	var r=member()
	draw_actor(Art.face(r.HeadNum,game.pack),Rect2(225,24,79,79),r.HeadNum)
	txt(names.role[s.TeamList[slot]],317,68,26,GOLD,W-524 if not navigating() else W-665)
	var a=["等級","經驗","體力","資質","攻擊","防禦","輕功","武學","醫療","解毒","用毒","抗毒","拳掌","御劍","耍刀","特殊","暗器","受傷","中毒","內力","品德","聲望"]
	var b=[r.Level,r.Exp,r.PhyPower,r.Aptitude,r.Attack,r.Defence,r.Speed,r.Knowledge,r.Medcine,r.MedPoi,r.UsePoi,r.DefPoi,r.Fist,r.Sword,r.Knife,r.Unusual,r.HidWeapon,r.Hurt,r.Poison,r.CurrentMP,r.Ethics,r.Repute]
	var gear=EquipStats.bonuses(r,s.Ritem)
	var width=W-110.
	var cols=4 if tall else 6   ## 22 项：横屏 6 列仍 4 行，竖屏 4 列 6 行
	var rows=ceili(a.size()/float(cols))
	var step=width/cols
	var gap=minf(94.,(H-250)*.09) if tall else minf(83.,(H-220)*.124)
	for i in a.size():
		var x=57+(i%cols)*step
		var y=154+floori(i/float(cols))*gap
		txt(a[i],x,y,22,MUTE)
		if i>=4 and i<=6 and gear[i-4]!=0:
			EquipStats.paint(self,brush,Rect2(x+50,y-17,step-76,34),str(b[i]),gear[i-4],26,GOLD)
		else:side(b[i],x,y,step-26,26,RED if i in [17,18] and b[i]>0 else GOLD)
		line(x,y+gap*.45,step-25)
	var top=154+gap*rows
	txt("所習武功",55,top,28,GOLD)
	if r.Magic[0]>0:txt("長按武功可遺忘" if touch else "右鍵武功可遺忘",200,top,20,MUTE)
	side("內力  "+["陰","陽","調和"][clampi(r.MPType,0,2)],55,top,width,22,MUTE)
	var count=0
	var row=minf(94.,(H-157-top)/5.3)
	for i in 10:
		if r.Magic[i]<=0:continue
		var x=55+count%2*(width+22)*.5
		var y=top+row*(1.+count/2)
		var w=width*.5-19
		var level=r.MagLevel[i]/100+1
		Binding.diamond(self,Vector2(x+5,y),4.,CELADON)
		txt(names.magic[r.Magic[i]],x+20,y,24,IVORY,w-101)
		side("%d 級"%level,x,y,w,21,CELADON)
		target("magic"+str(i),Rect2(x-6,y-row*.46,w+12,row*.92))   ## 遺忘功法：長按、右鍵，或鍵盤選中後確認
		count+=1
	if not count:mid("尚未習得武功",55,top+row*2,width,25,MUTE)
	if team().size()>1:
		btn("rolePrev","上一位",46,H-128,151,82,1,23)
		btn("roleNext","下一位",202,H-128,151,82,1,23)
	btn("train","選擇秘笈",W-260,H-128,204,83,2)

## 遺忘功法（jhz 12-19）：二次確認後從 Magic/MagLevel 移除，後面的依次前移不留空格；只在場景、大地圖的人物誌裡，戰鬥中進不來
func forget_magic(i):
	var r=member()
	if i<0 or i>=10 or r.Magic[i]<=0:return ""
	var gone=names.magic[r.Magic[i]]
	for j in range(i,9):
		r.Magic[j]=r.Magic[j+1]
		r.MagLevel[j]=r.MagLevel[j+1]
	r.Magic[9]=0
	r.MagLevel[9]=0
	return gone

## KysFix F19：装备按各人身上实际装着的人数显示（同一件可多人各装一件，人数不超过持有件数）；F28：秘笈同样按本数
func holder_text(id):
	var it=s.Ritem[id]
	if it.ItemType in [1,2] and KysFix.on:
		var users=KysMenu.users_of(s,id)
		var head="持有  %d"%amount(id)
		if users.size()==1:return head+"　"+names.role[users[0]]+" 使用中"
		if users.size()>1:return head+"　%d 人使用中"%users.size()
		return head
	return "持有  %d"%amount(id) if it.User<0 else names.role[it.User]+" 使用中"

## 当前选中的人是否已装着这件、正在修这本
func using(id):
	var r=s.Rrole[s.TeamList[slot]]
	return r.Equip.has(id) if s.Ritem[id].ItemType==1 else r.PracticeBook==id

## 给当前选中的人换上这件时要从谁身上转（-1 = 不用转）
func transfer_from(id):
	var it=s.Ritem[id]
	if it.ItemType in [1,2] and KysFix.on:
		if using(id):return -1
		return KysMenu.transfer_donor(s,id)
	return it.User

## 秘笈修成的收益（jhz 12-20「武功秘籍的加成咱们在面板上现在看不出来」）。口径照内核 CheckBook / EatOneItem：
## 带武功的书每升一级结算一次 Add*；只加属性的书每修成一次结算一次；内力属性只有 ChangeMPType 为 2 时变为陰陽調和，
## 左右互搏只有 AddAttTwice 为 1 时习得（这两项不随次数叠加）。上限截断不在文字里展开
const BOOK_GAINS=[["AddMaxHP","生命上限"],["AddCurrentHP","生命"],["AddMaxMP","內力上限"],["AddCurrentMP","內力"],["AddPhyPower","體力"],["AddAttack","攻擊"],["AddDefence","防禦"],["AddSpeed","輕功"],["AddMedcine","醫療"],["AddMedPoi","解毒"],["AddUsePoi","用毒"],["AddDefPoi","抗毒"],["AddFist","拳掌"],["AddSword","御劍"],["AddKnife","耍刀"],["AddUnusual","特殊"],["AddHidWeapon","暗器"],["AddKnowledge","武學常識"],["AddEthics","品德"],["AddAttPoi","攻擊帶毒"],["AddPoi","中毒"]]
## 装备在战斗里生效的加成：攻防轻（原文）；KysFix F23 开时再加拳掌、御剑、耍刀、特殊、攻击带毒（与内核 equip_add 同字段）
func equip_fields():
	var f=[["AddAttack","攻擊"],["AddDefence","防禦"],["AddSpeed","輕功"]]
	if KysFix.on:f+=[["AddFist","拳掌"],["AddSword","御劍"],["AddKnife","耍刀"],["AddUnusual","特殊"],["AddAttPoi","攻擊帶毒"]]
	return f

func book_gains(id,chunk=99):
	var it=s.Ritem[id]
	var rows=[]
	if it.Magic>0:rows.append(["習得",names.magic[it.Magic]])
	var gains=[]
	for pair in BOOK_GAINS:
		var n=it.get(pair[0])
		if n:gains.append("%s %+d"%[pair[1],n])
	## 一行最多 chunk 项，多的另起一行（标签留空），免得一行塞满被压成小字
	for k in range(0,gains.size(),chunk):
		rows.append([("每修成一級" if it.Magic>0 else "每修成一次") if k==0 else "","　".join(gains.slice(k,k+chunk))])
	var extra=[]
	if it.ChangeMPType==2:extra.append("內力轉為陰陽調和")
	if it.AddAttTwice==1:extra.append("習得左右互搏")
	if extra:rows.append(["修成後","　".join(extra)])
	return rows

## 把 book_gains 的各行拆成整项（「每修成一級　攻擊 +3」「防禦 +3」……），按宽度一行装几项算几项
func pack_gains(rows,width,fs):
	var tokens=[]
	for row in rows:
		var parts=str(row[1]).split("　")
		for k in parts.size():
			var head=(row[0]+"　") if k==0 and row[0]!="" else ""
			tokens.append(head+parts[k])
	if tokens.is_empty():return ["修成後無屬性變化"]
	var lines=[]
	var cur=""
	for tk in tokens:
		var trial=tk if cur=="" else cur+"　"+tk
		if cur!="" and brush.get_string_size(trial,HORIZONTAL_ALIGNMENT_LEFT,-1,fs).x>width:
			lines.append(cur)
			cur=tk
		else:cur=trial
	lines.append(cur)
	return lines

func progress(id,r):
	var it=s.Ritem[id]
	var lv=0
	for j in 10:
		if it.Magic>0 and r.Magic[j]==it.Magic:lv=r.MagLevel[j]/100+1
	if lv>=10:return [1.,"已臻化境"]
	if KysMenu.is_starter(id,it):
		return [0.,"修煉即習得第一級"] if lv==0 else [1.,"已學會　勝後可進階"]
	if it.Magic<=0 and it.ItemType==2 and not KysBattle.book_has_gain(r,it):return [1.,"屬性已滿　修煉無益"]
	var need=maxi(lv,1)*it.NeedExp*(7-r.Aptitude/15)
	return [float(r.ExpForBook)/maxi(1,need),"%d / %d　%s"%[r.ExpForBook,need,"戰後可結算" if r.ExpForBook>=need else "尚差 %d"%[need-r.ExpForBook]]]

# Read-only counterpart of KysMenu.CanEquip. That routine can trigger an irreversible choice.
func limits(id):
	var it=s.Ritem[id]
	var r=member()
	var unmet=[]
	var req=[]
	for pair in [["MP","內力"],["Attack","攻擊"],["Speed","輕功"],["UsePoi","用毒"],["Medcine","醫療"],["MedPoi","解毒"],["Fist","拳掌"],["Sword","御劍"],["Knife","耍刀"],["Unusual","特殊"],["HidWeapon","暗器"],["Aptitude","資質"]]:
		var need=it.get("Need"+pair[0])
		if need==0:continue
		## KysFix F22：内力门槛看内力上限，与内核 CanEquip 一致
		var mp_field="MaxMP" if KysFix.on else "CurrentMP"
		var val=r.get(mp_field if pair[0]=="MP" else pair[0])
		var label=("內力上限" if KysFix.on else "內力") if pair[0]=="MP" else pair[1]
		req.append(pair[1]+(" ≤ " if need<0 else " ")+str(absi(need)))
		if signi(need)*val<need:unmet.append(label+str(val)+(" 過高" if need<0 else " 不足"))
	if it.NeedMPType in [0,1]:
		req.append(["陰性內力","陽性內力"][it.NeedMPType])
		if r.MPType<2 and r.MPType!=it.NeedMPType:unmet.append("內力屬性不合")
	if not KysMenu.role_allowed(s,s.TeamList[slot],id):unmet.append("限"+names.role[it.OnlyPracRole])
	var count=0
	var known=false
	for i in 10:
		if r.Magic[i]>0:count+=1
		if r.Magic[i]==it.Magic and r.MagLevel[i]<900:known=true
	if count==10 and it.Magic>0:unmet.append("武功已滿十門")
	if known:unmet.clear()
	if KysMenu.woman_barred(s,s.TeamList[slot],id):unmet.append("女子不宜")   ## KysFix F26
	if (using(id) if it.ItemType in [1,2] and KysFix.on else it.User==s.TeamList[slot]):unmet=["正在使用"]
	return ["　".join(req),"　".join(unmet)]

func medicine_info(id):
	if med_preview==null:med_preview=KysBattle.new(KysSave.new(),null,null)
	# Run the actual medicine calculation against an isolated copy of one role.
	var buf=PackedByteArray()
	buf.resize(KysRecords.Role.SIZE)
	var r=member()
	r.serialize(buf,0)
	var n=KysRecords.Role.new()
	n.deserialize(buf,0)
	med_preview.save.Rrole=[n]
	med_preview.save.Ritem=s.Ritem
	med_preview.EatOneItem(0,id)
	var result=[]
	var missed=[]
	var i=s.Ritem[id]
	for p in [["CurrentHP","生命"],["CurrentMP","內力"],["PhyPower","體力"],["Poison","中毒"],["Hurt","受傷"],["MaxHP","生命上限"],["MaxMP","內力上限"],["Attack","攻擊"],["Speed","輕功"],["Defence","防禦"],["Medcine","醫療"],["UsePoi","用毒"],["MedPoi","解毒"],["DefPoi","抗毒"],["Fist","拳掌"],["Sword","御劍"],["Knife","耍刀"],["Unusual","特殊"],["HidWeapon","暗器"],["Knowledge","武學"],["Ethics","品德"],["AttPoi","帶毒"],["AttTwice","左右互搏"],["MPType","內力屬性"]]:
		var diff=n.get(p[0])-r.get(p[0])
		if diff:result.append("%s %d → %d"%[p[1],r.get(p[0]),n.get(p[0])])
		if p[0] in ["CurrentHP","CurrentMP","PhyPower"]:
			var excess=i.get("Add"+p[0])-diff
			if excess>0:missed.append(p[1]+"溢出 "+str(excess))
	return ["　".join(result),"　".join(missed)]

func previous_item():
	if kind==2:return member().PracticeBook
	return member().Equip[clampi(s.Ritem[selected].EquipType,0,1)]

func paint_bag():
	var gift=origin=="offer"
	if kind==5 and (origin!="hud" or not QuestUI.on()):pick_kind(3)
	header("出示物品" if gift else ("行囊" if origin=="hud" else ["信物","換裝","修煉","用藥","暗器"][kind]),"交給眼前的人" if gift else "銀兩  %d"%amount(174))
	if not gift:
		var tabs=QuestUI.tab_count() if origin=="hud" else 5   ## 札記只在場景打開的行囊裡（換裝、修煉等入口標題按 kind 取名）
		for i in tabs:
			var dx=(W-96)/float(tabs)
			var bx=48+i*dx
			if kind==i:Binding.mark(self,Rect2(bx+6,119,dx-12,69))
			btn("cat"+str(i),TYPES[i],bx,117,dx,74,0,26)
		if kind==5:
			QuestUI.paint_journal(self)
			return
	var top=132 if gift else 202
	var lw=W-100 if tall else W*.295
	var x=52. if tall else lw+88.
	var w=W-x-50.
	var visible_count=mini(5,rows.size()-offset)
	var used_lines=3 if rows.size()>5 else ceili(visible_count/2.)
	var y=top+(used_lines*79+37 if tall else 10)
	if tall:Binding.rule(self,x,y-18,w,true)
	if not rows:
		art(Art.icons[ICON[kind]],Rect2(W*.5-75,H*.45-65,150,150),.7)
		mid("尚未攜帶"+TYPES[kind],50,H*.45+133,W-100,28,MUTE)
		return
	inspect_button()
	var step= minf((H-top-137)/5,88.)
	for j in 5:
		var row=offset+j
		if row>=rows.size():break
		var id=rows[row]
		var r=Rect2(50+(j%2)*lw*.5,top+(j/2)*79,lw*.5-5,76) if tall else Rect2(50,top+j*step,lw,step-2)
		if id==selected:
			Binding.mark(self,r)
		else:line(r.position.x+11,r.end.y,r.size.x-20)
		var icon=Rect2(r.position+Vector2(9,9),Vector2(51,51))
		if id==selected:item_origin=icon
		art(item_pic(id),icon)
		txt(item_name(id),r.position.x+67,r.get_center().y,25,GOLD if id==selected else IVORY,r.size.x-130)
		if amount(id)>1:side("×"+str(amount(id)),r.end.x-71,r.get_center().y,60,19)
		target("item"+str(id),r)
	if rows.size()>5:
		var cx=50+lw*.5 if tall else 50.
		var cy=top+158 if tall else H-122
		btn("prev","‹",cx,cy,lw*.23,76,1,32)
		btn("next","›",cx+lw*.26,cy,lw*.23,76,1,32)
		if not tall:side("%d / %d"%[offset/5+1,ceili(rows.size()/5.)],cx,cy+38,lw-6,22,MUTE)
	var it=s.Ritem[selected]
	var info=Goods.intro(game.pack,selected)
	if not tall:draw_line(Vector2(x-19,top),Vector2(x-19,H-60),LINE,1.25)
	txt(item_name(selected),x,y+18,33,GOLD,w*.6)
	side(holder_text(selected),x+w*.6,y+18,w*.4,22,CELADON)
	if kind in [0,4]:
		var cy=(H-205+y+68)*.5
		var size=minf(H-205-y-67,462 if tall else 384)
		item_origin=Rect2(x+(w-size)*.5,cy-size*.5,size,size)
		art(item_pic(selected,true),item_origin)
		target("examine",item_origin)
		if gift:txt("交予　"+person_name_for_gift,x,H-87,25,GOLD,w-250)
		mid(info,x,H-192,w,25,IVORY)
		var hint="戰鬥時可使用" if kind==4 else ("物品交由對方辨認" if gift else "與人物交談後，可在對話中出示")
		mid(hint,x,H-150,w,22,MUTE)
		if gift:btn("deliver","交給對方",x+w-234,H-130,234,84,2)
		return
	var inset_y=clampf(H-y-529,0,265)
	if inset_y>64:
		item_origin=Rect2(x,y+48,inset_y,inset_y)
		art(item_pic(selected,true),item_origin)
		target("examine",item_origin)
		var desc=wrap_lines(info,w-inset_y-30,24)
		for j in mini(4,desc.size()):txt(desc[j],x+inset_y+22,y+48+inset_y*.5+(j-(desc.size()-1)*.5)*34,24,MUTE,w-inset_y-28)
	y+=inset_y
	draw_team(x,y+56,w,152)
	var can=true
	if kind==3:
		var effects=medicine_info(selected)
		can=effects[0]!=""
		txt("預計　"+effects[0] if can else "當前服用沒有收益",x,y+249,26,CELADON if can else RED,w)
		txt(effects[1] if effects[1] else ("服用將消耗一份" if can else "請選擇其他隊友或藥品"),x,y+304,23,RED if effects[1] else MUTE,w)
	else:
		var lim=limits(selected)
		can=lim[1]==""
		var shift=0
		txt("所需　"+(lim[0] if lim[0] else "無限制"),x,y+241,22,MUTE,w)
		if kind==2:
			var lines=pack_gains(book_gains(selected),w,22).slice(0,2)   ## 按整项装行，不在一项中间断开；最多两行，下面跟着下移
			for j in lines.size():txt(lines[j],x,y+272+j*28,22,CELADON,w)
			shift=(lines.size()-1)*28
			var pr=progress(selected,member())
			txt("修煉經驗",x,y+309+shift,22,IVORY)
			side(pr[1],x+140,y+309+shift,w-140,22,GOLD)
			bar(x,y+333+shift,w,pr[0],CELADON)
		else:
			var prior=previous_item()
			var gains=[]
			for p in equip_fields():
				var dv=it.get(p[0])-(s.Ritem[prior].get(p[0]) if prior>=0 else 0)
				if dv or p[0] in ["AddAttack","AddDefence","AddSpeed"]:gains.append("%s %+d"%[p[1],dv])
			txt(("目前空置" if prior<0 else "換下 "+item_name(prior))+"　　"+"　".join(gains),x,y+291,23,CELADON,w)
		txt(lim[1] if not can else ("將從"+names.role[transfer_from(selected)]+"轉交" if transfer_from(selected)>=0 else "符合條件"),x,minf(y+363+shift,H-91.),23,RED if not can else CELADON,w if not can else w-229)
	if can:
		var text=["","換上裝備","開始修煉","服用一份"][kind]
		if armed!="":text="確認"+["","換裝","修煉","服用"][kind]
		btn("use",text,x+w-218,H-128,218,81,2)
		if touch and (H-y>507 or kind==3):txt("再點同一人確認" if armed!="" else "點選頭像預覽",x,H-88,21,MUTE,w-235)

func inspect_button():
	var nav=navigating() or (world and get("itinerary"))
	var x=W-(503 if nav else 348)
	if nav and tall:x=W-487
	btn("inspect","鑑賞" if touch else "鑑賞  I",x,28,137,76,1,23)
