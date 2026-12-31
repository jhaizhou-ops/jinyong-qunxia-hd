## 杂项工具。
class_name KysUtil
extends RefCounted


static func sign_i(v: int) -> int:
	return 1 if v > 0 else (-1 if v < 0 else 0)


## INI 读取（键名不分大小写，取小写）
static func read_ini_section(text: String, section: String) -> Dictionary:
	var out := {}
	var cur := ""
	for line in text.split("\n"):
		line = line.strip_edges()
		if line.begins_with("[") and line.ends_with("]"):
			cur = line.substr(1, line.length() - 2).strip_edges().to_lower()
		elif cur == section and "=" in line and not line.begins_with(";"):
			var kv := line.split("=", true, 1)
			out[kv[0].strip_edges().to_lower()] = kv[1].strip_edges()
	return out
