@tool
extends VBoxContainer

signal game_picked(root: String)

var _roots: PackedStringArray = []
var _wanted: String = ""
var _creator := VNEngineGameCreator.new()
var _id_edited: bool = false

@onready var _games: OptionButton = $Header/Games
@onready var _new_game: Button = $Header/NewGame
@onready var _overview: Control = $Overview
@onready var _counts: Label = $Overview/Counts
@onready var _run: Button = $Overview/Actions/Run
@onready var _result: Label = $Overview/Result
@onready var _form: Control = $Form
@onready var _folder: LineEdit = $Form/Fields/FolderRow/Folder
@onready var _game_id: LineEdit = $Form/Fields/GameId
@onready var _language: LineEdit = $Form/Fields/Language
@onready var _languages: LineEdit = $Form/Fields/Languages
@onready var _start: OptionButton = $Form/Fields/Start
@onready var _main_scene: CheckBox = $Form/Fields/MainScene
@onready var _problem: Label = $Form/Problem
@onready var _create: Button = $Form/Buttons/Create
@onready var _cancel: Button = $Form/Buttons/Cancel
@onready var _folder_dialog: EditorFileDialog = $FolderDialog


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_problem.add_theme_color_override("font_color", get_theme_color("error_color", "Editor"))
	_games.item_selected.connect(_show_game)
	_new_game.pressed.connect(_open_form)
	$Overview/Actions/Run.pressed.connect(_run_game)
	$Overview/Actions/Manifest.pressed.connect(_open_manifest)
	$Overview/Actions/Lint.pressed.connect(_lint)
	$Overview/Actions/Translate.pressed.connect(_translate)
	_folder.text_changed.connect(_on_folder_changed)
	$Form/Fields/FolderRow/Browse.pressed.connect(_folder_dialog.popup_file_dialog)
	_folder_dialog.dir_selected.connect(_on_folder_picked)
	_game_id.text_changed.connect(_on_game_id_changed)
	for field: LineEdit in [_language, _languages]:
		field.text_changed.connect(_validate.unbind(1))
	_start.item_selected.connect(_validate.unbind(1))
	_create.pressed.connect(_create_game)
	_cancel.pressed.connect(_close_form)
	visibility_changed.connect(_on_visibility_changed)
	_refresh()


func _on_visibility_changed() -> void:
	if visible and not _form.visible:
		_refresh(_wanted if _wanted != "" else _selected_root())


func _refresh(select: String = "") -> void:
	_roots = VNEngineTranslationBuilder.find_content_roots()
	_games.clear()
	for root in _roots:
		var manifest := load(root + "config/game.tres") as VNEngineGameManifest
		_games.add_item(("%s   %s" % [manifest.game_id, root]) if manifest != null else root)
	_games.visible = not _roots.is_empty()
	_new_game.visible = not _roots.is_empty()
	if _roots.is_empty():
		_open_form()
		return
	var index: int = _roots.find(select)
	if index < 0:
		index = maxi(Array(_roots).find_custom(func(root: String) -> bool: return not root.begins_with(VNEngineGameCreator.ADDON_ROOT)), 0)
	_games.select(index)
	_show_game(index)


func _selected_root() -> String:
	var index: int = _games.selected
	return _roots[index] if index >= 0 and index < _roots.size() else ""


func pick_game(root: String) -> void:
	_wanted = root


func _show_game(index: int) -> void:
	var root: String = _roots[index]
	_wanted = root
	game_picked.emit(root)
	var manifest := load(root + "config/game.tres") as VNEngineGameManifest
	var characters: int = 0
	if ResourceLoader.exists(root + "config/characters/_characters.tres"):
		var cast := load(root + "config/characters/_characters.tres") as VNEngineCast
		characters = cast.characters.size() if cast != null else 0
	if manifest == null:
		_counts.text = "config/game.tres could not be loaded."
	else:
		var flags: int = manifest.flags.flags.size() if manifest.flags != null else 0
		_counts.text = "Chapters: %d     Characters: %d     Flags: %d     Endings: %d" % [manifest.chapters.size(), characters, flags, manifest.endings.size()]
	var scene: String = _play_scene(root)
	_run.disabled = scene == ""
	_run.tooltip_text = scene if scene != "" else "No scene in %s has content_root = \"%s\"." % [root, root]
	_result.text = ""


func _play_scene(root: String) -> String:
	for file_name in DirAccess.get_files_at(root):
		if file_name.get_extension() == "tscn" and FileAccess.get_file_as_string(root + file_name).contains("content_root = \"%s\"" % root):
			return root + file_name
	return ""


func _run_game() -> void:
	EditorInterface.play_custom_scene(_play_scene(_selected_root()))


func _open_manifest() -> void:
	EditorInterface.edit_resource(load(_selected_root() + "config/game.tres"))


func _lint() -> void:
	var path: String = VNEngineAssetLinter.run(_selected_root())
	if path == "":
		_result.text = "The Asset Linter could not read this game, see the Output panel."
		return
	var summary: String = ""
	for line in FileAccess.get_file_as_string(path).split("\n"):
		if line.begins_with("**Summary:**"):
			summary = line.trim_prefix("**Summary:**").strip_edges().trim_suffix(".")
	_result.text = "Asset Linter: %s. Report: %s" % [summary, path]


func _translate() -> void:
	var root: String = _selected_root()
	var manifest := load(root + "config/game.tres") as VNEngineGameManifest
	if manifest == null or manifest.languages.is_empty():
		_result.text = "Add language codes to \"languages\" in game.tres first."
		return
	VNEngineTranslationBuilder.update(PackedStringArray([root]))
	_result.text = "Translations written to %s%s, see the Output panel." % [root, VNEngineLocale.FOLDER]


func _open_form() -> void:
	var folder: String = "res://my_game/"
	var number: int = 2
	while DirAccess.dir_exists_absolute(folder):
		folder = "res://my_game_%d/" % number
		number += 1
	_folder.text = folder
	_game_id.text = _id_from(folder)
	_id_edited = false
	_language.text = "en"
	_languages.text = ""
	_start.select(0)
	_main_scene.button_pressed = false
	_cancel.visible = not _roots.is_empty()
	_overview.visible = false
	$Header.visible = false
	_form.visible = true
	_validate()


func _close_form() -> void:
	_form.visible = false
	$Header.visible = true
	_overview.visible = true


func _id_from(folder: String) -> String:
	var base: String = folder.trim_suffix("/").get_file().to_lower()
	return RegEx.create_from_string("[^a-z0-9_]").sub(base, "_", true)


func _on_folder_changed(text: String) -> void:
	if not _id_edited:
		_game_id.text = _id_from(text)
	_validate()


func _on_folder_picked(dir: String) -> void:
	_folder.text = dir.trim_suffix("/") + "/"
	_on_folder_changed(_folder.text)


func _on_game_id_changed(_text: String) -> void:
	_id_edited = true
	_validate()


func _fill_creator() -> void:
	_creator.root = _folder.text
	_creator.game_id = _game_id.text.strip_edges()
	_creator.source_language = _language.text.strip_edges()
	var codes := PackedStringArray()
	for code in _languages.text.split(",", false):
		if code.strip_edges() != "":
			codes.append(code.strip_edges())
	_creator.languages = codes
	_creator.from_sample = _start.selected == 1
	_creator.set_main_scene = _main_scene.button_pressed


func _validate() -> void:
	_fill_creator()
	_problem.text = _creator.problem()
	_create.disabled = _problem.text != ""


func _create_game() -> void:
	_fill_creator()
	var error: String = _creator.create()
	if error != "":
		_problem.text = error
		return
	var folder: String = _creator.target_folder()
	var file_system: EditorFileSystem = EditorInterface.get_resource_filesystem()
	file_system.filesystem_changed.connect(EditorInterface.select_file.bind(folder + "scenario/chapter1/scenario1.txt"), CONNECT_ONE_SHOT)
	file_system.scan()
	_close_form()
	_refresh(folder)
	_result.text = "Created. Write your story in %sscenario/chapter1/scenario1.txt and press Run game." % folder
