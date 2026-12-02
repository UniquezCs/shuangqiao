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

	func _ready() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		set_anchors_preset(Control.PRESET_FULL_RECT)
		var rng := RandomNumberGenerator.new()
		rng.seed = 1998
		for _i in range(72):
			drops.append(Vector2(rng.randf_range(0.0, 1280.0), rng.randf_range(0.0, 720.0)))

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
		queue_redraw()

	func _draw() -> void:
		if not active:
			return
		draw_rect(Rect2(Vector2.ZERO, size), Color(0.14, 0.22, 0.28, 0.14), true)
		var streak := Vector2(-6.0, 22.0)
		for p in drops:
			draw_line(p, p + streak, Color(0.84, 0.91, 0.96, 0.34), 1.4, true)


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
