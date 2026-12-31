## 外置资源包：找包、认包、挂包（外置资源包线，2026-12-18）。
## App 本体只带引擎、本目录、字体和片头；其余内容在资源包（单个 .pck）里，启动时挂上后再进 res://play/game.tscn。
## 认包靠包内清单 res://kys_pack.json（导出插件 addons/kys_export 写入），不靠文件名：玩家改名也认得。
##   {"game":"kyshd","kind":"main"|"patch","flavor":"mobile"|"pc","version":"1.0.0","base":"<补丁所依的主包版本>"}
## 清单直接读 PCK 目录取出，不挂包：放错份的包不会先盖进 res://。
## 两份主包：手机份（ASTC，给 iOS、安卓、Apple 芯片 Mac）、电脑份（BC，给 Windows、Linux、Intel 芯片 Mac）。
## 补丁：同一份、base 等于主包版本的补丁按版本号排好，新补丁的文件优先于旧补丁和主包（见 mount；补丁都是相对「主包+更早补丁」导出的）。
## App 自带的文件始终优先于资源包和补丁：资源包只补 App 没有的文件。
extends RefCounted

const GAME := "kyshd"
const NAME := "金庸群侠小传"
const MANIFEST := "kys_pack.json"
const ARCHIVES := ["zip", "7z", "rar", "tar", "gz", "xz", "bz2"]
const PARTIAL := ["crdownload", "part", "download", "tmp", "partial"]   ## 浏览器没下载完的临时文件
const PICKED := "user://picked_packs.cfg"   ## 安卓文件选择器选过的包（下次启动照样读）


## 本平台放包的位置（按优先顺序）
static func search_dirs() -> PackedStringArray:
	var out := PackedStringArray()
	var exe := OS.get_executable_path()
	match OS.get_name():
		"macOS":
			out.append(app_parent_dir())
			out.append(OS.get_data_dir().path_join(NAME))   ## ~/Library/Application Support/金庸群侠小传
		"iOS":
			out.append(OS.get_user_data_dir())   ## 即 App 的 Documents：「文件」App 里的「我的 iPhone › 金庸群侠小传」
		"Android":
			out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))
			out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).get_base_dir())   ## 手机存储根目录：玩家常直接放在最外层（12-20 玩家反馈）
			for p in picked_paths():   ## 手动选过的包所在的文件夹：补丁放在它旁边也认
				if p.begins_with("/") and not out.has(p.get_base_dir()):
					out.append(p.get_base_dir())
		"OpenHarmony":   ## 鸿蒙移植版：导入页把选中的资源包复制进应用目录，经环境变量 GODOT_ASSET_PACK 传进来（鸿蒙开发者 12-19）
			var pack := OS.get_environment("GODOT_ASSET_PACK")
			if pack != "":
				out.append(pack.get_base_dir() if pack.get_extension() != "" else pack)
			out.append(OS.get_user_data_dir())
		"Windows":
			if not temp_run():out.append(exe.get_base_dir())   ## 从临时目录运行时那里每次都是新的空目录，不找
			out.append(OS.get_data_dir().path_join(NAME))   ## %APPDATA%\金庸群侠小传：固定位置，免解压也找得到
			out.append(OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS))   ## 用户「下载」文件夹：浏览器默认存这里
		_:
			out.append(exe.get_base_dir())
	return out


## Windows 在资源管理器里直接双击压缩包里的 exe（没解压）时，会把它解到 %TEMP% 下一个新目录运行，每次都不同，
## 旁边放不了资源包（12-20 玩家反馈）。认法：exe 在 AppData/Local/Temp 或 TEMP/TMP 指的目录下，或路径里有「.zip」那一层
static func temp_run() -> bool:
	return OS.get_name() == "Windows" and in_temp(OS.get_executable_path(), [OS.get_environment("TEMP"), OS.get_environment("TMP")])


static func in_temp(exe_path: String, temps: Array) -> bool:
	var exe := exe_path.replace("\\", "/").to_lower()
	if exe.contains("/appdata/local/temp/") or exe.contains(".zip/"):
		return true
	for v in temps:
		var t: String = str(v).replace("\\", "/").to_lower().trim_suffix("/")
		if t != "" and exe.begins_with(t + "/"):
			return true
	return false


## macOS：.app 所在的文件夹（可执行文件在 X.app/Contents/MacOS/X）
static func app_parent_dir() -> String:
	return app_bundle().get_base_dir()


static func app_bundle() -> String:
	var exe := OS.get_executable_path()
	var i := exe.find(".app/Contents/MacOS/")
	return exe.substr(0, i + 4) if i >= 0 else exe.get_base_dir()


## macOS 在「下载」里直接双击未签名 App 时，会把它搬到只读的临时位置运行（App Translocation），旁边的文件一概看不到
static func translocated() -> bool:
	return OS.get_name() == "macOS" and OS.get_executable_path().contains("/AppTranslocation/")


## 本机该读哪一份：手机系统和 Apple 芯片 Mac 读手机份，其余读电脑份
static func preferred_flavor() -> String:
	if OS.has_feature("mobile") or (OS.get_name() == "macOS" and OS.has_feature("arm64")):
		return "mobile"
	return "pc"


## 显卡能不能读这一份的贴图（导出时 .import 只留该份的格式：手机份 astc，电脑份 bptc/s3tc）
static func supports(flavor: String) -> bool:
	var pretend := OS.get_environment("KYS_GPU_FORMATS")   ## 验证用：假装显卡只认这些格式（如 "astc" 模拟 iPhone），正式运行不设
	if pretend != "":
		return pretend.contains("astc") if flavor == "mobile" else (pretend.contains("s3tc") and pretend.contains("bptc"))
	if flavor == "mobile":
		return OS.has_feature("astc")
	return OS.has_feature("s3tc") and OS.has_feature("bptc")


## 缺 BC 贴图的电脑份：12-19 首发 v1.0.0 和 12-21 首发 v1.1.0 的贴图还是 ASTC，Windows/Linux/Intel Mac 上地面、草木发白；
## 修正版沿用同名同版本号，只能按清单里的制作时间（built，UTC）认：早于修正版的就是坏包。显卡认 ASTC 的机器照样能用，不算坏
const PC_FIXED := {"1.0.0": "2026-12-19T08:20:46", "1.1.0": "2026-12-21T09:04:13"}

static func defective(m: Dictionary) -> bool:
	var built: String = m.get("built", "")
	return m.get("flavor", "") == "pc" and built != "" and built < str(PC_FIXED.get(m.get("version", ""), "")) and not supports("mobile")


static func flavor_name(flavor: String) -> String:
	return "手機份" if flavor == "mobile" else "電腦份"


## 读 PCK 目录里的 kys_pack.json；不是 PCK、不是本游戏的包、文件不完整都返回 {}
static func read_manifest(path: String) -> Dictionary:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null or f.get_length() < 96:
		return {}
	if f.get_32() != 0x43504447:   ## "GDPC"
		return {}
	var version := f.get_32()
	f.get_32(); f.get_32(); f.get_32()   ## 引擎版本号
	var flags := f.get_32()
	if flags & 1:   ## 目录加密：不是我们出的包
		return {}
	var file_base := f.get_64()
	if version >= 3:
		var dir_offset := f.get_64()
		if dir_offset + 4 > f.get_length():
			return {}
		f.seek(dir_offset)
	else:
		f.seek(f.get_position() + 64)
	var count := f.get_32()
	if count <= 0 or count > 2000000:
		return {}
	for i in count:
		var n := f.get_32()
		if n <= 0 or n > 4096 or f.eof_reached():
			return {}
		var raw := f.get_buffer(n)
		var z := raw.find(0)
		var p := (raw if z < 0 else raw.slice(0, z)).get_string_from_utf8().trim_prefix("res://")
		var ofs := f.get_64()
		var size := f.get_64()
		f.get_buffer(16)   ## md5
		var fl := f.get_32() if version >= 2 else 0
		if p == MANIFEST and fl & 4:   ## 差量存的清单读不出（导出预设已把它排除在差量编码外）
			return {}
		if p == MANIFEST:
			if file_base + ofs + size > f.get_length() or size > 65536:
				return {}
			f.seek(file_base + ofs)
			var m = JSON.parse_string(f.get_buffer(size).get_string_from_utf8())
			if m is Dictionary and m.get("game", "") == GAME:
				m["path"] = path
				return m
			return {}
	return {}


## 手动选的文件读不出清单时，看开头几个字节说明它是什么："unreadable" 打不开、"archive" 压缩包、"damaged" 是资源包但不完整、"foreign" 别的文件
static func why_not(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	if f == null:
		return "unreadable"
	var head := f.get_buffer(6).hex_encode()
	if head.begins_with("47445043"):   ## "GDPC"
		return "damaged"
	for magic in ["504b0304", "377abcaf", "52617221", "1f8b", "fd377a58"]:   ## zip、7z、rar、gz、xz
		if head.begins_with(magic):
			return "archive"
	return "foreign"


## 版本号比较："1.0.10" > "1.0.9"
static func version_cmp(a: String, b: String) -> int:
	var x := a.split(".")
	var y := b.split(".")
	for i in maxi(x.size(), y.size()):
		var p := int(x[i]) if i < x.size() else 0
		var q := int(y[i]) if i < y.size() else 0
		if p != q:
			return -1 if p < q else 1
	return 0


static func picked_paths() -> PackedStringArray:
	var c := ConfigFile.new()
	if c.load(PICKED) != OK:
		return PackedStringArray()
	return PackedStringArray(c.get_value("packs", "paths", []))


static func forget_picked(paths: PackedStringArray) -> void:
	var keep := PackedStringArray()
	for p in picked_paths():
		if not p in paths:
			keep.append(p)
	var c := ConfigFile.new()
	c.set_value("packs", "paths", keep)
	c.save(PICKED)


static func remember_picked(path: String) -> void:
	var paths := picked_paths()
	if not paths.has(path):
		paths.append(path)
	var c := ConfigFile.new()
	c.set_value("packs", "paths", paths)
	c.save(PICKED)


## 扫一遍各位置，给出启动方案：
##   main      选中的主包清单（{} = 没有可用主包）
##   patches   要按顺序叠加的补丁清单
##   wrong     放错份的主包清单（本机显卡读不了）
##   archives  看起来是资源包的压缩文件（提示先解压）
##   partial   没下载完的文件
##   broken    .pck 但读不出清单（多半没下载完整或不是本游戏的包）
static func scan(extra_paths: PackedStringArray = PackedStringArray()) -> Dictionary:
	var files := PackedStringArray()
	for d in search_dirs():
		var da := DirAccess.open(d)
		if da == null:
			continue
		for name in da.get_files():
			files.append(d.path_join(name))
	var picked := picked_paths()
	var gone := PackedStringArray()
	for p in picked + extra_paths:
		if files.has(p):
			continue
		if p in picked and read_manifest(p).is_empty():   ## 选过的包被删了、或 content:// 授权过期：悄悄忘掉，不当坏包提示
			gone.append(p)
			continue
		files.append(p)
	if not gone.is_empty():
		forget_picked(gone)
	var mains := []
	var patches := []
	var r := {"main": {}, "patches": [], "wrong": [], "archives": [], "partial": [], "broken": [], "files": files.size()}
	for p in files:
		var ext := p.get_extension().to_lower()
		var low := p.get_file().to_lower()
		## 玩家手动选的一律按内容认：选择器给的 content:// 地址可能只有编号、没有后缀（12-26 vivo 玩家选了三次都没反应）
		if ext == "pck" or p in picked or p in extra_paths:
			var m := read_manifest(p)
			if m.is_empty():
				r.broken.append(p)
			elif m.get("kind") == "patch":
				patches.append(m)
			elif supports(m.get("flavor", "")):
				mains.append(m)
			else:
				r.wrong.append(m)
		elif ext in PARTIAL and low.contains(".pck"):
			r.partial.append(p)
		elif ext in ARCHIVES and _looks_like_pack_archive(p):
			r.archives.append(p)
	if mains.is_empty():
		return r
	var want := preferred_flavor()
	mains.sort_custom(func(a, b):
		if defective(a) != defective(b):   ## 好包在前：新旧同名的两份都在时不读坏的
			return defective(b)
		if (a.flavor == want) != (b.flavor == want):
			return a.flavor == want
		var newer := version_cmp(a.version, b.version)
		if newer == 0:   ## 同一版两处都有：真实路径在前，content:// 每开一次文件都要绕系统一圈
			return a.path.begins_with("/") and not b.path.begins_with("/")
		return newer > 0)
	var main: Dictionary = mains[0]
	r.main = main
	var use := patches.filter(func(m): return m.flavor == main.flavor and m.get("base", "") == main.version)
	use.sort_custom(func(a, b): return version_cmp(a.version, b.version) < 0)
	r.patches = use
	return r


## 压缩文件里有 .pck，或文件名像本游戏资源包
static func _looks_like_pack_archive(p: String) -> bool:
	var low := p.get_file().to_lower()
	if low.contains("kyshd") or low.contains(NAME) or low.contains("金庸") or low.contains("pck"):
		return true
	if p.get_extension().to_lower() == "zip":
		var z := ZIPReader.new()
		if z.open(p) == OK:
			for f in z.get_files():
				if f.to_lower().ends_with(".pck"):
					z.close()
					return true
			z.close()
	return false


## 按方案挂包。返回出错的文件路径，"" = 全部成功
## App 优先（jhz 12-19 重切：代码、数据、界面在 App，资源包只放大件）：每个包都以「不覆盖已有文件」挂上（replace_files=false），
## 补丁从新到旧先挂、主包最后挂，同一路径先到先得 → App 自带的 > 新补丁 > 旧补丁 > 主包。
## 这样资源包里旧的脚本类表、UID 表、片头等一律盖不掉 App 的；也因此资源包补丁不用差量编码（差量要求从旧到新叠）
static func mount(plan: Dictionary) -> String:
	var order: Array = plan.patches.duplicate()
	order.reverse()
	order.append(plan.main)
	for m in order:
		if not ProjectSettings.load_resource_pack(m.path, false):
			return m.path
	return ""


## 测试截图（launcher.gd 的 --shot）：存一张画面后退出
static func shoot(t: Timer, out: String) -> void:
	await RenderingServer.frame_post_draw
	t.get_tree().root.get_texture().get_image().save_png(out)
	print("kys_launcher：截图 ", out)
	t.get_tree().quit()
