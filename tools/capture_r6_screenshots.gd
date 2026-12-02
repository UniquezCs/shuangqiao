extends SceneTree
## Windowed 1280x720 screenshot capture driver for R6 visual verification (7 target PNGs).
## Usage:
##   Godot --windowed --resolution 1280x720 --path <project> -s res://tools/capture_r6_screenshots.gd -- --out-dir <abs_dir>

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
	return ProjectSettings.globalize_path("user://r6_screenshots")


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


func _snap(out_dir: String, filename: String, cam: Camera2D, cam_pos: Variant = null, cam_zoom: Variant = null) -> void:
	if cam != null:
		cam.make_current()
		if cam_pos != null:
			cam.global_position = cam_pos as Vector2
		if cam_zoom != null:
			cam.zoom = cam_zoom as Vector2
		cam.reset_physics_interpolation()
		cam.force_update_scroll()
	await physics_frame
	await process_frame
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
	var tex := root.get_texture()
	if tex == null:
		print("R6_ERROR: viewport texture is null (must run with --windowed)")
		return
	var img := tex.get_image()
	if img == null:
		print("R6_ERROR: viewport image is null")
		return
	var save_path := out_dir.path_join(filename)
	var err := img.save_png(save_path)
	print("R6_CAPTURED: %s (%dx%d, err=%d)" % [save_path, img.get_width(), img.get_height(), err])


func _run(out_dir: String) -> void:
	var mk_err := DirAccess.make_dir_recursive_absolute(out_dir)
	if mk_err != OK:
		print("R6_ERROR: failed to create output dir %s (err=%d)" % [out_dir, mk_err])
		quit(1)
		return

	var gs := root.get_node_or_null("GameSession")
	var eb := root.get_node_or_null("EventBus")
	if gs == null or eb == null:
		print("R6_ERROR: missing GameSession or EventBus autoload")
		quit(1)
		return

	gs.call("new_game", false)
	var main_packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if main_packed == null:
		print("R6_ERROR: failed to load res://scenes/main.tscn")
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
	var prompt_pill := ui_layer.get_node_or_null("InteractPrompt") as Control

	var shot_cam := Camera2D.new()
	shot_cam.name = "ShotCam"
	shot_cam.position_smoothing_enabled = false
	shot_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	market.add_child(shot_cam)

	# --------------------------------------------------------------------------
	# Shot 01: Halved FOV (player_cam zoom=1.44), clean minimal HUD & front props
	# --------------------------------------------------------------------------
	player.global_position = Vector2(3140.0, 2402.0)
	player.call("set_sitting", false, "down")
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await physics_frame
	await process_frame
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "01_main_halved_zoom_hud.png", player_cam)

	# --------------------------------------------------------------------------
	# Shot 02: Stall blanket + FusedTradeBubble + chasing Inspector + sprinting player
	# --------------------------------------------------------------------------
	var stall_pos := Vector2(3280.0, 2402.0)
	player.global_position = stall_pos + Vector2(96.0, 12.0)
	player.call("set_sitting", false, "right")
	var pspr := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	if pspr and pspr.sprite_frames and pspr.sprite_frames.has_animation("run_right"):
		pspr.play("run_right")
	market.call("confirm_blanket_placement_at", stall_pos)
	var inv: Object = gs.get("inventory") as Object
	var cab_s := _find_slot(inv, "cabbage")
	var app_s := _find_slot(inv, "apple")
	if cab_s >= 0:
		gs.call("place_inventory_item_on_stall_grid", cab_s, 0, 0, 2, 2, 10)
	if app_s >= 0:
		gs.call("place_inventory_item_on_stall_grid", app_s, 2, 0, 1, 1, 14)
	eb.emit_signal("modal_requested", "")
	await process_frame

	var npcs: Array = market.call("get_all_npcs")
	if not npcs.is_empty():
		var buyer := npcs[0] as Node2D
		buyer.global_position = stall_pos + Vector2(18.0, 38.0)
		buyer.call("force_start_offer_now", false, "apple")

	var insp := market.call("get_inspector") as Node2D
	if insp != null:
		insp.call("spawn_near_for_test", stall_pos + Vector2(-210.0, -6.0), Vector2.RIGHT)
		for _f in range(5):
			await physics_frame
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _snap(out_dir, "02_stall_fused_bubble_and_inspector.png", shot_cam, stall_pos + Vector2(-20.0, -24.0), Vector2(1.44, 1.44))

	# --------------------------------------------------------------------------
	# Shot 03: StallModal clean UI
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "stall")
	await _snap(out_dir, "03_stall_modal_clean_ui.png", shot_cam, stall_pos, Vector2(1.44, 1.44))

	# --------------------------------------------------------------------------
	# Shot 04: BackpackModal clean UI (no "包袱" red seal)
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "")
	market.call("pack_up_and_clear_blanket")
	gs.call("new_game", false)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _send_key(KEY_B)
	await _snap(out_dir, "04_backpack_clean_ui.png", player_cam)

	# --------------------------------------------------------------------------
	# Shot 05: Enlarged Row 1 compounds (Factory, TownGov, Primary School)
	# --------------------------------------------------------------------------
	eb.emit_signal("modal_requested", "")
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await process_frame
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "05_enlarged_compounds_factory_gov_school.png", shot_cam, Vector2(2520.0, 460.0), Vector2(0.32, 0.32))

	# --------------------------------------------------------------------------
	# Shot 06: Map west boundary clamped (no outer edge stone visible)
	# --------------------------------------------------------------------------
	player.global_position = Vector2(405.0, 2402.0)
	player.call("set_sitting", false, "left")
	await physics_frame
	await process_frame
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "06_map_edge_west_boundary.png", player_cam)

	# --------------------------------------------------------------------------
	# Shot 07: DevLayoutEditor drawer open (F12) + selected building highlight ring
	# --------------------------------------------------------------------------
	player.global_position = Vector2(3280.0, 2402.0)
	player.call("set_sitting", false, "down")
	await physics_frame
	var dev := market.call("get_dev_editor") as Node
	if dev != null:
		dev.call("toggle_debug_panel", 1)
		var b_coop := market.get_node_or_null("YSortWorld/Buildings/b_coop") as Node2D
		if b_coop != null:
			dev.set("selected_node", b_coop)
			var ring := dev.get("_highlight_ring") as Node2D
			if ring != null:
				ring.set("target_node", b_coop)
			dev.call("_refresh_stats")
	if prompt_pill != null:
		prompt_pill.visible = false
	await _snap(out_dir, "07_dev_layout_editor_open.png", player_cam)

	# Clean teardown with zero ObjectDB leaks
	shot_cam.queue_free()
	if player_cam != null:
		player_cam.make_current()
	main_node.queue_free()
	await process_frame
	quit(0)
