extends Node2D
# Full-screen coda in the existing Inn; never advances a kernel event.
const F=preload("res://play/guren/reunion.gd")
const GOLD=Color("ffd991")
const PAPER=Color("fff2cf")
const INK=Color("0a1924")
var age=0.
var page=0
var photo
var terrace
var font
var count=0
var still=false
var done=false
var faces=[]
var boxes=[]
var chosen=-1
var actions={}
var last_press=-1.
var phase=0.
var host
var sound
var music
var size=Vector2.ZERO
var rendered=0
var last_frame=-1
var press_at=Vector2.ZERO
var press_valid=false
var spots=[]
var groups=[]
var wave_labels={}
var layout_size=Vector2.ZERO
var pause_label=-1
var focused_at=0.
var lease=preload("res://combat/release/suspension.gd").new()
var pending=[]
func _exit_tree():
 lease.restore()
 if is_instance_valid(sound) and sound.stream==music:sound.stop()

func thumbnails():
 var file=FileAccess.open(F.BASE+"minis.bin",FileAccess.READ)
 var src=JSON.parse_string(FileAccess.get_file_as_string(F.BASE+"guests.json"))
 var index={}
 var bank
 if file:
  var records=JSON.parse_string(file.get_pascal_string())
  var image=Image.new()
  if records is Dictionary and image.load_webp_from_buffer(file.get_buffer(file.get_length()-file.get_position()))==OK:
   bank=ImageTexture.create_from_image(image)
   index=records
 for i in count:
  var id=F.R.GUESTS[i].key
  var record=index.get(id)
  if record and record[1]==src[id][0] and record[2]==src[id][1]:
   var slot=int(record[0])
   var tex=AtlasTexture.new()
   tex.atlas=bank
   tex.region=Rect2(slot%12*84+2,int(slot/12)*84+3,80,78)
   tex.filter_clip=true
   faces.append(tex)
  else:
   pending.append(i)
   faces.append(F.icon())

func play(ui):
 top_level=true
 z_index=3980
 count=F.total()
 font=ui.brush
 still=ui.game.still_panels
 host=ui.game.ensemble
 terrace=F.picture("terrace")
 photo=F.picture("photo")
 F.sheet()
 if not terrace or not photo:return
 if ui.v:lease.cover(ui.v)
 thumbnails()
 if not host.suspended and host.levels[0]>0:
  for p in host.voices:
   if p.playing:continue
   sound=p
   music=AudioStreamOggVorbis.load_from_buffer(FileAccess.get_file_as_bytes(F.BASE+"homeward.bin"))
   p.stream=music
   p.volume_linear=host._gain(0)*.73
   p.pitch_scale=1.
   p.set_meta("group",0)
   p.set_meta("trim",.73)
   p.play()
   break
 if still:age=2.2
 while not done:
  await get_tree().process_frame
  if not is_inside_tree():return
  if pending:
   # Decode two small portraits at a time. Do not keep 100 full-res textures.
   for j in 2:
    if not pending:break
    var next=pending.pop_front()
    var who=F.R.GUESTS[next]
    var face=ui.Dialogue.guest_face(who.key,who.model)
    var im=face.get_image()
    im.clear_mipmaps()
    im.resize(102,99,Image.INTERPOLATE_BILINEAR)
    faces[next]=ImageTexture.create_from_image(im)
   if page==2:queue_redraw()
 if is_instance_valid(sound) and sound.stream==music:sound.stop()
 lease.restore()
 set_process_input(false)
 hide()

func _process(dt):
 if not host or done or host.suspended:return
 phase+=dt
 if page==0 and pause_label>=0 and phase-focused_at>3.7:pause_label=-1
 if pause_label<0:age+=minf(dt,.12)
 if page==0 and groups and age>2.17+2.35*groups.size()+.1:change(1)
 if page==0 or (page==1 and age<1.4) or get_viewport_rect().size!=size:queue_redraw()

func change(n):
 page=n
 pause_label=-1
 age=0.
 actions.clear()
 chosen=-1
 last_press=phase
 if n==1:host.cue("page")
 queue_redraw()

func hit(action):
 if phase-last_press<.24 or not host:return
 last_press=phase
 if page==0:change(1)
 elif action=="exit":done=true
 elif action=="grid":change(2)
 elif action=="photo":change(1)
 elif action=="again":
  change(0)
  if still:age=2.2
 elif action is int:
  chosen=action
  host.cue("focus")
  queue_redraw()

func _input(e):
 if done or not host:return
 if e is InputEventKey or e is InputEventMouse or e is InputEventScreenTouch or e is InputEventScreenDrag or e is InputEventJoypadButton:
  get_viewport().set_input_as_handled()
 if e is InputEventKey and e.pressed and not e.echo:
  if e.keycode in [KEY_ESCAPE,KEY_ENTER,KEY_SPACE,KEY_KP_ENTER]:
   hit("photo" if page==2 else "exit")
  elif page==1 and e.keycode==KEY_TAB:hit("grid")
  elif page==2 and e.keycode in [KEY_LEFT,KEY_RIGHT]:hit(posmod(chosen+(-1 if e.keycode==KEY_LEFT else 1),count))
 elif (e is InputEventMouseButton and e.button_index==MOUSE_BUTTON_LEFT and e.device!=InputEvent.DEVICE_ID_EMULATION) or e is InputEventScreenTouch:
  if e.pressed:
   press_valid=phase>.48
   press_at=e.position
   return
  if not press_valid or press_at.distance_to(e.position)>39:return
  press_valid=false
  for k in actions:
   if actions[k].has_point(e.position):
    hit(k)
    return
  if page==0:
   var near=INF
   var found=-1
   for item in spots:
    var pt=item.p-Vector2(0.,item.s*.55)
    var dist=pt.distance_to(e.position)/item.s
    if dist<.64 and dist<near:
     near=dist
     found=item.id
   if found>=0:
    pause_label=found if pause_label!=found else -1
    focused_at=phase
    host.cue("focus")
   else:pause_label=-1
   return
  if page==2:
   for i in boxes.size():
    if boxes[i].has_point(e.position):
     hit(i)
     return

func txt(s,c,fs,color,width=0.):
 var n=int(fs)
 var w=font.get_string_size(s,0,-1,n).x
 if width>0 and width<w:
  n=int(n*width/w)
  w=font.get_string_size(s,0,-1,n).x
 var pos=c+Vector2(-w*.5,n*.34)
 draw_string_outline(font,pos,s,0,-1,n,maxi(2,int(n*.13)),Color(.036,.051,.08,color.a*.94))
 draw_string(font,pos,s,0,-1,n,color)

func button(id,s,c,w,h):
 var r=Rect2(c-Vector2(w,h)*.5,Vector2(w,h))
 actions[id]=r
 draw_rect(r,Color("0f2a32ed"))
 draw_rect(r.grow(-3),Color("ccab77"),false,1.25,true)
 txt(s,c,h*.41,PAPER,w*.85)

func _draw():
 if not font or not photo:return
 size=get_viewport_rect().size
 var dim=minf(size.x,size.y)
 var tall=size.y>size.x
 var safe=preload("res://play/folio/binding.gd").safe_area(size)
 var rect=Rect2(Vector2.ZERO,size)
 var h=dim*(.086 if tall else .071)
 var c=safe.get_center()
 var bottom=safe.end.y-h*.97
 actions.clear()
 draw_rect(rect,INK)
 if page==0:
  tableau(rect,tall,dim,safe)
  button("skip","看合影　›",Vector2(safe.end.x-h*1.74,safe.position.y+h*.86),h*2.94,h)
  return
 if page==1:
  var space=Vector2(safe.size.x*.93,safe.size.y-h*4.32)
  var psize=photo.get_size()
  var fit=psize*minf(space.x/psize.x,space.y/psize.y)
  var center=Vector2(c.x,c.y-h*.03)
  var box=Rect2(center-fit*.5,fit)
  var a=1. if still else smoothstep(0.,.8,age)
  var bg=terrace.get_size()
  var strip=size/maxf(size.x/bg.x,size.y/bg.y)
  draw_texture_rect_region(terrace,rect,Rect2((bg-strip)*.5,strip),Color(.42,.40,.43,.52))
  draw_rect(box.grow(7.),Color("ab885d"))
  draw_rect(box.grow(5.),PAPER)
  draw_texture_rect(photo,box,false)
  if a<1.:draw_rect(rect,Color(1.,.965,.83,1.-a))
  txt("天高水遠　·　江湖再見",Vector2(c.x,box.position.y-h*(1.15 if tall else .86)),h*(.81 if tall else .68),GOLD)
  txt("小蝦米與 %d 位故人　·　竹舍留影"%count,Vector2(c.x,box.end.y+h*.57),h*.36,PAPER)
  var spread=minf(safe.size.x*.31,h*3.45)
  button("again","再揮手",Vector2(c.x-spread,bottom),spread*.91,h)
  button("grid","看全員",Vector2(c.x,bottom),spread*.91,h)
  button("exit","回江湖",Vector2(c.x+spread,bottom),spread*.91,h)
  return
 boxes.clear()
 var field=Rect2(safe.position+Vector2(h*.52,h*1.54),safe.size-Vector2(h*1.04,h*3.5))
 var cols=clampi(ceili(sqrt(count*field.size.x/(field.size.y*1.19))),1,count)
 var rows=ceili(float(count)/cols)
 var step=minf(field.size.x/cols,field.size.y/rows*1.23)
 txt("江 湖 有 故 人　·　%d"%count,Vector2(c.x,safe.position.y+h*.76),h*.6,GOLD)
 for i in count:
  var row=int(i/cols)
  var line=mini(cols,count-row*cols)
  var pt=field.get_center()+Vector2((i%cols)-(line-1)*.5,(row-(rows-1)*.5)/1.23)*step
  var tile=Rect2(pt-Vector2(.5,.401)*step,Vector2(1.,.805)*step)
  boxes.append(tile)
  if chosen==i:draw_circle(pt,step*.49,Color("816541"))
  if i<faces.size():
   var slot=Rect2(pt-Vector2(.31,.407)*step,Vector2.ONE*step*.62)
   draw_texture_rect(faces[i],slot,false)
  txt(F.R.GUESTS[i].name,pt+Vector2(0,step*.298),step*.158,GOLD if i==chosen else PAPER,step*.94)
 var label="輕觸頭像　·　細看名號" if chosen<0 else F.R.GUESTS[chosen].name
 txt(label,Vector2(c.x-h*.95,bottom),h*.44,PAPER,safe.size.x-h*4.5)
 button("photo","回合影",Vector2(safe.end.x-h*1.84,bottom),h*3.12,h)

# Stable keyed points, not a parade formation. Weighted best-candidate
# sampling leaves breathing space around faces and a wide, irregular front.
func arrange(tall,dim,safe):
 spots.clear()
 groups.clear()
 wave_labels.clear()
 var rng=RandomNumberGenerator.new()
 rng.seed=19960803
 var stage_width=safe.size.x
 var span=sqrt(stage_width*size.y*.41/float(count))
 var width=stage_width-span*1.22
 var tags=[]
 for i in count:
  var best=Vector2.ZERO
  var score=-1.
  var scale=0.
  for test in 44:
   var x=rng.randf()
   var y=rng.randf()
   var h=.476+.446*y+.039*sin(x*PI)+.018*cos(12.*x+2.*y)
   var pt=Vector2(safe.position.x+span*.61+x*width,h*size.y)
   var radius=span*(.82+y*.58)
   var weight=100.
   for prev in spots:
    var dd=pt-prev.p
    dd.y*=1.22
    var d=dd.length_squared()/pow(.5*(radius+prev.s),2.)
    weight=minf(weight,d)
    if weight<=score:break
   if weight>score:
    best=pt
    scale=radius
    score=weight
  var id=F.R.GUESTS[i].key
  var who=int(id)
  var costume={"039":0,"127":1,"001":2,"104":3,"106":6,"120":11,"126":10,"112":8}.get(id,([3,4,5,7,8,9,10,1][(who*31+i*7+int(i/3))%8] if (i*23+who)%11<6 else -1))
  spots.append({"id":i,"p":best,"s":scale,"phase":rng.randf()*TAU,"look":costume})
 spots.sort_custom(func(a,b):return a.p.y<b.p.y)
 # Name plates are coloured into non-intersecting cohorts, stable per screen
 # size. A plate always follows the same actor, never a nearby free cell.
 var fs=maxf(15.,dim*(.027 if tall else .023))
 var min_groups=6 if tall else 5
 for i in min_groups:groups.append([])
 var budget=ceili(float(count)/min_groups)

 for item in spots:
  var pt=item.p
  var text=F.R.GUESTS[item.id].name
  var tw=font.get_string_size(text,0,-1,int(fs)).x
  var bw=clampf(tw+fs*2.05,fs*3.6,safe.size.x*.43)
  var center=Vector2(clampf(pt.x,safe.position.x+bw*.5+3,safe.end.x-bw*.5-3),minf(pt.y+fs*.35,safe.end.y-fs))
  var b=Rect2(center-Vector2(bw*.5,fs*.79),Vector2(bw,fs*1.58))
  var zone=b.merge(Rect2(pt-Vector2(item.s*.46,item.s*.99),Vector2(item.s*.92,item.s))).grow(2.)
  var selected=-1
  var best_size=budget
  for j in groups.size():
   if groups[j].size()>=best_size:continue
   var valid=true
   for peer in groups[j]:
    if zone.intersects(peer.zone):
     valid=false
     break
   if valid:
    selected=j
    best_size=groups[j].size()
  if selected<0:
   selected=groups.size()
   groups.append([])
  item.zone=zone
  item.box=b
  item.group=selected
  item.fs=fs
  groups[selected].append(item)

 layout_size=size

func group_age():
 return maxf(0.,age-2.17)/2.35

func troupe(t,tall,dim,safe):
 if layout_size!=size:arrange(tall,dim,safe)
 var index=mini(groups.size()-1,int(group_age()))
 var q=fposmod(group_age(),1.)
 var glint=1. if still else smoothstep(0.,.09,q)*(1.-smoothstep(.88,1.,q))
 if age<2.17:glint=0.
 rendered=0
 for item in spots:
  var pt=item.p
  var phase0=item.phase
  var depth=pt.y/size.y
  var delay=.05+.64*(depth-.41)+.32*sin(phase0+pt.x/size.x)+.4*absf(pt.x/size.x-.5)
  var u=t-delay
  if u<=0.:continue
  var a=smoothstep(0.,.75,u)
  var flip=pt.x>size.x*.5
  var signum=1. if flip else -1.
  var wave=u*(4.7+.91*sin(phase0))+phase0*3.7
  var chosen0=glint if item.group==index else 0.
  var s=item.s*(1.+chosen0*.125)
  var foot=pt+Vector2(signum*(1.-a)*s*(1.2+depth),-s*(1.-a)*.38)
  var hop=pow(maxf(0.,sin(u*3.6+phase0)),5.)*.082 if not still else .01
  var turn=(.032+.071*sin(wave))*signum if not still else .035*sin(phase0)
  F.shadow(self,foot,s,a)
  foot.y-=s*(sin(PI*a)*.33+hop)
  var cell=7 if sin(wave)>-.08 else 8
  if u<.64:cell=3
  elif sin(wave*.48)<-.84:cell=6
  if item.look<0 or u<.64:
   F.pose(self,foot,s,cell,flip,turn,Color(1.,.97,.95,a),1.-.023*cos(wave))
  else:
   F.tile(self,"friends",foot,s,item.look,4,192,not flip,turn*1.39,a,1.-.028*cos(wave))
  rendered+=1
 if glint<=.001 or pause_label>=0:return
 for item in groups[index]:
  var b=item.box
  var fs=item.fs
  var i=item.id
  var label=F.R.GUESTS[i].name
  var loc=b.get_center()+Vector2(fs*.64,0.)
  var badge=Rect2(b.position+Vector2(1,1),Vector2.ONE*(b.size.y-2))
  var ink=Color(.034,.087,.109,.94*glint)
  draw_rect(b,ink)
  draw_line(b.position,b.position+Vector2(b.size.x,0),Color(1.,.77,.4,.8*glint),1.5,true)
  draw_line(b.end-Vector2(b.size.x,0),b.end,Color(.87,.60,.25,.75*glint),1.,true)
  var x=clampf(item.p.x,b.position.x+fs*.35,b.end.x-fs*.35)
  draw_line(Vector2(x,b.position.y),Vector2(x,b.position.y-fs*.26),Color(1.,.82,.55,glint),fs*.13,true)
  if i<faces.size():draw_texture_rect(faces[i],badge,false,Color(1.,1.,1.,glint))
  txt(label,loc,fs,Color(PAPER,glint),b.size.x-fs*1.75)
  wave_labels[i]=label

func tableau(rect,tall,dim,safe):
 var t=5.4 if still else age
 var bg=terrace.get_size()
 var crop=size/maxf(size.x/bg.x,size.y/bg.y)
 draw_texture_rect_region(terrace,rect,Rect2((bg-crop)*.5,crop))
 for i in 28:
  var x=(.5+.475*sin(i*14.23)+sin(t*.45+i)*.016)*size.x
  var y=fposmod(i*1.782-t*.028,.46)*size.y
  var r=dim*(.002+.005*fposmod(i*.73,1.))
  draw_circle(Vector2(x,y),r*2.7,Color(1.,.61,.27,.13),true,-1,true)
  draw_circle(Vector2(x,y),r,Color("ffe3a4"),true,-1,true)
 troupe(t,tall,dim,safe)
 if pause_label>=0 and pause_label<faces.size():
  var sel=spots.filter(func(v):return v.id==pause_label)[0]
  var mid=Vector2(size.x*.5,size.y*.225)
  var r=Rect2(mid-Vector2(.385,.103)*dim,Vector2(.77,.206)*dim)
  draw_rect(r,Color("08171deb"))
  draw_rect(r.grow(-3.),Color("f0c680"),false,1.25,true)
  draw_texture_rect(faces[pause_label],Rect2(r.position+Vector2.ONE*dim*.009,Vector2.ONE*dim*.188),false)
  txt(F.R.GUESTS[pause_label].name,mid+Vector2(dim*.09,-dim*.028),dim*.052,GOLD,dim*.51)
  txt("天高水遠，江湖見！",mid+Vector2(dim*.09,dim*.047),dim*.032,PAPER,dim*.52)
  draw_arc(sel.p-Vector2(0,sel.s*.5),sel.s*.65,0,TAU,44,Color("ffd173"),2.5,true)
  return
 var focus=Vector2(size.x*.5,size.y*.225)
 var half=minf(size.x*.47,dim*.61)
 var q=smoothstep(0.,.66,t)
 var title="小蝦米，回頭！" if t<2.18 else "天 高 水 遠　江 湖 再 見"
 var line="好像有人在喊你……" if t<2.18 else ("這一回，換我們一起送你回家。" if age<6.54 else "記得啊，下次還從竹舍出發！")
 if age>6.54 and group_age()<groups.size()-1:line="有人走了千里，只為跟你揮揮手。" if age<10. else "他們還是那年，陪你闖江湖的少年。"
 for j in 10:
  var k=(j-4.5)*.016
  draw_line(focus+Vector2(-half*(.72+.09*sin(j)),dim*k),focus+Vector2(half*(.72+.11*cos(j)),dim*k),Color(.035,.082,.1,.14*q),dim*.054)
 txt(title,focus-Vector2(0,dim*.022),dim*.069,Color(PAPER,q),half*1.88)
 txt(line,focus+Vector2(0,dim*.058),dim*.036,Color(GOLD,q),half*1.9)
 for i in 42:
  var v=Vector2(fposmod(.42+i*.618+t*(.014+.013*sin(i)),1.)*size.x,fposmod(.55+i*.731+t*.125,1.)*size.y)
  var petal=Vector2.from_angle(i+t*2.3)*dim*.006
  draw_line(v-petal,v+petal,Color(1.,.73+.23*sin(i),.38,.79),maxf(1.,dim*.004),true)
 if t<.65:draw_rect(rect,Color(.04,.08,.125,1.-q))
