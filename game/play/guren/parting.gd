extends Node2D
# A small nod, then a passing gust of leaves. No map writes, tweens left alive
# on a guest, screen readback or changes to global scene/hero shaders.
var center:Vector2
var unit:float
var wind:=1.
var age:=0.
var skip:=false
var fading:=false
var petal:=false
var layer:TextureRect

# A farewell step is visual only. Stay seated or wave in place on a pier,
# near a gate, or if either foot could overlap the player, a wall or a trigger.
func clear_turn(u,row,feet,turn):
 if not row.has("home") or row.spec.has("gate"):return 0.
 var w=u.v.walker
 var p=Vector2(feet.x,feet.z)
 var h=Vector2(w.hero.x,w.hero.z)
 var signum=-1. if turn>0. else 1.
 for dir in [signum,-signum]:
  var yaw=row.actor.rotation.y+dir*1.25
  var forward=Vector2(sin(yaw),cos(yaw))
  var q=p+forward*.72
  var safe=q.distance_to(h)>1.08 and w.can(p.x,p.y,q.x,q.y)
  for side in [-.24,0.,.24]:
   var f=q+forward.orthogonal()*side
   var x=roundi(f.x)
   var z=roundi(f.y)
   if not w.legal(f.x,f.y) or u.core.map.would_trigger(z,x) or u.s.sdata(u.place,3,z,x)>=0 or abs(u.v.ground(f.x,f.y)-feet.y)>.075:safe=false
  for e in u.people:
   if e.id!=row.hit.id and q.distance_squared_to(Vector2(e.pos.x,e.pos.z))<.85:safe=false
  if safe:return 1.25*dir
 return 0.

func play(u,row,remove:Callable):
 var actor:Node3D=row.actor
 var body=actor.get_node("Breath")
 var v=u.v
 if u.game.still_panels or not actor.is_visible_in_tree() or not v.lens_vp:
  remove.call()
  return
 var tree=get_tree()
 var saved_pos=body.position
 var saved_turn=body.rotation
 var head=body.neck
 var saved_head=head.rotation
 body.restrained=true
 petal=u.place in [20,44,75]
 var feet=actor.position
 var direction=Vector2(v.walker.hero.x-feet.x,v.walker.hero.z-feet.z)
 var turn=wrapf(atan2(direction.x,direction.y)-actor.rotation.y,-PI,PI)
 var original=actor.rotation.y
 if body.rig:
  body.leaving=true
  var delta=clear_turn(u,row,feet,turn)
  var duration=1.94 if delta!=0. else 1.47
  while age<duration and not skip:
   var pivot=smoothstep(1.26,1.74,age)
   var progress=clampf((age-1.46)/.48,0.,1.)
   if delta!=0.:
    actor.rotation.y=original+delta*pivot
    body.step_time=progress
    body.step_amount=.52
    var yaw=original+delta
    actor.position=feet+Vector3(sin(yaw),0.,cos(yaw))*progress*.52*actor.scale.x
   body.farewell(age,pivot,clampf(turn,-1.,1.))
   v.shadow_dirty=true
   await tree.process_frame
   if not is_instance_valid(actor) or not is_instance_valid(u) or not is_inside_tree():return
   age+=minf(.06,get_process_delta_time())
  feet=actor.position
  age=.46
 else:
  # The guide head is a rigid part, so keep its pivot and the foot anchor intact.
  while age<.46 and not skip:
   var p=age/.46
   var bow=smoothstep(.0,.44,p)*(1.-smoothstep(.57,1.,p))
   body.rotation.x=saved_turn.x+.112*bow
   body.position.z=saved_pos.z-.040*bow
   head.rotation.x=saved_head.x+.215*bow
   head.rotation.y=saved_head.y+clampf(turn,-.16,.16)*sin(PI*p)
   v.shadow_dirty=true
   await tree.process_frame
   if not is_instance_valid(actor) or not is_instance_valid(u) or not is_inside_tree():return
   age+=minf(.06,get_process_delta_time())
  body.position=saved_pos
  body.rotation=saved_turn
  head.rotation=saved_head
  body.restrained=u.game.still_panels
 if skip:
  remove.call()
  return
 var viewport_size=get_viewport_rect().size
 var size=Vector2(v.lens_vp.size)
 var pos=v.cam_main.unproject_position(feet+Vector3.UP*.57)*size/Vector2(v.render_size)
 var scale_px=size.x/v.cam_main.size
 var region=Rect2(pos-Vector2(2.45,2.)*scale_px,Vector2(4.9,4.)*scale_px).intersection(Rect2(Vector2.ZERO,size))
 if region.size.x<4 or region.size.y<4:
  remove.call()
  return
 region.position=region.position.floor()
 region.size=region.size.floor()
 # Keep one small GPU copy only for the duration of the transition.
 var plate=SubViewport.new()
 plate.disable_3d=true
 plate.size=Vector2i(region.size)
 plate.render_target_update_mode=SubViewport.UPDATE_ONCE
 var source=TextureRect.new()
 source.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 source.texture=v.lens_vp.get_texture()
 source.size=size
 source.position=-region.position
 plate.add_child(source)
 add_child(plate)
 await RenderingServer.frame_post_draw
 if not is_instance_valid(u) or not is_instance_valid(actor) or not is_inside_tree():return
 layer=TextureRect.new()
 var shader=ShaderMaterial.new()
 shader.shader=preload("res://play/guren/leaf_fade.gdshader")
 layer.texture=plate.get_texture()
 layer.expand_mode=TextureRect.EXPAND_IGNORE_SIZE
 layer.material=shader
 layer.mouse_filter=Control.MOUSE_FILTER_IGNORE
 layer.position=region.position*viewport_size/size
 layer.size=region.size*viewport_size/size
 layer.show_behind_parent=true
 add_child(layer)
 center=pos*viewport_size/size
 unit=scale_px*viewport_size.x/size.x
 wind=1. if center.x<viewport_size.x*.6 else -1.
 shader.set_shader_parameter("pivot",(pos-region.position)/region.size)
 shader.set_shader_parameter("tiles",region.size/scale_px)
 shader.set_shader_parameter("direction",wind)
 fading=true
 remove.call()
 while age<1.34 and not skip and viewport_size==get_viewport_rect().size:
  shader.set_shader_parameter("progress",clampf((age-.46)/.69,0.,1.))
  queue_redraw()
  await tree.process_frame
  if not is_inside_tree():return
  age+=minf(get_process_delta_time(),.06)
 hide()

func _draw():
 if not fading:return
 var colors=["ffa792","fff0e5","ffb9bf"] if petal else ["f6b553","c2d17d","ffdf94"]
 for j in 11:
  var seed=fposmod(float(j)*.618+.11,1.)
  var t=(age-.455-.26*seed)/(.46+.17*float(j%3)/2.)
  if t<=0. or t>=1.:continue
  var phase=j*2.93
  var sway=.19*sin(t*5.5+phase)
  var loc=center+unit*Vector2(wind*(-.74+2.25*t+sway),.84*(seed-.52)-.72*t+.28*t*t+.10*cos(phase+t*4.))
  var alpha=sin(t*PI)*.96
  var span=clampf(unit*(.065+.036*seed),4.5,17.)
  var color=Color(Color.from_string(colors[j%3],Color.WHITE),alpha)
  var twist=.23+.77*absf(cos(t*PI*1.46+phase))
  draw_set_transform(loc,.4*sin(t*6.+phase)-.33+wind*t*2.1,Vector2(span,span*twist))
  draw_colored_polygon(PackedVector2Array([Vector2(-1,0),Vector2(-.49,-.37),Vector2(.22,-.44),Vector2(.73,-.26),Vector2(1.,0),Vector2(.2,.34),Vector2(-.59,.28)]),color)
  draw_line(Vector2(-1,0),Vector2(.72,-.07),Color(1.,.92,.63,alpha*.81),.1,true)
 draw_set_transform(Vector2.ZERO)
