@tool
class_name VNEngineProjectIndex
extends RefCounted

const MAX_AGE_MSEC := 5000
const ASSET_KINDS: PackedStringArray = ["background", "cg", "music", "sfx", "ambient", "movie", "voice"]

static var _cache: Dictionary = {}

var root: String = ""
var manifest: VNEngineGameManifest
var cast: VNEngineCast
var flag_list: VNEngineFlagList
var resolver: VNEngineAssetResolver
var sprite_entry: VNEngineAssetMapEntry
var built_msec: int = 0

var _assets: Dictionary = {}
var _catalogs: Dictionary = {}


static func for_root(game_root: String) -> VNEngineProjectIndex:
	var index: VNEngineProjectIndex = _cache.get(game_root)
	if index == null or Time.get_ticks_msec() - index.built_msec > MAX_AGE_MSEC:
		index = VNEngineProjectIndex.new()
		index._build(game_root)
		_cache[game_root] = index
	return index


static func for_file(path: String) -> VNEngineProjectIndex:
	var game_root: String = game_root_of(path)
	return for_root(game_root) if game_root != "" else null


static func game_root_of(path: String) -> String:
	var folder: String = path.get_base_dir()
	while folder.begins_with("res://") and folder != "res://":
		if FileAccess.file_exists(folder + "/config/game.tres"):
			return folder + "/"
		folder = folder.get_base_dir()
	return ""


func _build(game_root: String) -> void:
	root = game_root
	built_msec = Time.get_ticks_msec()
	var config: String = root + "config/"
	if ResourceLoader.exists(config + "game.tres"):
		manifest = ResourceLoader.load(config + "game.tres", "", ResourceLoader.CACHE_MODE_REPLACE) as VNEngineGameManifest
	if manifest != null:
		flag_list = manifest.flags
	if ResourceLoader.exists(config + "characters/_characters.tres"):
		cast = ResourceLoader.load(config + "characters/_characters.tres", "", ResourceLoader.CACHE_MODE_REPLACE) as VNEngineCast
	resolver = VNEngineAssetResolver.new()
	resolver.silent = true
	var map_path: String = config + "asset_map/_asset_map.tres"
	if ResourceLoader.exists(map_path):
		var map: VNEngineAssetMap = load(map_path) as VNEngineAssetMap
		if map != null:
			resolver.load_map(map)
			for entry in map.entries:
				if entry != null and entry.kind == "character":
					sprite_entry = entry


func cast_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	if cast != null:
		for member in cast.characters:
			if member != null and member.id != "":
				out.append(member.id)
	return out


func is_character(id: String) -> bool:
	return cast != null and cast.get_entry(id.to_lower()) != null


func catalog(char_id: String) -> VNEngineSpriteCatalog:
	char_id = char_id.to_lower()
	if not _catalogs.has(char_id):
		_catalogs[char_id] = VNEngineSpriteCatalog.scan(sprite_entry, char_id)
	return _catalogs[char_id]


func assets(kind: String) -> PackedStringArray:
	if not _assets.has(kind):
		var found: PackedStringArray = []
		if resolver._entries.has(kind):
			for id in resolver.list_all(kind):
				found.append(id.get_file() if kind == "voice" else id)
		_assets[kind] = found
	return _assets[kind]


func chapter_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	if manifest != null:
		for chapter in manifest.chapters:
			if chapter != null and chapter.id != "":
				out.append(chapter.id)
	return out


func ending_ids() -> PackedStringArray:
	var out: PackedStringArray = []
	if manifest != null:
		for ending in manifest.endings:
			if ending != null and ending.id != "":
				out.append(ending.id)
	return out


func flag_ids() -> PackedStringArray:
	return flag_list.ids() if flag_list != null else PackedStringArray()


func values(kind: String, char_id: String = "") -> PackedStringArray:
	match kind:
		"character":
			return cast_ids()
		"expression", "outfit", "pose", "extra":
			if char_id == "" or not is_character(char_id):
				return PackedStringArray()
			var looks: VNEngineSpriteCatalog = catalog(char_id)
			match kind:
				"expression":
					return looks.expressions
				"outfit":
					return looks.outfits
				"pose":
					return looks.poses
				_:
					return looks.extras
		"background", "cg", "music", "sfx", "ambient", "movie", "voice":
			return assets(kind)
		"chapter":
			return chapter_ids()
		"ending":
			return ending_ids()
		"flag", "condition":
			return flag_ids()
	var fixed: Variant = VNEngineCommandDocs.ENUMS.get(kind)
	if fixed is Array:
		return PackedStringArray(fixed)
	return PackedStringArray()
