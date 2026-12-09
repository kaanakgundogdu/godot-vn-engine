@tool
class_name VNEngineGameCreator
extends RefCounted

const SAMPLE_ROOT := "res://addons/vn_engine/sample_game/"
const ADDON_ROOT := "res://addons/vn_engine/"
const MAIN_SCENE := "res://addons/vn_engine/src/flow/scenes/vn_main.tscn"
const SCENE_NAME := "play_game.tscn"
const ASSET_KINDS := {
	"background": [".png", ".jpg", ".webp", ".tres"],
	"character": [".png", ".webp"],
	"side": [".png", ".webp"],
	"cg": [".png", ".jpg", ".webp"],
	"music": [".ogg", ".mp3"],
	"sfx": [".wav", ".ogg"],
	"ambient": [".ogg", ".wav"],
	"voice": [".ogg"],
	"movie": [".ogv"],
}
const ASSET_FOLDERS := {
	"background": "backgrounds", "character": "characters", "side": "side", "cg": "cg",
	"music": "music", "sfx": "sfx", "ambient": "ambient", "voice": "voices", "movie": "movies",
}
const FIRST_SCENARIO := """// Your first chapter. A line is "Name: text", a command starts with @,
// "# name" starts a part you can jump to and "- text -> name" is a choice.
// The sample game in addons/vn_engine/sample_game shows much more.

# start
@bg bg_start with fade 1.0
Narrator: This is the first line of your visual novel.
Mira: Hi, I'm Mira. You can change my name and color in config/characters/mira.tres.
- Tell me more. -> more
- That's enough for now. -> done

# more
Mira: Every line here comes from scenario/chapter1/scenario1.txt. Change it and run the game again.
@jump done

# done
Mira: That's all for now. Add your own lines and chapters from here.
@end first_ending
"""

var root: String = "res://my_game/"
var game_id: String = "my_game"
var source_language: String = "en"
var languages: PackedStringArray = []
var from_sample: bool = false
var set_main_scene: bool = false


func scene_path() -> String:
	return target_folder() + SCENE_NAME


func problem() -> String:
	var folder: String = target_folder()
	if not folder.begins_with("res://") or folder == "res://":
		return "Pick a folder inside res://, like res://my_game/."
	if folder.begins_with(ADDON_ROOT):
		return "Pick a folder outside addons/vn_engine, the addon folder is replaced when you update it."
	if DirAccess.dir_exists_absolute(folder) and not _is_empty(folder):
		return "This folder is not empty."
	if not RegEx.create_from_string("^[a-z0-9_]+$").search(game_id):
		return "The game id can only have small letters, numbers and _."
	var code_rx: RegEx = RegEx.create_from_string("^[a-z]{2,3}(_[A-Z]{2})?$")
	if not code_rx.search(source_language):
		return "'%s' is not a language code like en or pt_BR." % source_language
	for code in languages:
		if not code_rx.search(code):
			return "'%s' is not a language code like ja or pt_BR." % code
		if code == source_language:
			return "The source language is already the language the game is written in."
	return ""


func create() -> String:
	var error: String = problem()
	if error != "":
		return error
	var folder: String = target_folder()
	DirAccess.make_dir_recursive_absolute(folder)
	error = _copy_sample(folder) if from_sample else _write_empty(folder)
	if error != "":
		return error
	error = _write_scene(folder)
	if error != "":
		return error
	if not languages.is_empty():
		VNEngineTranslationBuilder.build(folder)
	if set_main_scene:
		ProjectSettings.set_setting("application/run/main_scene", scene_path())
		if ProjectSettings.save() != OK:
			return "Could not save the project settings."
	return ""


func target_folder() -> String:
	var folder: String = root.strip_edges()
	return folder if folder.ends_with("/") else folder + "/"


func _is_empty(folder: String) -> bool:
	var dir: DirAccess = DirAccess.open(folder)
	return dir != null and dir.get_files().is_empty() and dir.get_directories().is_empty()


func _save(resource: Resource, path: String) -> Resource:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	if ResourceSaver.save(resource, path) != OK:
		return null
	resource.take_over_path(path)
	return resource


func _write_empty(folder: String) -> String:
	var config: String = folder + "config/"

	var gradient := Gradient.new()
	gradient.colors = PackedColorArray([Color(0.98, 0.78, 0.6), Color(0.32, 0.4, 0.7)])
	var background := GradientTexture2D.new()
	background.gradient = gradient
	background.width = 640
	background.height = 360
	background.fill_to = Vector2(0, 1)
	_save(background, folder + "assets/backgrounds/bg_start.tres")

	var map := VNEngineAssetMap.new()
	for kind: String in ASSET_KINDS:
		var entry := VNEngineAssetMapEntry.new()
		entry.kind = kind
		entry.root = folder + "assets/" + ASSET_FOLDERS[kind] + "/"
		entry.extensions.assign(ASSET_KINDS[kind])
		DirAccess.make_dir_recursive_absolute(entry.root)
		map.entries.append(_save(entry, config + "asset_map/" + kind + ".tres"))
	_save(map, config + "asset_map/_asset_map.tres")

	var mira := VNEngineCastMember.new()
	mira.id = "mira"
	mira.display_name = "Mira"
	mira.name_color = Color(1.0, 0.75, 0.55)
	var cast := VNEngineCast.new()
	cast.characters.append(_save(mira, config + "characters/mira.tres"))
	_save(cast, config + "characters/_characters.tres")

	var scenario: String = folder + "scenario/chapter1/scenario1.txt"
	DirAccess.make_dir_recursive_absolute(scenario.get_base_dir())
	var file: FileAccess = FileAccess.open(scenario, FileAccess.WRITE)
	if file == null:
		return "Could not write %s." % scenario
	file.store_string(FIRST_SCENARIO)
	file.close()

	var chapter := VNEngineChapterDef.new()
	chapter.id = "chapter1"
	chapter.title = "Chapter 1"
	chapter.script_path = scenario

	var title := VNEngineTitleScreenDef.new()
	title.background = "bg_start"
	title.bgm = ""

	var ending := VNEngineEndingDef.new()
	ending.id = "first_ending"
	ending.title = "The End"

	var manifest := VNEngineGameManifest.new()
	manifest.first_chapter = "chapter1"
	manifest.default_ending = "first_ending"
	manifest.chapters.append(_save(chapter, config + "chapters/chapter1.tres"))
	manifest.endings.append(_save(ending, config + "endings/first_ending.tres"))
	manifest.flags = _save(VNEngineFlagList.new(), config + "flags/_flags.tres")
	manifest.title = _save(title, config + "screens/title.tres")
	return _write_manifest(manifest, config + "game.tres")


func _write_manifest(manifest: VNEngineGameManifest, path: String) -> String:
	manifest.game_id = game_id
	manifest.source_language = source_language
	manifest.languages = languages
	if ResourceSaver.save(manifest, path) != OK:
		return "Could not write %s." % path
	return ""


func _copy_sample(folder: String) -> String:
	var files: PackedStringArray = []
	_list_sample("", files)
	for relative in files:
		var source: String = SAMPLE_ROOT + relative
		var target: String = folder + relative
		DirAccess.make_dir_recursive_absolute(target.get_base_dir())
		if relative.get_extension() in ["tres", "txt", "tscn", "md"]:
			var text: String = FileAccess.get_file_as_string(source)
			var file: FileAccess = FileAccess.open(target, FileAccess.WRITE)
			if file == null:
				return "Could not write %s." % target
			file.store_string(_moved(text, folder))
			file.close()
		elif DirAccess.copy_absolute(source, target) != OK:
			return "Could not copy %s." % source
	var manifest := ResourceLoader.load(folder + "config/game.tres", "", ResourceLoader.CACHE_MODE_IGNORE) as VNEngineGameManifest
	if manifest == null:
		return "Could not read the copied game.tres."
	return _write_manifest(manifest, folder + "config/game.tres")


func _list_sample(relative: String, files: PackedStringArray) -> void:
	var dir: DirAccess = DirAccess.open(SAMPLE_ROOT + relative)
	for file_name in dir.get_files():
		if file_name.get_extension() in ["import", "uid"] or file_name == "play_sample_game.tscn":
			continue
		files.append(relative + file_name)
	for sub in dir.get_directories():
		if relative == "" and sub == "translations":
			continue
		_list_sample(relative + sub + "/", files)


func _moved(text: String, folder: String) -> String:
	var uid_rx: RegEx = RegEx.create_from_string(" uid=\"uid://[a-z0-9]+\"")
	var lines: PackedStringArray = text.replace(SAMPLE_ROOT, folder).split("\n")
	for i in lines.size():
		var line: String = lines[i]
		if line.begins_with("[gd_resource") or line.begins_with("[gd_scene") or (line.begins_with("[ext_resource") and line.contains("path=\"" + folder)):
			lines[i] = uid_rx.sub(line, "")
	return "\n".join(lines)


func _write_scene(folder: String) -> String:
	var text: String = "[gd_scene load_steps=2 format=3]\n\n"
	text += "[ext_resource type=\"PackedScene\" path=\"%s\" id=\"1_main\"]\n\n" % MAIN_SCENE
	text += "[node name=\"PlayGame\" instance=ExtResource(\"1_main\")]\n"
	text += "content_root = \"%s\"\n" % folder
	var file: FileAccess = FileAccess.open(folder + SCENE_NAME, FileAccess.WRITE)
	if file == null:
		return "Could not write %s." % (folder + SCENE_NAME)
	file.store_string(text)
	file.close()
	return ""
