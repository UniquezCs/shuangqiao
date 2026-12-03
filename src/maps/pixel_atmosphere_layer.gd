class_name PixelAtmosphereLayer
extends Node2D
## Modern Eastward-style 2D pixel lighting & atmospheric overlay for House and HomeYard:
## - "house": pitch-black cutaway void frame, diagonal window & doorway sunbeams with floating pixel dust,
##   flickering additive Bayer-dithered brick hearth firelight, and emerald/amber study desk lamp halo.
## - "home_yard": gently swaying pixel dappled osmanthus shade, diagonal autumn morning sunbeams,
##   drifting golden osmanthus petals, and evening cottage doorway/window light pools.

const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")
const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")

var _mode: String = ""
var _time: float = 0.0
var _motes: Array[Dictionary] = []
var _petals: Array[Dictionary] = []
var _tree_centers: Array[Vector2] = []
var _hearth_glow: Sprite2D = null
var _lamp_glow: Sprite2D = null
var _lamp_halo_green: Sprite2D = null
var _cottage_glow: Sprite2D = null
var _weather_rainy: bool = false


func setup(p_mode: String) -> void:
	_mode = p_mode
	_clear_dynamic_children()
	var rng := RandomNumberGenerator.new()
	rng.seed = 199804 if _mode == "house" else 199809

	if _mode == "house":
		var add_mat := CanvasItemMaterial.new()
		add_mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

		_hearth_glow = Sprite2D.new()
		_hearth_glow.name = "HearthPixelGlow"
		_hearth_glow.texture = _make_pixel_glow_tex(72, Color(1.0, 0.56, 0.18, 0.72))
		_hearth_glow.scale = Vector2(2.0, 1.8)
		_hearth_glow.position = Vector2(1310.0, 316.0)
		_hearth_glow.material = add_mat
		_hearth_glow.z_index = 2
		add_child(_hearth_glow)

		_lamp_glow = Sprite2D.new()
		_lamp_glow.name = "DeskLampAmberGlow"
		_lamp_glow.texture = _make_pixel_glow_tex(58, Color(1.0, 0.86, 0.42, 0.62))
		_lamp_glow.scale = Vector2(2.0, 1.8)
		_lamp_glow.position = Vector2(1414.0, 770.0)
		_lamp_glow.material = add_mat
		_lamp_glow.z_index = 2
		add_child(_lamp_glow)

		_lamp_halo_green = Sprite2D.new()
		_lamp_halo_green.name = "DeskLampEmeraldHalo"
		_lamp_halo_green.texture = _make_pixel_glow_tex(34, Color(0.28, 0.94, 0.48, 0.48))
		_lamp_halo_green.scale = Vector2(2.0, 2.0)
		_lamp_halo_green.position = Vector2(1416.0, 756.0)
		_lamp_halo_green.material = add_mat
		_lamp_halo_green.z_index = 3
		add_child(_lamp_halo_green)

		_motes.clear()
		for _i in range(20):
			_motes.append({
				"base": Vector2(rng.randf_range(730.0, 960.0), rng.randf_range(680.0, 892.0)),
				"amp": rng.randf_range(6.0, 14.0),
				"spd": rng.randf_range(0.6, 1.3),
				"phase": rng.randf_range(0.0, TAU),
				"sz": 2.0 if rng.randf() < 0.7 else 4.0,
			})
	elif _mode == "home_yard":
		var add_mat_y := CanvasItemMaterial.new()
		add_mat_y.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD
		_cottage_glow = Sprite2D.new()
		_cottage_glow.name = "CottageEveningGlow"
		_cottage_glow.texture = _make_pixel_glow_tex(80, Color(1.0, 0.74, 0.34, 0.52))
		_cottage_glow.scale = Vector2(2.0, 1.6)
		_cottage_glow.position = Vector2(1200.0, 540.0)
		_cottage_glow.material = add_mat_y
		_cottage_glow.visible = false
		add_child(_cottage_glow)

		_tree_centers.clear()
		for item in HomeYardLayoutData.STRUCTURES_AND_PROPS:
			if str(item.get("tex", "")) == "osmanthus":
				_tree_centers.append(item["pos"] as Vector2)

		_petals.clear()
		for _i in range(28):
			_petals.append({
				"x": rng.randf_range(260.0, 2140.0),
				"y": rng.randf_range(380.0, 1340.0),
				"vx": rng.randf_range(-12.0, 8.0),
				"vy": rng.randf_range(10.0, 20.0),
				"phase": rng.randf_range(0.0, TAU),
				"gold": rng.randf() < 0.75,
			})
		_weather_rainy = (GameSession.get_current_weather() == "rain")

	queue_redraw()


func set_weather_rainy(rainy: bool) -> void:
	_weather_rainy = rainy
	queue_redraw()


func _clear_dynamic_children() -> void:
	for ch in get_children():
		ch.queue_free()
	_hearth_glow = null
	_lamp_glow = null
	_lamp_halo_green = null
	_cottage_glow = null


func _make_pixel_glow_tex(radius_px: int, tint: Color) -> ImageTexture:
	## Creates a 4-band Bayer-2x2 dithered radial light sprite texture (authentic Eastward pixel glow).
	var sz := radius_px * 2
	var img := Image.create(sz, sz, false, Image.FORMAT_RGBA8)
	var bayer := [0.12, 0.62, 0.87, 0.37]
	for y in range(sz):
		for x in range(sz):
			var dx := float(x - radius_px) + 0.5
			var dy := float(y - radius_px) + 0.5
			var r := sqrt(dx * dx + dy * dy) / float(radius_px)
			if r >= 1.0:
				continue
			var strength := clampf(1.0 - r, 0.0, 1.0)
			# Quantize smoothly into 5 crisp discrete pixel light bands via 2x2 Bayer matrix
			var threshold: float = bayer[((y & 1) << 1) | (x & 1)]
			var band := floorf(strength * 4.5 + threshold * 0.65) / 4.5
			band = clampf(band, 0.0, 1.0)
			if band <= 0.01:
				continue
			img.set_pixel(x, y, Color(tint.r, tint.g, tint.b, tint.a * band))
	return ImageTexture.create_from_image(img)


func _snap2(v: Vector2) -> Vector2:
	return Vector2(roundf(v.x * 0.5) * 2.0, roundf(v.y * 0.5) * 2.0)


func _get_daylight_factor() -> float:
	var m := GameSession.clock.minute_of_day
	if m < 450.0:
		return clampf((m - 360.0) / 90.0 * 0.35 + 0.65, 0.65, 1.0)
	if m <= 990.0:
		return 1.0
	return clampf(1.0 - (m - 990.0) / 90.0, 0.0, 1.0)


func _process(delta: float) -> void:
	_time += delta
	if _mode == "house":
		var evening := GameSession.clock.is_evening_lamps_on()
		var flicker := 0.88 + 0.12 * sin(_time * 9.5) * cos(_time * 5.7)
		if _hearth_glow:
			_hearth_glow.modulate.a = (0.98 if evening else 0.72) * flicker
			var sc := 2.0 + 0.08 * sin(_time * 7.2)
			_hearth_glow.scale = Vector2(roundf(sc * 16.0) / 16.0, roundf(sc * 14.0) / 16.0)
		var lamp_boost := 1.0 if evening else 0.42
		if _lamp_glow:
			_lamp_glow.modulate.a = lamp_boost
		if _lamp_halo_green:
			_lamp_halo_green.modulate.a = lamp_boost * 0.9
		queue_redraw()
	elif _mode == "home_yard":
		var evening_y := GameSession.clock.is_evening_lamps_on()
		if _cottage_glow:
			_cottage_glow.visible = evening_y
		for i in range(_petals.size()):
			var p := _petals[i]
			p["x"] = float(p["x"]) + (float(p["vx"]) + sin(_time * 1.4 + float(p["phase"])) * 8.0) * delta
			p["y"] = float(p["y"]) + float(p["vy"]) * delta
			if float(p["y"]) > 1360.0:
				p["y"] = 360.0
			if float(p["x"]) < 240.0:
				p["x"] = 2160.0
			elif float(p["x"]) > 2180.0:
				p["x"] = 260.0
			_petals[i] = p
		queue_redraw()


func _draw() -> void:
	if _mode == "house":
		_draw_house_atmosphere()
	elif _mode == "home_yard":
		_draw_yard_atmosphere()


func _draw_house_atmosphere() -> void:
	var w := HouseLayoutData.MAP_SIZE.x
	var h := HouseLayoutData.MAP_SIZE.y
	var void_col := Color(0.025, 0.02, 0.028, 1.0)

	# 1. Iconic Eastward pitch-black outer cutaway frame around walls (doorway gap x=706..894 left clear)
	draw_rect(Rect2(-420.0, -320.0, w + 840.0, 336.0), void_col, true)
	draw_rect(Rect2(-420.0, 0.0, 486.0, h + 320.0), void_col, true)
	draw_rect(Rect2(w - 66.0, 0.0, 486.0, h + 320.0), void_col, true)
	draw_rect(Rect2(-420.0, h - 46.0, 1126.0, 366.0), void_col, true)
	draw_rect(Rect2(894.0, h - 46.0, w + 420.0 - 894.0, 366.0), void_col, true)
	draw_rect(Rect2(706.0, h + 2.0, 188.0, 318.0), void_col, true)

	# Crisp 4px dark pixel cutaway trim around inner house boundary
	var rim := Color(0.14, 0.10, 0.08, 1.0)
	draw_rect(Rect2(66.0, 14.0, w - 132.0, 4.0), rim, true)
	draw_rect(Rect2(66.0, 14.0, 4.0, h - 60.0), rim, true)
	draw_rect(Rect2(w - 70.0, 14.0, 4.0, h - 60.0), rim, true)

	# 2. Diagonal warm golden sunbeams from north lattice windows + main south doorway
	var day_f := _get_daylight_factor()
	if day_f > 0.04:
		var beam_col := Color(1.0, 0.92, 0.66, 0.14 * day_f)
		var beam_core := Color(1.0, 0.96, 0.78, 0.11 * day_f)
		for wx in [300.0, 800.0, 1290.0]:
			var wpts := PackedVector2Array([
				Vector2(wx - 68.0, 214.0),
				Vector2(wx + 68.0, 214.0),
				Vector2(wx + 124.0, 364.0),
				Vector2(wx - 22.0, 364.0),
			])
			draw_colored_polygon(wpts, beam_col)

		# Dramatic south doorway sun shaft pouring into center living hall
		var dpts := PackedVector2Array([
			Vector2(716.0, h - 54.0),
			Vector2(884.0, h - 54.0),
			Vector2(986.0, 672.0),
			Vector2(796.0, 672.0),
		])
		draw_colored_polygon(dpts, beam_col)
		var cpts := PackedVector2Array([
			Vector2(746.0, h - 54.0),
			Vector2(854.0, h - 54.0),
			Vector2(936.0, 710.0),
			Vector2(818.0, 710.0),
		])
		draw_colored_polygon(cpts, beam_core)

		# Pixel windowpane shadow slats inside doorway beam
		draw_rect(Rect2(798.0, 774.0, 84.0, 4.0), Color(0.28, 0.20, 0.14, 0.08 * day_f), true)

		# Floating golden pixel dust motes inside doorway beam
		var mote_col := Color(1.0, 0.97, 0.82, 0.62 * day_f)
		for m in _motes:
			var bp: Vector2 = m["base"]
			var mp := _snap2(bp + Vector2(sin(_time * float(m["spd"]) + float(m["phase"])) * float(m["amp"]), cos(_time * 0.7 + float(m["phase"])) * 4.0))
			var msz := float(m["sz"])
			draw_rect(Rect2(mp, Vector2(msz, msz)), mote_col, true)

	# 3. Tiny animated pixel flame tongue inside brick hearth fire-box opening
	var flame_h := 4.0 if sin(_time * 11.0) > 0.0 else 6.0
	draw_rect(Rect2(1306.0, 304.0 - flame_h, 8.0, flame_h), Color(1.0, 0.72, 0.24, 0.72), true)
	draw_rect(Rect2(1308.0, 306.0 - flame_h, 4.0, 2.0), Color(1.0, 0.96, 0.70, 0.85), true)


func _draw_yard_atmosphere() -> void:
	var day_f := _get_daylight_factor()
	var sunny_f := day_f * (0.28 if _weather_rainy else 1.0)

	# 1. Stepped pixel dappled osmanthus canopy shade clusters beneath each yard tree
	var shade_a := 0.20 if not _weather_rainy else 0.12
	var shade_col := Color(0.10, 0.24, 0.22, shade_a)
	var shade_inner := Color(0.08, 0.19, 0.18, shade_a * 0.7)
	for c in _tree_centers:
		var sway := roundf(sin(_time * 1.4 + c.x * 0.01) * 2.0) * 2.0
		var base := _snap2(c + Vector2(sway, -8.0))
		draw_rect(Rect2(base + Vector2(-78.0, -14.0), Vector2(156.0, 30.0)), shade_col, true)
		draw_rect(Rect2(base + Vector2(-62.0, -22.0), Vector2(124.0, 44.0)), shade_col, true)
		draw_rect(Rect2(base + Vector2(-46.0, -12.0), Vector2(92.0, 24.0)), shade_inner, true)

	# 2. Warm diagonal autumn sunbeams slanting across courtyard when sunny
	if sunny_f > 0.12:
		var s_col := Color(1.0, 0.92, 0.64, 0.095 * sunny_f)
		for bx in [620.0, 1210.0, 1790.0]:
			var pts := PackedVector2Array([
				Vector2(bx - 90.0, 340.0),
				Vector2(bx + 70.0, 340.0),
				Vector2(bx + 260.0, 960.0),
				Vector2(bx + 80.0, 960.0),
			])
			draw_colored_polygon(pts, s_col)

	# 3. Drifting golden pixel osmanthus blossoms & autumn leaves
	for p in _petals:
		var pos := _snap2(Vector2(float(p["x"]), float(p["y"])))
		var pcol := Color(0.96, 0.80, 0.26, 0.82) if bool(p["gold"]) else Color(0.84, 0.42, 0.20, 0.78)
		draw_rect(Rect2(pos, Vector2(4.0, 2.0)), pcol, true)
