class_name FarmVfxLayer
extends Node2D
## Hand-drawn highlight brackets, player tool swings, dirt/seed/water/leaf particles,
## water ripples, flying harvest pickups, and floating text for farming & foraging.

const HOE_TEX := preload("res://assets/sprites_2d/items/hoe.png")
const WATERING_CAN_TEX := preload("res://assets/sprites_2d/items/watering_can.png")
const SICKLE_TEX := preload("res://assets/sprites_2d/items/sickle.png")
const CHESTNUT_TEX := preload("res://assets/sprites_2d/items/chestnut.png")

var _hl_active: bool = false
var _hl_pos: Vector2 = Vector2.ZERO
var _hl_size: Vector2 = Vector2(88.0, 82.0)
var _pulse_time: float = 0.0

var _particles: Array[Dictionary] = []
var _rings: Array[Dictionary] = []
var _fly_items: Array[Dictionary] = []
var _slash_arcs: Array[Dictionary] = []
var _rng := RandomNumberGenerator.new()


func _ready() -> void:
	_rng.randomize()
	z_index = 40


func set_highlight_target(active: bool, world_pos: Vector2, rect_size: Vector2 = Vector2(88.0, 82.0)) -> void:
	if _hl_active == active and (not active or (_hl_pos.distance_squared_to(world_pos) < 0.5 and _hl_size.distance_squared_to(rect_size) < 0.5)):
		return
	_hl_active = active
	_hl_pos = world_pos
	_hl_size = rect_size
	queue_redraw()


func _snap2(v: Vector2) -> Vector2:
	return Vector2(roundf(v.x * 0.5) * 2.0, roundf(v.y * 0.5) * 2.0)


func _face_player_toward(player: Node2D, target_pos: Vector2) -> String:
	if player == null or not is_instance_valid(player):
		return "down"
	var d := target_pos - player.global_position
	if d.length_squared() < 4.0:
		return str(player.get("facing_dir")) if player.get("facing_dir") != null else "down"
	var dir := "down"
	if absf(d.x) > absf(d.y):
		dir = "right" if d.x >= 0.0 else "left"
	else:
		dir = "down" if d.y >= 0.0 else "up"
	player.set("facing_dir", dir)
	if player.has_method("set_sitting"):
		player.call("set_sitting", false, dir)
	return dir


func play_farm_action(action: String, cell_pos: Vector2, player: Node2D, payload: Dictionary = {}) -> void:
	var dir := _face_player_toward(player, cell_pos)
	var played_anim := false
	if action in ["till", "water", "harvest"] and player != null and is_instance_valid(player) and player.has_method("play_action_anim"):
		player.call("play_action_anim", action, 0.50, dir)
		played_anim = true
	match action:
		"till":
			if not played_anim:
				_spawn_tool_swing(HOE_TEX, player, cell_pos, -0.85, 0.75, 0.28)
			_slash_arcs.append({
				"pos": cell_pos + Vector2(0.0, -6.0),
				"radius": 28.0,
				"age": 0.0,
				"life": 0.26,
				"color": Color(0.96, 0.88, 0.70, 0.82),
			})
			_spawn_burst(cell_pos, 14, Color(0.46, 0.31, 0.19, 0.95), Color(0.63, 0.46, 0.29, 0.9), Vector2(36.0, 128.0), -110.0, -35.0, 220.0, 3.8, 6.2, 0.48)
		"plant":
			_spawn_seed_arc(player, cell_pos, 9)
			_spawn_burst(cell_pos, 6, Color(0.78, 0.64, 0.42, 0.7), Color(0.62, 0.48, 0.28, 0.7), Vector2(18.0, 68.0), -50.0, -10.0, 130.0, 2.4, 4.0, 0.38)
		"water":
			if not played_anim:
				_spawn_tool_swing(WATERING_CAN_TEX, player, cell_pos, 0.15, -0.62, 0.34)
			_spawn_burst(cell_pos + Vector2(0.0, -12.0), 16, Color(0.36, 0.68, 0.88, 0.92), Color(0.64, 0.86, 0.96, 0.9), Vector2(22.0, 82.0), -80.0, -15.0, 210.0, 2.8, 4.8, 0.46)
			_rings.append({
				"pos": cell_pos,
				"r0": 10.0,
				"r1": 46.0,
				"age": 0.0,
				"life": 0.55,
				"color": Color(0.38, 0.72, 0.92, 0.78),
			})
		"harvest":
			if not played_anim:
				_spawn_tool_swing(SICKLE_TEX, player, cell_pos, -1.1, 0.9, 0.28)
			_slash_arcs.append({
				"pos": cell_pos + Vector2(0.0, -8.0),
				"radius": 34.0,
				"age": 0.0,
				"life": 0.25,
				"color": Color(0.86, 0.96, 0.72, 0.85),
			})
			_spawn_burst(cell_pos + Vector2(0.0, -8.0), 12, Color(0.34, 0.64, 0.28, 0.92), Color(0.68, 0.78, 0.26, 0.9), Vector2(40.0, 140.0), -135.0, -45.0, 160.0, 3.5, 6.0, 0.58)
			var iid := str(payload.get("item_id", ""))
			var qty := maxi(1, int(payload.get("qty", 1)))
			var iname := str(payload.get("item_name", iid))
			var itex: Texture2D = null
			if not iid.is_empty():
				var ipath := str(DataRegistry.get_item(iid).get("icon", ""))
				if not ipath.is_empty():
					itex = DataRegistry.load_texture(ipath)
			_spawn_flying_pickups(itex, cell_pos, player, mini(3, qty))
			_spawn_floating_text(cell_pos + Vector2(0.0, -24.0), "+%d %s" % [qty, iname], Color(0.96, 0.98, 0.78, 1.0))
	queue_redraw()


func play_forage_harvest(bush_pos: Vector2, bush_sprite: Sprite2D, player: Node2D, qty: int) -> void:
	_face_player_toward(player, bush_pos)
	if bush_sprite != null and is_instance_valid(bush_sprite):
		var base_rot := bush_sprite.rotation
		var base_scale := bush_sprite.scale
		var tw := bush_sprite.create_tween()
		tw.tween_property(bush_sprite, "rotation", base_rot - 0.11, 0.06)
		tw.parallel().tween_property(bush_sprite, "scale", base_scale * Vector2(1.08, 0.92), 0.06)
		tw.tween_property(bush_sprite, "rotation", base_rot + 0.10, 0.07)
		tw.parallel().tween_property(bush_sprite, "scale", base_scale * Vector2(0.96, 1.05), 0.07)
		tw.tween_property(bush_sprite, "rotation", base_rot - 0.06, 0.06)
		tw.tween_property(bush_sprite, "rotation", base_rot, 0.07)
		tw.parallel().tween_property(bush_sprite, "scale", base_scale, 0.07)
	_spawn_burst(bush_pos + Vector2(0.0, -32.0), 14, Color(0.76, 0.36, 0.14, 0.95), Color(0.86, 0.64, 0.18, 0.95), Vector2(36.0, 130.0), -110.0, -30.0, 125.0, 4.0, 7.0, 0.72)
	_spawn_flying_pickups(CHESTNUT_TEX, bush_pos + Vector2(0.0, -24.0), player, mini(3, maxi(1, qty)))
	_spawn_floating_text(bush_pos + Vector2(0.0, -48.0), "+%d 野生板栗" % qty, Color(0.98, 0.88, 0.56, 1.0))
	queue_redraw()


func _spawn_tool_swing(tex: Texture2D, player: Node2D, cell_pos: Vector2, rot_from: float, rot_to: float, duration: float) -> void:
	if tex == null:
		return
	var origin := (player.global_position + Vector2(0.0, -26.0)) if (player != null and is_instance_valid(player)) else cell_pos + Vector2(0.0, -24.0)
	var mid := origin.lerp(cell_pos, 0.58)
	var flip := (cell_pos.x < origin.x)
	var sp := Sprite2D.new()
	sp.texture = tex
	sp.scale = Vector2(0.45, 0.45)
	sp.position = _snap2(mid + Vector2(0.0, -14.0))
	sp.flip_h = flip
	sp.rotation = -rot_from if flip else rot_from
	sp.z_index = 45
	add_child(sp)
	var tw := sp.create_tween()
	tw.tween_property(sp, "rotation", -rot_to if flip else rot_to, duration).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(sp, "position", cell_pos + Vector2(0.0, -6.0), duration * 0.7)
	tw.tween_property(sp, "modulate:a", 0.0, 0.12)
	tw.tween_callback(sp.queue_free)


func _spawn_seed_arc(player: Node2D, cell_pos: Vector2, count: int) -> void:
	var start := (player.global_position + Vector2(0.0, -22.0)) if (player != null and is_instance_valid(player)) else cell_pos + Vector2(0.0, -34.0)
	for i in range(count):
		var target := cell_pos + Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-16.0, 16.0))
		var life := _rng.randf_range(0.28, 0.40)
		_fly_items.append({
			"kind": "seed",
			"start": start,
			"target": target,
			"arc_h": _rng.randf_range(26.0, 44.0),
			"age": -float(i) * 0.015,
			"life": life,
			"color": Color(0.92, 0.78, 0.36, 1.0),
		})


func _spawn_flying_pickups(tex: Texture2D, origin: Vector2, player: Node2D, count: int) -> void:
	if tex == null:
		return
	for i in range(count):
		var sp := Sprite2D.new()
		sp.texture = tex
		sp.scale = Vector2(0.28, 0.28)
		sp.position = _snap2(origin + Vector2(float(i - count / 2) * 14.0, 0.0))
		sp.z_index = 48
		add_child(sp)
		var apex := sp.position + Vector2(_rng.randf_range(-18.0, 18.0), -_rng.randf_range(34.0, 50.0))
		var end_pos := (player.global_position + Vector2(0.0, -28.0)) if (player != null and is_instance_valid(player)) else origin + Vector2(0.0, -40.0)
		var tw := sp.create_tween()
		tw.tween_interval(float(i) * 0.05)
		tw.tween_property(sp, "position", apex, 0.16).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
		tw.tween_property(sp, "position", end_pos, 0.26).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
		tw.parallel().tween_property(sp, "scale", Vector2(0.16, 0.16), 0.26)
		tw.parallel().tween_property(sp, "modulate:a", 0.15, 0.26)
		tw.tween_callback(sp.queue_free)


func _spawn_floating_text(origin: Vector2, txt: String, col: Color) -> void:
	var lbl := Label.new()
	lbl.text = txt
	lbl.position = origin + Vector2(-48.0, -10.0)
	lbl.custom_minimum_size = Vector2(96.0, 22.0)
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", col)
	lbl.add_theme_color_override("font_outline_color", Color(0.18, 0.11, 0.06, 0.95))
	lbl.add_theme_constant_override("outline_size", 3)
	lbl.z_index = 50
	add_child(lbl)
	var tw := lbl.create_tween()
	tw.tween_property(lbl, "position:y", lbl.position.y - 34.0, 0.85).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.parallel().tween_property(lbl, "modulate:a", 0.0, 0.85).set_delay(0.3)
	tw.tween_callback(lbl.queue_free)


func _spawn_burst(
	origin: Vector2,
	count: int,
	col_a: Color,
	col_b: Color,
	speed_x: Vector2,
	vy_min: float,
	vy_max: float,
	gravity: float,
	r_min: float,
	r_max: float,
	life: float
) -> void:
	for _i in range(count):
		var dir_x := -1.0 if _rng.randf() < 0.5 else 1.0
		_particles.append({
			"pos": origin + Vector2(_rng.randf_range(-10.0, 10.0), _rng.randf_range(-6.0, 6.0)),
			"vel": Vector2(dir_x * _rng.randf_range(speed_x.x, speed_x.y), _rng.randf_range(vy_min, vy_max)),
			"grav": gravity,
			"r": _rng.randf_range(r_min, r_max),
			"col": col_a.lerp(col_b, _rng.randf()),
			"age": 0.0,
			"life": life * _rng.randf_range(0.75, 1.15),
		})


func _process(delta: float) -> void:
	var dirty := false
	if _hl_active:
		_pulse_time += delta
		dirty = true

	var i := _particles.size() - 1
	while i >= 0:
		var p := _particles[i]
		p["age"] = float(p["age"]) + delta
		if float(p["age"]) >= float(p["life"]):
			_particles.remove_at(i)
		else:
			var vel: Vector2 = p["vel"]
			vel.y += float(p["grav"]) * delta
			p["vel"] = vel
			p["pos"] = (p["pos"] as Vector2) + vel * delta
			_particles[i] = p
		dirty = true
		i -= 1

	var r_idx := _rings.size() - 1
	while r_idx >= 0:
		var rg := _rings[r_idx]
		rg["age"] = float(rg["age"]) + delta
		if float(rg["age"]) >= float(rg["life"]):
			_rings.remove_at(r_idx)
		else:
			_rings[r_idx] = rg
		dirty = true
		r_idx -= 1

	var f_idx := _fly_items.size() - 1
	while f_idx >= 0:
		var fi := _fly_items[f_idx]
		fi["age"] = float(fi["age"]) + delta
		if float(fi["age"]) >= float(fi["life"]):
			_fly_items.remove_at(f_idx)
		else:
			_fly_items[f_idx] = fi
		dirty = true
		f_idx -= 1

	var a_idx := _slash_arcs.size() - 1
	while a_idx >= 0:
		var sa := _slash_arcs[a_idx]
		sa["age"] = float(sa["age"]) + delta
		if float(sa["age"]) >= float(sa["life"]):
			_slash_arcs.remove_at(a_idx)
		else:
			_slash_arcs[a_idx] = sa
		dirty = true
		a_idx -= 1

	if dirty:
		queue_redraw()


func _draw() -> void:
	if _hl_active:
		var step_pulse := 2.0 * roundf(sin(_pulse_time * 5.2))
		var sz := _snap2(_hl_size) + Vector2(step_pulse, step_pulse)
		var top_left := _snap2(_hl_pos - sz * 0.5)
		var br := top_left + sz
		var cl := 14.0
		var col := Color(0.98, 0.90, 0.55, 0.95)
		var out := Color(0.24, 0.15, 0.09, 0.92)
		draw_rect(Rect2(top_left, sz), Color(0.98, 0.92, 0.65, 0.09), true)
		var corners := [
			[top_left, Vector2(1, 0), Vector2(0, 1)],
			[Vector2(br.x - 2.0, top_left.y), Vector2(-1, 0), Vector2(0, 1)],
			[Vector2(top_left.x, br.y - 2.0), Vector2(1, 0), Vector2(0, -1)],
			[br - Vector2(2.0, 2.0), Vector2(-1, 0), Vector2(0, -1)],
		]
		for c in corners:
			var pt: Vector2 = c[0]
			var sx: float = c[1].x
			var sy: float = c[2].y
			var rx := Rect2(pt.x if sx > 0.0 else pt.x - cl + 2.0, pt.y, cl, 2.0)
			var ry := Rect2(pt.x, pt.y if sy > 0.0 else pt.y - cl + 2.0, 2.0, cl)
			draw_rect(rx.grow(2.0), out, true)
			draw_rect(ry.grow(2.0), out, true)
			draw_rect(rx, col, true)
			draw_rect(ry, col, true)

	for rg in _rings:
		var t := clampf(float(rg["age"]) / maxf(0.01, float(rg["life"])), 0.0, 1.0)
		var rad := lerpf(float(rg["r0"]), float(rg["r1"]), t)
		var c: Color = rg["color"]
		c.a *= (1.0 - t)
		var center := rg["pos"] as Vector2
		for idx in range(20):
			var ang := (float(idx) / 20.0) * TAU
			var pt := _snap2(center + Vector2(cos(ang) * rad, sin(ang) * rad * 0.72))
			draw_rect(Rect2(pt, Vector2(4.0, 2.0)), c, true)

	for sa in _slash_arcs:
		var t := clampf(float(sa["age"]) / maxf(0.01, float(sa["life"])), 0.0, 1.0)
		var c: Color = sa["color"]
		c.a *= (1.0 - t)
		var center := sa["pos"] as Vector2
		var rad := float(sa["radius"])
		for idx in range(12):
			var ang := lerpf(-2.4, -0.35, float(idx) / 11.0)
			var pt := _snap2(center + Vector2(cos(ang) * rad, sin(ang) * rad))
			draw_rect(Rect2(pt, Vector2(4.0, 4.0)), c, true)

	for fi in _fly_items:
		var age := float(fi["age"])
		if age < 0.0:
			continue
		var t := clampf(age / maxf(0.01, float(fi["life"])), 0.0, 1.0)
		var s: Vector2 = fi["start"]
		var dst: Vector2 = fi["target"]
		var pos := s.lerp(dst, t)
		pos.y -= sin(t * PI) * float(fi["arc_h"])
		var p2 := _snap2(pos)
		draw_rect(Rect2(p2 - Vector2(2.0, 2.0), Vector2(6.0, 6.0)), Color(0.24, 0.15, 0.09, 0.85), true)
		draw_rect(Rect2(p2, Vector2(2.0, 2.0)), fi["color"] as Color, true)

	for p in _particles:
		var t := clampf(float(p["age"]) / maxf(0.01, float(p["life"])), 0.0, 1.0)
		var c: Color = p["col"]
		c.a *= (1.0 - t)
		var psz := 4.0 if float(p["r"]) >= 4.2 else 2.0
		var p2 := _snap2(p["pos"] as Vector2)
		draw_rect(Rect2(p2, Vector2(psz, psz)), c, true)
