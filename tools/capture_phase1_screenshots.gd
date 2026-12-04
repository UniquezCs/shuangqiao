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
		await physics_frame
		await process_frame


func _teleport_player(map_node: Node, pos: Vector2) -> void:
	if map_node == null:
		return
	var p := map_node.get_node_or_null("YSortWorld/Player") as CharacterBody2D
	var cam := map_node.get_node_or_null("YSortWorld/Player/Camera2D") as Camera2D
	if p:
		p.global_position = pos
		p.reset_physics_interpolation()
	if cam:
		var prev_smooth := cam.position_smoothing_enabled
		cam.position_smoothing_enabled = false
		await physics_frame
		await physics_frame
		cam.reset_smoothing()
		cam.force_update_scroll()
		cam.position_smoothing_enabled = prev_smooth
	await process_frame


func _snap(filename: String) -> void:
	await physics_frame
	await process_frame
	await RenderingServer.frame_post_draw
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
			var d_npc := house.get_node_or_null("YSortWorld/DaughterNPC") as Node
			if f_npc:
				f_npc.set("_state_timer", 0.05)
			if d_npc:
				d_npc.set("_state_timer", 0.05)
			for _f in range(42):
				await physics_frame
			var hp := house.get_node_or_null("YSortWorld/Player") as CharacterBody2D
			var ex := house.get_node_or_null("Area_exit_yard") as Area2D
			if hp and ex:
				await _teleport_player(house, ex.global_position + Vector2(0.0, -18.0))
			await _wait_frames(3)
			eb.emit_signal("toast_requested", "", Color.WHITE)
			await _wait_frames(2)
			await _snap("p1_01b_house_door_exit_prompt.png")
			if hp:
				await _teleport_player(house, Vector2(1240.0, 520.0))
			await _wait_frames(2)
			await _snap("p1_01c_house_bedroom_hearth.png")
			if hp and f_npc:
				await _teleport_player(house, (f_npc as Node2D).global_position + Vector2(0.0, 24.0))
			house.call("_talk_to_father")
		await _wait_frames(4)
		await _snap("p1_01_house_intro_and_family.png")
		_ui.call("_close_dialogue")
		await _wait_frames(2)

	# HomeYard farming: set up plots showcasing dry/wet soil, seeds, sprouts, and multiple distinct mature crops
	var farm: Object = gs.get("farm")
	farm.call("till", Vector2i(0, 0))
	farm.call("till", Vector2i(1, 0))
	farm.call("plant", Vector2i(1, 0), "cabbage")
	farm.call("water", Vector2i(1, 0))
	farm.call("till", Vector2i(2, 0))
	farm.call("plant", Vector2i(2, 0), "tomato")
	farm.call("water", Vector2i(2, 0))
	farm.call("till", Vector2i(4, 0))
	farm.call("plant", Vector2i(4, 0), "apple")
	farm.call("water", Vector2i(4, 0))
	farm.call("till", Vector2i(5, 0))
	farm.call("plant", Vector2i(5, 0), "cucumber")
	farm.call("water", Vector2i(5, 0))
	farm.call("advance_day")
	farm.call("water", Vector2i(2, 0))
	farm.call("water", Vector2i(4, 0))
	farm.call("till", Vector2i(3, 0))
	farm.call("plant", Vector2i(3, 0), "potato")
	farm.call("water", Vector2i(3, 0))
	farm.call("till", Vector2i(6, 0))
	farm.call("plant", Vector2i(6, 0), "grape")
	farm.call("water", Vector2i(6, 0))
	farm.call("advance_day")
	farm.call("till", Vector2i(0, 1))
	farm.call("plant", Vector2i(0, 1), "tomato")
	farm.call("till", Vector2i(1, 1))
	farm.call("plant", Vector2i(1, 1), "cucumber")
	farm.call("water", Vector2i(1, 1))
	var stam: Object = gs.get("stamina")
	stam.set("current", 72.0)
	eb.emit_signal("stamina_changed", 72.0, 100.0)
	_main.call("_on_scene_change_requested", "home_yard", "from_house")
	await _wait_frames(4)
	var yc: Node = _main.call("get_active_map")
	await _teleport_player(yc, Vector2(960.0, 740.0))
	await _wait_frames(3)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _wait_frames(2)
	await _snap("p1_02_home_yard_farming.png")

	# Trigger watering & harvest VFX mid-frame on West bed
	await _teleport_player(yc, Vector2(720.0, 825.0))
	await _wait_frames(2)
	gs.call("farm_smart_interact", Vector2i(0, 1))
	gs.call("farm_smart_interact", Vector2i(1, 0))
	await _wait_frames(3)
	await _snap("p1_02b_farming_action_vfx.png")

	# Mountain chestnut foraging near timber bridge & chestnut glade
	_main.call("_on_scene_change_requested", "mountain", "from_yard")
	await _wait_frames(4)
	var mc: Node = _main.call("get_active_map")
	await _teleport_player(mc, Vector2(1265.0, 1110.0))
	await _wait_frames(3)
	eb.emit_signal("toast_requested", "", Color.WHITE)
	await _wait_frames(2)
	await _snap("p1_03_mountain_forage.png")

	# Town Market West Gate entry spawn (coming from HomeYard) & Day 4 Rainy Weather
	var clk: Object = gs.get("clock")
	clk.set("day", 4)
	clk.set("minute_of_day", 620.0)
	_main.call("_on_scene_change_requested", "town_market", "from_home")
	await _wait_frames(5)
	var tc_gate: Node = _main.call("get_active_map")
	await _teleport_player(tc_gate, Vector2(452.0, 815.0))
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
	await _teleport_player(t_ctrl, Vector2(3280.0, 2402.0))
	await _wait_frames(4)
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
	gs.set("family_flags", {"daughter_gifts": ["study_book"]})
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
