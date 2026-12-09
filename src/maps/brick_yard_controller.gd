class_name BrickYardController
extends Node2D
## Controller for 1600x1040 双桥纺织厂扩建工地 (Foreman Zhao shift assignment + 6-beat brick QTE).

const BrickYardLayoutData := preload("res://src/maps/brick_yard_layout_data.gd")
const BrickYardGroundLayer := preload("res://src/maps/brick_yard_ground_layer.gd")
const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")

const FOREMAN_FRAMES := preload("res://assets/sprites_2d/npcs/foreman_sprite_frames.tres")
const FOREMAN_PORTRAIT := "res://assets/sprites_2d/portraits/portrait_foreman.png"

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _weather_layer: RainWeatherLayer = null
var _foreman_sprite: AnimatedSprite2D = null
var _ui_blocked: bool = false
var _portal_grace_timer: float = 0.45
var _transitioning: bool = false
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO
var _last_clock_min: int = -1
var _warned_2130_day: int = -1
var _triggered_curfew_day: int = -1


func _ready() -> void:
	_setup_ground()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_props_and_foreman()
	_setup_weather_and_portals()
	_connect_signals()
	AudioManager.play_bgm("brick_yard", 0.5)
	EventBus.district_changed.emit("纺织厂扩建工地")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_sync_lighting()


func _setup_ground() -> void:
	var old_g := get_node_or_null("BrickYardGroundLayer")
	if old_g != null:
		old_g.queue_free()
	var g := BrickYardGroundLayer.new()
	g.name = "BrickYardGroundLayer"
	add_child(g)
	move_child(g, 1)


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.brick_qte_finished.connect(_on_brick_qte_finished)


func _on_ui_state_changed(_active_panel: String, _dialogue_open: bool, blocks_movement: bool) -> void:
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if blocks_movement:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _on_brick_qte_finished(result: Dictionary) -> void:
	if bool(result.get("ok", false)):
		var pay := int(result.get("pay", 0))
		var sh := int(result.get("shifts_today", GameSession.brick_shifts_today))
		var mx := int(result.get("max_shifts", 4))
		EventBus.toast_requested.emit("工钱现结 +¥%d（今日第 %d/%d 班）" % [pay, sh, mx], Color(0.99, 0.90, 0.56, 1.0))
	_sync_lighting()


func _setup_camera_and_spawn() -> void:
	if camera:
		camera.zoom = BrickYardLayoutData.CAMERA_ZOOM
		camera.offset = Vector2(0.0, -20.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(BrickYardLayoutData.MAP_SIZE.x)
		camera.limit_bottom = int(BrickYardLayoutData.MAP_SIZE.y)
		camera.make_current()
	if player:
		var sp_key := GameSession.current_spawn_id
		player.global_position = BrickYardLayoutData.SPAWNS.get(sp_key, BrickYardLayoutData.SPAWNS["default"])
		player.reset_physics_interpolation()
		player.facing_dir = "up"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _make_shadow_tex() -> ImageTexture:
	var sh_img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(48):
			var nx := (float(x) - 23.5) / 22.0
			var ny := (float(y) - 11.5) / 10.5
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.34, 0.0, 0.34)
			sh_img.set_pixel(x, y, Color(0.14, 0.10, 0.06, a))
	return ImageTexture.create_from_image(sh_img)


func _setup_walls() -> void:
	var wb := StaticBody2D.new()
	wb.name = "Walls"
	add_child(wb)
	var w := BrickYardLayoutData.MAP_SIZE.x
	var h := BrickYardLayoutData.MAP_SIZE.y
	var rects := [
		Rect2(0.0, 0.0, w, 130.0),
		Rect2(0.0, h - 25.0, 680.0, 45.0),
		Rect2(920.0, h - 25.0, w - 920.0, 45.0),
		Rect2(-20.0, 0.0, 40.0, h),
		Rect2(w - 20.0, 0.0, 40.0, h),
	]
	for r in rects:
		var cs := CollisionShape2D.new()
		var rs := RectangleShape2D.new()
		rs.size = r.size
		cs.shape = rs
		cs.position = r.position + r.size * 0.5
		wb.add_child(cs)


func _setup_props_and_foreman() -> void:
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
	for k in BrickYardLayoutData.TEX_PATHS.keys():
		var p := str(BrickYardLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(p):
			tex_cache[k] = load(p) as Texture2D

	for item in BrickYardLayoutData.STRUCTURES_AND_PROPS:
		var tex := tex_cache.get(str(item["tex"]), null) as Texture2D
		if tex == null:
			continue
		var ipos: Vector2 = item["pos"]
		var tw := float(item.get("target_w", 140.0))
		var sc := tw / maxf(1.0, float(tex.get_width()))

		var node := Node2D.new()
		node.name = str(item["id"])
		node.position = ipos
		props_root.add_child(node)

		var sh_sp := Sprite2D.new()
		sh_sp.texture = shadow_tex
		sh_sp.z_index = -1
		sh_sp.position = Vector2(0.0, -4.0)
		sh_sp.scale = Vector2(clampf(tw / 52.0, 0.9, 3.6), clampf(tw / 120.0, 0.75, 1.45))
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

		if bool(item.get("work_spot", false)):
			var w_area := Area2D.new()
			w_area.name = "Work_" + str(item["id"])
			w_area.position = ipos + Vector2(0.0, 22.0)
			w_area.collision_layer = 1
			w_area.collision_mask = 0
			w_area.set_meta("interact_id", "brick_work")
			var w_col := CollisionShape2D.new()
			var w_sh := CircleShape2D.new()
			w_sh.radius = 66.0
			w_col.shape = w_sh
			w_area.add_child(w_col)
			add_child(w_area)

	for fseg in BrickYardLayoutData.FENCE_SEGMENTS:
		var ftex := tex_cache.get(str(fseg["tex"]), null) as Texture2D
		if ftex == null:
			continue
		var fpos: Vector2 = fseg["pos"]
		var fw := float(fseg["w"])
		var fsc := fw / maxf(1.0, float(ftex.get_width()))
		var fn := Node2D.new()
		fn.position = fpos
		props_root.add_child(fn)
		var fsp := Sprite2D.new()
		fsp.texture = ftex
		fsp.centered = true
		fsp.offset = Vector2(0.0, -float(ftex.get_height()) * 0.5)
		fsp.scale = Vector2(fsc, fsc)
		fn.add_child(fsp)
		var fcs := CollisionShape2D.new()
		var fr := RectangleShape2D.new()
		fr.size = fseg["col_size"]
		fcs.shape = fr
		fcs.position = fpos + Vector2(0.0, -8.0)
		col_body.add_child(fcs)

	# Foreman Zhao standing cleanly at site center
	var foreman_root := CharacterBody2D.new()
	foreman_root.name = "ForemanNPC"
	foreman_root.position = BrickYardLayoutData.FOREMAN_POS
	foreman_root.collision_layer = 8
	foreman_root.collision_mask = 0
	ysort_world.add_child(foreman_root)

	var f_sh := Sprite2D.new()
	f_sh.texture = shadow_tex
	f_sh.z_index = -1
	f_sh.position = Vector2(0.0, -4.0)
	f_sh.scale = Vector2(0.98, 0.76)
	foreman_root.add_child(f_sh)

	_foreman_sprite = AnimatedSprite2D.new()
	_foreman_sprite.sprite_frames = FOREMAN_FRAMES
	_foreman_sprite.animation = &"idle_down"
	_foreman_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_foreman_sprite.scale = Vector2(0.5, 0.5)
	_foreman_sprite.offset = Vector2(0.0, -120.0)
	foreman_root.add_child(_foreman_sprite)

	var f_col := CollisionShape2D.new()
	var f_c := CircleShape2D.new()
	f_c.radius = 16.0
	f_col.shape = f_c
	f_col.position = Vector2(0.0, -8.0)
	foreman_root.add_child(f_col)

	var foreman_area := Area2D.new()
	foreman_area.name = "Area_Foreman"
	foreman_area.position = BrickYardLayoutData.FOREMAN_POS
	foreman_area.collision_layer = 1
	foreman_area.collision_mask = 0
	foreman_area.set_meta("interact_id", "foreman")
	var fa_col := CollisionShape2D.new()
	var fa_sh := CircleShape2D.new()
	fa_sh.radius = 74.0
	fa_col.shape = fa_sh
	foreman_area.add_child(fa_col)
	add_child(foreman_area)


func _setup_weather_and_portals() -> void:
	_weather_layer = RainWeatherLayer.new()
	_weather_layer.name = "RainWeatherLayer"
	_weather_layer.layer = 5
	add_child(_weather_layer)
	_on_weather_changed(GameSession.get_current_weather())

	var area := Area2D.new()
	area.name = "Portal_to_town"
	area.position = BrickYardLayoutData.PORTAL_TO_TOWN_POS
	area.collision_layer = 1
	area.collision_mask = 0
	area.set_meta("interact_id", "to_town")
	area.set_meta("prompt_text", "[E] 出纺织厂大院回老街")
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 76.0
	col.shape = sh
	area.add_child(col)
	add_child(area)

	var edge := Area2D.new()
	edge.name = "Edge_to_town"
	edge.position = BrickYardLayoutData.EDGE_TO_TOWN_POS
	edge.collision_layer = 0
	edge.collision_mask = 4
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = BrickYardLayoutData.EDGE_TO_TOWN_SIZE
	ecol.shape = esh
	edge.add_child(ecol)
	edge.body_entered.connect(func(body: Node2D) -> void:
		if _transitioning or _ui_blocked or _portal_grace_timer > 0.0:
			return
		if body == player:
			_transitioning = true
			call_deferred("_emit_town_transition")
	)
	add_child(edge)


func _emit_town_transition() -> void:
	EventBus.scene_change_requested.emit("town_market", "from_brick_yard")


func _on_weather_changed(weather: String) -> void:
	if _weather_layer:
		_weather_layer.set_rain(weather == "rain")


func get_player_world_pos() -> Vector2:
	return player.global_position if player != null else Vector2.ZERO


func _sync_lighting() -> void:
	if canvas_modulate:
		canvas_modulate.color = GameSession.clock.get_ambient_color()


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
			EventBus.toast_requested.emit("工地天黑啦，十点前记得回老陈家休息！", Color(1.0, 0.88, 0.62, 1.0))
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
		if iid == "foreman" or iid == "brick_work":
			var chk := GameSession.can_do_brick_shift()
			var max_s := int(chk.get("max_shifts", 4))
			var done_s := int(chk.get("shifts", GameSession.brick_shifts_today))
			if bool(chk.get("ok", false)):
				prompt = "[E] 找赵工头接搬砖活 (第 %d/%d 班 · -18体力)" % [done_s + 1, max_s]
			else:
				prompt = "[E] 和赵工头打招呼" if iid == "foreman" else str(chk.get("reason", "工地已收工"))
		else:
			prompt = str(target.get_meta("prompt_text", "[E] 交互"))
		var spos := get_viewport().get_canvas_transform() * (target as Node2D).global_position
		_emit_prompt_if_changed(true, prompt, spos)
	else:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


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
	if iid == "to_town":
		EventBus.scene_change_requested.emit("town_market", "from_brick_yard")
	elif iid == "foreman" or iid == "brick_work":
		try_start_brick_shift()


func try_start_brick_shift() -> Dictionary:
	var chk := GameSession.can_do_brick_shift()
	if not bool(chk.get("ok", false)):
		var msg := str(chk.get("reason", "现在没法搬砖。"))
		AudioManager.play_sfx("ui_click", -6.0)
		EventBus.dialogue_requested.emit("赵工头 · 厂区工地", FOREMAN_PORTRAIT, msg)
		return chk
	var done_s := int(chk.get("shifts", GameSession.brick_shifts_today))
	var max_s := int(chk.get("max_shifts", 4))
	EventBus.brick_qte_requested.emit(done_s + 1, max_s)
	return {"ok": true, "shift": done_s + 1, "max_shifts": max_s}


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
