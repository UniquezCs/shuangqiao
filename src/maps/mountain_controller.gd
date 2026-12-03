class_name MountainController
extends Node2D
## Controller for 镇外后山秋林 (5 daily wild chestnut forage bushes, RainWeatherLayer, return to HomeYard).

const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")

const MAP_SIZE := Vector2(1440.0, 960.0)
const CHESTNUT_BUSH_TEX := preload("res://assets/sprites_2d/farm/chestnut_bush.png")

const FORAGE_SPOTS := [
	{"id": "spot_1", "pos": Vector2(360.0, 405.0)},
	{"id": "spot_2", "pos": Vector2(730.0, 465.0)},
	{"id": "spot_3", "pos": Vector2(1035.0, 345.0)},
	{"id": "spot_4", "pos": Vector2(675.0, 745.0)},
	{"id": "spot_5", "pos": Vector2(1110.0, 705.0)},
]

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _weather_layer: RainWeatherLayer = null
var _spot_sprites: Dictionary = {}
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


func _ready() -> void:
	_rng.randomize()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_player_shadow()
	_setup_forage_spots()
	_setup_portal()
	_setup_weather_layer()
	_connect_signals()
	EventBus.district_changed.emit("镇外后山")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_refresh_forage_visuals()
	_sync_lighting()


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
		camera.zoom = Vector2(1.05, 1.05)
		camera.offset = Vector2(0.0, -24.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(MAP_SIZE.x)
		camera.limit_bottom = int(MAP_SIZE.y)
		camera.make_current()
	if player:
		player.global_position = Vector2(255.0, 795.0)
		player.facing_dir = "right"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _setup_player_shadow() -> void:
	if player == null:
		return
	var sh_img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(48):
			var nx := (float(x) - 23.5) / 22.0
			var ny := (float(y) - 11.5) / 10.5
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.38, 0.0, 0.38)
			sh_img.set_pixel(x, y, Color(0.16, 0.12, 0.09, a))
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(sh_img)
	sp.z_index = -1
	sp.position = Vector2(0.0, -4.0)
	player.add_child(sp)


func _setup_walls() -> void:
	var wb := StaticBody2D.new()
	wb.name = "Walls"
	add_child(wb)
	var rects := [
		Rect2(0, 0, 1440, 140),
		Rect2(240, 935, 1200, 45),  # Bottom wall leaving trail gap x=0..240
		Rect2(0, 0, 60, 820),       # Left wall leaving trail gap y=820..960
		Rect2(1380, 0, 60, 960),
	]
	for r in rects:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		wb.add_child(col)


func _setup_weather_layer() -> void:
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


func _setup_forage_spots() -> void:
	if ysort_world == null:
		return
	for spot in FORAGE_SPOTS:
		var sid := str(spot["id"])
		var pos: Vector2 = spot["pos"]
		var node := Node2D.new()
		node.name = "Bush_" + sid
		node.position = pos
		ysort_world.add_child(node)

		var sp := Sprite2D.new()
		sp.texture = CHESTNUT_BUSH_TEX
		sp.scale = Vector2(0.75, 0.75)
		sp.offset = Vector2(0.0, -32.0)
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
		sh.radius = 58.0
		col.shape = sh
		area.add_child(col)
		add_child(area)


func _refresh_forage_visuals() -> void:
	for sid in _spot_sprites.keys():
		var sp := _spot_sprites[sid] as Sprite2D
		if sp:
			var picked := bool(GameSession.foraged_spots_today.get(sid, false))
			sp.modulate = Color(0.75, 0.72, 0.68, 0.45) if picked else Color.WHITE


func _setup_portal() -> void:
	var area := Area2D.new()
	area.name = "Portal_to_yard"
	area.position = Vector2(175.0, 855.0)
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
	edge.position = Vector2(135.0, 895.0)
	edge.collision_layer = 0
	edge.collision_mask = 4
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = Vector2(150.0, 56.0)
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
			AudioManager.play_sfx("till", -4.0)
			EventBus.toast_requested.emit("采到秋板栗 ×%d！" % int(res.get("added", 1)), Color(0.95, 0.88, 0.56, 1.0))
			_refresh_forage_visuals()
		elif not str(res.get("reason", "")).is_empty():
			EventBus.toast_requested.emit(str(res["reason"]), Color.WHITE)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
