class_name RumorService
extends RefCounted
## Manages daily weather, neighborhood market rumors, item price multipliers, and business zone traffic surges.

var _days_cfg: Dictionary = {}


func configure(cfg: Dictionary) -> void:
	_days_cfg.clear()
	var days_raw: Variant = cfg.get("days", {})
	if days_raw is Dictionary:
		_days_cfg = (days_raw as Dictionary).duplicate(true)


func get_day_state(day: int) -> Dictionary:
	var key := str(maxi(1, day))
	if _days_cfg.has(key) and _days_cfg[key] is Dictionary:
		var d := (_days_cfg[key] as Dictionary).duplicate(true)
		d["day"] = day
		return d
	# Endless/post-Day7 cyclical mild variation fallback
	var mod_day := ((maxi(1, day) - 1) % 7) + 1
	var mk := str(mod_day)
	if _days_cfg.has(mk) and _days_cfg[mk] is Dictionary:
		var fb := (_days_cfg[mk] as Dictionary).duplicate(true)
		fb["day"] = day
		return fb
	return {
		"day": day,
		"weather": "sunny",
		"headline": "今日秋高气爽，镇上照常赶集。",
		"blackboard_hint": "供销社百货供应充足，可挑热门时段出摊。",
		"item_multipliers": {},
		"zone_traffic": {},
		"rain_auto_water": false,
	}


func get_weather(day: int) -> String:
	return str(get_day_state(day).get("weather", "sunny"))


func is_rainy(day: int) -> bool:
	return get_weather(day) == "rain"


func get_price_multiplier(day: int, item_id: String, _zone_id: String = "") -> float:
	var st := get_day_state(day)
	var mults: Variant = st.get("item_multipliers", {})
	if mults is Dictionary and (mults as Dictionary).has(item_id):
		return maxf(0.5, float((mults as Dictionary)[item_id]))
	return 1.0


func get_zone_traffic_multiplier(day: int, zone_id: String) -> float:
	if zone_id.is_empty():
		return 1.0
	var st := get_day_state(day)
	var zt: Variant = st.get("zone_traffic", {})
	if zt is Dictionary and (zt as Dictionary).has(zone_id):
		return maxf(0.25, float((zt as Dictionary)[zone_id]))
	return 1.0


func to_dict() -> Dictionary:
	return {}


func from_dict(_data: Dictionary) -> void:
	pass
