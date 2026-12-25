class_name VNEngineLiveEdit
extends Node

const POLL_SECONDS := 0.5
const OPEN_LINE_MESSAGE := "vn_engine:open_line"

var runner: VNEngineStoryRunner
var _file: String = ""
var _stamp: int = 0
var _pending: bool = false
var _poll: float = 0.0
var _notice: PanelContainer
var _notice_label: Label
var _notice_tween: Tween


static func anchor_index(old_node: VNEngineStoryNode, new_script: VNEngineStoryScript) -> int:
	if old_node == null or new_script == null or new_script.nodes.is_empty():
		return 0
	var by_id: int = new_script.index_of(old_node.id)
	if by_id != -1 and _same_line(new_script.nodes[by_id], old_node):
		return by_id
	if old_node.text != "":
		var in_base: int = _closest_same(new_script, old_node, true)
		if in_base != -1:
			return in_base
	if by_id != -1:
		return by_id
	if old_node.text != "":
		var anywhere: int = _closest_same(new_script, old_node, false)
		if anywhere != -1:
			return anywhere
	return VNEngineStoryWarp.target_index(new_script, old_node.line)


static func _same_line(a: VNEngineStoryNode, b: VNEngineStoryNode) -> bool:
	return a.text == b.text and a.speaker_id == b.speaker_id


static func _closest_same(script: VNEngineStoryScript, old_node: VNEngineStoryNode, same_base: bool) -> int:
	var best: int = -1
	var best_gap: int = 0
	for i in script.nodes.size():
		var node: VNEngineStoryNode = script.nodes[i]
		if not _same_line(node, old_node) or (same_base and node.base_id != old_node.base_id):
			continue
		var gap: int = absi(node.line - old_node.line)
		if best == -1 or gap < best_gap:
			best = i
			best_gap = gap
	return best


static func last_kept(entries: Array[Dictionary], count: int, node: VNEngineStoryNode, script: VNEngineStoryScript, flags: Dictionary) -> int:
	var known: Dictionary = {}
	for other in script.nodes:
		known[_shown_key(other.speaker_id, VNEngineLocale.text(other.line_id, other.text), flags)] = true
		for choice in other.choices:
			known[_shown_key("", choice.shown_text(), flags)] = true
	var wanted: String = _shown_key(node.speaker_id, VNEngineLocale.text(node.line_id, node.text), flags)
	for i in range(count - 1, -1, -1):
		var key: String = "%s:%s" % [entries[i].get("speaker", ""), entries[i].get("text", "")]
		if String(entries[i].get("file", "")) != script.source_path:
			return -1
		if key == wanted:
			return i
		if known.has(key):
			return -1
	return -1


static func _shown_key(speaker_id: String, text: String, flags: Dictionary) -> String:
	return "%s:%s" % [speaker_id, VNEngineTextMarkup.strip(VNEngineTextMarkup.interpolate(text, flags))]


static func text_line(node: VNEngineStoryNode, source: String) -> int:
	if node == null:
		return 1
	var needle: String = node.text.strip_edges().substr(0, 24)
	if needle == "":
		return node.line
	var lines: PackedStringArray = source.split("\n")
	for i in range(maxi(node.line - 1, 0), mini(lines.size(), node.line + 200)):
		if lines[i].contains(needle):
			return i + 1
	return node.line


func _ready() -> void:
	_build_notice()


func _process(delta: float) -> void:
	if runner == null or runner.script_res == null:
		return
	_poll += delta
	if _poll < POLL_SECONDS:
		return
	_poll = 0.0
	var file: String = runner.script_res.source_path
	if file == "" or not FileAccess.file_exists(file):
		return
	var stamp: int = FileAccess.get_modified_time(file)
	if file != _file:
		_file = file
		_stamp = stamp
		_pending = false
		return
	if stamp != _stamp:
		_stamp = stamp
		_pending = true
	if _pending and runner.can_hot_reload():
		_pending = false
		_reload(file)


const ERROR_COLOR := Color(1.0, 0.45, 0.45)
const WARNING_COLOR := Color(1.0, 0.85, 0.35)
const MAX_WARNINGS := 3


func _reload(file: String) -> void:
	var fresh: VNEngineStoryScript = VNEngineScenarioParser.parse_file(file, runner.flag_list)
	for diag in fresh.diagnostics:
		if diag.severity == VNEngineParseDiagnostic.Severity.ERROR:
			show_notice("%s line %d: %s\nNot reloaded, fix it and save again." % [file.get_file(), diag.line, diag.message], 6.0, ERROR_COLOR)
			return
	if fresh.nodes.is_empty():
		show_notice("%s is empty, not reloaded." % file.get_file(), 4.0, ERROR_COLOR)
		return
	runner.hot_reload(fresh)
	var warnings: PackedStringArray = warning_lines(file)
	if warnings.is_empty():
		show_notice("Reloaded %s" % file.get_file(), 1.5)
	else:
		show_notice("Reloaded %s with warnings:\n%s" % [file.get_file(), "\n".join(warnings)], 6.0, WARNING_COLOR)


static func warning_lines(file: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var issues: Array[Dictionary] = VNEngineScenarioCheck.check_file(file, VNEngineProjectIndex.for_file(file))
	for issue in issues:
		if issue["severity"] != "warning":
			continue
		if out.size() == MAX_WARNINGS:
			out.append("...and more, see the script editor.")
			break
		out.append("line %d: %s" % [issue["line"], issue["message"]])
	return out


func open_current_line() -> void:
	if runner == null or runner.script_res == null:
		return
	var node: VNEngineStoryNode = runner.get_current_node()
	var file: String = runner.script_res.source_path
	if node == null or file == "" or not EngineDebugger.is_active():
		return
	var line: int = text_line(node, FileAccess.get_file_as_string(file) if FileAccess.file_exists(file) else "")
	EngineDebugger.send_message(OPEN_LINE_MESSAGE, [file, line])
	show_notice("Opened %s line %d in the editor" % [file.get_file(), line], 1.5)


func show_notice(text: String, seconds: float, color: Color = Color.WHITE) -> void:
	if _notice == null:
		return
	_notice_label.text = text
	_notice_label.add_theme_color_override("font_color", color)
	_notice.modulate.a = 1.0
	_notice.visible = true
	if _notice_tween != null:
		_notice_tween.kill()
	_notice_tween = create_tween()
	_notice_tween.tween_interval(seconds)
	_notice_tween.tween_property(_notice, "modulate:a", 0.0, 0.3)
	_notice_tween.tween_callback(_notice.hide)


func _build_notice() -> void:
	var layer: CanvasLayer = CanvasLayer.new()
	layer.layer = VNEngineMain.instance().base_layer + 120
	add_child(layer)
	_notice = PanelContainer.new()
	var box: StyleBoxFlat = StyleBoxFlat.new()
	box.bg_color = Color(0, 0, 0, 0.75)
	box.set_content_margin_all(10)
	_notice.add_theme_stylebox_override("panel", box)
	_notice.anchor_left = 1.0
	_notice.anchor_right = 1.0
	_notice.offset_left = -16.0
	_notice.offset_right = -16.0
	_notice.offset_top = 16.0
	_notice.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_notice.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_notice.visible = false
	_notice.theme = ThemeDB.get_default_theme()
	layer.add_child(_notice)
	_notice_label = Label.new()
	_notice_label.add_theme_font_size_override("font_size", 20)
	_notice_label.add_theme_color_override("font_color", Color.WHITE)
	_notice.add_child(_notice_label)
