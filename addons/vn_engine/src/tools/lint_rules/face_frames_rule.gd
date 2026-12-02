@tool
class_name VNEngineFaceFramesRule
extends VNEngineAssetLintRule


func title() -> String:
	return "14. Face frames"


func run(ctx: VNEngineAssetLintContext) -> void:
	for entry in ctx.asset_map.entries:
		if entry == null or not (entry.kind == "character" or entry.kind == "side"):
			continue
		_check_root(ctx, entry)


func _check_root(ctx: VNEngineAssetLintContext, entry: VNEngineAssetMapEntry) -> void:
	var groups: Dictionary = {}
	for file in ctx.walk_files(entry.root):
		var basename: String = file["basename"]
		var extension: String = "." + basename.get_extension().to_lower()
		if not entry.extensions.is_empty() and not entry.extensions.has(extension):
			continue
		var frame: Dictionary = VNEngineFaceFrames.parse(basename.get_basename())
		if frame.is_empty():
			continue
		var key: String = "%s%s|%s|%s" % [file["rel_dir"], frame["base"], frame["kind"], extension]
		if not groups.has(key):
			groups[key] = {"base": entry.root + file["rel_dir"] + frame["base"] + extension, "kind": frame["kind"], "numbers": [], "strip": ""}
		if frame["number"] > 0:
			groups[key]["numbers"].append(frame["number"])
		else:
			groups[key]["strip"] = entry.root + file["rel_path"]

	var keys: Array = groups.keys()
	keys.sort()
	for key: String in keys:
		_check_group(ctx, groups[key])


func _check_group(ctx: VNEngineAssetLintContext, group: Dictionary) -> void:
	var base_path: String = group["base"]
	var kind: String = group["kind"]
	var numbers: Array = group["numbers"]
	var strip: String = group["strip"]
	var stem: String = base_path.get_basename()
	var ext: String = "." + base_path.get_extension()

	if not ResourceLoader.exists(base_path):
		ctx.warn("`%s` %s frames have no main sprite `%s`" % [stem.get_file(), kind, base_path])
		return
	var base: Texture2D = load(base_path) as Texture2D
	if base == null:
		return
	var size: Vector2 = base.get_size()

	numbers.sort()
	if not numbers.is_empty():
		var missing: Array[String] = []
		for i: int in range(1, numbers.back() + 1):
			if not numbers.has(i):
				missing.append("%s_%s%d" % [stem.get_file(), kind, i])
		if not missing.is_empty():
			ctx.warn("`%s` %s frames skip a number, frames after the gap are not used: missing %s" % [stem.get_file(), kind, ", ".join(missing)])
		for number: int in numbers:
			var path: String = "%s_%s%d%s" % [stem, kind, number, ext]
			var texture: Texture2D = load(path) as Texture2D
			if texture != null and texture.get_size() != size:
				ctx.warn("`%s` is %dx%d but its main sprite is %dx%d" % [path, texture.get_width(), texture.get_height(), size.x, size.y])
		if strip != "":
			ctx.warn("`%s` has both numbered %s files and a strip `%s`, the numbered files are used" % [stem.get_file(), kind, strip])
		return

	var strip_texture: Texture2D = load(strip) as Texture2D
	if strip_texture == null:
		return
	if strip_texture.get_height() != int(size.y) or strip_texture.get_width() % int(size.x) != 0:
		ctx.warn("`%s` is %dx%d, a strip must be as tall as its main sprite (%d) and a whole number of frames wide (%d each)" % [strip, strip_texture.get_width(), strip_texture.get_height(), size.y, size.x])
