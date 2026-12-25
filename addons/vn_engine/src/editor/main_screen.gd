@tool
extends HSplitContainer

const PAGES := [
	preload("res://addons/vn_engine/src/editor/game_page.tscn"),
	preload("res://addons/vn_engine/src/editor/look_page.tscn"),
	preload("res://addons/vn_engine/src/editor/characters_page.tscn"),
	preload("res://addons/vn_engine/src/editor/linter_page.tscn"),
	preload("res://addons/vn_engine/src/editor/commands_page.tscn"),
]

@onready var _list: ItemList = $Pages
@onready var _area: MarginContainer = $Area


func _ready() -> void:
	if is_part_of_edited_scene():
		return
	for scene: PackedScene in PAGES:
		var page: Control = scene.instantiate()
		page.visible = false
		_area.add_child(page)
		_list.add_item(page.name)
		page.game_picked.connect(_on_game_picked)
	_list.item_selected.connect(_show)
	_list.select(0)
	_show(0)


func _on_game_picked(root: String) -> void:
	for page in _area.get_children():
		page.pick_game(root)


func _show(index: int) -> void:
	for i in _area.get_child_count():
		_area.get_child(i).visible = i == index
