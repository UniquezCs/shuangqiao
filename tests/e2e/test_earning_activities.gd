extends "res://tests/e2e/overhaul_e2e_base.gd"
## Comprehensive E2E tests for the 3 new earning activities:
## 1) Textile Factory Brick Yard (map, Foreman Zhao, 6-beat rhythm QTE, 4 shifts/day, 18:00 close)
## 2) Mountain Hunting (live WildAnimal2D startle/flee, slingshot projectiles, bamboo snare traps & overnight)
## 3) Canal & Brook Fishing (real-world cast + tension bar minigame + bait boost)
## Plus B1 sprite/WAV audits, Coop gear shop + duplicate guard, Noodle Shop 85% / Coop 75% buyback,
## blanket stall sale of catches, DailySummary breakdown, WorldMapModal brick_yard view, and Save/Load v2.

const BrickYardController := preload("res://src/maps/brick_yard_controller.gd")
const MountainController := preload("res://src/maps/mountain_controller.gd")
const TownMarketController := preload("res://src/town_2d/town_market_controller.gd")
const BrickQteModal := preload("res://src/ui/brick_qte_modal.gd")
const FishingMinigameModal := preload("res://src/ui/fishing_minigame_modal.gd")
const PixelProfileLib := preload("res://src/core/pixel_profile.gd")

const ALL_23_SPRITES: Array[String] = [
	"res://assets/sprites_2d/items/slingshot.png",
	"res://assets/sprites_2d/items/snare_trap.png",
	"res://assets/sprites_2d/items/fishing_rod.png",
	"res://assets/sprites_2d/items/earthworm_bait.png",
	"res://assets/sprites_2d/items/wild_hare.png",
	"res://assets/sprites_2d/items/pheasant.png",
	"res://assets/sprites_2d/items/turtledove.png",
	"res://assets/sprites_2d/items/river_shrimp.png",
	"res://assets/sprites_2d/items/crucian_carp.png",
	"res://assets/sprites_2d/items/brook_perch.png",
	"res://assets/sprites_2d/items/grass_carp.png",
	"res://assets/sprites_2d/items/hairy_crab.png",
	"res://assets/sprites_2d/mountain/hunt_hare.png",
	"res://assets/sprites_2d/mountain/hunt_pheasant.png",
	"res://assets/sprites_2d/mountain/hunt_turtledove.png",
	"res://assets/sprites_2d/mountain/mtn_trap_armed.png",
	"res://assets/sprites_2d/mountain/mtn_trap_caught.png",
	"res://assets/sprites_2d/brick_yard/yard_brick_stack.png",
	"res://assets/sprites_2d/brick_yard/yard_mortar_pit.png",
	"res://assets/sprites_2d/brick_yard/yard_scaffold_wall.png",
	"res://assets/sprites_2d/brick_yard/yard_brick_pallet.png",
	"res://assets/sprites_2d/npcs/foreman_sheet.png",
	"res://assets/sprites_2d/portraits/portrait_foreman.png",
]

const NEW_8_SFX: Array[String] = [
	"slingshot", "hunt_hit", "trap_snap", "cast_line",
	"splash", "fish_catch", "brick_hit", "brick_pay",
]


func _ready() -> void:
	init_suite("test_earning_activities")
	await _run_ea01_assets_and_audio()
	await _run_ea02_shop_gear_and_buyback()
	await _run_ea03_brick_yard_and_qte()
	await _run_ea04_mountain_hunting_and_traps()
	await _run_ea05_canal_brook_fishing_and_stall()
	await _run_ea06_summary_worldmap_and_saveload()
	await _run_ea07_pixel_spec_gate()
	await _run_ea08_palette_master_64_gate()
	await _run_ea09_character_outline_gate()
	await _run_ea10_walkable_ground_tile_gate()
	finish_overhaul_suite()


# ==============================================================================
# EA-01: All 23 B1 Sprites + Foreman SpriteFrames + 9 WAVs
# ==============================================================================
func _run_ea01_assets_and_audio() -> void:
	begin_case("EA-01", "All 23 B1 earning sprites (<=32 colors, 0 semi_alpha, 0 outer_pale) and 9 WAVs pass audit")
	for spath in ALL_23_SPRITES:
		check_pixel_art_png(spath, true, 32)
		var tex := safe_load_texture(spath)
		expect_true(tex != null, "Texture loads via ResourceLoader: %s" % spath)

	var sf := safe_load_sprite_frames("res://assets/sprites_2d/npcs/foreman_sprite_frames.tres")
	expect_true(sf != null, "Foreman SpriteFrames loads")
	if sf != null:
		for anim_name in ["idle_down", "walk_down", "walk_up", "walk_right"]:
			expect_true(sf.has_animation(anim_name), "Foreman has animation: %s" % anim_name)

	expect_true(is_valid_wav_file("res://assets/audio/bgm/bgm_brick_yard.wav"), "bgm_brick_yard.wav valid WAV")
	expect_true(AudioManager.BGM_PATHS.has("brick_yard"), "AudioManager.BGM_PATHS has brick_yard")
	for skey in NEW_8_SFX:
		var spath := "res://assets/audio/sfx/sfx_%s.wav" % skey
		expect_true(is_valid_wav_file(spath), "%s valid WAV" % spath)
		expect_true(AudioManager.SFX_PATHS.has(skey), "AudioManager.SFX_PATHS has %s" % skey)
	await get_tree().process_frame
	end_case()


# ==============================================================================
# EA-02: Starting 8 Slots + Supply Coop Gear + Duplicate Guard + Buyback Rates
# ==============================================================================
func _run_ea02_shop_gear_and_buyback() -> void:
	begin_case("EA-02", "Starting 8 items unchanged; Coop gear purchase & duplicate guard; Noodle 85% vs Coop 75% buyback")
	var ctx := await boot_story_main(true)
	var ui := ctx["ui"] as Node
	var main_node := ctx["main"] as Node

	# Verify starter inventory still matches the original 8 items
	for starter_id in ["hoe", "watering_can", "sickle", "apple_seed", "cabbage_seed", "apple", "pear", "cabbage"]:
		expect_true(GameSession.inventory.count_item(starter_id) > 0, "Starter inventory retains %s" % starter_id)
	expect_eq(GameSession.inventory.count_item("slingshot"), 0, "Player does not start with slingshot")
	expect_eq(GameSession.inventory.count_item("fishing_rod"), 0, "Player does not start with fishing_rod")

	# Give ample cash & enter town to open Coop shop modal
	GameSession.add_cash(120)
	var cash_before := GameSession.cash
	await switch_map(main_node, "town_market", "from_home")

	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	var shop_modal: ShopModal = get_shop_modal(ui)
	expect_true(shop_modal != null and shop_modal.visible, "ShopModal opens for coop")

	var buy_res: Dictionary = GameSession.buy_shop_item("slingshot", 1)
	expect_true(bool(buy_res.get("ok", false)), "Coop sells slingshot")
	expect_eq(GameSession.inventory.count_item("slingshot"), 1, "Slingshot count is 1")

	var dup_res: Dictionary = GameSession.buy_shop_item("slingshot", 1)
	expect_false(bool(dup_res.get("ok", false)), "Buying duplicate slingshot (max_stack=1) is blocked")
	expect_eq(GameSession.inventory.count_item("slingshot"), 1, "Slingshot remains 1 after duplicate block")

	expect_true(bool(GameSession.buy_shop_item("snare_trap", 2).get("ok", false)), "Coop sells snare_trap x2")
	expect_true(bool(GameSession.buy_shop_item("fishing_rod", 1).get("ok", false)), "Coop sells fishing_rod")
	expect_false(bool(GameSession.buy_shop_item("fishing_rod", 1).get("ok", false)), "Duplicate fishing_rod blocked")
	expect_true(bool(GameSession.buy_shop_item("earthworm_bait", 3).get("ok", false)), "Coop sells earthworm_bait x3")
	expect_true(GameSession.cash < cash_before, "Cash deducted on gear purchase")

	# Test direct buyback rates: Noodle Shop 85% vs Coop 75%
	GameSession.inventory.add_item("wild_hare", 1)
	GameSession.inventory.add_item("crucian_carp", 1)
	var hare_noodle_price := GameSession.get_direct_buyback_price("wild_hare", "noodle_shop")
	var carp_coop_price := GameSession.get_direct_buyback_price("crucian_carp", "coop")
	expect_eq(hare_noodle_price, int(round(22.0 * 0.85)), "Noodle shop buys wild_hare at 85%")
	expect_eq(carp_coop_price, int(round(14.0 * 0.75)), "Coop buys crucian_carp at 75%")
	expect_true(hare_noodle_price > GameSession.get_direct_buyback_price("wild_hare", "coop"), "Noodle shop pays more than Coop")

	EventBus.modal_requested.emit("shop:noodle_shop")
	await get_tree().process_frame
	expect_true(shop_modal.visible, "ShopModal opens for noodle_shop direct buyback")
	var noodle_texts := collect_all_label_texts(shop_modal)
	expect_true(string_array_contains_any(noodle_texts, "山珍河鲜"), "Noodle Shop shows catch buyback section")

	var c0 := GameSession.cash
	var sell_n := GameSession.sell_catch_direct("wild_hare", 1, "noodle_shop")
	expect_true(bool(sell_n.get("ok", false)), "Direct sale to noodle_shop succeeds")
	expect_eq(GameSession.cash, c0 + hare_noodle_price, "Noodle shop credits 85% price")
	expect_eq(GameSession.economy.daily_buyback_income, hare_noodle_price, "daily_buyback_income updated")

	var sell_c := GameSession.sell_catch_direct("crucian_carp", 1, "coop")
	expect_true(bool(sell_c.get("ok", false)), "Direct sale to coop succeeds")
	expect_eq(GameSession.cash, c0 + hare_noodle_price + carp_coop_price, "Coop credits 75% price")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# EA-03: System 1 — Brick Yard Scene + Foreman + 6-Beat QTE + Caps + Close Time
# ==============================================================================
func _run_ea03_brick_yard_and_qte() -> void:
	begin_case("EA-03", "Brick Yard map, Foreman, 6-beat BrickQteModal payout, 4-shift cap, and 18:00 close")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node

	# Enter town market and trigger factory gate entry into brick_yard
	var town := await switch_map(main_node, "town_market", "from_home") as TownMarketController
	expect_true(town != null, "TownMarketController active")
	var fb := TownLayoutData.get_building("b_factory_gate")
	expect_eq(str(fb.get("interact_id", "")), "factory", "b_factory_gate interact_id is factory")
	var f_door: Vector2 = fb.get("door_pos", Vector2.ZERO)
	await snap_player_to(town.player, f_door + Vector2(0.0, 12.0))
	await send_key(KEY_E, 1)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame

	var yard := main_node.call("get_active_map") as BrickYardController
	expect_true(yard != null, "Pressing [E] at b_factory_gate enters BrickYardController")
	expect_eq(GameSession.current_map_id, "brick_yard", "GameSession.current_map_id is brick_yard")
	expect_true(yard.get_node_or_null("YSortWorld/ForemanNPC") != null, "ForemanNPC exists in brick_yard")

	# Start shift via Foreman/stack
	GameSession.clock.minute_of_day = 540.0
	var cash0 := GameSession.cash
	var stam0 := GameSession.stamina.current
	var min0 := GameSession.clock.minute_of_day

	var start_res := yard.try_start_brick_shift()
	expect_true(bool(start_res.get("ok", false)), "Brick shift #1 starts cleanly")
	await get_tree().process_frame
	var qte := ui.call("get_brick_qte_modal") as BrickQteModal
	expect_true(qte != null and qte.visible, "BrickQteModal opens on brick_qte_requested")

	# Trigger 6 perfect hits
	for b in range(6):
		var hit := qte.trigger_hit_at_ratio(0.50)
		expect_true(bool(hit.get("ok", false)), "Beat %d hit succeeds" % (b + 1))

	await get_tree().process_frame
	expect_eq(GameSession.brick_shifts_today, 1, "brick_shifts_today incremented to 1")
	expect_true(GameSession.cash >= cash0 + 12 and GameSession.cash <= cash0 + 28, "Brick shift payout within [12, 28]")
	expect_true(is_equal_approx(GameSession.stamina.current, stam0 - 18.0), "Brick shift consumes 18 stamina")
	expect_true(is_equal_approx(GameSession.clock.minute_of_day, min0 + 45.0), "Brick shift advances clock 45 minutes")
	expect_true(GameSession.economy.daily_brick_income >= 12, "economy.daily_brick_income recorded")

	# Close modal with Escape
	await send_key(KEY_ESCAPE, 1)
	await get_tree().process_frame
	expect_false(qte.visible, "BrickQteModal closes on Escape")

	# Verify 4-shift daily limit
	GameSession.stamina.restore(100.0)
	GameSession.brick_shifts_today = 4
	var cap_chk := GameSession.can_do_brick_shift()
	expect_false(bool(cap_chk.get("ok", false)), "5th brick shift blocked by 4-shift/day cap")

	# Verify 18:00 (1080 min) closing curfew at brick yard
	GameSession.brick_shifts_today = 1
	GameSession.clock.minute_of_day = 1085.0
	var late_chk := GameSession.can_do_brick_shift()
	expect_false(bool(late_chk.get("ok", false)), "Brick shift blocked after 18:00 closing time")

	# Return to town via portal spawn "from_brick_yard"
	var ret_town := await switch_map(main_node, "town_market", "from_brick_yard") as TownMarketController
	expect_true(ret_town != null and ret_town.player != null, "Returned to town_market from brick_yard")
	expect_true(ret_town.player.global_position.distance_to(f_door) < 70.0, "Spawned cleanly in front of b_factory_gate")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# EA-04: System 2 — Mountain Hunting (WildAnimal2D, Slingshot, Snare Traps)
# ==============================================================================
func _run_ea04_mountain_hunting_and_traps() -> void:
	begin_case("EA-04", "Mountain live WildAnimal2D fleeing, slingshot hit catch, trap trigger & overnight catch")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node

	GameSession.add_cash(120)
	GameSession.buy_shop_item("slingshot", 1)
	GameSession.buy_shop_item("snare_trap", 2)

	var mtn := await switch_map(main_node, "mountain", "from_yard") as MountainController
	expect_true(mtn != null, "MountainController active")
	var animals := mtn.get_active_animals()
	expect_eq(animals.size(), 6, "Mountain spawns 6 live WildAnimal2D creatures")

	# Snap near target animal -> verify startle/flee AI, then shoot it directly
	var prey := animals[0]
	var prey_species := prey.species
	var prey_pos := prey.global_position
	await snap_player_to(mtn.player, prey_pos + Vector2(105.0, 0.0))
	for _f in range(4):
		await get_tree().physics_frame
	expect_eq(prey.state, 2, "WildAnimal2D enters State.FLEEING (2) when player approaches within detect_r")

	var stam_before := GameSession.stamina.current
	var shot_res := mtn.try_shoot_slingshot_at(prey.global_position + Vector2(0.0, -14.0))
	expect_true(bool(shot_res.get("ok", false)), "Slingshot shot fires cleanly")
	expect_true(is_equal_approx(GameSession.stamina.current, stam_before - 4.0), "Slingshot costs 4 stamina")

	# Step frames until projectile impacts fleeing prey
	for _i in range(25):
		await get_tree().process_frame
		if GameSession.economy.daily_hunt_count >= 1:
			break
	expect_eq(GameSession.economy.daily_hunt_count, 1, "Slingshot hit increments daily_hunt_count")
	expect_eq(GameSession.inventory.count_item(prey_species), 1, "Caught prey item added to inventory: %s" % prey_species)

	# Place trap #1 and trigger by time (>=60 min), then collect with [E]
	var place1 := mtn.try_place_snare_trap_near_player(mtn.player.global_position + Vector2(28.0, 0.0))
	expect_true(bool(place1.get("ok", false)), "Snare trap #1 placed")
	expect_eq(GameSession.mountain_traps.size(), 1, "1 trap tracked in GameSession.mountain_traps")

	var t1: Dictionary = GameSession.mountain_traps[0]
	var tid1 := str(t1["id"])
	expect_true(GameSession.trigger_trap_with_item(tid1, "turtledove"), "Trap #1 triggers with catch")
	var col_res := GameSession.collect_snare_trap(tid1)
	expect_true(bool(col_res.get("ok", false)), "Collect caught trap #1 succeeds")
	expect_eq(GameSession.inventory.count_item("turtledove"), 1, "Trap catch turtledove added to inventory")
	expect_eq(GameSession.mountain_traps.size(), 0, "Collected caught trap removed")

	# Place trap #2 and test overnight sleep auto-catch
	var place2 := mtn.try_place_snare_trap_near_player(mtn.player.global_position + Vector2(-28.0, 0.0))
	expect_true(bool(place2.get("ok", false)), "Snare trap #2 placed for overnight test")
	GameSession.sleep_and_advance_day(false)
	expect_eq(GameSession.mountain_traps.size(), 1, "Trap #2 persists overnight")
	expect_false(str((GameSession.mountain_traps[0] as Dictionary).get("caught_item", "")).is_empty(), "Armed trap catches game overnight")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# EA-05: System 3 — Canal & Brook Fishing + Bait Boost + Blanket Stall Sale
# ==============================================================================
func _run_ea05_canal_brook_fishing_and_stall() -> void:
	begin_case("EA-05", "Canal & brook casting, FishingMinigameModal catch, bait consumption, and blanket stall listing")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node

	GameSession.add_cash(120)
	GameSession.buy_shop_item("fishing_rod", 1)
	GameSession.buy_shop_item("earthworm_bait", 2)

	# 1. Canal Fishing in town_market
	var town := await switch_map(main_node, "town_market", "from_home") as TownMarketController
	await snap_player_to(town.player, Vector2(2100.0, TownLayoutData.CANAL_WALL_Y - 18.0))
	var stam0 := GameSession.stamina.current
	var cast_c := town.try_cast_canal_fishing()
	expect_true(bool(cast_c.get("ok", false)), "Canal cast starts on canal bank")
	expect_true(bool(cast_c.get("used_bait", false)), "Earthworm bait auto-consumed on cast")
	expect_eq(GameSession.inventory.count_item("earthworm_bait"), 1, "Bait decremented from 2 to 1")
	expect_true(is_equal_approx(GameSession.stamina.current, stam0 - 6.0), "Fishing cast costs 6 stamina")

	# Advance time until FishingMinigameModal opens (~0.42s)
	var fish_modal := ui.call("get_fishing_modal") as FishingMinigameModal
	var wait_until := Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < wait_until:
		await get_tree().process_frame
		if fish_modal != null and fish_modal.visible:
			break
	expect_true(fish_modal != null and fish_modal.visible, "FishingMinigameModal opens after bobber splash")

	# Step tension bar and complete win
	fish_modal.step_minigame(0.05, true)
	var win_c := fish_modal.force_complete_for_test(true)
	expect_true(bool(win_c.get("ok", false)), "Canal fishing minigame win adds fish")
	var fish_id := str(win_c.get("fish_id", ""))
	expect_true(GameSession.inventory.count_item(fish_id) >= 1, "Caught fish %s added to inventory" % fish_id)
	expect_eq(GameSession.economy.daily_fish_count, 1, "daily_fish_count is 1")
	await send_key(KEY_ESCAPE, 1)
	await get_tree().process_frame

	# 2. Brook Fishing in mountain
	var mtn := await switch_map(main_node, "mountain", "from_yard") as MountainController
	await snap_player_to(mtn.player, Vector2(1310.0, 1125.0))
	var cast_b := mtn.try_cast_brook_fishing()
	expect_true(bool(cast_b.get("ok", false)), "Brook cast starts beside mountain stream")
	wait_until = Time.get_ticks_msec() + 1200
	while Time.get_ticks_msec() < wait_until:
		await get_tree().process_frame
		if fish_modal != null and fish_modal.visible:
			break
	expect_true(fish_modal.visible, "FishingMinigameModal opens for mountain brook")
	var win_b := fish_modal.force_complete_for_test(true)
	expect_true(bool(win_b.get("ok", false)), "Brook fishing minigame win adds catch")
	expect_eq(GameSession.economy.daily_fish_count, 2, "daily_fish_count is 2")
	await send_key(KEY_ESCAPE, 1)
	await get_tree().process_frame

	# 3. Verify game & fish categories are sellable on blanket stall
	GameSession.inventory.add_item("wild_hare", 1)
	expect_true(GameSession.is_item_sellable_on_stall("wild_hare"), "wild_hare (game) sellable on blanket stall")
	expect_true(GameSession.is_item_sellable_on_stall(fish_id), "%s (fish) sellable on blanket stall" % fish_id)
	var hare_slot := find_inventory_slot("wild_hare")
	expect_true(hare_slot >= 0, "wild_hare slot found in inventory")
	var p_res: Dictionary = GameSession.auto_place_inventory_item_on_stall(hare_slot, false)
	expect_true(bool(p_res.get("ok", false)), "Can place wild_hare directly onto blanket stall grid")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# EA-06: DailySummary Breakdown, WorldMapModal in BrickYard, Save/Load v2
# ==============================================================================
func _run_ea06_summary_worldmap_and_saveload() -> void:
	begin_case("EA-06", "DailySummary ledger breakdown, WorldMapModal brick_yard pin, Save/Load v2 round-trip")
	var ctx := await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var ui := ctx["ui"] as Node

	GameSession.add_cash(150)
	GameSession.buy_shop_item("slingshot", 1)
	GameSession.buy_shop_item("fishing_rod", 1)
	GameSession.buy_shop_item("snare_trap", 1)
	GameSession.inventory.add_item("pheasant", 1)
	GameSession.inventory.add_item("hairy_crab", 1)

	# Record activity metrics
	GameSession.complete_brick_shift(0.95, 5)
	GameSession.record_hunt_catch("turtledove")
	GameSession.complete_fish_catch("brook_perch")
	GameSession.sell_catch_direct("pheasant", 1, "noodle_shop")
	GameSession.place_snare_trap(Vector2(620.0, 760.0))

	# Verify WorldMapModal in brick_yard
	await switch_map(main_node, "brick_yard", "from_town")
	EventBus.modal_requested.emit("world_map")
	await get_tree().process_frame
	var wm: WorldMapModal = ui.call("get_world_map_modal") as WorldMapModal
	expect_true(wm != null and wm.visible, "WorldMapModal opens while in brick_yard")
	var wm_texts := collect_all_label_texts(wm)
	expect_true(string_array_contains_any(wm_texts, "纺织厂扩建工地"), "WorldMapModal header displays 纺织厂扩建工地")
	EventBus.modal_requested.emit("")
	await get_tree().process_frame

	# Save -> Reset -> Load round-trip
	var pre_cash := GameSession.cash
	var pre_shifts := GameSession.brick_shifts_today
	var pre_brick_inc := GameSession.economy.daily_brick_income
	var pre_buyback_inc := GameSession.economy.daily_buyback_income
	var pre_hunt := GameSession.economy.daily_hunt_count
	var pre_fish := GameSession.economy.daily_fish_count
	var pre_traps := GameSession.mountain_traps.size()

	var save_path := "user://test_ea_save.json"
	expect_true(GameSession.save_game(save_path), "Save v2 succeeds")
	GameSession.new_game(false)
	expect_eq(GameSession.brick_shifts_today, 0, "new_game resets brick_shifts_today")
	expect_true(GameSession.load_game(save_path), "Load v2 succeeds")
	expect_eq(GameSession.cash, pre_cash, "Cash preserved across Save/Load")
	expect_eq(GameSession.brick_shifts_today, pre_shifts, "brick_shifts_today preserved")
	expect_eq(GameSession.economy.daily_brick_income, pre_brick_inc, "daily_brick_income preserved")
	expect_eq(GameSession.economy.daily_buyback_income, pre_buyback_inc, "daily_buyback_income preserved")
	expect_eq(GameSession.economy.daily_hunt_count, pre_hunt, "daily_hunt_count preserved")
	expect_eq(GameSession.economy.daily_fish_count, pre_fish, "daily_fish_count preserved")
	expect_eq(GameSession.mountain_traps.size(), pre_traps, "mountain_traps preserved")
	expect_eq(GameSession.inventory.count_item("slingshot"), 1, "slingshot preserved")
	expect_eq(GameSession.inventory.count_item("hairy_crab"), 1, "hairy_crab catch preserved")

	# Verify DailySummary includes earning breakdown
	var summary := GameSession.sleep_and_advance_day(false)
	expect_eq(int(summary.get("brick_shifts", 0)), pre_shifts, "DailySummary includes brick_shifts")
	expect_eq(int(summary.get("brick_income", 0)), pre_brick_inc, "DailySummary includes brick_income")
	expect_eq(int(summary.get("buyback_income", 0)), pre_buyback_inc, "DailySummary includes buyback_income")
	expect_eq(int(summary.get("hunt_count", 0)), pre_hunt, "DailySummary includes hunt_count")
	expect_eq(int(summary.get("fish_count", 0)), pre_fish, "DailySummary includes fish_count")

	await get_tree().process_frame
	var sum_panel := ui.call("get_summary_modal") as PanelContainer
	if sum_panel != null and sum_panel.visible:
		var sum_texts := collect_all_label_texts(sum_panel)
		expect_true(string_array_contains_any(sum_texts, "副业创收"), "DailySummary UI displays 副业创收 breakdown")

	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# EA-07: Pixel Spec (Scheme A Scale, Camera Zoom, Canonical Dimensions & Block Grid)
# ==============================================================================
func _check_exact_block_png(res_path: String, block: int) -> bool:
	var img := Image.load_from_file(ProjectSettings.globalize_path(res_path))
	if img == null or img.is_empty():
		return false
	var w := img.get_width()
	var h := img.get_height()
	if w % block != 0 or h % block != 0:
		return false
	if img.get_format() != Image.FORMAT_RGBA8:
		img.convert(Image.FORMAT_RGBA8)
	var data: PackedByteArray = img.get_data()
	var y := 0
	while y < h:
		var row_base := y * w * 4
		var x := 0
		while x < w:
			var ref := data.decode_u32(row_base + x * 4)
			for dy in range(block):
				var dy_base := (y + dy) * w * 4
				for dx in range(block):
					if dy == 0 and dx == 0:
						continue
					if data.decode_u32(dy_base + (x + dx) * 4) != ref:
						return false
			x += block
		y += block
	return true


func _collect_pngs_recursive(dir_path: String, out: Array[String]) -> void:
	var da := DirAccess.open(dir_path)
	if da == null:
		return
	da.list_dir_begin()
	var name := da.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := dir_path.path_join(name)
			if da.current_is_dir():
				_collect_pngs_recursive(full, out)
			elif name.to_lower().ends_with(".png"):
				out.append(full)
		name = da.get_next()
	da.list_dir_end()


func _run_ea07_pixel_spec_gate() -> void:
	var prof: Dictionary = PixelProfileLib.load_active()
	var pid := str(prof.get("id", "scheme_a_64"))
	var exp_player_scale: Vector2 = PixelProfileLib.get_node_scale(prof, "player")
	var exp_zoom: Vector2 = PixelProfileLib.get_camera_zoom(prof)
	begin_case("EA-07", "Active pixel profile [%s] scales (%s / zoom %s), canonical sizes, and export block grids hold" % [pid, str(exp_player_scale), str(exp_zoom)])

	# Verify both declared profiles load and satisfy schema invariants
	var prof_64: Dictionary = PixelProfileLib.load_by_id("scheme_a_64")
	var prof_32: Dictionary = PixelProfileLib.load_by_id("chibi_32")
	expect_true(not prof_64.is_empty() and not prof_32.is_empty(), "Both scheme_a_64 and chibi_32 profiles parse")
	if not prof_64.is_empty():
		var pal64: Dictionary = prof_64.get("_palette_cfg", {}) as Dictionary
		expect_eq((pal64.get("colors", []) as Array).size(), 64, "scheme_a_64 palette defines 64 colors")
		expect_eq(int((prof_64.get("camera", {}) as Dictionary).get("screen_px_per_art_px", 0)), 2, "scheme_a_64 screen_px_per_art_px == 2")
	if not prof_32.is_empty():
		var pal32: Dictionary = prof_32.get("_palette_cfg", {}) as Dictionary
		expect_eq((pal32.get("colors", []) as Array).size(), 48, "chibi_32 palette defines 48 colors")
		expect_eq(int((prof_32.get("camera", {}) as Dictionary).get("screen_px_per_art_px", 0)), 4, "chibi_32 screen_px_per_art_px == 4")
		expect_eq(int((prof_32.get("character", {}) as Dictionary).get("export_scale", 0)), 1, "chibi_32 export_scale == 1")
		expect_true(PixelProfileLib.get_camera_zoom(prof_32).is_equal_approx(Vector2(4.0, 4.0)), "chibi_32 zoom == (4.0, 4.0)")

	var player_scene := ResourceLoader.load("res://scenes/actors/player.tscn") as PackedScene
	expect_true(player_scene != null, "player.tscn loads")
	if player_scene != null:
		var player := player_scene.instantiate() as Node2D
		expect_true(player != null, "player.tscn instantiates")
		if player != null:
			var anim := player.get_node_or_null("AnimatedSprite2D") as AnimatedSprite2D
			var cam := player.get_node_or_null("Camera2D") as Camera2D
			expect_true(anim != null and anim.scale.is_equal_approx(exp_player_scale), "player AnimatedSprite2D.scale == %s" % str(exp_player_scale))
			expect_true(cam != null and cam.zoom.is_equal_approx(exp_zoom), "player Camera2D.zoom == %s" % str(exp_zoom))
			player.free()

	var audit_ovr: Dictionary = prof.get("audit_overrides", {}) as Dictionary
	var canonical_raw: Dictionary = audit_ovr.get("canonical_sizes", {}) as Dictionary
	for spath_v: Variant in canonical_raw.keys():
		var spath := str(spath_v)
		var sz_arr: Array = canonical_raw[spath] as Array
		var expected_sz := Vector2i(int(sz_arr[0]), int(sz_arr[1]))
		var tex := safe_load_texture(spath)
		expect_true(tex != null, "Canonical sprite loads: %s" % spath)
		if tex != null:
			expect_true(Vector2i(tex.get_size()) == expected_sz, "%s size == %s (got %s)" % [spath, str(expected_sz), str(tex.get_size())])

	var town_bldgs := TownLayoutData.get_buildings()
	var exp_bldgs := int(audit_ovr.get("expected_town_buildings", 52))
	expect_eq(town_bldgs.size(), exp_bldgs, "TownLayoutData defines %d buildings" % exp_bldgs)
	var btex_cache := {}
	for k in TownLayoutData.TEX_PATHS.keys():
		btex_cache[k] = safe_load_texture(str(TownLayoutData.TEX_PATHS[k]))
	var exp_obj_scale := PixelProfileLib.get_node_scale(prof, "world_objects")
	for b in town_bldgs:
		var bt := btex_cache.get(str(b["tex_key"]), null) as Texture2D
		expect_true(bt != null and absf(float(b["target_w"]) - float(bt.get_width()) * exp_obj_scale.x) < 0.5,
			"Building %s renders at Scale=%s (target_w=%.1f vs png_w=%d)" % [str(b["id"]), str(exp_obj_scale), float(b["target_w"]), bt.get_width() if bt != null else -1])

	var blocks_cfg: Dictionary = prof.get("export_blocks", {}) as Dictionary
	for dir_rel_v: Variant in blocks_cfg.keys():
		var dir_rel := str(dir_rel_v)
		if dir_rel == "portraits" or dir_rel == "items":
			continue
		var exp_blk := int(blocks_cfg[dir_rel])
		var d_res := "res://assets/sprites_2d/" + dir_rel
		var pngs: Array[String] = []
		_collect_pngs_recursive(d_res, pngs)
		expect_true(pngs.size() > 0, "%dx dir has PNGs: %s" % [exp_blk, d_res])
		for fp in pngs:
			expect_true(_check_exact_block_png(fp, exp_blk), "exact_%dx holds: %s" % [exp_blk, fp])

	await get_tree().process_frame
	end_case()


# ==============================================================================
# EA-08: Profile-Driven Master Palette + Exception Budget Gate
# ==============================================================================
func _run_ea08_palette_master_64_gate() -> void:
	var prof: Dictionary = PixelProfileLib.load_active()
	expect_true(not prof.is_empty(), "Active pixel profile loads")
	if prof.is_empty():
		begin_case("EA-08", "Profile palette gate")
		end_case()
		return
	var pal_meta: Dictionary = prof.get("palette", {}) as Dictionary
	var cfg: Dictionary = prof.get("_palette_cfg", {}) as Dictionary
	var exp_colors := int(pal_meta.get("expected_color_count", (cfg.get("colors", []) as Array).size()))
	var exp_channels := int(pal_meta.get("expected_channel_count", (cfg.get("groups", []) as Array).size()))
	var audit_ovr: Dictionary = prof.get("audit_overrides", {}) as Dictionary
	var min_pngs := int(audit_ovr.get("min_total_pngs", 190))

	begin_case("EA-08", "All world & UI sprites comply with %d-color master palette [%s], subset limits, and exception budget" % [exp_colors, str(prof.get("id", ""))])
	expect_true(not cfg.is_empty(), "Profile palette JSON loads")
	if cfg.is_empty():
		end_case()
		return

	var colors_raw: Variant = cfg.get("colors", [])
	expect_true(colors_raw is Array and (colors_raw as Array).size() == exp_colors, "master palette defines exactly %d colors" % exp_colors)
	var master_set := {}
	if colors_raw is Array:
		for c_var in (colors_raw as Array):
			master_set[str(c_var).to_upper()] = true
	expect_eq(master_set.size(), exp_colors, "all %d master palette colors are unique" % exp_colors)

	var groups_raw: Variant = cfg.get("groups", [])
	expect_true(groups_raw is Array and (groups_raw as Array).size() == exp_channels, "master palette defines %d channels" % exp_channels)
	var group_sum := 0
	if groups_raw is Array:
		for g_var in (groups_raw as Array):
			if g_var is Dictionary:
				var g_dict: Dictionary = g_var as Dictionary
				group_sum += int(g_dict.get("count", 0))
	expect_eq(group_sum, exp_colors, "sum of %d channel counts == %d" % [exp_channels, exp_colors])

	var max_ex := int(cfg.get("max_exceptions_per_asset", pal_meta.get("max_exceptions_per_asset", 6)))

	var asset_ex := {}
	var ae_raw: Variant = cfg.get("asset_exceptions", {})
	if ae_raw is Dictionary:
		for rel_k in (ae_raw as Dictionary).keys():
			var entry_v: Variant = (ae_raw as Dictionary)[rel_k]
			if entry_v is Dictionary:
				var ex_arr_v: Variant = (entry_v as Dictionary).get("colors", [])
				var ex_set := {}
				if ex_arr_v is Array:
					for h_v in (ex_arr_v as Array):
						ex_set[str(h_v).to_upper()] = true
				expect_true(ex_set.size() <= max_ex, "%s registered exceptions <= %d" % [str(rel_k), max_ex])
				asset_ex[str(rel_k)] = ex_set

	var all_pngs: Array[String] = []
	_collect_pngs_recursive("res://assets/sprites_2d", all_pngs)
	expect_true(all_pngs.size() >= min_pngs, "Found all world & UI PNGs (%d >= %d)" % [all_pngs.size(), min_pngs])

	var non_compliant: Array[String] = []
	for fp in all_pngs:
		var rel := fp.trim_prefix("res://assets/sprites_2d/")
		var img := Image.load_from_file(ProjectSettings.globalize_path(fp))
		expect_true(img != null and not img.is_empty(), "Image loads for palette gate: %s" % rel)
		if img == null or img.is_empty():
			continue
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var data: PackedByteArray = img.get_data()
		var rgb_keys := {}
		var i := 0
		var nbytes := data.size()
		while i + 3 < nbytes:
			if data[i + 3] == 255:
				var k := (int(data[i]) << 16) | (int(data[i + 1]) << 8) | int(data[i + 2])
				rgb_keys[k] = true
			i += 4

		var limit := PixelProfileLib.get_subset_limit(prof, rel)
		var reg_map: Dictionary = asset_ex[rel] as Dictionary if asset_ex.has(rel) else {}
		var unreg: Array[String] = []
		var ex_used := 0
		for k_var in rgb_keys.keys():
			var kv := int(k_var)
			var hx := "#%02X%02X%02X" % [(kv >> 16) & 255, (kv >> 8) & 255, kv & 255]
			if not master_set.has(hx):
				if reg_map.has(hx):
					ex_used += 1
				else:
					unreg.append(hx)

		if rgb_keys.size() > limit or not unreg.is_empty() or ex_used > max_ex:
			non_compliant.append("%s (colors=%d/%d, unreg=%s, ex=%d)" % [rel, rgb_keys.size(), limit, str(unreg), ex_used])

	expect_true(non_compliant.is_empty(), "All PNGs compliant with profile palette & subset limits: %s" % str(non_compliant))
	await get_tree().process_frame
	end_case()


# ==============================================================================
# EA-09: Profile-Driven 1px Outer Outline Integrity Gate
# ==============================================================================
func _is_outline_skip_rgb(r: int, g: int, b: int, skip_rgbs: Array[Vector3i] = []) -> bool:
	for sv: Vector3i in skip_rgbs:
		if r == sv.x and g == sv.y and b == sv.z:
			return true
	return false


func _count_cell_outline_gaps(data: PackedByteArray, img_w: int, ox: int, oy: int, cw: int = 64, ch: int = 64, luma_max: float = 45.0, skip_rgbs: Array[Vector3i] = []) -> int:
	var n_cells: int = cw * ch
	var fg := PackedByteArray()
	fg.resize(n_cells)
	var has_fg := false
	for ly: int in range(ch):
		var src_row: int = (oy + ly) * img_w
		for lx: int in range(cw):
			var p: int = (src_row + ox + lx) * 4
			if data[p + 3] > 0:
				fg[ly * cw + lx] = 1
				has_fg = true
	if not has_fg:
		return 0

	var ext := PackedByteArray()
	ext.resize(n_cells)
	var queue: Array[int] = []
	for lx: int in range(cw):
		for ly: int in [0, ch - 1]:
			var idx: int = ly * cw + lx
			if fg[idx] == 0 and ext[idx] == 0:
				ext[idx] = 1
				queue.append(idx)
	for ly: int in range(ch):
		for lx: int in [0, cw - 1]:
			var idx: int = ly * cw + lx
			if fg[idx] == 0 and ext[idx] == 0:
				ext[idx] = 1
				queue.append(idx)

	var head := 0
	while head < queue.size():
		var cur: int = queue[head]
		head += 1
		var cx: int = cur % cw
		var cy: int = cur / cw
		if cx > 0 and fg[cur - 1] == 0 and ext[cur - 1] == 0:
			ext[cur - 1] = 1
			queue.append(cur - 1)
		if cx + 1 < cw and fg[cur + 1] == 0 and ext[cur + 1] == 0:
			ext[cur + 1] = 1
			queue.append(cur + 1)
		if cy > 0 and fg[cur - cw] == 0 and ext[cur - cw] == 0:
			ext[cur - cw] = 1
			queue.append(cur - cw)
		if cy + 1 < ch and fg[cur + cw] == 0 and ext[cur + cw] == 0:
			ext[cur + cw] = 1
			queue.append(cur + cw)

	var comp_id := PackedInt32Array()
	comp_id.resize(n_cells)
	var comp_sizes := {}
	var comp_skip := {}
	var cur_cid := 0
	for i: int in range(n_cells):
		if fg[i] == 1 and comp_id[i] == 0:
			cur_cid += 1
			comp_id[i] = cur_cid
			var cq: Array[int] = [i]
			var chead := 0
			var area := 0
			var has_skip := false
			while chead < cq.size():
				var u: int = cq[chead]
				chead += 1
				area += 1
				var ux: int = u % cw
				var uy: int = u / cw
				var sp: int = ((oy + uy) * img_w + (ox + ux)) * 4
				if _is_outline_skip_rgb(int(data[sp]), int(data[sp + 1]), int(data[sp + 2]), skip_rgbs):
					has_skip = true
				if ux > 0 and fg[u - 1] == 1 and comp_id[u - 1] == 0:
					comp_id[u - 1] = cur_cid
					cq.append(u - 1)
				if ux + 1 < cw and fg[u + 1] == 1 and comp_id[u + 1] == 0:
					comp_id[u + 1] = cur_cid
					cq.append(u + 1)
				if uy > 0 and fg[u - cw] == 1 and comp_id[u - cw] == 0:
					comp_id[u - cw] = cur_cid
					cq.append(u - cw)
				if uy + 1 < ch and fg[u + cw] == 1 and comp_id[u + cw] == 0:
					comp_id[u + cw] = cur_cid
					cq.append(u + cw)
			comp_sizes[cur_cid] = area
			comp_skip[cur_cid] = has_skip

	var main_cid := 0
	var max_area := -1
	for cid_var in comp_sizes.keys():
		var cid := int(cid_var)
		var a := int(comp_sizes[cid])
		if a > max_area:
			max_area = a
			main_cid = cid

	var gaps := 0
	for ly: int in range(ch):
		for lx: int in range(cw):
			var idx: int = ly * cw + lx
			if fg[idx] == 0:
				continue
			var cid: int = comp_id[idx]
			if cid != main_cid:
				var area := int(comp_sizes[cid])
				if area <= 6 or (area <= 16 and bool(comp_skip.get(cid, false))):
					continue
			var p: int = ((oy + ly) * img_w + (ox + lx)) * 4
			var r := int(data[p])
			var g := int(data[p + 1])
			var b := int(data[p + 2])
			if _is_outline_skip_rgb(r, g, b, skip_rgbs):
				continue
			var luma := 0.299 * float(r) + 0.587 * float(g) + 0.114 * float(b)
			if luma <= luma_max:
				continue
			var touches_ext := (lx > 0 and ext[idx - 1] == 1) \
				or (lx + 1 < cw and ext[idx + 1] == 1) \
				or (ly > 0 and ext[idx - cw] == 1) \
				or (ly + 1 < ch and ext[idx + cw] == 1)
			if touches_ext:
				gaps += 1
	return gaps


func _detect_block_scale_gd(img: Image) -> int:
	var w: int = img.get_width()
	var h: int = img.get_height()
	var data: PackedByteArray = img.get_data()
	for blk: int in [4, 2]:
		if w % blk != 0 or h % blk != 0:
			continue
		var ok := true
		for by: int in range(0, h, blk):
			for bx: int in range(0, w, blk):
				var ref_px: int = data.decode_u32((by * w + bx) * 4)
				for dy: int in range(blk):
					var row_base: int = (by + dy) * w + bx
					for dx: int in range(blk):
						if data.decode_u32((row_base + dx) * 4) != ref_px:
							ok = false
							break
					if not ok:
						break
				if not ok:
					break
			if not ok:
				break
		if ok:
			return blk
	return 1


func _is_outlined_asset_gd(rel: String, exempt: Dictionary) -> bool:
	if exempt.has(rel):
		return false
	if rel.begins_with("town/tiles/"):
		return false
	for pfx: String in ["player/", "npcs/", "items/", "farm/", "brick_yard/", "yard/", "house/", "mountain/", "town/", "portraits/"]:
		if rel.begins_with(pfx):
			return true
	return false


func _run_ea09_character_outline_gate() -> void:
	var prof: Dictionary = PixelProfileLib.load_active()
	var audit_ovr: Dictionary = prof.get("audit_overrides", {}) as Dictionary
	var exp_chars := int(audit_ovr.get("expected_char_sheets", 20))
	var exp_objs := int(audit_ovr.get("expected_outlined_objects", 148))
	var actor_cell := PixelProfileLib.get_actor_cell_art(prof)
	var skip_rgbs: Array[Vector3i] = PixelProfileLib.get_outline_skip_rgbs(prof)

	begin_case("EA-09", "All %d character sheets and %d outlined objects pass profile [%s] 1px outer outline gate" % [exp_chars, exp_objs, str(prof.get("id", ""))])
	expect_true(not prof.is_empty(), "Loads active pixel profile for outline gate")

	var all_pngs: Array[String] = []
	_collect_pngs_recursive("res://assets/sprites_2d", all_pngs)
	var char_count := 0
	var obj_count := 0
	var outline_failures: Array[String] = []

	for fp in all_pngs:
		var rel := fp.trim_prefix("res://assets/sprites_2d/")
		if not PixelProfileLib.is_outlined_asset(prof, rel):
			continue
		var img := Image.load_from_file(ProjectSettings.globalize_path(fp))
		expect_true(img != null and not img.is_empty(), "Loads outlined asset: %s" % rel)
		if img == null or img.is_empty():
			continue
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var blk := _detect_block_scale_gd(img)
		var art_w: int = img.get_width() / blk
		var art_h: int = img.get_height() / blk
		if blk > 1:
			img.resize(art_w, art_h, Image.INTERPOLATE_NEAREST)
		var data: PackedByteArray = img.get_data()
		var luma_max := PixelProfileLib.get_outline_luma_max(prof, rel)
		var total_gaps := 0
		if rel.begins_with("player/") or rel.begins_with("npcs/"):
			char_count += 1
			var cols: int = art_w / actor_cell
			var rows: int = art_h / actor_cell
			for r: int in range(rows):
				for c: int in range(cols):
					total_gaps += _count_cell_outline_gaps(data, art_w, c * actor_cell, r * actor_cell, actor_cell, actor_cell, luma_max, skip_rgbs)
		else:
			obj_count += 1
			total_gaps = _count_cell_outline_gaps(data, art_w, 0, 0, art_w, art_h, luma_max, skip_rgbs)
		if total_gaps > 0:
			outline_failures.append("%s (blk=%dx, gaps=%d)" % [rel, blk, total_gaps])

	if exp_chars > 0:
		expect_eq(char_count, exp_chars, "Checked all %d player + NPC sheets" % exp_chars)
	if exp_objs > 0:
		expect_eq(obj_count, exp_objs, "Checked all %d non-character outlined objects" % exp_objs)
	expect_true(outline_failures.is_empty(), "All %d outlined assets have 0 outer outline gaps: %s" % [char_count + obj_count, str(outline_failures)])
	await get_tree().process_frame
	end_case()


# ==============================================================================
# EA-10: Profile-Driven Walkable Ground Tiles Low-Contrast Gate
# ==============================================================================
func _run_ea10_walkable_ground_tile_gate() -> void:
	var prof: Dictionary = PixelProfileLib.load_active()
	var cfg: Dictionary = prof.get("_palette_cfg", {}) as Dictionary
	var wt_cfg: Dictionary = prof.get("walkable_tiles", {}) as Dictionary
	var max_cols := int(wt_cfg.get("max_colors", 6))
	var std_min := float(wt_cfg.get("luma_std_min", 2.55))
	var std_max := float(wt_cfg.get("luma_std_max", 15.0))
	var dark_floor := float(wt_cfg.get("dark_luma_floor", 45.0))
	var max_dark := int(wt_cfg.get("max_dark_pixels", 0))
	var exp_tiles := int((prof.get("audit_overrides", {}) as Dictionary).get("expected_walkable_tiles", 9))

	begin_case("EA-10", "Walkable ground tiles [%s] have 0 alpha gaps, <=%d colors, %.2f < luma_std <= %.1f, <=%d dark<%.0f" % [str(prof.get("id", "")), max_cols, std_min, std_max, max_dark, dark_floor])
	expect_true(not cfg.is_empty(), "Loads active pixel profile palette config for ground tile gate")
	if cfg.is_empty():
		end_case()
		return

	var tiles_raw: Variant = cfg.get("walkable_ground_tiles", [])
	expect_true(tiles_raw is Array and (exp_tiles == 0 or (tiles_raw as Array).size() == exp_tiles), "walkable_ground_tiles matches profile expectation")
	if not (tiles_raw is Array):
		end_case()
		return

	var tile_failures: Array[String] = []
	for t_var in (tiles_raw as Array):
		var rel := str(t_var)
		var fp := "res://assets/sprites_2d/" + rel
		var exp_blk := PixelProfileLib.get_export_block(prof, rel)
		expect_true(_check_exact_block_png(fp, exp_blk), "exact_%dx holds for tile: %s" % [exp_blk, rel])
		var img := Image.load_from_file(ProjectSettings.globalize_path(fp))
		expect_true(img != null and not img.is_empty(), "Loads walkable ground tile: %s" % rel)
		if img == null or img.is_empty():
			tile_failures.append("%s (load_failed)" % rel)
			continue
		if img.get_format() != Image.FORMAT_RGBA8:
			img.convert(Image.FORMAT_RGBA8)
		var data: PackedByteArray = img.get_data()
		var n_px: int = img.get_width() * img.get_height()
		var rgb_keys := {}
		var trans_cnt := 0
		var dark_cnt := 0
		var sum_l := 0.0
		var sum_l2 := 0.0
		for i: int in range(n_px):
			var p: int = i * 4
			var r := int(data[p])
			var g := int(data[p + 1])
			var b := int(data[p + 2])
			var a := int(data[p + 3])
			if a < 255:
				trans_cnt += 1
			rgb_keys[(r << 16) | (g << 8) | b] = true
			var luma := 0.299 * float(r) + 0.587 * float(g) + 0.114 * float(b)
			if luma < dark_floor:
				dark_cnt += 1
			sum_l += luma
			sum_l2 += luma * luma
		var mean_l := sum_l / float(n_px)
		var std_255 := sqrt(maxf(0.0, (sum_l2 / float(n_px)) - mean_l * mean_l))
		if trans_cnt > 0 or rgb_keys.size() > max_cols or dark_cnt > max_dark or std_255 <= std_min or std_255 > std_max:
			tile_failures.append("%s (trans=%d, colors=%d/%d, dark=%d, std255=%.2f)" % [rel, trans_cnt, rgb_keys.size(), max_cols, dark_cnt, std_255])

	expect_true(tile_failures.is_empty(), "All walkable ground tiles pass profile gate: %s" % str(tile_failures))
	await get_tree().process_frame
	end_case()
