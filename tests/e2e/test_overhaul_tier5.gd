extends "res://tests/e2e/overhaul_e2e_base.gd"
## Tier 5 Overhaul Adversarial E2E Suite:
## Covers OT5-01..OT5-12 regression & adversarial edge cases from Phase 2 challenger audit.

const NpcFlowModel := preload("res://src/domain/npc_flow_model.gd")


func _ready() -> void:
	init_suite("test_overhaul_tier5")
	call_deferred("_run_all")


func _run_all() -> void:
	await _run_ot5_01()
	await _run_ot5_02()
	await _run_ot5_03()
	await _run_ot5_04()
	await _run_ot5_05()
	await _run_ot5_06()
	await _run_ot5_07()
	await _run_ot5_08()
	await _run_ot5_09()
	await _run_ot5_10()
	await _run_ot5_11()
	await _run_ot5_12()
	finish_overhaul_suite()


func _find_seed_for_roll(target_val: int, min_v: int, max_v: int) -> int:
	var rng := RandomNumberGenerator.new()
	for s in range(1, 256):
		rng.seed = s
		if rng.randi_range(min_v, max_v) == target_val:
			return s
	return 1


func _clear_all_seeds_from_inventory() -> void:
	for i in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(i)
		var iid := str(slot.get("item_id", ""))
		if iid.is_empty():
			continue
		var info := DataRegistry.get_item(iid)
		if str(info.get("category", "")) == "seed":
			GameSession.inventory.slots[i] = {"item_id": "", "qty": 0}
	EventBus.inventory_changed.emit()


# ==============================================================================
# OT5-01: MountainController forage qty toast & VFX consistency
#         + farm_smart_interact sfx + NpcFlowModel school zone bonus on new fruits
# ==============================================================================
func _run_ot5_01() -> void:
	begin_case("OT5-01", "MountainController forage qty==2 toast/VFX, farm_smart_interact sfx, and NpcFlowModel school bonus")
	var ctx := await boot_story_main(true)
	var mtn := await switch_map(ctx["main"] as Node, "mountain", "from_yard")
	var player := mtn.get_node_or_null("YSortWorld/Player") as CharacterBody2D if mtn else null
	expect_true(mtn != null and player != null, "Mountain and Player loaded")
	if mtn != null and player != null:
		var last_toasts: Array[String] = []
		var tcb := func(msg: String, _col: Color) -> void:
			if not msg.is_empty():
				last_toasts.append(msg)
		EventBus.toast_requested.connect(tcb)

		# Guarantee first roll on mtn._rng produces qty == 2
		var seed_2 := _find_seed_for_roll(2, 1, 2)
		var m_rng := mtn.get("_rng") as RandomNumberGenerator
		expect_true(m_rng != null, "MountainController has _rng")
		if m_rng != null:
			m_rng.seed = seed_2

		var spot0: Dictionary = MountainLayoutData.FORAGE_SPOTS[0]
		var spot_pos: Vector2 = spot0["pos"]
		await snap_player_to(player, spot_pos + Vector2(0.0, 22.0))
		var pre_chestnut := GameSession.inventory.count_item("chestnut")
		await send_key(KEY_E, 1)
		await get_tree().process_frame
		var post_chestnut := GameSession.inventory.count_item("chestnut")
		var delta_qty := post_chestnut - pre_chestnut
		expect_eq(delta_qty, 2, "Chestnut forage added 2 items")

		var found_toast_2 := false
		for t in last_toasts:
			if t.contains("×2"):
				found_toast_2 = true
		expect_true(found_toast_2, "Forage toast displays ×2 matching actual qty (got %s)" % str(last_toasts))

		var vfx_layer := mtn.get_node_or_null("FarmVfxLayer") as Node
		var found_vfx_2 := false
		if vfx_layer != null:
			for lbl in find_labels_matching(vfx_layer, "+2 野生板栗", false):
				if is_instance_valid(lbl):
					found_vfx_2 = true
		expect_true(found_vfx_2, "FarmVfxLayer spawned '+2 野生板栗' floating text matching actual qty")

		if EventBus.toast_requested.is_connected(tcb):
			EventBus.toast_requested.disconnect(tcb)
	await teardown_main_clean(ctx)

	# Part B: GameSession.farm_smart_interact() sfx for plant and harvest
	GameSession.new_game(false)
	_clear_all_seeds_from_inventory()
	GameSession.inventory.add_item("cabbage_seed", 1)
	var cell := Vector2i(0, 0)
	var r_till := GameSession.farm_smart_interact(cell)
	expect_true(bool(r_till.get("ok", false)), "farm_smart_interact till ok")
	expect_eq(str(r_till.get("sfx", "")), "till", "farm_smart_interact till sfx == 'till'")

	var r_plant := GameSession.farm_smart_interact(cell)
	expect_true(bool(r_plant.get("ok", false)), "farm_smart_interact plant ok")
	expect_eq(str(r_plant.get("action", "")), "plant", "farm_smart_interact plant action")
	expect_eq(str(r_plant.get("sfx", "")), "plant", "farm_smart_interact plant sfx == 'plant'")

	var r_water := GameSession.farm_smart_interact(cell)
	expect_true(bool(r_water.get("ok", false)), "farm_smart_interact water ok")
	expect_eq(str(r_water.get("sfx", "")), "water", "farm_smart_interact water sfx == 'water'")

	GameSession.farm.advance_day()
	var r_harvest := GameSession.farm_smart_interact(cell)
	expect_true(bool(r_harvest.get("ok", false)), "farm_smart_interact harvest ok")
	expect_eq(str(r_harvest.get("action", "")), "harvest", "farm_smart_interact harvest action")
	expect_eq(str(r_harvest.get("sfx", "")), "harvest", "farm_smart_interact harvest sfx == 'harvest'")

	# Part C: NpcFlowModel school zone_bonus applies to all 6 new fruits
	var flow := NpcFlowModel.new()
	var arch := {"id": "student", "price_tolerance": 1.15, "haggle_chance": 0.0, "preferred_items": []}
	var rng_f := RandomNumberGenerator.new()
	rng_f.seed = 42
	for fruit_id in NEW_FRUIT_IDS:
		var info := DataRegistry.get_item(fruit_id)
		var base_sell := maxi(1, int(info.get("base_sell_price", 10)))
		var school_only_price := int(round(float(base_sell) * 1.45 * 1.18))
		var street_max := int(round(float(base_sell) * 1.45))
		expect_true(school_only_price > street_max, "%s school bonus price %d > street max %d" % [fruit_id, school_only_price, street_max])
		var stocked: Array[Dictionary] = [{"uid": 1, "item_id": fruit_id, "unit_price": school_only_price}]
		var school_offer := flow.build_stall_trade_offer(arch, stocked, Callable(DataRegistry, "get_item"), rng_f, false, fruit_id, 1.0, "school")
		var street_offer := flow.build_stall_trade_offer(arch, stocked, Callable(DataRegistry, "get_item"), rng_f, false, fruit_id, 1.0, "street")
		expect_false(school_offer.is_empty(), "%s accepted at school zone bonus price %d" % [fruit_id, school_only_price])
		expect_true(street_offer.is_empty(), "%s rejected at street non-bonus price %d" % [fruit_id, school_only_price])
	end_case()


# ==============================================================================
# OT5-02: Hotbar Exact Mouse-Wheel Wrap-Around & Full Modal Blocking
# ==============================================================================
func _run_ot5_02() -> void:
	begin_case("OT5-02", "Hotbar exact mouse-wheel wrap-around (0<->8) & KEY_4..9 + wheel blocking across all modals")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD exists")
	if hb != null:
		# Exact wrap-around over viewport
		await send_key(KEY_1, 1)
		expect_eq(GameSession.inventory.active_hotbar_index, 0, "Selected slot 0")
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(640.0, 360.0))
		expect_eq(GameSession.inventory.active_hotbar_index, 8, "Viewport WHEEL_UP wraps 0 -> 8")
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, Vector2(640.0, 360.0))
		expect_eq(GameSession.inventory.active_hotbar_index, 0, "Viewport WHEEL_DOWN wraps 8 -> 0")

		# Exact wrap-around over HotbarHUD
		var hb_center := hb.get_global_rect().get_center()
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, hb_center)
		expect_eq(GameSession.inventory.active_hotbar_index, 8, "HotbarHUD WHEEL_UP wraps 0 -> 8")
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, hb_center)
		expect_eq(GameSession.inventory.active_hotbar_index, 0, "HotbarHUD WHEEL_DOWN wraps 8 -> 0")

		# Set slot to 2 before modal blocking checks
		await send_key(KEY_3, 1)
		expect_eq(GameSession.inventory.active_hotbar_index, 2, "Hotbar set to 2 before modal checks")

		# 1. haggle
		EventBus.haggle_requested.emit({"archetype": "grandma", "npc_name": "王大娘", "item_name": "苹果", "listed_price": 12, "offer_price": 10})
		await get_tree().process_frame
		for k in [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]:
			await send_key(k, 1)
			expect_eq(GameSession.inventory.active_hotbar_index, 2, "haggle blocks KEY_%d" % (k - KEY_0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(640.0, 360.0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, hb_center)
		expect_eq(GameSession.inventory.active_hotbar_index, 2, "haggle blocks mouse wheel")
		await send_key(KEY_ESCAPE, 1)

		# 2. backpack, 3. world_map, 4. shop, 5. stall
		for modal_id in ["backpack", "world_map", "shop:coop", "stall"]:
			EventBus.modal_requested.emit(modal_id)
			await get_tree().process_frame
			for k in [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]:
				await send_key(k, 1)
				expect_eq(GameSession.inventory.active_hotbar_index, 2, "%s blocks KEY_%d" % [modal_id, k - KEY_0])
			await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(640.0, 360.0))
			await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, hb_center)
			expect_eq(GameSession.inventory.active_hotbar_index, 2, "%s blocks mouse wheel" % modal_id)
			await send_key(KEY_ESCAPE, 1)

		# 6. dialogue
		EventBus.dialogue_requested.emit("老陈", "", "测试对话拦截")
		await get_tree().process_frame
		for k in [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]:
			await send_key(k, 1)
			expect_eq(GameSession.inventory.active_hotbar_index, 2, "dialogue blocks KEY_%d" % (k - KEY_0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(640.0, 360.0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, hb_center)
		expect_eq(GameSession.inventory.active_hotbar_index, 2, "dialogue blocks mouse wheel")
		await send_key(KEY_ESCAPE, 1)

		# 7. intro
		EventBus.intro_requested.emit([{"title": "序幕", "body": "测试"}])
		await get_tree().process_frame
		for k in [KEY_4, KEY_5, KEY_6, KEY_7, KEY_8, KEY_9]:
			await send_key(k, 1)
			expect_eq(GameSession.inventory.active_hotbar_index, 2, "intro blocks KEY_%d" % (k - KEY_0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP, Vector2(640.0, 360.0))
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN, hb_center)
		expect_eq(GameSession.inventory.active_hotbar_index, 2, "intro blocks mouse wheel")
		await send_key(KEY_E, 1)
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-03: HeldItemSprite Stack-to-0 Depletion, up z_index, is_sitting,
#         Sprint Bob & Leak-Free EventBus Disconnection Across Maps
# ==============================================================================
func _run_ot5_03() -> void:
	begin_case("OT5-03", "HeldItemSprite stack-to-0 depletion, up z_index, left flip reset, sitting, sprint bob, and EventBus disconnect")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	var held := find_held_item_sprite(player)
	expect_true(yard != null and player != null and held != null, "HomeYard, Player, and HeldItemSprite loaded")
	if yard != null and player != null and held != null:
		# A1: Stack-to-0 via eating last edible
		GameSession.inventory.slots[4] = {"item_id": "apple", "qty": 1}
		GameSession.inventory.slots[5] = {"item_id": "cabbage_seed", "qty": 1}
		GameSession.inventory.slots[6] = {"item_id": "fertilizer", "qty": 1}
		EventBus.inventory_changed.emit()
		await get_tree().process_frame

		GameSession.stamina.current = 50.0
		await snap_player_to(player, Vector2(1200.0, 575.0))
		await send_key(KEY_5, 1)
		expect_true(held.visible and held.texture != null, "Slot 4 apple visible in HeldItemSprite")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(int(GameSession.inventory.get_slot(4).get("qty", 0)), 0, "Apple slot 4 depleted to 0")
		expect_true(not held.visible and held.texture == null, "HeldItemSprite hides immediately after eating last item")

		# A2 & A3: Stack-to-0 via planting last seed & applying last fertilizer
		var cell := Vector2i(0, 0)
		var cpos := HomeYardLayoutData.get_cell_world_pos(cell)
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var spos := world_to_screen(yard, cpos)
		var hoe_s := find_inventory_slot("hoe")
		await send_key(KEY_1 + hoe_s, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(str(GameSession.farm.get_plot(cell).get("state", "")), "tilled", "Plot tilled for depletion test")

		await send_key(KEY_6, 1)
		expect_true(held.visible, "Slot 5 cabbage_seed visible before planting")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(int(GameSession.inventory.get_slot(5).get("qty", 0)), 0, "Seed slot 5 depleted to 0")
		expect_true(not held.visible and held.texture == null, "HeldItemSprite hides immediately after planting last seed")

		await send_key(KEY_7, 1)
		expect_true(held.visible, "Slot 6 fertilizer visible before fertilizing")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(int(GameSession.inventory.get_slot(6).get("qty", 0)), 0, "Fertilizer slot 6 depleted to 0")
		expect_true(not held.visible and held.texture == null, "HeldItemSprite hides immediately after applying last fertilizer")

		# B: Facing transforms (up z_index == -1, left flip_h reset, sitting +4.0, sprint bob)
		await send_key(KEY_1 + hoe_s, 1)
		expect_true(held.visible, "Hoe held sprite visible")

		await drive_player_movement(player, "move_up", 3)
		expect_eq(str(player.get("facing_dir")), "up", "Player facing up")
		expect_eq(held.z_index, -1, "HeldItemSprite z_index == -1 when facing up")
		expect_false(held.flip_h, "HeldItemSprite flip_h == false when facing up")

		await drive_player_movement(player, "move_left", 3)
		expect_eq(str(player.get("facing_dir")), "left", "Player facing left")
		expect_true(held.flip_h, "HeldItemSprite flip_h == true when facing left")
		expect_eq(held.z_index, 1, "HeldItemSprite z_index == 1 when facing left")

		await drive_player_movement(player, "move_right", 3)
		expect_eq(str(player.get("facing_dir")), "right", "Player facing right")
		expect_false(held.flip_h, "HeldItemSprite flip_h resets to false on right")
		expect_eq(held.z_index, 1, "HeldItemSprite z_index == 1 when facing right")

		await drive_player_movement(player, "move_down", 3)
		expect_eq(str(player.get("facing_dir")), "down", "Player facing down")
		expect_false(held.flip_h, "HeldItemSprite flip_h == false on down")
		var idle_y := held.position.y

		player.call("set_sitting", true, "down")
		await get_tree().process_frame
		expect_true(absf(held.position.y - (idle_y + 4.0)) < 0.05, "Sitting offsets HeldItemSprite y by +4.0 (idle=%.2f, sit=%.2f)" % [idle_y, held.position.y])

		player.call("set_sitting", false, "down")
		await get_tree().process_frame
		GameSession.stamina.current = 100.0
		await snap_player_to(player, Vector2(1200.0, 575.0))
		Input.action_press("sprint")
		Input.action_press("move_right")
		var saw_sprint := false
		var min_y := 9999.0
		var max_y := -9999.0
		var max_rot := 0.0
		var max_bob_t := 0.0
		for _i in range(18):
			await get_tree().physics_frame
			if bool(player.get("is_sprinting")):
				saw_sprint = true
			min_y = minf(min_y, held.position.y)
			max_y = maxf(max_y, held.position.y)
			max_rot = maxf(max_rot, absf(held.rotation))
			max_bob_t = maxf(max_bob_t, float(player.get("_held_bob_time")))
		Input.action_release("move_right")
		Input.action_release("sprint")
		await get_tree().physics_frame
		expect_true(saw_sprint, "Player entered sprint state")
		expect_true((max_y - min_y) > 2.5, "Sprint bob oscillates HeldItemSprite y (range=%.2f)" % (max_y - min_y))
		expect_true(max_rot > 0.02, "Sprint bob rotates HeldItemSprite (max_rot=%.3f)" % max_rot)
		expect_true(max_bob_t > 2.0, "Sprint bob advances _held_bob_time at sprint rate (got %.2f)" % max_bob_t)

		# C: Leak-free EventBus disconnection across map transitions
		var hb_conns_before := EventBus.hotbar_changed.get_connections().size()
		var inv_conns_before := EventBus.inventory_changed.get_connections().size()
		for next_map in ["house", "mountain", "town_market", "home_yard"]:
			await switch_map(main_node, next_map, "default")
		var hb_conns_after := EventBus.hotbar_changed.get_connections().size()
		var inv_conns_after := EventBus.inventory_changed.get_connections().size()
		expect_eq(hb_conns_after, hb_conns_before, "No leaked EventBus.hotbar_changed connections across map transitions")
		expect_eq(inv_conns_after, inv_conns_before, "No leaked EventBus.inventory_changed connections across map transitions")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-04: HomeYard Out-of-Reach Hover Isolation vs Adjacent Plot
# ==============================================================================
func _run_ot5_04() -> void:
	begin_case("OT5-04", "HomeYard out-of-reach hover does NOT fall back to adjacent reachable plot")
	var ctx := await boot_story_main(true)
	var yard := await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		var hoe_s := find_inventory_slot("hoe")
		expect_true(hoe_s >= 0 and hoe_s < 9, "hoe in hotbar")
		await send_key(KEY_1 + hoe_s, 1)

		# Case A: Stand adjacent to (0,0), hover on-screen out-of-reach (3,2)
		var p00 := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, p00 + Vector2(0.0, 26.0))
		var nearest: Node = player.call("get_nearest_interactable")
		expect_true(nearest != null and Vector2i(nearest.get_meta("farm_cell", Vector2i(-1, -1))) == Vector2i(0, 0),
			"Nearest interactable is (0,0)")
		var s0 := GameSession.stamina.current
		var far_screen := world_to_screen(yard, HomeYardLayoutData.get_cell_world_pos(Vector2i(3, 2)))
		expect_true(Rect2(Vector2.ZERO, VIEWPORT_SIZE).has_point(far_screen), "Hovered (3,2) is inside 1280x720 viewport")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, far_screen, 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "empty", "Adjacent (0,0) NOT tilled when hovering out-of-reach (3,2)")
		expect_eq(str(GameSession.farm.get_plot(Vector2i(3, 2)).get("state", "")), "empty", "Out-of-reach (3,2) NOT tilled")
		expect_eq(GameSession.stamina.current, s0, "Stamina unchanged on out-of-reach hover click")

		# Case B: Stand adjacent to (4,2), hover on-screen out-of-reach (7,2)
		var p42 := HomeYardLayoutData.get_cell_world_pos(Vector2i(4, 2))
		await snap_player_to(player, p42 + Vector2(0.0, 26.0))
		var far72_screen := world_to_screen(yard, HomeYardLayoutData.get_cell_world_pos(Vector2i(7, 2)))
		expect_true(Rect2(Vector2.ZERO, VIEWPORT_SIZE).has_point(far72_screen), "Hovered (7,2) is inside 1280x720 viewport")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, far72_screen, 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(4, 2)).get("state", "")), "empty", "Adjacent (4,2) NOT tilled when hovering out-of-reach (7,2)")
		expect_eq(str(GameSession.farm.get_plot(Vector2i(7, 2)).get("state", "")), "empty", "Out-of-reach (7,2) NOT tilled")
		expect_eq(GameSession.stamina.current, s0, "Stamina still unchanged")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-05: TownMarket Right-Click During _placing_blanket With Edible Active
# ==============================================================================
func _run_ot5_05() -> void:
	begin_case("OT5-05", "TownMarket right-click during _placing_blanket cancels placement without consuming edible")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	expect_true(market != null, "TownMarket loaded")
	if market != null:
		GameSession.inventory.slots[3] = {"item_id": "apple", "qty": 4}
		EventBus.inventory_changed.emit()
		await get_tree().process_frame
		await send_key(KEY_4, 1)
		GameSession.stamina.current = 50.0
		var pre_apples := GameSession.inventory.count_item("apple")

		await send_key(KEY_R, 1)
		expect_true(bool(market.get("_placing_blanket")), "Entered _placing_blanket via KEY_R")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_false(bool(market.get("_placing_blanket")), "Right-click cancelled _placing_blanket")
		expect_false(bool(market.get("_blanket_placed")), "Blanket was not placed")
		expect_eq(GameSession.inventory.count_item("apple"), pre_apples, "Active apple was NOT consumed during blanket placement cancel")
		expect_eq(GameSession.stamina.current, 50.0, "Stamina unchanged when cancelling blanket placement")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-06: Right-Click Eating All 11 Edibles + Non-Edible / Empty-Slot No-Op
# ==============================================================================
func _run_ot5_06() -> void:
	begin_case("OT5-06", "Right-click consumes all 11 edibles in live gameplay; non-edibles and empty slot are safe no-ops")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var edibles := PackedStringArray(["breakfast_bun"])
	for fid in ALL_FRUIT_IDS:
		edibles.append(fid)
	expect_eq(edibles.size(), 11, "11 total edibles (breakfast_bun + 10 fruits)")

	# Eat first 6 in home_yard (standing away from plots at spawn), remaining 5 in town_market
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var y_player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	if y_player != null:
		await snap_player_to(y_player, Vector2(1200.0, 575.0))

	for idx in range(edibles.size()):
		if idx == 6:
			await switch_map(main_node, "town_market", "default")
		var eid := edibles[idx]
		var restore_amt := float(DataRegistry.get_item(eid).get("restore_stamina", 0.0))
		expect_true(restore_amt > 0.0, "%s has restore_stamina > 0" % eid)
		GameSession.inventory.slots[8] = {"item_id": eid, "qty": 2}
		EventBus.inventory_changed.emit()
		await get_tree().process_frame
		await send_key(KEY_9, 1)

		GameSession.stamina.current = 40.0
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(int(GameSession.inventory.get_slot(8).get("qty", 0)), 1, "%s decremented 2 -> 1" % eid)
		expect_true(absf(GameSession.stamina.current - minf(100.0, 40.0 + restore_amt)) < 0.05,
			"%s restored stamina by %.1f (got %.1f)" % [eid, restore_amt, GameSession.stamina.current])
		expect_eq(AudioManager.last_sfx_played, "eat", "%s played 'eat' sfx" % eid)

	# Non-edibles (study_book, cabbage, chestnut) + empty slot no-op
	for non_ed in ["study_book", "cabbage", "chestnut"]:
		GameSession.inventory.slots[8] = {"item_id": non_ed, "qty": 2}
		EventBus.inventory_changed.emit()
		await get_tree().process_frame
		await send_key(KEY_9, 1)
		GameSession.stamina.current = 55.0
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(int(GameSession.inventory.get_slot(8).get("qty", 0)), 2, "Non-edible %s qty unchanged" % non_ed)
		expect_eq(GameSession.stamina.current, 55.0, "Non-edible %s stamina unchanged" % non_ed)
		expect_false(AudioManager.last_sfx_played == "eat", "Non-edible %s did not play eat sfx" % non_ed)

	GameSession.inventory.slots[8] = {"item_id": "", "qty": 0}
	EventBus.inventory_changed.emit()
	await get_tree().process_frame
	await send_key(KEY_9, 1)
	GameSession.stamina.current = 55.0
	AudioManager.last_sfx_played = ""
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_eq(GameSession.stamina.current, 55.0, "Empty slot right-click stamina unchanged")
	expect_false(AudioManager.last_sfx_played == "eat", "Empty slot right-click did not play eat sfx")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-07: [E] Smart-Interact Farm Loop & 14-Seed SeedPickerPopup Viewport Fit
# ==============================================================================
func _run_ot5_07() -> void:
	begin_case("OT5-07", "[E] smart-interact farm loop (till -> single seed / 14-seed SeedPickerPopup -> water -> harvest)")
	var ctx := await boot_story_main(true)
	var ui := ctx.get("ui", null) as Node
	var yard := await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null and ui != null, "HomeYard, Player, UI loaded")
	if yard != null and player != null and ui != null:
		# Move cursor away from farm plots so _try_interact uses nearest interactable cleanly
		await move_mouse_to(Vector2(64.0, 64.0))
		_clear_all_seeds_from_inventory()
		GameSession.inventory.add_item("cabbage_seed", 1)

		var c0 := Vector2i(0, 0)
		await snap_player_to(player, HomeYardLayoutData.get_cell_world_pos(c0) + Vector2(0.0, 26.0))
		# 1. Empty -> Till via [E]
		await send_key(KEY_E, 1)
		expect_eq(str(GameSession.farm.get_plot(c0).get("state", "")), "tilled", "[E] tilled empty (0,0)")

		# 2. Tilled -> Single-seed auto-plant via [E]
		await send_key(KEY_E, 1)
		expect_eq(str(GameSession.farm.get_plot(c0).get("state", "")), "seeded", "[E] auto-planted single cabbage_seed")
		expect_eq(str(GameSession.farm.get_plot(c0).get("crop_id", "")), "cabbage", "(0,0) crop_id == cabbage")
		expect_eq(str(ui.call("get_active_panel")), "", "Single seed did not open SeedPickerPopup")

		# 3. Seeded -> Water via [E]
		await send_key(KEY_E, 1)
		expect_true(bool(GameSession.farm.get_plot(c0).get("watered", false)), "[E] watered seeded (0,0)")

		# 4. Tilled (1,0) with ALL 14 seed types -> SeedPickerPopup fits inside 1280x720
		var c1 := Vector2i(1, 0)
		await snap_player_to(player, HomeYardLayoutData.get_cell_world_pos(c1) + Vector2(0.0, 26.0))
		await send_key(KEY_E, 1)
		expect_eq(str(GameSession.farm.get_plot(c1).get("state", "")), "tilled", "[E] tilled (1,0)")

		for cid in ALL_CROP_IDS:
			GameSession.inventory.add_item("%s_seed" % cid, 1)
		EventBus.inventory_changed.emit()
		await get_tree().process_frame

		await send_key(KEY_E, 1)
		await get_tree().process_frame
		await get_tree().process_frame
		expect_eq(str(ui.call("get_active_panel")), "seed_picker", "Multiple seeds opened SeedPickerPopup")
		var seed_popup := ui.get_node_or_null("SeedPickerPopup") as Control
		expect_true(seed_popup != null and seed_popup.visible, "SeedPickerPopup node is visible")
		if seed_popup != null:
			var rect := Rect2(seed_popup.position, seed_popup.size)
			expect_true(rect.position.x >= 0.0 and rect.position.y >= 0.0,
				"14-seed SeedPickerPopup top-left inside viewport (pos=%s)" % str(rect.position))
			expect_true(rect.end.x <= 1280.0 and rect.end.y <= 720.0,
				"14-seed SeedPickerPopup bottom-right inside 1280x720 (end=%s, size=%s)" % [str(rect.end), str(rect.size)])
			var peach_btns := find_buttons_matching(seed_popup, "水蜜桃果苗", false)
			expect_false(peach_btns.is_empty(), "SeedPickerPopup lists peach seed")
			if not peach_btns.is_empty():
				peach_btns[0].pressed.emit()
				await get_tree().process_frame
				expect_eq(str(ui.call("get_active_panel")), "", "SeedPickerPopup closed after picking seed")
				expect_eq(str(GameSession.farm.get_plot(c1).get("crop_id", "")), "peach", "(1,0) planted peach from SeedPickerPopup")

		# 5. Mature (0,0) -> Harvest via [E]
		GameSession.farm.advance_day()
		expect_eq(str(GameSession.farm.get_plot(c0).get("state", "")), "mature", "Watered cabbage matured after 1 day")
		await snap_player_to(player, HomeYardLayoutData.get_cell_world_pos(c0) + Vector2(0.0, 26.0))
		var pre_cab := GameSession.inventory.count_item("cabbage")
		await send_key(KEY_E, 1)
		expect_eq(str(GameSession.farm.get_plot(c0).get("state", "")), "tilled", "[E] harvested mature (0,0) back to tilled")
		expect_true(GameSession.inventory.count_item("cabbage") > pre_cab, "Harvested cabbage added to inventory")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-08: Inspector2D CHASING -> caught_player -> RETURNING Transition
# ==============================================================================
func _run_ot5_08() -> void:
	begin_case("OT5-08", "Inspector2D CHASING -> caught_player -> RETURNING transition, packup, fine & walk_* resume")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(market != null and player != null, "TownMarket and Player loaded")
	if market != null and player != null:
		GameSession.clock.day = 1
		GameSession.cash = 50
		GameSession.inventory.add_item("apple", 2)
		var slot_a := find_inventory_slot("apple")
		GameSession.auto_place_inventory_item_on_stall(slot_a)

		var stall_pos := TownLayoutData.PLAYER_START_POS
		await snap_player_to(player, stall_pos + Vector2(96.0, 0.0))
		var placed := bool(market.call("confirm_blanket_placement_at", stall_pos))
		expect_true(placed, "Blanket stall placed")
		EventBus.modal_requested.emit("")
		await get_tree().process_frame

		var inspector := market.call("get_inspector") as Inspector2D
		expect_true(inspector != null, "Inspector2D exists")
		if inspector != null:
			var caught_count := [0]
			var ccb := func(_insp: Inspector2D) -> void: caught_count[0] += 1
			inspector.caught_player.connect(ccb)

			inspector.spawn_near_for_test(player.global_position - Vector2(110.0, 0.0), Vector2.RIGHT)
			var saw_chasing_run := false
			for _i in range(240):
				await get_tree().physics_frame
				if inspector.state == Inspector2D.State.CHASING:
					if inspector.sprite != null and str(inspector.sprite.animation).begins_with("run_"):
						saw_chasing_run = true
				if caught_count[0] > 0:
					break
			await get_tree().process_frame

			expect_eq(caught_count[0], 1, "Inspector2D emitted caught_player")
			expect_true(saw_chasing_run, "Inspector2D played run_* animation while CHASING")
			expect_eq(inspector.state, Inspector2D.State.RETURNING, "Inspector2D transitioned to State.RETURNING")
			if inspector.sprite != null:
				expect_true(str(inspector.sprite.animation).begins_with("walk_"),
					"Inspector2D resumed walk_* after catch (got '%s')" % str(inspector.sprite.animation))
			expect_false(bool(market.get("_blanket_placed")), "Stall packed up on catch")
			expect_true(GameSession.cash < 50, "Fine deducted from player cash (cash=%d)" % GameSession.cash)
			expect_true(GameSession.economy.daily_fines > 0, "Daily fines recorded (fines=%d)" % GameSession.economy.daily_fines)

			if inspector.caught_player.is_connected(ccb):
				inspector.caught_player.disconnect(ccb)
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-09: Legacy v1 Save sister_gifts -> daughter_gifts Migration
# ==============================================================================
func _run_ot5_09() -> void:
	begin_case("OT5-09", "Legacy v1 save sister_gifts -> daughter_gifts migration & HouseController desk gift visibility")
	var save_path := "user://test_ot5_v1_save.json"
	var abs_save := ProjectSettings.globalize_path(save_path)
	var v1_payload := {
		"version": 1,
		"cash": 88,
		"current_map_id": "house",
		"current_spawn_id": "default",
		"family_flags": {
			"sister_gifts": ["study_book"],
		},
	}
	var wf := FileAccess.open(abs_save, FileAccess.WRITE)
	expect_true(wf != null, "Temp v1 save opened for writing")
	if wf != null:
		wf.store_string(JSON.stringify(v1_payload, "  "))
		wf.close()

	GameSession.new_game(false)
	var loaded := GameSession.load_game(save_path)
	expect_true(loaded, "GameSession.load_game succeeded on v1 save")
	expect_false(GameSession.family_flags.has("sister_gifts"), "Legacy 'sister_gifts' key removed after migration")
	expect_true(GameSession.family_flags.has("daughter_gifts"), "Migrated 'daughter_gifts' key present")
	var dg := GameSession.family_flags.get("daughter_gifts", []) as Array
	expect_true(dg.has("study_book"), "Migrated daughter_gifts contains 'study_book'")

	# Boot main and switch to house WITHOUT resetting GameSession
	release_all_overhaul_actions()
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	expect_true(packed != null, "main.tscn packed scene loaded")
	var main_node: Node = packed.instantiate() if packed != null else null
	if main_node != null:
		add_child(main_node)
		await get_tree().process_frame
		await get_tree().process_frame
		await get_tree().physics_frame
		await get_tree().process_frame
		var house := await switch_map(main_node, "house", "default")
		expect_true(house != null, "HouseController loaded")
		if house != null:
			var gmap: Dictionary = house.get("_gift_sprites") as Dictionary
			var book_sp := gmap.get("study_book", null) as Sprite2D
			var tape_sp := gmap.get("cassette_tape", null) as Sprite2D
			expect_true(book_sp != null and book_sp.visible, "HouseController desk study_book sprite visible after v1 migration")
			expect_true(tape_sp != null and not tape_sp.visible, "HouseController desk cassette_tape sprite stays hidden")
		await teardown_main_clean({"main": main_node})

	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	end_case()


# ==============================================================================
# OT5-10: AudioManager WAV LOOP_FORWARD / loop_end / Dummy Crossfade & SFX Reset
# ==============================================================================
func _run_ot5_10() -> void:
	begin_case("OT5-10", "AudioManager WAV LOOP_FORWARD, exact loop_end, unmuted crossfade/ambient, and SFX pitch_scale reset")
	var prev_muted := AudioManager.muted
	AudioManager.stop_bgm(0.0)
	AudioManager.set_ambient("")

	# Verify WAV loop configuration on all 5 BGM tracks and amb_rain
	AudioManager.muted = false
	for zone_id in EXPECTED_5_BGM_KEYS:
		var path := str(AudioManager.BGM_PATHS.get(zone_id, ""))
		var ok_play := AudioManager.play_bgm(zone_id, 0.0)
		expect_true(ok_play, "Unmuted play_bgm('%s') ok" % zone_id)
		var st := safe_load_audio(path)
		expect_true(st is AudioStreamWAV, "BGM '%s' loads as AudioStreamWAV" % zone_id)
		if st is AudioStreamWAV:
			var wav := st as AudioStreamWAV
			var exp_end := maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))
			expect_eq(wav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "BGM '%s' loop_mode == LOOP_FORWARD" % zone_id)
			expect_eq(wav.loop_begin, 0, "BGM '%s' loop_begin == 0" % zone_id)
			expect_eq(wav.loop_end, exp_end, "BGM '%s' loop_end == round(len * mix_rate)" % zone_id)

	# Crossfade between zones & ambient rain under Dummy driver
	expect_true(AudioManager.play_bgm("house", 0.05), "play_bgm('house', 0.05) ok")
	expect_true(AudioManager.play_bgm("town_market", 0.05), "crossfade to 'town_market' ok")
	for _i in range(6):
		await get_tree().process_frame
	expect_eq(AudioManager.current_bgm, "town_market", "current_bgm == 'town_market' after crossfade")

	AudioManager.set_ambient("rain")
	expect_eq(AudioManager.current_ambient, "rain", "current_ambient == 'rain'")
	var amb_st := safe_load_audio(str(AudioManager.AMB_PATHS.get("rain", "")))
	expect_true(amb_st is AudioStreamWAV, "amb_rain loads as AudioStreamWAV")
	if amb_st is AudioStreamWAV:
		var awav := amb_st as AudioStreamWAV
		var exp_aend := maxi(1, int(round(awav.get_length() * float(awav.mix_rate))))
		expect_eq(awav.loop_mode, AudioStreamWAV.LOOP_FORWARD, "amb_rain loop_mode == LOOP_FORWARD")
		expect_eq(awav.loop_end, exp_aend, "amb_rain loop_end == round(len * mix_rate)")

	AudioManager.set_ambient("")
	expect_eq(AudioManager.current_ambient, "", "set_ambient('') cleared ambient")
	AudioManager.stop_bgm(0.0)
	expect_eq(AudioManager.current_bgm, "", "stop_bgm(0.0) cleared current_bgm")

	# SFX pool pitch_scale reset after pitched footstep
	var pool: Array = AudioManager.get("_sfx_pool") as Array
	expect_eq(pool.size(), 4, "SFX pool has 4 players")
	for _i in range(4):
		AudioManager.play_sfx("footstep", -11.0, 0.94)
	for p in pool:
		var sp := p as AudioStreamPlayer
		expect_true(absf(sp.pitch_scale - 0.94) < 0.001, "Footstep set pool pitch_scale to 0.94")
	for _i in range(4):
		AudioManager.play_sfx("ui_click", -6.0)
	for p in pool:
		var sp := p as AudioStreamPlayer
		expect_true(absf(sp.pitch_scale - 1.0) < 0.001, "Unpitched play_sfx reset pool pitch_scale to 1.0 (got %.3f)" % sp.pitch_scale)
		sp.stop()
		sp.stream = null

	AudioManager.stop_bgm(0.0)
	AudioManager.set_ambient("")
	var amb_player := AudioManager.get("_amb_player") as AudioStreamPlayer
	if amb_player != null:
		amb_player.stop()
		amb_player.stream = null
	var bgm_players: Array = AudioManager.get("_bgm_players") as Array
	for bp in bgm_players:
		var abp := bp as AudioStreamPlayer
		if abp != null:
			abp.stop()
			abp.stream = null
	var scache: Dictionary = AudioManager.get("_stream_cache") as Dictionary
	if scache != null:
		scache.clear()
	AudioManager.muted = prev_muted
	await get_tree().create_timer(0.2).timeout
	await get_tree().process_frame
	end_case()


# ==============================================================================
# OT5-11: TownMarket Modal Input Isolation Across Haggle, WorldMap, Intro, Summary & Backpack
# ==============================================================================
func _run_ot5_11() -> void:
	begin_case("OT5-11", "TownMarket modal input isolation across HagglePopup, WorldMapModal, IntroOverlay, DailySummaryModal, BackpackModal")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(market != null and ui != null and player != null, "TownMarket, UI, and Player loaded")
	if market != null and ui != null and player != null:
		if find_inventory_slot("apple") < 0:
			GameSession.inventory.add_item("apple", 2)
		expect_true(await open_empty_stall_via_r(ctx), "Opened stall via R")
		var apple_slot := find_inventory_slot("apple")
		expect_true(apple_slot >= 0, "Apple slot available for stall placement")
		var placed := GameSession.place_inventory_item_on_stall_grid(apple_slot, 0, 0, 1, 1, 12)
		expect_false(placed.is_empty(), "Placed apple on stall grid")
		var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
		if not done_btns.is_empty():
			done_btns[0].pressed.emit()
		else:
			EventBus.modal_requested.emit("")
		await get_tree().process_frame
		expect_eq(str(ui.call("get_active_panel")), "", "Stall modal closed after stocking apple")

		# Part A: HagglePopup isolation
		var npcs: Array = market.call("get_all_npcs")
		expect_false(npcs.is_empty(), "Crowd NPCs present in TownMarket")
		if not npcs.is_empty():
			var npc := npcs[0] as Npc2D
			var cust_g := DataRegistry.get_customer("grandma")
			if not cust_g.is_empty():
				npc.configure_archetype(cust_g, "王大娘", 62.0)
			expect_true(npc.force_start_offer_now(true, "apple"), "Started grandma haggle offer for apple")
			var cash_before := GameSession.cash
			await send_key(KEY_E, 1)
			expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup opened via [E]")
			expect_true(npc.has_pending_trade(), "NPC pending trade active during HagglePopup")
			expect_eq(market.get("_active_haggle_npc"), npc, "TownMarket tracks active haggle NPC")

			var prev_evening := bool(market.get("is_evening"))
			var prev_sitting := bool(player.get("is_sitting"))
			for k in [KEY_F, KEY_R, KEY_Q, KEY_C, KEY_T]:
				await send_key(k, 1)
				expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup remains open after KEY_%s" % OS.get_keycode_string(k))
				expect_true(npc.has_pending_trade(), "NPC pending trade intact after KEY_%s" % OS.get_keycode_string(k))
				expect_eq(market.get("_active_haggle_npc"), npc, "_active_haggle_npc intact after KEY_%s" % OS.get_keycode_string(k))
				expect_eq(bool(market.get("is_evening")), prev_evening, "is_evening unchanged after KEY_%s" % OS.get_keycode_string(k))
				expect_eq(bool(player.get("is_sitting")), prev_sitting, "is_sitting unchanged after KEY_%s" % OS.get_keycode_string(k))
				expect_eq(float(market.get("_shout_cooldown")), 0.0, "_shout_cooldown == 0.0 after KEY_%s" % OS.get_keycode_string(k))

			await send_key(KEY_2, 1)
			expect_eq(str(ui.call("get_active_panel")), "", "KEY_2 resolved HagglePopup cleanly")
			expect_false(npc.has_pending_trade(), "NPC pending trade resolved after KEY_2")
			expect_eq(market.get("_active_haggle_npc"), null, "_active_haggle_npc cleared after KEY_2")
			expect_true(GameSession.cash > cash_before, "Cash increased after haggle KEY_2")

		market.call("pack_up_and_clear_blanket")
		await get_tree().process_frame
		expect_false(bool(market.get("_blanket_placed")), "Blanket packed up before modal isolation checks")
		expect_false(bool(market.get("_placing_blanket")), "_placing_blanket is false before modal checks")

		var base_evening := bool(market.get("is_evening"))
		var base_sitting := bool(player.get("is_sitting"))

		# Part B: WorldMapModal isolation
		await send_key(KEY_M, 1)
		expect_eq(str(ui.call("get_active_panel")), "world_map", "WorldMapModal opened via KEY_M")
		for k in [KEY_R, KEY_Q, KEY_C, KEY_T]:
			await send_key(k, 1)
			expect_eq(str(ui.call("get_active_panel")), "world_map", "WorldMapModal stays open after KEY_%s" % OS.get_keycode_string(k))
			expect_false(bool(market.get("_placing_blanket")), "WorldMapModal blocks blanket placement on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(market.get("is_evening")), base_evening, "WorldMapModal blocks is_evening toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(player.get("is_sitting")), base_sitting, "WorldMapModal blocks sit toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(float(market.get("_shout_cooldown")), 0.0, "WorldMapModal blocks shout on KEY_%s" % OS.get_keycode_string(k))
		await send_key(KEY_M, 1)
		expect_eq(str(ui.call("get_active_panel")), "", "WorldMapModal closed cleanly via KEY_M")

		# Part C: IntroOverlay isolation
		EventBus.intro_requested.emit([{"title": "序幕", "body": "小镇按键隔离测试"}])
		await get_tree().process_frame
		expect_true(bool(ui.call("is_intro_open")), "IntroOverlay opened via EventBus.intro_requested")
		for k in [KEY_R, KEY_Q, KEY_C, KEY_T]:
			await send_key(k, 1)
			expect_true(bool(ui.call("is_intro_open")), "IntroOverlay stays open after KEY_%s" % OS.get_keycode_string(k))
			expect_false(bool(market.get("_placing_blanket")), "IntroOverlay blocks blanket placement on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(market.get("is_evening")), base_evening, "IntroOverlay blocks is_evening toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(player.get("is_sitting")), base_sitting, "IntroOverlay blocks sit toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(float(market.get("_shout_cooldown")), 0.0, "IntroOverlay blocks shout on KEY_%s" % OS.get_keycode_string(k))
		await send_key(KEY_E, 1)
		expect_false(bool(ui.call("is_intro_open")), "IntroOverlay closed cleanly via KEY_E")

		# Part D: DailySummaryModal isolation
		EventBus.daily_summary_requested.emit({
			"day": 1,
			"sales_revenue": 12,
			"shop_spent": 0,
			"lottery_spent": 0,
			"fines": 0,
			"net_profit": 12,
			"ending_cash": GameSession.cash,
		})
		await get_tree().process_frame
		expect_eq(str(ui.call("get_active_panel")), "summary", "DailySummaryModal opened")
		for k in [KEY_R, KEY_Q, KEY_C, KEY_T]:
			await send_key(k, 1)
			expect_eq(str(ui.call("get_active_panel")), "summary", "DailySummaryModal stays open after KEY_%s" % OS.get_keycode_string(k))
			expect_false(bool(market.get("_placing_blanket")), "DailySummaryModal blocks blanket placement on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(market.get("is_evening")), base_evening, "DailySummaryModal blocks is_evening toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(player.get("is_sitting")), base_sitting, "DailySummaryModal blocks sit toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(float(market.get("_shout_cooldown")), 0.0, "DailySummaryModal blocks shout on KEY_%s" % OS.get_keycode_string(k))
		await send_key(KEY_ESCAPE, 1)
		expect_eq(str(ui.call("get_active_panel")), "", "DailySummaryModal closed cleanly via KEY_ESCAPE")

		# Part E: BackpackModal isolation
		await send_key(KEY_B, 1)
		expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal opened via KEY_B")
		for k in [KEY_R, KEY_Q, KEY_C, KEY_T]:
			await send_key(k, 1)
			expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal stays open after KEY_%s" % OS.get_keycode_string(k))
			expect_false(bool(market.get("_placing_blanket")), "BackpackModal blocks blanket placement on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(market.get("is_evening")), base_evening, "BackpackModal blocks is_evening toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(bool(player.get("is_sitting")), base_sitting, "BackpackModal blocks sit toggle on KEY_%s" % OS.get_keycode_string(k))
			expect_eq(float(market.get("_shout_cooldown")), 0.0, "BackpackModal blocks shout on KEY_%s" % OS.get_keycode_string(k))
		await send_key(KEY_B, 1)
		expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal closed cleanly via KEY_B")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# OT5-12: World-Space Bubble Click Isolation, R-Hold Modal Edge Cases & Inspector Catch During Haggle
# ==============================================================================
func _run_ot5_12() -> void:
	begin_case("OT5-12", "NPC bubble click blocked during modals/dialogue, R-hold modal edge cases, and Inspector catch closes HagglePopup")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(market != null and ui != null and player != null, "TownMarket, UI, and Player loaded")
	if market != null and ui != null and player != null:
		GameSession.cash = 50
		if find_inventory_slot("apple") < 0:
			GameSession.inventory.add_item("apple", 4)
		var stall_pos := TownLayoutData.PLAYER_START_POS
		await snap_player_to(player, stall_pos + Vector2(96.0, 0.0))
		expect_true(await open_empty_stall_via_r(ctx, stall_pos), "Opened stall via R")
		var apple_slot := find_inventory_slot("apple")
		expect_true(apple_slot >= 0, "Apple slot available for stall placement")
		var placed := GameSession.place_inventory_item_on_stall_grid(apple_slot, 0, 0, 1, 1, 12)
		expect_false(placed.is_empty(), "Placed apple on stall grid")
		EventBus.modal_requested.emit("")
		await get_tree().process_frame
		expect_eq(str(ui.call("get_active_panel")), "", "Stall modal closed cleanly")

		var inspector := market.call("get_inspector") as Inspector2D
		if inspector != null:
			inspector.spawn_near_for_test(Vector2(5600.0, 900.0), Vector2.RIGHT)
			inspector.set("_bubble_timer", 0.0)
			var ibubble := inspector.get("_bubble_panel") as Control
			if ibubble != null:
				ibubble.visible = false

		var npcs: Array = market.call("get_all_npcs")
		expect_false(npcs.is_empty(), "Crowd NPCs present in TownMarket")
		if not npcs.is_empty():
			var npc := npcs[0] as Npc2D
			var cust_g := DataRegistry.get_customer("grandma")
			if not cust_g.is_empty():
				npc.configure_archetype(cust_g, "王大娘", 62.0)

			var trade_clicks := [0]
			var click_cb := func(_n: Npc2D) -> void: trade_clicks[0] += 1
			npc.trade_clicked.connect(click_cb)

			# Test 1A: Clicking _bubble_btn while HagglePopup is open must NOT complete sale or clear trade
			npc.global_position = player.global_position + Vector2(-340.0, -40.0)
			expect_true(npc.force_start_offer_now(true, "apple"), "Started haggle offer on NPC")
			npc.boost_patience_floor(20.0)
			await get_tree().physics_frame
			await get_tree().process_frame
			await send_key(KEY_E, 1)
			expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup opened via [E]")
			expect_eq(market.get("_active_haggle_npc"), npc, "_active_haggle_npc set during HagglePopup")

			var bubble_btn := npc.get("_bubble_btn") as Button
			expect_true(bubble_btn != null and bubble_btn.visible, "NPC overhead _bubble_btn is visible")
			if bubble_btn != null:
				var b_screen := world_to_screen(market, bubble_btn.get_global_rect().get_center())
				expect_true(Rect2(Vector2.ZERO, VIEWPORT_SIZE).has_point(b_screen), "Haggle test _bubble_btn inside viewport (%s)" % str(b_screen))
				trade_clicks[0] = 0
				var cash0 := GameSession.cash
				var stock0 := GameSession.stall.total_stock()
				await send_mouse_click(MOUSE_BUTTON_LEFT, b_screen, 1)
				expect_eq(trade_clicks[0], 1, "Left click hit _bubble_btn during HagglePopup")
				expect_eq(GameSession.cash, cash0, "Cash unchanged after clicking _bubble_btn during HagglePopup")
				expect_eq(GameSession.stall.total_stock(), stock0, "Stall stock unchanged after clicking _bubble_btn during HagglePopup")
				expect_true(npc.has_pending_trade(), "NPC pending trade preserved during HagglePopup")
				expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup remains open")
				expect_eq(market.get("_active_haggle_npc"), npc, "_active_haggle_npc preserved")

			await send_key(KEY_ESCAPE, 1)
			await get_tree().process_frame
			expect_eq(str(ui.call("get_active_panel")), "", "HagglePopup cancelled via Esc")

			# Test 1B: Clicking _bubble_btn while BackpackModal is open must NOT trigger _accept_npc_trade
			npc.global_position = player.global_position + Vector2(-340.0, -40.0)
			expect_true(npc.force_start_offer_now(false, "apple"), "Started direct offer on NPC for BackpackModal check")
			npc.boost_patience_floor(20.0)
			await get_tree().physics_frame
			await get_tree().process_frame
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal opened via KEY_B")
			if bubble_btn != null:
				var b_screen_bp := world_to_screen(market, bubble_btn.get_global_rect().get_center())
				expect_true(Rect2(Vector2.ZERO, VIEWPORT_SIZE).has_point(b_screen_bp), "Backpack test _bubble_btn inside viewport (%s)" % str(b_screen_bp))
				trade_clicks[0] = 0
				var cash_bp := GameSession.cash
				var stock_bp := GameSession.stall.total_stock()
				await send_mouse_click(MOUSE_BUTTON_LEFT, b_screen_bp, 1)
				expect_eq(trade_clicks[0], 1, "Left click hit _bubble_btn during BackpackModal")
				expect_eq(GameSession.cash, cash_bp, "Cash unchanged after clicking _bubble_btn during BackpackModal")
				expect_eq(GameSession.stall.total_stock(), stock_bp, "Stall stock unchanged after clicking _bubble_btn during BackpackModal")
				expect_true(npc.has_pending_trade(), "NPC pending trade preserved during BackpackModal")
				expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal remains open")
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal closed cleanly via KEY_B")

			# Test 1C: Clicking _bubble_btn while DialogueCard is open must NOT trigger _accept_npc_trade
			EventBus.dialogue_requested.emit("双桥镇供销社", "", "测试对话期间禁止点击世界交易气泡")
			await get_tree().process_frame
			expect_true(bool(ui.call("is_dialogue_open")), "DialogueCard opened")
			if bubble_btn != null:
				var b_screen_dlg := world_to_screen(market, bubble_btn.get_global_rect().get_center())
				expect_true(Rect2(Vector2.ZERO, VIEWPORT_SIZE).has_point(b_screen_dlg), "Dialogue test _bubble_btn inside viewport (%s)" % str(b_screen_dlg))
				trade_clicks[0] = 0
				var cash_dlg := GameSession.cash
				var stock_dlg := GameSession.stall.total_stock()
				await send_mouse_click(MOUSE_BUTTON_LEFT, b_screen_dlg, 1)
				expect_eq(trade_clicks[0], 1, "Left click hit _bubble_btn during DialogueCard")
				expect_eq(GameSession.cash, cash_dlg, "Cash unchanged after clicking _bubble_btn during DialogueCard")
				expect_eq(GameSession.stall.total_stock(), stock_dlg, "Stall stock unchanged after clicking _bubble_btn during DialogueCard")
				expect_true(npc.has_pending_trade(), "NPC pending trade preserved during DialogueCard")
				expect_true(bool(ui.call("is_dialogue_open")), "DialogueCard remains open")
			await send_key(KEY_ESCAPE, 1)
			expect_false(bool(ui.call("is_dialogue_open")), "DialogueCard closed via Esc")
			npc.cancel_pending_trade()
			if npc.trade_clicked.is_connected(click_cb):
				npc.trade_clicked.disconnect(click_cb)

			# Test 2: R hold-then-modal edge cases preserve _blanket_placed == true and do not reopen StallModal
			await send_key_press_only(KEY_R)
			await get_tree().process_frame
			expect_true(bool(market.get("_r_hold_active")), "R hold became active")
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal opened during R hold")
			expect_false(bool(market.get("_r_hold_active")), "Opening BackpackModal reset _r_hold_active")
			await send_key_release_only(KEY_R)
			expect_true(bool(market.get("_blanket_placed")), "Blanket remains placed after R-hold -> KEY_B -> R-release")
			expect_eq(str(ui.call("get_active_panel")), "backpack", "StallModal did not reopen; BackpackModal stayed open")
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal closed cleanly")

			await send_key_press_only(KEY_R)
			await get_tree().process_frame
			expect_true(bool(market.get("_r_hold_active")), "Second R hold became active")
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "backpack", "BackpackModal opened during second R hold")
			await send_key(KEY_B, 1)
			expect_eq(str(ui.call("get_active_panel")), "", "BackpackModal closed before R release")
			await send_key_release_only(KEY_R)
			expect_true(bool(market.get("_blanket_placed")), "Blanket remains placed after R-hold -> KEY_B -> KEY_B -> R-release")
			expect_eq(str(ui.call("get_active_panel")), "", "StallModal did not reopen after R release")

			# Test 3: Inspector catching the player while HagglePopup is open packs up stall AND closes HagglePopup
			expect_true(npc.force_start_offer_now(true, "apple"), "Started haggle offer for Inspector catch test")
			npc.boost_patience_floor(20.0)
			await send_key(KEY_E, 1)
			expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup open before Inspector catch")
			expect_eq(market.get("_active_haggle_npc"), npc, "_active_haggle_npc set before Inspector catch")

			expect_true(inspector != null, "Inspector2D exists")
			if inspector != null:
				var caught_count := [0]
				var ccb := func(_insp: Inspector2D) -> void: caught_count[0] += 1
				inspector.caught_player.connect(ccb)
				inspector.spawn_near_for_test(player.global_position - Vector2(110.0, 0.0), Vector2.RIGHT)
				for _i in range(240):
					await get_tree().physics_frame
					if caught_count[0] > 0:
						break
				await get_tree().process_frame

				expect_eq(caught_count[0], 1, "Inspector2D caught player while HagglePopup was open")
				expect_false(bool(market.get("_blanket_placed")), "Stall packed up on Inspector catch during HagglePopup")
				expect_eq(str(ui.call("get_active_panel")), "", "HagglePopup closed on Inspector catch")
				expect_eq(market.get("_active_haggle_npc"), null, "_active_haggle_npc cleared on Inspector catch")
				expect_false(bool(player.get("movement_locked")), "Player movement unlocked after HagglePopup closed on catch")
				expect_false(npc.has_pending_trade(), "NPC pending trade cleared on Inspector catch")
				if inspector.caught_player.is_connected(ccb):
					inspector.caught_player.disconnect(ccb)

	await teardown_main_clean(ctx)
	end_case()
