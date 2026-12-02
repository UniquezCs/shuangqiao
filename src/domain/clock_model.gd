extends RefCounted
## In-game day clock with Eastward ambient tint interpolation and dynamic directional sun shadow vectors.

var day: int = 1
var minute_of_day: float = 360.0
var start_minute: float = 360.0
var end_minute: float = 1320.0
var day_duration_seconds: float = 180.0
var phases: Array[Dictionary] = []


func configure(cfg: Dictionary) -> void:
	start_minute = float(cfg.get("start_minute", 360.0))
	end_minute = float(cfg.get("end_minute", 1320.0))
	day_duration_seconds = maxf(10.0, float(cfg.get("day_duration_seconds", 180.0)))
	phases.clear()
	var raw: Variant = cfg.get("phases", [])
	if raw is Array:
		for p in raw:
			if p is Dictionary:
				phases.append((p as Dictionary).duplicate())
	minute_of_day = clampf(minute_of_day, start_minute, end_minute)


func tick(delta: float) -> bool:
	## Advances clock; returns true when day reaches end_minute.
	if delta <= 0.0:
		return false
	var minutes_per_sec := (end_minute - start_minute) / day_duration_seconds
	minute_of_day = minf(end_minute, minute_of_day + delta * minutes_per_sec)
	return minute_of_day >= end_minute


func next_day() -> void:
	day += 1
	minute_of_day = start_minute


func get_time_string() -> String:
	var total := floori(minute_of_day)
	var hh := floori(float(total) / 60.0)
	var mm := total - hh * 60
	return "%02d:%02d" % [hh, mm]


func get_phase_dict() -> Dictionary:
	if phases.is_empty():
		return {
			"id": "noon",
			"label": "白昼",
			"spawn_interval": 3.0,
			"ambient": "#FFFFFF",
			"shadow_skew": 0.15,
			"shadow_scale_y": 0.35,
			"shadow_alpha": 0.30,
		}
	var cur := phases[0]
	for p in phases:
		if minute_of_day >= float(p.get("from_minute", 0.0)):
			cur = p
	return cur


func get_phase_id() -> String:
	return str(get_phase_dict().get("id", "noon"))


func get_phase_label() -> String:
	return str(get_phase_dict().get("label", "白昼"))


func get_ambient_color() -> Color:
	if phases.is_empty():
		return Color.WHITE
	var idx := 0
	for i in range(phases.size()):
		if minute_of_day >= float(phases[i].get("from_minute", 0.0)):
			idx = i
	var cur := phases[idx]
	var cur_col := Color.from_string(str(cur.get("ambient", "#FFFFFF")), Color.WHITE)
	if idx + 1 >= phases.size():
		return cur_col
	var nxt := phases[idx + 1]
	var m0 := float(cur.get("from_minute", start_minute))
	var m1 := float(nxt.get("from_minute", end_minute))
	var span := maxf(1.0, m1 - m0)
	var t := clampf((minute_of_day - m0) / span, 0.0, 1.0)
	var nxt_col := Color.from_string(str(nxt.get("ambient", "#FFFFFF")), Color.WHITE)
	return cur_col.lerp(nxt_col, t)


func get_shadow_vector() -> Dictionary:
	## Smoothly interpolates sun cast shadow skew_x, scale_y, and alpha across the day.
	if phases.is_empty():
		return {"skew_x": 0.2, "scale_y": 0.35, "alpha": 0.3}
	var idx := 0
	for i in range(phases.size()):
		if minute_of_day >= float(phases[i].get("from_minute", 0.0)):
			idx = i
	var cur := phases[idx]
	var s0 := float(cur.get("shadow_skew", 0.0))
	var y0 := float(cur.get("shadow_scale_y", 0.35))
	var a0 := float(cur.get("shadow_alpha", 0.30))
	if idx + 1 >= phases.size():
		return {"skew_x": s0, "scale_y": y0, "alpha": a0}
	var nxt := phases[idx + 1]
	var m0 := float(cur.get("from_minute", start_minute))
	var m1 := float(nxt.get("from_minute", end_minute))
	var t := clampf((minute_of_day - m0) / maxf(1.0, m1 - m0), 0.0, 1.0)
	return {
		"skew_x": lerpf(s0, float(nxt.get("shadow_skew", s0)), t),
		"scale_y": lerpf(y0, float(nxt.get("shadow_scale_y", y0)), t),
		"alpha": lerpf(a0, float(nxt.get("shadow_alpha", a0)), t),
	}


func is_evening_lamps_on() -> bool:
	return minute_of_day >= 1020.0


func to_dict() -> Dictionary:
	return {
		"day": day,
		"minute_of_day": minute_of_day,
	}


func from_dict(data: Dictionary) -> void:
	day = maxi(1, int(data.get("day", 1)))
	minute_of_day = clampf(float(data.get("minute_of_day", start_minute)), start_minute, end_minute)
