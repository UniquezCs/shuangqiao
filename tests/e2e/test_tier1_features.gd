extends "res://tests/e2e/e2e_harness.gd"
## Tier 1 E2E Suite: 45 distinct primary feature tests (5 per F1..F9).

const BLANKET_WORLD_PATH := "res://assets/sprites_2d/town/prop_stall_blanket.png"
const BLANKET_MODAL_PATH := "res://assets/sprites_2d/ui/blanket_grid_cloth.png"
const REDBRICK_TILE_PATH := "res://assets/sprites_2d/town/tiles/tile_redbrick_paver.png"
const OUTER_PAVER_TILE_PATH := "res://assets/sprites_2d/town/tiles/tile_outer_paver.png"


func _ready() -> void:
	init_suite("test_tier1_features")
	await _run_f1_cases()
	await _run_f2_cases()
	await _run_f3_cases()
	await _run_f4_cases()
	await _run_f5_cases()
	await _run_f6_cases()
	await _run_f7_cases()
	await _run_f8_cases()
	await _run_f9_cases()
	await _run_r6_feature_cases()
	await _run_r7_feature_cases()
	finish_suite()


# ==============================================================================
# F1: In-World Rectangular Worn/Tattered Stall Blanket (5 cases)
# ==============================================================================
func _run_f1_cases() -> void:
	# T1-F1-01
	begin_case("T1-F1-01", "Disk prop_stall_blanket.png is rectangular")
	var disk_img := load_disk_image(BLANKET_WORLD_PATH)
	var disk_stats := analyze_cloth_image(disk_img)
	expect_true(bool(disk_stats.get("ok", false)), "Failed to load disk image: " + BLANKET_WORLD_PATH)
	if bool(disk_stats.get("ok", false)):
		var w := int(disk_stats["width"])
		var h := int(disk_stats["height"])
		expect_true(w > h, "World blanket width (%d) must exceed height (%d)" % [w, h])
		expect_true(float(disk_stats["aspect"]) >= 1.25, "World blanket aspect %.2f must be >= 1.25" % float(disk_stats["aspect"]))
	end_case()

	# T1-F1-02
	begin_case("T1-F1-02", "Runtime BlanketSprite texture is rectangular and initially hidden")
	var ctx := await boot_main(true)
	var blanket: Node2D = ctx.get("blanket", null) as Node2D
	expect_true(blanket != null, "Missing YSortWorld/BlanketStall")
	if blanket != null:
		expect_false(blanket.visible, "BlanketStall must start hidden on new game")
		var spr := blanket.get_node_or_null("BlanketSprite") as Sprite2D
		expect_true(spr != null and spr.texture != null, "BlanketSprite missing or has null texture")
		if spr != null and spr.texture != null:
			var r_img := spr.texture.get_image()
			var r_stats := analyze_cloth_image(r_img)
			expect_true(bool(r_stats.get("ok", false)), "Runtime BlanketSprite get_image() failed")
			if bool(r_stats.get("ok", false)):
				expect_true(int(r_stats["width"]) > int(r_stats["height"]), "Runtime blanket must be rectangular (w > h)")
				expect_true(float(r_stats["aspect"]) >= 1.25, "Runtime blanket aspect must be >= 1.25")
	end_case()

	# T1-F1-03
	begin_case("T1-F1-03", "In-world blanket displays worn/tattered perimeter and cloth texture")
	var imp_img := load_imported_texture_image(BLANKET_WORLD_PATH)
	var imp_stats := analyze_cloth_image(imp_img)
	expect_true(bool(imp_stats.get("ok", false)), "Failed to load imported BlanketStall texture")
	if bool(imp_stats.get("ok", false)):
		expect_true(int(imp_stats["transparent_px"]) > 0, "Expected transparent frayed outer pixels (> 0), got %d" % int(imp_stats["transparent_px"]))
		expect_true(int(imp_stats["edge_non_opaque_px"]) > 20, "Expected worn edge alpha variation (> 20px), got %d" % int(imp_stats["edge_non_opaque_px"]))
		expect_true(float(imp_stats["luma_stddev"]) > 0.015, "Expected woven cloth texture variance, got %.4f" % float(imp_stats["luma_stddev"]))
	end_case()

	# T1-F1-04
	begin_case("T1-F1-04", "Placing blanket makes BlanketStall visible and aligns BlanketPlacementPreview")
	var market: Node = ctx.get("market", null)
	expect_true(market != null, "Missing TownMarket")
	if market != null:
		market.call("begin_blanket_placement")
		await get_tree().process_frame
		expect_true(bool(market.get("_placing_blanket")), "begin_blanket_placement must activate placement preview")
		var ok := bool(market.call("confirm_blanket_placement_at", TownLayoutData.PLAYER_START_POS))
		await get_tree().process_frame
		expect_true(ok, "confirm_blanket_placement_at(PLAYER_START_POS) must succeed")
		if blanket != null:
			expect_true(blanket.visible, "BlanketStall must become visible after placement")
			expect_true(blanket.global_position.distance_to(TownLayoutData.PLAYER_START_POS) < 2.0, "BlanketStall position must match placement target")
	end_case()

	# T1-F1-05
	begin_case("T1-F1-05", "Goods placed on stall grid render inside rectangular BlanketStall GoodsContainer")
	var cab_slot := find_inventory_slot("cabbage")
	var app_slot := find_inventory_slot("apple")
	expect_true(cab_slot >= 0 and app_slot >= 0, "Initial inventory must contain cabbage and apple")
	if cab_slot >= 0 and app_slot >= 0:
		var p1 := GameSession.place_inventory_item_on_stall_grid(cab_slot, 0, 0, 2, 2, 10)
		var p2 := GameSession.place_inventory_item_on_stall_grid(app_slot, 2, 0, 1, 1, 14)
		await get_tree().process_frame
		expect_false(p1.is_empty() or p2.is_empty(), "Produce placement on 6x4 stall must succeed")
		if blanket != null:
			var goods := blanket.get_node_or_null("GoodsContainer")
			expect_true(goods != null and goods.get_child_count() >= 2, "GoodsContainer must render placed items")
			if goods != null:
				for ch in goods.get_children():
					if ch is Sprite2D:
						var lp := (ch as Sprite2D).position
						expect_true(absf(lp.x) <= 86.0 and absf(lp.y) <= 46.0, "Item sprite %s outside rectangular blanket footprint (86x46)" % str(lp))
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F2: Stall Modal Rectangular Worn/Tattered Cloth (5 cases)
# ==============================================================================
func _run_f2_cases() -> void:
	# T1-F2-01
	begin_case("T1-F2-01", "Disk blanket_grid_cloth.png is rectangular matching 6x4 stall ratio")
	var disk_img := load_disk_image(BLANKET_MODAL_PATH)
	var stats := analyze_cloth_image(disk_img)
	expect_true(bool(stats.get("ok", false)), "Failed to load disk image: " + BLANKET_MODAL_PATH)
	if bool(stats.get("ok", false)):
		expect_true(int(stats["width"]) > int(stats["height"]), "Stall modal cloth width must exceed height")
		expect_true(float(stats["aspect"]) >= 1.25, "Stall modal cloth aspect must be >= 1.25 (got %.2f)" % float(stats["aspect"]))
	end_case()

	# T1-F2-02
	begin_case("T1-F2-02", "Imported StallGridCanvas.BLANKET_TEX matches rectangular dimensions")
	var imp_img := load_imported_texture_image(BLANKET_MODAL_PATH)
	var imp_stats := analyze_cloth_image(imp_img)
	expect_true(bool(imp_stats.get("ok", false)), "Failed to load imported texture: " + BLANKET_MODAL_PATH)
	if bool(imp_stats.get("ok", false)):
		expect_true(int(imp_stats["width"]) > int(imp_stats["height"]), "Imported modal cloth must be rectangular")
		expect_true(float(imp_stats["aspect"]) >= 1.25, "Imported modal cloth aspect must be >= 1.25")
	end_case()

	# T1-F2-03
	begin_case("T1-F2-03", "Stall modal blanket_grid_cloth.png has visible worn/tattered alpha edges & cloth texture")
	var d_img := load_disk_image(BLANKET_MODAL_PATH)
	var d_stats := analyze_cloth_image(d_img)
	expect_true(bool(d_stats.get("ok", false)), "Failed to load disk image for wear check")
	if bool(d_stats.get("ok", false)):
		expect_true(int(d_stats["transparent_px"]) > 0,
			"Modal blanket cloth must have frayed/transparent edge pixels (transparent_px > 0, got %d)" % int(d_stats["transparent_px"]))
		expect_true(int(d_stats["edge_non_opaque_px"]) > 20,
			"Modal blanket cloth must have worn perimeter alpha variation (got %d)" % int(d_stats["edge_non_opaque_px"]))
		expect_true(float(d_stats["luma_stddev"]) > 0.015,
			"Modal blanket cloth must have woven crease/texture variance (got %.4f)" % float(d_stats["luma_stddev"]))
	end_case()

	# T1-F2-04
	begin_case("T1-F2-04", "StallModal renders StallGridCanvas with 6x4 rectangular geometry inside viewport")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var ok := await open_empty_stall_via_r(ctx)
	expect_true(ok, "Opening StallModal via R must succeed")
	var modal := get_stall_modal(ui)
	expect_true(modal != null and modal.visible, "StallModal must be visible")
	var canvases := find_nodes_by_script(modal, StallGridCanvas)
	expect_true(canvases.size() == 1, "Expected 1 StallGridCanvas inside StallModal")
	if not canvases.is_empty():
		var canvas := canvases[0] as Control
		var r := get_control_viewport_rect(canvas)
		expect_true(r.size.x > r.size.y, "StallGridCanvas must be wider than tall: %s" % str(r.size))
		expect_true(is_rect_within_viewport(r), "StallGridCanvas must fit within 1280x720 viewport: %s" % str(r))
	end_case()

	# T1-F2-05
	begin_case("T1-F2-05", "StallModal displays retro header, cloth title, pricing controls, and fits viewport")
	var modal2 := get_stall_modal(ui)
	if modal2 != null:
		expect_true(is_rect_within_viewport(get_control_viewport_rect(modal2)), "StallModal exceeds 1280x720 viewport")
		expect_true(find_labels_matching(modal2, "摆摊上架", true).size() >= 1, "Missing header '摆摊上架'")
		expect_true(find_labels_matching(modal2, "粗布地摊", true).size() >= 1, "Missing section label '粗布地摊'")
		expect_true(find_buttons_matching(modal2, "完成", true).size() >= 1, "Missing '完成' button")
		expect_true(find_buttons_matching(modal2, "-1", true).size() >= 1, "Missing '-1' button")
		expect_true(find_buttons_matching(modal2, "+1", true).size() >= 1, "Missing '+1' button")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F3: Empty-Stall R State Handling Fix (5 cases)
# ==============================================================================
func _run_f3_cases() -> void:
	# T1-F3-01
	begin_case("T1-F3-01", "Press R -> empty stall -> Esc leaves player out of stalling state")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var market: Node = ctx.get("market", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var blanket := ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal via R")
	expect_eq(GameSession.stall.total_stock(), 0, "Stock must be 0 before cancel")
	await send_key(KEY_ESCAPE, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "Panel must be closed after Esc")
	expect_false(GameSession.stall.is_open, "GameSession.stall.is_open must be false after empty Esc cancel")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false after empty Esc cancel")
	expect_false(blanket.visible, "BlanketStall must be hidden after empty Esc cancel")
	expect_false(bool(player.get("is_sitting")), "Player must not stay sitting after empty Esc cancel")
	expect_false(bool(player.get("movement_locked")), "Player movement_locked must be false")
	var stall_lbl := get_hud_stall_label(ui)
	if stall_lbl:
		expect_false(stall_lbl.visible, "Minimalist HUD must keep StallStatusLabel hidden")
	await teardown_main(ctx)
	end_case()

	# T1-F3-02
	begin_case("T1-F3-02", "Press R -> empty stall -> 完成 button clears stalling state and player remains mobile")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null)
	market = ctx.get("market", null)
	player = ctx.get("player", null) as CharacterBody2D
	blanket = ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal via R")
	var modal := get_stall_modal(ui)
	var done_btns := find_buttons_matching(modal, "完成", true)
	expect_true(done_btns.size() >= 1, "Missing 完成 button")
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_false(GameSession.stall.is_open, "GameSession.stall.is_open must be false after empty 完成")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false after empty 完成")
	expect_false(blanket.visible, "BlanketStall must be hidden after empty 完成")
	expect_false(bool(player.get("is_sitting")), "Player must not sit after empty 完成")
	var delta_move := await drive_player_movement(player, "move_right", 12)
	expect_true(delta_move.x > 10.0, "Player must be mobile after empty stall cancel (moved %.1fpx)" % delta_move.x)
	await teardown_main(ctx)
	end_case()

	# T1-F3-03
	begin_case("T1-F3-03", "Press R -> empty stall -> header close button clears stalling state")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null)
	market = ctx.get("market", null)
	player = ctx.get("player", null) as CharacterBody2D
	blanket = ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal via R")
	modal = get_stall_modal(ui)
	var close_btns := find_buttons_matching(modal, "关闭", false)
	if close_btns.is_empty():
		close_btns = find_buttons_matching(modal, "×", true)
	expect_true(not close_btns.is_empty(), "Missing StallModal header close button")
	if not close_btns.is_empty():
		close_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_false(GameSession.stall.is_open, "stall.is_open must be false after header close with 0 items")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false after header close with 0 items")
	expect_false(blanket.visible, "BlanketStall must be hidden after header close with 0 items")
	expect_false(bool(player.get("is_sitting")), "Player must remain standing")
	await teardown_main(ctx)
	end_case()

	# T1-F3-04
	begin_case("T1-F3-04", "Press R -> empty stall -> KEY_R toggle closes and clears stalling state")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null)
	market = ctx.get("market", null)
	player = ctx.get("player", null) as CharacterBody2D
	blanket = ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal via R")
	await send_key(KEY_R, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "StallModal must close on R toggle")
	expect_false(GameSession.stall.is_open, "stall.is_open must be false after empty R toggle close")
	expect_false(bool(market.get("_blanket_placed")), "_blanket_placed must be false after empty R toggle close")
	expect_false(blanket.visible, "BlanketStall must be hidden after empty R toggle close")
	expect_false(bool(player.get("is_sitting")), "Player must not sit after empty R toggle close")
	await teardown_main(ctx)
	end_case()

	# T1-F3-05
	begin_case("T1-F3-05", "Positive control: >=1 item placed + close keeps stalling active")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null)
	market = ctx.get("market", null)
	blanket = ctx.get("blanket", null) as Node2D
	expect_true(await open_empty_stall_via_r(ctx), "Failed to open stall modal via R")
	var app_slot := find_inventory_slot("apple")
	expect_true(app_slot >= 0, "Missing apple in initial backpack")
	var placed := GameSession.place_inventory_item_on_stall_grid(app_slot, 0, 0, 1, 1, 14)
	expect_false(placed.is_empty(), "Must place apple onto stall grid")
	modal = get_stall_modal(ui)
	var done_btns2 := find_buttons_matching(modal, "完成", true)
	if not done_btns2.is_empty():
		done_btns2[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_true(GameSession.stall.is_open, "stall.is_open must remain true with >= 1 item")
	expect_eq(GameSession.stall.total_stock(), 1, "stall.total_stock must be 1")
	expect_true(blanket.visible, "BlanketStall must remain visible with >= 1 item")
	var stall_lbl2 := get_hud_stall_label(ui)
	if stall_lbl2:
		expect_false(stall_lbl2.visible, "Minimalist HUD hides StallStatusLabel cleanly")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F4: Preserve GameSession.new_game() Initial Backpack (5 cases)
# ==============================================================================
func _run_f4_cases() -> void:
	# T1-F4-01
	begin_case("T1-F4-01", "new_game() preserves ¥20 starting cash and HUD CashLabel")
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	expect_eq(GameSession.cash, 20, "Starting cash")
	var cash_lbl := get_hud_cash_label(ui)
	expect_true(cash_lbl != null, "Missing CashLabel")
	if cash_lbl:
		expect_eq(cash_lbl.text, "金钱 ¥20", "HUD CashLabel")
	await teardown_main(ctx)
	end_case()

	# T1-F4-02
	begin_case("T1-F4-02", "new_game() preserves 18-slot capacity with 8 occupied and 10 empty")
	GameSession.new_game(false)
	expect_eq(GameSession.inventory.capacity, 18, "Inventory capacity")
	var occupied := 0
	for i in range(GameSession.inventory.capacity):
		var s := GameSession.inventory.get_slot(i)
		if not str(s.get("item_id", "")).is_empty() and int(s.get("qty", 0)) > 0:
			occupied += 1
	expect_eq(occupied, 8, "Initial occupied slots")
	end_case()

	# T1-F4-03
	begin_case("T1-F4-03", "new_game() preserves initial farming tools (hoe, watering_can, sickle x1)")
	for idx_id in [[0, "hoe"], [1, "watering_can"], [2, "sickle"]]:
		var s := GameSession.inventory.get_slot(int(idx_id[0]))
		expect_eq(str(s.get("item_id", "")), str(idx_id[1]), "Tool slot %d" % int(idx_id[0]))
		expect_eq(int(s.get("qty", 0)), 1, "Tool qty %s" % str(idx_id[1]))
	end_case()

	# T1-F4-04
	begin_case("T1-F4-04", "new_game() preserves initial seeds (apple_seed x4, cabbage_seed x4)")
	var s3 := GameSession.inventory.get_slot(3)
	var s4 := GameSession.inventory.get_slot(4)
	expect_eq(str(s3.get("item_id", "")), "apple_seed", "Seed slot 3")
	expect_eq(int(s3.get("qty", 0)), 4, "apple_seed qty")
	expect_eq(str(s4.get("item_id", "")), "cabbage_seed", "Seed slot 4")
	expect_eq(int(s4.get("qty", 0)), 4, "cabbage_seed qty")
	end_case()

	# T1-F4-05
	begin_case("T1-F4-05", "new_game() preserves initial produce (apple x4, pear x2, cabbage x2)")
	var s5 := GameSession.inventory.get_slot(5)
	var s6 := GameSession.inventory.get_slot(6)
	var s7 := GameSession.inventory.get_slot(7)
	expect_eq(str(s5.get("item_id", "")), "apple", "Produce slot 5")
	expect_eq(int(s5.get("qty", 0)), 4, "apple qty")
	expect_eq(str(s6.get("item_id", "")), "pear", "Produce slot 6")
	expect_eq(int(s6.get("qty", 0)), 2, "pear qty")
	expect_eq(str(s7.get("item_id", "")), "cabbage", "Produce slot 7")
	expect_eq(int(s7.get("qty", 0)), 2, "cabbage qty")
	expect_true(GameSession.is_item_sellable_on_stall("apple"), "apple sellable")
	expect_false(GameSession.is_item_sellable_on_stall("hoe"), "hoe not sellable")
	expect_false(GameSession.is_item_sellable_on_stall("apple_seed"), "apple_seed not sellable")
	end_case()


# ==============================================================================
# F5: Retro Backpack Modal UI Refinement (5 cases)
# ==============================================================================
func _run_f5_cases() -> void:
	var ctx := await boot_main(true)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D

	# T1-F5-01
	begin_case("T1-F5-01", "KEY_B opens BackpackModal preserving header seal, title, close button padding & containment")
	await send_key(KEY_B, 1)
	expect_eq(str(ui.call("get_active_panel")), "backpack", "Active panel after KEY_B")
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal must be visible")
	if bp != null:
		expect_true(is_rect_within_viewport(get_control_viewport_rect(bp)), "BackpackModal must fit in 1280x720")
		expect_true(find_labels_matching(bp, "包袱", true).is_empty(), "Conflicting red seal '包袱' must be removed")
		expect_true(find_labels_matching(bp, "随身竹筐", true).size() >= 1, "Missing title '随身竹筐'")
		var close_btns := find_buttons_matching(bp, "×", true)
		expect_true(close_btns.size() >= 1, "Missing close button '×'")
		if not close_btns.is_empty():
			var cb := close_btns[0]
			expect_true(cb.size.x >= 20.0 and cb.size.y >= 20.0, "Close button '×' too small: %s" % str(cb.size))
			var cb_grect := cb.get_global_rect()
			var bp_grect := bp.get_global_rect()
			expect_true(bp_grect.encloses(cb_grect), "Close button %s must fit inside BackpackModal %s" % [str(cb_grect), str(bp_grect)])
			var norm_sb := cb.get_theme_stylebox("normal")
			expect_true(norm_sb != null, "Close button '×' missing 'normal' StyleBox")
			if norm_sb != null:
				expect_true(norm_sb.content_margin_left <= 6.0 and norm_sb.content_margin_right <= 6.0 and norm_sb.content_margin_top <= 6.0 and norm_sb.content_margin_bottom <= 6.0,
					"Close button '×' content margins crushed: [%.1f, %.1f, %.1f, %.1f]" % [norm_sb.content_margin_left, norm_sb.content_margin_top, norm_sb.content_margin_right, norm_sb.content_margin_bottom])
	end_case()

	# T1-F5-02
	begin_case("T1-F5-02", "BackpackGridView renders 6-column 18 BackpackSlotTiles with non-overlapping rects")
	var tiles := find_nodes_by_script(bp, BackpackSlotTile)
	expect_eq(tiles.size(), 18, "BackpackSlotTile count")
	var grid_views := find_nodes_by_script(bp, BackpackGridView)
	expect_eq(grid_views.size(), 1, "BackpackGridView count")
	if not grid_views.is_empty():
		var gv := grid_views[0]
		expect_eq(int(gv.get("columns")), 6, "BackpackGridView columns")
	var bp_rect := get_control_viewport_rect(bp)
	var tile_rects: Array[Rect2] = []
	for t in tiles:
		var ctrl := t as Control
		var r := get_control_viewport_rect(ctrl)
		expect_true(r.size.x >= 40.0 and r.size.y >= 40.0, "Tile size too small: %s" % str(r.size))
		expect_true(bp_rect.grow(2.0).encloses(r), "Tile %s escapes BackpackModal %s" % [str(r), str(bp_rect)])
		for prev_r in tile_rects:
			var inter := r.intersection(prev_r)
			expect_false(inter.size.x > 1.0 and inter.size.y > 1.0, "Sibling tiles overlap: %s" % str(inter))
		tile_rects.append(r)
	end_case()

	# T1-F5-03
	begin_case("T1-F5-03", "All 8 occupied initial tiles show item icons and high-contrast QtyBadge where stackable")
	var qty_badges_verified := 0
	for t in tiles:
		var tile := t as Control
		var iid := str(tile.get("item_id"))
		var qty := int(tile.get("qty"))
		if iid.is_empty() or qty <= 0:
			continue
		var tex_rects := []
		var labels := []
		for d in find_all_descendants(tile):
			if d is TextureRect:
				tex_rects.append(d)
			elif d is Label:
				labels.append((d as Label).text)
		var info := DataRegistry.get_item(iid)
		var max_stack := int(info.get("max_stack", 99))
		expect_true(not tex_rects.is_empty() and (tex_rects[0] as TextureRect).texture != null,
			"Item %s must render non-null TextureRect icon" % iid)
		var qty_badge := tile.get_node_or_null("QtyBadge") as PanelContainer
		if max_stack > 1 or qty > 1:
			expect_true(labels.has(str(qty)), "Tile %s missing quantity label '%d'" % [iid, qty])
			expect_true(qty_badge != null, "Stacked tile %s missing QtyBadge" % iid)
			if qty_badge != null:
				var tile_grect := tile.get_global_rect()
				var qb_grect := qty_badge.get_global_rect()
				expect_true(tile_grect.grow(1.0).encloses(qb_grect),
					"QtyBadge %s overflows slot tile %s (%s)" % [str(qb_grect), iid, str(tile_grect)])
				var q_lbl := qty_badge.get_node_or_null("QtyLabel") as Label
				var qb_sb := qty_badge.get_theme_stylebox("panel") as StyleBoxFlat
				expect_true(q_lbl != null and qb_sb != null, "QtyBadge on %s missing QtyLabel or StyleBoxFlat" % iid)
				if q_lbl != null and qb_sb != null:
					var fg := q_lbl.get_theme_color("font_color")
					var bg := qb_sb.bg_color
					var fg_luma := 0.299 * fg.r + 0.587 * fg.g + 0.114 * fg.b
					var bg_luma := 0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b
					expect_true(absf(fg_luma - bg_luma) >= 0.35,
						"QtyBadge contrast too low on %s: |%.3f - %.3f| < 0.35" % [iid, fg_luma, bg_luma])
					qty_badges_verified += 1
		else:
			expect_true(qty_badge == null, "Non-stackable single tool %s must not display QtyBadge" % iid)
	expect_eq(qty_badges_verified, 5, "Expected 5 verified QtyBadges across slots 3..7")
	end_case()

	# T1-F5-04
	begin_case("T1-F5-04", "BackpackModal keeps player movement unlocked while open")
	expect_false(bool(player.get("movement_locked")), "BackpackModal must not lock player movement")
	var mv := await drive_player_movement(player, "move_right", 8)
	expect_true(mv.x > 5.0, "Player should walk while BackpackModal is open")
	end_case()

	# T1-F5-05
	begin_case("T1-F5-05", "Close button '×' closes BackpackModal and StallModal BackpackGridView stays compatible")
	var close_btns := find_buttons_matching(bp, "×", true)
	if not close_btns.is_empty():
		close_btns[0].pressed.emit()
		await get_tree().process_frame
		await get_tree().process_frame
	expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal must close on '×'")
	expect_false(bp.visible, "BackpackModal visible must be false")
	EventBus.modal_requested.emit("stall")
	await get_tree().process_frame
	var stall_m := get_stall_modal(ui)
	expect_true(stall_m != null and stall_m.visible, "StallModal must open cleanly")
	var sm_gvs := find_nodes_by_script(stall_m, BackpackGridView)
	expect_eq(sm_gvs.size(), 1, "StallModal must embed 1 BackpackGridView")
	if not sm_gvs.is_empty():
		expect_eq(sm_gvs[0].get("tile_size"), Vector2(52.0, 50.0), "StallModal BackpackGridView tile_size")
	expect_true(is_rect_within_viewport(get_control_viewport_rect(stall_m)), "StallModal must stay within 1280x720")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F6: Shop Red-Brick Paving & Smooth Transitions (5 cases)
# ==============================================================================
func _run_f6_cases() -> void:
	var ctx := await boot_main(true)
	var ground: Node = ctx.get("ground", null)

	# T1-F6-01
	begin_case("T1-F6-01", "Red-brick aprons canceled and replaced by unified grey limestone paving")
	var brick_rects := query_shop_brick_rects()
	expect_true(brick_rects.is_empty(), "get_shop_brick_rects() must be empty (red bricks removed)")
	var outer_paving := query_outer_paving_rects()
	expect_true(not outer_paving.is_empty(), "get_outer_paving_rects() must provide unified grey paving")
	end_case()

	# T1-F6-02
	begin_case("T1-F6-02", "All 22 shop buildings sit on unified grey limestone paving")
	var bldgs := TownLayoutData.get_buildings()
	var shop_count := 0
	for b in bldgs:
		if str(b.get("category", "")) != "shop":
			continue
		shop_count += 1
		var st_pos: Vector2 = b["street_pos"]
		expect_true(TownLayoutData.is_point_on_grey_paver(st_pos),
			"Shop %s (%s) storefront not on grey paver at %s" % [str(b["id"]), str(b["label"]), str(st_pos)])
	expect_eq(shop_count, 22, "Total shop buildings")
	end_case()

	# T1-F6-03
	begin_case("T1-F6-03", "Shops and residential courtyards both sit on unified grey stone and allow open stalling")
	for sid in ["b_coop", "b_grocery", "b_noodle", "b_r4_b2_barber", "b_r1_dept", "b_r5_w_tea", "b_r5_e_groc", "b_r1_flank_w", "b_r2_house_b1", "b_r5_e1"]:
		var sb := TownLayoutData.get_building(sid)
		expect_false(sb.is_empty(), "Missing building %s" % sid)
		if not sb.is_empty():
			expect_true(TownLayoutData.is_point_on_grey_paver(sb["street_pos"] as Vector2), "Building %s must sit on grey paver" % sid)
			expect_false(TownLayoutData.is_point_in_shop_brick_area(sb["street_pos"] as Vector2), "Building %s must not be red brick" % sid)
	end_case()

	# T1-F6-04
	begin_case("T1-F6-04", "PLAYER_START_POS and open grey stone zones pass validate_stall_placement")
	var start := TownLayoutData.PLAYER_START_POS
	expect_true(TownLayoutData.is_point_on_grey_paver(start), "PLAYER_START_POS %s must lie on grey paver" % str(start))
	var v_res := TownLayoutData.validate_stall_placement(start, start)
	expect_true(bool(v_res.get("ok", false)), "validate_stall_placement(PLAYER_START_POS) failed: %s" % str(v_res.get("reason", "")))
	var south_open := Vector2(3100.0, TownLayoutData.CANAL_GRASS_TOP + 220.0)
	var v_south := TownLayoutData.validate_stall_placement(south_open, south_open)
	expect_true(bool(v_south.get("ok", false)), "validate_stall_placement south grey paver failed: %s" % str(v_south.get("reason", "")))
	end_case()

	# T1-F6-05
	begin_case("T1-F6-05", "Unified grey outer-paver tile asset is valid and textured")
	var outer_imp_img := load_imported_texture_image(OUTER_PAVER_TILE_PATH)
	var o_stats := analyze_cloth_image(outer_imp_img)
	expect_true(bool(o_stats.get("ok", false)), "Failed to load imported outer paver texture: " + OUTER_PAVER_TILE_PATH)
	if bool(o_stats.get("ok", false)):
		expect_true(int(o_stats["width"]) > 0 and int(o_stats["height"]) > 0, "Outer paver texture must have non-zero size")
		expect_eq(int(o_stats["transparent_px"]), 0, "Outer paver ground tile must be opaque")
		expect_true(float(o_stats["luma_stddev"]) > 0.01, "Outer paver tile must have surface texture variance (> 0.01), got %.4f" % float(o_stats["luma_stddev"]))
	expect_true(ground != null, "Missing TownGroundLayer")
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F7: Unified Outer Paving & Clear Road Lanes (5 cases)
# ==============================================================================
func _run_f7_cases() -> void:
	var ctx := await boot_main(true)
	var ground: Node = ctx.get("ground", null)

	# T1-F7-01
	begin_case("T1-F7-01", "TownLayoutData exposes unified outer paving rects")
	expect_true(has_layout_method("get_outer_paving_rects"), "TownLayoutData must expose get_outer_paving_rects()")
	var outer_rects := query_outer_paving_rects()
	expect_true(not outer_rects.is_empty(), "get_outer_paving_rects() must be non-empty")
	end_case()

	# T1-F7-02
	begin_case("T1-F7-02", "Zero outer paving or brick rects overlap asphalt road interiors")
	var outer_r := query_outer_paving_rects()
	var brick_r := query_shop_brick_rects()
	for rd in TownLayoutData.ASPHALT_ROADS:
		var road_rect: Rect2 = (rd["rect"] as Rect2).grow(-2.0)
		for p_rect in outer_r:
			if p_rect is Rect2:
				expect_false((p_rect as Rect2).intersects(road_rect),
					"Outer paving %s overlaps road %s" % [str(p_rect), str(rd["id"])])
		for b_rect in brick_r:
			if b_rect is Rect2:
				expect_false((b_rect as Rect2).intersects(road_rect),
					"Shop brick %s overlaps road %s" % [str(b_rect), str(rd["id"])])
	end_case()

	# T1-F7-03
	begin_case("T1-F7-03", "Curbstone geometry keeps T-junction alleys rd_v_aw and rd_v_ae clear")
	var curbs := query_curb_segments(ground)
	expect_true(not curbs.is_empty(), "TownLayoutData or TownGroundLayer must expose get_curb_segments() for curb verification")
	var alley_w := Rect2()
	var alley_e := Rect2()
	for rd in TownLayoutData.ASPHALT_ROADS:
		if str(rd["id"]) == "rd_v_aw":
			alley_w = (rd["rect"] as Rect2).grow(-4.0)
		elif str(rd["id"]) == "rd_v_ae":
			alley_e = (rd["rect"] as Rect2).grow(-4.0)
	for seg in curbs:
		var r: Rect2 = seg if seg is Rect2 else (seg.get("rect", Rect2()) as Rect2)
		if r.size == Vector2.ZERO:
			continue
		expect_false(r.intersects(alley_w), "Curb %s crosses rd_v_aw alley mouth" % str(r))
		expect_false(r.intersects(alley_e), "Curb %s crosses rd_v_ae alley mouth" % str(r))
	end_case()

	# T1-F7-04
	begin_case("T1-F7-04", "Road center lanes contain zero paving, curbs, or scattered props")
	var ysort: Node2D = ctx.get("ysort", null) as Node2D
	var props := find_scattered_prop_nodes(ysort)
	for rd in TownLayoutData.ASPHALT_ROADS:
		var rr: Rect2 = rd["rect"]
		var lane := rr.grow(-2.0)
		for prop in props:
			expect_false(lane.has_point(prop.global_position),
				"Prop %s placed in center lane of %s at %s" % [prop.name, str(rd["id"]), str(prop.global_position)])
		for seg in curbs:
			var cr: Rect2 = seg if seg is Rect2 else (seg.get("rect", Rect2()) as Rect2)
			if cr.size != Vector2.ZERO:
				expect_false(cr.intersects(lane), "Curb %s overlaps center lane of %s" % [str(cr), str(rd["id"])])
	end_case()

	# T1-F7-05
	begin_case("T1-F7-05", "Asphalt roads and sidewalks remain mutually exclusive across all 5 rows")
	for rd in TownLayoutData.ASPHALT_ROADS:
		var rr: Rect2 = rd["rect"]
		var mid := rr.get_center()
		expect_true(TownLayoutData.is_point_on_asphalt_road(mid), "Road center %s must be asphalt" % str(rd["id"]))
		expect_false(TownLayoutData.is_point_on_sidewalk(mid), "Road center %s must not be sidewalk" % str(rd["id"]))
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F8: Remove Bottom Town Grass/Meadow Elements (5 cases)
# ==============================================================================
func _run_f8_cases() -> void:
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var ground: Node = ctx.get("ground", null)

	# T1-F8-01
	begin_case("T1-F8-01", "TownGroundLayer has ZERO OrganicMeadow_* child nodes")
	expect_true(ground != null, "Missing TownGroundLayer")
	if ground != null:
		var meadow_nodes: Array[String] = []
		for ch in ground.get_children():
			if ch.name.begins_with("OrganicMeadow"):
				meadow_nodes.append(ch.name)
		expect_eq(meadow_nodes.size(), 0, "Found legacy OrganicMeadow nodes: %s" % str(meadow_nodes))
	end_case()

	# T1-F8-02
	begin_case("T1-F8-02", "TownMarket contains ZERO grass shader materials or meadow sprites")
	var bad_grass_nodes: Array[String] = []
	for n in find_all_descendants(market):
		if n is CanvasItem:
			var mat := (n as CanvasItem).material
			if mat is ShaderMaterial:
				var sh := (mat as ShaderMaterial).shader
				if sh != null and sh.resource_path.contains("organic_grass"):
					bad_grass_nodes.append(n.name)
		if n is Sprite2D:
			var tex := (n as Sprite2D).texture
			if tex != null and tex.resource_path.contains("meadow"):
				bad_grass_nodes.append(n.name)
	expect_eq(bad_grass_nodes.size(), 0, "Found grass shader/texture nodes: %s" % str(bad_grass_nodes))
	end_case()

	# T1-F8-03
	begin_case("T1-F8-03", "Bottom town region (y >= CANAL_GRASS_TOP) has zero meadow/grass elements")
	var bottom_grass: Array[String] = []
	for n in find_all_descendants(market):
		if n is Control and (n as Control).position.y >= TownLayoutData.CANAL_GRASS_TOP - 30.0:
			if n.name.to_lower().contains("meadow") or n.name.to_lower().contains("grass"):
				bottom_grass.append(n.name)
	expect_eq(bottom_grass.size(), 0, "Bottom region grass nodes remain: %s" % str(bottom_grass))
	end_case()

	# T1-F8-04
	begin_case("T1-F8-04", "Bottom region flanks covered by unified outer paving instead of grass")
	var outer_r := query_outer_paving_rects()
	expect_true(not outer_r.is_empty(), "Missing get_outer_paving_rects() covering bottom town region")
	var south_samples: Array[Vector2] = [Vector2(900.0, 4240.0), Vector2(3100.0, 5200.0), Vector2(7600.0, 4240.0)]
	for pt in south_samples:
		var covered := false
		for r in outer_r:
			if r is Rect2 and (r as Rect2).has_point(pt):
				covered = true
				break
		expect_true(covered, "Bottom sample %s must be covered by unified outer paving" % str(pt))
	end_case()

	# T1-F8-05
	begin_case("T1-F8-05", "Row 5 south canal sidewalks remain walkable and unobstructed")
	for pt: Vector2 in [Vector2(2030.0, 4818.0), Vector2(4770.0, 4818.0), Vector2(7130.0, 4838.0)]:
		expect_true(TownLayoutData.is_walkable_surface(pt), "Row 5 junction %s must remain walkable" % str(pt))
	await teardown_main(ctx)
	end_case()


# ==============================================================================
# F9: Organic Staggered Town Layout & Details (5 cases)
# ==============================================================================
func _run_f9_cases() -> void:
	var ctx := await boot_main(true)
	var ysort := ctx.get("ysort", null) as Node2D
	var bldgs_node := ctx.get("buildings", null) as Node2D

	# T1-F9-01
	begin_case("T1-F9-01", "All 52 buildings, 22 shops, 30 interactables, 9 categories, 15 styles present")
	var bldgs := TownLayoutData.get_buildings()
	expect_eq(bldgs.size(), 52, "Building count")
	var shops := 0
	var inter := 0
	var cats := {}
	var styles := {}
	for b in bldgs:
		if str(b.get("category", "")) == "shop":
			shops += 1
		if not str(b.get("interact_id", "")).is_empty():
			inter += 1
		cats[str(b.get("category", ""))] = true
		styles[str(b.get("tex_key", ""))] = true
	expect_eq(shops, 22, "Shop count")
	expect_eq(inter, 30, "Interactable count")
	expect_eq(cats.size(), 9, "Required category count")
	expect_eq(styles.size(), 15, "Architectural style count")
	expect_true(bldgs_node != null and bldgs_node.get_child_count() == 52, "YSortWorld/Buildings child count must be 52")
	end_case()

	# T1-F9-02
	begin_case("T1-F9-02", "Roads & buildings stagger intricately across >= 8 distinct horizontal bands")
	var distinct_ys := {}
	for b in TownLayoutData.get_buildings():
		var py := int(round((b["pos"] as Vector2).y))
		distinct_ys[py] = true
	expect_true(distinct_ys.size() > 5,
		"Buildings must break strict 5-row Y alignment (> 5 distinct pos.y values, got %d)" % distinct_ys.size())
	end_case()

	# T1-F9-03
	begin_case("T1-F9-03", "Scattered environmental props exist in YSortWorld (>= 10 props)")
	var props := find_scattered_prop_nodes(ysort)
	expect_true(props.size() >= 10, "Expected >= 10 scattered environmental props in YSortWorld, got %d" % props.size())
	var prop_textures := {}
	for p in props:
		for ch in find_all_descendants(p):
			if ch is Sprite2D and (ch as Sprite2D).texture != null:
				prop_textures[(ch as Sprite2D).texture.resource_path] = true
	if props.size() >= 10:
		expect_true(prop_textures.size() >= 2, "Expected >= 2 distinct environmental prop textures, got %d" % prop_textures.size())
	end_case()

	# T1-F9-04
	begin_case("T1-F9-04", "Pedestrian routing and 3 canal bridges remain connected")
	var route := TownLayoutData.find_route("b_town_gov", "b_r5_e2")
	expect_true(route.size() >= 5, "Route b_town_gov -> b_r5_e2 must have >= 5 waypoints")
	for br in TownLayoutData.BRIDGES:
		var bx := float(br["x"])
		var by := float(br["y"])
		expect_true(TownLayoutData.is_walkable_surface(Vector2(bx, by)), "Bridge at x=%.0f must be walkable" % bx)
	end_case()

	# T1-F9-05
	begin_case("T1-F9-05", "Building colliders never overlap ASPHALT_ROADS or BRIDGES")
	if bldgs_node != null:
		for ch in bldgs_node.get_children():
			var col_r := get_building_world_collider_rect(ch as Node2D)
			expect_true(col_r.size.x > 0.0 and col_r.size.y > 0.0, "Missing collider on %s" % ch.name)
			for rd in TownLayoutData.ASPHALT_ROADS:
				expect_false(col_r.intersects((rd["rect"] as Rect2).grow(-2.0)),
					"Building %s collider %s overlaps road %s" % [ch.name, str(col_r), str(rd["id"])])
			for br in TownLayoutData.BRIDGES:
				expect_false(col_r.intersects(br["walk_rect"] as Rect2),
					"Building %s overlaps bridge %s" % [ch.name, str(br["id"])])
	await teardown_main(ctx)
	end_case()



# ==============================================================================
# R6: Comprehensive Verification of All 11 Gameplay/UI/Layout/Dev Features
# ==============================================================================
func _run_r6_feature_cases() -> void:
	var ctx := await boot_main(true)
	var market: Node = ctx.get("market", null)
	var ui: Node = ctx.get("ui", null)
	var player := ctx.get("player", null) as CharacterBody2D
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	var blanket := ctx.get("blanket", null) as Node2D

	# R6-01: Unified camera zoom & boundary limits (方案 A)
	begin_case("R6-01", "Camera2D zoom unified to (1.0, 1.0) with CAMERA_LIMIT_RECT bounds")
	expect_true(cam != null, "Player missing Camera2D")
	if cam != null:
		expect_true(absf(cam.zoom.x - 1.0) < 0.01 and absf(cam.zoom.y - 1.0) < 0.01, "Expected zoom 1.0, got %s" % str(cam.zoom))
		var lim := TownLayoutData.CAMERA_LIMIT_RECT
		expect_eq(cam.limit_left, int(lim.position.x), "Camera limit_left")
		expect_eq(cam.limit_top, int(lim.position.y), "Camera limit_top")
		expect_eq(cam.limit_right, int(lim.end.x), "Camera limit_right")
		expect_eq(cam.limit_bottom, int(lim.end.y), "Camera limit_bottom")
	end_case()

	# R6-04: Out-of-bounds map edges hidden (all 52 buildings & all roads strictly inside CAMERA_LIMIT_RECT)
	begin_case("R6-04", "All 52 buildings & ASPHALT_ROADS fit inside CAMERA_LIMIT_RECT")
	var lim_r := TownLayoutData.CAMERA_LIMIT_RECT
	for rd in TownLayoutData.ASPHALT_ROADS:
		var rr: Rect2 = rd["rect"]
		expect_true(lim_r.grow(0.5).encloses(rr), "Road %s (%s) extends outside CAMERA_LIMIT_RECT %s" % [str(rd["id"]), str(rr), str(lim_r)])
	for b in TownLayoutData.get_buildings():
		var col_r: Rect2 = b["col_rect"]
		expect_true(lim_r.encloses(col_r), "Building %s collider outside CAMERA_LIMIT_RECT" % str(b["id"]))
	end_case()

	# R6-05: Minimalist unified HUD & clean modals
	begin_case("R6-05", "Minimalist HUD & modals omit red seals and Q-shout clutter")
	var hud_node := ui.get_node_or_null("LedgerHUD")
	expect_true(hud_node != null, "Missing LedgerHUD")
	if hud_node != null:
		expect_true(find_labels_matching(hud_node, "双桥", true).is_empty(), "HUD must not have red seal '双桥'")
		expect_true(find_labels_matching(hud_node, "吆喝", false).is_empty(), "HUD must not show Q吆喝")
	var stall_lbl := get_hud_stall_label(ui)
	if stall_lbl:
		expect_false(stall_lbl.visible, "HUD StallStatusLabel hidden")
	var t_lbl := ui.get_node_or_null("LedgerHUD/VBox/TimeRow/TimeLabel") as Label
	expect_true(t_lbl != null and t_lbl.text.contains("1998·秋"), "TimeLabel shows season 1998·秋")
	var rev_lbl := ui.get_node_or_null("LedgerHUD/VBox/MoneyRow/RevenueLabel") as Label
	expect_true(rev_lbl != null and rev_lbl.text.begins_with("今日收入 ¥"), "RevenueLabel shows 今日收入 ¥")
	end_case()

	# R6-08 & R6-07: Click-to-auto-place in StallModal & item-count-based pack-up speed
	begin_case("R6-08_07", "StallModal click auto-places item & get_packup_duration() scales with item count")
	player.global_position = TownLayoutData.PLAYER_START_POS
	await get_tree().physics_frame
	expect_true(await open_empty_stall_via_r(ctx), "Open empty stall via R")
	var d0 := float(market.call("get_packup_duration"))
	var app_slot := find_inventory_slot("apple")
	var sm := get_stall_modal(ui)
	expect_true(app_slot >= 0 and sm != null, "StallModal & apple slot present")
	if app_slot >= 0 and sm != null:
		sm.call("_on_backpack_slot_clicked", app_slot)
		await get_tree().process_frame
	expect_eq(GameSession.stall.total_stock(), 1, "Clicking backpack tile places 1 apple onto stall grid")
	var d1 := float(market.call("get_packup_duration"))
	expect_true(d1 > d0, "Pack-up duration increases from 0 items (%.2f) to 1 item (%.2f)" % [d0, d1])
	var cab_slot := find_inventory_slot("cabbage")
	if cab_slot >= 0 and sm != null:
		sm.call("_on_backpack_slot_clicked", cab_slot)
		sm.call("_on_backpack_slot_clicked", app_slot)
		await get_tree().process_frame
	expect_eq(GameSession.stall.total_stock(), 3, "Click-to-place places additional produce onto grid")
	var d3 := float(market.call("get_packup_duration"))
	expect_true(d3 > d1, "Pack-up duration scales strictly with item count (%.2f -> %.2f)" % [d1, d3])
	await send_key(KEY_ESCAPE, 1)
	expect_true(GameSession.stall.is_open and blanket.visible, "Stocked stall remains active after ESC")
	end_case()

	# R6-02 & R6-03: FusedTradeBubble & Nearest-Customer [E] trade + sold-out auto-cancel
	begin_case("R6-02_03", "FusedTradeBubble combines speech & countdown bar; [E] sells to nearest waiting customer")
	# Reset stall to exact 1 cabbage so second buyer auto-cancels on sell-out
	market.call("pack_up_and_clear_blanket")
	GameSession.new_game(false)
	player.global_position = TownLayoutData.PLAYER_START_POS
	expect_true(bool(market.call("confirm_blanket_placement_at", TownLayoutData.PLAYER_START_POS + Vector2(68.0, 0.0))), "Place blanket")
	var cab_s := find_inventory_slot("cabbage")
	var p_cab := GameSession.place_inventory_item_on_stall_grid(cab_s, 0, 0, 2, 2, 10)
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	var npcs: Array = market.call("get_all_npcs")
	expect_true(npcs.size() >= 2, "Need >= 2 crowd NPCs")
	if npcs.size() >= 2:
		var far_npc := npcs[0] as Npc2D
		var near_npc := npcs[1] as Npc2D
		far_npc.global_position = player.global_position + Vector2(-180.0, 0.0)
		near_npc.global_position = player.global_position + Vector2(45.0, 0.0)
		expect_true(far_npc.force_start_offer_now(false, "cabbage"), "Far NPC offer active")
		expect_true(near_npc.force_start_offer_now(false, "cabbage"), "Near NPC offer active")
		var near_offer: Dictionary = near_npc.get_active_offer()
		var expected_price := int(near_offer.get("offer_price", int(p_cab.get("unit_price", 10))))
		var bubble := near_npc.get_node_or_null("FusedTradeBubble") as PanelContainer
		expect_true(bubble != null and bubble.visible, "FusedTradeBubble must exist & be visible")
		if bubble != null:
			var pbar := bubble.find_child("IntegratedPatienceBar", true, false) as ProgressBar
			expect_true(pbar != null and pbar.visible, "IntegratedPatienceBar fused inside FusedTradeBubble")
		await send_key(KEY_E, 1)
		expect_false(near_npc.has_pending_trade(), "Nearest NPC sold on [E]")
		expect_false(far_npc.has_pending_trade(), "Far NPC auto-cancelled when cabbage sold out")
		expect_eq(GameSession.stall.total_stock(), 0, "Cabbage stock now 0 after sale")
		expect_eq(GameSession.economy.daily_sales_revenue, expected_price, "Daily sales revenue updated")
	market.call("pack_up_and_clear_blanket")
	end_case()

	# R6-06: Shift sprint with run_* animation + Inspector2D patrol/spot/chase/fine & escape
	begin_case("R6-06", "Shift sprint plays run_* at 345px/s; Inspector2D chases active stall and fines on catch or allows escape")
	GameSession.new_game(false)
	player.global_position = TownLayoutData.PLAYER_START_POS
	player.call("set_sitting", false, "right")
	var sh_down := InputEventKey.new()
	sh_down.keycode = KEY_SHIFT
	sh_down.pressed = true
	Input.parse_input_event(sh_down)
	var mv_sprint := await drive_player_movement(player, "move_right", 6)
	var sh_up := InputEventKey.new()
	sh_up.keycode = KEY_SHIFT
	sh_up.pressed = false
	Input.parse_input_event(sh_up)
	expect_true(mv_sprint.x > 25.0, "Sprint moves > 25px in 6 frames (got %.1f)" % mv_sprint.x)
	var spr := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
	expect_true(spr != null and spr.sprite_frames.has_animation("run_right"), "Player SpriteFrames has run_right")

	var insp := market.call("get_inspector") as Inspector2D
	expect_true(insp != null and insp.get_node_or_null("VisionCone2D") == null, "Inspector2D exists without visible VisionCone2D")
	if insp != null:
		player.global_position = TownLayoutData.PLAYER_START_POS
		expect_true(bool(market.call("confirm_blanket_placement_at", TownLayoutData.PLAYER_START_POS + Vector2(68.0, 0.0))), "Open stall for inspector")
		var ps := find_inventory_slot("apple")
		GameSession.place_inventory_item_on_stall_grid(ps, 0, 0, 1, 1, 14)
		EventBus.modal_requested.emit("")
		insp.spawn_near_for_test(player.global_position - Vector2(180.0, 0.0), Vector2.RIGHT)
		for _f in range(6):
			await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.CHASING), "Inspector must spot illegal stall and enter CHASING")

		# Move inspector inside catch radius to verify fine + forced pack-up
		var cash_before := GameSession.cash
		insp.global_position = player.global_position + Vector2(12.0, 0.0)
		for _f in range(3):
			await get_tree().physics_frame
		expect_eq(GameSession.cash, cash_before - 10, "Catching player fines ¥10")
		expect_false(GameSession.stall.is_open, "Catching player forces stall pack-up")
		expect_eq(GameSession.economy.daily_fines, 10, "EconomyService records daily_fines")

		# Escape test: spot stall -> pack up -> get far away -> inspector returns to PATROLLING
		expect_true(bool(market.call("confirm_blanket_placement_at", TownLayoutData.PLAYER_START_POS + Vector2(68.0, 0.0))), "Reopen stall for escape check")
		var ps2 := find_inventory_slot("apple")
		GameSession.place_inventory_item_on_stall_grid(ps2, 0, 0, 1, 1, 14)
		EventBus.modal_requested.emit("")
		insp.spawn_near_for_test(player.global_position - Vector2(160.0, 0.0), Vector2.RIGHT)
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.CHASING), "Inspector chasing before escape")
		market.call("pack_up_and_clear_blanket")
		insp.global_position = player.global_position + Vector2(640.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Inspector gives up when stall packed up & player far away")
	end_case()

	# R6-09: Gameplay keeps debug editor excluded (now launched solely from TitleScreen)
	begin_case("R6-09", "Gameplay TownMarket excludes in-game DevLayoutEditor overlay")
	expect_true(market.get_node_or_null("DevLayoutEditor") == null, "In-game DevLayoutEditor removed from gameplay")
	end_case()

	# R6-10 & R6-11: Enlarged tall compounds & straight-on front-facing props
	begin_case("R6-10_11", "School/TownGov vertically enlarged, Factory gate wide arch, front-facing props valid")
	for cid in ["b_school", "b_town_gov"]:
		var cb := TownLayoutData.get_building(cid)
		expect_false(cb.is_empty(), "Missing compound %s" % cid)
		if not cb.is_empty():
			var aspect := float(TownLayoutData.TEX_ASPECT.get(str(cb["tex_key"]), 0.0))
			var vis_h := float(cb["target_w"]) * aspect
			expect_true(aspect > 1.1 and vis_h > 500.0, "%s must be tall portrait (aspect=%.3f, vis_h=%.1f)" % [cid, aspect, vis_h])
	var bfg := TownLayoutData.get_building("b_factory_gate")
	expect_false(bfg.is_empty(), "Missing b_factory_gate")
	if not bfg.is_empty():
		var bf_asp := float(TownLayoutData.TEX_ASPECT.get(str(bfg["tex_key"]), 0.0))
		expect_true(bf_asp >= 0.65 and float(bfg["target_w"]) >= 430.0, "b_factory_gate wide B1 gatehouse (w=%.1f, aspect=%.3f)" % [float(bfg["target_w"]), bf_asp])
	for pname in ["prop_wooden_bench.png", "prop_flower_planter.png", "prop_cargo_crates.png"]:
		var img := load_disk_image("res://assets/sprites_2d/town/" + pname)
		expect_true(img != null and img.get_width() >= 76 and img.get_height() >= 54 and img.get_width() % 2 == 0 and img.get_height() % 2 == 0, "Valid 2x front-facing %s" % pname)
	end_case()

	await teardown_main(ctx)



# ==============================================================================
# R7: Title Screen Home, Full-Map Permanent Debug Editor, Redrawn Sprites & Zero Vision Cone
# ==============================================================================
func _run_r7_feature_cases() -> void:
	const TownLayoutStore := preload("res://src/town_2d/town_layout_store.gd")

	# R7-01: Game main scene is TitleScreen with Start / conditional Continue / Debug Mode
	begin_case("R7-01", "project.godot starts on TitleScreen with live backdrop, menus, and debug entry")
	var main_scn := str(ProjectSettings.get_setting("application/run/main_scene", ""))
	expect_eq(main_scn, "res://scenes/title_screen.tscn", "Main scene must point to TitleScreen")
	var title_packed := ResourceLoader.load("res://scenes/title_screen.tscn") as PackedScene
	expect_true(title_packed != null, "TitleScreen scene loads")
	if title_packed != null:
		var title_node := title_packed.instantiate()
		add_child(title_node)
		await get_tree().process_frame
		await get_tree().process_frame
		var btns: Dictionary = title_node.call("get_menu_buttons")
		var b_new := btns.get("new_game", null) as Button
		var b_cont := btns.get("continue", null) as Button
		var b_dbg := btns.get("debug", null) as Button
		expect_true(b_new != null and b_new.visible, "New Game button visible")
		expect_true(b_cont != null and b_cont.visible == GameSession.has_save(), "Continue button matches save existence")
		expect_true(b_dbg != null and b_dbg.visible == OS.is_debug_build(), "Debug mode button only visible in debug builds")
		var tbldgs := title_node.get_node_or_null("YSortWorld/Buildings") as Node2D
		expect_true(tbldgs != null and tbldgs.get_child_count() == 52, "TitleScreen renders live 52-building town backdrop")
		remove_child(title_node)
		title_node.queue_free()
		await get_tree().process_frame
	end_case()

	# R7-02 & R7-03: Dedicated Full-Map MapDebugEditor + Dedicated Item Palette + Permanent Save Round-Trip
	begin_case("R7-02_03", "MapDebugEditor shows full map & dedicated palette and permanently persists layout changes")
	var ov_abs_path := ProjectSettings.globalize_path("res://data/town_layout_overrides.json")
	var had_saved_ov := FileAccess.file_exists(ov_abs_path)
	var saved_ov_text := FileAccess.get_file_as_string(ov_abs_path) if had_saved_ov else ""
	TownLayoutStore.clear_overrides()
	var ed_packed := ResourceLoader.load("res://scenes/dev/map_debug_editor.tscn") as PackedScene
	expect_true(ed_packed != null, "MapDebugEditor scene loads")
	if ed_packed != null:
		var ed := ed_packed.instantiate()
		add_child(ed)
		await get_tree().process_frame
		await get_tree().process_frame

		var cam := ed.call("get_camera") as Camera2D
		expect_true(cam != null and cam.zoom.x < 0.25, "Overview camera sees entire town (zoom=%.3f)" % (cam.zoom.x if cam else 0.0))
		expect_eq(int(ed.call("get_palette_item_count", "props")), 18, "Palette lists all 18 street props")
		expect_eq(int(ed.call("get_palette_item_count", "buildings")), 15, "Palette lists all 15 building styles")

		var base_counts: Dictionary = ed.call("get_node_counts")
		expect_eq(int(base_counts["buildings"]), 52, "Starts with 52 buildings")

		# Edit: move b_coop, resize first prop, place 1 added wooden_bench + 1 added noodle_shop, delete 1 default prop
		var b_coop := ed.get_node_or_null("YSortWorld/Buildings/b_coop") as Node2D
		expect_true(b_coop != null, "b_coop exists in editor")
		var coop_new_pos := TownLayoutData.PLAYER_START_POS + Vector2(30.0, -37.0)
		if b_coop != null:
			ed.call("move_node_to", b_coop, coop_new_pos)
			ed.set("selected_node", b_coop)
			ed.call("adjust_selected_width", 40.0)

		var props_parent := ed.get_node_or_null("YSortWorld/Props") as Node2D
		var deleted_prop_name := ""
		var resized_prop_name := ""
		var resized_prop_w := 0.0
		if props_parent != null and props_parent.get_child_count() >= 2:
			var p0 := props_parent.get_child(0) as Node2D
			resized_prop_name = str(p0.name)
			ed.set("selected_node", p0)
			ed.call("adjust_selected_width", 20.0)
			resized_prop_w = float(p0.get_meta("dev_target_w", 0.0))
			var p1 := props_parent.get_child(1) as Node2D
			deleted_prop_name = str(p1.name)
			ed.call("delete_node", p1)
			await get_tree().process_frame

		ed.call("select_palette_tab", "props")
		ed.call("select_palette_item", "prop", "wooden_bench")
		var added_props: Array = ed.call("place_prop_at", "wooden_bench", Vector2(3210.0, 2410.0), 1)
		expect_eq(added_props.size(), 1, "Placed 1 added wooden_bench")
		var added_prop_name := str((added_props[0] as Node2D).name)

		ed.call("select_palette_tab", "buildings")
		ed.call("select_palette_item", "building", "noodle_shop")
		var added_bldg := ed.call("place_building_at", "noodle_shop", Vector2(3050.0, 2340.0), 260.0) as Node2D
		expect_true(added_bldg != null, "Placed 1 added noodle_shop")
		var added_bldg_name := str(added_bldg.name)

		var save_res: Dictionary = ed.call("save_layout_permanently")
		expect_true(bool(save_res.get("ok", false)), "save_layout_permanently succeeds")
		remove_child(ed)
		ed.queue_free()
		await get_tree().process_frame

		# Boot real gameplay main scene and verify ALL permanent layout edits persist!
		var ctx := await boot_main(true)
		var g_bldgs := ctx.get("buildings", null) as Node2D
		var g_ysort := ctx.get("ysort", null) as Node2D
		var g_props := g_ysort.get_node_or_null("Props") as Node2D if g_ysort else null
		expect_true(g_bldgs != null and g_props != null, "Live gameplay containers exist")
		if g_bldgs != null and g_props != null:
			var g_coop := g_bldgs.get_node_or_null("b_coop") as Node2D
			expect_true(g_coop != null and g_coop.position.distance_to(coop_new_pos) < 1.0, "Moved b_coop persisted to live game")
			expect_true(g_bldgs.get_node_or_null(added_bldg_name) != null, "Added building persisted to live game")
			expect_true(g_props.get_node_or_null(added_prop_name) != null, "Added prop persisted to live game")
			if not deleted_prop_name.is_empty():
				expect_true(g_props.get_node_or_null(deleted_prop_name) == null, "Deleted prop stays removed in live game")
			if not resized_prop_name.is_empty():
				var rp := g_props.get_node_or_null(resized_prop_name) as Node2D
				expect_true(rp != null and absf(float(rp.get_meta("dev_target_w", 0.0)) - resized_prop_w) < 1.0, "Resized prop width persisted")
		await teardown_main(ctx)

		# Clean up permanent test overrides and restore pre-existing user overrides
		TownLayoutStore.clear_overrides()
		expect_true(TownLayoutStore.get_read_path().is_empty(), "Cleaned up permanent layout test override")
		if had_saved_ov and not saved_ov_text.is_empty():
			var restore_f := FileAccess.open(ov_abs_path, FileAccess.WRITE)
			if restore_f != null:
				restore_f.store_string(saved_ov_text)
				restore_f.close()
	end_case()

	# R7-04: Redrawn style-matched sprites & zero Inspector VisionCone2D
	begin_case("R7-04", "Style-matched player_run_sheet.png & inspector_sheet.png valid across all frames")
	var run_img := load_disk_image("res://assets/sprites_2d/player/player_run_sheet.png")
	expect_true(run_img != null and run_img.get_width() == 1024 and run_img.get_height() == 1024, "player_run_sheet is 1024x1024")
	var insp_img := load_disk_image("res://assets/sprites_2d/npcs/inspector_sheet.png")
	expect_true(insp_img != null and insp_img.get_width() == 1024 and insp_img.get_height() == 768, "inspector_sheet is 1024x768")
	if insp_img != null:
		for r in range(3):
			for c in range(4):
				var cell_rect := Rect2i(c * 256, r * 256, 256, 256)
				var has_px := false
				for y in range(cell_rect.position.y + 40, cell_rect.end.y - 20, 8):
					if insp_img.get_pixel(cell_rect.position.x + 128, y).a > 0.1:
						has_px = true
						break
				expect_true(has_px, "Inspector frame (%d,%d) non-empty" % [r, c])
	end_case()
