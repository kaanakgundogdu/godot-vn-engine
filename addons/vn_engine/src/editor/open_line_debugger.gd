@tool
class_name VNEngineOpenLineDebugger
extends EditorDebuggerPlugin


func _has_capture(capture: String) -> bool:
	return capture == "vn_engine"


func _capture(message: String, data: Array, _session_id: int) -> bool:
	if message != VNEngineLiveEdit.OPEN_LINE_MESSAGE or data.size() < 2:
		return false
	open_file.call_deferred(String(data[0]), int(data[1]))
	return true


static func open_file(path: String, line: int) -> void:
	if not FileAccess.file_exists(path):
		return
	var dock: FileSystemDock = EditorInterface.get_file_system_dock()
	dock.navigate_to_path(path)
	await dock.get_tree().process_frame
	if not _activate(dock, path):
		push_warning("VN Engine: could not open %s in the script editor." % path)
		return
	await dock.get_tree().process_frame
	EditorInterface.set_main_screen_editor("Script")
	EditorInterface.get_script_editor().goto_line(maxi(line - 1, 0))
	var window: Window = EditorInterface.get_base_control().get_window()
	DisplayServer.window_move_to_foreground(window.get_window_id())
	window.grab_focus()


static func _activate(dock: FileSystemDock, path: String) -> bool:
	for list: ItemList in dock.find_children("*", "ItemList", true, false):
		if not list.is_visible_in_tree():
			continue
		for i in list.item_count:
			if list.is_selected(i) and String(list.get_item_metadata(i)) == path:
				list.item_activated.emit(i)
				return true
	for tree: Tree in dock.find_children("*", "Tree", true, false):
		var item: TreeItem = tree.get_selected()
		if tree.is_visible_in_tree() and item != null and String(item.get_metadata(0)) == path:
			tree.item_activated.emit()
			return true
	return false
