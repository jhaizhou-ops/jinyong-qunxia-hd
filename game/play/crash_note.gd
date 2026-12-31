extends RefCounted
## 安卓闪退记录（Beta，12-23）：玩家够不到应用私有目录里的日志，也不会用 adb。每次启动问系统「上次怎么没的」
## （ApplicationExitInfo，安卓 11 起），是闪退、无响应、被杀内存就打一个包到「下載/金庸群侠小传日志」（与运行日志同一处，share_log.gd），弹窗请玩家发来。
## 包里：说明.txt（机型、显卡、退出原因）、大地图足迹、最近几份引擎日志、系统给的崩溃现场（安卓 12 起有原生调用栈，protobuf）。
## 只写本机，不联网。
const Guard := preload("res://play/map_guard.gd")
const SEEN := "user://crash_seen.cfg"
const OUT := "金庸群侠小传日志"
const TRACE := "user://crash_trace.bin"
const REASON := {3: "内存不足被系统结束", 4: "Java 异常", 5: "原生崩溃", 6: "无响应"}

static func check() -> void:
	if OS.get_name() != "Android" or not Engine.has_singleton("AndroidRuntime"): return
	var sdk := int(JavaClassWrapper.wrap("android.os.Build$VERSION").SDK_INT)
	if sdk < 30: return
	var activity = Engine.get_singleton("AndroidRuntime").getActivity()
	if activity == null: return
	var manager = activity.getSystemService("activity")
	var list = manager.getHistoricalProcessExitReasons(activity.getPackageName(), 0, 8)   ## 新的在前
	if list == null: return
	var cfg := ConfigFile.new()
	cfg.load(SEEN)
	var seen := int(cfg.get_value("exit", "stamp", 0))
	## 往前翻几次：闪退之后可能又正常关过、或覆盖安装过；旧版留下的闪退也收得到
	var info = null
	var it = list.iterator()
	while it.hasNext():
		var one = it.next()
		if int(one.getTimestamp()) <= seen: break
		if REASON.has(int(one.getReason())):
			info = one
			break
	if info == null: return
	var why := int(info.getReason())
	var stamp := int(info.getTimestamp())
	cfg.set_value("exit", "stamp", stamp)
	cfg.save(SEEN)
	var trace := _trace(info)
	var text := "记录由 %s 导出（闪退也可能发生在覆盖安装前的旧版）\n机型 %s\n芯片 %s\n系统 安卓 API %d（%s）\n显卡 %s（%s，%s）\n屏幕 %s\n内存 %s\n\n退出原因 %s（%d，状态 %d）\n系统说明 %s\n时间 %s\n退出时占用 %d MB\n崩溃现场 %d 字节\n大地图档位 %d\n" % [
		ProjectSettings.get_setting("application/config/version"), OS.get_model_name(), _chip(sdk), sdk, OS.get_version(),
		RenderingServer.get_video_adapter_name(), RenderingServer.get_video_adapter_api_version(), RenderingServer.get_current_rendering_driver_name(),
		DisplayServer.screen_get_size(), _ram(),
		REASON[why], why, int(info.getStatus()), str(info.getDescription()),
		Time.get_datetime_string_from_unix_time(stamp / 1000 + int(Time.get_time_zone_from_system().bias) * 60, true),
		int(info.getRss()) / 1024, trace.size(), Guard.tier()]
	var path := _pack(text, trace)
	print("kys_crash：", REASON[why], " → ", path)
	if path != "":
		OS.alert("上次遊戲意外關閉了，記錄已存到手機的「下載/%s」資料夾，檔名：\n%s\n\n麻煩把這個檔案發給我們，謝謝！" % [OUT, path.get_file()], "抱歉，上次閃退了")

static func _trace(info) -> PackedByteArray:
	var abs := ProjectSettings.globalize_path(TRACE)
	DirAccess.remove_absolute(abs)
	var src = info.getTraceInputStream()
	if src == null: return PackedByteArray()
	var dst = JavaClassWrapper.wrap("java.io.FileOutputStream").FileOutputStream(abs)
	if dst != null:
		JavaClassWrapper.wrap("android.os.FileUtils").copy(src, dst)
		dst.close()
	src.close()
	var bytes := FileAccess.get_file_as_bytes(TRACE) if FileAccess.file_exists(TRACE) else PackedByteArray()
	DirAccess.remove_absolute(abs)
	return bytes

## 总内存；安卓上 OS.get_memory_info 与 FileAccess 都读不到，借 Java 看 /proc/meminfo 第一行
static func _ram() -> String:
	var f = JavaClassWrapper.wrap("java.io.RandomAccessFile").RandomAccessFile("/proc/meminfo", "r")
	if f == null: return "不明"
	var line := str(f.readLine())
	f.close()
	return line

static func _chip(sdk: int) -> String:
	var build = JavaClassWrapper.wrap("android.os.Build")
	return "%s %s" % [build.SOC_MANUFACTURER, build.SOC_MODEL] if sdk >= 31 else str(build.HARDWARE)

static func _pack(text: String, trace: PackedByteArray) -> String:
	var tmp := "user://crash_note.zip"
	var zip := ZIPPacker.new()
	if zip.open(tmp) != OK: return ""
	var parts := {"说明.txt": text.to_utf8_buffer(), "崩溃现场.pb": trace}
	if FileAccess.file_exists(Guard.TRAIL): parts["大地图足迹.txt"] = FileAccess.get_file_as_bytes(Guard.TRAIL)
	var logs := Array(DirAccess.get_files_at("user://logs")).filter(func(n): return n.ends_with(".log"))
	logs.sort_custom(func(a, b): return FileAccess.get_modified_time("user://logs/" + a) > FileAccess.get_modified_time("user://logs/" + b))
	for n in logs.slice(0, 3):
		var data := FileAccess.get_file_as_bytes("user://logs/" + n)
		parts["日志/" + n] = data.slice(maxi(0, data.size() - 1048576))   ## 只要尾巴
	for n in parts:
		zip.start_file(n)
		zip.write_file(parts[n])
		zip.close_file()
	zip.close()
	var bytes := FileAccess.get_file_as_bytes(tmp)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(tmp))
	var dir := OS.get_system_dir(OS.SYSTEM_DIR_DOWNLOADS).path_join(OUT)
	DirAccess.make_dir_recursive_absolute(dir)
	var path := dir.path_join("闪退记录-%s.zip" % Time.get_datetime_string_from_system().replace(":", "").replace("T", "-"))
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null: return ""
	f.store_buffer(bytes)
	f.close()
	return path
