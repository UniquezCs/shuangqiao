class_name BackpackGridView
extends PanelContainer
## Reusable minimalist 6x5 woven-bamboo backpack grid showing only items + translucent counts.

signal slot_selected(slot_idx: int)
signal inventory_updated()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackSlotTile := preload("res://src/ui/backpack_slot_tile.gd")

@export var columns: int = 6
@export var tile_size: Vector2 = Vector2(52.0, 50.0)

var _grid: GridContainer = null
var _icon_cache: Dictionary = {}
var _slot_norm: StyleBox = null
var _slot_hov: StyleBox = null


func _ready() -> void:
	add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_slot_norm = RetroTownTheme.make_bamboo_slot_style(false)
	_slot_hov = RetroTownTheme.make_bamboo_slot_style(true)

	_grid = GridContainer.new()
	_grid.columns = columns
	_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_grid.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_grid.add_theme_constant_override("h_separation", 5)
	_grid.add_theme_constant_override("v_separation", 5)
	add_child(_grid)
	refresh()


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


func refresh() -> void:
	if _grid == null:
		return
	for c in _grid.get_children():
		_grid.remove_child(c)
		c.queue_free()

	for i in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(i)
		var item_id := str(slot.get("item_id", ""))
		var qty := int(slot.get("qty", 0))
		var has_item := not item_id.is_empty() and qty > 0

		var tile := BackpackSlotTile.new()
		tile.setup(
			i,
			item_id,
			qty,
			GameSession.get_item_stall_size(item_id) if has_item else Vector2i(1, 1),
			_get_icon(item_id) if has_item else null,
			_slot_norm,
			_slot_hov,
			tile_size
		)
		tile.slot_selected.connect(func(idx: int) -> void: slot_selected.emit(idx))
		tile.slot_swapped.connect(func(_from: int, _to: int) -> void:
			refresh()
			inventory_updated.emit()
		)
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
