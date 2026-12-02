class_name BackpackGridView
extends PanelContainer
## Reusable minimalist 6x5 woven-bamboo backpack grid showing only items + translucent counts.

signal slot_selected(slot_idx: int)
signal slot_clicked(slot_idx: int)
signal inventory_updated()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackSlotTile := preload("res://src/ui/backpack_slot_tile.gd")

@export var columns: int = 6
@export var tile_size: Vector2 = Vector2(52.0, 50.0)

var _grid: GridContainer = null
var _icon_cache: Dictionary = {}
var _slot_empty: StyleBox = null
var _slot_occupied: StyleBox = null
var _slot_hov_empty: StyleBox = null
var _slot_hov: StyleBox = null
var _slot_pressed: StyleBox = null
var _slot_selected: StyleBox = null
var _selected_slot: int = -1
var _last_render_signature: Array = []


func _ready() -> void:
	add_theme_stylebox_override("panel", RetroTownTheme.make_woven_tray_style())
	_slot_empty = RetroTownTheme.make_bamboo_slot_style(false, false, false, false)
	_slot_occupied = RetroTownTheme.make_bamboo_slot_style(false, true, false, false)
	_slot_hov_empty = RetroTownTheme.make_bamboo_slot_style(true, false, false, false)
	_slot_hov = RetroTownTheme.make_bamboo_slot_style(true, true, false, false)
	_slot_pressed = RetroTownTheme.make_bamboo_slot_style(false, true, false, true)
	_slot_selected = RetroTownTheme.make_bamboo_slot_style(false, true, true, false)

	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	add_child(_grid)
	refresh()


func get_selected_slot() -> int:
	return _selected_slot


func _get_icon(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D
	var info := DataRegistry.get_item(item_id)
	var path := str(info.get("icon", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_icon_cache[item_id] = tex
		return tex
	return null


func _is_slot_occupied(idx: int) -> bool:
	if idx < 0 or idx >= GameSession.inventory.capacity:
		return false
	var slot := GameSession.inventory.get_slot(idx)
	return not str(slot.get("item_id", "")).is_empty() and int(slot.get("qty", 0)) > 0


func _on_tile_pressed(idx: int) -> void:
	if _is_slot_occupied(idx):
		_selected_slot = idx
		slot_clicked.emit(idx)
	else:
		_selected_slot = -1
	_sync_tile_selection_styles()
	if not _last_render_signature.is_empty():
		_last_render_signature = _build_render_signature()


func _on_slot_swapped(from_idx: int, to_idx: int) -> void:
	if _selected_slot == from_idx:
		_selected_slot = to_idx
	elif _selected_slot == to_idx:
		_selected_slot = from_idx
	refresh()
	inventory_updated.emit()


func _build_render_signature() -> Array:
	var slots_sig: Array = []
	for i in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(i)
		slots_sig.append(str(slot.get("item_id", "")))
		slots_sig.append(int(slot.get("qty", 0)))
	return [columns, tile_size, _selected_slot, GameSession.inventory.capacity, slots_sig]


func _sync_tile_selection_styles() -> void:
	if _grid == null:
		return
	for child in _grid.get_children():
		if child is BackpackSlotTile:
			var tile := child as BackpackSlotTile
			tile.set_selected(tile.slot_idx == _selected_slot and not tile.item_id.is_empty() and tile.qty > 0)


func refresh() -> void:
	if _grid == null:
		return
	if not _is_slot_occupied(_selected_slot):
		_selected_slot = -1

	var sig := _build_render_signature()
	if _grid.get_child_count() == GameSession.inventory.capacity and sig == _last_render_signature:
		return
	_last_render_signature = sig

	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()

	for i in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(i)
		var item_id := str(slot.get("item_id", ""))
		var qty := int(slot.get("qty", 0))
		var has_item := not item_id.is_empty() and qty > 0
		var is_selected := has_item and (i == _selected_slot)

		var tile := BackpackSlotTile.new()
		tile.setup(
			i,
			item_id,
			qty,
			GameSession.get_item_stall_size(item_id) if has_item else Vector2i(1, 1),
			_get_icon(item_id) if has_item else null,
			_slot_occupied if has_item else _slot_empty,
			_slot_hov if has_item else _slot_hov_empty,
			tile_size,
			_slot_pressed,
			_slot_selected,
			is_selected
		)
		tile.pressed.connect(func() -> void: _on_tile_pressed(i))
		tile.slot_selected.connect(func(idx: int) -> void: slot_selected.emit(idx))
		tile.slot_swapped.connect(_on_slot_swapped)
		tile.stall_item_returned.connect(func(_uid: int) -> void:
			refresh()
			inventory_updated.emit()
		)
		_grid.add_child(tile)


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	return data is Dictionary and str((data as Dictionary).get("source", "")) == "stall_grid"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var uid := int((data as Dictionary).get("uid", -1))
	if uid > 0 and GameSession.return_stall_placement_to_inventory(uid):
		refresh()
		inventory_updated.emit()
