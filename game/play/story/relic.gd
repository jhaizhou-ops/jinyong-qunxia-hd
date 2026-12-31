extends RefCounted
## The reward already exists in the kernel at this point. This page is read-only.
const Art=preload("res://play/battle_art.gd")
const Binder=preload("res://play/folio/binding.gd")
const Stroke=Color("ffdf9c")
const SOURCES={79:"風清揚傳劍",117:"謝遜贈刀",148:"郭靖贈書"}
const EFFECTS={"sword":79,"blade":117,"petal":148,"music":1,"wind":1,"pair":1,"edge":2,"snow":2,"moon":2,"steel":3,"snake":3,"gold":3,"thread":4,"banner":4,"flame":5,"sun":5,"dragon":5,"circle":6,"stars":6,"coin":6,"feather":7,"abyss":7,"sand":7}
static var cached={}
var spec=[]
var movement=""
var source=""
var place=""
var title=""
var resolution=""
var learned=false
var books=false
var phase=0.
const COUPLET="飛雪連天射白鹿笑書神俠倚碧鴛"
var backdrop
var art
var id=-1
var time=0.
var collected=[]
var outcomes=[]
var done=false
var voice
var glow

func prime(which,live=null):
	if live:
		backdrop=live
	elif cached.has(which):
		backdrop=cached[which]
	else:
		var image=Image.new()
		var fields=which.split(":")
		var path="res://play/story/"
		path+=("paint/"+fields[0] if fields.size()>1 else "peaks"+which)+".bin"
		if image.load_png_from_buffer(FileAccess.get_file_as_bytes(path))==OK:
			if fields.size()>1:
				var height=image.get_height()/2
				image=image.get_region(Rect2i(0,int(fields[1])*height+5,image.get_width(),height-10))
			backdrop=Art.texture(image)
			if cached.size()>=3:cached.erase(cached.keys()[0])
			cached[which]=backdrop
	glow=GradientTexture2D.new()
	glow.width=128
	glow.height=128
	glow.fill=GradientTexture2D.FILL_RADIAL
	glow.fill_from=Vector2(.5,.5)
	glow.fill_to=Vector2(1.,.5)
	var grad=Gradient.new()
	grad.offsets=PackedFloat32Array([0.,.15,.54,1.])
	grad.colors=PackedColorArray([Color.WHITE,Color(1,1,1,.76),Color(1,1,1,.22),Color(1,1,1,0)])
	glow.gradient=grad

static func book_state(u):
	var original=u.game.pack=="original"
	var shelf=83 if original else 25
	var first=11 if original else 79
	var flags=[]
	for j in 14:
		flags.append(u.amount(j+144)>0 or u.s.ddata(shelf,first+j,5)==4664)
	return flags

func open(u,gift):
	id=gift.item
	var route=u.game.story_route
	learned=gift.magic>=0
	books=not learned and id>=144 and id<=157
	title=(u.names.magic[gift.magic] if learned else u.item_name(id)).replace("\r","").replace("\n","")
	spec=route.rewards.art["m"+str(gift.magic) if learned else str(id)]
	movement=spec[2]
	phase=fposmod((id+gift.magic)*.618,1.)
	# The catalogue has its own illustrations. During a handover, keep the
	# giver's surroundings under the item and its signature effects.
	var in_scene=gift.event>=0 and u.v and not u.classic
	prime(spec[1],u.v.lens_vp.get_texture() if in_scene else null)
	outcomes=gift.notes.duplicate()
	place=u.place_name
	source="天書入藏" if books else ("武學傳承" if learned else ("所得秘笈" if u.s.Ritem[id].ItemType==2 else "收入行囊"))
	if u.game.pack=="original" and ((gift.event==284 and id==79) or (gift.event==65 and id==117) or (gift.event in [466,469] and id==148)):
		source=SOURCES[id]
	if learned:
		source=u.names.role[gift.actor]+"習得"
		art=Art.face(u.s.Rrole[gift.actor].HeadNum,u.game.pack)
		if not art:art=u.item_pic(id,true) if id>=0 else Art.icons[1]
		resolution="武功已記入人物誌"
	else:
		art=u.item_pic(id,true)
		var item=u.s.Ritem[id]
		var gains=[]
		if item.ItemType==1:
			for stat in [["攻擊",item.AddAttack],["防禦",item.AddDefence],["輕功",item.AddSpeed]]:
				if stat[1]!=0:gains.append("%s %+d"%stat)
		resolution="　".join(gains) if gains else ("秘笈已入行囊" if item.ItemType==2 else "已收入行囊")
	time=1.82 if u.game.still_panels else 0.
	done=u.game.still_panels
	collected=book_state(u) if books else []
	var host=u.game.ensemble
	if host.levels[2]>0:
		var wav=AudioStreamWAV.new()
		wav.format=AudioStreamWAV.FORMAT_16_BITS
		wav.mix_rate=44100
		wav.data=FileAccess.get_file_as_bytes("res://play/story/cue%d.bin"%EFFECTS.get(movement,148))
		voice=AudioStreamPlayer.new()
		voice.stream=wav
		voice.pitch_scale=1. if id in [79,117,148] else pow(2.,(int(phase*5)-2)/12.)
		voice.volume_linear=host._gain(2)*.79
		u.add_child(voice)
		voice.play()

func close():
	if is_instance_valid(voice):
		voice.stop()
		voice.queue_free()
	voice=null
	outcomes.clear()
	art=null
	backdrop=null
	glow=null
	id=-1

func update(u,dt):
	if not u.game.still_panels:
		time+=dt
		u.queue_redraw()
	if time>=1.44:done=true

func advance(u):
	if not done:
		time=1.8
		done=true
		u.queue_redraw()
		return
	u.cue("back")
	u.answer(true)

func shine(u,center,dims,c):
	u.draw_texture_rect(glow,Rect2(center-dims*.5,dims),false,c)

func sword_fan(u,p,span,t):
	for j in 9:
		var k=t-.06*j
		if k<=0. or k>.96:continue
		var axis=Vector2.from_angle(-PI*.83+.253*j)
		var side=axis.orthogonal()
		var pos=p+axis*span*.87*(1.-pow(1.-minf(1.,k*1.8),3.))
		var root=p+axis*span*(.14+smoothstep(.1,.96,k)*.72)
		var alpha=sin(k/.96*PI)
		var h=side*3.8*alpha
		u.draw_colored_polygon([root,pos+h,pos+axis*21.,pos-h],Color(.87,1.,.96,alpha*.95))
		shine(u,pos,Vector2(52,52),Color(.58,.98,.87,.6*alpha))

func motes(u,p,span,t,color):
	for j in 66:
		var seed=fposmod(j*.618033+phase,1.)
		var q=fposmod(j*.75931+.24,1.)
		var life=fposmod(t*(.18+.11*q)+seed,1.)
		var alpha=sin(life*PI)*smoothstep(0.,.38,t)
		var point=p+Vector2((q-.45)*1.3+.095*sin(6*life+j),.74-life*1.53)*span
		if movement=="snow":
			point=p+Vector2((q-.6)*1.66+.31*life+.04*sin(t+j),life*1.6-.78)*span
			u.draw_circle(point,.85+seed*2.6,Color(Color.WHITE,alpha*.84),true,-1.,true)
		elif movement in ["feather","wind","sand","music"]:
			var direction=Vector2.from_angle(-.36+.28*sin(t+seed*TAU))
			point=p+Vector2(life*1.7-.86,q*1.23-.6-.19*life+.12*sin(5*life+j))*span
			var len0=seed*8.+2.
			var side=direction.orthogonal()*len0*.29
			u.draw_colored_polygon([point-direction*len0,point-side,point+direction*len0,point+side],Color(color,alpha*.72))
		elif movement=="petal":
			point=p+Vector2((q-.58)*1.38+.34*life+.11*cos(7*life+j),life*1.65-.85)*span
			var axis=Vector2.from_angle(t*(.82+q)+j)*(.9+q)*6.
			var h=axis.orthogonal()*(.55+.35*sin(t*3+j))
			var outline=[point-axis,point-axis*.43-h*.8,point+axis*.44-h,point+axis*.97-h*.4,point+axis*.83,point+axis+h*.35,point+axis*.38+h*.82,point-axis*.46+h*.57]
			u.draw_colored_polygon(outline,Color(color.lerp(Color("fff1e0"),q*.65),alpha*.92))
			u.draw_line(point-axis,point+axis*.42,Color(.94,.4,.38,alpha*.45),1.,true)
		elif movement in ["blade","steel","flame","banner"]:
			u.draw_line(point,point+Vector2(-4,9)*(1.+seed),Color(color,alpha),1.+q,true)
			shine(u,point,Vector2(15,16),Color(1.,.36,.04,alpha*.65))
		else:
			Binder.diamond(u,point,1.+q*3.,Color(1.,1.,.9,alpha*.88))

func draw_object(u,center,span,t,color):
	var ease=1.-pow(1.-smoothstep(.17,.98,t),2.)
	var ink=smoothstep(.12,.54,t)
	var spot=center+Vector2(0.,(1.-ease)*span*.16)
	if movement in ["blade","steel","flame","banner"]:
		var impact=smoothstep(.08,.37,t)
		spot=center+span*(1.-impact)*Vector2(.21,-.27)
		if t>.37:spot.y+=9.*sin((t-.37)*32.)*exp(-12.*(t-.37))
		ink=smoothstep(.11,.34,t)
	elif movement=="sword":sword_fan(u,center,span,t)
	shine(u,center+Vector2(0.,span*.35),Vector2(span*.87,span*.23),Color(.015,.022,.036,ink*.87))
	var extent=span*(.8+.2*ease)
	var rect=Rect2(spot-Vector2.ONE*extent*.5,Vector2.ONE*extent)
	if movement in ["blade","steel","flame","banner"]:
		for j in 6:
			var o=Vector2.from_angle(j*TAU/6.)*4.
			u.draw_texture_rect(art,Rect2(rect.position+o,rect.size),false,Color(1.,.6,.25,ink*.22))
		var k=clampf((t-.35)*1.5,0.,1.)
		if k>0. and k<1.:
			for j in 26:
				var a=j*2.37
				var dir=Vector2(cos(a),-absf(sin(a)))
				var pt=center+Vector2(-.28,.29)*span+dir*span*.6*k+Vector2.DOWN*k*k*span*.34
				u.draw_line(pt,pt+dir*14.,Color(1.,.72,.32,1.-k),2.,true)
	u.draw_texture_rect(art,Rect2(rect.position+Vector2(3,10),rect.size),false,Color(.025,.028,.025,.68*ink))
	u.draw_texture_rect(art,rect,false,Color(1.,1.,1.,ink))
	if movement in ["blade","steel","flame","banner"]:
		var k=clampf((t-.38)*1.25,0.,1.)
		var point=spot+Vector2(-.382+.64*k,.383-.642*k+.067*sin(PI*k))*extent
		shine(u,point,Vector2(88,88),Color(1.,.81,.42,sin(k*PI)*.9))
		shine(u,point,Vector2(221,8),Color(1.,.99,.84,sin(k*PI)))
	motes(u,center,span,t,color)

func paint(u):
	var w=u.W
	var h=u.H
	var t=time
	var a=Color(spec[3])
	var c=Rect2(-u.position/u.scale,u.get_viewport_rect().size/u.scale)
	var fade=smoothstep(0.,.26,t)
	if backdrop is ViewportTexture:
		u.draw_rect(c,Color(.015,.047,.065,fade*.48))
	elif backdrop:
		u.draw_rect(c,Color(.015,.047,.065,fade))
		var dims=backdrop.get_size()
		var pick=c.size/maxf(c.size.x/dims.x,c.size.y/dims.y)
		pick*=.96+.04*smoothstep(0.,4.,t)
		u.draw_texture_rect_region(backdrop,c,Rect2((dims-pick)*Vector2(.21,.4),pick),Color(1,1,1,fade))
	var ink=Color("061119")
	Binder.wash(u,c,Color(ink,0.),Color(ink,fade*.8),not u.tall)
	if u.tall:Binder.wash(u,Rect2(0,h*.29,w,h*.71),Color(ink,0.),Color(ink,.96*fade),false)
	var span=minf(w*.68,h*.41) if u.tall else minf(w*.39,h*.61)
	var center=Vector2(w*.5,h*.305) if u.tall else Vector2(w*.313,h*.503)
	signature(u,center,span,t,a)
	draw_object(u,center,span,t,a)
	var cx=w*(.5 if u.tall else .734)
	var cy=h*(.637 if u.tall else .43)
	var breadth=minf(600,w*.87 if u.tall else w*.437)
	var left=cx-breadth*.5
	var caption=smoothstep(.38,.92,t)
	var color=Color(Stroke,caption)
	u.mid(place+"    ·    "+source,left,cy-99,breadth,25,Color(a,caption))
	var name=title
	var fs=mini(74,floori((breadth-70.)/(1.12*maxi(1,name.length()))))
	for j in name.length():
		var k=smoothstep(.46+j*.082,.8+j*.082,t)
		var dx=(j-(name.length()-1)*.5)*fs*1.12
		u.mid(name[j],cx+dx-fs*.6,cy-24+(1.-k)*20,fs*1.2,fs,Color(u.IVORY,k))
	if t>.88:
		var k=smoothstep(.88,1.18,t)
		Binder.seal(u,Vector2(cx+name.length()*fs*.56+7,cy-44-16*(1.-k)),spec[0],22)
	var reach=breadth*.41*smoothstep(.48,1.2,t)
	for side in [-1,1]:
		u.draw_line(Vector2(cx,cy+44),Vector2(cx+reach*side,cy+44),Color(Stroke,caption*.65),1.1,true)
	Binder.diamond(u,Vector2(cx,cy+44),5.,color)
	u.mid(spec[4] if spec[4] else "江湖路遠，珍重此物",left,cy+90,breadth,28,Color(Stroke,smoothstep(.9,1.24,t)))
	if t>1.04:
		if books:
			var stride=breadth/14.
			for j in 14:
				var px=left+stride*j
				var r=Rect2(px+2,cy+139,stride-4,47)
				if j==id-144:
					u.draw_rect(r,Binder.VERMILION)
					shine(u,r.get_center(),Vector2(84,94),Color(1.,.67,.4,.7*(1.-smoothstep(1.3,2.,t))))
				u.draw_rect(r,Color(Stroke,.58 if collected[j] else .22),false,1.)
				u.mid(COUPLET[j],px,cy+162,stride,22,u.IVORY if collected[j] else Color("91a0a1"))
			u.mid("天書已集　%d / 14"%collected.count(true),left,cy+224,breadth,22,u.IVORY)
		else:
			if outcomes:
				for j in outcomes.size():
					var k=smoothstep(1.+.055*j,1.32+.055*j,t)
					u.mid(outcomes[j],left,cy+143+j*32,breadth,22,Color(u.IVORY,k))
			else:
				u.mid(resolution,left,cy+159,breadth,23,Color(u.IVORY,smoothstep(1.,1.4,t)))
	if fade>.86:Binder.edge(u,Rect2(20,18,w-40,h-36),27.)
	if done:u.btn("claim","繼續" if learned or u.scene_score.pending else "收下",cx-112,h-118,224,79,2,25)
	else:u.hits["claim"]=Rect2(cx-112,h-118,224,79)

# Each path is built from advancing strokes. No rotating decal, and no battle RNG.
func signature(u,p,span,t,c):
	var attack=smoothstep(.02,.65,t)
	var tail=1.-smoothstep(1.35,3.8,t)*.68
	var r=span*.57
	match movement:
		"sun","stars","dragon","coin":
			var count=9 if movement=="sun" else (18 if movement=="dragon" else 14)
			var prior=null
			for j in count:
				var q=clampf((t-j*.028)*2.,0.,1.)
				var theta=j*TAU/count-PI*.5
				var axis=Vector2.from_angle(theta)
				var pt=p+axis*r*(.58+.42*q+.03*sin(theta*4+t))
				if movement=="stars":pt+=axis*r*.16*cos(j*3.8)
				var strength=sin(PI*q)*.6+.4*q
				if prior!=null:u.draw_line(prior,pt,Color(c,.48*q*tail),1.,true)
				shine(u,pt,Vector2.ONE*(33.+46.*strength),Color(c,strength*tail))
				Binder.diamond(u,pt,3.+strength*4.,Color(Stroke,strength*tail))
				u.draw_line(pt,pt+axis*r*.32*(1.-q),Color(Color.WHITE,strength*tail),1.6,true)
				prior=pt
		"moon","circle","abyss","pair":
			silk(u,p,r,t,c,attack,tail)
		"thread","snake","music","wind","feather","sand":
			for i in (11 if movement=="thread" else 6):
				var line=PackedVector2Array()
				var musical=movement=="music"
				var q=smoothstep(.0,.86,t-float(i)*.029)
				for j in range(1+floori(61.*q)):
					var b=j/61.
					var rad=(.19 if musical else .36)+i*.014
					var m=sin(b*(TAU if musical else 5.)-t*1.56+i*.31)*rad
					var pos=Vector2((b-.5)*3.1,(-.17+i*.056)+m)
					if movement=="snake":pos=Vector2(m,(b-.5)*2.)
					if movement=="thread":pos.y+=.36-b*.91
					line.append(p+pos*r)
				if line.size()>1:
					u.draw_polyline(line,Color(c,(.62-i*.028)*tail),1.3,true)
					shine(u,line[-1],Vector2.ONE*25.,Color(Stroke,.7*q*tail))
		"steel","edge","blade","flame","banner":
			for j in 5:
				var q=clampf((t-.054*j)*1.58,.0,1.)
				var axis=Vector2.from_angle(-.82+.106*(j-2))
				var k=p+axis*r*(-1.4+q*2.6)
				u.draw_line(k-axis*r*.7,k,Color(c,sin(q*PI)),2.,true)
				shine(u,k,Vector2.ONE*74.,Color(c,.7*sin(q*PI)))

# Ink trails thicken under pressure then dry out at the tip. The catalogue
# still controls which art, hue, timing and subject the player receives.
func silk(u,origin,r,t,c,attack,tail):
	if attack<.003:return
	var moon=movement=="moon"
	var pair=movement=="pair"
	var sea=movement=="abyss"
	var branches=1 if moon else 2
	for i in branches:
		var side=1. if i==0 else -1.
		var extent=(3.46 if moon else 2.33 if pair else 3.04 if sea else 2.67)
		var start=(-2.42 if moon else -.53 if sea else .92)+PI*i
		var path=PackedVector2Array()
		var hair=PackedVector2Array()
		var edge=PackedColorArray()
		var soft=PackedColorArray()
		var tips=PackedColorArray()
		for j in 49:
			var f=j/48.
			var theta=start+extent*attack*f*(side if pair else 1.)+.09*t
			var curve=Vector2.from_angle(theta)
			var power=pow(maxf(0.,sin(PI*f)),.82)
			var distance=1.0+.036*sin(theta*3.+i)+.07*f
			if sea:distance=1.2-.34*f+.24*(1.-attack)
			if pair:distance=.96-.15*sin(theta*2.)
			if moon:distance=1.07-.075*power
			var v=curve*r*distance
			if sea:v.y*=.79
			if pair:v=Vector2(v.x*1.13,v.y*.61).rotated(-.54)
			var point=origin+v
			var pressure=power*(.62+.38*sin(f*5.3+1.9*i))
			var streak=.83+.17*sin(theta*14.+i)
			var a=clampf(pressure*streak*attack*tail,0.,1.)
			path.append(point)
			hair.append(point+v.normalized()*(4.+.072*r*power+.007*r*sin(f*12.)))
			soft.append(Color(c,.14*a))
			edge.append(Color(c.lerp(Color("fff6d8"),.44),a*.94))
			tips.append(Color(c,a*.54*smoothstep(-.52,.85,sin(theta*7.8))))
		u.draw_polyline_colors(path,soft,8.2,true)
		u.draw_polyline_colors(path,edge,1.85,true)
		u.draw_polyline_colors(hair,tips,1.35,true)
		for k in [12,26,38]:
			var q=path[k]
			var a=edge[k].a
			shine(u,q,Vector2(62,46),Color(c,.41*a))
			u.draw_circle(q,1.9,Color("fff2cf",a),true,-1.,true)

