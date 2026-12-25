# Entry point
# Pressing Play opens play_game.tscn, and this script is on its root node,
# you need to give content root(@export_dir var content_root: String = "")
# If you want to add you can put vn_main.tscn in your scene
# or call VNEngineMain.new(), give content root, and add child of the obj

# VNEngineMain
# ├─ ScreenLayer      (0)    empty at start, screens go here (title, game)
# ├─ OverlayLayer     (100)  empty at start, panels go here (settings, save/load, menu)
# ├─ TransitionLayer  (200)  transition effects, like fade to black
# ├─ SystemLayer      (300)  full screen cards (chapter title, date, movie), "saved" message
# └─ Systems                 not visible
#    ├─ Game                 game flow (vn_game.gd)
#    ├─ PersistentAudio      music and sounds
#    ├─ Saves                save and load
#    └─ Speech               reads the text out loud
#
# Bigger number = drawn on top

@icon("res://addons/vn_engine/src/icons/vn_engine_main.png")
class_name VNEngineMain
extends Node

signal new_game_started
signal chapter_started(chapter_id: String)
signal chapter_finished(chapter_id: String)
signal ending_reached(ending_id: String)
signal returned_to_title
signal quit_requested

# Scenes needed in the engine
const DEV_OVERLAY_SCENE := "res://addons/vn_engine/src/ui/scenes/dev_overlay.tscn"
const VARIABLES_PANEL_SCENE: PackedScene = preload(
	"res://addons/vn_engine/src/ui/scenes/variables_panel.tscn"
)
const CARD_OVERLAY_SCENE: PackedScene = preload(
	"res://addons/vn_engine/src/ui/scenes/card_overlay.tscn"
)
const AUDIO_SYSTEM_SCENE: PackedScene = preload(
	"res://addons/vn_engine/src/systems/scenes/audio_system.tscn"
)

# scripts for vn engine core
const SAVE_SYSTEM_SCRIPT: GDScript = preload("res://addons/vn_engine/src/systems/save_system.gd")
const SPEECH_SCRIPT: GDScript = preload("res://addons/vn_engine/src/systems/speech.gd")
const GAME_SCRIPT: GDScript = preload("res://addons/vn_engine/src/flow/vn_game.gd")
const SAVE_TOAST_SCRIPT: GDScript = preload("res://addons/vn_engine/src/ui/save_toast.gd")

## Mandatory. Your game folder, like "res://my_game/".
## If it is empty or has no config/game.tres inside, the engine gives an error and does not start.
@export_dir var content_root: String = ""
@export var save_folder: String = "user://vn_engine/{game_id}/saves/"
@export var settings_file: String = "user://vn_engine/{game_id}/settings.json"
@export var verbose_log: bool = false
@export_enum("boot", "title", "chapter") var start_mode: String = "boot"
## Chapter id used when start_mode is "chapter". Empty starts the first chapter.
@export var start_chapter: String = ""
## When off, the engine neither advances to the next chapter nor returns to the
## title after a chapter or ending. It only emits chapter_finished / ending_reached.
@export var return_to_title_on_finish: bool = true

@export_group("Display")
## Resolution the engine UI is drawn for. The window is scaled to fit it.
@export var design_resolution: Vector2i = Vector2i(1920, 1080)
## While the engine runs it scales the window to design_resolution and
## restores the old values when it leaves the tree. Turn off if your
## project sets its own stretch settings.
@export var manage_window_scaling: bool = true
## Moves the whole VN above or below your own UI. The engine draws on
## CanvasLayers from this number up to this number + 300. Set it before the
## node enters the tree.
@export var base_layer: int = 0

var screen_stack: VNEngineScreenStack
var overlay_stack: VNEngineOverlayStack
var dev_overlay: Control = null
var variables_panel: VNEngineVariablesPanel = null

@onready var screen_layer: CanvasLayer = $ScreenLayer
@onready var overlay_layer: CanvasLayer = $OverlayLayer
@onready var transition_layer: CanvasLayer = $TransitionLayer
@onready var screen_fader: VNEngineScreenFader = $TransitionLayer/ScreenFader
@onready var system_layer: CanvasLayer = $SystemLayer
@onready var systems: Node = $Systems
@onready var persistent_audio: VNEngineAudioSystem = $Systems/PersistentAudio
@onready var _game: VNEngineGame = $Systems/Game
@onready var _saves: VNEngineSaveSystem = $Systems/Saves
@onready var _speech: VNEngineSpeech = $Systems/Speech

const DEFAULT_THEME_PATH := "res://addons/vn_engine/src/themes/vn_default.tres"

static var _current: VNEngineMain = null

var _is_duplicate: bool = false
var _save_data: VNEngineSaveData
var _settings: VNEngineSettings
var _saved_scaling: Dictionary = { }
var _engine_theme: Theme = null


func _enter_tree() -> void:
	if get_node_or_null("Systems") == null:
		_build_tree()
	if _current != null and is_instance_valid(_current) and _current != self:
		push_warning("Another VNEngineMain is already running, freeing this one.")
		_is_duplicate = true
		queue_free()
		return
	_current = self
	_apply_window_scaling()
	VNEnginePaths.set_content_root(content_root)
	VNEngineLog.verbose = verbose_log


func _build_tree() -> void:
	_add_layer("ScreenLayer", base_layer)
	_add_layer("OverlayLayer", base_layer + 100)
	var transition_layer_node: CanvasLayer = _add_layer("TransitionLayer", base_layer + 200)
	transition_layer_node.add_child(VNEngineTransitionPlayer.new())
	transition_layer_node.add_child(VNEngineScreenFader.new())
	var system_layer_node: CanvasLayer = _add_layer("SystemLayer", base_layer + 300)
	var card_overlay: Node = CARD_OVERLAY_SCENE.instantiate()
	card_overlay.name = "CardOverlay"
	system_layer_node.add_child(card_overlay)
	var save_toast := Control.new()
	save_toast.name = "SaveToast"
	save_toast.set_script(SAVE_TOAST_SCRIPT)
	system_layer_node.add_child(save_toast)
	var systems_node := Node.new()
	systems_node.name = "Systems"
	add_child(systems_node)
	var game_node := Node.new()
	game_node.name = "Game"
	game_node.set_script(GAME_SCRIPT)
	systems_node.add_child(game_node)
	var audio_node: Node = AUDIO_SYSTEM_SCENE.instantiate()
	audio_node.name = "PersistentAudio"
	systems_node.add_child(audio_node)
	var saves_node := Node.new()
	saves_node.name = "Saves"
	saves_node.set_script(SAVE_SYSTEM_SCRIPT)
	systems_node.add_child(saves_node)
	var speech_node := Node.new()
	speech_node.name = "Speech"
	speech_node.set_script(SPEECH_SCRIPT)
	systems_node.add_child(speech_node)


func _add_layer(layer_name: String, layer_index: int) -> CanvasLayer:
	var layer_node := CanvasLayer.new()
	layer_node.name = layer_name
	layer_node.layer = layer_index
	add_child(layer_node)
	return layer_node


func _exit_tree() -> void:
	if _is_duplicate:
		return
	if _save_data != null:
		_save_data.flush()
	if _settings != null:
		_settings.restore_audio()
	if _current == self:
		_current = null
	_restore_window_scaling()
	if get_tree().node_added.is_connected(_on_node_added):
		get_tree().node_added.disconnect(_on_node_added)


# Theme does not pass through CanvasLayer or plain Node parents, so every
# Control that starts a new branch under the engine gets the theme itself.
func _on_node_added(node: Node) -> void:
	if is_ancestor_of(node):
		_theme_control(node)


func _theme_subtree(node: Node) -> void:
	for child in node.get_children():
		_theme_control(child)
		_theme_subtree(child)


func _theme_control(node: Node) -> void:
	var control: Control = node as Control
	if control == null or control.theme != null or control.get_parent() is Control:
		return
	control.theme = _engine_theme


static func engine_theme(custom: Theme) -> Theme:
	var base: Theme = load(DEFAULT_THEME_PATH)
	if custom == null:
		return base
	var merged: Theme = base.duplicate()
	merged.merge_with(custom)
	return merged


func _apply_window_scaling() -> void:
	if not manage_window_scaling or DisplayServer.get_name() == "headless":
		return
	var window: Window = get_tree().root
	_saved_scaling = {
		"size": window.content_scale_size,
		"mode": window.content_scale_mode,
		"aspect": window.content_scale_aspect,
		"min_size": window.min_size,
	}
	window.content_scale_size = design_resolution
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_CANVAS_ITEMS
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.min_size = window.min_size.max(design_resolution / 2)


func _restore_window_scaling() -> void:
	if _saved_scaling.is_empty() or not is_inside_tree():
		return
	var window: Window = get_tree().root
	window.content_scale_size = _saved_scaling["size"]
	window.content_scale_mode = _saved_scaling["mode"]
	window.content_scale_aspect = _saved_scaling["aspect"]
	window.min_size = _saved_scaling["min_size"]
	_saved_scaling = { }


func _notification(what: int) -> void:
	if _is_duplicate:
		return
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:
		VNEngineSettings.set_focus_muted(true)
	elif what == NOTIFICATION_APPLICATION_FOCUS_IN:
		VNEngineSettings.set_focus_muted(false)
	elif what == NOTIFICATION_WM_CLOSE_REQUEST:
		if _save_data != null:
			_save_data.flush()


func _ready() -> void:
	if _is_duplicate:
		return
	if content_root == "":
		push_error(
			"VNEngineMain: content_root is empty. Set it in the Inspector to your game folder (e.g. res://my_game/)."
		)
		return
	if not ResourceLoader.exists(VNEnginePaths.manifest()):
		push_error(
			"VNEngineMain: no game manifest found at '%s'. Check content_root in the Inspector."
			% VNEnginePaths.manifest()
		)
		return
	if OS.is_debug_build() and ResourceLoader.exists(DEV_OVERLAY_SCENE):
		var dev_overlay_scene: PackedScene = load(DEV_OVERLAY_SCENE)
		dev_overlay = dev_overlay_scene.instantiate()
		dev_overlay.visible = false
		system_layer.add_child(dev_overlay)
	if OS.has_feature("editor"):
		variables_panel = VARIABLES_PANEL_SCENE.instantiate()
		variables_panel.visible = false
		system_layer.add_child(variables_panel)
	_game.start_engine()
	_game.return_to_title_on_finish = return_to_title_on_finish
	_game.new_game_started.connect(new_game_started.emit)
	_game.chapter_started.connect(chapter_started.emit)
	_game.chapter_finished.connect(chapter_finished.emit)
	_game.ending_reached.connect(ending_reached.emit)
	_game.returned_to_title.connect(returned_to_title.emit)
	_game.quit_requested.connect(_on_game_quit_requested)
	_save_data = VNEngineSaveData.new(resolve_path(save_folder))
	_settings = VNEngineSettings.load_from(resolve_path(settings_file))
	_settings.apply_all()
	var save_toast: VNEngineSaveToast = system_layer.get_node_or_null("SaveToast") as VNEngineSaveToast
	if save_toast != null:
		_saves.saved.connect(save_toast.on_saved)
	var ui: VNEngineUiDef = _game.get_ui()
	_engine_theme = engine_theme(ui.theme)
	_theme_subtree(self)
	get_tree().node_added.connect(_on_node_added)
	screen_stack = VNEngineScreenStack.new(screen_layer, screen_fader, ui.screens, _engine_theme)
	overlay_stack = VNEngineOverlayStack.new(
		overlay_layer,
		screen_stack,
		ui.overlays,
		_engine_theme,
	)
	screen_stack.before_swap = overlay_stack.close_all

	var warp: Dictionary = VNEngineStoryWarp.take_request()
	if not warp.is_empty() and _game.start_warp(str(warp.get("file", "")), int(warp.get("line", 1))):
		return

	match start_mode:
		"chapter":
			_game.start_new_game(start_chapter)
		"title":
			screen_stack.push_screen(_game.start_screen(true))
		_:
			screen_stack.push_screen(_game.start_screen())


func play_chapter(chapter_id: String) -> void:
	_game.return_to_title_on_finish = return_to_title_on_finish
	_game.start_new_game(chapter_id)


func _on_game_quit_requested() -> void:
	if quit_requested.get_connections().is_empty():
		get_tree().quit()
	else:
		quit_requested.emit()


func _unhandled_input(event: InputEvent) -> void:
	if _is_duplicate:
		return
	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F3:
		if dev_overlay != null:
			dev_overlay.visible = not dev_overlay.visible
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F6:
		var stage: VNEngineStageScreen = screen_stack.current_screen() as VNEngineStageScreen
		if stage != null and stage.live_edit != null:
			stage.live_edit.open_current_line()
			get_viewport().set_input_as_handled()
		return

	if event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_F4:
		if variables_panel != null:
			variables_panel.visible = not variables_panel.visible
			get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed(VNEngineInput.TTS_TOGGLE):
		_speech.toggle()
		get_viewport().set_input_as_handled()
		return

	if input_locked():
		return

	if not event.is_action_pressed(&"ui_cancel"):
		return

	if not overlay_stack.is_empty():
		var top: Control = overlay_stack.top_overlay()
		var consumed: bool = false
		if top != null and top.has_method("handle_back"):
			consumed = top.handle_back()
		if not consumed:
			overlay_stack.close_overlay()
		get_viewport().set_input_as_handled()
		return

	var current: VNEngineScreen = screen_stack.current_screen()
	if current != null:
		current.handle_back()
	get_viewport().set_input_as_handled()


func _input(event: InputEvent) -> void:
	if _is_duplicate:
		return
	if not event.is_action_pressed(VNEngineInput.ALT_CLICK):
		return
	if input_locked():
		get_viewport().set_input_as_handled()
		return

	if not overlay_stack.is_empty():
		var top: Control = overlay_stack.top_overlay()
		var consumed: bool = false
		if top != null and top.has_method("handle_back"):
			consumed = top.handle_back()
		if not consumed:
			overlay_stack.close_overlay()
		get_viewport().set_input_as_handled()
		return

	var current_screen: VNEngineScreen = screen_stack.current_screen()
	if current_screen != null and current_screen.handle_alt_click():
		get_viewport().set_input_as_handled()


static func instance() -> VNEngineMain:
	return _current


static func input_locked() -> bool:
	if _current == null or _current.screen_stack == null:
		return false
	if _current.variables_panel != null and _current.variables_panel.visible:
		return true
	return _current.screen_stack.is_transitioning()


static func saves() -> VNEngineSaveSystem:
	if _current == null:
		return null
	return _current._saves


static func speech() -> VNEngineSpeech:
	if _current == null:
		return null
	return _current._speech


static func game() -> VNEngineGame:
	if _current == null:
		return null
	return _current._game


static func save_data() -> VNEngineSaveData:
	if _current == null:
		return null
	return _current._save_data


static func settings() -> VNEngineSettings:
	if _current == null:
		return null
	return _current._settings


func resolve_path(template: String) -> String:
	return template.replace("{game_id}", _resolve_game_id())


func _resolve_game_id() -> String:
	var manifest: VNEngineGameManifest = _game.get_manifest() if _game != null else null
	var id: String = ""
	if manifest != null:
		id = manifest.game_id.strip_edges()
	if id == "":
		id = content_root.trim_suffix("/").get_file()
	id = id.validate_filename()
	if id == "":
		id = "default"
	return id


func get_card_overlay() -> VNEngineCardOverlay:
	return system_layer.get_node_or_null("CardOverlay") as VNEngineCardOverlay
