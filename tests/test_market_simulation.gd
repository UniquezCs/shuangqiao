extends Node2D
## Pure domain & session market simulation tests (spatial stall pricing, customer offer evaluation,
## shop purchases & upgrades, welfare lottery, daily ledger summary, and JSON save/load roundtrip).


func _ready() -> void:
	await _run_tests()
	print("test_market_simulation: PASS")
	get_tree().quit(0)


func _run_tests() -> void:
	GameSession.new_game(false)
	assert(ResourceLoader.exists("res://scenes/main.tscn"))
	assert(ResourceLoader.exists("res://scenes/maps/town_market.tscn"))
	assert(str(DataRegistry.get_item("apple").get("icon", "")) == "res://assets/sprites_2d/items/apple.png")

	# Verify all 4 customer archetypes carry valid SpriteFrames paths in customers.json
	for cid in ["grandma", "student", "worker", "youth"]:
		var cust := DataRegistry.get_customer(cid)
		assert(not cust.is_empty(), "Missing customer archetype %s" % cid)
		var sf_path := str(cust.get("sprite_frames", ""))
		assert(not sf_path.is_empty() and ResourceLoader.exists(sf_path), "Missing sprite_frames for %s" % cid)

	# Verify non-produce items cannot be placed on blanket stall
	var hoe_slot := _find_slot_with("hoe")
	var seed_slot := _find_slot_with("apple_seed")
	assert(hoe_slot >= 0 and seed_slot >= 0)
	assert(GameSession.place_inventory_item_on_stall_grid(hoe_slot, 0, 0, 1, 1).is_empty())
	assert(GameSession.place_inventory_item_on_stall_grid(seed_slot, 0, 0, 1, 1).is_empty())

	var eval_rng := RandomNumberGenerator.new()
	eval_rng.seed = 42

	# 1. Customer offer evaluation within fair price + spatial stall sale accounting
	var apple_slot := _find_slot_with("apple")
	assert(apple_slot >= 0)
	var p1 := GameSession.place_inventory_item_on_stall_grid(apple_slot, 0, 0, 1, 1, 14)
	assert(not p1.is_empty())
	apple_slot = _find_slot_with("apple")
	var p2 := GameSession.place_inventory_item_on_stall_grid(apple_slot, 1, 0, 1, 1, 14)
	assert(not p2.is_empty())
	GameSession.stall.open_stall(Vector2(3280.0, 2402.0))

	var grandma_cfg := DataRegistry.get_customer("grandma")
	assert(not grandma_cfg.is_empty())
	var offer := GameSession.npc_flow.evaluate_stall_offer(
		grandma_cfg,
		GameSession.stall.get_stocked_entries(),
		Callable(DataRegistry, "get_item"),
		eval_rng
	)
	assert(str(offer.get("decision", "")) == "buy")
	var entry: Dictionary = offer.get("entry", {})
	var sold := GameSession.stall.sell_placement_by_item(str(entry.get("item_id", "")), int(entry.get("uid", -1)))
	assert(str(sold.get("item_id", "")) == "apple")
	var rev := int(sold.get("revenue", 0))
	assert(rev == 14)

	var cash_before := GameSession.cash
	GameSession.add_cash(rev)
	GameSession.economy.record_sale(str(sold.get("item_id", "")), int(sold.get("qty", 0)), rev)
	assert(GameSession.cash == cash_before + 14)
	assert(GameSession.stall.total_stock() == 1)

	# 2. Customer refuses absurdly overpriced item
	GameSession.pack_up_stall()
	apple_slot = _find_slot_with("apple")
	assert(apple_slot >= 0)
	assert(not GameSession.place_inventory_item_on_stall_grid(apple_slot, 0, 0, 1, 1, 99).is_empty())
	GameSession.stall.open_stall(Vector2(3280.0, 2402.0))
	var student_cfg := DataRegistry.get_customer("student")
	assert(not student_cfg.is_empty())
	var refuse_offer := GameSession.npc_flow.evaluate_stall_offer(
		student_cfg,
		GameSession.stall.get_stocked_entries(),
		Callable(DataRegistry, "get_item"),
		eval_rng
	)
	assert(str(refuse_offer.get("decision", "")) == "expensive")
	assert(GameSession.stall.total_stock() == 1)

	# 3. Supply coop purchase + backpack & stall upgrades
	GameSession.add_cash(200)
	var buy_seed := GameSession.buy_shop_item("tomato_seed", 2)
	assert(bool(buy_seed.get("ok", false)))
	assert(GameSession.inventory.count_item("tomato_seed") == 2)
	assert(bool(GameSession.buy_upgrade("backpack_lv2").get("ok", false)))
	assert(GameSession.inventory.capacity == 24)
	assert(bool(GameSession.buy_upgrade("stall_lv2").get("ok", false)))
	assert(GameSession.stall.grid_cols == 8 and GameSession.stall.grid_rows == 4)

	# 4. Welfare lottery & begging ledger
	var lot_rng := RandomNumberGenerator.new()
	lot_rng.seed = 777
	var lot := GameSession.play_lottery(lot_rng)
	assert(bool(lot.get("ok", false)))
	GameSession.economy.record_begging_tip(3)

	# 5. Daily summary + Save & Load JSON roundtrip
	var save_path := "user://test_market_sim_save.json"
	GameSession.clock.day = 3
	var saved_cash := GameSession.cash
	assert(GameSession.save_game(save_path))
	GameSession.new_game(false)
	assert(GameSession.clock.day == 1)
	assert(GameSession.load_game(save_path))
	assert(GameSession.clock.day == 3)
	assert(GameSession.cash == saved_cash)
	assert(GameSession.inventory.capacity == 24)
	assert(GameSession.stall.grid_cols == 8)
	var summary := GameSession.sleep_and_advance_day()
	assert(int(summary.get("day", 0)) == 3)
	assert(GameSession.clock.day == 4)

	if FileAccess.file_exists(save_path):
		DirAccess.remove_absolute(save_path)
	var auto_save := GameSession.get_save_path()
	if FileAccess.file_exists(auto_save):
		DirAccess.remove_absolute(auto_save)
	await get_tree().process_frame
	await get_tree().process_frame


func _find_slot_with(item_id: String) -> int:
	for i in range(GameSession.inventory.capacity):
		if str(GameSession.inventory.get_slot(i).get("item_id", "")) == item_id:
			return i
	return -1
