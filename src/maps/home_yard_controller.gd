class_name HomeYardController
extends Node2D
## Controller for 家门前菜地 courtyard (4x3 smart-[E] farming plots, RainWeatherLayer, exits to House / Mountain / Town).

const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")

const MAP_SIZE := Vector2(1440.0, 960.0)
const GRID_COLS: int = 4
const GRID_ROWS: int = 3
const PLOT_ORIGIN := Vector2(548.0, 445.0)
const PLOT_STEP := Vector2(106.0, 86.0)

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _weather_layer: RainWeatherLayer = null
var _plot_nodes: Dictionary = {}
var _ui_blocked: bool = false
var _portal_grace_timer: float = 0.45
var _transitioning: bool = false
var _warned_2130_day: int = -1
var _triggered_curfew_day: int = -1
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO
var _last_clock_min: int = -1
var _stage_textures: Dictionary = {}
var _item_textures: Dictionary = {}


func _ready() -> void:
	_preload_farm_textures()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_player_shadow()
	_setup_farm_plots()
	_setup_portals()
	_setup_weather_layer()
	_connect_signals()
	EventBus.district_changed.emit("家门前菜地")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_refresh_farm_visuals()
	_sync_lighting()


func _preload_farm_textures() -> void:
	for k in ["tilled", "seeded_dry", "seeded_wet", "growing_dry", "growing_wet", "mature_veg"]:
		var p := DataRegistry.get_stage_sprite(k)
		if not p.is_empty():
			_stage_textures[k] = DataRegistry.load_texture(p)
	for crop_id in ["apple", "pear", "banana", "grape", "cabbage", "tomato", "cucumber", "potato"]:
		var cinfo := DataRegistry.get_crop(crop_id)
		var hid := str(cinfo.get("harvest_item_id", crop_id))
		var iinfo := DataRegistry.get_item(hid)
		var ipath := str(iinfo.get("icon", ""))
		if not ipath.is_empty():
			_item_textures[crop_id] = DataRegistry.load_texture(ipath)


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.farm_changed.connect(_refresh_farm_visuals)
	EventBus.weather_changed.connect(_on_weather_changed)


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
		match GameSession.current_spawn_id:
			"from_mountain":
				player.global_position = Vector2(1280.0, 255.0)
				player.facing_dir = "left"
			"from_town":
				player.global_position = Vector2(960.0, 835.0)
				player.facing_dir = "up"
			_:
				player.global_position = Vector2(500.0, 372.0)
				player.facing_dir = "down"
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
		Rect2(0, 0, 455, 290),     # Back left cottage wall (gap x=455..535 for front door)
		Rect2(535, 0, 745, 225),    # Back middle wall (open upper-right x=1280..1440 for mountain path)
		Rect2(0, 935, 845, 45),     # Bottom left wall (gap x=845..1075 for town road)
		Rect2(1075, 935, 365, 45),  # Bottom right wall
		Rect2(0, 0, 145, 960),      # Left wall
		Rect2(1405, 305, 45, 655),  # Right wall below mountain path (open y=140..305)
		Rect2(1405, 0, 45, 140),    # Right wall above mountain path
		Rect2(150, 420, 200, 150),  # Well & water vat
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


func _setup_farm_plots() -> void:
	var plots_root := Node2D.new()
	plots_root.name = "FarmPlots"
	plots_root.z_index = -4
	add_child(plots_root)

	for r in range(GRID_ROWS):
		for c in range(GRID_COLS):
			var cell := Vector2i(c, r)
			var pos := PLOT_ORIGIN + Vector2(float(c) * PLOT_STEP.x, float(r) * PLOT_STEP.y)
			var holder := Node2D.new()
			holder.name = "Plot_%d_%d" % [c, r]
			holder.position = pos
			plots_root.add_child(holder)

			var marker := ColorRect.new()
			marker.name = "EmptySlot"
			marker.offset_left = -36.0
			marker.offset_top = -28.0
			marker.offset_right = 36.0
			marker.offset_bottom = 28.0
			marker.color = Color(0.55, 0.41, 0.25, 0.22)
			holder.add_child(marker)

			var soil_sp := Sprite2D.new()
			soil_sp.name = "StageSprite"
			soil_sp.scale = Vector2(0.68, 0.62)
			holder.add_child(soil_sp)

			var crop_badge := Sprite2D.new()
			crop_badge.name = "CropIcon"
			crop_badge.scale = Vector2(0.28, 0.28)
			crop_badge.position = Vector2(0.0, -8.0)
			crop_badge.z_index = 1
			holder.add_child(crop_badge)

			var area := Area2D.new()
			area.name = "Area_%d_%d" % [c, r]
			area.position = pos
			area.collision_layer = 1
			area.collision_mask = 0
			area.set_meta("interact_id", "farm_cell")
			area.set_meta("farm_cell", cell)
			var col := CollisionShape2D.new()
			var sh := CircleShape2D.new()
			sh.radius = 44.0
			col.shape = sh
			area.add_child(col)
			add_child(area)

			_plot_nodes[cell] = {
				"empty": marker,
				"stage": soil_sp,
				"icon": crop_badge,
			}


func _refresh_farm_visuals() -> void:
	for cell in _plot_nodes.keys():
		var refs := _plot_nodes[cell] as Dictionary
		var marker := refs["empty"] as ColorRect
		var soil_sp := refs["stage"] as Sprite2D
		var badge := refs["icon"] as Sprite2D
		var plot := GameSession.farm.get_plot(cell)
		var st := str(plot.get("state", FarmModel.STATE_EMPTY))
		var watered := bool(plot.get("watered", false))
		var crop_id := str(plot.get("crop_id", ""))

		badge.visible = false
		if st == FarmModel.STATE_EMPTY:
			marker.visible = true
			soil_sp.visible = false
		elif st == FarmModel.STATE_TILLED:
			marker.visible = false
			soil_sp.visible = true
			soil_sp.texture = _stage_textures.get("tilled", null) as Texture2D
		elif st == FarmModel.STATE_SEEDED:
			marker.visible = false
			soil_sp.visible = true
			soil_sp.texture = _stage_textures.get("seeded_wet" if watered else "seeded_dry", null) as Texture2D
		elif st == FarmModel.STATE_GROWING:
			marker.visible = false
			soil_sp.visible = true
			soil_sp.texture = _stage_textures.get("growing_wet" if watered else "growing_dry", null) as Texture2D
		elif st == FarmModel.STATE_MATURE:
			marker.visible = false
			soil_sp.visible = true
			soil_sp.texture = _stage_textures.get("mature_veg", null) as Texture2D
			var itex := _item_textures.get(crop_id, null) as Texture2D
			if itex != null:
				badge.texture = itex
				badge.visible = true


func _setup_portals() -> void:
	_add_portal("to_house", Vector2(495.0, 305.0), 62.0, "[E] 进屋（老陈家）")
	_add_portal("to_mountain", Vector2(1345.0, 215.0), 72.0, "[E] 上后山秋林采山货")
	_add_portal("to_town", Vector2(960.0, 885.0), 72.0, "[E] 进双桥镇老街")

	_add_edge_trigger("Edge_to_house", Vector2(495.0, 286.0), Vector2(82.0, 26.0), "house", "from_yard")
	_add_edge_trigger("Edge_to_mountain", Vector2(1388.0, 225.0), Vector2(32.0, 130.0), "mountain", "from_yard")
	_add_edge_trigger("Edge_to_town", Vector2(960.0, 922.0), Vector2(210.0, 28.0), "town_market", "from_home")


func _add_edge_trigger(node_name: String, pos: Vector2, sz: Vector2, target_map: String, spawn_id: String) -> void:
	var area := Area2D.new()
	area.name = node_name
	area.position = pos
	area.collision_layer = 0
	area.collision_mask = 4
	var col := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = sz
	col.shape = sh
	area.add_child(col)
	area.body_entered.connect(func(body: Node2D) -> void:
		if _transitioning or _ui_blocked or _portal_grace_timer > 0.0:
			return
		if body == player:
			_transitioning = true
			call_deferred("_emit_map_transition", target_map, spawn_id)
	)
	add_child(area)


func _emit_map_transition(target_map: String, spawn_id: String) -> void:
	EventBus.scene_change_requested.emit(target_map, spawn_id)


func _add_portal(iid: String, pos: Vector2, radius: float, prompt: String) -> void:
	var area := Area2D.new()
	area.name = "Portal_" + iid
	area.position = pos
	area.collision_layer = 1
	area.collision_mask = 0
	area.set_meta("interact_id", iid)
	area.set_meta("prompt_text", prompt)
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius
	col.shape = sh
	area.add_child(col)
	add_child(area)


func _get_cell_prompt(cell: Vector2i) -> String:
	var plot := GameSession.farm.get_plot(cell)
	var st := str(plot.get("state", FarmModel.STATE_EMPTY))
	match st:
		FarmModel.STATE_EMPTY:
			return "[E] 翻土 (-6体力)"
		FarmModel.STATE_TILLED:
			return "[E] 播种"
		FarmModel.STATE_SEEDED, FarmModel.STATE_GROWING:
			if bool(plot.get("watered", false)):
				return "已浇水（明日成长）"
			return "[E] 浇水 (-4体力)"
		FarmModel.STATE_MATURE:
			var crop_id := str(plot.get("crop_id", ""))
			var cname := str(DataRegistry.get_crop(crop_id).get("harvest_item_id", crop_id))
			var iname := str(DataRegistry.get_item(cname).get("name", cname))
			return "[E] 采收%s (-3体力)" % iname
	return ""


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
			EventBus.toast_requested.emit("已近晚间九点半，十点前请记得回老屋歇息！", Color(1.0, 0.88, 0.62, 1.0))
		if reached_end and _triggered_curfew_day != GameSession.clock.day:
			_triggered_curfew_day = GameSession.clock.day
			EventBus.curfew_triggered.emit(true)

	if _ui_blocked or player == null:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target != null and target.has_meta("interact_id"):
		var iid := str(target.get_meta("interact_id", ""))
		var prompt := _get_cell_prompt(target.get_meta("farm_cell", Vector2i.ZERO)) if iid == "farm_cell" else str(target.get_meta("prompt_text", "[E] 交互"))
		var spos := get_viewport().get_canvas_transform() * (target as Node2D).global_position
		_emit_prompt_if_changed(not prompt.is_empty(), prompt, spos)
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
	match iid:
		"to_house":
			EventBus.scene_change_requested.emit("house", "from_yard")
		"to_mountain":
			EventBus.scene_change_requested.emit("mountain", "from_yard")
		"to_town":
			EventBus.scene_change_requested.emit("town_market", "from_home")
		"farm_cell":
			var cell: Vector2i = target.get_meta("farm_cell", Vector2i.ZERO)
			var res := GameSession.farm_smart_interact(cell)
			if bool(res.get("needs_seed_choice", false)):
				EventBus.modal_requested.emit("seed_picker:%d:%d" % [cell.x, cell.y])
				return
			if bool(res.get("ok", false)):
				var sfx := str(res.get("sfx", ""))
				if not sfx.is_empty():
					AudioManager.play_sfx(sfx, -4.0)
				if not str(res.get("msg", "")).is_empty():
					EventBus.toast_requested.emit(str(res["msg"]), Color(0.84, 0.96, 0.78, 1.0))
				_refresh_farm_visuals()
			elif not str(res.get("reason", "")).is_empty():
				EventBus.toast_requested.emit(str(res["reason"]), Color.WHITE)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
