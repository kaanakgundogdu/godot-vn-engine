class_name VNEngineVariablesPanel
extends Control

const EDITOR_WIDTH: float = 170.0
const MAX_ROWS_HEIGHT: float = 640.0
const FONT_SIZE: int = 22

@onready var panel: PanelContainer = $Panel
@onready var search_edit: LineEdit = %SearchEdit
@onready var scroll: ScrollContainer = %Scroll
@onready var rows: VBoxContainer = %Rows
@onready var reset_button: Button = %ResetButton


func _ready() -> void:
	theme = ThemeDB.get_default_theme().duplicate()
	for type in ["Label", "LineEdit", "Button"]:
		theme.set_font_size("font_size", type, FONT_SIZE)
	search_edit.text_changed.connect(_filter)
	reset_button.pressed.connect(_on_reset_pressed)
	visibility_changed.connect(_on_visibility_changed)


func write(flag: VNEngineFlagDef, value: Variant) -> void:
	var coerced: Variant = VNEngineMain.game().get_flag_list().coerce(flag.id, value)
	if flag.scope == "global":
		VNEngineMain.save_data().set_global_flag(flag.id, coerced)
	var runner: VNEngineStoryRunner = _runner()
	if runner != null:
		runner.state.set_flag(flag.id, coerced)
		runner.ctx.dialog_ui.redraw_line()


func read(flag: VNEngineFlagDef) -> Variant:
	var fallback: Variant = VNEngineMain.game().get_flag_list().coerce(flag.id, flag.default_value)
	if flag.scope == "global":
		return VNEngineMain.save_data().global_data["flags"].get(flag.id.to_lower(), fallback)
	var runner: VNEngineStoryRunner = _runner()
	if runner == null:
		return fallback
	return runner.state.get_flag(flag.id, fallback)


func _runner() -> VNEngineStoryRunner:
	var stage: VNEngineStageScreen = VNEngineMain.instance().screen_stack.current_screen() as VNEngineStageScreen
	if stage == null:
		return null
	return stage.story_runner


func _on_visibility_changed() -> void:
	var stage: VNEngineStageScreen = VNEngineMain.instance().screen_stack.current_screen() as VNEngineStageScreen
	if stage != null:
		stage.story_runner.ctx.dialog_ui.set_process_input(not visible)
		if visible:
			stage.on_blur()
	if visible:
		_rebuild()
		search_edit.grab_focus()


func _on_reset_pressed() -> void:
	var has_runner: bool = _runner() != null
	for flag: VNEngineFlagDef in VNEngineMain.game().get_flag_list().flags:
		if flag != null and (has_runner or flag.scope == "global"):
			write(flag, flag.default_value)
	_rebuild()


func _rebuild() -> void:
	for row: Node in rows.get_children():
		rows.remove_child(row)
		row.queue_free()
	var flag_list: VNEngineFlagList = VNEngineMain.game().get_flag_list()
	if flag_list == null:
		return
	var has_runner: bool = _runner() != null
	for flag: VNEngineFlagDef in flag_list.flags:
		if flag != null:
			rows.add_child(_build_row(flag, has_runner or flag.scope == "global"))
	_filter(search_edit.text)


func _build_row(flag: VNEngineFlagDef, editable: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.set_meta(&"search", ("%s %s" % [flag.id, flag.debug_name]).to_lower())

	var name_label := Label.new()
	name_label.text = flag.debug_name if flag.debug_name != "" else flag.id
	if flag.scope == "global":
		name_label.text += " (global)"
	name_label.tooltip_text = flag.id
	name_label.mouse_filter = MOUSE_FILTER_PASS
	name_label.size_flags_horizontal = SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	row.add_child(name_label)

	var value: Variant = read(flag)
	match flag.type:
		"bool":
			var toggle := Button.new()
			toggle.custom_minimum_size.x = EDITOR_WIDTH
			toggle.toggle_mode = true
			toggle.set_pressed_no_signal(value)
			toggle.text = str(bool(value))
			toggle.disabled = not editable
			toggle.toggled.connect(func(on: bool) -> void:
				toggle.text = str(on)
				write(flag, on))
			row.add_child(toggle)
		"int":
			var spin := SpinBox.new()
			spin.custom_minimum_size.x = EDITOR_WIDTH
			spin.min_value = flag.min_value
			spin.max_value = flag.max_value
			spin.set_value_no_signal(value)
			spin.editable = editable
			spin.value_changed.connect(func(number: float) -> void: write(flag, int(number)))
			row.add_child(spin)
		_:
			var edit := LineEdit.new()
			edit.custom_minimum_size.x = EDITOR_WIDTH
			edit.text = str(value)
			edit.editable = editable
			edit.text_changed.connect(func(text: String) -> void: write(flag, text))
			row.add_child(edit)
	return row


func _filter(text: String) -> void:
	var needle: String = text.strip_edges().to_lower()
	for row: Node in rows.get_children():
		(row as Control).visible = needle == "" or str(row.get_meta(&"search")).contains(needle)
	_fit.call_deferred()


func _fit() -> void:
	scroll.custom_minimum_size.y = minf(rows.get_combined_minimum_size().y, MAX_ROWS_HEIGHT)
	panel.reset_size()
