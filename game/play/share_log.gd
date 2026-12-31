extends Logger
## 安卓运行日志（12-23）：引擎日志在应用私有目录，玩家找不到，也不会用 adb。每次启动在「下載/金庸群侠小传日志」新建一份 txt，
## 边玩边写、每行即刻落盘，卡死或闪退也留得住最后一行；玩家用「檔案」App 找到就能直接发来。闪退记录（crash_note.gd）放同一个文件夹。
## 「下載」写不进去（安卓 10 及更早没给权限）时退到 Android/data/<包名>/files/Download，那里不要权限，老系统的文件管理器进得去。
## 只写本机，不联网。别的系统不用：iPhone、iPad 在「檔案」App 里看得到 logs，电脑上能直接打开。
## 电脑上验证：KYS_SHARE_LOG=<目录>
const FOLDER := "金庸群侠小传日志"
const PREFIX := "运行日志-"
const KEEP := 6
const LIMIT := 4 * 1024 * 1024   ## 单份上限，写满就停
const REPEAT := [20, 200]        ## 同一条报错最多记 20 次，同一处（内容不同）最多 200 次：每帧都报的错会刷满文件

static var _live: Logger = null

var path := ""
var _file: FileAccess
var _lock := Mutex.new()
var _size := 0
var _count := {}


static func start() -> void:
	var test := OS.get_environment("KYS_SHARE_LOG")
	if _live != null or (OS.get_name() != "Android" and test == ""): return
	var dirs := [test] if test != "" else [
		OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(FOLDER), OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS, false).path_join(FOLDER)]
	for dir: String in dirs:
		var one: Logger = new()
		if one._open(dir):
			_live = one
			OS.add_logger(one)
			print("kys_log：", one.path)
			return
	print("kys_log：「下載」寫不進去，沒有另存日誌")


func _open(dir: String) -> bool:
	DirAccess.make_dir_recursive_absolute(dir)
	path = dir.path_join(PREFIX + Time.get_datetime_string_from_system().replace("-", "").replace(":", "").replace("T", "-") + ".txt")
	_file = FileAccess.open(path, FileAccess.WRITE)
	if _file == null: return false
	_put(_head())
	if _file.get_error() != OK: return false
	var old := Array(DirAccess.get_files_at(dir)).filter(func(n): return n.begins_with(PREFIX))
	old.sort()   ## 名字带时间，字典序就是先后
	for n in old.slice(0, maxi(0, old.size() - KEEP)): DirAccess.remove_absolute(dir.path_join(n))
	return true


func _head() -> String:
	var text := "金庸群侠小传 %s\n时间 %s\n机型 %s\n系统 %s %s\n" % [ProjectSettings.get_setting("application/config/version"),
		Time.get_datetime_string_from_system(false, true), OS.get_model_name(), OS.get_name(), OS.get_version()]
	if OS.get_name() == "Android" and Engine.has_singleton("AndroidRuntime"):
		var note := preload("res://play/crash_note.gd")
		var activity = Engine.get_singleton("AndroidRuntime").getActivity()
		var info = activity.getPackageManager().getPackageInfo(activity.getPackageName(), 0)
		var sdk := int(JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT)
		## 编号：同一版本号换过包时靠它分新旧。Java 对象的字段读不到（versionCode 恒为 0），只能调方法，安卓 9 起才有
		text += "安装包编号 %s\n芯片 %s\n内存 %s\n" % [str(info.getLongVersionCode()) if info != null and sdk >= 28 else "不明", note._chip(sdk), note._ram()]
	return text + "显卡 %s（%s，%s）\n屏幕 %s\n引擎 %s\n\n" % [RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(),
		RenderingServer.get_current_rendering_driver_name(), DisplayServer.screen_get_size(), Engine.get_version_info().string]


## 会从任何线程调进来
func _put(text: String) -> void:
	_lock.lock()
	if _file != null and _size < LIMIT:
		var data := text.to_utf8_buffer()
		_size += data.size()
		_file.store_buffer(data)
		if _size >= LIMIT: _file.store_string("\n（日志满 4 MB，后面不再记）\n")
		_file.flush()
	_lock.unlock()


func _log_message(message: String, _error: bool) -> void:
	_put(Time.get_time_string_from_system() + " " + message)


func _log_error(function: String, file: String, line: int, code: String, rationale: String, _notify: bool, kind: int, traces: Array[ScriptBacktrace]) -> void:
	var spot := "%s:%d" % [file, line]
	var what := rationale if rationale != "" else code
	var tail := ""
	_lock.lock()
	var keys := [spot + what, spot]
	for i in 2:
		var n: int = _count.get(keys[i], 0) + 1
		if n > REPEAT[i]:
			_lock.unlock()
			return
		_count[keys[i]] = n
		if n == REPEAT[i]: tail = "   （%s已报 %d 次，后面不再记）\n" % [["这一条", "这一处"][i], n]
	_lock.unlock()
	var text := "%s %s: %s\n   at: %s (%s)\n" % [Time.get_time_string_from_system(), ["ERROR", "WARNING", "SCRIPT ERROR", "SHADER ERROR"][kind], what, function, spot]
	for t in traces:
		if t.get_frame_count() > 0: text += t.format(3) + "\n"
	_put(text + tail)
