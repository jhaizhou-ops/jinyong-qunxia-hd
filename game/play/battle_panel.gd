extends Control
## Shared content and interaction state. Desktop uses a vertical command scroll.
const EquipStats=preload("res://play/folio/equip_stats.gd")
const Forecast=preload("res://play/battle_forecast.gd")
var prior_hit=Rect2()
var next_hit=Rect2()
const Binding=preload("res://play/folio/binding.gd")
const Goods=preload("res://play/folio/items.gd")
const Art=preload("res://play/battle_art.gd")
const W=362.
const H=688.
const PAPER=Binding.PAPER
const GOLD=Binding.GOLD
const AQUA=Binding.JADE
const FADE=Binding.MIST
const INK=Color("132022")
const EDGE=Color("b99c67")
const CINNABAR=Color("af3d2c")
const COLORS=[Color("ff7966"),Color("65e1d2"),Color("f5cb78")]
const SIZE=5
const HELP=["查看路線與可行步數","選擇武功，查看攻擊範圍","向對手施毒","為同伴解除中毒","為同伴恢復生命","使用藥品或投擲暗器","本回合稍後再行動","查看敵我雙方詳情","結束行動，調息恢復","全隊自動戰鬥，可切回手動"]
const VEIL=preload("res://play/battle_paper.gdshader")
var stage
var regular:Font
var display:Font
var title:Label
var controls=[]
var labels=[]
var values=[]
var disabled=[]
var mode=""
var selected=0
var page=0
var slot=-1
var rows=[]
var retreat=-1
var hovered=-1
var prev_btn:Button
var next_btn:Button
var paper=ColorRect.new()
var backdrop=ShaderMaterial.new()
var motif=TextureRect.new()
var motif_key=[]
var subject=-1
var clicked=-1
var signature=""
var entered=0.
var light_time=0.
var paper_rect=Rect2()
var face_box=Rect2()
var undo_box=Rect2()
var ink_clock=0.
var hot_area=Rect2()
var sound=AudioStreamPlayer.new()

func setup(host):
	stage=host
	size=Vector2(W,H)
	texture_filter=CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mouse_filter=Control.MOUSE_FILTER_STOP
	Art.prepare()
	add_child(sound)
	display=Art.display
	regular=stage.font if stage.font_available else Art.display
	backdrop.shader=VEIL
	paper.material=backdrop
	paper.mouse_filter=Control.MOUSE_FILTER_IGNORE
	paper.z_index=-1
	add_child(paper)
	backdrop.set_shader_parameter("mountain",Art.ink)
	var add=CanvasItemMaterial.new()
	add.blend_mode=CanvasItemMaterial.BLEND_MODE_ADD
	motif.material=add
	motif.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
	motif.mouse_filter=Control.MOUSE_FILTER_IGNORE
	motif.hide()
	add_child(motif)
	title=Label.new()
	title.hide()
	add_child(title)

func note(which):
	var db=(-18. if which=="turn" else -13.)+stage.player.mix.category[3]
	stage.menu_sound.emit(which,db)
	if stage.player.sound_enabled:
		sound.stream=Art.notes[which]
		sound.volume_db=db
		sound.play()

func context_changed():
	if slot<0 or not stage.player.units.has(slot):return
	var key="%s/%d/%d/%d/%d/%d"%[mode,slot,page,selected,hovered,clicked]
	if key!=signature:
		signature=key
		light_time=0.
		queue_redraw()
	var head=stage.battle.R(slot).HeadNum
	var rid=stage.battle.Brole[slot].rnum
	var face_key=Art.Dragon.face(head,rid) if stage.pack=="dragon" else head
	if face_key!=subject:
		subject=face_key
		entered=0.
		var pic=Art.face(head,stage.pack,rid)
		backdrop.set_shader_parameter("has_face",pic!=null and face_box.has_area())
		if pic:backdrop.set_shader_parameter("character",pic)
	var idx=clicked if clicked>=0 else selected
	var focus=Rect2()
	if idx>=0 and idx<rows.size() and controls[idx].visible and idx not in disabled:
		focus=rows[idx]
	if focus!=hot_area:
		hot_area=focus
		backdrop.set_shader_parameter("selected_box",Vector4(focus.position.x,focus.position.y,focus.size.x,focus.size.y))

func _process(delta):
	if not is_visible_in_tree():return
	context_changed()
	var redrawing=light_time<.235
	light_time=minf(.25,light_time+delta)
	entered=minf(.65,entered+delta)
	ink_clock=fmod(ink_clock+delta,TAU*10.)
	backdrop.set_shader_parameter("focus_time",light_time*4.)
	backdrop.set_shader_parameter("arrival",entered/.65)
	backdrop.set_shader_parameter("moment",ink_clock)
	if redrawing:queue_redraw()

func surface(w,h,face_rect):
	paper.size=size
	paper_rect=Rect2(0.,0.,w,h)
	face_box=face_rect
	backdrop.set_shader_parameter("extent",size)
	backdrop.set_shader_parameter("landscape",Vector2(w,h))
	backdrop.set_shader_parameter("portrait",Vector4(face_rect.position.x,face_rect.position.y,face_rect.size.x,face_rect.size.y))
	backdrop.set_shader_parameter("tray",stage.touch)
	backdrop.set_shader_parameter("has_face",face_rect.has_area() and slot>=0 and Art.face(stage.battle.R(slot).HeadNum,stage.pack,stage.battle.Brole[slot].rnum)!=null)
	context_changed()

func set_motif(box,alpha=.86):
	if mode not in ["pick","confirm","book"] or stage.command!=1:
		motif.hide()
		return
	var k=stage.magic_index if mode!="book" else (values[selected] if selected<retreat else -1)
	if k==null or int(k)<0:
		motif.hide()
		return
	if int(k)==KysBattle.REUNION:
		motif_key=[]
		motif.texture=preload("res://play/guren/reunion.gd").icon()
		motif.position=box.position
		motif.size=box.size
		motif.modulate=Color(1,1,1,alpha)
		motif.show()
		return
	var id=stage.battle.R(stage.acting).Magic[int(k)]
	var key=Art.theme_for(id,stage.battle.save.Rmagic[id].MagicType,stage.pack)
	if key!=motif_key:
		motif_key=key
		motif.texture=Art.Legend.texture(key[0],key[1])
	motif.position=box.position
	motif.size=box.size
	motif.modulate=Color(1,1,1,alpha)
	motif.show()

func caption(box,value,font_size,color=PAPER,align=HORIZONTAL_ALIGNMENT_LEFT,ink=false):
	var f=display if ink else regular
	var word=str(value)
	if word.is_empty():return
	var sz=int(font_size)
	var measured=f.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	while measured>box.size.x and sz>13:
		sz-=1
		measured=f.get_string_size(word,HORIZONTAL_ALIGNMENT_LEFT,-1,sz).x
	var x=box.position.x
	if align==1:x+=(box.size.x-measured)*.5
	elif align==2:x+=box.size.x-measured
	var base=box.get_center().y+(f.get_ascent(sz)-f.get_descent(sz))*.5
	var p=Vector2(x,base).round()
	if ink and color!=INK:
		draw_string(f,p+Vector2(1,2),word,0,-1,sz,Color(.018,.033,.035,.66*color.a))
	draw_string(f,p,word,0,-1,sz,color)

func line(a,b,c,width=1.):
	draw_line(a,b,c,width,true)

func jewel(p,r,c):
	var d=Vector2.DOWN*r
	var v=Vector2.RIGHT*r
	draw_primitive([p-d,p+v,p+d,p-v],[c],[])

func stroke(box,index,alpha=1.):
	draw_texture_rect(Art.strokes[index],box,false,Color(1,1,1,alpha))

func hair(y,x,end,strength=.54):
	var mid=(x+end)*.5
	line(Vector2(x,y),Vector2(end,y),Color(EDGE,strength))
	jewel(Vector2(mid,y),3.5,Color(GOLD,strength+.16))

func frame():
	Binding.edge(self,Rect2(Vector2.ONE,size-Vector2.ONE*2),25.)
	Binding.outline(self,Rect2(6,6,size.x-12,size.y-12),Color(EDGE,.32),1.)

func item_icon(id,center,extent):
	var tex=Goods.picture(stage.pack,id)
	if not tex:
		icon(1 if stage.battle.save.Ritem[id].ItemType==4 else 4,center,extent)
		return
	draw_texture_rect(tex,Rect2(center-Vector2.ONE*extent*.5,Vector2.ONE*extent),false)

func portrait_title(box,r,unit,large=false):
	var name=stage.director.name_of(stage,slot)
	var team=unit.Team==0
	var x=box.position.x
	var y=box.position.y
	var w=box.size.x
	var stamp=Rect2(x,y+1.,50.,24.)
	draw_rect(stamp,Color("196057") if team else CINNABAR)
	Binding.outline(self,stamp.grow(-2.),Color(PAPER,.64),1.)
	caption(stamp,"我方" if team else "敵方",16,PAPER,1,true)
	caption(Rect2(x+62.,y,w-62.,25.),"等級 %d"%r.Level,17,GOLD,0)
	caption(Rect2(x-2.,y+26.,w+3.,53.),name,39 if large else 35,PAPER,0,true)
	# On the short aiming tray this row would overlap the first gauge.
	if stage.touch and size.y<215.:return
	var speed_bonus=EquipStats.bonuses(r,stage.battle.save.Ritem).z
	var strip=Rect2(x,y+81.,w,25.)
	if speed_bonus:
		EquipStats.paint(self,regular,strip,"輕功 %d"%r.Speed,speed_bonus,17,Color("d4e2dc"),"步數 %d"%unit.Step)
	else:caption(strip,"輕功 %d    步數 %d"%[r.Speed,unit.Step],17,Color("d4e2dc"))

func meter(x,y,w,i,value,maximum,fs=16):
	var t=clampf(float(value)/maxi(1,maximum),0.,1.)
	var tone=COLORS[i]
	var pos=x+fs*2.8
	var width=w-(pos-x)-fs*6.35
	caption(Rect2(x,y-14,fs*2.6,28),["生命","內力","體力"][i],fs+1,Color("d4ddd6"),0,true)
	var rail=Rect2(pos,y-3.,width,7.)
	var critical=i==0 and t>0. and t<=.25
	if critical:tone=Color("ff5a42")
	Binding.gauge(self,rail,t,tone)
	for tick in [1,2,3]:
		draw_rect(Rect2(pos+roundf(width*tick*.25),rail.end.y-3.,1.,3.),Color(INK,.75))
	caption(Rect2(pos+width+5.,y-14,fs*6.35-5.,28),"%d / %d"%[maxi(value,0),maximum],fs,Color("ff9e88") if critical else PAPER,2)

func vital_set(r,x,y,w,gap,fs=16):
	meter(x,y,w,0,r.CurrentHP,r.MaxHP,fs)
	meter(x,y+gap,w,1,r.CurrentMP,r.MaxMP,fs)
	meter(x,y+gap*2,w,2,r.PhyPower,100,fs)

func role_state(r,unit):
	var status=[]
	if r.Poison>0:status.append("毒 %d"%r.Poison)
	if r.Hurt>0:status.append("傷 %d"%r.Hurt)
	if not status.is_empty():return "  ".join(status)
	if mode=="status":return "已行動" if unit.Acted==1 else "尚未行動" if unit.Acted==0 else "已移動"
	if unit.Acted==2:return "已移動"
	return "行動中"

func icon(index,center,extent,active=true):
	var texture=Art.icons[index]
	var dims=texture.get_size()
	dims*=extent/maxf(dims.x,dims.y)
	var box=Rect2(center-dims*.5,dims)
	draw_texture_rect(texture,Rect2(box.position+Vector2(0.,2.3),dims),false,Color(.01,.025,.029,.72 if active else .32))
	draw_texture_rect(texture,box,false,Color.WHITE if active else Color(.69,.75,.79,.68))

func selected_wash(rect,active,pressed=false):
	if active:
		var q=1.-pow(1.-clampf(light_time/.21,0.,1.),3.)
		var r=rect.grow_individual(-1.,0.,-1.,0.)
		r.size.x*=.94+.06*q
		stroke(r,0,.83 if pressed else 1.)
	elif pressed:
		stroke(rect,1,.77)

func action_plate(rect,word,primary=false,enabled=true,icon_id=-1):
	stroke(rect,0 if primary and enabled else 1,1. if enabled else .42)
	var space=rect
	if icon_id>=0:
		icon(icon_id,rect.get_center()-Vector2(42.,0.),rect.size.y*.72,enabled)
		space=rect.grow_individual(-34,0,0,0)
	caption(space,word,24 if stage.touch else 22,INK if primary and enabled else PAPER if enabled else FADE,1,true)

func chevron(box,forward):
	if not box.has_area():return
	var c=box.get_center()
	var k=1. if forward else -1.
	var l=minf(10.,box.size.y*.24)
	Binding.strokes(self,[c+Vector2(-l*.42*k,-l),c+Vector2(l*.48*k,0),c+Vector2(-l*.42*k,l)],GOLD,2.5,true)

func stats(r):
	return [["攻擊",r.Attack],["防禦",r.Defence],["受傷",r.Hurt],["中毒",r.Poison],["用毒",r.UsePoi],["解毒",r.MedPoi],["醫療",r.Medcine],["暗器",r.HidWeapon],["拳掌",r.Fist],["御劍",r.Sword],["耍刀",r.Knife],["特殊",r.Unusual],["抗毒",r.DefPoi],["武常",r.Knowledge]]

func spell(index):
	if index==KysBattle.REUNION:return "群俠合擊"
	var r=stage.battle.R(stage.acting)
	var m=stage.battle.save.Rmagic[r.Magic[index]]
	var lv=clampi(int(r.MagLevel[index]/100),0,9)
	return "%s %d"%["威力" if m.HurtType==0 else "吸取內力",m.Attack[lv] if m.HurtType==0 else m.HurtMP[lv]]

func page_word():
	return "%d / %d"%[stage.player.units.keys().find(slot)+1,stage.player.units.size()] if mode=="status" else "%d / %d"%[page+1,ceili(float(retreat)/SIZE)]

## Only the highlighted art gets a text explanation. The thread in each
## other row represents progress within its present level.
func progress_line(rect,idx,bright):
	var state=Forecast.mastery(stage.battle.R(stage.acting),idx)
	if state.remain==0:return
	var y=rect.end.y-6.
	var x=rect.position.x+rect.size.x*.17
	var end=rect.end.x-rect.size.x*.17
	var tone=Color("1d534e") if bright else AQUA
	line(Vector2(x,y),Vector2(end,y),Color(tone,.29),2.)
	line(Vector2(x,y),Vector2(lerpf(x,end,state.ratio),y),tone,2.2)

func training(idx):
	if idx==KysBattle.REUNION:return "眾友齊至"
	var r=stage.battle.R(stage.acting)
	var state=Forecast.mastery(r,idx)
	if state.remain==0:return "十級圓滿"
	return state.text

func inspect_step(direction):
	if mode not in ["pick","confirm"]:return
	var forecast=stage.targeting.forecast
	if forecast.order.size()<2:return
	stage.gestures.direct.forget()
	forecast.step(direction)
	note("turn")
	queue_redraw()

func inspect_at(local):
	if mode not in ["pick","confirm"] or stage.targeting.forecast.order.size()<2:return false
	if prior_hit.has_point(local):inspect_step(-1)
	elif next_hit.has_point(local):inspect_step(1)
	else:return false
	return true

func loss_preview(box):
	var f=stage.targeting.forecast
	var row=f.rows[f.focus]
	var many=f.order.size()>1
	var side=60. if stage.touch else 32.
	var x=box.position.x
	var y=box.position.y
	var w=box.size.x
	if many:
		prior_hit=Rect2(x,y,side,box.size.y)
		next_hit=Rect2(box.end.x-side,y,side,box.size.y)
		chevron(prior_hit,false)
		chevron(next_hit,true)
		x+=side
		w-=2.*side
	var outcome=Forecast.interval(row.low,row.high)
	var remaining=Forecast.interval(row.after_min,row.after_max)
	var resource="內力" if f.drain else "生命"
	var tone=Color("cdb5ff") if f.drain else Color("ffb18c")
	var who=stage.director.name_of(stage,f.focus)
	var pos="%d/%d"%[f.order.find(f.focus)+1,f.order.size()] if many else ""
	var a=22 if stage.touch else 19
	caption(Rect2(x,y,w*.46,32.),who,a,PAPER,0,true)
	caption(Rect2(x+w*.46,y,w*.54,32.),"預扣 "+outcome,a,tone,2)
	var track=Rect2(x+1.,y+39.,w-2.,10.)
	draw_rect(track.grow(1.6),Color("050e18"))
	f.draw_bar(self,f.focus,track,true)
	var result="%s %d → %s"%[resource,row.now,remaining]
	caption(Rect2(x,y+54.,w-(53. if many else 0.),32.),result,a-2,FADE)
	if many:caption(Rect2(x+w-54.,y+54.,54.,32.),pos,a-3,GOLD,2)

func forecast_title(box):
	var f=stage.targeting.forecast
	var alert=not f.warning.is_empty()
	var shade=Color("ffbe89") if alert else GOLD if f.minimum_kills>0 else AQUA
	caption(box,f.summary(),21 if stage.touch else 19,shade,0,true)

func confirm_word():
	if mode=="confirm" and stage.targeting.hits.is_empty():return "空招確認"
	if mode!="pick":return labels[0]
	if not stage.targeting.enabled:return "請重選"
	if stage.command==1 and stage.targeting.hits.is_empty():return "空招確認"
	if stage.command==0:return "確認移動"
	if stage.command==1:return "出招"
	return {2:"用毒",3:"解毒",4:"醫療",5:"投擲"}.get(stage.command,"確認目標")

func _button(label,callback):
	var b=Button.new()
	b.text=label
	b.flat=true
	b.focus_mode=Control.FOCUS_NONE
	b.mouse_default_cursor_shape=Control.CURSOR_POINTING_HAND
	for state in ["normal","hover","pressed","disabled","focus","hover_pressed"]:
		b.add_theme_stylebox_override(state,StyleBoxEmpty.new())
	for state in ["font_color","font_pressed_color","font_hover_color","font_hover_pressed_color","font_disabled_color","font_focus_color","font_outline_color"]:
		b.add_theme_color_override(state,Color.TRANSPARENT)
	b.add_theme_font_size_override("font_size",1)
	b.clip_text=true
	b.pressed.connect(callback)
	b.button_down.connect(queue_redraw)
	b.button_up.connect(queue_redraw)
	add_child(b)
	return b

func present(label,items,ids,inactive,kind):
	clicked=-1
	mode=kind
	title.text=label
	labels=items.duplicate()
	values=ids.duplicate()
	disabled=inactive.duplicate()
	slot=stage.acting
	if slot<0 or not stage.player.units.has(slot):
		for i in stage.player.units:
			if stage.battle.Brole[i].Team==0:
				slot=i
				break
	page=0
	selected=0
	hovered=-1
	rows=[]
	for child in get_children():
		if child not in [title,paper,motif,sound]:
			remove_child(child)
			child.queue_free()
	controls=[]
	for i in items.size():
		var b=_button(items[i],func():activate(i))
		b.disabled=i in disabled
		if b.disabled:b.mouse_default_cursor_shape=Control.CURSOR_ARROW
		b.mouse_entered.connect(point.bind(i))
		b.mouse_exited.connect(unpoint.bind(i))
		controls.append(b)
	retreat=items.size()-1 if mode in ["book","pack","pick","confirm","status"] else -1
	prev_btn=_button("上一頁",func():turn(-1))
	next_btn=_button("下一頁",func():turn(1))
	if mode=="book" and slot>=0:
		var remembered=stage.last_technique.get(stage.battle.Brole[slot].rnum,-1)
		if remembered>=0 and remembered in values:
			selected=values.find(remembered)
			page=int(selected/SIZE)
	elif mode=="menu" and 1 not in disabled:selected=1
	elif 0 in disabled:cycle(1)
	layout()
	get_parent().show()
	queue_redraw()

func point(i):
	hovered=i
	if not i in disabled:selected=i
	queue_redraw()

func unpoint(i):
	if hovered==i:hovered=-1
	queue_redraw()

func activate(i):
	if i<0 or i>=values.size() or i in disabled or not is_visible_in_tree():return
	if mode=="confirm" and i==0 and not stage.confirm_empty():return
	if mode=="pick" and i==0:
		stage.confirm_cell()
		return
	stage._set_answer(values[i])

func turn(sign1):
	if mode in ["pick","confirm"]:
		inspect_step(sign1)
		return
	if mode=="status":
		note("turn")
		var ids=stage.player.units.keys()
		slot=ids[posmod(ids.find(slot)+sign1,ids.size())]
		stage.inspected=slot
		queue_redraw()
		return
	if mode not in ["book","pack"]:return
	var last_page=page
	page=clampi(page+sign1,0,maxi(0,ceili(float(retreat)/SIZE)-1))
	if last_page!=page:note("turn")
	selected=mini(retreat,page*SIZE)
	hovered=-1
	layout()

func layout():
	get_parent().position=Vector2(stage.extent.x-stage.safe.z-W-14.,(stage.extent.y-H)*.5)
	get_parent().size=Vector2(W,H)
	size=get_parent().size
	rows.clear()
	undo_box=Rect2()
	if mode=="menu" and slot>=0 and stage.battle.Brole[slot].Acted==2:
		undo_box=Rect2(204,257,138,39)
	for i in controls.size():
		var b=controls[i]
		b.mouse_filter=Control.MOUSE_FILTER_STOP
		var pos=Rect2()
		match mode:
			"menu":
				var y=302. if i<2 else 379.+int((i-2)/2)*57.
				pos=Rect2(17.+i%2*165.,y,163.,70. if i<2 else 55.)
			"pick","confirm":
				pos=Rect2(21.,516.+i*57.,W-42.,54.)
			"dialog":
				pos=Rect2(22.,358.+i*74.,W-44.,60.)
			_:
				pos=Rect2(21.,574.,W-42.,53.) if i==retreat else Rect2(22.,303.+(i%SIZE)*46.,W-44.,46.)
		b.visible=mode not in ["book","pack"] or i==retreat or int(i/SIZE)==page
		b.position=pos.position
		b.size=pos.size
		rows.append(pos)
	prev_btn.position=Vector2(206,257)
	next_btn.position=Vector2(303,257)
	prev_btn.size=Vector2(38,39)
	next_btn.size=Vector2(38,39)
	prev_btn.visible=mode=="status" or (mode in ["book","pack"] and retreat>SIZE)
	next_btn.visible=prev_btn.visible
	surface(W,197.,Rect2(2.,9.,181.,174.))
	queue_redraw()

func cycle(step):
	if controls.is_empty():return
	var i=selected
	for j in controls.size():
		i=posmod(i+step,controls.size())
		if i in disabled:continue
		selected=i
		if mode in ["book","pack"] and i!=retreat:
			page=int(i/SIZE)
			layout()
		break
	hovered=-1
	queue_redraw()

func _gui_input(ev):
	if ev is InputEventMouseButton and ev.pressed:
		if ev.button_index==MOUSE_BUTTON_LEFT and inspect_at(ev.position):
			accept_event()
		elif ev.button_index==MOUSE_BUTTON_LEFT and undo_box.has_area() and undo_box.has_point(ev.position):
			stage.go_back()
			accept_event()
		elif ev.button_index==MOUSE_BUTTON_RIGHT:
			stage.go_back()
			accept_event()
		elif ev.button_index in [MOUSE_BUTTON_WHEEL_DOWN,MOUSE_BUTTON_WHEEL_UP]:
			turn(1 if ev.button_index==MOUSE_BUTTON_WHEEL_DOWN else -1)
			accept_event()


func desk_menu():
	for i in controls.size():
		var box=rows[i]
		var active=i==selected and i not in disabled
		var enabled=i not in disabled
		var center=box.get_center()
		var main=i<2
		if main and not active:Binding.action(self,box,1,false,not enabled)
		selected_wash(box,active,controls[i].is_pressed())
		if i>=2 and not active:
			line(Vector2(box.position.x+15.,box.end.y),Vector2(box.end.x-15.,box.end.y),Color(EDGE,.25))
		var shade=INK if active else PAPER if enabled else Color("95a9a9")
		var s=58. if main else 43.
		var press=controls[i].is_pressed()
		var k=1.-.09*float(press)
		if active:k+=.08*sin(minf(1.,light_time/.23)*PI)
		icon(i,center-Vector2(37.,0.),s*k,enabled)
		caption(Rect2(center.x-3.,box.position.y,69.,box.size.y),labels[i],26 if main else 23,shade,1,true)
		if not enabled and hovered==i:
			line(box.position+Vector2(15,box.size.y-5),box.end-Vector2(15.,5.),Color("d9ae73"))
	line(Vector2(W*.5,389.),Vector2(W*.5,594.),Color(EDGE,.32))
	var idx=hovered if hovered>=0 else selected
	var help=stage.hint(idx,idx in disabled)
	caption(Rect2(16,609,W-32,29),help,17,FADE if idx not in disabled else Color("ffbe9b"),1)
	stroke(Rect2(30,638,W-60,24),2,.9)

func desk_status(r):
	var data=stats(r)
	var gear=EquipStats.bonuses(r,stage.battle.save.Ritem)
	for i in data.size():
		var x=30.+i%2*162.
		var y=303.+int(i/2)*33.
		caption(Rect2(x,y,70.,30.),data[i][0],18,FADE)
		var color=Color("ff977c") if i in [2,3] and data[i][1]>0 else PAPER
		if i<2 and gear[i]!=0:
			EquipStats.paint(self,regular,Rect2(x+42.,y,89.,30.),str(data[i][1]),gear[i],20,color)
		else:caption(Rect2(x+68.,y,63.,30.),data[i][1],20,color,2)
		line(Vector2(x,y+31.),Vector2(x+131.,y+31.),Color(EDGE,.23))
	var traits=stage.role_traits(r)
	caption(Rect2(21,537,W-42,32),traits if traits!="" else "內傷會削弱攻防",16,AQUA if traits!="" else FADE,1)

func desk_target():
	var info=stage.target_details()
	var magic=stage.command==1 and stage.magic_index>=0
	if not stage.targeting.forecast.rows.is_empty():
		if magic:set_motif(Rect2(21,297,77,77))
		else:icon(5,Vector2(59,333),59.)
		caption(Rect2(108,294,227,39),info[0],25,PAPER,0,true)
		caption(Rect2(108,334,227,30),info[1],16,FADE)
		forecast_title(Rect2(29.,370.,304.,30.))
		hair(403.,25.,W-25.)
		loss_preview(Rect2(14.,411.,W-28.,91.))
		action_plate(rows[0],confirm_word(),true)
		action_plate(rows[1],labels[1])
		return
	var inc=91. if magic else 0.
	if magic:set_motif(Rect2(18,303,95,95))
	else:icon(clampi(stage.command,0,9),Vector2(61,348),65.)
	if not magic:inc=80.
	caption(Rect2(23+inc,302,310-inc,41),info[0],26,PAPER,0,true)
	caption(Rect2(23+inc,345,310-inc,39),info[1],17,FADE)
	hair(397.,25.,W-25.)
	caption(Rect2(25,403,312,36),info[2],20,AQUA if stage.targeting.enabled else Color("ffc291"))
	caption(Rect2(25,444,312,30),info[3],19,PAPER,0,true)
	caption(Rect2(25,477,312,29),info[4],16,FADE)
	action_plate(rows[0],confirm_word(),true,stage.targeting.enabled)
	action_plate(rows[1],labels[1])

func pattern(center,info):
	# Scale the little diagram to the actual extent. Obstructions and legal
	# cells are calculated separately by BattleTarget on the live board.
	var area=info[0]
	var radius=info[2] if area==3 else info[1] if area in [1,2] else 0
	var half=maxi(2,radius+1)
	var step=53./(2.*half+1.)
	for x in range(-half,half+1):
		for y in range(-half,half+1):
			var impact=x==0 and y==0
			match area:
				1:impact=x==0 and y>0 and y<=radius
				2:impact=(x==0)!=(y==0) and maxi(absi(x),absi(y))<=radius
				3:impact=maxi(absi(x),absi(y))<=radius
			var c=center+Vector2((y-x)*step,(y+x)*step*.5)
			var tone=GOLD if impact else AQUA if x==0 and y==0 else Color("37555d")
			var h=Vector2.RIGHT*step*.89
			var v=Vector2.DOWN*step*.44
			draw_primitive([c-v,c+h,c+v,c-h],[tone],[])

func desk_book():
	for i in controls.size():
		if not controls[i].visible or i==retreat:continue
		var box=rows[i]
		var parts=labels[i].split("　")
		var active=i==selected
		selected_wash(box,active,controls[i].is_pressed())
		if not active:line(box.position+Vector2(7,box.size.y),box.end-Vector2(7.,0.),Color(EDGE,.23))
		var x=box.position.x
		var y=box.position.y
		if mode=="pack":
			item_icon(values[i],Vector2(x+25.,y+23.),40.)
		else:jewel(Vector2(x+22.,y+23.),4.,INK if active else GOLD)
		if mode=="book":progress_line(box,values[i],active)
		caption(Rect2(x+46.,y,181.,box.size.y),parts[0],21,INK if active else PAPER,0,true)
		caption(Rect2(x+214.,y,66.,box.size.y),parts[1] if parts.size()>1 else "",16,INK if active else GOLD,2)
	if retreat==0:
		icon(5,Vector2(W*.5,390.),85.,false)
		caption(Rect2(22.,447.,W-44,40), "沒有可用的藥品或暗器",19,FADE,1)
	elif selected<retreat:
		var idx=values[selected]
		if mode=="book" and retreat<=3:
			var open_top=306.+46.*retreat
			var height=520.-open_top
			var reach=minf(151.,height)
			var cy=open_top+height*.5
			set_motif(Rect2(27.,cy-reach*.5,reach,reach))
			var start=reach+31.
			var width=W-55.-reach
			var info=stage.magic_data(idx)
			if retreat<=2:
				caption(Rect2(start,cy-48.,width,34.),spell(idx),21,GOLD,1,true)
				pattern(Vector2(start+width*.5,cy+19.),info)
			else:caption(Rect2(start,cy-22.,width,44.),spell(idx),22,GOLD,1,true)
		var detail=stage.selection_detail(idx)
		if mode=="book":
			var info=training(idx)
			if retreat>3:info=spell(idx)+"   ·   "+info
			caption(Rect2(17,530,W-34,22),info,16,GOLD,1)
		caption(Rect2(17,550 if mode=="book" else 534,W-34,24),detail,16,AQUA if "不足" not in detail and "降至" not in detail else Color("ffad8e"),1)

func _draw():
	if not stage or slot<0 or not stage.player.units.has(slot):return
	motif.hide()
	context_changed()
	var unit=stage.battle.Brole[slot]
	var r=stage.battle.R(slot)
	frame()
	portrait_title(Rect2(182,32,W-207,113),r,unit)
	vital_set(r,26.,183.,W-52.,27.)
	hair(254.,22.,W-22.,.72)
	var heading="回合指令" if mode=="menu" else title.text
	caption(Rect2(26,256,184,43),heading,23,GOLD,0,true)
	if prev_btn.visible:
		chevron(Rect2(prev_btn.position,prev_btn.size),false)
		chevron(Rect2(next_btn.position,next_btn.size),true)
		caption(Rect2(240,257,67,39),page_word(),15,FADE,1)
	elif undo_box.has_area():
		stroke(undo_box,1,.88)
		caption(undo_box,"撤回移動",18,PAPER,1,true)
	elif mode=="menu":
		caption(Rect2(161,258,173,39),role_state(r,unit),16,AQUA,2)
	match mode:
		"menu":desk_menu()
		"book","pack":desk_book()
		"pick","confirm":desk_target()
		"status":desk_status(r)
		"dialog":
			for i in rows.size():action_plate(rows[i],labels[i],i==selected)
	if mode in ["status","book","pack"]:action_plate(rows[retreat],labels[retreat],selected==retreat)
	var hint="方向鍵選擇    回車確認"
	if mode=="menu":hint="方向鍵選擇    回車確認" if unit.Acted!=2 else "Esc 撤回移動    回車確認"
	elif mode in ["book","pack"]:hint=("左右翻頁" if retreat>SIZE else "上下選擇")+"    回車確認    Esc 返回"
	elif mode=="pick":hint="方向鍵移動    回車確認    Esc 返回" if stage.command==0 else "點格確認    Tab 切換    右鍵返回"
	elif mode=="status":hint="左右切換人物    Esc 返回"
	elif mode=="confirm":hint="上下選擇    回車確認    Esc 返回"
	if mode in ["pick","confirm"] and stage.targeting.forecast.order.size()>1:
		hint="滾輪查看敵人    Tab 換落點    右鍵返回" if mode=="pick" else "滾輪查看敵人    回車出招    Esc 返回"
	if mode!="menu":stroke(Rect2(28,630,W-56,22),2,.93)
	caption(Rect2(17,650 if mode!="menu" else 652,W-34,27),preload("res://play/pad.gd").hint(hint),14,FADE,1)
