class_name StallGridCanvas
extends Control
## Interactive 6x4 spatial blanket grid supporting drag-and-drop from backpack, repositioning, rotation, and selection.

signal item_selected(item_id: String, uid: int)
signal placement_returned(uid: int)
signal grid_changed()

const BLANKET_TEX := preload("res://assets/sprites_2d/ui/blanket_grid_cloth.png")
const CELL_PX: int = 64
const PAD_X: int = 24
const PAD_Y: int = 16

var selected_uid: int = -1
var selected_item_id: String = ""
var drag_rotated: bool = false

var _hover_cell: Vector2i = Vector2i(-1, -1)
var _hover_size: Vector2i = Vector2i(1, 1)
var _hover_valid: bool = false
var _hover_active: bool = false
var _hover_ignore_uid: int = -1
var _icon_cache: Dictionary = {}


func _cols() -> int:
	return maxi(1, GameSession.stall.grid_cols)


func _rows() -> int:
	return maxi(1, GameSession.stall.grid_rows)


func sync_grid_size() -> void:
	var target := Vector2(_cols() * CELL_PX + PAD_X * 2, _rows() * CELL_PX + PAD_Y * 2)
	if custom_minimum_size != target:
		custom_minimum_size = target
		update_minimum_size()
	queue_redraw()


func _ready() -> void:
	custom_minimum_size = Vector2(_cols() * CELL_PX + PAD_X * 2, _rows() * CELL_PX + PAD_Y * 2)
	mouse_filter = Control.MOUSE_FILTER_STOP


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


func _cell_from_pos(pos: Vector2) -> Vector2i:
	var local := pos - Vector2(float(PAD_X), float(PAD_Y))
	return Vector2i(int(floor(local.x / float(CELL_PX))), int(floor(local.y / float(CELL_PX))))


func _oriented_size(base_w: int, base_h: int) -> Vector2i:
	if drag_rotated and base_w != base_h:
		return Vector2i(base_h, base_w)
	return Vector2i(base_w, base_h)


func toggle_rotation() -> bool:
	drag_rotated = not drag_rotated
	if selected_uid > 0:
		var p := GameSession.stall.get_placement(selected_uid)
		if not p.is_empty():
			var w := int(p.get("w", 1))
			var h := int(p.get("h", 1))
			if w != h:
				var px := int(p.get("x", 0))
				var py := int(p.get("y", 0))
				if GameSession.stall.move_placement(selected_uid, px, py, h, w):
					EventBus.stall_changed.emit()
					queue_redraw()
					return true
				# Try nudging left/up if rotating near right/bottom edge
				var nx := mini(px, _cols() - h)
				var ny := mini(py, _rows() - w)
				if nx >= 0 and ny >= 0 and GameSession.stall.move_placement(selected_uid, nx, ny, h, w):
					EventBus.stall_changed.emit()
					queue_redraw()
					return true
	queue_redraw()
	return false


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed:
		var mb := event as InputEventMouseButton
		var cell := _cell_from_pos(mb.position)
		var p := GameSession.stall.get_placement_at(cell.x, cell.y)
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if not p.is_empty():
				selected_uid = int(p.get("uid", -1))
				selected_item_id = str(p.get("item_id", ""))
				item_selected.emit(selected_item_id, selected_uid)
				queue_redraw()
		elif mb.button_index == MOUSE_BUTTON_RIGHT:
			if not p.is_empty():
				var uid := int(p.get("uid", -1))
				if GameSession.return_stall_placement_to_inventory(uid):
					if selected_uid == uid:
						selected_uid = -1
					placement_returned.emit(uid)
					grid_changed.emit()
					queue_redraw()


func _notification(what: int) -> void:
	if what == NOTIFICATION_DRAG_END:
		_hover_active = false
		queue_redraw()


func _get_drag_data(at_position: Vector2) -> Variant:
	var cell := _cell_from_pos(at_position)
	var p := GameSession.stall.get_placement_at(cell.x, cell.y)
	if p.is_empty():
		return null
	var item_id := str(p.get("item_id", ""))
	var uid := int(p.get("uid", -1))
	var w := int(p.get("w", 1))
	var h := int(p.get("h", 1))
	selected_uid = uid
	selected_item_id = item_id
	item_selected.emit(item_id, uid)

	var preview := _make_drag_preview(item_id, w, h)
	set_drag_preview(preview)
	return {
		"source": "stall_grid",
		"uid": uid,
		"item_id": item_id,
		"w": w,
		"h": h,
	}


func _make_drag_preview(item_id: String, w: int, h: int) -> Control:
	var wrap := PanelContainer.new()
	wrap.custom_minimum_size = Vector2(w * CELL_PX, h * CELL_PX)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.94, 0.84, 0.78)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(0.72, 0.23, 0.16, 0.92)
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	wrap.add_theme_stylebox_override("panel", st)

	var ico := TextureRect.new()
	ico.texture = _get_icon(item_id)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ico.size_flags_vertical = Control.SIZE_EXPAND_FILL
	wrap.add_child(ico)
	return wrap


func _can_drop_data(at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		_hover_active = false
		return false
	var d := data as Dictionary
	var src := str(d.get("source", ""))
	if src != "backpack_card" and src != "backpack_slot" and src != "stall_grid":
		_hover_active = false
		return false

	var base_w := maxi(1, int(d.get("w", 1)))
	var base_h := maxi(1, int(d.get("h", 1)))
	if src != "stall_grid" and not GameSession.is_item_sellable_on_stall(str(d.get("item_id", ""))):
		_hover_active = false
		return false
	var sz := Vector2i(base_w, base_h) if src == "stall_grid" else _oriented_size(base_w, base_h)
	var ignore_uid := int(d.get("uid", -1)) if src == "stall_grid" else -1

	var cell := _cell_from_pos(at_position - Vector2((sz.x - 1) * CELL_PX * 0.5, (sz.y - 1) * CELL_PX * 0.5))
	cell.x = clampi(cell.x, 0, _cols() - 1)
	cell.y = clampi(cell.y, 0, _rows() - 1)

	_hover_cell = cell
	_hover_size = sz
	_hover_ignore_uid = ignore_uid
	_hover_valid = GameSession.stall.can_place_at(cell.x, cell.y, sz.x, sz.y, ignore_uid)
	_hover_active = true
	queue_redraw()
	return _hover_valid


func _drop_data(at_position: Vector2, data: Variant) -> void:
	_hover_active = false
	if not (data is Dictionary):
		queue_redraw()
		return
	var d := data as Dictionary
	var src := str(d.get("source", ""))
	var base_w := maxi(1, int(d.get("w", 1)))
	var base_h := maxi(1, int(d.get("h", 1)))
	var sz := Vector2i(base_w, base_h) if src == "stall_grid" else _oriented_size(base_w, base_h)
	var cell := _cell_from_pos(at_position - Vector2((sz.x - 1) * CELL_PX * 0.5, (sz.y - 1) * CELL_PX * 0.5))
	cell.x = clampi(cell.x, 0, _cols() - 1)
	cell.y = clampi(cell.y, 0, _rows() - 1)

	if src == "backpack_card" or src == "backpack_slot":
		var inv_slot := int(d.get("inv_slot", d.get("slot_idx", -1)))
		var placed := GameSession.place_inventory_item_on_stall_grid(inv_slot, cell.x, cell.y, sz.x, sz.y)
		if not placed.is_empty():
			selected_uid = int(placed.get("uid", -1))
			selected_item_id = str(placed.get("item_id", ""))
			item_selected.emit(selected_item_id, selected_uid)
			grid_changed.emit()
	elif src == "stall_grid":
		var uid := int(d.get("uid", -1))
		if GameSession.stall.move_placement(uid, cell.x, cell.y, sz.x, sz.y):
			EventBus.stall_changed.emit()
			grid_changed.emit()
	queue_redraw()


func _draw() -> void:
	var cols := _cols()
	var rows := _rows()
	var ox := float(PAD_X)
	var oy := float(PAD_Y)
	var grid_w := float(cols * CELL_PX)
	var grid_h := float(rows * CELL_PX)
	var board_rect := Rect2(Vector2.ZERO, Vector2(grid_w + ox * 2.0, grid_h + oy * 2.0))
	draw_texture_rect(BLANKET_TEX, board_rect, false, Color(1.0, 1.0, 1.0, 1.0))

	# Draw crisp chalk grid lines strictly inside the padded 6x4 zone (never crossing frayed rim cutouts)
	draw_rect(Rect2(Vector2(ox, oy), Vector2(grid_w, grid_h)), Color(0.32, 0.23, 0.16, 0.20), false, 1.5)
	for x in range(1, cols):
		var lx := ox + float(x * CELL_PX)
		draw_line(Vector2(lx, oy + 2.0), Vector2(lx, oy + grid_h - 2.0), Color(0.32, 0.23, 0.16, 0.34), 1.5)
	for y in range(1, rows):
		var ly := oy + float(y * CELL_PX)
		draw_line(Vector2(ox + 2.0, ly), Vector2(ox + grid_w - 2.0, ly), Color(0.32, 0.23, 0.16, 0.34), 1.5)

	# Draw placed items
	for p in GameSession.stall.placements:
		var uid := int(p.get("uid", -1))
		var item_id := str(p.get("item_id", ""))
		var px := int(p.get("x", 0))
		var py := int(p.get("y", 0))
		var pw := int(p.get("w", 1))
		var ph := int(p.get("h", 1))
		var rect := Rect2(
			Vector2(ox + float(px * CELL_PX + 3), oy + float(py * CELL_PX + 3)),
			Vector2(float(pw * CELL_PX - 6), float(ph * CELL_PX - 6))
		)

		var is_sel := (uid == selected_uid) or (not selected_item_id.is_empty() and item_id == selected_item_id)
		var fill_col := Color(0.99, 0.94, 0.78, 0.42) if is_sel else Color(0.96, 0.92, 0.84, 0.25)
		var border_col := Color(0.722, 0.231, 0.165, 0.95) if uid == selected_uid else (Color(0.68, 0.42, 0.18, 0.75) if is_sel else Color(0.36, 0.25, 0.17, 0.55))
		draw_rect(rect, fill_col, true)
		draw_rect(rect, border_col, false, 2.5 if uid == selected_uid else 1.5)

		var tex := _get_icon(item_id)
		if tex != null:
			var pad := 7.0
			var avail := rect.size - Vector2(pad * 2.0, pad * 2.0)
			var tsz := tex.get_size()
			var sc := minf(avail.x / maxf(1.0, tsz.x), avail.y / maxf(1.0, tsz.y))
			var draw_sz := tsz * sc
			var draw_pos := rect.position + (rect.size - draw_sz) * 0.5
			draw_texture_rect(tex, Rect2(draw_pos, draw_sz), false)

	# Draw drag hover footprint preview
	if _hover_active:
		var hr := Rect2(
			Vector2(ox + float(_hover_cell.x * CELL_PX + 2), oy + float(_hover_cell.y * CELL_PX + 2)),
			Vector2(float(_hover_size.x * CELL_PX - 4), float(_hover_size.y * CELL_PX - 4))
		)
		var hc := Color(0.20, 0.68, 0.34, 0.38) if _hover_valid else Color(0.84, 0.22, 0.18, 0.40)
		var hb := Color(0.16, 0.58, 0.28, 0.95) if _hover_valid else Color(0.78, 0.18, 0.14, 0.95)
		draw_rect(hr, hc, true)
		draw_rect(hr, hb, false, 2.5)
