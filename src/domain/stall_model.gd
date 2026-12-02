extends RefCounted
## Spatial 2D blanket street stall domain model supporting grid placement, pricing, sales, visual state, and pack-up.

const InventoryModel := preload("res://src/domain/inventory_model.gd")

var grid_cols: int = 6
var grid_rows: int = 4
var is_open: bool = false
var is_dirty: bool = false
var stall_position: Vector2 = Vector2(3280.0, 2402.0)
var placements: Array[Dictionary] = []
var _next_uid: int = 1


func _init(initial_cols: int = 6, initial_rows: int = 4) -> void:
	grid_cols = maxi(1, initial_cols)
	grid_rows = maxi(1, initial_rows)


func set_grid_size(cols: int, rows: int) -> void:
	grid_cols = maxi(1, cols)
	grid_rows = maxi(1, rows)


func open_stall(pos: Vector2 = Vector2.ZERO) -> void:
	is_open = true
	if pos != Vector2.ZERO:
		stall_position = pos


func close_stall() -> void:
	is_open = false


func get_stocked_entries() -> Array[Dictionary]:
	var grouped: Dictionary = {}
	var order: Array[String] = []
	for p in placements:
		var id := str(p.get("item_id", ""))
		if id.is_empty():
			continue
		if not grouped.has(id):
			grouped[id] = {
				"uid": int(p.get("uid", 0)),
				"item_id": id,
				"qty": 0,
				"unit_price": int(p.get("unit_price", 1)),
			}
			order.append(id)
		var g := grouped[id] as Dictionary
		g["qty"] = int(g["qty"]) + 1
	var grid_out: Array[Dictionary] = []
	for id in order:
		grid_out.append(grouped[id] as Dictionary)
	return grid_out


func pack_up_to_inventory(inv: InventoryModel) -> int:
	is_open = false
	return clear_placements_to_inventory(inv)


func total_stock() -> int:
	return placements.size()


# ==============================================================================
# 2D Spatial Blanket Grid
# ==============================================================================

func can_place_at(x: int, y: int, w: int, h: int, ignore_uid: int = -1) -> bool:
	if w <= 0 or h <= 0:
		return false
	if x < 0 or y < 0 or x + w > grid_cols or y + h > grid_rows:
		return false
	for p in placements:
		if int(p.get("uid", -1)) == ignore_uid:
			continue
		var px := int(p.get("x", 0))
		var py := int(p.get("y", 0))
		var pw := int(p.get("w", 1))
		var ph := int(p.get("h", 1))
		var overlap_x := x < px + pw and x + w > px
		var overlap_y := y < py + ph and y + h > py
		if overlap_x and overlap_y:
			return false
	return true


func place_item(item_id: String, x: int, y: int, w: int, h: int, unit_price: int) -> Dictionary:
	if item_id.is_empty() or not can_place_at(x, y, w, h):
		return {}
	var clean_price := maxi(1, unit_price)
	# Keep pricing consistent per item_id on the blanket
	for p in placements:
		if str(p.get("item_id", "")) == item_id:
			clean_price = maxi(1, int(p.get("unit_price", clean_price)))
			break
	var entry := {
		"uid": _next_uid,
		"item_id": item_id,
		"x": x,
		"y": y,
		"w": w,
		"h": h,
		"unit_price": clean_price,
	}
	_next_uid += 1
	placements.append(entry)
	is_dirty = false
	return entry.duplicate()


func auto_place_item(item_id: String, w: int, h: int, unit_price: int) -> Dictionary:
	if item_id.is_empty() or w <= 0 or h <= 0:
		return {}
	for y in range(grid_rows - h + 1):
		for x in range(grid_cols - w + 1):
			if can_place_at(x, y, w, h):
				return place_item(item_id, x, y, w, h, unit_price)
	return {}


func move_placement(uid: int, new_x: int, new_y: int, new_w: int = -1, new_h: int = -1) -> bool:
	for p in placements:
		if int(p.get("uid", -1)) == uid:
			var w := new_w if new_w > 0 else int(p.get("w", 1))
			var h := new_h if new_h > 0 else int(p.get("h", 1))
			if not can_place_at(new_x, new_y, w, h, uid):
				return false
			p["x"] = new_x
			p["y"] = new_y
			p["w"] = w
			p["h"] = h
			return true
	return false


func remove_placement(uid: int) -> Dictionary:
	for i in range(placements.size()):
		var p := placements[i]
		if int(p.get("uid", -1)) == uid:
			var removed := p.duplicate()
			placements.remove_at(i)
			is_dirty = total_stock() == 0
			return removed
	return {}


func get_placement(uid: int) -> Dictionary:
	for p in placements:
		if int(p.get("uid", -1)) == uid:
			return p.duplicate()
	return {}


func get_placement_at(cell_x: int, cell_y: int) -> Dictionary:
	for p in placements:
		var px := int(p.get("x", 0))
		var py := int(p.get("y", 0))
		var pw := int(p.get("w", 1))
		var ph := int(p.get("h", 1))
		if cell_x >= px and cell_x < px + pw and cell_y >= py and cell_y < py + ph:
			return p.duplicate()
	return {}


func get_placements() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for p in placements:
		out.append(p.duplicate())
	return out


func set_item_price(item_id: String, unit_price: int) -> int:
	var clean := maxi(1, unit_price)
	var updated := 0
	for p in placements:
		if str(p.get("item_id", "")) == item_id:
			p["unit_price"] = clean
			updated += 1
	return updated


func get_item_price(item_id: String) -> int:
	for p in placements:
		if str(p.get("item_id", "")) == item_id:
			return maxi(1, int(p.get("unit_price", 1)))
	return 0


func sell_placement_by_item(item_id: String, prefer_uid: int = -1) -> Dictionary:
	var idx := -1
	if prefer_uid > 0:
		for i in range(placements.size()):
			var p := placements[i]
			if int(p.get("uid", -1)) == prefer_uid and str(p.get("item_id", "")) == item_id:
				idx = i
				break
	if idx == -1:
		for i in range(placements.size()):
			if str(placements[i].get("item_id", "")) == item_id:
				idx = i
				break
	if idx == -1:
		return {}
	var chosen := placements[idx]
	var uid := int(chosen.get("uid", 0))
	var price := maxi(1, int(chosen.get("unit_price", 1)))
	placements.remove_at(idx)
	is_dirty = total_stock() == 0
	return {"uid": uid, "item_id": item_id, "qty": 1, "revenue": price}


func clear_placements_to_inventory(inv: InventoryModel) -> int:
	var returned := 0
	var remaining: Array[Dictionary] = []
	for p in placements:
		var id := str(p.get("item_id", ""))
		if not id.is_empty() and inv != null:
			var added := inv.add_item(id, 1)
			if added >= 1:
				returned += 1
				continue
		remaining.append(p)
	placements = remaining
	return returned


func get_visual_state() -> String:
	var stock := total_stock()
	if stock <= 0:
		return "dirty" if is_dirty else "empty"
	if stock <= 3:
		return "low"
	return "loaded"


func to_dict() -> Dictionary:
	var saved_placements: Array[Dictionary] = []
	for p in placements:
		saved_placements.append(p.duplicate())
	return {
		"grid_cols": grid_cols,
		"grid_rows": grid_rows,
		"next_uid": _next_uid,
		"is_open": is_open,
		"is_dirty": is_dirty,
		"pos_x": stall_position.x,
		"pos_y": stall_position.y,
		"placements": saved_placements,
	}


func from_dict(data: Dictionary) -> void:
	grid_cols = maxi(1, int(data.get("grid_cols", 6)))
	grid_rows = maxi(1, int(data.get("grid_rows", 4)))
	_next_uid = maxi(1, int(data.get("next_uid", 1)))
	is_open = bool(data.get("is_open", false))
	is_dirty = bool(data.get("is_dirty", false))
	stall_position = Vector2(float(data.get("pos_x", 3280.0)), float(data.get("pos_y", 2402.0)))
	placements.clear()
	var raw_places: Variant = data.get("placements", [])
	if raw_places is Array:
		var max_seen := 0
		for entry in raw_places:
			if entry is Dictionary:
				var uid := maxi(1, int(entry.get("uid", _next_uid)))
				max_seen = maxi(max_seen, uid)
				placements.append({
					"uid": uid,
					"item_id": str(entry.get("item_id", "")),
					"x": int(entry.get("x", 0)),
					"y": int(entry.get("y", 0)),
					"w": maxi(1, int(entry.get("w", 1))),
					"h": maxi(1, int(entry.get("h", 1))),
					"unit_price": maxi(1, int(entry.get("unit_price", 1))),
				})
		_next_uid = maxi(_next_uid, max_seen + 1)
