class_name MountainController
extends Node2D
## Controller for 2880x1800 镇外后山秋林 (modular autumn meadow/trails/brook ground, Y-sorted trees/boulders,
## 5 clean cutout chestnut forage spots with shake/leaf/chestnut VFX, drifting autumn leaves, return to HomeYard).

const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")
const MountainLayoutData := preload("res://src/maps/mountain_layout_data.gd")
const MountainGroundLayer := preload("res://src/maps/mountain_ground_layer.gd")
const FarmVfxLayer := preload("res://src/maps/farm_vfx_layer.gd")

const BUSH_FULL_TEX := preload("res://assets/sprites_2d/mountain/mtn_chestnut_full.png")
const BUSH_EMPTY_TEX := preload("res://assets/sprites_2d/mountain/mtn_chestnut_empty.png")

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var water_overlay: ColorRect = get_node_or_null("WaterOverlay")
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _weather_layer: RainWeatherLayer = null
var _vfx_layer: FarmVfxLayer = null
var _spot_sprites: Dictionary = {}
var _spot_positions: Dictionary = {}
var _leaves: Array[Dictionary] = []
var _leaf_layer: Node2D = null
var _rng := RandomNumberGenerator.new()
var _ui_blocked: bool = false
var _portal_grace_timer: float = 0.45
var _transitioning: bool = false
var _warned_2130_day: int = -1
var _triggered_curfew_day: int = -1
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO
var _last_clock_min: int = -1


class DriftingLeavesOverlay:
	extends Node2D
	var leaves_ref: Array[Dictionary] = []

	func _draw() -> void:
		for lf in leaves_ref:
			var pos: Vector2 = lf["pos"]
			var rot: float = float(lf["rot"])
			var sz := float(lf["size"])
			var col: Color = lf["col"]
			var pts := PackedVector2Array([
				pos + Vector2(-sz, 0.0).rotated(rot),
				pos + Vector2(0.0, -sz * 0.55).rotated(rot),
				pos + Vector2(sz, 0.0).rotated(rot),
				pos + Vector2(0.0, sz * 0.55).rotated(rot),
			])
			draw_colored_polygon(pts, col)


func _ready() -> void:
	_rng.randomize()
	_setup_ground()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_forest_props_and_spots()
	_setup_vfx_leaves_and_weather()
	_setup_portal()
	_connect_signals()
	AudioManager.play_bgm("mountain", 0.5)
	EventBus.district_changed.emit("镇外后山")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_refresh_forage_visuals()
	_sync_lighting()


func _setup_ground() -> void:
	var old_g := get_node_or_null("MountainGroundLayer")
	if old_g != null:
		old_g.queue_free()
	var g := MountainGroundLayer.new()
	g.name = "MountainGroundLayer"
	add_child(g)
	move_child(g, 1)


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.clock_changed.connect(func(_t: String, _p: String) -> void: _refresh_forage_visuals())


func _on_ui_state_changed(_active_panel: String, _dialogue_open: bool, blocks_movement: bool) -> void:
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if blocks_movement:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _setup_camera_and_spawn() -> void:
	if camera:
		camera.zoom = MountainLayoutData.CAMERA_ZOOM
		camera.offset = Vector2(0.0, -20.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(MountainLayoutData.MAP_SIZE.x)
		camera.limit_bottom = int(MountainLayoutData.MAP_SIZE.y)
		camera.make_current()
	if player:
		var sp_key := GameSession.current_spawn_id
		player.global_position = MountainLayoutData.SPAWNS.get(sp_key, MountainLayoutData.SPAWNS["default"])
		player.reset_physics_interpolation()
		player.facing_dir = "right"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _make_shadow_tex() -> ImageTexture:
	var sh_img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(48):
			var nx := (float(x) - 23.5) / 22.0
			var ny := (float(y) - 11.5) / 10.5
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.36, 0.0, 0.36)
			sh_img.set_pixel(x, y, Color(0.16, 0.11, 0.07, a))
	return ImageTexture.create_from_image(sh_img)


func _setup_walls() -> void:
	var wb := StaticBody2D.new()
	wb.name = "Walls"
	add_child(wb)
	var w := MountainLayoutData.MAP_SIZE.x
	var h := MountainLayoutData.MAP_SIZE.y
	var bx0 := MountainLayoutData.BROOK_X_MIN
	var bw := MountainLayoutData.BROOK_X_MAX - bx0
	var fy0 := MountainLayoutData.FORD_WALK_RECT.position.y
	var fy1 := MountainLayoutData.FORD_WALK_RECT.end.y
	var by0 := MountainLayoutData.BRIDGE_WALK_RECT.position.y
	var by1 := MountainLayoutData.BRIDGE_WALK_RECT.end.y

	var rects := [
		# Outer map perimeter leaving SW path exit y=1385..1575 open
		Rect2(0.0, 0.0, w, 125.0),
		Rect2(0.0, h - 45.0, w, 65.0),
		Rect2(-20.0, 0.0, 40.0, 1385.0),
		Rect2(-20.0, 1575.0, 40.0, h - 1575.0),
		Rect2(w - 50.0, 0.0, 70.0, h),
		# Mountain brook segments blocked except at stepping-stone ford & timber footbridge
		Rect2(bx0, 0.0, bw, fy0),
		Rect2(bx0, fy1, bw, by0 - fy1),
		Rect2(bx0, by1, bw, h - by1),
		# Timber bridge top & bottom railings
		Rect2(MountainLayoutData.BRIDGE_WALK_RECT.position.x, by0 - 20.0, MountainLayoutData.BRIDGE_WALK_RECT.size.x, 22.0),
		Rect2(MountainLayoutData.BRIDGE_WALK_RECT.position.x, by1, MountainLayoutData.BRIDGE_WALK_RECT.size.x, 22.0),
	]
	for r in rects:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		wb.add_child(col)


func _setup_forest_props_and_spots() -> void:
	if ysort_world == null:
		return
	var shadow_tex := _make_shadow_tex()
	if player:
		var psh := Sprite2D.new()
		psh.texture = shadow_tex
		psh.z_index = -1
		psh.position = Vector2(0.0, -4.0)
		player.add_child(psh)

	var props_root := Node2D.new()
	props_root.name = "Props"
	props_root.y_sort_enabled = true
	ysort_world.add_child(props_root)

	var col_body := StaticBody2D.new()
	col_body.name = "PropColliders"
	add_child(col_body)

	var tex_cache: Dictionary = {}
	for k in MountainLayoutData.TEX_PATHS.keys():
		var p := str(MountainLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(p):
			tex_cache[k] = load(p) as Texture2D

	for item in MountainLayoutData.FOREST_PROPS:
		var tex := tex_cache.get(str(item["tex"]), null) as Texture2D
		if tex == null:
			continue
		var ipos: Vector2 = item["pos"]
		var tw := float(item.get("target_w", 160.0))
		var sc := tw / maxf(1.0, float(tex.get_width()))

		var node := Node2D.new()
		node.name = str(item["id"])
		node.position = ipos
		props_root.add_child(node)

		var sh_sp := Sprite2D.new()
		sh_sp.texture = shadow_tex
		sh_sp.z_index = -1
		sh_sp.position = Vector2(0.0, -4.0)
		sh_sp.scale = Vector2(clampf(tw / 56.0, 0.85, 3.2), clampf(tw / 130.0, 0.75, 1.4))
		node.add_child(sh_sp)

		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = true
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
		sp.scale = Vector2(sc, sc)
		node.add_child(sp)

		if item.has("col_size"):
			var cs := CollisionShape2D.new()
			var rect := RectangleShape2D.new()
			rect.size = item["col_size"]
			cs.shape = rect
			cs.position = ipos + (item.get("col_offset", Vector2.ZERO) as Vector2)
			col_body.add_child(cs)

	# 5 wild autumn chestnut bushes (clean cutouts, bottom-anchored inside YSortWorld)
	for spot in MountainLayoutData.FORAGE_SPOTS:
		var sid := str(spot["id"])
		var pos: Vector2 = spot["pos"]
		_spot_positions[sid] = pos

		var node := Node2D.new()
		node.name = "Bush_" + sid
		node.position = pos
		ysort_world.add_child(node)

		var bsh := Sprite2D.new()
		bsh.texture = shadow_tex
		bsh.z_index = -1
		bsh.position = Vector2(0.0, -4.0)
		bsh.scale = Vector2(2.35, 1.1)
		node.add_child(bsh)

		var sp := Sprite2D.new()
		sp.texture = BUSH_FULL_TEX
		var sc := 128.0 / maxf(1.0, float(BUSH_FULL_TEX.get_width()))
		sp.scale = Vector2(sc, sc)
		sp.offset = Vector2(0.0, -float(BUSH_FULL_TEX.get_height()) * 0.45)
		node.add_child(sp)
		_spot_sprites[sid] = sp

		var area := Area2D.new()
		area.name = "Area_" + sid
		area.position = pos
		area.collision_layer = 1
		area.collision_mask = 0
		area.set_meta("interact_id", "forage_spot")
		area.set_meta("spot_id", sid)
		var col := CollisionShape2D.new()
		var sh := CircleShape2D.new()
		sh.radius = 62.0
		col.shape = sh
		area.add_child(col)
		add_child(area)


func _setup_vfx_leaves_and_weather() -> void:
	_vfx_layer = FarmVfxLayer.new()
	_vfx_layer.name = "FarmVfxLayer"
	add_child(_vfx_layer)

	var leaf_cols := [
		Color(0.84, 0.34, 0.16, 0.78),
		Color(0.88, 0.64, 0.16, 0.78),
		Color(0.72, 0.24, 0.14, 0.76),
	]
	for _i in range(28):
		_leaves.append({
			"pos": Vector2(_rng.randf_range(60.0, MountainLayoutData.MAP_SIZE.x - 60.0), _rng.randf_range(60.0, MountainLayoutData.MAP_SIZE.y - 60.0)),
			"vx": _rng.randf_range(-24.0, -8.0),
			"vy": _rng.randf_range(16.0, 32.0),
			"rot": _rng.randf_range(0.0, TAU),
			"vrot": _rng.randf_range(-1.8, 1.8),
			"size": _rng.randf_range(4.2, 6.8),
			"col": leaf_cols[_rng.randi_range(0, leaf_cols.size() - 1)],
		})
	var lo := DriftingLeavesOverlay.new()
	lo.name = "AutumnLeavesLayer"
	lo.z_index = 25
	lo.leaves_ref = _leaves
	add_child(lo)
	_leaf_layer = lo

	_weather_layer = RainWeatherLayer.new()
	_weather_layer.name = "RainWeatherLayer"
	_weather_layer.layer = 5
	add_child(_weather_layer)
	_on_weather_changed(GameSession.get_current_weather())


func _on_weather_changed(weather: String) -> void:
	var rainy := (weather == "rain")
	if _weather_layer:
		_weather_layer.set_rain(rainy)
	AudioManager.set_ambient("rain" if rainy else "")


func _refresh_forage_visuals() -> void:
	for sid in _spot_sprites.keys():
		var sp := _spot_sprites[sid] as Sprite2D
		if sp:
			var picked := bool(GameSession.foraged_spots_today.get(sid, false))
			sp.texture = BUSH_EMPTY_TEX if picked else BUSH_FULL_TEX
			sp.modulate = Color(0.92, 0.90, 0.86, 0.94) if picked else Color.WHITE


func _setup_portal() -> void:
	var area := Area2D.new()
	area.name = "Portal_to_yard"
	area.position = MountainLayoutData.PORTAL_TO_YARD_POS
	area.collision_layer = 1
	area.collision_mask = 0
	area.set_meta("interact_id", "to_yard")
	area.set_meta("prompt_text", "[E] 下山回门前菜地")
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 74.0
	col.shape = sh
	area.add_child(col)
	add_child(area)

	var edge := Area2D.new()
	edge.name = "Edge_to_yard"
	edge.position = MountainLayoutData.EDGE_TO_YARD_POS
	edge.collision_layer = 0
	edge.collision_mask = 4
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = MountainLayoutData.EDGE_TO_YARD_SIZE
	ecol.shape = esh
	edge.add_child(ecol)
	edge.body_entered.connect(func(body: Node2D) -> void:
		if _transitioning or _ui_blocked or _portal_grace_timer > 0.0:
			return
		if body == player:
			_transitioning = true
			call_deferred("_emit_yard_transition")
	)
	add_child(edge)


func _emit_yard_transition() -> void:
	EventBus.scene_change_requested.emit("home_yard", "from_mountain")


func _process(delta: float) -> void:
	if _portal_grace_timer > 0.0:
		_portal_grace_timer = maxf(0.0, _portal_grace_timer - delta)

	# Drifting autumn foliage across mountain air
	for lf in _leaves:
		var pos := (lf["pos"] as Vector2) + Vector2(float(lf["vx"]), float(lf["vy"])) * delta
		if pos.x < 0.0:
			pos.x = MountainLayoutData.MAP_SIZE.x
		if pos.y > MountainLayoutData.MAP_SIZE.y:
			pos.y = 0.0
			pos.x = _rng.randf_range(40.0, MountainLayoutData.MAP_SIZE.x - 40.0)
		lf["pos"] = pos
		lf["rot"] = float(lf["rot"]) + float(lf["vrot"]) * delta
	if _leaf_layer:
		_leaf_layer.queue_redraw()

	if not _ui_blocked:
		var reached_end := GameSession.clock.tick(delta)
		var cm := int(floor(GameSession.clock.minute_of_day))
		if cm != _last_clock_min:
			_last_clock_min = cm
			EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
		_sync_lighting()
		if GameSession.clock.minute_of_day >= 1290.0 and _warned_2130_day != GameSession.clock.day and not reached_end:
			_warned_2130_day = GameSession.clock.day
			EventBus.toast_requested.emit("已近晚间九点半，十点前请记得下山回老屋！", Color(1.0, 0.88, 0.62, 1.0))
		if reached_end and _triggered_curfew_day != GameSession.clock.day:
			_triggered_curfew_day = GameSession.clock.day
			EventBus.curfew_triggered.emit(true)

	if _ui_blocked or player == null:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target != null and target.has_meta("interact_id"):
		var iid := str(target.get_meta("interact_id", ""))
		var prompt := ""
		if iid == "forage_spot":
			var sid := str(target.get_meta("spot_id", ""))
			prompt = "今日已采过" if bool(GameSession.foraged_spots_today.get(sid, false)) else "[E] 采摘秋板栗 (-12体力)"
		else:
			prompt = str(target.get_meta("prompt_text", "[E] 交互"))
		var spos := get_viewport().get_canvas_transform() * (target as Node2D).global_position
		_emit_prompt_if_changed(true, prompt, spos)
	else:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _sync_lighting() -> void:
	if canvas_modulate:
		canvas_modulate.color = GameSession.clock.get_ambient_color()
	if water_overlay and water_overlay.material is ShaderMaterial:
		var dusk := 1.0 if GameSession.clock.is_evening_lamps_on() else 0.0
		(water_overlay.material as ShaderMaterial).set_shader_parameter("dusk_mix", dusk)


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked or player == null:
		return
	if event.is_action_pressed("toggle_sit"):
		player.call("set_sitting", not bool(player.get("is_sitting")))
		var svp := get_viewport()
		if svp != null:
			svp.set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		_try_interact()


func _try_interact() -> void:
	if player == null:
		return
	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		return
	var iid := str(target.get_meta("interact_id", ""))
	if iid == "to_yard":
		EventBus.scene_change_requested.emit("home_yard", "from_mountain")
	elif iid == "forage_spot":
		var sid := str(target.get_meta("spot_id", ""))
		var res := GameSession.forage_spot(sid, "chestnut", 1, 2, _rng)
		if bool(res.get("ok", false)):
			AudioManager.play_sfx("harvest", -4.0)
			var qty := int(res.get("qty", 1))
			EventBus.toast_requested.emit("采到秋板栗 ×%d！" % qty, Color(0.95, 0.88, 0.56, 1.0))
			_refresh_forage_visuals()
			if _vfx_layer and _spot_positions.has(sid):
				_vfx_layer.play_forage_harvest(_spot_positions[sid] as Vector2, _spot_sprites.get(sid, null) as Sprite2D, player, qty)
		elif not str(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(str(res["reason"]), Color.WHITE)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
