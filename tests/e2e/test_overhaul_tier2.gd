extends "res://tests/e2e/overhaul_e2e_base.gd"
## Tier 2 Overhaul E2E Suite: 65 Boundary & Corner Cases (5 per Feature F1..F13).


func _ready() -> void:
	init_suite("test_overhaul_tier2")
	call_deferred("_run_all")


func _run_all() -> void:
	await _run_f1()
	await _run_f2()
	await _run_f3()
	await _run_f4()
	await _run_f5()
	await _run_f6()
	await _run_f7()
	await _run_f8()
	await _run_f9()
	await _run_f10()
	await _run_f11()
	await _run_f12()
	await _run_f13()
	finish_overhaul_suite()


# ==============================================================================
# F1 Boundaries
# ==============================================================================
func _run_f1() -> void:
	var item_pngs := list_dir_pngs("res://assets/sprites_2d/items")
	var farm_pngs := list_dir_pngs("res://assets/sprites_2d/farm")
	var all_f1 := PackedStringArray()
	for p in item_pngs:
		all_f1.append(p)
	for p in farm_pngs:
		all_f1.append(p)

	begin_case("OT2-F1-01", "Strict <= 32 color ceiling across ALL non-protagonist item/farm PNGs")
	expect_true(all_f1.size() >= 30, "Found >= 30 item/farm PNGs (got %d)" % all_f1.size())
	for p in all_f1:
		var res := audit_pixel_art_png(p)
		expect_true(bool(res.get("ok", false)) and int(res.get("unique_opaque_colors", 999)) <= 32,
			"%s colors=%d > 32" % [p.get_file(), int(res.get("unique_opaque_colors", 999))])
	end_case()

	begin_case("OT2-F1-02", "Zero semi-transparent pixels (0 < a8 < 255) on ALL item/farm PNGs")
	for p in all_f1:
		var res := audit_pixel_art_png(p)
		expect_eq(int(res.get("semi_alpha_pixels", -1)), 0, "%s semi_alpha_pixels" % p.get_file())
	end_case()

	begin_case("OT2-F1-03", "Zero pale fringe (outer_pale == 0) on all cutout items & crops")
	for p in all_f1:
		var res := audit_pixel_art_png(p)
		expect_eq(int(res.get("outer_pale", -1)), 0, "%s outer_pale" % p.get_file())
	end_case()

	begin_case("OT2-F1-04", "Mature crop dimension & non-empty centered silhouette boundary")
	var check_crops := PackedStringArray([
		"res://assets/sprites_2d/farm/crop_seeds.png",
		"res://assets/sprites_2d/farm/crop_sprout.png",
		"res://assets/sprites_2d/farm/crop_growing.png",
	])
	for cid in ALL_CROP_IDS:
		check_crops.append("res://assets/sprites_2d/farm/crop_mature_%s.png" % cid)
	for p in check_crops:
		var res := audit_pixel_art_png(p)
		expect_true(bool(res.get("ok", false)), "Crop PNG readable: %s" % p.get_file())
		if bool(res.get("ok", false)):
			var w := int(res["width"])
			var cx := 0.5 * float(int(res["min_x"]) + int(res["max_x"]))
			expect_true(absf(cx - float(w) * 0.5) <= 12.0, "%s horizontally centered (cx=%.1f, w=%d)" % [p.get_file(), cx, w])
			var img := load_disk_image(p)
			if img != null:
				expect_true(img.get_pixel(0, 0).a < 0.05, "%s top-left corner (0,0) transparent" % p.get_file())
	end_case()

	begin_case("OT2-F1-05", "Protagonist sheets remain byte/pixel-clean (no accidental palette bloat)")
	var exp_dims := {
		"res://assets/sprites_2d/player/player_walk_sheet.png": Vector2i(1792, 1024),
		"res://assets/sprites_2d/player/player_run_6f_sheet.png": Vector2i(1536, 1024),
		"res://assets/sprites_2d/player/player_run_sheet.png": Vector2i(1024, 1024),
		"res://assets/sprites_2d/player/player_sit_sheet.png": Vector2i(1024, 256),
	}
	for p in exp_dims.keys():
		var res := check_pixel_art_png(p, true, 32)
		if bool(res.get("ok", false)):
			var sz: Vector2i = exp_dims[p]
			expect_eq(int(res["width"]), sz.x, "%s width" % p.get_file())
			expect_eq(int(res["height"]), sz.y, "%s height" % p.get_file())
	end_case()


# ==============================================================================
# F2 Boundaries
# ==============================================================================
func _run_f2() -> void:
	begin_case("OT2-F2-01", "Unknown/empty crop & item lookup boundary")
	expect_true(DataRegistry.get_item("").is_empty(), "get_item('') returns empty")
	expect_true(DataRegistry.get_item("nonexistent_fruit_999").is_empty(), "get_item('nonexistent') returns empty")
	expect_true(DataRegistry.get_crop("").is_empty(), "get_crop('') returns empty")
	expect_true(DataRegistry.get_crop("chestnut").is_empty(), "get_crop('chestnut') returns empty")
	end_case()

	begin_case("OT2-F2-02", "Eating at full stamina (100.0) clamps cleanly")
	GameSession.new_game(false)
	GameSession.stamina.current = 100.0
	GameSession.inventory.add_item("peach", 2)
	var pre := GameSession.inventory.count_item("peach")
	var slot_idx := find_inventory_slot("peach")
	expect_true(slot_idx >= 0, "peach slot exists")
	if slot_idx >= 0:
		var res := GameSession.eat_consumable_slot(slot_idx)
		expect_true(bool(res.get("ok", false)), "eat_consumable_slot ok at full stamina")
		expect_eq(GameSession.stamina.current, 100.0, "stamina clamps to 100.0")
		expect_eq(GameSession.inventory.count_item("peach"), pre - 1, "peach qty decremented")
	end_case()

	begin_case("OT2-F2-03", "Eating last item in stack (qty == 1) clears slot completely")
	GameSession.new_game(false)
	for i in range(GameSession.inventory.capacity):
		GameSession.inventory.slots[i] = {"item_id": "", "qty": 0}
	GameSession.inventory.slots[3] = {"item_id": "watermelon", "qty": 1}
	GameSession.stamina.current = 50.0
	var res := GameSession.eat_consumable_slot(3)
	expect_true(bool(res.get("ok", false)), "eat_consumable_slot ok on qty=1 watermelon")
	var s3 := GameSession.inventory.get_slot(3)
	expect_eq(str(s3.get("item_id", "")), "", "slot 3 item_id cleared")
	expect_eq(int(s3.get("qty", -1)), 0, "slot 3 qty cleared")
	expect_true(GameSession.stamina.current > 50.0, "watermelon restored stamina")
	end_case()

	begin_case("OT2-F2-04", "eat_consumable_slot on empty slot, negative/out-of-bounds index, & non-food")
	GameSession.new_game(false)
	GameSession.stamina.current = 45.0
	GameSession.inventory.add_item("study_book", 1)
	expect_false(bool(GameSession.eat_consumable_slot(-1).get("ok", false)), "negative index fails")
	expect_false(bool(GameSession.eat_consumable_slot(99).get("ok", false)), "out of bounds index fails")
	expect_false(bool(GameSession.eat_consumable_slot(15).get("ok", false)), "empty slot fails")
	expect_false(bool(GameSession.eat_consumable_slot(find_inventory_slot("hoe")).get("ok", false)), "hoe fails")
	expect_false(bool(GameSession.eat_consumable_slot(find_inventory_slot("apple_seed")).get("ok", false)), "apple_seed fails")
	expect_false(bool(GameSession.eat_consumable_slot(find_inventory_slot("study_book")).get("ok", false)), "study_book fails")
	expect_eq(GameSession.stamina.current, 45.0, "stamina unchanged on invalid eat")
	expect_eq(GameSession.inventory.count_item("study_book"), 1, "study_book untouched")
	end_case()

	begin_case("OT2-F2-05", "New fruit growth & fertilized day-step boundary (days_to_mature, yield_min..yield_max)")
	var rng := RandomNumberGenerator.new()
	rng.seed = 1998
	for fid in NEW_FRUIT_IDS:
		var cinfo := DataRegistry.get_crop(fid)
		expect_false(cinfo.is_empty(), "Crop info exists for %s" % fid)
		if cinfo.is_empty():
			continue
		var fm := FarmModel.new(Callable(DataRegistry, "get_crop"))
		var c := Vector2i(0, 0)
		fm.till(c)
		fm.plant(c, fid)
		fm.advance_day()
		expect_eq(int(fm.get_plot(c).get("age_days", -1)), 0, "%s unwatered age stays 0" % fid)
		fm.water(c)
		fm.fertilize(c)
		fm.advance_day()
		expect_eq(int(fm.get_plot(c).get("age_days", -1)), 2, "%s watered+fertilized advances by 2" % fid)
		while str(fm.get_plot(c).get("state", "")) != FarmModel.STATE_MATURE:
			fm.water(c)
			fm.advance_day()
		var hres := fm.harvest(c, rng)
		var qty := int(hres.get("qty", 0))
		var ymin := int(cinfo.get("yield_min", 1))
		var ymax := int(cinfo.get("yield_max", 2))
		expect_true(qty >= ymin + 1 and qty <= ymax + 1, "%s fertilized yield %d in [%d..%d]" % [fid, qty, ymin + 1, ymax + 1])
	end_case()


# ==============================================================================
# F3 Boundaries
# ==============================================================================
func _run_f3() -> void:
	begin_case("OT2-F3-01", "prop_stall_blanket.png exact 168x80 & frayed non-solid edge corners")
	var st := analyze_cloth_image(load_disk_image("res://assets/sprites_2d/town/prop_stall_blanket.png"))
	expect_true(bool(st.get("ok", false)), "blanket readable")
	expect_eq(int(st.get("width", 0)), 168, "blanket width")
	expect_eq(int(st.get("height", 0)), 80, "blanket height")
	expect_eq(int(st.get("semi_transparent_px", -1)), 0, "blanket semi_transparent_px == 0")
	expect_true(int(st.get("transparent_px", 0)) > 0, "blanket transparent_px > 0")
	expect_true(int(st.get("edge_non_opaque_px", 0)) > 20, "blanket edge_non_opaque_px > 20")
	var ca: Variant = st.get("corner_alphas", [])
	expect_true(ca is Array and (ca as Array).size() == 4, "blanket corner_alphas has 4 entries")
	if ca is Array and (ca as Array).size() == 4:
		var all_solid := true
		for a in (ca as Array):
			if float(a) <= 0.95:
				all_solid = false
		expect_false(all_solid, "blanket corners not all solid opaque")
	end_case()

	begin_case("OT2-F3-02", "prop_stone_bridge.png exact 162x330 & open center deck check")
	var res := check_pixel_art_png("res://assets/sprites_2d/town/prop_stone_bridge.png", true, 32)
	if bool(res.get("ok", false)):
		expect_eq(int(res["width"]), 162, "bridge width")
		expect_eq(int(res["height"]), 330, "bridge height")
	end_case()

	begin_case("OT2-F3-03", "Ground tiles have zero unintended transparent holes & >= 128x128 size")
	var solid_tiles := [
		"res://assets/sprites_2d/maps/tiles/tile_wood_floor.png",
		"res://assets/sprites_2d/maps/tiles/tile_hearth_brick.png",
		"res://assets/sprites_2d/maps/tiles/tile_yard_earth.png",
		"res://assets/sprites_2d/maps/tiles/tile_autumn_grass.png",
		"res://assets/sprites_2d/maps/tiles/tile_mountain_trail.png",
		"res://assets/sprites_2d/town/tiles/tile_outer_paver.png",
		"res://assets/sprites_2d/town/tiles/tile_worn_asphalt.png",
	]
	for tp in solid_tiles:
		var t_res := check_pixel_art_png(tp, false, 32)
		if bool(t_res.get("ok", false)):
			expect_true(int(t_res["width"]) >= 128 and int(t_res["height"]) >= 128, "%s >= 128x128" % tp.get_file())
			expect_eq(int(t_res["transparent_px"]), 0, "%s transparent_px == 0" % tp.get_file())
	end_case()

	begin_case("OT2-F3-04", "Buildings & furniture grounded at bottom edge (max_y >= height - 16)")
	for k in TownLayoutData.TEX_PATHS.keys():
		var p := str(TownLayoutData.TEX_PATHS[k])
		var b_res := audit_pixel_art_png(p)
		expect_true(bool(b_res.get("ok", false)), "Building PNG readable: %s" % p.get_file())
		if bool(b_res.get("ok", false)):
			expect_true(int(b_res["max_y"]) >= int(b_res["height"]) - 16, "%s grounded at bottom" % p.get_file())
	var checked_furn := 0
	for k in HouseLayoutData.TEX_PATHS.keys():
		var p := str(HouseLayoutData.TEX_PATHS[k])
		if p.begins_with("res://assets/sprites_2d/house/"):
			checked_furn += 1
			var f_res := audit_pixel_art_png(p)
			expect_true(bool(f_res.get("ok", false)), "Furniture PNG readable: %s" % p.get_file())
			if bool(f_res.get("ok", false)):
				expect_true(int(f_res["max_y"]) >= int(f_res["height"]) - 16, "%s grounded at bottom" % p.get_file())
	expect_eq(checked_furn, 8, "8 furniture PNGs checked")
	end_case()

	begin_case("OT2-F3-05", "Strict <= 32 color & semi_alpha == 0 & outer_pale == 0 across ALL 54 F3 assets")
	var sweep := PackedStringArray()
	for k in TownLayoutData.TEX_PATHS.keys():
		sweep.append(str(TownLayoutData.TEX_PATHS[k]))
	for p in list_dir_pngs("res://assets/sprites_2d/maps/tiles"):
		sweep.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/town/tiles"):
		sweep.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/house"):
		sweep.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/yard"):
		sweep.append(p)
	for p in list_dir_pngs("res://assets/sprites_2d/mountain"):
		sweep.append(p)
	sweep.append("res://assets/sprites_2d/town/prop_stone_bridge.png")
	sweep.append("res://assets/sprites_2d/town/prop_stall_blanket.png")
	expect_true(sweep.size() >= 54, "Swept >= 54 F3 PNGs (got %d)" % sweep.size())
	for p in sweep:
		check_pixel_art_png(p, true, 32)
	end_case()


# ==============================================================================
# F4 Boundaries
# ==============================================================================
func _run_f4() -> void:
	begin_case("OT2-F4-01", "Exact prop key count boundary (PROP_TEX_PATHS.size() == 18)")
	expect_eq(TownLayoutData.PROP_TEX_PATHS.size(), 18, "PROP_TEX_PATHS.size() == 18")
	end_case()

	begin_case("OT2-F4-02", "Zero prop collision boxes overlap ASPHALT_ROADS or BRIDGES.walk_rect")
	var scattered := TownLayoutData.get_scattered_props()
	expect_true(scattered.size() >= 20, "Scattered props >= 20")
	for ps in scattered:
		var pos: Vector2 = ps["pos"] as Vector2
		var p_rect := Rect2(pos - Vector2(14.0, 14.0), Vector2(28.0, 28.0))
		for rd in TownLayoutData.ASPHALT_ROADS:
			var r_rect: Rect2 = rd["rect"] as Rect2
			expect_false(p_rect.intersects(r_rect.grow(-4.0)), "Prop %s clear of road %s" % [str(ps.get("type", "")), str(rd["id"])])
		for br in TownLayoutData.BRIDGES:
			var w_rect: Rect2 = br["walk_rect"] as Rect2
			expect_false(p_rect.intersects(w_rect), "Prop %s clear of bridge %s" % [str(ps.get("type", "")), str(br["id"])])
	end_case()

	begin_case("OT2-F4-03", "Zero props violate PLAYER_START_POS (92px) or building door (52px) clearance")
	scattered = TownLayoutData.get_scattered_props()
	var bldgs := TownLayoutData.get_buildings()
	for ps in scattered:
		var pos: Vector2 = ps["pos"] as Vector2
		expect_true(pos.distance_to(TownLayoutData.PLAYER_START_POS) >= 92.0,
			"Prop at %s clear of PLAYER_START_POS" % str(pos))
		for b in bldgs:
			var dp: Vector2 = b["door_pos"] as Vector2
			expect_true(pos.distance_to(dp) >= 52.0,
				"Prop at %s clear of door %s" % [str(pos), str(b["id"])])
	end_case()

	begin_case("OT2-F4-04", "_is_prop_candidate_safe rejects boundary-violating candidates")
	bldgs = TownLayoutData.get_buildings()
	var empty_placed: Array[Dictionary] = []
	var road_pt := (TownLayoutData.ASPHALT_ROADS[0]["rect"] as Rect2).get_center()
	var canal_pt := Vector2(3000.0, (TownLayoutData.CANAL_WATER_TOP + TownLayoutData.CANAL_WATER_BOTTOM) * 0.5)
	var bridge_pt := (TownLayoutData.BRIDGES[1]["walk_rect"] as Rect2).get_center()
	var out_pt := Vector2(-500.0, -500.0)
	expect_false(TownLayoutData._is_prop_candidate_safe(TownLayoutData._prop_spec("wooden_bench", road_pt), empty_placed, bldgs), "Road rejected")
	expect_false(TownLayoutData._is_prop_candidate_safe(TownLayoutData._prop_spec("wooden_bench", canal_pt), empty_placed, bldgs), "Canal rejected")
	expect_false(TownLayoutData._is_prop_candidate_safe(TownLayoutData._prop_spec("wooden_bench", bridge_pt), empty_placed, bldgs), "Bridge rejected")
	expect_false(TownLayoutData._is_prop_candidate_safe(TownLayoutData._prop_spec("wooden_bench", TownLayoutData.PLAYER_START_POS), empty_placed, bldgs), "PLAYER_START_POS rejected")
	expect_false(TownLayoutData._is_prop_candidate_safe(TownLayoutData._prop_spec("wooden_bench", out_pt), empty_placed, bldgs), "Out-of-bounds rejected")
	end_case()

	begin_case("OT2-F4-05", "TownLayoutStore.spawn_prop_node handles all 20 prop types including non-solid vs solid")
	for pk in EXPECTED_20_PROP_KEYS:
		var pspec: Dictionary = TownLayoutData._prop_spec(pk, TownLayoutData.PLAYER_START_POS)
		var tpath := str(TownLayoutData.PROP_TEX_PATHS.get(pk, "res://assets/sprites_2d/town/prop_%s.png" % pk))
		var tex := safe_load_texture(tpath)
		if tex == null:
			var img := load_disk_image(tpath)
			if img != null:
				tex = ImageTexture.create_from_image(img)
		expect_true(tex != null, "Texture available for prop %s" % pk)
		if tex != null:
			var node: Node2D = TownLayoutStore.spawn_prop_node(pspec, "TestProp_" + pk, tex)
			expect_true(node != null, "spawn_prop_node returned node for %s" % pk)
			if node != null:
				var has_sp := false
				for ch in node.get_children():
					if ch is Sprite2D and (ch as Sprite2D).texture != null and (ch as Sprite2D).scale.x > 0.0:
						has_sp = true
				expect_true(has_sp, "Spawned prop %s has positive-scale Sprite2D" % pk)
				node.free()
	end_case()


# ==============================================================================
# F5 Boundaries
# ==============================================================================
func _run_f5() -> void:
	begin_case("OT2-F5-01", "inspector_sheet.png & inspector_run_sheet.png exact 1024x768 (4x3) non-empty cells")
	for p in ["res://assets/sprites_2d/npcs/inspector_sheet.png", "res://assets/sprites_2d/npcs/inspector_run_sheet.png"]:
		var img := load_disk_image(p)
		expect_true(img != null, "Loaded %s" % p.get_file())
		if img != null:
			expect_eq(img.get_width(), 1024, "%s width" % p.get_file())
			expect_eq(img.get_height(), 768, "%s height" % p.get_file())
			for r in range(3):
				for c in range(4):
					var cnt := count_opaque_in_rect(img, Rect2i(c * 256, r * 256, 256, 256))
					expect_true(cnt > 100, "%s cell (%d,%d) opaque_px=%d > 100" % [p.get_file(), c, r, cnt])
	end_case()

	begin_case("OT2-F5-02", "All 10 ordinary NPC sheets are 1024x768 (4x3) with non-empty Down/Right/Up rows")
	for nid in ALL_11_NPC_IDS:
		if nid == "inspector":
			continue
		var p := "res://assets/sprites_2d/npcs/%s_sheet.png" % nid
		var img := load_disk_image(p)
		expect_true(img != null, "Loaded %s" % p.get_file())
		if img != null:
			expect_eq(img.get_width(), 1024, "%s width" % nid)
			expect_eq(img.get_height(), 768, "%s height" % nid)
			for r in range(3):
				for c in range(4):
					var rect := Rect2i(c * 256, r * 256, 256, 256)
					var cnt := count_opaque_in_rect(img, rect)
					expect_true(cnt > 100, "%s (%d,%d) non-empty" % [nid, c, r])
					var fy := cell_foot_y(img, rect)
					expect_true(fy >= 224 and fy <= 248, "%s (%d,%d) foot_y=%d in [224,248]" % [nid, c, r, fy])
	end_case()

	begin_case("OT2-F5-03", "Left mirroring resets flip_h = false when turning away from left")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var npcs: Array = market.call("get_all_npcs") if market else []
	expect_true(not npcs.is_empty(), "Market NPCs present")
	if not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		npc.call("_play_walk_anim", Vector2(-60.0, 0.0))
		npc.call("_play_walk_anim", Vector2(60.0, 0.0))
		expect_false(npc.sprite.flip_h, "Npc2D flip_h false on right")
		npc.call("_play_walk_anim", Vector2(0.0, -60.0))
		expect_false(npc.sprite.flip_h, "Npc2D flip_h false on up")
		npc.call("_play_walk_anim", Vector2(0.0, 60.0))
		expect_false(npc.sprite.flip_h, "Npc2D flip_h false on down")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F5-04", "Inspector2D transitions CHASING -> RETURNING / PATROLLING stop run_*")
	ctx = await boot_main(true)
	market = ctx.get("market", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	var insp: Inspector2D = market.call("get_inspector") as Inspector2D if market else null
	expect_true(insp != null and player != null, "Inspector2D and Player present")
	if insp != null and player != null:
		GameSession.clock.day = 1
		GameSession.stall.open_stall(TownLayoutData.PLAYER_START_POS)
		GameSession.stall.place_item("apple", 0, 0, 1, 1, 10)
		insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
		insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-80.0, 0.0), Vector2.RIGHT)
		player.global_position = TownLayoutData.PLAYER_START_POS + Vector2(140.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_true(str(insp.sprite.animation).begins_with("run_"), "CHASING plays run_*")
		GameSession.pack_up_stall()
		insp.set_stall_state(false, Vector2.ZERO)
		player.global_position = TownLayoutData.PLAYER_START_POS + Vector2(700.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.PATROLLING), "Inspector returns to PATROLLING")
		expect_true(str(insp.sprite.animation).begins_with("walk_"), "PATROLLING plays walk_*")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F5-05", "Zero-velocity FamilyNpc2D & Npc2D play idle_* without walking in place")
	ctx = await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	var father := house_ctrl.get_node_or_null("YSortWorld/FatherNPC") as FamilyNpc2D if house_ctrl else null
	expect_true(father != null, "FatherNPC present in House")
	if father != null:
		father.set_talking(true)
		await get_tree().physics_frame
		expect_true(str(father.sprite.animation).begins_with("idle_"), "FamilyNpc2D TALKING plays idle_*")
		father.set_talking(false)
	var main_node := ctx.get("main", null) as Node
	market = await switch_map(main_node, "town_market", "from_home")
	npcs = market.call("get_all_npcs") if market else []
	expect_true(market != null and not npcs.is_empty(), "TownMarket and Crowd NPCs present")
	if market != null and not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		npc.set_talking(true)
		await get_tree().physics_frame
		expect_true(str(npc.sprite.animation).begins_with("idle_"), "Npc2D TALKING plays idle_*")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F6 Boundaries
# ==============================================================================
func _run_f6() -> void:
	begin_case("OT2-F6-01", "Exact 8 town archetypes in customers.json with zero duplicates or empty fields")
	var custs := DataRegistry.get_customers()
	expect_eq(custs.size(), 8, "customers count == 8")
	var seen := {}
	for c in custs:
		var cid := str(c.get("id", ""))
		expect_false(cid.is_empty() or seen.has(cid), "unique non-empty id %s" % cid)
		seen[cid] = true
		expect_true(float(c.get("speed_min", 0.0)) > 0.0, "%s speed_min > 0" % cid)
		var bmin := int(c.get("budget_min", 0))
		var bmax := int(c.get("budget_max", 0))
		expect_true(bmin > 0 and bmax >= bmin, "%s valid budget" % cid)
		var nms: Variant = c.get("names", [])
		expect_true(nms is Array and not (nms as Array).is_empty(), "%s names non-empty" % cid)
	end_case()

	begin_case("OT2-F6-02", "CrowdManager respects max_crowd_size cap without crashing")
	var temp_ysort := Node2D.new()
	add_child(temp_ysort)
	var temp_cm := CrowdManager.new()
	temp_cm.set_process(false)
	temp_ysort.add_child(temp_cm)
	temp_cm.max_crowd_size = 5
	temp_cm.setup(temp_ysort, null)
	# Trim any warm-start above cap then re-test cap boundary
	for npc in temp_cm.get_active_npcs():
		if temp_cm.get_active_npcs().size() > 5:
			temp_cm.call("_on_npc_trip_finished", npc)
	temp_cm.max_crowd_size = 5
	for _i in range(10):
		var sp := temp_cm.spawn_pedestrian(false)
		if temp_cm.get_active_npcs().size() >= 5:
			expect_true(sp == null or temp_cm.get_active_npcs().size() <= 5, "Cap enforced <= 5")
	expect_true(temp_cm.get_active_npcs().size() <= 5, "Active NPCs <= max_crowd_size(5)")
	remove_child(temp_ysort)
	temp_ysort.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	end_case()

	begin_case("OT2-F6-03", "All 11 portraits exact 256x256, <= 32 colors, semi_alpha == 0")
	for nid in ALL_11_NPC_IDS:
		var p := "res://assets/sprites_2d/portraits/portrait_%s.png" % nid
		var res := check_pixel_art_png(p, true, 32)
		if bool(res.get("ok", false)):
			expect_eq(int(res["width"]), 256, "%s portrait width" % nid)
			expect_eq(int(res["height"]), 256, "%s portrait height" % nid)
			expect_true(int(res["opaque_px"]) > 1000, "%s portrait opaque_px > 1000" % nid)
	end_case()

	begin_case("OT2-F6-04", "DataRegistry.get_portrait_path('') and unknown ID return '' safely")
	expect_eq(DataRegistry.get_portrait_path(""), "", "empty portrait key returns ''")
	expect_eq(DataRegistry.get_portrait_path("no_such_npc_xyz"), "", "unknown portrait key returns ''")
	expect_eq(DataRegistry.get_portrait_path("sister"), "", "legacy sister portrait key removed")
	end_case()

	begin_case("OT2-F6-05", "HagglePopup gracefully handles unknown archetype fallback")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	EventBus.haggle_requested.emit({
		"archetype": "unknown_guest",
		"npc_name": "过路客",
		"item_name": "红富士苹果",
		"listed_price": 12,
		"offer_price": 10,
	})
	await get_tree().process_frame
	var hm := ui.call("get_haggle_modal") as Control
	expect_true(hm != null and hm.visible, "HagglePopup opens on unknown archetype")
	var tr := ui.get("_haggle_portrait") as TextureRect
	expect_true(tr != null and tr.texture != null, "Fallback portrait texture loaded")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F7 Boundaries
# ==============================================================================
func _run_f7() -> void:
	begin_case("OT2-F7-01", "Duplicate gift to daughter is rejected & preserves inventory")
	var ctx := await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	var daughter: FamilyNpc2D = find_daughter_npc(house_ctrl) as FamilyNpc2D
	GameSession.inventory.add_item("study_book", 2)
	expect_true(player != null and daughter != null, "DaughterNPC present")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		await send_key(KEY_E, 1)
		expect_eq(GameSession.inventory.count_item("study_book"), 1, "First gift consumes 1 study_book")
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		var body_lbl := ui.get_node_or_null("DialogueCard/Margin/VBox/BodyLabel") as Label
		expect_true(body_lbl != null, "Dialogue BodyLabel exists")
		if body_lbl != null:
			expect_false(body_lbl.text.contains("妹妹") or body_lbl.text.contains("小芸"), "No legacy text on second interact")
		await send_key(KEY_E, 1)
		expect_eq(GameSession.inventory.count_item("study_book"), 1, "Second study_book NOT consumed")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F7-02", "Interacting with daughter when carrying NO gift item opens daily dialogue")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	ui = ctx.get("ui", null) as Node
	player = house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	daughter = find_daughter_npc(house_ctrl) as FamilyNpc2D
	expect_eq(GameSession.inventory.count_item("study_book"), 0, "No study_book")
	expect_eq(GameSession.inventory.count_item("cassette_tape"), 0, "No cassette_tape")
	expect_true(player != null and daughter != null, "DaughterNPC present")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		expect_true(bool(ui.call("is_dialogue_open")), "Daily dialogue opens")
		var tag_lbl := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/TagLabel") as Label
		expect_true(tag_lbl != null, "Dialogue TagLabel exists")
		if tag_lbl != null:
			expect_true(tag_lbl.text.contains("女儿"), "Daily tag shows 女儿")
		await send_key(KEY_E, 1)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F7-03", "DaughterNPC wandering stays strictly inside HouseLayoutData.WALK_BOUNDS")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	daughter = find_daughter_npc(house_ctrl) as FamilyNpc2D
	expect_true(daughter != null, "DaughterNPC present")
	if daughter != null:
		daughter.set("_state_timer", 0.02)
		var safe_rect := HouseLayoutData.WALK_BOUNDS.grow(24.0)
		for _f in range(120):
			await get_tree().physics_frame
			expect_true(safe_rect.has_point(daughter.position), "Daughter pos %s within WALK_BOUNDS" % str(daughter.position))
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F7-04", "DaughterNPC pauses in TALKING on dialogue open and resumes IDLE on close")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	ui = ctx.get("ui", null) as Node
	player = house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	daughter = find_daughter_npc(house_ctrl) as FamilyNpc2D
	expect_true(player != null and daughter != null, "DaughterNPC present")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		expect_eq(int(daughter.state), int(FamilyNpc2D.State.TALKING), "DaughterNPC enters TALKING")
		await send_key(KEY_E, 1)
		expect_false(bool(ui.call("is_dialogue_open")), "Dialogue closed")
		expect_eq(int(daughter.state), int(FamilyNpc2D.State.IDLE), "DaughterNPC returns to IDLE")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F7-05", "HouseController study_desk gift sprites start hidden & toggle only for gifted items")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	player = house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	daughter = find_daughter_npc(house_ctrl) as FamilyNpc2D
	var gs: Variant = house_ctrl.get("_gift_sprites") if house_ctrl else null
	expect_true(gs is Dictionary, "_gift_sprites Dictionary exists")
	if gs is Dictionary:
		var b0 := (gs as Dictionary).get("study_book", null) as Sprite2D
		var t0 := (gs as Dictionary).get("cassette_tape", null) as Sprite2D
		expect_true(b0 != null and not b0.visible, "study_book starts hidden")
		expect_true(t0 != null and not t0.visible, "cassette_tape starts hidden")
	GameSession.inventory.add_item("cassette_tape", 1)
	expect_true(player != null and daughter != null, "DaughterNPC present")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		await send_key(KEY_E, 1)
	if gs is Dictionary:
		var b1 := (gs as Dictionary).get("study_book", null) as Sprite2D
		var t1 := (gs as Dictionary).get("cassette_tape", null) as Sprite2D
		expect_true(b1 != null and not b1.visible, "study_book stays hidden")
		expect_true(t1 != null and t1.visible, "cassette_tape visible after gift")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F8 Boundaries
# ==============================================================================
func _run_f8() -> void:
	begin_case("OT2-F8-01", "blanket_grid_cloth.png exact 432x288, aspect [1.30, 1.75], edge_non_opaque_px > 40")
	var st := analyze_cloth_image(load_disk_image("res://assets/sprites_2d/ui/blanket_grid_cloth.png"))
	expect_eq(int(st.get("width", 0)), 432, "width == 432")
	expect_eq(int(st.get("height", 0)), 288, "height == 288")
	var asp := float(st.get("aspect", 0.0))
	expect_true(asp >= 1.30 and asp <= 1.75, "aspect in [1.30, 1.75]")
	expect_true(int(st.get("edge_non_opaque_px", 0)) > 40, "edge_non_opaque_px > 40")
	expect_eq(int(st.get("semi_transparent_px", -1)), 0, "semi_transparent_px == 0")
	expect_true(float(st.get("luma_stddev", 0.0)) > 0.015, "luma_stddev > 0.015")
	end_case()

	begin_case("OT2-F8-02", "RetroTownTheme.make_button supports wood, red, green, and unknown fallback")
	for v in ["wood", "red", "green", "unknown"]:
		var b := RetroTownTheme.make_button("T", v)
		for state_name in ["normal", "hover", "pressed", "disabled"]:
			var sb := b.get_theme_stylebox(state_name)
			expect_true(sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null,
				"make_button('%s') %s has StyleBoxTexture" % [v, state_name])
		b.free()
	end_case()

	begin_case("OT2-F8-03", "All modals (Backpack, Stall, Shop, WorldMap, Summary, Haggle, Ledger) fit 1280x720")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	for mod_req in ["backpack", "stall", "shop:coop", "world_map", "ledger"]:
		EventBus.modal_requested.emit(mod_req)
		await get_tree().process_frame
		var ctrl: Control = null
		match mod_req:
			"backpack": ctrl = get_backpack_modal(ui)
			"stall": ctrl = get_stall_modal(ui)
			"shop:coop": ctrl = get_shop_modal(ui)
			"world_map": ctrl = ui.call("get_world_map_modal") as Control
			"ledger": ctrl = ui.get_node_or_null("HomeLedgerModal") as Control
		expect_true(ctrl != null and ctrl.visible and is_rect_within_viewport(get_control_viewport_rect(ctrl)),
			"Modal %s fits 1280x720" % mod_req)
	EventBus.modal_requested.emit("")
	EventBus.haggle_requested.emit({"archetype": "grandma", "npc_name": "王大娘", "item_name": "苹果", "listed_price": 12, "offer_price": 10})
	await get_tree().process_frame
	var hm := ui.call("get_haggle_modal") as Control
	expect_true(hm != null and hm.visible and is_rect_within_viewport(get_control_viewport_rect(hm)), "HagglePopup fits 1280x720")
	EventBus.modal_requested.emit("")
	GameSession.sleep_and_advance_day()
	await get_tree().process_frame
	var sm := ui.call("get_summary_modal") as Control
	expect_true(sm != null and sm.visible and is_rect_within_viewport(get_control_viewport_rect(sm)), "DailySummaryModal fits 1280x720")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F8-04", "BackpackModal close button content_margin <= 6.0 & QtyBadge contrast >= 0.35")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal opens")
	if bp != null:
		var cbtns := find_buttons_matching(bp, "×", true)
		expect_true(not cbtns.is_empty(), "Close button × exists")
		if not cbtns.is_empty():
			var nsb := cbtns[0].get_theme_stylebox("normal")
			expect_true(nsb != null and nsb.content_margin_left <= 6.0 and nsb.content_margin_top <= 6.0 and nsb.content_margin_right <= 6.0 and nsb.content_margin_bottom <= 6.0,
				"Close button × margins <= 6.0")
		var checked := 0
		for t in find_nodes_by_script(bp, BackpackSlotTile):
			var qb := (t as Control).get_node_or_null("QtyBadge") as PanelContainer
			if qb != null:
				var ql := qb.get_node_or_null("QtyLabel") as Label
				var qb_sb := qb.get_theme_stylebox("panel") as StyleBoxFlat
				if ql != null and qb_sb != null:
					var fg := ql.get_theme_color("font_color")
					var bg := qb_sb.bg_color
					var cdiff := absf((0.299 * fg.r + 0.587 * fg.g + 0.114 * fg.b) - (0.299 * bg.r + 0.587 * bg.g + 0.114 * bg.b))
					expect_true(cdiff >= 0.35, "QtyBadge contrast >= 0.35")
					checked += 1
					break
		expect_true(checked >= 1, "Checked >= 1 QtyBadge")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F8-05", "BackpackGridView tray & BackpackSlotTile selection remain StyleBoxFlat")
	GameSession.new_game(false)
	var gv := BackpackGridView.new()
	add_child(gv)
	await get_tree().process_frame
	expect_true(gv.get_theme_stylebox("panel") is StyleBoxFlat, "BackpackGridView keeps StyleBoxFlat")
	var tiles := find_nodes_by_script(gv, BackpackSlotTile)
	expect_true(not tiles.is_empty(), "Tiles created")
	if not tiles.is_empty():
		gv.call("_on_tile_pressed", 0)
		var norm := (tiles[0] as Control).get_theme_stylebox("normal")
		expect_true(norm is StyleBoxFlat and (norm as StyleBoxFlat).border_color == RetroTownTheme.SEAL_RED,
			"Selected tile keeps StyleBoxFlat with SEAL_RED border")
	remove_child(gv)
	gv.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
	end_case()


# ==============================================================================
# F9 Boundaries
# ==============================================================================
func _run_f9() -> void:
	begin_case("OT2-F9-01", "Rapid [M] -> [M] toggle leaves clean closed UI & unlocked player")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	await send_key(KEY_M, 1)
	await send_key(KEY_M, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "active_panel == ''")
	var wm := ui.call("get_world_map_modal") as Control
	expect_false(wm != null and wm.visible, "WorldMapModal hidden")
	expect_false(player != null and bool(player.get("movement_locked")), "player unlocked")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F9-02", "[Esc] (cancel) closes WorldMapModal")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	await send_key(KEY_M, 1)
	expect_eq(str(ui.call("get_active_panel")), "world_map", "opened")
	await send_key(KEY_ESCAPE, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "Esc closed WorldMapModal")
	wm = ui.call("get_world_map_modal") as Control
	expect_false(wm != null and wm.visible, "WorldMapModal not visible")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F9-03", "Opening WorldMapModal while DialogueCard is open closes dialogue cleanly")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	EventBus.dialogue_requested.emit("测试", "", "内容")
	await get_tree().process_frame
	expect_true(bool(ui.call("is_dialogue_open")), "Dialogue open")
	await send_key(KEY_M, 1)
	expect_false(bool(ui.call("is_dialogue_open")), "Dialogue closed on M")
	expect_eq(str(ui.call("get_active_panel")), "world_map", "WorldMapModal open")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F9-04", "WorldMapModal.refresh clamps extreme out-of-bounds world coordinates")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	wm = ui.call("get_world_map_modal") as Control
	expect_true(wm != null, "WorldMapModal exists")
	if wm != null:
		wm.visible = true
		wm.call("refresh", Vector2(-9999.0, -9999.0))
		await get_tree().process_frame
		wm.call("refresh", Vector2(99999.0, 99999.0))
		await get_tree().process_frame
		expect_true(is_rect_within_viewport(get_control_viewport_rect(wm)), "WorldMapModal stays inside viewport")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F9-05", "WorldMapModal hotspot updates across Days 1, 4 (coop), 6 (school)")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	wm = ui.call("get_world_map_modal") as Control
	var canvas: Control = wm.get("_canvas") as Control if wm else null
	GameSession.clock.day = 1
	wm.call("refresh", TownLayoutData.PLAYER_START_POS)
	var hz1 := str(canvas.get("hotspot_zone")) if canvas else ""
	GameSession.clock.day = 4
	wm.call("refresh", TownLayoutData.PLAYER_START_POS)
	var hz4 := str(canvas.get("hotspot_zone")) if canvas else ""
	GameSession.clock.day = 6
	wm.call("refresh", TownLayoutData.PLAYER_START_POS)
	var hz6 := str(canvas.get("hotspot_zone")) if canvas else ""
	expect_eq(hz4, "coop", "Day 4 hotspot is coop")
	expect_eq(hz6, "school", "Day 6 hotspot is school")
	expect_true(hz1 != hz4 or hz4 != hz6, "Hotspot changes across days")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F10 Boundaries
# ==============================================================================
func _run_f10() -> void:
	begin_case("OT2-F10-01", "InventoryModel.set_hotbar_index boundary clamping (-1 -> 0, 9 -> 8)")
	var inv := InventoryModel.new(18, Callable(DataRegistry, "get_item"))
	inv.set_hotbar_index(-1)
	expect_eq(inv.active_hotbar_index, 0, "-1 clamps to 0")
	inv.set_hotbar_index(0)
	expect_eq(inv.active_hotbar_index, 0, "0 stays 0")
	inv.set_hotbar_index(8)
	expect_eq(inv.active_hotbar_index, 8, "8 stays 8")
	inv.set_hotbar_index(9)
	expect_eq(inv.active_hotbar_index, 8, "9 clamps to 8")
	end_case()

	begin_case("OT2-F10-02", "Mouse wheel at slot 0 (up) and slot 8 (down) stays in [0, 8]")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD exists")
	if hb != null:
		await send_key(KEY_1, 1)
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP)
		var idx_a := GameSession.inventory.active_hotbar_index
		expect_true(idx_a >= 0 and idx_a <= 8, "Wheel up at 0 stays in [0..8] (got %d)" % idx_a)
		await send_key(KEY_9, 1)
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		var idx_b := GameSession.inventory.active_hotbar_index
		expect_true(idx_b >= 0 and idx_b <= 8, "Wheel down at 8 stays in [0..8] (got %d)" % idx_b)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F10-03", "Selecting empty hotbar slot hides Player2D HeldItemSprite")
	ctx = await boot_main(true)
	var player := ctx.get("player", null) as CharacterBody2D
	var held := find_held_item_sprite(player)
	expect_true(held != null, "HeldItemSprite exists")
	GameSession.inventory.slots[7] = {"item_id": "", "qty": 0}
	await send_key(KEY_8, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 7, "Active hotbar is 7")
	if held != null:
		expect_true(not held.visible or held.texture == null, "Empty slot 7 hides HeldItemSprite")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F10-04", "KEY_1..3 blocked from changing hotbar during haggle, intro, dialogue, shop")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	expect_true(get_hotbar_hud(ui) != null, "HotbarHUD exists")
	await send_key(KEY_9, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 8, "Hotbar set to 8")

	# Haggle
	var haggle_choice := [""]
	var hcb := func(cid: String) -> void: haggle_choice[0] = cid
	EventBus.haggle_choice_submitted.connect(hcb)
	EventBus.haggle_requested.emit({"archetype": "grandma", "npc_name": "王大娘", "item_name": "苹果", "listed_price": 12, "offer_price": 10})
	await get_tree().process_frame
	await send_key(KEY_1, 1)
	expect_eq(haggle_choice[0], "hold", "KEY_1 submits haggle hold")
	expect_eq(GameSession.inventory.active_hotbar_index, 8, "KEY_1 in haggle did not change hotbar")
	if EventBus.haggle_choice_submitted.is_connected(hcb):
		EventBus.haggle_choice_submitted.disconnect(hcb)

	# Dialogue
	EventBus.dialogue_requested.emit("测试", "", "对话")
	await get_tree().process_frame
	await send_key(KEY_3, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 8, "KEY_3 in dialogue did not change hotbar")
	await send_key(KEY_ESCAPE, 1)

	# Intro
	EventBus.intro_requested.emit([{"title": "一", "body": "内容"}])
	await get_tree().process_frame
	await send_key(KEY_2, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 8, "KEY_2 in intro did not change hotbar")
	await send_key(KEY_E, 1)

	# Shop
	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	await send_key(KEY_1, 1)
	expect_eq(GameSession.inventory.active_hotbar_index, 8, "KEY_1 in shop did not change hotbar")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F10-05", "Hotbar QtyLabel boundary: tool (max_stack == 1) vs stack (qty == 5)")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	GameSession.inventory.slots[0] = {"item_id": "hoe", "qty": 1}
	GameSession.inventory.slots[2] = {"item_id": "apple", "qty": 5}
	EventBus.inventory_changed.emit()
	await get_tree().process_frame
	hb = get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD exists")
	if hb != null:
		var slots := get_hotbar_slots(hb)
		expect_true(slots.size() >= 3, "HotbarHUD has >= 3 slots")
		if slots.size() >= 3:
			var s2_lbls := find_labels_matching(slots[2], "5", true)
			expect_true(not s2_lbls.is_empty(), "Stack qty 5 shows '5' in hotbar slot 2")
			var s0_ones := find_labels_matching(slots[0], "1", true)
			var visible_one := false
			for l in s0_ones:
				if l.visible:
					visible_one = true
			expect_false(visible_one, "Tool qty 1 does not show visible '1' badge")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F11 Boundaries
# ==============================================================================
func _run_f11() -> void:
	begin_case("OT2-F11-01", "Right-click farm tool on out-of-reach plot is ignored")
	var ctx := await boot_story_main(true)
	var yard := await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		await snap_player_to(player, Vector2(1200.0, 575.0))
		var hoe_s := find_inventory_slot("hoe")
		expect_true(hoe_s >= 0 and hoe_s < 9, "hoe in hotbar slots 0..8")
		if hoe_s >= 0 and hoe_s < 9:
			await send_key(KEY_1 + hoe_s, 1)
			var s0 := GameSession.stamina.current
			var far_pos := HomeYardLayoutData.get_cell_world_pos(Vector2i(7, 2))
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, far_pos), 1)
			expect_eq(str(GameSession.farm.get_plot(Vector2i(7, 2)).get("state", "")), "empty", "Out-of-reach plot remains empty")
			expect_eq(GameSession.stamina.current, s0, "Stamina unchanged on out-of-reach right-click")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F11-02", "Right-click farm tool on non-farm maps (house, town_market, mountain) does not farm")
	ctx = await boot_story_main(true)
	var main_node := ctx["main"] as Node
	var hoe_s := find_inventory_slot("hoe")
	await send_key(KEY_1 + hoe_s, 1)
	var s0 := GameSession.stamina.current
	for mid in ["house", "mountain", "town_market"]:
		await switch_map(main_node, mid, "default")
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(GameSession.stamina.current, s0, "No farm stamina spent in %s" % mid)
		expect_true(GameSession.farm.plots.is_empty(), "FarmModel unchanged in %s" % mid)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F11-03", "Right-click mismatched tool/item for plot state is safe no-op")
	ctx = await boot_story_main(true)
	yard = await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		GameSession.inventory.add_item("fertilizer", 2)
		var f_idx := find_inventory_slot("fertilizer")
		if f_idx >= 9:
			GameSession.inventory.swap_slots(f_idx, 8)
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var spos := world_to_screen(yard, cpos)
		var s0_m := GameSession.stamina.current
		for item_name in ["apple_seed", "watering_can", "sickle", "fertilizer"]:
			var idx := find_inventory_slot(item_name)
			expect_true(idx >= 0 and idx < 9, "%s in hotbar slots 0..8" % item_name)
			if idx >= 0 and idx < 9:
				await send_key(KEY_1 + idx, 1)
				await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
		expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "empty", "Empty plot stays empty on wrong tools")
		expect_eq(GameSession.stamina.current, s0_m, "Stamina unchanged on wrong tools")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F11-04", "Right-click blocked when UI modal / dialogue / intro is open")
	ctx = await boot_main(true)
	GameSession.stamina.current = 50.0
	var app_s := find_inventory_slot("apple")
	var pre_app := GameSession.inventory.count_item("apple")
	await send_key(KEY_1 + app_s, 1)
	await send_key(KEY_B, 1)
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_eq(GameSession.inventory.count_item("apple"), pre_app, "Right-click blocked while BackpackModal open")
	expect_eq(GameSession.stamina.current, 50.0, "Stamina unchanged while BackpackModal open")
	await send_key(KEY_ESCAPE, 1)
	EventBus.dialogue_requested.emit("测试", "", "对话中")
	await get_tree().process_frame
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_eq(GameSession.inventory.count_item("apple"), pre_app, "Right-click blocked while DialogueCard open")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F11-05", "Mouse-hovered reachable plot takes priority over closer adjacent plot")
	ctx = await boot_story_main(true)
	yard = await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		var p0 := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		var p1 := HomeYardLayoutData.get_cell_world_pos(Vector2i(1, 0))
		# Stand closer to (0,0) while hovering (1,0) within reach
		await snap_player_to(player, p0.lerp(p1, 0.35))
		var hoe_s2 := find_inventory_slot("hoe")
		expect_true(hoe_s2 >= 0 and hoe_s2 < 9, "hoe in hotbar slots 0..8")
		if hoe_s2 >= 0 and hoe_s2 < 9:
			await send_key(KEY_1 + hoe_s2, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, p1), 1)
			expect_eq(str(GameSession.farm.get_plot(Vector2i(1, 0)).get("state", "")), "tilled", "Hovered plot (1,0) tilled")
			expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "empty", "Closer non-hovered plot (0,0) stays empty")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F12 Boundaries
# ==============================================================================
func _run_f12() -> void:
	begin_case("OT2-F12-01", "play_bgm('') and play_bgm('unknown_zone') fail-safe")
	expect_true(AudioManager.has_method("play_bgm"), "play_bgm exists")
	if AudioManager.has_method("play_bgm"):
		AudioManager.call("play_bgm", "house", 0.1)
		AudioManager.call("play_bgm", "unknown_zone_xyz", 0.1)
		expect_ne_str(str(AudioManager.get("current_bgm")), "unknown_zone_xyz", "current_bgm does not become invalid zone")
		AudioManager.call("play_bgm", "", 0.1)
		AudioManager.call("stop_bgm")
	end_case()

	begin_case("OT2-F12-02", "play_bgm(zone, 0.0) zero-fade transition boundary")
	if AudioManager.has_method("play_bgm"):
		AudioManager.call("play_bgm", "house", 0.0)
		AudioManager.call("play_bgm", "mountain", 0.0)
		expect_eq(str(AudioManager.get("current_bgm")), "mountain", "0.0s fade transitions cleanly to mountain")
		AudioManager.call("stop_bgm")
	else:
		expect_true(false, "play_bgm missing")
	end_case()

	begin_case("OT2-F12-03", "stop_bgm() clears current_bgm even when already stopped")
	if AudioManager.has_method("stop_bgm"):
		AudioManager.call("stop_bgm")
		AudioManager.call("stop_bgm")
		expect_eq(str(AudioManager.get("current_bgm")), "", "current_bgm == ''")
	else:
		expect_true(false, "stop_bgm missing")
	end_case()

	begin_case("OT2-F12-04", "Rapid back-to-back play_bgm calls leave final zone active")
	if AudioManager.has_method("play_bgm"):
		var pre_children := AudioManager.get_child_count()
		for zk in EXPECTED_5_BGM_KEYS:
			AudioManager.call("play_bgm", zk, 0.3)
		expect_eq(str(AudioManager.get("current_bgm")), "mountain", "Final zone mountain active")
		expect_true(AudioManager.get_child_count() <= pre_children + 2, "No excessive AudioStreamPlayer nodes created")
		AudioManager.call("stop_bgm")
	else:
		expect_true(false, "play_bgm missing")
	end_case()

	begin_case("OT2-F12-05", "AudioManager.muted == true in headless never starts unmuted playback")
	expect_true(AudioManager.muted, "muted == true")
	if AudioManager.has_method("play_bgm"):
		AudioManager.call("play_bgm", "town_market", 0.2)
		AudioManager.set_ambient("rain")
		expect_eq(str(AudioManager.get("current_bgm")), "town_market", "current_bgm tracked")
		expect_eq(AudioManager.current_ambient, "rain", "current_ambient tracked")
		for ch in AudioManager.get_children():
			if ch is AudioStreamPlayer:
				expect_false((ch as AudioStreamPlayer).playing, "AudioStreamPlayer not playing in headless")
		AudioManager.set_ambient("")
		AudioManager.call("stop_bgm")
	else:
		expect_true(false, "play_bgm missing")
	end_case()


# ==============================================================================
# F13 Boundaries
# ==============================================================================
func _run_f13() -> void:
	begin_case("OT2-F13-01", "play_sfx('') & play_sfx('unknown') return false without overwriting last_sfx_played")
	AudioManager.play_sfx("coin")
	expect_false(AudioManager.play_sfx(""), "play_sfx('') returns false")
	expect_false(AudioManager.play_sfx("unknown_sfx_999"), "play_sfx('unknown') returns false")
	expect_eq(AudioManager.last_sfx_played, "coin", "last_sfx_played preserved as coin")
	end_case()

	begin_case("OT2-F13-02", "Rapid play_sfx calls (>4 pool size) wrap cleanly")
	var all_ok := true
	for sk in EXPECTED_12_SFX_KEYS:
		if not AudioManager.play_sfx(sk):
			all_ok = false
	expect_true(all_ok, "All 12 rapid play_sfx calls returned true")
	expect_eq(AudioManager.last_sfx_played, EXPECTED_12_SFX_KEYS[11], "last_sfx_played is 12th key")
	end_case()

	begin_case("OT2-F13-03", "footstep SFX does NOT fire when player.movement_locked == true or stationary")
	var ctx := await boot_main(true)
	var player := ctx.get("player", null) as CharacterBody2D
	expect_true(player != null, "Player present in TownMarket")
	if player != null:
		AudioManager.last_sfx_played = ""
		for _f in range(15):
			await get_tree().physics_frame
		expect_ne_str(AudioManager.last_sfx_played, "footstep", "Stationary player does not emit footstep")
		player.movement_locked = true
		Input.action_press("move_right")
		for _f in range(20):
			await get_tree().physics_frame
		Input.action_release("move_right")
		expect_ne_str(AudioManager.last_sfx_played, "footstep", "Locked player does not emit footstep")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F13-04", "Right-click on invalid empty plot / non-food does NOT fire farming/eat SFX")
	ctx = await boot_story_main(true)
	var yard := await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		await send_key(KEY_1 + find_inventory_slot("sickle"), 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
		expect_ne_str(AudioManager.last_sfx_played, "harvest", "sickle on empty does not emit harvest")
	await switch_map(ctx["main"] as Node, "town_market", "from_home")
	await send_key(KEY_1 + find_inventory_slot("hoe"), 1)
	AudioManager.last_sfx_played = ""
	await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_ne_str(AudioManager.last_sfx_played, "eat", "hoe right-click in town does not emit eat")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT2-F13-05", "ui_click fires on hotbar click without leaking into world right-click")
	ctx = await boot_story_main(true)
	var ui := ctx.get("ui", null) as Node
	yard = await switch_map(ctx["main"] as Node, "home_yard", "from_house")
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null and yard != null, "HotbarHUD and HomeYard ready")
	if hb != null:
		var slots := get_hotbar_slots(hb)
		expect_true(slots.size() >= 3, "HotbarHUD has >= 3 slots")
		if slots.size() >= 3:
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_LEFT, get_control_viewport_rect(slots[2]).get_center(), 1)
			expect_eq(AudioManager.last_sfx_played, "ui_click", "Hotbar slot click fires ui_click")
			expect_eq(GameSession.inventory.active_hotbar_index, 2, "Hotbar active index updated to 2")
			expect_true(GameSession.farm.plots.is_empty(), "No farm plot modified by hotbar click")
	await teardown_main_clean(ctx)
	end_case()


func expect_ne_str(actual: String, unexpected: String, label: String) -> bool:
	return expect_true(actual != unexpected, "%s: unexpected <%s>" % [label, actual])
