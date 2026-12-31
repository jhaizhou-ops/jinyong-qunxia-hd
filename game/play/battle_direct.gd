extends RefCounted
## Battlefield touch intent. An automatically suggested cell is never a confirmation.
## Different people on the same line / in the same square are distinct choices.
const NONE=Vector2i(-99,-99)
const LOUPE=preload("res://play/battle_loupe.gdshader")
var armed=NONE
var who=-1
var menu_epoch=-1
var tracking=false
var valid=false
var down_time=0.
var start_cell=NONE
var start_focus=-1
var from_marker=false
var lens
var on_person=false
var scanning=false
var pointed=-1
var lens_offset=Vector2.ZERO

func setup(stage):
	lens=ColorRect.new()
	lens.size=Vector2(164.,164.)
	lens.mouse_filter=Control.MOUSE_FILTER_IGNORE
	lens.material=ShaderMaterial.new()
	lens.material.shader=LOUPE
	lens.z_index=2015
	lens.hide()
	stage.add_child(lens)

func forget():
	armed=NONE
	who=-1
	menu_epoch=-1
	if is_instance_valid(lens):lens.hide()

func reset():
	forget()
	tracking=false
	scanning=false
	pointed=-1
	start_cell=NONE
	valid=false

func cancel(s):
	if (tracking or scanning) and start_cell in s.pick_cells:
		s.targeting.refresh(s,start_cell)
		if s.targeting.forecast.rows.has(start_focus):s.targeting.forecast.focus=start_focus
	reset()
	s.empty_until=0.
	s.feedback=""

func feet(s,c):
	return s.player.transform*s.player.project_cell(c.x,c.y)

func at(s,i):
	var unit=s.battle.Brole[i]
	return Vector2i(unit.X,unit.Y)

func unit_at(s,p):
	# Score bodies in projected coordinates. A nearby ground-cell centre is
	# quite often right under a face on the next isometric row.
	var best=INF
	var nearest=-1
	var k=s.player.scale.x
	for i in s.player.units:
		var a=s.player.units[i]
		var base=s.player.transform*a.home
		var height=a.impact_height*.91
		var dx=maxf(16.,89.*k*clampf(a.fit_gain,.91,1.11))
		var dy=maxf(21.,height*.91*k)
		var rel=(p-base+Vector2.DOWN*height*k)/Vector2(dx,dy)
		var score=rel.length_squared()
		if score<1.1 and score<best:
			nearest=i
			best=score
	# Do not let a tag in the back row steal a tap in the centre of a torso.
	if best<.20:return nearest
	var plate=-1
	var gap=INF
	for i in s.director.touch_tags:
		if not s.player.units.has(i):continue
		for box in s.director.touch_tags[i]:
			if box.grow(4.).has_point(p):
				var dist=p.distance_squared_to(box.get_center())
				if dist<gap:
					plate=i
					gap=dist
	if plate>=0:return plate
	if nearest>=0:return nearest
	var c=s._cell_at(p)
	if c.x>=0 and c.x<64 and c.y>=0 and c.y<64:
		var slot=s.battle.bf(2,c.x,c.y)
		if s.player.units.has(slot) and p.distance_to(feet(s,c))<=maxf(14.,k*88.):return slot
	return -1

func hint(s,text):
	s.feedback=text
	s.tip_time=s.clock+79.

func can_reach(s,i):
	var diff=at(s,i)-at(s,s.acting)
	var a=absi(diff.x)
	var b=absi(diff.y)
	var actor=s.battle.R(s.acting)
	if s.battle.can_call(s.acting) and maxi(a-KysBattle.CALL_RADIUS,0)+maxi(b-KysBattle.CALL_RADIUS,0)<=KysBattle.CALL_RANGE:return true
	for k in 10:
		if actor.Magic[k]<=0:continue
		var info=s.magic_data(k)
		if info[0] in [1,2] and a!=0 and b!=0:continue
		var extra=info[2] if info[0]==3 else 0
		if maxi(a-extra,0)+maxi(b-extra,0)<=info[1]:return true
	return false

func menu(s,p):
	var i=unit_at(s,p)
	if i<0:return
	var r=s.battle.R(i)
	var b=s.battle.Brole[i]
	if i==s.acting and 0 not in s.ui_box.disabled:
		s.ui_box.activate(0)
		return
	if b.Team!=s.battle.Brole[s.acting].Team and 1 not in s.ui_box.disabled:
		if not can_reach(s,i):
			hint(s,"%s   生命 %d / %d   超出射程"%[s.director.name_of(s,i),r.CurrentHP,r.MaxHP])
			return
		s.requested_foe=i
		s.ui_box.activate(1)
		return
	hint(s,"%s   生命 %d / %d   內力 %d / %d"%[s.director.name_of(s,i),r.CurrentHP,r.MaxHP,r.CurrentMP,r.MaxMP])

func begin(s,p):
	if s.picking or s.preview_cross:s.director.hold_frame(s)
	tracking=false
	valid=false
	down_time=s.clock
	start_cell=s.hover
	start_focus=s.targeting.forecast.focus
	from_marker=s.picking and p.distance_to(feet(s,s.hover))<=maxf(12.,s.player.scale.x*65.)
	on_person=(s.picking or s.preview_cross) and not from_marker and unit_at(s,p) in s.targeting.hits
	scanning=false
	pointed=-1

func arm(s,c,i):
	armed=c
	who=i
	menu_epoch=s.epoch
	s.feedback=""
	s.empty_until=0.
	s.ui_box.queue_redraw()

func active(s):
	return menu_epoch==s.epoch and armed==s.hover and armed!=NONE

func focus(s,i):
	var pred=s.targeting.forecast
	if pred.rows.has(i):
		pred.focus=i
		s.ui_box.queue_redraw()
		s.overlay.queue_redraw()

func target_cell(s,i):
	var a=s.targeting
	if i in a.hits and (a.area in [1,2,3]):return s.hover
	if a.area==2:return NONE
	var cell=at(s,i)
	if a.area==1:
		var delta=cell-a.origin
		if delta.x*delta.y!=0 or absi(delta.x)+absi(delta.y)>a.span:return NONE
		cell=a.oriented(cell)
	if cell in s.pick_cells:return cell
	if a.area==3:
		# An enemy beyond casting reach can still be hit by the outer edge.
		for c in a.candidates:
			if maxi(absi(c.x-cell.x),absi(c.y-cell.y))<=a.radius:return c
	return NONE

func actor_preview(s,i,repeat):
	var a=s.targeting
	var team=s.battle.Brole[s.acting].Team
	if (s.battle.Brole[i].Team==team)!=a.aid:
		forget()
		hint(s,"請點選我方人物" if a.aid else "請點選敵人")
		return
	var c=target_cell(s,i)
	if c==NONE:
		forget()
		hint(s,"不在此招範圍內")
		return
	if repeat and active(s) and who==i and c==armed and i in a.hits and a.enabled:
		commit(s)
		return
	if c!=s.hover or i not in a.hits:a.refresh(s,c)
	if i not in a.hits:
		forget()
		return
	focus(s,i)
	arm(s,c,i)
	s.ui_box.note("turn")

func commit(s):
	# Route through the ordinary buttons so checks, costs and feedback are shared.
	forget()
	if s.preview_cross:s.ui_box.activate(0)
	else:s.confirm_cell()

func ground(s,c,repeat):
	var a=s.targeting
	if c not in s.pick_cells or (a.movement and c==a.origin):
		forget()
		hint(s,"已在此處" if c==a.origin else "請點選亮起的格子")
		return
	if repeat and active(s) and c==armed and who<0 and a.enabled:
		if s.command!=1 or not a.hits.is_empty():commit(s)
		else:hint(s,"沒有可攻擊的敵人")
		return
	a.refresh(s,c)
	if a.enabled and (a.movement or not a.hits.is_empty()):
		arm(s,c,-1)
		s.ui_box.note("turn")
	else:
		forget()
		if s.command==1:hint(s,"範圍內沒有敵人")

func tap(s,p):
	if not s.map_area().has_point(p):
		forget()
		return
	if s.ui_box.mode=="menu":
		menu(s,p)
		return
	if s.ui_box.mode=="status":
		var k=unit_at(s,p)
		if k>=0:
			s.ui_box.slot=k
			s.inspected=k
			s.ui_box.queue_redraw()
		return
	if not s.picking and not s.preview_cross:return
	var a=s.targeting
	var raw=s._cell_at(p)
	if a.movement:
		ground(s,raw,true)
		return
	var i=unit_at(s,p)
	# The exact centre and the explicit handle stay usable under overhanging sprites.
	var exact=p.distance_to(feet(s,raw))<maxf(1.,s.player.scale.x*9.)
	var handle=active(s) and who<0 and raw==s.hover and p.distance_to(feet(s,s.hover))<=11.
	if s.preview_cross:
		if i in a.hits:actor_preview(s,i,true)
		elif i==s.acting or raw==a.origin:ground(s,a.origin,true)
		else:
			forget()
			hint(s,"點選十字範圍內的人物")
		return
	if a.area==3 and (exact or (handle and i<0)):
		ground(s,raw,true)
		return
	if i>=0:
		if a.area==3 and s.battle.Brole[i].Team==s.battle.Brole[s.acting].Team:
			ground(s,raw,true)
		else:actor_preview(s,i,true)
		return
	ground(s,a.oriented(raw) if s.pick_dir else raw,true)

func can_adjust(s):
	return on_person or (s.picking and (s.targeting.movement or s.targeting.area==3))

func scan(s,p):
	if not scanning:
		scanning=true
		forget()
		s.feedback=""
	var i=unit_at(s,p)
	if s.map_area().has_point(p) and i in s.targeting.hits and i!=pointed:
		pointed=i
		focus(s,i)

func show_lens(s,p):
	var rect=s.map_area()
	# Bias the lens away from the formation. Sample the finger position so
	# the player can actually see how close the next cell boundary is.
	var center=p+Vector2(0.,-142.)
	var best=INF
	for offset in [Vector2(0.,-146.),Vector2(-143.,-97.),Vector2(143.,-97.),Vector2(-159.,15.),Vector2(159.,15.),Vector2(0.,147.)]:
		var candidate=(p+offset).clamp(rect.position+Vector2.ONE*86.,rect.end-Vector2.ONE*86.)
		if candidate.distance_to(p)<113.:continue
		var score=offset.length()*.1+maxf(.0,offset.y+42.)*.56
		for a in s.player.units.values():
			var chest=s.player.transform*(a.home-Vector2(0.,a.impact_height*.91))
			score+=maxf(0.,113.-candidate.distance_to(chest))
		if score<best:
			center=candidate
			best=score
	var spot=(p+lens_offset).clamp(rect.position+Vector2.ONE*86.,rect.end-Vector2.ONE*86.)
	if not lens.visible or spot.distance_to(p)<112.:
		lens_offset=center-p
		spot=center
	lens.position=spot-lens.size*.5
	lens.material.set_shader_parameter("sample_at",p/s.extent)
	lens.material.set_shader_parameter("field_size",s.extent)
	lens.material.set_shader_parameter("magnification",clampf(.298/s.player.scale.x,1.28,2.15))
	lens.show()

func drag(s,p):
	if on_person:
		scan(s,p)
		return
	if not tracking:
		tracking=true
		forget()
		s.feedback=""
		s.empty_until=0.
	var rect=s.map_area()
	var c=s._cell_at(p)
	valid=rect.has_point(p) and not (s.can_restore() and s.restore_box().has_point(p)) and c in s.pick_cells and not (s.targeting.movement and c==s.targeting.origin)
	if valid and c!=s.hover:s.targeting.refresh(s,c)
	if not valid:
		lens.hide()
		return
	show_lens(s,p)

func finish_drag(s,p):
	drag(s,p)
	if scanning:
		if pointed<0 or not s.map_area().has_point(p):
			cancel(s)
			return
		scanning=false
		arm(s,s.hover,pointed)
		s.ui_box.note("turn")
		return
	if not valid:
		cancel(s)
		return
	tracking=false
	lens.hide()
	ground(s,s.hover,false)

func text(s):
	if not s.touch or not s.controls_open():return ""
	if s.ui_box.mode=="menu":
		if 0 not in s.ui_box.disabled:return "點自己移動   ·   點敵人攻擊" if 1 not in s.ui_box.disabled else "點自己移動"
		return "點敵人選招" if 1 not in s.ui_box.disabled else ""
	if not s.picking and not s.preview_cross:return ""
	if scanning:return "滑過人物查看   ·   鬆手選定"
	if tracking:
		if not valid:return "超出範圍，鬆手取消"
		if s.targeting.movement:return "移動 %d 步   ·   鬆手定位"%s.targeting.route_cost
		return "命中 %d 人   ·   鬆手定位"%s.targeting.hits.size()
	if active(s):
		if s.targeting.movement:return "再點落腳處移動"
		var verb={2:"用毒",3:"解毒",4:"醫療",5:"投擲"}.get(s.command,"出招")
		if who>=0:return "再點%s%s"%[s.director.name_of(s,who),verb]
		return "再點原格"+verb
	if s.targeting.movement:return "點格選路   ·   拖動微調"
	if s.targeting.area==3:return "點人查看   ·   拖動落點"
	return "點選人物   ·   再點確認"
