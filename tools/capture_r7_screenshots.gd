extends SceneTree
## Windowed 1280x720 screenshot capture driver for R7 visual verification (4 target PNGs).
## Usage:
##   Godot --windowed --resolution 1280x720 --path <project> -s res://tools/capture_r7_screenshots.gd -- --out-dir <abs_dir>

func _initialize() -> void:
	var out_dir := _parse_out_dir()
	call_deferred("_run", out_dir)


func _parse_out_dir() -> String:
	var args := OS.get_cmdline_user_args()
	var i := 0
	while i < args.size():
		if args[i] == "--out-dir" and i + 1 < args.size():
			return args[i + 1]
		i += 1
	return ProjectSettings.globalize_path("user://r7_screenshots")


func _snap(out_dir: String, filename: String) -> void:
	await physics_frame
	await process_frame
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var tex := root.get_texture()
	if tex == null:
		print("R7_ERROR: viewport texture is null (must run with --windowed)")
		return
	var img := tex.get_image()
	if img == null:
		print("R7_ERROR: viewport image is null")
		return
	var save_path := out_dir.path_join(filename)
	var err := img.save_png(save_path)
	print("R7_CAPTURED: %s (%dx%d, err=%d)" % [save_path, img.get_width(), img.get_height(), err])


func _run(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	var gs := root.get_node_or_null("GameSession")
	var eb := root.get_node_or_null("EventBus")

	# 1. Home / Title Screen
	if gs:
		gs.call("new_game", false)
	var title_packed := ResourceLoader.load("res://scenes/title_screen.tscn") as PackedScene
	var title_node := title_packed.instantiate()
	root.add_child(title_node)
	await _snap(out_dir, "01_title_screen_home.png")
	root.remove_child(title_node)
	title_node.queue_free()
	await process_frame

	# 2 & 3. Dedicated Full-Map Debug Editor
	var ed_packed := ResourceLoader.load("res://scenes/dev/map_debug_editor.tscn") as PackedScene
	var ed := ed_packed.instantiate()
	root.add_child(ed)
	await _snap(out_dir, "02_debug_editor_full_map_props.png")

	ed.call("select_palette_tab", "buildings")
	var b_coop := ed.get_node_or_null("YSortWorld/Buildings/b_coop") as Node2D
	if b_coop != null:
		ed.set("selected_node", b_coop)
		var ov := ed.get("_selection_overlay") as Node2D
		if ov != null:
			ov.set("target_node", b_coop)
		ed.call("_refresh_stats")
	await _snap(out_dir, "03_debug_editor_buildings_selected.png")
	root.remove_child(ed)
	ed.queue_free()
	await process_frame

	# 4. Gameplay with redrawn style-matched runner & inspector (no vision cone) beside existing NPCs
	var main_packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	var main_node := main_packed.instantiate()
	root.add_child(main_node)
	await process_frame
	await physics_frame
	await process_frame

	var market := main_node.get_node_or_null("MapContainer/TownMarket")
	var ui_layer := main_node.get_node_or_null("UILayer")
	var player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	var prompt_pill := ui_layer.get_node_or_null("InteractPrompt") as Control
	var stall_pos := Vector2(3280.0, 2402.0)

	player.global_position = stall_pos + Vector2(68.0, 4.0)
	player.call("set_sitting", false, "right")
	var pspr := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if pspr and pspr.sprite_frames and pspr.sprite_frames.has_animation("run_right"):
		pspr.play("run_right")
		pspr.frame = 1

	var pcam := player.get_node_or_null("Camera2D") as Camera2D
	if pcam:
		pcam.position_smoothing_enabled = false
		pcam.global_position = stall_pos + Vector2(0.0, -18.0)
		pcam.reset_physics_interpolation()
		pcam.force_update_scroll()

	var npcs: Array = market.call("get_all_npcs")
	if npcs.size() >= 2:
		(npcs[0] as Node2D).global_position = stall_pos + Vector2(-145.0, 8.0)
		(npcs[1] as Node2D).global_position = stall_pos + Vector2(150.0, 12.0)

	var insp := market.call("get_inspector") as Node2D
	if insp != null:
		insp.call("spawn_near_for_test", stall_pos + Vector2(-60.0, 4.0), Vector2.RIGHT)
		var ispr := insp.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
		if ispr:
			ispr.play("walk_right")
			ispr.frame = 1

	if eb:
		eb.emit_signal("toast_requested", "", Color.WHITE)
	if prompt_pill:
		prompt_pill.visible = false
	await _snap(out_dir, "04_gameplay_redrawn_run_and_inspector.png")

	main_node.queue_free()
	await process_frame
	quit(0)
