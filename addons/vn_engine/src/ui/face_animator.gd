class_name VNEngineFaceAnimator
extends Node

const MOUTH_STEP: float = 0.07
const BLINK_STEP: float = 0.045
const DOUBLE_BLINK_CHANCE: float = 0.2
const DOUBLE_BLINK_GAP: float = 0.12

var mode: String = "layer"
var lip_sync: bool = true
var blink: bool = true
var blink_interval: Vector2 = Vector2(2.0, 6.0)

var target: TextureRect
var mouth_index: int = 0
var blink_index: int = 0

var _base: Texture2D
var _mouth: Array[Texture2D] = []
var _blink: Array[Texture2D] = []
var _mouth_layer: TextureRect
var _blink_layer: TextureRect
var _talking: bool = false
var _mouth_step: int = 0
var _mouth_time: float = 0.0
var _blink_wait: float = 0.0
var _blink_steps: Array[int] = []
var _blink_time: float = 0.0


func _init(rect: TextureRect = null) -> void:
	target = rect
	set_process(false)


func configure(member: VNEngineCastMember) -> void:
	if member == null:
		return
	mode = member.face_frames
	lip_sync = member.lip_sync
	blink = member.blink
	blink_interval = member.blink_interval


func set_base(path: String) -> void:
	var frames: Dictionary = VNEngineFaceFrames.find(path)
	_mouth = frames["mouth"]
	_blink = frames["blink"]
	for layer: TextureRect in [_mouth_layer, _blink_layer]:
		if layer != null:
			layer.texture = null
	_base = target.texture
	mouth_index = 0
	_blink_steps.clear()
	blink_index = 0
	if _blink_wait <= 0.0:
		_schedule_blink()
	_sync_layers()
	_show()
	set_process(not _mouth.is_empty() or not _blink.is_empty())


func has_frames() -> bool:
	return not _mouth.is_empty() or not _blink.is_empty()


func talk(on: bool) -> void:
	if not on:
		_talking = false
		_set_mouth(0)
		return
	if _talking:
		return
	_talking = true
	_mouth_step = 0
	_mouth_time = 0.0


func set_level(level: float) -> void:
	_talking = false
	if not lip_sync or VNEngineUiMotion.reduced():
		return
	_set_mouth(roundi(clampf(level, 0.0, 1.0) * _mouth.size()))


func _process(delta: float) -> void:
	if _mouth_layer != null or _blink_layer != null:
		var solid: bool = _opaque()
		for layer: TextureRect in [_mouth_layer, _blink_layer]:
			if layer != null:
				layer.visible = solid
	if VNEngineUiMotion.reduced():
		_set_mouth(0)
		_blink_steps.clear()
		_set_blink(0)
		return
	_advance_mouth(delta)
	_advance_blink(delta)


func _opaque() -> bool:
	var alpha: float = 1.0
	var item: Node = target
	while item is CanvasItem:
		alpha *= (item as CanvasItem).modulate.a
		item = item.get_parent()
	return alpha > 0.99


func _advance_mouth(delta: float) -> void:
	if not _talking or not lip_sync or _mouth.is_empty():
		return
	_mouth_time -= delta
	if _mouth_time > 0.0:
		return
	_mouth_time = MOUTH_STEP
	var count: int = _mouth.size()
	_mouth_step = (_mouth_step + 1) % (count * 2)
	_set_mouth(_mouth_step if _mouth_step <= count else count * 2 - _mouth_step)


func _advance_blink(delta: float) -> void:
	if not blink or _blink.is_empty():
		_blink_steps.clear()
		_set_blink(0)
		return
	if _blink_steps.is_empty():
		_blink_wait -= delta
		if _blink_wait > 0.0:
			return
		if mode == "full" and mouth_index > 0:
			return
		_start_blink()
	_blink_time -= delta
	if _blink_time > 0.0:
		return
	var step: int = _blink_steps.pop_front()
	_blink_time = DOUBLE_BLINK_GAP if step < 0 else BLINK_STEP
	_set_blink(maxi(step, 0))
	if _blink_steps.is_empty():
		_schedule_blink()


func _start_blink() -> void:
	var count: int = _blink.size()
	var once: Array[int] = []
	for i: int in range(1, count + 1):
		once.append(i)
	for i: int in range(count - 1, 0, -1):
		once.append(i)
	once.append(0)
	_blink_steps = once.duplicate()
	if randf() < DOUBLE_BLINK_CHANCE:
		_blink_steps.append(-1)
		_blink_steps.append_array(once)
	_blink_time = 0.0


func _schedule_blink() -> void:
	_blink_wait = randf_range(blink_interval.x, maxf(blink_interval.x, blink_interval.y))


func _set_mouth(index: int) -> void:
	index = clampi(index, 0, _mouth.size())
	if index == mouth_index:
		return
	mouth_index = index
	if index > 0 and mode == "full":
		_blink_steps.clear()
		blink_index = 0
	_show()


func _set_blink(index: int) -> void:
	index = clampi(index, 0, _blink.size())
	if index == blink_index:
		return
	blink_index = index
	_show()


func _sync_layers() -> void:
	if mode != "layer":
		return
	if _mouth_layer == null and not _mouth.is_empty():
		_mouth_layer = _layer("Mouth")
	if _blink_layer == null and not _blink.is_empty():
		_blink_layer = _layer("Blink")


func _layer(layer_name: String) -> TextureRect:
	var rect: TextureRect = TextureRect.new()
	rect.name = layer_name
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rect.expand_mode = target.expand_mode
	rect.stretch_mode = target.stretch_mode
	rect.flip_h = target.flip_h
	target.add_child(rect)
	return rect


func _show() -> void:
	if mode == "full":
		if mouth_index > 0:
			target.texture = _mouth[mouth_index - 1]
		elif blink_index > 0:
			target.texture = _blink[blink_index - 1]
		else:
			target.texture = _base
		return
	if _mouth_layer != null:
		_mouth_layer.texture = _mouth[mouth_index - 1] if mouth_index > 0 else null
	if _blink_layer != null:
		_blink_layer.texture = _blink[blink_index - 1] if blink_index > 0 else null
