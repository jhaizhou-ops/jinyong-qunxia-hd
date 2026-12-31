extends "res://world_dragon/objects.gd"

const SABER_MODEL:="res://world/actors/npc_c011-redsaber.glb"
var _spring_frame:=-1
var _spring_rects:=PackedVector4Array()

func v2_actor_paths(npc_cfg) -> Array:
 var paths:=super.v2_actor_paths(npc_cfg)
 if v2_active:
  var path:=actor_path(SABER_MODEL)
  if path not in paths:paths.append(path)
 return paths

func _build_actors() -> void:
 super._build_actors()
 # 建筑层 3522 与其余三人一样由 41 清格，不能常驻或重复占用 D 事件。
 var fourth={"models":{"blade":SABER_MODEL},"placements":[{"key":"002-valley-saber","ev":-1,"gx":27,"gz":27,"name":"陸天抒","height":2.21,"yaw":5.11,"hide_pics":[3522],"model":"blade"}]}
 fixed_nodes.merge(preload("res://world/npc_placer.gd").place(self,fourth,main_vp.get_node("Actors")))
 for p in _cast.placements:
  if int(p.ev)==3:p.name="血刀老祖"
func apply_event_pics(pics:Dictionary,init:=false)->void:
 super.apply_event_pics(pics,init)
 var app=get_parent()
 # Standalone views have no save host. The exported meshes both start
 # visible, so use the initial event action to choose exactly one surface.
 var stained:=false
 if app and app.get("core") and app.core.save:
  stained=app.core.save.ddata(2,6,2)==47
 elif v2_active:
  for event in data.db.events:
   if int(event.id)==6:
    stained=int(event.action)==47
    break
 else:return
 geo_nodes["ink"].visible=stained
 geo_nodes["spring"].visible=not stained
 _update_spring()
 geo_nodes["sabre"].visible=npc_ev.has("002-3") and npc_ev["002-3"].node.visible
 shadow_dirty=true
 sun_vp.render_target_update_mode=SubViewport.UPDATE_ONCE

func advance(dt:float) -> void:
 super.advance(dt)
 _update_spring()

# Reuse the two existing surface materials. Keep the UV window private to
# this instance so no other view inherits its current spring animation.
func _update_spring() -> void:
 if not v2_active or not geo_nodes.has("spring") or not geo_nodes.spring.visible:return
 var frame:=int(float(S.time)*16.)%64
 if frame==_spring_frame:return
 if _spring_rects.is_empty():
  _spring_rects=scene_mats[0].get_shader_parameter("windowUV").duplicate()
 _spring_frame=frame
 _spring_rects[213]=Vector4(.5+(frame%8)*.0625,.5+floorf(frame/8.)*.0625,.0625,.0625)
 scene_mats[0].set_shader_parameter("windowUV",_spring_rects)
 thru_mats[0].set_shader_parameter("windowUV",_spring_rects)
