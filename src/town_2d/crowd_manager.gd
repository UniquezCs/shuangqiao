class_name CrowdManager
extends Node
## Spawns and maintains door-to-door town pedestrians emerging from homes/buildings,
## walking town roads via intersections/bridges, optionally shopping at the player's stall, and entering destinations.

signal npc_spawned(npc: Npc2D)
signal npc_despawned(npc: Npc2D)

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")

@export var target_crowd_size: int = 18
@export var max_crowd_size: int = 24

var _ysort_world: Node2D = null
var _player: Node2D = null
var _active_npcs: Array[Npc2D] = []
var _archetypes: Dictionary = {}
var _archetype_keys: Array[String] = []
var _archetype_list: Array[Dictionary] = []
var _frames_cache: Dictionary = {}
var _shadow_tex: Texture2D = null
var _spawn_timer: float = 0.8
var _rng := RandomNumberGenerator.new()
var _counter: int = 0
var _stall_active: bool = false
var _stall_pos: Vector2 = Vector2.ZERO


func setup(p_ysort: Node2D, p_player: Node2D) -> void:
	_rng.randomize()
	_ysort_world = p_ysort
	_player = p_player
	_load_archetypes()
	_build_shadow_tex()
	_preload_frames()
	_warm_start_crowd()


func _load_archetypes() -> void:
	_archetypes.clear()
	_archetype_keys.clear()
	_archetype_list = DataRegistry.get_customers()
	for cfg in _archetype_list:
		var cid := str(cfg.get("id", ""))
		if cid.is_empty():
			continue
		_archetypes[cid] = cfg
		_archetype_keys.append(cid)


func _build_shadow_tex() -> void:
	var img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(64):
			var nx := (float(x) - 31.5) / 30.0
			var ny := (float(y) - 15.5) / 14.0
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.42, 0.0, 0.42)
			img.set_pixel(x, y, Color(0.16, 0.12, 0.09, a))
	_shadow_tex = ImageTexture.create_from_image(img)


func _preload_frames() -> void:
	_frames_cache.clear()
	for k in _archetype_keys:
		var cfg := _archetypes[k] as Dictionary
		var sf := DataRegistry.load_sprite_frames(str(cfg.get("sprite_frames", "")))
		if sf != null:
			_frames_cache[k] = sf


func _warm_start_crowd() -> void:
	for i in range(14):
		var start_midway := (i % 2 == 1)
		spawn_pedestrian(start_midway)


func set_stall_active(active: bool, pos: Vector2) -> void:
	_stall_active = active
	_stall_pos = pos
	for npc in get_active_npcs():
		npc.set_stall_active(active, pos)


func get_active_npcs() -> Array[Npc2D]:
	var clean: Array[Npc2D] = []
	for npc in _active_npcs:
		if is_instance_valid(npc) and not npc.is_queued_for_deletion():
			clean.append(npc)
	_active_npcs = clean
	return clean


static func get_time_crowd_profile(minute_of_day: float) -> Dictionary:
	## Dynamic pedestrian volume and commuter-route mode across the day (busiest at school/factory commute, sparse after 20:30).
	if minute_of_day < 510.0:
		return {"mode": "morning_rush", "target_base": 22, "interval": 0.75}
	if minute_of_day < 690.0:
		return {"mode": "normal", "target_base": 15, "interval": 1.25}
	if minute_of_day < 810.0:
		return {"mode": "lunch_peak", "target_base": 20, "interval": 0.90}
	if minute_of_day < 960.0:
		return {"mode": "normal", "target_base": 17, "interval": 1.05}
	if minute_of_day < 1110.0:
		return {"mode": "afternoon_rush", "target_base": 25, "interval": 0.65}
	if minute_of_day < 1230.0:
		return {"mode": "evening_home", "target_base": 10, "interval": 1.65}
	return {"mode": "evening_home", "target_base": 5, "interval": 2.60}


func _process(delta: float) -> void:
	if _ysort_world == null:
		return
	var profile := get_time_crowd_profile(GameSession.clock.minute_of_day)
	var traffic_mult := GameSession.rumor.get_zone_traffic_multiplier(GameSession.clock.day, GameSession.current_zone_id)
	var desired_count := clampi(int(round(float(profile["target_base"]) * traffic_mult)), 4, 30)
	max_crowd_size = maxi(24, desired_count + 4)
	var active := get_active_npcs()
	if active.size() < desired_count:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			var interval := float(profile["interval"]) / maxf(0.6, traffic_mult)
			_spawn_timer = _rng.randf_range(interval, interval * 1.65)
			spawn_pedestrian(false)


func spawn_pedestrian(start_midway: bool = false) -> Npc2D:
	if _ysort_world == null or get_active_npcs().size() >= max_crowd_size or _archetype_list.is_empty():
		return null

	var focus_pos := _player.global_position if _player else TownLayoutData.PLAYER_START_POS
	var profile := get_time_crowd_profile(GameSession.clock.minute_of_day)
	var trip := TownLayoutData.pick_scheduled_trip(focus_pos, _rng, str(profile.get("mode", "normal")), 1850.0)
	var waypoints: PackedVector2Array = trip.get("waypoints", PackedVector2Array())
	if waypoints.size() < 2:
		return null

	var picked := GameSession.npc_flow.pick_customer_archetype(_archetype_list, _rng)
	var arch_key := str(picked.get("id", _archetype_keys[0]))
	var trip_pref := str(trip.get("preferred_archetype", ""))
	var orig_cat := str(trip.get("origin_category", ""))
	if not trip_pref.is_empty() and _archetypes.has(trip_pref) and _rng.randf() < 0.42:
		if trip_pref == "grandma":
			var market_goers := ["grandma", "elder_man", "auntie", "vendor_man"]
			var valid_goers: Array[String] = []
			for mg in market_goers:
				if _archetypes.has(mg):
					valid_goers.append(mg)
			if not valid_goers.is_empty():
				arch_key = valid_goers[_rng.randi_range(0, valid_goers.size() - 1)]
			else:
				arch_key = trip_pref
		else:
			arch_key = trip_pref
	elif orig_cat == "school" and _archetypes.has("student") and _rng.randf() < 0.45:
		arch_key = "student"
	elif orig_cat == "factory" and _archetypes.has("worker") and _rng.randf() < 0.45:
		arch_key = "worker"

	var cfg: Dictionary = _archetypes.get(arch_key, picked)
	var sf: SpriteFrames = _frames_cache.get(arch_key, null)
	if sf == null:
		return null

	_counter += 1
	var npc := Npc2D.new()
	npc.name = "CrowdNPC_%s_%d" % [arch_key, _counter]
	npc.npc_id = arch_key if _counter <= 2 else "%s_%d" % [arch_key, _counter]

	var names_raw: Variant = cfg.get("names", [])
	var chosen_name := str(cfg.get("display_name", "街坊"))
	if names_raw is Array and not (names_raw as Array).is_empty():
		var name_arr := names_raw as Array
		chosen_name = str(name_arr[_rng.randi_range(0, name_arr.size() - 1)])

	var speed_min := float(cfg.get("speed_min", 60.0))
	var speed_max := float(cfg.get("speed_max", 76.0))
	var chosen_speed := _rng.randf_range(speed_min, maxf(speed_min, speed_max))
	npc.configure_archetype(cfg, chosen_name, chosen_speed)
	npc.collision_layer = 2
	npc.collision_mask = 1

	var side_sign := -1.0 if (_counter % 2 == 0) else 1.0
	npc.stall_stop_offset = Vector2(side_sign * _rng.randf_range(108.0, 140.0), _rng.randf_range(12.0, 30.0))

	# Visual AnimatedSprite2D + shadow
	var shadow := Sprite2D.new()
	shadow.texture = _shadow_tex
	shadow.z_index = -1
	shadow.position = Vector2(0.0, -4.0)
	var sh_raw: Variant = cfg.get("shadow_scale", [0.80, 0.64])
	if sh_raw is Array and (sh_raw as Array).size() >= 2:
		shadow.scale = Vector2(float(sh_raw[0]), float(sh_raw[1]))
	else:
		shadow.scale = Vector2(0.80, 0.64)
	npc.add_child(shadow)

	var anim := AnimatedSprite2D.new()
	anim.name = "AnimatedSprite2D"
	anim.scale = Vector2(0.5, 0.5)
	anim.sprite_frames = sf
	anim.animation = &"idle_down"
	anim.offset = Vector2(0.0, -112.0)
	npc.add_child(anim)

	var col := CollisionShape2D.new()
	var csh := CircleShape2D.new()
	csh.radius = 15.0
	col.shape = csh
	col.position = Vector2(0.0, -8.0)
	npc.add_child(col)

	npc.trip_finished.connect(_on_npc_trip_finished)
	_ysort_world.add_child(npc)
	_active_npcs.append(npc)

	npc.set_player_ref(_player)
	npc.start_trip(waypoints, str(trip.get("origin_id", "")), str(trip.get("dest_id", "")), start_midway)
	npc.set_stall_active(_stall_active, _stall_pos)
	npc_spawned.emit(npc)
	return npc


func _on_npc_trip_finished(npc: Npc2D) -> void:
	_active_npcs.erase(npc)
	npc_despawned.emit(npc)
	if is_instance_valid(npc):
		npc.queue_free()
