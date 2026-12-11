extends SceneTree
## Windowed 1280x720 screenshot verification for the hand-drawn rural youth in HomeYard & TownMarket.

const OUT_DIR := "/Users/zhangcong/project/shuangqiao/output/builtin_codex_handdrawn_player/shots"

var _main: Node = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await physics_frame
		await process_frame


func _snap(filename: String) -> void:
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var img := get_root().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR.path_join(filename))
		print("SNAP: ", filename)


func _snap_walk(player: CharacterBody2D, cam: Camera2D, action_name: String, filename: String) -> void:
	if cam != null:
		cam.position_smoothing_enabled = false
	Input.action_press(action_name)
	for _i in range(10):
		await physics_frame
		await process_frame
	if cam != null:
		cam.reset_smoothing()
		cam.force_update_scroll()
	await _snap(filename)
	Input.action_release(action_name)
	await _wait_frames(3)
	if player != null and cam != null:
		cam.position_smoothing_enabled = true


func _run_captures() -> void:
	var gs: Node = get_root().get_node("GameSession")
	gs.call("start_story_new_game")
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	get_root().add_child(_main)
	await _wait_frames(4)

	var ui := _main.get_node_or_null("UILayer")
	if ui != null and ui.has_method("is_intro_open") and bool(ui.call("is_intro_open")):
		for _i in range(3):
			ui.call("_advance_intro_slide")
		await _wait_frames(3)

	# 1. HomeYard shots: Idle + 4-dir walk
	_main.call("load_map", "home_yard", "default")
	await _wait_frames(5)
	var yard: Node = _main.call("get_active_map")
	if yard != null:
		var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D
		var cam := yard.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D
		if player != null:
			player.global_position = Vector2(560.0, 580.0)
			player.call("set_handdrawn_skin", true)
			await _wait_frames(3)
			if cam != null:
				cam.position_smoothing_enabled = false
				await _wait_frames(2)
				cam.reset_smoothing()
				cam.force_update_scroll()
			await _snap("01_yard_idle_down.png")
			await _snap_walk(player, cam, "move_down", "02_yard_walk_down.png")
			await _snap_walk(player, cam, "move_right", "03_yard_walk_right.png")
			await _snap_walk(player, cam, "move_left", "04_yard_walk_left.png")
			await _snap_walk(player, cam, "move_up", "05_yard_walk_up.png")

	# 2. TownMarket shot: Walk right past Jiangnan shops/NPCs
	_main.call("load_map", "town_market", "default")
	await _wait_frames(5)
	var town: Node = _main.call("get_active_map")
	if town != null:
		var player := town.get_node_or_null("YSortWorld/Player") as CharacterBody2D
		var cam := town.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D
		if player != null:
			player.call("set_handdrawn_skin", true)
			await _wait_frames(3)
			await _snap_walk(player, cam, "move_right", "06_town_walk_right.png")

	for a in ["move_left", "move_right", "move_up", "move_down"]:
		if Input.is_action_pressed(a):
			Input.action_release(a)
	get_root().remove_child(_main)
	_main.queue_free()
	await _wait_frames(2)
	gs.call("new_game", false)
	quit(0)
