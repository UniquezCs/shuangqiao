extends Node2D
## End-to-end headless smoke test for the formal Main scene (town_market + GameUI + stall + NPC trade + modals).


func _ready() -> void:
	await _run_smoke_test()
	print("test_main_scene_smoke: PASS")
	get_tree().quit(0)


func _run_smoke_test() -> void:
	GameSession.new_game(false)
	var main_packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	assert(main_packed != null, "Failed to load res://scenes/main.tscn")
	var main_node := main_packed.instantiate()
	add_child(main_node)

	await get_tree().process_frame
	await get_tree().process_frame

	var map_container := main_node.get_node_or_null("MapContainer")
	assert(map_container != null, "Missing MapContainer")
	var market := map_container.get_node_or_null("TownMarket")
	assert(market != null, "Missing TownMarket active map")

	var ui_layer := main_node.get_node_or_null("UILayer")
	assert(ui_layer != null, "Missing GameUI UILayer")
	var player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	assert(player != null, "Missing Player actor in TownMarket")

	var bldgs := market.get_node_or_null("YSortWorld/Buildings")
	assert(bldgs != null and bldgs.get_child_count() >= 50, "Expected >= 50 buildings in TownMarket")

	var npcs: Array = market.call("get_all_npcs")
	assert(npcs.size() >= 10, "Expected active crowd NPCs, got %d" % npcs.size())

	# 1. Placement preview must reject asphalt road and allow grey-stone storefront sidewalk
	market.call("begin_blanket_placement")
	assert(bool(market.get("_placing_blanket")))
	var sidewalk_pos := TownLayoutData.PLAYER_START_POS
	var road_pos := sidewalk_pos + Vector2(0.0, 150.0)
	assert(not bool(market.call("confirm_blanket_placement_at", road_pos)), "Asphalt road must reject stall")

	assert(bool(market.call("confirm_blanket_placement_at", sidewalk_pos)), "Storefront grey-stone sidewalk must accept stall")
	assert(GameSession.stall.is_open)
	assert(str(ui_layer.call("get_active_panel")) == "stall")

	# 2. Place and rotate produce on spatial stall grid
	var cab_slot := _find_slot_with("cabbage")
	var apple_slot := _find_slot_with("apple")
	assert(cab_slot >= 0 and apple_slot >= 0)
	var placed_cab := GameSession.place_inventory_item_on_stall_grid(cab_slot, 0, 0, 2, 2, 12)
	var placed_app := GameSession.place_inventory_item_on_stall_grid(apple_slot, 2, 0, 1, 1, 14)
	assert(not placed_cab.is_empty() and not placed_app.is_empty())
	assert(GameSession.stall.total_stock() == 2)

	# 3. Close stall modal, trigger NPC trade offer with valid uid, accept trade
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "")

	var npc: Npc2D = npcs[0] as Npc2D
	assert(npc.force_start_offer_now(false, "apple"))
	var offer := npc.get_active_offer()
	assert(int(offer.get("uid", -1)) == int(placed_app.get("uid", -2)), "Offer must carry exact placement uid")
	var cash_before := GameSession.cash
	market.call("_accept_npc_trade", npc)
	assert(GameSession.cash == cash_before + int(offer.get("offer_price", 0)))
	assert(GameSession.stall.total_stock() == 1)

	# 4. Modals open/close cleanly via EventBus
	EventBus.modal_requested.emit("backpack")
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "backpack")

	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "shop")

	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "")

	# 5. Clean pack-up & teardown with zero leaked objects
	market.call("pack_up_and_clear_blanket")
	assert(not GameSession.stall.is_open)
	assert(GameSession.stall.total_stock() == 0)

	# 6. M1 R1 regression suite (empty-stall R cancel/close, invisible InteractArea guard, >=1 item confirm, return-all-to-0)
	await _run_m1_empty_stall_r_tests(market, ui_layer, player, sidewalk_pos)

	main_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame


func _run_m1_empty_stall_r_tests(market: Node, ui_layer: Node, player: CharacterBody2D, sidewalk_pos: Vector2) -> void:
	var blanket_stall := market.get_node_or_null("YSortWorld/BlanketStall") as BlanketStall2D
	assert(blanket_stall != null, "Missing BlanketStall node")
	var crowd_mgr := market.get_node_or_null("CrowdManager")
	assert(crowd_mgr != null, "Missing CrowdManager node")
	var stall_modal := ui_layer.get("_stall_modal") as Node
	assert(stall_modal != null, "Missing _stall_modal on UILayer")

	# Baseline: not stalling and invisible BlanketStall InteractArea is disabled
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "baseline")
	_assert_blanket_interact_disabled(blanket_stall, true)

	# 6a. Pre-placement R -> R cancel and R -> Esc cancel
	await _send_key_tap(KEY_R)
	assert(bool(market.get("_placing_blanket")), "First R press must enter blanket placement mode")
	await _send_key_tap(KEY_R)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "pre-placement R->R cancel")

	await _send_key_tap(KEY_R)
	assert(bool(market.get("_placing_blanket")), "R press must enter blanket placement mode before Esc")
	await _send_key_tap(KEY_ESCAPE)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "pre-placement R->Esc cancel")

	# 6b. Confirm placement (0 items) -> close/cancel via every path
	# Path 1: Esc
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	var spr := blanket_stall.get_node_or_null("BlanketSprite") as Sprite2D
	assert(spr != null and spr.scale == Vector2(1.0, 1.0), "BlanketSprite scale must be 1.0x")
	assert(spr.texture != null and spr.texture.get_size() == Vector2(168, 80), "prop_stall_blanket.png must be 168x80")
	var grid_canvas := stall_modal.get("_grid_canvas") as StallGridCanvas
	assert(grid_canvas != null and grid_canvas.custom_minimum_size == Vector2(432, 288), "StallGridCanvas must be 432x288")
	assert(StallGridCanvas.BLANKET_TEX.get_size() == Vector2(432, 288), "blanket_grid_cloth.png must be 432x288")
	var sm_ctrl := stall_modal as Control
	assert(sm_ctrl.size.x <= 1280.0 and sm_ctrl.size.y <= 720.0, "StallModal must fit 1280x720, got %s" % str(sm_ctrl.size))
	assert(sm_ctrl.position.x >= 0.0 and sm_ctrl.position.y >= 0.0 and sm_ctrl.position.x + sm_ctrl.size.x <= 1280.0 and sm_ctrl.position.y + sm_ctrl.size.y <= 720.0, "StallModal must not clip 1280x720 viewport")
	await _send_key_tap(KEY_ESCAPE)
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via Esc")

	# Path 2: E (interact)
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	await _send_key_tap(KEY_E)
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via E")

	# Path 3: short R tap
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	await _send_key_tap(KEY_R)
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via short R")

	# Path 4: B (toggle_backpack) switches to backpack and clears empty stall
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	await _send_key_tap(KEY_B)
	assert(str(ui_layer.call("get_active_panel")) == "backpack", "Pressing B in StallModal should open backpack")
	assert(not GameSession.stall.is_open, "Switching to backpack with 0 stall items must close stall")
	assert(not bool(market.get("_blanket_placed")), "Switching to backpack with 0 items must clear _blanket_placed")
	assert(not blanket_stall.visible, "Switching to backpack with 0 items must hide BlanketStall")
	assert(not bool(player.get("is_sitting")), "Player must not sit after 0-item switch to backpack")
	assert(not bool(crowd_mgr.get("_stall_active")), "CrowdManager must deactivate after 0-item switch to backpack")
	await _send_key_tap(KEY_B)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via B->B")

	# Path 5: "完成" button
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	var done_btn := _find_button_by_text(stall_modal, "完成")
	assert(done_btn != null, "Missing 完成 button in StallModal")
	done_btn.pressed.emit()
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via 完成 button")

	# Path 6: "关闭 [R]" button
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	var close_btn := _find_button_by_text(stall_modal, "关闭 [R]")
	assert(close_btn != null, "Missing 关闭 [R] button in StallModal")
	close_btn.pressed.emit()
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via 关闭 [R] button")

	# Path 7: Dialogue preemption
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	EventBus.dialogue_requested.emit("测试", "", "对话打断空摊")
	await get_tree().process_frame
	assert(bool(ui_layer.call("is_dialogue_open")))
	assert(not GameSession.stall.is_open, "Dialogue preemption with 0 stall items must close stall")
	assert(not bool(market.get("_blanket_placed")))
	assert(not blanket_stall.visible)
	await _send_key_tap(KEY_ESCAPE)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item close via dialogue preemption")

	# 6c. Invisible BlanketStall InteractArea guard: E at a neutral spot with hidden blanket must NOT place a stall
	var neutral_pos := Vector2(2460.0, TownLayoutData.PLAYER_START_POS.y)
	player.global_position = neutral_pos
	_open_empty_stall_at(market, ui_layer, player, neutral_pos)
	_assert_blanket_interact_disabled(blanket_stall, false)
	await _send_key_tap(KEY_ESCAPE)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "0-item cancel at neutral sidewalk")
	_assert_blanket_interact_disabled(blanket_stall, true)
	await get_tree().physics_frame
	await get_tree().physics_frame
	var nearest: Variant = player.call("get_nearest_interactable")
	assert(nearest == null or str((nearest as Node).get_meta("interact_id", "")) != "blanket_stall", "Hidden BlanketStall InteractArea must not be selectable")
	await _send_key_tap(KEY_E)
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "E over hidden BlanketStall must not start stalling")

	# 6d. Confirm with >= 1 item keeps stalling active; reopening + removing all items back to 0 + closing auto-packs up
	player.global_position = sidewalk_pos
	_open_empty_stall_at(market, ui_layer, player, sidewalk_pos)
	var cab_slot := _find_slot_with("cabbage")
	assert(cab_slot >= 0, "Expected cabbage in inventory")
	var placed := GameSession.place_inventory_item_on_stall_grid(cab_slot, 0, 0, 2, 2, 12)
	assert(not placed.is_empty(), "Must place cabbage on stall grid")
	var placed_uid := int(placed.get("uid", -1))
	assert(placed_uid > 0)

	await _send_key_tap(KEY_ESCAPE)
	assert(str(ui_layer.call("get_active_panel")) == "")
	assert(GameSession.stall.is_open, "Stall with >=1 item must stay open after closing modal")
	assert(GameSession.stall.total_stock() == 1)
	assert(bool(market.get("_blanket_placed")), "_blanket_placed must stay true with >=1 item")
	assert(blanket_stall.visible, "BlanketStall must stay visible with >=1 item")
	assert(not bool(player.get("movement_locked")), "Player must be mobile while active stall is open")
	assert(bool(crowd_mgr.get("_stall_active")), "CrowdManager must be active with >=1 item")
	var hud_lbl := ui_layer.get("hud_stall_label") as Label
	assert(hud_lbl != null and not hud_lbl.visible, "Minimalist HUD must keep StallStatusLabel hidden")

	# Reopen via short R, return item to inventory (stock -> 0), close via 完成 -> auto-packs up cleanly
	await _send_key_tap(KEY_R)
	assert(str(ui_layer.call("get_active_panel")) == "stall", "Short R with active stall must reopen StallModal")
	assert(GameSession.return_stall_placement_to_inventory(placed_uid), "Must return placed item to inventory")
	assert(GameSession.stall.total_stock() == 0)
	done_btn.pressed.emit()
	await get_tree().process_frame
	assert(str(ui_layer.call("get_active_panel")) == "")
	_assert_not_stalling(market, blanket_stall, player, ui_layer, crowd_mgr, "reopened stall emptied to 0 and closed")


func _open_empty_stall_at(market: Node, ui_layer: Node, player: CharacterBody2D, pos: Vector2) -> void:
	player.global_position = pos
	assert(bool(market.call("confirm_blanket_placement_at", pos)), "Expected valid stall placement at %s" % str(pos))
	assert(str(ui_layer.call("get_active_panel")) == "stall")
	assert(bool(player.get("movement_locked")), "Player movement should lock while StallModal is open")


func _assert_not_stalling(market: Node, blanket_stall: BlanketStall2D, player: CharacterBody2D, ui_layer: Node, crowd_mgr: Node, ctx: String) -> void:
	assert(not GameSession.stall.is_open, "%s: GameSession.stall.is_open must be false" % ctx)
	assert(GameSession.stall.total_stock() == 0, "%s: stall stock must be 0" % ctx)
	assert(not bool(market.get("_blanket_placed")), "%s: _blanket_placed must be false" % ctx)
	assert(not bool(market.get("_placing_blanket")), "%s: _placing_blanket must be false" % ctx)
	assert(not blanket_stall.visible, "%s: blanket_stall.visible must be false" % ctx)
	assert(not bool(player.get("is_sitting")), "%s: player.is_sitting must be false" % ctx)
	assert(not bool(player.get("movement_locked")), "%s: player.movement_locked must be false" % ctx)
	assert(not bool(crowd_mgr.get("_stall_active")), "%s: crowd_mgr._stall_active must be false" % ctx)
	var hud_lbl := ui_layer.get("hud_stall_label") as Label
	assert(hud_lbl != null and not hud_lbl.visible, "%s: minimalist HUD hides StallStatusLabel" % ctx)


func _assert_blanket_interact_disabled(blanket_stall: BlanketStall2D, expect_disabled: bool) -> void:
	var area := blanket_stall.get_node_or_null("InteractArea") as Area2D
	assert(area != null, "Missing BlanketStall/InteractArea")
	assert(area.monitoring == (not expect_disabled), "InteractArea.monitoring mismatch")
	assert(area.monitorable == (not expect_disabled), "InteractArea.monitorable mismatch")
	var col := area.get_child(0) as CollisionShape2D
	assert(col != null and col.disabled == expect_disabled, "InteractArea CollisionShape2D.disabled mismatch")


func _send_key_tap(keycode: Key) -> void:
	var down := InputEventKey.new()
	down.keycode = keycode
	down.pressed = true
	Input.parse_input_event(down)
	await get_tree().process_frame
	var up := InputEventKey.new()
	up.keycode = keycode
	up.pressed = false
	Input.parse_input_event(up)
	await get_tree().process_frame


func _find_button_by_text(root: Node, target_text: String) -> Button:
	if root is Button and (root as Button).text == target_text:
		return root as Button
	for child in root.get_children():
		var found := _find_button_by_text(child, target_text)
		if found != null:
			return found
	return null


func _find_slot_with(item_id: String) -> int:
	for i in range(GameSession.inventory.capacity):
		if str(GameSession.inventory.get_slot(i).get("item_id", "")) == item_id:
			return i
	return -1
