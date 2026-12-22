class_name VNEngineCharacterLayer
extends Control

@export var runner: VNEngineStoryRunner
@export var sprite_scene: PackedScene
@export var cast: VNEngineCast
@export var positions: Dictionary = {
	"far_left": 0.1,
	"left": 0.25,
	"center": 0.5,
	"right": 0.75,
	"far_right": 0.9,
}

var active_sprites: Dictionary = {}

var _speaker: String = ""


func _ready() -> void:
	if cast == null:
		var db_path: String = VNEnginePaths.cast_file()
		if ResourceLoader.exists(db_path):
			var db: VNEngineCast = load(db_path) as VNEngineCast
			if db != null:
				cast = db
			else:
				VNEngineLog.warn("CharacterLayer", "'%s' is not a Cast resource" % db_path)
		else:
			VNEngineLog.warn("CharacterLayer", "Character database not found: '%s'" % db_path)

	if runner:
		runner.register_manager(self)
		runner.dialog_started.connect(_on_dialog_started)
		runner.state_restored.connect(_on_state_restored)


func show_character(id: String, outfit: String, pose: String, expression: String, shot: String, position_str: String, transition: String) -> void:
	var key := id.to_lower()
	var entry := _get_db_entry(key)

	var out := outfit
	if out == "" and entry != null:
		out = entry.default_outfit
	var ps := pose
	if ps == "" and entry != null:
		ps = entry.default_pose
	var sh := shot
	if sh == "" and entry != null:
		sh = entry.default_shot

	if active_sprites.has(key):
		var existing: VNEngineCharacterSprite = active_sprites[key]
		if expression != "":
			existing.set_look(_look(key, out, ps, expression, sh))
		if position_str != "":
			existing.move_to(_resolve_position(position_str), 0.4)
		return

	var expr := expression
	if expr == "" and entry != null:
		expr = entry.default_expression
	var pos := position_str if position_str != "" else "center"

	var sprite := sprite_scene.instantiate() as VNEngineCharacterSprite
	add_child(sprite)
	active_sprites[key] = sprite
	_order_sprites()
	sprite.configure_face(entry)

	sprite.set_look(_look(key, out, ps, expr, sh))

	if entry != null and entry.sprite_scale != 1.0:
		sprite.offset_left *= entry.sprite_scale
		sprite.offset_right *= entry.sprite_scale
		sprite.offset_top *= entry.sprite_scale

	var ratio := _resolve_position(pos)
	sprite.anchor_left = ratio
	sprite.anchor_right = ratio

	sprite.enter(transition)


func refresh(id: String) -> void:
	var key := id.to_lower()
	var shown: Variant = runner.ctx.state.characters.get(key)
	if not active_sprites.has(key) or not shown is Dictionary:
		return
	active_sprites[key].set_look(_look(key, shown.get("outfit", ""), shown.get("pose", ""), shown.get("expression", ""), shown.get("shot", "")))


func extras_of(id: String) -> PackedStringArray:
	var shown: Variant = runner.ctx.state.characters.get(id)
	if shown is Dictionary and shown.has("extras"):
		return PackedStringArray(shown["extras"])
	var entry := _get_db_entry(id)
	return entry.default_extras if entry != null else PackedStringArray()


func _look(key: String, outfit: String, pose: String, expression: String, shot: String) -> Dictionary:
	return runner.ctx.assets.resolve_look(key, outfit, pose, expression, shot, extras_of(key))


func face_of(id: String) -> VNEngineFaceAnimator:
	var sprite: VNEngineCharacterSprite = active_sprites.get(id.to_lower())
	return sprite.face if sprite != null else null


func hide_character(id: String, transition: String) -> void:
	var key := id.to_lower()
	if not active_sprites.has(key):
		return
	var sprite: VNEngineCharacterSprite = active_sprites[key]
	sprite.exit(transition)
	active_sprites.erase(key)
	if _speaker == key:
		_speaker = ""


func move_character(id: String, position_str: String, duration: float) -> void:
	var key := id.to_lower()
	if not active_sprites.has(key):
		return
	active_sprites[key].move_to(_resolve_position(position_str), duration)


func flip_character(id: String, flip: bool) -> void:
	var key := id.to_lower()
	if active_sprites.has(key):
		active_sprites[key].set_flipped(flip)


func _resolve_position(pos_str: String) -> float:
	if positions.has(pos_str):
		return positions[pos_str]
	if pos_str.is_valid_float():
		return pos_str.to_float()
	VNEngineLog.warn("CharacterLayer", "Unknown position '%s', defaulting to 0.5 (center)" % pos_str)
	return 0.5


func _get_db_entry(id: String) -> VNEngineCastMember:
	if cast == null:
		return null
	return cast.get_entry(id)


func _on_dialog_started(node: VNEngineStoryNode) -> void:
	var speaker := node.speaker_id.to_lower()
	if speaker.is_empty():
		return
	if not active_sprites.has(speaker):
		return
	_focus(speaker)


func _focus(speaker: String) -> void:
	_speaker = speaker
	for char_id in active_sprites.keys():
		if char_id == speaker:
			active_sprites[char_id].focus()
		else:
			active_sprites[char_id].unfocus()
	_order_sprites()


func _order_sprites() -> void:
	for char_id in active_sprites.keys():
		if char_id != _speaker:
			move_child(active_sprites[char_id], -1)
	if active_sprites.has(_speaker):
		move_child(active_sprites[_speaker], -1)


func _on_state_restored(state: VNEngineStoryState) -> void:
	for char_id in active_sprites.keys():
		active_sprites[char_id].queue_free()
	active_sprites.clear()
	_speaker = ""

	for id in state.characters.keys():
		var value: Variant = state.characters[id]
		var expr := ""
		var pos := "center"

		var outfit := ""
		var pose := ""
		var shot := ""
		var entry := _get_db_entry(id)
		var flip: bool = entry != null and entry.default_flip

		if typeof(value) == TYPE_STRING:
			expr = value
		elif typeof(value) == TYPE_DICTIONARY:
			expr = value.get("expression", "")
			pos = value.get("position", "center")
			outfit = value.get("outfit", "")
			pose = value.get("pose", "")
			shot = value.get("shot", "")
			flip = value.get("flip", flip)

		show_character(id, outfit, pose, expr, shot, pos, "instant")
		flip_character(id, flip)

	_focus(state.last_speaker)
