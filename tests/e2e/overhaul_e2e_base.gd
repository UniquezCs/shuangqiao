extends "res://tests/e2e/e2e_harness.gd"
## Shared opaque-box E2E base harness for the "双桥镇往事" production overhaul (Tiers 1-4).
## Adds pixel-art palette/alpha/fringe audits, headless mouse/wheel simulation,
## multi-zone story boot/transition/clean teardown, and dynamic UI/asset discovery helpers.

const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")
const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")
const MountainLayoutData := preload("res://src/maps/mountain_layout_data.gd")
const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownLayoutStore := preload("res://src/town_2d/town_layout_store.gd")
const WorldMapModal := preload("res://src/ui/world_map_modal.gd")
const FarmModel := preload("res://src/domain/farm_model.gd")
const InventoryModel := preload("res://src/domain/inventory_model.gd")
const Npc2D := preload("res://src/town_2d/npc_2d.gd")
const FamilyNpc2D := preload("res://src/maps/family_npc_2d.gd")
const Inspector2D := preload("res://src/town_2d/inspector_2d.gd")
const CrowdManager := preload("res://src/town_2d/crowd_manager.gd")

const ALL_FRUIT_IDS: Array[String] = [
	"apple", "pear", "banana", "grape",
	"peach", "persimmon", "orange", "plum", "loquat", "watermelon",
]
const NEW_FRUIT_IDS: Array[String] = [
	"peach", "persimmon", "orange", "plum", "loquat", "watermelon",
]
const EXISTING_FRUIT_IDS: Array[String] = [
	"apple", "pear", "banana", "grape",
]
const VEG_IDS: Array[String] = [
	"cabbage", "tomato", "cucumber", "potato",
]
const ALL_CROP_IDS: Array[String] = [
	"apple", "pear", "banana", "grape",
	"peach", "persimmon", "orange", "plum", "loquat", "watermelon",
	"cabbage", "tomato", "cucumber", "potato",
]

const EXPECTED_20_PROP_KEYS: Array[String] = [
	"willow_tree", "osmanthus_tree", "flower_planter", "wooden_bench", "cargo_crates",
	"vintage_bicycle", "street_lamp", "stone_bollard", "mailbox", "trash_bin",
	"utility_pole", "pedicab", "notice_board", "phone_booth", "newsstand",
	"fire_hydrant", "stone_lantern", "water_pump", "ceramic_jar", "bamboo_drying_rack",
]
const NEW_12_PROP_KEYS: Array[String] = [
	"mailbox", "trash_bin", "utility_pole", "pedicab", "notice_board", "phone_booth",
	"newsstand", "fire_hydrant", "stone_lantern", "water_pump", "ceramic_jar", "bamboo_drying_rack",
]

const MALE_TOWN_NPC_IDS: Array[String] = ["worker", "youth", "elder_man", "vendor_man"]
const FEMALE_TOWN_NPC_IDS: Array[String] = ["grandma", "student", "auntie", "office_lady"]
const ALL_TOWN_NPC_IDS: Array[String] = [
	"worker", "youth", "elder_man", "vendor_man",
	"grandma", "student", "auntie", "office_lady",
]
const ALL_11_NPC_IDS: Array[String] = [
	"father", "daughter",
	"worker", "youth", "elder_man", "vendor_man",
	"grandma", "student", "auntie", "office_lady",
	"inspector",
]

const EXPECTED_12_SFX_KEYS: Array[String] = [
	"coin", "till", "water", "whistle", "packup", "abacus", "lottery",
	"eat", "plant", "harvest", "ui_click", "footstep",
]
const EXPECTED_5_BGM_KEYS: Array[String] = [
	"title", "house", "home_yard", "town_market", "mountain",
]

const OVERHAUL_ACTIONS: Array[String] = [
	"move_left", "move_right", "move_up", "move_down", "interact",
	"toggle_backpack", "reject_trade", "manage_stall", "toggle_sit",
	"shout_hawk", "toggle_map", "cancel", "sprint",
	"hotbar_1", "hotbar_2", "hotbar_3", "hotbar_4", "hotbar_5",
	"hotbar_6", "hotbar_7", "hotbar_8", "hotbar_9",
]


func release_all_overhaul_actions() -> void:
	for act in OVERHAUL_ACTIONS:
		if InputMap.has_action(act) and Input.is_action_pressed(act):
			Input.action_release(act)


func finish_overhaul_suite() -> void:
	release_all_overhaul_actions()
	finish_suite()


func boot_story_main(skip_intro: bool = true) -> Dictionary:
	release_all_overhaul_actions()
	GameSession.start_story_new_game()
	if not ResourceLoader.exists("res://scenes/main.tscn"):
		return {}
	var packed := ResourceLoader.load("res://scenes/main.tscn") as PackedScene
	if packed == null:
		return {}
	var main_node := packed.instantiate()
	add_child(main_node)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	var ui := main_node.get_node_or_null("UILayer") as Node
	if skip_intro and ui != null and ui.has_method("is_intro_open"):
		var guard := 0
		while bool(ui.call("is_intro_open")) and guard < 6:
			await send_key(KEY_E, 1)
			guard += 1
		await get_tree().process_frame
	var active_map: Node = main_node.call("get_active_map") if main_node.has_method("get_active_map") else null
	return {
		"main": main_node,
		"ui": ui,
		"map": active_map,
	}


func switch_map(main_node: Node, map_id: String, spawn_id: String = "default") -> Node:
	if main_node == null or not is_instance_valid(main_node):
		return null
	EventBus.scene_change_requested.emit(map_id, spawn_id)
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().physics_frame
	await get_tree().process_frame
	return main_node.call("get_active_map") if main_node.has_method("get_active_map") else null


func teardown_main_clean(ctx: Dictionary) -> void:
	release_all_overhaul_actions()
	EventBus.modal_requested.emit("")
	await get_tree().process_frame
	var main_node: Node = ctx.get("main", null) as Node
	if main_node != null and is_instance_valid(main_node):
		if main_node.get_parent() != null:
			main_node.get_parent().remove_child(main_node)
		main_node.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	await get_tree().process_frame
	GameSession.new_game(false)


func viewport_to_window_pos(vp_pos: Vector2) -> Vector2:
	var vp := get_viewport()
	if vp == null:
		return vp_pos
	return vp.get_screen_transform() * vp_pos


func move_mouse_to(screen_pos: Vector2) -> void:
	var win_pos := viewport_to_window_pos(screen_pos)
	Input.warp_mouse(win_pos)
	var ev := InputEventMouseMotion.new()
	ev.position = win_pos
	ev.global_position = win_pos
	Input.parse_input_event(ev)
	await get_tree().process_frame


func send_mouse_click(button_index: MouseButton, screen_pos: Vector2, hold_frames: int = 1) -> void:
	await move_mouse_to(screen_pos)
	var win_pos := viewport_to_window_pos(screen_pos)
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = button_index
	ev_down.pressed = true
	ev_down.position = win_pos
	ev_down.global_position = win_pos
	ev_down.factor = 1.0
	Input.parse_input_event(ev_down)
	for _i in range(maxi(1, hold_frames)):
		await get_tree().process_frame
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = button_index
	ev_up.pressed = false
	ev_up.position = win_pos
	ev_up.global_position = win_pos
	ev_up.factor = 1.0
	Input.parse_input_event(ev_up)
	await get_tree().process_frame
	await get_tree().process_frame


func send_mouse_wheel(button_index: MouseButton, screen_pos: Vector2 = Vector2(640.0, 680.0)) -> void:
	await move_mouse_to(screen_pos)
	var win_pos := viewport_to_window_pos(screen_pos)
	var ev_down := InputEventMouseButton.new()
	ev_down.button_index = button_index
	ev_down.pressed = true
	ev_down.position = win_pos
	ev_down.global_position = win_pos
	ev_down.factor = 1.0
	Input.parse_input_event(ev_down)
	await get_tree().process_frame
	var ev_up := InputEventMouseButton.new()
	ev_up.button_index = button_index
	ev_up.pressed = false
	ev_up.position = win_pos
	ev_up.global_position = win_pos
	ev_up.factor = 1.0
	Input.parse_input_event(ev_up)
	await get_tree().process_frame


func world_to_screen(canvas_owner: CanvasItem, world_pos: Vector2) -> Vector2:
	if canvas_owner == null or canvas_owner.get_viewport() == null:
		return Vector2(640.0, 360.0)
	return canvas_owner.get_viewport().get_canvas_transform() * world_pos


func snap_player_to(player: CharacterBody2D, pos: Vector2) -> void:
	if player == null:
		return
	player.global_position = pos
	player.reset_physics_interpolation()
	var cam := player.get_node_or_null("Camera2D") as Camera2D
	if cam != null:
		cam.reset_physics_interpolation()
		cam.reset_smoothing()
		cam.force_update_scroll()
	await get_tree().physics_frame
	player.reset_physics_interpolation()
	if cam != null:
		cam.reset_physics_interpolation()
		cam.reset_smoothing()
		cam.force_update_scroll()
	await get_tree().physics_frame
	await get_tree().process_frame


func audit_pixel_art_image(img: Image) -> Dictionary:
	if img == null or img.get_width() <= 0 or img.get_height() <= 0:
		return {"ok": false}
	var work := img
	if work.get_format() != Image.FORMAT_RGBA8:
		work = img.duplicate()
		work.convert(Image.FORMAT_RGBA8)
	var w := work.get_width()
	var h := work.get_height()
	var data: PackedByteArray = work.get_data()
	var colors: Dictionary = {}
	var semi_alpha := 0
	var opaque_px := 0
	var transparent_px := 0
	var outer_pale := 0
	var min_x := w
	var min_y := h
	var max_x := -1
	var max_y := -1

	for y in range(h):
		var row_off := y * w * 4
		for x in range(w):
			var idx := row_off + x * 4
			var a := data[idx + 3]
			if a == 0:
				transparent_px += 1
				continue
			if a < 255:
				semi_alpha += 1
			opaque_px += 1
			if x < min_x:
				min_x = x
			if x > max_x:
				max_x = x
			if y < min_y:
				min_y = y
			if y > max_y:
				max_y = y
			var r := data[idx]
			var g := data[idx + 1]
			var b := data[idx + 2]
			colors[(r << 16) | (g << 8) | b] = true
			var has_trans_nbr := (
				(x > 0 and data[idx - 1] == 0)
				or (x + 1 < w and data[idx + 7] == 0)
				or (y > 0 and data[idx - w * 4 + 3] == 0)
				or (y + 1 < h and data[idx + w * 4 + 3] == 0)
			)
			if has_trans_nbr:
				var rf := float(r)
				var gf := float(g)
				var bf := float(b)
				var luma := 0.299 * rf + 0.587 * gf + 0.114 * bf
				var chroma := maxf(rf, maxf(gf, bf)) - minf(rf, minf(gf, bf))
				var dr := rf - 255.0
				var dg := gf - 248.0
				var db := bf - 234.0
				var dist := sqrt(dr * dr + dg * dg + db * db)
				if (luma >= 182.0 and chroma <= 34.0 and dist <= 80.0) or (luma >= 205.0 and chroma <= 34.0):
					outer_pale += 1

	return {
		"ok": true,
		"width": w,
		"height": h,
		"opaque_px": opaque_px,
		"transparent_px": transparent_px,
		"unique_opaque_colors": colors.size(),
		"semi_alpha_pixels": semi_alpha,
		"outer_pale": outer_pale,
		"min_x": min_x,
		"min_y": min_y,
		"max_x": max_x,
		"max_y": max_y,
	}


func audit_pixel_art_png(res_path: String) -> Dictionary:
	var img := load_disk_image(res_path)
	if img == null:
		return {"ok": false, "path": res_path}
	var res := audit_pixel_art_image(img)
	res["path"] = res_path
	return res


func check_pixel_art_png(res_path: String, check_fringe: bool = true, max_colors: int = 32) -> Dictionary:
	var audit := audit_pixel_art_png(res_path)
	var ok_disk := bool(audit.get("ok", false))
	expect_true(ok_disk, "PNG missing or unreadable: %s" % res_path)
	if not ok_disk:
		return audit
	expect_true(int(audit.get("opaque_px", 0)) > 0, "PNG has zero opaque pixels: %s" % res_path)
	expect_true(int(audit.get("unique_opaque_colors", 999)) <= max_colors,
		"PNG %s exceeds %d colors (got %d)" % [res_path, max_colors, int(audit.get("unique_opaque_colors", 0))])
	expect_eq(int(audit.get("semi_alpha_pixels", -1)), 0,
		"PNG %s has semi-alpha pixels" % res_path)
	if check_fringe:
		expect_eq(int(audit.get("outer_pale", -1)), 0,
			"PNG %s has pale fringe pixels" % res_path)
	return audit


func safe_load_texture(res_path: String) -> Texture2D:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	var res: Variant = ResourceLoader.load(res_path)
	return res as Texture2D


func safe_load_sprite_frames(res_path: String) -> SpriteFrames:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	var res: Variant = ResourceLoader.load(res_path)
	return res as SpriteFrames


func safe_load_audio(res_path: String) -> AudioStream:
	if res_path.is_empty() or not ResourceLoader.exists(res_path):
		return null
	var res: Variant = ResourceLoader.load(res_path)
	return res as AudioStream


func get_script_const(obj_or_script: Variant, const_name: String) -> Variant:
	var sc: Script = null
	if obj_or_script is Script:
		sc = obj_or_script as Script
	elif obj_or_script is Object:
		sc = (obj_or_script as Object).get_script() as Script
	if sc == null:
		return null
	var cmap := sc.get_script_constant_map()
	if cmap.has(const_name):
		return cmap[const_name]
	return null


func has_object_property(obj: Object, prop_name: String) -> bool:
	if obj == null:
		return false
	for p in obj.get_property_list():
		if p is Dictionary and str((p as Dictionary).get("name", "")) == prop_name:
			return true
	return false


func list_dir_pngs(res_dir: String, name_filter: String = "") -> Array[String]:
	var out: Array[String] = []
	var abs_dir := ProjectSettings.globalize_path(res_dir)
	var da := DirAccess.open(abs_dir)
	if da == null:
		return out
	da.list_dir_begin()
	var fn := da.get_next()
	while not fn.is_empty():
		if not da.current_is_dir() and fn.ends_with(".png"):
			if name_filter.is_empty() or fn.to_lower().contains(name_filter.to_lower()):
				out.append(res_dir.path_join(fn))
		fn = da.get_next()
	da.list_dir_end()
	out.sort()
	return out


func is_valid_wav_file(res_path: String) -> bool:
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return false
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return false
	var sz := f.get_length()
	if sz <= 44:
		f.close()
		return false
	var hdr := f.get_buffer(12)
	f.close()
	if hdr.size() < 12:
		return false
	var riff := hdr.slice(0, 4).get_string_from_ascii()
	var wave := hdr.slice(8, 12).get_string_from_ascii()
	return riff == "RIFF" and wave == "WAVE"


func is_valid_audio_file(res_path: String) -> bool:
	if res_path.is_empty():
		return false
	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		return false
	if res_path.to_lower().ends_with(".wav"):
		return is_valid_wav_file(res_path)
	var f := FileAccess.open(abs_path, FileAccess.READ)
	if f == null:
		return false
	var sz := f.get_length()
	f.close()
	return sz > 64


func get_hotbar_hud(ui_layer: Node) -> Control:
	if ui_layer == null:
		return null
	var direct := ui_layer.get_node_or_null("HotbarHUD") as Control
	if direct != null:
		return direct
	for n in find_all_descendants(ui_layer):
		if n is Control and str(n.name).to_lower().contains("hotbar") and not str(n.name).to_lower().contains("slot"):
			return n as Control
	return null


func get_hotbar_slots(hotbar: Control) -> Array[Control]:
	var slots: Array[Control] = []
	if hotbar == null:
		return slots
	for n in find_all_descendants(hotbar):
		if n == hotbar or not (n is Control):
			continue
		var nm := str(n.name).to_lower()
		if nm.begins_with("hotbarslot") or nm.begins_with("slot_") or nm.begins_with("slot"):
			slots.append(n as Control)
	if slots.size() == 9:
		return slots
	slots.clear()
	for ch in hotbar.get_children():
		if ch is HBoxContainer or ch is GridContainer:
			for sub in ch.get_children():
				if sub is Control and (sub is Button or sub is PanelContainer):
					slots.append(sub as Control)
			if slots.size() == 9:
				return slots
			slots.clear()
	for ch in hotbar.get_children():
		if ch is Control and (ch is Button or ch is PanelContainer):
			slots.append(ch as Control)
	return slots


func find_held_item_sprite(player: Node2D) -> Sprite2D:
	if player == null:
		return null
	var direct := player.get_node_or_null("HeldItemSprite") as Sprite2D
	if direct != null:
		return direct
	for ch in player.get_children():
		if ch is Sprite2D and str(ch.name).to_lower().contains("held"):
			return ch as Sprite2D
	return null


func find_daughter_npc(house_ctrl: Node) -> Node2D:
	if house_ctrl == null:
		return null
	var ysort := house_ctrl.get_node_or_null("YSortWorld")
	if ysort == null:
		return null
	var d := ysort.get_node_or_null("DaughterNPC") as Node2D
	if d != null:
		return d
	return null


func move_father_away_from(house_ctrl: Node, avoid_pos: Vector2) -> void:
	if house_ctrl == null:
		return
	var f := house_ctrl.get_node_or_null("YSortWorld/FatherNPC") as Node2D
	if f != null and f.global_position.distance_to(avoid_pos) < 160.0:
		f.global_position = Vector2(360.0, 520.0) if avoid_pos.x > 600.0 else Vector2(1280.0, 620.0)


func collect_all_label_texts(root: Node) -> PackedStringArray:
	var out := PackedStringArray()
	for l in find_labels_matching(root, "", false):
		out.append(l.text)
	return out


func string_array_contains_any(texts: PackedStringArray, needle: String) -> bool:
	for t in texts:
		if t.contains(needle):
			return true
	return false


func discover_world_map_textures(modal: Control) -> Array[Texture2D]:
	var out: Array[Texture2D] = []
	if modal == null:
		return out
	for n in find_all_descendants(modal):
		if n is TextureRect:
			var tr := n as TextureRect
			if tr.texture != null:
				out.append(tr.texture)
		elif n is Sprite2D:
			var sp := n as Sprite2D
			if sp.texture != null:
				out.append(sp.texture)
		if n is Control:
			var ctrl := n as Control
			var sb := ctrl.get_theme_stylebox("panel")
			if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null:
				out.append((sb as StyleBoxTexture).texture)
	return out


func discover_world_map_png_paths(modal: Control) -> Array[String]:
	var paths: Array[String] = []
	var seen := {}
	for p in list_dir_pngs("res://assets/sprites_2d/ui", "map"):
		seen[p] = true
		paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/ui", "pin"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/ui", "hotspot"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/ui", "world"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/maps", "world"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/maps", "pin"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/maps", "hotspot"):
		if not seen.has(p):
			seen[p] = true
			paths.append(p)
	if modal != null:
		for tex in discover_world_map_textures(modal):
			var rp := tex.resource_path
			if (rp.begins_with("res://assets/sprites_2d/ui/") or rp.begins_with("res://assets/sprites_2d/maps/")) and rp.ends_with(".png") and not seen.has(rp):
				seen[rp] = true
				paths.append(rp)
		for rp_code in discover_world_map_code_textures(modal):
			if not seen.has(rp_code):
				seen[rp_code] = true
				paths.append(rp_code)
	return paths


func _collect_tex_paths_from_variant(val: Variant, out_seen: Dictionary) -> void:
	if val is Texture2D:
		var rp := (val as Texture2D).resource_path
		if not rp.is_empty():
			out_seen[rp] = true
	elif val is Array:
		for item in (val as Array):
			_collect_tex_paths_from_variant(item, out_seen)
	elif val is Dictionary:
		for k in (val as Dictionary).keys():
			_collect_tex_paths_from_variant((val as Dictionary)[k], out_seen)


func discover_world_map_code_textures(modal: Control) -> Array[String]:
	var seen := {}
	if modal == null:
		return []
	var nodes: Array[Node] = [modal]
	nodes.append_array(find_all_descendants(modal))
	for n in nodes:
		var sc: Script = n.get_script() as Script
		if sc != null:
			for cv in sc.get_script_constant_map().values():
				_collect_tex_paths_from_variant(cv, seen)
		for p in n.get_property_list():
			if p is Dictionary:
				var pdict := p as Dictionary
				var pname := str(pdict.get("name", ""))
				var usage := int(pdict.get("usage", 0))
				if (usage & PROPERTY_USAGE_SCRIPT_VARIABLE) != 0 and not pname.is_empty():
					_collect_tex_paths_from_variant(n.get(pname), seen)
	var out: Array[String] = []
	for k in seen.keys():
		var s := str(k)
		if (s.begins_with("res://assets/sprites_2d/ui/") or s.begins_with("res://assets/sprites_2d/maps/")) and s.ends_with(".png"):
			out.append(s)
	out.sort()
	return out


func has_world_map_draw_texture_call(modal: Control) -> bool:
	if modal == null:
		return false
	var nodes: Array[Node] = [modal]
	nodes.append_array(find_all_descendants(modal))
	for n in nodes:
		var sc: Script = n.get_script() as Script
		if sc != null:
			var src := sc.source_code
			if src.is_empty() and not sc.resource_path.is_empty():
				var abs_p := ProjectSettings.globalize_path(sc.resource_path)
				if FileAccess.file_exists(abs_p):
					src = FileAccess.get_file_as_string(abs_p)
			if src.contains("draw_texture"):
				return true
	return false


func collect_live_hotbar_texture_paths(ui_layer: Node) -> Array[String]:
	var paths: Array[String] = []
	var seen := {}
	var hb := get_hotbar_hud(ui_layer)
	if hb == null:
		return paths
	for n in find_all_descendants(hb):
		if n is TextureRect and (n as TextureRect).texture != null:
			var rp := (n as TextureRect).texture.resource_path
			if rp.begins_with("res://assets/sprites_2d/ui/") and rp.ends_with(".png") and not seen.has(rp):
				seen[rp] = true
				paths.append(rp)
		if n is Control:
			for sb_name in ["panel", "normal", "hover", "pressed", "focus", "disabled"]:
				var sb := (n as Control).get_theme_stylebox(sb_name)
				if sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null:
					var rp2 := (sb as StyleBoxTexture).texture.resource_path
					if rp2.begins_with("res://assets/sprites_2d/ui/") and rp2.ends_with(".png") and not seen.has(rp2):
						seen[rp2] = true
						paths.append(rp2)
	return paths


func discover_hotbar_png_paths(ui_layer: Node) -> Array[String]:
	var paths: Array[String] = []
	var seen := {}
	for p in list_dir_pngs("res://assets/sprites_2d/ui", "hotbar"):
		seen[p] = true
		paths.append(p)
	for rp in collect_live_hotbar_texture_paths(ui_layer):
		if not seen.has(rp):
			seen[rp] = true
			paths.append(rp)
	return paths


func backup_town_overrides() -> Dictionary:
	var ov_abs := ProjectSettings.globalize_path(TownLayoutStore.RES_OVERRIDE_PATH)
	var had := FileAccess.file_exists(ov_abs)
	var content := FileAccess.get_file_as_string(ov_abs) if had else ""
	return {"abs_path": ov_abs, "had": had, "content": content}


func restore_town_overrides(bak: Dictionary) -> void:
	TownLayoutStore.clear_overrides()
	if bool(bak.get("had", false)) and not str(bak.get("content", "")).is_empty():
		var f := FileAccess.open(str(bak["abs_path"]), FileAccess.WRITE)
		if f != null:
			f.store_string(str(bak["content"]))
			f.close()


func find_prop_nodes_in_scene(map_ctrl: Node) -> Array[Node2D]:
	var out: Array[Node2D] = []
	if map_ctrl == null:
		return out
	var props := map_ctrl.get_node_or_null("YSortWorld/Props")
	if props == null:
		return out
	for ch in props.get_children():
		if ch is Node2D:
			out.append(ch as Node2D)
	return out


func find_new_outdoor_prop_keys_in_scene(map_ctrl: Node) -> Array[String]:
	var found: Array[String] = []
	var seen := {}
	for prop_node in find_prop_nodes_in_scene(map_ctrl):
		for n in find_all_descendants(prop_node):
			if n is Sprite2D and (n as Sprite2D).texture != null:
				var rp := (n as Sprite2D).texture.resource_path
				for pk in NEW_12_PROP_KEYS:
					if rp.ends_with("/prop_%s.png" % pk) and not seen.has(pk):
						seen[pk] = true
						found.append(pk)
	return found


func count_opaque_in_rect(img: Image, rect: Rect2i) -> int:
	if img == null:
		return 0
	var work := img
	if work.get_format() != Image.FORMAT_RGBA8:
		work = img.duplicate()
		work.convert(Image.FORMAT_RGBA8)
	var w := work.get_width()
	var h := work.get_height()
	var data := work.get_data()
	var x0 := clampi(rect.position.x, 0, w)
	var y0 := clampi(rect.position.y, 0, h)
	var x1 := clampi(rect.end.x, 0, w)
	var y1 := clampi(rect.end.y, 0, h)
	var count := 0
	for y in range(y0, y1):
		var row_off := y * w * 4
		for x in range(x0, x1):
			if data[row_off + x * 4 + 3] > 25:
				count += 1
	return count


func cell_foot_y(img: Image, rect: Rect2i) -> int:
	if img == null:
		return -1
	var work := img
	if work.get_format() != Image.FORMAT_RGBA8:
		work = img.duplicate()
		work.convert(Image.FORMAT_RGBA8)
	var w := work.get_width()
	var h := work.get_height()
	var data := work.get_data()
	var x0 := clampi(rect.position.x, 0, w)
	var y0 := clampi(rect.position.y, 0, h)
	var x1 := clampi(rect.end.x, 0, w)
	var y1 := clampi(rect.end.y, 0, h)
	var max_local_y := -1
	for y in range(y0, y1):
		var row_off := y * w * 4
		for x in range(x0, x1):
			if data[row_off + x * 4 + 3] > 25:
				var ly := y - y0
				if ly > max_local_y:
					max_local_y = ly
	return max_local_y
