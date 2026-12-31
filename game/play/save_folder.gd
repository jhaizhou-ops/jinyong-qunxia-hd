extends RefCounted
## 存档文件夹（2026-12-22，玩家常问存档在哪）：
## - Mac、Windows、Linux：直接打开存档文件夹；iPhone、iPad：打开「檔案」App 里的同一处。拷进拷出都行。
## - 安卓：存档在应用私有目录，系统不许任何文件管理器进去，打不开。改成打包一份到「下載」，还原时从系统选择器挑回来。
##   写「下載」不需要权限（安卓 11 起应用可在那里新建文件）；更老的系统写不进去会如实提示。
## - 鸿蒙移植版：文件夹打不开、选择器也没验证过，不显示。
## 还原只换备份里有的版本（原版、苍龙各算各的），换之前先验货、再把现有存档另备份一份。
const Journal := preload("res://play/inn/journal.gd")
const ROOT := "user://saves"
const STAGE := "user://saves_incoming"
const ASIDE := "user://saves_aside"
const OUT := "金庸群侠小传存档"
const EDITIONS := ["original", "dragon"]
const LIMIT := 256 * 1024 * 1024   ## 选错文件（如 3 GB 的资源包）时不读进内存


## "open" 能直接打开；"zip" 只能备份、还原；"" 不提供
static func mode() -> String:
	match OS.get_name():
		"macOS", "Windows", "Linux", "iOS": return "open"
		"Android": return "zip"
	return ""


static func open() -> bool:
	var dir := ProjectSettings.globalize_path(ROOT)
	DirAccess.make_dir_recursive_absolute(dir)
	return OS.shell_open("shareddocuments://" + dir if OS.get_name() == "iOS" else dir) == OK


static func out_dir() -> String:
	return OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(OUT)


static func _files(dir: String, prefix := "") -> PackedStringArray:
	var out := PackedStringArray()
	if not DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(dir)): return out
	for f in DirAccess.get_files_at(dir):
		out.append(prefix + f)
	for d in DirAccess.get_directories_at(dir):
		out.append_array(_files(dir.path_join(d), prefix + d + "/"))
	return out


static func any() -> bool:
	return not _files(ROOT).is_empty()


## 打包全部存档，返回写好的文件路径；失败返回 ""
static func backup(tag := "", to := "") -> String:
	var files := _files(ROOT)
	if files.is_empty(): return ""
	var tmp := "user://saves_backup.zip"
	var zip := ZIPPacker.new()
	if zip.open(tmp) != OK: return ""
	var good := true
	for f in files:
		var data := FileAccess.get_file_as_bytes(ROOT.path_join(f))
		good = FileAccess.get_open_error() == OK and zip.start_file(f) == OK and zip.write_file(data) == OK and zip.close_file() == OK and good
	good = zip.close() == OK and good
	var bytes := FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	if not good or bytes.is_empty(): return ""
	var dir := to if to != "" else out_dir()
	DirAccess.make_dir_recursive_absolute(dir)
	var t := Time.get_datetime_dict_from_system()
	var path := dir.path_join("%s%s-%04d%02d%02d-%02d%02d%02d.zip" % [OUT, tag, t.year, t.month, t.day, t.hour, t.minute, t.second])
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return ""
	f.store_buffer(bytes)
	f.close()
	return path if FileAccess.get_file_as_bytes(path) == bytes else ""


## 解开并验货，返回备份里能用的版本；现有存档此时没动。不是存档备份就返回空
static func stage(source: String) -> Array:
	_wipe(STAGE)
	var probe := FileAccess.open(source, FileAccess.READ)
	if probe == null or probe.get_length() > LIMIT: return []
	var bytes := probe.get_buffer(probe.get_length())
	probe.close()
	var tmp := "user://saves_restore.zip"   ## 选择器给的是 content:// 地址，先落到自己目录再解
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null: return []
	f.store_buffer(bytes)
	f.close()
	var zip := ZIPReader.new()
	if zip.open(tmp) == OK:
		var name_ok := RegEx.create_from_string("(?:^|/)((?:original|dragon)/(?:inn_\\d_[ab]/)?\\w+\\.(?:bin|idx|json|txt))$")
		for entry in zip.get_files():
			var m := name_ok.search(entry)   ## 只收存档文件；前面多包一层 saves/ 也认（电脑上直接压缩整个文件夹）
			if m == null: continue
			var path := STAGE.path_join(m.get_string(1))
			DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
			var w := FileAccess.open(path, FileAccess.WRITE)
			if w == null: continue
			w.store_buffer(zip.read_file(entry))
			w.close()
		zip.close()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	return EDITIONS.filter(_usable)


## 至少有一格手动记录校验通过，或自动存档齐全
static func _usable(id: String) -> bool:
	var dir := STAGE.path_join(id)
	for i in 3:
		if not Journal.read_slot(dir, i, id).is_empty(): return true
	var idx := FileAccess.get_file_as_bytes(dir + "/ranger.idx") if FileAccess.file_exists(dir + "/ranger.idx") else PackedByteArray()
	if idx.size() != 24: return false
	for k in ["R", "S", "D"]:
		if not FileAccess.file_exists(dir + "/dos11_%s.bin" % k): return false
	return FileAccess.get_size(dir + "/dos11_R.bin") == idx.decode_s32(20)


## 把验过的版本换上；中途失败就把原来的放回去
static func commit(ids: Array) -> bool:
	var abs := func(p: String) -> String: return ProjectSettings.globalize_path(p)
	DirAccess.make_dir_recursive_absolute(abs.call(ROOT))
	for id in ids:
		var live: String = abs.call(ROOT.path_join(id))
		_wipe(ASIDE)
		var had := DirAccess.dir_exists_absolute(live)
		if had and DirAccess.rename_absolute(live, abs.call(ASIDE)) != OK: return false
		if DirAccess.rename_absolute(abs.call(STAGE.path_join(id)), live) != OK:
			if had: DirAccess.rename_absolute(abs.call(ASIDE), live)
			return false
	_wipe(ASIDE)
	_wipe(STAGE)
	return true


static func _wipe(dir: String) -> void:
	var path := ProjectSettings.globalize_path(dir)
	if not DirAccess.dir_exists_absolute(path): return
	for f in DirAccess.get_files_at(path): DirAccess.remove_absolute(path.path_join(f))
	for d in DirAccess.get_directories_at(path): _wipe(path.path_join(d))
	DirAccess.remove_absolute(path)
