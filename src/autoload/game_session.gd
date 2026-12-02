extends Node
## Single source of truth for runtime game state, persistence, and gameplay commands.

const InventoryModel := preload("res://src/domain/inventory_model.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const StallModel := preload("res://src/domain/stall_model.gd")
const ClockModel := preload("res://src/domain/clock_model.gd")
const EconomyService := preload("res://src/domain/economy_service.gd")
const NpcFlowModel := preload("res://src/domain/npc_flow_model.gd")

var inventory: InventoryModel
var farm: FarmModel
var stall: StallModel
var clock: ClockModel
var economy: EconomyService
var npc_flow: NpcFlowModel

var cash: int = 20
var current_map_id: String = "house"
var current_spawn_id: String = "default"
var is_begging: bool = false
var foraged_spots_today: Dictionary = {}
var owned_upgrades: Dictionary = {}


func _ready() -> void:
	_init_models()
	new_game(false)


func _init_models() -> void:
	inventory = InventoryModel.new(16, Callable(DataRegistry, "get_item"))
	farm = FarmModel.new(Callable(DataRegistry, "get_crop"))
	stall = StallModel.new(4)
	clock = ClockModel.new()
	clock.configure(DataRegistry.get_world_config().get("clock", {}))
	economy = EconomyService.new()
	npc_flow = NpcFlowModel.new()


func new_game(save_immediately: bool = false) -> void:
	_init_models()
	var world_cfg := DataRegistry.get_world_config()
	cash = int(world_cfg.get("starting_cash", 20))
	current_map_id = "house"
	current_spawn_id = "default"
	is_begging = false
	foraged_spots_today.clear()
	owned_upgrades.clear()

	inventory.add_item("hoe", 1)
	inventory.add_item("watering_can", 1)
	inventory.add_item("sickle", 1)
	inventory.add_item("apple_seed", 4)
	inventory.add_item("cabbage_seed", 4)
	inventory.add_item("apple", 2)

	emit_all_signals()
	if save_immediately:
		save_game()


func emit_all_signals() -> void:
	EventBus.cash_changed.emit(cash)
	EventBus.inventory_changed.emit()
	EventBus.hotbar_changed.emit(inventory.active_hotbar_index)
	EventBus.farm_changed.emit()
	EventBus.stall_changed.emit()
	EventBus.clock_changed.emit(clock.get_time_string(), clock.get_phase_label())


func add_cash(amount: int) -> void:
	if amount == 0:
		return
	cash = maxi(0, cash + amount)
	EventBus.cash_changed.emit(cash)


func spend_cash(amount: int) -> bool:
	if amount < 0 or cash < amount:
		return false
	cash -= amount
	EventBus.cash_changed.emit(cash)
	return true


func buy_shop_item(item_id: String, qty: int = 1) -> Dictionary:
	var item := DataRegistry.get_item(item_id)
	if item.is_empty() or qty <= 0:
		return {"ok": false, "reason": "商品无效"}
	var total_cost := int(item.get("buy_price", 0)) * qty
	if total_cost <= 0:
		return {"ok": false, "reason": "该物品不可购买"}
	if cash < total_cost:
		return {"ok": false, "reason": "现金不足，需要 ¥%d" % total_cost}
	var added := inventory.add_item(item_id, qty)
	if added < qty:
		if added > 0:
			inventory.remove_item(item_id, added)
		return {"ok": false, "reason": "背包空间不足"}
	spend_cash(total_cost)
	economy.record_shop_purchase(total_cost)
	EventBus.inventory_changed.emit()
	return {"ok": true, "cost": total_cost, "name": str(item.get("name", item_id))}


func buy_upgrade(upgrade_id: String) -> Dictionary:
	if bool(owned_upgrades.get(upgrade_id, false)):
		return {"ok": false, "reason": "已购买该升级"}
	var upgrades: Array = DataRegistry.get_world_config().get("upgrades", [])
	for u in upgrades:
		if u is Dictionary and str((u as Dictionary).get("id", "")) == upgrade_id:
			var d := u as Dictionary
			var price := int(d.get("price", 0))
			if cash < price:
				return {"ok": false, "reason": "现金不足，需要 ¥%d" % price}
			spend_cash(price)
			economy.record_shop_purchase(price)
			owned_upgrades[upgrade_id] = true
			if upgrade_id == "backpack_lv2":
				inventory.set_capacity(24)
				EventBus.inventory_changed.emit()
			elif upgrade_id == "stall_lv2":
				stall.set_max_slots(6)
				EventBus.stall_changed.emit()
			return {"ok": true, "name": str(d.get("name", upgrade_id))}
	return {"ok": false, "reason": "未知升级项"}


func play_lottery(rng: RandomNumberGenerator = null) -> Dictionary:
	var lottery_cfg: Dictionary = DataRegistry.get_world_config().get("lottery", {})
	var price := int(lottery_cfg.get("ticket_price", 2))
	if not spend_cash(price):
		return {"ok": false, "reason": "现金不足 ¥%d" % price}
	var tiers: Array = lottery_cfg.get("tiers", [])
	var result := economy.draw_lottery(tiers, rng)
	var prize := int(result.get("prize", 0))
	if prize > 0:
		add_cash(prize)
	economy.record_lottery_play(price, prize)
	return {"ok": true, "name": str(result.get("name", "")), "prize": prize, "cost": price}


func move_inventory_to_stall(inv_slot_idx: int, qty: int, unit_price: int) -> bool:
	var slot := inventory.get_slot(inv_slot_idx)
	var item_id := str(slot.get("item_id", ""))
	var avail := int(slot.get("qty", 0))
	if item_id.is_empty() or avail <= 0 or qty <= 0:
		return false
	var take := mini(qty, avail)
	var stocked := stall.stock_item(item_id, take, unit_price)
	if stocked <= 0:
		return false
	inventory.remove_from_slot(inv_slot_idx, stocked)
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()
	return true


func return_stall_slot_to_inventory(stall_slot_idx: int) -> bool:
	var removed := stall.unstock_slot(stall_slot_idx)
	var id := str(removed.get("item_id", ""))
	var q := int(removed.get("qty", 0))
	if id.is_empty() or q <= 0:
		return false
	var added := inventory.add_item(id, q)
	if added < q:
		stall.stock_item(id, q - added, maxi(1, int(DataRegistry.get_item(id).get("base_sell_price", 10))))
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()
	return true


func pack_up_stall() -> void:
	stall.pack_up_to_inventory(inventory)
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()


func get_item_stall_size(item_id: String) -> Vector2i:
	var info := DataRegistry.get_item(item_id)
	var raw: Variant = info.get("stall_size", [1, 1])
	if raw is Array and (raw as Array).size() >= 2:
		return Vector2i(maxi(1, int(raw[0])), maxi(1, int(raw[1])))
	return Vector2i(1, 1)


func get_stall_item_price(item_id: String) -> int:
	var existing := stall.get_item_price(item_id)
	if existing > 0:
		return existing
	var info := DataRegistry.get_item(item_id)
	return maxi(1, int(info.get("base_sell_price", 10)) + 2)


func place_inventory_item_on_stall_grid(inv_slot_idx: int, x: int, y: int, w: int, h: int, unit_price: int = -1) -> Dictionary:
	var slot := inventory.get_slot(inv_slot_idx)
	var item_id := str(slot.get("item_id", ""))
	var avail := int(slot.get("qty", 0))
	if item_id.is_empty() or avail <= 0:
		return {}
	if not stall.can_place_at(x, y, w, h):
		return {}
	var final_price := unit_price if unit_price > 0 else get_stall_item_price(item_id)
	var placed := stall.place_item(item_id, x, y, w, h, final_price)
	if placed.is_empty():
		return {}
	inventory.remove_from_slot(inv_slot_idx, 1)
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()
	return placed


func return_stall_placement_to_inventory(uid: int) -> bool:
	var removed := stall.remove_placement(uid)
	if removed.is_empty():
		return false
	var item_id := str(removed.get("item_id", ""))
	var added := inventory.add_item(item_id, 1)
	if added < 1:
		stall.place_item(
			item_id,
			int(removed.get("x", 0)),
			int(removed.get("y", 0)),
			int(removed.get("w", 1)),
			int(removed.get("h", 1)),
			int(removed.get("unit_price", 10))
		)
		return false
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()
	return true


func sleep_and_advance_day() -> Dictionary:
	if stall.is_open:
		pack_up_stall()
	is_begging = false
	var finished_day := clock.day
	var summary := economy.build_daily_summary(finished_day, cash)
	farm.advance_day()
	clock.next_day()
	foraged_spots_today.clear()
	economy.reset_daily_ledger()
	save_game()
	emit_all_signals()
	EventBus.daily_summary_requested.emit(summary)
	return summary


func get_save_path(custom_path: String = "") -> String:
	if not custom_path.is_empty():
		return custom_path
	return str(DataRegistry.get_world_config().get("save_path", "user://shuangqiao_save.json"))


func has_save(custom_path: String = "") -> bool:
	return FileAccess.file_exists(get_save_path(custom_path))


func save_game(custom_path: String = "") -> bool:
	var payload := {
		"version": 1,
		"cash": cash,
		"current_map_id": current_map_id,
		"current_spawn_id": current_spawn_id,
		"foraged_spots_today": foraged_spots_today.duplicate(),
		"owned_upgrades": owned_upgrades.duplicate(),
		"inventory": inventory.to_dict(),
		"farm": farm.to_dict(),
		"stall": stall.to_dict(),
		"clock": clock.to_dict(),
		"economy": economy.to_dict(),
	}
	var file := FileAccess.open(get_save_path(custom_path), FileAccess.WRITE)
	if file == null:
		push_error("GameSession: failed to open save path %s" % get_save_path(custom_path))
		return false
	file.store_string(JSON.stringify(payload, "  "))
	return true


func load_game(custom_path: String = "") -> bool:
	var path := get_save_path(custom_path)
	if not FileAccess.file_exists(path):
		return false
	var raw := FileAccess.get_file_as_string(path)
	var parsed: Variant = JSON.parse_string(raw)
	if not (parsed is Dictionary):
		return false
	var data := parsed as Dictionary
	_init_models()
	cash = int(data.get("cash", 20))
	current_map_id = str(data.get("current_map_id", "house"))
	current_spawn_id = str(data.get("current_spawn_id", "default"))
	is_begging = false
	foraged_spots_today = (data.get("foraged_spots_today", {}) as Dictionary).duplicate()
	owned_upgrades = (data.get("owned_upgrades", {}) as Dictionary).duplicate()
	if data.get("inventory") is Dictionary:
		inventory.from_dict(data["inventory"] as Dictionary)
	if data.get("farm") is Dictionary:
		farm.from_dict(data["farm"] as Dictionary)
	if data.get("stall") is Dictionary:
		stall.from_dict(data["stall"] as Dictionary)
	if data.get("clock") is Dictionary:
		clock.from_dict(data["clock"] as Dictionary)
	if data.get("economy") is Dictionary:
		economy.from_dict(data["economy"] as Dictionary)
	emit_all_signals()
	return true
