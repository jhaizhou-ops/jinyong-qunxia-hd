extends Node
## 场景表现层：照搬场景线网页版（three.js）的多遍渲染，着色器由 pipeline/scene-port/glsl2godot.py 逐句翻译。
## 各遍（全部 SubViewport，开 use_hdr_2d：着色器直接写显示值，不经线性↔sRGB 转换）：
##   太阳阴影深度 SunVP（场景替身 + 人物替身，r+g 打包线性深度）
##   主画面 MainVP（2× MSAA）
##   辅助缓冲 AuxVP（主相机同机位：r+g 线性深度，b 透明通道标记，人物 0.4）
##   主画面 mip 链 7 级（盒式缩小，供景深/泛光用 textureLod）
##   光幕 AirVP（1/4 分辨率，沿视线积分太阳可见度）
##   后处理 lens：根视口全屏 canvas 着色器
##   切透：切透层 + 遮挡值（visibility，4×4 HDR 缓冲上做时间平滑）

@export var data_dir := "res://world/s059"
@export var render_size := Vector2i(1600, 1000)
## 手机精简档（同网页 lite）：渲染高 720、阴影图 1536、光幕 1/6、LITE 着色器（阴影柔化 4 采样、光幕 6 步、镜头 4 采样、无表面凹凸）、限 60 帧。LITE=1 环境变量可在电脑上试
var lite := OS.has_feature("mobile") or OS.get_environment("LITE") != ""
## 读哪套资源（与上面的画质档分开）：手机精简档，或导出包带特性标签 lite_assets 时，贴图、网格、人物都读手机版。
## jhz 2026-12-17 定：所有平台共用手机版资源（电脑版也是），电脑版只缩包体、不降画质档。编辑器里开发照旧读原件
var lite_assets := lite or OS.has_feature("lite_assets") or OS.has_feature("kys_app")  # 分离发布的 App 只配资源包里的移动版素材
@export var fit_window := true   # 渲染尺寸按窗口宽高比（高 1000 不变），手机宽屏不拉伸；镜头保持网页的竖向范围，横向多看一些
@export var json_path := ""   # 比对用：换一份清单（同一场景的另一机位导出）

const COMMON := "res://world/common/"
const L_MAIN := 1
const L_AUX := 2
const L_SUN := 4
const L_THRU := 8        # 切透层颜色（cutaway=true 的主画面材质）
const L_THRU_D := 16     # 切透层深度
const L_MASK := 32       # 主角剪影
const L_REFL := 64       # 水面倒影（镜像相机，reflectPass=true）
const CARD_K := 144.0 * 1.4142135623730951
const NEAR := 0.2
var RANGE := 170.0      # 主相机深度范围；与相机、太阳离焦点的距离一起取自 view.json（旧版竹舍 070：112/55/54）
var CAM_DIST := 82.0
var SUN_DIST := 72.0
const INT_UNIFORMS := ["mode"]

var data: Dictionary
var tex := {}
var world := World3D.new()
var main_vp: SubViewport
var aux_vp: SubViewport
var sun_vp: SubViewport
var air_vp: SubViewport
var mip_vps: Array[SubViewport] = []
var cam_main: Camera3D
var cam_aux: Camera3D
var cam_sun: Camera3D
var scene_mats := []   # 主相机机位的材质（主、辅）
var sun_mats := []     # 太阳机位的材质（阴影替身）
var post_mats := []    # 后处理 canvas 材质
var thru_mats := []    # 切透层材质（cutaway 恒为真）
var thru_vp: SubViewport
var thru_d_vp: SubViewport
var mask_vp: SubViewport
var vis_vps: Array[SubViewport] = []
var vis_mats: Array[ShaderMaterial] = []
var vis_cur := 0
var cam_thru: Camera3D
var cam_thru_d: Camera3D
var cam_mask: Camera3D
var refl_vp: SubViewport
var cam_refl: Camera3D
var refl_mats := []
var _water_nodes: Array[MeshInstance3D] = []
var _mirror_idle := false
var mirror_every := 1   # 镜头不动时倒影每几帧重画一次（1 = 每帧，探索场景；战场 combat/landmark.gd 设 2，由它每帧调 mirror_tick）
var _mirror_dirty := false
var _mirror_key := []
var _mirror_wait := 0
var custom_mats := []   # [材质, 导出序号]
var lens_mat: ShaderMaterial
var lens_vp: SubViewport
var air_mat: ShaderMaterial
var hero: Node3D
var h3: Hero3D
var walker: Walker
var view := {}
var npc_nodes := {}   # 场景人物：模型节点、离场时补回的占位网格
var npcs := {}
var _cast: Dictionary = {}
var npc_ev := {}   # 清单条目键 → {node, hide_pics, name, ev}（场景人物清单）
var S := {}
var _compared := false
var geo_nodes := {}
var mesh_nodes := {}   # 导出序号 → 节点（普通网格：父节点；实例网格：MultiMesh）
var rec_data := {}


# Scope is fixed before a borrowed art directory can replace data_dir.
# Combat uses its own _ready(), so retains the original scene shader contract.
const V2 = preload("res://v2/library.gd")
const SceneHealth = preload("res://v2/scene_health.gd")
var missing_geometry := false
var v2_active := false
var v2_staged := false
var v2_held := {}
var v2_phase := 0
var surface_compat := false
var _color_materials: Array[ShaderMaterial] = []
var _color_bind_failed := false
var _built_size := Vector2i.ZERO
const CARD_VISIBILITY_PROGRAMS := ["res://v2/programs/visibility_g0.gdshader", "res://v2/programs/visibility_lite_g0.gdshader"]
var _trim_actor_uniforms := OS.get_environment("V2_FRAME_BASE") != "1"
var _cull_event_meshes := OS.get_environment("V2_CULL_BASE") != "1"

func _configure() -> void:
	if v2_active:V2.configure(data_dir,data.uniforms)
	S = data.S.duplicate()
	if FileAccess.file_exists(data_dir + "/view.json"):
		view = JSON.parse_string(FileAccess.get_file_as_string(data_dir + "/view.json"))
		RANGE = float(view.get("camRange", 170.0))
		CAM_DIST = float(view.get("camDist", 82.0))
		SUN_DIST = float(view.get("sun", {}).get("dist", 72.0))
	if lite:
		data.uniforms["shadowRes"] = 1536

# Work only on an isolated instance. Actor visibility, entrance state, event
# bindings, camera and recorded motion all stay on the real scene entry path.
func v2_prepare_part(size:Vector2i, window:Vector2) -> void:
	match v2_phase:
		0:
			_configure()
			render_size=fit_size(size,window)
			_built_size=render_size
			_build_viewports()
		1: _build_scene_meshes()
		2: _build_actors()
		3: _build_post()
		_: return
	v2_phase+=1

func _ready() -> void:
	v2_active = V2.enabled(data_dir)
	if lite:Engine.max_fps=60
	var window:=get_viewport().get_visible_rect().size
	var desired:=render_size
	if not v2_staged:
		data = JSON.parse_string(FileAccess.get_file_as_string(json_path if json_path != "" else data_dir + "/scene.json"))
		_configure()
		render_size=fit_size(render_size,window)
		_load_textures()
		_build_viewports()
		_build_scene_meshes()
		_build_actors()
		_build_post()
	else:
		if v2_phase>0:render_size=_built_size
		while v2_phase<4:v2_prepare_part(desired,window)
	_log_viewports()
	# Bind the active edition once. A late save may have removed a default
	# actor, so never reapply the exported actor set over a live snapshot.
	var initial_pics:={}
	var live:=false
	if v2_staged:call_deferred("set","v2_held",{})
	var owner_game=get_parent()
	if v2_active and not _cast.is_empty() and owner_game and owner_game.has_method("_event_pictures") and owner_game.core:
		var site:int=owner_game.core.save.CurScene
		if site>=0 and data_dir.get_file()=="s%03d"%site:
			initial_pics=owner_game._event_pictures(site)
			live=true
			_place_cast(initial_pics)
	_apply_uniforms()
	# Only exploration views reach this _ready(). The startup warm-up
	# still draws the mask pipeline even when it borrows the 052 layout.
	if v2_active and not DEBUG_LOG and OS.get_environment("V2_MASK_BASE") != "1":
		var visibility := vis_mats[0]
		if visibility.shader.resource_path in CARD_VISIBILITY_PROGRAMS:
			# Bit 0 samples the original card (skin), bit 1 the live heroMask.
			# Leave unknown layouts and all other history/depth passes alone.
			var flags: PackedInt32Array = visibility.get_shader_parameter("_gb")
			if not flags.is_empty() and flags[0] == 1:
				mask_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
	if v2_staged and render_size!=fit_size(desired,window):relayout(desired)
	if data.has("db") and data.db.has("walk"):
		walker = Walker.new(data.db.walk, data.db.entry)
		if hero:
			walker.hero.x = hero.position.x
			walker.hero.z = hero.position.z
		_cam_targets()
	_rec_setup()
	# 人物在场的初值：地图里各事件的初始贴图（接内核后由内核的事件贴图接管）
	if live:
		apply_event_pics(initial_pics,true)
	elif data.has("db") and data.db.has("events"):
		for e in data.db.events:
			initial_pics[int(e.id)] = int(e.get("pic", -1))
		apply_event_pics(initial_pics,true)
	update_camera()

# ———————————————— 资源 ————————————————
func v2_texture_plan() -> Array:
	return _original_textures(data_dir)

func _original_textures(folder:String) -> Array:
	# 载入提速（work/perf 2026-12-17）：路径先收齐，后台线程并行读，缺的 mipmap 并行补，再按原顺序建贴图；结果与逐张读相同
	var plan := []
	for t in data.tex:
		if t.get("rt", false):
			continue
		# 去重后的贴图在 world/texstore/<哈希>.res（dedupe_tex.py）
		var path: String = "res://world/texstore/%s.res" % t.store if t.has("store") else folder + "/tex/%s.res" % t.id
		# 手机精简档：读手机贴图库（减半 + ASTC 4×4，tools/mobile_tex.gd 生成；2026-12-17 jhz 定）
		# 只换带 mipmap 的（颜色贴图）；网页不做 mipmap 的多是逐像素读的数据贴图，减半会读错，留原图
		if lite_assets and t.mips and t.has("store") and ResourceLoader.exists("res://world/texstore_mobile/%s.res" % t.store):
			path = "res://world/texstore_mobile/%s.res" % t.store
		if v2_active:
			path=V2.texture_path(data_dir, data.uniforms, t.id, path, lite_assets)
			if path.is_empty(): continue
		plan.append([t, path])
	if v2_active:V2.append_atlas(plan,data_dir,lite_assets)
	return plan

func _load_textures() -> void:
	_load_plan(v2_texture_plan())

func _load_plan(plan:Array) -> void:
	# A debug entry or a missed prediction must not decompress the very
	# same full-resolution atlas which Stream already has available raw.
	if v2_active and not lite_assets:
		for item in plan:item[1]=V2.streamed_image(item[1],false)
	var direct:=v2_active and DisplayServer.get_name()!="headless"
	var imgs := preload("res://v2/batch.gd").images(plan) if direct else load_all(plan.map(func(e): return e[1]))
	var todo := []
	for e in plan:
		var img: Image = imgs[e[1]]
		if img == null or img.is_empty():
			SceneHealth.report(data_dir,"image_missing",e[1])
			# Keep the rest of the texture plan intact. Missing samplers use
			# their shader defaults rather than aborting all subsequent uploads.
			continue
		if e[0].mips and not img.has_mipmaps() and not img.is_compressed() and not todo.has(img):
			todo.append(img)
	mip_all(todo)
	for e in plan:
		var img: Image = imgs[e[1]]
		if img == null or img.is_empty():continue
		var uploaded := ImageTexture.create_from_image(img)
		if uploaded == null:
			SceneHealth.report(data_dir,"image_upload_failed",e[1])
			continue
		tex[e[0].id] = uploaded
	var black := Image.create(1, 1, false, Image.FORMAT_RGBA8)
	tex["_black"] = ImageTexture.create_from_image(black)

## 一批资源并行读（ResourceLoader 后台线程）：已在缓存的直接取；后台读失败的退回同步 load。返回 路径 → 资源
## threaded=false：逐个同步读。网格、人物模型会在读的过程中建渲染资源，后台线程建会有竞争（实测小村 070 截图时有时无地差一块 4 像素；
## 无头回放下亦曾撞上），只让纯数据的贴图图片走后台
static func load_all(paths: Array, threaded := true) -> Dictionary:
	var out := {}
	var wait := []
	var serial := DisplayServer.get_name() == "headless" or not threaded
	for p in paths:
		if out.has(p) or wait.has(p):
			continue
		if serial or ResourceLoader.has_cached(p) or ResourceLoader.load_threaded_request(p, "", true) != OK:
			out[p] = load(p)
		else:
			wait.append(p)
	for p in wait:
		var r = ResourceLoader.load_threaded_get(p)
		out[p] = r if r != null else load(p)
	return out

## 一批图并行补 mipmap（各图互不相干，与逐张 generate_mipmaps 结果相同）
static func mip_all(imgs: Array) -> void:
	if imgs.size() == 1:
		imgs[0].generate_mipmaps()
	elif imgs.size() > 1:
		WorkerThreadPool.wait_for_group_task_completion(WorkerThreadPool.add_group_task(func(i): imgs[i].generate_mipmaps(), imgs.size(), -1, true, "scene mipmaps"))

## 离屏预热（work/perf 2026-12-18）：把一个场景按同一套材质、同样的画面格式与抗锯齿离屏画两帧，让图形驱动编好它的渲染管线后丢掉。
## 首次运行时系统还没有这些管线的缓存，场景第一帧会冻住数秒（M5 Max 全冷：第一个场景 3.9–4.8 秒，之后每个新场景 1.3–2.3 秒）。
## 只在本来就黑屏的时刻调用（play/game.gd 的 _warm_first_run）；输出画面不上屏（后处理那层 CanvasLayer 隐藏），对正式画面零影响
static func warm(host: Node, scene_path: String) -> void:
	if not ResourceLoader.exists(scene_path):
		return
	var v = (load(scene_path) as PackedScene).instantiate()
	v.render_size = Vector2i(64, 40)
	v.fit_window = false
	v.interactive = false
	host.add_child(v)
	for c in v.get_children():
		if c is CanvasLayer:
			c.visible = false
	await RenderingServer.frame_post_draw
	await RenderingServer.frame_post_draw
	v.queue_free()

## 渲染尺寸规则（进场景与转屏共用，work/perf 2026-12-18）：手机精简档横屏高 720、竖屏宽 720（短边 720），另一边按窗口宽高比；电脑档高取 base 的高，宽按窗口宽高比
func fit_size(base: Vector2i, ws: Vector2) -> Vector2i:
	var r := base
	if lite:
		var edge := 576 if _budget_tier == 2 else 720
		r = Vector2i(roundi(edge * 1.6), edge)
		if fit_window and ws.x > 0 and ws.y > ws.x:   # 竖屏：短边 720（宽 720、高按比例；负责人 2026-12-18 定），像素量与横屏的「高 720」相当
			return Vector2i(edge, roundi(edge * ws.y / ws.x))
	if fit_window and ws.y > 0:
		r = Vector2i(roundi(r.y * ws.x / ws.y), r.y)
	return r

# All lens programs sample a capsule of radius 1.22 with two 0.61 end
# extensions. Crop the two reveal targets around it at native pixel scale.
# Quantise in powers of two; only grow on zoom-in, never reallocate per tick.
func _reveal_size() -> Vector2i:
	var side := ceili(render_size.x * 3.8 / 8.5 / 16.0) * 16
	if not v2_active:return Vector2i(side,side)
	var span := float(S.span) * maxf(1.,float(render_size.x)/render_size.y/1.6)
	var scale_ := float(render_size.x)/maxf(8.5,span)
	var w := mini(side, maxi(32,nearest_po2(ceili(2.5*scale_)+4)))
	var h := mini(side, maxi(32,nearest_po2(ceili(3.8*scale_)+4)))
	return Vector2i(w,h)

## 窗口尺寸变了（手机转屏、电脑拉窗口）：按同一规则重算渲染尺寸，随它建的视口全部改尺寸（主画面、深度、mip 链、光幕、切透块、镜头），
## 结果与在新窗口尺寸下直接进场景相同。原来由 play/inn/stage.gd 的 resize() 逐个改：手机档转屏后渲染尺寸按电脑规则（不再是高 720）、
## 光幕按 1/4 不按 1/6、镜头视口与切透块没跟着改
func relayout(base: Vector2i) -> void:
	_reset_reveal_history()
	render_size = fit_size(base, get_viewport().get_visible_rect().size)
	main_vp.size = render_size
	aux_vp.size = render_size
	var s := render_size
	for m in mip_vps:
		s = Vector2i(maxi(1, s.x / 2), maxi(1, s.y / 2))
		m.size = s
		m.get_child(0).size = Vector2(s)
	var af := 6.0 if lite else 4.0
	air_vp.size = Vector2i(ceili(render_size.x / af), ceili(render_size.y / af))
	air_vp.get_child(0).size = Vector2(air_vp.size)
	air_mat.set_shader_parameter("_vh", float(air_vp.size.y))
	var patch := _reveal_size()
	thru_vp.size = patch
	thru_d_vp.size = patch
	lens_vp.size = render_size
	lens_vp.get_child(0).size = Vector2(render_size)
	lens_mat.set_shader_parameter("_vh", float(render_size.y))
	update_camera()

## GPU 挂起诊断（12-20 iPad mini 7）：自编 iOS 引擎在 Metal 命令缓冲失败时打出「VP <编号>」，这行把编号对到通道名
func _log_viewports() -> void:
	var parts := PackedStringArray(["root=%d" % get_tree().root.get_viewport_rid().get_id()])
	for k in ["main_vp", "aux_vp", "sun_vp", "air_vp", "thru_vp", "thru_d_vp", "mask_vp", "refl_vp", "lens_vp", "mip_vps", "vis_vps"]:
		var v = get(k)
		for one in (v if v is Array else [v]):
			if one is SubViewport:
				parts.append("%s=%d" % [k, (one as SubViewport).get_viewport_rid().get_id()])
	print("VPMAP ", data_dir, " ", " ".join(parts))

func _vp(size: Vector2i, own_world := false) -> SubViewport:
	var v := SubViewport.new()
	v.size = size
	v.use_hdr_2d = true
	v.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	v.positional_shadow_atlas_size = 0
	if not own_world:
		v.world_3d = world
	add_child(v)
	return v

func _cam(vp: SubViewport, mask: int, clear: Color) -> Camera3D:
	var c := Camera3D.new()
	c.projection = Camera3D.PROJECTION_ORTHOGONAL
	c.keep_aspect = Camera3D.KEEP_WIDTH
	c.cull_mask = mask
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = clear
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	c.environment = env
	vp.add_child(c)
	c.current = true
	return c

func _build_viewports() -> void:
	var res: int = int(data.uniforms.shadowRes)
	sun_vp = _vp(Vector2i(res, res))
	main_vp = _vp(render_size)
	main_vp.msaa_3d = Viewport.MSAA_DISABLED if OS.get_environment("NOMSAA") != "" else (Viewport.MSAA_2X if lite else Viewport.MSAA_4X)   # 手机精简档 2×（Mobile 渲染器关 MSAA 时大着色器 discard 失效，不能全关；苹果 GPU 片上解析，2× 便宜）。网页请求 2× 实得 2×，但 Godot 的 2× 边缘解析与 ANGLE 不同；4× 在 10 景上全部更接近网页（2026-12-17 实测）。NOMSAA：对照实验用
	if OS.get_environment("MSAA") != "": main_vp.msaa_3d = [Viewport.MSAA_DISABLED, Viewport.MSAA_2X, Viewport.MSAA_4X, Viewport.MSAA_8X][int(OS.get_environment("MSAA"))]   # 对照实验：0 关 1=2× 2=4× 3=8×
	if OS.get_environment("ANISO") != "":   # 对照实验：各向异性等级（0 关、1=2×、2=4×、3=8×、4=16×）
		for vp in [main_vp, aux_vp, thru_vp, refl_vp]:
			if vp: vp.anisotropic_filtering_level = int(OS.get_environment("ANISO"))
	aux_vp = _vp(render_size)
	cam_sun = _cam(sun_vp, L_SUN, Color(1, 0, 0))
	# 清屏色按场景（网页 setClearColor，three 存的是线性值 → 这里作显示值写入，环境背景色按 sRGB 输入）
	var cc: Array = data.get("clear") if data.get("clear") != null else []
	var clear_col := Color(cc[0], cc[1], cc[2]).linear_to_srgb() if cc.size() >= 3 else Color8(0x28, 0x39, 0x26).linear_to_srgb()
	cam_main = _cam(main_vp, L_MAIN, clear_col)
	cam_aux = _cam(aux_vp, L_AUX, Color(1, 0, 1))
	# 主画面 mip 链（GL 取整：每级 floor(上一级/2)）
	var s := render_size
	var src: Texture2D = main_vp.get_texture()
	for i in 7:
		s = Vector2i(maxi(1, s.x / 2), maxi(1, s.y / 2))
		var v := _vp(s, true)
		var r := ColorRect.new()
		r.size = Vector2(s)
		var m := ShaderMaterial.new()
		m.shader = V2.program(COMMON + "downsample.gdshader") if v2_active else load(COMMON + "downsample.gdshader")
		m.set_shader_parameter("src", src)
		r.material = m
		v.add_child(r)
		mip_vps.append(v)
		src = v.get_texture()
	var af := 6.0 if lite else 4.0   # 网页 lite 光幕 1/6
	air_vp = _vp(Vector2i(ceili(render_size.x / af), ceili(render_size.y / af)), true)
	# 切透：主角周围一块，同机位、只画「脚以上且在主角与镜头之间」之外的部分
	var patch := _reveal_size()
	thru_vp = _vp(patch)
	# 坑：Mobile 渲染器不开 MSAA 时，大着色器（主画面变体）里的 discard 不生效（片元被丢但深度照写，露出黑块）；开 2× MSAA 正常
	thru_vp.msaa_3d = Viewport.MSAA_2X
	thru_d_vp = _vp(patch)
	cam_thru = _cam(thru_vp, L_THRU, clear_col)
	cam_thru_d = _cam(thru_d_vp, L_THRU_D, Color(1, 0, 1))
	mask_vp = _vp(Vector2i(128, 192))
	mask_vp.transparent_bg = true
	cam_mask = _cam(mask_vp, L_MASK, Color(0, 0, 0, 0))
	cam_mask.environment.background_mode = Environment.BG_CLEAR_COLOR
	cam_mask.keep_aspect = Camera3D.KEEP_HEIGHT
	if view.has("water"):
		refl_vp = _vp(Vector2i(1024, 640))
		refl_vp.msaa_3d = Viewport.MSAA_2X   # 同切透块：避开不开 MSAA 时大着色器 discard 失效
		refl_vp.transparent_bg = true   # 水面着色器用透明通道区分「有倒影 / 天空」
		cam_refl = _cam(refl_vp, L_REFL, Color(0, 0, 0, 0))
		cam_refl.environment.background_mode = Environment.BG_CLEAR_COLOR
	# 首帧清为透明黑，后续用 blend_mix 保留历史。不能靠高不透明度覆盖未初始化的 HDR 值。
	# 4×4 全填同值：Godot 的 1×1 视口实际按更大尺寸分配，取中心会和空像素双线性混成 1/4
	var vv := _vp(Vector2i(4, 4), true)
	vv.transparent_bg = true
	vv.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE
	var vr := ColorRect.new()
	vr.size = Vector2(4, 4)
	var vm := _mat("visibility", post_mats)
	vm.set_shader_parameter("_vh", 1.0)
	vr.material = vm
	vv.add_child(vr)
	vis_vps.append(vv)
	vis_mats.append(vm)

func _reset_reveal_history() -> void:
	for vp in vis_vps:
		# Leave paused battle/transition viewports paused until their owner resumes them.
		vp.render_target_clear_mode = SubViewport.CLEAR_MODE_ONCE

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_RESUMED:
		_reset_reveal_history()

static func _ua(m: ShaderMaterial, name: String) -> String:
	return m.get_meta("ua").get(name, name) if m.has_meta("ua") else name

func _mat(shader: String, list: Array) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	if v2_active:
		var is_surface := shader == "surface_main"
		if is_surface:
			_color_materials.append(m)
		var ok := V2.Surface.apply_safe(m, V2.art_for(data_dir), lite) if is_surface and surface_compat else V2.bind(m, shader, data_dir, lite)
		if is_surface and not ok and not surface_compat:
			_color_bind_failed = true
			ok = V2.Surface.apply_safe(m, V2.art_for(data_dir), lite)
		if ok:
			list.append(m)
			return m
	var own := data_dir + "/shaders/" + shader + ".gdshader"
	if lite and ResourceLoader.exists(data_dir + "/shaders/" + shader + "_lite.gdshader"):
		own = data_dir + "/shaders/" + shader + "_lite.gdshader"
	m.shader = load(own if ResourceLoader.exists(own) else COMMON + shader + ".gdshader")
	list.append(m)
	return m


# Keep the meshes, events, actors and all depth passes live during a switch.
func set_surface_compat(enabled: bool) -> bool:
	if not v2_active or _color_materials.is_empty():
		return false
	if enabled == surface_compat and not _color_bind_failed:
		return true
	var source := V2.art_for(data_dir)
	for mat in _color_materials:
		var ok := V2.Surface.apply_safe(mat, source, lite) if enabled else V2.Surface.apply(mat, "surface_main", source, lite)
		if not ok:
			return false
	surface_compat = enabled
	_color_bind_failed = false
	_u_n = -1
	_reset_reveal_history()
	_apply_uniforms()
	update_camera()
	return true

func _xf(e: Array) -> Transform3D:
	return Transform3D(Basis(Vector3(e[0], e[1], e[2]), Vector3(e[4], e[5], e[6]), Vector3(e[8], e[9], e[10])), Vector3(e[12], e[13], e[14]))

func _instance(mesh: Mesh, xf: Transform3D, mat: Material, layer: int, parent: Node, event_prop := false) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.layers = layer
	mi.transform = xf
	# Keep room for rotating cards and wind. Godot applies the parent and
	# instance transforms before testing each camera, including moving lids.
	var prop := event_prop or (v2_active and String(parent.name).begins_with("prop") and data_dir.begins_with("res://world_dragon/"))
	mi.extra_cull_margin = 4.0 if prop else 16384.0
	# Only the surface normals and colour of these water sheets animate.
	# Keep their real bounds in the main, depth and both cutaway cameras.
	if v2_active and mat is ShaderMaterial and mat.shader and mat.shader.resource_path in WATER_PROGRAMS:
		mi.extra_cull_margin = .1
	parent.add_child(mi)
	return mi

const WATER_PROGRAMS := ["res://v2/programs/custom_g0.gdshader", "res://v2/programs/custom_lite_g0.gdshader"]

const MeshChunks = preload("res://world/mesh_chunks.gd")
static var CHUNK_AB: bool = OS.get_environment("CHUNK_AB") != ""
var _chunk_jobs := []
## 切块条件：NOCHUNK=1 全关（改前对照）。不切：14 号景大门碎块（gateway_move）与 44 号景飞鸟（绕飞弧线），位移超出逐顶点上限的算法；
## 战斗（combat/landmark.gd）的冲击波会推顶点（battle_position），块按 _chunk_margin 多留余量；光明顶香炉整件缩位（battleCenser），11 号景战场不切；剧情道具（箱盖、推拉门）与录制动画的网格按子节点序号改变换，换实例会错位
var _chunk_margin := MeshChunks.MARGIN
func _chunk_ok(mi_: int, event_prop: bool) -> bool:
	if not v2_active or event_prop or OS.get_environment("NOCHUNK") != "":
		return false
	var kind := (get_script() as Script).resource_path
	if data_dir.ends_with("/s014") or data_dir.ends_with("/s044") or (kind.ends_with("landmark.gd") and data_dir.ends_with("/s011")) or kind.ends_with("warm/stage.gd"):   # 预热台只编管线、随即销毁，不切
		return false
	return not (data.get("rec", {}) as Dictionary).get("tracks", {}).has(str(mi_))

func _queue_chunks(mesh: Mesh, node: Node3D, made: Array, event_prop: bool) -> void:
	# 任务等进了场景树再开（_poll_chunks）：流式预备、就近预热搭的场景可能从不进树，开了没人收，块会攥到退出（渲染服务器已关）
	_chunk_jobs.append({"mesh": mesh, "node": node, "made": made, "event_prop": event_prop, "parts": [], "task": -1})

## 每帧看后台切块：切好的把整网格实例原地换成块（同材质、同层、同变换、同显隐）。块与整网格画面逐像素相同（报告第 13 节），替换当帧无可见变化
func _poll_chunks() -> void:
	var i := 0
	while i < _chunk_jobs.size():
		var job: Dictionary = _chunk_jobs[i]
		if job.task < 0 and _shared_parts(job):   # 战场用的就是脚下这个场景：场景切好的块直接拿来，不再切一遍
			_chunk_jobs.remove_at(i)
			_swap_chunks(job)
			continue
		if job.task < 0:
			# 表面数据在主线程读（RenderingServer.mesh_get_surface 要同步主线程；放进后台任务时，主线程在 _exit_tree 里等任务就互等卡死，12-20 多表面网格必现）
			var surfaces := MeshChunks.read(job.mesh)
			job.task = WorkerThreadPool.add_task(func(): job.parts = MeshChunks.split(surfaces), false, "mesh_chunks")
			i += 1
			continue
		if not WorkerThreadPool.is_task_completed(job.task):
			i += 1
			continue
		WorkerThreadPool.wait_for_task_completion(job.task)
		_chunk_jobs.remove_at(i)
		_share_parts(job)
		_swap_chunks(job)

## 已切好的块按网格路径登记（弱引用，不延长寿命）：同一场景的探索画面还在时，战场直接共用
static var _parts_seen := {}
func _share_parts(job: Dictionary) -> void:
	var key: String = job.mesh.resource_path
	if key.is_empty() or job.parts.is_empty(): return
	_parts_seen[key] = job.parts.map(func(p): return [weakref(p[0]), p[1]])

func _shared_parts(job: Dictionary) -> bool:
	var kept: Array = _parts_seen.get(job.mesh.resource_path, [])
	if kept.is_empty(): return false
	var parts := []
	for p in kept:
		var one = p[0].get_ref()
		if one == null:
			_parts_seen.erase(job.mesh.resource_path)
			return false
		parts.append([one, p[1]])
	job.parts = parts
	return true

func _swap_chunks(job: Dictionary) -> void:
	if job.parts.is_empty() or not is_instance_valid(job.node):
		return
	for entry in job.made:
		var whole: MeshInstance3D = entry[0]
		if not is_instance_valid(whole):
			continue
		for part in job.parts:
			var piece := _instance(part[0], whole.transform, entry[1], entry[2], job.node, job.event_prop)
			piece.custom_aabb = part[1]
			piece.extra_cull_margin = _chunk_margin
			piece.visible = whole.visible
			if entry[2] == L_SUN and not CHUNK_AB: _sun_add(piece, part[1])
			if CHUNK_AB: piece.add_to_group(&"chunk_ab_piece")
		if CHUNK_AB:   # 验证用：整网格留着（隐藏），截图脚本冻结时间后两组切换显示、逐像素比对
			whole.visible = false
			whole.add_to_group(&"chunk_ab_whole")
		else:
			whole.get_parent().remove_child(whole)
			whole.queue_free()

## 阴影只画影子会落进画面的块（发热专项 2026-12-22）：走动时阴影图每帧重画，原来每次都画全景 25–50 万三角形，画面里只用得上一小角。
## 画面能看到的空间 = 正交镜头的方柱被场景高度范围截出的一段，投到太阳平面上是个六边形；块的包围盒投过去与它不相交，影子就不可能落进画面。
## 四周多留 SUN_PAD 米，镜头移动不超过它就不用重挑；重挑当帧把阴影图标脏重画，画面零变化。不用切块的物件（人物、箱盖、门）照旧全画
const SUN_PAD := 1.5
var _sun_pieces: Array[MeshInstance3D] = []
var _sun_mid := PackedVector3Array()
var _sun_ext := PackedVector3Array()
var _sun_low := INF
var _sun_high := -INF
var _sun_seen := PackedVector2Array()   # 上次挑块时画面范围在太阳平面上的角点
func _sun_add(piece: MeshInstance3D, local: AABB) -> void:
	var box := piece.global_transform * local
	_sun_pieces.append(piece)
	_sun_mid.append(box.get_center())
	_sun_ext.append(box.size * .5 + Vector3.ONE * .1)
	_sun_low = minf(_sun_low, box.position.y)
	_sun_high = maxf(_sun_high, box.end.y)
	_sun_seen.clear()   # 有新块：下一帧重挑

func _sun_cull() -> void:
	if _sun_pieces.is_empty():
		return
	var right := cam_sun.global_transform.basis.x
	var up := cam_sun.global_transform.basis.y
	var cams := [[cam_main, main_vp]]
	if refl_vp and not _mirror_idle: cams.append([cam_refl, refl_vp])   # 倒影里的地面同样受影
	var seen := PackedVector2Array()
	var views := []
	for pair in cams:
		var c: Camera3D = pair[0]
		var b := c.global_transform.basis
		var ahead := -b.z
		if absf(ahead.y) < .08:   # 镜头近乎水平，画面范围没有边：全画
			views.clear()
			break
		var half := c.size * .5 + SUN_PAD
		var tall: float = c.size * .5 * pair[1].size.y / pair[1].size.x + SUN_PAD
		var corners := PackedVector2Array()
		for i in 4:
			var o: Vector3 = c.global_position + b.x * (half if i & 1 else -half) + b.y * (tall if i & 2 else -tall)
			for y in [_sun_low, _sun_high + 3.0]:   # 加 3 米：站在最高处的人
				var p: Vector3 = o + ahead * ((y - o.y) / ahead.y)
				corners.append(Vector2(p.dot(right), p.dot(up)))
		seen.append_array(corners)
		# 分离轴：太阳平面的横竖两轴 + 六边形三组边的法线
		var axes := [Vector2(1, 0), Vector2(0, 1)]
		for edge in [corners[2] - corners[0], corners[4] - corners[0], corners[1] - corners[0]]:
			if edge.length_squared() > 1e-6: axes.append(edge.orthogonal().normalized())
		var tests := []
		for a: Vector2 in axes:
			var lo := INF; var hi := -INF
			for q in corners:
				lo = minf(lo, q.dot(a)); hi = maxf(hi, q.dot(a))
			var w := right * a.x + up * a.y
			tests.append([w, w.abs(), lo, hi])
		views.append(tests)
	if seen.size() == _sun_seen.size() and not seen.is_empty():
		var far := 0.0
		for i in seen.size(): far = maxf(far, seen[i].distance_squared_to(_sun_seen[i]))
		if far < SUN_PAD * SUN_PAD * .8:
			return
	elif seen.is_empty() and _sun_seen.size() == 1:
		return
	_sun_seen = seen if not seen.is_empty() else PackedVector2Array([Vector2.ZERO])
	shadow_dirty = true
	for i in _sun_pieces.size():
		var piece := _sun_pieces[i]
		if not is_instance_valid(piece): continue
		var show := views.is_empty()
		for tests in views:
			var hit := true
			for t in tests:
				var m: float = _sun_mid[i].dot(t[0]); var e: float = _sun_ext[i].dot(t[1])
				if m + e < t[2] or m - e > t[3]:
					hit = false
					break
			if hit:
				show = true
				break
		if piece.visible != show: piece.visible = show

func _exit_tree() -> void:
	for job in _chunk_jobs:   # 后台切块还在跑就等它结束，不让线程碰已释放的场景
		if job.task >= 0: WorkerThreadPool.wait_for_task_completion(job.task)
	_chunk_jobs.clear()

func v2_mesh_paths() -> Array:
	var mesh_paths := []
	var folder:=V2.art_for(data_dir) if v2_active else data_dir
	var patches:Array=[]
	if folder!=data_dir:
		var layout:Dictionary=view if not view.is_empty() else JSON.parse_string(FileAccess.get_file_as_string(data_dir+"/view.json"))
		patches=layout.get("patches",[])
	for m in data.meshes:
		if v2_active and folder=="res://world/s043" and m.geo in ["g0","g2"]:
			mesh_paths.append(V2.wudang_mesh(data_dir,m.geo,lite_assets and OS.get_environment("NOMOBILEMESH")==""))
			continue
		if m.geo in patches:
			mesh_paths.append(V2.mesh_copy(data_dir+"/"+m.geo+".res"))
			continue
		var mp: String = folder + "/mesh/%s.res" % m.geo
		# 手机精简档：读手机网格（位置/UV 16 位压缩、自定义通道半精度；tools/mobile_mesh.gd 生成）
		if lite_assets and OS.get_environment("NOMOBILEMESH") == "" and ResourceLoader.exists(folder + "/mesh_mobile/%s.res" % m.geo):   # NOMOBILEMESH：对照实验用
			mp = folder + "/mesh_mobile/%s.res" % m.geo
		# Keep each edition's authored position precision. Some Dragon exports
		# have a second lossy stream outside their own scene directory.
		mesh_paths.append(V2.mesh_copy(mp) if v2_active else mp)
	return mesh_paths

func _build_scene_meshes() -> void:
	var surf_main := _mat("surface_main", scene_mats)
	var surf_aux := _mat("surface_aux", scene_mats)
	var surf_sun := _mat("surface_shadow", sun_mats)
	var thru_main := _mat("surface_main", thru_mats)
	var thru_aux := _mat("surface_aux", thru_mats)
	var refl_main: ShaderMaterial = _mat("surface_main", refl_mats) if view.has("water") else null
	var root := Node3D.new()
	root.name = "Scene"
	main_vp.add_child(root)
	var mesh_paths := v2_mesh_paths()
	var mesh_res := load_all(mesh_paths, false)
	for mi_ in data.meshes.size():
		var m: Dictionary = data.meshes[mi_]
		var mesh := mesh_res[mesh_paths[mi_]] as Mesh
		if mesh == null and v2_active:
			# Use only the same geometry from this scene. A split pack may
			# redirect this original path to the compact mobile mesh.
			var original := V2.art_for(data_dir) + "/mesh/%s.res" % m.geo
			if mesh_paths[mi_].begins_with("res://v2/surfaces/") and ResourceLoader.exists(original):
				mesh = load(original) as Mesh
			SceneHealth.report(data_dir,"mesh_recovered" if mesh else "mesh_missing",mesh_paths[mi_])
			if not mesh and m.visible and m.type=="mesh":
				missing_geometry=true
		var xf := _xf(m.matrix)
		if m.type == "instanced":
			# 飘絮（three 的 MeshBasicMaterial，实例矩阵按导出时刻）
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = mesh
			# 实例矩阵：导出的静态数组可能少于 count（旧场景的飘絮在导出后才扩容）；有录制就用录制第 0 帧，否则按实际存的个数建
			var inst: Array = m.instances
			var cnt := int(m.count)
			var recp: String = (V2.art_for(data_dir) if v2_active else data_dir) + "/rec/%d.bin" % mi_
			if inst.size() < cnt * 16 and FileAccess.file_exists(recp):
				var r0 := FileAccess.get_file_as_bytes(recp).to_float32_array()
				if r0.size() >= cnt * 16:
					inst = Array(r0.slice(0, cnt * 16))
			cnt = mini(cnt, inst.size() / 16)
			mm.instance_count = cnt
			for i in cnt:
				var e: Array = inst.slice(i * 16, i * 16 + 16)
				mm.set_instance_transform(i, _xf(e))
			var col := Color(m.material.color[0], m.material.color[1], m.material.color[2])
			for pair in [["basic_main", L_MAIN], ["basic_aux", L_AUX], ["basic_main", L_THRU], ["basic_aux", L_THRU_D]]:
				var mat := _mat(pair[0], scene_mats if pair[1] < L_THRU else thru_mats)
				mat.set_shader_parameter("color", Vector3(col.r, col.g, col.b))
				var mmi := MultiMeshInstance3D.new()
				mmi.multimesh = mm
				mmi.material_override = mat
				mmi.layers = pair[1]
				mmi.transform = xf
				mmi.extra_cull_margin = 16384.0
				mmi.name = "Mist"
				root.add_child(mmi)
			mesh_nodes[mi_] = mm
			continue
		if m.type == "sunonly":
			var sn := Node3D.new()
			root.add_child(sn)
			mesh_nodes[mi_] = sn
			_instance(mesh, xf, _mat("sun_basic", sun_mats), L_SUN, sn)
			continue
		if m.type == "points":
			# PointsMaterial（洞内光点等）：屏幕固定像素大小或随距离缩放，颜色/贴图/透明照网页
			var pn := Node3D.new()
			pn.name = m.geo
			root.add_child(pn)
			mesh_nodes[mi_] = pn
			if m.material.get("custom"):
				# 场景线自写着色器的点精灵（落叶、光尘）：用逐网格翻译的着色器
				for lay in [L_MAIN, L_THRU]:
					var cpm := _mat("custom%d_main" % mi_, scene_mats)
					for k in m.material.own:
						var ov = _conv(k, m.material.own[k])
						if ov != null:
							cpm.set_shader_parameter(_ua(cpm, k), ov)
					_instance(mesh, xf, cpm, lay, pn)
				continue
			for pair in [["points_main", L_MAIN], ["points_main", L_THRU]]:
				var pm := _mat(pair[0], scene_mats)
				var c: Array = m.material.get("color") if m.material.get("color") else [1, 1, 1]
				pm.set_shader_parameter("color", Vector3(c[0], c[1], c[2]))
				pm.set_shader_parameter("opacity", float(m.material.get("opacity", 1.0)))
				pm.set_shader_parameter("size", float(m.material.get("size", 1.0)))
				pm.set_shader_parameter("attenuate", bool(m.material.get("sizeAttenuation", true)))
				if m.material.get("map"):
					pm.set_shader_parameter("map", tex.get(m.material.map))
					pm.set_shader_parameter("useMap", true)
				pm.set_meta("own", true)
				_instance(mesh, xf, pm, pair[1], pn)
			continue
		if m.material.get("defines") is Dictionary and m.material.defines.has("HERO"):
			continue   # 旧 2D 主角贴图网格不迁（用 v16 三维主角）
		var node := Node3D.new()
		node.name = m.geo
		geo_nodes[m.geo] = node
		node.visible = m.visible
		root.add_child(node)
		mesh_nodes[mi_] = node
		if m.material.get("custom"):
			var cm := _mat("custom%d_main" % mi_, scene_mats)
			var ca := _mat("custom%d_aux" % mi_, scene_mats)
			if data_dir.ends_with("/s021") and mi_==0:
				_ford_water=cm
			if v2_active and mi_==6 and cm.shader.resource_path==V2.SMOKE:
				_smoke_clock=m.material.own.clock
			for mat in [cm, ca]:
				custom_mats.append([mat, mi_])
				for k in m.material.own:
					var v = _conv(k, m.material.own[k])
					if v != null:
						mat.set_shader_parameter(_ua(mat, k), v)
				mat.set_meta("own", true)
			var surface := _instance(mesh, xf, cm, L_MAIN, node)
			if refl_vp:
				_water_nodes.append(surface)
			_instance(mesh, xf, ca, L_AUX, node)
			# 切透层也要画（网页切透是整场景再渲一遍）：少了水面，主角身边的切透块会把水面换成黑底（052 桥边黑斑）
			_instance(mesh, xf, cm, L_THRU, node)
			_instance(mesh, xf, ca, L_THRU_D, node)
			continue
		var color_pass := surf_main
		var reveal_pass := thru_main
		if data_dir.ends_with("/s046") and m.geo=="g6":
			color_pass=ShaderMaterial.new()
			color_pass.shader=preload("res://play/story/metal.gdshader")
			reveal_pass=color_pass
		# Only named event pieces. Keep the unrestricted bounds of terrain,
		# collapsing gates, particles and meshes using custom vertex programs.
		var event_prop := false
		if v2_active and _cull_event_meshes and not data_dir.ends_with("/s014"):
			var label := String(m.get("name", ""))
			event_prop = label.get_slice("-", 0) in ["event", "lid", "leaf", "li", "ore", "seat"] or label.begins_with("restore@")
		# 渲染减负（work/perf 第 13 节）：先照原样建整网格；大网格交后台线程按空间切块，切好后原地换成块（_poll_chunks），
		# 主画面、深度、切透、倒影按块视锥裁剪；阴影镜头覆盖全景、视锥裁不掉，由 _sun_cull 按「影子落不落得进画面」挑块
		var passes := [[color_pass, L_MAIN], [surf_aux, L_AUX], [reveal_pass, L_THRU], [thru_aux, L_THRU_D]]
		if view.has("water"):
			passes.append([refl_main, L_REFL])
		var made := []
		for pass_ in passes:
			made.append([_instance(mesh, xf, pass_[0], pass_[1], node, event_prop), pass_[0], pass_[1]])
		if m.cast:
			made.append([_instance(mesh, xf, surf_sun, L_SUN, node, event_prop), surf_sun, L_SUN])
		if _chunk_ok(mi_, event_prop):
			_queue_chunks(mesh, node, made, event_prop)

# ———————————————— 地面高度（原版第 5 层高度，双线性） ————————————————
const RISE := 1.0 / (18.0 * 1.4142135623730951 * 0.8660254037844386)
func level_at(x: int, z: int) -> float:
	if x < 0 or x > 63 or z < 0 or z > 63:
		return -4.0 * RISE
	return (float(data.db.height[x + 64 * z]) - 4.0) * RISE

var _gtab := PackedFloat32Array()
func ground(x: float, z: float) -> float:
	# 网页地面函数的采样表（0.25 格，257×257）：手写地形的场景与原版高度表不同，以网页为准
	if _gtab.is_empty() and FileAccess.file_exists(data_dir + "/ground.f32"):
		_gtab = FileAccess.get_file_as_bytes(data_dir + "/ground.f32").to_float32_array()
	if _gtab.size() == 257 * 257:
		var gx := clampf(x * 4.0, 0.0, 255.999)
		var gz := clampf(z * 4.0, 0.0, 255.999)
		var i := floori(gx)
		var j := floori(gz)
		var fa := gx - i
		var fb := gz - j
		return lerpf(lerpf(_gtab[i + 257 * j], _gtab[i + 1 + 257 * j], fa), lerpf(_gtab[i + 257 * (j + 1)], _gtab[i + 1 + 257 * (j + 1)], fa), fb)
	var u := floori(x)
	var v := floori(z)
	var a := x - u
	var b := z - v
	return lerpf(lerpf(level_at(u, v), level_at(u + 1, v), a), lerpf(level_at(u, v + 1), level_at(u + 1, v + 1), a), b)

# ———————————————— 人物（主角与场景人物，同一套 HERO3D 着色） ————————————————
# Share only immutable visual settings within one view. The hero, mask,
# transforms, bones, action state and event visibility remain per instance.
var _guest_materials:Dictionary={}
const ACTOR_PROGRAMS := ["res://v2/programs/hero3d_g0.gdshader", "res://v2/programs/hero3d_lite_g0.gdshader"]
const GROUND_CONTACT := ["sole0", "sole1", "sole2", "sole3"]
var _npc_materials:Dictionary={}
var v2_npc_parts:=0
func _dress(root: Node, cfgs: Array, mask := true, visitor:=false) -> void:
	var meshes: Array[MeshInstance3D] = []
	for n in root.find_children("*", "MeshInstance3D", true, false):
		meshes.append(n)
	for mi in meshes:
		var cfg: Dictionary = {}
		for c in cfgs:
			if c.name == mi.name or mi.name.begins_with(String(c.name).replace(":", "_")):
				cfg = c
		var src := mi.mesh.surface_get_material(0) as BaseMaterial3D
		var alb := _mipmapped(src.albedo_texture)
		if not src.normal_texture and not _flat_normal:
			var flat := Image.create(1, 1, false, Image.FORMAT_RGBA8)
			flat.fill(Color8(128, 128, 255))
			_flat_normal = ImageTexture.create_from_image(flat)
		var nrm := _mipmapped(src.normal_texture) if src.normal_texture else _flat_normal
		var static_npc:=root.scene_file_path.begins_with(DesktopActors.DIR) or root.scene_file_path.begins_with("res://world/actors/npc_") or root.scene_file_path.begins_with("res://world/actors_mobile/npc_") or root.scene_file_path.begins_with("res://world_dragon/actors/")
		var shared:=v2_active and not mask and (static_npc or (visitor and cfgs.is_empty()))
		var pool:=_npc_materials if static_npc else _guest_materials
		var settings:=[alb,nrm,cfg.get("useNrm",src.normal_texture!=null),cfg.get("useMats",false),cfg.get("alphaCut",.5),cfg.get("nrmFlipY",-1.)]
		for pair in [["hero3d_main", L_MAIN, scene_mats], ["hero3d_aux", L_AUX, scene_mats], ["hero3d_shadow", L_SUN, sun_mats], ["hero3d_main", L_THRU, thru_mats], ["hero3d_aux", L_THRU_D, thru_mats], ["mask", L_MASK, []], ["hero3d_main", L_REFL, refl_mats]]:
			if (pair[1] == L_MASK and not mask) or (pair[1] == L_REFL and refl_vp == null):
				continue
			if shared and static_npc:v2_npc_parts+=1
			var key:=[pair[1],settings] if shared else []
			var mat:ShaderMaterial=pool.get(key) if shared else null
			if mat==null:
				mat=_mat(pair[0],pair[2])
				mat.set_shader_parameter("skin3d", alb)
				mat.set_shader_parameter("nrm3d", nrm)
				mat.set_shader_parameter("useNrm",settings[2])
				mat.set_shader_parameter("useMats",settings[3])
				mat.set_shader_parameter("alphaCut",settings[4])
				mat.set_shader_parameter("nrmFlipY",settings[5])
				mat.set_meta("own", true)
				# Both generated actor programs fix k=12. Only the ground
				# branches (3, 4, 6, 19) sample sole0..3 for boot contact.
				if v2_active and _trim_actor_uniforms and mat.shader.resource_path in ACTOR_PROGRAMS:
					mat.set_meta("ownkeys", GROUND_CONTACT)
				if shared:pool[key]=mat
			var target := mi
			if pair[1] != L_MAIN:
				target = mi.duplicate() as MeshInstance3D
				mi.get_parent().add_child(target)
				target.name = mi.name + {L_AUX: "_aux", L_SUN: "_sun", L_THRU: "_thru", L_THRU_D: "_thrud", L_MASK: "_mask", L_REFL: "_refl"}[pair[1]]
			target.material_override = mat
			target.layers = pair[1]
			target.extra_cull_margin = 16384.0 if mask else 0.0   # 性能（work/perf）：场景人物是静态网格、着色器不做顶点位移，按视锥正常剔除；主角有骨骼动画，照旧不剔除

## 载入提速（work/perf 2026-12-17）：本景要用的人物模型先读齐（主线程逐个读：模型读的过程中建渲染资源，后台线程建有竞争），
## 其贴图逐张取图，缺 mipmap 的多线程并行补，建好的贴图放进 _mip_cache，之后 _dress → _mipmapped 直接命中。
## 取图、补 mipmap、建贴图与 _mipmapped 逐张做的完全相同。读进来的模型存在 _prefetched 里直到人物摆完，否则一出函数就被逐出缓存、place() 会再读一遍
var _prefetched := {}
func v2_actor_paths(npc_cfg) -> Array:
	var paths := []
	if npc_cfg is Dictionary:
		for p in npc_cfg.get("placements", []):
			if p.get("model") != null and npc_cfg.models.has(p.model):
				paths.append(actor_path(npc_cfg.models[p.model]))
	for a in data.get("actors", []):
		if a.kind == "hero":
			paths.append("res://world/actors/xiaoxiami_v16.glb")
		elif a.get("file"):
			paths.append(actor_path("res://world/actors/npc_%s.glb" % a.file))
	if data.get("actors", []).filter(func(a): return a.kind == "hero").is_empty() and data.has("db") and data.db.has("entry") and ResourceLoader.exists((V2.art_for(data_dir) if v2_active else data_dir) + "/shaders/hero3d_main.gdshader"):
		paths.append("res://world/actors/xiaoxiami_v16.glb")
	paths = paths.filter(func(p): return ResourceLoader.exists(p))
	return paths

func _prefetch_actors(npc_cfg) -> void:
	if v2_staged: return
	var paths := v2_actor_paths(npc_cfg)
	var scenes := load_all(paths, false)
	_prefetched = scenes
	var texs := []
	for p in scenes:
		if not scenes[p] is PackedScene:
			continue
		var inst: Node = scenes[p].instantiate()
		for mi in inst.find_children("*", "MeshInstance3D", true, false):
			var src := (mi as MeshInstance3D).mesh.surface_get_material(0) as BaseMaterial3D
			if src:
				for t in [src.albedo_texture, src.normal_texture]:
					if t and not t.has_mipmaps() and not _mip_cache.has(t) and not texs.has(t):
						texs.append(t)
		inst.free()
	# Some CompressedTexture2D imports report no mipmaps on the resource,
	# although the backing image has a complete chain. Keep that original RID.
	var build := []
	var imgs := []
	for t in texs:
		var image: Image = t.get_image()
		if image.has_mipmaps():
			_mip_cache[t] = t
		else:
			build.append(t)
			imgs.append(image)
	mip_all(imgs)
	for i in build.size():
		_mip_cache[build[i]] = ImageTexture.create_from_image(imgs[i])

var _flat_normal: ImageTexture
var _mip_cache := {}
func _mipmapped(t: Texture2D) -> Texture2D:
	# 网页端 glTF 贴图带 mipmap；Godot 内嵌无损导入不一定带，统一补上
	# Imported mip chains already live on the GPU. Preserve their texture
	# RID and compression instead of reading back and uploading a copy.
	if t.has_mipmaps():
		return t
	if t in _mip_cache:
		return _mip_cache[t]
	var img := t.get_image()
	if img.has_mipmaps():
		_mip_cache[t] = t
	else:
		img.generate_mipmaps()
		_mip_cache[t] = ImageTexture.create_from_image(img)
	return _mip_cache[t]

func _build_actors() -> void:
	if FileAccess.file_exists(data_dir + "/cast.json"):
		_cast = JSON.parse_string(FileAccess.get_file_as_string(data_dir + "/cast.json"))
	var holder := Node3D.new()
	holder.name = "Actors"
	main_vp.add_child(holder)
	var npc_cfg = JSON.parse_string(FileAccess.get_file_as_string(data_dir + "/npcs.json")) if FileAccess.file_exists(data_dir + "/npcs.json") else null
	_prefetch_actors(npc_cfg)
	if npc_cfg != null:
		npc_ev = preload("res://world/npc_placer.gd").place(self, npc_cfg, holder)
	call_deferred("set", "_prefetched", {})   # 子类（苍龙）在 super._build_actors() 之后还会摆人物，等本帧建完再放
	for a in data.get("actors", []):
		# 场景人物模型：res://world/actors/npc_<模型目录>.glb（去量化后放入）。缺 file 报错跳过，不兜底换人（2026-12-18 撤掉最早试做的田伯光兜底，369 条从未缺过）
		var path := "res://world/actors/xiaoxiami_v16.glb"
		if a.kind != "hero":
			if not a.get("file"):
				push_error("场景人物缺 file 字段，跳过：%s / %s" % [data_dir, str(a.get("name", "?"))])
				continue
			path = actor_path("res://world/actors/npc_%s.glb" % a.file)
		var inst: Node3D = (load(path) as PackedScene).instantiate()
		holder.add_child(inst)
		inst.transform = _xf(a.matrix)
		_dress(inst, a.meshes, a.kind == "hero")
		if a.kind == "hero":
			hero = inst
			var info: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/actors/xiaoxiami_v16.json"))
			h3 = Hero3D.new(inst, info, ground)
			h3.sole_uniform = func(i, v): set_u("sole%d" % i, v)
			inst.transform = _xf(a.matrix)
			h3.yaw = inst.rotation.y
			# 导出时刻的动作状态（静态比对用；开始走动后由控制器接管）
			for n in a.actions:
				h3.A[n].time = float(a.actions[n].t)
				h3.A[n].weight = float(a.actions[n].w)
			h3.mixer_update(0.0)
			h3._commit()
		else:
			inst.visible = a.get("visible", true)
			var key: String = a.name
			var k := 2
			while npcs.has(key):   # 同名（同一事件挂多个模型）：加「#序号」
				key = "%s#%d" % [a.name, k]
				k += 1
			inst.set_meta("file", str(a.get("file", "")))
			if a.get("key"):
				inst.set_meta("key", str(a.key))   # 人物清单条目键，在场匹配优先按它
			npcs[key] = inst
	# 旧 2D 主角的场景（网页里没有 3D 主角）：在入口格放 v16 主角，用补齐的人物着色器
	if hero == null and data.has("db") and data.db.has("entry") and ResourceLoader.exists(data_dir + "/shaders/hero3d_main.gdshader"):
		var hinst: Node3D = (load("res://world/actors/xiaoxiami_v16.glb") as PackedScene).instantiate()
		holder.add_child(hinst)
		_dress(hinst, [], true)
		var hinfo: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://world/actors/xiaoxiami_v16.json"))
		h3 = Hero3D.new(hinst, hinfo, ground)
		h3.sole_uniform = func(i, v): set_u("sole%d" % i, v)
		# 初始位置取网页导出时旧 2D 主角所在（uniforms.player）：焦点、取样区都以主角为锚，位置不同会让整幅画的雾平移（031 实测）。接内核后由内核把主角放到入口
		var ex: float = float(data.db.entry[0])
		var ez: float = float(data.db.entry[1])
		if data.uniforms.has("player") and data.uniforms.player is Dictionary and data.uniforms.player.has("v3"):
			ex = float(data.uniforms.player.v3[0])
			ez = float(data.uniforms.player.v3[2])
		hinst.position = Vector3(ex, ground(ex, ez), ez)
		hinst.rotation = Vector3(0, PI / 4, 0)
		h3.yaw = PI / 4
		h3.mixer_update(0.0)
		h3._commit()
		hero = hinst
		hero.set_meta("spawned", true)   # 补上的主角：逐像素对比时隐藏（网页参考里没有）
		if not data.uniforms.has("heroExposure"):
			data.uniforms["heroExposure"] = 1.11   # 同 059 的 v16 主角曝光

# ———————————————— 后处理 ————————————————
func _build_post() -> void:
	air_mat = _mat("air", post_mats)
	var r := ColorRect.new()
	r.size = Vector2(air_vp.size)
	r.material = air_mat
	air_vp.add_child(r)
	air_mat.set_shader_parameter("_vh", float(air_vp.size.y))
	lens_mat = _mat("lens", post_mats)
	# 镜头后处理按渲染尺寸算（同网页：画布按渲染尺寸、浏览器再放大），再整幅放大到屏幕；
	# 原来直接画在根视口，手机上按原生 2868×1320 逐像素跑最重的这道着色器
	lens_vp = _vp(render_size, true)
	lens_vp.use_hdr_2d = false   # 输出同原来的根视口（8 位显示值），不改颜色
	var lr := ColorRect.new()
	lr.size = Vector2(render_size)
	lr.material = lens_mat
	lens_vp.add_child(lr)
	var layer := CanvasLayer.new()
	add_child(layer)
	var out := TextureRect.new()
	out.set_anchors_preset(Control.PRESET_FULL_RECT)
	out.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	out.stretch_mode = TextureRect.STRETCH_SCALE
	out.texture = lens_vp.get_texture()
	out.mouse_filter = Control.MOUSE_FILTER_IGNORE   # 不吃点击，否则触屏 / 鼠标点地走路收不到
	layer.add_child(out)
	lens_mat.set_shader_parameter("_vh", float(render_size.y))
	lens_mat.set_shader_parameter("picLevels", 7.0)
	lens_mat.set_shader_parameter("pic0", main_vp.get_texture())
	for i in 7:
		lens_mat.set_shader_parameter("pic%d" % (i + 1), mip_vps[i].get_texture())

# ———————————————— 统一量 ————————————————
func _conv(name: String, v):
	if v == null:
		return null
	if v is bool:
		return v
	if v is float or v is int:
		return int(v) if name in INT_UNIFORMS else float(v)
	if v is Dictionary:
		if v.has("tex"):
			return tex.get(v.tex)
		if v.has("v2"):
			return Vector2(v.v2[0], v.v2[1])
		if v.has("v3"):
			return Vector3(v.v3[0], v.v3[1], v.v3[2])
		if v.has("v4"):
			return Vector4(v.v4[0], v.v4[1], v.v4[2], v.v4[3])
		if v.has("arr") and v.arr.size() == 3:
			return Vector3(v.arr[0], v.arr[1], v.arr[2])
		if v.has("m4"):
			var e: Array = v.m4
			return Projection(Vector4(e[0], e[1], e[2], e[3]), Vector4(e[4], e[5], e[6], e[7]), Vector4(e[8], e[9], e[10], e[11]), Vector4(e[12], e[13], e[14], e[15]))
		if v.has("f32") and v.f32.size() == 9:
			var f: Array = v.f32
			return Basis(Vector3(f[0], f[1], f[2]), Vector3(f[3], f[4], f[5]), Vector3(f[6], f[7], f[8]))
	return null

const Uniforms=preload("res://v2/uniforms.gd")
var _audit_uniforms:=OS.get_environment("V2_AUDIT_UNIFORMS")=="1"
var _u_audited:={}

func set_u(name: String, value) -> void:
	_u_check()
	if _u_same(name, value):
		return
	if v2_active and not _u_tg.has(name):_u_tg[name]=[]
	if not _u_tg.has(name) or (_audit_uniforms and not _u_audited.has(name)):
		var tg := []
		for m in scene_mats + sun_mats + post_mats + thru_mats + refl_mats:
			if name == "cutaway" and m in thru_mats:
				continue
			if name == "reflectPass" and m in refl_mats:
				continue
			if m.has_meta("own") and m.has_meta("ownkeys") and name in m.get_meta("ownkeys"):
				continue
			if m.has_meta("own") and name in ["skin3d", "nrm3d", "useNrm", "useMats", "alphaCut", "nrmFlipY"]:
				continue
			if _declares(m, name):
				tg.append(m)
		if v2_active:
			assert(tg==_u_tg[name],"Uniform target mismatch "+name+" "+data_dir)
			_u_audited[name]=true
		else:_u_tg[name] = tg
	for m in _u_tg[name]:
		m.set_shader_parameter(_ua(m, name), value)

## 统一量写入提速（work/perf 2026-12-17）：每个名字只写进着色器声明了它的材质，值没变不重写。
## 材质总数变了（人物上场、苍龙候场角色加载等）就清表重建。没声明的统一量写进去也不参与渲染，画面不变
var _u_n := -1
var _u_tg := {}     # 名字（或「组/名字」）→ 要写的材质，原顺序
var _u_val := {}    # 名字（或「组/名字」）→ 上次写入的值
var _u_decl := {}   # 着色器 → {声明的统一量名: true}
func _u_check() -> void:
	var n := scene_mats.size() + sun_mats.size() + post_mats.size() + thru_mats.size() + refl_mats.size()
	if n != _u_n:
		_u_n = n
		_u_tg.clear()
		_u_val.clear()
		if v2_active:
			_u_audited.clear()
			Uniforms.append(_u_tg,scene_mats,"")
			Uniforms.append(_u_tg,sun_mats,"")
			Uniforms.append(_u_tg,post_mats,"")
			Uniforms.append(_u_tg,thru_mats,"cutaway")
			Uniforms.append(_u_tg,refl_mats,"reflectPass")

func _u_same(key: String, value) -> bool:
	var t := typeof(value)
	if t == TYPE_ARRAY or t == TYPE_DICTIONARY or t == TYPE_OBJECT and not value is Texture:   # 可变引用类型不缓存，照写
		_u_val.erase(key)
		return false
	if _u_val.has(key) and typeof(_u_val[key]) == t and _u_val[key] == value:
		return true
	_u_val[key] = value
	return false

func _declares(m: ShaderMaterial, name: String) -> bool:
	var sh: Shader = m.shader
	if sh == null:
		return true
	if v2_active:return Uniforms.names(sh).has(_ua(m,name))
	if not _u_decl.has(sh):
		var d := {}
		for u in sh.get_shader_uniform_list():
			d[u.name] = true
		_u_decl[sh] = d
	return _u_decl[sh].has(_ua(m, name))

## 按组写（组 = 材质表的固定组合，如主画面 + 切透）：同样只写声明了的材质、值没变不重写
func _u_group(group: String, lists: Array, name: String, value) -> void:
	_u_check()
	var key := group + "/" + name
	if _u_same(key, value):
		return
	if not _u_tg.has(key):
		var tg := []
		for l in lists:
			for m in l:
				if _declares(m, name):
					tg.append(m)
		_u_tg[key] = tg
	for m in _u_tg[key]:
		m.set_shader_parameter(_ua(m, name), value)

func _apply_uniforms() -> void:
	_camera_inputs.clear()
	for k in data.uniforms:
		var v = _conv(k, data.uniforms[k])
		if v != null:
			set_u(k, v)
	set_u("sunMap", sun_vp.get_texture())
	set_u("depthMap", aux_vp.get_texture())
	set_u("air", air_vp.get_texture())
	set_u("throughColor", thru_vp.get_texture())
	set_u("throughDepth", thru_d_vp.get_texture())
	set_u("heroMask", mask_vp.get_texture())
	# Visibility samples the main depth buffer. Only the reveal draws and
	# the lens may sample its result, never the depth producer itself.
	if v2_active:
		set_u("fade", tex["_black"])
		lens_mat.set_shader_parameter("disable_reveal",surface_compat)
		if not surface_compat:
			_u_group("reveal",[thru_mats,[lens_mat]],"fade",vis_vps[0].get_texture())
	else:
		set_u("fade", vis_vps[0].get_texture())
	# 遮挡值按帧间隔做时间平滑：载入时先给 1 秒，开场头几帧就收敛（主角一进场就站在树后也立即切透；网页开页时同样是几帧内收敛）。之后 advance 每帧写真实间隔
	set_u("dt", 1.0)
	for m in thru_mats:
		m.set_shader_parameter("cutaway", true)
	for m in refl_mats:
		m.set_shader_parameter("reflectPass", true)
		m.set_shader_parameter("camNear", NEAR)
		m.set_shader_parameter("camFar", NEAR + RANGE)
	if refl_vp:
		for cm in custom_mats:
			cm[0].set_shader_parameter("mirrorTex", refl_vp.get_texture())
	for m in scene_mats + thru_mats:
		m.set_shader_parameter("camNear", NEAR)
		m.set_shader_parameter("camFar", NEAR + RANGE)
	var sv0: Dictionary = view.get("sun", {})
	for m in sun_mats:
		m.set_shader_parameter("camNear", float(sv0.get("near", 1.0)))
		m.set_shader_parameter("camFar", float(sv0.get("far", 145.0)))

# ———————————————— 相机（与网页同一套 GL 约定的矩阵） ————————————————
static func gl_ortho(l: float, r: float, b: float, t: float, n: float, f: float) -> Projection:
	return Projection(Vector4(2.0 / (r - l), 0, 0, 0), Vector4(0, 2.0 / (t - b), 0, 0), Vector4(0, 0, -2.0 / (f - n), 0), Vector4(-(r + l) / (r - l), -(t + b) / (t - b), -(f + n) / (f - n), 1))

# Cache the projection only. The gameplay clock, poses, visibility history,
# shadow refresh and animated materials keep updating at their original rate.
var _camera_inputs := []
func update_camera() -> void:
	_u_check()
	var hp := hero.global_position if hero else Vector3.ZERO
	var py: float = ground(hp.x, hp.z) if walker and hero else (float(data.uniforms.player.v3[1]) if hero else 0.)
	var sv: Dictionary = view.get("sun", {})
	var ld: Vector3 = _conv("lightDir", data.uniforms.lightDir)
	var tg: Array = sv.get("target", [24, 0, 29])
	var target := Vector3(tg[0], tg[1], tg[2])
	var signature := [S.angle, S.elev, S.x, S.y, S.z, S.span, render_size, thru_vp.size,
		hero != null, hp, py, focus != null and focus.has("stage_height"), _u_n,
		ld, target, sv.get("half"), sv.get("near"), sv.get("far"), SUN_DIST, CAM_DIST,
		RANGE, view.water.line if refl_vp else null]
	if signature == _camera_inputs:
		return
	_camera_inputs = signature
	var a: float = S.angle
	var e: float = S.elev
	var aspect := float(render_size.x) / render_size.y
	# 网页按 16:10 设计：比它宽的屏幕保持网页的竖向范围，横向按比例放宽（不裁上下、不拉伸）
	var span: float = S.span * maxf(1.0, aspect / 1.6)
	set_u("viewAspect", aspect)
	var dir := Vector3(sin(a) * cos(e), sin(e), cos(a) * cos(e))
	var pos := Vector3(S.x, S.y, S.z)
	for c in [cam_main, cam_aux]:
		c.size = span
		c.near = NEAR
		c.far = NEAR + RANGE
		c.look_at_from_position(pos + dir * CAM_DIST, pos, Vector3.UP)
	# 太阳
	var half: float = sv.get("half", 39.0)
	cam_sun.size = half * 2
	cam_sun.near = sv.get("near", 1.0)
	cam_sun.far = sv.get("far", 145.0)
	cam_sun.look_at_from_position(target + ld * SUN_DIST, target, Vector3.UP)
	var sun_p := gl_ortho(-half, half, -half, half, cam_sun.near, cam_sun.far) * Projection(cam_sun.global_transform.affine_inverse())
	var view := Projection(cam_main.global_transform.affine_inverse())
	var proj := gl_ortho(-span / 2, span / 2, -span / (2 * aspect), span / (2 * aspect), NEAR, NEAR + RANGE)
	var pv := proj * view
	set_u("shadowMatrix", sun_p)
	set_u("invPV", Projection(cam_main.global_transform) * proj.inverse())
	set_u("pitch", tan(e))
	set_u("towardsEye", Vector2(sin(a), cos(a)))
	set_u("span", span)
	set_u("px", Vector2(1.0 / render_size.x, 1.0 / render_size.y))
	_u_group("main", [scene_mats, thru_mats], "cameraPosition", cam_main.global_position)
	_u_group("main", [scene_mats, thru_mats], "viewMatrixU", cam_main.global_transform.affine_inverse())
	if refl_vp:
		# 镜像相机（lake.js）：y 关于水线对称、上方向朝下，看向对称后的注视点
		var line: float = self.view.water.line
		var cp := cam_main.global_position
		cam_refl.size = span
		cam_refl.near = NEAR
		cam_refl.far = NEAR + RANGE
		cam_refl.look_at_from_position(Vector3(cp.x, 2 * line - cp.y, cp.z), Vector3(pos.x, 2 * line - pos.y, pos.z), Vector3(0, -1, 0))
		var refl := proj * Projection(cam_refl.global_transform.affine_inverse())
		for cm in custom_mats:
			cm[0].set_shader_parameter("reflection", refl)
			cm[0].set_shader_parameter("eyeRay", (cp - pos).normalized())
		_u_group("refl", [refl_mats], "cameraPosition", cam_refl.global_position)
		_u_group("refl", [refl_mats], "viewMatrixU", cam_refl.global_transform.affine_inverse())
	_u_group("sun", [sun_mats], "cameraPosition", cam_sun.global_position)
	_u_group("sun", [sun_mats], "viewMatrixU", cam_sun.global_transform.affine_inverse())
	# 主角锚点（取样区中心）→ 屏幕坐标与深度
	if hero:
		var anchor := Vector3(hp.x, py + (480.0 - 288.0) / (144.0 * sqrt(2.0)) / cos(e), hp.z)
		var c := pv * Vector4(anchor.x, anchor.y, anchor.z, 1.0)
		var ndc := Vector3(c.x, c.y, c.z) / c.w
		set_u("playerUV", Vector2(0.5 + 0.5 * ndc.x, 0.5 + 0.5 * ndc.y))
		set_u("playerDepth", 0.5 + ndc.z * 0.5)
		set_u("focus", 0.5 + ndc.z * 0.5 + maxf(0.0, span - 25.0) * 0.33 / RANGE)
		_through(Vector2(0.5 + 0.5 * ndc.x, 0.5 + 0.5 * ndc.y), span, anchor)
	if refl_vp and not _water_nodes.is_empty():
		_update_mirror()
	if not _compared and DEBUG_LOG:
		_compared = true
		_debug_compare(sun_p, Projection(cam_main.global_transform) * proj.inverse())

# Water shaders project unmodified mesh positions. Check the complete
# projected box in both consumers, with padding for edge samples. Do not
# take ownership of a viewport suspended by the battle or transition code.
func _water_in_camera(c: Camera3D, vp: SubViewport, surface: MeshInstance3D) -> bool:
	var box: AABB = (c.global_transform.affine_inverse() * surface.global_transform) * surface.get_aabb()
	var center := box.get_center()
	var pad := maxf(.05, 3. * c.size / vp.size.x)
	return absf(center.x - c.h_offset) <= .5 * (c.size + box.size.x) + pad and absf(center.y - c.v_offset) <= .5 * (c.size * vp.size.y / vp.size.x + box.size.y) + pad

func _update_mirror() -> void:
	var needed := false
	for surface in _water_nodes:
		if _water_in_camera(cam_main, main_vp, surface) or (hero and _water_in_camera(cam_thru, thru_vp, surface)):
			needed = true
			break
	var key := [cam_refl.global_transform, cam_refl.size, refl_vp.size]
	if key != _mirror_key:   # 倒影镜头变了：限频时当帧就画
		_mirror_key = key
		_mirror_dirty = true
	if needed and _mirror_idle:
		refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		_mirror_idle = false
	elif not needed and (refl_vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS or (mirror_every > 1 and not _mirror_idle)):
		refl_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		_mirror_idle = true

# 倒影限频（战场每帧调）：战场倒影里只有布景（人物是 2D、不进倒影），镜头不动时只剩风吹草叶的细微晃动，
# 隔 mirror_every 帧画一次；镜头一变（_update_mirror 记 _mirror_dirty）当帧就画。水面不在画面里（_mirror_idle）时不管
func mirror_tick() -> void:
	if refl_vp == null or mirror_every <= 1 or _mirror_idle or _water_nodes.is_empty():
		return
	_mirror_wait -= 1
	var draw := _mirror_dirty or _mirror_wait <= 0
	if draw:
		_mirror_wait = mirror_every
	_mirror_dirty = false
	refl_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if draw else SubViewport.UPDATE_DISABLED

# 切透块（render.js：以主角为中心、按像素对齐的一块，同机位同深度）与主角剪影、遮挡程度
func _through(puv: Vector2, span: float, anchor: Vector3) -> void:
	var W := float(render_size.x)
	var Hh := float(render_size.y)
	if v2_active:
		var wanted := _reveal_size().max(thru_vp.size)
		if wanted != thru_vp.size:
			thru_vp.size = wanted
			thru_d_vp.size = wanted
	var patch := Vector2(thru_vp.size)
	var scale_ := W / span
	# Preserve aspect and extend coverage on extreme close-ups.
	if focus != null and focus.has("stage_height"):
		patch *= maxf(1., maxf(ceilf(3.8*scale_)/patch.y, ceilf(2.5*scale_)/patch.x))
	var x := roundf(W * puv.x - patch.x / 2)
	var y := roundf(Hh * puv.y - patch.y / 2)
	set_u("patchUV", Vector4(x / W, y / Hh, W / patch.x, Hh / patch.y))
	for c in [cam_thru, cam_thru_d]:
		c.transform = cam_main.transform
		c.near = cam_main.near
		c.far = cam_main.far
		c.size = patch.x / scale_
		c.h_offset = (x + patch.x / 2 - W / 2) / scale_
		c.v_offset = (y + patch.y / 2 - Hh / 2) / scale_
	var back := cam_main.global_transform.basis.z
	cam_mask.near = 0.2
	cam_mask.far = 120.0
	cam_mask.size = 576.0 / CARD_K
	cam_mask.look_at_from_position(anchor + back * 55.0, anchor, Vector3.UP)
	set_u("cardSpan", Vector2(384.0 / CARD_K, 576.0 / CARD_K))

## 调试比对日志只在演示（game.gd --demo）或 DBG 环境变量开着时打印，正式游戏不打
static var DEBUG_LOG: bool = OS.get_environment("DBG") != "" or OS.get_cmdline_user_args().has("--demo")
func _debug_compare(sun_p: Projection, inv_pv: Projection) -> void:
	var ref_s: Projection = _conv("shadowMatrix", data.uniforms.shadowMatrix)
	var ref_i: Projection = _conv("invPV", data.uniforms.invPV)
	var ds := 0.0
	var di := 0.0
	for i in 4:
		for j in 4:
			ds = maxf(ds, absf(sun_p[i][j] - ref_s[i][j]))
			di = maxf(di, absf(inv_pv[i][j] - ref_i[i][j]))
	print("[比对] shadowMatrix 最大差 ", ds, "，invPV 最大差 ", di)

# ———————————————— 截图（比对用） ————————————————
var interactive := true
## 接内核（game/play/game.gd）用的两个钩子：input_hook(ev) 返回 true 则吞掉这次输入；unlock_hook(cell) 点地走到目标事件旁时调用
var input_hook: Callable = func(_ev): return false
var unlock_hook: Callable = func(_cell): pass
var focus = null   ## 剧情镜头平移（instruct_25）：{x, z} 时镜头跟它而不跟主角；null = 跟主角
var az := 0.0
var el := 0.0
var width := 47.0
var shadow_age := 1.0
var shadow_dirty := true

func _cam_targets() -> void:
	az = S.angle
	el = S.elev
	width = S.span

# Only the active mobile exploration view adapts. Keep short hitches and
# loading transitions out of the decision. No changes to the game clock.
var _budget_tier := 0
var _budget_seconds := 0.
var _budget_frames := 0
var _budget_late := 0
var _budget_streak := 0
var _budget_hold := .5
var _budget_retried := 0

func sample_frame_budget(dt: float) -> void:
	if not lite or not v2_active or dt<=0. or dt>.125:return
	if _budget_hold>0.:
		_budget_hold-=dt
		return
	_budget_seconds+=minf(dt,.067)
	_budget_frames+=1
	if dt>.022:_budget_late+=1
	if _budget_seconds<1.:return
	var mean := _budget_seconds/_budget_frames
	var slow := mean>(.026 if _budget_tier==1 else .021) and _budget_late*4>=_budget_frames
	var smooth := mean<.018 and _budget_late*20<_budget_frames
	_budget_seconds=0.
	_budget_frames=0
	_budget_late=0
	var next := _budget_tier
	if slow and _budget_tier<2:
		_budget_streak=maxi(0,_budget_streak)+1
		if _budget_streak>=2:next+=1
	elif smooth and _budget_tier>0 and not (_budget_retried & (1 << _budget_tier)):
		_budget_streak=mini(0,_budget_streak)-1
		# At most one recovery attempt per tier per visit, to avoid oscillation.
		if _budget_streak<=-8:
			_budget_retried |= 1 << _budget_tier
			next-=1
	else:_budget_streak=0
	if next==_budget_tier:return
	var previous := _budget_tier
	_budget_tier=next
	_budget_streak=0
	_budget_hold=1.
	if previous==0 or next==0:
		var side := 1536 if next==0 else 1024
		sun_vp.size=Vector2i(side,side)
		data.uniforms.shadowRes=side
		set_u("shadowRes",float(side))
		shadow_dirty=true
		if refl_vp:
			refl_vp.size=Vector2i(1024,640) if next==0 else Vector2i(640,400)
	else:
		# Only sustained sub-38 fps after the secondary pass reduction.
		# Main, depth, mipmaps, reveal and lens resize together. HUD stays native.
		relayout(render_size)

## 降低重画频率（发热专项 2026-12-22）：每 every 帧才把整套子画面重画一次，其余帧沿用上一张；时间、行走、逻辑照常每帧推进。
## 用在：选单、行囊等页面盖着场景时（play/inn/stage.gd），战斗镜头不动、背景只剩风吹草动时（combat/landmark.gd）。1 = 每帧重画。
## 只停正在每帧重画的子视口，恢复时原样放回；别处要接管子视口（combat/release/suspension.gd）先 rest(1)
var _rest_every := 1
var _rest_wait := 0
var _rested: Array[SubViewport] = []
func rest(every: int) -> void:
	_rest_every = every
	if every <= 1:
		_rest_wake()
		_rest_wait = 0

func _rest_wake() -> void:
	for vp in _rested:
		if is_instance_valid(vp) and vp.render_target_update_mode == SubViewport.UPDATE_DISABLED:
			vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_rested.clear()

## 每帧一次。live：这一帧画面有实质变化（镜头动了），必须画，并连画两帧让模糊链跟上
func _rest_tick(live := false) -> void:
	if _rest_every <= 1:
		return
	_rest_wait -= 1
	if live:
		_rest_wait = _rest_every
	elif _rest_wait < 0:
		_rest_wait = _rest_every - 1
	elif _rest_wait < _rest_every - 1:
		if _rested.is_empty():
			var all: Array = [main_vp, aux_vp, air_vp, thru_vp, thru_d_vp, mask_vp, lens_vp]
			all.append_array(mip_vps)
			all.append_array(vis_vps)
			if refl_vp and mirror_every <= 1: all.append(refl_vp)   # 战场倒影有自己的节奏（mirror_tick）
			for vp: SubViewport in all:
				if vp and vp.render_target_update_mode == SubViewport.UPDATE_ALWAYS:
					vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
					_rested.append(vp)
		return
	_rest_wake()

func _process(dt: float) -> void:
	if not _chunk_jobs.is_empty():
		_poll_chunks()
	if interactive:
		if lite and OS.has_feature("mobile") and Engine.max_fps==60:
			var host=get_parent()
			if host and host.has_method("_sync_view") and not host.busy and host.inn and host.inn.page=="hud":
				sample_frame_budget(dt)
		advance(minf(.09, dt))

# Only the black marsh has a ford. One write per actual landing, no per-frame
# uniform arrays, no changes to gait, footstep audio, collision, or shadow refresh.
var _smoke_clock:float=-1.
var _ford_water: ShaderMaterial
var _ford_steps := 0
var _ford_cursor := 0
var _ford_prev := Vector2.INF
const WAVE_KEYS := [&"footWave0", &"footWave1", &"footWave2", &"footWave3"]

func _ford_contact() -> void:
	var here := Vector2(walker.hero.x,walker.hero.z)
	if _ford_prev != Vector2.INF and here.distance_squared_to(_ford_prev)>2.25:
		for key in WAVE_KEYS:
			_ford_water.set_shader_parameter(key,Vector4.ZERO)
		_ford_steps=h3.steps
	_ford_prev=here
	if _ford_steps==h3.steps:return
	_ford_steps=h3.steps
	var game=get_parent()
	# 497*2 is the traversable water layer. Do not splash on dry reeds
	# or on the six stones after the Dragon puzzle (495*2).
	if game and game.has_method("_kernel_walk") and game.core:
		if game.core.save.sdata(21,0,roundi(here.y),roundi(here.x))!=994:return
	var foot := Vector3.ZERO
	var lowest := INF
	for pair in h3.sole_ids:
		var heel:Vector3=h3.vertex_world(pair.heel)
		var toe:Vector3=h3.vertex_world(pair.toe)
		var height=minf(heel.y,toe.y)
		if height<lowest:
			lowest=height
			foot=heel.lerp(toe,.40 if heel.y<toe.y else .72)
	var yaw := wrapf(h3.inst.rotation.y,-PI,PI)
	_ford_water.set_shader_parameter(WAVE_KEYS[_ford_cursor],Vector4(foot.x,foot.z,float(S.time)+1.,yaw+(10.0 if walker.hero.running else 0.0)))
	_ford_cursor=(_ford_cursor+1)%4

# The original west interaction cell is the centre of the round table in
# the HD set. Keep its script coordinates and face, but stage the model
# opposite Su Xinghe. Also clear the rim when approaching from the path.
func actor_mark() -> Vector2:
	var h: Dictionary = walker.hero
	var foot := Vector2(h.x, h.z)
	if not data_dir.ends_with("/s053"):return foot
	var table := Vector2(15.16,28.184)
	var delta := foot-table
	if delta.length_squared() > 5.0:return foot
	if Walker.id(h.x,h.z)==Walker.id(15,28):
		return Vector2(13.98,29.20)
	# Clearance for the stone rim and the master's stool on the far side.
	if delta.length_squared()<1.43*1.43:
		foot=table+delta.normalized()*1.43
	var seat := Vector2(15.825,27.15)
	if foot.distance_to(seat)<.91:
		foot.x=maxf(foot.x,seat.x+sqrt(.91*.91-pow(foot.y-seat.y,2.)))
	return foot

## 推进一帧（同网页 main.js tick：时间、行走、步态、镜头、风、阴影）
func advance(dt: float) -> void:
	S.time += dt
	if walker:
		walker.move(dt, S.angle, unlock_hook)
		_follow(dt)
	if h3:
		var mark := actor_mark()
		var h: Dictionary = walker.hero
		if mark.x != h.x or mark.y != h.z:
			var visual := h.duplicate()
			visual.x=mark.x
			visual.z=mark.y
			if h.look!=null and Vector2(h.look[0],h.look[1]).distance_to(Vector2(16,28))<.6:
				visual.look=[15.16,28.184]
			h3.update(visual,dt)
			h.drive=visual.drive
			h.driveW=visual.driveW
		else:
			h3.update(h,dt)
		if _ford_water:_ford_contact()
		set_u("player", Vector3(mark.x, ground(mark.x,mark.y), mark.y))
	_rec(S.time)
	_tick_lids(dt)
	_tick_slides(dt)
	_update_reveal(dt)
	set_u("tick", S.time)
	set_u("dt", dt)
	update_camera()
	_sun_cull()
	shadow_age += dt
	_rest_tick()
	if not _rested.is_empty():   # 这一帧不画场景，阴影图也不用画
		sun_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED
		return
	var moving: bool = walker != null and (walker.hero.run or (h3 != null and (h3.w > 0 or h3.one != null)))
	if shadow_age > .10 or moving or shadow_dirty:
		sun_vp.render_target_update_mode = SubViewport.UPDATE_ONCE
		shadow_age = 0.0
		shadow_dirty = false
	else:
		sun_vp.render_target_update_mode = SubViewport.UPDATE_DISABLED

## 树叶遮人时透出（pipeline/scene-port/npc_reveal.py）：离镜头焦点最近的 8 个可见场景人物，脚点、身高、人宽与渐变权重写进主画面、切透层的表面材质（阴影、倒影不写）
## 8 个槽位：人选每 0.2 秒挑一次；每人权重逐帧向目标（在选且可见 1，否则 0）走，0.25 秒走完，进出遮挡不闪；权重降到 0 才让出槽位
const REVEAL_FADE := 0.25
var _reveal_age := 1e9
var _reveal_slots := []   # [{node, w}]
func _update_reveal(dt: float) -> void:
	_reveal_age += dt
	if _reveal_age >= .2 or shadow_dirty:
		_reveal_age = 0.0
		var nodes := npcs.values()
		for k in npc_ev:
			nodes.append(npc_ev[k].node)
		var cand := []
		for nd in nodes:
			if nd is Node3D and nd.is_visible_in_tree() and _reveal_box(nd).size() > 0:
				var f: Vector3 = nd.global_position + _reveal_box(nd)[0]
				cand.append([Vector2(f.x - S.x, f.z - S.z).length_squared(), nd])
		cand.sort_custom(func(a, b): return a[0] < b[0])
		var want := {}
		for i in mini(8, cand.size()):
			want[cand[i][1]] = true
		for sl in _reveal_slots:
			sl.on = is_instance_valid(sl.node) and want.has(sl.node)
			if sl.on:
				want.erase(sl.node)
		for nd in want:   # 新人进空槽（满了就等别人渐隐让位）
			if _reveal_slots.size() < 8:
				_reveal_slots.append({"node": nd, "w": 0.0, "on": true})
	var q := PackedVector4Array()
	var sp := PackedVector4Array()
	var keep := []
	for sl in _reveal_slots:
		if not is_instance_valid(sl.node):   # 人物被删（苍龙按剧情增删人物）：直接让位
			continue
		var nd: Node3D = sl.node
		var target := 1.0 if (sl.on and nd.is_visible_in_tree()) else 0.0
		sl.w = move_toward(sl.w, target, dt / REVEAL_FADE)
		if sl.w <= 0.0 and target == 0.0:
			continue
		keep.append(sl)
		var rb: Array = _reveal_box(nd)
		var f: Vector3 = nd.global_position + rb[0]
		q.append(Vector4(f.x, f.y, f.z, rb[1]))
		sp.append(Vector4(sl.w, rb[2], 0, 0))
	_reveal_slots = keep
	var n := q.size()
	q.resize(8)
	sp.resize(8)
	_u_group("main", [scene_mats, thru_mats], "npcN", n)
	_u_group("main", [scene_mats, thru_mats], "npcQ", q)
	_u_group("main", [scene_mats, thru_mats], "npcS", sp)

## 人物包围盒（模型不变形，算一次）：[脚点相对节点原点的偏移, 身高, 人宽]；没有网格返回空
func _reveal_box(nd: Node3D) -> Array:
	if nd.has_meta("reveal_box"):
		return nd.get_meta("reveal_box")
	var box := AABB()
	var first := true
	for mi in nd.find_children("*", "MeshInstance3D", true, false):
		var b: AABB = mi.global_transform * mi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	var r := [] if first else [Vector3(box.get_center().x, box.position.y, box.get_center().z) - nd.global_position, box.size.y, clampf(maxf(box.size.x, box.size.z), .45, 1.2)]
	nd.set_meta("reveal_box", r)
	return r

# 镜头跟随（摘自 controls.js：随行宽度内跟主角，室内抬高俯角）
func _follow(dt: float) -> void:
	var lerp_ := 1.0 - exp(-dt * 6.1)
	var h: Dictionary = walker.hero if focus == null else focus   # 剧情镜头平移时跟临时焦点（内核 view_from_to）
	S.angle = lerpf(S.angle, az, lerp_)
	S.span = lerpf(S.span, width, lerp_)
	var ins = view.get("inside", null)
	var elev_t := el
	if ins is Dictionary:
		if _inside_expr == null:
			_inside_expr = Expression.new()
			_inside_expr.parse(ins.expr, ["hx", "hz"])
		if width < float(ins.width) and _inside_expr.execute([h.x, h.z]):
			elev_t = float(ins.elev)
	elif ins is Array:   # 059 手写的矩形列表
		for r in ins:
			if h.x > r[0] and h.x < r[1] and h.z > r[2] and h.z < r[3] and width < 30:
				elev_t = float(view.get("insideElev", el))
	# Scripted closeups specify a screen-safe eye line, including interior shots.
	var directed := focus != null and h.has("stage_height")
	if directed:elev_t=el
	S.elev = lerpf(S.elev, elev_t, lerp_)
	var follow := 1.0 - clampf((S.span - 23.0) / float(view.get("followSpan", 24.0)), 0, 1)
	var base: Array = view.get("base", [S.x, S.z])
	S.x = lerpf(S.x, lerpf(base[0], h.x, follow), lerp_)
	S.z = lerpf(S.z, lerpf(base[1], h.z, follow), lerp_)
	var height:float = h.stage_height if directed else ground(h.x,h.z)+float(view.get("eyeLift",1.396))
	S.y = lerpf(S.y, lerpf(1.18,height,follow), lerp_)

# 点地：视线与地面高度场迭代求交（同 controls.js hit）
func pick_ground(screen: Vector2) -> Vector2:
	var o := cam_main.project_ray_origin(screen)
	var d := cam_main.project_ray_normal(screen)
	var target := 0.0
	var p := Vector3.ZERO
	for j in 10:
		p = o + d * ((target - o.y) / d.y)
		var nxt := ground(p.x, p.z)
		if absf(nxt - target) < .00001:
			break
		target = nxt
	return Vector2(p.x, p.z)

func walk_to(x: float, z: float) -> void:
	if width > 38:
		width = 22
	walker.go(x, z)

func _unhandled_input(ev: InputEvent) -> void:
	if not walker or not interactive:
		return
	if input_hook.call(ev):
		return
	# 手机：直接认触屏点按（不靠系统把触屏转成鼠标）；电脑：鼠标左键
	# 触屏转出来的模拟鼠标（device = DEVICE_ID_EMULATION）不认，免得同一下点按走两次；真鼠标随时可用（12-21：原先碰过触屏就永久不认鼠标）
	if (ev is InputEventScreenTouch and ev.pressed) or (ev is InputEventMouseButton and ev.pressed and ev.button_index == MOUSE_BUTTON_LEFT and ev.device != InputEvent.DEVICE_ID_EMULATION):
		var g := pick_ground(ev.position * Vector2(render_size) / get_viewport().get_visible_rect().size)
		walk_to(g.x, g.y)
	elif ev is InputEventMouseButton and ev.pressed and ev.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
		width = clampf(width * exp((-1.0 if ev.button_index == MOUSE_BUTTON_WHEEL_UP else 1.0) * .14), 9, 90)
	elif ev is InputEventKey:
		var k: InputEventKey = ev
		var axes := {KEY_D: Vector2i(1, 0), KEY_RIGHT: Vector2i(1, 0), KEY_A: Vector2i(-1, 0), KEY_LEFT: Vector2i(-1, 0), KEY_S: Vector2i(0, 1), KEY_DOWN: Vector2i(0, 1), KEY_W: Vector2i(0, -1), KEY_UP: Vector2i(0, -1)}
		if k.keycode in axes and not k.echo:
			_held[k.keycode] = k.pressed
			var a := Vector2i.ZERO
			for c in _held:
				if _held[c]:
					a += axes[c]
			walker.axes = Vector2i(clampi(a.x, -1, 1), clampi(a.y, -1, 1))
			if k.pressed:
				walker.cancel()
				walker.hero.look = null
				if width > 38:
					width = 22
		elif k.pressed and not k.echo:
			match k.keycode:
				KEY_Q: az -= PI / 4
				KEY_R: az += PI / 4
				KEY_Z: width = 24.0 if width > 38 else (12.5 if width > 16 else float(view.get("defaultWidth", 47)))
				KEY_0: az = float(view.get("homeAngle", PI / 4)); el = PI / 6; width = float(view.get("defaultWidth", 47))
				KEY_SHIFT:
					if not walker.hero.run and h3.w <= .001 and h3.one == null:
						walker.hero.running = not walker.hero.running

var _held := {}
var _inside_expr = null

# 会动的陈设（飘絮、蝴蝶、旗、炊烟……）：导出时网页按固定步长录的一段，循环回放
var _last_recorded_frame := -1
var _instance_frames := {}
func _rec_setup() -> void:
	_last_recorded_frame = -1
	_instance_frames.clear()
	var rec: Dictionary = data.get("rec", {})
	for k in rec.get("tracks", {}):
		var path: String = data_dir + "/rec/%s.bin" % k
		if FileAccess.file_exists(path):
			rec_data[int(k)] = FileAccess.get_file_as_bytes(path).to_float32_array()

func _rec(t: float) -> void:
	if _smoke_clock>=0.:
		for item in custom_mats:
			if item[1]==6:item[0].set_shader_parameter("clock",_smoke_clock+t)
	var rec: Dictionary = data.get("rec", {})
	if rec_data.is_empty():
		return
	var n: int = int(rec.frames)
	var f := int(t / float(rec.dt)) % n
	for k in rec_data:
		var arr: PackedFloat32Array = rec_data[k]
		var tr: Dictionary = rec.tracks[str(k)]
		var node = mesh_nodes.get(k)
		if node == null:
			continue
		if tr.inst:
			if f == _last_recorded_frame:
				continue
			var mm: MultiMesh = node
			var count := mm.instance_count
			if count == 0 or arr.size() < n * count * 16:
				continue
			# Convert the sampled column-major matrices to the exact same
			# 3x4 rows, then submit the entire track in one renderer call.
			var rows: PackedFloat32Array = _instance_frames.get(k, PackedFloat32Array())
			rows.resize(count * 12)
			for j in count:
				var src := (f * count + j) * 16
				var dst := j * 12
				for r in 3:
					rows[dst] = arr[src+r]
					rows[dst+1] = arr[src+r+4]
					rows[dst+2] = arr[src+r+8]
					rows[dst+3] = arr[src+r+12]
					dst += 4
			mm.buffer = rows
			_instance_frames[k] = rows
		else:
			var o := f * 16
			var xf := _xf(Array(arr.slice(o, o + 16)))
			for c in node.get_children():
				c.transform = xf
			node.visible = tr.vis[f]
	_last_recorded_frame = f

# 两版共用剧情候场清单。仅在事件首次激活时实例化，重进时以存档为准。
func _place_cast(pics: Dictionary) -> void:
	if _cast.is_empty():
		return
	var pending := []
	for p in _cast.placements:
		var e := int(p.ev)
		if not npc_ev.has(p.key) and _is_present(int(pics.get(e,pics.get(str(e),-1))),p.hide_pics):
			pending.append(p)
	if pending.is_empty():
		return
	var cfg := {"models":_cast.models, "placements":pending}
	npc_ev.merge(preload("res://world/npc_placer.gd").place(self, cfg, main_vp.get_node("Actors")))
	_plist = null

func _add_cast(pics: Dictionary) -> void:
	var previous:=npc_ev.size()
	_place_cast(pics)
	if previous==npc_ev.size():return
	_apply_uniforms()
	shadow_dirty = true

## 事件贴图 → 画面（内核每次执行完、亮屏、读档、进场景时调用；pics = {事件号: 贴图}，贴图 = DData[..,5]/2，离场为 -1）
## 统一在场口径：人物条目带在场贴图表（hide_pics）的，贴图在表中才在场；其余一律「贴图 > 0 = 在场」，0 与负数都算离场（原版 0 号贴图即不画；地图数据里 920 个事件无一为 0）
## 管的对象：
##   清单路线人物（npc_ev）、网页副本人物「名字@事件号」（presence.json）
##   离场补位「restore@事件号」：人物离场时显示
##   Codex 场景卡片（069/071）：「event-N」「event-A-B」（多人合一，按首个事件）「seat-events-a-b-c」（任一在场即显示）
##   「vacant-seat」：同场景的多人合卡隐藏时显示（069 入队后的空座）
##   宝箱「event-N-lid」：事件 N 贴图变成地图里的 after（开后贴图）即开盖；首次调用（读档、进场景）直接到终角，之后约 0.7 秒动画
##   别名「lid-N」同 event-N-lid；门扇「leaf-N-S」「event-N-leaf-S」（S=±1）：同样按 after 判开，绕自身竖轴转 S×1.45（Codex 002/009 peak.js）
##   箱盖柜门「event-E-swing-A-V」：绕 A 轴（x|y）转 V 毫弧度（n 表负），按 after 判开
##   硝石「ore-N」：同 event-N
##   剧情前物件「event-E-not-P」：当前贴图不等于 P 才显示（083 经架、046 金蛇剑、062 坟堆、014 石门，见 pipeline/scene-port/object_states.py）
func apply_event_pics(pics: Dictionary, init := false) -> void:   # init：场景载入时按地图初值调用，不算内核的首次（箱盖首次直接到终角）
	_add_cast(pics)
	var P := {}
	for k in pics:
		P[int(k)] = int(pics[k])
	var present := {}   # 事件号 → 在场（供补位网格用）
	# 场景人物（网页副本路线 presence.json + 清单路线 npc_placer）：当前贴图在该条目 hide_pics 里即在场
	for it in _presence_list():
		var e: int = it.ev
		if not P.has(e):
			continue
		var on := _is_present(P[e], it.hide_pics)
		present[e] = present.get(e, false) or on
		for nd in it.nodes:
			if nd.visible != on:
				nd.visible = on
				shadow_dirty = true
		if it.has("replacement") and geo_nodes.has(it.replacement):
			geo_nodes[it.replacement].visible = not on
	# 按名字的场景网格
	_index_named()
	var pair_on := false
	for it in _named:
		var mi: int = it[0]
		var nm: String = it[1]
		var nd: Node3D = mesh_nodes.get(mi)
		if nd == null:
			continue
		var vis = null
		if nm.begins_with("restore@"):
			var e := int(nm.substr(8))
			if P.has(e):
				vis = not present.get(e, P[e] > 0)
		elif nm.begins_with("seat-events-"):
			var any := false
			var seen := false
			for t in nm.substr(12).split("-"):
				if P.has(int(t)):
					seen = true
					any = any or P[int(t)] > 0
			if seen:
				vis = any
		elif _lids.has(mi):
			var e: int = _lids[mi].ev
			if P.has(e) and _after.has(e):
				var open: bool = P[e] == _after[e]
				var L: Dictionary = _lids[mi]
				L.target = 1.0 if open else 0.0
				if not L.started:
					L.p = L.target
					L.started = not init
					_set_lid(mi)
		elif nm.begins_with("ore-") and nm.substr(4).is_valid_int():
			# 007 硝石晶簇（Codex 命名 ore-事件号）：同 event-N，拾取后（after=-1）消失
			var eo := int(nm.substr(4))
			if P.has(eo):
				vis = P[eo] > 0
		elif nm.begins_with("event-") and not nm.ends_with("-base"):
			# 命名约定（2026-12-17 按 000–083 各景核过）：
			#   event-N        事件 N 的场景自带画法（005 矿石、077/078/080 的 2D 人物）：在场且当前贴图没被 3D 模型取代才显示
			#   event-A-B      B < 200：069/071 两人合卡（A、B 两个事件）
			#   event-E-P      P ≥ 200：081 事件 E 的逐张贴图，当前贴图等于 P 且没被模型取代才显示
			#   event-P        P ≥ 200：082 主角过场帧，由场景脚本管，这里不动；event-5-locked、event-3-body 等带字母的由各自逻辑管
			var parts := nm.substr(6).split("-")
			if parts.size() == 3 and parts[1] == "not" and parts[0].is_valid_int() and parts[2].is_valid_int():
				var en := int(parts[0])
				if P.has(en):
					vis = P[en] != int(parts[2])
				if vis != null and nd.visible != vis:
					nd.visible = vis
					shadow_dirty = true
				continue
			var numeric := true
			for t in parts:
				numeric = numeric and t.is_valid_int()
			var e0 := int(parts[0])
			if numeric and e0 < 200 and P.has(e0):
				if parts.size() >= 2 and int(parts[1]) >= 200:
					vis = P[e0] == int(parts[1]) and not _covered(e0, P[e0])
				else:
					vis = P[e0] > 0 and not _covered(e0, P[e0])
					if parts.size() >= 2 and P[e0] > 0:   # 空座看人在不在，不看卡片画不画（卡片可能已由 3D 模型取代）
						pair_on = true
		if vis != null and nd.visible != vis:
			nd.visible = vis
			shadow_dirty = true
	for it in _named:
		if it[1] == "vacant-seat" and mesh_nodes.has(it[0]):
			var nd2: Node3D = mesh_nodes[it[0]]
			if nd2.visible == pair_on:
				nd2.visible = not pair_on
				shadow_dirty = true

## 事件挪位（原版 ModifyEvent 改事件坐标，如 058 事件 181 挪 0、20 号）：cells = {事件号: [DData 第 9 项, 第 10 项]} = 场景格 [x, z]
## 该事件的模型整体平移到新格（格内偏移、抬高不变，高度跟地面走）
## 所有条目都跟事件当前格走：条目 gx/gz 即事件原坐标，没挪就是零位移（苍龙清单不带 follow_xy 字段，不能按它门控）
## 按朝向拆出的条目（key 带 -p贴图号）gx/gz 是剧情后的格：挪位前它隐藏，挪位后位移为 0
func apply_event_cells(cells: Dictionary) -> void:
	for it in _presence_list():
		if not cells.has(it.ev) and not cells.has(str(it.ev)):
			continue
		var c = cells.get(it.ev, cells.get(str(it.ev)))
		var nx := float(c[0])
		var nz := float(c[1])
		for nd in it.nodes:
			if not nd.has_meta("cell0"):
				nd.set_meta("cell0", [float(it.gx), float(it.gz), nd.position])
			var c0: Array = nd.get_meta("cell0")
			var p0: Vector3 = c0[2]
			var dx: float = nx - float(c0[0])
			var dz: float = nz - float(c0[1])
			var np := Vector3(p0.x + dx, p0.y + ground(p0.x + dx, p0.z + dz) - ground(p0.x, p0.z), p0.z + dz)
			if not nd.position.is_equal_approx(np):
				nd.position = np
				shadow_dirty = true

## 在场条目 → 模型节点（只算一次）：[{ev, hide_pics, gx, gz, nodes, replacement?}]
var _plist = null
func _presence_list() -> Array:
	if _plist != null:
		return _plist
	_plist = []
	# 网页导出的人物与后续剧情加入的候场角色可以同时在场。
	if FileAccess.file_exists(data_dir + "/presence.json"):
		for p in JSON.parse_string(FileAccess.get_file_as_string(data_dir + "/presence.json")):
			var e := int(p.ev)
			# 优先按「名字@事件号」精确对上（同一事件可有剧情前后两个模型）；008 这类自带接口按条目 key 命名；都没有才按事件号后缀匹配
			var exact := "%s@%d" % [p.name, e]
			var key := str(p.get("key", ""))
			var by_suffix := not npcs.has(exact) and not npcs.has(p.name) and not npcs.has(key)
			var nodes := []
			# 导出带了条目键（2026-12-17 起）：只按键对，同名同模型的拆分条目不会串
			for nm in npcs:
				if key != "" and str(npcs[nm].get_meta("key", "")) == key:
					nodes.append(npcs[nm])
			if not nodes.is_empty():
				_plist.append({"ev": e, "hide_pics": p.hide_pics, "gx": p.get("gx", 0), "gz": p.get("gz", 0), "nodes": nodes})
				continue
			for nm in npcs:
				var base := str(nm).split("#")[0]
				var hit: bool = base == exact or base == p.name or base == key or (by_suffix and base.ends_with("@%d" % e) and not _has_presence(base))
				# 同名同事件挂多个模型（如 083 来访者剧情前后两个模型，在场贴图不同）：按模型文件区分
				if hit and p.get("model") and str(npcs[nm].get_meta("file", "")) not in ["", str(p.model)]:
					hit = false
				if hit:
					nodes.append(npcs[nm])
			_plist.append({"ev": e, "hide_pics": p.hide_pics, "gx": p.get("gx", 0), "gz": p.get("gz", 0), "nodes": nodes})
	for k in npc_ev:
		var it := {"ev": int(npc_ev[k].ev), "hide_pics": npc_ev[k].hide_pics, "gx": npc_ev[k].get("gx", 0), "gz": npc_ev[k].get("gz", 0), "nodes": [npc_ev[k].node]}
		var cfg: Dictionary = view.get("npcs", {}).get(npc_ev[k].get("name", ""), {})
		if cfg.has("replacement"):
			it.replacement = cfg.replacement
		_plist.append(it)
	return _plist

## 事件 e 当前贴图 pic 是否已由 3D 模型取代（该事件某条在场清单的 hide_pics 含 pic）
func _covered(e: int, pic: int) -> bool:
	for it in _presence_list():
		if it.ev == e and not (it.hide_pics as Array).is_empty() and _is_present(pic, it.hide_pics):
			return true
	return false

## 人物模型路径：手机精简档换手机版（world/actors_mobile，约 2 万面、贴图 1024、法线 512；pipeline/scene-npc-mobile/mobile_glb.py 生成），没有就用原件
## 苍龙人物（world_dragon/actors/<模型>.scn，Codex 转存）同样换 world/actors_mobile/npc_<模型>.glb：79 个逐一比过包围盒与中心（差 < 3%、< 0.02 格），朝向比例一致
const DesktopActors=preload("res://v2/actor_cache.gd")
func actor_path(path: String) -> String:
	if v2_active and not lite_assets and data_dir in [
			"res://world/s011","res://world/s060","res://world_dragon/s060",
			"res://world/s074","res://world/s083","res://world_dragon/s074",
			"res://world/s003","res://world/s009","res://world_dragon/s003","res://world_dragon/s006",
			"res://world/s025","res://world/s026","res://world_dragon/s026",
			"res://world_dragon/s025","res://world_dragon/s104"]:
		return DesktopActors.resolve(path)
	if lite_assets:
		var m := path.replace("res://world/actors/", "res://world/actors_mobile/")
		if path.begins_with("res://world_dragon/actors/"):
			m = "res://world/actors_mobile/npc_" + path.get_file().get_basename() + ".glb"
		elif path.begins_with("res://world_dragon/s") and path.ends_with(".scn"):   # 放在场景目录里的三个人物（70、104 号景）原来漏换：104 号景二十来个各 10 万三角形、没有精简层级，一帧画 400 万（发热专项 2026-12-22）
			m = "res://world/actors_mobile/npc_" + path.get_file().get_basename() + ".glb"
		if ResourceLoader.exists(m):
			return m
	return path

func _is_present(pic: int, hide_pics) -> bool:
	if hide_pics is Array and not hide_pics.is_empty():
		for x in hide_pics:
			if int(x) == pic:
				return true
		return false
	return pic > 0

var _named := []        # [导出序号, 名字]
var _named_done := false
var _after := {}        # 事件号 → 开后贴图（地图 after 字段）
var _lids := {}         # 导出序号 → {xf: 各子实例原矩阵, p: 当前开度 0–1, target, started}
func _index_named() -> void:
	if _named_done:
		return
	_named_done = true
	for mi in data.meshes.size():
		var nm := str(data.meshes[mi].get("name", ""))
		if nm == "" or nm == "sunonly":
			continue
		_named.append([mi, nm])
		# 会转的部件：箱盖（event-N-lid / lid-N，绕 x 轴）与门扇（leaf-N-S / event-N-leaf-S，绕竖轴，S=±1 定方向）
		var e := -1
		var axis := Vector3.RIGHT
		var amp := -1.742
		var q := nm.split("-")
		if nm.begins_with("event-") and nm.ends_with("-lid") and q.size() == 3 and q[1].is_valid_int():
			e = int(q[1])
		elif q.size() == 2 and q[0] == "lid" and q[1].is_valid_int():
			e = int(q[1])
		elif q[0] == "leaf" and q.size() >= 3 and q[1].is_valid_int():
			e = int(q[1]); axis = Vector3.UP; amp = 1.45 * (-1.0 if nm.ends_with("--1") else 1.0)
		elif q.size() >= 4 and q[0] == "event" and q[2] == "leaf" and q[1].is_valid_int():
			e = int(q[1]); axis = Vector3.UP; amp = 1.45 * (-1.0 if nm.ends_with("--1") else 1.0)
		elif q.size() == 5 and q[0] == "event" and q[2] == "swing" and q[1].is_valid_int() and q[3] in ["x", "y"]:
			# event-E-swing-A-V：绕自身 A 轴转 V 毫弧度（n 表负），由 pipeline/scene-port/object_states.py 照 Codex tick 写入
			e = int(q[1]); axis = Vector3.RIGHT if q[3] == "x" else Vector3.UP
			amp = (-1.0 if q[4].begins_with("n") else 1.0) * float(q[4].trim_prefix("n")) / 1000.0
		if e >= 0 and mesh_nodes.has(mi):
			var xs := []
			for c in mesh_nodes[mi].get_children():
				xs.append(c.transform)
			_lids[mi] = {"xf": xs, "p": 0.0, "target": 0.0, "started": false, "ev": e, "axis": axis, "amp": amp}
		# cell-X-Y-V-slide-DX-DZ：建筑层（第 1 层）格 (X,Y) 的值等于 V 时推开，DX、DZ 为毫格位移（n 表负）
		if q.size() == 7 and q[0] == "cell" and q[4] == "slide" and mesh_nodes.has(mi):
			var xs2 := []
			for c in mesh_nodes[mi].get_children():
				xs2.append(c.transform)
			var mm := func(s: String) -> float: return (-1.0 if s.begins_with("n") else 1.0) * float(s.trim_prefix("n")) / 1000.0
			_slides[mi] = {"xf": xs2, "p": 0.0, "target": 0.0, "started": false, "x": int(q[1]), "y": int(q[2]), "v": int(q[3]), "dx": mm.call(q[5]), "dz": mm.call(q[6])}
	for e in data.get("db", {}).get("events", []):
		if e.get("after") != null:
			_after[int(e.id)] = int(e.after)

## 箱盖绕自身 x 轴、门扇绕自身竖轴（铰链都在网格原点），角度 = 幅度 × (1-(1-p)³)，同 Codex peak.js
func _set_lid(mi: int) -> void:
	var L: Dictionary = _lids[mi]
	var a: float = float(L.amp) * (1.0 - pow(1.0 - float(L.p), 3.0))
	var cs: Array = mesh_nodes[mi].get_children()
	for i in cs.size():
		cs[i].transform = L.xf[i] * Transform3D(Basis(L.axis, a), Vector3.ZERO)
	shadow_dirty = true

func _tick_lids(dt: float) -> void:
	for mi in _lids:
		var L: Dictionary = _lids[mi]
		if L.p != L.target:
			L.p = move_toward(float(L.p), float(L.target), dt * 1.416)
			_set_lid(mi)

## 剧情改建筑层的推拉门（068 何掌门谈话后 134.cifa 把 (18,24) 改 0、门移到 (17,24)）：网格名 cell-X-Y-V-slide-DX-DZ
## read(layer, x, y) 返回内核该层该格的值；首次调用（进场景、读档）直接到终位，之后约 0.64 秒滑开
## 位移照 Codex 068 peak.js：先在前 1/6 行程内外拉 DZ，再沿 DX 按 smoothstep 滑开
var _slides := {}       # 导出序号 → {xf, p, target, started, x, y, v, dx, dz}
## 剧情改地面层、三维靠着色器参数呈现的：[参数名, 层, x, z, 格值]，该格等于格值时参数为 1，否则 0
## 021 黑龙潭：416.cifa 程英在队时 changesubmappic 把地面层 994 换成 990（262 格暗路显形），434.cifa 离潭换回；
##   水面着色器的 secret 即网页版「浮萍显路」（Codex mire21 lake.js：secret = revealed）。(38,10) 是其中一格暗路
const LAYER_UNIFORMS := {"res://world/s021": [["secret", 0, 38, 10, 990]]}
func apply_layer_cells(read: Callable) -> void:
	_index_named()
	for u in LAYER_UNIFORMS.get(data_dir, []):
		set_u(u[0], 1.0 if int(read.call(u[1], u[2], u[3])) == int(u[4]) else 0.0)
	for mi in _slides:
		var L: Dictionary = _slides[mi]
		L.target = 1.0 if int(read.call(1, L.x, L.y)) == int(L.v) else 0.0
		if not L.started:
			L.started = true
			L.p = L.target
			_set_slide(mi)

func _set_slide(mi: int) -> void:
	var L: Dictionary = _slides[mi]
	var d: float = L.p
	var off := Vector3(float(L.dx) * d * d * (3.0 - 2.0 * d), 0.0, float(L.dz) * clampf(d * 6.0, 0.0, 1.0))
	var cs: Array = mesh_nodes[mi].get_children()
	for i in cs.size():
		cs[i].transform = Transform3D(Basis.IDENTITY, off) * L.xf[i]
	shadow_dirty = true

func _tick_slides(dt: float) -> void:
	for mi in _slides:
		var L: Dictionary = _slides[mi]
		if L.p != L.target:
			L.p = move_toward(float(L.p), float(L.target), dt * 1.56)
			_set_slide(mi)

var _presence_names := {}
## 该人物在在场表里有自己的精确条目（避免被同事件的另一条按后缀误切）
func _has_presence(nm: String) -> bool:
	if _presence_names.is_empty() and FileAccess.file_exists(data_dir + "/presence.json"):
		for p in JSON.parse_string(FileAccess.get_file_as_string(data_dir + "/presence.json")):
			_presence_names["%s@%d" % [p.name, int(p.ev)]] = true
	return _presence_names.has(nm)

## 场景人物离场 / 回来：模型与影子一起隐藏，照场景原逻辑补回占位（如椅子）
func set_npc_present(name: String, present: bool) -> void:
	if not npcs.has(name):
		return
	npcs[name].visible = present
	var cfg: Dictionary = view.get("npcs", {}).get(name, {})
	if cfg.has("replacement") and geo_nodes.has(cfg.replacement):
		geo_nodes[cfg.replacement].visible = not present
	shadow_dirty = true

func capture(path: String, frames := 6) -> void:
	for i in frames:
		await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(path)
