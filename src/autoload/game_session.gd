extends Node
## Single source of truth for runtime game state, persistence, and gameplay commands.

const InventoryModel := preload("res://src/domain/inventory_model.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const StallModel := preload("res://src/domain/stall_model.gd")
const ClockModel := preload("res://src/domain/clock_model.gd")
const EconomyService := preload("res://src/domain/economy_service.gd")
const NpcFlowModel := preload("res://src/domain/npc_flow_model.gd")
const StaminaModel := preload("res://src/domain/stamina_model.gd")
const RumorService := preload("res://src/domain/rumor_service.gd")
const BillModel := preload("res://src/domain/bill_model.gd")

var inventory: InventoryModel
var farm: FarmModel
var stall: StallModel
var clock: ClockModel
var economy: EconomyService
var npc_flow: NpcFlowModel
var stamina: StaminaModel
var rumor: RumorService
var bill: BillModel

var cash: int = 20
var current_map_id: String = "town_market"
var current_spawn_id: String = "default"
var current_zone_id: String = "street"
var is_begging: bool = false
var foraged_spots_today: Dictionary = {}
var brick_shifts_today: int = 0
var mountain_traps: Array[Dictionary] = []
var owned_upgrades: Dictionary = {}
var family_flags: Dictionary = {"father_bond": 0, "daughter_gifts": [], "last_bill_outcome": {}}
var intro_pending: bool = false
var _last_emitted_stamina_int: int = 100
var _trap_seq: int = 0


func _ready() -> void:
	_init_models()
	new_game(false)


func _init_models() -> void:
	var world_cfg := DataRegistry.get_world_config()
	inventory = InventoryModel.new(18, Callable(DataRegistry, "get_item"))
	farm = FarmModel.new(Callable(DataRegistry, "get_crop"))
	stall = StallModel.new(6, 4)
	clock = ClockModel.new()
	clock.configure(world_cfg.get("clock", {}))
	economy = EconomyService.new()
	npc_flow = NpcFlowModel.new()
	stamina = StaminaModel.new()
	stamina.configure(world_cfg.get("stamina", {}))
	rumor = RumorService.new()
	rumor.configure(DataRegistry.get_rumors_config())
	bill = BillModel.new()
	bill.configure(world_cfg.get("bill", {}))


func new_game(save_immediately: bool = false) -> void:
	_init_models()
	var world_cfg := DataRegistry.get_world_config()
	cash = int(world_cfg.get("starting_cash", 20))
	current_map_id = "town_market"
	current_spawn_id = "default"
	current_zone_id = "street"
	is_begging = false
	foraged_spots_today.clear()
	brick_shifts_today = 0
	mountain_traps.clear()
	_trap_seq = 0
	owned_upgrades.clear()
	family_flags = {"father_bond": 0, "daughter_gifts": [], "last_bill_outcome": {}}
	intro_pending = false
	_last_emitted_stamina_int = int(round(stamina.current))

	inventory.add_item("hoe", 1)
	inventory.add_item("watering_can", 1)
	inventory.add_item("sickle", 1)
	inventory.add_item("apple_seed", 4)
	inventory.add_item("cabbage_seed", 4)
	inventory.add_item("apple", 4)
	inventory.add_item("pear", 2)
	inventory.add_item("cabbage", 2)

	emit_all_signals()
	if save_immediately:
		save_game()


func start_story_new_game() -> void:
	new_game(false)
	current_map_id = "house"
	current_spawn_id = "bed"
	intro_pending = true


func emit_all_signals() -> void:
	EventBus.cash_changed.emit(cash)
	EventBus.inventory_changed.emit()
	EventBus.hotbar_changed.emit(inventory.active_hotbar_index)
	EventBus.farm_changed.emit()
	EventBus.stall_changed.emit()
	EventBus.clock_changed.emit(clock.get_time_string(), clock.get_phase_label())
	EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)
	EventBus.rumor_updated.emit(get_current_rumor())
	EventBus.bill_updated.emit(bill.to_dict())
	EventBus.weather_changed.emit(get_current_weather())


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
	if int(item.get("max_stack", 99)) == 1 and (inventory.count_item(item_id) >= 1 or qty > 1):
		return {"ok": false, "reason": "已经有一件%s啦，不用重复购买" % str(item.get("name", item_id))}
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
				stall.set_grid_size(8, 4)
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


func pack_up_stall() -> void:
	stall.pack_up_to_inventory(inventory)
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()


func is_item_sellable_on_stall(item_id: String) -> bool:
	if item_id.is_empty():
		return false
	var info := DataRegistry.get_item(item_id)
	if info.is_empty():
		return false
	return str(info.get("category", "")) in ["produce", "game", "fish"]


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
	if item_id.is_empty() or avail <= 0 or not is_item_sellable_on_stall(item_id):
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


func auto_place_inventory_item_on_stall(inv_slot_idx: int, prefer_rotated: bool = false) -> Dictionary:
	var slot := inventory.get_slot(inv_slot_idx)
	var item_id := str(slot.get("item_id", ""))
	var avail := int(slot.get("qty", 0))
	if item_id.is_empty() or avail <= 0:
		return {"ok": false, "reason": "格子为空"}
	if not is_item_sellable_on_stall(item_id):
		return {"ok": false, "reason": "工具或种子不可直接摆摊"}
	var sz := get_item_stall_size(item_id)
	var w := sz.y if prefer_rotated else sz.x
	var h := sz.x if prefer_rotated else sz.y
	var unit_price := get_stall_item_price(item_id)
	var placed := stall.auto_place_item(item_id, w, h, unit_price)
	if placed.is_empty() and w != h:
		placed = stall.auto_place_item(item_id, h, w, unit_price)
	if placed.is_empty():
		return {"ok": false, "reason": "摊布已放满，请先整理或收起部分货物"}
	inventory.remove_from_slot(inv_slot_idx, 1)
	EventBus.inventory_changed.emit()
	EventBus.stall_changed.emit()
	return {"ok": true, "placement": placed}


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


func sleep_and_advance_day(forced_late: bool = false) -> Dictionary:
	if stall.is_open:
		pack_up_stall()
	is_begging = false
	var finished_day := clock.day
	var bill_res := {}
	if finished_day == bill.due_day and bill.status == "pending":
		bill_res = bill.resolve_due_day(finished_day, cash)
		var paid := int(bill_res.get("paid_cash", 0))
		if paid > 0:
			spend_cash(paid)
		family_flags["last_bill_outcome"] = bill_res.duplicate()
		if str(bill_res.get("branch", "")) == "paid":
			family_flags["father_bond"] = int(family_flags.get("father_bond", 0)) + 2

	var summary := economy.build_daily_summary(finished_day, cash)
	summary["forced_late"] = forced_late
	if not bill_res.is_empty():
		summary["bill_outcome"] = bill_res
	farm.advance_day()
	clock.next_day()
	foraged_spots_today.clear()
	brick_shifts_today = 0
	_fill_traps_overnight()
	economy.reset_daily_ledger()
	stamina.reset_morning(20.0 if forced_late else 0.0)
	_last_emitted_stamina_int = int(round(stamina.current))
	if is_rainy_today():
		auto_water_planted_plots()
	if finished_day == 7:
		summary["slice_report"] = economy.build_slice_report(finished_day, cash, bill.to_dict(), family_flags)
	save_game()
	emit_all_signals()
	EventBus.daily_summary_requested.emit(summary)
	if finished_day == 7 and summary.has("slice_report"):
		EventBus.report_card_requested.emit(summary["slice_report"] as Dictionary)
	return summary


func get_stamina_cost(action_key: String) -> float:
	var cfg: Variant = DataRegistry.get_world_config().get("stamina", {})
	if cfg is Dictionary:
		return maxf(0.0, float((cfg as Dictionary).get(action_key, 0.0)))
	return 0.0


func consume_stamina(amount: float) -> bool:
	if not stamina.consume(amount):
		return false
	_last_emitted_stamina_int = int(round(stamina.current))
	EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)
	return true


func drain_sprint_stamina(delta: float) -> bool:
	var rate := get_stamina_cost("sprint_per_sec")
	if rate <= 0.0:
		rate = 1.2
	var ok := stamina.drain(rate, delta)
	var cur_int := int(round(stamina.current))
	if cur_int != _last_emitted_stamina_int or not ok:
		_last_emitted_stamina_int = cur_int
		EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)
	return ok


func recover_sitting_stamina(delta: float) -> void:
	if delta <= 0.0 or stamina.current >= stamina.max_stamina:
		return
	var rate := get_stamina_cost("sit_recover_per_sec")
	if rate <= 0.0:
		rate = 0.5
	stamina.restore(rate * delta)
	var cur_int := int(round(stamina.current))
	if cur_int != _last_emitted_stamina_int:
		_last_emitted_stamina_int = cur_int
		EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)


func eat_consumable_slot(slot_idx: int) -> Dictionary:
	var slot := inventory.get_slot(slot_idx)
	var item_id := str(slot.get("item_id", ""))
	if item_id.is_empty() or int(slot.get("qty", 0)) <= 0:
		return {"ok": false}
	var info := DataRegistry.get_item(item_id)
	var restore_amt := float(info.get("restore_stamina", 0.0))
	if restore_amt <= 0.0:
		return {"ok": false, "reason": "该物品不可直接食用"}
	var removed := inventory.remove_from_slot(slot_idx, 1)
	if int(removed.get("qty", 0)) <= 0:
		return {"ok": false}
	stamina.restore(restore_amt)
	_last_emitted_stamina_int = int(round(stamina.current))
	EventBus.inventory_changed.emit()
	EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)
	return {"ok": true, "restored": restore_amt, "name": str(info.get("name", item_id))}


func try_eat_active_hotbar_item() -> Dictionary:
	return eat_consumable_slot(inventory.active_hotbar_index)


func get_current_weather() -> String:
	return rumor.get_weather(clock.day)


func is_rainy_today() -> bool:
	return rumor.is_rainy(clock.day)


func get_current_rumor() -> Dictionary:
	return rumor.get_day_state(clock.day)


func get_item_market_price(item_id: String) -> int:
	var info := DataRegistry.get_item(item_id)
	var base := maxi(1, int(info.get("base_sell_price", 10)))
	var mult := rumor.get_price_multiplier(clock.day, item_id, current_zone_id)
	return maxi(1, int(round(float(base) * mult)))


func auto_water_planted_plots() -> void:
	for k in farm.plots.keys():
		var p := farm.plots[k] as Dictionary
		var st := str(p.get("state", ""))
		if st == FarmModel.STATE_SEEDED or st == FarmModel.STATE_GROWING:
			p["watered"] = true
	EventBus.farm_changed.emit()


func get_available_seed_options() -> Array[Dictionary]:
	var seen := {}
	var out: Array[Dictionary] = []
	for i in range(inventory.capacity):
		var s := inventory.get_slot(i)
		var iid := str(s.get("item_id", ""))
		if iid.is_empty() or int(s.get("qty", 0)) <= 0 or seen.has(iid):
			continue
		var info := DataRegistry.get_item(iid)
		if str(info.get("category", "")) == "seed" and not str(info.get("crop_id", "")).is_empty():
			seen[iid] = true
			out.append({
				"slot_idx": i,
				"item_id": iid,
				"crop_id": str(info.get("crop_id", "")),
				"name": str(info.get("name", iid)),
				"qty": inventory.count_item(iid),
			})
	return out


func farm_smart_interact(cell: Vector2i, chosen_crop_id: String = "") -> Dictionary:
	var plot := farm.get_plot(cell)
	var st := str(plot.get("state", FarmModel.STATE_EMPTY))
	if st == FarmModel.STATE_EMPTY:
		var cost := get_stamina_cost("till")
		if not consume_stamina(cost):
			return {"ok": false, "action": "till", "reason": "体力不足，先吃点豆浆油条或回屋休息！"}
		if farm.till(cell):
			var out_till := {"ok": true, "action": "till", "sfx": "till", "msg": "翻好土垄"}
			EventBus.farm_changed.emit()
			EventBus.farm_action_performed.emit(cell, "till", out_till)
			return out_till
	elif st == FarmModel.STATE_TILLED:
		var seeds := get_available_seed_options()
		if seeds.is_empty():
			return {"ok": false, "action": "plant", "reason": "竹筐里没有种子/果苗了，去供销社买一些吧！"}
		var crop_id := chosen_crop_id
		var seed_item_id := ""
		if crop_id.is_empty():
			if seeds.size() > 1:
				return {"ok": false, "needs_seed_choice": true, "options": seeds, "cell": cell}
			crop_id = str(seeds[0]["crop_id"])
			seed_item_id = str(seeds[0]["item_id"])
		else:
			for opt in seeds:
				if str(opt["crop_id"]) == crop_id:
					seed_item_id = str(opt["item_id"])
					break
		if seed_item_id.is_empty() or inventory.count_item(seed_item_id) <= 0:
			return {"ok": false, "action": "plant", "reason": "所需种子不足！"}
		if farm.plant(cell, crop_id):
			inventory.remove_item(seed_item_id, 1)
			if is_rainy_today():
				farm.water(cell)
			var out_plant := {"ok": true, "action": "plant", "sfx": "plant", "crop_id": crop_id, "msg": "已播下种子"}
			EventBus.inventory_changed.emit()
			EventBus.farm_changed.emit()
			EventBus.farm_action_performed.emit(cell, "plant", out_plant)
			return out_plant
	elif (st == FarmModel.STATE_SEEDED or st == FarmModel.STATE_GROWING) and not bool(plot.get("watered", false)):
		var cost := get_stamina_cost("water")
		if not consume_stamina(cost):
			return {"ok": false, "action": "water", "reason": "体力不足，喝碗豆浆再来浇水！"}
		if farm.water(cell):
			var out_water := {"ok": true, "action": "water", "sfx": "water", "msg": "浇足水了，明天继续长"}
			EventBus.farm_changed.emit()
			EventBus.farm_action_performed.emit(cell, "water", out_water)
			return out_water
	elif st == FarmModel.STATE_MATURE:
		var cost := get_stamina_cost("harvest")
		if not consume_stamina(cost):
			return {"ok": false, "action": "harvest", "reason": "体力不足，先歇一歇再收获！"}
		var pre_crop := str(plot.get("crop_id", ""))
		var harvested := farm.harvest(cell)
		if not harvested.is_empty():
			var iid := str(harvested["item_id"])
			var qty := int(harvested["qty"])
			inventory.add_item(iid, qty)
			var nm := str(DataRegistry.get_item(iid).get("name", iid))
			var out_harv := {"ok": true, "action": "harvest", "sfx": "harvest", "crop_id": pre_crop, "item_id": iid, "item_name": nm, "qty": qty, "msg": "收获 %s ×%d！" % [nm, qty]}
			EventBus.inventory_changed.emit()
			EventBus.farm_changed.emit()
			EventBus.farm_action_performed.emit(cell, "harvest", out_harv)
			return out_harv
	return {"ok": false, "action": "noop", "reason": "今天已经浇过水啦，明早成熟或长高~"}


func till_plot(cell: Vector2i) -> Dictionary:
	var plot := farm.get_plot(cell)
	if str(plot.get("state", FarmModel.STATE_EMPTY)) != FarmModel.STATE_EMPTY:
		return {"ok": false, "action": "till", "reason": ""}
	var cost := get_stamina_cost("till")
	if not consume_stamina(cost):
		return {"ok": false, "action": "till", "reason": "体力不足，先吃点东西或回屋休息！"}
	if farm.till(cell):
		var out := {"ok": true, "action": "till", "sfx": "till", "msg": "翻好土垄"}
		EventBus.farm_changed.emit()
		EventBus.farm_action_performed.emit(cell, "till", out)
		return out
	return {"ok": false, "action": "till", "reason": ""}


func plant_seed_on_plot(cell: Vector2i, seed_item_id: String, slot_idx: int = -1) -> Dictionary:
	if seed_item_id.is_empty():
		return {"ok": false, "action": "plant", "reason": ""}
	var info := DataRegistry.get_item(seed_item_id)
	if info.is_empty() or str(info.get("category", "")) != "seed":
		return {"ok": false, "action": "plant", "reason": ""}
	var crop_id := str(info.get("crop_id", ""))
	if crop_id.is_empty():
		return {"ok": false, "action": "plant", "reason": ""}
	var plot := farm.get_plot(cell)
	if str(plot.get("state", FarmModel.STATE_EMPTY)) != FarmModel.STATE_TILLED:
		return {"ok": false, "action": "plant", "reason": ""}
	var removed_ok := false
	if slot_idx >= 0:
		var slot := inventory.get_slot(slot_idx)
		if str(slot.get("item_id", "")) == seed_item_id and int(slot.get("qty", 0)) > 0:
			var rem := inventory.remove_from_slot(slot_idx, 1)
			removed_ok = int(rem.get("qty", 0)) > 0
	if not removed_ok:
		if inventory.count_item(seed_item_id) <= 0:
			return {"ok": false, "action": "plant", "reason": "所需种子不足！"}
		removed_ok = inventory.remove_item(seed_item_id, 1)
	if not removed_ok:
		return {"ok": false, "action": "plant", "reason": "所需种子不足！"}
	if not farm.plant(cell, crop_id):
		inventory.add_item(seed_item_id, 1)
		return {"ok": false, "action": "plant", "reason": ""}
	if is_rainy_today():
		farm.water(cell)
	var sname := str(info.get("name", seed_item_id))
	var out := {"ok": true, "action": "plant", "sfx": "plant", "crop_id": crop_id, "msg": "已播下%s" % sname}
	EventBus.inventory_changed.emit()
	EventBus.farm_changed.emit()
	EventBus.farm_action_performed.emit(cell, "plant", out)
	return out


func water_plot(cell: Vector2i) -> Dictionary:
	var plot := farm.get_plot(cell)
	var st := str(plot.get("state", FarmModel.STATE_EMPTY))
	if (st != FarmModel.STATE_SEEDED and st != FarmModel.STATE_GROWING) or bool(plot.get("watered", false)):
		return {"ok": false, "action": "water", "reason": ""}
	var cost := get_stamina_cost("water")
	if not consume_stamina(cost):
		return {"ok": false, "action": "water", "reason": "体力不足，先吃点东西再来浇水！"}
	if farm.water(cell):
		var out := {"ok": true, "action": "water", "sfx": "water", "msg": "浇足水了，明天继续长"}
		EventBus.farm_changed.emit()
		EventBus.farm_action_performed.emit(cell, "water", out)
		return out
	return {"ok": false, "action": "water", "reason": ""}


func fertilize_plot(cell: Vector2i, slot_idx: int = -1) -> Dictionary:
	var plot := farm.get_plot(cell)
	var st := str(plot.get("state", FarmModel.STATE_EMPTY))
	if (st != FarmModel.STATE_SEEDED and st != FarmModel.STATE_GROWING) or bool(plot.get("fertilized", false)):
		return {"ok": false, "action": "fertilize", "reason": ""}
	var removed_ok := false
	if slot_idx >= 0:
		var slot := inventory.get_slot(slot_idx)
		if str(slot.get("item_id", "")) == "fertilizer" and int(slot.get("qty", 0)) > 0:
			var rem := inventory.remove_from_slot(slot_idx, 1)
			removed_ok = int(rem.get("qty", 0)) > 0
	if not removed_ok:
		if inventory.count_item("fertilizer") <= 0:
			return {"ok": false, "action": "fertilize", "reason": "没有农肥了！"}
		removed_ok = inventory.remove_item("fertilizer", 1)
	if not removed_ok:
		return {"ok": false, "action": "fertilize", "reason": "没有农肥了！"}
	if not farm.fertilize(cell):
		inventory.add_item("fertilizer", 1)
		return {"ok": false, "action": "fertilize", "reason": ""}
	var out := {"ok": true, "action": "fertilize", "sfx": "plant", "msg": "已施农肥，加快成熟且增产！"}
	EventBus.inventory_changed.emit()
	EventBus.farm_changed.emit()
	EventBus.farm_action_performed.emit(cell, "fertilize", out)
	return out


func harvest_plot(cell: Vector2i) -> Dictionary:
	var plot := farm.get_plot(cell)
	if str(plot.get("state", FarmModel.STATE_EMPTY)) != FarmModel.STATE_MATURE:
		return {"ok": false, "action": "harvest", "reason": ""}
	var cost := get_stamina_cost("harvest")
	if not consume_stamina(cost):
		return {"ok": false, "action": "harvest", "reason": "体力不足，先歇一歇再收获！"}
	var pre_crop := str(plot.get("crop_id", ""))
	var harvested := farm.harvest(cell)
	if not harvested.is_empty():
		var iid := str(harvested["item_id"])
		var qty := int(harvested["qty"])
		inventory.add_item(iid, qty)
		var nm := str(DataRegistry.get_item(iid).get("name", iid))
		var out := {"ok": true, "action": "harvest", "sfx": "harvest", "crop_id": pre_crop, "item_id": iid, "item_name": nm, "qty": qty, "msg": "收获 %s ×%d！" % [nm, qty]}
		EventBus.inventory_changed.emit()
		EventBus.farm_changed.emit()
		EventBus.farm_action_performed.emit(cell, "harvest", out)
		return out
	return {"ok": false, "action": "harvest", "reason": ""}


func forage_spot(spot_id: String, item_id: String, min_qty: int = 1, max_qty: int = 2, rng: RandomNumberGenerator = null) -> Dictionary:
	if bool(foraged_spots_today.get(spot_id, false)):
		return {"ok": false, "reason": "这片林子今天已经采光啦，明早再来"}
	var cost := get_stamina_cost("forage")
	if is_rainy_today():
		cost += 4.0
	if not consume_stamina(cost):
		return {"ok": false, "reason": "体力不够上山摸索了，吃碗早点吧！"}
	var qty := rng.randi_range(min_qty, max_qty) if rng != null else randi_range(min_qty, max_qty)
	var added := inventory.add_item(item_id, qty)
	if added <= 0:
		stamina.restore(cost)
		EventBus.stamina_changed.emit(stamina.current, stamina.max_stamina)
		return {"ok": false, "reason": "竹筐装满啦！"}
	foraged_spots_today[spot_id] = true
	EventBus.inventory_changed.emit()
	var nm := str(DataRegistry.get_item(item_id).get("name", item_id))
	return {"ok": true, "item_id": item_id, "qty": added, "name": nm}


func _roll_game_id(rng: RandomNumberGenerator = null) -> String:
	var roll := rng.randi_range(1, 100) if rng != null else randi_range(1, 100)
	if roll <= 45:
		return "turtledove"
	if roll <= 80:
		return "wild_hare"
	return "pheasant"


func _fill_traps_overnight() -> void:
	for i in range(mountain_traps.size()):
		var t: Dictionary = mountain_traps[i]
		if str(t.get("caught_item", "")).is_empty():
			t["caught_item"] = _roll_game_id()
			mountain_traps[i] = t


func get_brick_yard_config() -> Dictionary:
	var raw: Variant = DataRegistry.get_world_config().get("brick_yard", {})
	return raw as Dictionary if raw is Dictionary else {}


func can_do_brick_shift() -> Dictionary:
	var cfg := get_brick_yard_config()
	var max_shifts := int(cfg.get("max_shifts_per_day", 4))
	var close_min := float(cfg.get("close_minute", 1080))
	if clock.minute_of_day >= close_min:
		return {"ok": false, "reason": "工地已经过了 18:00 收工点了，明早再来搬砖吧！", "shifts": brick_shifts_today, "max_shifts": max_shifts}
	if brick_shifts_today >= max_shifts:
		return {"ok": false, "reason": "今天 4 班活已经干满啦，注意歇息，明天再来！", "shifts": brick_shifts_today, "max_shifts": max_shifts}
	var cost := get_stamina_cost("brick_shift")
	if not stamina.can_afford(cost):
		return {"ok": false, "reason": "体力不够搬这一班砖（需 %d 体力），吃个包子再上！ " % int(round(cost)), "shifts": brick_shifts_today, "max_shifts": max_shifts}
	return {"ok": true, "shifts": brick_shifts_today, "max_shifts": max_shifts, "cost": cost}


func complete_brick_shift(score_ratio: float, perfect_count: int = 0) -> Dictionary:
	var check := can_do_brick_shift()
	if not bool(check.get("ok", false)):
		return check
	var cfg := get_brick_yard_config()
	var cost := get_stamina_cost("brick_shift")
	consume_stamina(cost)
	var ratio := clampf(score_ratio, 0.0, 1.0)
	var base_pay := int(cfg.get("base_pay", 12))
	var max_pay := int(cfg.get("max_pay", 26))
	var pay := clampi(int(round(lerpf(float(base_pay), float(max_pay), ratio))) + (1 if perfect_count >= 4 else 0), base_pay, max_pay + 2)
	var shift_mins := float(cfg.get("shift_minutes", 45))
	clock.minute_of_day = minf(1310.0, clock.minute_of_day + shift_mins)
	EventBus.clock_changed.emit(clock.get_time_string(), clock.get_phase_label())
	brick_shifts_today += 1
	add_cash(pay)
	economy.record_brick_pay(pay)
	return {
		"ok": true,
		"pay": pay,
		"shifts_today": brick_shifts_today,
		"max_shifts": int(cfg.get("max_shifts_per_day", 4)),
		"score_ratio": ratio,
		"perfect_count": perfect_count,
	}


func shoot_slingshot() -> Dictionary:
	if inventory.count_item("slingshot") <= 0:
		return {"ok": false, "reason": "需要先在供销社买一把木弹弓"}
	var cost := get_stamina_cost("hunt_shot")
	if not consume_stamina(cost):
		return {"ok": false, "reason": "体力不足，拉不开弹弓啦！"}
	return {"ok": true}


func record_hunt_catch(item_id: String) -> Dictionary:
	var added := inventory.add_item(item_id, 1)
	if added <= 0:
		return {"ok": false, "reason": "竹筐装满啦！"}
	economy.record_hunt_catch(added)
	EventBus.inventory_changed.emit()
	var nm := str(DataRegistry.get_item(item_id).get("name", item_id))
	return {"ok": true, "item_id": item_id, "qty": added, "name": nm}


func place_snare_trap(world_pos: Vector2) -> Dictionary:
	if inventory.count_item("snare_trap") <= 0:
		return {"ok": false, "reason": "包里没有竹捕兽夹"}
	if mountain_traps.size() >= 4:
		return {"ok": false, "reason": "后山最多同时布设 4 只捕兽夹"}
	var cost := get_stamina_cost("set_trap")
	if not consume_stamina(cost):
		return {"ok": false, "reason": "体力不够，先吃点东西再下夹吧！"}
	inventory.remove_item("snare_trap", 1)
	_trap_seq += 1
	var tid := "trap_%d_%d" % [clock.day, _trap_seq]
	var entry := {
		"id": tid,
		"pos_x": world_pos.x,
		"pos_y": world_pos.y,
		"placed_day": clock.day,
		"placed_minute": clock.minute_of_day,
		"caught_item": "",
	}
	mountain_traps.append(entry)
	EventBus.inventory_changed.emit()
	return {"ok": true, "trap": entry}


func trigger_trap_with_item(trap_id: String, item_id: String) -> bool:
	for i in range(mountain_traps.size()):
		var t: Dictionary = mountain_traps[i]
		if str(t.get("id", "")) == trap_id and str(t.get("caught_item", "")).is_empty():
			t["caught_item"] = item_id
			mountain_traps[i] = t
			return true
	return false


func try_trigger_traps_by_time(rng: RandomNumberGenerator = null) -> Array[String]:
	var triggered: Array[String] = []
	for i in range(mountain_traps.size()):
		var t: Dictionary = mountain_traps[i]
		if not str(t.get("caught_item", "")).is_empty():
			continue
		var placed_day := int(t.get("placed_day", clock.day))
		var placed_min := float(t.get("placed_minute", clock.minute_of_day))
		var elapsed := (clock.day - placed_day) * 1440.0 + (clock.minute_of_day - placed_min)
		if elapsed >= 60.0:
			var roll := rng.randf() if rng != null else randf()
			if roll <= 0.45:
				t["caught_item"] = _roll_game_id(rng)
				mountain_traps[i] = t
				triggered.append(str(t["id"]))
			else:
				t["placed_minute"] = clock.minute_of_day
				mountain_traps[i] = t
	return triggered


func collect_snare_trap(trap_id: String) -> Dictionary:
	for i in range(mountain_traps.size()):
		var t: Dictionary = mountain_traps[i]
		if str(t.get("id", "")) != trap_id:
			continue
		var caught := str(t.get("caught_item", ""))
		if not caught.is_empty():
			var added := inventory.add_item(caught, 1)
			if added <= 0:
				return {"ok": false, "reason": "竹筐装满啦，腾出空位再来收夹！"}
			economy.record_hunt_catch(added)
			mountain_traps.remove_at(i)
			EventBus.inventory_changed.emit()
			var c_name := str(DataRegistry.get_item(caught).get("name", caught))
			return {"ok": true, "caught_item": caught, "name": c_name, "trap_returned": false}
		var ret := inventory.add_item("snare_trap", 1)
		if ret <= 0:
			return {"ok": false, "reason": "竹筐装满啦，腾出空位再收夹！"}
		mountain_traps.remove_at(i)
		EventBus.inventory_changed.emit()
		return {"ok": true, "caught_item": "", "name": "竹捕兽夹", "trap_returned": true}
	return {"ok": false, "reason": "未找到捕兽夹"}


func start_fishing_cast() -> Dictionary:
	if inventory.count_item("fishing_rod") <= 0:
		return {"ok": false, "reason": "需要先在供销社买一根竹制鱼竿"}
	var cost := get_stamina_cost("fish_cast")
	if not consume_stamina(cost):
		return {"ok": false, "reason": "体力不够甩竿啦，先歇歇或吃点果子吧！"}
	var used_bait := false
	if inventory.count_item("earthworm_bait") > 0:
		inventory.remove_item("earthworm_bait", 1)
		used_bait = true
		EventBus.inventory_changed.emit()
	return {"ok": true, "used_bait": used_bait}


func roll_fish_catch(water_zone: String, used_bait: bool, rng: RandomNumberGenerator = null) -> String:
	var table: Array[Dictionary] = []
	if water_zone == "brook":
		table = [
			{"id": "river_shrimp", "w": 22 if not used_bait else 10},
			{"id": "crucian_carp", "w": 30 if not used_bait else 20},
			{"id": "brook_perch", "w": 36 if not used_bait else 48},
			{"id": "hairy_crab", "w": 12 if not used_bait else 22},
		]
	else:
		table = [
			{"id": "river_shrimp", "w": 30 if not used_bait else 12},
			{"id": "crucian_carp", "w": 38 if not used_bait else 32},
			{"id": "grass_carp", "w": 22 if not used_bait else 36},
			{"id": "hairy_crab", "w": 10 if not used_bait else 20},
		]
	var total := 0
	for row in table:
		total += int(row["w"])
	var roll := rng.randi_range(1, total) if rng != null else randi_range(1, total)
	var acc := 0
	for row in table:
		acc += int(row["w"])
		if roll <= acc:
			return str(row["id"])
	return "crucian_carp"


func complete_fish_catch(item_id: String) -> Dictionary:
	var added := inventory.add_item(item_id, 1)
	if added <= 0:
		return {"ok": false, "reason": "竹筐装满啦，鱼获先放回水里了……"}
	economy.record_fish_catch(added)
	EventBus.inventory_changed.emit()
	var nm := str(DataRegistry.get_item(item_id).get("name", item_id))
	return {"ok": true, "item_id": item_id, "qty": added, "name": nm}


func get_direct_buyback_price(item_id: String, buyer_key: String = "noodle_shop") -> int:
	var info := DataRegistry.get_item(item_id)
	var base := int(info.get("base_sell_price", 10))
	var mult := 0.85 if buyer_key == "noodle_shop" else 0.75
	return maxi(1, int(round(float(base) * mult)))


func sell_catch_direct(item_id: String, qty: int, buyer_key: String = "noodle_shop") -> Dictionary:
	if qty <= 0:
		return {"ok": false, "reason": "数量无效"}
	var info := DataRegistry.get_item(item_id)
	var cat := str(info.get("category", ""))
	if cat != "game" and cat != "fish":
		return {"ok": false, "reason": "只收购鲜活野味与河鲜"}
	var owned := inventory.count_item(item_id)
	var actual := mini(qty, owned)
	if actual <= 0:
		return {"ok": false, "reason": "包里没有该物品"}
	var unit_p := get_direct_buyback_price(item_id, buyer_key)
	var total := unit_p * actual
	inventory.remove_item(item_id, actual)
	add_cash(total)
	economy.record_buyback_sale(item_id, actual, total)
	EventBus.inventory_changed.emit()
	var nm := str(info.get("name", item_id))
	return {"ok": true, "item_id": item_id, "name": nm, "qty": actual, "unit_price": unit_p, "total": total}


func give_daughter_gift(item_id: String) -> Dictionary:
	if inventory.count_item(item_id) <= 0:
		return {"ok": false}
	var gifts: Array = family_flags.get("daughter_gifts", []) as Array
	if gifts.has(item_id):
		return {"ok": false, "reason": "女儿已经收过这件礼物啦"}
	inventory.remove_item(item_id, 1)
	gifts.append(item_id)
	family_flags["daughter_gifts"] = gifts
	EventBus.inventory_changed.emit()
	return {"ok": true, "item_id": item_id}


func repay_favor_debt() -> Dictionary:
	if bill.favor_debt <= 0:
		return {"ok": false, "reason": "目前没有人情欠款"}
	if cash <= 0:
		return {"ok": false, "reason": "手头还没有现钱"}
	var paid := bill.repay_debt(mini(cash, bill.favor_debt))
	if paid <= 0:
		return {"ok": false}
	spend_cash(paid)
	EventBus.bill_updated.emit(bill.to_dict())
	return {"ok": true, "paid": paid, "remaining": bill.favor_debt}


func get_save_path(custom_path: String = "") -> String:
	if not custom_path.is_empty():
		return custom_path
	return str(DataRegistry.get_world_config().get("save_path", "user://shuangqiao_save.json"))


func has_save(custom_path: String = "") -> bool:
	return FileAccess.file_exists(get_save_path(custom_path))


func save_game(custom_path: String = "") -> bool:
	var payload := {
		"version": 2,
		"cash": cash,
		"current_map_id": current_map_id,
		"current_spawn_id": current_spawn_id,
		"foraged_spots_today": foraged_spots_today.duplicate(),
		"brick_shifts_today": brick_shifts_today,
		"mountain_traps": mountain_traps.duplicate(true),
		"owned_upgrades": owned_upgrades.duplicate(),
		"family_flags": family_flags.duplicate(true),
		"inventory": inventory.to_dict(),
		"farm": farm.to_dict(),
		"stall": stall.to_dict(),
		"clock": clock.to_dict(),
		"economy": economy.to_dict(),
		"stamina": stamina.to_dict(),
		"bill": bill.to_dict(),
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
	current_map_id = str(data.get("current_map_id", "town_market"))
	current_spawn_id = str(data.get("current_spawn_id", "default"))
	is_begging = false
	foraged_spots_today = (data.get("foraged_spots_today", {}) as Dictionary).duplicate()
	brick_shifts_today = int(data.get("brick_shifts_today", 0))
	mountain_traps.clear()
	var raw_traps: Variant = data.get("mountain_traps", [])
	if raw_traps is Array:
		for rt in raw_traps:
			if rt is Dictionary:
				mountain_traps.append((rt as Dictionary).duplicate(true))
	_trap_seq = mountain_traps.size()
	owned_upgrades = (data.get("owned_upgrades", {}) as Dictionary).duplicate()
	if data.get("family_flags") is Dictionary:
		family_flags = (data["family_flags"] as Dictionary).duplicate(true)
		if family_flags.has("sister_gifts") and not family_flags.has("daughter_gifts"):
			family_flags["daughter_gifts"] = (family_flags["sister_gifts"] as Array).duplicate()
		family_flags.erase("sister_gifts")
	intro_pending = false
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
	if data.get("stamina") is Dictionary:
		stamina.from_dict(data["stamina"] as Dictionary)
	if data.get("bill") is Dictionary:
		bill.from_dict(data["bill"] as Dictionary)
	if bool(owned_upgrades.get("backpack_lv2", false)):
		inventory.set_capacity(24)
	if bool(owned_upgrades.get("stall_lv2", false)):
		stall.set_grid_size(8, 4)
	_last_emitted_stamina_int = int(round(stamina.current))
	emit_all_signals()
	return true
