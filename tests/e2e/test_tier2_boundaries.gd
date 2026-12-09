extends "res://tests/e2e/e2e_harness.gd"
## Tier 2 E2E Suite: 45 distinct boundary and negative cases (5 per F1..F9).

const BLANKET_WORLD_PATH := "res://assets/sprites_2d/town/prop_stall_blanket.png"
const BLANKET_MODAL_PATH := "res://assets/sprites_2d/ui/blanket_grid_cloth.png"
const TownLayoutStore := preload("res://src/town_2d/town_layout_store.gd")


func _ready() -> void:
	init_suite("test_tier2_boundaries")
	await _run_f1_boundaries()
	await _run_f2_boundaries()
	await _run_f3_boundaries()
	await _run_f4_boundaries()
	await _run_f5_boundaries()
	await _run_f6_boundaries()
	await _run_f7_boundaries()
	await _run_f8_boundaries()
	await _run_f9_boundaries()
	finish_suite()


# ==============================================================================
# F1 Boundaries (5 cases)
# ==============================================================================
func _run_f1_boundaries() -> void:
	# T2-F1-01
	begin_case("T2-F1-01", "Opaque tight bounding box of prop_stall_blanket.png is rectangular (non-square)")
	var img := load_disk_image(BLANKET_WORLD_PATH)
	var st := analyze_cloth_image(img)
	expect_true(bool(st.get("ok", false)), "Failed to load world blanket")
	if bool(st.get("ok", false)):
		expect_true(int(st["bbox_w"]) > int(st["bbox_h"]), "Tight opaque bbox must be rectangular (w > h)")
		expect_true(float(st["bbox_aspect"]) >= 1.25, "Tight opaque bbox aspect must be >= 1.25")
	end_case()

	# T2-F1-02
	begin_case("T2-F1-02", "In-world blanket corners are not all solid opaque (worn/tattered edge alpha)")
	var img2 := load_disk_image(BLANKET_WORLD_PATH)
	var st2 := analyze_cloth_image(img2)
	expect_true(bool(st2.get("ok", false)), "Failed to load world blanket")
	if bool(st2.get("ok", false)):
		var corners: Array = st2["corner_alphas"]
		var all_solid := true
		for ca in corners:
			if float(ca) < 0.95:
				all_solid = false
		expect_false(all_solid, "All 4 corners of prop_stall_blanket.png are solid opaque (missing frayed edges)")
	end_case()

	# T2-F1-03
	begin_case("T2-F1-03", "Invalid placement targets (road, canal, bridge, out-of-range) reject blanket")
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var blanket := ctx.get("blanket", null) as Node2D
	for bad_pos: Vector2 in [
		TownLayoutData.PLAYER_START_POS + Vector2(0.0, 150.0), # asphalt road
		Vector2(TownLayoutData.PLAYER_START_POS.x, (TownLayoutData.CANAL_WATER_TOP + TownLayoutData.CANAL_WATER_BOTTOM) * 0.5), # canal
		Vector2(float(TownLayoutData.BRIDGES[1]["x"]), float(TownLayoutData.BRIDGES[1]["y"])), # bridge
		Vector2(600.0, 492.0),   # far distance
	]:
		var res := bool(market.call("confirm_blanket_placement_at", bad_pos))
		expect_false(res, "Invalid location %s must reject stall placement" % str(bad_pos))
	expect_false(blanket.visible, "BlanketStall must stay hidden after invalid placement attempts")
	end_case()

	# T2-F1-04
	begin_case("T2-F1-04", "BlanketStall.refresh_grid_display([]) leaves 0 sprites in GoodsContainer")
	var blanket2 := ctx.get("blanket", null) as Node2D
	var empty_arr: Array[Dictionary] = []
	blanket2.call("refresh_grid_display", empty_arr, 6, 4)
	await get_tree().process_frame
	var goods := blanket2.get_node_or_null("GoodsContainer")
	expect_true(goods != null and goods.get_child_count() == 0, "Empty refresh must yield 0 GoodsContainer children")
	end_case()

	# T2-F1-05
	begin_case("T2-F1-05", "BlanketStall.refresh_grid_display ignores unknown item_id without crashing")
	var bad_arr: Array[Dictionary] = [{"uid": 999, "item_id": "nonexistent_item_xyz", "x": 0, "y": 0, "w": 1, "h": 1}]
	blanket2.call("refresh_grid_display", bad_arr, 6, 4)
	await get_tree().process_frame
	expect_eq(goods.get_child_count(), 0, "Unknown item_id must produce 0 sprites")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F2 Boundaries (5 cases)
# ==============================================================================
func _run_f2_boundaries() -> void:
	# T2-F2-01
	begin_case("T2-F2-01", "Modal cloth blanket_grid_cloth.png must NOT be an opaque solid rectangle (transparent_px > 0)")
	var img := load_disk_image(BLANKET_MODAL_PATH)
	var st := analyze_cloth_image(img)
	expect_true(bool(st.get("ok", false)), "Failed to load modal cloth")
	if bool(st.get("ok", false)):
		expect_true(int(st["transparent_px"]) > 0,
			"blanket_grid_cloth.png has 0 transparent pixels (still an un-frayed solid rectangle)")
	end_case()

	# T2-F2-02
	begin_case("T2-F2-02", "Modal cloth aspect ratio stays rectangular within 6x4 range [1.30, 1.75]")
	var st2 := analyze_cloth_image(load_disk_image(BLANKET_MODAL_PATH))
	expect_true(bool(st2.get("ok", false)), "Failed to load modal cloth")
	if bool(st2.get("ok", false)):
		var asp := float(st2["aspect"])
		expect_true(asp >= 1.30 and asp <= 1.75, "Modal cloth aspect %.2f out of [1.30, 1.75]" % asp)
	end_case()

	# T2-F2-03
	begin_case("T2-F2-03", "Modal cloth outer 4px perimeter exhibits worn/frayed alpha variation")
	var st3 := analyze_cloth_image(load_disk_image(BLANKET_MODAL_PATH))
	expect_true(bool(st3.get("ok", false)), "Failed to load modal cloth")
	if bool(st3.get("ok", false)):
		var corners: Array = st3["corner_alphas"]
		var all_solid := true
		for ca in corners:
			if float(ca) < 0.95:
				all_solid = false
		expect_false(all_solid, "All 4 corners of blanket_grid_cloth.png are solid opaque")
		expect_true(int(st3["edge_non_opaque_px"]) > 40,
			"Expected frayed border non-opaque px > 40, got %d" % int(st3["edge_non_opaque_px"]))
	end_case()

	# T2-F2-04
	begin_case("T2-F2-04", "Stall 6x4 grid accepts edge-aligned 2x2 cabbage at (4,2) and rejects out-of-bounds (5,3)")
	var ctx := await boot_main(true)
	await open_empty_stall_via_r(ctx)
	var cab_slot := find_inventory_slot("cabbage")
	expect_true(cab_slot >= 0, "Missing cabbage slot")
	var bad_place := GameSession.place_inventory_item_on_stall_grid(cab_slot, 5, 3, 2, 2, 10)
	expect_true(bad_place.is_empty(), "2x2 cabbage at (5,3) must be rejected out of bounds")
	var ok_place := GameSession.place_inventory_item_on_stall_grid(cab_slot, 4, 2, 2, 2, 10)
	expect_false(ok_place.is_empty(), "2x2 cabbage at (4,2) must fit 6x4 grid")
	end_case()

	# T2-F2-05
	begin_case("T2-F2-05", "Stall grid rejects non-produce tools and seeds")
	var hoe_slot := find_inventory_slot("hoe")
	var seed_slot := find_inventory_slot("apple_seed")
	expect_true(hoe_slot >= 0 and seed_slot >= 0, "Missing hoe/apple_seed")
	expect_true(GameSession.place_inventory_item_on_stall_grid(hoe_slot, 0, 0, 1, 1, 5).is_empty(), "Tool hoe must be rejected on stall")
	expect_true(GameSession.place_inventory_item_on_stall_grid(seed_slot, 0, 0, 1, 1, 5).is_empty(), "Seed apple_seed must be rejected on stall")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F3 Boundaries (5 cases)
# ==============================================================================
func _run_f3_boundaries() -> void:
	# T2-F3-01
	begin_case("T2-F3-01", "Press R into placement preview then Esc cancels cleanly without stalling")
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var blanket := ctx.get("blanket", null) as Node2D
	await send_key(KEY_R, 1)
	await send_key(KEY_ESCAPE, 1)
	expect_false(bool(market.get("_placing_blanket")), "_placing_blanket must be false after Esc")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false")
	expect_false(GameSession.stall.is_open, "stall.is_open must be false")
	expect_false(blanket.visible, "BlanketStall must remain hidden")
	var mv := await drive_player_movement(player, "move_down", 8)
	expect_true(mv.y > 5.0, "Player must remain mobile")
	await teardown_main(ctx)
	end_case()

	# T2-F3-02
	begin_case("T2-F3-02", "Open empty stall then press KEY_B (switch to backpack) clears empty stalling state")
	ctx = await boot_main(true)
	market = ctx.get("market", null)
	var ui: Node = ctx.get("ui", null)
	blanket = ctx.get("blanket", null) as Node2D
	player = ctx.get("player", null) as CharacterBody2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal")
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "KEY_B should switch to backpack")
	expect_false(GameSession.stall.is_open, "Switching out of 0-item stall must clear stall.is_open")
	expect_false(bool(market.get("_blanket_placed")), "Switching out of 0-item stall must clear _blanket_placed")
	expect_false(blanket.visible, "Switching out of 0-item stall must hide BlanketStall")
	expect_false(bool(player.get("is_sitting")), "Player must not sit after leaving empty stall")
	await teardown_main(ctx)
	end_case()

	# T2-F3-03
	begin_case("T2-F3-03", "Place item, return it to inventory (stock -> 0), then close -> clears stalling state")
	ctx = await boot_main(true)
	market = ctx.get("market", null)
	ui = ctx.get("ui", null)
	blanket = ctx.get("blanket", null) as Node2D
	player = ctx.get("player", null) as CharacterBody2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal")
	var app_slot := find_inventory_slot("apple")
	var placed := GameSession.place_inventory_item_on_stall_grid(app_slot, 0, 0, 1, 1, 14)
	expect_false(placed.is_empty(), "Failed to place apple")
	var uid := int(placed.get("uid", -1))
	expect_true(GameSession.return_stall_placement_to_inventory(uid), "Failed to return apple to inventory")
	expect_eq(GameSession.stall.total_stock(), 0, "Stock must be 0 after return")
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_false(GameSession.stall.is_open, "Returning all items then closing must clear stall.is_open")
	expect_false(bool(market.get("_blanket_placed")), "Returning all items then closing must clear _blanket_placed")
	expect_false(blanket.visible, "BlanketStall must hide when closing with 0 stock")
	await teardown_main(ctx)
	end_case()

	# T2-F3-04
	begin_case("T2-F3-04", "3 repeated open-empty/cancel cycles preserve inventory, cash, and mobility")
	ctx = await boot_main(true)
	market = ctx.get("market", null)
	ui = ctx.get("ui", null)
	player = ctx.get("player", null) as CharacterBody2D
	for cycle in range(3):
		expect_true(await open_empty_stall_via_r(ctx), "Cycle %d open failed" % cycle)
		if cycle == 0:
			await send_key(KEY_ESCAPE, 1)
		elif cycle == 1:
			await send_key(KEY_R, 1)
		else:
			await send_key(KEY_E, 1)
		expect_false(GameSession.stall.is_open, "Cycle %d stall.is_open must be false" % cycle)
		expect_false(bool(market.get("_blanket_placed")), "Cycle %d _blanket_placed must be false" % cycle)
	expect_eq(GameSession.cash, 20, "Cash unchanged after 3 cancel cycles")
	expect_eq(GameSession.inventory.count_item("apple"), 4, "Apple qty unchanged")
	var mv2 := await drive_player_movement(player, "move_left", 8)
	expect_true(mv2.x < -5.0, "Player remains mobile after 3 empty cancel cycles")
	await teardown_main(ctx)
	end_case()

	# T2-F3-05
	begin_case("T2-F3-05", "Stocked stall stays open on close, then long-hold R (>=0.65s) packs up and returns stock")
	ctx = await boot_main(true)
	market = ctx.get("market", null)
	ui = ctx.get("ui", null)
	blanket = ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall")
	var p_slot := find_inventory_slot("pear")
	GameSession.place_inventory_item_on_stall_grid(p_slot, 0, 0, 1, 1, 16)
	await send_key(KEY_ESCAPE, 1)
	expect_true(GameSession.stall.is_open, "Stocked stall must stay open after Esc")
	expect_eq(GameSession.inventory.count_item("pear"), 1, "1 pear on stall, 1 in bag")
	await hold_r_to_pack_up(ctx)
	expect_false(GameSession.stall.is_open, "Hold-R pack-up must close stall")
	expect_false(blanket.visible, "Hold-R pack-up must hide BlanketStall")
	expect_eq(GameSession.inventory.count_item("pear"), 2, "Hold-R pack-up must return pear to backpack")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F4 Boundaries (5 cases)
# ==============================================================================
func _run_f4_boundaries() -> void:
	# T2-F4-01
	begin_case("T2-F4-01", "new_game(false) resets mutated cash and inventory cleanly")
	GameSession.new_game(false)
	GameSession.add_cash(999)
	GameSession.inventory.remove_from_slot(5, 4)
	GameSession.new_game(false)
	expect_eq(GameSession.cash, 20, "Cash reset to 20")
	expect_eq(GameSession.inventory.count_item("apple"), 4, "Apple reset to 4")
	end_case()

	# T2-F4-02
	begin_case("T2-F4-02", "Slots 8..17 are strictly empty on new_game(false)")
	for i in range(8, GameSession.inventory.capacity):
		var s := GameSession.inventory.get_slot(i)
		expect_eq(str(s.get("item_id", "")), "", "Empty slot %d item_id" % i)
		expect_eq(int(s.get("qty", 0)), 0, "Empty slot %d qty" % i)
	end_case()

	# T2-F4-03
	begin_case("T2-F4-03", "Initial tools have max_stack == 1 and cannot be sold on stall")
	for tid in ["hoe", "watering_can", "sickle"]:
		var info := DataRegistry.get_item(tid)
		expect_eq(int(info.get("max_stack", 0)), 1, "Tool %s max_stack" % tid)
		expect_false(GameSession.is_item_sellable_on_stall(tid), "Tool %s not sellable" % tid)
	end_case()

	# T2-F4-04
	begin_case("T2-F4-04", "Initial seeds have qty == 4 and cannot be sold on stall")
	for sid in ["apple_seed", "cabbage_seed"]:
		expect_eq(GameSession.inventory.count_item(sid), 4, "Seed %s initial count" % sid)
		expect_false(GameSession.is_item_sellable_on_stall(sid), "Seed %s not sellable" % sid)
	end_case()

	# T2-F4-05
	begin_case("T2-F4-05", "Initial stall & economy defaults on new_game(false)")
	expect_false(GameSession.stall.is_open, "Initial stall.is_open false")
	expect_eq(GameSession.stall.total_stock(), 0, "Initial total_stock 0")
	expect_eq(GameSession.stall.grid_cols, 6, "Initial grid_cols 6")
	expect_eq(GameSession.stall.grid_rows, 4, "Initial grid_rows 4")
	expect_eq(GameSession.economy.daily_sales_revenue, 0, "Initial daily revenue 0")
	end_case()


# ==============================================================================
# F5 Boundaries (5 cases)
# ==============================================================================
func _run_f5_boundaries() -> void:
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	var tiles := find_nodes_by_script(bp, BackpackSlotTile)

	# T2-F5-01
	begin_case("T2-F5-01", "All 8 occupied slots (tools, seeds, produce) keep labels, badges, and icons within tile bounds")
	for idx in range(8):
		var tile := tiles[idx] as Control
		var tr := get_control_viewport_rect(tile)
		var has_lbl := false
		var has_tex := false
		for d in find_all_descendants(tile):
			if d is Label and not (d as Label).text.is_empty():
				has_lbl = true
				var lr := get_control_viewport_rect(d as Control)
				expect_true(tr.grow(2.0).encloses(lr), "Label %s overflows tile %d" % [(d as Label).text, idx])
			elif d is TextureRect and (d as TextureRect).texture != null:
				has_tex = true
				var ir := get_control_viewport_rect(d as Control)
				expect_true(tr.grow(2.0).encloses(ir), "Icon %s overflows tile %d" % [d.name, idx])
		expect_true(has_tex, "Occupied slot %d must render item icon texture" % idx)
		if idx >= 3:
			expect_true(has_lbl, "Stacked slot %d must display quantity label" % idx)
	end_case()

	# T2-F5-02
	begin_case("T2-F5-02", "Empty backpack tiles (8..17) have blank tooltip and zero badges")
	for idx in range(8, tiles.size()):
		var tile := tiles[idx] as Control
		expect_eq(str(tile.get("item_id")), "", "Empty tile %d item_id" % idx)
		expect_eq(int(tile.get("qty")), 0, "Empty tile %d qty" % idx)
		expect_eq((tile as Control).tooltip_text, "", "Empty tile %d tooltip" % idx)
	end_case()

	# T2-F5-03
	begin_case("T2-F5-03", "Dragging tool (hoe) and seed (apple_seed) produce valid drag previews")
	for spec in [[0, "hoe"], [3, "apple_seed"]]:
		var s_idx := int(spec[0])
		var expected_id := str(spec[1])
		var s_tile := tiles[s_idx] as Control
		expect_eq(str(s_tile.get("item_id")), expected_id, "Slot %d must be %s" % [s_idx, expected_id])
		expect_true(s_tile.has_method("build_drag_preview"), "BackpackSlotTile must expose build_drag_preview() for %s" % expected_id)
		if s_tile.has_method("build_drag_preview"):
			var preview: Control = s_tile.call("build_drag_preview") as Control
			expect_true(preview != null, "build_drag_preview() for %s must return non-null Control" % expected_id)
			if preview != null:
				var min_sz := preview.get_combined_minimum_size()
				expect_true(min_sz.x > 0.0 and min_sz.y > 0.0,
					"Drag preview for %s must have non-zero size, got %s" % [expected_id, str(min_sz)])
				var has_icon_or_label := false
				for d in find_all_descendants(preview):
					if (d is TextureRect and (d as TextureRect).texture != null) or (d is Label and not (d as Label).text.is_empty()):
						has_icon_or_label = true
				expect_true(has_icon_or_label, "Drag preview for %s must render icon or label" % expected_id)
				preview.free()
	end_case()

	# T2-F5-04
	begin_case("T2-F5-04", "Dragging an empty backpack slot returns null")
	var empty_tile := tiles[10] as Control
	var empty_drag: Variant = empty_tile.call("_get_drag_data", Vector2(10.0, 10.0))
	expect_true(empty_drag == null, "Empty slot _get_drag_data must return null")
	end_case()

	# T2-F5-05
	begin_case("T2-F5-05", "BackpackModal header seal, title, and '×' button do not overlap; KEY_TAB toggles cleanly")
	var seal_lbls := find_labels_matching(bp, "包袱", true)
	var title_lbls := find_labels_matching(bp, "随身竹筐", true)
	var close_btns := find_buttons_matching(bp, "×", true)
	expect_true(seal_lbls.is_empty(), "Conflicting red seal '包袱' must not appear")
	if not title_lbls.is_empty() and not close_btns.is_empty():
		var rt := get_control_viewport_rect(title_lbls[0])
		var rc := get_control_viewport_rect(close_btns[0])
		expect_false(rt.intersects(rc), "Title overlaps '×' button in BackpackModal")
	await send_key(KEY_TAB, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "KEY_TAB must close open BackpackModal")
	await send_key(KEY_TAB, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "KEY_TAB must reopen BackpackModal")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F6 Boundaries (5 cases)
# ==============================================================================
func _run_f6_boundaries() -> void:
	# T2-F6-01
	begin_case("T2-F6-01", "Red-brick shop rects are empty and grey outer paving covers valid WORLD_SIZE zones")
	var brick_rects := query_shop_brick_rects()
	expect_true(brick_rects.is_empty(), "Red bricks must be removed (get_shop_brick_rects() empty)")
	var outer_p := query_outer_paving_rects()
	expect_true(not outer_p.is_empty(), "Missing get_outer_paving_rects()")
	var world_r := Rect2(Vector2.ZERO, TownLayoutData.WORLD_SIZE)
	for r in outer_p:
		if r is Rect2:
			expect_true(world_r.encloses(r as Rect2), "Outer paving rect %s outside WORLD_SIZE" % str(r))
	end_case()

	# T2-F6-02
	begin_case("T2-F6-02", "Zero outer paving rects overlap ASPHALT_ROADS interiors")
	for r in outer_p:
		if r is Rect2:
			for rd in TownLayoutData.ASPHALT_ROADS:
				expect_false((r as Rect2).intersects((rd["rect"] as Rect2).grow(-2.0)),
					"Outer paving %s overlaps road %s" % [str(r), str(rd["id"])])
	end_case()

	# T2-F6-03
	begin_case("T2-F6-03", "Every shop doorway and street_pos lies on grey limestone paving")
	for b in TownLayoutData.get_buildings():
		if str(b.get("category", "")) == "shop":
			expect_true(TownLayoutData.is_point_on_grey_paver(b["street_pos"] as Vector2),
				"Shop %s street_pos missing grey paver" % str(b["id"]))
	end_case()

	# T2-F6-04
	begin_case("T2-F6-04", "Adjacent Row 4 shops share continuous grey-stone seam")
	var coop := TownLayoutData.get_building("b_coop")
	var barber := TownLayoutData.get_building("b_r4_b2_barber")
	if not coop.is_empty() and not barber.is_empty():
		var mid_x := ((coop["street_pos"] as Vector2).x + (barber["street_pos"] as Vector2).x) * 0.5
		var mid_y := (coop["street_pos"] as Vector2).y
		expect_true(TownLayoutData.is_point_on_grey_paver(Vector2(mid_x, mid_y)),
			"Seam between b_r4_b2_barber and b_coop must remain grey-paved at %s" % str(Vector2(mid_x, mid_y)))
	end_case()

	# T2-F6-05
	begin_case("T2-F6-05", "Narrow riverside promenade rejects 164x76 stall but remains walkable")
	var prom := Vector2(TownLayoutData.PLAYER_START_POS.x, TownLayoutData.CANAL_WALL_Y - 38.0)
	expect_true(TownLayoutData.is_walkable_surface(prom), "Riverside promenade must be walkable")
	var v_res := TownLayoutData.validate_stall_placement(prom, prom)
	expect_false(bool(v_res.get("ok", false)), "Narrow promenade must reject 164x76 stall")
	end_case()


# ==============================================================================
# F7 Boundaries (5 cases)
# ==============================================================================
func _run_f7_boundaries() -> void:
	# T2-F7-01
	begin_case("T2-F7-01", "Outer paving rects have positive area and stay within WORLD_SIZE")
	var outer_r := query_outer_paving_rects()
	expect_true(not outer_r.is_empty(), "Missing get_outer_paving_rects()")
	var world_r := Rect2(Vector2.ZERO, TownLayoutData.WORLD_SIZE)
	for r in outer_r:
		if r is Rect2:
			var rr := r as Rect2
			expect_true(rr.size.x > 0.0 and rr.size.y > 0.0, "Degenerate outer paving rect: %s" % str(rr))
			expect_true(world_r.encloses(rr), "Outer paving rect %s out of bounds" % str(rr))
	end_case()

	# T2-F7-02
	begin_case("T2-F7-02", "Outer paving never overlaps canal water band (y: 2848..3044)")
	var canal_band := Rect2(0.0, TownLayoutData.CANAL_WATER_TOP + 2.0, TownLayoutData.WORLD_SIZE.x, TownLayoutData.CANAL_WATER_BOTTOM - TownLayoutData.CANAL_WATER_TOP - 4.0)
	for r in outer_r:
		if r is Rect2:
			expect_false((r as Rect2).intersects(canal_band), "Outer paving %s overlaps canal water" % str(r))
	end_case()

	# T2-F7-03
	begin_case("T2-F7-03", "T-junction alley mouths rd_v_aw and rd_v_ae remain road-only and curb-free")
	var ctx := await boot_main(true)
	var ground: Node = ctx.get("ground", null)
	var curbs := query_curb_segments(ground)
	expect_true(not curbs.is_empty(), "Must expose get_curb_segments() to verify alley mouths")
	for pt: Vector2 in [Vector2(3560.0, 2680.0), Vector2(3560.0, 3435.0), Vector2(5880.0, 836.0), Vector2(5880.0, 1750.0)]:
		expect_true(TownLayoutData.is_point_on_asphalt_road(pt), "Alley mouth %s must be asphalt" % str(pt))
		for seg in curbs:
			var cr: Rect2 = seg if seg is Rect2 else (seg.get("rect", Rect2()) as Rect2)
			expect_false(cr.has_point(pt), "Curb %s blocks alley mouth %s" % [str(cr), str(pt)])
	await teardown_main(ctx)
	end_case()

	# T2-F7-04
	begin_case("T2-F7-04", "Major crossroads centers are asphalt and free of sidewalk/curb overlap")
	for pt: Vector2 in [Vector2(2030.0, 2700.0), Vector2(4985.0, 1800.0), Vector2(4770.0, 2680.0), Vector2(4770.0, 3510.0), Vector2(7130.0, 3510.0)]:
		expect_true(TownLayoutData.is_point_on_asphalt_road(pt), "Intersection %s must be road" % str(pt))
		expect_false(TownLayoutData.is_point_on_sidewalk(pt), "Intersection %s must not be sidewalk" % str(pt))
	end_case()

	# T2-F7-05
	begin_case("T2-F7-05", "Outer flanks east/west and Row 5 flanks covered consistently by outer paving")
	var outer2 := query_outer_paving_rects()
	expect_true(not outer2.is_empty(), "Missing get_outer_paving_rects()")
	for pt: Vector2 in [Vector2(60.0, 1200.0), Vector2(8740.0, 1200.0), Vector2(900.0, 4500.0), Vector2(7600.0, 4500.0)]:
		var hit := false
		for r in outer2:
			if r is Rect2 and (r as Rect2).has_point(pt):
				hit = true
				break
		expect_true(hit, "Outer flank %s missing outer paving coverage" % str(pt))
	end_case()


# ==============================================================================
# F8 Boundaries (5 cases)
# ==============================================================================
func _run_f8_boundaries() -> void:
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var ground: Node = ctx.get("ground", null)

	# T2-F8-01
	begin_case("T2-F8-01", "Zero nodes in TownMarket subtree match *Meadow* or *Grass*")
	var matches: Array[String] = []
	for n in find_all_descendants(market):
		var low := n.name.to_lower()
		if low.contains("meadow") or low.contains("grass"):
			matches.append(n.name)
	expect_eq(matches.size(), 0, "Meadow/grass nodes found: %s" % str(matches))
	end_case()

	# T2-F8-02
	begin_case("T2-F8-02", "Zero ShaderMaterials on TownGroundLayer use organic_grass_2d.gdshader")
	var shader_hits := 0
	for n in find_all_descendants(ground):
		if n is CanvasItem and (n as CanvasItem).material is ShaderMaterial:
			var sh := ((n as CanvasItem).material as ShaderMaterial).shader
			if sh != null and sh.resource_path.contains("organic_grass"):
				shader_hits += 1
	expect_eq(shader_hits, 0, "Found organic_grass ShaderMaterial under TownGroundLayer")
	end_case()

	# T2-F8-03
	begin_case("T2-F8-03", "Bottom bank (y >= CANAL_GRASS_TOP) has zero meadow/grass blockers and retains WaterOverlay")
	var props := find_scattered_prop_nodes(ctx.get("ysort", null) as Node2D)
	expect_true(props.size() >= 10, "Expected >= 10 scattered environmental props during bottom scan, got %d" % props.size())
	var south_props := 0
	for p in props:
		if p.global_position.y >= TownLayoutData.CANAL_GRASS_TOP:
			south_props += 1
			var low := p.name.to_lower()
			expect_false(low.contains("meadow") or low.contains("grass_patch"), "Bottom grass prop found: %s" % p.name)
	expect_true(south_props > 0, "Expected non-grass environmental props on south bank, got %d" % south_props)
	var water_ctrl := market.get_node_or_null("WaterOverlay") as Control
	expect_true(water_ctrl != null and water_ctrl.visible, "TownMarket/WaterOverlay must remain visible")
	if water_ctrl != null:
		expect_true(water_ctrl.offset_bottom >= TownLayoutData.CANAL_WATER_BOTTOM,
			"WaterOverlay bottom (%.1f) must span canal" % water_ctrl.offset_bottom)
	end_case()

	# T2-F8-04
	begin_case("T2-F8-04", "South bank below canal validates stall placement cleanly without errors")
	var s_res := TownLayoutData.validate_stall_placement(Vector2(4770.0, 4830.0), Vector2(4770.0, 4830.0))
	expect_true(s_res.has("ok") and s_res.has("reason"), "validate_stall_placement south bank must return well-formed dict")
	end_case()

	# T2-F8-05
	begin_case("T2-F8-05", "Canal WaterOverlay and all 3 BridgeSpan sprites remain intact after grass removal")
	var water := market.get_node_or_null("WaterOverlay")
	expect_true(water != null, "WaterOverlay must remain intact")
	for bid in ["BridgeSpan_bridge_west", "BridgeSpan_bridge_center", "BridgeSpan_bridge_east"]:
		expect_true(market.get_node_or_null(bid) != null, "Missing bridge sprite %s" % bid)
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F9 Boundaries (5 cases)
# ==============================================================================
func _run_f9_boundaries() -> void:
	var ov_abs_path := ProjectSettings.globalize_path("res://data/town_layout_overrides.json")
	var had_saved_ov := FileAccess.file_exists(ov_abs_path)
	var saved_ov_text := FileAccess.get_file_as_string(ov_abs_path) if had_saved_ov else ""
	TownLayoutStore.clear_overrides()
	var ctx := await boot_main(true)
	var bldgs_node := ctx.get("buildings", null) as Node2D
	var ysort := ctx.get("ysort", null) as Node2D

	# T2-F9-01
	begin_case("T2-F9-01", "All building colliders are pairwise non-overlapping (> 8x8 px tolerance)")
	var cols: Array[Dictionary] = []
	if bldgs_node != null:
		for ch in bldgs_node.get_children():
			cols.append({"id": ch.name, "rect": get_building_world_collider_rect(ch as Node2D)})
	for i in range(cols.size()):
		for j in range(i + 1, cols.size()):
			var ra: Rect2 = cols[i]["rect"]
			var rb: Rect2 = cols[j]["rect"]
			var inter := ra.intersection(rb)
			expect_false(inter.size.x > 8.0 and inter.size.y > 8.0,
				"Buildings %s and %s colliders overlap: %s" % [cols[i]["id"], cols[j]["id"], str(inter)])
	end_case()

	# T2-F9-02
	begin_case("T2-F9-02", "Zero scattered props block building doors, PLAYER_START_POS, or road lanes")
	var props := find_scattered_prop_nodes(ysort)
	expect_true(props.size() >= 10, "Expected >= 10 scattered environmental props for boundary check, got %d" % props.size())
	var bldgs := TownLayoutData.get_buildings()
	for p in props:
		expect_false(p.global_position.distance_to(TownLayoutData.PLAYER_START_POS) < 48.0,
			"Prop %s too close to PLAYER_START_POS" % p.name)
		for b in bldgs:
			expect_false(p.global_position.distance_to(b["door_pos"] as Vector2) < 28.0,
				"Prop %s blocks doorway of %s" % [p.name, str(b["id"])])
	end_case()

	# T2-F9-03
	begin_case("T2-F9-03", "Every TownLayoutData building has a YSortWorld/Buildings node and all 30 interactables have InteractArea")
	var inter_nodes := 0
	for b in TownLayoutData.get_buildings():
		var node := bldgs_node.get_node_or_null(str(b["id"])) if bldgs_node else null
		expect_true(node != null, "Missing building node %s" % str(b["id"]))
		if not str(b.get("interact_id", "")).is_empty() and node != null:
			if node.get_node_or_null("InteractArea") != null:
				inter_nodes += 1
	expect_eq(inter_nodes, 30, "Live InteractArea count across buildings")
	end_case()

	# T2-F9-04
	begin_case("T2-F9-04", "find_route handles unknown IDs gracefully and connects opposite corners across bridges")
	expect_eq(TownLayoutData.find_route("unknown_a", "unknown_b").size(), 0, "Unknown IDs must return empty route")
	var diag := TownLayoutData.find_route("b_r1_flank_w", "b_r5_e_groc")
	expect_true(diag.size() >= 6, "Opposite-corner route b_r1_flank_w -> b_r5_e_groc must traverse bridges")
	end_case()

	# T2-F9-05
	begin_case("T2-F9-05", "Staggered building colliders stay north of their adjacent horizontal roads")
	for b in TownLayoutData.get_buildings():
		var bid := str(b["id"])
		var bn := bldgs_node.get_node_or_null(bid) as Node2D
		if bn == null:
			continue
		var cr := get_building_world_collider_rect(bn)
		for rd in TownLayoutData.ASPHALT_ROADS:
			expect_false(cr.intersects((rd["rect"] as Rect2).grow(-1.0)),
				"Staggered building %s collider pokes into road %s" % [bid, str(rd["id"])])
	await teardown_main(ctx)
	if had_saved_ov and not saved_ov_text.is_empty():
		var rf := FileAccess.open(ov_abs_path, FileAccess.WRITE)
		if rf != null:
			rf.store_string(saved_ov_text)
			rf.close()
	end_case()
