extends "res://play/inn/company.gd"
## Inspection never invokes UseItem, CanEquip, or a merchant's confirmation.
var shop_request={}
## 批量购买：一次买几件。换货品时回到 1；成交时写回 shop_request.count，内核按此数量一次结算
var shop_count=1
var shop_selection=0:
	set(value):
		shop_selection=value
		shop_count=1
var return_page=""
var catalogue=[]
var current=0
var exhibit=Rect2()
var enlargement=1.
var displacement=Vector2.ZERO
var entry_box=Rect2()
var exhibit_age=0.
var slide=0.
var inspection_focus=""

func begin_inspection():
	if page not in ["bag","shop"]:return
	return_page=page
	inspection_focus=focus
	if page=="bag":
		catalogue=rows.duplicate()
		current=catalogue.find(selected)
	else:
		var stock=s.RShop[shop_request.shop]
		catalogue=[]
		for j in shop_request.goods:catalogue.append(stock.Item[j])
		current=shop_selection
	if current<0 or current>=catalogue.size():return
	cue("page")
	entry_box=item_origin
	reset_view()
	slide=0.
	exhibit_age=0.
	go("inspect")

func close_inspection():
	if return_page=="shop":shop_selection=current
	else:
		selected=catalogue[current]
		offset=current/5*5
		cached[kind]=selected
	go(return_page)
	if not game.still_panels and enlargement==1. and exhibit_age>.18:
		return_clock=0.
		return_rect=Rect2(exhibit.get_center()-Vector2.ONE*image_span()*.5,Vector2.ONE*image_span())
		returning_pic=item_pic(catalogue[current],true)
	focus=inspection_focus if not inspection_focus.begins_with("item") else "item"+str(selected)
	catalogue=[]
	reset_view()

func reset_view():
	displacement=Vector2.ZERO
	enlargement=1.

func show_item(j,dir):
	if catalogue.is_empty():return
	var dest=posmod(j,catalogue.size())
	if dest==current:return
	current=dest
	cue("switch")
	reset_view()
	entry_box=Rect2()
	slide=dir
	exhibit_age=0.
	armed=""
	queue_redraw()

func image_span():
	return minf(exhibit.size.x-24,exhibit.size.y-28)
func constrain_pan():
	var delta=((Vector2.ONE*image_span()*enlargement-exhibit.size)*.5).max(Vector2.ZERO)
	displacement=displacement.clamp(-delta,delta)
func zoom_item(pos,ratio):
	if not exhibit.has_point(pos):return
	var old=enlargement
	enlargement=clampf(old*ratio,1.,3.)
	if enlargement<1.025:enlargement=1.
	var off=pos-exhibit.get_center()
	displacement=off-(off-displacement)*(enlargement/old)
	constrain_pan()
	queue_redraw()
func handle_exhibit(id,pos):
	match id:
		"earlier":show_item(current-1,-1)
		"later":show_item(current+1,1)
		"zoom","object":
			if enlargement>1.:reset_view()
			else:zoom_item(pos if id=="object" else exhibit.get_center(),2.)
			cue("focus")
		_:
			if id.begins_with("mini"):
				var j=int(id.substr(4))
				show_item(j,signi(j-current))

func dossier(id):
	var it=s.Ritem[id]
	var details=[]
	var who=names.role[s.TeamList[slot]]
	match it.ItemType:
		1:
			var old=member().Equip[clampi(it.EquipType,0,1)]
			var traits=[]
			var diff=[]
			for pair in equip_fields():
				var n=it.get(pair[0])
				if n:traits.append("%s %+d"%[pair[1],n])
				var change=n-(s.Ritem[old].get(pair[0]) if old>=0 else 0)
				if change:diff.append("%s %+d"%[pair[1],change])
			if traits:details.append(["屬性","　".join(traits)])
			if old>=0 and old!=id:details.append(["換下"+item_name(old),"　".join(diff) if diff else "攻防與輕功不變"])
			var need=limits(id)
			details.append(["所需",need[0] if need[0] else "無限制"])
			details.append([who,need[1] if need[1] else "可以裝備"])
		2:
			var need=limits(id)
			details.append(["所需",need[0] if need[0] else "無限制"])
			details.append([who,need[1] if need[1] else "可以修煉"])
			details.append_array(book_gains(id,2))
			details.append(["修煉經驗",progress(id,member())[1]])
		3:
			var outcome=medicine_info(id)
			details.append([who,outcome[0] if outcome[0] else "目前無收益"])
			if outcome[1]:details.append(["超出上限",outcome[1]])
		4:
			details.append(["投擲距離","%s　%d 格"%[who,member().HidWeapon/15+1]])
			if it.AddCurrentHP:details.append(["暗器威力",str(absi(it.AddCurrentHP))])
			if it.AddPoi:details.append(["毒性",str(absi(it.AddPoi))])
		_:
			if return_page!="shop":details.append(["用途","隨劇情出示" if it.UnKnow7<=0 else "劇情物品"])
	if return_page=="shop":
		var price=s.RShop[shop_request.shop].Price[shop_request.goods[current]]
		details.push_front(["售價","%d 兩"%price])
	return details

func draw_exhibit(pic):
	var r=exhibit
	draw_rect(r,Color("081922"))
	scene_inset(r,.67)
	Binding.wash(self,r,Color("07192279"),Color("061621ac"),false)
	var t=1. if game.still_panels else 1.-pow(1.-minf(1.,exhibit_age/.235),3.)
	var span=image_span()*enlargement
	var center=r.get_center()+displacement
	var size=pic.get_size()
	var dims=size*(span/maxf(size.x,size.y))
	var dst=Rect2(center-dims*.5,dims)
	var clip=r
	if entry_box.has_area() and t<1.:
		dst=Rect2(entry_box.position.lerp(dst.position,t),entry_box.size.lerp(dst.size,t))
		clip=entry_box.merge(r)
	else:
		dst.position.x+=slide*minf(96.,span*.23)*(1.-t)
	var visible_part=dst.intersection(clip)
	if visible_part.has_area():
		var source=Rect2((visible_part.position-dst.position)*size/dst.size,visible_part.size*size/dst.size)
		var shadow=visible_part
		shadow.position.y+=minf(11.,r.end.y-visible_part.end.y)
		draw_texture_rect_region(pic,shadow,source,Color("03111b80"))
		draw_texture_rect_region(pic,visible_part,source,Color(1,1,1,.65+.35*t))
	Binding.edge(self,r,18.)
	hits["object"]=r

func paint_inspection():
	var id=catalogue[current]
	var it=s.Ritem[id]
	header("物品鑑賞",TYPES[it.ItemType]+"　%d / %d"%[current+1,catalogue.size()],"商店" if return_page=="shop" else "行囊")
	var bottom=H-150.
	var h=minf(H-674.,H*.465) if tall else bottom-165.
	exhibit=Rect2(53,135,W-106 if tall else W*.515,h)
	constrain_pan()
	draw_exhibit(item_pic(id,true))
	var x=55. if tall else exhibit.end.x+48
	var w=W-x-55
	var y=exhibit.end.y+19 if tall else exhibit.position.y+6.
	var fs=39 if tall else 43
	txt(item_name(id),x,y+24,fs,IVORY,w-140)
	side("持有 "+str(amount(id)),x,y+26,w,22,GOLD)
	Binding.rule(self,x,y+65,w,true)
	var lines=wrap_lines(Goods.intro(game.pack,id),w,25)
	for i in mini(2,lines.size()):txt(lines[i],x,y+97+36*i,25,MUTE,w)
	var info=dossier(id)
	var start=y+(155 if lines.size()>1 else 132)
	var gap=minf(52.,(bottom-109-start)/maxi(1,info.size()))
	for i in info.size():
		var cy=start+gap*(i+.5)
		var lw=clampf(brush.get_string_size(str(info[i][0]),0,-1,21).x+19,114.,w*.39)
		txt(info[i][0],x,cy,21,GOLD,lw-9)
		side(info[i][1],x+lw,cy,w-lw,23,CELADON)
	var hint="輕點或雙指縮放　左右滑動換件" if touch else "滾輪縮放　左右鍵換件"
	if enlargement>1.:hint="拖動查看細節　　%d%%"%roundi(enlargement*100)
	txt(hint,x,bottom-54,21,MUTE,w-164)
	btn("zoom","還原" if enlargement>1. else "放大",W-207,bottom-94,159,79,1,24)
	Binding.rule(self,54,bottom,W-108)
	var count=mini(5,catalogue.size())
	var step=minf((W-238)/count,122.)
	var bx=(W-count*step)*.5
	var first=clampi(current-2,0,catalogue.size()-count)
	for i in count:
		var j=i+first
		var box=Rect2(bx+i*step,bottom+10,step-5,96)
		if j==current:
			Binding.wash(self,box,Color("14303340"),Color("386658ce"),false)
			draw_line(Vector2(box.position.x,box.end.y),box.end,GOLD,2.)
			Binding.diamond(self,Vector2(box.get_center().x,box.end.y),4.,GOLD)
		art(item_pic(catalogue[j]),box.grow(-5))
		target("mini"+str(j),box)
	if catalogue.size()>1:
		btn("earlier","‹",bx-93,bottom+14,85,88,0)
		btn("later","›",W-bx+8,bottom+14,85,88,0)

func settle_item():
	# Destination is resolved after the new list has laid out and scrolled.
	if not returning_pic or not item_origin.has_area():return
	var t=clampf(return_clock/.17,0.,1.)
	var e=1.-pow(1.-t,2.4)
	var box=Rect2(return_rect.position.lerp(item_origin.position,e),return_rect.size.lerp(item_origin.size,e))
	art(returning_pic,box,.85*(1.-smoothstep(.22,1.,t)))
