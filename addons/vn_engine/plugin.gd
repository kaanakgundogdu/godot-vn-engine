@tool
extends EditorPlugin

const VNEngineExportPluginScript := preload("res://addons/vn_engine/src/editor/vn_export_plugin.gd")
const MainScreenScene := preload("res://addons/vn_engine/src/editor/main_screen.tscn")
const ICON := preload("res://addons/vn_engine/src/icons/vn_engine_main.png")
const TRANSLATIONS_MENU := "VN Engine: Update translations"

var _export_plugin: EditorExportPlugin
var _main_screen: Control


func _enter_tree() -> void:
	_export_plugin = VNEngineExportPluginScript.new()
	add_export_plugin(_export_plugin)
	add_tool_menu_item(TRANSLATIONS_MENU, _update_translations)
	_main_screen = MainScreenScene.instantiate()
	EditorInterface.get_editor_main_screen().add_child(_main_screen)
	_make_visible(false)


func _exit_tree() -> void:
	remove_tool_menu_item(TRANSLATIONS_MENU)
	remove_export_plugin(_export_plugin)
	_export_plugin = null
	_main_screen.queue_free()
	_main_screen = null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _main_screen != null:
		_main_screen.visible = visible


func _get_plugin_name() -> String:
	return "VN Engine"


func _get_plugin_icon() -> Texture2D:
	return ICON


func _update_translations() -> void:
	VNEngineTranslationBuilder.update(VNEngineTranslationBuilder.find_content_roots())
