@tool
class_name VNEngineScenarioAssist
extends Node

const LINT_DELAY := 0.6
const ERROR_TINT := Color(1.0, 0.25, 0.25, 0.18)
const WARNING_TINT := Color(1.0, 0.8, 0.2, 0.14)
const COMPLETION_PREFIXES: Array[String] = ["@", " ", "$", "(", "[", "{", "=", ">"]

var path: String = ""
var edit: CodeEdit
var issues: Array[Dictionary] = []

var _issues_by_line: Dictionary = {}
var _marked: PackedInt32Array = []
var _gutter: int = -1
var _labels: PackedStringArray = []
var _lint_timer: Timer
var _old_prefixes: Array[String] = []
var _old_enabled: bool = false
var _old_strings: Array[String] = []


static func attach(code_edit: CodeEdit, file: String) -> VNEngineScenarioAssist:
	var assist := VNEngineScenarioAssist.new()
	assist.name = "VNEngineScenarioAssist"
	assist.edit = code_edit
	assist.path = file
	code_edit.add_child(assist)
	return assist


static func find_on(code_edit: CodeEdit) -> VNEngineScenarioAssist:
	return code_edit.get_node_or_null("VNEngineScenarioAssist") as VNEngineScenarioAssist


func _ready() -> void:
	_old_enabled = edit.code_completion_enabled
	_old_prefixes = edit.code_completion_prefixes
	edit.code_completion_enabled = true
	edit.code_completion_prefixes = COMPLETION_PREFIXES
	_old_strings = edit.delimiter_strings
	edit.delimiter_strings = []
	edit.code_completion_requested.connect(_on_completion_requested)
	edit.text_changed.connect(_on_text_changed)
	edit.set_tooltip_request_func(_tooltip)
	_gutter = edit.get_gutter_count()
	edit.add_gutter(_gutter)
	edit.set_gutter_type(_gutter, TextEdit.GUTTER_TYPE_ICON)
	edit.set_gutter_name(_gutter, "vn_engine_issues")
	edit.set_gutter_width(_gutter, int(18 * EditorInterface.get_editor_scale()))
	_lint_timer = Timer.new()
	_lint_timer.one_shot = true
	_lint_timer.wait_time = LINT_DELAY
	_lint_timer.timeout.connect(lint)
	add_child(_lint_timer)
	lint()


func _exit_tree() -> void:
	if edit == null or not is_instance_valid(edit):
		return
	_clear_marks()
	if _gutter != -1 and _gutter < edit.get_gutter_count():
		edit.remove_gutter(_gutter)
	edit.code_completion_requested.disconnect(_on_completion_requested)
	edit.text_changed.disconnect(_on_text_changed)
	edit.code_completion_prefixes = _old_prefixes
	edit.code_completion_enabled = _old_enabled
	edit.delimiter_strings = _old_strings
	edit.set_tooltip_request_func(func(_word: String) -> String: return "")


func index() -> VNEngineProjectIndex:
	return VNEngineProjectIndex.for_file(path)


func lint() -> void:
	var text: String = edit.text
	issues = VNEngineScenarioCheck.check(text, path, index())
	_labels = _node_labels(text)
	_clear_marks()
	_issues_by_line.clear()
	var theme: Theme = EditorInterface.get_editor_theme()
	for issue in issues:
		var row: int = int(issue["line"]) - 1
		if row < 0 or row >= edit.get_line_count():
			continue
		var list: Array = _issues_by_line.get(row, [])
		list.append(issue)
		_issues_by_line[row] = list
	for row: int in _issues_by_line:
		var is_error: bool = _issues_by_line[row].any(func(i: Dictionary) -> bool: return i["severity"] == "error")
		edit.set_line_background_color(row, ERROR_TINT if is_error else WARNING_TINT)
		edit.set_line_gutter_icon(row, _gutter, theme.get_icon(&"StatusError" if is_error else &"StatusWarning", &"EditorIcons"))
		_marked.append(row)


func issues_on(row: int) -> Array:
	return _issues_by_line.get(row, [])


func _clear_marks() -> void:
	for row in _marked:
		if row < edit.get_line_count():
			edit.set_line_background_color(row, Color(0, 0, 0, 0))
			if _gutter != -1:
				edit.set_line_gutter_icon(row, _gutter, null)
	_marked.clear()


func _tooltip(word: String) -> String:
	var pos: Vector2i = edit.get_line_column_at_pos(Vector2i(edit.get_local_mouse_position()), false)
	if pos.y < 0:
		return ""
	var lines: PackedStringArray = []
	for issue in issues_on(pos.y):
		lines.append("%s: %s" % ["Error" if issue["severity"] == "error" else "Warning", issue["message"]])
	var hint: String = hint_for(edit.get_line(pos.y), word)
	if hint != "":
		if not lines.is_empty():
			lines.append("")
		lines.append(hint)
	return "\n".join(lines)


static func hint_for(line: String, word: String) -> String:
	var stripped: String = line.strip_edges()
	word = word.trim_prefix("@")
	if stripped.begins_with("@"):
		var name: String = stripped.substr(1).get_slice(" ", 0)
		if word == name:
			var doc: Dictionary = VNEngineCommandDocs.get_doc(name)
			if not doc.is_empty():
				return "%s\n\n%s\n\nExample: %s" % [doc["syntax"], doc["summary"], doc["example"]]
	elif stripped.begins_with("-") and stripped.contains("->") and VNEngineCommandDocs.CHOICE_WORDS.has(word):
		if stripped.substr(stripped.find("->")).contains(" " + word):
			return "%s: %s" % [word, VNEngineCommandDocs.CHOICE_WORDS[word]]
	return ""


func _on_text_changed() -> void:
	_lint_timer.start()
	if edit.get_caret_count() > 1 or edit.has_selection():
		return
	var line: String = edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	if line.length() > 0 and (_is_word_char(line[line.length() - 1]) or COMPLETION_PREFIXES.has(line[line.length() - 1])) and not suggestions(line).is_empty():
		edit.request_code_completion()


func _on_completion_requested() -> void:
	var line: String = edit.get_line(edit.get_caret_line()).substr(0, edit.get_caret_column())
	for option in suggestions(line):
		edit.add_code_completion_option(option["kind"], option["text"], option["insert"], option.get("color", Color.WHITE))
	edit.update_code_completion_options(true)


func suggestions(before: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var stripped: String = before.strip_edges(true, false)
	if stripped.begins_with("#") or stripped.begins_with("//"):
		return out
	var idx: VNEngineProjectIndex = index()
	var dollar: int = before.rfind("{$")
	if dollar != -1 and not before.substr(dollar).contains("}"):
		_add_values(out, "flag", "", idx)
		return out
	if stripped.begins_with("@"):
		_command_suggestions(out, stripped.substr(1), idx)
		return out
	if stripped.begins_with("-"):
		_choice_suggestions(out, stripped, idx)
		return out
	var colon: int = stripped.find(":")
	if colon == -1:
		_speaker_suggestions(out, stripped, idx)
	else:
		var bracket: int = before.rfind("[")
		var brace: int = before.rfind("{")
		if bracket > before.find(":") and not before.substr(bracket).contains("]"):
			for tag: String in VNEngineCommandDocs.TEXT_TAGS:
				if not VNEngineCommandDocs.BRACE_TAGS.has(tag):
					out.append(_option("[%s]" % tag, tag, CodeEdit.KIND_MEMBER))
		elif brace > before.find(":") and not before.substr(brace).contains("}"):
			for tag in VNEngineCommandDocs.BRACE_TAGS:
				if tag != "$":
					out.append(_option("{%s}" % tag, tag, CodeEdit.KIND_MEMBER))
	return out


func _command_suggestions(out: Array[Dictionary], body: String, idx: VNEngineProjectIndex) -> void:
	var tokens: PackedStringArray = body.split(" ", true)
	if tokens.size() <= 1:
		for name in VNEngineCommandDocs.names():
			out.append(_option("@" + name, name + " ", CodeEdit.KIND_FUNCTION))
		return
	var command: String = tokens[0]
	var partial: String = tokens[tokens.size() - 1]
	var done: PackedStringArray = tokens.slice(1, tokens.size() - 1)
	var char_id: String = done[0] if not done.is_empty() and idx != null and idx.is_character(done[0]) else ""
	var doc: Dictionary = VNEngineCommandDocs.get_doc(command)
	if doc.is_empty():
		return
	var equal: int = partial.find("=")
	if equal != -1:
		var kind: String = String(doc.get("words", {}).get(partial.substr(0, equal + 1), ""))
		_add_values(out, kind, char_id, idx)
		return
	for kind in VNEngineCommandDocs.next_kinds(command, done):
		_add_values(out, kind, char_id, idx)
	for word in VNEngineCommandDocs.keywords(command, done):
		out.append(_option(word, word if word.ends_with("=") else word + " ", CodeEdit.KIND_PLAIN_TEXT))


func _choice_suggestions(out: Array[Dictionary], line: String, idx: VNEngineProjectIndex) -> void:
	var arrow: int = line.find("->")
	if arrow == -1:
		return
	var tokens: PackedStringArray = line.substr(arrow + 2).strip_edges(true, false).split(" ", true)
	if tokens.size() <= 1:
		for label in _labels:
			out.append(_option(label, label, CodeEdit.KIND_CLASS))
		return
	var previous: String = tokens[tokens.size() - 2]
	if previous == "if" or previous == "disabled_if" or ["==", "!=", ">=", "<=", ">", "<", "and", "or", "not"].has(previous):
		_add_values(out, "flag", "", idx)
		return
	var words: Array = VNEngineCommandDocs.CHOICE_WORDS.keys()
	var last: int = -1
	for token in tokens.slice(1, tokens.size() - 1):
		last = maxi(last, words.find(token))
	for word: String in words.slice(last + 1):
		if word == "hint" and not tokens.has("disabled_if"):
			continue
		out.append(_option(word, word + " ", CodeEdit.KIND_PLAIN_TEXT))


func _speaker_suggestions(out: Array[Dictionary], line: String, idx: VNEngineProjectIndex) -> void:
	if idx == null:
		return
	var paren: int = line.find("(")
	var bracket: int = line.find("[")
	if paren != -1 and not line.substr(paren).contains(")"):
		_add_values(out, "expression", line.substr(0, paren).strip_edges(), idx)
		return
	if bracket != -1 and not line.substr(bracket).contains("]"):
		_add_values(out, "animation", "", idx)
		return
	if line.contains(" "):
		return
	for id in idx.cast_ids():
		var shown: String = id.substr(0, 1).to_upper() + id.substr(1)
		out.append(_option(shown + ":", shown + ": ", CodeEdit.KIND_CLASS))


func _add_values(out: Array[Dictionary], kind: String, char_id: String, idx: VNEngineProjectIndex) -> void:
	var values: PackedStringArray = []
	if kind == "node":
		values = _labels
	elif idx != null:
		values = idx.values(kind, char_id)
	elif VNEngineCommandDocs.ENUMS.has(kind):
		values = PackedStringArray(VNEngineCommandDocs.ENUMS[kind])
	var item_kind: int = CodeEdit.KIND_VARIABLE if kind == "flag" or kind == "condition" else CodeEdit.KIND_CONSTANT
	for value in values:
		out.append(_option(value, value + " ", item_kind))


func _option(text: String, insert: String, kind: int) -> Dictionary:
	return {"text": text, "insert": insert, "kind": kind}


static func _node_labels(text: String) -> PackedStringArray:
	var out: PackedStringArray = []
	for raw in text.split("\n"):
		var line: String = raw.strip_edges()
		if not line.begins_with("#"):
			continue
		var body: String = line.substr(1).strip_edges()
		if body.begins_with("id:"):
			body = body.substr(3).strip_edges()
		for label in body.split("|", false):
			label = label.strip_edges()
			if label != "" and not label.contains(" ") and not out.has(label):
				out.append(label)
	return out


static func _is_word_char(c: String) -> bool:
	return c == "_" or (c >= "a" and c <= "z") or (c >= "A" and c <= "Z") or (c >= "0" and c <= "9")
