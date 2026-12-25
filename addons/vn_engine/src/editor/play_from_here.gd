@tool
class_name VNEnginePlayFromHere
extends RefCounted

const SHORTCUT_SETTING := "vn_engine/play_from_here/shortcut"
const DEFAULT_SHORTCUT := "Ctrl+Alt+P"


static func add_setting() -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	if not settings.has_setting(SHORTCUT_SETTING):
		settings.set_setting(SHORTCUT_SETTING, DEFAULT_SHORTCUT)
	settings.set_initial_value(SHORTCUT_SETTING, DEFAULT_SHORTCUT, false)
	settings.add_property_info({"name": SHORTCUT_SETTING, "type": TYPE_STRING, "hint": PROPERTY_HINT_PLACEHOLDER_TEXT, "hint_string": DEFAULT_SHORTCUT})


static func shortcut_text() -> String:
	return str(EditorInterface.get_editor_settings().get_setting(SHORTCUT_SETTING))


static func is_shortcut(event: InputEvent) -> bool:
	var key: InputEventKey = event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return false
	return _keys(key.as_text_keycode()) == _keys(shortcut_text())


static func _keys(text: String) -> Array:
	var keys: Array = Array(text.to_lower().replace(" ", "").replace("control", "ctrl").split("+", false))
	keys.sort()
	return keys


static func scenario_open() -> bool:
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	return script_editor.is_visible_in_tree() and script_editor.get_current_editor() != null and _open_file(script_editor).get_extension() == "txt"


static func run() -> void:
	var script_editor: ScriptEditor = EditorInterface.get_script_editor()
	var current: ScriptEditorBase = script_editor.get_current_editor()
	var file: String = _open_file(script_editor)
	if current == null or file.get_extension() != "txt":
		_warn("Play from here: open a scenario file in the script editor first.")
		return
	var root: String = VNEngineCastInspector.game_root(file)
	var manifest: VNEngineGameManifest = load(root + "config/game.tres") as VNEngineGameManifest if root != "" else null
	if manifest == null:
		_warn("Play from here: %s is not inside a VN Engine game." % file)
		return
	if not manifest.chapters.any(func(chapter: VNEngineChapterDef) -> bool: return chapter != null and chapter.script_path == file):
		_warn("Play from here: %s is not a chapter of %s." % [file.get_file(), root])
		return
	var scene: String = play_scene(root)
	if scene == "":
		_warn("Play from here: no scene in %s has content_root = \"%s\"." % [root, root])
		return
	var edit: CodeEdit = current.get_base_editor() as CodeEdit
	VNEngineStoryWarp.write_request(file, edit.get_caret_line() + 1)
	EditorInterface.play_custom_scene(scene)


static func play_scene(root: String) -> String:
	for file_name in DirAccess.get_files_at(root):
		if file_name.get_extension() == "tscn" and FileAccess.get_file_as_string(root + file_name).contains("content_root = \"%s\"" % root):
			return root + file_name
	return ""


static func current_file() -> String:
	return _open_file(EditorInterface.get_script_editor())


static func _open_file(script_editor: ScriptEditor) -> String:
	for list in script_editor.find_children("*", "ItemList", true, false):
		var selected: PackedInt32Array = (list as ItemList).get_selected_items()
		if not selected.is_empty() and (list as ItemList).get_item_tooltip(selected[0]).begins_with("res://"):
			return (list as ItemList).get_item_tooltip(selected[0])
	return ""


static func _warn(message: String) -> void:
	EditorInterface.get_editor_toaster().push_toast(message, EditorToaster.SEVERITY_WARNING)
