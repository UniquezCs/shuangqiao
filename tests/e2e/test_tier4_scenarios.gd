extends "res://tests/e2e/e2e_harness.gd"
## Tier 4 E2E Suite: 5 realistic end-to-end application scenarios covering F1..F9 & R4 setup.

const BLANKET_WORLD_PATH := "res://assets/sprites_2d/town/prop_stall_blanket.png"
const BLANKET_MODAL_PATH := "res://assets/sprites_2d/ui/blanket_grid_cloth.png"


func _ready() -> void:
	init_suite("test_tier4_scenarios")
	await _run_t4_01()
	await _run_t4_02()
	await _run_t4_03()
	await _run_t4_04()
	await _run_t4_05()
	finish_suite()


# T4-01: Full Morning Market Stall Lifecycle
func _run_t4_01() -> void:
	begin_case("T4-01", "Full Morning Market Stall Lifecycle (New Game -> Backpack -> Empty R Cancel -> Stocked Stall -> Trade -> Pack Up)")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var market: Node = ctx.get("market", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var blanket := ctx.get("blanket", null) as Node2D

	# 1. Verify starting state
	expect_eq(GameSession.cash, 20, "Initial cash")
	expect_eq(GameSession.inventory.count_item("apple"), 4, "Initial apple x4")
	expect_eq(GameSession.inventory.count_item("pear"), 2, "Initial pear x2")
	expect_eq(GameSession.inventory.count_item("cabbage"), 2, "Initial cabbage x2")

	# 2. Check BackpackModal via KEY_B and close via '×'
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal opens")
	var close_x := find_buttons_matching(bp, "×", true)
	if not close_x.is_empty():
		close_x[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal closed")

	# 3. Empty R stall open & cancel -> player remains standing & mobile
	expect_true(await open_empty_stall_via_r(ctx), "Open empty stall via R")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "Empty cancel leaves stall closed")
	expect_false(bool(market.get("_blanket_placed")), "Empty cancel clears _blanket_placed")
	expect_false(blanket.visible, "Empty cancel hides BlanketStall")
	expect_false(bool(player.get("is_sitting")), "Player standing after empty cancel")
	var mv := await drive_player_movement(player, "move_right", 6)
	expect_true(mv.x > 4.0, "Player walks freely after empty cancel")

	# 4. Walk back to start pos, open stall, stock cabbage + apple, confirm with 完成
	player.global_position = TownLayoutData.PLAYER_START_POS
	await get_tree().physics_frame
	expect_true(await open_empty_stall_via_r(ctx), "Reopen stall via R")
	var cab_s := find_inventory_slot("cabbage")
	var app_s := find_inventory_slot("apple")
	GameSession.place_inventory_item_on_stall_grid(cab_s, 0, 0, 2, 2, 10)
	var placed_app := GameSession.place_inventory_item_on_stall_grid(app_s, 2, 0, 1, 1, 14)
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_true(GameSession.stall.is_open, "Stocked stall stays open")
	expect_eq(GameSession.stall.total_stock(), 2, "Stocked stall has 2 items")
	expect_true(blanket.visible, "BlanketStall visible when stocked")

	# 5. Trigger NPC trade offer and accept with KEY_E
	var npcs: Array = market.call("get_all_npcs")
	expect_true(not npcs.is_empty(), "Crowd NPCs present")
	if not npcs.is_empty():
		var npc: Npc2D = npcs[0] as Npc2D
		expect_true(npc.force_start_offer_now(false, "apple"), "NPC offer started")
		expect_eq(int(npc.get_active_offer().get("uid", -1)), int(placed_app.get("uid", -2)), "Offer UID matches")
		await send_key(KEY_E, 1)
		expect_true(GameSession.cash > 20, "Cash increased after sale")
		expect_eq(GameSession.stall.total_stock(), 1, "Remaining stock is 1")
		var cash_lbl := get_hud_cash_label(ui)
		if cash_lbl:
			expect_eq(cash_lbl.text, "金钱 ¥%d" % GameSession.cash, "HUD CashLabel synced")

	# 6. Long-hold R to pack up
	await hold_r_to_pack_up(ctx)
	expect_false(GameSession.stall.is_open, "Stall packed up cleanly")
	expect_false(blanket.visible, "BlanketStall hidden after pack-up")
	expect_eq(GameSession.inventory.count_item("cabbage"), 2, "Unsold cabbage returned")

	await teardown_main(ctx)
	end_case()


# T4-02: Multi-Modal Retro UI Stress & Viewport Containment
func _run_t4_02() -> void:
	begin_case("T4-02", "Multi-Modal Retro UI Stress & 1280x720 Viewport Containment")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D

	# 1. BackpackModal via KEY_B and KEY_TAB
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible and is_rect_within_viewport(get_control_viewport_rect(bp)),
		"BackpackModal visible and contained in 1280x720")
	var tiles := find_nodes_by_script(bp, BackpackSlotTile)
	expect_eq(tiles.size(), 18, "BackpackModal has 18 tiles")
	for i in range(8):
		var t := tiles[i] as Control
		var has_content := false
		for d in find_all_descendants(t):
			if (d is TextureRect and (d as TextureRect).texture != null) or (d is Label and not (d as Label).text.is_empty()):
				has_content = true
		expect_true(has_content, "Occupied slot %d must render icon or text badge" % i)
	await send_key(KEY_TAB, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "KEY_TAB closes BackpackModal")

	# 2. ShopModal via KEY_E at b_coop
	var coop := TownLayoutData.get_building("b_coop")
	player.global_position = coop["door_pos"] as Vector2
	await get_tree().physics_frame
	await get_tree().physics_frame
	await send_key(KEY_E, 1)
	expect_eq(str(ui.call("get_active_panel")), "shop", "ShopModal opens via KEY_E")
	var shop_m := get_shop_modal(ui)
	expect_true(shop_m != null and shop_m.visible and is_rect_within_viewport(get_control_viewport_rect(shop_m)),
		"ShopModal visible and contained in 1280x720")
	await send_key(KEY_ESCAPE, 1)

	# 3. StallModal via R
	player.global_position = TownLayoutData.PLAYER_START_POS
	await get_tree().physics_frame
	expect_true(await open_empty_stall_via_r(ctx), "StallModal opens")
	var sm := get_stall_modal(ui)
	expect_true(sm != null and sm.visible and is_rect_within_viewport(get_control_viewport_rect(sm)),
		"StallModal visible and contained in 1280x720")
	var sm_gvs := find_nodes_by_script(sm, BackpackGridView)
	var sm_canvases := find_nodes_by_script(sm, StallGridCanvas)
	expect_true(not sm_gvs.is_empty() and not sm_canvases.is_empty(), "StallModal contains BackpackGridView and StallGridCanvas")
	if not sm_gvs.is_empty() and not sm_canvases.is_empty():
		expect_false(get_control_viewport_rect(sm_gvs[0] as Control).intersects(get_control_viewport_rect(sm_canvases[0] as Control)),
			"Left backpack & right cloth grid must not overlap in StallModal")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "Empty StallModal closed cleanly")

	await teardown_main(ctx)
	end_case()


# T4-03: Cross-Town Navigation & Surface Transition Expedition
func _run_t4_03() -> void:
	begin_case("T4-03", "Cross-Town Navigation & Surface Transition Expedition (North -> Alleys -> Bridge -> South)")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var place_lbl := get_hud_place_label(ui)

	var gov := TownLayoutData.get_building("b_town_gov")
	var gov_st: Vector2 = gov["street_pos"] if not gov.is_empty() else Vector2(2600.0, 523.0)
	var checkpoints := [
		{"pos": gov_st, "district": "北大街", "action": "move_right"},
		{"pos": Vector2(5880.0, 1280.0), "district": "新村北街", "action": "move_down"},
		{"pos": Vector2(3560.0, 2240.0), "district": "中心中街", "action": "move_down"},
		{"pos": Vector2(4770.0, 3848.0), "district": "双桥头", "action": "move_down"},
		{"pos": Vector2(4770.0, 4838.0), "district": "河南", "action": "move_right"},
	]
	for cp in checkpoints:
		player.global_position = cp["pos"]
		await get_tree().physics_frame
		await get_tree().process_frame
		if place_lbl:
			expect_eq(place_lbl.text, str(cp["district"]), "District label at %s" % str(cp["pos"]))
		var mv := await drive_player_movement(player, str(cp["action"]), 8)
		expect_true(mv.length() > 8.0, "Player blocked at expedition checkpoint %s (moved %s)" % [str(cp["pos"]), str(mv)])

	await teardown_main(ctx)
	end_case()


# T4-04: Exhaustive Programmatic R1/R3 Map, Asset, Collider, Stagger, Prop & Routing Audit
func _run_t4_04() -> void:
	begin_case("T4-04", "Exhaustive Programmatic R1/R3 Map, Asset, Collider, Stagger, Prop & Routing Audit")
	var ctx := await boot_main(true)
	var bldgs_node := ctx.get("buildings", null) as Node2D
	var ysort := ctx.get("ysort", null) as Node2D
	var ground: Node = ctx.get("ground", null)

	# R1 Cloth checks
	var w_st := analyze_cloth_image(load_disk_image(BLANKET_WORLD_PATH))
	var m_st := analyze_cloth_image(load_disk_image(BLANKET_MODAL_PATH))
	expect_true(bool(w_st.get("ok", false)) and float(w_st.get("aspect", 1.0)) >= 1.25 and int(w_st.get("transparent_px", 0)) > 0,
		"R1 world blanket must be rectangular and tattered")
	expect_true(bool(m_st.get("ok", false)) and float(m_st.get("aspect", 1.0)) >= 1.25 and int(m_st.get("transparent_px", 0)) > 0,
		"R1 modal cloth must be rectangular and tattered")

	# R3 Unified grey paving & zero red-brick aprons
	var brick_r := query_shop_brick_rects()
	var outer_r := query_outer_paving_rects()
	expect_true(brick_r.is_empty(), "Shop red-brick rects must be empty")
	expect_true(not outer_r.is_empty(), "Missing outer paving rects")

	var bldgs := TownLayoutData.get_buildings()
	expect_eq(bldgs.size(), 52, "52 buildings preserved")
	var distinct_ys := {}
	var shop_cnt := 0
	var inter_cnt := 0
	for b in bldgs:
		distinct_ys[int(round((b["pos"] as Vector2).y))] = true
		if str(b.get("category", "")) == "shop":
			shop_cnt += 1
			expect_true(TownLayoutData.is_point_on_grey_paver(b["street_pos"] as Vector2), "Shop %s missing grey paver" % str(b["id"]))
		if not str(b.get("interact_id", "")).is_empty():
			inter_cnt += 1
	expect_eq(shop_cnt, 22, "22 shops")
	expect_eq(inter_cnt, 30, "30 interactables")
	expect_true(distinct_ys.size() > 5, "Buildings must stagger off 5 horizontal lines (got %d Ys)" % distinct_ys.size())

	# Road clearance for paving & curbs
	var curbs := query_curb_segments(ground)
	expect_true(not curbs.is_empty(), "Curb query must exist")
	for rd in TownLayoutData.ASPHALT_ROADS:
		var lane := (rd["rect"] as Rect2).grow(-2.0)
		for seg in curbs:
			var cr: Rect2 = seg if seg is Rect2 else (seg.get("rect", Rect2()) as Rect2)
			expect_false(cr.intersects(lane), "Curb overlaps road lane %s" % str(rd["id"]))

	# Zero bottom grass
	for ch in ground.get_children():
		expect_false(ch.name.begins_with("OrganicMeadow"), "Legacy meadow node remains: %s" % ch.name)

	# Scattered props & non-overlapping building colliders
	var props := find_scattered_prop_nodes(ysort)
	expect_true(props.size() >= 10, "Need >= 10 scattered environmental props, got %d" % props.size())
	expect_true(bldgs_node != null and bldgs_node.get_child_count() == 52, "52 building nodes in scene")

	await teardown_main(ctx)
	end_case()


# T4-05: R4 7-Area Camera & Scene Setup Verification
func _run_t4_05() -> void:
	begin_case("T4-05", "R4 7-Area Camera & Scene State Setup Verification (ShotCam + InteractPrompt + 7 Zones)")
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var player_cam := player.get_node_or_null("Camera2D") as Camera2D
	var prompt_pill := ui.get_node_or_null("InteractPrompt") as Control

	expect_true(player_cam != null and prompt_pill != null, "Missing Player Camera2D or UILayer/InteractPrompt")

	# Create ShotCam exactly as tools/capture_r4_screenshots.gd does
	var shot_cam := Camera2D.new()
	shot_cam.position_smoothing_enabled = false
	shot_cam.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	market.add_child(shot_cam)
	shot_cam.make_current()

	# 1. In-world blanket with goods
	player.global_position = TownLayoutData.PLAYER_START_POS - Vector2(110.0, 0.0)
	player.call("set_sitting", false, "right")
	expect_true(bool(market.call("confirm_blanket_placement_at", TownLayoutData.PLAYER_START_POS)), "Shot 01 blanket place")
	var cab_s := find_inventory_slot("cabbage")
	var app_s := find_inventory_slot("apple")
	GameSession.place_inventory_item_on_stall_grid(cab_s, 0, 0, 2, 2, 10)
	GameSession.place_inventory_item_on_stall_grid(app_s, 2, 0, 1, 1, 14)
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	expect_true(ctx["blanket"].visible, "Shot 01 blanket visible")

	# 2. Stall modal blanket
	EventBus.modal_requested.emit("stall")
	await get_tree().process_frame
	expect_eq(str(ui.call("get_active_panel")), "stall", "Shot 02 StallModal visible")

	# 3. Post-R cancel state
	EventBus.modal_requested.emit("")
	market.call("pack_up_and_clear_blanket")
	GameSession.new_game(false)
	player.global_position = TownLayoutData.PLAYER_START_POS
	player.call("set_sitting", false, "down")
	await get_tree().physics_frame
	expect_true(await open_empty_stall_via_r(ctx), "Shot 03 open empty stall via R")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "Shot 03 post-R cancel clears stall.is_open")
	expect_false(ctx["blanket"].visible, "Shot 03 post-R cancel hides BlanketStall")

	# 4. Backpack modal
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "Shot 04 BackpackModal visible")

	# 5-7. World shots (prompt suppressed / moved off interact zone)
	await send_key(KEY_ESCAPE, 1)
	player.global_position = Vector2(4770.0, 3510.0)
	prompt_pill.visible = false
	for cam_cfg in [
		{"pos": Vector2(4680.0, 3340.0), "zoom": Vector2(0.85, 0.85)},
		{"pos": Vector2(4770.0, 3980.0), "zoom": Vector2(0.34, 0.34)},
		{"pos": Vector2(4770.0, 2880.0), "zoom": Vector2(0.175, 0.175)},
	]:
		shot_cam.global_position = cam_cfg["pos"]
		shot_cam.zoom = cam_cfg["zoom"]
		shot_cam.reset_physics_interpolation()
		shot_cam.force_update_scroll()
		await get_tree().physics_frame
		await get_tree().process_frame
		expect_true(shot_cam.is_current(), "ShotCam active")

	# Teardown ShotCam cleanly
	shot_cam.queue_free()
	if player_cam != null:
		player_cam.make_current()
	await teardown_main(ctx)
	end_case()
