class_name GameMain
extends Node
## Formal game entry coordinator managing active map loading and persistent UI lifecycle.

const MAP_SCENES := {
	"town_market": "res://scenes/maps/town_market.tscn",
	"house": "res://scenes/maps/house.tscn",
	"home_yard": "res://scenes/maps/home_yard.tscn",
	"mountain": "res://scenes/maps/mountain.tscn",
}

@onready var map_container: Node2D = $MapContainer
@onready var ui_layer: CanvasLayer = $UILayer

var _active_map: Node = null


func _ready() -> void:
	EventBus.scene_change_requested.connect(_on_scene_change_requested)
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
	map_container.add_child(_active_map)
	GameSession.current_map_id = target_id
	GameSession.current_spawn_id = spawn_id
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


func _on_scene_change_requested(map_id: String, spawn_id: String) -> void:
	load_map(map_id, spawn_id)
