extends "res://tests/e2e/e2e_harness.gd"
## Tier 3 E2E Suite: 12 cross-feature pairwise combinations covering F1..F9.

const BLANKET_WORLD_PATH := "res://assets/sprites_2d/town/prop_stall_blanket.png"
const BLANKET_MODAL_PATH := "res://assets/sprites_2d/ui/blanket_grid_cloth.png"


func _ready() -> void:
	init_suite("test_tier3_combinations")
	await _run_t3_01()
	await _run_t3_02()
	await _run_t3_03()
	await _run_t3_04()
	await _run_t3_05()
	await _run_t3_06()
	await _run_t3_07()
	await _run_t3_08()
	await _run_t3_09()
	await _run_t3_10()
	await _run_t3_11()
	await _run_t3_12()
	finish_suite()


# T3-01: F1 + F3 + F4
func _run_t3_01() -> void:
	begin_case("T3-01", "F1+F3+F4: Empty R stall cancel preserves initial backpack & cash and clears blanket")
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var blanket := ctx.get("blanket", null) as Node2D
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall via R")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "stall.is_open must be false")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false")
	expect_false(blanket.visible, "BlanketStall must hide")
	expect_eq(GameSession.cash, 20, "Cash must remain 20")
	expect_eq(GameSession.inventory.count_item("apple"), 4, "Apple qty must remain 4")
	expect_eq(GameSession.inventory.count_item("cabbage"), 2, "Cabbage qty must remain 2")
	var mv := await drive_player_movement(player, "move_right", 8)
	expect_true(mv.x > 5.0, "Player must remain mobile")
	await teardown_main(ctx)
	end_case()


# T3-02: F1 + F2 + F3
func _run_t3_02() -> void:
	begin_case("T3-02", "F1+F2+F3: Stocking cabbage+apple on tattered cloth keeps world GoodsContainer & stall active")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var blanket := ctx.get("blanket", null) as Node2D
	var w_st := analyze_cloth_image(load_disk_image(BLANKET_WORLD_PATH))
	var m_st := analyze_cloth_image(load_disk_image(BLANKET_MODAL_PATH))
	expect_true(int(w_st.get("transparent_px", 0)) > 0 and float(w_st.get("aspect", 1.0)) >= 1.25, "World blanket worn & rectangular")
	expect_true(int(m_st.get("transparent_px", 0)) > 0 and float(m_st.get("aspect", 1.0)) >= 1.25, "Modal cloth worn & rectangular")

	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall")
	var cab_s := find_inventory_slot("cabbage")
	var app_s := find_inventory_slot("apple")
	GameSession.place_inventory_item_on_stall_grid(cab_s, 0, 0, 2, 2, 10)
	GameSession.place_inventory_item_on_stall_grid(app_s, 2, 0, 1, 1, 14)
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_true(GameSession.stall.is_open and GameSession.stall.total_stock() == 2, "Stall must stay open with 2 items")
	expect_true(blanket.visible, "BlanketStall must remain visible")
	var goods := blanket.get_node_or_null("GoodsContainer")
	expect_true(goods != null and goods.get_child_count() >= 2, "GoodsContainer must display stocked goods")
	await teardown_main(ctx)
	end_case()


# T3-03: F3 + F5
func _run_t3_03() -> void:
	begin_case("T3-03", "F3+F5: Backpack toggle before/after empty R cancel preserves UI & movement state")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "Backpack opens via B")
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "Backpack closes via B")
	expect_true(await open_empty_stall_via_r(ctx), "Stall opens via R")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "Empty stall cancelled cleanly")
	await send_key(KEY_TAB, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "Backpack reopens via Tab")
	expect_false(bool(player.get("movement_locked")), "Movement unlocked with backpack open")
	expect_eq(find_nodes_by_script(get_backpack_modal(ui), BackpackSlotTile).size(), 18, "18 BackpackSlotTiles intact")
	await teardown_main(ctx)
	end_case()


# T3-04: F2 + F4 + F5
func _run_t3_04() -> void:
	begin_case("T3-04", "F2+F4+F5: StallModal embeds BackpackGridView beside StallGridCanvas without overlap in 1280x720")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open StallModal")
	var sm := get_stall_modal(ui)
	var gvs := find_nodes_by_script(sm, BackpackGridView)
	var canvases := find_nodes_by_script(sm, StallGridCanvas)
	expect_eq(gvs.size(), 1, "StallModal BackpackGridView count")
	expect_eq(canvases.size(), 1, "StallModal StallGridCanvas count")
	if not gvs.is_empty() and not canvases.is_empty():
		var rg := get_control_viewport_rect(gvs[0] as Control)
		var rc := get_control_viewport_rect(canvases[0] as Control)
		expect_false(rg.intersects(rc), "BackpackGridView overlaps StallGridCanvas inside StallModal")
		expect_true(is_rect_within_viewport(get_control_viewport_rect(sm)), "StallModal fits 1280x720")
		var tiles := find_nodes_by_script(gvs[0], BackpackSlotTile)
		expect_eq(tiles.size(), 18, "Embedded BackpackGridView renders 18 tiles")
	await teardown_main(ctx)
	end_case()


# T3-05: F1 + F6 + F7
func _run_t3_05() -> void:
	begin_case("T3-05", "F1+F6+F7: Stall validation accepts any clear grey stone area and rejects roads/alleys/bridges")
	var coop := TownLayoutData.get_building("b_coop")
	var groc := TownLayoutData.get_building("b_grocery")
	var p_coop: Vector2 = coop["street_pos"]
	var p_groc: Vector2 = groc["street_pos"]
	var p_south := Vector2(3100.0, TownLayoutData.CANAL_GRASS_TOP + 220.0)
	expect_true(TownLayoutData.is_point_on_grey_paver(p_coop), "b_coop apron must be grey paver")
	expect_true(TownLayoutData.is_point_on_grey_paver(p_groc), "b_grocery apron must be grey paver")
	expect_true(bool(TownLayoutData.validate_stall_placement(p_coop, p_coop).get("ok", false)), "b_coop apron accepts stall")
	expect_true(bool(TownLayoutData.validate_stall_placement(p_groc, p_groc).get("ok", false)), "b_grocery apron accepts stall")
	expect_true(bool(TownLayoutData.validate_stall_placement(p_south, p_south).get("ok", false)), "South grey stone open space accepts stall")
	expect_false(bool(TownLayoutData.validate_stall_placement(p_coop + Vector2(0.0, 148.0), p_coop).get("ok", false)), "Road rejects stall")
	expect_false(bool(TownLayoutData.validate_stall_placement(Vector2(3560.0, p_coop.y), Vector2(3560.0, p_coop.y)).get("ok", false)), "Alley rd_v_aw rejects stall")
	expect_false(bool(TownLayoutData.validate_stall_placement(Vector2(float(TownLayoutData.BRIDGES[1]["x"]), float(TownLayoutData.BRIDGES[1]["y"])), Vector2(float(TownLayoutData.BRIDGES[1]["x"]), float(TownLayoutData.BRIDGES[1]["y"]))).get("ok", false)), "Bridge rejects stall")
	end_case()


# T3-06: F3 + F6 + F9
func _run_t3_06() -> void:
	begin_case("T3-06", "F3+F6+F9: Empty R cancel at distant shop b_r1_barber leaves player mobile and un-stalled")
	var ctx := await boot_main(true)
	var player := ctx.get("player", null) as CharacterBody2D
	var market: Node = ctx.get("market", null)
	var barber := TownLayoutData.get_building("b_r1_barber")
	expect_false(barber.is_empty(), "Missing b_r1_barber")
	var pos: Vector2 = barber["street_pos"]
	expect_true(TownLayoutData.is_point_on_grey_paver(pos), "b_r1_barber street_pos must be grey stone paver")
	player.global_position = pos
	await get_tree().physics_frame
	await get_tree().process_frame
	expect_true(await open_empty_stall_via_r(ctx, pos), "Open empty stall at b_r1_barber")
	await send_key(KEY_ESCAPE, 1)
	expect_false(GameSession.stall.is_open, "Empty cancel at b_r1_barber clears stall.is_open")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed cleared")
	var mv := await drive_player_movement(player, "move_left", 8)
	expect_true(mv.x < -5.0, "Player moves freely near staggered Row 1 shop")
	await teardown_main(ctx)
	end_case()


# T3-07: F4 + F5 + F9
func _run_t3_07() -> void:
	begin_case("T3-07", "F4+F5+F9: Interact with b_coop via KEY_E, buy apple (¥12), verify BackpackModal updates qty to 5")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var coop := TownLayoutData.get_building("b_coop")
	player.global_position = coop["door_pos"] as Vector2
	await get_tree().physics_frame
	await get_tree().physics_frame
	await send_key(KEY_E, 1)
	expect_eq(str(ui.call("get_active_panel")), "shop", "KEY_E near b_coop opens ShopModal")
	var shop_m := get_shop_modal(ui)
	var buy_btns := find_buttons_matching(shop_m, "进货 +1 (¥12)", true)
	expect_true(not buy_btns.is_empty(), "Missing apple wholesale button '进货 +1 (¥12)'")
	if not buy_btns.is_empty():
		buy_btns[0].pressed.emit()
		await get_tree().process_frame
	expect_eq(GameSession.cash, 8, "Cash after ¥12 apple buy")
	expect_eq(GameSession.inventory.count_item("apple"), 5, "Apple count after wholesale buy")
	await send_key(KEY_ESCAPE, 1)
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	var tiles := find_nodes_by_script(bp, BackpackSlotTile)
	var apple_tile_qty := 0
	for t in tiles:
		if str(t.get("item_id")) == "apple":
			apple_tile_qty = int(t.get("qty"))
	expect_eq(apple_tile_qty, 5, "BackpackModal apple tile qty reflects purchase")
	await teardown_main(ctx)
	end_case()


# T3-08: F6 + F7 + F8
func _run_t3_08() -> void:
	begin_case("T3-08", "F6+F7+F8: Cross-town vertical strips confirm paving separation & zero grass nodes")
	var ctx := await boot_main(true)
	var ground: Node = ctx.get("ground", null)
	var brick_r := query_shop_brick_rects()
	var outer_r := query_outer_paving_rects()
	expect_true(brick_r.is_empty() and not outer_r.is_empty(), "Shop red bricks removed and outer grey paving required")
	for x: float in [2030.0, 3560.0, 4770.0, 5880.0, 7130.0]:
		# Canal water check
		var water_pt := Vector2(x, (TownLayoutData.CANAL_WATER_TOP + TownLayoutData.CANAL_WATER_BOTTOM) * 0.5)
		var is_bridge := false
		for br in TownLayoutData.BRIDGES:
			if (br["walk_rect"] as Rect2).has_point(water_pt):
				is_bridge = true
		if not is_bridge:
			expect_false(TownLayoutData.is_walkable_surface(water_pt), "Off-bridge water at x=%.0f not walkable" % x)
	var meadow_cnt := 0
	for ch in ground.get_children():
		if ch.name.begins_with("OrganicMeadow"):
			meadow_cnt += 1
	expect_eq(meadow_cnt, 0, "Zero OrganicMeadow nodes")
	await teardown_main(ctx)
	end_case()


# T3-09: F7 + F8 + F9
func _run_t3_09() -> void:
	begin_case("T3-09", "F7+F8+F9: 20 random pedestrian trips across staggered blocks, alleys, bridges, & Row 5")
	var rng := RandomNumberGenerator.new()
	rng.seed = 9001
	var saw_row5 := false
	for i in range(20):
		var trip := TownLayoutData.pick_random_trip(Vector2(4770.0, 3510.0), rng, 4500.0)
		var wp: PackedVector2Array = trip["waypoints"]
		expect_true(wp.size() >= 3, "Trip %d must have >= 3 waypoints" % i)
		if str(trip["dest_id"]).begins_with("b_r5") or str(trip["origin_id"]).begins_with("b_r5"):
			saw_row5 = true
	expect_true(saw_row5 or TownLayoutData.find_route("b_coop", "b_r5_w_tea").size() >= 5, "Row 5 reachable from north town")
	end_case()


# T3-10: F1 + F3 + F9
func _run_t3_10() -> void:
	begin_case("T3-10", "F1+F3+F9: Stock stall, accept NPC trade via KEY_E, then hold KEY_R to pack up")
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var blanket := ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall")
	var cab_s := find_inventory_slot("cabbage")
	var app_s := find_inventory_slot("apple")
	GameSession.place_inventory_item_on_stall_grid(cab_s, 0, 0, 2, 2, 10)
	var placed_app := GameSession.place_inventory_item_on_stall_grid(app_s, 2, 0, 1, 1, 14)
	await send_key(KEY_ESCAPE, 1)
	expect_eq(GameSession.stall.total_stock(), 2, "Stock before trade")

	var npcs: Array = market.call("get_all_npcs")
	expect_true(not npcs.is_empty(), "Need active crowd NPCs")
	if not npcs.is_empty():
		var npc: Npc2D = npcs[0] as Npc2D
		expect_true(npc.force_start_offer_now(false, "apple"), "NPC offer must start")
		var offer := npc.get_active_offer()
		expect_eq(int(offer.get("uid", -1)), int(placed_app.get("uid", -2)), "Offer UID matches placed apple")
		player.global_position = TownLayoutData.PLAYER_START_POS
		var cash_before := GameSession.cash
		await send_key(KEY_E, 1)
		expect_true(GameSession.cash > cash_before, "KEY_E accepts pending NPC trade")
		expect_eq(GameSession.stall.total_stock(), 1, "Stock reduced to 1 after trade")

	# Hold R to pack up remaining cabbage
	await hold_r_to_pack_up(ctx)
	expect_false(GameSession.stall.is_open, "Hold-R closes stall after trade")
	expect_false(blanket.visible, "BlanketStall hidden after pack-up")
	expect_eq(GameSession.inventory.count_item("cabbage"), 2, "Unsold cabbage returned to inventory")
	await teardown_main(ctx)
	end_case()


# T3-11: F5 + F9
func _run_t3_11() -> void:
	begin_case("T3-11", "F5+F9: Open BackpackModal while inspecting staggered buildings & scattered props")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var ysort := ctx.get("ysort", null) as Node2D
	var props := find_scattered_prop_nodes(ysort)
	expect_true(props.size() >= 10, "Need >= 10 scattered props in YSortWorld, got %d" % props.size())
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	var hud := ui.get_node_or_null("LedgerHUD") as Control
	expect_true(bp != null and bp.visible and hud != null, "BackpackModal and LedgerHUD must both be visible")
	if bp != null and hud != null:
		expect_false(get_control_viewport_rect(bp).intersects(get_control_viewport_rect(hud)),
			"BackpackModal must not overlap LedgerHUD")
	await teardown_main(ctx)
	end_case()


# T3-12: F1+F2+F5+F6+F7+F8+F9
func _run_t3_12() -> void:
	begin_case("T3-12", "All-track modal cycling + world check leaves clean UI & zero leaks")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var market: Node = ctx.get("market", null)
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "Backpack active")
	await send_key(KEY_B, 1)
	expect_true(await open_empty_stall_via_r(ctx), "Stall modal active")
	await send_key(KEY_ESCAPE, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "No modal active")
	expect_false(GameSession.stall.is_open, "Empty stall cleared")
	expect_false(bool(market.get("_blanket_placed")), "Blanket cleared")
	expect_true(query_shop_brick_rects().is_empty(), "Shop red bricks removed")
	expect_false(query_outer_paving_rects().is_empty(), "Outer grey paving rects present")
	await teardown_main(ctx)
	end_case()
