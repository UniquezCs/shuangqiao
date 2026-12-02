extends RefCounted
## Multi-goods street stall domain model supporting pricing, sales, visual state, and pack-up.

const InventoryModel := preload("res://src/domain/inventory_model.gd")

var max_slots: int = 4
var is_open: bool = false
var is_dirty: bool = false
var stall_position: Vector2 = Vector2(780.0, 445.0)
var slots: Array[Dictionary] = []

var grid_cols: int = 6
var grid_rows: int = 4
var placements: Array[Dictionary] = []
var _next_uid: int = 1


func _init(initial_slots: int = 4) -> void:
	max_slots = maxi(1, initial_slots)
	_ensure_slots()


func set_max_slots(count: int) -> void:
	max_slots = maxi(1, count)
	_ensure_slots()


func _ensure_slots() -> void:
	while slots.size() < max_slots:
		slots.append({"item_id": "", "qty": 0, "unit_price": 0})
	if slots.size() > max_slots:
		slots.resize(max_slots)


func open_stall(pos: Vector2 = Vector2.ZERO) -> void:
	is_open = true
	if pos != Vector2.ZERO:
		stall_position = pos


func close_stall() -> void:
	is_open = false


func stock_item(item_id: String, qty: int, unit_price: int) -> int:
	if item_id.is_empty() or qty <= 0:
		return 0
	var clean_price := maxi(1, unit_price)
	for s in slots:
		if str(s["item_id"]) == item_id and int(s["qty"]) > 0:
			s["qty"] = int(s["qty"]) + qty
			s["unit_price"] = clean_price
			return qty
	for s in slots:
		if str(s["item_id"]).is_empty() or int(s["qty"]) <= 0:
			s["item_id"] = item_id
			s["qty"] = qty
			s["unit_price"] = clean_price
			return qty
	return 0


func unstock_slot(idx: int) -> Dictionary:
	if idx < 0 or idx >= max_slots:
		return {"item_id": "", "qty": 0}
	var s := slots[idx]
	var id := str(s["item_id"])
	var q := int(s["qty"])
	s["item_id"] = ""
	s["qty"] = 0
	s["unit_price"] = 0
	return {"item_id": id, "qty": q}


func set_slot_price(idx: int, unit_price: int) -> bool:
	if idx < 0 or idx >= max_slots:
		return false
	if str(slots[idx]["item_id"]).is_empty():
		return false
	slots[idx]["unit_price"] = maxi(1, unit_price)
	return true


func get_stocked_entries() -> Array[Dictionary]:
	if not placements.is_empty():
		var grouped: Dictionary = {}
		var order: Array[String] = []
		for p in placements:
			var id := str(p.get("item_id", ""))
			if id.is_empty():
				continue
			if not grouped.has(id):
				grouped[id] = {
					"slot_idx": -1,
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

	var out: Array[Dictionary] = []
	for i in range(max_slots):
		var s := slots[i]
		if not str(s["item_id"]).is_empty() and int(s["qty"]) > 0:
			out.append({
				"slot_idx": i,
				"item_id": str(s["item_id"]),
				"qty": int(s["qty"]),
				"unit_price": int(s["unit_price"]),
			})
	return out


func sell_from_slot(idx: int, qty: int = 1) -> Dictionary:
	if idx < 0 or idx >= max_slots or qty <= 0:
		return {}
	var s := slots[idx]
	var item_id := str(s["item_id"])
	var cur_qty := int(s["qty"])
	if item_id.is_empty() or cur_qty <= 0:
		return {}
	var sold := mini(qty, cur_qty)
	var revenue := sold * maxi(1, int(s["unit_price"]))
	s["qty"] = cur_qty - sold
	if int(s["qty"]) <= 0:
		s["item_id"] = ""
		s["qty"] = 0
		s["unit_price"] = 0
		is_dirty = total_stock() == 0
	return {"item_id": item_id, "qty": sold, "revenue": revenue}


func pack_up_to_inventory(inv: InventoryModel) -> int:
	is_open = false
	var returned := 0
	for i in range(max_slots):
		var s := slots[i]
		var id := str(s["item_id"])
		var q := int(s["qty"])
		if not id.is_empty() and q > 0 and inv != null:
			var added := inv.add_item(id, q)
			returned += added
			var leftover := q - added
			if leftover <= 0:
				s["item_id"] = ""
				s["qty"] = 0
				s["unit_price"] = 0
			else:
				s["qty"] = leftover
	returned += clear_placements_to_inventory(inv)
	return returned


func total_stock() -> int:
	var total := placements.size()
	for s in slots:
		if not str(s["item_id"]).is_empty():
			total += maxi(0, int(s["qty"]))
	return total


# ==============================================================================
# 2D Spatial Blanket Grid (6x4 cells)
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
	var saved_slots: Array[Dictionary] = []
	for s in slots:
		saved_slots.append({
			"item_id": str(s["item_id"]),
			"qty": int(s["qty"]),
			"unit_price": int(s["unit_price"]),
		})
	var saved_placements: Array[Dictionary] = []
	for p in placements:
		saved_placements.append(p.duplicate())
	return {
		"max_slots": max_slots,
		"grid_cols": grid_cols,
		"grid_rows": grid_rows,
		"next_uid": _next_uid,
		"is_open": is_open,
		"is_dirty": is_dirty,
		"pos_x": stall_position.x,
		"pos_y": stall_position.y,
		"slots": saved_slots,
		"placements": saved_placements,
	}


func from_dict(data: Dictionary) -> void:
	max_slots = maxi(1, int(data.get("max_slots", 4)))
	grid_cols = maxi(1, int(data.get("grid_cols", 6)))
	grid_rows = maxi(1, int(data.get("grid_rows", 4)))
	_next_uid = maxi(1, int(data.get("next_uid", 1)))
	is_open = bool(data.get("is_open", false))
	is_dirty = bool(data.get("is_dirty", false))
	stall_position = Vector2(float(data.get("pos_x", 780.0)), float(data.get("pos_y", 445.0)))
	slots.clear()
	var raw_slots: Variant = data.get("slots", [])
	if raw_slots is Array:
		for entry in raw_slots:
			if entry is Dictionary:
				slots.append({
					"item_id": str(entry.get("item_id", "")),
					"qty": maxi(0, int(entry.get("qty", 0))),
					"unit_price": maxi(0, int(entry.get("unit_price", 0))),
				})
	_ensure_slots()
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
