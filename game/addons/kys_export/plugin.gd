@tool
extends EditorPlugin
## 只在编辑器（含无界面导出）里注册导出插件；游戏运行时不加载本目录（导出预设排除 addons/kys_export/*）
var exporter: EditorExportPlugin

func _enter_tree() -> void:
	exporter = preload("res://addons/kys_export/exporter.gd").new()
	add_export_plugin(exporter)

func _exit_tree() -> void:
	remove_export_plugin(exporter)
	exporter = null
