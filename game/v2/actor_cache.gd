extends RefCounted
## Desktop development cache. Keep preprocessing separate from the source
## model and never use it for the compact asset tier or an exported game.
const DIR:="res://v2/full/actors/"
const MANIFEST:=DIR+"verified.json"
static var manifest:Dictionary={}
static var checked:=false

static func resolve(path:String) -> String:
	if not path.begins_with("res://world/actors/npc_") or not path.ends_with(".glb"):return path
	if not OS.has_feature("editor") or OS.get_environment("V2_CROWD_CACHE")=="0":return path
	if not checked:
		checked=true
		if FileAccess.file_exists(MANIFEST):
			var data=JSON.parse_string(FileAccess.get_file_as_string(MANIFEST))
			if data is Dictionary:manifest=data
	if not manifest.has(path):return path
	var item=manifest[path]
	if not item is Array or item.size()!=5 or not item[1] is String or not item[1].begins_with("res://.godot/imported/"):return path
	var local:=DIR+path.get_file().get_basename()+".scn"
	if item[0]!=local or not FileAccess.file_exists(local):return path
	if FileAccess.get_modified_time(item[1])!=int(item[2]) or FileAccess.get_modified_time(path)!=int(item[3]) or FileAccess.get_modified_time(path+".import")!=int(item[4]):return path
	return local
