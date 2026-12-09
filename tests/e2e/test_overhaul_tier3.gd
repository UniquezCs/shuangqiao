extends "res://tests/e2e/overhaul_e2e_base.gd"
## Tier 3 Overhaul E2E Suite: 18 Pairwise Cross-Feature Combination Cases (OT3-01 .. OT3-18).


func _ready() -> void:
	init_suite("test_overhaul_tier3")
	call_deferred("_run_all")


func _run_all() -> void:
	await _run_ot3_01()
	await _run_ot3_02()
	await _run_ot3_03()
	await _run_ot3_04()
	await _run_ot3_05()
	await _run_ot3_06()
	await _run_ot3_07()
	await _run_ot3_08()
	await _run_ot3_09()
	await _run_ot3_10()
	await _run_ot3_11()
	await _run_ot3_12()
	await _run_ot3_13()
	await _run_ot3_14()
	await _run_ot3_15()
	await _run_ot3_16()
	await _run_ot3_17()
	await _run_ot3_18()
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


# OT3-01: Hotbar -> HeldItem -> Right-Click Farm -> Harvest -> Eat
func _run_ot3_01() -> void:
	begin_case("OT3-01", "Hotbar -> HeldItem -> Right-Click Farm -> Harvest -> Eat")
	var ctx := await boot_story_main(true)
	var yard := await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		GameSession.inventory.add_item("peach_seed", 2)
		GameSession.inventory.add_item("fertilizer", 2)
		var s_hoe := _place_in_hotbar("hoe", 0)
		var s_seed := _place_in_hotbar("peach_seed", 1)
		var s_water := _place_in_hotbar("watering_can", 2)
		var s_fert := _place_in_hotbar("fertilizer", 3)
		var s_sickle := _place_in_hotbar("sickle", 4)
		expect_true(s_hoe >= 0 and s_hoe < 9 and s_seed >= 0 and s_seed < 9 and s_water >= 0 and s_water < 9 and s_fert >= 0 and s_fert < 9 and s_sickle >= 0 and s_sickle < 9,
			"All 5 farm tools/seeds in hotbar 0..8")
		GameSession.inventory.slots[5] = {"item_id": "", "qty": 0}
		EventBus.inventory_changed.emit()

		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var spos := world_to_screen(yard, cpos)

		await send_key(KEY_1 + s_hoe, 1)
		var held := find_held_item_sprite(player)
		expect_eq(GameSession.inventory.get_active_item_id(), "hoe", "Active hotbar item is hoe")
		expect_true(held != null and not held.visible and held.texture == null,
			"HeldItemSprite keeps player hands clear")
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "tilled", "Plot tilled")
		expect_eq(AudioManager.last_sfx_played, "till", "till SFX played")

		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		if GameSession.inventory.active_hotbar_index != s_seed:
			await send_key(KEY_1 + s_seed, 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("crop_id", "")), "peach", "Planted peach")
		expect_eq(AudioManager.last_sfx_played, "plant", "plant SFX played")

		await send_key(KEY_1 + s_water, 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("watered", false)), "Plot watered")
		expect_eq(AudioManager.last_sfx_played, "water", "water SFX played")

		await send_key(KEY_1 + s_fert, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("fertilized", false)), "Plot fertilized")

		for _d in range(5):
			GameSession.farm.water(Vector2i(0, 0))
			GameSession.farm.advance_day()
		EventBus.farm_changed.emit()
		await get_tree().process_frame

		await send_key(KEY_1 + s_sickle, 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(AudioManager.last_sfx_played, "harvest", "harvest SFX played")
		expect_true(GameSession.inventory.count_item("peach") >= 1, "Harvested peach")

		var s_peach := find_inventory_slot("peach")
		if s_peach >= 9:
			GameSession.inventory.swap_slots(s_peach, 5)
			s_peach = 5
		expect_true(s_peach >= 0 and s_peach < 9, "Harvested peach in hotbar slots 0..8")
		if s_peach >= 0 and s_peach < 9:
			GameSession.stamina.current = 40.0
			var pre_st := GameSession.stamina.current
			await send_key(KEY_1 + s_peach, 1)
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			expect_true(GameSession.stamina.current > pre_st, "Eating harvested peach restores stamina")
			expect_eq(AudioManager.last_sfx_played, "eat", "eat SFX played")
	await teardown_main_clean(ctx)
	end_case()


# OT3-02: Inspector Chase, Run Anim, Whistle & Packup
func _run_ot3_02() -> void:
	begin_case("OT3-02", "Inspector Chase, Run Anim, Whistle & Packup")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(market != null and player != null and ui != null, "TownMarket, Player and UI loaded")
	if market != null and player != null and ui != null:
		expect_true(await open_empty_stall_via_r(ctx), "Stall open")
		GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("apple"), 0, 0, 1, 1, 12)
		var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
		if not done_btns.is_empty():
			done_btns[0].pressed.emit()
			await get_tree().process_frame
		var insp := market.call("get_inspector") as Inspector2D
		expect_true(insp != null, "Inspector present")
		if insp != null:
			insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
			insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-290.0, 0.0), Vector2.RIGHT)
			player.global_position = TownLayoutData.PLAYER_START_POS + Vector2(190.0, 0.0)
			AudioManager.last_sfx_played = ""
			await get_tree().physics_frame
			await get_tree().physics_frame
			expect_eq(int(insp.state), int(Inspector2D.State.CHASING), "Inspector chasing")
			expect_eq(AudioManager.last_sfx_played, "whistle", "Whistle SFX played")
			expect_true(str(insp.sprite.animation).begins_with("run_"), "Inspector plays run_*")
			AudioManager.last_sfx_played = ""
			await hold_r_to_pack_up(ctx)
			expect_eq(AudioManager.last_sfx_played, "packup", "packup SFX played")
			player.global_position = insp.global_position + Vector2(620.0, 0.0)
			await get_tree().physics_frame
			await get_tree().physics_frame
			expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Inspector returns to PATROLLING")
			expect_true(str(insp.sprite.animation).begins_with("walk_"), "Inspector resumes walk_*")
	await teardown_main_clean(ctx)
	end_case()


# OT3-03: 8-Archetype Customer + HagglePopup + Portrait + Coin SFX
func _run_ot3_03() -> void:
	begin_case("OT3-03", "8-Archetype Customer + HagglePopup + Portrait + Coin SFX")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var ui := ctx.get("ui", null) as Node
	expect_true(await open_empty_stall_via_r(ctx), "Open stall")
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("apple"), 0, 0, 1, 1, 12)
	var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
	var npcs: Array = market.call("get_all_npcs") if market else []
	expect_true(market != null and not npcs.is_empty(), "TownMarket and Crowd NPCs present")
	if market != null and not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		var cust_g := DataRegistry.get_customer("grandma")
		if not cust_g.is_empty():
			npc.configure_archetype(cust_g, "王大娘", 62.0)
		npc.force_start_offer_now(true, "apple")
		var cash_before := GameSession.cash
		await send_key(KEY_E, 1)
		expect_eq(str(ui.call("get_active_panel")), "haggle", "HagglePopup opened")
		var hm := ui.call("get_haggle_modal") as Control
		expect_true(hm != null and hm.get_theme_stylebox("panel") is StyleBoxTexture, "HagglePopup uses StyleBoxTexture")
		var tr := ui.get("_haggle_portrait") as TextureRect
		expect_true(tr != null and tr.visible and tr.texture != null, "Haggle portrait visible")
		AudioManager.last_sfx_played = ""
		await send_key(KEY_2, 1)
		expect_eq(AudioManager.last_sfx_played, "coin", "coin SFX played on haggle meet")
		expect_true(GameSession.cash > cash_before, "Cash increased")
		var rev_lbl := ui.get_node_or_null("LedgerHUD/VBox/MoneyRow/RevenueLabel") as Label
		expect_true(rev_lbl != null and rev_lbl.text.begins_with("今日收入 ¥"), "HUD RevenueLabel updated")
		for extra_arch in ["elder_man", "auntie"]:
			var c_extra := DataRegistry.get_customer(extra_arch)
			expect_false(c_extra.is_empty(), "%s registered in customers.json" % extra_arch)
			EventBus.haggle_requested.emit({"archetype": extra_arch, "npc_name": extra_arch, "item_name": "红富士苹果", "listed_price": 12, "offer_price": 10})
			await get_tree().process_frame
			var tr2 := ui.get("_haggle_portrait") as TextureRect
			var exp_p := DataRegistry.get_portrait_path(extra_arch)
			expect_true(tr2 != null and tr2.texture != null and not exp_p.is_empty() and tr2.texture.resource_path == exp_p,
				"HagglePopup portrait matches %s" % extra_arch)
			EventBus.modal_requested.emit("")
			await get_tree().process_frame
	await teardown_main_clean(ctx)
	end_case()


# OT3-04: Daughter Rework + Dialogue Portrait + Gift + Ledger
func _run_ot3_04() -> void:
	begin_case("OT3-04", "Daughter Rework + Dialogue Portrait + Gift + Ledger")
	var ctx := await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var daughter := find_daughter_npc(house_ctrl) as FamilyNpc2D
	expect_true(daughter != null, "DaughterNPC present")
	if daughter != null and player != null:
		daughter.call("_update_walk_facing_and_anim", Vector2(0.0, -50.0))
		expect_eq(str(daughter.sprite.animation), "walk_up", "DaughterNPC walks up")
		GameSession.inventory.add_item("study_book", 1)
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		AudioManager.last_sfx_played = ""
		await send_key(KEY_E, 1)
		expect_eq(AudioManager.last_sfx_played, "coin", "Gift triggers coin SFX")
		var dlg := ui.get_node_or_null("DialogueCard") as Control
		expect_true(dlg != null and dlg.get_theme_stylebox("panel") is StyleBoxTexture, "DialogueCard uses StyleBoxTexture")
		var tag_lbl := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/TagLabel") as Label
		expect_true(tag_lbl != null, "Dialogue TagLabel exists")
		if tag_lbl != null:
			expect_true(tag_lbl.text.contains("女儿"), "Dialogue shows 女儿")
		var port_tr := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/Portrait") as TextureRect
		expect_true(port_tr != null and port_tr.texture != null and port_tr.texture.resource_path.ends_with("portrait_daughter.png"),
			"Dialogue shows portrait_daughter.png")
		await send_key(KEY_E, 1)
		var gs: Variant = house_ctrl.get("_gift_sprites")
		expect_true(gs is Dictionary, "_gift_sprites exists")
		if gs is Dictionary:
			var bsp := (gs as Dictionary).get("study_book", null) as Sprite2D
			expect_true(bsp != null and bsp.visible, "study_book visible on study_desk")
		EventBus.modal_requested.emit("ledger")
		await get_tree().process_frame
		var lm := ui.get_node_or_null("HomeLedgerModal") as Control
		expect_true(lm != null, "HomeLedgerModal exists")
		if lm != null:
			var texts := collect_all_label_texts(lm)
			expect_true(string_array_contains_any(texts, "女儿"), "Ledger shows 女儿")
			expect_false(string_array_contains_any(texts, "妹妹") or string_array_contains_any(texts, "小芸"), "Ledger clean of legacy sister")
	await teardown_main_clean(ctx)
	end_case()


# OT3-05: WorldMapModal + 4-Zone Transitions + BGM Crossfade
func _run_ot3_05() -> void:
	begin_case("OT3-05", "WorldMapModal + 4-Zone Transitions + BGM Crossfade")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	var sequence := [
		{"id": "house", "title": "老陈家老屋"},
		{"id": "home_yard", "title": "家门前菜地"},
		{"id": "mountain", "title": "镇外后山秋林"},
		{"id": "town_market", "title": "双桥镇主街"},
	]
	for item in sequence:
		var zid := str(item["id"])
		if zid != "house":
			await switch_map(main_node, zid, "default")
		expect_eq(str(AudioManager.get("current_bgm")), zid, "current_bgm matches %s" % zid)
		await send_key(KEY_M, 1)
		var wm := ui.call("get_world_map_modal") as Control
		expect_true(wm != null and wm.visible, "WorldMapModal opens in %s" % zid)
		if wm != null:
			var texts := collect_all_label_texts(wm)
			expect_true(string_array_contains_any(texts, str(item["title"])), "WorldMapModal shows %s" % str(item["title"]))
		await send_key(KEY_M, 1)
	await teardown_main_clean(ctx)
	end_case()


# OT3-06: Shop -> Hotbar -> Direct Seed Planting
func _run_ot3_06() -> void:
	begin_case("OT3-06", "Shop -> Hotbar -> Direct Seed Planting")
	var ctx := await boot_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	GameSession.add_cash(100)
	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	var shop_m := get_shop_modal(ui)
	expect_true(shop_m != null and shop_m.visible, "ShopModal opens")
	var b1 := GameSession.buy_shop_item("orange_seed", 1)
	var b2 := GameSession.buy_shop_item("loquat_seed", 1)
	expect_true(bool(b1.get("ok", false)) and bool(b2.get("ok", false)), "Bought orange_seed and loquat_seed")
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	var yard := await switch_map(main_node, "home_yard", "from_town")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		GameSession.farm.till(Vector2i(2, 1))
		EventBus.farm_changed.emit()
		var s_ora := _place_in_hotbar("orange_seed", 6)
		expect_true(s_ora >= 0 and s_ora < 9, "orange_seed in hotbar slots 0..8")
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(2, 1))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		await send_key(KEY_1 + s_ora, 1)
		var held := find_held_item_sprite(player)
		expect_eq(GameSession.inventory.get_active_item_id(), "orange_seed", "Active hotbar item is orange_seed")
		expect_true(held != null and not held.visible,
			"HeldItemSprite stays hidden with seed selected")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(2, 1)).get("crop_id", "")), "orange", "Direct right-click planted orange")
	await teardown_main_clean(ctx)
	end_case()


# OT3-07: 20 Props + Restyled Town + Crowd/Inspector Navigation
func _run_ot3_07() -> void:
	begin_case("OT3-07", "20 Props + Restyled Town + Crowd/Inspector Navigation")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var bldgs := ctx.get("buildings", null) as Node2D
	var ysort := ctx.get("ysort", null) as Node2D
	var props := ysort.get_node_or_null("Props") as Node2D if ysort else null
	expect_eq(bldgs.get_child_count() if bldgs else 0, 52, "52 buildings present")
	expect_true(props != null and props.get_child_count() >= 20, "Props populated (>= 20)")
	expect_eq(TownLayoutData.PROP_TEX_PATHS.size(), 18, "18 prop types registered")
	var cm := market.get("_crowd_manager") as CrowdManager if market else null
	var insp := market.call("get_inspector") as Inspector2D if market else null
	expect_true(cm != null and insp != null, "CrowdManager and Inspector2D present")
	if cm != null and insp != null:
		var pre_pos := {}
		for npc in cm.get_active_npcs():
			pre_pos[npc] = npc.global_position
		for _f in range(60):
			await get_tree().physics_frame
		var moved := 0
		for npc in pre_pos.keys():
			if is_instance_valid(npc) and (npc as Node2D).global_position.distance_to(pre_pos[npc] as Vector2) > 4.0:
				moved += 1
		expect_true(moved >= 1, "Crowd NPCs navigate cleanly through town with props")
	await teardown_main_clean(ctx)
	end_case()


# OT3-08: Backpack Drag-Swap <-> HotbarHUD <-> HeldItem Sync
func _run_ot3_08() -> void:
	begin_case("OT3-08", "Backpack Drag-Swap <-> HotbarHUD <-> HeldItem Sync")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	GameSession.inventory.slots[10] = {"item_id": "breakfast_bun", "qty": 2}
	EventBus.inventory_changed.emit()
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal open")
	var gvs := find_nodes_by_script(bp, BackpackGridView)
	expect_true(not gvs.is_empty(), "BackpackGridView exists")
	if not gvs.is_empty():
		GameSession.inventory.swap_slots(10, 0)
		gvs[0].call("_on_slot_swapped", 10, 0)
		EventBus.inventory_changed.emit()
	await send_key(KEY_B, 1)
	await send_key(KEY_1, 1)
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD present")
	if hb != null:
		var slots := get_hotbar_slots(hb)
		expect_true(not slots.is_empty(), "HotbarHUD has slots")
		if not slots.is_empty():
			var has_bun_icon := false
			for d in find_all_descendants(slots[0]):
				if d is TextureRect and (d as TextureRect).texture != null and (d as TextureRect).texture.resource_path.ends_with("breakfast_bun.png"):
					has_bun_icon = true
			expect_true(has_bun_icon, "Hotbar slot 0 synced to breakfast_bun")
	expect_true(player != null, "HomeYard Player present")
	var held := find_held_item_sprite(player)
	expect_eq(GameSession.inventory.get_active_item_id(), "breakfast_bun", "Active hotbar item synced to breakfast_bun")
	expect_true(held != null and not held.visible,
		"HeldItemSprite stays hidden with breakfast_bun selected")
	GameSession.stamina.current = 50.0
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_true(GameSession.stamina.current > 50.0, "Right-click immediately uses swapped breakfast_bun")
	await teardown_main_clean(ctx)
	end_case()


# OT3-09: KEY_1..3 Priority Arbitration (Haggle vs Hotbar)
func _run_ot3_09() -> void:
	begin_case("OT3-09", "KEY_1..3 Priority Arbitration (Haggle vs Hotbar)")
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	expect_true(get_hotbar_hud(ui) != null, "HotbarHUD present")
	await send_key(KEY_5, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 4, "Hotbar index set to 4")
	var submitted := [""]
	var hcb := func(cid: String) -> void: submitted[0] = cid
	EventBus.haggle_choice_submitted.connect(hcb)
	EventBus.haggle_requested.emit({"archetype": "grandma", "npc_name": "王大娘", "item_name": "苹果", "listed_price": 12, "offer_price": 10})
	await get_tree().process_frame
	await send_key(KEY_1, 1)
	expect_eq(submitted[0], "hold", "Haggle received KEY_1 hold")
	expect_eq(str(ui.call("get_active_panel")), "", "Haggle closed")
	expect_eq(GameSession.inventory.active_hotbar_index, 4, "Hotbar stayed 4 during haggle")
	await send_key(KEY_1, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 0, "Free gameplay KEY_1 switches hotbar to 0")
	if EventBus.haggle_choice_submitted.is_connected(hcb):
		EventBus.haggle_choice_submitted.disconnect(hcb)
	await teardown_main_clean(ctx)
	end_case()


# OT3-10: [E] Interaction Coexistence with Right-Click
func _run_ot3_10() -> void:
	begin_case("OT3-10", "[E] Interaction Coexistence with Right-Click")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var y_player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	var portal := yard.get_node_or_null("Portal_to_house") as Node2D if yard else null
	expect_true(y_player != null and portal != null, "HomeYard Player and Portal_to_house present")
	if y_player != null and portal != null:
		y_player.global_position = portal.global_position
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_1 + find_inventory_slot("hoe"), 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(GameSession.current_map_id, "home_yard", "Right-click hoe at portal does not switch map")
		await send_key(KEY_E, 1)
		await get_tree().process_frame
		expect_eq(GameSession.current_map_id, "house", "[E] at portal transitions to house")
	var house_ctrl := main_node.call("get_active_map") as Node
	var h_player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var daughter := find_daughter_npc(house_ctrl)
	expect_true(h_player != null and daughter != null, "DaughterNPC present in House")
	if h_player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		h_player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		GameSession.stamina.current = 50.0
		var app_s := find_inventory_slot("apple")
		var pre_app := GameSession.inventory.count_item("apple")
		await send_key(KEY_1 + app_s, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(GameSession.inventory.count_item("apple"), pre_app - 1, "Right-click eats apple near DaughterNPC")
		await send_key(KEY_E, 1)
		expect_true(bool(ui.call("is_dialogue_open")), "[E] talks to DaughterNPC")
		await send_key(KEY_E, 1)
	await teardown_main_clean(ctx)
	end_case()


# OT3-11: New Fruits on BlanketStall2D & StallModal Cloth
func _run_ot3_11() -> void:
	begin_case("OT3-11", "New Fruits on BlanketStall2D & StallModal Cloth")
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	var blanket := ctx.get("blanket", null) as Node2D
	for fid in ["peach", "watermelon", "plum"]:
		GameSession.inventory.add_item(fid, 1)
	expect_true(await open_empty_stall_via_r(ctx), "StallModal opens")
	var sm := get_stall_modal(ui)
	expect_true(sm != null and sm.visible, "StallModal visible")
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("peach"), 0, 0, 1, 1, 14)
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("plum"), 1, 0, 1, 1, 12)
	GameSession.place_inventory_item_on_stall_grid(find_inventory_slot("watermelon"), 2, 0, 2, 2, 24)
	var done_btns := find_buttons_matching(sm, "完成", true)
	if not done_btns.is_empty():
		done_btns[0].pressed.emit()
		await get_tree().process_frame
	expect_eq(GameSession.stall.total_stock(), 3, "3 new fruits stocked on stall")
	var gc := blanket.get_node_or_null("GoodsContainer") if blanket else null
	expect_true(blanket != null and blanket.visible and gc != null and gc.get_child_count() >= 3,
		"BlanketStall2D renders all 3 new fruits")
	var c_world := analyze_cloth_image(load_disk_image("res://assets/sprites_2d/town/prop_stall_blanket.png"))
	var c_modal := analyze_cloth_image(load_disk_image("res://assets/sprites_2d/ui/blanket_grid_cloth.png"))
	expect_eq(int(c_world.get("width", 0)), 168, "World blanket width")
	expect_eq(int(c_modal.get("width", 0)), 432, "Modal cloth width")
	await teardown_main_clean(ctx)
	end_case()


# OT3-12: Day 4 Rain Weather + BGM/Ambient + Auto-Water + Inspector
func _run_ot3_12() -> void:
	begin_case("OT3-12", "Day 4 Rain Weather + BGM/Ambient + Auto-Water + Inspector")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	GameSession.clock.day = 3
	GameSession.farm.till(Vector2i(0, 0))
	GameSession.farm.plant(Vector2i(0, 0), "persimmon")
	GameSession.sleep_and_advance_day()
	expect_eq(GameSession.clock.day, 4, "Advanced to Day 4")
	expect_true(GameSession.is_rainy_today(), "Day 4 is rainy")
	expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("watered", false)), "Rain auto-watered persimmon")
	await switch_map(main_node, "home_yard", "from_house")
	expect_eq(str(AudioManager.get("current_bgm")), "home_yard", "HomeYard BGM active")
	expect_eq(AudioManager.current_ambient, "rain", "Rain ambient active")
	var market := await switch_map(main_node, "town_market", "from_home")
	var insp := market.call("get_inspector") as Inspector2D if market else null
	expect_true(market != null and insp != null, "TownMarket and Inspector2D present")
	if market != null and insp != null:
		GameSession.stall.open_stall(TownLayoutData.PLAYER_START_POS)
		insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
		insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-80.0, 0.0), Vector2.RIGHT)
		AudioManager.last_sfx_played = ""
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Inspector stays PATROLLING in rain")
		expect_ne_str(AudioManager.last_sfx_played, "whistle", "No whistle in rain")
	await teardown_main_clean(ctx)
	end_case()


# OT3-13: Hotbar Click UI SFX + Walking Footstep SFX + HeldItem Bob
func _run_ot3_13() -> void:
	begin_case("OT3-13", "Hotbar Click UI SFX + Walking Footstep SFX + HeldItem Bob")
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	var player := ctx["player"] as CharacterBody2D
	var hb := get_hotbar_hud(ui)
	var app_s := find_inventory_slot("apple")
	expect_true(hb != null and app_s >= 0 and app_s < 9, "HotbarHUD and apple slot ready")
	if hb != null and app_s >= 0 and app_s < 9:
		var slots := get_hotbar_slots(hb)
		expect_true(app_s < slots.size(), "Hotbar slot %d exists" % app_s)
		if app_s < slots.size():
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_LEFT, get_control_viewport_rect(slots[app_s]).get_center(), 1)
			expect_eq(AudioManager.last_sfx_played, "ui_click", "Hotbar click fires ui_click")
	var held := find_held_item_sprite(player)
	var start_x := player.global_position.x if player != null else 0.0
	AudioManager.last_sfx_played = ""
	expect_true(player != null, "Player present")
	if player != null:
		Input.action_press("move_right")
		for _f in range(36):
			await get_tree().physics_frame
		Input.action_release("move_right")
	expect_eq(AudioManager.last_sfx_played, "footstep", "Walking fires footstep SFX")
	expect_true(player != null and player.global_position.x > start_x + 5.0, "Player walked right cleanly")
	expect_true(held != null and not held.visible and held.texture == null, "HeldItemSprite remains hidden during walk")
	await teardown_main_clean(ctx)
	end_case()


# OT3-14: Save/Load v2 Full State Round-Trip
func _run_ot3_14() -> void:
	begin_case("OT3-14", "Save/Load v2 Full State Round-Trip")
	var save_path := "user://test_ot3_14.json"
	GameSession.start_story_new_game()
	GameSession.inventory.set_hotbar_index(3)
	GameSession.farm.till(Vector2i(1, 1))
	GameSession.farm.plant(Vector2i(1, 1), "loquat")
	GameSession.inventory.add_item("study_book", 1)
	if GameSession.has_method("give_daughter_gift"):
		GameSession.call("give_daughter_gift", "study_book")
	else:
		GameSession.give_sister_gift("study_book")
	expect_true(GameSession.save_game(save_path), "Save v2 succeeds")
	GameSession.new_game(false)
	expect_true(GameSession.load_game(save_path), "Load v2 succeeds")
	expect_eq(GameSession.inventory.active_hotbar_index, 3, "active_hotbar_index == 3 restored")
	expect_eq(str(GameSession.farm.get_plot(Vector2i(1, 1)).get("crop_id", "")), "loquat", "loquat plot restored")
	var ctx := await boot_main(false)
	var house_ctrl := await switch_map(ctx["main"] as Node, "house", "from_yard")
	var gs: Variant = house_ctrl.get("_gift_sprites") if house_ctrl else null
	expect_true(house_ctrl != null and gs is Dictionary, "House _gift_sprites exists")
	if gs is Dictionary:
		var bsp := (gs as Dictionary).get("study_book", null) as Sprite2D
		expect_true(bsp != null and bsp.visible, "study_book desk sprite visible after load")
	var player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var held := find_held_item_sprite(player)
	var active_id := GameSession.inventory.get_active_item_id()
	expect_false(active_id.is_empty(), "Active hotbar item non-empty after load")
	if not active_id.is_empty():
		expect_true(held != null and not held.visible and held.texture == null, "HeldItemSprite stays hidden after load")
	var abs_save := ProjectSettings.globalize_path(save_path)
	if FileAccess.file_exists(abs_save):
		DirAccess.remove_absolute(abs_save)
	await teardown_main_clean(ctx)
	end_case()


# OT3-15: WorldMapModal Hotspots Aligned with Town Landmarks & Props
func _run_ot3_15() -> void:
	begin_case("OT3-15", "WorldMapModal Hotspots Aligned with Town Landmarks & Props")
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	GameSession.clock.day = 6
	await send_key(KEY_M, 1)
	var wm := ui.call("get_world_map_modal") as Control
	expect_true(wm != null and wm.visible, "WorldMapModal visible")
	if wm != null:
		expect_true(wm.get_theme_stylebox("panel") is StyleBoxTexture, "WorldMapModal uses RetroTownTheme StyleBoxTexture")
		var canvas: Control = wm.get("_canvas") as Control
		expect_true(canvas != null and str(canvas.get("hotspot_zone")) == "school", "Day 6 hotspot is school")
		expect_true(discover_world_map_png_paths(wm).size() >= 1, "WorldMapModal has pixel-art map assets")
	await teardown_main_clean(ctx)
	end_case()


# OT3-16: Sprint Drain -> Right-Click Multiple Fruits -> StaminaBar Color Transition
func _run_ot3_16() -> void:
	begin_case("OT3-16", "Sprint Drain -> Right-Click Multiple Fruits -> StaminaBar Color Transition")
	var ctx := await boot_main(true)
	var ui := ctx["ui"] as Node
	var player := ctx["player"] as CharacterBody2D
	GameSession.stamina.current = 16.0
	EventBus.stamina_changed.emit(GameSession.stamina.current, GameSession.stamina.max_stamina)
	expect_true(player != null, "Player present")
	if player != null:
		Input.action_press("sprint")
		Input.action_press("move_right")
		for _f in range(120):
			await get_tree().physics_frame
			if GameSession.stamina.current <= 15.0:
				break
		Input.action_release("move_right")
		Input.action_release("sprint")
	expect_true(GameSession.stamina.current <= 15.0, "Sprint drained stamina <= 15")
	var fill: StyleBoxFlat = ui.get("_stamina_fill") as StyleBoxFlat
	expect_true(fill != null, "_stamina_fill StyleBoxFlat present")
	if fill != null:
		expect_true(fill.bg_color.r > 0.65 and fill.bg_color.g < 0.35, "StaminaBar red at <= 15%")
	var s_wm := _place_in_hotbar("watermelon", 5, 1)
	var s_or := _place_in_hotbar("orange", 6, 1)
	expect_true(s_wm >= 0 and s_wm < 9 and s_or >= 0 and s_or < 9, "watermelon and orange in hotbar slots 0..8")
	await send_key(KEY_1 + s_wm, 1)
	AudioManager.last_sfx_played = ""
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_eq(AudioManager.last_sfx_played, "eat", "Eating watermelon fires eat SFX")
	await send_key(KEY_1 + s_or, 1)
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_true(GameSession.stamina.current > 45.0, "Multiple fruits restored stamina > 45%")
	expect_true(fill != null, "_stamina_fill StyleBoxFlat still present")
	if fill != null:
		expect_true(fill.bg_color.g > 0.50, "StaminaBar green above 45%")
	await teardown_main_clean(ctx)
	end_case()


# OT3-17: Evening Mood + Street Lamp Glows + Lottery Kiosk
func _run_ot3_17() -> void:
	begin_case("OT3-17", "Evening Mood + Street Lamp Glows + Lottery Kiosk")
	var ctx := await boot_main(true)
	var market := ctx["market"] as Node
	var ui := ctx["ui"] as Node
	var player := ctx["player"] as CharacterBody2D
	await send_key(KEY_T, 1)
	expect_true(bool(market.get("is_evening")), "KEY_T toggles evening mood")
	await get_tree().create_timer(0.65).timeout
	await get_tree().process_frame
	var glows: Variant = market.get("_lamp_glows")
	expect_true(glows is Array and not (glows as Array).is_empty(), "Street lamp glows populated")
	if glows is Array and not (glows as Array).is_empty():
		var g0 := (glows as Array)[0] as Sprite2D
		expect_true(g0 != null and g0.modulate.a > 0.1, "Street lamp glow visible in evening")
	var lot := TownLayoutData.get_building("b_lottery")
	expect_true(player != null and not lot.is_empty(), "Player and b_lottery present")
	if player != null and not lot.is_empty():
		player.global_position = lot["door_pos"] as Vector2
		await get_tree().physics_frame
		await get_tree().physics_frame
		AudioManager.last_sfx_played = ""
		await send_key(KEY_E, 1)
		expect_eq(AudioManager.last_sfx_played, "lottery", "Lottery triggers lottery SFX")
		expect_true(bool(ui.call("is_dialogue_open")), "Lottery opens DialogueCard")
		var dlg := ui.get_node_or_null("DialogueCard") as Control
		expect_true(dlg != null and dlg.get_theme_stylebox("panel") is StyleBoxTexture, "DialogueCard uses 9-slice StyleBoxTexture")
		await send_key(KEY_E, 1)
	await teardown_main_clean(ctx)
	end_case()


# OT3-18: 4-Scene Live Instantiation & Memory/Leak Sweep
func _run_ot3_18() -> void:
	begin_case("OT3-18", "4-Scene Live Instantiation & Memory/Leak Sweep")
	var base_children := get_child_count()
	var title_exists := ResourceLoader.exists("res://scenes/title_screen.tscn")
	expect_true(title_exists, "title_screen.tscn exists")
	if title_exists:
		var tp := ResourceLoader.load("res://scenes/title_screen.tscn") as PackedScene
		expect_true(tp != null, "title_screen.tscn loads as PackedScene")
		if tp != null:
			var tn := tp.instantiate()
			expect_true(tn != null and is_instance_valid(tn), "TitleScreen instantiates")
			add_child(tn)
			await get_tree().process_frame
			await get_tree().process_frame
			remove_child(tn)
			tn.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
			expect_false(is_instance_valid(tn), "TitleScreen freed cleanly")

	var ctx := await boot_story_main(true)
	expect_false(ctx.is_empty(), "boot_story_main returns context")
	var main_node := ctx.get("main", null) as Node
	var ui := ctx.get("ui", null) as Node
	var init_map := ctx.get("map", null) as Node
	expect_true(main_node != null and ui != null and init_map != null, "Main, UILayer, and initial house map instantiated")
	expect_eq(GameSession.current_map_id, "house", "Initial active map is house")
	if main_node != null:
		for mid in ["home_yard", "mountain", "town_market"]:
			var m := await switch_map(main_node, mid, "default")
			expect_true(m != null, "Map %s instantiated" % mid)
			expect_eq(GameSession.current_map_id, mid, "current_map_id became %s" % mid)
	if ui != null:
		var modal_specs := [
			["backpack", "backpack", get_backpack_modal(ui)],
			["stall", "stall", get_stall_modal(ui)],
			["shop:coop", "shop", get_shop_modal(ui)],
			["world_map", "world_map", ui.call("get_world_map_modal") as Control],
			["ledger", "ledger", ui.get_node_or_null("HomeLedgerModal") as Control],
		]
		for ms in modal_specs:
			var req := str(ms[0])
			var exp_panel := str(ms[1])
			var ctrl := ms[2] as Control
			EventBus.modal_requested.emit(req)
			await get_tree().process_frame
			expect_eq(str(ui.call("get_active_panel")), exp_panel, "Modal %s sets active_panel=%s" % [req, exp_panel])
			expect_true(ctrl != null and ctrl.visible, "Modal %s control is visible" % req)
	await teardown_main_clean(ctx)
	expect_false(is_instance_valid(main_node), "Main scene freed after teardown")
	expect_false(is_instance_valid(ui), "UILayer freed after teardown")
	expect_eq(get_child_count(), base_children, "No leftover child nodes after teardown")
	end_case()


func expect_ne_str(actual: String, unexpected: String, label: String) -> bool:
	return expect_true(actual != unexpected, "%s: unexpected <%s>" % [label, actual])
