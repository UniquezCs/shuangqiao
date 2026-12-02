extends Node2D

const InventoryModel := preload("res://src/domain/inventory_model.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const StallModel := preload("res://src/domain/stall_model.gd")
const ClockModel := preload("res://src/domain/clock_model.gd")
const EconomyService := preload("res://src/domain/economy_service.gd")
const NpcFlowModel := preload("res://src/domain/npc_flow_model.gd")


func _ready() -> void:
	_test_inventory_and_hotbar()
	_test_farm_growth_and_fertilizer()
	_test_stall_and_pricing()
	_test_clock_ambient_and_shadows()
	_test_economy_and_npc_eval()
	_test_session_persistence()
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
	var stall := StallModel.new(4)
	assert(stall.get_visual_state() == "empty")
	assert(stall.stock_item("apple", 4, 15) == 4)
	assert(stall.get_visual_state() == "loaded")
	stall.open_stall(Vector2(600, 420))
	var sale := stall.sell_from_slot(0, 2)
	assert(int(sale["revenue"]) == 30)
	assert(stall.get_visual_state() == "low")
	var sale2 := stall.sell_from_slot(0, 2)
	assert(int(sale2["revenue"]) == 30)
	assert(stall.get_visual_state() == "dirty")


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
	var fair_offer: Array[Dictionary] = [{"slot_idx": 0, "item_id": "apple", "qty": 3, "unit_price": 15}]
	var buy_res := flow.evaluate_stall_offer(grandma, fair_offer, Callable(DataRegistry, "get_item"))
	assert(buy_res["decision"] == "buy")

	var overpriced: Array[Dictionary] = [{"slot_idx": 0, "item_id": "apple", "qty": 3, "unit_price": 99}]
	var refuse_res := flow.evaluate_stall_offer(grandma, overpriced, Callable(DataRegistry, "get_item"))
	assert(refuse_res["decision"] == "expensive")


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
