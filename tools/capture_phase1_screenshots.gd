extends SceneTree
## Windowed 1280x720 screenshot verification script for Phase 1 core vertical slice.

const OUT_DIR := "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch"

var _main: Node = null
var _ui: Node = null


func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(OUT_DIR)
	call_deferred("_run_captures")


func _wait_frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _snap(filename: String) -> void:
	await process_frame
	await process_frame
	var img := get_root().get_texture().get_image()
	if img != null:
		img.save_png(OUT_DIR.path_join(filename))
		print("SNAP: ", filename)


func _run_captures() -> void:
	var gs: Node = get_root().get_node("GameSession")
	var eb: Node = get_root().get_node("EventBus")
	gs.call("start_story_new_game")
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	_main = packed.instantiate()
	get_root().add_child(_main)
	await _wait_frames(5)
	_ui = _main.get_node_or_null("UILayer")

	# Dismiss 3-screen intro so we can see House interior + wandering family + Father dialogue & doorway prompt
	if _ui != null:
		for _i in range(3):
			_ui.call("_advance_intro_slide")
		await _wait_frames(3)
		var house: Node = _main.call("get_active_map")
		if house != null:
			var f_npc := house.get_node_or_null("YSortWorld/FatherNPC") as Node
			var s_npc := house.get_node_or_null("YSortWorld/SisterNPC") as Node
			if f_npc:
				f_npc.set("_state_timer", 0.05)
			if s_npc:
				s_npc.set("_state_timer", 0.05)
			for _f in range(42):
				await physics_frame
			var hp := house.get_node_or_null("YSortWorld/Player") as CharacterBody2D
			var ex := house.get_node_or_null("Area_exit_yard") as Area2D
			if hp and ex:
				hp.global_position = ex.global_position + Vector2(0.0, -18.0)
			await _wait_frames(4)
			eb.emit_signal("toast_requested", "", Color.WHITE)
			await _wait_frames(2)
			await _snap("p1_01b_house_door_exit_prompt.png")
			if hp and f_npc:
				hp.global_position = (f_npc as Node2D).global_position + Vector2(0.0, 24.0)
			house.call("_talk_to_father")
		await _wait_frames(4)
		await _snap("p1_01_house_intro_and_family.png")
		_ui.call("_close_dialogue")
		await _wait_frames(2)

	# HomeYard farming: set up plots in multiple growth stages
	var farm: Object = gs.get("farm")
	farm.call("till", Vector2i(0, 0))
	farm.call("till", Vector2i(1, 0))
	farm.call("plant", Vector2i(1, 0), "cabbage")
	farm.call("water", Vector2i(1, 0))
	farm.call("till", Vector2i(2, 0))
	farm.call("plant", Vector2i(2, 0), "tomato")
	farm.call("water", Vector2i(2, 0))
	farm.call("advance_day")
	farm.call("till", Vector2i(3, 0))
	farm.call("plant", Vector2i(3, 0), "cabbage")
	farm.call("advance_day")
	var stam: Object = gs.get("stamina")
	stam.set("current", 72.0)
	eb.emit_signal("stamina_changed", 72.0, 100.0)
	_main.call("_on_scene_change_requested", "home_yard", "from_house")
	await _wait_frames(6)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _wait_frames(2)
	await _snap("p1_02_home_yard_farming.png")

	# Mountain chestnut foraging
	_main.call("_on_scene_change_requested", "mountain", "from_yard")
	await _wait_frames(6)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _wait_frames(2)
	await _snap("p1_03_mountain_forage.png")

	# Town Market West Gate entry spawn (coming from HomeYard) & Day 4 Rainy Weather
	var clk: Object = gs.get("clock")
	clk.set("day", 4)
	clk.set("minute_of_day", 620.0)
	_main.call("_on_scene_change_requested", "town_market", "from_home")
	await _wait_frames(8)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _wait_frames(2)
	await _snap("p1_09_town_west_gate_spawn.png")

	# Press M-equivalent WorldMapModal
	eb.emit_signal("modal_requested", "world_map")
	await _wait_frames(4)
	await _snap("p1_08_world_map_modal.png")
	_ui.call("_close_modal_panel")
	await _wait_frames(2)

	# Move to central market for rainy street shot
	var t_ctrl: Node = _main.call("get_active_map")
	var tp := t_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if t_ctrl else null
	if tp:
		tp.global_position = Vector2(3280.0, 2402.0)
	await _wait_frames(6)
	await _snap("p1_04_town_rain_day4.png")

	# Supply Coop modal with 今日行情小黑板 & goods catalog
	eb.emit_signal("modal_requested", "shop:coop")
	await _wait_frames(4)
	await _snap("p1_05_shop_rumor_board.png")
	_ui.call("_close_modal_panel")
	await _wait_frames(2)

	# 3-Choice HagglePopup & Day 7 Report Card
	eb.emit_signal("haggle_requested", {
		"archetype": "grandma",
		"npc_name": "王大娘",
		"item_name": "红富士苹果",
		"listed_price": 12,
		"offer_price": 10,
	})
	await _wait_frames(4)
	await _snap("p1_06_haggle_and_report.png")
	_ui.call("_close_modal_panel")
	await _wait_frames(2)

	gs.set("cash", 148)
	var econ: Object = gs.get("economy")
	econ.set("daily_sales_revenue", 64)
	econ.set("daily_shop_spent", 24)
	econ.set("lifetime_revenue", 286)
	econ.set("best_day_profit", 52)
	econ.set("lifetime_haggle_wins", 7)
	econ.set("lifetime_inspector_escapes", 2)
	econ.set("lifetime_rumor_bonus_sales", 5)
	gs.set("family_flags", {"sister_gifts": ["study_book"]})
	clk.set("day", 7)
	var bill: Object = gs.get("bill")
	bill.set("status", "paid")
	gs.call("sleep_and_advance_day")
	await _wait_frames(4)
	await _snap("p1_07_day7_report_card.png")

	get_root().remove_child(_main)
	_main.queue_free()
	await _wait_frames(2)
	gs.call("new_game", false)
	quit(0)
