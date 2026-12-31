extends "res://world_dragon/dragon_scene.gd"
## Battle-only camera. Borrow the edition's asset plan and GPU programs, never
## instantiate the exploration controller, quest nodes or exploration actors.
var art_dir: String

func bind_assets(folder:String) -> bool:
	data_dir=folder
	art_dir=V2.art_for(folder)
	v2_active=V2.Surface.PROFILES.has(art_dir)
	return v2_active

func v2_texture_plan() -> Array:
	if art_dir.begins_with("res://world_dragon/"):
		return super.v2_texture_plan()
	return _original_textures(art_dir)

var color:SubViewport
var height=0.
var venue
func _ready():
	interactive=false
	_chunk_margin=.6   # 招式气浪推草木最多 0.4 米
	mirror_every=2   # 倒影镜头不动时隔帧重画（scene_view.gd mirror_tick）
	set_process_unhandled_input(false)
	render_size=Vector2i(1280,720)
	data=JSON.parse_string(FileAccess.get_file_as_string(data_dir+"/scene.json"))
	_configure()
	S.angle=PI*.25
	S.elev=PI/6.
	_compared=true
	if lite:
		render_size=Vector2i(1024,576)
	if tex.is_empty():_load_textures()
	_build_viewports()
	_build_scene_meshes()
	if venue and venue.tag=="d082" and venue.direct:
		preload("res://combat/places/cellblock.gd").new().mount(self)
	_build_post()
	_apply_uniforms()
	set_u("playerUV", Vector2(-8.,-8.))
	set_u("focus",(CAM_DIST-NEAR)/RANGE)
	set_u("player",Vector3(-100.,0.,-100.))
	set_u("patchUV",Vector4(0.,0.,1.,1.))
	for vp in [thru_vp,thru_d_vp,mask_vp,vis_vps[0]]:
		vp.render_target_update_mode=SubViewport.UPDATE_DISABLED
	sun_vp.render_target_update_mode=SubViewport.UPDATE_ONCE
	_log_viewports()
	update_camera()

func _build_post():
	super._build_post()
	var layer=get_child(-1)
	# The lens already returns a display-space viewport. Sampling it directly
	# avoids a second colour conversion and a redundant full-screen pass.
	color=lens_vp
	layer.visible=false
	layer.queue_free()

func follow(origin,pitch,clock):
	var pt=(Vector2(640.,360.)-origin)/maxf(.01,pitch)
	var eye=Vector2(pt.y+pt.x*.5,pt.y-pt.x*.5)
	if venue:
		eye=venue.project(eye)
		pitch/=venue.ratio
	var before=_camera_inputs
	S.x=eye.x
	S.z=eye.y
	S.y=height
	# SceneView widens 16:9 relative to its reference 16:10 view. Cancel
	# that factor here so one grid step projects to exactly one battle tile.
	S.span=1280./(sqrt(2.)*pitch*maxf(1.,float(render_size.x)/render_size.y/1.6))
	S.time=clock/60.
	set_u("tick",S.time)
	if venue and venue.rock:
		set_u("player",Vector3(eye.x,height,eye.y))
	update_camera()
	mirror_tick()
	# 镜头不动时背景只剩风吹草动，隔帧重画（人物、招式、数字是另一层，照旧每帧画）；镜头一动、气浪在推草木时每帧画
	rest(2)
	_rest_tick(stirred or not is_same(before,_camera_inputs))
	stirred=false

var stirred=false   # 气浪正在推草木（combat/field_life.gd 每帧置位）

# Scene ports put static story cards in material slot 31. Strip those only in
# this instance, and expose the fighting floor behind near walls. Original
# materials and shadow geometry stay available in the exploration scene.
# Only switch the layouts with obstructed legal movement cells. Other
# encounters sharing the same scenery retain their existing framing.
func _needs_reveal(war:int) -> bool:
	if not venue or not venue.direct:return false
	match venue.id:
		11:return venue.tag=="d011" or war==15
		33:return war==20
		26,43,51,82,83:return true
	return false

var unveil
var cut_box=Vector4.ZERO
func frame_fighters(battle):
	var lo=Vector2(64,64)
	var hi=Vector2.ZERO
	for i in battle.BRoleAmount:
		var a=battle.Brole[i]
		var c=Vector2(a.Y,a.X)
		if venue:c=venue.project(c)
		lo=lo.min(c)
		hi=hi.max(c)
	cut_box=Vector4(lo.x-2.3,lo.y-2.3,hi.x+.55,hi.y+.55)
	if venue and not venue.direct:cut_box=Vector4(-100.,-100.,-100.,-100.)
	if venue and venue.tag=="d082" and venue.direct:height=0.
	# The three surface passes share one immutable shader per pass. WAR wind
	# was restricted to outdoor surfaces, including the shared Dragon scenes.
	var profile:int=V2.Surface.PROFILES[art_dir]
	var family:int=V2.Surface.GEOMETRY.get(profile,profile)
	set_u("battleView",true)
	set_u("battleWindEnabled",family not in [5,46] and profile!=14)
	set_u("battleCenser",art_dir=="res://world/s011")
	set_u("battleSummit",art_dir=="res://world/s011" and venue!=null and venue.direct)
	set_u("battleVault",venue!=null and venue.rock)
	set_u("battleCellblock",venue!=null and venue.tag=="d082" and venue.direct)
	# Direct indoor sets and the Beggar forest need a moving reveal for the
	# whole fight. Do not shear walls against a rectangle fixed at deployment.
	if _needs_reveal(battle.CurrentBattle):
		cut_box=Vector4(-100.,-100.,-100.,-100.)
		unveil=preload("res://combat/places/unveil.gd").new()
		get_parent().add_child(unveil)
	set_u("battleBox",cut_box)
	for i in mesh_nodes:
		var name0=str(data.meshes[i].get("name","")).to_lower()
		if mesh_nodes[i] is Node3D and (name0.begins_with("beast-") or name0.begins_with("sprite-") or name0.begins_with("event-") or name0.begins_with("restore@") or name0.begins_with("contact-") or name0 in ["hufei","hero","hero0"]):
			mesh_nodes[i].hide()
	set_u("battleY",height)
	if unveil:unveil.prepare(self)

func actor_depth(actor,screen,step,important):
	# The foreground is now the layer that fades, not the fighter.
	if unveil:return
	var mat=actor.material_body
	var pixel_depth=1./(step*sqrt(2.)*cos(PI/6.))
	var distance=CAM_DIST-(2.*actor.position.y/step-S.x-S.z)*.612372436
	var aspect=screen/Vector2(render_size)
	mat.set_shader_parameter("use_world_depth",true)
	mat.set_shader_parameter("world_depth",aux_vp.get_texture())
	mat.set_shader_parameter("world_window",aspect/maxf(aspect.x,aspect.y))
	mat.set_shader_parameter("foot_depth",(distance-NEAR)/RANGE)
	mat.set_shader_parameter("rise_depth",pixel_depth*.5/RANGE)
	mat.set_shader_parameter("cut_strength",.52 if important else .87)
