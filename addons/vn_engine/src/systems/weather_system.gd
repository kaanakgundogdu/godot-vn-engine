class_name VNEngineWeatherSystem
extends Node2D

const FOG_SHADER: Shader = preload("res://addons/vn_engine/src/shaders/fog.gdshader")
const RAIN_COUNT := 500
const SNOW_COUNT := 220

const LAYERS: PackedStringArray = ["behind", "front", "top"]

@export var runner: VNEngineStoryRunner

var _layers: Dictionary = {}
var _rain_texture: ImageTexture
var _snow_texture: ImageTexture


class Layer:
	var holder: Node2D
	var item: CanvasItem
	var type: String = ""
	var strength: float = 0.0
	var fade_in: Tween


func _ready() -> void:
	if runner:
		runner.state_restored.connect(_on_state_restored)
		runner.register_manager(self)
	VNEngineMain.settings().changed.connect(_update_top)


func type_at(at: String) -> String:
	return _layers[at].type if _layers.has(at) else ""


func strength_at(at: String) -> float:
	return _layers[at].strength if _layers.has(at) else 0.0


func set_weather(type: String, strength: float, fade: float, at: String = "front") -> void:
	var layer: Layer = _layer(at)
	if type == layer.type and is_equal_approx(strength, layer.strength):
		return
	var same_fog: bool = type == "fog" and type == layer.type
	layer.strength = strength
	if same_fog:
		_tween_fog(layer.item, strength, fade)
		return
	_drop(layer, fade)
	layer.type = type
	layer.item = _build(type, strength)
	layer.holder.add_child(layer.item)
	if fade <= 0.0:
		return
	layer.item.modulate.a = 0.0
	layer.fade_in = layer.item.create_tween()
	layer.fade_in.tween_property(layer.item, "modulate:a", 1.0, fade)


func stop(fade: float, at: String = "") -> void:
	for id: String in _layers:
		if at != "" and id != at:
			continue
		var layer: Layer = _layers[id]
		_drop(layer, fade)
		layer.type = ""
		layer.strength = 0.0


func _layer(at: String) -> Layer:
	if not _layers.has(at):
		var layer := Layer.new()
		layer.holder = _make_holder(at)
		_layers[at] = layer
		_update_top()
	return _layers[at]


func _make_holder(at: String) -> Node2D:
	if at == "front":
		return self
	var holder := Node2D.new()
	holder.name = "Weather" + at.capitalize()
	if at == "behind":
		var characters: Node = runner.ctx.characters
		characters.add_sibling(holder)
		characters.get_parent().move_child(holder, characters.get_index())
	else:
		runner.ctx.dialog_ui.add_sibling(holder)
	return holder


func _update_top() -> void:
	if _layers.has("top"):
		_layers["top"].holder.visible = not VNEngineHighContrast.on()


func _drop(layer: Layer, fade: float) -> void:
	var old: CanvasItem = layer.item
	layer.item = null
	if old == null:
		return
	if fade <= 0.0:
		old.queue_free()
		return
	var tween: Tween = old.create_tween()
	tween.tween_property(old, "modulate:a", 0.0, fade)
	tween.tween_callback(old.queue_free)


func _tween_fog(fog: CanvasItem, strength: float, fade: float) -> void:
	var rect: ColorRect = fog as ColorRect
	var material: ShaderMaterial = rect.material as ShaderMaterial
	if fade <= 0.0:
		material.set_shader_parameter("strength", strength)
		return
	var from: float = material.get_shader_parameter("strength")
	rect.create_tween().tween_method(func(value: float) -> void: material.set_shader_parameter("strength", value), from, strength, fade)


func _on_state_restored(state: VNEngineStoryState) -> void:
	for at in LAYERS:
		_restore(at, state.weather.get(at, {}))


func _restore(at: String, data: Dictionary) -> void:
	var type: String = data.get("type", "")
	var strength: float = data.get("strength", 0.6)
	if type == "" and not _layers.has(at):
		return
	var layer: Layer = _layer(at)
	if layer.item != null and type == layer.type and is_equal_approx(strength, layer.strength):
		if layer.fade_in and layer.fade_in.is_valid():
			layer.fade_in.kill()
		layer.item.modulate.a = 1.0
		return
	for child: Node in layer.holder.get_children():
		child.queue_free()
	layer.item = null
	layer.type = ""
	layer.strength = 0.0
	if type != "":
		set_weather(type, strength, 0.0, at)


func _build(type: String, strength: float) -> CanvasItem:
	match type:
		"rain":
			return _build_rain(strength)
		"snow":
			return _build_snow(strength)
	return _build_fog(strength)


func _screen() -> Vector2:
	return get_viewport_rect().size


func _build_rain(strength: float) -> CPUParticles2D:
	var screen: Vector2 = _screen()
	var rain := CPUParticles2D.new()
	rain.texture = _rain_tex()
	rain.amount = maxi(int(RAIN_COUNT * strength), 1)
	rain.lifetime = 0.8
	rain.preprocess = 0.8
	rain.position = Vector2(screen.x * 0.5, -60.0)
	rain.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	rain.emission_rect_extents = Vector2(screen.x * 0.5 + 300.0, 1.0)
	rain.direction = Vector2(0.2, 1.0)
	rain.spread = 1.5
	rain.gravity = Vector2.ZERO
	rain.initial_velocity_min = 1500.0
	rain.initial_velocity_max = 1900.0
	rain.scale_amount_min = 0.8
	rain.scale_amount_max = 1.4
	rain.color = Color(0.82, 0.9, 1.0, 0.85)
	rain.particle_flag_align_y = true
	return rain


func _build_snow(strength: float) -> CPUParticles2D:
	var screen: Vector2 = _screen()
	var snow := CPUParticles2D.new()
	snow.texture = _snow_tex()
	snow.amount = maxi(int(SNOW_COUNT * strength), 1)
	snow.lifetime = 14.0
	snow.preprocess = 14.0
	snow.position = Vector2(screen.x * 0.5, -30.0)
	snow.emission_shape = CPUParticles2D.EMISSION_SHAPE_RECTANGLE
	snow.emission_rect_extents = Vector2(screen.x * 0.5 + 150.0, 1.0)
	snow.direction = Vector2(0.15, 1.0)
	snow.spread = 25.0
	snow.gravity = Vector2(0.0, 6.0)
	snow.initial_velocity_min = 55.0
	snow.initial_velocity_max = 110.0
	snow.tangential_accel_min = -12.0
	snow.tangential_accel_max = 12.0
	snow.scale_amount_min = 0.5
	snow.scale_amount_max = 1.5
	snow.color = Color(1.0, 1.0, 1.0, 0.9)
	return snow


func _build_fog(strength: float) -> ColorRect:
	var screen: Vector2 = _screen()
	var fog := ColorRect.new()
	fog.size = screen
	fog.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var material := ShaderMaterial.new()
	material.shader = FOG_SHADER
	material.set_shader_parameter("strength", strength)
	material.set_shader_parameter("aspect", screen.x / screen.y)
	fog.material = material
	return fog


func _rain_tex() -> ImageTexture:
	if _rain_texture == null:
		var image := Image.create(4, 72, false, Image.FORMAT_RGBA8)
		for y: int in 72:
			var alpha: float = pow(float(y) / 71.0, 1.3)
			image.set_pixel(0, y, Color(1, 1, 1, alpha * 0.3))
			image.set_pixel(1, y, Color(1, 1, 1, alpha))
			image.set_pixel(2, y, Color(1, 1, 1, alpha))
			image.set_pixel(3, y, Color(1, 1, 1, alpha * 0.3))
		_rain_texture = ImageTexture.create_from_image(image)
	return _rain_texture


func _snow_tex() -> ImageTexture:
	if _snow_texture == null:
		var size: int = 24
		var image := Image.create(size, size, false, Image.FORMAT_RGBA8)
		var center: float = (size - 1) * 0.5
		for y: int in size:
			for x: int in size:
				var dist: float = Vector2(x - center, y - center).length() / center
				var alpha: float = clampf(1.0 - dist, 0.0, 1.0)
				image.set_pixel(x, y, Color(1, 1, 1, alpha * alpha * (3.0 - 2.0 * alpha)))
		_snow_texture = ImageTexture.create_from_image(image)
	return _snow_texture
