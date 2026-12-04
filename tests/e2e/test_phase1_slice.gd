extends "res://tests/e2e/e2e_harness.gd"
## Phase 1 Core Vertical Slice E2E Suite (4-zone flow, 15m live clock, stamina, farming, foraging, weather/rumors, 3-choice haggle, Day 5 bill branches, Day 7 report card, audio/portrait assets).


func _ready() -> void:
	init_suite("test_phase1_slice")
	call_deferred("_run_all")


func _boot_story_main() -> Dictionary:
	GameSession.start_story_new_game()
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	var main := packed.instantiate()
	add_child(main)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	var ui := main.get_node_or_null("UILayer") as Node
	return {"main": main, "ui": ui}


func _teardown_story(ctx: Dictionary) -> void:
	var main := ctx.get("main", null) as Node
	if main != null and is_instance_valid(main):
		remove_child(main)
		main.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _run_all() -> void:
	# P1-01: Assets, Story Intro & House Family Scene
	begin_case("P1-01", "Story New Game starts in House with 3-slide IntroOverlay & all Phase 1 portraits/maps/audio")
	var asset_paths := [
		"res://assets/sprites_2d/maps/map_house_interior.png",
		"res://assets/sprites_2d/maps/map_home_yard.png",
		"res://assets/sprites_2d/maps/map_mountain.png",
		"res://assets/sprites_2d/portraits/portrait_father.png",
		"res://assets/sprites_2d/portraits/portrait_daughter.png",
		"res://assets/sprites_2d/portraits/portrait_inspector.png",
		"res://assets/sprites_2d/portraits/portrait_grandma.png",
		"res://assets/sprites_2d/items/chestnut.png",
		"res://assets/sprites_2d/items/study_book.png",
		"res://assets/sprites_2d/items/cassette_tape.png",
		"res://assets/sprites_2d/items/breakfast_bun.png",
		"res://assets/sprites_2d/farm/soil_tilled.png",
		"res://assets/sprites_2d/farm/soil_wet.png",
		"res://assets/sprites_2d/farm/crop_sprout.png",
		"res://assets/sprites_2d/farm/crop_growing.png",
		"res://assets/sprites_2d/farm/crop_mature_veg.png",
		"res://assets/sprites_2d/farm/chestnut_bush.png",
		"res://assets/sprites_2d/maps/tiles/tile_wood_floor.png",
		"res://assets/sprites_2d/maps/tiles/tile_hearth_brick.png",
		"res://assets/sprites_2d/maps/tiles/tile_yard_earth.png",
		"res://assets/sprites_2d/maps/tiles/tile_autumn_grass.png",
		"res://assets/sprites_2d/maps/tiles/tile_mountain_trail.png",
		"res://assets/sprites_2d/house/furn_wooden_bed.png",
		"res://assets/sprites_2d/house/furn_brick_hearth.png",
		"res://assets/sprites_2d/yard/yard_chen_cottage.png",
		"res://assets/sprites_2d/yard/yard_bamboo_fence_h.png",
		"res://assets/sprites_2d/farm/crop_seeds.png",
		"res://assets/sprites_2d/farm/crop_mature_cabbage.png",
		"res://assets/sprites_2d/farm/crop_mature_tomato.png",
		"res://assets/sprites_2d/farm/crop_mature_cucumber.png",
		"res://assets/sprites_2d/farm/crop_mature_potato.png",
		"res://assets/sprites_2d/farm/crop_mature_apple.png",
		"res://assets/sprites_2d/farm/crop_mature_pear.png",
		"res://assets/sprites_2d/farm/crop_mature_banana.png",
		"res://assets/sprites_2d/farm/crop_mature_grape.png",
		"res://assets/sprites_2d/mountain/mtn_maple_tree.png",
		"res://assets/sprites_2d/mountain/mtn_chestnut_full.png",
		"res://assets/sprites_2d/mountain/mtn_chestnut_empty.png",
		"res://assets/sprites_2d/mountain/mtn_timber_bridge.png",
	]
	for ap in asset_paths:
		var img := load_disk_image(ap)
		expect_true(img != null and img.get_width() >= 64, "Asset exists and loads: %s" % ap)

	var ctx := await _boot_story_main()
	var main := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	expect_eq(GameSession.current_map_id, "house", "Story game begins indoors at House")
	expect_true(ui != null and bool(ui.call("is_intro_open")), "IntroOverlay opens on Day 1 start")
	for _i in range(3):
		await send_key(KEY_E, 1)
	expect_false(bool(ui.call("is_intro_open")), "3 intro slides advance and close cleanly")
	var house_ctrl := main.call("get_active_map") as Node
	var h_cam := house_ctrl.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D if house_ctrl else null
	expect_true(house_ctrl.get_node_or_null("BackdropSprite") == null, "House removes legacy blurry BackdropSprite")
	expect_true(house_ctrl.get_node_or_null("HouseGroundLayer") != null and house_ctrl.get_node_or_null("YSortWorld/Props") != null, "House uses modular ground + Y-sorted furniture props")
	expect_true(h_cam != null and absf(h_cam.zoom.x - 1.50) < 0.02, "House camera zoom tuned to 1.50x")
	var father := house_ctrl.get_node_or_null("YSortWorld/FatherNPC") as CharacterBody2D if house_ctrl else null
	var daughter := house_ctrl.get_node_or_null("YSortWorld/DaughterNPC") as CharacterBody2D if house_ctrl else null
	expect_true(father != null and daughter != null, "Father & Daughter FamilyNpc2D sprites present")
	var father_sf := ResourceLoader.load("res://assets/sprites_2d/npcs/father_sprite_frames.tres") as SpriteFrames
	var daughter_sf := ResourceLoader.load("res://assets/sprites_2d/npcs/daughter_sprite_frames.tres") as SpriteFrames
	expect_eq(father_sf.get_frame_count("idle_down"), 1, "Father idle_down is stationary 1-frame pose")
	expect_eq(daughter_sf.get_frame_count("idle_down"), 1, "Daughter idle_down is stationary 1-frame pose")
	var f_area := father.get_node_or_null("InteractArea") as Area2D if father else null
	var d_area := daughter.get_node_or_null("InteractArea") as Area2D if daughter else null
	expect_true(f_area != null and f_area.collision_layer == 1, "Father InteractArea uses collision_layer=1")
	expect_true(d_area != null and d_area.collision_layer == 1, "Daughter InteractArea uses collision_layer=1")

	# Verify autonomous wandering in the room (force immediate wander step and step physics)
	var f_start := father.position
	var d_start := daughter.position
	father.set("_state_timer", 0.05)
	daughter.set("_state_timer", 0.05)
	for _f in range(30):
		await get_tree().physics_frame
	expect_true(father.position.distance_to(f_start) > 8.0, "Father wanders inside House")
	expect_true(daughter.position.distance_to(d_start) > 8.0, "Daughter wanders inside House")

	# Physically walk onto Father's current InteractArea and press real KEY_E
	var house_player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	expect_true(house_player != null, "House Player present")
	house_player.global_position = father.global_position + Vector2(0.0, 18.0)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var f_near: Node = house_player.call("get_nearest_interactable")
	expect_true(f_near != null and str(f_near.get_meta("interact_id", "")) == "father", "Player Sensor detects wandering Father")
	await send_key(KEY_E, 1)
	expect_true(bool(ui.call("is_dialogue_open")), "Pressing KEY_E next to Father opens portrait dialogue")
	expect_eq(int(father.get("state")), 2, "Father pauses in TALKING state during dialogue")
	await send_key(KEY_E, 1)
	expect_false(bool(ui.call("is_dialogue_open")), "Dialogue closes cleanly")

	# Physically move to doorway Area_exit_yard and exit via real KEY_E
	var exit_area := house_ctrl.get_node_or_null("Area_exit_yard") as Area2D
	expect_true(exit_area != null and exit_area.collision_layer == 1, "Area_exit_yard on collision_layer=1")
	house_player.global_position = exit_area.global_position
	await get_tree().physics_frame
	await get_tree().physics_frame
	var exit_near: Node = house_player.call("get_nearest_interactable")
	expect_true(exit_near == exit_area, "Player Sensor detects Area_exit_yard")
	await send_key(KEY_E, 1)
	await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "home_yard", "Pressing KEY_E at doorway exits House -> home_yard")

	var hud_t := ui.get_node_or_null("LedgerHUD/VBox/TimeRow/TimeLabel") as Label
	expect_true(hud_t != null and hud_t.text.contains("第1天") and hud_t.text.contains("1998·秋"), "HUD shows 第1天 · 1998·秋")
	end_case()

	# P1-02: 4-Zone Connected Transitions Round-Trip
	begin_case("P1-02", "4-Zone transitions & collision_layer=1 work cleanly: home_yard -> mountain -> town_market -> home_yard -> house")
	var yard_ctrl := main.call("get_active_map") as Node
	var y_cam := yard_ctrl.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D if yard_ctrl else null
	expect_true(yard_ctrl.get_node_or_null("BackdropSprite") == null, "HomeYard removes legacy blurry BackdropSprite")
	expect_true(yard_ctrl.get_node_or_null("HomeYardGroundLayer") != null and yard_ctrl.get_node_or_null("FarmVfxLayer") != null, "HomeYard uses modular ground + FarmVfxLayer")
	expect_true(y_cam != null and absf(y_cam.zoom.x - 1.44) < 0.02, "HomeYard camera zoom matches Town at 1.44x")
	expect_true(yard_ctrl.get_node_or_null("FarmPlots") != null, "HomeYard has FarmPlots")
	var cell0 := yard_ctrl.get_node_or_null("Area_0_0") as Area2D
	var cell23 := yard_ctrl.get_node_or_null("Area_7_2") as Area2D
	expect_true(cell0 != null and cell0.collision_layer == 1 and cell23 != null, "HomeYard has all 24 farm beds on collision_layer=1")

	main.call("_on_scene_change_requested", "mountain", "from_yard")
	await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "mountain", "Transitioned to mountain")
	var mtn_ctrl := main.call("get_active_map") as Node
	var m_cam := mtn_ctrl.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D if mtn_ctrl else null
	expect_true(mtn_ctrl.get_node_or_null("BackdropSprite") == null, "Mountain removes legacy blurry BackdropSprite")
	expect_true(mtn_ctrl.get_node_or_null("MountainGroundLayer") != null and mtn_ctrl.get_node_or_null("AutumnLeavesLayer") != null, "Mountain uses modular ground + drifting leaves")
	expect_true(m_cam != null and absf(m_cam.zoom.x - 1.44) < 0.02, "Mountain camera zoom matches Town at 1.44x")
	var bush1 := mtn_ctrl.get_node_or_null("Area_spot_1") as Area2D
	expect_true(mtn_ctrl.get_node_or_null("YSortWorld/Bush_spot_1") != null and bush1 != null and bush1.collision_layer == 1, "Mountain chestnut Area_spot_1 uses collision_layer=1")

	main.call("_on_scene_change_requested", "home_yard", "from_mountain")
	await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "home_yard", "Returned to home_yard from mountain")

	main.call("_on_scene_change_requested", "town_market", "from_home")
	await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "town_market", "Entered town_market from home")
	var town_ctrl := main.call("get_active_map") as Node
	var hp := town_ctrl.get_node_or_null("HomePortal") as Area2D
	expect_true(hp != null and hp.collision_layer == 1, "TownMarket has HomePortal on collision_layer=1")

	main.call("_on_scene_change_requested", "home_yard", "from_town")
	await get_tree().process_frame
	main.call("_on_scene_change_requested", "house", "from_yard")
	await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "house", "Returned indoors cleanly")
	await _teardown_story(ctx)
	end_case()

	# P1-03: Smart [E] Farming, Stamina, Consumable Eat & Mountain Foraging
	begin_case("P1-03", "Smart farming till->plant->water->harvest, stamina + breakfast_bun restore, and mountain chestnut daily limit")
	GameSession.start_story_new_game()
	var s0 := GameSession.stamina.current
	var r_till := GameSession.farm_smart_interact(Vector2i(0, 0))
	expect_true(bool(r_till.get("ok", false)) and GameSession.stamina.current < s0, "Smart till succeeds and spends stamina")
	var r_plant := GameSession.farm_smart_interact(Vector2i(0, 0), "cabbage")
	expect_true(bool(r_plant.get("ok", false)), "Smart plant cabbage succeeds")
	var r_water := GameSession.farm_smart_interact(Vector2i(0, 0))
	expect_true(bool(r_water.get("ok", false)), "Smart water succeeds")
	GameSession.farm.advance_day()
	var r_harv := GameSession.farm_smart_interact(Vector2i(0, 0))
	expect_true(bool(r_harv.get("ok", false)) and GameSession.inventory.count_item("cabbage") >= 2, "Harvest yields cabbage")

	GameSession.inventory.add_item("breakfast_bun", 1)
	var bun_slot := find_inventory_slot("breakfast_bun")
	var before_eat := GameSession.stamina.current
	var eat_res := GameSession.eat_consumable_slot(bun_slot)
	expect_true(bool(eat_res.get("ok", false)) and GameSession.stamina.current > before_eat, "Eating breakfast_bun restores stamina")

	var f1 := GameSession.forage_spot("spot_1", "chestnut", 1, 2)
	var f2 := GameSession.forage_spot("spot_1", "chestnut", 1, 2)
	expect_true(bool(f1.get("ok", false)) and GameSession.inventory.count_item("chestnut") >= 1, "First chestnut forage succeeds")
	expect_false(bool(f2.get("ok", false)), "Same spot cannot be foraged twice in same day")
	end_case()

	# P1-04: 15-Minute Live Clock, Day 4 Rain Auto-Water & Price Surge, Inspector Rain Line, Day 6 School Event
	begin_case("P1-04", "Clock=900s, Day 4 rain auto-waters/boosts veg/stops Inspector fining, Day 6 school bonus")
	GameSession.new_game(false)
	expect_true(absf(GameSession.clock.day_duration_seconds - 900.0) < 0.1, "Day duration configured to 900s (15 min)")
	var c0 := GameSession.clock.minute_of_day
	GameSession.clock.tick(15.0)
	expect_true(GameSession.clock.minute_of_day > c0 + 10.0, "Live clock advances on tick()")

	GameSession.clock.day = 4
	expect_true(GameSession.is_rainy_today(), "Day 4 is rainy")
	GameSession.farm.till(Vector2i(1, 0))
	GameSession.farm.plant(Vector2i(1, 0), "cabbage")
	GameSession.auto_water_planted_plots()
	expect_true(bool(GameSession.farm.get_plot(Vector2i(1, 0)).get("watered", false)), "Rain auto-waters planted crops")
	expect_true(GameSession.rumor.get_price_multiplier(4, "cabbage", "street") >= 1.39, "Day 4 rain boosts cabbage price by +40%")

	var mctx := await boot_main(true)
	var market := mctx["market"] as Node
	var insp: Variant = market.call("get_inspector")
	if insp != null:
		insp.call("set_stall_state", true, TownLayoutData.PLAYER_START_POS)
		expect_false(bool(insp.call("can_see_illegal_stall")), "Inspector does not chase/fine on Day 4 rainy weather")
	await teardown_main(mctx)

	GameSession.clock.day = 6
	expect_true(GameSession.rumor.get_zone_traffic_multiplier(6, "school") > 1.5, "Day 6 school event surges traffic")
	expect_true(GameSession.rumor.get_price_multiplier(6, "chestnut", "school") >= 1.24, "Day 6 boosts chestnut/fruit price at school")
	end_case()

	# P1-05: 3-Choice Regular Haggle Popup, Shop Chalkboard & Goods, Daughter Gift
	begin_case("P1-05", "Regular haggle 3 choices + Shop rumor board/goods + Daughter gift")
	GameSession.start_story_new_game()
	var g_offer := GameSession.npc_flow.build_stall_trade_offer(
		{"id": "grandma", "preferred_items": ["apple"], "price_tolerance": 1.15, "haggle_chance": 1.0},
		[{"uid": 1, "item_id": "apple", "unit_price": 12}],
		Callable(DataRegistry, "get_item"),
		null,
		true,
		"apple"
	)
	expect_true(bool(g_offer.get("is_regular_haggle", false)), "Grandma haggle sets is_regular_haggle=true")
	var r_meet := GameSession.npc_flow.resolve_regular_haggle(g_offer, "meet")
	expect_true(bool(r_meet.get("accepted", false)) and int(r_meet.get("rep_delta", 0)) == 1, "Meet choice accepts & gives +1 goodwill")
	var r_bonus := GameSession.npc_flow.resolve_regular_haggle(g_offer, "bonus")
	expect_true(bool(r_bonus.get("accepted", false)) and int(r_bonus.get("rep_delta", 0)) == 2, "Bonus choice accepts & gives +2 goodwill")

	GameSession.add_cash(60)
	var buy_book := GameSession.buy_shop_item("study_book", 1)
	expect_true(bool(buy_book.get("ok", false)) and GameSession.inventory.count_item("study_book") == 1, "Can buy study_book at Coop")
	var gift_res := GameSession.give_daughter_gift("study_book")
	expect_true(bool(gift_res.get("ok", false)) and (GameSession.family_flags.get("daughter_gifts", []) as Array).has("study_book"), "Daughter gift recorded")
	end_case()

	# P1-06: Day 5 ¥60 Bill Both Branches, Debt Repayment, Day 7 Slice Report, Save/Load v2
	begin_case("P1-06", "Day 5 ¥60 bill paid/debt branches, Day 7 slice report card & Save/Load v2")
	# Branch A: Paid on Day 5
	GameSession.start_story_new_game()
	GameSession.cash = 85
	GameSession.clock.day = 5
	var sum_paid := GameSession.sleep_and_advance_day()
	expect_eq(str((sum_paid.get("bill_outcome", {}) as Dictionary).get("branch", "")), "paid", "Day 5 with >=¥60 resolves as paid")
	expect_eq(GameSession.bill.status, "paid", "Bill status marked paid")
	expect_eq(GameSession.cash, 25, "¥60 deducted accurately")

	# Branch B: Debt covered by neighbor, then repaid
	GameSession.start_story_new_game()
	GameSession.cash = 18
	GameSession.clock.day = 5
	var sum_debt := GameSession.sleep_and_advance_day()
	expect_eq(str((sum_debt.get("bill_outcome", {}) as Dictionary).get("branch", "")), "debt_helped", "Day 5 with <¥60 resolves as neighbor debt")
	expect_eq(GameSession.bill.favor_debt, 42, "Shortfall ¥42 recorded as favor debt")
	GameSession.add_cash(50)
	var rep := GameSession.repay_favor_debt()
	expect_true(bool(rep.get("ok", false)) and GameSession.bill.favor_debt == 0, "Favor debt repaid completely")

	# Day 7 Slice Report & Save/Load v2
	GameSession.clock.day = 7
	GameSession.economy.record_sale("apple", 2, 24)
	var sum7 := GameSession.sleep_and_advance_day()
	expect_true(sum7.has("slice_report"), "Day 7 emits slice_report")
	var test_save := "user://test_p1_v2.json"
	expect_true(GameSession.save_game(test_save), "Save v2 succeeds")
	GameSession.cash = 0
	expect_true(GameSession.load_game(test_save), "Load v2 restores state")
	expect_true(GameSession.economy.lifetime_revenue >= 24, "Loaded economy stats intact")
	end_case()

	# P1-07: Stamina Sprint/Sit, Shout Awareness-Only/Single-Buy, West Gate Edge Spawn, KEY_M Map, Time Crowd, 22:00 Curfew
	begin_case("P1-07", "Sprint 1.2/s, sit recover 0.5/s, shout 240px awareness-only, single-buy, West Gate, KEY_M map, time crowd & 22:00 curfew")
	GameSession.start_story_new_game()
	expect_true(absf(GameSession.get_stamina_cost("sprint_per_sec") - 1.2) < 0.05, "Sprint stamina rate tuned to 1.2/s")
	expect_true(absf(GameSession.get_stamina_cost("sit_recover_per_sec") - 0.5) < 0.05, "Sit recovery rate tuned to 0.5/s")
	GameSession.stamina.current = 40.0
	GameSession.drain_sprint_stamina(2.0)
	expect_true(absf(GameSession.stamina.current - 37.6) < 0.1, "2s sprint drains 2.4 stamina")
	GameSession.recover_sitting_stamina(100.0)
	expect_true(absf(GameSession.stamina.current - 87.6) < 0.1, "Sitting recovers +0.5/s without daily cap")

	# Shout range = 240px & awareness-only / no-revisit / no-rebuy
	var p7_ctx := await boot_main(true)
	var m_main := p7_ctx["main"] as Node
	var m_market := p7_ctx["market"] as Node
	var m_ui := p7_ctx["ui"] as Node
	var npcs: Array = m_market.call("get_all_npcs")
	expect_true(npcs.size() >= 1, "Market spawns NPCs")
	if not npcs.is_empty():
		var test_npc := npcs[0] as Npc2D
		var pre_desire := test_npc.buy_desire
		test_npc.global_position = Vector2(3600.0, 2402.0)
		var far_res: Dictionary = test_npc.on_hear_shout(Vector2(3280.0, 2402.0), 240.0)
		expect_false(bool(far_res.get("heard", false)), "NPC at 320px ignores 240px shout")
		expect_true(absf(test_npc.buy_desire - pre_desire) < 0.01, "Shout never inflates buy_desire")

		# Open & stock stall, verify unaware willing customer inside 240px approaches via _wants_to_buy_current_stall
		GameSession.stall.open_stall(Vector2(3280.0, 2402.0))
		GameSession.stall.place_item("apple", 0, 0, 1, 1, 8)
		test_npc.set_stall_active(true, Vector2(3280.0, 2402.0))

		test_npc.has_bought_this_trip = false
		test_npc.passed_stall_without_buying = false
		test_npc.knows_stall_open = false
		test_npc._trip_willing_roll = 0.05
		test_npc.state = Npc2D.State.WALKING_ROUTE
		test_npc.global_position = Vector2(3420.0, 2402.0)
		var near_res: Dictionary = test_npc.on_hear_shout(Vector2(3280.0, 2402.0), 240.0)
		expect_true(bool(near_res.get("heard", false)), "Willing NPC inside 240px hears shout")
		expect_true(bool(near_res.get("approaching", false)), "Willing NPC approaches stocked stall on shout")
		expect_true(absf(test_npc.buy_desire - pre_desire) < 0.01, "Shout near stall still does not inflate buy_desire")

		# Unaware unwilling customer marks passed_stall_without_buying and does not approach
		test_npc.state = Npc2D.State.WALKING_ROUTE
		test_npc.knows_stall_open = false
		test_npc.passed_stall_without_buying = false
		test_npc._trip_willing_roll = 0.99
		test_npc.global_position = Vector2(3340.0, 2402.0)
		var unwilling_res: Dictionary = test_npc.on_hear_shout(Vector2(3280.0, 2402.0), 240.0)
		expect_false(bool(unwilling_res.get("approaching", false)), "Unwilling NPC does not approach on shout")
		expect_true(test_npc.passed_stall_without_buying, "Unwilling NPC marks passed_stall_without_buying")

		# Passed without buying -> future shout does nothing
		test_npc.state = Npc2D.State.WALKING_ROUTE
		test_npc.passed_stall_without_buying = true
		test_npc.global_position = Vector2(3350.0, 2402.0)
		var passed_res: Dictionary = test_npc.on_hear_shout(Vector2(3280.0, 2402.0), 240.0)
		expect_false(bool(passed_res.get("approaching", false)), "NPC who passed stall ignores shout")

		# Bought once -> blocks future buying
		test_npc.passed_stall_without_buying = false
		test_npc.knows_stall_open = false
		test_npc.resolve_trade(true, "谢谢")
		expect_true(test_npc.has_bought_this_trip, "resolve_trade(true) marks has_bought_this_trip")
		var rebuy_res: Dictionary = test_npc.on_hear_shout(Vector2(3280.0, 2402.0), 240.0)
		expect_false(bool(rebuy_res.get("approaching", false)), "Customer who already bought never buys again on this trip")

		GameSession.pack_up_stall()
		test_npc.set_stall_active(false, Vector2.ZERO)

	# KEY_M opens & closes WorldMapModal
	await send_key(KEY_M, 1)
	expect_eq(str(m_ui.call("get_active_panel")), "world_map", "KEY_M opens WorldMapModal")
	await send_key(KEY_M, 1)
	expect_eq(str(m_ui.call("get_active_panel")), "", "KEY_M closes WorldMapModal")

	# Time-based & location-aware crowd profiles
	var CrowdMgr := preload("res://src/town_2d/crowd_manager.gd")
	var prof_am: Dictionary = CrowdMgr.get_time_crowd_profile(450.0)
	var prof_pm: Dictionary = CrowdMgr.get_time_crowd_profile(1020.0)
	var prof_night: Dictionary = CrowdMgr.get_time_crowd_profile(1260.0)
	expect_true(int(prof_am["target_base"]) >= 20 and int(prof_pm["target_base"]) >= 24 and int(prof_night["target_base"]) <= 6, "Crowd profile surges at commute & thins out late night")

	# West/North Gate edge spawn & 22:00 curfew forced return home
	m_main.call("_on_scene_change_requested", "town_market", "from_home")
	await get_tree().process_frame
	var m2 := m_main.call("get_active_map") as Node
	var p2 := m2.get_node_or_null("YSortWorld/Player") as Node2D
	var gate := m2.get_node_or_null("HomePortal") as Node2D
	expect_true(p2 != null and p2.global_position.x < 520.0 and p2.global_position.y < 900.0, "Town spawn from_home lands at West/North edge near gate")
	expect_true(gate != null and gate.position.x < 420.0, "HomePortal sits on town edge")

	GameSession.clock.day = 2
	GameSession.clock.minute_of_day = 1319.99
	for _t in range(4):
		await get_tree().process_frame
	expect_eq(GameSession.current_map_id, "house", "22:00 curfew forces player home to House")
	expect_eq(GameSession.clock.day, 3, "22:00 curfew advances day cleanly")
	expect_true(absf(GameSession.stamina.current - 80.0) < 0.2, "Forced 22:00 sleep starts next day at 80 stamina")
	await teardown_main(p7_ctx)
	end_case()

	finish_suite()
