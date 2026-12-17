@tool
class_name VNEngineCastEditor
extends RefCounted

const CAST_FILE := "config/characters/_characters.tres"
const MAP_FILE := "config/asset_map/_asset_map.tres"


static func cast_of(root: String) -> VNEngineCast:
	if not ResourceLoader.exists(root + CAST_FILE):
		return null
	return load(root + CAST_FILE) as VNEngineCast


static func sprite_entry(root: String) -> VNEngineAssetMapEntry:
	if not ResourceLoader.exists(root + MAP_FILE):
		return null
	var map := load(root + MAP_FILE) as VNEngineAssetMap
	if map == null:
		return null
	for entry in map.entries:
		if entry != null and entry.kind == "character":
			return entry
	return null


static func problem(root: String, id: String) -> String:
	if not RegEx.create_from_string("^[a-z0-9_]+$").search(id):
		return "The id can only have small letters, numbers and _."
	if id == "narrator":
		return "narrator is the built-in narrator, pick another id."
	var cast: VNEngineCast = cast_of(root)
	if (cast != null and cast.get_entry(id) != null) or ResourceLoader.exists(root + "config/characters/%s.tres" % id):
		return "There is already a character called %s." % id
	if sprite_entry(root) == null:
		return "The asset map has no character entry."
	return ""


static func add(root: String, id: String, display_name: String, layered: bool) -> String:
	var error: String = problem(root, id)
	if error != "":
		return error
	var member := VNEngineCastMember.new()
	member.id = id
	member.display_name = display_name if display_name != "" else id.capitalize()
	member.default_expression = "normal"
	var path: String = root + "config/characters/%s.tres" % id
	if ResourceSaver.save(member, path) != OK:
		return "Could not write %s." % path
	member.take_over_path(path)
	var cast: VNEngineCast = cast_of(root)
	if cast == null:
		cast = VNEngineCast.new()
		cast.resource_path = root + CAST_FILE
	cast.characters.append(member)
	if ResourceSaver.save(cast, cast.resource_path) != OK:
		return "Could not write %s." % cast.resource_path
	var folder: String = sprite_entry(root).root + id + "/"
	DirAccess.make_dir_recursive_absolute(folder + "layers" if layered else folder)
	return ""


static func make_default(member: VNEngineCastMember, look: Dictionary) -> void:
	member.default_outfit = look["outfit"]
	member.default_pose = look["pose"]
	member.default_expression = look["expression"]
	member.default_shot = look["shot"]
	member.default_extras = look["extras"]
	member.default_flip = look.get("flip", false)


static func save(member: VNEngineCastMember) -> String:
	if ResourceSaver.save(member, member.resource_path) != OK:
		return "Could not write %s." % member.resource_path
	return ""


static func show_line(member: VNEngineCastMember, look: Dictionary) -> String:
	var line: String = "@show %s %s" % [member.id, look["expression"]]
	for key in ["outfit", "pose", "shot"]:
		if look[key] != "" and look[key] != member.get("default_" + key):
			line += " %s=%s" % [key, look[key]]
	if look.get("flip", member.default_flip) != member.default_flip:
		line += " flip=" + ("on" if look["flip"] else "off")
	var wanted: PackedStringArray = look["extras"]
	var worn: PackedStringArray = member.default_extras
	var put_on := PackedStringArray()
	var taken_off := PackedStringArray()
	for extra in wanted:
		if not worn.has(extra):
			put_on.append(extra)
	for extra in worn:
		if not wanted.has(extra):
			taken_off.append(extra)
	if not put_on.is_empty():
		line += "\n@wear %s %s" % [member.id, ",".join(put_on)]
	if not taken_off.is_empty():
		line += "\n@unwear %s %s" % [member.id, ",".join(taken_off)]
	return line
