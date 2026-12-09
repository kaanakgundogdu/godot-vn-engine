class_name VNEngineSettingsPanel
extends ColorRect

signal closed

const _PREVIEW_SENTENCE: String = "The quick brown fox jumps over the lazy dog."


var _window_size_choices: Array[Vector2i] = []
var _preview_tween: Tween

var _draft: VNEngineSettings

@onready var close_settings_btn: Button = %CloseSettingsButton
@onready var reset_defaults_btn: Button = %ResetDefaultsButton
@onready var settings_tabs: TabContainer = %SettingsTabs

@onready var fullscreen_toggle: CheckButton = %FullscreenToggle
@onready var window_size_option: OptionButton = %WindowSizeOption
@onready var vsync_toggle: CheckButton = %VsyncToggle

@onready var master_volume_slider: HSlider = %MasterVolumeSlider
@onready var master_volume_label: Label = %MasterVolumeLabel
@onready var music_volume_slider: HSlider = %MusicVolumeSlider
@onready var music_volume_label: Label = %MusicVolumeLabel
@onready var sfx_volume_slider: HSlider = %SfxVolumeSlider
@onready var sfx_volume_label: Label = %SfxVolumeLabel
@onready var voice_volume_slider: HSlider = %VoiceVolumeSlider
@onready var voice_volume_label: Label = %VoiceVolumeLabel
@onready var mute_on_focus_loss_toggle: CheckButton = %MuteOnFocusLossToggle
@onready var text_blips_toggle: CheckButton = %TextBlipsToggle

@onready var text_speed_slider: HSlider = %TextSpeedSlider
@onready var text_speed_preview: RichTextLabel = %TextSpeedPreview
@onready var text_scale_slider: HSlider = %TextScaleSlider
@onready var text_scale_label: Label = %TextScaleLabel
@onready var auto_speed_slider: HSlider = %AutoSpeedSlider
@onready var skip_unread_toggle: CheckButton = %SkipUnreadToggle
@onready var mark_read_text_toggle: CheckButton = %MarkReadTextToggle
@onready var dialog_opacity_slider: HSlider = %DialogOpacitySlider
@onready var dialog_opacity_label: Label = %DialogOpacityLabel
@onready var autosave_toggle: CheckButton = %AutosaveToggle
@onready var reduce_motion_toggle: CheckButton = %ReduceMotionToggle
@onready var story_font_option: OptionButton = %StoryFontOption
@onready var language_option: OptionButton = %LanguageOption
@onready var story_font_preview: RichTextLabel = %StoryFontPreview
@onready var high_contrast_toggle: CheckButton = %HighContrastToggle
@onready var read_aloud_toggle: CheckButton = %ReadAloudToggle
@onready var speech_rate_slider: HSlider = %SpeechRateSlider
@onready var speech_rate_label: Label = %SpeechRateLabel

var controls_page: VNEngineControlsPage


func _ready() -> void:
	close_settings_btn.pressed.connect(_on_close_pressed)
	reset_defaults_btn.pressed.connect(_on_reset_defaults_pressed)

	fullscreen_toggle.toggled.connect(_on_fullscreen_toggled)
	window_size_option.item_selected.connect(_on_window_size_selected)
	vsync_toggle.toggled.connect(_on_vsync_toggled)

	master_volume_slider.value_changed.connect(_on_master_volume_changed)
	music_volume_slider.value_changed.connect(_on_music_volume_changed)
	sfx_volume_slider.value_changed.connect(_on_sfx_volume_changed)
	voice_volume_slider.value_changed.connect(_on_voice_volume_changed)
	mute_on_focus_loss_toggle.toggled.connect(_on_mute_on_focus_loss_toggled)
	text_blips_toggle.toggled.connect(_on_text_blips_toggled)

	text_speed_slider.value_changed.connect(_on_text_speed_changed)
	text_scale_slider.value_changed.connect(_on_text_scale_changed)
	auto_speed_slider.value_changed.connect(_on_auto_speed_changed)
	skip_unread_toggle.toggled.connect(_on_skip_unread_toggled)
	mark_read_text_toggle.toggled.connect(_on_mark_read_text_toggled)
	dialog_opacity_slider.value_changed.connect(_on_dialog_opacity_changed)
	autosave_toggle.toggled.connect(_on_autosave_toggled)
	reduce_motion_toggle.toggled.connect(_on_reduce_motion_toggled)
	for id: String in VNEngineStoryFonts.IDS:
		story_font_option.add_item(VNEngineStoryFonts.NAMES[id])
	story_font_option.item_selected.connect(_on_story_font_selected)
	for code in VNEngineLocale.languages():
		language_option.add_item(VNEngineLocale.language_name(code))
	language_option.item_selected.connect(_on_language_selected)
	high_contrast_toggle.toggled.connect(_on_high_contrast_toggled)
	read_aloud_toggle.toggled.connect(_on_read_aloud_toggled)
	speech_rate_slider.min_value = VNEngineSettings.TTS_RATE_MIN
	speech_rate_slider.max_value = VNEngineSettings.TTS_RATE_MAX
	speech_rate_slider.value_changed.connect(_on_speech_rate_changed)

	controls_page = VNEngineControlsPage.new()
	controls_page.name = "Controls"
	settings_tabs.add_child(controls_page)


func open_panel() -> void:
	_draft = VNEngineSettings.make_draft()
	show()
	_refresh_controls()
	controls_page.refresh()
	fullscreen_toggle.grab_focus()


func handle_back() -> bool:
	if controls_page != null and controls_page.is_capturing():
		controls_page.cancel_capture()
		return true
	_commit_and_close()
	return true


func _on_close_pressed() -> void:
	_commit_and_close()


func _commit_and_close() -> void:
	_draft.input_overrides = VNEngineInput.export_overrides()
	VNEngineSettings.commit(_draft)
	closed.emit()


func _on_reset_defaults_pressed() -> void:
	if controls_page.is_capturing():
		controls_page.cancel_capture()
	_draft = VNEngineSettings.new()
	VNEngineInput.reset_all()
	_refresh_controls()
	controls_page.refresh()
	_draft.apply_audio()
	VNEngineLocale.apply(_draft.language)


func _refresh_controls() -> void:
	fullscreen_toggle.set_pressed_no_signal(_draft.fullscreen)
	vsync_toggle.set_pressed_no_signal(_draft.vsync)
	_refresh_window_size_option()
	window_size_option.disabled = _draft.fullscreen

	master_volume_slider.set_value_no_signal(_draft.master_volume)
	master_volume_label.text = _format_percent(_draft.master_volume)
	music_volume_slider.set_value_no_signal(_draft.music_volume)
	music_volume_label.text = _format_percent(_draft.music_volume)
	sfx_volume_slider.set_value_no_signal(_draft.sfx_volume)
	sfx_volume_label.text = _format_percent(_draft.sfx_volume)
	voice_volume_slider.set_value_no_signal(_draft.voice_volume)
	voice_volume_label.text = _format_percent(_draft.voice_volume)
	mute_on_focus_loss_toggle.set_pressed_no_signal(_draft.mute_on_focus_loss)
	text_blips_toggle.set_pressed_no_signal(_draft.text_blips)
	text_blips_toggle.get_parent().visible = _text_blips_available()

	language_option.get_parent().visible = VNEngineLocale.languages().size() > 1
	language_option.select(VNEngineLocale.languages().find(VNEngineLocale.resolve(_draft.language)))
	text_speed_slider.set_value_no_signal(_draft.text_speed_normalized)
	text_scale_slider.set_value_no_signal(_draft.text_scale)
	text_scale_label.text = "%d%%" % int(round(_draft.text_scale * 100.0))
	auto_speed_slider.set_value_no_signal(_draft.auto_speed_normalized)
	skip_unread_toggle.set_pressed_no_signal(_draft.skip_unread)
	mark_read_text_toggle.set_pressed_no_signal(_draft.mark_read_text)
	mark_read_text_toggle.get_parent().visible = _mark_read_text_available()
	dialog_opacity_slider.set_value_no_signal(_draft.window_opacity)
	dialog_opacity_label.text = _format_percent(_draft.window_opacity)
	autosave_toggle.set_pressed_no_signal(_draft.autosave)
	reduce_motion_toggle.set_pressed_no_signal(_draft.reduce_motion)
	story_font_option.select(VNEngineStoryFonts.IDS.find(_draft.story_font))
	_apply_font_preview()
	high_contrast_toggle.set_pressed_no_signal(_draft.high_contrast)
	_refresh_tts_rows()
	read_aloud_toggle.set_pressed_no_signal(_draft.tts)
	speech_rate_slider.set_value_no_signal(_draft.tts_rate)
	speech_rate_label.text = _format_rate(_draft.tts_rate)

	_play_text_speed_preview()


func _refresh_window_size_option() -> void:
	window_size_option.clear()
	var current: Vector2i = _draft.effective_window_size()
	_window_size_choices = VNEngineSettings.WINDOW_SIZES.duplicate()
	var custom_first: bool = not _window_size_choices.has(current)
	if custom_first:
		_window_size_choices.insert(0, current)

	for i: int in _window_size_choices.size():
		var size: Vector2i = _window_size_choices[i]
		var label: String = "%d x %d" % [size.x, size.y]
		if custom_first and i == 0:
			label = tr("Custom (%s)") % label
		window_size_option.add_item(label)

	window_size_option.select(_window_size_choices.find(current))


func _mark_read_text_available() -> bool:
	var game: VNEngineGame = VNEngineMain.game()
	return game == null or game.get_ui().mark_seen_text


func _text_blips_available() -> bool:
	var manifest: VNEngineGameManifest = VNEngineMain.game().get_manifest()
	return manifest == null or manifest.blip_enabled


func _play_text_speed_preview() -> void:
	if _preview_tween != null and _preview_tween.is_valid():
		_preview_tween.kill()

	text_speed_preview.text = tr(_PREVIEW_SENTENCE)
	_apply_preview_size()
	text_speed_preview.visible_characters = 0
	var total_chars: int = text_speed_preview.get_parsed_text().length()
	var duration: float = maxf(total_chars * _draft.text_speed, 0.01)

	_preview_tween = create_tween()
	_preview_tween.tween_property(text_speed_preview, "visible_characters", total_chars, duration)


func _format_rate(value: float) -> String:
	return "%.1fx" % value


func _apply_font_preview() -> void:
	var base: int = VNEngineStoryFonts.base_size(self)
	for key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		story_font_preview.add_theme_font_size_override(key, base)
	VNEngineSettings.apply_story_font(story_font_preview, _draft.story_font)


func _format_percent(value: float) -> String:
	return "%d%%" % int(round(clampf(value, 0.0, 1.0) * 100.0))


func _on_fullscreen_toggled(button_pressed: bool) -> void:
	_draft.fullscreen = button_pressed
	_draft.display_customized = true
	window_size_option.disabled = button_pressed


func _on_window_size_selected(index: int) -> void:
	if index < 0 or index >= _window_size_choices.size():
		return
	_draft.window_size = _window_size_choices[index]
	_draft.display_customized = true


func _on_vsync_toggled(button_pressed: bool) -> void:
	_draft.vsync = button_pressed
	_draft.display_customized = true


func _on_master_volume_changed(value: float) -> void:
	_draft.master_volume = value
	master_volume_label.text = _format_percent(value)
	_draft.apply_audio()


func _on_music_volume_changed(value: float) -> void:
	_draft.music_volume = value
	music_volume_label.text = _format_percent(value)
	_draft.apply_audio()


func _on_sfx_volume_changed(value: float) -> void:
	_draft.sfx_volume = value
	sfx_volume_label.text = _format_percent(value)
	_draft.apply_audio()


func _on_voice_volume_changed(value: float) -> void:
	_draft.voice_volume = value
	voice_volume_label.text = _format_percent(value)
	_draft.apply_audio()


func _on_mute_on_focus_loss_toggled(button_pressed: bool) -> void:
	_draft.mute_on_focus_loss = button_pressed


func _on_text_blips_toggled(button_pressed: bool) -> void:
	_draft.text_blips = button_pressed


func _on_text_speed_changed(value: float) -> void:
	_draft.text_speed_normalized = value
	_play_text_speed_preview()


func _apply_preview_size() -> void:
	var base: int = VNEngineStoryFonts.base_size(self)
	var size: int = int(round(base * clampf(_draft.text_scale, VNEngineSettings.TEXT_SCALE_MIN, VNEngineSettings.TEXT_SCALE_MAX)))
	for key: String in ["normal_font_size", "bold_font_size", "italics_font_size", "bold_italics_font_size"]:
		text_speed_preview.add_theme_font_size_override(key, size)
	text_speed_preview.custom_minimum_size.y = maxf(56.0, size * 1.5)


func _on_text_scale_changed(value: float) -> void:
	_draft.text_scale = snappedf(value, VNEngineSettings.TEXT_SCALE_STEP)
	text_scale_label.text = "%d%%" % int(round(_draft.text_scale * 100.0))
	_play_text_speed_preview()


func _on_auto_speed_changed(value: float) -> void:
	_draft.auto_speed_normalized = value


func _on_skip_unread_toggled(button_pressed: bool) -> void:
	_draft.skip_unread = button_pressed


func _on_mark_read_text_toggled(button_pressed: bool) -> void:
	_draft.mark_read_text = button_pressed


func _on_dialog_opacity_changed(value: float) -> void:
	_draft.window_opacity = value
	dialog_opacity_label.text = _format_percent(value)


func _on_autosave_toggled(button_pressed: bool) -> void:
	_draft.autosave = button_pressed


func _on_reduce_motion_toggled(button_pressed: bool) -> void:
	_draft.reduce_motion = button_pressed


func _refresh_tts_rows() -> void:
	var speech: VNEngineSpeech = VNEngineMain.speech()
	var tts_available: bool = speech != null and speech.available()
	read_aloud_toggle.get_parent().visible = tts_available
	speech_rate_slider.get_parent().visible = tts_available


func _on_language_selected(index: int) -> void:
	_draft.language = VNEngineLocale.languages()[index]
	if VNEngineMain.speech() != null:
		VNEngineMain.speech().stop()
	VNEngineLocale.apply(_draft.language)
	_refresh_tts_rows()
	_refresh_window_size_option()
	_play_text_speed_preview()


func _on_story_font_selected(index: int) -> void:
	_draft.story_font = VNEngineStoryFonts.IDS[index]
	_apply_font_preview()


func _on_high_contrast_toggled(button_pressed: bool) -> void:
	_draft.high_contrast = button_pressed


func _on_read_aloud_toggled(button_pressed: bool) -> void:
	_draft.tts = button_pressed


func _on_speech_rate_changed(value: float) -> void:
	_draft.tts_rate = snappedf(value, 0.1)
	speech_rate_label.text = _format_rate(_draft.tts_rate)
