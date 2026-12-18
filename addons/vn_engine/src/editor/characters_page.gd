@tool
extends VBoxContainer

signal game_picked(root: String)

const MAX_EXTRA_ROWS := 5

var _roots: PackedStringArray = []
var _wanted: String = ""
var _members: Array[VNEngineCastMember] = []
var _member: VNEngineCastMember
var _catalog: VNEngineSpriteCatalog
var _resolver: VNEngineAssetResolver
var _entry: VNEngineAssetMapEntry
var _refs: Array = []
var _inspector: EditorInspector
var _unsaved: Array[VNEngineCastMember] = []
var _confirm_reload: ConfirmationDialog

@onready var _games: OptionButton = $Header/Games
@onready var _form: Control = $Form
@onready var _id: LineEdit = $Form/Fields/Id
@onready var _name: LineEdit = $Form/Fields/Name
@onready var _layered: CheckBox = $Form/Fields/Layered
@onready var _problem: Label = $Form/Problem
@onready var _body: Control = $Body
@onready var _list: ItemList = $Body/List
@onready var _look: Control = $Body/Rest/Middle/Look
@onready var _outfit: OptionButton = $Body/Rest/Middle/Look/Pickers/Fields/Outfit
@onready var _pose: OptionButton = $Body/Rest/Middle/Look/Pickers/Fields/Pose
@onready var _expression: OptionButton = $Body/Rest/Middle/Look/Pickers/Fields/Expression
@onready var _shot: OptionButton = $Body/Rest/Middle/Look/Pickers/Fields/Shot
@onready var _flip: CheckBox = $Body/Rest/Middle/Look/Pickers/Fields/Flip
@onready var _extras: VBoxContainer = $Body/Rest/Middle/Look/Pickers/ExtrasScroll/Extras
@onready var _result: Label = $Body/Rest/Middle/Look/Pickers/Result
@onready var _layers: Control = $Body/Rest/Middle/Look/Preview/Layers
@onready var _note: Label = $Body/Rest/Middle/Look/Pickers/Note
@onready var _gaps: ItemList = $Body/Rest/Middle/Gaps
@onready var _default: Label = $Body/Rest/Middle/Default
@onready var _save: Button = $Header/Save


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	var editor_theme: Theme = EditorInterface.get_editor_theme()
	$Body/Rest/Middle/Look/Preview/Checker.texture = editor_theme.get_icon(&"GuiMiniCheckerboard", &"EditorIcons")
	_problem.add_theme_color_override(&"font_color", editor_theme.get_color(&"error_color", &"Editor"))
	for label: Label in [_note, _default]:
		label.add_theme_color_override(&"font_color", editor_theme.get_color(&"error_color", &"Editor"))
	_inspector = EditorInspector.new()
	_inspector.size_flags_vertical = SIZE_EXPAND_FILL
	$Body/Rest/Side.add_child(_inspector)
	_inspector.property_edited.connect(_on_property_edited)
	_games.item_selected.connect(_load_game.unbind(1))
	$Header/NewCharacter.pressed.connect(_open_form)
	_save.pressed.connect(save_all)
	_confirm_reload = ConfirmationDialog.new()
	_confirm_reload.ok_button_text = "Lose changes"
	_confirm_reload.confirmed.connect(_reload)
	add_child(_confirm_reload)
	$Header/Reload.pressed.connect(_ask_reload)
	_id.text_changed.connect(_validate.unbind(1))
	$Form/Buttons/Create.pressed.connect(_create)
	$Form/Buttons/Cancel.pressed.connect(_close_form)
	_list.item_selected.connect(_select)
	for picker: OptionButton in [_outfit, _pose, _expression, _shot]:
		picker.item_selected.connect(_show_look.unbind(1))
	_flip.toggled.connect(_show_look.unbind(1))
	$Body/Rest/Middle/Look/Pickers/Buttons/MakeDefault.pressed.connect(_make_default)
	$Body/Rest/Middle/Look/Pickers/Buttons/CopyLine.pressed.connect(_copy_line)
	_gaps.item_activated.connect(_open_gap)
	visibility_changed.connect(_on_visibility_changed)


func _on_visibility_changed() -> void:
	if not visible:
		return
	var selected: String = _wanted if _wanted != "" else _root()
	_roots = VNEngineTranslationBuilder.find_content_roots()
	_games.clear()
	for root in _roots:
		_games.add_item(root)
	_games.disabled = _roots.is_empty()
	for button: Button in [$Header/NewCharacter, $Header/Reload]:
		button.disabled = _roots.is_empty()
	_body.visible = not _roots.is_empty()
	if _roots.is_empty():
		return
	var index: int = _roots.find(selected)
	if index < 0:
		index = maxi(Array(_roots).find_custom(func(root: String) -> bool: return not root.begins_with(VNEngineGameCreator.ADDON_ROOT)), 0)
	_games.select(index)
	_load_game()


func _root() -> String:
	var index: int = _games.selected
	return _roots[index] if index >= 0 and index < _roots.size() else ""


func pick_game(root: String) -> void:
	_wanted = root


func _load_game(select: String = "") -> void:
	var root: String = _root()
	_wanted = root
	game_picked.emit(root)
	_entry = VNEngineCastEditor.sprite_entry(root)
	_resolver = VNEngineAssetResolver.new()
	_resolver.silent = true
	if ResourceLoader.exists(root + VNEngineCastEditor.MAP_FILE):
		_resolver.load_map(load(root + VNEngineCastEditor.MAP_FILE))
	_scan_refs()
	_members.clear()
	var cast: VNEngineCast = VNEngineCastEditor.cast_of(root)
	if cast != null:
		for member in cast.characters:
			if member != null and not member.is_narrator:
				_members.append(member)
		for member in cast.characters:
			if member != null and member.is_narrator:
				_members.append(member)
	_list.clear()
	for member in _members:
		_list.add_item("")
		_label(_list.item_count - 1)
	var index: int = _members.find_custom(func(member: VNEngineCastMember) -> bool: return member.id == select)
	if _members.is_empty():
		_member = null
		_inspector.edit(null)
		_look.visible = false
		_gaps.clear()
		return
	_list.select(maxi(index, 0))
	_select(maxi(index, 0))


func _scan_refs() -> void:
	VNEnginePaths.set_content_root(_root())
	var context := VNEngineAssetLintContext.new()
	_refs = context.refs.get("character", []) if context.setup() else []


func _label(index: int) -> void:
	var member: VNEngineCastMember = _members[index]
	var kind: String = "narrator"
	if not member.is_narrator:
		var catalog := VNEngineSpriteCatalog.scan(_entry, member.id) if _entry != null else null
		if catalog != null and catalog.layered:
			kind = "layered"
		elif catalog != null and not catalog.expressions.is_empty():
			kind = "sprites"
		else:
			kind = "no art"
	_list.set_item_text(index, "%s   (%s)%s" % [member.display_name if member.display_name != "" else member.id, kind, " *" if member in _unsaved else ""])
	_list.set_item_tooltip(index, member.resource_path)
	var color: Color = member.name_color
	if member.is_narrator:
		color = EditorInterface.get_editor_theme().get_color(&"font_disabled_color", &"Editor")
	_list.set_item_custom_fg_color(index, color)


func _select(index: int) -> void:
	_member = _members[index]
	_inspector.edit(_member)
	_result.text = ""
	_look.visible = not _member.is_narrator and _entry != null
	_gaps.clear()
	_default.visible = false
	if not _look.visible:
		return
	_catalog = VNEngineSpriteCatalog.scan(_entry, _member.id)
	_use_defaults()
	_check()


func _use_defaults() -> void:
	_fill(_outfit, _catalog.outfits, _member.default_outfit)
	_fill(_pose, _catalog.poses, _member.default_pose)
	_fill(_expression, _catalog.expressions, _member.default_expression)
	_fill(_shot, _catalog.shots, _member.default_shot)
	_flip.set_pressed_no_signal(_member.default_flip)
	for child in _extras.get_children():
		child.queue_free()
	var order: Array = Array(_member.default_extras).filter(func(extra: String) -> bool: return extra in _catalog.extras)
	for extra in _catalog.extras:
		if not extra in order:
			order.append(extra)
	for extra in order:
		_extras.add_child(_extra_row(extra, extra in _member.default_extras))
	$Body/Rest/Middle/Look/Pickers/ExtrasLabel.visible = not _catalog.extras.is_empty()
	_fit_extras()
	_show_look()


func _extra_row(extra: String, worn: bool) -> HBoxContainer:
	var row := HBoxContainer.new()
	var box := CheckBox.new()
	box.text = extra
	box.button_pressed = worn
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	box.toggled.connect(_show_look.unbind(1))
	row.add_child(box)
	for step: int in [-1, 1]:
		var arrow := Button.new()
		arrow.flat = true
		arrow.icon = EditorInterface.get_editor_theme().get_icon(&"MoveUp" if step < 0 else &"MoveDown", &"EditorIcons")
		arrow.tooltip_text = "Draw it below the one above" if step < 0 else "Draw it above the one below"
		arrow.pressed.connect(_move_extra.bind(row, step))
		row.add_child(arrow)
	return row


func _extra_rows() -> Array[HBoxContainer]:
	var rows: Array[HBoxContainer] = []
	for row in _extras.get_children():
		if not row.is_queued_for_deletion():
			rows.append(row)
	return rows


func _move_extra(row: HBoxContainer, step: int) -> void:
	var rows: Array[HBoxContainer] = _extra_rows()
	var index: int = rows.find(row) + step
	if index < 0 or index >= rows.size():
		return
	_extras.move_child(row, rows[index].get_index())
	_fit_extras()
	_show_look()


func _fit_extras() -> void:
	var rows: Array[HBoxContainer] = _extra_rows()
	for i in rows.size():
		rows[i].get_child(1).disabled = i == 0
		rows[i].get_child(2).disabled = i == rows.size() - 1
	var height: float = 0.0
	for i in mini(rows.size(), MAX_EXTRA_ROWS):
		height += rows[i].get_combined_minimum_size().y + _extras.get_theme_constant(&"separation")
	_extras.get_parent().custom_minimum_size.y = height


func _fill(picker: OptionButton, values: PackedStringArray, current: String) -> void:
	var items: PackedStringArray = values.duplicate()
	if items.is_empty():
		items.append(current)
	picker.clear()
	for value in items:
		picker.add_item(value if value != "" else "-")
		picker.set_item_metadata(picker.item_count - 1, value)
	picker.select(maxi(Array(items).find(current), 0))
	picker.disabled = items.size() < 2


func _chosen() -> Dictionary:
	var extras := PackedStringArray()
	for row in _extra_rows():
		var box: CheckBox = row.get_child(0)
		if box.button_pressed:
			extras.append(box.text)
	return {
		"outfit": _outfit.get_selected_metadata(),
		"pose": _pose.get_selected_metadata(),
		"expression": _expression.get_selected_metadata(),
		"shot": _shot.get_selected_metadata(),
		"extras": extras,
		"flip": _flip.button_pressed,
	}


func _show_look() -> void:
	for child in _layers.get_children():
		child.queue_free()
	var look: Dictionary = _chosen()
	var drawn: Dictionary = _resolver.resolve_look(_member.id, look["outfit"], look["pose"], look["expression"], look["shot"], look["extras"])
	for path in drawn["paths"]:
		var layer := TextureRect.new()
		layer.texture = load(path)
		layer.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		layer.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		layer.mouse_filter = MOUSE_FILTER_IGNORE
		layer.flip_h = look["flip"]
		layer.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		_layers.add_child(layer)
	_note.text = _broken(look)
	for button: Button in [$Body/Rest/Middle/Look/Pickers/Buttons/MakeDefault, $Body/Rest/Middle/Look/Pickers/Buttons/CopyLine]:
		button.disabled = _note.text != ""


func _broken(look: Dictionary) -> String:
	var drawn: Dictionary = _resolver.resolve_look(_member.id, look["outfit"], look["pose"], look["expression"], look["shot"])
	var paths: PackedStringArray = drawn["paths"]
	if not drawn["layered"]:
		return "" if drawn["face"] != "" else "No `%s_%s_%s_%s_%s` image." % [_member.id, look["outfit"], look["pose"], look["expression"], look["shot"]]
	if paths.is_empty() or not paths[0].get_file().begins_with("body"):
		return "No body layer%s." % _for(["pose", look["pose"], "shot", look["shot"]])
	if drawn["face"] == "":
		return "No face layer%s." % _for(["expression", look["expression"], "shot", look["shot"]])
	return ""


func _for(pairs: Array) -> String:
	var parts := PackedStringArray()
	for i in range(0, pairs.size(), 2):
		if pairs[i + 1] != "":
			parts.append("%s %s" % [pairs[i], pairs[i + 1]])
	return "" if parts.is_empty() else " for " + ", ".join(parts)


func _check() -> void:
	var defaults := {"outfit": _member.default_outfit, "pose": _member.default_pose, "expression": _member.default_expression, "shot": _member.default_shot}
	var problem: String = _broken(defaults)
	_default.visible = problem != ""
	_default.text = "The default look (%s) cannot be drawn: %s Lines like `@show %s` that leave these out show nothing. Pick a look that has images and press Make default." % [_slashed(defaults), problem, _member.id]
	_gaps.clear()
	var editor_theme: Theme = EditorInterface.get_editor_theme()
	for ref: Dictionary in _refs:
		if ref["char_id"] != _member.id:
			continue
		var look := {"outfit": ref["outfit"], "pose": ref["pose"], "expression": ref["expression"], "shot": ref["shot"]}
		if _broken(look) == "":
			continue
		_gaps.add_item("%s line %d: %s is not drawn" % [ref["source"].get_file(), ref["line"], _slashed(look)], editor_theme.get_icon(&"StatusError", &"EditorIcons"))
		_gaps.set_item_metadata(_gaps.item_count - 1, ref["source"])
	for gap: Dictionary in _catalog.gaps(_member):
		var icon: Texture2D = editor_theme.get_icon(&"StatusWarning", &"EditorIcons") if gap["level"] == "warn" else null
		_gaps.add_item(gap["text"], icon)
		_gaps.set_item_metadata(_gaps.item_count - 1, "")
	if _gaps.item_count == 0:
		_gaps.add_item("Nothing is missing.")
		_gaps.set_item_selectable(0, false)


func _slashed(look: Dictionary) -> String:
	return "/".join([look["outfit"], look["pose"], look["expression"], look["shot"]])


func _open_gap(index: int) -> void:
	var source: Variant = _gaps.get_item_metadata(index)
	if source is String and source != "":
		EditorInterface.select_file(source)


func _on_property_edited(property: String) -> void:
	if _member == null:
		return
	_changed()
	if _look.visible:
		if property.begins_with("default_"):
			_use_defaults()
		_scan_refs()
		_check()


func _changed() -> void:
	if not _member in _unsaved:
		_unsaved.append(_member)
	_update_save()
	_label(_members.find(_member))


func _update_save() -> void:
	_save.disabled = _unsaved.is_empty()
	_save.text = "Save" if _unsaved.is_empty() else "Save (%d)" % _unsaved.size()


func unsaved_names() -> PackedStringArray:
	var names := PackedStringArray()
	for member in _unsaved:
		names.append(member.display_name if member.display_name != "" else member.id)
	return names


func _make_default() -> void:
	VNEngineCastEditor.make_default(_member, _chosen())
	_member.notify_property_list_changed()
	_changed()
	_scan_refs()
	_check()
	_result.text = "This is now the default look of %s. Press Save to keep it." % _member.id


func save_all() -> void:
	for member in _unsaved:
		var error: String = VNEngineCastEditor.save(member)
		if error != "":
			_result.text = error
			return
	_unsaved.clear()
	_update_save()
	for i in _members.size():
		_label(i)
	_result.text = "Saved."


func _ask_reload() -> void:
	if _unsaved.is_empty():
		_reload()
		return
	_confirm_reload.dialog_text = "%s %s changes that are not saved. Read the characters from disk again and lose them?" % [", ".join(unsaved_names()), "has" if _unsaved.size() == 1 else "have"]
	_confirm_reload.popup_centered()


func _reload() -> void:
	var id: String = _member.id if _member != null else ""
	_unsaved.clear()
	_update_save()
	_inspector.edit(null)
	for member in _members:
		ResourceLoader.load(member.resource_path, "", ResourceLoader.CACHE_MODE_REPLACE)
	_load_game(id)
	_result.text = "Read again from disk."


func _copy_line() -> void:
	var line: String = VNEngineCastEditor.show_line(_member, _chosen())
	DisplayServer.clipboard_set(line)
	_result.text = "Copied: " + line.replace("\n", "   ")


func _open_form() -> void:
	_id.text = ""
	_name.text = ""
	_layered.button_pressed = true
	$Header.visible = false
	_body.visible = false
	_form.visible = true
	_validate()


func _close_form() -> void:
	_form.visible = false
	$Header.visible = true
	_body.visible = true


func _validate() -> void:
	_problem.text = VNEngineCastEditor.problem(_root(), _id.text.strip_edges())
	$Form/Buttons/Create.disabled = _problem.text != ""


func _create() -> void:
	var id: String = _id.text.strip_edges()
	var error: String = VNEngineCastEditor.add(_root(), id, _name.text.strip_edges(), _layered.button_pressed)
	if error != "":
		_problem.text = error
		return
	EditorInterface.get_resource_filesystem().scan()
	_close_form()
	_load_game(id)
	_result.text = "Added %s. Put its images in %s%s/%s." % [id, _entry.root, id, "layers/" if _layered.button_pressed else ""]
