extends "res://world_dragon/objects.gd"
func _build_actors() -> void:
 super._build_actors()
 var staged:Dictionary=JSON.parse_string('{"models":{},"placements":[]}')
 if _cast.is_empty():_cast={"models":{},"placements":[]}
 _cast.models.merge(staged.models)
 for r in staged.placements:
  var covered=false
  for existing in _cast.placements:
   if int(existing.ev)==int(r.ev) and _is_present(int(r.hide_pics[0]),existing.hide_pics):covered=true
  if not covered:_cast.placements.append(r)
 for p in _cast.placements:
  if int(p.ev) >= 1 and int(p.ev) <= 4:
   p.yaw = 4.71239+atan2(41.-float(p.gx),35.-float(p.gz))

## 无量山洞口（玩家 12-21 反馈「缺个入口」）：原版这格崖壁是空的，崖上露出一道黑缝通无量山洞；HD 崖壁是整面石头，洞口丢了。
## 崖壁网格在资源包里，这里在 App 端往崖面贴一道画上去的深缝（噪声边缘、由外向里渐暗），不用重下资源包
const CAVE_SHADER := "shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
float h(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float n(vec2 p){vec2 i=floor(p),f=fract(p);f=f*f*(3.-2.*f);return mix(mix(h(i),h(i+vec2(1,0)),f.x),mix(h(i+vec2(0,1)),h(i+vec2(1,1)),f.x),f.y);}
float fb(vec2 p){return .55*n(p)+.3*n(p*2.3)+.15*n(p*5.1);}
void fragment(){
 vec2 p=vec2((UV.x-.5)*1.8,(1.-UV.y)*3.-.6);
 float r=(fb(vec2(p.y*3.,1.7))-.5)*.16+(fb(p*6.)-.5)*.07;
 float a=length(vec2(p.x/.62,(max(p.y-.95,0.))/1.05))-1.;
 float s=a*.62-r;
 float core=1.-smoothstep(-.015,.015,s);
 float lip=(1.-smoothstep(0.,.13,s))*(1.-core);
 float deep=smoothstep(0.,.35,-s);
 ALBEDO=mix(vec3(.075,.065,.055),vec3(.01,.009,.008),deep);
 if(core<.5)ALBEDO=vec3(.06,.05,.045);
 ALPHA=max(core,lip*.55);
}"

## 洞口贴着崖面走：在崖前按网格往崖里打水平射线，落点就是崖面（崖脚处落点正好是山与地的接缝），
## 洞的底边伸到地下，由地面深度挡掉，于是洞底沿着真实的崖脚接缝收口，不会盖住崖前那一溜草地
const CAVE_Z := Vector2(35.2, 37.0)
const CAVE_Y := Vector2(-0.6, 2.4)

func _ready() -> void:
 super._ready()
 var land = load(data_dir + "/mesh/land.res")
 if not land is Mesh:
  return
 var tris := PackedVector3Array()
 for si in land.get_surface_count():
  var part := RenderingServer.mesh_get_surface(land.get_rid(), si)
  var box: AABB = part.aabb   # 离洞口远的表面整块跳过
  if box.end.z < CAVE_Z.x - .3 or box.position.z > CAVE_Z.y + .3 or box.end.x < 11. or box.position.x > 16.: continue
  var v := MeshChunks.triangles(part)   # 真包里是压缩网格，surface_get_arrays 读不出来，洞口就没了（12-22 发现）
  for t in range(0, v.size(), 3):
   var a := v[t]
   var b := v[t + 1]
   var c := v[t + 2]
   if maxf(a.z, maxf(b.z, c.z)) < CAVE_Z.x - .3 or minf(a.z, minf(b.z, c.z)) > CAVE_Z.y + .3: continue
   if maxf(a.y, maxf(b.y, c.y)) < CAVE_Y.x - .3 or minf(a.y, minf(b.y, c.y)) > CAVE_Y.y + .3: continue
   if maxf(a.x, maxf(b.x, c.x)) < 11. or minf(a.x, minf(b.x, c.x)) > 16.: continue
   tris.append_array([a, b, c])
 const NZ := 28
 const NY := 40
 var pos := PackedVector3Array()
 var uv := PackedVector2Array()
 for j in NY + 1:
  for i in NZ + 1:
   var u := float(i) / NZ
   var w := float(j) / NY
   var z := lerpf(CAVE_Z.y, CAVE_Z.x, u)
   var y := lerpf(CAVE_Y.y, CAVE_Y.x, w)
   var best := 13.62
   var o := Vector3(17., y, z)
   for t in range(0, tris.size(), 3):
    var hit = Geometry3D.ray_intersects_triangle(o, Vector3.LEFT, tris[t], tris[t + 1], tris[t + 2])
    if hit != null and (best == 13.62 or hit.x > best): best = hit.x
   pos.append(Vector3(best + .03, y, z))
   uv.append(Vector2(u, w))
 var ind := PackedInt32Array()
 for j in NY:
  for i in NZ:
   var k := j * (NZ + 1) + i
   ind.append_array([k, k + 1, k + NZ + 1, k + 1, k + NZ + 2, k + NZ + 1])
 var arrs := []
 arrs.resize(Mesh.ARRAY_MAX)
 arrs[Mesh.ARRAY_VERTEX] = pos
 arrs[Mesh.ARRAY_TEX_UV] = uv
 arrs[Mesh.ARRAY_INDEX] = ind
 var mesh := ArrayMesh.new()
 mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrs)
 var mi := MeshInstance3D.new()
 mi.mesh = mesh
 var m := ShaderMaterial.new()
 m.shader = Shader.new()
 m.shader.code = CAVE_SHADER
 mi.material_override = m
 mi.layers = L_MAIN
 mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
 main_vp.add_child(mi)
