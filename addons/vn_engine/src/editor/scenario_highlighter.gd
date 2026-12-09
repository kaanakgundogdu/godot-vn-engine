@tool
class_name VNEngineScenarioHighlighter
extends EditorSyntaxHighlighter

const SETTINGS := "text_editor/theme/highlighting/"
const BLOCKS := ["@if", "@elif", "@else", "@endif"]
const CHOICE_WORDS := ["if", "disabled_if", "once", "hint"]

var _colors: Dictionary = {}
var _speaker_rx := RegEx.create_from_string("^([^\\s:(\\[]+)((?:\\s*(?:\\([^)]*\\)|\\[[^\\]]*\\]))*)\\s*:")
var _word_rx := RegEx.create_from_string("\"[^\"]*\"|-?\\d+(?:\\.\\d+)?|[\\w.]+=|->|[=!<>]=?|\\S+")


func _get_name() -> String:
	return "VN Scenario"


func _get_supported_languages() -> PackedStringArray:
	return PackedStringArray(["txt"])


func _update_cache() -> void:
	var settings: EditorSettings = EditorInterface.get_editor_settings()
	for key: String in ["text", "comment", "keyword", "control_flow_keyword", "symbol", "string", "number", "member_variable", "engine_type", "gdscript/function_definition", "gdscript/annotation"]:
		var color: Variant = settings.get_setting(SETTINGS + key + "_color")
		_colors[key] = color if color is Color else _colors.get("text", Color.WHITE)


static func looks_like_scenario(edit: TextEdit) -> bool:
	var header: bool = false
	var command: bool = false
	for i in mini(edit.get_line_count(), 200):
		var line: String = edit.get_line(i).strip_edges()
		header = header or line.begins_with("#")
		command = command or line.begins_with("@")
	return header and command


func _get_line_syntax_highlighting(line: int) -> Dictionary:
	var text: String = get_text_edit().get_line(line)
	var start: int = text.length() - text.strip_edges(true, false).length()
	var body: String = text.substr(start)
	var spans: Dictionary = {}
	if body.begins_with("//"):
		_paint(spans, start, "comment")
	elif body.begins_with("#"):
		_paint(spans, start, "gdscript/function_definition")
	elif body.begins_with("@"):
		_command(spans, body, start)
	elif body.begins_with("-"):
		_choice(spans, body, start)
	else:
		_dialog(spans, body, start)
	return spans


func _paint(spans: Dictionary, column: int, color: String) -> void:
	spans[column] = {"color": _colors[color]}


func _command(spans: Dictionary, body: String, start: int) -> void:
	var name_end: int = body.find(" ")
	if name_end < 0:
		name_end = body.length()
	var command: String = body.substr(0, name_end)
	_paint(spans, start, "control_flow_keyword" if command in BLOCKS else "keyword")
	for word in _word_rx.search_all(body, name_end):
		var token: String = word.get_string()
		var color: String = "text"
		if token.begins_with("\""):
			color = "string"
		elif token.is_valid_float():
			color = "number"
		elif token.ends_with("="):
			color = "member_variable"
		elif token in ["->", "=", "==", "!=", "<", ">", "<=", ">="]:
			color = "symbol"
		_paint(spans, start + word.get_start(), color)


func _choice(spans: Dictionary, body: String, start: int) -> void:
	_paint(spans, start, "symbol")
	var arrow: int = body.find("->")
	if arrow < 0:
		_text(spans, body, start + 1, 1)
		return
	_text(spans, body.substr(0, arrow), start + 1, 1)
	_paint(spans, start + arrow, "symbol")
	var target_at: int = arrow + 2
	var words: Array[RegExMatch] = _word_rx.search_all(body, target_at)
	for i in words.size():
		var token: String = words[i].get_string()
		var color: String = "text"
		if i == 0:
			color = "gdscript/function_definition"
		elif token in CHOICE_WORDS:
			color = "control_flow_keyword"
		elif token.begins_with("\""):
			color = "string"
		elif token.is_valid_float():
			color = "number"
		elif token in ["=", "==", "!=", "<", ">", "<=", ">="]:
			color = "symbol"
		_paint(spans, start + words[i].get_start(), color)


func _dialog(spans: Dictionary, body: String, start: int) -> void:
	var found: RegExMatch = _speaker_rx.search(body)
	if found == null:
		_text(spans, body, start, 0)
		return
	_paint(spans, start, "engine_type")
	if found.get_string(2) != "":
		_paint(spans, start + found.get_start(2), "member_variable")
	_paint(spans, start + found.get_end() - 1, "symbol")
	_text(spans, body, start, found.get_end())


func _text(spans: Dictionary, body: String, start: int, from: int) -> void:
	_paint(spans, start + from, "text")
	var i: int = from
	while i < body.length():
		var c: String = body[i]
		if c == "{" and body.substr(i, 2) == "{{":
			i += 2
			continue
		if c == "{" or c == "[":
			var close: int = body.find("}" if c == "{" else "]", i)
			if close < 0:
				break
			var tag: String = body.substr(i, close - i + 1)
			_paint(spans, start + i, "member_variable" if tag.begins_with("{$") else ("gdscript/annotation" if c == "{" else "symbol"))
			_paint(spans, start + close + 1, "text")
			i = close + 1
			continue
		i += 1
