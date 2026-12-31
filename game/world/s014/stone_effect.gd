extends RefCounted
var host
const data_dir="res://world/s014"
## Web maze14/ruins.js:rubble and surface.vert.glsl BREAK. Preserve the two
## original draw groups. Do not mutate the cached world material or other maps.
const DURATION := 1.08
const MOVE := """
 if (gate_phase>0.0){
  vec4 hinge=texelFetch(gate_hinges,ivec2(VERTEX_ID,0),0);
  float t=max(0.0,gate_phase-hinge.w);
  float rnd=fract(sin(dot(hinge.xyz,vec3(.14,14.3,42.7)))*312.7);
  float a=t*t*(rnd-.5)*15.;
  mat2 rot=mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)));
  p.xy=hinge.xy+rot*(p.xy-hinge.xy);
  lightingNormal.xy=rot*lightingNormal.xy;
  p.y+=t*(1.42+rnd)-t*t*24.8;
  p.z+=t*(hinge.z-15.)*(.374+rnd);
  p.x+=t*(rnd-.51)*2.58;
 }
"""
var gate_mats:Array=[]
var gate_nodes:Array=[]
var fx_phase:=0.
var fx_active:=false
var _sync_once:=false
var _last_gate:=-1
var _variants:Dictionary={}
func bind(scene):
 host=scene
 for i in host.data.meshes.size():
  var info=host.data.meshes[i]
  if info.geo not in ["g2","g3"]:continue
  var image:=load(data_dir+"/pivot_"+str(info.geo)+".res") as Image
  var source:=load(data_dir+"/mesh/"+str(info.geo)+".res") as ArrayMesh
  if image==null or image.get_width()!=source.surface_get_array_len(0):
   push_error("014 gate: pivot order/size mismatch")
   continue
  var pivots:=ImageTexture.create_from_image(image)
  var group=host.mesh_nodes[i]
  gate_nodes.append(group)
  for mi in group.get_children():
   if not mi is MeshInstance3D:continue
   # The mobile remesher welds equal vertices; neighboring shards must not
   # share the same pivot. Only the two gate draws require unmerged indices.
   mi.mesh=source
   var old:ShaderMaterial=mi.material_override
   var mat:=old.duplicate() as ShaderMaterial
   var code:String=old.shader.code
   var mark:="vec3 lightingNormal=CUSTOM2.xyz;"
   if code.count(mark)!=1:
    push_error("014 gate: unknown shader");continue
   if not _variants.has(old.shader):
    var sh:=Shader.new()
    sh.code=code.replace("void vertex()", "uniform sampler2D gate_hinges : filter_nearest, repeat_disable;\nuniform float gate_phase;\nvoid vertex()").replace(mark,mark+MOVE)
    _variants[old.shader]=sh
   mat.shader=_variants[old.shader]
   mat.set_shader_parameter("gate_hinges",pivots)
   mat.set_shader_parameter("gate_phase",0.)
   for arr in [host.scene_mats,host.thru_mats,host.sun_mats,host.refl_mats]:
    if old in arr:arr.append(mat);break
   gate_mats.append(mat)
   mi.material_override=mat
func _gate_frame(f:float):
 fx_phase=clampf(f,0.,1.)
 for m in gate_mats:m.set_shader_parameter("gate_phase",fx_phase)
 for node in gate_nodes:node.visible=fx_phase<1.
 host.shadow_dirty=true
func begin_stone_gate(events:Array):
 if fx_active or fx_phase>=1. or events.size()!=3:return
 if int(events[1][0])!=3 or int(events[1][1])!=7748 or int(events[0][0])!=2 or int(events[2][0])!=4:return
 fx_active=true
 _gate_frame(0.)
func apply_event_pics(pics:Dictionary,init:=false)->void:
 if not pics.has(3) and not pics.has("3"):return
 var now:=int(pics.get(3,pics.get("3",-1)))
 if now==3902:
  if _sync_once and _last_gate==3874 and fx_phase<1. and not init:fx_active=true
  if not fx_active:_gate_frame(1.)
 elif now==3874 and _last_gate==3902:
  fx_active=false
  _gate_frame(0.)
 if fx_active or fx_phase>=1.0:
  for node in gate_nodes:node.visible=fx_phase<1.
 if not init:_sync_once=true
 _last_gate=now
func tick(dt:float)->void:
 if fx_active:
  _gate_frame(fx_phase+dt/DURATION)
  if fx_phase>=1.:fx_active=false
  host.sun_vp.render_target_update_mode=SubViewport.UPDATE_ONCE
