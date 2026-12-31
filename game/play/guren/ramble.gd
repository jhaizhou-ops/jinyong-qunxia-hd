extends RefCounted
# Ambient life is local to the active scene. No writes to map, save, collision,
# quest random stream or guest identity. Only a standing guest's live contact moves.
const DIRS=[Vector2.RIGHT,Vector2.DOWN,Vector2.LEFT,Vector2.UP]
var circles={}
var clock=0.
var rng=RandomNumberGenerator.new()

func setup(rows,place):
 rng.seed=199601+place*193
 for id in rows:
  var row=rows[id]
  var spec=row.spec
  row.body=row.actor.get_node("Breath")
  row.station=Vector2(spec.x,spec.z)
  row.origin_cell=row.cell
  row.rest_angle=row.actor.rotation.y
  row.goal_angle=row.rest_angle
  row.hold=rng.randf_range(2.3,6.8)
  row.roam=row.has("home") and row.person.key!="guide" and row.person.model=="PandaGuide" and not spec.get("stay",false) and not spec.has("yield_event")
  row.chat=spec.get("circle","")
  row.transit=false
  row.travel=0.
  row.reserved=-1
  if row.chat!="":
   if not circles.has(row.chat):circles[row.chat]=[]
   circles[row.chat].append(id)

func at(row):
 return Vector2(row.actor.position.x,row.actor.position.z)

func circle(ui,rows,IDs):
 var present=[]
 for id in IDs:
  if rows.has(id) and rows[id].actor.visible:present.append(id)
 var num=present.size()
 if num<2:return
 # Idle conversation with turn taking: one raises a paw, the listener nods
 # a moment later. No ambient text or quest dialogue.
 var span=3.8+.17*(IDs[0]%4)
 var t=clock+float(IDs[0]%13)*.83
 var ix=int(t/span)%num
 var local=fposmod(t,span)
 if overheard!="" and voice in present:
  ix=present.find(voice)
  local=fposmod(elapsed,2.65)
 var speaker=present[ix]
 for j in num:
  var r=rows[present[j]]
  var body=r.body
  r.together=true
  var peer=present[(j+1)%num] if present[j]==speaker else speaker
  var delta=at(rows[peer])-at(r)
  var angle=atan2(delta.x,delta.y)
  var talking=present[j]==speaker
  # A three-quarter pose keeps both faces readable across the tea table.
  if r.has("home"):
   r.goal_angle=lerp_angle(angle,r.rest_angle,.28)
   if not r.get("greeted",false):
    r.actor.rotation.y=r.goal_angle
    r.greeted=true
  var toward=wrapf(angle-r.actor.rotation.y,-PI,PI)
  body.social_yaw=clampf(toward,-.54,.54)
  if talking:
   body.explain=body.pulse(local,.18,.73,1.30,1.91)+.32*body.pulse(local,1.90,2.21,2.36,2.72)
  else:
   var lag=.21*j
   body.listen=body.pulse(local-lag,1.03,1.33,1.42,1.74)+.52*body.pulse(local-lag,1.79,1.99,2.06,2.37)

func clear(ui,rows,row,src,dst,player):
 var w=ui.v.walker
 var x=roundi(dst.x)
 var z=roundi(dst.y)
 var cell=x+z*64
 if x<1 or x>62 or z<1 or z>62 or not w.legal(x,z):return false
 if ui.s.sdata(ui.place,3,z,x)>=0 or ui.core.map.would_trigger(z,x):return false
 if not w.can(src.x,src.y,dst.x,dst.y):return false
 if dst!=Vector2(x,z):
  var tile=Vector2(x,z)
  if not w.can(tile.x,tile.y,dst.x,dst.y):return false
 if absf(ui.v.ground(x,z)-row.home.y)>.095:return false
 var mid=src.lerp(dst,.5)
 if absf(ui.v.ground(mid.x,mid.y)-row.home.y)>.095:return false
 if dst.distance_squared_to(player)<6.25:return false
 # Never advance onto a one-tile bridge, door, narrow stair or other guest.
 var sides=0
 for d in DIRS:
  if w.legal(x+d.x,z+d.y):sides+=1
 if sides<3:return false
 for r in rows.values():
  if r.actor==row.actor or not r.actor.visible:continue
  if r.cell==cell or r.origin_cell==cell or r.reserved==cell or at(r).distance_squared_to(dst)<1.90:return false
 for e in ui.people:
  if e.id>=10000:continue
  if e.cell==cell or Vector2(e.pos.x,e.pos.z).distance_squared_to(dst)<1.38:return false
 return true

func plan(ui,rows,r,player):
 var src=Vector2(r.home.x,r.home.z)
 var options=[]
 var offset=rng.randi_range(0,3)
 for i in 4:
  var dst=src+DIRS[(i+offset)%4]
  if dst.distance_squared_to(r.station)>4.01:continue
  if not clear(ui,rows,r,src,dst,player):continue
  options.append(dst)
 if not options.is_empty():
  var goal=options[0]
  if src!=r.station and rng.randf()<.78:
   for pt in options:
    if pt.distance_squared_to(r.station)<goal.distance_squared_to(r.station):goal=pt
  var step=goal-src
  r.from_pos=src;r.to_pos=goal
  r.goal_angle=atan2(step.x,step.y)
  r.travel=0.
  r.duration=rng.randf_range(1.24,1.61)
  r.transit=true
  r.reserved=roundi(goal.x)+roundi(goal.y)*64
 else:
  r.goal_angle=r.rest_angle+rng.randf_range(-1.02,1.02)
  r.hold=rng.randf_range(4.,8.)

func face(r,yaw,dt):
 var last=r.actor.rotation.y
 var d=wrapf(yaw-last,-PI,PI)
 if absf(d)<.006:return true
 var step=clampf(d,-dt*3.35,dt*3.35)
 r.actor.rotation.y=last+step
 r.body.shuffle=clampf(absf(d),0.,1.)
 return absf(d)<.11

func move(ui,rows,r,player,dt):
 var pos=Vector2(r.home.x,r.home.z)
 var dest=r.to_pos
 if not face(r,r.goal_angle,dt):return
 # Recheck whenever the story has rebuilt the visible cast or the next tile.
 if not clear(ui,rows,r,pos,dest,player):
  if pos.distance_squared_to(r.from_pos)<.0001:
   r.transit=false;r.reserved=-1;r.hold=2.
  elif dest.distance_squared_to(player)>=6.25 and r.travel<.5:
   var old=r.from_pos
   r.from_pos=r.to_pos;r.to_pos=old;r.travel=1.-r.travel
   r.reserved=roundi(old.x)+64*roundi(old.y)
   r.goal_angle+=PI
  return
 r.travel=minf(1.,r.travel+dt/r.duration)
 var t=r.travel
 # Symmetric ease at the ends; stride phase follows displacement, not time.
 var distance=t*t*(3.-2.*t)*.56+t*.44
 var p=r.from_pos.lerp(dest,distance)
 var cell=roundi(p.x)+64*roundi(p.y)
 var y=ui.v.ground(p.x,p.y)+r.spec.get("lift",0.)
 r.home=Vector3(p.x,y,p.y)
 r.actor.position=r.home
 r.cell=cell
 r.hit.cell=cell
 r.hit.pos=r.home+Vector3.UP*1.18*r.actor.scale.y
 r.body.pace=distance*2.
 r.body.walking=true
 if t>=1.:
  r.transit=false
  r.reserved=-1
  r.hold=rng.randf_range(3.8,8.9)
  r.goal_angle=r.rest_angle+rng.randf_range(-.43,.43)

func tick(ui,rows,player,dt):
 dt=minf(dt,.067)
 clock+=dt
 for row in rows.values():
  var b=row.body
  row.together=false
  b.ambient_left=.12
  b.walking=false;b.shuffle=0.;b.explain=0.;b.listen=0.;b.social_yaw=0.
 hear(ui,rows,player,dt)
 if ui.game.still_panels:return
 for ids in circles.values():circle(ui,rows,ids)
 for id in rows:
  var r=rows[id]
  if not r.roam or not r.actor.visible:continue
  var delta=player-at(r)
  var d2=delta.length_squared()
  if d2>484.:continue
  if r.together and ui.locked!=id and d2>3.61 and r.offset==Vector2.ZERO:
   face(r,r.goal_angle,dt)
   continue
  var locked=ui.locked==id or id in ui.chooser
  if d2<8.41 or locked or r.offset!=Vector2.ZERO or r.aside!=Vector2.ZERO:
   if d2>.36 and d2<10.24:
    var look=atan2(delta.x,delta.y)
    face(r,r.rest_angle+clampf(wrapf(look-r.rest_angle,-PI,PI),-.54,.54),dt)
   continue
  if ui.hover_event==id or ui.held!="" or ui.mouse_active or ui.fingers or not ui.chooser.is_empty():continue
  if r.together:continue
  if r.transit:
   move(ui,rows,r,player,dt)
   continue
  r.hold-=dt
  if r.hold<=0.:
   plan(ui,rows,r,player)
  elif r.hold<2.2:
   face(r,r.goal_angle,dt)

# Overheard fragments are scenery, never history, names, clicks or progress.
const LINES={
 "窗邊小酌":["這壺也歸你？","留給趕路的人。","那就添雙筷子。"],
 "簷下聽風":["方才吟到哪兒了？","風把下句吹走啦。"],
 "街邊歇腳":["歇夠了，過兩招？","先讓我喝口茶。"],
 "雪中論拳":["剛才那拳叫什麼？","堆雪人第一式！"],
 "籬邊背書":["這回背熟了嗎？","噓，別提醒我。"],
 "雪中傘":["傘往你那兒挪挪。","一起撐才暖和。"],
 "潮邊拾貝":["這枚也有海聲嗎？","你湊近聽聽。"],
 "武當問劍":["這一劍怎麼破？","你先把劍放下。"],
 "客房外小聚":["說好只喝一杯。","可沒說多大的杯。"],
 "竹舍門外":["你等了多久？","從上回存檔算起？"],
 "花下閒話":["花瓣落進酒裡了。","正好，桃花釀。"]
}
var overheard=""
var spoken={}
var mouths=[]
var elapsed=0.
var pause=0.
var voice=-1
var words=""
var opacity=0.

func silence():
 if overheard!="":pause=5.
 overheard=""
 mouths.clear()
 voice=-1
 words=""
 opacity=0.

func hear(ui,rows,player,dt):
 if not circles:return
 pause=maxf(0.,pause-dt)
 if ui.locked>=0 or ui.chooser or ui.game.still_panels:
  silence()
  return
 if overheard=="":
  if pause>0. or spoken.size()==circles.size():return
  pause=.16
  var best=42.25
  for title in circles:
   if not LINES.has(title) or spoken.has(title):continue
   var pts=[]
   var center=Vector2.ZERO
   for id in circles[title]:
    if not rows.has(id) or not rows[id].actor.visible:continue
    pts.append(id)
    center+=at(rows[id])
   if pts.size()<2:continue
   center/=pts.size()
   var d=center.distance_squared_to(player)
   if d<5.3 or d>best:continue
   # Check the actual approach so an inn's indoor conversation doesn't
   # appear through a wall to someone still outside.
   var clear_path=false
   for id in pts:
    var target=at(rows[id])
    var free=true
    var count=ceili(target.distance_to(player)*2.)
    for j in range(1,count):
     var p=player.lerp(target,float(j)/count)
     if p.distance_squared_to(target)<.91:break
     if not ui.v.walker.legal(p.x,p.y):free=false;break
    if free:clear_path=true;break
   if not clear_path:continue
   best=d
   overheard=title
   mouths=pts
  if overheard=="":return
  elapsed=0.
 elapsed+=dt
 var ix=int(elapsed/2.65)
 if ix>=mouths.size() or ix>=LINES[overheard].size():
  silence()
  return
 for id in mouths:
  if not rows.has(id) or not rows[id].actor.visible or at(rows[id]).distance_squared_to(player)>75.:
   silence()
   return
 voice=mouths[ix]
 words=LINES[overheard][ix]
 var t=fposmod(elapsed,2.65)
 opacity=smoothstep(.10,.40,t)*(1.-smoothstep(2.18,2.57,t))
 if t>.32:spoken[overheard]=true

func caption(ui,rows):
 if voice<0 or opacity<=.01 or not rows.has(voice) or not rows[voice].actor.visible:return
 if ui.game.busy or ui.locked>=0 or ui.hover_event>=0 or ui.chooser or ui.note_time>0. or ui.mouse_active or ui.fingers:return
 var point=ui.screen(rows[voice].hit.pos)
 var fs=24 if ui.tall else 22
 var width=ui.brush.get_string_size(words,0,-1,fs).x+34.
 var anchor=point-Vector2(0,clampf(ui.W/ui.v.S.span*.94,64.,118.))
 if anchor.y<128 or anchor.y>ui.H-173. or anchor.x<40. or anchor.x>ui.W-40.:return
 if ui.friends.nearest(ui)>=0:return
 var hero=ui.v.walker.hero
 var face=ui.screen(Vector3(hero.x,ui.v.ground(hero.x,hero.z)+1.76,hero.z))
 var box=Rect2()
 var found=false
 # Shift sideways or stack slightly higher, not on top of the other face.
 for shift in [Vector2.ZERO,Vector2(.44,0.),Vector2(-.44,0.),Vector2(0.,-.72),Vector2(.42,-.72),Vector2(-.42,-.72)]:
  var center=clampf(anchor.x+width*shift.x,width*.5+36.,ui.W-width*.5-36.)
  var cy=anchor.y+shift.y*67.
  if cy<129.:continue
  box=Rect2(center-width*.5,cy-24.,width,48.)
  if box.grow(18.).has_point(face):continue
  var clear_box=true
  for id in mouths:
   if id!=voice and box.grow(22.).has_point(ui.screen(rows[id].hit.pos)):clear_box=false
  if clear_box:
   found=true
   break
 if not found:return
 ui.Binding.tag(ui,box,false,opacity*.94)
 ui.mid(words,box.position.x,box.get_center().y,width,fs,Color(ui.IVORY,opacity))
 var p=Vector2(clampf(point.x,box.position.x+12,box.end.x-12),box.end.y-3.)
 ui.draw_primitive([p+Vector2(-8,0),p+Vector2(8,0),p+Vector2(0,9)],[Color(ui.GOLD,.83*opacity)],[])
