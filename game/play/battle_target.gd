extends RefCounted
const Binding=preload("res://play/folio/binding.gd")
## Read-only projection of the targeting rules. Do not call SetAminationPosition
## for hover: a real square attack consumes one combat RNG draw per tile.
const DIRS=[Vector2i(-1,0),Vector2i(0,-1),Vector2i(1,0),Vector2i(0,1)]
const AMBER=Color("ffd584")
const RUST=Color("ff7150")
const MINT=Color("61e1c1")
const ZONES=["單體","直線","十字","方陣"]
var area=0
var span=0
var radius=0
var origin=Vector2i.ZERO
var candidates=[]
var tiles={}
var hits=[]
var route=[]
var movement=false
var aid=false
var title=""
var route_cost=-1
var picked=-1
var current=Vector2i(-99,-99)
var enabled=false
var forecast=preload("res://play/battle_forecast.gd").new()
var seen_sets={}

func inside(c):
	return c.x>=0 and c.x<64 and c.y>=0 and c.y<64

func configure(s,req,direction):
	var b=s.battle
	origin=Vector2i(b.Bx,b.By)
	area=1 if direction else int(req.get("area",0))
	span=int(req.get("step",0))
	radius=int(req.get("range",0))
	movement=s.command==0
	aid=s.command in [3,4]
	title=s.selection_name()
	candidates.clear()
	seen_sets.clear()
	s.pick_cells.clear()
	s.pick_dir=direction
	if direction:
		for v in DIRS:
			if inside(origin+v):s.pick_cells[origin+v]=true
	elif area==2:
		s.pick_cells[origin]=true
	else:
		for x in range(maxi(0,b.Bx-span),mini(63,b.Bx+span)+1):
			for y in range(maxi(0,b.By-span),mini(63,b.By+span)+1):
				if b.bf(3,x,y)>=0 and absi(x-b.Bx)+absi(y-b.By)<=span:
					s.pick_cells[Vector2i(x,y)]=true
	var team=b.Brole[s.acting].Team
	var options=[]
	# Target a reachable edge of the formation even when its centre is
	# outside the caster's reach. Sorting never touches combat RNG.
	if not movement:
		for cell in s.pick_cells:
			var group=[]
			for i in s.player.units:
				var role=b.Brole[i]
				if (role.Team==team)!=aid:continue
				var diff=Vector2i(role.X,role.Y)-origin
				var rel=Vector2i(role.X,role.Y)-cell
				match area:
					0:
						if rel==Vector2i.ZERO:group.append(i)
					1:
						var facing=cell-origin
						if diff.x*facing.y==diff.y*facing.x and (diff.x*facing.x+diff.y*facing.y)>0 and (diff.x*facing.x+diff.y*facing.y)<=span:group.append(i)
					3:
						if maxi(absi(rel.x),absi(rel.y))<=radius:group.append(i)
			if not group.is_empty():options.append([cell,group.size(),str(group)])
		# Keep the original initial aim even where several hit counts tie.
		options.sort_custom(func(a,b0):return a[1]>b0[1])
		for option in options:
			if seen_sets.has(option[2]):continue
			seen_sets[option[2]]=option[0]
			candidates.append(option[0])
	var initial=origin
	if not movement and not candidates.is_empty():initial=candidates[0]
	elif direction and not s.pick_cells.is_empty():initial=s.pick_cells.keys()[0]
	if movement:
		candidates=[]
		for v in DIRS:
			if origin+v in s.pick_cells:candidates.append(origin+v)
		if not candidates.is_empty():initial=candidates[0]
	refresh(s,initial)

func cycle_aim(s,step):
	if candidates.is_empty():return
	var cell=seen_sets.get(str(hits),s.hover)
	var i=candidates.find(cell)
	if i<0:i=-1 if step>0 else 0
	refresh(s,candidates[posmod(i+step,candidates.size())])

func oriented(c):
	var diff=c-origin
	if diff==Vector2i.ZERO:return c
	return origin+(Vector2i(signi(diff.x),0) if absi(diff.x)>=absi(diff.y) else Vector2i(0,signi(diff.y)))

func refresh(s,cell):
	if s.hover!=cell:
		s.empty_until=0.
		s.feedback=""
	s.hover=cell
	current=cell
	var b=s.battle
	tiles.clear()
	hits.clear()
	route.clear()
	picked=-1
	enabled=cell in s.pick_cells
	if enabled:
		picked=b.bf(2,cell.x,cell.y)
		if movement:
			route_cost=b.bf(3,cell.x,cell.y)
			route=trace(b,cell,route_cost)
		else:
			match area:
				0:tiles[cell]=true
				1:
					for j in range(1,span+1):
						var q=origin+(cell-origin)*j
						if inside(q):tiles[q]=true
				2:
					for j in range(1,span+1):
						for v in DIRS:
							if inside(origin+v*j):tiles[origin+v*j]=true
				3:
					for x in range(maxi(0,cell.x-radius),mini(63,cell.x+radius)+1):
						for y in range(maxi(0,cell.y-radius),mini(63,cell.y+radius)+1):
							tiles[Vector2i(x,y)]=true
			for i in s.player.units:
				var role=b.Brole[i]
				if Vector2i(role.X,role.Y) not in tiles:continue
				if (role.Team==b.Brole[s.acting].Team)!=aid:continue
				hits.append(i)
			if (s.command in [2,3,4,5] or (s.command==1 and s.magic_index==KysBattle.REUNION)) and hits.is_empty():enabled=false
	forecast.clear()
	if enabled and s.command in [1,5] and not hits.is_empty():
		forecast.prepare(b,s.acting,s.magic_index if s.command==1 else -1,s.item_index if s.command==5 else -1,hits,picked)
	s.pick_layer.queue_redraw()
	if s.ui_box:
		s.ui_box.queue_redraw()
		if s.picking and s.ui_box.controls.size()>0:s.ui_box.controls[0].disabled=not enabled

func trace(b,cell,cost):
	# Match MoveAmination's predecessor order and enemy-adjacency tie break.
	var result=[cell]
	var at=cell
	for distance in range(cost-1,-1,-1):
		var chosen=at
		for v in [Vector2i.RIGHT,Vector2i.LEFT,Vector2i.DOWN,Vector2i.UP]:
			var prev=at+v
			if not inside(prev) or b.bf(3,prev.x,prev.y)!=distance:continue
			chosen=prev
			if b.bf(7,prev.x,prev.y)==0 or prev==cell:break
		if chosen==at:return []
		result.push_front(chosen)
		at=chosen
	return result

func details(s):
	var detail="步數上限 %d"%span if movement else "%s    射程 %d 格"%[ZONES[area],span]
	if area==3:detail+="    半徑 %d 格"%radius
	if not enabled:
		var help="請選擇我方人物" if aid else "請選擇敵方人物" if s.command in [2,5] else "請選擇亮起的格子"
		return [title,detail,help,"",""]
	if movement:
		return [title,detail,"行走 %d 步"%route_cost,"剩餘 %d 步"%maxi(0,span-route_cost),"再點原格移動　長按精準定位" if s.touch else "沿金線行走，點格確認"]
	var info="覆蓋 %d 格    目標 %d 人"%[tiles.size(),hits.size()]
	var lineup=[]
	for i in hits:lineup.append(s.director.name_of(s,i))
	if hits.is_empty():return [title,detail,info,"範圍內沒有有效目標","此招以自身為中心" if area==2 else "可移動游標重新選擇"]
	if not forecast.rows.is_empty():
		return [title,detail,forecast.summary(),"",""]
	if hits.size()==1:
		var actor=s.battle.R(hits[0])
		var extra=""
		if actor.Hurt>0:extra+="  傷%d"%actor.Hurt
		if actor.Poison>0:extra+="  毒%d"%actor.Poison
		return [title,detail,info,lineup[0],"生命 %d / %d"%[actor.CurrentHP,actor.MaxHP]+extra]
	return [title,detail,info,"、".join(lineup.slice(0,3)).left(15),"另有 %d 人"%(hits.size()-3) if hits.size()>3 else ""]

func diamond(s,c):
	var p=s.player.transform*s.player.project_cell(c.x,c.y)
	var half=s.director.PITCH*s.player.scale.x
	return PackedVector2Array([p+Vector2.UP*half*.5,p+Vector2.RIGHT*half,p+Vector2.DOWN*half*.5,p+Vector2.LEFT*half])

func draw(s):
	var cv=s.pick_layer
	var hot=MINT if aid else RUST
	var ink=MINT if movement else AMBER
	for c in s.pick_cells:
		var pts=diamond(s,c)
		cv.draw_primitive(pts,[Color(ink,.16)],[])
		pts.append(pts[0])
		Binding.strokes(cv,pts,Color(ink,.44),1.05,true)
	for c in tiles:
		var pts=diamond(s,c)
		cv.draw_primitive(pts,[Color(hot,.27)],[])
		for j in 4:
			if c+DIRS[[0,3,2,1][j]] not in tiles:
				cv.draw_line(pts[j],pts[(j+1)%4],Color(hot,.98),2.6,true)
	if route.size()>1:
		var path=PackedVector2Array()
		for cell in route:path.append(s.player.transform*s.player.project_cell(cell.x,cell.y))
		Binding.strokes(cv,path,Color("503721"),6.5,true)
		Binding.strokes(cv,path,AMBER,3.3,true)
		for point in path:Binding.disc(cv,point,4.,AMBER)
	if enabled:
		var pts=diamond(s,current)
		cv.draw_primitive(pts,[Color(AMBER,.38)],[])
		pts.append(pts[0])
		Binding.strokes(cv,pts,Color("fff2c8"),3.,true)
		if s.touch and (s.gestures.direct.active(s) or s.gestures.direct.tracking):
			var center=s.player.transform*s.player.project_cell(current.x,current.y)
			var amp=4.+1.4*sin(s.clock*.17)
			for i in 4:
				var top=pts[i]+(pts[i]-center).normalized()*amp
				var a=top.direction_to(pts[posmod(i-1,4)])
				var b=top.direction_to(pts[i+1])
				var shape=PackedVector2Array([top+a*11.,top,top+b*11.])
				Binding.strokes(cv,shape,Color("40280f"),5.,true)
				Binding.strokes(cv,shape,Color("ffe592"),2.7,true)
