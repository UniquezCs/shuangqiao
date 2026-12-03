class_name RainWeatherLayer
extends CanvasLayer
## Lightweight top-down diagonal autumn rain streak overlay active whenever daily weather is "rain".

var _rain_overlay: RainCanvas = null
var _is_rainy: bool = false


class RainCanvas:
	extends Control
	var active: bool = false
	var t_accum: float = 0.0
	var drops: Array[Vector2] = []
	var splashes: Array[Dictionary] = []
	var _rng := RandomNumberGenerator.new()

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		_rng.seed = 1998
		for _i in range(76):
			drops.append(Vector2(_rng.randf_range(0.0, 1280.0), _rng.randf_range(0.0, 720.0)))
		for _j in range(18):
			splashes.append({
				"pos": Vector2(_rng.randf_range(24.0, 1256.0), _rng.randf_range(36.0, 690.0)),
				"t": _rng.randf(),
			})

	func _process(delta: float) -> void:
		if not active:
			return
		t_accum += delta
		for i in range(drops.size()):
			var p := drops[i]
			p.x -= 130.0 * delta
			p.y += 560.0 * delta
			if p.y > 740.0 or p.x < -30.0:
				p.y = fmod(p.y + 740.0, 740.0) - 20.0
				p.x = fmod(p.x + 1320.0, 1280.0)
			drops[i] = p
		for j in range(splashes.size()):
			var sp := splashes[j]
			var nt := float(sp["t"]) + delta * 1.6
			if nt >= 1.0:
				nt -= 1.0
				sp["pos"] = Vector2(_rng.randf_range(24.0, 1256.0), _rng.randf_range(36.0, 690.0))
			sp["t"] = nt
			splashes[j] = sp
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.10, 0.19, 0.27, 0.18), true)
		var drop_col := Color(0.80, 0.90, 0.97, 0.40)
		for p in drops:
			var bx := roundf(p.x * 0.5) * 2.0
			var by := roundf(p.y * 0.5) * 2.0
			for s in range(4):
				draw_rect(Rect2(bx - float(s) * 2.0, by + float(s) * 6.0, 2.0, 6.0), drop_col, true)
		for sp in splashes:
			var t := float(sp["t"])
			var cp: Vector2 = sp["pos"]
			var sx := roundf(cp.x * 0.5) * 2.0
			var sy := roundf(cp.y * 0.5) * 2.0
			var rad := 4.0 + floorf(t * 4.0) * 2.0
			var sc := Color(0.84, 0.94, 0.99, 0.42 * (1.0 - t))
			draw_rect(Rect2(sx - rad, sy, 2.0, 2.0), sc, true)
			draw_rect(Rect2(sx + rad, sy, 2.0, 2.0), sc, true)
			draw_rect(Rect2(sx - 2.0, sy - rad * 0.5, 4.0, 2.0), sc, true)
			draw_rect(Rect2(sx - 2.0, sy + rad * 0.5, 4.0, 2.0), sc, true)


func _ready() -> void:
	layer = 5
	_rain_overlay = RainCanvas.new()
	add_child(_rain_overlay)
	EventBus.weather_changed.connect(_on_weather_changed)
	_apply_weather(GameSession.get_current_weather())


func _on_weather_changed(weather: String) -> void:
	_apply_weather(weather)


func set_rain(rainy: bool) -> void:
	_apply_weather("rain" if rainy else "sunny")


func _apply_weather(weather: String) -> void:
	_is_rainy = (weather == "rain")
	if _rain_overlay:
		_rain_overlay.visible = _is_rainy
		_rain_overlay.active = _is_rainy
	if _is_rainy:
		AudioManager.set_ambient("rain", -14.0)
	else:
		AudioManager.set_ambient("")
