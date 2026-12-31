extends RefCounted
## Read the level table of the active pack. Experience can cross multiple
## thresholds in one battle, so the ending balance alone cannot give the gain.
const Art=preload("res://play/battle_art.gd")
const Book=preload("res://play/folio/binding.gd")
const MINT=Color("83efd2")
const GOLD=Color("ffd589")
const PAPER=Color("fff0cf")
const MUTED=Color("c0d1ca")
## 修炼成果只列会留下的变化，不列当前生命、内力这类会涨落的（字段名、显示名）
const STATS=[["MaxHP","生命上限"],["MaxMP","內力上限"],["Attack","攻擊"],["Defence","防禦"],["Speed","輕功"],["Medcine","醫療"],["MedPoi","解毒"],["UsePoi","用毒"],["DefPoi","抗毒"],["Fist","拳掌"],["Sword","御劍"],["Knife","耍刀"],["Unusual","特殊"],["HidWeapon","暗器"],["Knowledge","武學常識"],["Ethics","品德"],["AttPoi","攻擊帶毒"]]
var start={}
var credited={}
var before={}   ## 人物 → 修炼结算前的属性
var studied=[]  ## 修炼有成的人，一人一条

func begin(battle):
	start.clear()
	credited.clear()
	before.clear()
	studied.clear()
	for i in battle.BRoleAmount:
		if battle.Brole[i].Team==0:
			var r=battle.R(i)
			start[battle.Brole[i].rnum]=Vector2i(r.Level,r.Exp)
			note(battle,battle.Brole[i].rnum)

func credit(battle,id,amount):
	# exp_got is sent after the 16-bit cap, before CheckLevelUp consumes XP.
	credited[id]=battle.save.Rrole[id].Exp-start[id].y if start.has(id) else amount
	note(battle,id)

## 记下属性。升级在修炼之前结算、也加属性，所以每次发经验、升级后都重记，剩下的差值才是修炼带来的
func note(battle,id):
	if not start.has(id):return
	var r=battle.save.Rrole[id]
	var now={"MPType":r.MPType,"AttTwice":r.AttTwice}
	for pair in STATS:now[pair[0]]=r.get(pair[0])
	before[id]=now

## 内核 practice：此人的秘笈修成了 times 次（带武功的书一次升一级）
func practice(battle,names,id,book,times):
	if not start.has(id):return
	var r=battle.save.Rrole[id]
	var it=battle.save.Ritem[book]
	var was=before[id]
	var gains=[]
	for pair in STATS:
		var d=r.get(pair[0])-was[pair[0]]
		if d!=0:gains.append("%s %+d"%[pair[1],d])
	if r.MPType==2 and was.MPType!=2:gains.append("內力轉為陰陽調和")
	if r.AttTwice==1 and was.AttTwice!=1:gains.append("習得左右互搏")
	note(battle,id)
	var title=names.item[book].strip_edges()
	var result="修成"
	if it.Magic>0:
		title=names.magic[it.Magic].strip_edges()
		for j in 10:
			if r.Magic[j]!=it.Magic:continue
			var level=r.MagLevel[j]/100+1
			var old=maxi(0,level-times)
			result="習得" if old==0 and level==1 else "習得　%d 級"%level if old==0 else "%d → %d 級"%[old,level]
			if level>=10:result+="　臻至化境"
	studied.append({"id":id,"title":title,"result":result,"gains":gains})

func finish(battle):
	# Fallen allies receive individual XP but no shared pool or exp_got.
	# Recover just their actual gain from the two balances and levels spent.
	for id in start:
		if credited.has(id):continue
		var r=battle.save.Rrole[id]
		var prior=start[id]
		var delta=r.Exp-prior.y
		for lv in range(prior.x,r.Level):
			if lv>=1 and lv<=KysBattle.LevelUpList.size():
				delta+=KysBattle.LevelUpList[lv-1]&0xffff
		if delta>0 or r.Level>prior.x:credited[id]=delta

func progress(role):
	if role.Level>=KysBattle.MAX_LEVEL:return 0
	if role.Level<=0 or role.Level>KysBattle.LevelUpList.size():return -1
	return KysBattle.LevelUpList[role.Level-1]&0xffff

func text(cv,at,label,sz,tone,weight=false,align=0,width=-1.):
	var f=Art.display if weight else Art.display.base_font
	cv.draw_string(f,at.round(),label,align,width,sz,tone)

func centered(cv,at,label,sz,tone,heavy=false):
	text(cv,at-Vector2(320.,0.),label,sz,tone,heavy,1,640.)

func row(stage,id,rect,age):
	var cv=stage.overlay
	var r=stage.battle.save.Rrole[id]
	var old=start.get(id,Vector2i(r.Level,r.Exp))
	var gained=credited[id]
	var raised=old.x<r.Level
	var need=progress(r)
	var h=rect.size.y
	var w=rect.size.x
	var pt=Vector2(rect.position.x,rect.get_center().y)
	var tall=h>=80.
	var fs=24 if tall else 21 if h>=53. else 18
	var gap=fs*.34
	var c=MINT if raised else MUTED
	var glow=smoothstep(0.,14.,age)
	if raised:
		Book.wash(cv,rect.grow_individual(0,-2,0,-2),Color("196454",.22+.24*glow),Color("144f51",.02))
	var face=Art.face(r.HeadNum,stage.pack,id)
	var d=minf(h-8.,62. if tall else 54.)
	var frame=Rect2(pt+Vector2(6.,-d*.5),Vector2.ONE*d)
	if face:
		var src=face.get_size()
		var side=minf(src.x,src.y)
		Book.wash(cv,frame,Color("79837777"),Color("263e40a0"),false)
		cv.draw_texture_rect_region(face,frame,Rect2(Vector2((src.x-side)*.5,0.),Vector2.ONE*side))
		cv.draw_rect(frame,Color(c,.62),false,1.)
	var left=pt.x+maxf(61.,d+16.)
	var level_x=pt.x+w*.335
	var bar_x=pt.x+w*.54
	var bar_w=w*.27
	var who=stage.game.names.role[id].strip_edges()
	var sz=fs
	while sz>14 and Art.display.get_string_size(who,0,-1,sz).x>level_x-left-5.:sz-=1
	text(cv,Vector2(left,pt.y+sz*.34),who,sz,PAPER,true,0,level_x-left-4.)
	if raised:
		var y=pt.y+gap
		text(cv,Vector2(level_x,y),str(old.x),fs-1,MUTED)
		var a=Vector2(level_x+fs*1.32,pt.y)
		cv.draw_line(a,a+Vector2(21,0),MINT,1.7,true)
		cv.draw_polyline([a+Vector2(15,-5),a+Vector2(21,0),a+Vector2(15,5)],MINT,1.7,true)
		text(cv,Vector2(level_x+fs*1.32+30.,y),"%d 級"%r.Level,fs,MINT,true)
	else:
		text(cv,Vector2(level_x,pt.y+gap),"%d 級"%r.Level,fs,PAPER)
	var top=pt.y-1.
	var label="尚差 %d"%maxi(0,need-r.Exp) if need>0 else "已達滿級" if need==0 else "經驗 %d"%r.Exp
	text(cv,Vector2(bar_x,top),label,fs-3,c)
	if need>=0:
		var bar=Rect2(bar_x,pt.y+6.,bar_w,5. if h>=52. else 4.)
		var fraction=clampf(float(r.Exp)/need,0.,1.) if need>0 else 1.
		var before=0. if raised or need==0 else minf(fraction,float(old.y)/need)
		var end=lerpf(before,fraction,glow) if need>0 else 1.
		cv.draw_rect(bar,Color("334852"))
		if end>0.:
			var fill=Rect2(bar.position,Vector2(bar_w*end,bar.size.y))
			var tone=MINT if raised or need>0 else GOLD
			Book.wash(cv,fill,tone.darkened(.42),tone)
			if before>0.:cv.draw_rect(Rect2(bar.position,Vector2(bar_w*before,bar.size.y)),Color("64968d"))
			cv.draw_rect(Rect2(Vector2(fill.end.x-1.,bar.position.y),Vector2(1.5,bar.size.y)),PAPER)
	var gain=("%+d"%gained) if gained!=0 else "0"
	var value_size=fs+4
	var digits=stage.director.vitals.digits(stage)
	while digits.get_string_size(gain,0,-1,value_size).x>w*.18 and value_size>16:value_size-=1
	cv.draw_string(digits,Vector2(pt.x+w*.82,pt.y+gap+1.).round(),gain,2,w*.18-5.,value_size,GOLD)
	Book.rule(cv,left,rect.end.y,w-(left-pt.x))

## 一条修炼成果：谁、哪门武功、升到几级；属性增加写在下一行，太长就缩字
func study(stage,item,at,w,fs,age):
	var cv=stage.overlay
	var name=stage.game.names.role[item.id].strip_edges()
	Book.wash(cv,Rect2(at+Vector2(-6.,-fs*1.12),Vector2(w+6.,study_height(item,fs)-4.)),Color("196454",.3*smoothstep(0.,14.,age)),Color("144f51",.02))
	var f=Art.display
	var head=fs
	while head>13 and f.get_string_size(name+item.title+item.result,0,-1,head).x+head*1.8>w-8.:head-=1
	var x=at.x
	for part in [[name,PAPER],[item.title,GOLD],[item.result,MINT]]:
		text(cv,Vector2(x,at.y),part[0],head,part[1],true)
		x+=f.get_string_size(part[0],0,-1,head).x+head*.9
	if item.gains.is_empty():return
	var line="　".join(item.gains)
	var sz=fs-3
	while sz>12 and f.base_font.get_string_size(line,0,-1,sz).x>w-8.:sz-=1
	text(cv,at+Vector2(0.,fs*1.25),line,sz,MUTED,false,0,w-8.)

func study_height(item,fs):
	return fs*(1.75 if item.gains.is_empty() else 2.9)

func draw(stage,screen):
	Art.prepare()
	var cv=stage.overlay
	var won=stage.summary=="戰鬥勝利"
	var accent=GOLD if won else Color("f1a18d")
	var age=stage.clock-stage.result_at
	var count=credited.size()
	var tall=screen.y>screen.x
	var columns=2 if count>7 and screen.x>=1240. else 1
	var rows=ceili(float(count)/columns)
	# Practice results sit under the roster. Two per line on wide screens.
	var fs2=21 if tall else 18
	var pair=2 if studied.size()>1 and not tall else 1
	var heights=[]
	for k in range(0,studied.size(),pair):
		var h=0.
		for item in studied.slice(k,k+pair):h=maxf(h,study_height(item,fs2))
		heights.append(h)
	var extra=0.
	for h in heights:extra+=h
	if extra>0.:extra+=fs2*2.1
	var gap=minf(91. if tall else 71.,floorf((screen.y-220.-extra)/maxi(1,rows)))
	var size=Vector2(minf(screen.x-44.,1320. if columns==2 else 748. if count or extra>0. else 520.),(198.+gap*rows if count else 193.)+extra)
	var box=Rect2(((screen-size)*.5+Vector2(0,14.*(1.-smoothstep(0.,12.,age)))).round(),size)
	var mid=Vector2(box.get_center().x,box.position.y)
	cv.draw_rect(Rect2(Vector2.ZERO,screen),Color(.012,.031,.034,.46*smoothstep(0.,12.,age)))
	Book.paper(cv,box)
	var wash=Rect2(mid+Vector2(-188.,16.),Vector2(376.,61.))
	cv.draw_texture_rect(Art.strokes[1],wash,false,Color("76d2bc88" if won else "f67a5c88"))
	centered(cv,mid+Vector2(0.,60.),stage.summary,44,accent,true)
	for side in [-1,1]:
		var jewel=mid+Vector2(115.*side,44.)
		Book.diamond(cv,jewel,4.,accent)
		var first=Vector2(134.*side,0.)
		cv.draw_line(jewel,jewel+first,Color(accent,.36),1.,true)
	centered(cv,mid+Vector2(0.,94.),"%s   ·   第 %d 回合"%[stage.title,stage.last_round],21,MUTED)
	if count:
		var width=(size.x-24.)/columns
		for col in columns:
			var x=box.position.x+12.+col*width+15.
			var w=width-30.
			var y=mid.y+127.
			var fs=19 if tall else 17
			for item in [[.01,"參戰俠客"],[.335,"等級"],[.54,"距下次升級"]]:
				text(cv,Vector2(x+w*item[0],y),item[1],fs,Book.GOLD)
			text(cv,Vector2(x+w*.81,y),"所得經驗",fs,Book.GOLD,false,2,w*.19-4.)
			Book.rule(cv,x,y+8.,w,true)
		var i=0
		for id in credited:
			var cell=Rect2(box.position+Vector2(27.+floorf(float(i)/rows)*width,139.+(i%rows)*gap),Vector2(width-30.,gap))
			row(stage,id,cell,age-1.2*(i%rows))
			i+=1
	else:
		Book.rule(cv,mid.x-126.,mid.y+116.,252.,true)
	if extra>0.:
		var y=mid.y+(148.+gap*rows if count else 128.)
		var x=box.position.x+27.
		var w=size.x-54.
		text(cv,Vector2(x+6.,y+fs2),"修煉有成",fs2-1,Book.GOLD)
		Book.rule(cv,x,y+fs2*1.45,w,true)
		y+=fs2*2.75
		for k in studied.size():
			study(stage,studied[k],Vector2(x+6.+(k%pair)*w/pair,y),w/pair-14.,fs2,age-10.-4.*k)
			if k%pair==pair-1:y+=heights[k/pair]
	var hint="輕觸繼續" if stage.touch else preload("res://play/pad.gd").hint("回車或點擊繼續")
	centered(cv,mid+Vector2(0.,size.y-23.),hint,20 if stage.touch else 17,MUTED)
