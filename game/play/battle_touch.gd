extends "res://play/battle_panel.gd"
## The thumb zone keeps primary movement and attack to the right.
## IDs remain the original DOS order, independently of physical placement.
var compact=false
var use_box=Rect2()
var previous_box=Rect2()
var next_box=Rect2()
var left=0.
var free=0.
var top=0.
var utility_width=0.
var primary_width=0.
var contact_start=0.

func layout():
	if not stage.touch:
		super.layout()
		return
	var pad=stage.safe
	var w=stage.extent.x-pad.x-pad.z-24.
	compact=w<1090.
	var h=440. if compact else 222.
	if mode in ["pick","confirm"]:h=300. if compact else 204.
	if mode=="dialog":h=224.
	get_parent().position=Vector2(pad.x+12.,stage.extent.y-h-pad.w-12.)
	size=Vector2(w,h)
	get_parent().size=size
	rows.clear()
	left=19. if compact else clampf(w*.322,382.,440.)
	free=w-left-18.
	top=210. if compact else 12.
	primary_width=floorf(minf(free*.204,185.))
	utility_width=floorf((free-2.*primary_width-14.)*.25)
	use_box=Rect2()
	previous_box=Rect2()
	next_box=Rect2()
	undo_box=Rect2()
	if mode=="status" or (mode in ["book","pack"] and retreat>SIZE):
		previous_box=Rect2(left,h-90.,70.,70.)
		next_box=Rect2(left+78.,h-90.,70.,70.)
	if mode=="pack" and retreat>0:use_box=Rect2(w-325.,h-91.,152.,72.)
	if mode=="menu" and slot>=0 and stage.battle.Brole[slot].Acted==2:
		undo_box=Rect2(211.,133.,153.,61.) if compact else Rect2(21.,h-84.,133.,64.)
	if mode=="pick" and stage.command!=0 and stage.targeting.candidates.size()>1:
		next_box=Rect2(w-344.,h-92.,135.,72.) if not compact else Rect2(w-188.,113.,164.,75.)
	for i in controls.size():
		var b=controls[i]
		var box=Rect2()
		match mode:
			"menu":
				if i<2:box=Rect2(w-18.-(2-i)*primary_width,top+2.,primary_width-1.,h-top-19.)
				else:
					var j=i-2
					var stride=(h-top-12.)*.5
					box=Rect2(left+j%4*utility_width,top+int(j/4)*stride,utility_width-1.,stride-1.)
			"pick","confirm","dialog":
				if compact or mode=="dialog":
					var half=(free-12.)*.5
					box=Rect2(left+(1-i)*(half+12.),h-94.,half,76.)
				else:
					box=Rect2(w-200.,14.+(1-i)*87.,181.,82.)
			"status":
				box=Rect2(w-164.,h-91.,146.,72.)
			_:
				if i==retreat:box=Rect2(w-164.,h-91.,146.,72.)
				else:
					var visible_count=clampi(retreat-page*SIZE,1,SIZE)
					var stride=(free+6.)/visible_count
					box=Rect2(left+i%SIZE*stride,top+6.,stride-6.,h-top-107.)
		rows.append(box)
		b.visible=mode not in ["book","pack"] or i==retreat or int(i/SIZE)==page
		b.position=box.position
		b.size=box.size
		b.mouse_filter=Control.MOUSE_FILTER_IGNORE
	prev_btn.visible=false
	next_btn.visible=false
	if compact:
		if mode in ["pick","confirm","dialog"]:surface(w*.78,h,Rect2())
		else:surface(w,229.,Rect2(3,6,207,201))
	else:surface(left+70.,h*1.22,Rect2(1.,10.,182.,176.))
	queue_redraw()

func press_at(location):
	contact_start=stage.clock
	clicked=-1
	for i in rows.size():
		if controls[i].visible and rows[i].has_point(location):
			clicked=i
			if mode=="book" and i<retreat:selected=i
			break
	queue_redraw()

func held_preview(location):
	return mode=="book" and clicked>=0 and clicked<retreat and rows[clicked].has_point(location) and stage.clock-contact_start>=23.

func release_press():
	if clicked>=0:
		clicked=-1
		queue_redraw()

func choose_at(location):
	if inspect_at(location):return
	if previous_box.has_area() and previous_box.has_point(location):
		turn(-1)
		return
	if next_box.has_area() and next_box.has_point(location):
		if mode=="pick":stage.next_target(1)
		else:turn(1)
		return
	if use_box.has_area() and use_box.has_point(location):
		if selected<retreat:activate(selected)
		return
	if undo_box.has_area() and undo_box.has_point(location):
		stage.go_back()
		return
	for i in rows.size():
		if not controls[i].visible or not rows[i].has_point(location):continue
		if i in disabled:
			stage.feedback=stage.hint(i,true) if mode=="menu" else ""
			stage.tip_time=stage.clock+105.
			return
		if mode=="menu" and i==9 and (stage.feedback!="再次點選自動，交由全隊出戰" or stage.clock>=stage.tip_time):
			stage.feedback="再次點選自動，交由全隊出戰"
			stage.tip_time=stage.clock+115.
			return
		if mode=="pack" and i!=retreat:
			selected=i
			note("turn")
			queue_redraw()
			return
		if mode=="pick" and i==0 and not stage.targeting.enabled:return
		activate(i)
		return

func _gui_input(ev):
	if not stage.touch:
		super._gui_input(ev)
		return
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index==MOUSE_BUTTON_LEFT:choose_at(ev.position)
		elif ev.button_index==MOUSE_BUTTON_RIGHT:stage.go_back()
		elif ev.button_index==MOUSE_BUTTON_WHEEL_DOWN:turn(1)
		elif ev.button_index==MOUSE_BUTTON_WHEEL_UP:turn(-1)
		accept_event()

func thumb_command(i):
	var box=rows[i]
	var enabled=i not in disabled
	var pressed=i==clicked
	var chosen=i==selected and enabled
	var center=box.get_center()
	var scale0=.91 if pressed else 1.
	if i>=2:
		var p=center+Vector2(0.,-14.)
		if chosen or pressed:stroke(box.grow(-3.),1,.81)
		icon(i,p,(49. if compact else 46.)*scale0,enabled)
		caption(Rect2(box.position.x,center.y+11.,box.size.x,32),labels[i],23,PAPER if enabled else Color("91a2a3"),1,true)
		if (i-2)%4!=3:
			line(Vector2(box.end.x,center.y-25),Vector2(box.end.x,center.y+25),Color(EDGE,.22))
		return
	var p=center-Vector2(0.,19.)
	var radius=minf(box.size.x*.405,box.size.y*.303)
	var hue=GOLD if i==1 else AQUA
	if not enabled:hue=Color("718588")
	# A chased metal rim around the two large thumb actions. The surrounding
	# rectangle remains a full hit surface, including the lettering.
	Binding.disc(self,p,radius,Color("091721"))
	for j in 12:
		var t=j/11.
		Binding.disc(self,p,radius*(1.-t*.85),Color(hue,.029 if enabled else .009))
	Binding.arc(self,p,radius*.95,0,TAU,96,Color(hue,.48),1.1)
	Binding.arc(self,p,radius*1.047,0,TAU,96,Color(hue,.29),1.1)
	for j in 4:
		var a=PI*.5*j
		Binding.arc(self,p,radius,a+.11,a+1.458,28,Color(hue,.92 if enabled else .48),2.1)
		jewel(p+Vector2.from_angle(a)*radius,4.,hue)
	if chosen:
		var progress=clampf(light_time/.23,.0,1.)
		Binding.arc(self,p,radius*1.047,-2.8,-2.8+TAU*(.18+progress*.64),72,Color(PAPER,.76),1.7)
		scale0+=sin(progress*PI)*.064
	icon(i,p,radius*1.58*scale0,enabled)
	var cap=Rect2(center.x-box.size.x*.5,p.y+radius*.81,box.size.x,54.)
	stroke(cap,0 if i==1 and enabled else 1,1. if enabled else .37)
	caption(cap,labels[i],27,INK if i==1 and enabled else PAPER if enabled else FADE,1,true)

func tray_identity(r,unit):
	if compact:
		portrait_title(Rect2(208,40,171,112),r,unit,true)
		if not undo_box.has_area():
			caption(Rect2(208,151,170,30),role_state(r,unit),18,AQUA)
		vital_set(r,399.,63.,size.x-427.,43.,18)
		hair(205.,20.,size.x-20.)
	else:
		portrait_title(Rect2(181.,9. if size.y<215. else 14.,left-198.,108.),r,unit)
		vital_set(r,160.,size.y-89.,left-178.,27.,16)
		if not undo_box.has_area():
			caption(Rect2(18.,size.y-39.,124.,29.),role_state(r,unit),17,AQUA,1,true)
		line(Vector2(left-7.,21.),Vector2(left-7.,size.y-21.),Color(EDGE,.62))

func tray_target():
	var info=stage.target_details()
	var magic=stage.command==1 and stage.magic_index>=0
	var x=left+10.
	if not stage.targeting.forecast.rows.is_empty():
		var reserve=194. if compact else 359. if next_box.has_area() else 198.
		var usable=free-reserve
		var art=98. if usable>=476. else 0.
		var head=free-(20. if compact else 208.)
		caption(Rect2(x,12.,head*.44,39.),info[0],27,GOLD,0,true)
		caption(Rect2(x+head*.44,13.,head*.56,38.),info[1],18,FADE,0)
		if art>0.:
			if magic:set_motif(Rect2(x-5.,68.,art,art))
			else:icon(5,Vector2(x+art*.45,117.),64.)
		forecast_title(Rect2(x+art,52.,usable-art-9.,32.))
		loss_preview(Rect2(x+art-7.,88.,usable-art,93.))
		if next_box.has_area():action_plate(next_box,"換落點" if stage.targeting.area==3 else "換目標")
		action_plate(rows[0],confirm_word(),true)
		action_plate(rows[1],labels[1])
		return
	var space=free-(192. if compact else 201.)
	if next_box.has_area() and not compact:space-=140.
	var art=minf(119.,space*.235)
	var heading_space=free-(36. if compact else 207.)
	caption(Rect2(x,18.,heading_space*.46,44.),info[0],31,GOLD,0,true)
	caption(Rect2(x+heading_space*.46,20.,heading_space*.54,40.),info[1],19,FADE,0)
	if magic:set_motif(Rect2(x-8.,65.,art,art))
	else:icon(clampi(stage.command,0,9),Vector2(x+art*.41,120.),art*.73)
	x+=art+8.
	var span=space-art-19.
	caption(Rect2(x,66.,span,38),info[2],22,PAPER,0,true)
	caption(Rect2(x,107.,span,30),info[3],20,AQUA)
	caption(Rect2(x,141.,span,28),info[4],17,FADE)
	if compact:caption(Rect2(x,170.,span,28),"雙指縮放  ·  拖動平移",16,FADE)
	if next_box.has_area():action_plate(next_box,"換目標")
	action_plate(rows[0],confirm_word(),true,stage.targeting.enabled)
	action_plate(rows[1],labels[1])

func tray_status(r):
	var all=stats(r)
	var gear=EquipStats.bonuses(r,stage.battle.save.Ritem)
	var stride=free*.25
	var gap=30.
	for j in all.size():
		var x=left+j%4*stride
		var y=top+int(j/4)*gap
		var c=Color("ff9874") if j in [2,3] and all[j][1]>0 else PAPER
		caption(Rect2(x+9.,y,stride*.5,27),all[j][0],18,FADE)
		if j<2 and gear[j]!=0:
			EquipStats.paint(self,regular,Rect2(x+52.,y,stride-70.,27),str(all[j][1]),gear[j],20,c)
		else:caption(Rect2(x+stride*.5,y,stride*.5-18.,27),all[j][1],20,c,2)
	var detail=stage.role_traits(r)
	caption(Rect2(left+156.,size.y-83.,free-315.,50),page_word()+"   "+(detail if detail!="" else "滑動切換人物"),18,AQUA,1)
	chevron(previous_box,false)
	chevron(next_box,true)
	action_plate(rows[retreat],labels[retreat])

func tray_book():
	var count=clampi(retreat-page*SIZE,0,SIZE)
	var special=mode=="book" and count==1
	if retreat==0:
		icon(5,Vector2(left+free*.32,top+84.),78.,false)
		caption(Rect2(left+free*.42,top+53.,free*.54,55.),"沒有可用的藥品或暗器",23,FADE,0,true)
	for i in controls.size():
		if not controls[i].visible or i==retreat:continue
		var a=labels[i].split("　")
		var rect=rows[i]
		var pos=rect.position
		var width=rect.size.x
		var hot=i==selected
		if special:
			stroke(rect,1,.85)
			set_motif(Rect2(pos.x+14.,pos.y-4.,rect.size.y+8.,rect.size.y+8.))
			var start=pos.x+rect.size.y+31.
			caption(Rect2(start,pos.y+9.,width*.44,43.),a[0],31,PAPER,0,true)
			caption(Rect2(start,pos.y+49.,width*.45,34.),a[1]+"   ·   "+spell(values[i]),19,GOLD)
			progress_line(Rect2(start-24.,pos.y,width*.4,rect.size.y-3.),values[i],false)
			var action=Rect2(rect.end.x-192.,rect.get_center().y-33.,174.,66.)
			action_plate(action,"選擇目標",true)
		else:
			var fg=INK if hot else PAPER
			if hot:stroke(rect,0)
			else:Binding.action(self,rect,1)
			var inset=43. if mode=="pack" and width>156 else 0.
			if inset:item_icon(values[i],Vector2(pos.x+29.,rect.get_center().y),46.)
			var stacked=mode=="pack" and not inset
			if stacked:item_icon(values[i],Vector2(pos.x+width*.28,pos.y+rect.size.y*.69),32.)
			caption(Rect2(pos.x+7.+inset,pos.y+rect.size.y*.15,width-14.-inset,40),a[0],24,fg,1,true)
			caption(Rect2(pos.x+7.+inset+(30 if stacked else 0),pos.y+rect.size.y*.49,width-14.-inset-(30 if stacked else 0),33),a[1] if a.size()>1 else "",18,INK if hot else GOLD,1)
			if mode=="book":progress_line(rect.grow_individual(0.,0.,0.,-7.),values[i],hot)
	if selected<retreat:
		var x=left+(162. if previous_box.has_area() else 11.)
		var avail=size.x-x-(333. if mode=="pack" else 173.)
		var word=stage.selection_detail(values[selected])
		var ink=AQUA if "不足" not in word else Color("ffb999")
		if mode=="book":
			var detail=training(values[selected])
			if not special:detail=spell(values[selected])+"   ·   "+detail
			caption(Rect2(x,size.y-89.,avail,34.),word,19,ink)
			caption(Rect2(x,size.y-56.,avail,30.),detail,17,GOLD)
		else:caption(Rect2(x,size.y-86.,avail,61.),word,19,ink)
	chevron(previous_box,false)
	chevron(next_box,true)
	if use_box.has_area():action_plate(use_box,"使用",true)
	action_plate(rows[retreat],labels[retreat])

func _draw():
	if not stage.touch:
		super._draw()
		return
	if slot<0 or not stage.player.units.has(slot):return
	motif.hide()
	context_changed()
	var r=stage.battle.R(slot)
	var role=stage.battle.Brole[slot]
	frame()
	if not (compact and mode in ["pick","confirm","dialog"]):tray_identity(r,role)
	match mode:
		"menu":
			var end=left+4.*utility_width
			hair(top+(size.y-top-12.)*.5,left+9.,end-9.,.36)
			line(Vector2(end+6.,top+18.),Vector2(end+6.,size.y-29.),Color(EDGE,.54))
			for i in 10:thumb_command(i)
			if undo_box.has_area():action_plate(undo_box,"撤回移動")
		"book","pack":tray_book()
		"pick","confirm":tray_target()
		"dialog":
			caption(Rect2(left+10.,25.,free-20.,72.),title.text,29,GOLD,1,true)
			for i in rows.size():action_plate(rows[i],labels[i],i==0)
		"status":tray_status(r)
