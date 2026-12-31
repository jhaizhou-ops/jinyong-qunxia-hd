extends RefCounted
## Values stay in game units. The small team lozenge does not change colour
## when the health fill enters the danger band.
const JADE=Color("86f2c7")
const GOLD=Color("ffce73")
const WOUND=Color("ff7857")
const PAPER=Color("fff4cf")
const INK=Color("111717")
var changes={}
var support={}
var last_hp={}
var sizes={}
var generation=-1
var lanes={}
var damage_count=0
var hp_total=0
var last_numbers=[]
const LANES=[Vector2.UP,Vector2.LEFT,Vector2.RIGHT,Vector2(-1,-1),Vector2(1,-1),Vector2.DOWN,Vector2(-1,1),Vector2(1,1)]
var numeral:FontVariation
const Binding=preload("res://play/folio/binding.gd")

func digits(stage):
	if numeral==null:
		numeral=FontVariation.new()
		numeral.base_font=stage.font if stage.font_available else ThemeDB.fallback_font
		numeral.variation_embolden=.85
		numeral.variation_transform=Transform2D(Vector2(1.,0.),Vector2(-.105,1.),Vector2.ZERO)
	return numeral

func bar(stage,i,box,team,strength):
	var cv=stage.overlay
	var row=stage.battle.R(i)
	var id=stage.battle.Brole[i].rnum
	var max_hp=maxf(1.,row.MaxHP)
	var hp=clampf(row.CurrentHP,0.,max_hp)
	var event=stage.player.response.records.get(i)
	var age=80.
	var old=hp
	var fatal=false
	if event!=null and event.id==id:
		old=clampf(event.old,0.,max_hp)
		hp=clampf(event.hp,0.,max_hp)
		age=event.age
		fatal=event.fatal
		changes.erase(id)
	else:
		# Item use, rest and poison between turns have no hit animation.
		if last_hp.has(id) and last_hp[id]!=hp:changes[id]=[last_hp[id],stage.clock]
		if changes.has(id):
			old=changes[id][0]
			age=stage.clock-changes[id][1]
			if age>37.:changes.erase(id)
	last_hp[id]=hp
	if age<0.:hp=old
	if fatal:strength*=1.-smoothstep(11.,24.,age)
	if strength<=.01:return
	var quiet=stage.preferences.values[2]==1
	var loss=hp<old
	var healing=hp>old
	var value=hp
	var ghost=hp
	var flare=0.
	if loss:
		value=lerpf(old,hp,1.-pow(1.-clampf(age/9.,0.,1.),3.))
		ghost=lerpf(old,hp,smoothstep(10. if fatal else 14.,25. if fatal else 34.,age))
		flare=1.-smoothstep(.0,4.,age)
		if quiet:flare*=.2
		if stage.preferences.values[1]==0:box.position.x+=roundf(sin(age*2.43)*flare*1.35)
	elif healing:
		value=lerpf(old,hp,smoothstep(6.,26.,age))
	var ratio=value/max_hp
	var danger=ratio>.0 and ratio<=.25
	var pulse=(.5+.5*sin(stage.clock*.114)) if danger and not quiet else 0.
	var tint=Color("ff553d").lerp(WOUND,.6*pulse) if danger else GOLD if ratio<=.60 else team
	var pos=box.position
	var w=box.size.x
	var height=box.size.y
	var contrast=stage.preferences.values[3]==1
	var ally=stage.battle.Brole[i].Team==0
	# The marker stays in faction colours, independent of health or forecast.
	var mark=pos+Vector2(-6.,height*.5)
	var radius=5. if contrast else 4.
	var edge=Color("031417",strength)
	cv.draw_rect(box.grow(1.5),edge)
	cv.draw_rect(box,Color("293337",strength))
	if ally:
		Binding.diamond(cv,mark,radius+1.5,edge)
		Binding.diamond(cv,mark,radius,Color(team,strength))
	else:
		for d in [radius+1.5,radius]:
			cv.draw_colored_polygon([mark+Vector2(-d,-d*.76),mark+Vector2(d,-d*.76),mark+Vector2(0,d)],edge if d>radius else Color(team,strength))
	if danger:
		cv.draw_rect(box.grow(1.),Color(WOUND,strength*(.46+.36*pulse)),false,1.)
	if loss or healing:
		var hue=GOLD if loss else JADE
		cv.draw_rect(Rect2(pos,Vector2(w*ghost/max_hp,height)),Color(hue,strength*(.9 if loss else .63)))
	if ratio>0.:
		var width=clampf(w*ratio,1./stage.scale.x,w)
		var fill=Rect2(pos,Vector2(width,height))
		tint=tint.lerp(PAPER,flare)
		Binding.wash(cv,fill,Color(tint.darkened(.32),strength),Color(tint,strength))
		cv.draw_rect(Rect2(pos,Vector2(width,1.)),Color(PAPER,.55*strength))
		cv.draw_rect(Rect2(pos+Vector2(width-1.,0.),Vector2(1.,height)),Color(PAPER,.82*strength))
		if w>=56. and not danger:
			for j in [1,2,3]:
				cv.draw_rect(Rect2(pos+Vector2(roundf(w*j*.25),height-2.),Vector2(1.,2.)),Color(INK,.75*strength))
	if flare>.0:cv.draw_rect(box,Color(PAPER,.76*strength*flare))

# Use the same type, contour and shadow for direct hits and fallback events.
func paint(cv,font,box,label,size,color,alpha,heavy,compact):
	var p=box.position
	var w=box.size.x
	var h=box.size.y
	var shade=Color("0a1014",alpha*.96)
	if heavy and not compact:
		var a=Color(color,.85*alpha)
		var y=p.y+h-4.
		cv.draw_polygon([Vector2(p.x,y+1.),Vector2(p.x+w*.31,y-3.),Vector2(p.x+w,y-6.),Vector2(p.x+w*.67,y-2.)],[Color(color,0.),a,a,Color(color,0.)])
	var at=(p+Vector2(5.,(h+font.get_ascent(size)-font.get_descent(size))*.5)).round()
	cv.draw_string_outline(font,at+Vector2(0,1),label,0,-1,size,7 if compact else 9,shade)
	cv.draw_string(font,at,label,0,-1,size,Color(color,alpha))

func numbers(stage,view):
	var cv=stage.overlay
	var pl=stage.player
	var clock=pl.response
	var font=digits(stage)
	if generation!=pl.generation:
		generation=pl.generation
		lanes.clear()
		sizes.clear()
		for rec in clock.records.values():support.erase(rec.id)
	var dense=clock.total>=7
	damage_count=0
	hp_total=0
	last_numbers.clear()
	for r in clock.records.values():
		var age=r.age
		if age>=0.:
			last_hp[r.id]=r.hp
		if age>=0. and r.value>0 and r.code=="hp":
			damage_count+=1
			hp_total+=r.value
		if age<.0 or age>=36. or r.value<=0:continue
		var base=view.plate_point(stage,r.slot)-Vector2(0.,14.)
		if view.placed_names.has(r.slot):
			var plate=view.placed_names[r.slot]
			base=Vector2(plate.get_center().x,plate.position.y-9.)
		var label=str(r.value)
		var color=Color("ffd372") if r.strong else PAPER
		if r.fatal:
			color=Color("ff9169")
		match r.code:
			"heal":
				label="+"+label
				color=JADE
			"clean":
				label="解毒 "+label
				color=JADE
			"poison":
				label="毒 +"+label
				color=Color("c5fa79")
			"drain":
				label="內力 -"+label
				color=Color("dbbaff")
		var fade=1.-smoothstep(21.,36.,age)
		if view.damage_slots.has(r.slot):
			var rect=view.damage_slots[r.slot]
			var fs=int(rect.size.y)-5
			if not sizes.has(label):sizes[label]={}
			var metrics=sizes[label]
			while fs>=12:
				if not metrics.has(fs):metrics[fs]=ceilf(font.get_string_size(label,0,-1,fs).x)+14.
				if fs==12 or metrics[fs]-6.<=rect.size.x:break
				fs-=1
			var text_width=metrics.get(fs,rect.size.x)-14.
			var offset=Vector2((rect.size.x-text_width)*.5-1.,(rect.size.y+font.get_ascent(fs)-font.get_descent(fs))*.5+1.-2.*smoothstep(0.,9.,age))
			var at=(rect.position+offset).round()
			cv.draw_string_outline(font,at,label,0,-1,fs,6,Color(INK,fade))
			cv.draw_string(font,at,label,0,-1,fs,Color(color,fade))
			view.hit_boxes.append(rect)
			last_numbers.append(r.slot)
			continue
		var lift=(1.-exp(-age*.35))*33.+age*.44+sin(minf(1.,age/14.)*PI)*11.
		var compact=clock.total>4 or view.screen.x<900.
		var normal=(24 if dense else 29) if compact else 37
		if r.fatal:normal+=2 if dense else 3
		elif r.strong and not compact:normal+=4
		# A short lift with a stable width for group hits. Rapidly changing
		# widths and moving baselines used to send labels to alternating rows.
		if dense:lift=4.*smoothstep(0.,9.,age)+2.*smoothstep(19.,36.,age)
		var size=normal if dense else roundi(normal*(1.+.15*exp(-age*.22)*sin(age*.58)))
		if not sizes.has(label):sizes[label]={}
		var metrics=sizes[label]
		if not metrics.has(size):metrics[size]=ceilf(font.get_string_size(label,0,-1,size).x)+14.
		var stamp=54. if r.fatal and clock.total<=3 else 0.
		var width=metrics[size]+stamp
		var bounds=view.info_area
		var box=Rect2(Vector2(clampf(base.x-width*.5,bounds.position.x,bounds.end.x-width),clampf(base.y-lift-size,bounds.position.y,bounds.end.y-size-8.)),Vector2(width,size+8))
		var desired=box.position
		var done=false
		var saved=lanes.get(r.slot,Vector2.ZERO)
		# Look for the nearest clear lane on either side before shifting
		# above the next row of fighters. Retain the lane during the hit.
		for j in 82:
			var delta=saved if j==0 else Vector2.ZERO
			if j>=2:
				var ring=1+(j-2)/8
				var index=(j-2)%8
				var dir=LANES[index]
				delta=dir*Vector2(ceilf(width*.5)+1.,ceilf(size*.5)+5.)*ring
			box.position=desired+delta
			if not bounds.encloses(box):continue
			if view.occupied(box,view.hit_boxes) or view.occupied(box,view.label_boxes):continue
			if view.occupied(box,view.reserved_boxes):continue
			done=true
			if dense:lanes[r.slot]=delta
			break
		if not done:
			box.position=desired
			view.damage_overlap+=1
		view.hit_boxes.append(box)
		last_numbers.append(r.slot)
		if desired.distance_to(box.position)>9.:
			var tip=Vector2(clampf(base.x,box.position.x,box.end.x),clampf(base.y,box.position.y,box.end.y))
			cv.draw_line(tip,base,Color(color,.55*fade),1.3,true)
		var gleam=0. if stage.preferences.values[2]==1 else 1.-smoothstep(.0,4.,age)
		if stamp>0.:
			var seal=Rect2((box.position+Vector2(3.,box.size.y*.5-14.)).round(),Vector2(50.,28.))
			cv.draw_rect(seal,Color("962d22",.94*fade))
			cv.draw_rect(seal.grow(-2.),Color(PAPER,.74*fade),false,1.)
			cv.draw_string(stage.font if stage.font_available else ThemeDB.fallback_font,seal.position+Vector2(0.,21.),"擊倒",1,50.,19,Color(PAPER,fade))
			box=box.grow_individual(-stamp,0.,0.,0.)
		paint(cv,font,box,label,size,color.lerp(PAPER,gleam),fade,r.strong,compact)

# Display only confirmed turn/item changes. Store by role ID because a new
# round can reorder the field slots before the next frame is drawn.
func between_turns(stage,view):
	if support.is_empty():return
	for id in support.keys():
		if stage.clock-support[id][1]>=40.:support.erase(id)
	if stage.player.active or stage.picking or stage.preview_cross:return
	for slot in view.placed_bars:
		var id=stage.battle.Brole[slot].rnum
		if not support.has(id):continue
		var event=support[id]
		var age=stage.clock-event[1]
		var delta=int(stage.battle.R(slot).CurrentHP-event[2])
		if delta==0:continue
		var toxin=event[0]=="toxin"
		var label=("毒 " if toxin else "")+"%+d"%delta
		var tone=Color("c5fa79") if toxin else JADE if delta>0 else WOUND
		var font=digits(stage)
		var width=ceilf(font.get_string_size(label,0,-1,21).x)+14.
		var bar=view.placed_bars[slot]
		var area=Rect2(bar.get_center()-Vector2(width*.5,39.),Vector2(width,29.))
		var box=view.place(stage,area,[0,-29])
		if box.has_area():
			view.label_boxes.append(box)
			paint(stage.overlay,font,box,label,21,tone,1.-smoothstep(24.,40.,age),false,true)
