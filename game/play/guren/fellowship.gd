extends RefCounted
## Optional encounters belong to the live Inn, never to the original D/S event slots.
const R=preload("res://play/guren/roster.gd")
const KIT="res://play/guren/panda.scn"
const KitLod=preload("res://play/guren/kit_lod.gd")
const FIRST=10000
# One shared scale for all seats. Keep feet on terrain and hips anchored on the bench.
const PANDA_SCALE=0.64
var members={}
var ramble=preload("res://play/guren/ramble.gd").new()
var index=0
var guard_event=-1
# Immutable packed resources shared between visits. Each guest still has its own rig.
static var cached_kit:PackedScene
static var _kit_mips:Dictionary={}
const Notes=preload("res://play/guren/parting_words.gd")
const Parting=preload("res://play/guren/parting.gd")
var exit_scene
var attached=false
var traces=[]
var album=preload("res://play/guren/album.gd").new()
const Reunion=preload("res://play/guren/reunion.gd")
var invite_left=0.
var celebration
var reading_words=false
var reading_manuals=false
var painted_view:Texture2D
var memory_id=""
var kitten:Texture2D
var pats=0
var opening_gift=false

func valid(id):
 return members.has(id) and is_instance_valid(members[id].actor) and members[id].actor.visible

const Idle=preload("res://play/guren/manners.gd")

func shared(actor,kit,chest,seated):
 chest.perch=seated
 if seated:
  chest.seat_offset=Vector3(0,.23,.205)
  chest.position=chest.seat_offset
 chest.neck.name="Neck"
 chest.neck.position=Vector3(0,.958,0)
 chest.add_child(chest.neck)
 var rig=Skeleton3D.new()
 rig.name="Anchor"
 actor.add_child(rig)
 chest.rig=rig
 var skin=Skin.new()
 for label in kit.get_node("Wanderer").mesh.get_meta("joints"):
  var bone=rig.get_bone_count()
  rig.add_bone(label)
  skin.add_bind(bone,Transform3D.IDENTITY)
 var body=part(rig,kit,"Wanderer")
 body.name="Panda"
 body.skeleton=NodePath("..")
 body.skin=skin
 chest.pose()
 var blink=Node3D.new()
 blink.name="GazePivot"
 blink.position=-chest.neck.position
 blink.rotation.x=-.164
 blink.position=blink.basis*blink.position
 chest.neck.add_child(blink)
 part(blink,kit,"Lids")
 blink.hide()
 var loop=blink.create_tween().set_loops()
 for rest in [3.15+chest.seed*1.65,5.32-chest.seed*.91,3.62+chest.seed,1.84+chest.seed*.58]:
  loop.tween_interval(rest)
  loop.tween_callback(blink.show)
  loop.tween_interval(.132)
  loop.tween_callback(blink.hide)

func model(v,kit,tag,x,y,z,angle,size):
 var actor=Node3D.new()
 actor.name="Guren_"+tag
 v.main_vp.get_node("Actors").add_child(actor)
 actor.position=Vector3(x,y,z)
 actor.rotation.y=deg_to_rad(angle)
 actor.scale=Vector3.ONE*size
 if tag in ["PandaGuide","PandaSeated","DongRider"]:
  var perched=tag=="PandaSeated"
  var chest=Idle.new()
  chest.name="Breath"
  chest.seed=fposmod(x*.347+z*.271,1.)
  chest.amplitude=.006 if perched else .009
  actor.add_child(chest)
  if tag=="DongRider":
   var rest=part(actor,kit,"Feet")
   rest.name="Anchor"
   part(chest,kit,tag)
   var neck=chest.neck
   neck.name="Neck"
   neck.position=Vector3(0,1.016,.045)
   chest.add_child(neck)
   part(neck,kit,tag+"Head").position=-neck.position
   attach_eyes(neck,kit,tag,chest.seed)
  else:
   shared(actor,kit,chest,perched)
 else:part(actor,kit,tag)
 # _dress builds mipmaps once for the kit's own material textures. Never retain a scene.
 var shared_textures: Array[Texture2D]=[]
 for part_node in actor.find_children("*","MeshInstance3D",true,false):
  var material=part_node.mesh.surface_get_material(0)
  if material is BaseMaterial3D:
   for image in [material.albedo_texture,material.normal_texture]:
    if not image or image.has_mipmaps():continue
    if _kit_mips.has(image):v._mip_cache[image]=_kit_mips[image]
    elif not image in shared_textures:shared_textures.append(image)
 v._dress(actor,[],false,true)
 for image in shared_textures:
  if v._mip_cache.has(image):_kit_mips[image]=v._mip_cache[image]
 return actor

static func part(parent,kit,tag):
 var m=MeshInstance3D.new()
 m.mesh=KitLod.ready(kit.get_node(tag).mesh,tag)
 parent.add_child(m)
 return m

# Attach both eyes as one small rigid part. The scene pipeline duplicates it
# for its passes. Switch their meshes together; never scale or deform the face.
static func attach_eyes(actor,kit,tag,phase):
 var seated=tag=="PandaSeated"
 var rider=tag=="DongRider"
 var pivot=Node3D.new()
 pivot.name="GazePivot"
 pivot.position=Vector3(0,1.525 if seated else 1.365,.052)-actor.position
 pivot.rotation=Vector3(-.245 if seated else -.275,-.08 if seated else .03,.065 if seated else (.062 if rider else -.065))
 actor.add_child(pivot)
 var eye=MeshInstance3D.new()
 eye.name="Eyes"
 pivot.add_child(eye)
 var poses=["Gaze","Drowse","Blink"].map(func(t):return KitLod.ready(kit.get_node(t).mesh,t))
 eye.mesh=poses[0]
 # Only four changes per blink. Different table/road guests are never in lockstep.
 var loop=actor.create_tween().set_loops()
 for rest in [3.15+phase*1.65,5.32-phase*.91,3.62+phase,1.84+phase*.58]:
  loop.tween_interval(rest)
  for frame in [[1,.052],[2,.088],[1,.063],[0,0.]]:
   loop.tween_callback(swap_eyes.bind(pivot,poses[frame[0]]))
   if frame[1]>0:loop.tween_interval(frame[1])

static func swap_eyes(pivot,pose):
 for part in pivot.get_children():
  part.mesh=pose

# Both small procedural props still have their CPU pixels here. Supply
# complete mip levels before upload to avoid a readback inside _dress.
static func _prop_texture(v,img:Image) -> ImageTexture:
 if not v.v2_active:return ImageTexture.create_from_image(img)
 var ready:=img.generate_mipmaps()==OK
 var texture:=ImageTexture.create_from_image(img)
 if ready:v._mip_cache[texture]=texture
 return texture

# Only the four immutable source meshes are shared. _dress assigns its
# materials to the new instances, never to the texture or base mesh.
var prop_meshes:Dictionary={}

# A spare, visibly hollow celadon cup. Placement is authored on each version's table.
func spare_cup(v,xyz):
 var root=Node3D.new()
 root.name="WaitingCup"
 v.main_vp.get_node("Actors").add_child(root)
 root.position=Vector3(xyz[0],xyz[1],xyz[2])
 var m=MeshInstance3D.new()
 if not prop_meshes.has("cup"):prop_meshes.cup=_cup_mesh(v)
 m.mesh=prop_meshes.cup
 root.add_child(m)
 v._dress(root,[],false)
 return root

func _cup_mesh(v):
 var rings=[[0.,.005,"293526"],[0.,.095,"51301b"],[.008,.125,"623e20"],[.019,.133,"d19342"],[.026,.129,"854926"],[.030,.065,"56391f"],[.032,.060,"3c654f"],[.05,.060,"e0bc65"],[.051,.064,"b5d8bb"],[.072,.086,"387663"],[.113,.109,"57998b"],[.152,.124,"acd8b9"],[.159,.125,"e8bc63"],[.166,.125,"ffedac"],[.167,.109,"fdf8da"],[.154,.108,"e5f2d7"],[.109,.092,"b9d5c1"],[.076,.060,"527768"],[.071,.001,"728e7b"]]
 var img=Image.create(32,rings.size(),false,Image.FORMAT_RGB8)
 var st=SurfaceTool.new()
 st.begin(Mesh.PRIMITIVE_TRIANGLES)
 for j in rings.size():
  var section=rings[j]
  for i in 32:img.set_pixel(i,j,Color(section[2])*(1.+.08*cos(i*TAU/16.)))
  for i in 33:
   var angle=TAU*i/32.
   st.set_uv(Vector2(i/32.,(j+.5)/rings.size()))
   st.add_vertex(Vector3(section[1]*sin(angle),section[0],section[1]*cos(angle)))
   if i and j:
    var n=j*33+i
    for idx in [n-34,n-1,n-33,n-33,n-1,n]:st.add_index(idx)
 st.generate_normals()
 var mat=StandardMaterial3D.new()
 mat.albedo_texture=_prop_texture(v,img)
 var mesh=st.commit()
 mesh.surface_set_material(0,mat)
 return mesh

func stool(v,x,y,z):
 var root=Node3D.new()
 v.main_vp.get_node("Actors").add_child(root)
 root.position=Vector3(x,y,z)
 if not prop_meshes.has("seat"):prop_meshes.seat=_seat_meshes(v)
 for tier in prop_meshes.seat:
  var m=MeshInstance3D.new()
  m.mesh=tier.mesh
  m.position.y=tier.y
  root.add_child(m)
 v._dress(root,[],false)
 return root

func _seat_meshes(v):
 var mat=StandardMaterial3D.new()
 var img=Image.create(32,32,false,Image.FORMAT_RGB8)
 for u in 32:
  for t in 32:
   img.set_pixel(u,t,Color("68351c").lerp(Color("995930"),.48+.24*sin(u*1.54+t*.09)+.17*cos(u*3.1)))
 mat.albedo_texture=_prop_texture(v,img)
 var mesh=CylinderMesh.new()
 mesh.radial_segments=14
 mesh.material=mat
 var seat=[]
 for tier in [[.218,.30,.216,.194],[.396,.084,.285,.288],[.043,.086,.239,.248]]:
  var part_mesh=mesh.duplicate()
  part_mesh.height=tier[1];part_mesh.top_radius=tier[2];part_mesh.bottom_radius=tier[3]
  seat.append({"mesh":part_mesh,"y":tier[0]})
 return seat

# The original met flags also cover letters and edible gifts, even if later used.
# Old saves stamp the two teachers on an introduction alone. Don't strand those
# players: the existing ability/level is their receipt, not the introduction.
func received(ui,person):
 return _received(ui.s,ui.game.pack,person)

func _received(save,pack,person):
 if not save.guren.has(person.key):return false
 if person.key=="guide":return not Reunion.ready(save)
 if person.get("fist",false):
  var role=save.Rrole[0]
  var slot=role.Magic.find(109 if pack=="dragon" else 1)
  return slot>=0 and role.MagLevel[slot]>=700
 if person[pack].get("lesson",false):return save.Rrole[0].AttTwice>0
 return true

func words(person):
 return Notes.DATA.get(person.key,["願你往後常有知己相伴，也常有好夢。","總算等到你了，我也該去遊山玩水了。天高水遠，江湖見！"])

func remember_props(row):
 for k in row.props:
  var node=row.props[k]
  if k in ["cup","counter"]:
   traces.append([node,row.spec.get("table_node","")])
  else:node.hide()

func member_id(person):
 return FIRST if person.key=="guide" else FIRST+int(person.key)

func retire(ui,row):
 var id=member_id(row.person)
 members.erase(id)
 row.actor.hide()
 ui.people=ui.people.filter(func(e):return e.id!=id)
 ui.hover_event=-1
 ui.locked=-1
 ui.chooser.clear()
 ui.v.shadow_dirty=true
 remember_props(row)
 row.actor.queue_free()
 if row.spec.has("gate"):
  # The original monk retains event 519 and the exact same blocking tile.
  guard_event=-1
  ui.game._sync_view()

# Props are small shared meshes. Create only for a successful handover.
func offer(ui,row):
 var body=row.actor.get_node("Breath")
 if body.restrained or not body.rig:return
 if not body.token:
  var kit=cached_kit.instantiate()
  var root=Node3D.new()
  root.name="Present"
  body.add_child(root)
  root.hide()
  if row.person.has("manuals") or row.person.get("poetry",false):body.books=true
  part(root,kit,"GuideVolume" if body.books else "SilkParcel")
  kit.free()
  ui.v._dress(root,[],false)
  ui.v._apply_uniforms()
  body.token=root
 body.give()

func depart(ui,row):
 row.actor.get_node("Breath").offering=false
 if row.person.key!="guide":
  for line in words(row.person):await say(ui,row.person,line)
 ui.auto_read=false
 ui.talking={}
 ui.go("hud")
 if ui.game.still_panels:
  retire(ui,row)
 else:
  exit_scene=Parting.new()
  ui.game.ui.add_child(exit_scene)
  await exit_scene.play(ui,row,retire.bind(ui,row))
  if is_instance_valid(exit_scene):exit_scene.queue_free()
  exit_scene=null

# Keep the pier on the pond and anchored to the same spot after the rider leaves.
func _counter(v,kit,c):
 return model(v,kit,"SeasideInn",c.x+.71,v.ground(c.x,c.z),c.z-1.55,0.,1.)

# Build only the visible geometry while the live entrance is covered.
# Hit targets and event labels still come from bind_people after UI mount.
func attach_scene(v,game,save,place,only_guide=false):
 if attached and not only_guide:return
 attached=true
 var kit=null
 for person in ([R.GUIDE] if only_guide else [R.GUIDE]+R.GUESTS):
  var c=person.get(game.pack,{})
  # 苍龙闯王宝藏按身上银两只开 5／84／85 三洞之一，入口格局相同：maps 列出同一位故人可在的全部场景
  if c.get("map",-1)!=place and not place in c.get("maps",[]):continue
  if not c.has("cell"):continue
  # One authored place per guest. Never transfer another visitor's mesh or gift.
  if _received(save,game.pack,person):
   # A place can retain its landmark, never a stale actor or click target.
   if c.has("cup"):traces.append([spare_cup(v,c.cup),c.get("table_node","")])
   if person.key=="039":
    if not kit:
     if not cached_kit:cached_kit=load(KIT)
     kit=cached_kit.instantiate()
    traces.append([_counter(v,kit,c),""])
   continue
  if not kit:
   if not cached_kit:cached_kit=load(KIT)
   kit=cached_kit.instantiate()
  var id=member_id(person)
  var cell=int(c.cell[0])+64*int(c.cell[1])
  var y=v.ground(c.x,c.z)
  var base_scale=c.get("scale",1.)
  var seat_lift=0.4*base_scale*(1.0-PANDA_SCALE) if person.model=="PandaSeated" else 0.
  var actor=model(v,kit,person.model,c.x,y+c.get("lift",0.)+seat_lift,c.z,c.yaw,base_scale*PANDA_SCALE)
  var row={"person":person,"spec":c,"cell":cell,"actor":actor,"props":{},"guards":[]}
  members[id]=row
  var breathing=actor.get_node_or_null("Breath")
  if breathing:breathing.configure(v,person.key,game.still_panels)
  for tag in ["jade","wine"]:
   if c.has(tag):
    var p=c[tag]
    row.props[tag]=model(v,kit,"SquareSky" if tag=="jade" else "TwinJugs",p[0],p[1],p[2],p[3],1.)
  if c.has("cup"):row.props.cup=spare_cup(v,c.cup)
  if c.get("stool",false):row.props.seat=stool(v,c.x,y,c.z)
  if c.has("yield_event"):
   for original in v._presence_list():
    if original.ev==c.yield_event:row.guards.append_array(original.nodes)
  # No terrain writes: the original walk grid, quest triggers and route lengths win.
  if person.key=="039":
   row.props.counter=_counter(v,kit,c)
   row.props.bag=model(v,kit,"DeliveryBox",c.x+1.67,y+.103,c.z-.69,-7.,.86)
  if c.has("gate"):guard_event=int(c.gate)
  if person.model!="PandaSeated" and not c.has("gate"):
   row.home=actor.position
   row.aside=Vector2.ZERO
   row.offset=Vector2.ZERO
 if only_guide and members.has(FIRST):
  ramble.setup({FIRST:members[FIRST]},place)
 else:ramble.setup(members,place)
 if kit or traces:
  if kit:kit.free()
  v._apply_uniforms()
  v.shadow_dirty=true

func attach(ui,only_guide=false):
 if ui.world or ui.classic or (attached and not only_guide):return
 attach_scene(ui.v,ui.game,ui.s,ui.place,only_guide)

func bind_people(ui):
 attach(ui)
 for mark in traces:
  if mark[1]!="":
   var table=ui.v.geo_nodes.get(mark[1])
   mark[0].visible=is_instance_valid(table) and table.visible
 for id in members:
  var row=members[id]
  var visible=true
  if row.spec.has("table_node"):
   var table=ui.v.geo_nodes.get(row.spec.table_node)
   visible=is_instance_valid(table) and table.visible
  for other in row.guards:
   if is_instance_valid(other) and other.visible:visible=false
  # The original 519 monk is still the blocking story event. Only his visual
  # is replaced. The live D table, actor placement and original lines survive.
  if row.spec.has("gate"):
   guard_event=int(row.spec.gate)
   var guard=ui.v.npc_ev.get("028-13")
   visible=guard!=null and ui.s.ddata(ui.place,guard_event,2)==519 and ui.s.ddata(ui.place,guard_event,5)==5424
   if visible:
    guard.node.visible=false
    ui.people=ui.people.filter(func(e):return e.id!=guard_event)
   else:guard_event=-1
  # Read the live event phase on every bind, including in-place saves.
  # No event or script edits; the last interactive pause differs by edition.
  if visible and row.spec.has("when_event"):
   var phase=row.spec.when_event
   visible=ui.s.ddata(ui.place,int(phase[0]),int(phase[1]))==int(phase[2])
  if row.actor.visible!=visible:
   row.actor.visible=visible
   ui.v.shadow_dirty=true
  var state=ui.s.guren
  for k in row.props:
   var show=visible and (k!="jade" or (not state.has(row.person.key)))
   if row.props[k].visible!=show:
    row.props[k].visible=show
    ui.v.shadow_dirty=true
  if visible:
   row.hit={"id":id,"cell":row.cell,"pos":row.actor.position+Vector3.UP*1.18*row.actor.scale.y}
   ui.people.append(row.hit)
  elif ui.locked==id:
   ui.locked=-1;ui.v.walker.cancel()

# Choose once per pass. Sideways first, avoiding other actors, event tiles and cliffs.
# Dodge offsets are visual only; the live contact tile belongs to the stroll.
func sidestep(ui,row,direction):
 var w=ui.v.walker
 var center=Vector2(row.home.x,row.home.z)
 var best=-INF
 var choice=Vector2.ZERO
 for dir in [Vector2.RIGHT,Vector2.LEFT,Vector2.DOWN,Vector2.UP]:
  var p=center+dir
  var x=roundi(p.x)
  var z=roundi(p.y)
  if not w.legal(x,z) or ui.s.sdata(ui.place,3,z,x)>=0 or ui.core.map.would_trigger(z,x):continue
  if abs(ui.v.ground(p.x,p.y)-row.home.y)>.2:continue
  if not w.can(center.x,center.y,p.x,p.y):continue
  var occupied=false
  for other in ui.people:
   if other.cell==x+64*z:
    occupied=true
    break
  if occupied:continue
  var score=1.-abs(dir.dot(direction))
  var to_guest=p-Vector2(w.hero.x,w.hero.z)
  var ahead=maxf(0.,to_guest.dot(direction))
  if (to_guest-direction*ahead).length()<.78:score-=1.
  if row.offset.dot(dir)<-.1:score-=.5
  if score>best:
   best=score
   choice=dir*.76
 # On a one-cell path do not sidestep through a wall: stay inside the tile.
 if best<.12:
  var side=direction.orthogonal()
  choice=side*.43
 return choice

func give_way(ui,dt):
 var v=ui.v
 var h=v.walker.hero
 var player=Vector2(h.x,h.z)
 ramble.tick(ui,members,player,dt)
 var nearest=null
 var best=10.24
 for other in members.values():
  if not other.actor.visible:continue
  var delta=player-Vector2(other.actor.position.x,other.actor.position.z)
  var d=delta.length_squared()
  if d>=best or (ui.locked>=FIRST and other.hit.id!=ui.locked):continue
  var clear=true
  var count=ceili(sqrt(d)*2.)
  for j in range(1,count):
   var test=player-delta*(float(j)/count)
   if roundi(test.x)==other.cell%64 and roundi(test.y)==other.cell/64:continue
   if not v.walker.legal(test.x,test.y):
    clear=false
    break
  if clear:
   nearest=other
   best=d
 for other in members.values():
  if other.actor.visible:
   var body=other.body
   body.restrained=ui.game.still_panels
   if other==nearest or body.nearby:
    body.notice(player-Vector2(other.actor.position.x,other.actor.position.z),other==nearest)
 for row in members.values():
  if not row.has("home") or not row.actor.visible:continue
  var delta=Vector2(row.home.x,row.home.z)-player
  var d2=delta.length_squared()
  if d2>1.75 and row.offset==Vector2.ZERO:continue
  var along=Vector2(h.intent[0],h.intent[1]) if h.intent!=null else Vector2.ZERO
  # The player may turn straight into the flank we chose on arrival.
  var ahead=delta+row.aside
  if row.aside!=Vector2.ZERO and h.run and ahead.dot(along)>0. and abs(along.cross(ahead))<.65:
   row.aside=sidestep(ui,row,along)
  if row.aside==Vector2.ZERO:
   var incoming=h.run and along.dot(delta)>.0 and abs(along.cross(delta))<.60
   if d2<.49 or (incoming and d2<1.57):
    if along.length_squared()<.1:along=delta.normalized() if d2>.0001 else Vector2.RIGHT
    row.aside=sidestep(ui,row,along)
  elif d2>.83 and (h.intent==null or Vector2(h.intent[0],h.intent[1]).dot(delta)<=0.):
   row.aside=Vector2.ZERO
  if row.offset==row.aside:continue
  row.offset=row.offset.move_toward(row.aside,dt*(10. if row.aside!=Vector2.ZERO else 3.9))
  # At running speed even a single frame can cover half a tile. Advance the
  # same sidestep far enough to keep both bodies clear during that frame.
  if (delta+row.offset).length()<.64 and (delta+row.aside).length()>=.64:
   row.offset=row.aside
  var x=row.home.x+row.offset.x
  var z=row.home.z+row.offset.y
  var hop=.040*sin(PI*clampf(row.offset.length()/.76,0.,1.))
  row.actor.position=Vector3(x,v.ground(x,z)+row.spec.get("lift",0.)+hop,z)
  if row.has("hit"):row.hit.pos=row.actor.position+Vector3.UP*1.18*row.actor.scale.y
  v.shadow_dirty=true

func close_enough(w,row):
 return w.near_cell(row.cell) or (row.has("home") and w.here()==row.cell)

func approach(ui,id):
 var row=members[id]
 row.body.walking=false
 var w=ui.v.walker
 var target=row.cell
 if row.has("home") and w.here()==target:
  handle(ui,id)
  return
 # Prefer a clear flank over coming up behind a bench. No teleport, no changes to D/S.
 if not w.near_cell(target):
  # Use the same non-traversable exits as Walker.route. A reachable
  # floor on the other side of a map transition is not a valid approach.
  var blocked={}
  for cell in w.hard.call():
   if cell!=w.here():blocked[cell]=true
  var reach=w.flood(w.here(),blocked)
  var best=-1
  var score=4097
  for c in [target-1,target+1,target+64,target-64]:
   if not w.walk_ok(c) or ui.core.map.would_trigger(c/64,c%64):continue
   if abs(c%64-target%64)+abs(c/64-target/64)!=1:continue
   if reach.parent[c]<0:continue
   # Keep the conversational flank unless it means circling a wall.
   var cur=c
   var steps=0
   while cur!=w.here() and steps<score:
    cur=reach.parent[cur]
    steps+=1
   if best<0 or steps+2<score:
    score=steps
    best=c
  if best<0:
   # Let Inn.approach show its blocked-path hint. Do not fall back to a
   # nearest walkable cell that cannot actually start this conversation.
   w.cancel()
   return
  w.go(float(best%64),float(best/64))
  w.goal=target
  return
 w.go(target%64,target/64,target)

func near_id(ui,cell):
 for id in members:
  if valid(id) and members[id].cell==cell:return id
 return -1

func nearest(ui):
 var h=ui.v.walker.hero
 var pick=-1
 var best=INF
 for id in members:
  var row=members[id]
  if valid(id) and close_enough(ui.v.walker,row):
   var d=Vector2(h.x,h.z).distance_squared_to(ramble.at(row))
   if d<best:
    best=d
    pick=id
 return pick

func handle(ui,id):
 if not valid(id) or ui.game.busy or ui.page!="hud":return
 var row=members[id]
 var w=ui.v.walker
 if not close_enough(w,row):return
 ui.locked=-1
 ui.hover_event=-1
 ui.v._held.clear()
 ui.scene_event=-1
 ui.auto_read=false
 w.cancel();w.axes=Vector2i.ZERO;w.stick=Vector2.ZERO
 w.hero.look=[row.actor.position.x,row.actor.position.z]
 ui.s.Sx=roundi(w.hero.z);ui.s.Sy=roundi(w.hero.x)
 await ui.game._run_kernel(func():await meet(ui,row))

# Keep the speaker identity with each history entry. A player's chosen
# name can also be the name of a guest, so never infer the role from it.
func say(ui,speaker,text,head=-1):
 var guest=speaker is Dictionary
 ui.talking={"head":head,"who":speaker.name if guest else speaker,"text":text}
 if guest:
  ui.talking.guest=speaker.model
  ui.talking.guest_key=speaker.key
  if speaker.has("vista") and text in speaker.lines:
   ui.talking.chapter=speaker.vista
   ui.talking.ink_view=true
 elif head==0:ui.talking.guren_hero=true
 ui.history.append(ui.talking)
 if ui.history.size()>100:ui.history.pop_front()
 ui.pages=1;ui.text_page=0;ui.auto_time=0.;ui.waiting=true
 ui.go("talk")
 await ui.answered

# Only real inventory gifts take this route. Story items, notes and lessons
# retain their separate rules. Never ask the kernel to truncate a reward.
const STACK_LIMIT=32767

func gift_amount(ui,item,n):
 if item==KysEvent.MONEY_ID:return "%d 兩銀子"%n
 return str(ui.names.item[item]).strip_edges()+" × %d"%n

func gift_choice(ui,item,count,held):
 var cash=item==KysEvent.MONEY_ID
 var label="銀兩" if cash else str(ui.names.item[item]).strip_edges()
 var free=held>0 or ui.s.ItemNumber.has(-1)
 var fits=clampi(STACK_LIMIT-held,0,count) if free else 0
 if fits==count:return count
 if fits>0:
  var info="現有銀兩 %d 兩，上限 %d 兩。"%[held,STACK_LIMIT] if cash else "「%s」已有 %d 件，上限 %d 件。"%[label,held,STACK_LIMIT]
  var unit="兩" if cash else "件"
  var choice="只收 %d %s"%[fits,unit]
  var detail="這份禮共 %d %s，只能再收 %d %s。\n餘下的 %d %s 將不再補發。"%[count,unit,fits,unit,count-fits,unit]
  if await ui.question(info+"\n"+detail,choice,"稍後或婉謝"):return fits
 var reason="行囊沒有空格，放不下「%s」。"%label
 if not free and cash:reason="行囊沒有空格，無法放入銀兩。"
 if free:
  if fits>0:reason="要把這份禮留到下次，還是就此謝過故人？"
  elif cash:reason="銀兩已達上限（%d 兩）。"%STACK_LIMIT
  else:reason="「%s」已達持有上限（%d 件）。"%[label,STACK_LIMIT]
 if await ui.question(reason+"\n只收心意仍算相逢，這份禮將不再補發。","只收心意","下次再領"):return 0
 return -1

func bag_gift(ui,row):
 var person=row.person
 var item=int(row.spec.item)
 var count=int(row.spec.count)
 var held=ui.amount(item)
 var take=await gift_choice(ui,item,count,held)
 if take<0:
  await say(ui,person,"那就先替你留著。下次來，這份禮還是你的。")
  return
 if take>0:
  if ui.amount(item)!=held or (held==0 and not ui.s.ItemNumber.has(-1)):
   await say(ui,person,"行囊裡的東西變了，這份禮先替你留著。")
   return
  ui.core.event.addItemWithoutHint(item,take)
  if ui.amount(item)!=held+take:
   await say(ui,person,"禮物還沒交到你手上，下回再來吧。")
   return
  offer(ui,row)
 ui.s.guren[person.key]=true
 if take!=count:ui.s.guren_gifts[person.key]=take
 if row.props.has("jade"):
  row.props.jade.visible=false
  ui.v.shadow_dirty=true
 if take==0:
  ui.cue("page")
  await say(ui,"江湖故人錄","心意已領，贈禮已婉謝。\n與「"+person.name+"」的相逢已記入故人錄。")
 else:
  ui.cue("set")
  var receipt="收錄「"+person.token+"」　"+person.inscription if take==count else "收下部分贈禮，餘下的已婉謝。"
  await say(ui,"江湖故人錄",receipt+"\n行囊獲得："+gift_amount(ui,item,take))

func gift_status(ui,person,site):
 var n=ui.s.guren_gifts.get(person.key,-1)
 if n<0 or not site.has("item"):return ""
 if n==0:return "只收心意・已婉謝贈禮"
 return "實收　"+gift_amount(ui,site.item,n)

func meet(ui,row):
 reading_manuals=false
 reading_words=false
 var person=row.person
 var before=Reunion.met(ui.s)
 var ceremony=person.key=="127" and Reunion.last(ui.s) and not ui.s.guren_photo
 var lesson=person.key=="guide" and Reunion.ready(ui.s)
 var spec=row.spec
 var state=ui.s.guren
 var v=ui.v
 var old=[v.width,v.az,v.el]
 var hero=v.walker.hero
 v.focus={"x":lerpf(hero.x,row.actor.position.x,.68),"z":lerpf(hero.z,row.actor.position.z,.68),"stage_height":row.actor.position.y+.52*PANDA_SCALE}
 v.width=8.5 if ui.tall else 9.9
 v.el=.70 if person.model=="PandaSeated" else .57
 var side=abs(hero.x-spec.x)>abs(hero.z-spec.z)
 var a=spec.get("camera",24.0) if side else 61.0
 v.az=deg_to_rad(a)
 if person.model=="PandaSeated":v.el=.757
 if person.model!="PandaSeated":
  v.focus.stage_height=row.actor.position.y+.02
  v.width=8.4 if not ui.tall else 8.8
 if spec.has("portrait_view"):
  v.az=deg_to_rad(float(spec.portrait_view[0]))
  v.el=deg_to_rad(float(spec.portrait_view[1]))
 if person.key=="115":
  v.az=deg_to_rad(16.)
  v.el=.72
  v.width=7.4
 if person.key=="066":
  v.az=deg_to_rad(17.)
  v.el=.73
  v.width=7.25
 if person.key=="102":
  v.az=deg_to_rad(28.)
  v.el=.82
  v.width=7.35
 if person.key=="041":
  v.az=deg_to_rad(25. if side else 56.)
  v.el=.61
  v.width=6.8 if not ui.tall else 6.2
  v.focus.stage_height=row.actor.position.y+.18
 if person.key=="guide":
  v.width=6.85 if not ui.tall else 5.9
  v.el=.50
  v.az=deg_to_rad(17. if side else 51.)
 if spec.has("gate"):
  v.az=deg_to_rad(145.)
  v.el=.64
 if person.key=="091":
  v.az=deg_to_rad(12.)
  v.el=.61
 if person.key in ["082","093"]:
  v.az=deg_to_rad(67.)
  v.el=.70
 var hero_name=str(ui.names.role[0])
 if person.key=="039":
  v.az=deg_to_rad(14.)
  v.el=.515
  v.width=6.35 if ui.tall else 7.85
  v.focus={"x":row.actor.position.x+.59,"z":row.actor.position.z-.31,"stage_height":row.actor.position.y+.085}

 if received(ui,person):
  retire(ui,row)
  hero.look=null
  v.focus=null;v.width=old[0];v.az=old[1];v.el=old[2]
  ui.go("hud")
  return
 ramble.silence()
 var acting=row.body
 acting.walking=false
 acting.shuffle=0.
 if row.roam:
  acting.contact_yaw=row.rest_angle
  acting.turn_back=true
 acting.hello(Vector2(hero.x-row.actor.position.x,hero.z-row.actor.position.z))
 if lesson:
  await say(ui,person,"小蝦米！你終於回來了。那本故人錄，借我瞧瞧？")
  await say(ui,"小蝦米","咦，怎麼書裡夾了這麼多小爪印？",0)
  await say(ui,person,"每個人都按了一個。他們說，下回再有人仗著人多欺負你……")
  await say(ui,"小蝦米","就讓我報上你們的名號？",0)
  await say(ui,person,"哪有那麼麻煩。你招招手，我們自己來！")
  offer(ui,row)
  await say(ui,person,"《江湖有故人》這一招，沒有招式。記著，你從來就不是一個人。")
  ui.s.guren_skill=true
  state["guide"]=true
  ui.cue("learn")
  await say(ui,"領悟絕招","《江湖有故人》已習得。戰鬥中選「攻擊」即可使用。消耗體力十點，每戰一次，不佔武功欄。")
  await say(ui,person,"對了，記得讓開一點。後面那幾個，跑起來可煞不住！")
 elif person.key=="guide":
  await say(ui,person,"小蝦米，歡迎回來！")
  await say(ui,"小蝦米","你又是誰！！以前沒你！！",0)
  await say(ui,person,"哈哈是的我是新來的，你上次來的時候我也是孩子。你不覺得這個清晰的世界很帥麼？")
  await say(ui,"小蝦米","確實很帥。但你咋是個熊貓，你在我家幹嘛呢？",0)
  await say(ui,person,"這樣比較萌吧...我在這等你是想跟你說，這次的江湖中還有很多位跟我一樣的好心人，和你一樣他們也是真人來到江湖，找到他們，有好運哦。")
  await say(ui,"小蝦米","有這好事？他們在哪？",0)
  await say(ui,person,"他們也很熟悉這裡，所以待在他們喜歡的地方呢，我也不知道都跑哪去了，遊歷江湖的時候你會碰到他們的。")
  offer(ui,row)
  await say(ui,person,"對了，這本《江湖故人錄》送你。沒見過的人，頁上留了尋人的線索。見過了，就有了名字。")
  await say(ui,person,"往後想他們了，就從選單裡翻開「故人錄」。他們說過的話、留給你的祝福，都在裡頭。快去玩吧～")
  acting.offering=false
  await say(ui,"小蝦米","那好吧...我走了...（奇怪的人...）",0)
  await say(ui,person,"我們見過了，聊過了，我也要忙我的事情去了。希望以後你再碰到故人們，能珍惜與他們見面的時光。祝你玩得開心，天高水遠，江湖見！")
  state["guide"]=true
 else:
  if person.key=="039":
   await say(ui,person,person.lines[0])
   await say(ui,hero_name,"東哥？這荒郊野嶺的，誰還點外賣呀？",0)
   await say(ui,person,person.lines[1])
   await say(ui,person,person.lines[2])
   await say(ui,person,person.lines[3])
   await say(ui,person,person.lines[4])
   await say(ui,person,"喏，林師傅多放了雙銀筷子，送你了！記得給個好評啊！")
  else:
   if spec.has("gate") and guard_event==13:
    var prior=ui.s.CurEvent
    ui.s.CurEvent=guard_event
    ui.scene_event=guard_event
    await ui.core.event.callEvent(519)
    ui.s.CurEvent=prior
    ui.scene_event=-1
   elif person.key=="036":
    await say(ui,person,"這位玩家，這邊不能再過去了……咦？怎麼又說漏嘴了。")
   for text in person.lines:await say(ui,person,text)
  index=R.GUESTS.find(person)
  if person.get("fist",false):
   # This is an opt-in level floor for a known move, not an extra skill or a slot replacement.
   var trainee=ui.s.Rrole[0]
   var slot=trainee.Magic.find(109 if ui.game.pack=="dragon" else 1)
   if slot<0:
    await say(ui,person,"你還沒學野球拳吧？包袱先替你留著。學會了再來，咱們好好練一場。")
   elif trainee.MagLevel[slot]>=700:
    await say(ui,person,"你這野球拳已有八級以上的火候啦！下回換我向你討教。")
   elif await ui.question("要和芳影丹家執切磋，將野球拳練到第八級嗎？","一起練拳","下次再練"):
    trainee.aset(&"MagLevel",slot,700)
    offer(ui,row)
    ui.cue("set")
    await say(ui,"野球拳","你們從午後練到掌燈，野球拳已達第八級。")
   else:
    await say(ui,person,"不急，等你想練了，再來找我。")
   if not state.has(person.key):
    state[person.key]=true
    await say(ui,"江湖故人錄","收錄「"+person.token+"」。" if received(ui,person) else "已記下約定。等你準備好了，再來切磋野球拳。")
  elif spec.get("lesson",false):
   var role=ui.s.Rrole[0]
   if role.AttTwice>0:
    await say(ui,person,"嘿，你兩隻手都出布，這還怎麼分勝負？")
   elif await ui.question("不論資質，向 rockddr 學習左右互搏？學會後出招會連攻兩次。","跟他學","先不學"):
    role.AttTwice=1
    offer(ui,row)
    ui.cue("set")
    await say(ui,person,"左手石頭，右手剪刀。嘿，你贏了！再試試，兩隻手一起出拳！")
    await say(ui,"左右互搏","小蝦米學會了左右互搏。")
   else:await say(ui,person,"那就先猜拳。什麼時候想學，再來找我。")
   if not state.has(person.key):
    state[person.key]=true
    await say(ui,"江湖故人錄","收錄「"+person.token+"」。" if received(ui,person) else "已記下約定，想學時再來找他。")
  elif spec.get("journal",false):
   state[person.key]=true
   offer(ui,row)
   await say(ui,person.token,chronicle(ui))
  elif spec.has("note"):
   state[person.key]=true
   offer(ui,row)
   ui.cue("page")
   await say(ui,"江湖故人錄","收錄「"+person.token+"」。這是紀念信物，不入行囊。去選單翻開「故人錄」，隨時可以重讀。")
   await say(ui,person.token,spec.note)
   # A freshly served meal is consumed here, not inserted as a fake item ID.
   if spec.has("refresh"):
    var role=ui.s.Rrole[0]
    var gained=mini(int(spec.refresh),maxi(0,100-role.PhyPower))
    if gained>0:
     role.PhyPower+=gained
     ui.cue("set")
    await say(ui,person.token,"體力恢復 %d 點。"%gained if gained>0 else "體力充沛，這一刻的好滋味也記在心裡了。")
  else:
   await bag_gift(ui,row)
 if ceremony and received(ui,person):
  await say(ui,person,"慢著，先別合上。你瞧，這最後一頁，怎麼一個空位也沒剩下？")
  await say(ui,"小蝦米","原來……我真的都見到他們了。",0)
  await say(ui,person,"那就別急著說再見。小蝦米，回頭看看。")
 acting.release()
 if received(ui,person):
  await depart(ui,row)
  hero.look=null
 v.focus=null;v.width=old[0];v.az=old[1];v.el=old[2]
 ui.auto_read=false;ui.talking={}
 if ceremony and received(ui,person):
  ui.s.guren_photo=true
  await show_reunion(ui)
 if before<Reunion.NEED and Reunion.ready(ui.s):
  ui.s.guren_notified=true
  if ui.place==70 and not members.has(FIRST):
   attach(ui,true)
   ui.build_people()
  await say(ui,"江湖故人錄","已相逢 80 位故人！"+Reunion.INVITE)
  ui.talking={}
 if person.key=="guide" and not lesson:
  open_gift(ui)
 else:ui.go("hud")

func show_reunion(ui):
 if is_instance_valid(celebration) or not ui.s.guren_photo:return
 var prior=ui.page
 ui.go("external")
 celebration=preload("res://play/guren/farewell.gd").new()
 ui.game.ui.add_child(celebration)
 await celebration.play(ui)
 celebration.queue_free()
 celebration=null
 ui.go(prior if prior=="friends" else "hud")

# Old saves: a visible HUD notice on the first idle map, plus a permanent
# reminder inside the journal until the player actually learns the move.
func invitation(ui,dt):
 if not ui.s or ui.game.busy or ui.page!="hud" or not ui.visible:return
 if not ui.s.guren_notified:
  ui.s.guren_notified=true
  if Reunion.ready(ui.s):invite_left=11.
 invite_left=maxf(0.,invite_left-dt)

func invitation_card(ui):
 if invite_left<=0 or ui.s.guren_skill or ui.game.busy:return
 var w=minf(640.,ui.W-80.)
 var x=(ui.W-w)*.5
 var y=154. if ui.tall else 116.
 ui.draw_rect(Rect2(x,y,w,106),Color("081b22f3"))
 ui.draw_rect(Rect2(x+4,y+4,w-8,98),Color("d3af75"),false,1.5)
 ui.art(Reunion.icon(),Rect2(x+8,y+9,84,84))
 ui.mid("故人來信　·　已相逢 %d 位"%Reunion.met(ui.s),x+92,y+32,w-105,23,ui.GOLD)
 ui.mid(Reunion.INVITE,x+91,y+72,w-104,23,ui.IVORY)

# The guide hands over the existing UI, not a second inventory item. Treat
# the handover as a one-shot route; old saves and normal menu visits keep working.
func open_gift(ui):
 index=0
 var best=INF
 var h=ui.v.walker.hero
 for i in R.GUESTS.size():
  var p=R.GUESTS[i]
  if ui.s.guren.has(p.key):continue
  var c=p[ui.game.pack]
  var score=100000.+i
  if c.map==ui.place:
   if not valid(member_id(p)):continue
   score=Vector2(h.x,h.z).distance_squared_to(ramble.at(members[member_id(p)]))
  if score<best:
   best=score
   index=i
 opening_gift=true
 reading_words=false
 ui.go("friends")
 ui.cue("page")

# A memory in the scroll, not an extra world map. Draw before the dialogue
# layer, including when browsing the original lines in conversation history.
func paint_memory(ui,entry):
 if not entry.get("ink_view",false):return
 var key=entry.get("guest_key","")
 if not painted_view or memory_id!=key:
  var im=Image.new()
  var file="childhood.bin" if key=="117" else "beigu.bin"
  if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://play/guren/"+file))!=OK:return
  painted_view=ImageTexture.create_from_image(im)
  memory_id=key
 var rect=Rect2(-ui.position/ui.scale,ui.get_viewport_rect().size/ui.scale)
 var area=rect
 area.size.y*=.81
 var size=painted_view.get_size()
 var region=area.size/maxf(area.size.x/size.x,area.size.y/size.y)
 ui.draw_texture_rect_region(painted_view,area,Rect2((size-region)*Vector2(.30 if key=="117" else .34,.16),region))
 ui.Binding.wash(ui,Rect2(area.position.x,area.end.y-135,area.size.x,136),Color("091b2500"),Color("091b25"),false)

func toggle_manuals(ui):
 var p=R.GUESTS[index]
 if not p.has("manuals") or not received(ui,p):return
 reading_manuals=not reading_manuals
 reading_words=false
 ui.last_paint=[]
 ui.cue("page")
 ui.queue_redraw()

func toggle_words(ui):
 reading_manuals=false
 if not received(ui,R.GUESTS[index]):return
 reading_words=not reading_words
 ui.last_paint=[]
 ui.cue("page")
 ui.queue_redraw()

func next_album(ui):
 var start=0 if album.key=="" else 1
 for step in range(start,R.GUESTS.size()):
  var pos=posmod(index+step,R.GUESTS.size())
  var p=R.GUESTS[pos]
  if album.LEAVES.has(p.key) and received(ui,p):
   index=pos
   reading_words=false
   reading_manuals=false
   pats=0
   open_album(ui)
   return

func open_album(ui):
 var p=R.GUESTS[index]
 if reading_words or not received(ui,p) or not album.LEAVES.has(p.key):return
 if album.key==p.key:album.play(ui,p)
 else:album.open(ui,p)
 ui.last_paint=[]
 ui.queue_redraw()

func turn(ui,step):
 album.close()
 pats=0
 reading_manuals=false
 reading_words=false
 index=posmod(index+step,R.GUESTS.size())
 ui.last_paint=[]
 ui.cue("page")
 ui.queue_redraw()

func chronicle(ui):
 var names=[]
 for guest in R.GUESTS:
  if ui.s.guren.has(guest.key):names.append(guest.name)
 var hero=ui.s.Rrole[0]
 var line="第 %d 級，江湖聲望 %d。與 %d 位故人相逢。"%[hero.Level,hero.Repute,names.size()]
 if names:
  line+="　卷中留名："+"、".join(names.slice(0,3))+("……" if names.size()>3 else "。")
 return line

# A gift belonging to the recorded guest, not an item or a second save flag.
func pet_kitten(ui):
 var person=R.GUESTS[index]
 if person.get("pet")!="kitten" or reading_words or not received(ui,person):return
 pats=pats%3+1
 ui.last_paint=[]
 ui.cue("page")
 ui.queue_redraw()

func kitten_page(ui,person,left,y,wide,h):
 if not kitten:
  var im=Image.new()
  if im.load_webp_from_buffer(FileAccess.get_file_as_bytes("res://play/guren/kitten.bin"))!=OK:return false
  kitten=ImageTexture.create_from_image(im)
 var responses=["阿橘抬起小爪子，等你摸摸牠。","呼嚕嚕……牠把下巴擱在你的手心。","喵！阿橘用小肉墊，輕輕拍了你一下。","牠挨著你蜷成一團，睡著了。"]
 var center=Vector2(left+wide*.5,0.)
 var span=0.
 var reply_y=h-187.
 if ui.tall:
  for line in ui.wrap_lines("".join(person.lines),wide-24,25):
   ui.mid(line,left,y,wide,25,ui.IVORY)
   y+=32.
  ui.mid("已領禮　·　"+person.token,left,y+3,wide,24,ui.CELADON)
  y+=34.
  span=minf(302.,h-235.-y)
  center.y=(y+h-220.)*.5
 else:
  span=minf(277.,minf(h-161.-y,wide*.31))
  center=Vector2(left+wide*.19,(y+h-163.)*.5)
  left+=wide*.36
  wide*=.62
  var lines=ui.wrap_lines("".join(person.lines),wide-16.,25)
  y=center.y-(lines.size()-1)*17.-37.
  for line in lines:
   ui.txt(line,left,y,25,ui.IVORY,wide)
   y+=34.
  ui.txt("已領禮　·　"+person.token,left,y+10,23,ui.CELADON,wide)
  reply_y=y+54
 var box=Rect2(center-Vector2.ONE*span*.5,Vector2.ONE*span)
 ui.art(kitten,box)
 ui.hits["kitten"]=box
 if ui.tall:ui.mid(responses[pats],left,reply_y,wide,25,ui.GOLD)
 else:ui.txt(responses[pats],left,reply_y,25,ui.GOLD,wide)
 if pats:
  var p=box.position+Vector2(box.size.x*.88,19.)
  for dx in [-4,4]:ui.draw_circle(p+Vector2(dx,0),5.,Color("f6ae94"),true,-1.,true)
  ui.draw_colored_polygon(PackedVector2Array([p+Vector2(-9,1),p+Vector2(9,1),p+Vector2(0,11)]),Color("f6ae94"))
 return true

func paint(ui):
 var person=R.GUESTS[index]
 if album.key!="":
  if album.key==person.key and received(ui,person):
   album.paint(ui,person)
   return
  album.close()
 var found=ui.s.guren.has(person.key)
 var done=received(ui,person)
 var site=person[ui.game.pack]
 var count=0
 var unlocked=false
 for p in R.GUESTS:
  if ui.s.guren.has(p.key):
   count+=1
   if not unlocked and album.LEAVES.has(p.key) and received(ui,p):unlocked=true
 var w=ui.W;var h=ui.H
 var shelf=unlocked and not opening_gift
 var number=("%d/%d" if shelf and w<840 else "相逢  %d / %d")%[count,R.GUESTS.size()]
 ui.header("江湖故人錄","小姜贈書" if opening_gift else number,"合卷" if opening_gift else "返回")
 if shelf:ui.btn("leafNext","拾遺",w-314,33,118,66,1,24)
 var left=maxf(66,(w-1030)*.5)
 var wide=w-left*2
 var mid=wide*.5+left
 var top=171 if not ui.tall else 206
 if count>=Reunion.NEED and not ui.s.guren_skill:
  ui.mid("回初始竹舍找小姜　·　領悟《江湖有故人》",left,top+107,wide,22,ui.GOLD)
 if ui.s.guren_photo:ui.btn("reunionPhoto","合影",left+wide-127,top+39,127,49,0,23)
 ui.mid(("第 %02d 帖"% (index+1))+"    ·    "+str(ui.names.scene[site.map]),left,top,wide,25,ui.CELADON)
 if found:
  var side=100. if ui.tall else 125.
  var box=Rect2(left+2.,top+45.-side*.53,side,side)
  ui.art(ui.Dialogue.guest_face(person.key,person.model),box)
 var shown=person.name if found else "待相逢"
 var font=42
 while font>21 and ui.brush.get_string_size(shown,0,-1,font).x>wide-(214. if found and ui.tall else 260. if found else 16.):font-=1
 ui.mid(shown,left,top+64,wide,font,ui.GOLD)
 if ui.s.guren_skill or count<Reunion.NEED:keepsake_rule(ui,person.get("keepsake","") if found else "",left,top+112,wide)
 var y=top+157
 if done:
  ui.btn("friendWords","看原帖" if reading_words else "臨別贈言",left+wide-127,top-21,127,51,0,22)
 if done and person.has("manuals") and reading_manuals:
  var step=minf(1.,(h-155-y)/316.)
  for book in person.manuals:
   ui.mid("《"+book[0]+"》",left,y,wide,30,ui.GOLD)
   for j in [1,2]:
    y+=38.*step
    ui.mid(book[j],left+6,y,wide-12,25,ui.IVORY)
   y+=62.*step
  ui.mid("北固樓手抄本　·　故人錄藏",left,y,wide,22,ui.CELADON)
  _navigation(ui,left,wide,mid,h)
  return
 if done and reading_words:
  var message=words(person)
  for sentence in message:
   for line in ui.wrap_lines(sentence,wide-50,29):
    ui.mid(line,left,y,wide,29,ui.IVORY)
    y+=38
   y+=14
  var status=gift_status(ui,person,site)
  ui.mid((status if status!="" else "贈禮已收")+"　·　已辭行",left,maxf(y+8,h-212),wide,24,ui.CELADON)
  _navigation(ui,left,wide,mid,h)
  return
 if done and person.get("poetry",false):
  var pitch=minf(51.,(h-y-175.)/5.7)
  ui.mid("《"+person.lines[0]+"》",left,y,wide,31,ui.GOLD)
  for i in range(1,person.lines.size()):
   ui.mid(person.lines[i],left,y+(i+.25)*pitch,wide,26,ui.IVORY)
  ui.mid(person.token+"　·　故人錄藏",left,y+5.7*pitch,wide,22,ui.CELADON)
  _navigation(ui,left,wide,mid,h)
  return
 if done and person.get("pet")=="kitten" and kitten_page(ui,person,left,y,wide,h):
  _navigation(ui,left,wide,mid,h)
  return
 var text=site.get("note","".join(person.lines)) if found else site.hint
 if found and site.get("journal",false):text="".join(person.lines)+"　"+chronicle(ui)
 if found and person.has("manuals"):text="　".join(person.lines)
 elif found and site.get("letter",false):text="".join(person.lines)+"　"+site.note
 if found and person.get("keepsake")=="blade":text=text.replace("是屠龍（too long）劍。","是屠龍劍（too long）！")
 var size=30
 var lines=ui.wrap_lines(text,wide-42,size)
 var avail=h-244-y
 while size>19 and lines.size()*(size+9)>avail:
  size-=1
  lines=ui.wrap_lines(text,wide-42,size)
 for line in lines:
  ui.mid(line,left,y,wide,size,ui.IVORY)
  y+=size+9
 y=maxf(y+24,h-256)
 if found:
  var label=("已領禮  ·  " if done else "待領禮  ·  ")+person.token
  var status=gift_status(ui,person,site)
  ui.mid(status if status!="" else label,left,y,wide,30,ui.GOLD)
  ui.mid(person.inscription if done else "故人還在等你，準備好時再去找他。",left,y+48,wide,24,ui.CELADON)
 else:
  var sign="找黃盔和外賣箱，點選熊貓便能上前交談。" if person.key=="039" else "認準紅圍巾與青玉墜，點選熊貓便能上前交談。"
  if opening_gift:
   ui.mid("循著線索找到熊貓，與他說說話。",left,y,wide,26,ui.GOLD)
   ui.mid("合卷後，可從「選單 → 故人錄」重讀。",left,y+43,wide,23,ui.CELADON)
  else:ui.mid(sign,left,y+22,wide,24,ui.MUTE)
 _navigation(ui,left,wide,mid,h)

func _navigation(ui,left,wide,mid,h):
 ui.line(left,h-142,wide)
 ui.btn("friendPrev","上一帖",left,h-121,181,76,1)
 if R.GUESTS[index].get("pet")=="kitten" and received(ui,R.GUESTS[index]) and not reading_words and ui.hits.has("kitten"):
  ui.btn("friendPet","摸摸牠",mid-69,h-121,138,76,1,24)
 elif not reading_words and album.LEAVES.has(R.GUESTS[index].key) and received(ui,R.GUESTS[index]):
  ui.btn("leafOpen",album.LEAVES[R.GUESTS[index].key][0],mid-79,h-121,158,76,1,24)
 elif R.GUESTS[index].has("manuals") and received(ui,R.GUESTS[index]):
  ui.btn("friendScroll","看原詞" if reading_manuals else "讀雙譜",mid-69,h-121,138,76,1,24)
 else:
  ui.mid("%d  /  %d"%[index+1,R.GUESTS.size()],mid-68,h-84,136,23,ui.MUTE)
 # The bouquet is a persistent pressed flower, not a combat stat.
 if ui.s.guren.has("115"):
  var bud=Vector2(left+10,h-160)
  for j in 5:
   var off=Vector2.from_angle(j*TAU/5.-PI*.5)
   ui.draw_circle(bud+off*7.,5.,Color("e89f98"),true,-1.,true)
   ui.draw_line(bud,bud+off*7.,Color("f5c9a1"),1.2,true)
  ui.draw_circle(bud,3.1,ui.GOLD,true,-1.,true)
 ui.btn("friendNext","下一帖",left+wide-181,h-121,181,76,1)

# Collected keepsakes replace the name rule only. No inventory ids or map objects.
func keepsake_rule(ui,kind,x,y,w):
 var gold=Color("edc17a")
 var center=Vector2(x+w*.5,y)
 if kind=="blade":
  var a=Vector2(x+94,y)
  var tip=Vector2(x+w,y)
  var guard=Color("ad7342")
  ui.draw_line(a-Vector2(85,0),a,Color("7e3327"),10.)
  for j in range(9):
   var pos=a-Vector2(10+8*j,0)
   ui.draw_line(pos-Vector2(2,5),pos+Vector2(2,5),gold,2.,true)
  ui.draw_circle(a-Vector2(87,0),7.,gold)
  ui.draw_circle(a-Vector2(87,0),4.,Color("398387"))
  # Almost a page long: two bevels meeting in one sharp silver point.
  var edge=tip-Vector2(34,0)
  ui.draw_colored_polygon(PackedVector2Array([a-Vector2(0,8),edge-Vector2(0,5),tip,a]),Color("c7e3df"))
  ui.draw_colored_polygon(PackedVector2Array([a,tip,edge+Vector2(0,5),a+Vector2(0,8)]),Color("608395"))
  ui.draw_line(a,tip,Color("fff0cc"),1.,true)
  for s in [-1,1]:
   var wing=PackedVector2Array([a-Vector2(4,0),a+Vector2(2,s*13),a+Vector2(16,s*18)])
   ui.draw_polyline(wing,guard,6.,true)
   ui.draw_polyline(wing,gold,2.,true)
  ui.Binding.diamond(ui,a,10.,gold)
  ui.Binding.diamond(ui,a,6.,Color("498987"))
  return
 if kind not in ["disc","heart","peach","moon","dart"]:
  ui.line(x,y,w)
  return
 ui.line(x,y,w*.5-33)
 ui.line(center.x+33,y,w*.5-33)
 if kind=="peach":
  for j in 5:
   var petal=Vector2.from_angle(-PI*.52+TAU*j/5.)
   ui.draw_circle(center+petal*11.,8.5,Color("f79e97"),true,-1.,true)
   ui.draw_circle(center+petal*8.,6.,Color("cf6675"),true,-1.,true)
   ui.draw_line(center,center+petal*12.,Color("ffc4a1"),1.,true)
   ui.draw_circle(center+petal*11.,1.7,gold,true,-1.,true)
  ui.draw_circle(center,4.,gold,true,-1.,true)
  return
 if kind=="moon":
  ui.draw_circle(center-Vector2(0,4),13.,Color("f0db9f"),true,-1.,true)
  for j in 4:
   var c=center+Vector2(3.*sin(j*2.),8.+j*3)
   var dx=Vector2(21.-j*4,0.)
   ui.draw_line(c-dx,c+dx,Color("88c9c1"),1.4,true)
  return
 if kind=="dart":
  for j in 3:
   var dir=Vector2.from_angle(-.16+j*TAU/3.)
   var n=dir.orthogonal()
   var tip=center+dir*23.-n*5.
   ui.draw_colored_polygon(PackedVector2Array([center-n*6.,tip,center+dir*10.+n*5.,center+n*4.]),Color("82a6ac"))
   ui.draw_colored_polygon(PackedVector2Array([center-n*6.,tip,center+dir*9.]),Color("f3edcf"))
  ui.draw_circle(center,7.,gold,true,-1.,true)
  ui.draw_circle(center,3.6,ui.INK,true,-1.,true)
  return
 if kind=="heart":
  var rows=[".rr..rr.","rwwrrrrr","rwrrrrrr","rrrrrrrr",".rrrrrs.","..rrrs..","...rs..."]
  for j in rows.size():
   for i in rows[j].length():
    var c=rows[j][i]
    if c==".":continue
    ui.draw_rect(Rect2(center+Vector2(i-4,j-3.5)*5,Vector2(5,5)),Color("ffd6af") if c=="w" else (Color("aa3041") if c=="s" else Color("ed5360")))
 else:
  ui.draw_circle(center,19.,Color("e9e5c6"),true,-1.,true)
  ui.draw_circle(center,17.,Color("80afb4"),true,-1.,true)
  for a in [0.,PI]:
   for j in 7:
    var start=a-.98+j*.108
    ui.draw_arc(center,12.,start,start+.111,4,Color.from_hsv(.88-j*.093,.32,.95),10.,true)
  ui.draw_arc(center,14.,0.,TAU,44,Color("acdee183"),1.,true)
  ui.draw_circle(center,7.,Color("dee7cd"),true,-1.,true)
  ui.draw_circle(center,4.,ui.INK,true,-1.,true)

