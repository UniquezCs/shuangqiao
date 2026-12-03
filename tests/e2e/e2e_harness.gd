extends Node2D
## Shared opaque-box E2E test harness for shuangqiao (Tiers 1-4).
## Uses Input.parse_input_event for _unhandled_input, Input.action_press/release for movement,
## Image.load_from_file(ProjectSettings.globalize_path(...)) + ResourceLoader.load for assets,
## and clean non-leaking main.tscn teardown with PASS/FAIL diagnostics and quit(0/1).

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const BackpackModal := preload("res://src/ui/backpack_modal.gd")
const BackpackGridView := preload("res://src/ui/backpack_grid_view.gd")
const BackpackSlotTile := preload("res://src/ui/backpack_slot_tile.gd")
const StallModal := preload("res://src/ui/stall_modal.gd")
const StallGridCanvas := preload("res://src/ui/stall_grid_canvas.gd")
const ShopModal := preload("res://src/ui/shop_modal.gd")
const TownGroundLayer := preload("res://src/town_2d/town_ground_layer.gd")
const TownWorldWidgets := preload("res://src/town_2d/town_world_widgets.gd")

const VIEWPORT_SIZE := Vector2(1280.0, 720.0)

var _suite_name: String = "e2e_suite"
var _pass_count: int = 0
var _fail_count: int = 0
var _current_case_id: String = ""
var _current_case_failed: bool = false
var _current_fail_reasons: PackedStringArray = PackedStringArray()


func init_suite(suite_name: String) -> void:
	_suite_name = suite_name
	_pass_count = 0
	_fail_count = 0
	print("=== START %s ===" % _suite_name)


func begin_case(case_id: String, desc: String = "") -> void:
	_current_case_id = case_id
	_current_case_failed = false
	_current_fail_reasons.clear()
	if not desc.is_empty():
		print("RUN [%s] %s" % [case_id, desc])


func expect_true(cond: bool, msg: String) -> bool:
	if not cond:
		_current_case_failed = true
		_current_fail_reasons.append(msg)
	return cond


func expect_false(cond: bool, msg: String) -> bool:
	return expect_true(not cond, msg)


func expect_eq(actual: Variant, expected: Variant, label: String) -> bool:
	if actual != expected:
		_current_case_failed = true
		_current_fail_reasons.append("%s: expected <%s> got <%s>" % [label, str(expected), str(actual)])
		return false
	return true


func end_case() -> void:
	if _current_case_failed:
		_fail_count += 1
		print("FAIL [%s]: %s" % [_current_case_id, "; ".join(_current_fail_reasons)])
	else:
		_pass_count += 1
		print("PASS [%s]" % _current_case_id)
	_current_case_id = ""
	_current_case_failed = false
	_current_fail_reasons.clear()


func finish_suite() -> void:
	_release_all_actions()
	GameSession.new_game(false)
	var total := _pass_count + _fail_count
	print("=== %s SUMMARY: PASS=%d FAIL=%d TOTAL=%d ===" % [_suite_name, _pass_count, _fail_count, total])
	if _fail_count == 0:
		print("%s: PASS" % _suite_name)
		get_tree().quit(0)
	else:
		print("%s: FAIL (%d case(s) failed)" % [_suite_name, _fail_count])
		get_tree().quit(1)


func boot_main(reset_game: bool = true) -> Dictionary:
	_release_all_actions()
	if reset_game:
		GameSession.new_game(false)
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return {}
	var main_node := packed.instantiate()
	add_child(main_node)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame

	var map_container := main_node.get_node_or_null("MapContainer")
	var market := map_container.get_node_or_null("TownMarket") if map_container else null
	var ui_layer := main_node.get_node_or_null("UILayer")
	var player := market.get_node_or_null("YSortWorld/Player") as CharacterBody2D if market else null
	var blanket := market.get_node_or_null("YSortWorld/BlanketStall") as Node2D if market else null
	var buildings := market.get_node_or_null("YSortWorld/Buildings") as Node2D if market else null
	var ysort := market.get_node_or_null("YSortWorld") as Node2D if market else null
	var ground := market.get_node_or_null("TownGroundLayer") as Node2D if market else null

	return {
		"main": main_node,
		"market": market,
		"ui": ui_layer,
		"player": player,
		"blanket": blanket,
		"buildings": buildings,
		"ysort": ysort,
		"ground": ground,
	}


func teardown_main(ctx: Dictionary) -> void:
	_release_all_actions()
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	var main_node: Node = ctx.get("main", null) as Node
	if main_node != null and is_instance_valid(main_node):
		main_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	GameSession.new_game(false)


func _release_all_actions() -> void:
	for act in ["move_left", "move_right", "move_up", "move_down", "interact", "toggle_backpack", "reject_trade", "manage_stall", "toggle_sit", "shout_hawk", "toggle_map", "cancel"]:
		if Input.is_action_pressed(act):
			Input.action_release(act)


func send_key(keycode: Key, hold_frames: int = 1) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	ev_down.echo = false
	Input.parse_input_event(ev_down)
	for _i in range(maxi(1, hold_frames)):
		await get_tree().process_frame
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	ev_up.echo = false
	Input.parse_input_event(ev_up)
	await get_tree().process_frame
	await get_tree().process_frame


func send_key_press_only(keycode: Key) -> void:
	var ev_down := InputEventKey.new()
	ev_down.keycode = keycode
	ev_down.physical_keycode = keycode
	ev_down.pressed = true
	ev_down.echo = false
	Input.parse_input_event(ev_down)
	await get_tree().process_frame


func send_key_release_only(keycode: Key) -> void:
	var ev_up := InputEventKey.new()
	ev_up.keycode = keycode
	ev_up.physical_keycode = keycode
	ev_up.pressed = false
	ev_up.echo = false
	Input.parse_input_event(ev_up)
	await get_tree().process_frame
	await get_tree().process_frame


func drive_player_movement(player: CharacterBody2D, action: String, frames: int = 12) -> Vector2:
	if player == null:
		return Vector2.ZERO
	var start_pos := player.global_position
	Input.action_press(action)
	for _i in range(maxi(1, frames)):
		await get_tree().physics_frame
	Input.action_release(action)
	await get_tree().physics_frame
	await get_tree().process_frame
	return player.global_position - start_pos


func open_empty_stall_via_r(ctx: Dictionary, place_pos: Vector2 = TownLayoutData.PLAYER_START_POS) -> bool:
	var market: Node = ctx.get("market", null)
	var ui: Node = ctx.get("ui", null)
	if market == null or ui == null:
		return false
	await send_key(KEY_R, 1)
	if bool(market.get("_placing_blanket")):
		market.call("confirm_blanket_placement_at", place_pos)
		await get_tree().process_frame
		await get_tree().process_frame
	return str(ui.call("get_active_panel")) == "stall"


func hold_r_to_pack_up(ctx: Dictionary, min_hold_ms: int = 750, max_hold_ms: int = 1800) -> void:
	var market: Node = ctx.get("market", null)
	if market == null:
		return
	await send_key_press_only(KEY_R)
	var t0 := Time.get_ticks_msec()
	var frames := 0
	while Time.get_ticks_msec() - t0 < max_hold_ms and frames < 2400:
		await get_tree().process_frame
		frames += 1
		var elapsed := Time.get_ticks_msec() - t0
		if elapsed >= min_hold_ms and not bool(market.get("_blanket_placed")):
			break
	await send_key_release_only(KEY_R)


func find_inventory_slot(item_id: String) -> int:
	for i in range(GameSession.inventory.capacity):
		var s := GameSession.inventory.get_slot(i)
		if str(s.get("item_id", "")) == item_id and int(s.get("qty", 0)) > 0:
			return i
	return -1


func find_nodes_by_script(root: Node, target_script: Script) -> Array[Node]:
	var out: Array[Node] = []
	if root == null:
		return out
	_collect_by_script(root, target_script, out)
	return out


func _collect_by_script(node: Node, target_script: Script, out: Array[Node]) -> void:
	if node.get_script() == target_script:
		out.append(node)
	for ch in node.get_children():
		_collect_by_script(ch, target_script, out)


func find_all_descendants(root: Node) -> Array[Node]:
	var out: Array[Node] = []
	if root == null:
		return out
	_collect_all_descendants(root, out)
	return out


func _collect_all_descendants(node: Node, out: Array[Node]) -> void:
	out.append(node)
	for ch in node.get_children():
		_collect_all_descendants(ch, out)


func find_buttons_matching(root: Node, text_fragment: String, exact: bool = true) -> Array[Button]:
	var out: Array[Button] = []
	for n in find_all_descendants(root):
		if n is Button:
			var b := n as Button
			if exact and b.text == text_fragment:
				out.append(b)
			elif not exact and (text_fragment.is_empty() or b.text.contains(text_fragment)):
				out.append(b)
	return out


func find_labels_matching(root: Node, text_fragment: String, exact: bool = false) -> Array[Label]:
	var out: Array[Label] = []
	for n in find_all_descendants(root):
		if n is Label:
			var l := n as Label
			if exact and l.text == text_fragment:
				out.append(l)
			elif not exact and (text_fragment.is_empty() or l.text.contains(text_fragment)):
				out.append(l)
	return out


func get_hud_stall_label(ui_layer: Node) -> Label:
	if ui_layer == null:
		return null
	var n := ui_layer.get_node_or_null("LedgerHUD/RetroHudRow/VBox/MoneyRow/StallStatusLabel")
	if n is Label:
		return n as Label
	var fallback := ui_layer.get_node_or_null("LedgerHUD/VBox/MoneyRow/StallStatusLabel")
	return fallback as Label if fallback is Label else null


func get_hud_cash_label(ui_layer: Node) -> Label:
	if ui_layer == null:
		return null
	var n := ui_layer.get_node_or_null("LedgerHUD/RetroHudRow/VBox/MoneyRow/CashLabel")
	if n is Label:
		return n as Label
	var fallback := ui_layer.get_node_or_null("LedgerHUD/VBox/MoneyRow/CashLabel")
	return fallback as Label if fallback is Label else null


func get_hud_place_label(ui_layer: Node) -> Label:
	if ui_layer == null:
		return null
	var n := ui_layer.get_node_or_null("LedgerHUD/RetroHudRow/VBox/MoneyRow/PlaceLabel")
	if n is Label:
		return n as Label
	var fallback := ui_layer.get_node_or_null("LedgerHUD/VBox/MoneyRow/PlaceLabel")
	return fallback as Label if fallback is Label else null


func get_backpack_modal(ui_layer: Node) -> BackpackModal:
	var arr := find_nodes_by_script(ui_layer, BackpackModal)
	return arr[0] as BackpackModal if not arr.is_empty() else null


func get_stall_modal(ui_layer: Node) -> StallModal:
	var arr := find_nodes_by_script(ui_layer, StallModal)
	return arr[0] as StallModal if not arr.is_empty() else null


func get_shop_modal(ui_layer: Node) -> ShopModal:
	var arr := find_nodes_by_script(ui_layer, ShopModal)
	return arr[0] as ShopModal if not arr.is_empty() else null


func get_control_viewport_rect(ctrl: Control) -> Rect2:
	if ctrl == null:
		return Rect2()
	return Rect2(ctrl.global_position, ctrl.size)


func is_rect_within_viewport(r: Rect2, vp: Vector2 = VIEWPORT_SIZE, tol: float = 2.0) -> bool:
	return r.size.x > 0.0 and r.size.y > 0.0 and r.position.x >= -tol and r.position.y >= -tol and r.end.x <= vp.x + tol and r.end.y <= vp.y + tol


func load_disk_image(res_path: String) -> Image:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return null
	return Image.load_from_file(abs_path)


func load_imported_texture_image(res_path: String) -> Image:
	if not ResourceLoader.exists(res_path):
		return null
	var tex := ResourceLoader.load(res_path) as Texture2D
	if tex == null:
		return null
	return tex.get_image()


func analyze_cloth_image(img: Image) -> Dictionary:
	if img == null:
		return {"ok": false}
	var w := img.get_width()
	var h := img.get_height()
	if w <= 0 or h <= 0:
		return {"ok": false}

	var transparent_px := 0
	var semi_transparent_px := 0
	var edge_non_opaque_px := 0
	var edge_band := 4
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1

	var lumas: Array[float] = []
	for y in range(h):
		for x in range(w):
			var c := img.get_pixel(x, y)
			var a := c.a
			if a < 0.05:
				transparent_px += 1
			elif a < 0.98:
				semi_transparent_px += 1
			if x < edge_band or x >= w - edge_band or y < edge_band or y >= h - edge_band:
				if a < 0.98:
					edge_non_opaque_px += 1
			if a > 0.10:
				min_x = mini(min_x, x)
				min_y = mini(min_y, y)
				max_x = maxi(max_x, x)
				max_y = maxi(max_y, y)
				if a > 0.85 and x >= edge_band + 6 and x < w - edge_band - 6 and y >= edge_band + 6 and y < h - edge_band - 6:
					if (x % 3 == 0) and (y % 3 == 0):
						lumas.append(0.299 * c.r + 0.587 * c.g + 0.114 * c.b)

	var mean_luma := 0.0
	for v in lumas:
		mean_luma += v
	if not lumas.is_empty():
		mean_luma /= float(lumas.size())
	var var_sum := 0.0
	for v in lumas:
		var d := v - mean_luma
		var_sum += d * d
	var luma_stddev := sqrt(var_sum / float(maxi(1, lumas.size())))

	var corner_alphas := [
		img.get_pixel(0, 0).a,
		img.get_pixel(w - 1, 0).a,
		img.get_pixel(0, h - 1).a,
		img.get_pixel(w - 1, h - 1).a,
	]
	var bbox_w := maxi(0, max_x - min_x + 1) if max_x >= min_x else 0
	var bbox_h := maxi(0, max_y - min_y + 1) if max_y >= min_y else 0
	var aspect := float(maxi(w, h)) / maxf(1.0, float(mini(w, h)))
	var bbox_aspect := float(maxi(bbox_w, bbox_h)) / maxf(1.0, float(mini(bbox_w, bbox_h)))

	return {
		"ok": true,
		"width": w,
		"height": h,
		"aspect": aspect,
		"bbox_w": bbox_w,
		"bbox_h": bbox_h,
		"bbox_aspect": bbox_aspect,
		"transparent_px": transparent_px,
		"semi_transparent_px": semi_transparent_px,
		"edge_non_opaque_px": edge_non_opaque_px,
		"corner_alphas": corner_alphas,
		"luma_stddev": luma_stddev,
	}


func has_layout_method(method_name: String) -> bool:
	var inst := TownLayoutData.new()
	return inst.has_method(method_name)


func call_layout_method(method_name: String, args: Array = []) -> Variant:
	var inst := TownLayoutData.new()
	if not inst.has_method(method_name):
		return null
	return inst.callv(method_name, args)


func query_shop_brick_rects() -> Array:
	if has_layout_method("get_shop_brick_rects"):
		var r: Variant = call_layout_method("get_shop_brick_rects")
		if r is Array:
			return r as Array
	return []


func is_pos_in_shop_brick(pos: Vector2) -> bool:
	if has_layout_method("is_point_in_shop_brick_area"):
		return bool(call_layout_method("is_point_in_shop_brick_area", [pos]))
	for r in query_shop_brick_rects():
		if r is Rect2 and (r as Rect2).has_point(pos):
			return true
	return false


func query_outer_paving_rects() -> Array:
	if has_layout_method("get_outer_paving_rects"):
		var r: Variant = call_layout_method("get_outer_paving_rects")
		if r is Array:
			return r as Array
	return []


func query_curb_segments(ground: Node = null) -> Array:
	if has_layout_method("get_curb_segments"):
		var r: Variant = call_layout_method("get_curb_segments")
		if r is Array:
			return r as Array
	if ground != null and ground.has_method("get_curb_segments"):
		var gr: Variant = ground.call("get_curb_segments")
		if gr is Array:
			return gr as Array
	return []


func get_building_world_collider_rect(bldg_node: Node2D) -> Rect2:
	if bldg_node == null:
		return Rect2()
	for ch in bldg_node.get_children():
		if ch is CollisionShape2D:
			var cs := ch as CollisionShape2D
			if cs.shape is RectangleShape2D:
				var sz := (cs.shape as RectangleShape2D).size
				var center := bldg_node.global_position + cs.position
				return Rect2(center - sz * 0.5, sz)
	return Rect2()


func find_scattered_prop_nodes(ysort_world: Node2D) -> Array[Node2D]:
	var props: Array[Node2D] = []
	if ysort_world == null:
		return props
	for ch in ysort_world.get_children():
		if not (ch is Node2D):
			continue
		var n := ch.name
		if n == "Player" or n == "BlanketStall" or n == "Buildings" or n == "Inspector2D":
			continue
		if n.begins_with("CrowdNPC_"):
			continue
		if ch.get_script() == TownWorldWidgets.BlanketPlacementPreview:
			continue
		if ch.get_script() == TownWorldWidgets.ShoutWaveRing:
			continue
		if n == "Props" or n == "ScatteredProps" or n == "TownProps" or n == "EnvProps":
			for sub in ch.get_children():
				if sub is Node2D:
					props.append(sub as Node2D)
		else:
			props.append(ch as Node2D)
	return props
