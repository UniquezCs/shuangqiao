extends RefCounted
## Multi-goods street stall domain model supporting pricing, sales, visual state, and pack-up.

const InventoryModel := preload("res://src/domain/inventory_model.gd")

var max_slots: int = 4
var is_open: bool = false
var is_dirty: bool = false
var stall_position: Vector2 = Vector2(780.0, 445.0)
var slots: Array[Dictionary] = []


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
	return returned


func total_stock() -> int:
	var total := 0
	for s in slots:
		if not str(s["item_id"]).is_empty():
			total += maxi(0, int(s["qty"]))
	return total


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
	return {
		"max_slots": max_slots,
		"is_open": is_open,
		"is_dirty": is_dirty,
		"pos_x": stall_position.x,
		"pos_y": stall_position.y,
		"slots": saved_slots,
	}


func from_dict(data: Dictionary) -> void:
	max_slots = maxi(1, int(data.get("max_slots", 4)))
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
