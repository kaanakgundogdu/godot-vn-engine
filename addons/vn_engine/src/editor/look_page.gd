@tool
extends VBoxContainer

const THEME_FILE := "config/screens/theme.tres"
const UI_FILE := "config/screens/ui.tres"

signal game_picked(root: String)

var _roots: PackedStringArray = []
var _wanted: String = ""
var _settings: Dictionary = {}
var _theme: Theme

@onready var _games: OptionButton = $Games
@onready var _preset: OptionButton = $Body/Settings/Fields/Preset
@onready var _accent: ColorPickerButton = $Body/Settings/Fields/Accent
@onready var _text: ColorPickerButton = $Body/Settings/Fields/Text
@onready var _box: ColorPickerButton = $Body/Settings/Fields/Box
@onready var _corner: SpinBox = $Body/Settings/Fields/Corner
@onready var _font: EditorResourcePicker = $Body/Settings/Fields/Font
@onready var _result: Label = $Body/Settings/Result
@onready var _preview: TextureRect = $Body/Preview
@onready var _stage: Control = $Stage/Root


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	_preview.texture = $Stage.get_texture()
	$Stage/Root/DialogUI/BackgroundBox/MarginContainer/VBoxContainer/DialogText.text = "This is how your text box looks. [b]Bold[/b] and [i]slanted[/i] words too. Change the colors on the left and press Save."
	$Stage/Root/DialogUI/NameRow/NamePlate/SpeakerLabel.text = "Mira"
	for preset in VNEngineThemeBuilder.presets():
		_preset.add_item(preset)
	_games.item_selected.connect(_load_game.unbind(1))
	_preset.item_selected.connect(_on_preset_selected)
	_accent.color_changed.connect(_on_changed.bind("accent"))
	_text.color_changed.connect(_on_changed.bind("text"))
	_box.color_changed.connect(_on_changed.bind("box"))
	_corner.value_changed.connect(func(value: float) -> void: _on_changed(int(value), "corner"))
	_font.resource_changed.connect(_on_changed.bind("font"))
	$Body/Settings/Buttons/Save.pressed.connect(_save)
	$Body/Settings/Buttons/Reset.pressed.connect(_load_game)
	$Body/Settings/Buttons/Edit.pressed.connect(_edit)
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
		_result.text = "Make a game on the Game page first."
		return
	var index: int = _roots.find(selected)
	if index < 0:
		index = maxi(Array(_roots).find_custom(func(root: String) -> bool: return not root.begins_with(VNEngineGameCreator.ADDON_ROOT)), 0)
	_games.select(index)
	_load_game()


func _root() -> String:
	var index: int = _games.selected
	return _roots[index] if index >= 0 and index < _roots.size() else ""


func _ui(root: String) -> VNEngineUiDef:
	var manifest := load(root + "config/game.tres") as VNEngineGameManifest
	return manifest.ui if manifest != null else null


func pick_game(root: String) -> void:
	_wanted = root


func _load_game() -> void:
	_wanted = _root()
	game_picked.emit(_wanted)
	var ui: VNEngineUiDef = _ui(_root())
	var current: Theme = ui.theme if ui != null else null
	_settings = VNEngineThemeBuilder.settings_of(current)
	_result.text = ""
	if _settings.is_empty():
		_settings = VNEngineThemeBuilder.defaults("Night")
		if current != null:
			_result.text = "This game has a theme that was not made here. Saving replaces it."
	_show_settings()
	_rebuild()


func _show_settings() -> void:
	_preset.select(Array(VNEngineThemeBuilder.presets()).find(_settings["preset"]))
	_accent.color = _settings["accent"]
	_text.color = _settings["text"]
	_box.color = _settings["box"]
	_corner.set_value_no_signal(_settings["corner"])
	_font.edited_resource = _settings["font"]


func _on_preset_selected(index: int) -> void:
	var font: Font = _settings.get("font")
	_settings = VNEngineThemeBuilder.defaults(_preset.get_item_text(index))
	_settings["font"] = font
	_show_settings()
	_rebuild()


func _on_changed(value: Variant, key: String) -> void:
	_settings[key] = value
	_rebuild()


func _rebuild() -> void:
	_theme = VNEngineThemeBuilder.build(_settings)
	var preview: Theme = ThemeDB.get_default_theme().duplicate()
	preview.merge_with(VNEngineMain.engine_theme(_theme))
	_stage.theme = preview
	$Stage/Root/DialogUI/BackgroundBox.self_modulate.a = VNEngineSettings.new().window_opacity
	$Stage/Root/Choices/First.add_theme_stylebox_override(&"normal", preview.get_stylebox(&"pressed", &"VNChoiceButton"))
	$Stage/Root/InGameButtons/AutoMargin/Button.add_theme_color_override(&"font_color", preview.get_color(&"font_auto_color", &"VNQuickMenuButton"))
	var size: int = preview.get_font_size(&"normal_font_size", &"VNDialogText")
	for label: RichTextLabel in [$Stage/Root/Choices/First/Text, $Stage/Root/Choices/Second/Text]:
		for item in [&"normal_font_size", &"bold_font_size", &"italics_font_size"]:
			label.add_theme_font_size_override(item, size)


func _save() -> void:
	var root: String = _root()
	var manifest := load(root + "config/game.tres") as VNEngineGameManifest
	if manifest == null:
		_result.text = "config/game.tres could not be loaded."
		return
	DirAccess.make_dir_recursive_absolute(root + "config/screens")
	var theme: Theme = _stored(root + THEME_FILE, _theme)
	theme.clear()
	theme.merge_with(_theme)
	theme.default_font = _theme.default_font
	theme.set_meta(VNEngineThemeBuilder.LOOK, _theme.get_meta(VNEngineThemeBuilder.LOOK))
	if ResourceSaver.save(theme, theme.resource_path) != OK:
		_result.text = "Could not write %s." % theme.resource_path
		return
	var ui: VNEngineUiDef = manifest.ui
	if ui == null:
		ui = _stored(root + UI_FILE, VNEngineUiDef.new())
		manifest.ui = ui
		ResourceSaver.save(manifest, manifest.resource_path)
	ui.theme = theme
	ui.seen_text_color = VNEngineThemeBuilder.seen_color(_settings)
	ResourceSaver.save(ui, ui.resource_path)
	EditorInterface.get_resource_filesystem().scan()
	_result.text = "Saved to %s. Run the game to see it everywhere." % theme.resource_path


func _stored(path: String, fresh: Resource) -> Resource:
	if not ResourceLoader.exists(path):
		ResourceSaver.save(fresh, path)
	return load(path)


func _edit() -> void:
	var ui: VNEngineUiDef = _ui(_root())
	if ui == null or ui.theme == null:
		_result.text = "Save first, then the theme file opens in Godot's theme editor."
		return
	EditorInterface.edit_resource(ui.theme)
