extends RefCounted
## Unified inventory & hotbar model (first 9 indices are hotbar slots).

const HOTBAR_SIZE := 9

var capacity: int = 16
var slots: Array[Dictionary] = []
var active_hotbar_index: int = 0
var _item_lookup: Callable


func _init(initial_capacity: int = 16, item_lookup: Callable = Callable()) -> void:
	capacity = maxi(HOTBAR_SIZE, initial_capacity)
	_item_lookup = item_lookup
	_ensure_capacity()


func set_capacity(new_capacity: int) -> void:
	capacity = maxi(HOTBAR_SIZE, new_capacity)
	_ensure_capacity()


func _ensure_capacity() -> void:
	while slots.size() < capacity:
		slots.append({"item_id": "", "qty": 0})
	if slots.size() > capacity:
		slots.resize(capacity)


func _max_stack_for(item_id: String) -> int:
	if _item_lookup.is_valid():
		var info: Variant = _item_lookup.call(item_id)
		if info is Dictionary and info.has("max_stack"):
			return maxi(1, int(info["max_stack"]))
	return 99


func add_item(item_id: String, qty: int) -> int:
	## Returns the number of items actually added.
	if item_id.is_empty() or qty <= 0:
		return 0
	var remaining := qty
	var max_stack := _max_stack_for(item_id)

	if max_stack > 1:
		for i in range(capacity):
			var slot := slots[i]
			if slot["item_id"] == item_id and int(slot["qty"]) < max_stack:
				var take := mini(remaining, max_stack - int(slot["qty"]))
				slot["qty"] = int(slot["qty"]) + take
				remaining -= take
				if remaining <= 0:
					return qty

	for i in range(capacity):
		var slot := slots[i]
		if str(slot["item_id"]).is_empty() or int(slot["qty"]) <= 0:
			var take := mini(remaining, max_stack)
			slot["item_id"] = item_id
			slot["qty"] = take
			remaining -= take
			if remaining <= 0:
				return qty

	return qty - remaining


func remove_item(item_id: String, qty: int) -> bool:
	if item_id.is_empty() or qty <= 0:
		return false
	if count_item(item_id) < qty:
		return false
	var remaining := qty
	for i in range(capacity - 1, -1, -1):
		var slot := slots[i]
		if slot["item_id"] == item_id and int(slot["qty"]) > 0:
			var take := mini(remaining, int(slot["qty"]))
			slot["qty"] = int(slot["qty"]) - take
			if int(slot["qty"]) <= 0:
				slot["item_id"] = ""
				slot["qty"] = 0
			remaining -= take
			if remaining <= 0:
				break
	return true


func remove_from_slot(slot_idx: int, qty: int) -> Dictionary:
	if slot_idx < 0 or slot_idx >= capacity or qty <= 0:
		return {"item_id": "", "qty": 0}
	var slot := slots[slot_idx]
	var cur_id := str(slot["item_id"])
	var cur_qty := int(slot["qty"])
	if cur_id.is_empty() or cur_qty <= 0:
		return {"item_id": "", "qty": 0}
	var take := mini(qty, cur_qty)
	slot["qty"] = cur_qty - take
	if int(slot["qty"]) <= 0:
		slot["item_id"] = ""
		slot["qty"] = 0
	return {"item_id": cur_id, "qty": take}


func count_item(item_id: String) -> int:
	var total := 0
	for slot in slots:
		if str(slot["item_id"]) == item_id:
			total += int(slot["qty"])
	return total


func swap_slots(idx_a: int, idx_b: int) -> bool:
	if idx_a < 0 or idx_a >= capacity or idx_b < 0 or idx_b >= capacity or idx_a == idx_b:
		return false
	var a := slots[idx_a].duplicate()
	var b := slots[idx_b].duplicate()
	if not str(a["item_id"]).is_empty() and str(a["item_id"]) == str(b["item_id"]):
		var max_stack := _max_stack_for(str(b["item_id"]))
		var space := max_stack - int(b["qty"])
		if space > 0:
			var move := mini(int(a["qty"]), space)
			b["qty"] = int(b["qty"]) + move
			a["qty"] = int(a["qty"]) - move
			if int(a["qty"]) <= 0:
				a["item_id"] = ""
				a["qty"] = 0
			slots[idx_a] = a
			slots[idx_b] = b
			return true
	slots[idx_a] = b
	slots[idx_b] = a
	return true


func set_hotbar_index(idx: int) -> void:
	active_hotbar_index = clampi(idx, 0, HOTBAR_SIZE - 1)


func get_slot(idx: int) -> Dictionary:
	if idx < 0 or idx >= capacity:
		return {"item_id": "", "qty": 0}
	return slots[idx].duplicate()


func get_active_item() -> Dictionary:
	return get_slot(active_hotbar_index)


func get_active_item_id() -> String:
	return str(get_active_item().get("item_id", ""))


func to_dict() -> Dictionary:
	var saved_slots: Array[Dictionary] = []
	for s in slots:
		saved_slots.append({"item_id": str(s["item_id"]), "qty": int(s["qty"])})
	return {
		"capacity": capacity,
		"active_hotbar_index": active_hotbar_index,
		"slots": saved_slots,
	}


func from_dict(data: Dictionary) -> void:
	capacity = maxi(HOTBAR_SIZE, int(data.get("capacity", 16)))
	active_hotbar_index = clampi(int(data.get("active_hotbar_index", 0)), 0, HOTBAR_SIZE - 1)
	slots.clear()
	var raw_slots: Variant = data.get("slots", [])
	if raw_slots is Array:
		for entry in raw_slots:
			if entry is Dictionary:
				slots.append({
					"item_id": str(entry.get("item_id", "")),
					"qty": maxi(0, int(entry.get("qty", 0))),
				})
	_ensure_capacity()
