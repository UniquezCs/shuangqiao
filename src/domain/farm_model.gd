extends RefCounted
## Grid-based farm state model supporting tilling, seeding, watering, fertilizing, growth, and harvest.

const STATE_EMPTY := "empty"
const STATE_TILLED := "tilled"
const STATE_SEEDED := "seeded"
const STATE_GROWING := "growing"
const STATE_MATURE := "mature"

var plots: Dictionary = {}
var _crop_lookup: Callable


func _init(crop_lookup: Callable = Callable()) -> void:
	_crop_lookup = crop_lookup


func key_for(cell: Vector2i) -> String:
	return "%d,%d" % [cell.x, cell.y]


func get_plot(cell: Vector2i) -> Dictionary:
	var k := key_for(cell)
	if not plots.has(k):
		return {
			"state": STATE_EMPTY,
			"crop_id": "",
			"watered": false,
			"fertilized": false,
			"age_days": 0,
		}
	return (plots[k] as Dictionary).duplicate()


func _ensure_plot(cell: Vector2i) -> Dictionary:
	var k := key_for(cell)
	if not plots.has(k):
		plots[k] = {
			"state": STATE_EMPTY,
			"crop_id": "",
			"watered": false,
			"fertilized": false,
			"age_days": 0,
		}
	return plots[k] as Dictionary


func till(cell: Vector2i) -> bool:
	var plot := _ensure_plot(cell)
	if plot["state"] != STATE_EMPTY:
		return false
	plot["state"] = STATE_TILLED
	plot["crop_id"] = ""
	plot["watered"] = false
	plot["fertilized"] = false
	plot["age_days"] = 0
	return true


func plant(cell: Vector2i, crop_id: String) -> bool:
	var plot := _ensure_plot(cell)
	if plot["state"] != STATE_TILLED or crop_id.is_empty():
		return false
	plot["state"] = STATE_SEEDED
	plot["crop_id"] = crop_id
	plot["age_days"] = 0
	return true


func water(cell: Vector2i) -> bool:
	var plot := _ensure_plot(cell)
	if plot["state"] == STATE_EMPTY or bool(plot["watered"]):
		return false
	plot["watered"] = true
	return true


func fertilize(cell: Vector2i) -> bool:
	var plot := _ensure_plot(cell)
	var st := str(plot["state"])
	if (st != STATE_SEEDED and st != STATE_GROWING) or bool(plot["fertilized"]):
		return false
	plot["fertilized"] = true
	return true


func harvest(cell: Vector2i, rng: RandomNumberGenerator = null) -> Dictionary:
	var k := key_for(cell)
	if not plots.has(k):
		return {}
	var plot := plots[k] as Dictionary
	if plot["state"] != STATE_MATURE:
		return {}
	var crop_id := str(plot["crop_id"])
	var info := _get_crop_info(crop_id)
	var item_id := str(info.get("harvest_item_id", crop_id))
	var min_y := int(info.get("yield_min", 2))
	var max_y := int(info.get("yield_max", 3))
	var bonus := 1 if bool(plot["fertilized"]) else 0
	var qty := min_y
	if rng != null:
		qty = rng.randi_range(min_y, max_y)
	else:
		qty = randi_range(min_y, max_y)
	qty += bonus

	plot["state"] = STATE_TILLED
	plot["crop_id"] = ""
	plot["watered"] = false
	plot["fertilized"] = false
	plot["age_days"] = 0
	return {"item_id": item_id, "qty": qty}


func advance_day() -> int:
	## Advances watered planted crops by 1-2 growth days; resets watering for the new morning.
	var matured_count := 0
	for k in plots.keys():
		var plot := plots[k] as Dictionary
		var st := str(plot["state"])
		if (st == STATE_SEEDED or st == STATE_GROWING) and bool(plot["watered"]):
			var growth_step := 2 if bool(plot["fertilized"]) else 1
			plot["age_days"] = int(plot["age_days"]) + growth_step
			var crop_info := _get_crop_info(str(plot["crop_id"]))
			var needed := maxi(1, int(crop_info.get("days_to_mature", 2)))
			if int(plot["age_days"]) >= needed:
				plot["state"] = STATE_MATURE
				matured_count += 1
			else:
				plot["state"] = STATE_GROWING
		plot["watered"] = false
	return matured_count


func _get_crop_info(crop_id: String) -> Dictionary:
	if _crop_lookup.is_valid():
		var res: Variant = _crop_lookup.call(crop_id)
		if res is Dictionary:
			return res
	return {}


func to_dict() -> Dictionary:
	var saved := {}
	for k in plots.keys():
		saved[k] = (plots[k] as Dictionary).duplicate()
	return {"plots": saved}


func from_dict(data: Dictionary) -> void:
	plots.clear()
	var raw: Variant = data.get("plots", {})
	if raw is Dictionary:
		for k in raw.keys():
			if raw[k] is Dictionary:
				var p := raw[k] as Dictionary
				plots[str(k)] = {
					"state": str(p.get("state", STATE_EMPTY)),
					"crop_id": str(p.get("crop_id", "")),
					"watered": bool(p.get("watered", false)),
					"fertilized": bool(p.get("fertilized", false)),
					"age_days": int(p.get("age_days", 0)),
				}
