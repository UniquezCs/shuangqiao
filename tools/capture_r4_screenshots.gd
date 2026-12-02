extends SceneTree
## Windowed 1280x720 screenshot capture driver for R4 visual verification (7 target PNGs).
## Usage:
##   Godot --windowed --resolution 1280x720 --path <project> -s res://tools/capture_r4_screenshots.gd -- --out-dir <abs_dir>

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")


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
	return ProjectSettings.globalize_path("user://r4_screenshots")


func _find_slot(inv: Object, item_id: String) -> int:
	if inv == null:
		return -1
	var cap := int(inv.get("capacity"))
	for i in range(cap):
		var s: Dictionary = inv.call("get_slot", i)
		if str(s.get("item_id", "")) == item_id and int(s.get("qty", 0)) > 0:
			return i
	return -1


func _send_key(keycode: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	ev_down.echo = false
	Input.parse_input_event(ev_down)
	await process_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	ev_up.echo = false
	Input.parse_input_event(ev_up)
	await process_frame
	await process_frame


func _snap(out_dir: String, filename: String, shot_cam: Camera2D, cam_pos: Vector2, cam_zoom: Vector2) -> void:
	shot_cam.global_position = cam_pos
	shot_cam.zoom = cam_zoom
	shot_cam.reset_physics_interpolation()
	shot_cam.force_update_scroll()
	await physics_frame
	await process_frame
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var tex := root.get_texture()
	if tex == null:
		print("R4_ERROR: viewport texture is null (must run with --windowed)")
		return
	var img := tex.get_image()
	if img == null:
		print("R4_ERROR: viewport image is null")
		return
	var save_path := out_dir.path_join(filename)
	var err := img.save_png(save_path)
	print("R4_CAPTURED: %s (%dx%d, err=%d)" % [save_path, img.get_width(), img.get_height(), err])


func _run(out_dir: String) -> void:
	var mk_err := DirAccess.make_dir_recursive_absolute(out_dir)
	if mk_err != OK:
		print("R4_ERROR: failed to create output dir %s (err=%d)" % [out_dir, mk_err])
		quit(1)
		return

	var gs := root.get_node_or_null("GameSession")
	var eb := root.get_node_or_null("EventBus")
	if gs == null or eb == null:
		print("R4_ERROR: missing GameSession or EventBus autoload")
		quit(1)
		return

	gs.call("new_game", false)
	var main_packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		print("R4_ERROR: failed to load res://scenes/main.tscn")
		quit(1)
		return

	var main_node := main_packed.instantiate()
	root.add_child(main_node)
	await process_frame
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw

	var market := main_node.get_node_or_null("MapContainer/TownMarket")
	var ui_layer := main_node.get_node_or_null("UILayer")
	var player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	var player_cam := player.get_node_or_null("Camera2D") as Camera2D
	var blanket_stall := market.get_node_or_null("YSortWorld/BlanketStall") as Node2D
	var prompt_pill := ui_layer.get_node_or_null("InteractPrompt") as Control

	var shot_cam := Camera2D.new()
	shot_cam.name = "ShotCam"
	shot_cam.position_smoothing_enabled = false
	shot_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	market.add_child(shot_cam)
	shot_cam.make_current()

	# --------------------------------------------------------------------------
	# Shot 01: In-world blanket with placed produce
	# --------------------------------------------------------------------------
	var stall_pos := TownLayoutData.PLAYER_START_POS
	player.global_position = stall_pos + Vector2(-110.0, 0.0)
	player.call("set_sitting", false, "right")
	await physics_frame
	market.call("confirm_blanket_placement_at", stall_pos)
	var inv: Object = gs.get("inventory") as Object
	var cab_slot := _find_slot(inv, "cabbage")
	var app_slot := _find_slot(inv, "apple")
	if cab_slot >= 0:
		gs.call("place_inventory_item_on_stall_grid", cab_slot, 0, 0, 2, 2, 10)
	if app_slot >= 0:
		gs.call("place_inventory_item_on_stall_grid", app_slot, 2, 0, 1, 1, 14)
	eb.emit_signal("modal_requested", "")
	await _snap(out_dir, "01_in_world_blanket.png", shot_cam, stall_pos + Vector2(-25.0, -17.0), Vector2(1.45, 1.45))

	# --------------------------------------------------------------------------
	# Shot 02: Stall modal with tattered cloth & inventory grid
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "stall")
	await _snap(out_dir, "02_stall_modal_blanket.png", shot_cam, stall_pos + Vector2(0.0, -22.0), Vector2(0.85, 0.85))

	# --------------------------------------------------------------------------
	# Shot 03: Post-R cancel state (0 items placed -> Esc cancel -> standing/mobile)
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "")
	market.call("pack_up_and_clear_blanket")
	gs.call("new_game", false)
	player.global_position = stall_pos
	player.call("set_sitting", false, "down")
	await physics_frame
	await process_frame

	await _send_key(KEY_R)
	if bool(market.get("_placing_blanket")):
		market.call("confirm_blanket_placement_at", stall_pos)
		await process_frame
		await process_frame
	await _send_key(KEY_ESCAPE)
	var stall_obj: Object = gs.get("stall") as Object
	print("R4_SHOT_03_STATE: is_open=%s _blanket_placed=%s blanket_visible=%s is_sitting=%s movement_locked=%s" % [
		str(stall_obj.get("is_open") if stall_obj else "null"),
		str(market.get("_blanket_placed")),
		str(blanket_stall.visible if blanket_stall else false),
		str(player.get("is_sitting")),
		str(player.get("movement_locked")),
	])
	await _snap(out_dir, "03_post_r_cancel_state.png", shot_cam, stall_pos + Vector2(0.0, -12.0), Vector2(1.10, 1.10))

	# --------------------------------------------------------------------------
	# Shot 04: Retro backpack modal (initial 18 slots + ¥20 HUD)
	# --------------------------------------------------------------------------
	if bool(market.get("_blanket_placed")):
		market.call("pack_up_and_clear_blanket")
	gs.call("new_game", false)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _send_key(KEY_B)
	await _snap(out_dir, "04_backpack_modal.png", shot_cam, stall_pos + Vector2(0.0, -22.0), Vector2(0.85, 0.85))

	# --------------------------------------------------------------------------
	# Shots 05-07: World geometry shots (suppress InteractPrompt & toast & move player off shops)
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "")
	eb.emit_signal("toast_requested", "", Color.WHITE)
	player.global_position = Vector2(3530.0, 2555.0)
	player.call("set_sitting", false, "down")
	await physics_frame
	await process_frame
	if prompt_pill != null:
		prompt_pill.visible = false

	# Shot 05: Grey limestone paving, hand-drawn props, sitting player scale & center bridge approach
	player.global_position = Vector2(3390.0, 2402.0)
	player.call("set_sitting", true, "down")
	await physics_frame
	await process_frame
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "05_shop_red_brick_transitions.png", shot_cam, Vector2(3460.0, 2540.0), Vector2(0.76, 0.76))

	# Shot 06: Unified outer paving, clear roads & bottom map area without grass
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "06_outer_paving_roads_bottom.png", shot_cam, Vector2(3520.0, 3036.0), Vector2(0.34, 0.34))

	# Shot 07: Full town layout overview (7040x4096)
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "07_town_layout_overview.png", shot_cam, Vector2(3520.0, 2048.0), Vector2(0.175, 0.175))

	# Clean teardown with zero ObjectDB leaks
	shot_cam.queue_free()
	if player_cam != null:
		player_cam.make_current()
	main_node.queue_free()
	await process_frame
	await process_frame
	gs.call("new_game", false)
	quit(0)
