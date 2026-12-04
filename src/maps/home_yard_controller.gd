class_name HomeYardController
extends Node2D
## Controller for 2400x1500 strictly orthographic 家门前菜地 courtyard (modular tiled ground,
## Y-sorted cottage & rural props, dual 4x3 garden beds with layered soil/crop visuals + farming VFX).

const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")
const HomeYardGroundLayer := preload("res://src/maps/home_yard_ground_layer.gd")
const FarmVfxLayer := preload("res://src/maps/farm_vfx_layer.gd")
const PixelAtmosphereLayer := preload("res://src/maps/pixel_atmosphere_layer.gd")
const PLOT_INTERACT_REACH := 115.0
const PLOT_HOVER_HALF := Vector2(50.0, 48.0)

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _weather_layer: RainWeatherLayer = null
var _vfx_layer: FarmVfxLayer = null
var _atmo_layer: PixelAtmosphereLayer = null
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
var _sway_time: float = 0.0
var _soil_textures: Dictionary = {}
var _stage_crop_textures: Dictionary = {}
var _mature_textures: Dictionary = {}


func _ready() -> void:
	_preload_farm_textures()
	_setup_ground()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_props_and_fences()
	_setup_farm_plots()
	_setup_vfx_and_weather()
	_setup_portals()
	_connect_signals()
	AudioManager.play_bgm("home_yard", 0.5)
	EventBus.district_changed.emit("家门前菜地")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_refresh_farm_visuals()
	_sync_lighting()


func _setup_ground() -> void:
	var old_g := get_node_or_null("HomeYardGroundLayer")
	if old_g != null:
		old_g.queue_free()
	var g := HomeYardGroundLayer.new()
	g.name = "HomeYardGroundLayer"
	add_child(g)
	move_child(g, 1)


func _preload_farm_textures() -> void:
	for k in ["tilled", "seeded_wet", "seeds", "sprout", "growing", "mature_veg"]:
		var p := DataRegistry.get_stage_sprite(k)
		if not p.is_empty():
			var tex := DataRegistry.load_texture(p)
			if k == "tilled":
				_soil_textures["dry"] = tex
			elif k == "seeded_wet":
				_soil_textures["wet"] = tex
			else:
				_stage_crop_textures[k] = tex

	var crop_ids: Array[String] = []
	var all_crops: Variant = DataRegistry.get("_crops")
	if all_crops is Dictionary:
		for raw_id in (all_crops as Dictionary).keys():
			crop_ids.append(str(raw_id))
	if crop_ids.is_empty():
		crop_ids = ["apple", "pear", "banana", "grape", "cabbage", "tomato", "cucumber", "potato"]
	for crop_id in crop_ids:
		var cinfo := DataRegistry.get_crop(crop_id)
		var mpath := str(cinfo.get("mature_sprite", ""))
		if not mpath.is_empty():
			_mature_textures[crop_id] = DataRegistry.load_texture(mpath)


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.farm_changed.connect(_refresh_farm_visuals)
	EventBus.farm_action_performed.connect(_on_farm_action_performed)
	EventBus.weather_changed.connect(_on_weather_changed)


func _on_ui_state_changed(_active_panel: String, _dialogue_open: bool, blocks_movement: bool) -> void:
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if blocks_movement:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)
		if _vfx_layer:
			_vfx_layer.set_highlight_target(false, Vector2.ZERO)


func _setup_camera_and_spawn() -> void:
	if camera:
		camera.zoom = HomeYardLayoutData.CAMERA_ZOOM
		camera.offset = Vector2(0.0, -20.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(HomeYardLayoutData.MAP_SIZE.x)
		camera.limit_bottom = int(HomeYardLayoutData.MAP_SIZE.y)
		camera.make_current()
	if player:
		var sp_key := GameSession.current_spawn_id
		player.global_position = HomeYardLayoutData.SPAWNS.get(sp_key, HomeYardLayoutData.SPAWNS["default"])
		player.reset_physics_interpolation()
		match sp_key:
			"from_mountain":
				player.facing_dir = "left"
			"from_town":
				player.facing_dir = "up"
			_:
				player.facing_dir = "down"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _make_shadow_tex() -> ImageTexture:
	var sh_small := Image.create(24, 12, false, Image.FORMAT_RGBA8)
	for y in range(12):
		for x in range(24):
			var nx := (float(x) - 11.5) / 10.5
			var ny := (float(y) - 5.5) / 5.0
			var d2 := nx * nx + ny * ny
			if d2 <= 0.58:
				sh_small.set_pixel(x, y, Color(0.14, 0.10, 0.07, 0.34))
			elif d2 <= 0.96:
				sh_small.set_pixel(x, y, Color(0.14, 0.10, 0.07, 0.18))
	sh_small.resize(48, 24, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(sh_small)


func _setup_walls() -> void:
	var wb := StaticBody2D.new()
	wb.name = "Walls"
	add_child(wb)
	var w := HomeYardLayoutData.MAP_SIZE.x
	var h := HomeYardLayoutData.MAP_SIZE.y
	var rects := [
		# Outer map bounds (leaving East mountain trail y=545..705 & South town road x=1120..1280)
		Rect2(0.0, 0.0, w, 40.0),
		Rect2(0.0, h - 20.0, 1120.0, 40.0),
		Rect2(1280.0, h - 20.0, w - 1280.0, 40.0),
		Rect2(-20.0, 0.0, 40.0, h),
		Rect2(w - 20.0, 0.0, 40.0, 545.0),
		Rect2(w - 20.0, 705.0, 40.0, h - 705.0),
		# Chen cottage walls leaving central front doorway gap x=1145..1255
		Rect2(885.0, 290.0, 260.0, 218.0),
		Rect2(1255.0, 290.0, 260.0, 218.0),
		Rect2(1145.0, 290.0, 110.0, 185.0),
		# Courtyard bamboo fence perimeter colliders
		Rect2(320.0, 456.0, 565.0, 28.0),
		Rect2(1515.0, 456.0, 565.0, 28.0),
		Rect2(320.0, 1290.0, 800.0, 28.0),
		Rect2(1280.0, 1290.0, 800.0, 28.0),
		Rect2(316.0, 465.0, 28.0, 845.0),
		Rect2(2056.0, 705.0, 28.0, 605.0),
	]
	for r in rects:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		wb.add_child(col)


func _setup_props_and_fences() -> void:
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
	for k in HomeYardLayoutData.TEX_PATHS.keys():
		var p := str(HomeYardLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(p):
			tex_cache[k] = load(p) as Texture2D

	for item in HomeYardLayoutData.STRUCTURES_AND_PROPS:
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

		if bool(item.get("shadow", true)):
			var s := Sprite2D.new()
			s.texture = shadow_tex
			s.z_index = -1
			s.position = Vector2(0.0, -4.0)
			s.scale = Vector2(clampf(tw / 52.0, 0.9, 3.6), clampf(tw / 130.0, 0.75, 1.5))
			node.add_child(s)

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

	# Bamboo perimeter fences (Y-sorted cleanly with player)
	var idx := 0
	for seg in HomeYardLayoutData.FENCE_SEGMENTS:
		var key := "fence_h" if str(seg["dir"]) == "h" else "fence_v"
		var tex := tex_cache.get(key, null) as Texture2D
		if tex == null:
			continue
		var fpos: Vector2 = seg["pos"]
		var tw := float(seg["target_w"])
		var sc := tw / maxf(1.0, float(tex.get_width()))
		var fn := Sprite2D.new()
		fn.name = "Fence_%s_%d" % [str(seg["dir"]), idx]
		fn.texture = tex
		fn.position = fpos
		fn.centered = true
		fn.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
		fn.scale = Vector2(sc, sc)
		props_root.add_child(fn)
		idx += 1


func _setup_farm_plots() -> void:
	var plots_root := Node2D.new()
	plots_root.name = "FarmPlots"
	plots_root.z_index = -4
	add_child(plots_root)

	var crops_root := Node2D.new()
	crops_root.name = "FarmCrops"
	crops_root.y_sort_enabled = true
	ysort_world.add_child(crops_root)

	for r in range(HomeYardLayoutData.GRID_ROWS):
		for c in range(HomeYardLayoutData.GRID_COLS):
			var cell := Vector2i(c, r)
			var pos := HomeYardLayoutData.get_cell_world_pos(cell)
			var holder := Node2D.new()
			holder.name = "Plot_%d_%d" % [c, r]
			holder.position = pos
			plots_root.add_child(holder)

			# Subtle untamed bed slot marker before tilling
			var marker := ColorRect.new()
			marker.name = "EmptySlot"
			marker.mouse_filter = Control.MOUSE_FILTER_IGNORE
			marker.offset_left = -38.0
			marker.offset_top = -34.0
			marker.offset_right = 38.0
			marker.offset_bottom = 34.0
			marker.color = Color(0.48, 0.34, 0.19, 0.24)
			holder.add_child(marker)

			# Layered Soil bed (always crisp top-down dry vs watered moist furrows at exact 1 art px = 2 world units)
			var soil_sp := Sprite2D.new()
			soil_sp.name = "SoilSprite"
			soil_sp.scale = Vector2(1.0, 1.0)
			holder.add_child(soil_sp)

			# Subtle golden fertilizer sparkle badge shown on fertilized plots
			var fert_badge := Node2D.new()
			fert_badge.name = "FertBadge"
			fert_badge.visible = false
			fert_badge.z_index = 2
			for fpt in [Vector2(-24.0, 18.0), Vector2(22.0, 16.0), Vector2(26.0, -12.0)]:
				var dot := Polygon2D.new()
				dot.polygon = PackedVector2Array([Vector2(0.0, -4.0), Vector2(4.0, 0.0), Vector2(0.0, 4.0), Vector2(-4.0, 0.0)])
				dot.position = fpt
				dot.color = Color(0.96, 0.82, 0.28, 0.94)
				fert_badge.add_child(dot)
			holder.add_child(fert_badge)

			# Separate Y-Sorted Crop plant node on top of soil bed
			var crop_holder := Node2D.new()
			crop_holder.name = "Crop_%d_%d" % [c, r]
			crop_holder.position = pos + Vector2(0.0, 14.0)
			crops_root.add_child(crop_holder)

			var crop_sp := Sprite2D.new()
			crop_sp.name = "CropSprite"
			crop_sp.centered = true
			crop_sp.offset = Vector2(0.0, -36.0)
			crop_sp.scale = Vector2(1.0, 1.0)
			crop_holder.add_child(crop_sp)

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
				"soil": soil_sp,
				"crop": crop_sp,
				"fert": fert_badge,
				"crop_base_scale": Vector2(1.0, 1.0),
			}


func _setup_vfx_and_weather() -> void:
	_atmo_layer = PixelAtmosphereLayer.new()
	_atmo_layer.name = "PixelAtmosphereLayer"
	_atmo_layer.z_index = 35
	add_child(_atmo_layer)
	_atmo_layer.setup("home_yard")

	_vfx_layer = FarmVfxLayer.new()
	_vfx_layer.name = "FarmVfxLayer"
	add_child(_vfx_layer)

	_weather_layer = RainWeatherLayer.new()
	_weather_layer.name = "RainWeatherLayer"
	_weather_layer.layer = 5
	add_child(_weather_layer)
	_on_weather_changed(GameSession.get_current_weather())


func _on_weather_changed(weather: String) -> void:
	var rainy := (weather == "rain")
	if _weather_layer:
		_weather_layer.set_rain(rainy)
	if _atmo_layer:
		_atmo_layer.set_weather_rainy(rainy)
	AudioManager.set_ambient("rain" if rainy else "")


func _refresh_farm_visuals() -> void:
	for cell in _plot_nodes.keys():
		var refs := _plot_nodes[cell] as Dictionary
		var marker := refs["empty"] as ColorRect
		var soil_sp := refs["soil"] as Sprite2D
		var crop_sp := refs["crop"] as Sprite2D
		var fert_badge := refs.get("fert", null) as Node2D
		var plot := GameSession.farm.get_plot(cell)
		var st := str(plot.get("state", FarmModel.STATE_EMPTY))
		var watered := bool(plot.get("watered", false))
		var fertilized := bool(plot.get("fertilized", false))
		var crop_id := str(plot.get("crop_id", ""))

		if st == FarmModel.STATE_EMPTY:
			marker.visible = true
			soil_sp.visible = false
			crop_sp.visible = false
			if fert_badge:
				fert_badge.visible = false
			continue

		marker.visible = false
		soil_sp.visible = true
		soil_sp.texture = _soil_textures.get("wet" if watered else "dry", null) as Texture2D
		if fert_badge:
			fert_badge.visible = fertilized and (st == FarmModel.STATE_SEEDED or st == FarmModel.STATE_GROWING or st == FarmModel.STATE_MATURE)

		crop_sp.visible = false
		if st == FarmModel.STATE_TILLED:
			continue

		crop_sp.visible = true
		var base_sc := Vector2(1.0, 1.0)
		var y_off := -26.0
		if st == FarmModel.STATE_SEEDED:
			crop_sp.texture = _stage_crop_textures.get("seeds", null) as Texture2D
			y_off = -16.0
		elif st == FarmModel.STATE_GROWING:
			var days_grown := int(plot.get("age_days", plot.get("days_grown", 0)))
			if days_grown >= 1 or watered:
				crop_sp.texture = _stage_crop_textures.get("growing", null) as Texture2D
				y_off = -34.0
			else:
				crop_sp.texture = _stage_crop_textures.get("sprout", null) as Texture2D
				y_off = -26.0
		elif st == FarmModel.STATE_MATURE:
			var mtex := _mature_textures.get(crop_id, _stage_crop_textures.get("mature_veg", null)) as Texture2D
			crop_sp.texture = mtex
			y_off = -40.0

		var tex := crop_sp.texture
		if tex != null:
			crop_sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.44 if st == FarmModel.STATE_MATURE else y_off)
		crop_sp.scale = base_sc
		refs["crop_base_scale"] = base_sc


func _on_farm_action_performed(cell: Vector2i, action: String, payload: Dictionary) -> void:
	if _vfx_layer == null:
		return
	var cell_pos := HomeYardLayoutData.get_cell_world_pos(cell)
	_vfx_layer.play_farm_action(action, cell_pos, player, payload)
	if _plot_nodes.has(cell):
		var refs := _plot_nodes[cell] as Dictionary
		var soil_sp := refs["soil"] as Sprite2D
		if soil_sp and soil_sp.visible:
			soil_sp.scale = Vector2(1.08, 0.88)
			var stw := soil_sp.create_tween()
			stw.tween_property(soil_sp, "scale", Vector2(1.0, 1.0), 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		var crop_sp := refs["crop"] as Sprite2D
		if crop_sp and crop_sp.visible:
			var target_sc: Vector2 = refs.get("crop_base_scale", Vector2(1.0, 1.0))
			crop_sp.scale = Vector2(target_sc.x * 1.12, target_sc.y * 0.78)
			var ctw := crop_sp.create_tween()
			ctw.tween_property(crop_sp, "scale", target_sc, 0.26).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _setup_portals() -> void:
	_add_portal("to_house", Vector2(1200.0, 520.0), 66.0, "[E] 进屋（老陈家）")
	_add_portal("to_mountain", Vector2(2290.0, 628.0), 74.0, "[E] 上后山秋林采山货")
	_add_portal("to_town", Vector2(1200.0, 1405.0), 74.0, "[E] 进双桥镇老街")

	_add_edge_trigger("Edge_to_house", Vector2(1200.0, 496.0), Vector2(96.0, 26.0), "house", "from_yard")
	_add_edge_trigger("Edge_to_mountain", Vector2(2378.0, 628.0), Vector2(44.0, 160.0), "mountain", "from_yard")
	_add_edge_trigger("Edge_to_town", Vector2(1200.0, 1478.0), Vector2(180.0, 44.0), "town_market", "from_home")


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

	# Gentle breeze sway for planted crops
	_sway_time += delta
	for cell in _plot_nodes.keys():
		var refs := _plot_nodes[cell] as Dictionary
		var crop_sp := refs["crop"] as Sprite2D
		if crop_sp and crop_sp.visible:
			var phase := float(cell.x) * 0.7 + float(cell.y) * 1.1
			crop_sp.rotation = sin(_sway_time * 2.1 + phase) * 0.028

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
		if _vfx_layer:
			_vfx_layer.set_highlight_target(false, Vector2.ZERO)
		return

	var hovered_cell := _find_hovered_cell(get_global_mouse_position())
	if hovered_cell.x >= 0:
		var hcpos := HomeYardLayoutData.get_cell_world_pos(hovered_cell)
		if player.global_position.distance_to(hcpos) <= PLOT_INTERACT_REACH:
			if _vfx_layer:
				_vfx_layer.set_highlight_target(true, hcpos, Vector2(92.0, 86.0))
			var hprompt := _get_cell_prompt(hovered_cell)
			var hspos := get_viewport().get_canvas_transform() * hcpos
			_emit_prompt_if_changed(not hprompt.is_empty(), hprompt, hspos)
			return

	var target: Node = player.call("get_nearest_interactable")
	if target != null and target.has_meta("interact_id"):
		var iid := str(target.get_meta("interact_id", ""))
		if iid == "farm_cell":
			var cell: Vector2i = target.get_meta("farm_cell", Vector2i.ZERO)
			var cpos := HomeYardLayoutData.get_cell_world_pos(cell)
			if _vfx_layer:
				_vfx_layer.set_highlight_target(true, cpos, Vector2(92.0, 86.0))
			var prompt := _get_cell_prompt(cell)
			var spos := get_viewport().get_canvas_transform() * cpos
			_emit_prompt_if_changed(not prompt.is_empty(), prompt, spos)
		else:
			if _vfx_layer:
				_vfx_layer.set_highlight_target(false, Vector2.ZERO)
			var prompt := str(target.get_meta("prompt_text", "[E] 交互"))
			var spos := get_viewport().get_canvas_transform() * (target as Node2D).global_position
			_emit_prompt_if_changed(not prompt.is_empty(), prompt, spos)
	else:
		if _vfx_layer:
			_vfx_layer.set_highlight_target(false, Vector2.ZERO)
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _sync_lighting() -> void:
	if canvas_modulate:
		canvas_modulate.color = GameSession.clock.get_ambient_color()


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked or player == null:
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_RIGHT:
			if try_use_active_hotbar_right_click(mb.position):
				var rvp := get_viewport()
				if rvp != null:
					rvp.set_input_as_handled()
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


func _screen_to_world(screen_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp != null and screen_pos != Vector2.ZERO:
		return vp.get_canvas_transform().affine_inverse() * screen_pos
	return get_global_mouse_position()


func _find_hovered_cell(mouse_world_pos: Vector2) -> Vector2i:
	var best := Vector2i(-1, -1)
	var best_d2 := INF
	for r in range(HomeYardLayoutData.GRID_ROWS):
		for c in range(HomeYardLayoutData.GRID_COLS):
			var cell := Vector2i(c, r)
			var cpos := HomeYardLayoutData.get_cell_world_pos(cell)
			if absf(mouse_world_pos.x - cpos.x) <= PLOT_HOVER_HALF.x and absf(mouse_world_pos.y - cpos.y) <= PLOT_HOVER_HALF.y:
				var d2 := mouse_world_pos.distance_squared_to(cpos)
				if d2 < best_d2:
					best_d2 = d2
					best = cell
	return best


func _resolve_right_click_farm_cell(mouse_world_pos: Vector2) -> Vector2i:
	var hovered := _find_hovered_cell(mouse_world_pos)
	if hovered.x >= 0:
		var hpos := HomeYardLayoutData.get_cell_world_pos(hovered)
		if player.global_position.distance_to(hpos) <= PLOT_INTERACT_REACH:
			return hovered
		return Vector2i(-1, -1)
	var nearest: Node = player.call("get_nearest_interactable")
	if nearest != null and str(nearest.get_meta("interact_id", "")) == "farm_cell":
		return nearest.get_meta("farm_cell", Vector2i(-1, -1))
	return Vector2i(-1, -1)


func try_use_active_hotbar_right_click(screen_pos: Vector2 = Vector2.ZERO) -> bool:
	if _ui_blocked or player == null:
		return false
	var slot_idx := GameSession.inventory.active_hotbar_index
	var item_id := GameSession.inventory.get_active_item_id()
	if item_id.is_empty():
		return false
	var info := DataRegistry.get_item(item_id)
	var cat := str(info.get("category", ""))
	var is_farm_item := (item_id in ["hoe", "watering_can", "sickle", "fertilizer"]) or (cat == "seed")
	if not is_farm_item:
		return false

	var mouse_world := _screen_to_world(screen_pos)
	var cell := _resolve_right_click_farm_cell(mouse_world)
	if cell.x < 0:
		return true

	var res := {}
	match item_id:
		"hoe":
			res = GameSession.till_plot(cell)
		"watering_can":
			res = GameSession.water_plot(cell)
		"sickle":
			res = GameSession.harvest_plot(cell)
		"fertilizer":
			res = GameSession.fertilize_plot(cell, slot_idx)
		_:
			if cat == "seed":
				res = GameSession.plant_seed_on_plot(cell, item_id, slot_idx)

	if bool(res.get("ok", false)):
		var action := str(res.get("action", ""))
		var sfx := "plant" if action == "plant" else ("harvest" if action == "harvest" else str(res.get("sfx", "")))
		if not sfx.is_empty():
			AudioManager.play_sfx(sfx, -4.0)
		var msg := str(res.get("msg", ""))
		if not msg.is_empty():
			EventBus.toast_requested.emit(msg, Color(0.84, 0.96, 0.78, 1.0))
		_refresh_farm_visuals()
	elif not str(res.get("reason", "")).is_empty():
		EventBus.toast_requested.emit(str(res["reason"]), Color.WHITE)
	return true


func _try_interact() -> void:
	if player == null:
		return
	var hovered_cell := _find_hovered_cell(get_global_mouse_position())
	if hovered_cell.x >= 0:
		var hcpos := HomeYardLayoutData.get_cell_world_pos(hovered_cell)
		if player.global_position.distance_to(hcpos) <= PLOT_INTERACT_REACH:
			_smart_interact_cell(hovered_cell)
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
			_smart_interact_cell(cell)


func _smart_interact_cell(cell: Vector2i) -> void:
	var res := GameSession.farm_smart_interact(cell)
	if bool(res.get("needs_seed_choice", false)):
		EventBus.modal_requested.emit("seed_picker:%d:%d" % [cell.x, cell.y])
		return
	if bool(res.get("ok", false)):
		var action := str(res.get("action", ""))
		var sfx := "plant" if action == "plant" else ("harvest" if action == "harvest" else str(res.get("sfx", "")))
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
