extends RefCounted
## 任务指引（江湖札记 · 舆图标点 · 场景带路）的数据与求值。只读内核状态，不写。
## 步骤表由 work/quest-guide/tools/export_game.py 从 主线步骤-{原版,苍龙}.json 导出；规则与 tools/guide_eval.py 一致（对拍见 work/quest-guide）。
## 选当前步：跳过门槛不成立或已完成的链；做到一半的链优先；链内取最后一个条件成立的步。

const PREFS := "user://quest_guide.cfg"
static var _data := {}
static var _on = null


## 开关：默认关闭（jhz 2026-12-17）。关闭时界面不留任何痕迹
static func enabled() -> bool:
	if _on == null:
		var c := ConfigFile.new()
		_on = c.load(PREFS) == OK and bool(c.get_value("guide", "on", false))
	return _on


static func set_enabled(v: bool) -> bool:
	_on = v
	var c := ConfigFile.new()
	c.set_value("guide", "on", v)
	return c.save(PREFS) == OK


static func data(pack: String) -> Dictionary:
	if not _data.has(pack):
		var path := "res://play/quest/%s.json" % ("dragon" if pack == "dragon" else "original")
		_data[pack] = JSON.parse_string(FileAccess.get_file_as_string(path)) if FileAccess.file_exists(path) else {}
	return _data[pack]


## 当前指引：{} 表示没有（全部完成或没有数据）。否则
## {chain, step, text, scene, map_scene, events, books, total, label}
static var memo := true   ## 无界面核对脚本里帧号不前进，需关掉
static var _memo_frame := -1
static var _memo_key := ""
static var _memo := {}


static func current(pack: String, s: KysSave) -> Dictionary:
	## 同一帧同一存档只算一次（舆图页每帧重绘会调多次）
	var f := Engine.get_process_frames()
	var k := "%s/%d" % [pack, s.get_instance_id()]
	if memo and f == _memo_frame and k == _memo_key:
		return _memo
	_memo = _compute(pack, s)
	_memo_frame = f
	_memo_key = k
	return _memo


static func _compute(pack: String, s: KysSave) -> Dictionary:
	var g := data(pack)
	if g.is_empty():
		return {}
	var live := []
	for ch in g.chains:
		if _c(ch.get("gate", true), s, g) and not _c(ch.done, s, g):
			live.append(ch)
	var pick = null
	for pool in [live.filter(func(ch): return _started(ch, s, g)), live]:
		for ch in pool:
			var cur = null
			for st in ch.steps:
				if _c(st.when, s, g):
					cur = st
			if cur != null:
				pick = [ch, cur]
				break
		if pick != null:
			break
	var prog = g.get("progress")
	var out := {"books": books(s, g), "total": int(prog.total) if prog else 0, "label": str(prog.label) if prog else ""}
	if pick == null:
		return {}
	var st: Dictionary = pick[1]
	out.chain = str(pick[0].name)
	out.chain_id = str(pick[0].id)
	out.step = str(st.id)
	out.text = str(st.text)
	out.scene = int(st.scene) if st.has("scene") else -1
	out.map_scene = int(st.map_scene) if st.has("map_scene") else out.scene
	out.events = _events(st, s, g)
	## 这一步会让人入队，而队伍已满：界面提示先让一位同伴暂别（否则入队不发生，链会断）
	out.team_full = bool(st.get("joins", false)) and s.TeamList.find(-1) < 0
	## 经由场景：目标在子场景里，人还在父场景时先亮父场景里要做的格（如梅莊機關 → 梅莊地牢）
	out.via_scene = int(st.via.scene) if st.has("via") else -1
	out.via_events = st.via.events.map(func(x): return int(x)) if st.has("via") else []
	return out


## 链已开始：起点之后有一步成立。辅助步（pre：挡路人、前置链等插在原步前后的步）不算，第一个非辅助步视为起点——
## 否则插在链头的前置步会把原来的第一步挤到后面，让还没开始的链插队
static func _started(ch: Dictionary, s: KysSave, g: Dictionary) -> bool:
	var first := true
	for st in ch.steps:
		if st.get("pre", false):
			continue
		if first:
			first = false
			continue
		if _c(st.when, s, g):
			return true
	return false


static func _events(st: Dictionary, s: KysSave, g: Dictionary) -> Array:
	var r := []
	if st.has("targets"):
		for t in st.targets:
			if _c(t.when, s, g):
				r.append(int(t.event))
		return r
	var e = st.get("event")
	if e is Array:
		for x in e: r.append(int(x))
	elif e != null:
		r.append(int(e))
	if r.size() <= 1 or not st.has("scene"):
		return r
	## 一步多格：只留此刻还挂着触发脚本的格（做完的格不再亮光圈）
	var sc := int(st.scene)
	var live := []
	for x in r:
		if _live(st.when, sc, x, s, g): live.append(x)
	return live if not live.is_empty() else r


## 事件格 e 此刻是否还是这一步的触发点：when 里本格的正向挂载条件有一条成立；when 没提到本格就看它还挂着任何脚本
static func _live(when, sc: int, e: int, s: KysSave, g: Dictionary) -> bool:
	var conds := []
	_pos_ev(when, sc, e, conds, false)
	if conds.is_empty():
		for f in [2, 3, 4]:
			if s.ddata(sc, e, f) > 0: return true
		return false
	for c in conds:
		if _c(c, s, g): return true
	return false


static func _pos_ev(c, sc: int, e: int, out: Array, neg: bool) -> void:
	if not c is Array: return
	match str(c[0]):
		"ev":
			if not neg and int(c[1]) == sc and int(c[2]) == e and int(c[3]) in [2, 3, 4] and int(c[4]) > 0:
				out.append(c)
		"not": _pos_ev(c[1], sc, e, out, not neg)
		"all", "any":
			for i in range(1, c.size()): _pos_ev(c[i], sc, e, out, neg)


static func books(s: KysSave, g: Dictionary) -> int:
	var n := 0
	for b in g.get("books", []):
		if _item(s, int(b.item)) or _c(b.placed, s, g):
			n += 1
	return n


static func _item(s: KysSave, id: int) -> bool:
	var j := s.ItemNumber.find(id)
	return j >= 0 and s.ItemAmount[j] > 0


static func _cmp(a: int, op: String, b: int) -> bool:
	match op:
		"ge": return a >= b
		"gt": return a > b
		"lt": return a < b
		"le": return a <= b
		"eq": return a == b
	return false


static func _c(c, s: KysSave, g: Dictionary) -> bool:
	if c is bool:
		return c
	if c == null:
		return true
	match str(c[0]):
		"ev": return s.ddata(int(c[1]), int(c[2]), int(c[3])) == int(c[4])
		"item": return _item(s, int(c[1]))
		"team": return s.TeamList.has(int(c[1]))
		"role": return _cmp(int(s.Rrole[int(c[1])].get(str(c[2]))), str(c[3]), int(c[4]))
		"scene_open": return s.Rscene[int(c[1])].EnCondition == 0
		## ["tile", 场景, 层, x, y, 值]：参数顺序照抄剧情脚本 setsubmaplayerdata；用于「拆掉堵路格」这类不留事件痕迹的开门剧情
		"tile": return s.sdata(int(c[1]), int(c[2]), int(c[4]), int(c[3])) == int(c[5])
		"books": return _cmp(books(s, g), str(c[1]), int(c[2]))
		"all":
			for i in range(1, c.size()):
				if not _c(c[i], s, g): return false
			return true
		"any":
			for i in range(1, c.size()):
				if _c(c[i], s, g): return true
			return false
		"not": return not _c(c[1], s, g)
	push_warning("任务指引：不认识的条件 %s" % str(c))
	return false
