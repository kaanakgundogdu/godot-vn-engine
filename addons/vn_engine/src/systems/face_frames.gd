class_name VNEngineFaceFrames
extends RefCounted

const KINDS: Array[String] = ["mouth", "blink"]

static var _cache: Dictionary = {}
static var _suffix: RegEx = null


static func find(base_path: String) -> Dictionary:
	if _cache.has(base_path):
		return _cache[base_path]

	var frames: Dictionary = {}
	for kind: String in KINDS:
		var list: Array[Texture2D] = []
		frames[kind] = list

	if base_path != "" and ResourceLoader.exists(base_path):
		var stem: String = base_path.get_basename()
		var ext: String = "." + base_path.get_extension()
		for kind: String in KINDS:
			var list: Array[Texture2D] = _numbered(stem + "_" + kind, ext)
			if list.is_empty():
				list = _strip(stem + "_" + kind + ext, base_path)
			frames[kind] = list

	_cache[base_path] = frames
	return frames


static func clear() -> void:
	_cache.clear()


static func parse(stem: String) -> Dictionary:
	if _suffix == null:
		_suffix = RegEx.create_from_string("^(.+)_(mouth|blink)([0-9]*)$")
	var found: RegExMatch = _suffix.search(stem)
	if found == null:
		return {}
	return {"base": found.get_string(1), "kind": found.get_string(2), "number": found.get_string(3).to_int()}


static func base_stem(stem: String) -> String:
	return String(parse(stem).get("base", stem))


static func _numbered(prefix: String, ext: String) -> Array[Texture2D]:
	var list: Array[Texture2D] = []
	var index: int = 1
	while ResourceLoader.exists(prefix + str(index) + ext):
		var texture: Texture2D = load(prefix + str(index) + ext) as Texture2D
		if texture == null:
			break
		list.append(texture)
		index += 1
	return list


static func _strip(path: String, base_path: String) -> Array[Texture2D]:
	var list: Array[Texture2D] = []
	if not ResourceLoader.exists(path):
		return list
	var strip: Texture2D = load(path) as Texture2D
	var base: Texture2D = load(base_path) as Texture2D
	if strip == null or base == null or base.get_width() <= 0:
		return list
	var width: int = base.get_width()
	var count: int = floori(strip.get_width() / float(width))
	for i: int in count:
		var atlas: AtlasTexture = AtlasTexture.new()
		atlas.atlas = strip
		atlas.region = Rect2(i * width, 0, width, strip.get_height())
		list.append(atlas)
	return list
