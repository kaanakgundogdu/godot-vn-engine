class_name VNEngineAssetResolver
extends RefCounted

var _entries: Dictionary = {}
var _cache: Dictionary = {}
var _warned: Dictionary = {}

var silent: bool = false


func load_map(map: VNEngineAssetMap) -> void:
	_entries.clear()
	_cache.clear()

	if map == null:
		return

	for entry: VNEngineAssetMapEntry in map.entries:
		if entry == null:
			continue
		_entries[entry.kind] = entry


func resolve(kind: String, name: String) -> String:
	if kind == "voice":
		var voice_path: String = _resolve_voice_file(name)
		if voice_path == "":
			_warn_once(kind, name, "'%s' (kind=voice) not found for language '%s'" % [name, VNEngineLocale.current()])
		return voice_path
	var cache_key: String = kind + "|" + name
	if _cache.has(cache_key):
		return _cache[cache_key]

	var entry: VNEngineAssetMapEntry = _entries.get(kind, null)
	if entry == null and kind == "ambient":
		entry = _entries.get("sfx", null)
	if entry == null:
		_warn_once(kind, name, "'%s' (kind=%s) not found: no entry for this kind in asset_map.tres" % [name, kind])
		_cache[cache_key] = ""
		return ""

	var tried: Array[String] = []
	for ext: String in entry.extensions:
		var path: String = entry.root + name + ext
		tried.append(path)
		if ResourceLoader.exists(path):
			_cache[cache_key] = path
			return path

	_warn_once(kind, name, "'%s' (kind=%s) not found, tried paths: %s" % [name, kind, str(tried)])
	_cache[cache_key] = ""
	return ""


func resolve_character(char_id: String, outfit: String, pose: String, expression: String, shot: String) -> String:
	var cache_key: String = "character|%s|%s|%s|%s|%s" % [char_id, outfit, pose, expression, shot]
	if _cache.has(cache_key):
		return _cache[cache_key]

	var entry: VNEngineAssetMapEntry = _entries.get("character", null)
	if entry == null:
		_warn_once("character", char_id, "'%s' (kind=character) not found: no 'character' entry in asset_map.tres" % char_id)
		_cache[cache_key] = ""
		return ""

	var suffix: String = "%s_%s_%s_%s_%s" % [char_id, outfit, pose, expression, shot]
	var tried: Array[String] = []
	for ext: String in entry.extensions:
		var path: String = entry.root + char_id + "/" + suffix + ext
		tried.append(path)
		if ResourceLoader.exists(path):
			_cache[cache_key] = path
			return path

	_warn_once("character", char_id, "'%s' (kind=character) not found, tried paths: %s" % [suffix, str(tried)])
	_cache[cache_key] = ""
	return ""


func is_layered(char_id: String) -> bool:
	var cache_key: String = "layered|" + char_id
	if not _cache.has(cache_key):
		var entry: VNEngineAssetMapEntry = _entries.get("character", null)
		_cache[cache_key] = entry != null and DirAccess.dir_exists_absolute(entry.root + char_id + "/layers")
	return _cache[cache_key]


func resolve_look(char_id: String, outfit: String, pose: String, expression: String, shot: String, extras: PackedStringArray = []) -> Dictionary:
	if not is_layered(char_id):
		var path: String = resolve_character(char_id, outfit, pose, expression, shot)
		return {"paths": PackedStringArray([path] if path != "" else []), "face": path, "layered": false}
	var paths := PackedStringArray()
	var body: String = _layer(char_id, ["body_%s_%s" % [pose, shot], "body_" + pose, "body"], true)
	var face: String = _layer(char_id, ["face_%s_%s" % [expression, shot], "face_" + expression], true)
	for path in [body, _layer(char_id, ["outfit_%s_%s_%s" % [outfit, pose, shot], "outfit_%s_%s" % [outfit, pose], "outfit_" + outfit], false), face]:
		if path != "":
			paths.append(path)
	for extra in extras:
		var path: String = _layer(char_id, ["extra_%s_%s_%s" % [extra, pose, shot], "extra_%s_%s" % [extra, pose], "extra_" + extra], true)
		if path != "":
			paths.append(path)
	return {"paths": paths, "face": face, "layered": true}


func _layer(char_id: String, names: Array, needed: bool) -> String:
	var cache_key: String = "layer|%s|%s" % [char_id, names[0]]
	if _cache.has(cache_key):
		return _cache[cache_key]
	var entry: VNEngineAssetMapEntry = _entries.get("character")
	var folder: String = entry.root + char_id + "/layers/"
	for file_name: String in names:
		for ext: String in entry.extensions:
			if ResourceLoader.exists(folder + file_name + ext):
				_cache[cache_key] = folder + file_name + ext
				return folder + file_name + ext
	if needed:
		_warn_once("character", char_id + "|" + names[0], "'%s' layer of '%s' not found in %s" % [names[0], char_id, folder])
	_cache[cache_key] = ""
	return ""


func resolve_side(char_id: String, expression: String) -> String:
	var cache_key: String = "side|%s|%s" % [char_id, expression]
	if _cache.has(cache_key):
		return _cache[cache_key]

	var found: String = ""
	var entry: VNEngineAssetMapEntry = _entries.get("side", null)
	if entry != null and char_id != "":
		var names: Array[String] = []
		if expression != "":
			names.append("%s_%s" % [char_id, expression])
		names.append(char_id)
		for file_name: String in names:
			for ext: String in entry.extensions:
				var path: String = entry.root + char_id + "/" + file_name + ext
				if ResourceLoader.exists(path):
					found = path
					break
			if found != "":
				break

	_cache[cache_key] = found
	return found


func exists(kind: String, name: String) -> bool:
	return resolve(kind, name) != ""


func resolve_voice(char_id: String, line_id: String) -> String:
	return _resolve_voice_file("%s/%s" % [char_id, line_id])


func _resolve_voice_file(name: String) -> String:
	var language: String = VNEngineLocale.current()
	var cache_key: String = "voice|%s|%s" % [language, name]
	if _cache.has(cache_key):
		return _cache[cache_key]

	var found: String = ""
	var entry: VNEngineAssetMapEntry = _entries.get("voice", null)
	if entry != null:
		var languages: Array[String] = [language]
		if VNEngineLocale.source != language:
			languages.append(VNEngineLocale.source)
		for code: String in languages:
			for ext: String in entry.extensions:
				var path: String = entry.root + code + "/" + name + ext
				if ResourceLoader.exists(path):
					found = path
					break
			if found != "":
				break

	_cache[cache_key] = found
	return found


func list_all(kind: String) -> Array[String]:
	var result: Array[String] = []

	var entry: VNEngineAssetMapEntry = _entries.get(kind, null)
	if entry == null:
		_warn_once(kind, "", "list_all: no entry for kind '%s' in asset_map.tres" % kind)
		return result

	var relative_paths: Dictionary = {}
	_scan_dir(entry.root, entry.root, relative_paths)

	var ids: Dictionary = {}
	for rel: String in relative_paths:
		for ext: String in entry.extensions:
			if rel.ends_with(ext):
				ids[rel.substr(0, rel.length() - ext.length())] = true
				break

	result.assign(ids.keys())
	result.sort()
	return result


func _scan_dir(root: String, current_path: String, out: Dictionary) -> void:
	var dir: DirAccess = DirAccess.open(current_path)
	if not dir:
		return

	dir.list_dir_begin()
	var file_name: String = dir.get_next()

	while file_name != "":
		if file_name == "." or file_name == "..":
			file_name = dir.get_next()
			continue

		var full_path: String = current_path + file_name if current_path.ends_with("/") else current_path + "/" + file_name

		if dir.current_is_dir():
			_scan_dir(root, full_path + "/", out)
		else:
			var stripped_name: String = file_name
			if stripped_name.ends_with(".import"):
				stripped_name = stripped_name.substr(0, stripped_name.length() - 7)
			elif stripped_name.ends_with(".remap"):
				stripped_name = stripped_name.substr(0, stripped_name.length() - 6)
			var stripped_path: String = current_path + stripped_name if current_path.ends_with("/") else current_path + "/" + stripped_name
			out[stripped_path.replace(root, "")] = true

		file_name = dir.get_next()

	dir.list_dir_end()


func _warn_once(kind: String, id: String, message: String) -> void:
	if silent:
		return
	var key: String = kind + "|" + id
	if _warned.has(key):
		return
	_warned[key] = true
	VNEngineLog.warn("AssetResolver", message)
