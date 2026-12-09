class_name GameMain
extends Node
## Formal game entry coordinator managing active map loading and persistent UI lifecycle.

const MAP_SCENES := {
	"town_market": "res://scenes/maps/town_market.tscn",
	"house": "res://scenes/maps/house.tscn",
	"home_yard": "res://scenes/maps/home_yard.tscn",
	"mountain": "res://scenes/maps/mountain.tscn",
	"brick_yard": "res://scenes/maps/brick_yard.tscn",
}

@onready var map_container: Node2D = $MapContainer
@onready var ui_layer: CanvasLayer = $UILayer

var _active_map: Node = null
var _curfew_handling_day: int = -1


func _ready() -> void:
	EventBus.scene_change_requested.connect(_on_scene_change_requested)
	EventBus.curfew_triggered.connect(_on_curfew_triggered)
	var initial_map := GameSession.current_map_id
	if not MAP_SCENES.has(initial_map):
		initial_map = "town_market"
	load_map(initial_map, GameSession.current_spawn_id)
	GameSession.emit_all_signals()


func load_map(map_id: String, spawn_id: String = "default") -> bool:
	var target_id := map_id if MAP_SCENES.has(map_id) else "town_market"
	var scene_path := str(MAP_SCENES[target_id])
	if not ResourceLoader.exists(scene_path):
		push_error("GameMain: missing map scene %s" % scene_path)
		return false

	if _active_map != null and is_instance_valid(_active_map):
		map_container.remove_child(_active_map)
		_active_map.queue_free()
		_active_map = null

	var packed := ResourceLoader.load(scene_path) as PackedScene
	if packed == null:
		return false
	_active_map = packed.instantiate()
	GameSession.current_map_id = target_id
	GameSession.current_spawn_id = spawn_id
	map_container.add_child(_active_map)
	if GameSession.intro_pending and target_id == "house":
		GameSession.intro_pending = false
		call_deferred("_emit_intro_overlay")
	return true


func _emit_intro_overlay() -> void:
	var slides_raw: Variant = DataRegistry.get_day_scripts().get("intro_slides", [])
	if slides_raw is Array and not (slides_raw as Array).is_empty():
		EventBus.intro_requested.emit(slides_raw as Array)


func get_active_map() -> Node:
	return _active_map


func get_player_world_pos() -> Vector2:
	if _active_map != null and is_instance_valid(_active_map):
		var p := _active_map.get_node_or_null("YSortWorld/Player") as Node2D
		if p != null:
			return p.global_position
	return Vector2.ZERO


func _on_scene_change_requested(map_id: String, spawn_id: String) -> void:
	load_map(map_id, spawn_id)


func _on_curfew_triggered(forced_outside: bool) -> void:
	if _curfew_handling_day == GameSession.clock.day:
		return
	_curfew_handling_day = GameSession.clock.day
	if forced_outside:
		if _active_map != null and is_instance_valid(_active_map) and _active_map.has_method("pack_up_and_clear_blanket"):
			_active_map.call("pack_up_and_clear_blanket")
		elif GameSession.stall.is_open:
			GameSession.pack_up_stall()
		EventBus.modal_requested.emit("")
		EventBus.toast_requested.emit("夜深十点，镇上打烊熄灯，你收拾东西赶回老屋歇息……", Color(1.0, 0.88, 0.62, 1.0))
		load_map("house", "bed")
	AudioManager.play_sfx("abacus", -3.0)
	GameSession.sleep_and_advance_day(forced_outside)
