@tool
extends VBoxContainer

signal game_picked(root: String)

const LINE_SECTIONS: PackedStringArray = ["3.", "10.", "11.", "12."]

var _roots: PackedStringArray = []
var _wanted: String = ""
var _results: Array[Dictionary] = []
var _project: Array[Dictionary] = []
var _project_root: String = ""

@onready var _games: OptionButton = $Header/Games
@onready var _errors: CheckBox = $Header/Errors
@onready var _warnings: CheckBox = $Header/Warnings
@onready var _summary: Label = $Summary
@onready var _tree: Tree = $Tree


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_tree.set_column_title(0, "File")
	_tree.set_column_title(1, "Line")
	_tree.set_column_title(2, "Problem")
	_tree.set_column_expand(0, false)
	_tree.set_column_custom_minimum_width(0, 260)
	_tree.set_column_expand(1, false)
	_tree.set_column_custom_minimum_width(1, 70)
	_tree.item_activated.connect(_open_selected)
	_games.item_selected.connect(_load_game.unbind(1))
	$Header/Check.pressed.connect(check)
	$Header/Project.pressed.connect(check_project)
	_errors.toggled.connect(_fill.unbind(1))
	_warnings.toggled.connect(_fill.unbind(1))
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if not visible:
		return
	var selected: String = _wanted if _wanted != "" else _root()
	_roots = VNEngineTranslationBuilder.find_content_roots()
	_games.clear()
	for root in _roots:
		_games.add_item(root)
	_games.disabled = _roots.is_empty()
	if _roots.is_empty():
		_summary.text = "Make a game on the Game page first."
		return
	var index: int = _roots.find(selected)
	if index < 0:
		index = maxi(Array(_roots).find_custom(func(root: String) -> bool: return not root.begins_with(VNEngineGameCreator.ADDON_ROOT)), 0)
	_games.select(index)
	_load_game()


func _root() -> String:
	var index: int = _games.selected
	return _roots[index] if index >= 0 and index < _roots.size() else ""


func pick_game(root: String) -> void:
	_wanted = root


func _load_game() -> void:
	_wanted = _root()
	game_picked.emit(_wanted)
	if _project_root != _wanted:
		_project.clear()
	check()


func check() -> void:
	var root: String = _root()
	_results.clear()
	if root == "":
		_fill()
		return
	var index: VNEngineProjectIndex = VNEngineProjectIndex.for_root(root)
	for file in scenario_files(root + "scenario/"):
		for issue in VNEngineScenarioCheck.check_file(file, index):
			issue["file"] = file
			_results.append(issue)
	_fill()


func check_project() -> void:
	var root: String = _root()
	_project.clear()
	if root == "":
		return
	var report: String = VNEngineAssetLinter.run(root)
	if report == "":
		_summary.text = "The Asset Linter could not read this game, see the Output panel."
		return
	_project = project_issues(FileAccess.get_file_as_string(report))
	_project_root = root
	_fill()


static func project_issues(report: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var section: String = ""
	for line in report.split("\n"):
		if line.begins_with("## "):
			section = line.substr(3).strip_edges()
			continue
		if section == "" or LINE_SECTIONS.has(section.get_slice(" ", 0)):
			continue
		var level: String = ""
		if line.begins_with("- [ERROR] "):
			level = "error"
		elif line.begins_with("- [WARNING] "):
			level = "warning"
		if level == "":
			continue
		out.append({"section": section, "severity": level, "message": line.substr(line.find("]") + 2).replace("`", "")})
	return out


static func scenario_files(folder: String) -> PackedStringArray:
	var out: PackedStringArray = []
	var dir: DirAccess = DirAccess.open(folder)
	if dir == null:
		return out
	for sub in dir.get_directories():
		out.append_array(scenario_files(folder + sub + "/"))
	for file in dir.get_files():
		if file.get_extension() == "txt":
			out.append(folder + file)
	return out


func _fill() -> void:
	_tree.clear()
	var top: TreeItem = _tree.create_item()
	var theme: Theme = EditorInterface.get_editor_theme()
	var errors: int = 0
	var warnings: int = 0
	var files: Dictionary = {}
	for issue in _results:
		if issue["severity"] == "error":
			errors += 1
		else:
			warnings += 1
		if not _shown(issue):
			continue
		var file: String = issue["file"]
		if not files.has(file):
			var head: TreeItem = _tree.create_item(top)
			head.set_text(0, file.trim_prefix(_root()))
			head.set_tooltip_text(0, file)
			head.set_metadata(0, {"file": file, "line": 1})
			files[file] = head
		var item: TreeItem = _tree.create_item(files[file])
		item.set_icon(0, theme.get_icon(&"StatusError" if issue["severity"] == "error" else &"StatusWarning", &"EditorIcons"))
		item.set_text(1, str(issue["line"]))
		item.set_text(2, issue["message"])
		item.set_tooltip_text(2, issue["message"])
		item.set_metadata(0, {"file": file, "line": issue["line"]})
	if not _project.is_empty():
		var sections: Dictionary = {}
		var project: TreeItem = _tree.create_item(top)
		project.set_text(0, "Whole project")
		for issue in _project:
			if not _shown(issue):
				continue
			var section: String = issue["section"]
			if not sections.has(section):
				sections[section] = _tree.create_item(project)
				sections[section].set_text(0, section)
			var item: TreeItem = _tree.create_item(sections[section])
			item.set_icon(0, theme.get_icon(&"StatusError" if issue["severity"] == "error" else &"StatusWarning", &"EditorIcons"))
			item.set_text(2, issue["message"])
			item.set_tooltip_text(2, issue["message"])
	var counted: String = "%d error%s and %d warning%s in %d scenario files." % [errors, "" if errors == 1 else "s", warnings, "" if warnings == 1 else "s", scenario_files(_root() + "scenario/").size()]
	if errors + warnings == 0:
		counted = "No problems in %d scenario files." % scenario_files(_root() + "scenario/").size()
	if not _project.is_empty():
		counted += " Whole project: %d more." % _project.size()
	_summary.text = counted + " Double click a line to open it."


func _shown(issue: Dictionary) -> bool:
	return _errors.button_pressed if issue["severity"] == "error" else _warnings.button_pressed


func _open_selected() -> void:
	var item: TreeItem = _tree.get_selected()
	if item == null or not item.get_metadata(0) is Dictionary:
		return
	var where: Dictionary = item.get_metadata(0)
	VNEngineOpenLineDebugger.open_file(where["file"], int(where["line"]))
