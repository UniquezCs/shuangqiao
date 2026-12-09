extends "res://tests/e2e/overhaul_e2e_base.gd"
## Tier 4 Overhaul E2E Suite: 7 Realistic End-to-End Application Scenarios (OT4-01 .. OT4-07).


func _ready() -> void:
	init_suite("test_overhaul_tier4")
	call_deferred("_run_all")


func _run_all() -> void:
	await _run_ot4_01()
	await _run_ot4_02()
	await _run_ot4_03()
	await _run_ot4_04()
	await _run_ot4_05()
	await _run_ot4_06()
	await _run_ot4_07()
	finish_overhaul_suite()


func _place_in_hotbar(item_id: String, target_slot: int, qty: int = 1) -> int:
	var cur := find_inventory_slot(item_id)
	if cur < 0:
		GameSession.inventory.add_item(item_id, qty)
		cur = find_inventory_slot(item_id)
	if cur >= 0 and cur != target_slot:
		GameSession.inventory.swap_slots(cur, target_slot)
		EventBus.inventory_changed.emit()
		return target_slot
	return cur


# OT4-01: Full Day 1 Morning-to-Night Production Loop
func _run_ot4_01() -> void:
	begin_case("OT4-01", "Full Day 1 Morning-to-Night Production Loop")
	expect_true(ResourceLoader.exists("res://scenes/title_screen.tscn"), "title_screen.tscn exists")
	if ResourceLoader.exists("res://scenes/title_screen.tscn"):
		var tp := ResourceLoader.load("res://scenes/title_screen.tscn") as PackedScene
		var tn := tp.instantiate()
		add_child(tn)
		await get_tree().process_frame
		await get_tree().process_frame
		expect_eq(str(AudioManager.get("current_bgm")), "title", "TitleScreen BGM active")
		remove_child(tn)
		tn.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame

	var ctx := await boot_story_main(false)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	expect_true(bool(ui.call("is_intro_open")), "Intro slides open on Day 1 start")
	for _i in range(3):
		await send_key(KEY_E, 1)
	expect_false(bool(ui.call("is_intro_open")), "Intro slides finished")
	expect_eq(str(AudioManager.get("current_bgm")), "house", "House BGM active")

	var house_ctrl := main_node.call("get_active_map") as Node
	expect_true(house_ctrl.get_node_or_null("YSortWorld/FatherNPC") != null, "FatherNPC in House")
	var daughter := find_daughter_npc(house_ctrl)
	expect_true(daughter != null, "DaughterNPC in House")
	var h_player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	var exit_area := house_ctrl.get_node_or_null("Area_exit_yard") as Node2D
	expect_true(h_player != null and exit_area != null, "House player and exit area exist")
	if h_player != null and exit_area != null:
		h_player.global_position = exit_area.global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "home_yard", "Exited to home_yard")
	expect_eq(str(AudioManager.get("current_bgm")), "home_yard", "HomeYard BGM active")

	var yard := main_node.call("get_active_map") as Node
	var y_player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and y_player != null, "HomeYard and Player loaded")
	if yard != null and y_player != null:
		GameSession.inventory.add_item("peach_seed", 2)
		GameSession.inventory.add_item("fertilizer", 2)
		var s_hoe := _place_in_hotbar("hoe", 0)
		var s_pseed := _place_in_hotbar("peach_seed", 1)
		var s_wat := _place_in_hotbar("watering_can", 2)
		var s_fert := _place_in_hotbar("fertilizer", 3)
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(y_player, cpos + Vector2(0.0, 26.0))
		var spos := world_to_screen(yard, cpos)
		await send_key(KEY_1 + s_hoe, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		await send_key(KEY_1 + s_pseed, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		await send_key(KEY_1 + s_wat, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		await send_key(KEY_1 + s_fert, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		var plot := GameSession.farm.get_plot(Vector2i(0, 0))
		expect_eq(str(plot.get("crop_id", "")), "peach", "Planted peach via right-click")
		expect_true(bool(plot.get("watered", false)) and bool(plot.get("fertilized", false)), "Watered and fertilized via right-click")

		# Sprint & eat fruit
		Input.action_press("sprint")
		Input.action_press("move_right")
		for _f in range(25):
			await get_tree().physics_frame
		Input.action_release("move_right")
		Input.action_release("sprint")
		var s_app := _place_in_hotbar("apple", 4)
		var st_before := GameSession.stamina.current
		await send_key(KEY_1 + s_app, 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_true(GameSession.stamina.current >= st_before, "Fruit eaten via right-click")
		expect_eq(AudioManager.last_sfx_played, "eat", "eat SFX triggered")

	# TownMarket wholesale + stall + sale + packup
	var market := await switch_map(main_node, "town_market", "from_home")
	expect_eq(str(AudioManager.get("current_bgm")), "town_market", "TownMarket BGM active")
	GameSession.add_cash(80)
	expect_true(bool(GameSession.buy_shop_item("study_book", 1).get("ok", false)), "Bought study_book")
	var m_player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D if market else null
	if m_player != null:
		m_player.global_position = TownLayoutData.PLAYER_START_POS
		await get_tree().physics_frame
	ctx["market"] = market
	ctx["player"] = m_player
	expect_true(await open_empty_stall_via_r(ctx), "Opened stall in town_market")
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("apple"), 0, 0, 1, 1, 12)
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
	var npcs: Array = market.call("get_all_npcs") if market else []
	expect_true(not npcs.is_empty(), "Crowd NPCs present")
	if not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		npc.force_start_offer_now(false, "apple")
		AudioManager.last_sfx_played = ""
		await send_key(KEY_E, 1)
		expect_eq(AudioManager.last_sfx_played, "coin", "Sale triggers coin SFX")
	AudioManager.last_sfx_played = ""
	await hold_r_to_pack_up(ctx)
	expect_eq(AudioManager.last_sfx_played, "packup", "Packup triggers packup SFX")

	var house2 := await switch_map(main_node, "house", "from_yard")
	var hp2 := house2.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house2 else null
	var bed := house2.get_node_or_null("Area_bed") as Node2D if house2 else null
	expect_true(hp2 != null and bed != null, "House2 player and Area_bed present")
	if hp2 != null and bed != null:
		hp2.global_position = bed.global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
		AudioManager.last_sfx_played = ""
		await send_key(KEY_E, 1)
		expect_eq(AudioManager.last_sfx_played, "abacus", "Sleep triggers abacus SFX")
		expect_eq(GameSession.clock.day, 2, "Day advanced to 2")
	await teardown_main_clean(ctx)
	end_case()


# OT4-02: 10-Fruit Cultivation, Harvest & Market Stall Portfolio
func _run_ot4_02() -> void:
	begin_case("OT4-02", "10-Fruit Cultivation, Harvest & Market Stall Portfolio")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var y_player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and y_player != null, "HomeYard and Player loaded")
	if yard != null and y_player != null:
		var s_hoe := _place_in_hotbar("hoe", 0)
		var s_wat := _place_in_hotbar("watering_can", 1)
		var s_fert := _place_in_hotbar("fertilizer", 2, 10)
		var s_sickle := _place_in_hotbar("sickle", 3)
		for i in range(ALL_FRUIT_IDS.size()):
			var fid := ALL_FRUIT_IDS[i]
			var cell := Vector2i(i % 8, i / 8)
			var cpos := HomeYardLayoutData.get_cell_world_pos(cell)
			await snap_player_to(y_player, cpos + Vector2(0.0, 26.0))
			var spos := world_to_screen(yard, cpos)
			await send_key(KEY_1 + s_hoe, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			var s_seed := _place_in_hotbar(fid + "_seed", 4, 1)
			await send_key(KEY_1 + s_seed, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			await send_key(KEY_1 + s_wat, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			await send_key(KEY_1 + s_fert, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		for _d in range(10):
			for i in range(ALL_FRUIT_IDS.size()):
				GameSession.farm.water(Vector2i(i % 8, i / 8))
			GameSession.farm.advance_day()
		GameSession.stamina.reset_morning()
		EventBus.stamina_changed.emit(GameSession.stamina.current, GameSession.stamina.max_stamina)
		EventBus.farm_changed.emit()
		await get_tree().process_frame

		var seen_crop_tex := {}
		for i in range(ALL_FRUIT_IDS.size()):
			var cell := Vector2i(i % 8, i / 8)
			expect_eq(str(GameSession.farm.get_plot(cell).get("state", "")), "mature", "%s mature" % ALL_FRUIT_IDS[i])
			var csp := yard.get_node_or_null("YSortWorld/FarmCrops/Crop_%d_%d/CropSprite" % [cell.x, cell.y]) as Sprite2D
			if csp != null and csp.texture != null:
				seen_crop_tex[csp.texture.resource_path] = true
		expect_eq(seen_crop_tex.size(), 10, "10 distinct mature fruit crop sprites rendered")

		await send_key(KEY_1 + s_sickle, 1)
		for i in range(ALL_FRUIT_IDS.size()):
			var cell := Vector2i(i % 8, i / 8)
			var cpos := HomeYardLayoutData.get_cell_world_pos(cell)
			await snap_player_to(y_player, cpos + Vector2(0.0, 26.0))
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_eq(AudioManager.last_sfx_played, "harvest", "Harvest %s fires harvest SFX" % ALL_FRUIT_IDS[i])

	var market := await switch_map(main_node, "town_market", "from_home")
	var m_player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D if market else null
	if m_player != null:
		m_player.global_position = TownLayoutData.PLAYER_START_POS
		await get_tree().physics_frame
	ctx["market"] = market
	ctx["player"] = m_player
	expect_true(await open_empty_stall_via_r(ctx), "Open StallModal")
	for fid in ["peach", "persimmon", "orange", "plum"]:
		GameSession.auto_place_inventory_item_on_stall(find_inventory_slot(fid))
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
	var cash_before := GameSession.cash
	var npcs: Array = market.call("get_all_npcs") if market else []
	expect_true(not npcs.is_empty(), "Crowd NPCs present")
	if not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		expect_true(npc.force_start_offer_now(false, "peach"), "Customer offer started for peach")
		await send_key(KEY_E, 1)
	expect_true(GameSession.cash > cash_before, "Cash increased after fruit sale")
	var rev_lbl := ui.get_node_or_null("LedgerHUD/VBox/MoneyRow/RevenueLabel") as Label
	expect_true(rev_lbl != null and rev_lbl.text.begins_with("今日收入 ¥") and GameSession.economy.daily_sales_revenue > 0,
		"LedgerHUD 今日收入 ¥ updated")
	await teardown_main_clean(ctx)
	end_case()


# OT4-03: Inspector Chase, Run Animation & Tactical Escape
func _run_ot4_03() -> void:
	begin_case("OT4-03", "Inspector Chase, Run Animation & Tactical Escape")
	var ctx := await boot_main(true)
	var market := ctx["market"] as Node
	var ui := ctx["ui"] as Node
	var player := ctx["player"] as CharacterBody2D
	expect_true(await open_empty_stall_via_r(ctx), "Open stall")
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("apple"), 0, 0, 1, 1, 12)
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
	var insp := market.call("get_inspector") as Inspector2D if market else null
	expect_true(insp != null and player != null, "Inspector2D and Player present")
	if insp != null and player != null:
		var escaped_sig := [false]
		var ecb := func(_i: Inspector2D) -> void: escaped_sig[0] = true
		insp.chase_ended_escaped.connect(ecb)
		insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
		insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-290.0, 95.0), Vector2.RIGHT)
		player.global_position = TownLayoutData.PLAYER_START_POS + Vector2(160.0, 95.0)
		expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Starts PATROLLING")
		AudioManager.last_sfx_played = ""
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.CHASING), "Enters CHASING")
		expect_eq(AudioManager.last_sfx_played, "whistle", "whistle SFX fired")
		expect_true(str(insp.sprite.animation).begins_with("run_"), "CHASING plays run_*")
		AudioManager.last_sfx_played = ""
		await hold_r_to_pack_up(ctx)
		expect_eq(AudioManager.last_sfx_played, "packup", "packup SFX fired")
		GameSession.stamina.current = 100.0
		Input.action_press("sprint")
		Input.action_press("move_right")
		for _f in range(260):
			await get_tree().physics_frame
			if escaped_sig[0]:
				break
		Input.action_release("move_right")
		Input.action_release("sprint")
		expect_true(escaped_sig[0], "chase_ended_escaped fired")
		expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Returned to PATROLLING")
		expect_true(str(insp.sprite.animation).begins_with("walk_"), "Resumed walk_*")
		expect_true(GameSession.economy.lifetime_inspector_escapes >= 1, "lifetime_inspector_escapes >= 1")
		if insp.chase_ended_escaped.is_connected(ecb):
			insp.chase_ended_escaped.disconnect(ecb)
	await teardown_main_clean(ctx)
	end_case()


# OT4-04: Daughter Progression, Gifting & Day 5-7 Household Milestone
func _run_ot4_04() -> void:
	begin_case("OT4-04", "Daughter Progression, Gifting & Day 5-7 Household Milestone")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	GameSession.add_cash(160)
	await switch_map(main_node, "town_market", "from_home")
	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	var shop_m := get_shop_modal(ui)
	expect_true(shop_m != null, "ShopModal exists")
	if shop_m != null:
		var stexts := collect_all_label_texts(shop_m)
		expect_true(string_array_contains_any(stexts, "女儿"), "ShopModal mentions 女儿")
	expect_true(bool(GameSession.buy_shop_item("study_book", 1).get("ok", false)), "Bought study_book")
	expect_true(bool(GameSession.buy_shop_item("cassette_tape", 1).get("ok", false)), "Bought cassette_tape")
	EventBus.modal_requested.emit("")
	await get_tree().process_frame

	var house_ctrl := await switch_map(main_node, "house", "from_yard")
	var player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var daughter := find_daughter_npc(house_ctrl)
	expect_true(player != null and daughter != null, "DaughterNPC present in House")
	if player != null and daughter != null:
		for _g in range(2):
			move_father_away_from(house_ctrl, daughter.global_position)
			player.global_position = daughter.global_position + Vector2(0.0, 18.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			AudioManager.last_sfx_played = ""
			await send_key(KEY_E, 1)
			expect_eq(AudioManager.last_sfx_played, "coin", "Gift triggers coin SFX")
			var port_tr := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/Portrait") as TextureRect
			expect_true(port_tr != null and port_tr.texture != null and port_tr.texture.resource_path.ends_with("portrait_daughter.png"),
				"Portrait is portrait_daughter.png")
			await send_key(KEY_E, 1)
	var gs: Variant = house_ctrl.get("_gift_sprites") if house_ctrl else null
	expect_true(gs is Dictionary, "_gift_sprites exists")
	if gs is Dictionary:
		var bsp := (gs as Dictionary).get("study_book", null) as Sprite2D
		var tsp := (gs as Dictionary).get("cassette_tape", null) as Sprite2D
		expect_true(bsp != null and bsp.visible, "study_book on desk")
		expect_true(tsp != null and tsp.visible, "cassette_tape on desk")

	EventBus.modal_requested.emit("ledger")
	await get_tree().process_frame
	var lm := ui.get_node_or_null("HomeLedgerModal") as Control
	expect_true(lm != null, "HomeLedgerModal exists")
	if lm != null:
		var ltexts := collect_all_label_texts(lm)
		expect_true(string_array_contains_any(ltexts, "女儿"), "Ledger uses 女儿")
		expect_false(string_array_contains_any(ltexts, "妹妹") or string_array_contains_any(ltexts, "小芸"), "Ledger free of legacy sister")
	EventBus.modal_requested.emit("")
	await get_tree().process_frame

	GameSession.clock.day = 5
	var cash_pre5 := GameSession.cash
	var sum5 := GameSession.sleep_and_advance_day()
	expect_eq(str((sum5.get("bill_outcome", {}) as Dictionary).get("branch", "")), "paid", "Day 5 bill paid")
	expect_eq(GameSession.cash, cash_pre5 - 60, "¥60 deducted on Day 5")
	EventBus.modal_requested.emit("")
	await get_tree().process_frame

	GameSession.clock.day = 7
	var sum7 := GameSession.sleep_and_advance_day()
	await get_tree().process_frame
	expect_true(sum7.has("slice_report"), "Day 7 emits slice_report")
	var dm := ui.call("get_summary_modal") as Control
	expect_true(dm != null, "DailySummaryModal exists")
	if dm != null:
		var dtexts := collect_all_label_texts(dm)
		expect_true(string_array_contains_any(dtexts, "女儿"), "DailySummaryModal uses 女儿")
		expect_false(string_array_contains_any(dtexts, "妹妹") or string_array_contains_any(dtexts, "小芸"), "DailySummaryModal free of legacy sister")
	await teardown_main_clean(ctx)
	end_case()


# OT4-05: 4-Zone Exploration, WorldMapModal & Day 4 Rain / Day 6 School Rush
func _run_ot4_05() -> void:
	begin_case("OT4-05", "4-Zone Exploration, WorldMapModal & Day 4 Rain / Day 6 School Rush")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node

	for z in ["house", "home_yard", "mountain", "town_market"]:
		var map_node := main_node.call("get_active_map") as Node if z == "house" else await switch_map(main_node, z, "default")
		expect_eq(str(AudioManager.get("current_bgm")), z, "BGM matches %s" % z)
		if z == "mountain" and map_node != null:
			expect_true(find_prop_nodes_in_scene(map_node).size() >= 10, "Mountain props present")
			var f_res := GameSession.forage_spot("spot_1", "chestnut", 1, 2)
			expect_true(bool(f_res.get("ok", false)), "Foraged chestnut in mountain")
		await send_key(KEY_M, 1)
		var wm := ui.call("get_world_map_modal") as Control
		expect_true(wm != null and wm.visible and discover_world_map_png_paths(wm).size() >= 1,
			"WorldMapModal pixel assets present in %s" % z)
		await send_key(KEY_M, 1)

	# Day 4 Rain
	GameSession.clock.day = 3
	GameSession.farm.till(Vector2i(0, 0))
	GameSession.farm.plant(Vector2i(0, 0), "cabbage")
	GameSession.sleep_and_advance_day()
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	expect_eq(GameSession.clock.day, 4, "Day 4")
	expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("watered", false)), "Day 4 auto-waters crops")
	expect_eq(AudioManager.current_ambient, "rain", "Day 4 rain ambient active")

	# Day 6 School Rush
	GameSession.clock.day = 6
	await send_key(KEY_M, 1)
	var wm6 := ui.call("get_world_map_modal") as Control
	var canvas6: Control = wm6.get("_canvas") as Control if wm6 else null
	expect_true(canvas6 != null and str(canvas6.get("hotspot_zone")) == "school", "Day 6 school hotspot on WorldMapModal")
	await send_key(KEY_M, 1)
	var market := main_node.call("get_active_map") as Node
	var cm := market.get("_crowd_manager") as CrowdManager if market else null
	expect_true(cm != null, "CrowdManager present on TownMarket")
	if cm != null:
		var fc: Variant = cm.get("_frames_cache")
		expect_true(fc is Dictionary and (fc as Dictionary).size() == 8, "CrowdManager has all 8 archetypes")
	await teardown_main_clean(ctx)
	end_case()


# OT4-06: Complete Asset & UI Production Polish Gate
func _run_ot4_06() -> void:
	begin_case("OT4-06", "Complete Asset & UI Production Polish Gate")
	var dirs := [
		"res://assets/sprites_2d/items",
		"res://assets/sprites_2d/farm",
		"res://assets/sprites_2d/town",
		"res://assets/sprites_2d/town/tiles",
		"res://assets/sprites_2d/maps/tiles",
		"res://assets/sprites_2d/house",
		"res://assets/sprites_2d/yard",
		"res://assets/sprites_2d/mountain",
		"res://assets/sprites_2d/npcs",
		"res://assets/sprites_2d/portraits",
		"res://assets/sprites_2d/ui",
	]
	var total_checked := 0
	for d in dirs:
		for p in list_dir_pngs(d):
			check_pixel_art_png(p, true, 32)
			total_checked += 1
	expect_false(FileAccess.file_exists(ProjectSettings.globalize_path("res://assets/sprites_2d/npcs/sister_sheet.png")), "Legacy sister_sheet.png removed")
	expect_false(FileAccess.file_exists(ProjectSettings.globalize_path("res://assets/sprites_2d/npcs/sister_sprite_frames.tres")), "Legacy sister_sprite_frames.tres removed")
	expect_false(FileAccess.file_exists(ProjectSettings.globalize_path("res://assets/sprites_2d/portraits/portrait_sister.png")), "Legacy portrait_sister.png removed")
	expect_true(total_checked >= 120, "Audited >= 120 non-protagonist PNGs (got %d)" % total_checked)
	for p in list_dir_pngs("res://assets/sprites_2d/player"):
		if p.ends_with("_sheet.png"):
			check_pixel_art_png(p, true, 32)
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	for p_name in ["LedgerHUD", "DialogueCard"]:
		var ctrl := ui.get_node_or_null(p_name) as Control
		expect_true(ctrl != null and ctrl.get_theme_stylebox("panel") is StyleBoxTexture, "%s uses StyleBoxTexture" % p_name)
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	var gvs := find_nodes_by_script(bp, BackpackGridView)
	expect_true(not gvs.is_empty() and (gvs[0] as Control).get_theme_stylebox("panel") is StyleBoxFlat,
		"BackpackGridView keeps StyleBoxFlat")
	await teardown_main_clean(ctx)
	end_case()


# OT4-07: Save/Load v2 Continuity Across Overhauled Systems
func _run_ot4_07() -> void:
	begin_case("OT4-07", "Save/Load v2 Continuity Across Overhauled Systems")
	var save_path := "user://test_ot4_07.json"
	GameSession.start_story_new_game()
	GameSession.clock.day = 3
	GameSession.cash = 145
	GameSession.stamina.current = 62.5
	GameSession.inventory.set_hotbar_index(5)
	GameSession.inventory.slots[5] = {"item_id": "peach", "qty": 3}
	GameSession.farm.till(Vector2i(0, 0))
	GameSession.farm.plant(Vector2i(0, 0), "watermelon")
	GameSession.farm.till(Vector2i(1, 0))
	GameSession.farm.plant(Vector2i(1, 0), "loquat")
	GameSession.inventory.add_item("study_book", 1)
	if GameSession.has_method("give_daughter_gift"):
		GameSession.call("give_daughter_gift", "study_book")
	else:
		GameSession.give_sister_gift("study_book")
	expect_true(GameSession.save_game(save_path), "Save v2 succeeds")

	GameSession.new_game(false)
	expect_true(GameSession.load_game(save_path), "Load v2 succeeds")
	expect_eq(GameSession.clock.day, 3, "Day 3 restored")
	expect_eq(GameSession.cash, 145, "Cash 145 restored")
	expect_eq(GameSession.inventory.active_hotbar_index, 5, "Hotbar index 5 restored")
	expect_true(absf(GameSession.stamina.current - 62.5) < 0.05, "Stamina 62.5 restored")

	var ctx := await boot_main(false)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	var house_ctrl := await switch_map(main_node, "house", "from_yard")
	expect_eq(str(AudioManager.get("current_bgm")), "house", "House BGM synced")
	var h_player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var held := find_held_item_sprite(h_player)
	expect_eq(GameSession.inventory.get_active_item_id(), "peach", "Hotbar synced to peach after load")
	expect_true(held != null and not held.visible and held.texture == null,
		"HeldItemSprite stays hidden after load")
	var gs: Variant = house_ctrl.get("_gift_sprites") if house_ctrl else null
	expect_true(gs is Dictionary, "_gift_sprites exists")
	if gs is Dictionary:
		var bsp := (gs as Dictionary).get("study_book", null) as Sprite2D
		expect_true(bsp != null and bsp.visible, "Daughter desk gift synced after load")
	var ledger_time := ui.get_node_or_null("LedgerHUD/VBox/TimeRow/TimeLabel") as Label
	expect_true(ledger_time != null and ledger_time.text.contains("第3天"), "LedgerHUD shows 第3天")

	var yard := await switch_map(main_node, "home_yard", "from_house")
	expect_eq(str(AudioManager.get("current_bgm")), "home_yard", "HomeYard BGM synced")
	expect_true(yard != null, "HomeYard loaded")
	if yard != null:
		var c0 := yard.get_node_or_null("YSortWorld/FarmCrops/Crop_0_0/CropSprite") as Sprite2D
		var c1 := yard.get_node_or_null("YSortWorld/FarmCrops/Crop_1_0/CropSprite") as Sprite2D
		expect_true(c0 != null and c0.visible and c1 != null and c1.visible, "Loaded crops render in HomeYard")

	var abs_save := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	await teardown_main_clean(ctx)
	end_case()
