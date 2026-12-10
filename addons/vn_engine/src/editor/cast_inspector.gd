@tool
class_name VNEngineCastInspector
extends EditorInspectorPlugin

const FIELDS := {
	"default_outfit": "outfits",
	"default_pose": "poses",
	"default_expression": "expressions",
	"default_shot": "shots",
}


func _can_handle(object: Object) -> bool:
	return object is VNEngineCastMember


func _parse_property(object: Object, _type: Variant.Type, name: String, _hint_type: PropertyHint, _hint_string: String, _usage_flags: int, _wide: bool) -> bool:
	if not FIELDS.has(name):
		return false
	var member := object as VNEngineCastMember
	var entry: VNEngineAssetMapEntry = VNEngineCastEditor.sprite_entry(game_root(member.resource_path))
	if entry == null or member.id == "":
		return false
	var values: PackedStringArray = VNEngineSpriteCatalog.scan(entry, member.id).get(FIELDS[name])
	if values.is_empty():
		return false
	add_property_editor(name, Choice.new(values))
	return true


static func game_root(path: String) -> String:
	var folder: String = path.get_base_dir()
	while folder.begins_with("res://") and folder != "res://":
		if FileAccess.file_exists(folder + "/config/game.tres"):
			return folder + "/"
		folder = folder.get_base_dir()
	return ""


class Choice extends EditorProperty:
	var _values: PackedStringArray
	var _button := OptionButton.new()

	func _init(values: PackedStringArray) -> void:
		_values = values
		_button.clip_text = true
		add_child(_button)
		add_focusable(_button)
		_button.item_selected.connect(func(index: int) -> void: emit_changed(get_edited_property(), _button.get_item_metadata(index)))

	func _update_property() -> void:
		var current: String = get_edited_object().get(get_edited_property())
		_button.clear()
		for value in _values:
			_button.add_item(value)
			_button.set_item_metadata(_button.item_count - 1, value)
		if not current in _values:
			_button.add_item("%s (no image)" % current if current != "" else "-")
			_button.set_item_metadata(_button.item_count - 1, current)
		_button.select(_values.find(current) if current in _values else _button.item_count - 1)
