class_name CrowdManager
extends Node
## Spawns and maintains door-to-door town pedestrians emerging from homes/buildings,
## walking town roads via intersections/bridges, optionally shopping at the player's stall, and entering destinations.

signal npc_spawned(npc: Npc2D)
signal npc_despawned(npc: Npc2D)

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const Npc2DScript := preload("res://src/town_2d/npc_2d.gd")

const ARCHETYPES := {
	"grandma": {
		"frames": "res://assets/sprites_2d/npcs/grandma_sprite_frames.tres",
		"names": ["王大娘", "李阿婆", "张奶奶", "陈婶"],
		"speed": [54.0, 66.0],
		"prefs": ["apple", "cabbage", "pear", "potato"],
		"tolerance": 1.15,
		"haggle": 0.60,
		"shadow": Vector2(0.82, 0.65),
	},
	"student": {
		"frames": "res://assets/sprites_2d/npcs/student_sprite_frames.tres",
		"names": ["小芸", "阿明", "小红", "小军"],
		"speed": [74.0, 88.0],
		"prefs": ["apple", "banana", "grape", "pear"],
		"tolerance": 1.25,
		"haggle": 0.35,
		"shadow": Vector2(0.76, 0.62),
	},
	"worker": {
		"frames": "res://assets/sprites_2d/npcs/worker_sprite_frames.tres",
		"names": ["赵师傅", "周叔", "老吴", "刘工"],
		"speed": [66.0, 78.0],
		"prefs": ["cabbage", "apple", "pear", "banana"],
		"tolerance": 1.12,
		"haggle": 0.50,
		"shadow": Vector2(0.84, 0.68),
	},
	"youth": {
		"frames": "res://assets/sprites_2d/npcs/youth_sprite_frames.tres",
		"names": ["林姐", "小梅", "阿芳", "小燕"],
		"speed": [68.0, 82.0],
		"prefs": ["banana", "grape", "apple", "pear"],
		"tolerance": 1.22,
		"haggle": 0.42,
		"shadow": Vector2(0.78, 0.64),
	},
}

const ARCHETYPE_KEYS: Array[String] = ["grandma", "student", "worker", "youth"]

@export var target_crowd_size: int = 18
@export var max_crowd_size: int = 24

var _ysort_world: Node2D = null
var _player: Node2D = null
var _active_npcs: Array[Npc2D] = []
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
	_build_shadow_tex()
	_preload_frames()
	_warm_start_crowd()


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
	for k in ARCHETYPE_KEYS:
		var path := str(ARCHETYPES[k]["frames"])
		if ResourceLoader.exists(path):
			_frames_cache[k] = load(path) as SpriteFrames
	# Fallback to existing grandma/student if any new sheet is still missing
	if not _frames_cache.has("worker") and _frames_cache.has("grandma"):
		_frames_cache["worker"] = _frames_cache["grandma"]
	if not _frames_cache.has("youth") and _frames_cache.has("student"):
		_frames_cache["youth"] = _frames_cache["student"]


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


func _process(delta: float) -> void:
	if _ysort_world == null:
		return
	var active := get_active_npcs()
	if active.size() < target_crowd_size:
		_spawn_timer -= delta
		if _spawn_timer <= 0.0:
			_spawn_timer = _rng.randf_range(0.9, 1.8)
			spawn_pedestrian(false)


func spawn_pedestrian(start_midway: bool = false) -> Npc2D:
	if _ysort_world == null or get_active_npcs().size() >= max_crowd_size:
		return null

	var focus_pos := _player.global_position if _player else TownLayoutData.PLAYER_START_POS
	var trip := TownLayoutData.pick_random_trip(focus_pos, _rng, 1750.0)
	var waypoints: PackedVector2Array = trip.get("waypoints", PackedVector2Array())
	if waypoints.size() < 2:
		return null

	var arch_key: String = ARCHETYPE_KEYS[_rng.randi_range(0, ARCHETYPE_KEYS.size() - 1)]
	var orig_cat := str(trip.get("origin_category", ""))
	if orig_cat == "school" and _rng.randf() < 0.7:
		arch_key = "student"
	elif orig_cat == "factory" and _rng.randf() < 0.7:
		arch_key = "worker"

	var cfg: Dictionary = ARCHETYPES[arch_key]
	var sf: SpriteFrames = _frames_cache.get(arch_key, null)
	if sf == null:
		return null

	_counter += 1
	var npc := Npc2D.new()
	npc.name = "CrowdNPC_%s_%d" % [arch_key, _counter]
	npc.npc_id = arch_key if _counter <= 2 else "%s_%d" % [arch_key, _counter]
	npc.archetype = arch_key
	var names: Array = cfg["names"]
	npc.display_name = str(names[_rng.randi_range(0, names.size() - 1)])
	var sp_range: Array = cfg["speed"]
	npc.move_speed = _rng.randf_range(float(sp_range[0]), float(sp_range[1]))
	npc.preferred_items = PackedStringArray(cfg["prefs"])
	npc.price_tolerance = float(cfg["tolerance"])
	npc.haggle_chance = float(cfg["haggle"])
	npc.collision_layer = 2
	npc.collision_mask = 1

	var side_sign := -1.0 if (_counter % 2 == 0) else 1.0
	npc.stall_stop_offset = Vector2(side_sign * _rng.randf_range(108.0, 140.0), _rng.randf_range(12.0, 30.0))

	# Visual AnimatedSprite2D + shadow
	var shadow := Sprite2D.new()
	shadow.texture = _shadow_tex
	shadow.z_index = -1
	shadow.position = Vector2(0.0, -4.0)
	shadow.scale = cfg["shadow"]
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
