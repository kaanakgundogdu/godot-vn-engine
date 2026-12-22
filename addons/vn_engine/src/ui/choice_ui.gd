class_name VNEngineChoiceUI
extends Control

const ENTER_TIME: float = 0.18
const ENTER_STAGGER: float = 0.05
const ENTER_SLIDE_DISTANCE: float = 16.0
const HOVER_SCALE: float = 1.03
const HOVER_TIME: float = 0.1
const PICK_GLOW_TIME: float = 0.12
const PICK_GLOW_COLOR: Color = Color(1.3, 1.3, 1.3)
const OTHERS_FADE_TIME: float = 0.15
const CHOSEN_DIM: Color = Color(0.65, 0.65, 0.65)
const HINT_SCALE: float = 0.72
const NVL_LOCKED_ALPHA: float = 0.45
const NVL_LOCKED_SELECTED_ALPHA: float = 0.7
const BOX_LOCKED_ALPHA: float = 0.6
const ACCEPT_DELAY_MSEC: int = 300
const NVL_ROW_PAD: float = 4.0
const NVL_DIAL_SIZE: Vector2 = Vector2(64, 64)
const NVL_LINE_SEPARATION: int = 6
const DIAL_SIZE: Vector2 = Vector2(88, 88)
const CONTRAST_STYLES: Array[String] = ["normal", "disabled", "hover", "pressed", "hover_pressed", "focus"]

@export var runner: VNEngineStoryRunner
@export var button_container: VBoxContainer

var _choice_timer: Timer = null
var _choice_timer_target: VNEngineChoiceOption = null
var _timer_dial: VNEngineChoiceTimerDial = null
var _choice_timer_waiting: bool = false
var _choice_buttons: Dictionary = {}
var _enter_tween: Tween
var _pick_tween: Tween
var _is_locked: bool = false
var _build_id: int = 0
var _selected: Button = null
var _accept_from: int = 0
var _nvl_box: VBoxContainer = null
var _nvl_texts: Dictionary = {}
var _choice_labels: Array[RichTextLabel] = []
var _applied_text_key: String = ""
var _language: String = ""


func _ready() -> void:
	hide()
	_language = VNEngineLocale.current()

	if runner:
		runner.choices_requested.connect(_on_choices_requested)
		runner.choices_cleared.connect(_on_choices_cleared)
		runner.state_restored.connect(_on_state_restored)

	_choice_timer = Timer.new()
	_choice_timer.one_shot = true
	add_child(_choice_timer, false, Node.INTERNAL_MODE_FRONT)
	_choice_timer.timeout.connect(_on_choice_timer_timeout)

	_timer_dial = VNEngineChoiceTimerDial.new()
	_timer_dial.hide()
	add_child(_timer_dial, false, Node.INTERNAL_MODE_FRONT)

	var settings: VNEngineSettings = VNEngineMain.settings()
	if settings != null:
		settings.changed.connect(_on_settings_changed)
	_applied_text_key = _text_key()


func _process(_delta: float) -> void:
	_keep_selection()
	if _choice_timer == null or _choice_timer.is_stopped():
		return
	_timer_dial.set_time(_choice_timer.time_left, _choice_timer.wait_time)


func _notification(what: int) -> void:
	if what != NOTIFICATION_TRANSLATION_CHANGED or not is_node_ready() or _language == VNEngineLocale.current():
		return
	_language = VNEngineLocale.current()
	var vars: Dictionary = runner.state.flags if runner != null and runner.state != null else {}
	for choice: VNEngineChoiceOption in _choice_buttons:
		var btn: Button = _choice_buttons[choice]
		var label: RichTextLabel = btn.get_child(0) as RichTextLabel if is_instance_valid(btn) else null
		if label == null:
			continue
		var text: String = VNEngineTextMarkup.strip(VNEngineTextMarkup.interpolate(choice.shown_text(), vars))
		var hint: String = _hint_line(choice, vars, label) if btn.disabled else ""
		if _nvl_texts.has(choice):
			_nvl_texts[choice] = text
			label.text = "> " + VNEngineTextEffects.prepare(text) + hint.replace("
", "
  ")
		else:
			label.text = VNEngineTextEffects.prepare(text) + hint
	_applied_text_key = ""
	_on_settings_changed()


func _keep_selection() -> void:
	if _choice_buttons.is_empty() or _is_locked:
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var on_list: bool = focused is Button and _choice_buttons.values().has(focused)
	if _is_covered():
		if on_list:
			focused.release_focus()
		return
	var dialog: VNEngineDialogUI = _dialog()
	if dialog != null and dialog.is_typing():
		_accept_from = Time.get_ticks_msec() + ACCEPT_DELAY_MSEC
	if focused != null and not on_list:
		_selected = null
	elif focused == null and is_instance_valid(_selected) and _selected.is_visible_in_tree():
		_select_quietly(_selected)


func _input(event: InputEvent) -> void:
	var down: bool = event.is_action_pressed(&"ui_down")
	if not down and not event.is_action_pressed(&"ui_up"):
		return
	if _choice_buttons.is_empty() or _is_locked or _is_covered():
		return
	var focused: Control = get_viewport().gui_get_focus_owner()
	var dialog: VNEngineDialogUI = _dialog()
	var on_quick_menu: bool = focused != null and dialog != null and dialog.in_game_buttons != null and dialog.in_game_buttons.is_ancestor_of(focused)
	var rows: Array = _choice_buttons.values()
	var target: Button = rows.front() if down else rows.back()
	if (focused != null and not on_quick_menu) or not target.is_visible_in_tree():
		return
	target.grab_focus()
	get_viewport().set_input_as_handled()


func _is_covered() -> bool:
	return not VNEngineMain.instance().overlay_stack.is_empty() or VNEngineMain.input_locked() or (runner != null and runner.is_input_locked)


func _dialog() -> VNEngineDialogUI:
	return runner.ctx.dialog_ui if runner != null and runner.ctx != null else null


func _select_quietly(btn: Button) -> void:
	var speech: VNEngineSpeech = VNEngineMain.speech()
	if speech != null:
		speech.mute_focus = true
	btn.grab_focus()
	if speech != null:
		speech.mute_focus = false


func _watch_selection(choice: VNEngineChoiceOption, btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_ALL
	btn.mouse_entered.connect(_on_choice_mouse_entered.bind(btn))
	btn.mouse_exited.connect(_on_choice_mouse_exited.bind(btn))
	btn.focus_entered.connect(_on_choice_focused.bind(choice, btn))
	btn.focus_exited.connect(_refresh_row.bind(choice, btn))
	btn.gui_input.connect(_on_choice_input.bind(btn))


func _on_choice_mouse_entered(btn: Button) -> void:
	if not _is_locked and not btn.has_focus():
		_select_quietly(btn)


func _on_choice_mouse_exited(btn: Button) -> void:
	if not _is_locked and btn.has_focus():
		_selected = null
		btn.release_focus()


func _on_choice_focused(choice: VNEngineChoiceOption, btn: Button) -> void:
	_selected = btn
	_refresh_row(choice, btn)


func _on_choice_input(event: InputEvent, btn: Button) -> void:
	if event.is_action_pressed(&"ui_accept") and (_is_covered() or Time.get_ticks_msec() < _accept_from):
		btn.accept_event()


func _link_neighbors() -> void:
	var rows: Array = _choice_buttons.values()
	for i in rows.size():
		var btn: Button = rows[i]
		btn.focus_neighbor_top = btn.get_path_to(rows[i - 1])
		btn.focus_neighbor_bottom = btn.get_path_to(rows[(i + 1) % rows.size()])
		btn.focus_neighbor_left = ^"."
		btn.focus_neighbor_right = ^"."


func _refresh_row(choice: VNEngineChoiceOption, btn: Button) -> void:
	var label := btn.get_child(0) as RichTextLabel
	var selected: bool = btn.has_focus()
	label.modulate = CHOSEN_DIM if not selected and _dims_chosen(choice) else Color.WHITE
	label.remove_theme_color_override("default_color")
	var contrast: bool = VNEngineHighContrast.on()
	var color: Color = VNEngineHighContrast.TEXT if contrast else label.get_theme_color(&"default_color")
	if not btn.flat:
		if btn.disabled and not contrast:
			color.a *= BOX_LOCKED_ALPHA
		label.add_theme_color_override("default_color", color)
		return
	if selected:
		color = VNEngineHighContrast.SELECTED if contrast else btn.get_theme_color(&"font_pressed_color", &"VNChoiceButton")
	if btn.disabled:
		color.a *= NVL_LOCKED_SELECTED_ALPHA if selected else NVL_LOCKED_ALPHA
	label.add_theme_color_override("default_color", color)


func _text_key() -> String:
	return "%d:%s" % [VNEngineSettings.scaled_font_size(VNEngineStoryFonts.base_size(self)), VNEngineMain.settings().story_font]


func _on_settings_changed() -> void:
	_refresh_contrast()
	var key: String = _text_key()
	if key == _applied_text_key:
		return
	_applied_text_key = key
	var live: Array[RichTextLabel] = []
	for label in _choice_labels:
		if is_instance_valid(label):
			VNEngineSettings.apply_story_text(label, VNEngineStoryFonts.base_size(self))
			live.append(label)
	if live.is_empty():
		return
	var build_id: int = _build_id
	await get_tree().process_frame
	if build_id != _build_id:
		return
	for label in live:
		var btn := label.get_parent() as Button
		if btn == null:
			continue
		if _nvl_box != null:
			btn.custom_minimum_size.y = label.get_content_height() + NVL_ROW_PAD
		else:
			btn.custom_minimum_size.y = maxf(72.0, label.get_content_height() + 32.0)


func _on_state_restored(_state: VNEngineStoryState) -> void:
	hide()
	_clear_buttons()


func _on_choices_cleared() -> void:
	_build_id += 1
	hide()
	_clear_buttons()


func _on_choices_requested(choices: Array[VNEngineChoiceOption]) -> void:
	var choice_timer_data: Dictionary = {}
	if runner:
		choice_timer_data = runner.pending_choice_timer
		runner.pending_choice_timer = {}

	_clear_buttons()
	_build_id += 1
	_applied_text_key = _text_key()
	var build_id: int = _build_id
	var ui_def: VNEngineUiDef = VNEngineMain.game().get_ui()

	var vars: Dictionary = {}
	if runner and runner.state:
		vars = runner.state.flags

	var created_labels: Array[RichTextLabel] = []
	var nvl_page: VNEngineNvlPage = null
	if runner != null and runner.is_nvl() and runner.ctx != null and runner.ctx.dialog_ui != null:
		nvl_page = runner.ctx.dialog_ui.nvl_page

	var box_width: float = 1100.0
	if button_container:
		box_width = button_container.custom_minimum_size.x
	var content_width := maxf(box_width - 32.0, 10.0)

	for choice in choices:
		if nvl_page != null:
			var nvl_text: String = VNEngineTextMarkup.strip(VNEngineTextMarkup.interpolate(choice.shown_text(), vars))
			var nvl_btn: Button = _make_nvl_button(choice, nvl_text, vars, ui_def, created_labels)
			_nvl_box = nvl_page.choice_container()
			_nvl_box.add_child(nvl_btn)
			_nvl_texts[choice] = nvl_text
			_choice_buttons[choice] = nvl_btn
			_refresh_row(choice, nvl_btn)
			continue
		var btn := Button.new()
		btn.theme_type_variation = &"VNChoiceButton"
		btn.text = ""
		btn.custom_minimum_size.y = 72
		btn.custom_minimum_size.x = box_width
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if ui_def.ui_animations:
			btn.modulate.a = 0.0

		var label := RichTextLabel.new()
		label.theme_type_variation = &"VNChoiceText"
		label.bbcode_enabled = true
		label.fit_content = true
		label.scroll_active = false
		label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		label.mouse_filter = Control.MOUSE_FILTER_IGNORE
		VNEngineSettings.apply_story_text(label, VNEngineStoryFonts.base_size(self))
		VNEngineTextEffects.install(label, false)
		label.text = VNEngineTextEffects.prepare(VNEngineTextMarkup.strip(VNEngineTextMarkup.interpolate(choice.shown_text(), vars)))
		label.custom_minimum_size.x = content_width
		label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 16)
		btn.add_child(label)
		created_labels.append(label)
		_choice_labels.append(label)

		if choice.disabled_if != "" and VNEngineExpressionEvaluator.evaluate(choice.disabled_if, vars):
			btn.disabled = true
			label.text += _hint_line(choice, vars, label)

		btn.pressed.connect(_on_button_pressed.bind(choice))
		btn.mouse_entered.connect(_on_button_hover.bind(btn, true))
		btn.mouse_exited.connect(_on_button_hover.bind(btn, false))
		button_container.add_child(btn)
		if VNEngineHighContrast.on():
			_apply_contrast_styles(btn)
		_choice_buttons[choice] = btn
		_watch_selection(choice, btn)
		_refresh_row(choice, btn)

	_link_neighbors()
	_accept_from = Time.get_ticks_msec() + ACCEPT_DELAY_MSEC
	_speak_choices(choices, vars)

	if not choice_timer_data.is_empty() and not choices.is_empty():
		var timer_seconds: float = float(choice_timer_data.get("seconds", 0.0))
		var default_index: int = int(choice_timer_data.get("default_index", 0))
		if default_index < 0 or default_index >= choices.size():
			VNEngineLog.warn("ChoiceUI", "'@choice_timer' default_index (%d) is out of range, clamping to the last choice" % default_index)
			default_index = choices.size() - 1

		_choice_timer_target = choices[default_index]
		_choice_timer.wait_time = timer_seconds

		var dialog: VNEngineDialogUI = runner.ctx.dialog_ui if runner != null and runner.ctx != null else null
		if dialog != null and dialog.is_typing() and not runner.is_skip:
			_choice_timer_waiting = true
			if not dialog.line_revealed.is_connected(_on_line_revealed):
				dialog.line_revealed.connect(_on_line_revealed)
		else:
			_choice_timer.start()

		_timer_dial.set_time(timer_seconds, timer_seconds)
		if nvl_page != null:
			_timer_dial.custom_minimum_size = NVL_DIAL_SIZE
			_timer_dial.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
			remove_child(_timer_dial)
			_nvl_box.add_child(_timer_dial)
		_timer_dial.show()

	if nvl_page != null:
		hide()
		await get_tree().process_frame
		if build_id != _build_id:
			return
		for label in created_labels:
			var nvl_btn := label.get_parent() as Button
			if nvl_btn:
				nvl_btn.custom_minimum_size.y = label.get_content_height() + NVL_ROW_PAD
		if ui_def.ui_animations:
			await get_tree().process_frame
			if build_id == _build_id and not _is_locked:
				_play_nvl_enter_animation(ui_def.ui_animation_scale)
		return

	await get_tree().process_frame
	if build_id != _build_id:
		return
	for label in created_labels:
		var btn := label.get_parent() as Button
		if btn:
			btn.custom_minimum_size.y = maxf(72.0, label.get_content_height() + 32.0)

	show.call_deferred()

	if ui_def.ui_animations:
		await get_tree().process_frame
		if build_id == _build_id and not _is_locked:
			_play_enter_animation(ui_def.ui_animation_scale)


func _speak_choices(choices: Array[VNEngineChoiceOption], vars: Dictionary) -> void:
	var speech: VNEngineSpeech = VNEngineMain.speech()
	if speech == null or (runner != null and runner.is_skip):
		return
	for choice in choices:
		var text: String = VNEngineSpeech.plain_text(VNEngineTextMarkup.interpolate(choice.shown_text(), vars))
		if choice.disabled_if != "" and VNEngineExpressionEvaluator.evaluate(choice.disabled_if, vars):
			if not (text.ends_with(".") or text.ends_with("!") or text.ends_with("?")):
				text += "."
			text = tr("Locked: %s %s") % [text, VNEngineTextMarkup.interpolate(choice.shown_hint(), vars)]
		speech.speak(text)


func _dims_chosen(choice: VNEngineChoiceOption) -> bool:
	var save_data: VNEngineSaveData = VNEngineMain.save_data()
	if VNEngineHighContrast.on() or not VNEngineMain.game().get_ui().mark_chosen_choices or save_data == null or choice.line_id == "" or runner == null or runner.script_res == null:
		return false
	return save_data.is_choice_chosen(runner.script_res.chapter_id, choice.line_id)


func _refresh_contrast() -> void:
	var contrast: bool = VNEngineHighContrast.on()
	for choice: VNEngineChoiceOption in _choice_buttons:
		var btn: Button = _choice_buttons[choice]
		if not is_instance_valid(btn):
			continue
		_refresh_row(choice, btn)
		if btn.flat:
			continue
		for style_name in CONTRAST_STYLES:
			btn.remove_theme_stylebox_override(style_name)
		if contrast:
			_apply_contrast_styles(btn)


func _apply_contrast_styles(btn: Button) -> void:
	for style_name in ["normal", "disabled"]:
		btn.add_theme_stylebox_override(style_name, VNEngineHighContrast.box(btn.get_theme_stylebox(style_name)))
	for style_name in ["hover", "pressed", "hover_pressed", "focus"]:
		var lit: StyleBoxFlat = VNEngineHighContrast.box(btn.get_theme_stylebox(style_name))
		lit.set_border_width_all(VNEngineHighContrast.BORDER_WIDTH * 2)
		btn.add_theme_stylebox_override(style_name, lit)


func _make_nvl_button(choice: VNEngineChoiceOption, text: String, vars: Dictionary, ui_def: VNEngineUiDef, labels: Array[RichTextLabel]) -> Button:
	var btn := Button.new()
	btn.theme_type_variation = &"VNNvlChoiceButton"
	btn.flat = true
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.custom_minimum_size.y = 24.0

	var label := RichTextLabel.new()
	label.theme_type_variation = &"VNDialogText"
	label.bbcode_enabled = true
	label.fit_content = true
	label.scroll_active = false
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_constant_override("line_separation", NVL_LINE_SEPARATION)
	VNEngineSettings.apply_story_text(label, VNEngineStoryFonts.base_size(self))
	VNEngineTextEffects.install(label, false)
	label.text = "> " + VNEngineTextEffects.prepare(text)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	btn.add_child(label)
	labels.append(label)
	_choice_labels.append(label)

	if choice.disabled_if != "" and VNEngineExpressionEvaluator.evaluate(choice.disabled_if, vars):
		btn.disabled = true
		label.text += _hint_line(choice, vars, label).replace("\n", "\n  ")
	if ui_def.ui_animations:
		btn.modulate.a = 0.0

	btn.pressed.connect(_on_button_pressed.bind(choice))
	_watch_selection(choice, btn)
	return btn


func _hint_line(choice: VNEngineChoiceOption, vars: Dictionary, label: RichTextLabel) -> String:
	if choice.hint == "":
		return ""
	var size: int = roundi(label.get_theme_font_size(&"normal_font_size") * HINT_SCALE)
	var text: String = VNEngineTextMarkup.strip(VNEngineTextMarkup.interpolate(choice.shown_hint(), vars))
	return "
[font_size=%d][color=#%s]%s[/color][/font_size]" % [size, get_theme_color(&"hint_color", &"VNChoiceText").to_html(), text]


func _play_nvl_enter_animation(time_scale: float) -> void:
	if _choice_buttons.is_empty():
		return
	var index: int = 0
	_enter_tween = create_tween().set_parallel(true)
	for btn: Button in _choice_buttons.values():
		_enter_tween.tween_property(btn, "modulate:a", 1.0, ENTER_TIME * time_scale).set_delay(index * ENTER_STAGGER * time_scale)
		index += 1


func _play_enter_animation(time_scale: float) -> void:
	if button_container.get_child_count() == 0:
		return
	var index: int = 0
	var slide: float = 0.0 if VNEngineUiMotion.reduced() else ENTER_SLIDE_DISTANCE
	_enter_tween = create_tween().set_parallel(true)
	for btn: Button in button_container.get_children():
		var rest_x: float = btn.position.x
		btn.position.x = rest_x + slide
		var delay: float = index * ENTER_STAGGER * time_scale
		var time: float = ENTER_TIME * time_scale
		_enter_tween.tween_property(btn, "modulate:a", 1.0, time).set_delay(delay)
		_enter_tween.tween_property(btn, "position:x", rest_x, time).set_delay(delay)
		index += 1


func _on_button_hover(btn: Button, hovered: bool) -> void:
	var ui_def: VNEngineUiDef = VNEngineMain.game().get_ui()
	if _is_locked or btn.disabled or not ui_def.ui_animations or VNEngineUiMotion.reduced():
		return
	if btn.has_meta("hover_tween"):
		var previous: Tween = btn.get_meta("hover_tween")
		if previous != null and previous.is_valid():
			previous.kill()
	btn.pivot_offset = btn.size / 2.0
	var target: float = HOVER_SCALE if hovered else 1.0
	var hover_tween: Tween = btn.create_tween()
	hover_tween.tween_property(btn, "scale", Vector2(target, target), HOVER_TIME * ui_def.ui_animation_scale)
	btn.set_meta("hover_tween", hover_tween)


func _on_button_pressed(choice: VNEngineChoiceOption) -> void:
	if _is_locked:
		return
	_is_locked = true

	_choice_timer.stop()
	_choice_timer_waiting = false
	_choice_timer_target = null
	_timer_dial.hide()

	if choice.once and runner and runner.state:
		runner.state.seen_choices[runner.choice_key(choice)] = true

	var save_data: VNEngineSaveData = VNEngineMain.save_data()
	if save_data != null and choice.line_id != "" and runner != null and runner.script_res != null:
		save_data.mark_choice_chosen(runner.script_res.chapter_id, choice.line_id)

	var ui_def: VNEngineUiDef = VNEngineMain.game().get_ui()
	var picked: Button = _choice_buttons.get(choice)
	if not ui_def.ui_animations or picked == null or _nvl_box != null:
		_finish_choice(choice)
		return

	if _enter_tween != null and _enter_tween.is_valid():
		_enter_tween.kill()
	for btn: Button in _choice_buttons.values():
		btn.disabled = true
		btn.modulate.a = 1.0

	_pick_tween = create_tween().set_parallel(true)
	_pick_tween.tween_property(picked, "modulate", PICK_GLOW_COLOR, PICK_GLOW_TIME * ui_def.ui_animation_scale)
	for btn: Button in _choice_buttons.values():
		if btn != picked:
			_pick_tween.tween_property(btn, "modulate:a", 0.0, OTHERS_FADE_TIME * ui_def.ui_animation_scale)
	_pick_tween.chain().tween_callback(_finish_choice.bind(choice))


func _finish_choice(choice: VNEngineChoiceOption) -> void:
	hide()
	var nvl_text: String = String(_nvl_texts.get(choice, ""))
	var was_nvl: bool = _nvl_box != null
	_clear_buttons()
	if was_nvl and runner:
		runner.add_nvl_choice(nvl_text, choice)
		var dialog: VNEngineDialogUI = runner.ctx.dialog_ui if runner.ctx != null else null
		if dialog != null and dialog.nvl_page != null:
			dialog.nvl_page.add_entry("", nvl_text, "choice")
	if runner:
		runner.make_choice(choice.target_index)


func _on_line_revealed() -> void:
	if not _choice_timer_waiting:
		return
	_choice_timer_waiting = false
	_choice_timer.start()


func _clear_buttons() -> void:
	_choice_timer_waiting = false
	_is_locked = false
	_selected = null
	_choice_buttons.clear()
	_choice_labels.clear()
	if _enter_tween != null and _enter_tween.is_valid():
		_enter_tween.kill()
	if _pick_tween != null and _pick_tween.is_valid():
		_pick_tween.kill()
	if _choice_timer:
		_choice_timer.stop()
	_choice_timer_target = null
	_timer_dial.hide()
	if _timer_dial.get_parent() != self:
		if _timer_dial.get_parent() != null:
			_timer_dial.get_parent().remove_child(_timer_dial)
		add_child(_timer_dial, false, Node.INTERNAL_MODE_FRONT)
		_timer_dial.custom_minimum_size = DIAL_SIZE
		_timer_dial.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	if _nvl_box != null and is_instance_valid(_nvl_box):
		for child in _nvl_box.get_children():
			_nvl_box.remove_child(child)
			child.queue_free()
	_nvl_box = null
	_nvl_texts.clear()
	for child in button_container.get_children():
		child.queue_free()


func _on_choice_timer_timeout() -> void:
	if _choice_timer_target == null:
		return
	var target: VNEngineChoiceOption = _choice_timer_target
	_choice_timer_target = null
	_on_button_pressed(target)
