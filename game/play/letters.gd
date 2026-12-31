extends RefCounted
## 简体字开关（jhz 2026-12-21：默认繁体，选单里留简体开关）。文案、存档、代码判断全是繁体，不动；
## 字体 wenkai.ttf 里带「简体字形」特性 smpl（pipeline/font/add_simplified.py 写进去的），开了就把同一串字画成简体。
## 全游戏的字都出自这一份字体资源（各处加粗、收字距的 FontVariation 也以它为底），开在它身上处处生效。
## 画在贴图里的字（旗、匾、碑）不变。记在 user://folio.cfg 的 view/simplified。
const PREFS := "user://folio.cfg"
static var font: FontFile = load("res://fonts/wenkai.ttf")


static func simplified() -> bool:
	return not font.opentype_feature_overrides.is_empty()


static func set_simplified(on: bool, tree: SceneTree = null) -> void:
	if on == simplified():return
	font.opentype_feature_overrides = {TextServerManager.get_primary_interface().name_to_tag("smpl"): 1} if on else {}
	font.fallbacks = font.fallbacks   ## 只改特性引擎不通知界面，已排好的按钮、标签和字形缓存还是旧的；重设后备字体会清缓存并通知重排
	if tree == null:return
	for node in tree.root.find_children("*", "CanvasItem", true, false):   ## 自绘的界面不会自己发现字体变了
		node.queue_redraw()


## 启动时按上次的选择开（启动页、游戏各调一次）
static func restore(prefs_path := PREFS) -> void:
	var prefs := ConfigFile.new()
	if prefs.load(prefs_path) == OK:
		set_simplified(bool(prefs.get_value("view", "simplified", false)))
