@tool
class_name VNEngineThemeBuilder
extends RefCounted

const THEMES := "res://addons/vn_engine/src/themes/"
const PRESETS := {
	"Night": {"path": THEMES + "vn_default.tres", "accent": Color(0.45, 0.8, 1.0), "text": Color(0.8, 0.8, 0.85), "seen": Color(0.72, 0.78, 0.88)},
	"Paper": {"path": THEMES + "paper.tres", "accent": Color(0.75, 0.38, 0.2), "text": Color(0.22, 0.2, 0.18), "seen": Color(0.5, 0.46, 0.42)},
	"Classic": {"path": THEMES + "classic.tres", "accent": Color(1.0, 0.85, 0.45), "text": Color(0.92, 0.94, 1.0), "seen": Color(0.7, 0.76, 0.92)},
}
const STORY_TEXT := [&"VNDialogText", &"VNChoiceText", &"VNLogText"]
const BOX := [&"panel", &"VNDialogBox"]
const LOOK := "vn_look"


static func presets() -> PackedStringArray:
	var names := PackedStringArray()
	for preset: String in PRESETS:
		if ResourceLoader.exists(PRESETS[preset]["path"]):
			names.append(preset)
	return names


static func defaults(preset: String) -> Dictionary:
	var source: Theme = load(PRESETS[preset]["path"])
	var settings: Dictionary = {
		"preset": preset,
		"accent": PRESETS[preset]["accent"],
		"text": PRESETS[preset]["text"],
		"box": Color.BLACK,
		"corner": 0,
		"font": null,
	}
	var box := _box(source)
	if box != null:
		settings["box"] = box.bg_color
		settings["corner"] = box.corner_radius_top_left
	return settings


static func settings_of(theme: Theme) -> Dictionary:
	if theme == null or not theme.has_meta(LOOK):
		return {}
	var look: Dictionary = theme.get_meta(LOOK)
	if not PRESETS.has(look.get("preset", "")):
		return {}
	var settings: Dictionary = defaults(look["preset"])
	settings.merge(look, true)
	settings["font"] = theme.default_font
	return settings


static func build(settings: Dictionary) -> Theme:
	var preset: Dictionary = PRESETS[settings["preset"]]
	var source: Theme = load(preset["path"])
	var theme: Theme = source.duplicate(true)
	var swaps: Array = [[preset["accent"], settings["accent"]], [preset["text"], settings["text"]]]
	var original := defaults(settings["preset"])
	for type in theme.get_type_list():
		for item in theme.get_color_list(type):
			theme.set_color(item, type, _swap(theme.get_color(item, type), swaps))
		for item in theme.get_stylebox_list(type):
			var style: StyleBox = theme.get_stylebox(item, type).duplicate()
			if style is StyleBoxFlat:
				var flat := style as StyleBoxFlat
				flat.bg_color = _swap(flat.bg_color, swaps)
				flat.border_color = _swap(flat.border_color, swaps)
				if settings["corner"] != original["corner"]:
					_round(flat, settings["corner"], original["corner"])
			elif style is StyleBoxLine:
				(style as StyleBoxLine).color = _swap((style as StyleBoxLine).color, swaps)
			theme.set_stylebox(item, type, style)
		for item in theme.get_font_list(type):
			var variation := theme.get_font(item, type) as FontVariation
			if variation != null and variation.base_font == null and settings["font"] != null:
				variation = variation.duplicate()
				variation.base_font = settings["font"]
				theme.set_font(item, type, variation)
	if settings["text"] != original["text"]:
		for type in STORY_TEXT:
			theme.set_color(&"default_color", type, Color(settings["text"], 1.0))
	var box := _box(theme)
	if box != null:
		box.bg_color = settings["box"]
	theme.default_font = settings["font"]
	var look: Dictionary = settings.duplicate()
	look.erase("font")
	theme.set_meta(LOOK, look)
	return theme


static func seen_color(settings: Dictionary) -> Color:
	var preset: Dictionary = PRESETS[settings["preset"]]
	if settings["text"] == preset["text"]:
		return preset["seen"]
	return Color(settings["text"], 0.6)


static func _round(flat: StyleBoxFlat, corner: int, original: int) -> void:
	for side in [CORNER_TOP_LEFT, CORNER_TOP_RIGHT, CORNER_BOTTOM_RIGHT, CORNER_BOTTOM_LEFT]:
		var radius: int = flat.get_corner_radius(side)
		if radius == 0:
			continue
		flat.set_corner_radius(side, corner if original == 0 else roundi(radius * float(corner) / original))


static func _box(theme: Theme) -> StyleBoxFlat:
	if not theme.has_stylebox(BOX[0], BOX[1]):
		return null
	return theme.get_stylebox(BOX[0], BOX[1]) as StyleBoxFlat


static func _swap(color: Color, swaps: Array) -> Color:
	for pair: Array in swaps:
		var from: Color = pair[0]
		if absf(color.r - from.r) < 0.01 and absf(color.g - from.g) < 0.01 and absf(color.b - from.b) < 0.01:
			var to: Color = pair[1]
			return Color(to.r, to.g, to.b, color.a)
	return color
