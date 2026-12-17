class_name VNEngineCharacterSprite
extends Control

@onready var sprite: TextureRect = $Sprite
@onready var face: VNEngineFaceAnimator = VNEngineFaceAnimator.new(sprite)

var _layers: Array[TextureRect] = []
var _fade_tween: Tween
var _move_tween: Tween
var _tint_tween: Tween


func _ready() -> void:
	modulate.a = 0.0
	add_child(face)


func configure_face(member: VNEngineCastMember) -> void:
	face.configure(member)


func set_look(look: Dictionary) -> void:
	var paths: PackedStringArray = look["paths"]
	if paths.is_empty():
		return
	var textures: Array[Texture2D] = []
	for path in paths:
		if not ResourceLoader.exists(path):
			VNEngineLog.warn("CharacterSprite", "Image not found: %s" % path)
			return
		textures.append(load(path) as Texture2D)
	sprite.texture = textures[0]
	for i in range(1, textures.size()):
		if i > _layers.size():
			_layers.append(_new_layer())
		_layers[i - 1].texture = textures[i]
		sprite.move_child(_layers[i - 1], i - 1)
	for i in range(textures.size() - 1, _layers.size()):
		_layers[i].texture = null
	if look["layered"]:
		face.mode = "layer"
	face.set_base(look["face"])
	for i in range(paths.find(look["face"]), textures.size() - 1):
		sprite.move_child(_layers[i], -1)


func set_flipped(flipped: bool) -> void:
	sprite.flip_h = flipped
	for child in sprite.get_children():
		if child is TextureRect:
			child.flip_h = flipped


func _new_layer() -> TextureRect:
	var rect := TextureRect.new()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = sprite.expand_mode
	rect.stretch_mode = sprite.stretch_mode
	rect.flip_h = sprite.flip_h
	sprite.add_child(rect)
	return rect


func move_to(x_ratio: float, duration: float) -> void:
	if _move_tween and _move_tween.is_valid():
		_move_tween.kill()

	_move_tween = create_tween()
	_move_tween.set_parallel(true)
	_move_tween.tween_property(self, "anchor_left", x_ratio, duration)
	_move_tween.tween_property(self, "anchor_right", x_ratio, duration)


func enter(transition: String) -> void:
	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	if transition == "instant":
		modulate.a = 1.0
	else:
		_fade_tween = create_tween()
		_fade_tween.tween_property(self, "modulate:a", 1.0, 0.6)


func exit(transition: String) -> void:
	if transition == "instant":
		queue_free()
		return

	if _fade_tween and _fade_tween.is_valid():
		_fade_tween.kill()

	_fade_tween = create_tween()
	_fade_tween.tween_property(self, "modulate:a", 0.0, 0.3)
	_fade_tween.tween_callback(queue_free)


func focus() -> void:
	_tint_to(Color.WHITE)
	z_index = 1


func unfocus() -> void:
	_tint_to(Color(0.5, 0.5, 0.5, 1.0))
	z_index = 0


func _tint_to(color: Color) -> void:
	if _tint_tween and _tint_tween.is_valid():
		_tint_tween.kill()
	_tint_tween = create_tween()
	_tint_tween.tween_property(sprite, "modulate", color, 0.2)
