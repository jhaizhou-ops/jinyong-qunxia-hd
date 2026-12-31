## kys-core 引导：读入一个内容包（原版 / 苍龙逐日……），建立存档、剧情、战斗、菜单、行走模块。纯逻辑，不含节点与绘制。
## 内容包 = 一个数据目录（如 core/data_dos、core/data_dragon），内有：
##   pack.json（id、名称、MODVersion、剧情脚本目录）、kysmod.ini（[system] MODVersion/EXP_RATE，[constant] 各常数）、
##   dos<槽>_R/S/D.bin + ranger.idx（DOS 存档布局）、war.sta、warfld.*、levelup/match/effect/leave.bin、
##   大地图 *.002、talkutf8.txt、names.json。数量（人物、物品、场景、武功）全按数据推算，不写死。
class_name KysCore
extends RefCounted

var save: KysSave
var event: KysEvent
var menu: KysMenu
var map: KysMap
var presenter
var pack := {}          ## pack.json 内容
static var _cache := {}  ## 静态表只按当前内容包读一次；换包时重读


func _init(data_dir: String, p_presenter, slot: int = 0) -> void:
	presenter = p_presenter
	if _cache.get("dir", "") != data_dir:
		_load_static(data_dir)
	pack = _cache["pack"]
	save = KysSave.new()
	KysSave.inst = save
	save.load_files(data_dir, slot)
	event = KysEvent.new(save, presenter)
	KysEvent.inst = event
	event.talk_contents = _cache["talk"]
	event.scripts = _cache["scripts"]
	event.battle_factory = func() -> KysBattle: return KysBattle.new(save, event, presenter)
	menu = KysMenu.new(save, event, presenter)
	map = KysMap.new(save, event, presenter)


static func _ini_int(sec: Dictionary, key: String, def: int) -> int:
	return int(sec.get(key.to_lower(), def))


## 常数：kys-pascal kys_main.pas 的 ReadInteger('constant', 键, 缺省)，键不分大小写
static func _load_constants(dir: String) -> void:
	var ini := FileAccess.get_file_as_string(dir + "/kysmod.ini")
	var sy := KysUtil.read_ini_section(ini, "system")
	var c := KysUtil.read_ini_section(ini, "constant")
	KysEvent.MOD_VERSION = _ini_int(sy, "MODVersion", 0)
	KysBattle.EXP_RATE = float(sy.get("exp_rate", 1.0))
	KysMap.BEGIN_EVENT = _ini_int(c, "BEGIN_EVENT", 691)
	KysMap.BEGIN_SCENE = _ini_int(c, "BEGIN_SCENE", 70)
	KysMap.BEGIN_SX = _ini_int(c, "BEGIN_Sx", 20)
	KysMap.BEGIN_SY = _ini_int(c, "BEGIN_Sy", 19)
	KysEvent.SOFTSTAR_BEGIN_TALK = _ini_int(c, "SOFTSTAR_BEGIN_TALK", 2547)
	KysEvent.SOFTSTAR_NUM_TALK = _ini_int(c, "SOFTSTAR_NUM_TALK", 18)
	KysEvent.MAX_PHYSICAL_POWER = _ini_int(c, "MAX_PHYSICAL_POWER", 100)
	KysBattle.MAX_PHYSICAL_POWER = KysEvent.MAX_PHYSICAL_POWER
	KysEvent.BEGIN_WALKPIC = _ini_int(c, "BEGIN_WALKPIC", 2501)
	KysEvent.MONEY_ID = _ini_int(c, "MONEY_ID", 174)
	KysMenu.BEGIN_LEAVE_EVENT = _ini_int(c, "BEGIN_LEAVE_EVENT", 950)
	KysBattle.MAX_LEVEL = _ini_int(c, "MAX_LEVEL", 30)
	KysBattle.MAX_WEAPON_MATCH = _ini_int(c, "MAX_WEAPON_MATCH", 7)
	KysBattle.MIN_KNOWLEDGE = _ini_int(c, "MIN_KNOWLEDGE", 80)
	KysBattle.MAX_HP = _ini_int(c, "MAX_HP", 999)
	KysBattle.MAX_MP = _ini_int(c, "MAX_MP", 999)
	KysBattle.LIFE_HURT = _ini_int(c, "LIFE_HURT", 10)
	KysBattle.POISON_HURT = _ini_int(c, "POISON_HURT", 10)
	KysBattle.MED_LIFE = _ini_int(c, "MED_LIFE", 4)
	KysBattle.MAX_ADD_PRO = _ini_int(c, "MAX_ADD_PRO", 0)
	KysSave.MAX_ITEM_AMOUNT = _ini_int(c, "MAX_ITEM_AMOUNT", 200)
	KysBattle.MaxProList = {}
	for i in range(43, 59):
		## kys_type.pas 默认 100，第 58 项（左右互搏）默认 1
		KysBattle.MaxProList[i] = _ini_int(c, "MaxProList%d" % i, 1 if i == 58 else 100)


static func _load_scripts(dir: String) -> Dictionary:
	var d := {}
	for i in JSON.parse_string(FileAccess.get_file_as_string(dir + "/index.json")):
		d[int(i)] = load(dir + "/e_%d.gd" % int(i))
	return d


static func _load_static(dir: String) -> void:
	var pk = JSON.parse_string(FileAccess.get_file_as_string(dir + "/pack.json")) if FileAccess.file_exists(dir + "/pack.json") else null
	_cache["pack"] = pk if pk is Dictionary else {"id": "original", "scripts": "res://core/event/scripts"}
	_load_constants(dir)
	var lu := FileAccess.get_file_as_bytes(dir + "/levelup.bin")
	KysBattle.LevelUpList = PackedInt32Array()
	for k in lu.size() / 2:
		KysBattle.LevelUpList.append(lu.decode_s16(k * 2))  ## smallint：60000 读作 -5536，与原文一致
	var mt := FileAccess.get_file_as_bytes(dir + "/match.bin")
	KysBattle.MatchList = []
	for k in KysBattle.MAX_WEAPON_MATCH:
		KysBattle.MatchList.append([mt.decode_s16(k * 6), mt.decode_s16(k * 6 + 2), mt.decode_s16(k * 6 + 4)])
	var ef := FileAccess.get_file_as_bytes(dir + "/effect.bin")
	KysBattle.EffectList = PackedInt32Array()
	for k in ef.size() / 2:
		KysBattle.EffectList.append(ef.decode_s16(k * 2))
	KysMap.load_static(dir)
	var lv := FileAccess.get_file_as_bytes(dir + "/leave.bin")
	KysBattle.LeaveList = PackedInt32Array()
	for k in lv.size() / 2:
		KysBattle.LeaveList.append(lv.decode_s16(k * 2))
	KysBattle.warsta_bytes = FileAccess.get_file_as_bytes(dir + "/war.sta")
	KysBattle.warfld_idx = FileAccess.get_file_as_bytes(dir + "/warfld.idx")
	KysBattle.warfld_grp = FileAccess.get_file_as_bytes(dir + "/warfld.grp")
	var talk := PackedStringArray()
	for line in FileAccess.get_file_as_string(dir + "/talkutf8.txt").split("\n"):
		talk.append(line.replace("\r", ""))
	_cache["talk"] = talk
	_cache["scripts"] = _load_scripts(String(_cache["pack"].get("scripts", "res://core/event/scripts")))
	_cache["dir"] = dir
