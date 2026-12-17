@tool
class_name VNEngineSpriteCatalog
extends RefCounted

const SHOTS: Array[String] = ["far", "mid", "close"]

var char_id: String
var layered: bool
var outfits: PackedStringArray
var poses: PackedStringArray
var expressions: PackedStringArray
var shots: PackedStringArray
var extras: PackedStringArray

var _files: Dictionary = {}
var _faces: Array[String] = []
var _combos: Dictionary = {}


static func scan(entry: VNEngineAssetMapEntry, char_id: String) -> VNEngineSpriteCatalog:
	var catalog := VNEngineSpriteCatalog.new()
	catalog.char_id = char_id
	if entry == null:
		return catalog
	var folder: String = entry.root + char_id + "/"
	catalog.layered = DirAccess.dir_exists_absolute(folder + "layers")
	if catalog.layered:
		folder += "layers/"
	catalog._list(folder, entry.extensions)
	if catalog.layered:
		catalog._read_layers()
	else:
		catalog._read_sprites()
	return catalog


func gaps(member: VNEngineCastMember) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if layered:
		_layer_gaps(member, out)
	else:
		_sprite_gaps(member, out)
	return out


func _list(folder: String, extensions: Array) -> void:
	var dir := DirAccess.open(folder)
	if dir == null:
		return
	for file_name in dir.get_files():
		if file_name.ends_with(".import"):
			file_name = file_name.trim_suffix(".import")
		elif file_name.ends_with(".remap"):
			file_name = file_name.trim_suffix(".remap")
		for ext: String in extensions:
			if file_name.ends_with(ext):
				_files[file_name.trim_suffix(ext)] = true
				break


func _stems() -> Array:
	var stems: Array = _files.keys()
	stems.sort()
	return stems


func _read_layers() -> void:
	var seen: Dictionary = {"outfit": {}, "pose": {}, "face": {}, "shot": {}, "extra": {}}
	for stem: String in _stems():
		if not VNEngineFaceFrames.parse(stem).is_empty():
			continue
		var parts: PackedStringArray = stem.split("_")
		var kind: String = parts[0]
		if kind not in ["body", "outfit", "face", "extra"]:
			continue
		var rest: PackedStringArray = parts.slice(1)
		if kind != "body":
			if rest.is_empty():
				continue
			seen[kind][rest[0]] = true
			rest = rest.slice(1)
		var pose: String = ""
		if kind != "face" and not rest.is_empty():
			pose = rest[0]
			rest = rest.slice(1)
		if rest.size() > 1 or (rest.size() == 1 and rest[0] not in SHOTS):
			_files.erase(stem)
			continue
		if pose != "":
			seen["pose"][pose] = true
		if not rest.is_empty():
			seen["shot"][rest[0]] = true
		if kind == "face":
			_faces.append(stem)
	outfits = _sorted(seen["outfit"])
	poses = _sorted(seen["pose"])
	expressions = _sorted(seen["face"])
	extras = _sorted(seen["extra"])
	_set_shots(seen["shot"])


func _read_sprites() -> void:
	var seen: Array[Dictionary] = [{}, {}, {}, {}]
	var prefix: String = char_id + "_"
	for stem: String in _stems():
		if not stem.begins_with(prefix) or not VNEngineFaceFrames.parse(stem).is_empty():
			continue
		var parts: PackedStringArray = stem.substr(prefix.length()).split("_")
		if parts.size() != 4:
			continue
		for i in 4:
			seen[i][parts[i]] = true
		_combos["%s/%s/%s" % [parts[0], parts[1], parts[3]]] = [parts[0], parts[1], parts[3]]
	outfits = _sorted(seen[0])
	poses = _sorted(seen[1])
	expressions = _sorted(seen[2])
	_set_shots(seen[3])


func _set_shots(seen: Dictionary) -> void:
	for shot in SHOTS:
		if seen.has(shot):
			shots.append(shot)


func _sorted(seen: Dictionary) -> PackedStringArray:
	var list := PackedStringArray(seen.keys())
	list.sort()
	return list


func _layer_gaps(member: VNEngineCastMember, out: Array[Dictionary]) -> void:
	var pose_list: PackedStringArray = poses if not poses.is_empty() else PackedStringArray([""])
	var shot_list: PackedStringArray = shots if not shots.is_empty() else PackedStringArray([""])
	for pose in pose_list:
		for shot in shot_list:
			if not _has(["body_%s_%s" % [pose, shot], "body_" + pose, "body"]):
				_add(out, "warn", "no body layer%s, expected: `%s`" % [_where(pose, shot), _file(["body", pose, shot])])
	for expr in expressions:
		for shot in shot_list:
			if not _has(["face_%s_%s" % [expr, shot], "face_" + expr]):
				_add(out, "info", "expression '%s' has no face%s, expected: `%s`" % [expr, _where("", shot), _file(["face", expr, shot])])
	_part_gaps(out, "outfit", outfits, pose_list, shot_list)
	_part_gaps(out, "extra", extras, pose_list, shot_list)

	var kinds: Array[String] = []
	if member == null or member.lip_sync:
		kinds.append("mouth")
	if member == null or member.blink:
		kinds.append("blink")
	for face in _faces:
		var missing: Array[String] = []
		for kind in kinds:
			if not _has([face + "_" + kind + "1", face + "_" + kind]):
				missing.append(kind)
		if not missing.is_empty():
			var expected: Array = missing.map(func(kind: String) -> String: return "`%s`" % _file([face, kind + "1"]))
			_add(out, "info", "`%s` has no %s frames (optional, named %s)" % [_file([face]), " and ".join(missing), ", ".join(expected)])


func _part_gaps(out: Array[Dictionary], kind: String, names: PackedStringArray, pose_list: PackedStringArray, shot_list: PackedStringArray) -> void:
	for part in names:
		for pose in pose_list:
			for shot in shot_list:
				var base: String = kind + "_" + part
				if not _has(["%s_%s_%s" % [base, pose, shot], base + "_" + pose, base]):
					_add(out, "info", "%s '%s' has no layer%s, expected: `%s`" % [kind, part, _where(pose, shot), _file([base, pose, shot])])


func _sprite_gaps(member: VNEngineCastMember, out: Array[Dictionary]) -> void:
	var home: String = ""
	if member != null and not (member.default_outfit == "" and member.default_pose == "" and member.default_shot == ""):
		home = "%s/%s/%s" % [member.default_outfit, member.default_pose, member.default_shot]
		for expr in expressions:
			if not _files.has("%s_%s_%s_%s_%s" % [char_id, member.default_outfit, member.default_pose, expr, member.default_shot]):
				var expected: String = "%s_%s_%s_%s_%s.png" % [char_id, member.default_outfit, member.default_pose, expr, member.default_shot]
				_add(out, "warn", "expression '%s' exists in another pose/outfit but not in the default combination (%s), expected: `%s`" % [expr, home, expected])
	var keys: Array = _combos.keys()
	keys.sort()
	for key: String in keys:
		if key == home:
			continue
		var combo: Array = _combos[key]
		for expr in expressions:
			var stem: String = "%s_%s_%s_%s_%s" % [char_id, combo[0], combo[1], expr, combo[2]]
			if not _files.has(stem):
				_add(out, "info", "expression '%s' is missing in %s, expected: `%s.png`" % [expr, key, stem])


func _has(names: Array) -> bool:
	for file_name: String in names:
		if _files.has(file_name):
			return true
	return false


func _where(pose: String, shot: String) -> String:
	if pose == "" and shot == "":
		return ""
	if pose == "" or shot == "":
		return " for " + pose + shot
	return " for %s/%s" % [pose, shot]


func _file(parts: Array) -> String:
	var path: String = "layers/"
	for part: String in parts:
		if part != "":
			path += part + "_"
	return path.trim_suffix("_") + ".png"


func _add(out: Array[Dictionary], level: String, text: String) -> void:
	out.append({"level": level, "text": "`%s`: %s" % [char_id, text]})
