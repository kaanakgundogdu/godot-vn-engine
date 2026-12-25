@tool
extends VBoxContainer

signal game_picked(root: String)

const Docs := preload("res://addons/vn_engine/src/core/commands/command_docs.gd")

const KINDS := {
	"character": "a character id from config/characters/",
	"expression": "an expression that has an image for that character",
	"outfit": "an outfit of that character",
	"pose": "a pose of that character",
	"shot": "how close the character is drawn: %s",
	"extra": "an extra of that character, like glasses",
	"position": "a place on screen: %s, a number from 0 to 1, or a position your game adds",
	"transition": "one of %s",
	"sprite_transition": "one of %s",
	"screen_transition": "one of %s",
	"chapter_transition": "one of %s",
	"background": "a file name in the background folder, without the extension",
	"cg": "a file name in the CG folder, without the extension",
	"music": "a file name in the music folder, without the extension",
	"sfx": "a file name in the sound effect folder, without the extension",
	"voice": "a file name in the voice folder, without the extension",
	"ambient": "a file name in the ambient folder, without the extension",
	"movie": "a file name in the movie folder, without the extension",
	"node": "a node id in this file",
	"chapter": "a chapter id from config/chapters/",
	"flag": "a flag id from config/flags/",
	"ending": "an ending id from config/endings/",
	"weather": "one of %s",
	"weather_place": "one of %s",
	"textfx": "one of %s",
	"animation": "one of %s, or a script in the animations folder",
	"number": "a number, like 2 or 0.5",
	"text": "a text in quotes",
	"condition": "an expression with flags, like warmth >= 2 and met_ely",
	"bool": "on or off",
	"window": "show or hide",
	"nvl": "the word clear",
	"op": "one of %s",
	"stop": "the word stop",
	"reset": "the word reset",
	"all": "the word all",
	"any": "any word or value",
}
const BLOCK := ["if", "elif", "else", "endif"]
const ORDINALS := ["First", "Second", "Third", "Fourth", "Fifth"]

var _example: String = ""

@onready var _filter: LineEdit = $Filter
@onready var _list: Tree = $Body/List
@onready var _text: RichTextLabel = $Body/Detail/Text
@onready var _copy: Button = $Body/Detail/Buttons/Copy
@onready var _copied: Label = $Body/Detail/Buttons/Copied
@onready var _timer: Timer = $CopiedTimer


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_text.add_theme_font_override(&"mono_font", _code_font())
	_fill()
	_filter.text_changed.connect(_apply_filter)
	_list.item_selected.connect(_on_selected)
	_copy.pressed.connect(_copy_example)
	_timer.timeout.connect(func() -> void: _copied.text = "")
	select_entry("line", "node")


func pick_game(_root: String) -> void:
	pass


static func kind_text(kind: String) -> String:
	var text: String = KINDS.get(kind, "")
	if text.contains("%s"):
		text = text % ", ".join(PackedStringArray(Docs.ENUMS.get(kind, [])))
	return text


func select_entry(group: String, key: String) -> bool:
	for category in _list.get_root().get_children():
		for item in category.get_children():
			var entry: Dictionary = item.get_metadata(0)
			if entry["group"] == group and entry["key"] == key:
				item.select(0)
				_list.scroll_to_item(item)
				_show(entry)
				return true
	return false


func _code_font() -> Font:
	if Engine.is_editor_hint():
		return get_theme_font(&"source", &"EditorFonts")
	var font := SystemFont.new()
	font.font_names = PackedStringArray(["Consolas", "Cascadia Mono", "monospace"])
	return font


func _fill() -> void:
	_list.clear()
	var root: TreeItem = _list.create_item()
	var lines: TreeItem = _category(root, "Lines")
	for key: String in Docs.LINES:
		var doc: Dictionary = Docs.LINES[key]
		_entry(lines, key, "line", key, doc["syntax"], doc["summary"], doc["example"])
	var commands: TreeItem = _category(root, "Commands")
	var names: Array = Array(Docs.names()).filter(func(name: String) -> bool: return not BLOCK.has(name))
	for key: String in names + BLOCK:
		var doc: Dictionary = Docs.DOCS[key]
		_entry(commands, "@" + key, "command", key, doc["syntax"], doc["summary"], doc["example"])
	var words: TreeItem = _category(root, "Choice words")
	for key: String in Docs.CHOICE_WORDS:
		var parts: PackedStringArray = _split(Docs.CHOICE_WORDS[key])
		_entry(words, key, "choice", key, key, parts[0], parts[1])
	var tags: TreeItem = _category(root, "Text tags")
	for key: String in Docs.TEXT_TAGS:
		var parts: PackedStringArray = _split(Docs.TEXT_TAGS[key])
		var label: String = "{%s}" % key if Docs.BRACE_TAGS.has(key) else "[%s]" % key
		_entry(tags, label, "tag", key, label, parts[0], parts[1])


func _category(root: TreeItem, title: String) -> TreeItem:
	var item: TreeItem = _list.create_item(root)
	item.set_text(0, title)
	item.set_selectable(0, false)
	item.set_custom_color(0, get_theme_color(&"font_disabled_color", &"Button"))
	return item


func _entry(parent: TreeItem, label: String, group: String, key: String, syntax: String, summary: String, example: String) -> void:
	var item: TreeItem = _list.create_item(parent)
	item.set_text(0, label)
	item.set_metadata(0, {
		"group": group, "key": key, "label": label,
		"syntax": syntax, "summary": summary, "example": example,
	})


func _split(text: String) -> PackedStringArray:
	var at: int = text.rfind(": ")
	if at < 0:
		return PackedStringArray([text, ""])
	return PackedStringArray([text.substr(0, at) + ".", text.substr(at + 2)])


func _apply_filter(query: String) -> void:
	var wanted: String = query.strip_edges().to_lower()
	for category in _list.get_root().get_children():
		var any: bool = false
		for item in category.get_children():
			var entry: Dictionary = item.get_metadata(0)
			var hay: String = "%s\n%s\n%s" % [entry["label"], entry["summary"], entry["syntax"]]
			item.visible = wanted == "" or hay.to_lower().contains(wanted)
			any = any or item.visible
		category.visible = any


func _on_selected() -> void:
	var item: TreeItem = _list.get_selected()
	if item != null and item.get_metadata(0) is Dictionary:
		_show(item.get_metadata(0))


func _show(entry: Dictionary) -> void:
	_example = entry["example"]
	_copy.disabled = _example == ""
	_copied.text = ""
	var size: int = get_theme_font_size(&"font_size", &"Label") + 6
	var parts: PackedStringArray = []
	parts.append("[font_size=%d][b]%s[/b][/font_size]" % [size, _escape(entry["label"])])
	if entry["group"] != "choice":
		parts.append("[code]%s[/code]" % _escape(entry["syntax"]))
	parts.append(_escape(entry["summary"]))
	if entry["group"] == "command":
		var slots: PackedStringArray = _slots(Docs.DOCS[entry["key"]])
		if not slots.is_empty():
			parts.append("[b]What you write[/b]\n[ul]\n%s\n[/ul]" % "\n".join(slots))
	elif entry["group"] == "choice":
		parts.append("Choice words go after the node on a choice line, in this order: %s." % ", ".join(PackedStringArray(Docs.CHOICE_WORDS.keys())))
	elif entry["group"] == "tag":
		parts.append("Text tags go inside the text of a dialog line.")
	if _example != "":
		parts.append("[b]Example[/b]\n[code]%s[/code]" % _escape(_example))
	_text.text = "\n\n".join(parts)
	_text.scroll_to_line(0)


func _slots(doc: Dictionary) -> PackedStringArray:
	var result: PackedStringArray = []
	var args: Array = doc["args"]
	for index in args.size():
		var texts: PackedStringArray = []
		for kind: String in args[index]:
			texts.append(_escape(kind_text(kind)))
		result.append("%s value: %s." % [ORDINALS[index], ", or ".join(texts)])
	if doc.get("rest", false) and not args.is_empty():
		result.append("The last value goes on to the end of the line.")
	var words: Dictionary = doc["words"]
	var joined: bool = false
	for word: String in words:
		var kinds: PackedStringArray = String(words[word]).split(" ", false)
		var name: String = "[code]%s[/code]" % _escape(word)
		joined = joined or word.ends_with("=")
		if kinds.is_empty():
			result.append("%s  a word on its own, with no value." % name)
		elif kinds.size() > 1:
			result.append("%s  then %d values, each %s." % [name, kinds.size(), _escape(kind_text(kinds[0]))])
		elif word.ends_with("="):
			result.append("%s  %s." % [name, _escape(kind_text(kinds[0]))])
		else:
			result.append("%s  then %s." % [name, _escape(kind_text(kinds[0]))])
	if joined:
		result.append("A word that ends with = has its value right after it, with no space.")
	return result


func _escape(text: String) -> String:
	return text.replace("[", "[lb]")


func _copy_example() -> void:
	if _example == "":
		return
	DisplayServer.clipboard_set(_example)
	_copied.text = "Copied"
	_timer.start()
