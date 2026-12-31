@tool
extends EditorExportPlugin
## 所有平台共用移动版资源（jhz 2026-12-17）。plan.json 由 pipeline/export/plan.py 生成：
##   skip：这些原件不进包；remap：包里写 <原路径>.remap，ResourceLoader 读原路径时自动换成移动版（代码不用改）
## 只对带特性标签 lite_assets 的预设生效（整包五个平台预设、两个资源包预设都带）
##
## App 与资源包分离（外置资源包线 2026-12-18，见 docs/资源包分离.md）：
##   资源包预设带 kys_pack + kys_mobile / kys_pc：包里写清单 res://kys_pack.json（App 启动页 launcher/packs.gd 靠它认包）。
##     清单字段取环境变量：KYS_PACK_KIND=main|patch、KYS_PACK_VERSION、KYS_PACK_BASE（补丁所依主包版本）
##   切分（jhz 12-19：常改的、体积小的进 App；体积大、几乎不动的进资源包）：每个文件按 is_app() 自动归边，新文件不用登记——
##     App 预设（kys_app）只留 is_app() 为真的，资源包预设（kys_pack）只留为假的；两边用同一套导出过滤，所以合起来正好是整包
var app := false
##   KYS_TESTPACK=1：只出验证链路用的小包（标题 + 竹舍 s070），大文件按 _test_keep 规则剔除
##   手机份借 iOS 平台导出，引擎只放 Metal 烘焙缓存；安卓（Vulkan）也读手机份，所以把本机为安卓烘过的 Vulkan 缓存一并写进包
##     （线3 12-18：Vulkan 缓存与平台无关，Linux / 安卓 / Windows 逐字节相同；运行时按「着色器代码 + 接口名」认缓存，.metal 与 .vulkan 互不冲突）。
##     先要有安卓整包导出烘过手机档（docs/打包说明.md「着色器预烘焙」），否则这里报错
var active := false
var pack := false
var testpack := false
var skip_set := {}
var remap := {}
var cooked := {}
var test_keep := {}
const Banks = preload("res://addons/kys_export/banks.gd")
## —— 切分规则（改这里就改了两边，docs/资源包分离.md「切分规则」同步） ——
const APP_ALWAYS := ["res://launcher/", "res://fonts/", "res://icon.png", "res://play/opening/opening.ogv"]   ## 启动必需：启动页、字体、图标、片头
const APP_TEXT := ["gd", "gdshader", "gdshaderinc", "tscn", "tres", "json", "cfg", "txt", "ini", "csv"]   ## 代码、着色器、场景外壳、数据与配置
const APP_IMAGE := ["png", "jpg", "jpeg", "webp", "svg"]   ## 界面图：play/ 下的图片，剧情插画、结局图、大地图除外
const ASSET_IMAGE_DIRS := ["res://play/story/", "res://play/ending/", "res://play/travel/", "res://play/portraits/"]
const APP_CAP := 4 * 1024 * 1024   ## 单个文件超过 4 MB 的一律算大件，进资源包（现在文本类最大不到 1 MB）
const TEST_SCENE := "s070"

func _get_name() -> String:
	return "kys_export"

func _export_begin(features: PackedStringArray, _is_debug: bool, _path: String, _flags: int) -> void:
	active = features.has("lite_assets")
	pack = features.has("kys_pack")
	app = features.has("kys_app")
	testpack = pack and OS.get_environment("KYS_TESTPACK") == "1"
	cooked.clear()
	skip_set.clear()
	remap.clear()
	test_keep.clear()
	if pack:
		var m := {
			"game": "kyshd",
			"kind": OS.get_environment("KYS_PACK_KIND") if OS.get_environment("KYS_PACK_KIND") != "" else "main",
			"flavor": "mobile" if features.has("kys_mobile") else "pc",
			"version": OS.get_environment("KYS_PACK_VERSION") if OS.get_environment("KYS_PACK_VERSION") != "" else "0.0.0",
			"base": OS.get_environment("KYS_PACK_BASE"),
			"engine": Engine.get_version_info().string,
			"test": testpack,
			"built": Time.get_datetime_string_from_system(true),
		}
		add_file("res://kys_pack.json", JSON.stringify(m, "\t").to_utf8_buffer(), false)
		print("kys_export：资源包清单 ", JSON.stringify(m))
		if testpack:
			_build_test_keep()
		elif features.has("kys_mobile"):
			_add_vulkan_cache("Android")
	if app:
		# 音效库（cues、战斗 foley、signature）在资源包里是 Vorbis 合集，索引 .json 却归 App：
		# App 必须带上与之配套的 Vorbis 索引，否则按 PCM 旧索引去读 Ogg 数据，放出来是杂音（12-18 jhz 实测走路巨响）
		var banks := Banks.build()
		for k in banks:
			if String(k).ends_with(".json"):
				cooked[k] = banks[k]
		print("kys_export：App 带音效库索引 %d" % cooked.size())
		if not features.has("macos"):   # Mac 的 App 自带整套电脑档缓存
			_add_boot_shaders("ios" if features.has("ios") else "vulkan")
	if not active:
		return
	var plan = JSON.parse_string(FileAccess.get_file_as_string("res://addons/kys_export/plan.json"))
	if not plan is Dictionary:
		push_error("kys_export：读不到 plan.json，先跑 python3 pipeline/export/plan.py")
		return
	for p in plan.skip:
		skip_set["res://" + p] = true
	remap = plan.remap
	cooked = Banks.build()
	if pack and features.has("kys_pc"):
		_add_pc_textures()
	for src in remap:
		var body := "[remap]\n\npath=\"%s\"\n" % remap[src]
		add_file(src + ".remap", body.to_utf8_buffer(), false)
	print("kys_export：跳过原件 %d，写跳转 %d" % [skip_set.size(), remap.size()])

func _export_file(path: String, _type: String, _features: PackedStringArray) -> void:
	if app and not is_app(path):
		skip()
	elif pack and ((is_app(path) and not bake_input(path)) or (testpack and not _test_keep(path))):
		skip()
	elif active and (skip_set.has(path) or _v2_unused(path)):
		skip()
	elif app and cooked.has(path):
		add_file(path, cooked[path], false)
		skip()
	elif active and cooked.has(path):
		add_file(path, cooked[path], false)
		skip()

## render-v2 发行用不到的大件（负责人 12-18 核实，线3 接）：导出全平台带 lite_assets，运行时只读移动版——
##   v2/full/：开发用全尺寸缓存（library.streamed_image 在 lite_assets 下直接返回原图），整目录不进包；
##   v2/surfaces/ 的全尺寸 .res：有同名 _lite.res 的不进包（贴图选择按 lite_assets 走 _lite，见 library.texture_path）
static func _v2_unused(path: String) -> bool:
	if path.begins_with("res://v2/full/"):
		return true
	if path.begins_with("res://v2/surfaces/") and path.ends_with(".res") and not path.ends_with("_lite.res"):
		return ResourceLoader.exists(path.trim_suffix(".res") + "_lite.res")
	return false

func _export_end() -> void:
	cooked.clear()

func _add_vulkan_cache(platform: String) -> void:
	var files := {}   ## 包内相对路径 → 绝对路径（多个导出缓存目录取最新）
	var base := ProjectSettings.globalize_path("res://.godot/exported")
	for h in DirAccess.get_directories_at(base):
		var root := base.path_join(h).path_join("shader_baker").path_join(platform).path_join("vulkan")
		if DirAccess.dir_exists_absolute(root):
			_collect(root, "", files)
	var bytes := 0
	for rel in files:
		var data := FileAccess.get_file_as_bytes(files[rel])
		bytes += data.size()
		add_file("res://.godot/shader_cache/" + rel, data, false)
	if files.is_empty():
		push_error("kys_export：本机没有%s的 Vulkan 烘焙缓存，手机份里安卓用不上预烘焙（先导一次安卓整包）" % platform)
	else:
		print("kys_export：手机份加入%s Vulkan 烘焙缓存 %d 个 %.1f MB" % [platform, files.size(), bytes / 1048576.0])

## App 带上引擎启动时就要用的那几十份预烘焙着色器（boot_shaders.json；iOS 约 3.6 MB，其余约 0.7 MB）。两个作用：
##   1. 它们在挂资源包之前就要用，资源包里那份够不着；
##   2. 引擎只在启动那一刻看 res://.godot/shader_cache 在不在（renderer_compositor_rd.cpp），不在就整场不读缓存。12-19 分离包起
##      App 里没有这个目录，资源包里的三百多份全白带，iOS、安卓、Windows、Linux 首次启动全部现编（12-24 查出）。
## 名单怎么来：用出好的 App 带 --verbose 冷启动，取「主包」那行之前的 Shader cache miss。换引擎版本后要重取
const BOOT := "res://addons/kys_export/boot_shaders.json"
func _add_boot_shaders(kind: String) -> void:
	var ext := ".metal.cache" if kind == "ios" else ".vulkan.cache"
	var roots := PackedStringArray()
	var base := ProjectSettings.globalize_path("res://.godot/exported")
	for h in DirAccess.get_directories_at(base):
		for p in (["iOS"] if kind == "ios" else ["Android", "Linux", "Windows"]):   ## Vulkan 缓存三个平台逐字节相同
			for moved in ["", ".aside"]:   ## export.sh 导 App 时把本平台的缓存目录暂时改名挪开
				roots.append(base.path_join(h).path_join("shader_baker").path_join(p + moved).path_join("metal" if kind == "ios" else "vulkan"))
	var want: Array = JSON.parse_string(FileAccess.get_file_as_string(BOOT))
	var got := 0
	var bytes := 0
	for name: String in want:
		for root in roots:
			if FileAccess.file_exists(root.path_join(name + ext)):
				var data := FileAccess.get_file_as_bytes(root.path_join(name + ext))
				add_file("res://.godot/shader_cache/" + name + ext, data, false)
				got += 1
				bytes += data.size()
				break
	if got < want.size():
		push_error("kys_export：启动着色器只找到 %d / %d，App 首次启动会现编；先导一次本平台整包把缓存烘齐" % [got, want.size()])
	print("kys_export：App 带启动着色器 %d / %d，%.1f MB" % [got, want.size(), bytes / 1048576.0])

func _collect(root: String, rel: String, out: Dictionary) -> void:
	var d := root.path_join(rel)
	for f in DirAccess.get_files_at(d):
		if f.ends_with(".vulkan.cache"):
			var k := rel.path_join(f) if rel != "" else f
			var a := d.path_join(f)
			if not out.has(k) or FileAccess.get_modified_time(a) > FileAccess.get_modified_time(out[k]):
				out[k] = a
	for sub in DirAccess.get_directories_at(d):
		_collect(root, rel.path_join(sub) if rel != "" else sub, out)

## 资源包导出也要带上的烘焙原料：着色器代码和 world/bake/ 下专给烘焙器看的材质（线3 bakemats.py 生成）。
## 烘焙器只烘它在本次导出里处理到的着色器，缺了这些，资源包就烘不出场景着色器缓存。运行时 App 优先，资源包里这份不生效（约 25 MB）
static func bake_input(path: String) -> bool:
	return path.get_extension() in ["gdshader", "gdshaderinc"] or path.begins_with("res://world/bake/")


## 这个文件归 App 吗（否则归资源包）
static func is_app(path: String) -> bool:
	if path.begins_with("res://world/bake/"):   ## 只给烘焙器看的材质，运行时不用，只进资源包
		return false
	for a in APP_ALWAYS:
		if path.begins_with(a):
			return true
	var ext := path.get_extension().to_lower()
	if ext in APP_TEXT:
		return FileAccess.get_size(path) <= APP_CAP
	if ext in APP_IMAGE and path.begins_with("res://play/"):
		for d in ASSET_IMAGE_DIRS:
			if path.begins_with(d):
				return false
		return FileAccess.get_size(path) <= APP_CAP
	return false

## 测试小包：竹舍 s070 用到的贴图、网格、主角留下；其余场景、苍龙、战斗帧（combat/art、combat/dragon）里的大文件不带；combat/release 有界面底图，标题要用，整目录留（脚本一律留，免得预载断链）
func _build_test_keep() -> void:
	var d = JSON.parse_string(FileAccess.get_file_as_string("res://world/%s/scene.json" % TEST_SCENE))
	for t in d.get("tex", []):
		if t.has("store"):
			test_keep["res://world/texstore/%s.res" % t.store] = true
			test_keep["res://world/texstore_mobile/%s.res" % t.store] = true

func _test_keep(path: String) -> bool:
	if test_keep.has(path) or path.get_extension() in ["gd", "gdshader", "gdshaderinc"]:
		return true
	if path.begins_with("res://world/%s" % TEST_SCENE) or path.begins_with("res://world/actors/xiaoxiami") or path.begins_with("res://world/common/"):
		return true
	var heavy := false
	for h in ["res://world/", "res://world_dragon/", "res://combat/art/", "res://combat/dragon/"]:   ## play/ 下的脚本多有预载大文件，整目录留
		if path.begins_with(h):
			heavy = true
	return not heavy or FileAccess.get_size(path) < 65536


## 电脑份：手机版贴图是 ASTC，Windows/Linux/Intel Mac 显卡不认（12-18 玩家反馈 Windows 白模、主角成黑块）。
## pipeline/export/pc_textures.gd 先把它们转成 BC7（偏差大的数据图存 RGBA8），结果在 work/pc-tex/index.json；这里按同名替换进电脑份。
func _add_pc_textures() -> void:
	var idx_path := ProjectSettings.globalize_path("res://").path_join("../work/pc-tex/index.json").simplify_path()
	var idx = JSON.parse_string(FileAccess.get_file_as_string(idx_path))
	if not idx is Dictionary or idx.is_empty():
		push_error("kys_export：电脑份缺 BC 贴图（%s），先跑 pipeline/export/pc_textures.gd" % idx_path)
		return
	var n := 0
	for rel in idx:
		var bytes := FileAccess.get_file_as_bytes(idx[rel])
		if bytes.is_empty():
			push_error("kys_export：读不到 " + str(idx[rel]))
			continue
		cooked["res://" + rel] = bytes
		n += 1
	print("kys_export：电脑份换 BC 贴图 %d" % n)
