extends RefCounted
## 安卓大地图防闪退（Beta，12-23）：有机型（如天玑 9400+ 的 K Pad）首启「整理大地圖」时闪退，预热没做完不记标记，次次重开次次闪退，进不了游戏。
## - 画大地图前在 user:// 落一个标记，画稳了才删；下次启动标记还在 = 上次死在这里，记一次、往下降一档：
##   0 档：照常预热，只关抗锯齿（安卓；抗锯齿下雾层读深度要多一道解析，驱动多一处能出错）
##   1 档：不再预热大地图，进图不开阴影   2 档：再关雾层、画得更小
## - 沿途写 user://map_trail.txt，每步即刻落盘，闪退也留得住最后一步；crash_note.gd 会一起交出来。
## 降过的档一直留着（同一台设备驱动不变）；清除应用数据才归零。只在安卓起作用，KYS_MAP_GUARD=1 在电脑上试。
const STATE := "user://map_guard.cfg"
const MARK := "user://map_guard.mark"
const TRAIL := "user://map_trail.txt"
static var _tier := -1

static func on() -> bool:
	return OS.get_name() == "Android" or OS.get_environment("KYS_MAP_GUARD") != ""

## 本次启动用哪一档；第一次问时结算上次的标记
static func tier() -> int:
	if _tier >= 0: return _tier
	_tier = 0
	if not on(): return 0
	var cfg := ConfigFile.new()
	cfg.load(STATE)
	_tier = int(cfg.get_value("map", "tier", 0))
	if FileAccess.file_exists(MARK):
		_tier = mini(2, _tier + 1)
		cfg.set_value("map", "tier", _tier)
		cfg.save(STATE)
		finish()
		note("上次停在大地图这一步，改用第 %d 档" % _tier)
	return _tier

static func begin(what: String) -> void:
	if not on(): return
	tier()
	var f := FileAccess.open(MARK, FileAccess.WRITE)
	if f: f.store_string(what)
	note(what)

static func finish() -> void:
	if FileAccess.file_exists(MARK): DirAccess.remove_absolute(ProjectSettings.globalize_path(MARK))

static func note(what: String) -> void:
	if not on(): return
	var old := FileAccess.file_exists(TRAIL) and FileAccess.get_size(TRAIL) < 65536
	var f := FileAccess.open(TRAIL, FileAccess.READ_WRITE if old else FileAccess.WRITE)
	if f == null: return
	f.seek_end()
	f.store_line("%s [%d档] %s" % [Time.get_datetime_string_from_system(false, true), _tier, what])
