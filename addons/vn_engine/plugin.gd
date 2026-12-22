@tool
extends EditorPlugin

const VNEngineExportPluginScript := preload("res://addons/vn_engine/src/editor/vn_export_plugin.gd")
const MainScreenScene := preload("res://addons/vn_engine/src/editor/main_screen.tscn")
const ICON := preload("res://addons/vn_engine/src/icons/vn_engine_main.png")
const TRANSLATIONS_MENU := "VN Engine: Update translations"
const PLAY_FROM_HERE_MENU := "VN Engine: Play from here"

var _export_plugin: EditorExportPlugin
var _main_screen: Control
var _highlighter: VNEngineScenarioHighlighter
var _cast_inspector: VNEngineCastInspector
var _open_line: VNEngineOpenLineDebugger


func _enter_tree() -> void:
	_export_plugin = VNEngineExportPluginScript.new()
	add_export_plugin(_export_plugin)
	add_tool_menu_item(TRANSLATIONS_MENU, _update_translations)
	VNEnginePlayFromHere.add_setting()
	add_tool_menu_item(PLAY_FROM_HERE_MENU, VNEnginePlayFromHere.run)
	_highlighter = VNEngineScenarioHighlighter.new()
	EditorInterface.get_script_editor().register_syntax_highlighter(_highlighter)
	get_tree().node_added.connect(_on_node_added)
	_color_scenarios.call_deferred()
	_cast_inspector = VNEngineCastInspector.new()
	add_inspector_plugin(_cast_inspector)
	_open_line = VNEngineOpenLineDebugger.new()
	add_debugger_plugin(_open_line)
	_main_screen = MainScreenScene.instantiate()
	EditorInterface.get_editor_main_screen().add_child(_main_screen)
	_make_visible(false)


func _exit_tree() -> void:
	remove_tool_menu_item(TRANSLATIONS_MENU)
	remove_tool_menu_item(PLAY_FROM_HERE_MENU)
	remove_export_plugin(_export_plugin)
	_export_plugin = null
	_main_screen.queue_free()
	_main_screen = null
	get_tree().node_added.disconnect(_on_node_added)
	EditorInterface.get_script_editor().unregister_syntax_highlighter(_highlighter)
	_highlighter = null
	remove_inspector_plugin(_cast_inspector)
	_cast_inspector = null
	remove_debugger_plugin(_open_line)
	_open_line = null


func _input(event: InputEvent) -> void:
	if VNEnginePlayFromHere.is_shortcut(event) and VNEnginePlayFromHere.scenario_open():
		get_viewport().set_input_as_handled()
		VNEnginePlayFromHere.run()


func _get_unsaved_status(for_scene: String) -> String:
	var page: Node = _characters_page()
	if for_scene != "" or page == null or page.unsaved_names().is_empty():
		return ""
	return "VN Engine: %s not saved on the Characters page. Save before closing?" % ", ".join(page.unsaved_names())


func _save_external_data() -> void:
	var page: Node = _characters_page()
	if page != null and not page.unsaved_names().is_empty():
		page.save_all()


func _characters_page() -> Node:
	return _main_screen.find_child("Characters", true, false) if _main_screen != null else null


func _has_main_screen() -> bool:
	return true


func _make_visible(visible: bool) -> void:
	if _main_screen != null:
		_main_screen.visible = visible


func _get_plugin_name() -> String:
	return "VN Engine"


func _get_plugin_icon() -> Texture2D:
	return ICON


func _on_node_added(node: Node) -> void:
	if node is ScriptEditorBase:
		_color_scenarios.call_deferred()


func _color_scenarios() -> void:
	for editor in EditorInterface.get_script_editor().get_open_script_editors():
		var edit := editor.get_base_editor() as TextEdit
		if edit != null and edit.syntax_highlighter != null and edit.syntax_highlighter.get_class() == "EditorPlainTextSyntaxHighlighter" and VNEngineScenarioHighlighter.looks_like_scenario(edit):
			edit.syntax_highlighter = VNEngineScenarioHighlighter.new()


func _update_translations() -> void:
	VNEngineTranslationBuilder.update(VNEngineTranslationBuilder.find_content_roots())
