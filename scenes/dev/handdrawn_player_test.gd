extends Node
## Interactive playable dev test scene spawning the rural youth in HomeYard with hand-drawn skin enabled.

@onready var _main: Node = $Main


func _ready() -> void:
	GameSession.start_story_new_game()
	if _main and _main.has_method("load_map"):
		_main.call("load_map", "home_yard", "default")
	call_deferred("_enable_handdrawn_skin")


func _enable_handdrawn_skin() -> void:
	await get_tree().process_frame
	var ui := _main.get_node_or_null("UILayer")
	if ui and ui.has_method("is_intro_open") and bool(ui.call("is_intro_open")):
		var overlay := ui.get_node_or_null("IntroOverlay")
		if overlay:
			overlay.visible = false
	var active_map := _main.call("get_active_map") as Node if _main.has_method("get_active_map") else null
	if active_map == null:
		return
	var player := active_map.get_node_or_null("YSortWorld/Player")
	if player and player.has_method("set_handdrawn_skin"):
		player.call("set_handdrawn_skin", true)
