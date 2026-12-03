extends Node2D

const InventoryModel := preload("res://src/domain/inventory_model.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const StallModel := preload("res://src/domain/stall_model.gd")
const ClockModel := preload("res://src/domain/clock_model.gd")
const EconomyService := preload("res://src/domain/economy_service.gd")
const NpcFlowModel := preload("res://src/domain/npc_flow_model.gd")
const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackModal := preload("res://src/ui/backpack_modal.gd")
const BackpackGridView := preload("res://src/ui/backpack_grid_view.gd")
const BackpackSlotTile := preload("res://src/ui/backpack_slot_tile.gd")
const StallModal := preload("res://src/ui/stall_modal.gd")


func _ready() -> void:
	_test_inventory_and_hotbar()
	_test_farm_growth_and_fertilizer()
	_test_stall_and_pricing()
	_test_stall_spatial_grid()
	_test_clock_ambient_and_shadows()
	_test_economy_and_npc_eval()
	_test_session_persistence()
	_test_new_game_initial_backpack_and_funds()
	await _test_retro_backpack_ui_invariants()
	print("test_domain_models: PASS")
	get_tree().quit(0)


func _test_inventory_and_hotbar() -> void:
	var inv := InventoryModel.new(16, Callable(DataRegistry, "get_item"))
	assert(inv.add_item("hoe", 1) == 1)
	assert(inv.add_item("apple", 10) == 10)
	assert(inv.add_item("apple", 5) == 5)
	assert(inv.count_item("apple") == 15)
	inv.set_hotbar_index(1)
	assert(inv.get_active_item_id() == "apple")
	assert(inv.swap_slots(0, 1))
	assert(inv.get_active_item_id() == "hoe")
	assert(inv.remove_item("apple", 6))
	assert(inv.count_item("apple") == 9)


func _test_farm_growth_and_fertilizer() -> void:
	var farm := FarmModel.new(Callable(DataRegistry, "get_crop"))
	var cell := Vector2i(1, 1)
	assert(farm.till(cell))
	assert(farm.plant(cell, "apple"))
	assert(farm.water(cell))
	assert(farm.fertilize(cell))
	var matured := farm.advance_day()
	assert(matured == 1)
	var plot := farm.get_plot(cell)
	assert(plot["state"] == FarmModel.STATE_MATURE)
	var rng := RandomNumberGenerator.new()
	rng.seed = 42
	var yield_res := farm.harvest(cell, rng)
	assert(yield_res["item_id"] == "apple")
	assert(int(yield_res["qty"]) >= 3)
	assert(farm.get_plot(cell)["state"] == FarmModel.STATE_TILLED)


func _test_stall_and_pricing() -> void:
	var stall := StallModel.new(6, 4)
	assert(stall.get_visual_state() == "empty")
	var p1 := stall.auto_place_item("apple", 1, 1, 15)
	var p2 := stall.auto_place_item("apple", 1, 1, 15)
	var p3 := stall.auto_place_item("apple", 1, 1, 15)
	var p4 := stall.auto_place_item("apple", 1, 1, 15)
	assert(not p1.is_empty() and not p2.is_empty() and not p3.is_empty() and not p4.is_empty())
	assert(stall.get_visual_state() == "loaded")
	stall.open_stall(Vector2(3280.0, 2402.0))
	var sale := stall.sell_placement_by_item("apple", int(p1.get("uid", -1)))
	assert(int(sale["revenue"]) == 15)
	assert(stall.get_visual_state() == "low")
	assert(int(stall.sell_placement_by_item("apple").get("revenue", 0)) == 15)
	assert(int(stall.sell_placement_by_item("apple").get("revenue", 0)) == 15)
	assert(int(stall.sell_placement_by_item("apple").get("revenue", 0)) == 15)
	assert(stall.get_visual_state() == "dirty")

	stall.set_grid_size(8, 4)
	assert(stall.grid_cols == 8 and stall.grid_rows == 4)
	assert(stall.can_place_at(6, 0, 2, 2))


func _test_stall_spatial_grid() -> void:
	var stall := StallModel.new(6, 4)
	assert(stall.grid_cols == 6 and stall.grid_rows == 4)
	var cab := stall.place_item("cabbage", 0, 0, 2, 2, 12)
	assert(not cab.is_empty())
	# Overlap & out-of-bounds checks
	assert(not stall.can_place_at(1, 1, 1, 1))
	assert(not stall.can_place_at(5, 0, 2, 1))
	assert(stall.can_place_at(2, 0, 2, 1))
	var ban := stall.place_item("banana", 2, 0, 2, 1, 22)
	assert(not ban.is_empty())
	var ban_uid := int(ban.get("uid", -1))
	# Rotate banana 2x1 -> 1x2 at (4, 1)
	assert(stall.move_placement(ban_uid, 4, 1, 1, 2))
	assert(stall.get_placement_at(4, 2).get("uid", -1) == ban_uid)
	assert(stall.total_stock() == 2)
	var entries := stall.get_stocked_entries()
	assert(entries.size() == 2)

	# Sale removes 1 placement and returns revenue
	var sold := stall.sell_placement_by_item("banana", ban_uid)
	assert(int(sold.get("revenue", 0)) == 22)
	assert(stall.total_stock() == 1)

	# Save & load roundtrip preserves placements
	var saved := stall.to_dict()
	var restored := StallModel.new(6, 4)
	restored.from_dict(saved)
	assert(restored.total_stock() == 1)
	assert(restored.get_placement_at(0, 1).get("item_id", "") == "cabbage")

	# Pack up returns remaining items to inventory
	var inv := InventoryModel.new(18, Callable(DataRegistry, "get_item"))
	assert(restored.pack_up_to_inventory(inv) == 1)
	assert(inv.count_item("cabbage") == 1)
	assert(restored.total_stock() == 0)


func _test_clock_ambient_and_shadows() -> void:
	var clock := ClockModel.new()
	clock.configure(DataRegistry.get_world_config().get("clock", {}))
	clock.minute_of_day = 360.0
	assert(clock.get_time_string() == "06:00")
	assert(not clock.is_evening_lamps_on())
	var morning_shadow := clock.get_shadow_vector()
	assert(float(morning_shadow["skew_x"]) < 0.0)

	clock.minute_of_day = 1080.0
	assert(clock.get_time_string() == "18:00")
	assert(clock.is_evening_lamps_on())
	var evening_shadow := clock.get_shadow_vector()
	assert(float(evening_shadow["skew_x"]) > 0.3)
	assert(clock.get_ambient_color() != Color.WHITE)


func _test_economy_and_npc_eval() -> void:
	var flow := NpcFlowModel.new()
	var grandma := DataRegistry.get_customer("grandma")
	var fair_offer: Array[Dictionary] = [{"uid": 7, "item_id": "apple", "qty": 3, "unit_price": 15}]
	var buy_res := flow.evaluate_stall_offer(grandma, fair_offer, Callable(DataRegistry, "get_item"))
	assert(buy_res["decision"] == "buy")

	var rng := RandomNumberGenerator.new()
	rng.seed = 123
	var built_offer := flow.build_stall_trade_offer(grandma, fair_offer, Callable(DataRegistry, "get_item"), rng)
	assert(int(built_offer.get("uid", -1)) == 7)
	assert(str(built_offer.get("item_id", "")) == "apple")

	var overpriced: Array[Dictionary] = [{"uid": 8, "item_id": "apple", "qty": 3, "unit_price": 99}]
	var refuse_res := flow.evaluate_stall_offer(grandma, overpriced, Callable(DataRegistry, "get_item"))
	assert(refuse_res["decision"] == "expensive")
	assert(flow.build_stall_trade_offer(grandma, overpriced, Callable(DataRegistry, "get_item"), rng).is_empty())

	assert(flow.desire_bonus_for_stock([], PackedStringArray(["apple"])) == 0.0)
	assert(flow.desire_bonus_for_stock(fair_offer, PackedStringArray(["apple", "pear"])) > flow.desire_bonus_for_stock(fair_offer, ["cabbage"]))

	assert(GameSession.is_item_sellable_on_stall("apple"))
	assert(not GameSession.is_item_sellable_on_stall("hoe"))
	assert(not GameSession.is_item_sellable_on_stall("apple_seed"))


func _test_session_persistence() -> void:
	var test_save := "user://test_domain_save.json"
	GameSession.new_game(false)
	GameSession.add_cash(80)
	GameSession.farm.till(Vector2i(0, 0))
	GameSession.farm.plant(Vector2i(0, 0), "cabbage")
	GameSession.farm.water(Vector2i(0, 0))
	assert(GameSession.buy_upgrade("backpack_lv2")["ok"] == true)
	assert(GameSession.save_game(test_save))

	GameSession.new_game(false)
	assert(GameSession.cash == 20)
	assert(GameSession.load_game(test_save))
	assert(GameSession.cash == 40)
	assert(GameSession.inventory.capacity == 24)
	assert(GameSession.farm.get_plot(Vector2i(0, 0))["crop_id"] == "cabbage")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(test_save))


func _test_new_game_initial_backpack_and_funds() -> void:
	GameSession.new_game(false)
	assert(GameSession.cash == 20)
	assert(int(DataRegistry.get_world_config().get("starting_cash", -1)) == 20)
	assert(GameSession.inventory.capacity == 18)
	assert(GameSession.inventory.slots.size() == 18)
	assert(GameSession.inventory.active_hotbar_index == 0)

	var expected_slots := [
		{"item_id": "hoe", "qty": 1},
		{"item_id": "watering_can", "qty": 1},
		{"item_id": "sickle", "qty": 1},
		{"item_id": "apple_seed", "qty": 4},
		{"item_id": "cabbage_seed", "qty": 4},
		{"item_id": "apple", "qty": 4},
		{"item_id": "pear", "qty": 2},
		{"item_id": "cabbage", "qty": 2},
	]
	for i in range(18):
		var slot := GameSession.inventory.get_slot(i)
		if i < expected_slots.size():
			assert(str(slot.get("item_id", "")) == expected_slots[i]["item_id"])
			assert(int(slot.get("qty", 0)) == expected_slots[i]["qty"])
		else:
			assert(str(slot.get("item_id", "")) == "")
			assert(int(slot.get("qty", 0)) == 0)

	var expected_totals := {
		"hoe": 1,
		"watering_can": 1,
		"sickle": 1,
		"apple_seed": 4,
		"cabbage_seed": 4,
		"apple": 4,
		"pear": 2,
		"cabbage": 2,
	}
	for item_id in expected_totals.keys():
		assert(GameSession.inventory.count_item(item_id) == int(expected_totals[item_id]))

	for tool_id in ["hoe", "watering_can", "sickle"]:
		var tool_info := DataRegistry.get_item(tool_id)
		assert(str(tool_info.get("category", "")) == "tool")
		assert(int(tool_info.get("max_stack", 0)) == 1)

	for seed_id in ["apple_seed", "pear_seed", "banana_seed", "grape_seed", "cabbage_seed", "tomato_seed", "cucumber_seed", "potato_seed"]:
		var seed_info := DataRegistry.get_item(seed_id)
		assert(str(seed_info.get("category", "")) == "seed")
		assert(int(seed_info.get("max_stack", 0)) == 99)

	for produce_id in ["apple", "pear", "banana", "grape", "cabbage", "tomato", "cucumber", "potato"]:
		var prod_info := DataRegistry.get_item(produce_id)
		assert(str(prod_info.get("category", "")) == "produce")
		assert(int(prod_info.get("max_stack", 0)) == 99)
		var icon_path := str(prod_info.get("icon", ""))
		assert(icon_path.ends_with(".png"))
		assert(ResourceLoader.exists(icon_path))
		assert(DataRegistry.load_texture(icon_path) != null)


func _test_retro_backpack_ui_invariants() -> void:
	# 1. Verify RetroTownTheme factories & button styles
	assert(RetroTownTheme.make_panel_style(false) != null)
	assert(RetroTownTheme.make_panel_style(true) != null)
	assert(RetroTownTheme.make_clean_panel_style(false) != null)
	assert(RetroTownTheme.make_clean_panel_style(true) != null)
	assert(RetroTownTheme.make_hud_style() != null)
	assert(RetroTownTheme.make_subcard_style() != null)
	assert(RetroTownTheme.make_woven_tray_style() != null)
	assert(RetroTownTheme.make_qty_badge_style() != null)
	for cat in ["tool", "seed", "consumable", "produce"]:
		assert(RetroTownTheme.make_category_badge_style(cat) != null)
	for s_hover in [false, true]:
		assert(RetroTownTheme.make_bamboo_slot_style(s_hover) != null)
	assert(RetroTownTheme.make_bamboo_slot_style(false, true, false, false) != null)
	assert(RetroTownTheme.make_bamboo_slot_style(false, true, true, false) != null)
	assert(RetroTownTheme.make_bamboo_slot_style(false, true, false, true) != null)

	var std_btn := RetroTownTheme.make_button("测试", "wood")
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		assert(std_btn.get_theme_stylebox(state_name) != null)
	std_btn.queue_free()

	var icon_btn := RetroTownTheme.make_icon_button("×", "wood", Vector2(26.0, 26.0))
	for state_name in ["normal", "hover", "pressed", "disabled"]:
		assert(icon_btn.get_theme_stylebox(state_name) != null)
	icon_btn.queue_free()

	# 2. Instantiate BackpackModal & StallModal in a 1280x720 CanvasLayer
	GameSession.new_game(false)
	GameSession.inventory.add_item("fertilizer", 2)

	var layer := CanvasLayer.new()
	add_child(layer)

	var bp_modal := BackpackModal.new()
	layer.add_child(bp_modal)
	bp_modal.visible = true
	bp_modal.refresh()

	var stall_modal := StallModal.new()
	layer.add_child(stall_modal)
	stall_modal.visible = true
	stall_modal.refresh()

	await get_tree().process_frame
	await get_tree().process_frame

	# Verify close_x button margins and text
	var close_x := bp_modal.find_child("CloseButton", true, false) as Button
	assert(close_x != null)
	assert(close_x.text == "×")
	var close_style := close_x.get_theme_stylebox("normal")
	assert(close_style != null)
	assert(close_x.size.x >= close_style.content_margin_left + close_style.content_margin_right + 8.0)
	assert(close_x.size.y >= close_style.content_margin_top + close_style.content_margin_bottom + 10.0)

	# Verify BackpackModal bounds & grid tile_size (18 slots)
	var bp_view := bp_modal._backpack_view as BackpackGridView
	assert(bp_view != null)
	assert(bp_view.tile_size == Vector2(52.0, 50.0))
	assert(bp_view.get_theme_stylebox("panel") is StyleBoxFlat)
	assert(bp_modal.position.x >= 12.0 and bp_modal.position.y >= 12.0)
	assert(bp_modal.position.x + bp_modal.size.x <= 1268.0)
	assert(bp_modal.position.y + bp_modal.size.y <= 708.0)

	# Verify StallModal bounds & grid tile_size (base 6x4 + 18 slots)
	assert(stall_modal._backpack_view != null)
	assert(stall_modal._backpack_view.tile_size == Vector2(52.0, 50.0))
	assert(stall_modal.size.x <= 1256.0 and stall_modal.size.y <= 696.0)
	assert(stall_modal.position.x >= 12.0 and stall_modal.position.y >= 12.0)
	assert(stall_modal.position.x + stall_modal.size.x <= 1268.0)
	assert(stall_modal.position.y + stall_modal.size.y <= 708.0)

	# Inspect slot tiles inside BackpackGridView
	var grid := bp_view._grid as GridContainer
	assert(grid != null)
	assert(grid.get_child_count() == 18)

	# Verify all 20 items in DataRegistry have valid icon paths & loadable textures
	var all_ids := [
		"hoe", "watering_can", "sickle", "fertilizer",
		"apple_seed", "pear_seed", "banana_seed", "grape_seed",
		"cabbage_seed", "tomato_seed", "cucumber_seed", "potato_seed",
		"apple", "pear", "banana", "grape", "cabbage", "tomato", "cucumber", "potato",
	]
	for item_id in all_ids:
		var info := DataRegistry.get_item(item_id)
		var ipath := str(info.get("icon", ""))
		assert(not ipath.is_empty() and ResourceLoader.exists(ipath), "Missing icon for %s" % item_id)

	# Slot 0: hoe (tool, with icon, max_stack=1 -> NO qty badge)
	var hoe_tile := grid.get_child(0) as BackpackSlotTile
	assert(hoe_tile != null and hoe_tile.item_id == "hoe")
	assert(hoe_tile.icon_tex != null)
	var hoe_ico := hoe_tile.get_node_or_null("ItemIcon") as TextureRect
	assert(hoe_ico != null and hoe_ico.texture != null)
	assert(hoe_tile.get_node_or_null("QtyBadge") == null)
	var hoe_preview := hoe_tile.build_drag_preview()
	assert(hoe_preview != null and hoe_preview is PanelContainer)
	assert(hoe_preview.custom_minimum_size == Vector2(46.0, 46.0))
	hoe_preview.queue_free()

	# Slot 3: apple_seed (seed, with icon, qty=4 -> visible qty badge with opaque dark fill)
	var seed_tile := grid.get_child(3) as BackpackSlotTile
	assert(seed_tile != null and seed_tile.item_id == "apple_seed")
	assert(seed_tile.icon_tex != null)
	var seed_ico := seed_tile.get_node_or_null("ItemIcon") as TextureRect
	var seed_qty_box := seed_tile.get_node_or_null("QtyBadge") as PanelContainer
	var seed_qty := seed_tile.get_node_or_null("QtyBadge/QtyLabel") as Label
	assert(seed_ico != null and seed_ico.texture != null)
	assert(seed_qty_box != null and seed_qty_box.visible)
	assert(seed_qty != null and seed_qty.text == "4")
	var seed_qty_style := seed_qty_box.get_theme_stylebox("panel") as StyleBoxFlat
	assert(seed_qty_style != null and seed_qty_style.bg_color.a >= 0.85)
	var seed_preview := seed_tile.build_drag_preview()
	assert(seed_preview != null and seed_preview is PanelContainer)
	seed_preview.queue_free()

	# Slot 5: apple (produce, icon_tex != null, qty=4)
	var apple_tile := grid.get_child(5) as BackpackSlotTile
	assert(apple_tile != null and apple_tile.item_id == "apple")
	assert(apple_tile.icon_tex != null)
	var apple_ico := apple_tile.get_node_or_null("ItemIcon") as TextureRect
	var apple_qty := apple_tile.get_node_or_null("QtyBadge/QtyLabel") as Label
	assert(apple_ico != null and apple_ico.texture != null)
	assert(apple_qty != null and apple_qty.text == "4")
	var apple_preview := apple_tile.build_drag_preview()
	assert(apple_preview != null and apple_preview is PanelContainer)
	apple_preview.queue_free()

	# Slot 8: fertilizer (consumable, with icon, qty=2)
	var fert_tile := grid.get_child(8) as BackpackSlotTile
	assert(fert_tile != null and fert_tile.item_id == "fertilizer")
	assert(fert_tile.icon_tex != null)
	var fert_ico := fert_tile.get_node_or_null("ItemIcon") as TextureRect
	var fert_qty_box := fert_tile.get_node_or_null("QtyBadge") as PanelContainer
	var fert_qty := fert_tile.get_node_or_null("QtyBadge/QtyLabel") as Label
	assert(fert_ico != null and fert_ico.texture != null)
	assert(fert_qty_box != null and fert_qty != null and fert_qty.text == "2")

	# Slot 9 (empty) vs occupied style & click selection state
	var empty_tile := grid.get_child(9) as BackpackSlotTile
	assert(empty_tile != null and empty_tile.item_id == "")
	assert(empty_tile.get_theme_stylebox("normal") != apple_tile.get_theme_stylebox("normal"))
	bp_view._on_tile_pressed(5)
	assert(bp_view.get_selected_slot() == 5)
	var sel_style := apple_tile.get_theme_stylebox("normal") as StyleBoxFlat
	assert(sel_style != null and sel_style.border_color == RetroTownTheme.SEAL_RED)
	assert(bp_view._can_drop_data(Vector2.ZERO, {"source": "stall_grid", "uid": 1}))
	assert(apple_tile._can_drop_data(Vector2.ZERO, {"source": "backpack_slot", "slot_idx": 0}))

	# Empty slot hover/press must NOT emit slot_selected; press clears _selected_slot to -1
	var emitted_selections: Array[int] = []
	var sel_cb := func(idx: int) -> void: emitted_selections.append(idx)
	bp_view.slot_selected.connect(sel_cb)
	apple_tile.mouse_entered.emit()
	assert(emitted_selections == [5])
	emitted_selections.clear()
	empty_tile.mouse_entered.emit()
	assert(emitted_selections.is_empty())
	assert(bp_view.get_selected_slot() == 5)
	empty_tile.pressed.emit()
	assert(emitted_selections.is_empty())
	assert(bp_view.get_selected_slot() == -1)

	# Drag-swap with EventBus.inventory_changed wired to BackpackModal.refresh()
	var refresh_cb := Callable(bp_modal, "refresh")
	EventBus.inventory_changed.connect(refresh_cb)
	(grid.get_child(0) as BackpackSlotTile).pressed.emit()
	assert(bp_view.get_selected_slot() == 0)
	emitted_selections.clear()
	var slot10 := grid.get_child(10) as BackpackSlotTile
	assert(slot10.item_id == "")
	slot10._drop_data(Vector2(10.0, 10.0), {"source": "backpack_slot", "slot_idx": 0})
	await get_tree().process_frame
	assert(bp_view.get_selected_slot() == 10)
	assert(str(GameSession.inventory.get_slot(0).get("item_id", "")) == "")
	assert(str(GameSession.inventory.get_slot(10).get("item_id", "")) == "hoe")
	var moved_hoe_tile := grid.get_child(10) as BackpackSlotTile
	assert(moved_hoe_tile.item_id == "hoe")
	var moved_sel_style := moved_hoe_tile.get_theme_stylebox("normal") as StyleBoxFlat
	assert(moved_sel_style != null and moved_sel_style.border_color == RetroTownTheme.SEAL_RED)

	# Swap occupied slot 10 (hoe) -> occupied slot 5 (apple) also preserves selection at 5
	var slot5 := grid.get_child(5) as BackpackSlotTile
	slot5._drop_data(Vector2(10.0, 10.0), {"source": "backpack_slot", "slot_idx": 10})
	await get_tree().process_frame
	assert(bp_view.get_selected_slot() == 5)
	assert(str(GameSession.inventory.get_slot(5).get("item_id", "")) == "hoe")
	assert(str(GameSession.inventory.get_slot(10).get("item_id", "")) == "apple")

	# Direct _get_drag_data outside active drag must not error or leak nodes
	var drag_payload: Variant = (grid.get_child(5) as BackpackSlotTile)._get_drag_data(Vector2(10.0, 10.0))
	assert(drag_payload is Dictionary and str((drag_payload as Dictionary).get("item_id", "")) == "hoe")
	assert((grid.get_child(0) as BackpackSlotTile)._get_drag_data(Vector2(10.0, 10.0)) == null)

	EventBus.inventory_changed.disconnect(refresh_cb)
	bp_view.slot_selected.disconnect(sel_cb)

	# 3. Upgraded backpack_lv2 (24 slots) & stall_lv2 (8x4) bounds
	GameSession.add_cash(500)
	assert(bool(GameSession.buy_upgrade("backpack_lv2").get("ok", false)))
	assert(bool(GameSession.buy_upgrade("stall_lv2").get("ok", false)))
	bp_modal.refresh()
	stall_modal.refresh()
	await get_tree().process_frame

	assert(grid.get_child_count() == 24)
	assert(bp_modal.position.x >= 12.0 and bp_modal.position.y >= 12.0)
	assert(bp_modal.position.x + bp_modal.size.x <= 1268.0)
	assert(bp_modal.position.y + bp_modal.size.y <= 708.0)
	assert(stall_modal._backpack_view.tile_size == Vector2(52.0, 50.0))
	assert(stall_modal.size.x <= 1256.0 and stall_modal.size.y <= 696.0)
	assert(stall_modal.position.x >= 12.0 and stall_modal.position.y >= 12.0)
	assert(stall_modal.position.x + stall_modal.size.x <= 1268.0)
	assert(stall_modal.position.y + stall_modal.size.y <= 708.0)

	# Verify ALL 12 iconless items at qty=1 (and qty=99 for stackables) have zero overlap or clipping
	var norm_st := RetroTownTheme.make_bamboo_slot_style(false, true, false, false)
	var hov_st := RetroTownTheme.make_bamboo_slot_style(true, true, false, false)
	var iconless_ids := [
		"hoe", "watering_can", "sickle", "fertilizer",
		"apple_seed", "pear_seed", "banana_seed", "grape_seed",
		"cabbage_seed", "tomato_seed", "cucumber_seed", "potato_seed",
	]
	for item_id in iconless_ids:
		var info := DataRegistry.get_item(item_id)
		var max_stack := int(info.get("max_stack", 99))
		var test_qty := 1 if max_stack <= 1 else 99
		var probe_tile := BackpackSlotTile.new()
		probe_tile.setup(0, item_id, test_qty, Vector2i(1, 1), null, norm_st, hov_st, Vector2(52.0, 50.0))
		layer.add_child(probe_tile)
		await get_tree().process_frame
		var c_box := probe_tile.get_node_or_null("CategoryBadge") as PanelContainer
		var n_lbl := probe_tile.get_node_or_null("ItemShortLabel") as Label
		var q_box := probe_tile.get_node_or_null("QtyBadge") as PanelContainer
		assert(c_box != null and n_lbl != null)
		assert(c_box.get_rect().position.y >= 0.0)
		assert(c_box.get_rect().end.y <= n_lbl.get_rect().position.y)
		var n_font := n_lbl.get_theme_font("font")
		var n_fsz := n_lbl.get_theme_font_size("font_size")
		assert(n_font.get_string_size(n_lbl.text, HORIZONTAL_ALIGNMENT_LEFT, -1, n_fsz).x <= n_lbl.size.x)
		assert(n_lbl.get_minimum_size().y <= n_lbl.size.y)
		if max_stack <= 1:
			assert(q_box == null)
		else:
			assert(q_box != null)
			assert(n_lbl.get_rect().end.y <= q_box.get_rect().position.y)
			assert(q_box.get_rect().end.x <= 52.0 and q_box.get_rect().end.y <= 50.0)
		probe_tile.queue_free()
	await get_tree().process_frame

	# Clean teardown to avoid ObjectDB leaks
	bp_modal.queue_free()
	stall_modal.queue_free()
	layer.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
