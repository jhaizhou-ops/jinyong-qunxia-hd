extends "res://world/scene_view.gd"
## Original campaign only. Sources of truth: S[1,z,x], D[ev,field] and
## already-decoded event pictures. No input, map or reward side effects.
var states84: Array=[]
var synced84:=false
var harvest84:=Vector2.ZERO
func _build_scene_meshes()->void:
 super._build_scene_meshes()
 for spec in data.get("story84",[]):
  var idx=int(spec.mesh)
  if not mesh_nodes.has(idx) or str(data.meshes[idx].geo)!=str(spec.geo):
   push_error("Story binding mismatch "+data_dir+" "+str(idx));continue
  # Named sliding doors are already driven per render pass by apply_layer_cells.
  # Applying the same layer rule to the parent would double their travel.
  if spec.has("cell") and str(data.meshes[idx].name).begins_with("cell-") and "-slide-" in str(data.meshes[idx].name):
   _index_named()
   if _slides.has(idx):continue
  var nd=mesh_nodes[idx]
  states84.append({"spec":spec,"node":nd,"origin":nd.transform,"p":0.,"goal":0.,"valid":false})
func _apply84(it):
 var nd:Node3D=it.node
 var a:Dictionary=it.spec
 var t:float=it.p
 var f:=t*t*(3.-2.*t)
 var move:=Vector3.ZERO
 var b:=Basis.IDENTITY
 var draw:=true
 if a.has("uniform"):set_u(str(a.uniform),f)
 if a.has("show"):draw=(t>=.5)==bool(a.show)
 if a.has("offset"):
  var off=a.offset
  move=Vector3(off[0],off[1],off[2])*f
 if a.has("pull"):move.z+=float(a.pull)*clampf(t*6.,0.,1.)
 if a.has("yaw"):
  var angle=float(a.yaw)*f
  b=Basis(Vector3.UP,angle)
  var p=a.pivot
  var pivot=Vector3(p[0],p[1],p[2])
  move+=pivot-b*pivot
 if a.get("hide",false) and t>.9999:draw=false
 nd.transform=Transform3D(b,move)*it.origin
 nd.visible=draw
 shadow_dirty=true
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var host=get_parent()
 var save=host.core.save if host and host.has_method("_kernel_walk") and host.core else null
 if data_dir=="res://world/s004":
  var was=harvest84
  if pics.has(3):harvest84.x=1. if int(pics[3])==2365 else 0.
  if pics.has(2):harvest84.y=1. if int(pics[2])==2365 else 0.
  if was!=harvest84 or not synced84:
   set_u("harvest",harvest84)
   shadow_dirty=true
 for it in states84:
  var a=it.spec
  var on=false
  if a.has("cell"):
   if save==null:continue
   on=save.sdata(save.CurScene,1,int(a.cell[1]),int(a.cell[0]))==int(a.get("is",0))
  elif a.has("field"):
   if save==null:continue
   on=save.ddata(save.CurScene,int(a.ev),int(a.field))<=0
  else:
   var e=int(a.ev)
   if not pics.has(e) and not pics.has(str(e)):continue
   var value=int(pics.get(e,pics.get(str(e),-1)))
   on=value==int(a.pic) if a.has("pic") else value>0
  var goal=1. if on else 0.
  if not synced84 or not it.valid or it.goal!=goal:
   it.goal=goal
   if not synced84 or not it.valid or a.has("show") or init:it.p=goal
   it.valid=not init
   _apply84(it)
 if not init:synced84=true
func advance(dt:float)->void:
 for it in states84:
  if it.p!=it.goal:
   it.p=move_toward(it.p,it.goal,dt*float(it.spec.get("speed",1.6)))
   _apply84(it)
 super.advance(dt)
