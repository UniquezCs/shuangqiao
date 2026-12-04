extends "res://tests/e2e/overhaul_e2e_base.gd"
## Tier 1 Overhaul E2E Suite: 65 Feature Coverage cases (5 per Feature F1..F13).

const EXISTING_24_ITEMS: Array[String] = [
	"hoe", "watering_can", "sickle", "fertilizer",
	"apple_seed", "pear_seed", "banana_seed", "grape_seed",
	"cabbage_seed", "tomato_seed", "cucumber_seed", "potato_seed",
	"apple", "pear", "banana", "grape",
	"cabbage", "tomato", "cucumber", "potato",
	"chestnut", "breakfast_bun", "study_book", "cassette_tape",
]

const EXISTING_8_CROPS: Array[String] = [
	"apple", "pear", "banana", "grape",
	"cabbage", "tomato", "cucumber", "potato",
]

const FARM_STAGE_FILES: Array[String] = [
	"res://assets/sprites_2d/farm/soil_tilled.png",
	"res://assets/sprites_2d/farm/soil_wet.png",
	"res://assets/sprites_2d/farm/crop_seeds.png",
	"res://assets/sprites_2d/farm/crop_sprout.png",
	"res://assets/sprites_2d/farm/crop_growing.png",
	"res://assets/sprites_2d/farm/crop_mature_veg.png",
	"res://assets/sprites_2d/farm/chestnut_bush.png",
]

const PROTAGONIST_SHEETS: Array[String] = [
	"res://assets/sprites_2d/player/player_walk_sheet.png",
	"res://assets/sprites_2d/player/player_run_6f_sheet.png",
	"res://assets/sprites_2d/player/player_run_sheet.png",
	"res://assets/sprites_2d/player/player_sit_sheet.png",
	"res://assets/sprites_2d/player/player_till_sheet.png",
	"res://assets/sprites_2d/player/player_water_sheet.png",
	"res://assets/sprites_2d/player/player_harvest_sheet.png",
]

const GROUND_TILE_FILES: Array[String] = [
	"res://assets/sprites_2d/maps/tiles/tile_wood_floor.png",
	"res://assets/sprites_2d/maps/tiles/tile_hearth_brick.png",
	"res://assets/sprites_2d/maps/tiles/tile_yard_earth.png",
	"res://assets/sprites_2d/maps/tiles/tile_autumn_grass.png",
	"res://assets/sprites_2d/maps/tiles/tile_mountain_trail.png",
	"res://assets/sprites_2d/town/tiles/tile_canal_wall.png",
	"res://assets/sprites_2d/town/tiles/tile_canal_water.png",
	"res://assets/sprites_2d/town/tiles/tile_organic_meadow.png",
	"res://assets/sprites_2d/town/tiles/tile_outer_paver.png",
	"res://assets/sprites_2d/town/tiles/tile_redbrick_paver.png",
	"res://assets/sprites_2d/town/tiles/tile_stone_curb.png",
	"res://assets/sprites_2d/town/tiles/tile_worn_asphalt.png",
]

const YARD_ASSET_FILES: Array[String] = [
	"res://assets/sprites_2d/yard/yard_bamboo_fence_h.png",
	"res://assets/sprites_2d/yard/yard_bamboo_fence_v.png",
	"res://assets/sprites_2d/yard/yard_chen_cottage.png",
	"res://assets/sprites_2d/yard/yard_firewood_stack.png",
	"res://assets/sprites_2d/yard/yard_laundry_rack.png",
	"res://assets/sprites_2d/yard/yard_stone_mill.png",
	"res://assets/sprites_2d/yard/yard_stone_well.png",
	"res://assets/sprites_2d/yard/yard_tool_shed.png",
	"res://assets/sprites_2d/yard/yard_water_vat.png",
]

const MOUNTAIN_ASSET_FILES: Array[String] = [
	"res://assets/sprites_2d/mountain/mtn_bamboo_clump.png",
	"res://assets/sprites_2d/mountain/mtn_chestnut_empty.png",
	"res://assets/sprites_2d/mountain/mtn_chestnut_full.png",
	"res://assets/sprites_2d/mountain/mtn_ginkgo_tree.png",
	"res://assets/sprites_2d/mountain/mtn_maple_tree.png",
	"res://assets/sprites_2d/mountain/mtn_moss_boulder.png",
	"res://assets/sprites_2d/mountain/mtn_timber_bridge.png",
	"res://assets/sprites_2d/mountain/mtn_trail_sign.png",
]


func _ready() -> void:
	init_suite("test_overhaul_tier1")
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
# F1: Unified 32-Color Item, Seed, Crop & Soil Pixel Art
# ==============================================================================
func _run_f1() -> void:
	begin_case("OT1-F1-01", "All 24 existing item icons pass 32-color pixel audit")
	for iid in EXISTING_24_ITEMS:
		var path := "res://assets/sprites_2d/items/%s.png" % iid
		check_pixel_art_png(path, true, 32)
		expect_true(safe_load_texture(path) != null, "Texture2D loads for %s" % path)
	end_case()

	begin_case("OT1-F1-02", "Farm soil & growth stage sprites pass 32-color pixel audit")
	for path in FARM_STAGE_FILES:
		check_pixel_art_png(path, true, 32)
		expect_true(safe_load_texture(path) != null, "Texture2D loads for %s" % path)
	end_case()

	begin_case("OT1-F1-03", "Existing 8 mature crop sprites pass 32-color pixel audit at 92x92")
	for cid in EXISTING_8_CROPS:
		var path := "res://assets/sprites_2d/farm/crop_mature_%s.png" % cid
		var res := check_pixel_art_png(path, true, 32)
		if bool(res.get("ok", false)):
			expect_eq(int(res["width"]), 92, "%s width" % cid)
			expect_eq(int(res["height"]), 92, "%s height" % cid)
	end_case()

	begin_case("OT1-F1-04", "Protagonist sheets remain protected & crisp")
	for path in PROTAGONIST_SHEETS:
		var max_c := 24 if (path.ends_with("player_walk_sheet.png") or path.ends_with("player_run_sheet.png") or path.ends_with("player_sit_sheet.png")) else 32
		var res := check_pixel_art_png(path, true, max_c)
		if path.ends_with("player_run_sheet.png") and bool(res.get("ok", false)):
			expect_eq(int(res["width"]), 1024, "player_run_sheet width")
			expect_eq(int(res["height"]), 1024, "player_run_sheet height")
		if path.ends_with("player_sit_sheet.png"):
			var img := load_disk_image(path)
			expect_true(img != null, "player_sit_sheet readable")
			if img != null:
				var min_y := 256
				var max_y := -1
				for y in range(mini(256, img.get_height())):
					for x in range(mini(256, img.get_width())):
						if img.get_pixel(x, y).a > 0.1:
							min_y = mini(min_y, y)
							max_y = maxi(max_y, y)
				expect_true(max_y - min_y + 1 >= 190, "player_sit_sheet col 0 height >= 190")
	end_case()

	begin_case("OT1-F1-05", "Live HomeYard & BackpackSlotTile render regenerated item/crop textures")
	var ctx := await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var ui := ctx.get("ui", null) as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	expect_true(yard != null, "HomeYard loaded")
	if yard != null:
		GameSession.farm.till(Vector2i(0, 0))
		EventBus.farm_changed.emit()
		await get_tree().process_frame
		var soil_sp := yard.get_node_or_null("FarmPlots/Plot_0_0/SoilSprite") as Sprite2D
		expect_true(soil_sp != null and soil_sp.visible and soil_sp.texture != null, "Tilled SoilSprite renders texture")
		GameSession.farm.plant(Vector2i(0, 0), "apple")
		GameSession.farm.water(Vector2i(0, 0))
		EventBus.farm_changed.emit()
		await get_tree().process_frame
		expect_true(soil_sp != null and soil_sp.texture != null and soil_sp.texture.resource_path.ends_with("soil_wet.png"), "Watered SoilSprite uses soil_wet.png")
		GameSession.farm.advance_day()
		EventBus.farm_changed.emit()
		await get_tree().process_frame
		var crop_sp := yard.get_node_or_null("YSortWorld/FarmCrops/Crop_0_0/CropSprite") as Sprite2D
		expect_true(crop_sp != null and crop_sp.visible and crop_sp.texture != null, "Mature CropSprite renders texture")
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal opens")
	if bp != null:
		var tiles := find_nodes_by_script(bp, BackpackSlotTile)
		expect_true(not tiles.is_empty(), "BackpackSlotTiles present")
		if not tiles.is_empty():
			var first_tile := tiles[0] as Control
			var icon_tr: TextureRect = null
			for d in find_all_descendants(first_tile):
				if d is TextureRect:
					icon_tr = d as TextureRect
					break
			expect_true(icon_tr != null and icon_tr.texture != null, "BackpackSlotTile renders non-null icon texture")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F2: 6 New Fruits (10 Total Fruits) & Stamina Config
# ==============================================================================
func _run_f2() -> void:
	begin_case("OT1-F2-01", "All 10 fruits + 4 veg + chestnut + 10 fruit seeds registered in items.json")
	for fid in ALL_FRUIT_IDS:
		var finfo: Dictionary = DataRegistry.get_item(fid)
		expect_false(finfo.is_empty(), "Fruit item %s registered" % fid)
		if not finfo.is_empty():
			expect_eq(str(finfo.get("category", "")), "produce", "%s category" % fid)
			var sz_raw: Variant = finfo.get("stall_size", [])
			expect_true(sz_raw is Array and (sz_raw as Array).size() == 2, "%s has valid stall_size" % fid)
			var icon_p := str(finfo.get("icon", ""))
			expect_true(not icon_p.is_empty() and FileAccess.file_exists(ProjectSettings.globalize_path(icon_p)), "%s icon exists" % fid)
		var sid := fid + "_seed"
		var sinfo: Dictionary = DataRegistry.get_item(sid)
		expect_false(sinfo.is_empty(), "Fruit seed %s registered" % sid)
		if not sinfo.is_empty():
			expect_eq(str(sinfo.get("category", "")), "seed", "%s category" % sid)
			expect_eq(str(sinfo.get("crop_id", "")), fid, "%s crop_id" % sid)
	for vid in VEG_IDS:
		expect_false(DataRegistry.get_item(vid).is_empty(), "Veg %s registered" % vid)
	expect_false(DataRegistry.get_item("chestnut").is_empty(), "chestnut registered")
	end_case()

	begin_case("OT1-F2-02", "All 6 new fruits have crisp <=32-color item, seed & mature crop sprites")
	for fid in NEW_FRUIT_IDS:
		var item_p := "res://assets/sprites_2d/items/%s.png" % fid
		var seed_p := "res://assets/sprites_2d/items/%s_seed.png" % fid
		var crop_p := "res://assets/sprites_2d/farm/crop_mature_%s.png" % fid
		check_pixel_art_png(item_p, true, 32)
		expect_true(safe_load_texture(item_p) != null, "Texture2D loads: %s" % item_p)
		check_pixel_art_png(seed_p, true, 32)
		expect_true(safe_load_texture(seed_p) != null, "Texture2D loads: %s" % seed_p)
		var cres := check_pixel_art_png(crop_p, true, 32)
		if bool(cres.get("ok", false)):
			expect_eq(int(cres["width"]), 92, "%s crop width" % fid)
			expect_eq(int(cres["height"]), 92, "%s crop height" % fid)
		expect_true(safe_load_texture(crop_p) != null, "Texture2D loads: %s" % crop_p)
	end_case()

	begin_case("OT1-F2-03", "crops.json registers all 14 crops (10 fruits + 4 vegetables)")
	for cid in ALL_CROP_IDS:
		var cinfo: Dictionary = DataRegistry.get_crop(cid)
		expect_false(cinfo.is_empty(), "Crop %s exists in crops.json" % cid)
		if not cinfo.is_empty():
			expect_eq(str(cinfo.get("seed_id", "")), cid + "_seed", "%s seed_id" % cid)
			expect_eq(str(cinfo.get("harvest_item_id", "")), cid, "%s harvest_item_id" % cid)
			expect_true(int(cinfo.get("days_to_mature", 0)) >= 1, "%s days_to_mature >= 1" % cid)
			var ymin := int(cinfo.get("yield_min", 0))
			var ymax := int(cinfo.get("yield_max", 0))
			expect_true(ymin >= 1 and ymax >= ymin, "%s valid yield range" % cid)
			var mp := str(cinfo.get("mature_sprite", ""))
			expect_true(not mp.is_empty() and FileAccess.file_exists(ProjectSettings.globalize_path(mp)), "%s mature_sprite exists" % cid)
	end_case()

	begin_case("OT1-F2-04", "All 10 fruits + breakfast_bun configure restore_stamina > 0 & restore stamina")
	var edibles: Array[String] = ["breakfast_bun"]
	edibles.append_array(ALL_FRUIT_IDS)
	for eid in edibles:
		GameSession.new_game(false)
		var info: Dictionary = DataRegistry.get_item(eid)
		var restore_amt := float(info.get("restore_stamina", 0.0))
		expect_true(restore_amt > 0.0, "%s restore_stamina > 0" % eid)
		GameSession.stamina.current = 40.0
		var before_cnt := GameSession.inventory.count_item(eid)
		GameSession.inventory.add_item(eid, 1)
		var slot_idx := find_inventory_slot(eid)
		expect_true(slot_idx >= 0, "Slot found for %s" % eid)
		if slot_idx >= 0 and restore_amt > 0.0:
			var eat_res: Dictionary = GameSession.eat_consumable_slot(slot_idx)
			expect_true(bool(eat_res.get("ok", false)), "eat_consumable_slot ok for %s" % eid)
			expect_true(absf(GameSession.stamina.current - minf(100.0, 40.0 + restore_amt)) < 0.05,
				"%s stamina restored correctly" % eid)
			expect_eq(GameSession.inventory.count_item(eid), before_cnt, "%s qty decremented by 1" % eid)
	end_case()

	begin_case("OT1-F2-05", "world.json / ShopModal & HomeYardController expose and render 6 new fruits")
	var wcfg: Dictionary = DataRegistry.get_world_config()
	var shop_cat: Array = wcfg.get("shop_catalog", []) as Array if wcfg.get("shop_catalog") is Array else []
	var whole_cat: Array = wcfg.get("wholesale_catalog", []) as Array if wcfg.get("wholesale_catalog") is Array else []
	for fid in NEW_FRUIT_IDS:
		expect_true(whole_cat.has(fid), "wholesale_catalog includes %s" % fid)
		expect_true(shop_cat.has(fid + "_seed"), "shop_catalog includes %s_seed" % fid)

	var ctx := await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var ui := ctx.get("ui", null) as Node
	await switch_map(main_node, "town_market", "from_home")
	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	await get_tree().process_frame
	var shop_m := get_shop_modal(ui)
	expect_true(shop_m != null and shop_m.visible, "ShopModal opens")
	if shop_m != null:
		var texts := collect_all_label_texts(shop_m)
		for fid in NEW_FRUIT_IDS:
			var fname := str(DataRegistry.get_item(fid).get("name", fid))
			expect_true(string_array_contains_any(texts, fname), "ShopModal lists %s (%s)" % [fid, fname])
	EventBus.modal_requested.emit("")
	await get_tree().process_frame

	var yard := await switch_map(main_node, "home_yard", "from_town")
	expect_true(yard != null, "HomeYard loaded")
	if yard != null:
		var seen_paths := {}
		for i in range(NEW_FRUIT_IDS.size()):
			var fid := NEW_FRUIT_IDS[i]
			var cell := Vector2i(i, 0)
			GameSession.farm.till(cell)
			GameSession.farm.plant(cell, fid)
			for _d in range(10):
				GameSession.farm.water(cell)
				GameSession.farm.advance_day()
		EventBus.farm_changed.emit()
		await get_tree().process_frame
		for i in range(NEW_FRUIT_IDS.size()):
			var fid := NEW_FRUIT_IDS[i]
			var sp := yard.get_node_or_null("YSortWorld/FarmCrops/Crop_%d_0/CropSprite" % i) as Sprite2D
			expect_true(sp != null and sp.visible and sp.texture != null, "Mature sprite visible for %s" % fid)
			if sp != null and sp.texture != null:
				var rp := sp.texture.resource_path
				expect_true(rp.ends_with("crop_mature_%s.png" % fid), "Crop_%d_0 uses crop_mature_%s.png (got %s)" % [i, fid, rp])
				seen_paths[rp] = true
		expect_eq(seen_paths.size(), NEW_FRUIT_IDS.size(), "All 6 new fruits have distinct mature textures")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F3: Unified 32-Color Buildings, Tiles, Furniture & Structures
# ==============================================================================
func _run_f3() -> void:
	begin_case("OT1-F3-01", "All 15 town building PNGs pass 32-color pixel audit")
	for k in TownLayoutData.TEX_PATHS.keys():
		var path := str(TownLayoutData.TEX_PATHS[k])
		check_pixel_art_png(path, true, 32)
		expect_true(safe_load_texture(path) != null, "Texture2D loads: %s" % path)
	end_case()

	begin_case("OT1-F3-02", "All 12 ground tiles (maps/tiles/* + town/tiles/*) pass 32-color pixel audit")
	for path in GROUND_TILE_FILES:
		check_pixel_art_png(path, true, 32)
		expect_true(safe_load_texture(path) != null, "Tile Texture2D loads: %s" % path)
	end_case()

	begin_case("OT1-F3-03", "All 8 indoor furniture PNGs pass 32-color pixel audit & load in House")
	var furn_paths: Array[String] = []
	for k in HouseLayoutData.TEX_PATHS.keys():
		var p := str(HouseLayoutData.TEX_PATHS[k])
		if p.begins_with("res://assets/sprites_2d/house/"):
			furn_paths.append(p)
			check_pixel_art_png(p, true, 32)
	expect_eq(furn_paths.size(), 8, "8 indoor furniture PNGs checked")
	var ctx := await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	var props_root := house_ctrl.get_node_or_null("YSortWorld/Props") if house_ctrl else null
	expect_true(props_root != null and props_root.get_child_count() >= 10, "House YSortWorld/Props renders furniture")
	if props_root != null:
		for ch in props_root.get_children():
			var found_tex := false
			for sub in ch.get_children():
				if sub is Sprite2D and (sub as Sprite2D).texture != null and (sub as Sprite2D).z_index >= 0:
					found_tex = true
			expect_true(found_tex, "House furniture %s has non-null Sprite2D texture" % ch.name)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F3-04", "All 9 yard & 8 mountain assets pass 32-color pixel audit & load in scenes")
	for path in YARD_ASSET_FILES:
		check_pixel_art_png(path, true, 32)
	for path in MOUNTAIN_ASSET_FILES:
		check_pixel_art_png(path, true, 32)
	ctx = await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var yprops := yard.get_node_or_null("YSortWorld/Props") if yard else null
	expect_true(yprops != null and yprops.get_child_count() >= 10, "HomeYard YSortWorld/Props populated")
	var mtn := await switch_map(main_node, "mountain", "from_yard")
	var mprops := mtn.get_node_or_null("YSortWorld/Props") if mtn else null
	var bush1 := mtn.get_node_or_null("YSortWorld/Bush_spot_1") if mtn else null
	expect_true(mprops != null and mprops.get_child_count() >= 10, "Mountain YSortWorld/Props populated")
	expect_true(bush1 != null, "Mountain Bush_spot_1 present")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F3-05", "prop_stone_bridge.png & prop_stall_blanket.png pass pixel audit & dimension invariants")
	var br_res := check_pixel_art_png("res://assets/sprites_2d/town/prop_stone_bridge.png", true, 32)
	if bool(br_res.get("ok", false)):
		expect_eq(int(br_res["width"]), 162, "prop_stone_bridge width")
		expect_eq(int(br_res["height"]), 330, "prop_stone_bridge height")
	var bl_path := "res://assets/sprites_2d/town/prop_stall_blanket.png"
	var bl_res := check_pixel_art_png(bl_path, true, 32)
	if bool(bl_res.get("ok", false)):
		expect_eq(int(bl_res["width"]), 336, "prop_stall_blanket width")
		expect_eq(int(bl_res["height"]), 160, "prop_stall_blanket height")
	var cloth_st := analyze_cloth_image(load_disk_image(bl_path))
	expect_true(bool(cloth_st.get("ok", false)), "analyze_cloth_image ok")
	expect_true(int(cloth_st.get("transparent_px", 0)) > 0, "Blanket has transparent px")
	expect_true(int(cloth_st.get("edge_non_opaque_px", 0)) > 20, "Blanket has frayed outer edge")
	expect_true(float(cloth_st.get("luma_stddev", 0.0)) > 0.015, "Blanket has woven texture contrast")
	end_case()


# ==============================================================================
# F4: 20 Common Outdoor Props & Scene Placement
# ==============================================================================
func _run_f4() -> void:
	begin_case("OT1-F4-01", "TownLayoutData.PROP_TEX_PATHS defines all 20 required outdoor prop keys")
	var prop_map: Dictionary = TownLayoutData.PROP_TEX_PATHS
	expect_eq(prop_map.size(), 20, "PROP_TEX_PATHS size == 20")
	for pk in EXPECTED_20_PROP_KEYS:
		expect_true(prop_map.has(pk), "PROP_TEX_PATHS has key %s" % pk)
	end_case()

	begin_case("OT1-F4-02", "All 20 prop_*.png textures exist and pass 32-color pixel audit")
	for pk in EXPECTED_20_PROP_KEYS:
		var path := str(TownLayoutData.PROP_TEX_PATHS.get(pk, "res://assets/sprites_2d/town/prop_%s.png" % pk))
		check_pixel_art_png(path, true, 32)
		expect_true(safe_load_texture(path) != null, "Texture2D loads for prop %s" % pk)
	end_case()

	begin_case("OT1-F4-03", "All 20 prop types are placed in town_market YSortWorld/Props")
	var ctx := await boot_main(true)
	var ysort := ctx.get("ysort", null) as Node2D
	var props_root := ysort.get_node_or_null("Props") as Node2D if ysort else null
	expect_true(props_root != null, "TownMarket YSortWorld/Props exists")
	var placed_types := {}
	if props_root != null:
		for ch in props_root.get_children():
			if ch is Node2D:
				var ptype := str(ch.get_meta("dev_prop_type", ""))
				if not ptype.is_empty():
					placed_types[ptype] = true
				var has_tex := false
				for sub in ch.get_children():
					if sub is Sprite2D and (sub as Sprite2D).texture != null:
						has_tex = true
						break
				expect_true(has_tex, "Placed prop %s has valid texture" % ch.name)
	for pk in EXPECTED_20_PROP_KEYS:
		expect_true(placed_types.has(pk), "TownMarket placed prop type %s" % pk)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F4-04", "Outdoor props placed naturally in home_yard & mountain")
	ctx = await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	expect_true(yard != null, "HomeYard loaded")
	var yprops := find_prop_nodes_in_scene(yard)
	expect_true(yprops.size() >= 10, "HomeYard has >= 10 placed prop/structure nodes")
	var y_new := find_new_outdoor_prop_keys_in_scene(yard)
	expect_true(y_new.size() >= 1, "HomeYard places >= 1 new outdoor prop (got %d)" % y_new.size())
	var mtn := await switch_map(main_node, "mountain", "from_yard")
	expect_true(mtn != null, "Mountain loaded")
	var mprops := find_prop_nodes_in_scene(mtn)
	expect_true(mprops.size() >= 10, "Mountain has >= 10 placed forest prop nodes")
	var m_new := find_new_outdoor_prop_keys_in_scene(mtn)
	expect_true(m_new.size() >= 1, "Mountain places >= 1 new outdoor prop (got %d)" % m_new.size())
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F4-05", "MapDebugEditor / TownLayoutStore supports all 20 props")
	var labels_dict: Variant = get_script_const(TownLayoutStore, "PROP_LABELS")
	expect_true(labels_dict is Dictionary and (labels_dict as Dictionary).size() >= 20,
		"TownLayoutStore.PROP_LABELS has >= 20 entries")
	if labels_dict is Dictionary:
		for pk in EXPECTED_20_PROP_KEYS:
			expect_true((labels_dict as Dictionary).has(pk), "PROP_LABELS contains %s" % pk)
	if ResourceLoader.exists("res://scenes/dev/map_debug_editor.tscn"):
		var ed_packed := ResourceLoader.load("res://scenes/dev/map_debug_editor.tscn") as PackedScene
		expect_true(ed_packed != null, "MapDebugEditor loads")
		if ed_packed != null:
			var ed := ed_packed.instantiate()
			add_child(ed)
			await get_tree().process_frame
			await get_tree().process_frame
			expect_eq(int(ed.call("get_palette_item_count", "props")), 20, "MapDebugEditor prop palette count == 20")
			remove_child(ed)
			ed.queue_free()
			await get_tree().process_frame
			await get_tree().process_frame
	else:
		expect_true(false, "res://scenes/dev/map_debug_editor.tscn missing")
	end_case()


# ==============================================================================
# F5: 11 NPCs Pixel Art & 4-Dir Walk + Inspector Run
# ==============================================================================
func _run_f5() -> void:
	begin_case("OT1-F5-01", "All 11 NPC sheets & inspector_run_sheet.png pass 32-color pixel audit")
	var sheets: Array[String] = []
	for nid in ALL_11_NPC_IDS:
		sheets.append("res://assets/sprites_2d/npcs/%s_sheet.png" % nid)
	sheets.append("res://assets/sprites_2d/npcs/inspector_run_sheet.png")
	for spath in sheets:
		var res := check_pixel_art_png(spath, true, 32)
		if bool(res.get("ok", false)):
			expect_eq(int(res["width"]), 1024, "%s width == 1024" % spath.get_file())
			expect_eq(int(res["height"]), 768, "%s height == 768" % spath.get_file())
			var img := load_disk_image(spath)
			expect_true(img != null, "%s readable" % spath.get_file())
			if img != null and img.get_width() == 1024 and img.get_height() == 768:
				for r in range(3):
					for c in range(4):
						var cnt := count_opaque_in_rect(img, Rect2i(c * 256, r * 256, 256, 256))
						expect_true(cnt > 100, "%s cell (%d,%d) non-empty (%d px)" % [spath.get_file(), c, r, cnt])
	end_case()

	begin_case("OT1-F5-02", "All 11 NPC SpriteFrames define 4-direction idle_* and walk_* (+ run_* on inspector)")
	var req_anims: Array[String] = [
		"idle_down", "idle_right", "idle_left", "idle_up",
		"walk_down", "walk_right", "walk_left", "walk_up",
	]
	for nid in ALL_11_NPC_IDS:
		var sf_path := "res://assets/sprites_2d/npcs/%s_sprite_frames.tres" % nid
		var sf := safe_load_sprite_frames(sf_path)
		expect_true(sf != null, "SpriteFrames loads: %s" % sf_path)
		if sf != null:
			for aname in req_anims:
				expect_true(sf.has_animation(aname) and sf.get_frame_count(aname) >= 1,
					"%s has animation %s" % [nid, aname])
			if nid == "inspector":
				for rname in ["run_down", "run_right", "run_left", "run_up"]:
					expect_true(sf.has_animation(rname) and sf.get_frame_count(rname) >= 2,
						"inspector has animation %s" % rname)
	end_case()

	begin_case("OT1-F5-03", "Npc2D plays 4-dir walk animations & mirrors Left cleanly")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var npcs: Array = market.call("get_all_npcs") if market != null else []
	expect_true(not npcs.is_empty(), "TownMarket has Crowd NPCs")
	if not npcs.is_empty():
		var npc := npcs[0] as Npc2D
		npc.call("_play_walk_anim", Vector2(0.0, 60.0))
		expect_eq(str(npc.sprite.animation), "walk_down", "Npc2D +Y plays walk_down")
		expect_false(npc.sprite.flip_h, "Npc2D +Y flip_h false")
		npc.call("_play_walk_anim", Vector2(0.0, -60.0))
		expect_eq(str(npc.sprite.animation), "walk_up", "Npc2D -Y plays walk_up")
		expect_false(npc.sprite.flip_h, "Npc2D -Y flip_h false")
		npc.call("_play_walk_anim", Vector2(60.0, 0.0))
		expect_eq(str(npc.sprite.animation), "walk_right", "Npc2D +X plays walk_right")
		expect_false(npc.sprite.flip_h, "Npc2D +X flip_h false")
		npc.call("_play_walk_anim", Vector2(-60.0, 0.0))
		var left_ok := (str(npc.sprite.animation) == "walk_left") or (str(npc.sprite.animation) == "walk_right" and npc.sprite.flip_h)
		expect_true(left_ok, "Npc2D -X plays walk_left or mirrored walk_right")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F5-04", "FamilyNpc2D plays all 4 directions (down, up, left, right) in House")
	ctx = await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	var father := house_ctrl.get_node_or_null("YSortWorld/FatherNPC") as FamilyNpc2D if house_ctrl else null
	var daughter := find_daughter_npc(house_ctrl) as FamilyNpc2D
	expect_true(father != null, "FatherNPC exists in House")
	expect_true(daughter != null, "DaughterNPC exists in House")
	for fn_raw in [father, daughter]:
		var fn: FamilyNpc2D = fn_raw as FamilyNpc2D
		if fn == null:
			continue
		fn.call("_update_walk_facing_and_anim", Vector2(0.0, 50.0))
		expect_eq(str(fn.sprite.animation), "walk_down", "%s +Y plays walk_down" % fn.name)
		fn.call("_update_walk_facing_and_anim", Vector2(0.0, -50.0))
		expect_eq(str(fn.sprite.animation), "walk_up", "%s -Y plays walk_up" % fn.name)
		fn.call("_update_walk_facing_and_anim", Vector2(50.0, 0.0))
		expect_eq(str(fn.sprite.animation), "walk_right", "%s +X plays walk_right" % fn.name)
		fn.call("_update_walk_facing_and_anim", Vector2(-50.0, 0.0))
		var left_ok: bool = (str(fn.sprite.animation) == "walk_left") or (str(fn.sprite.animation) == "walk_right" and fn.sprite.flip_h)
		expect_true(left_ok, "%s -X plays walk_left or mirrored walk_right" % fn.name)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F5-05", "Inspector2D.State.CHASING plays run_* animations in 4 directions")
	ctx = await boot_main(true)
	market = ctx.get("market", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	var insp: Inspector2D = market.call("get_inspector") as Inspector2D if market != null else null
	expect_true(insp != null, "Inspector2D exists in TownMarket")
	if insp != null and player != null:
		GameSession.clock.day = 1
		GameSession.stall.open_stall(TownLayoutData.PLAYER_START_POS)
		GameSession.stall.place_item("apple", 0, 0, 1, 1, 10)
		insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
		insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-90.0, 0.0), Vector2.RIGHT)
		player.global_position = TownLayoutData.PLAYER_START_POS + Vector2(120.0, 0.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		expect_eq(int(insp.state), int(Inspector2D.State.CHASING), "Inspector enters CHASING")
		var offsets: Array[Vector2] = [
			Vector2(180.0, 0.0), Vector2(-180.0, 0.0),
			Vector2(0.0, 180.0), Vector2(0.0, -180.0),
		]
		var expected_prefixes: Array[String] = ["run_right", "run_left", "run_down", "run_up"]
		for i in range(offsets.size()):
			insp.global_position = TownLayoutData.PLAYER_START_POS
			player.global_position = TownLayoutData.PLAYER_START_POS + offsets[i]
			insp.state = Inspector2D.State.CHASING
			await get_tree().physics_frame
			var anim_now := str(insp.sprite.animation) if insp.sprite else ""
			var ok_dir := anim_now == expected_prefixes[i] or (expected_prefixes[i] == "run_left" and anim_now == "run_right" and insp.sprite.flip_h)
			expect_true(ok_dir, "CHASING %s expected %s, got %s" % [str(offsets[i]), expected_prefixes[i], anim_now])
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F6: CrowdManager 8 Town Archetypes & Pixel Portraits
# ==============================================================================
func _run_f6() -> void:
	begin_case("OT1-F6-01", "customers.json registers 4 male + 4 female town archetypes")
	var custs: Array[Dictionary] = DataRegistry.get_customers()
	expect_eq(custs.size(), 8, "customers.json has 8 archetypes")
	var found_ids := {}
	for c in custs:
		var cid := str(c.get("id", ""))
		found_ids[cid] = true
		expect_false(str(c.get("sprite_frames", "")).is_empty(), "%s sprite_frames non-empty" % cid)
		expect_false(str(c.get("portrait", "")).is_empty(), "%s portrait non-empty" % cid)
		var names_v: Variant = c.get("names", [])
		expect_true(names_v is Array and not (names_v as Array).is_empty(), "%s names non-empty" % cid)
		var prefs_v: Variant = c.get("preferred_items", [])
		expect_true(prefs_v is Array and not (prefs_v as Array).is_empty(), "%s preferred_items non-empty" % cid)
	for tid in ALL_TOWN_NPC_IDS:
		expect_true(found_ids.has(tid), "customers.json includes archetype %s" % tid)
	end_case()

	begin_case("OT1-F6-02", "CrowdManager preloads all 8 archetypes & spawns all 8 in town_market")
	var ctx := await boot_main(true)
	var market := ctx.get("market", null) as Node
	var cm: CrowdManager = market.get("_crowd_manager") as CrowdManager if market != null else null
	expect_true(cm != null, "CrowdManager exists on TownMarket")
	if cm != null:
		var fc: Variant = cm.get("_frames_cache")
		expect_true(fc is Dictionary and (fc as Dictionary).size() == 8, "_frames_cache has all 8 archetypes")
		if fc is Dictionary:
			var unique_sfs := {}
			for tid in ALL_TOWN_NPC_IDS:
				expect_true((fc as Dictionary).has(tid), "_frames_cache has %s" % tid)
				var sf: Variant = (fc as Dictionary).get(tid, null)
				if sf != null:
					unique_sfs[sf] = true
			expect_eq(unique_sfs.size(), 8, "All 8 archetypes have distinct SpriteFrames")
		var seen_arch := {}
		for npc in cm.get_active_npcs():
			seen_arch[npc.archetype] = true
		var tries := 0
		while seen_arch.size() < 8 and tries < 96:
			if cm.get_active_npcs().size() >= cm.max_crowd_size - 1:
				var oldest := cm.get_active_npcs()[0]
				cm.call("_on_npc_trip_finished", oldest)
			var spawned: Npc2D = cm.spawn_pedestrian(false)
			if spawned != null:
				seen_arch[spawned.archetype] = true
			tries += 1
		for tid in ALL_TOWN_NPC_IDS:
			expect_true(seen_arch.has(tid), "CrowdManager spawned archetype %s" % tid)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F6-03", "All 11 portraits exist at 256x256 and pass 32-color pixel audit")
	for nid in ALL_11_NPC_IDS:
		var path := "res://assets/sprites_2d/portraits/portrait_%s.png" % nid
		var res := check_pixel_art_png(path, true, 32)
		if bool(res.get("ok", false)):
			expect_eq(int(res["width"]), 256, "%s portrait width" % nid)
			expect_eq(int(res["height"]), 256, "%s portrait height" % nid)
		expect_true(safe_load_texture(path) != null, "Portrait Texture2D loads: %s" % path)
	end_case()

	begin_case("OT1-F6-04", "DataRegistry.get_portrait_path() resolves all 11 NPCs & world.json maps them")
	var wportraits: Dictionary = DataRegistry.get_world_config().get("portraits", {}) as Dictionary
	expect_false(wportraits.has("sister"), "world.json portraits must not have sister")
	expect_true(wportraits.has("daughter"), "world.json portraits has daughter")
	for nid in ALL_11_NPC_IDS:
		var pp := DataRegistry.get_portrait_path(nid)
		expect_false(pp.is_empty(), "get_portrait_path(%s) non-empty" % nid)
		expect_true(safe_load_texture(pp) != null, "Portrait loads for %s" % nid)
	end_case()

	begin_case("OT1-F6-05", "HagglePopup displays matching archetype portrait for each of 8 archetypes")
	ctx = await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	for tid in ALL_TOWN_NPC_IDS:
		EventBus.haggle_requested.emit({
			"archetype": tid,
			"npc_name": "街坊·" + tid,
			"item_name": "红富士苹果",
			"listed_price": 12,
			"offer_price": 10,
		})
		await get_tree().process_frame
		var hm: Control = ui.call("get_haggle_modal") as Control
		expect_true(hm != null and hm.visible, "HagglePopup visible for %s" % tid)
		var portrait_tr: TextureRect = ui.get("_haggle_portrait") as TextureRect
		var expected_p := DataRegistry.get_portrait_path(tid)
		expect_false(expected_p.is_empty(), "DataRegistry.get_portrait_path(%s) non-empty" % tid)
		expect_true(portrait_tr != null and portrait_tr.visible and portrait_tr.texture != null,
			"Haggle portrait visible for %s" % tid)
		if portrait_tr != null and portrait_tr.texture != null and not expected_p.is_empty():
			expect_eq(portrait_tr.texture.resource_path, expected_p, "Haggle portrait path for %s" % tid)
		EventBus.modal_requested.emit("")
		await get_tree().process_frame
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F7: Daughter (女儿) Rework
# ==============================================================================
func _run_f7() -> void:
	begin_case("OT1-F7-01", "House spawns DaughterNPC (女儿) and removes SisterNPC")
	var ctx := await boot_story_main(true)
	var house_ctrl := ctx.get("map", null) as Node
	expect_true(house_ctrl.get_node_or_null("YSortWorld/SisterNPC") == null, "SisterNPC removed")
	var daughter := find_daughter_npc(house_ctrl)
	expect_true(daughter != null, "DaughterNPC present in House")
	if daughter != null:
		var area := daughter.get_node_or_null("InteractArea") as Area2D
		expect_true(area != null, "DaughterNPC has InteractArea")
		if area != null:
			expect_eq(str(area.get_meta("interact_id", "")), "daughter", "Daughter interact_id")
			var pt := str(area.get_meta("prompt_text", ""))
			expect_true(pt.contains("女儿") and not pt.contains("妹妹") and not pt.contains("小芸"),
				"Daughter prompt uses 女儿: %s" % pt)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F7-02", "Talking to DaughterNPC via [E] opens 女儿 dialogue with portrait_daughter.png")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	var ui := ctx.get("ui", null) as Node
	var player := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	daughter = find_daughter_npc(house_ctrl)
	expect_true(player != null and daughter != null, "Player and DaughterNPC present in House")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		expect_true(bool(ui.call("is_dialogue_open")), "DialogueCard opens for DaughterNPC")
		var tag_lbl := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/TagLabel") as Label
		var body_lbl := ui.get_node_or_null("DialogueCard/Margin/VBox/BodyLabel") as Label
		var port_tr := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/Portrait") as TextureRect
		expect_true(tag_lbl != null, "Dialogue TagLabel exists")
		if tag_lbl != null:
			expect_true(tag_lbl.text.contains("女儿") and not tag_lbl.text.contains("妹妹") and not tag_lbl.text.contains("小芸"),
				"Dialogue TagLabel uses 女儿 (got %s)" % tag_lbl.text)
		expect_true(body_lbl != null, "Dialogue BodyLabel exists")
		if body_lbl != null:
			expect_false(body_lbl.text.contains("妹妹") or body_lbl.text.contains("小芸"), "Dialogue body free of legacy sister text")
		expect_true(port_tr != null and port_tr.visible and port_tr.texture != null and port_tr.texture.resource_path.ends_with("portrait_daughter.png"),
			"Dialogue uses portrait_daughter.png")
		await send_key(KEY_E, 1)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F7-03", "Gifting study_book & cassette_tape to daughter updates inventory, desk & dialogue")
	ctx = await boot_story_main(true)
	house_ctrl = ctx.get("map", null) as Node
	ui = ctx.get("ui", null) as Node
	player = house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D if house_ctrl else null
	daughter = find_daughter_npc(house_ctrl)
	GameSession.inventory.add_item("study_book", 1)
	GameSession.inventory.add_item("cassette_tape", 1)
	expect_true(player != null and daughter != null, "Player and DaughterNPC present for gifting")
	if player != null and daughter != null:
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		var tag1 := ui.get_node_or_null("DialogueCard/Margin/VBox/Header/TagLabel") as Label
		expect_true(tag1 != null, "Dialogue TagLabel exists")
		if tag1 != null:
			expect_true(tag1.text.contains("女儿"), "First gift dialogue uses 女儿")
		await send_key(KEY_E, 1)
		move_father_away_from(house_ctrl, daughter.global_position)
		player.global_position = daughter.global_position + Vector2(0.0, 18.0)
		await get_tree().physics_frame
		await get_tree().physics_frame
		await send_key(KEY_E, 1)
		await send_key(KEY_E, 1)
	expect_eq(GameSession.inventory.count_item("study_book"), 0, "study_book consumed on gift")
	expect_eq(GameSession.inventory.count_item("cassette_tape"), 0, "cassette_tape consumed on gift")
	if house_ctrl != null:
		var gs: Variant = house_ctrl.get("_gift_sprites")
		expect_true(gs is Dictionary, "_gift_sprites dict exists")
		if gs is Dictionary:
			var bsp := (gs as Dictionary).get("study_book", null) as Sprite2D
			var tsp := (gs as Dictionary).get("cassette_tape", null) as Sprite2D
			expect_true(bsp != null and bsp.visible, "study_book visible on desk")
			expect_true(tsp != null and tsp.visible, "cassette_tape visible on desk")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F7-04", "ShopModal, HomeLedgerModal, DailySummaryModal use 女儿 with zero legacy sister text")
	ctx = await boot_story_main(true)
	ui = ctx.get("ui", null) as Node
	EventBus.modal_requested.emit("shop:coop")
	await get_tree().process_frame
	var shop_m := get_shop_modal(ui)
	expect_true(shop_m != null, "ShopModal exists")
	if shop_m != null:
		var stexts := collect_all_label_texts(shop_m)
		expect_true(string_array_contains_any(stexts, "女儿"), "ShopModal mentions 女儿")
		expect_false(string_array_contains_any(stexts, "妹妹") or string_array_contains_any(stexts, "小芸"), "ShopModal clean of legacy sister")
	EventBus.modal_requested.emit("ledger")
	await get_tree().process_frame
	var ledger_m := ui.get_node_or_null("HomeLedgerModal") as Control
	expect_true(ledger_m != null, "HomeLedgerModal exists")
	if ledger_m != null:
		var ltexts := collect_all_label_texts(ledger_m)
		expect_true(string_array_contains_any(ltexts, "女儿"), "HomeLedgerModal mentions 女儿")
		expect_false(string_array_contains_any(ltexts, "妹妹") or string_array_contains_any(ltexts, "小芸"), "HomeLedgerModal clean of legacy sister")
	EventBus.modal_requested.emit("")
	GameSession.clock.day = 7
	GameSession.sleep_and_advance_day()
	await get_tree().process_frame
	var sum_m := ui.get_node_or_null("DailySummaryModal") as Control
	expect_true(sum_m != null, "DailySummaryModal exists")
	if sum_m != null:
		var dtexts := collect_all_label_texts(sum_m)
		expect_true(string_array_contains_any(dtexts, "女儿"), "DailySummaryModal mentions 女儿")
		expect_false(string_array_contains_any(dtexts, "妹妹") or string_array_contains_any(dtexts, "小芸"), "DailySummaryModal clean of legacy sister")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F7-05", "All JSON data files have zero residual sister/妹妹/小芸 references")
	var json_files := [
		"res://data/items.json",
		"res://data/dialogues/day_scripts.json",
		"res://data/quests/phase1_quests.json",
		"res://data/world.json",
		"res://data/customers.json",
	]
	for jf in json_files:
		var abs_p := ProjectSettings.globalize_path(jf)
		expect_true(FileAccess.file_exists(abs_p), "JSON exists: %s" % jf)
		if FileAccess.file_exists(abs_p):
			var raw := FileAccess.get_file_as_string(abs_p)
			expect_false(raw.contains("妹妹"), "%s free of 妹妹" % jf)
			expect_false(raw.contains("小芸"), "%s free of 小芸" % jf)
			expect_false(raw.contains("sister"), "%s free of sister" % jf)
	end_case()


# ==============================================================================
# F8: Unified 32-Color UI Textures & RetroTownTheme Wiring
# ==============================================================================
func _run_f8() -> void:
	begin_case("OT1-F8-01", "All UI PNG textures pass 32-color pixel audit & blanket_grid_cloth keeps invariants")
	var ui_pngs := [
		"res://assets/sprites_2d/ui/panel_retro_wood.png",
		"res://assets/sprites_2d/ui/hud_wooden_ledger.png",
		"res://assets/sprites_2d/ui/btn_wood_normal.png",
		"res://assets/sprites_2d/ui/btn_wood_green.png",
		"res://assets/sprites_2d/ui/btn_wood_red.png",
		"res://assets/sprites_2d/ui/seal_badge.png",
		"res://assets/sprites_2d/ui/blanket_grid_cloth.png",
	]
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	expect_true(get_hotbar_hud(ui) != null, "HotbarHUD exists")
	var hotbar_pngs := discover_hotbar_png_paths(ui)
	var live_hotbar_pngs := collect_live_hotbar_texture_paths(ui)
	expect_true(hotbar_pngs.size() >= 1, "At least 1 hotbar pixel-art PNG asset exists/used (got %d)" % hotbar_pngs.size())
	expect_true(live_hotbar_pngs.size() >= 1, "Live HotbarHUD uses at least 1 UI pixel-art PNG texture (got %d)" % live_hotbar_pngs.size())
	for hp in hotbar_pngs:
		if not ui_pngs.has(hp):
			ui_pngs.append(hp)
	for up in ui_pngs:
		check_pixel_art_png(up, true, 32)
	var cloth := analyze_cloth_image(load_disk_image("res://assets/sprites_2d/ui/blanket_grid_cloth.png"))
	expect_eq(int(cloth.get("width", 0)), 432, "blanket_grid_cloth width")
	expect_eq(int(cloth.get("height", 0)), 288, "blanket_grid_cloth height")
	expect_true(int(cloth.get("edge_non_opaque_px", 0)) > 40, "blanket_grid_cloth frayed edges")
	expect_true(float(cloth.get("luma_stddev", 0.0)) > 0.015, "blanket_grid_cloth woven contrast")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F8-02", "RetroTownTheme panel & HUD styles use 9-slice StyleBoxTexture")
	var s_panel: StyleBox = RetroTownTheme.make_panel_style(false)
	var s_clean: StyleBox = RetroTownTheme.make_clean_panel_style(false)
	var s_hud: StyleBox = RetroTownTheme.make_hud_style()
	for sb in [s_panel, s_clean, s_hud]:
		expect_true(sb is StyleBoxTexture, "Theme stylebox is StyleBoxTexture")
		if sb is StyleBoxTexture:
			var sbt := sb as StyleBoxTexture
			expect_true(sbt.texture != null, "StyleBoxTexture has non-null texture")
			expect_true(sbt.texture_margin_left > 0.0 and sbt.texture_margin_top > 0.0 and sbt.texture_margin_right > 0.0 and sbt.texture_margin_bottom > 0.0,
				"StyleBoxTexture has 9-slice margins > 0")
	var btn := RetroTownTheme.make_button("Test", "wood")
	var btn_norm := btn.get_theme_stylebox("normal")
	expect_true(btn_norm is StyleBoxTexture and (btn_norm as StyleBoxTexture).texture != null, "make_button uses StyleBoxTexture")
	btn.free()
	var badge := RetroTownTheme.make_seal_badge("印")
	var badge_sb := badge.get_theme_stylebox("panel")
	expect_true(badge_sb is StyleBoxTexture and (badge_sb as StyleBoxTexture).texture != null, "make_seal_badge uses StyleBoxTexture")
	badge.free()
	end_case()

	begin_case("OT1-F8-03", "Live LedgerHUD, DialogueCard, ShopModal, StallModal, BackpackModal use StyleBoxTexture")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	var panels: Array[Control] = [
		ui.get_node_or_null("LedgerHUD") as Control,
		ui.get_node_or_null("DialogueCard") as Control,
		get_shop_modal(ui) as Control,
		get_stall_modal(ui) as Control,
		get_backpack_modal(ui) as Control,
	]
	for p in panels:
		expect_true(p != null, "UI panel exists")
		if p != null:
			var sb := p.get_theme_stylebox("panel")
			expect_true(sb is StyleBoxTexture and (sb as StyleBoxTexture).texture != null,
				"%s uses StyleBoxTexture with non-null texture" % p.name)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F8-04", "LedgerHUD preserves R6-05 label invariants")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	var ledger := ui.get_node_or_null("LedgerHUD") as Control
	var stamp := ui.get_node_or_null("LedgerHUD/VBox/TimeRow/StampBadge") as Control
	var stall_lbl := get_hud_stall_label(ui)
	var time_lbl := ui.get_node_or_null("LedgerHUD/VBox/TimeRow/TimeLabel") as Label
	var rev_lbl := ui.get_node_or_null("LedgerHUD/VBox/MoneyRow/RevenueLabel") as Label
	expect_true(stamp != null and not stamp.visible, "StampBadge hidden")
	expect_true(stall_lbl != null and not stall_lbl.visible, "StallStatusLabel hidden")
	expect_true(time_lbl != null and time_lbl.text.contains("1998·秋"), "TimeLabel shows 1998·秋")
	expect_true(rev_lbl != null and rev_lbl.text.begins_with("今日收入 ¥"), "RevenueLabel starts with 今日收入 ¥")
	expect_true(ledger != null, "LedgerHUD exists")
	if ledger != null:
		expect_true(find_labels_matching(ledger, "双桥", true).is_empty(), "LedgerHUD free of exact stamp '双桥'")
		var ltexts := collect_all_label_texts(ledger)
		expect_false(string_array_contains_any(ltexts, "吆喝"), "LedgerHUD free of 吆喝")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F8-05", "BackpackGridView, QtyBadge, and BackpackModal close button preserve invariants")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	await send_key(KEY_B, 1)
	var bp := get_backpack_modal(ui)
	expect_true(bp != null and bp.visible, "BackpackModal opens")
	if bp != null:
		var gvs := find_nodes_by_script(bp, BackpackGridView)
		expect_true(not gvs.is_empty(), "BackpackGridView found")
		if not gvs.is_empty():
			expect_true((gvs[0] as Control).get_theme_stylebox("panel") is StyleBoxFlat, "BackpackGridView keeps StyleBoxFlat")
		var tiles := find_nodes_by_script(bp, BackpackSlotTile)
		var verified_qb := 0
		for t in tiles:
			var qb := (t as Control).get_node_or_null("QtyBadge") as PanelContainer
			if qb != null:
				var sb := qb.get_theme_stylebox("panel")
				expect_true(sb is StyleBoxFlat, "QtyBadge keeps StyleBoxFlat")
				if sb is StyleBoxFlat:
					expect_true((sb as StyleBoxFlat).bg_color.a >= 0.85, "QtyBadge bg alpha >= 0.85")
					verified_qb += 1
		expect_true(verified_qb >= 1, "At least 1 QtyBadge checked")
		var cbtns := find_buttons_matching(bp, "×", true)
		expect_true(not cbtns.is_empty(), "Close button × present")
		if not cbtns.is_empty():
			var nsb := cbtns[0].get_theme_stylebox("normal")
			expect_true(nsb != null and nsb.content_margin_left <= 6.0 and nsb.content_margin_right <= 6.0 and nsb.content_margin_top <= 6.0 and nsb.content_margin_bottom <= 6.0,
				"Close button × content_margin <= 6.0")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F9: WorldMapModal Pixel-Art Overhaul
# ==============================================================================
func _run_f9() -> void:
	begin_case("OT1-F9-01", "WorldMapModal pixel-art assets exist & pass 32-color pixel audit")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	await send_key(KEY_M, 1)
	var wm := ui.call("get_world_map_modal") as Control
	var paths := discover_world_map_png_paths(wm)
	expect_true(paths.size() >= 1, "WorldMapModal uses >= 1 pixel-art PNG asset (found %d)" % paths.size())
	for p in paths:
		check_pixel_art_png(p, false, 32)
		expect_true(safe_load_texture(p) != null, "WorldMap Texture2D loads: %s" % p)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F9-02", "[M] toggles WorldMapModal open & closed and locks movement")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	var player := ctx.get("player", null) as CharacterBody2D
	await send_key(KEY_M, 1)
	wm = ui.call("get_world_map_modal") as Control
	expect_eq(str(ui.call("get_active_panel")), "world_map", "KEY_M sets active_panel=world_map")
	expect_true(wm != null and wm.visible, "WorldMapModal visible")
	expect_true(player != null and bool(player.get("movement_locked")), "WorldMapModal locks movement")
	await send_key(KEY_M, 1)
	expect_eq(str(ui.call("get_active_panel")), "", "Second KEY_M closes WorldMapModal")
	expect_false(wm != null and wm.visible, "WorldMapModal hidden")
	expect_false(player != null and bool(player.get("movement_locked")), "Movement unlocked on close")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F9-03", "WorldMapModal renders pixel-art textures (not purely vector) & fits viewport")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	await send_key(KEY_M, 1)
	wm = ui.call("get_world_map_modal") as Control
	expect_true(wm != null and wm.visible, "WorldMapModal open")
	if wm != null:
		expect_true(is_rect_within_viewport(get_control_viewport_rect(wm)), "WorldMapModal fits inside 1280x720")
		var tex_nodes := 0
		for n in find_all_descendants(wm):
			if n is TextureRect and (n as TextureRect).visible and (n as TextureRect).texture != null:
				tex_nodes += 1
			elif n is Sprite2D and (n as Sprite2D).visible and (n as Sprite2D).texture != null:
				tex_nodes += 1
		var code_tex := discover_world_map_code_textures(wm)
		var has_draw_tex := has_world_map_draw_texture_call(wm)
		var map_pngs := discover_world_map_png_paths(wm)
		var code_rendered := code_tex.size() >= 1 and has_draw_tex
		expect_true(map_pngs.size() >= 1 and (tex_nodes >= 1 or code_rendered),
			"WorldMapModal renders pixel-art textures (nodes=%d, code_tex=%d, draw_tex=%s, pngs=%d)" % [tex_nodes, code_tex.size(), str(has_draw_tex), map_pngs.size()])
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F9-04", "WorldMapModal updates live zone name, day, time, and weather across all 4 maps")
	ctx = await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	ui = ctx.get("ui", null) as Node
	var zones := [
		{"id": "house", "title": "老陈家老屋"},
		{"id": "home_yard", "title": "家门前菜地"},
		{"id": "mountain", "title": "镇外后山秋林"},
		{"id": "town_market", "title": "双桥镇主街"},
	]
	for z in zones:
		await switch_map(main_node, str(z["id"]), "default")
		await send_key(KEY_M, 1)
		wm = ui.call("get_world_map_modal") as Control
		expect_true(wm != null and wm.visible, "WorldMapModal opens in %s" % str(z["id"]))
		if wm != null:
			var texts := collect_all_label_texts(wm)
			expect_true(string_array_contains_any(texts, str(z["title"])), "WorldMapModal shows %s" % str(z["title"]))
			expect_true(string_array_contains_any(texts, "第%d天" % GameSession.clock.day), "WorldMapModal shows day")
		await send_key(KEY_M, 1)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F9-05", "WorldMapModal displays live player pin & rumor hotspot state")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	player = ctx.get("player", null) as CharacterBody2D
	wm = ui.call("get_world_map_modal") as Control
	expect_true(wm != null and player != null, "WorldMapModal and Player exist")
	if wm != null and player != null:
		GameSession.clock.day = 4
		player.global_position = Vector2(1760.0, 2402.0)
		wm.call("refresh", player.global_position)
		await get_tree().process_frame
		var canvas: Control = wm.get("_canvas") as Control
		var pin_pos_1 := Vector2.ZERO
		expect_true(canvas != null, "WorldMapModal _canvas exists")
		if canvas != null:
			var pv1: Variant = canvas.get("player_world_pos")
			pin_pos_1 = (pv1 as Vector2) if pv1 is Vector2 else Vector2.ZERO
			expect_eq(str(canvas.get("hotspot_zone")), "coop", "Day 4 hotspot is coop")
		GameSession.clock.day = 6
		player.global_position = Vector2(4500.0, 2402.0)
		wm.call("refresh", player.global_position)
		await get_tree().process_frame
		if canvas != null:
			var pv2: Variant = canvas.get("player_world_pos")
			var pin_pos_2: Vector2 = (pv2 as Vector2) if pv2 is Vector2 else Vector2.ZERO
			expect_true(pin_pos_2.distance_to(pin_pos_1) > 1000.0, "WorldMapModal pin updates with player_pos")
			expect_eq(str(canvas.get("hotspot_zone")), "school", "Day 6 hotspot is school")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F10: Bottom 9-Slot Hotbar & Player2D Held-Item Visual
# ==============================================================================
func _run_f10() -> void:
	begin_case("OT1-F10-01", "Bottom 9-slot HotbarHUD exists and syncs with InventoryModel slots 0..8")
	var ctx := await boot_main(true)
	var ui := ctx.get("ui", null) as Node
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null and hb.visible, "HotbarHUD exists and is visible")
	if hb != null:
		var rect := get_control_viewport_rect(hb)
		expect_true(is_rect_within_viewport(rect), "HotbarHUD fits in viewport")
		expect_true(rect.position.y >= 560.0, "HotbarHUD positioned at bottom (y=%.1f)" % rect.position.y)
		var slots := get_hotbar_slots(hb)
		expect_eq(slots.size(), 9, "HotbarHUD has 9 slots")
		for i in range(mini(9, slots.size())):
			var inv_s := GameSession.inventory.get_slot(i)
			var iid := str(inv_s.get("item_id", ""))
			if not iid.is_empty():
				var has_icon := false
				for d in find_all_descendants(slots[i]):
					if d is TextureRect and (d as TextureRect).texture != null:
						has_icon = true
						break
				expect_true(has_icon, "Hotbar slot %d renders icon for %s" % [i, iid])
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F10-02", "hotbar_1..9 (KEY_1..KEY_9) switches active hotbar slot & emits hotbar_changed")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	hb = get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD present")
	var emitted: Array[int] = []
	var cb := func(idx: int) -> void: emitted.append(idx)
	EventBus.hotbar_changed.connect(cb)
	if hb != null:
		for k_idx in range(9):
			await send_key(KEY_1 + k_idx, 1)
			expect_eq(GameSession.inventory.active_hotbar_index, k_idx, "KEY_%d selects slot %d" % [k_idx + 1, k_idx])
		expect_true(emitted.size() >= 9, "hotbar_changed emitted on KEY_1..9")
	if EventBus.hotbar_changed.is_connected(cb):
		EventBus.hotbar_changed.disconnect(cb)
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F10-03", "Mouse wheel & slot click switch active hotbar slot")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	hb = get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD present")
	if hb != null:
		GameSession.inventory.set_hotbar_index(2)
		EventBus.hotbar_changed.emit(2)
		await get_tree().process_frame
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_DOWN)
		expect_true(GameSession.inventory.active_hotbar_index != 2, "Wheel down changed active slot from 2")
		var after_down := GameSession.inventory.active_hotbar_index
		await send_mouse_wheel(MOUSE_BUTTON_WHEEL_UP)
		expect_true(GameSession.inventory.active_hotbar_index != after_down, "Wheel up changed active slot")
		var slots := get_hotbar_slots(hb)
		expect_true(slots.size() >= 5, "HotbarHUD has >= 5 slots (got %d)" % slots.size())
		if slots.size() >= 5:
			var s4_rect := get_control_viewport_rect(slots[4])
			await send_mouse_click(MOUSE_BUTTON_LEFT, s4_rect.get_center(), 1)
			expect_eq(GameSession.inventory.active_hotbar_index, 4, "Clicking slot 4 sets active_hotbar_index == 4")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F10-04", "Player2D renders HeldItemSprite synced to active hotbar item")
	ctx = await boot_main(true)
	var player := ctx.get("player", null) as CharacterBody2D
	var held := find_held_item_sprite(player)
	expect_true(held != null, "Player2D has HeldItemSprite")
	if held != null:
		var hoe_slot := find_inventory_slot("hoe")
		expect_true(hoe_slot >= 0 and hoe_slot < 9, "hoe in hotbar slots 0..8")
		if hoe_slot >= 0 and hoe_slot < 9:
			await send_key(KEY_1 + hoe_slot, 1)
			expect_true(held.visible and held.texture != null and held.texture.resource_path.ends_with("hoe.png"),
				"HeldItemSprite shows hoe.png")
		var apple_slot := find_inventory_slot("apple")
		expect_true(apple_slot >= 0 and apple_slot < 9, "apple in hotbar slots 0..8")
		if apple_slot >= 0 and apple_slot < 9:
			await send_key(KEY_1 + apple_slot, 1)
			expect_true(held.visible and held.texture != null and held.texture.resource_path.ends_with("apple.png"),
				"HeldItemSprite shows apple.png")
		await send_key(KEY_9, 1)
		expect_true(not held.visible or held.texture == null, "Empty slot 8 hides HeldItemSprite")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F10-05", "Player2D HeldItemSprite tracks 4 facing_dirs & walk/run bob")
	ctx = await boot_main(true)
	player = ctx.get("player", null) as CharacterBody2D
	held = find_held_item_sprite(player)
	expect_true(held != null, "Player2D has HeldItemSprite")
	var apple_slot := find_inventory_slot("apple")
	expect_true(apple_slot >= 0 and apple_slot < 9, "apple in hotbar slots 0..8")
	if held != null and apple_slot >= 0 and apple_slot < 9:
		await send_key(KEY_1 + apple_slot, 1)
		await drive_player_movement(player, "move_right", 6)
		var pos_r := held.position
		await drive_player_movement(player, "move_left", 6)
		var pos_l := held.position
		expect_true(pos_r.x != pos_l.x or held.flip_h, "HeldItemSprite mirrors between left and right")
		await drive_player_movement(player, "move_up", 6)
		var pos_u := held.position
		await drive_player_movement(player, "move_down", 6)
		var pos_d := held.position
		expect_true(pos_u != pos_d or held.z_index <= 0, "HeldItemSprite adjusts between up and down")
		var ys: Array[float] = []
		Input.action_press("move_right")
		for _f in range(12):
			await get_tree().physics_frame
			ys.append(held.position.y)
		Input.action_release("move_right")
		var min_y := ys[0]
		var max_y := ys[0]
		for yv in ys:
			min_y = minf(min_y, yv)
			max_y = maxf(max_y, yv)
		expect_true(max_y - min_y > 0.1, "HeldItemSprite bobs during walk")
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F11: Right-Click Item Usage & Plot Targeting
# ==============================================================================
func _run_f11() -> void:
	begin_case("OT1-F11-01", "Right-click hoe tills targeted reachable empty plot in home_yard")
	var ctx := await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var hoe_s := find_inventory_slot("hoe")
		expect_true(hoe_s >= 0 and hoe_s < 9, "hoe in hotbar slots 0..8")
		if hoe_s >= 0 and hoe_s < 9:
			await send_key(KEY_1 + hoe_s, 1)
			var s0 := GameSession.stamina.current
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "tilled", "Plot (0,0) tilled via right-click")
			expect_true(GameSession.stamina.current < s0, "Right-click till spends stamina")
			var soil_sp := yard.get_node_or_null("FarmPlots/Plot_0_0/SoilSprite") as Sprite2D
			expect_true(soil_sp != null and soil_sp.visible, "SoilSprite visible after right-click till")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F11-02", "Right-click *_seed directly plants that seed on tilled plot without SeedPickerPopup")
	ctx = await boot_story_main(true)
	main_node = ctx.get("main", null) as Node
	var ui := ctx.get("ui", null) as Node
	yard = await switch_map(main_node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null and ui != null, "HomeYard, Player and UI loaded")
	if yard != null and player != null and ui != null:
		GameSession.farm.till(Vector2i(0, 0))
		EventBus.farm_changed.emit()
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var seed_s := find_inventory_slot("apple_seed")
		expect_true(seed_s >= 0 and seed_s < 9, "apple_seed in hotbar slots 0..8")
		if seed_s >= 0 and seed_s < 9:
			var pre_cnt := GameSession.inventory.count_item("apple_seed")
			await send_key(KEY_1 + seed_s, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_eq(str(ui.call("get_active_panel")), "", "No SeedPickerPopup opened on direct right-click plant")
			var plot := GameSession.farm.get_plot(Vector2i(0, 0))
			expect_eq(str(plot.get("state", "")), "seeded", "Plot (0,0) seeded via right-click")
			expect_eq(str(plot.get("crop_id", "")), "apple", "Plot (0,0) planted apple")
			expect_eq(GameSession.inventory.count_item("apple_seed"), pre_cnt - 1, "apple_seed qty decremented")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F11-03", "Right-click watering_can waters & fertilizer fertilizes planted plot")
	ctx = await boot_story_main(true)
	main_node = ctx.get("main", null) as Node
	yard = await switch_map(main_node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		GameSession.inventory.add_item("fertilizer", 2)
		GameSession.farm.till(Vector2i(0, 0))
		GameSession.farm.plant(Vector2i(0, 0), "cabbage")
		EventBus.farm_changed.emit()
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var w_slot := find_inventory_slot("watering_can")
		expect_true(w_slot >= 0 and w_slot < 9, "watering_can in hotbar slots 0..8")
		if w_slot >= 0 and w_slot < 9:
			await send_key(KEY_1 + w_slot, 1)
			var s0 := GameSession.stamina.current
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("watered", false)), "Right-click waters plot")
			expect_true(GameSession.stamina.current < s0, "Right-click water spends stamina")
		var f_slot := find_inventory_slot("fertilizer")
		if f_slot >= 9:
			GameSession.inventory.swap_slots(f_slot, 8)
			f_slot = 8
		expect_true(f_slot >= 0 and f_slot < 9, "fertilizer in hotbar slots 0..8")
		if f_slot >= 0 and f_slot < 9:
			var f_cnt := GameSession.inventory.count_item("fertilizer")
			await send_key(KEY_1 + f_slot, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_true(bool(GameSession.farm.get_plot(Vector2i(0, 0)).get("fertilized", false)), "Right-click fertilizes plot")
			expect_eq(GameSession.inventory.count_item("fertilizer"), f_cnt - 1, "fertilizer qty decremented")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F11-04", "Right-click sickle harvests mature plot & [E] still works for doors/portals")
	ctx = await boot_story_main(true)
	main_node = ctx.get("main", null) as Node
	yard = await switch_map(main_node, "home_yard", "from_house")
	player = yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		GameSession.farm.till(Vector2i(0, 0))
		GameSession.farm.plant(Vector2i(0, 0), "cabbage")
		GameSession.farm.water(Vector2i(0, 0))
		GameSession.farm.advance_day()
		EventBus.farm_changed.emit()
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var pre_cab := GameSession.inventory.count_item("cabbage")
		var s_slot := find_inventory_slot("sickle")
		expect_true(s_slot >= 0 and s_slot < 9, "sickle in hotbar slots 0..8")
		if s_slot >= 0 and s_slot < 9:
			await send_key(KEY_1 + s_slot, 1)
			await send_mouse_click(MOUSE_BUTTON_RIGHT, world_to_screen(yard, cpos), 1)
			expect_eq(str(GameSession.farm.get_plot(Vector2i(0, 0)).get("state", "")), "tilled", "Harvested plot returns to tilled")
			expect_true(GameSession.inventory.count_item("cabbage") > pre_cab, "Harvest yields cabbage")

		var portal := yard.get_node_or_null("Portal_to_house") as Node2D
		expect_true(portal != null, "Portal_to_house exists")
		if portal != null:
			player.global_position = portal.global_position
			await get_tree().physics_frame
			await get_tree().physics_frame
			await send_key(KEY_E, 1)
			await get_tree().process_frame
			expect_eq(GameSession.current_map_id, "house", "[E] portal to_house still works")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F11-05", "Right-click consumes breakfast_bun & fruits anywhere in gameplay to restore stamina")
	ctx = await boot_main(true)
	GameSession.stamina.current = 50.0
	var app_s := find_inventory_slot("apple")
	var pre_app := GameSession.inventory.count_item("apple")
	var restore_amt := float(DataRegistry.get_item("apple").get("restore_stamina", 0.0))
	var sig_hit := [false]
	var cb := func(_c: float, _m: float) -> void: sig_hit[0] = true
	EventBus.stamina_changed.connect(cb)
	expect_true(app_s >= 0 and app_s < 9, "apple in hotbar slots 0..8")
	if app_s >= 0 and app_s < 9:
		await send_key(KEY_1 + app_s, 1)
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
	expect_true(restore_amt > 0.0, "apple has restore_stamina > 0")
	expect_eq(GameSession.inventory.count_item("apple"), pre_app - 1, "Right-click ate 1 apple")
	expect_true(absf(GameSession.stamina.current - minf(100.0, 50.0 + restore_amt)) < 0.05, "Stamina restored on right-click eat")
	expect_true(sig_hit[0], "stamina_changed emitted")
	if EventBus.stamina_changed.is_connected(cb):
		EventBus.stamina_changed.disconnect(cb)
	await teardown_main_clean(ctx)
	end_case()


# ==============================================================================
# F12: BGM Synthesis & AudioManager Looping Crossfade
# ==============================================================================
func _run_f12() -> void:
	begin_case("OT1-F12-01", "AudioManager.BGM_PATHS defines all 5 zones & files exist/load")
	var bgm_paths: Variant = get_script_const(AudioManager, "BGM_PATHS")
	expect_true(bgm_paths is Dictionary, "AudioManager.BGM_PATHS exists")
	if bgm_paths is Dictionary:
		var d := bgm_paths as Dictionary
		for zk in EXPECTED_5_BGM_KEYS:
			expect_true(d.has(zk), "BGM_PATHS has %s" % zk)
			var p := str(d.get(zk, ""))
			expect_true(is_valid_audio_file(p), "BGM file valid on disk for %s (%s)" % [zk, p])
			expect_true(safe_load_audio(p) != null, "BGM AudioStream loads for %s" % zk)
	end_case()

	begin_case("OT1-F12-02", "AudioManager.play_bgm() & stop_bgm() track current_bgm cleanly")
	expect_true(AudioManager.has_method("play_bgm"), "AudioManager.play_bgm exists")
	expect_true(AudioManager.has_method("stop_bgm"), "AudioManager.stop_bgm exists")
	if AudioManager.has_method("play_bgm") and AudioManager.has_method("stop_bgm"):
		AudioManager.call("play_bgm", "house", 0.2)
		expect_eq(str(AudioManager.get("current_bgm")), "house", "current_bgm becomes house")
		AudioManager.call("play_bgm", "town_market", 0.2)
		expect_eq(str(AudioManager.get("current_bgm")), "town_market", "current_bgm becomes town_market")
		AudioManager.call("stop_bgm")
		expect_eq(str(AudioManager.get("current_bgm")), "", "stop_bgm clears current_bgm")
	end_case()

	begin_case("OT1-F12-03", "AudioManager BGM is headless-safe (muted == true)")
	expect_true(AudioManager.muted, "AudioManager.muted == true in headless")
	expect_true(AudioManager.has_method("play_bgm"), "AudioManager.play_bgm exists")
	if AudioManager.has_method("play_bgm"):
		for zk in EXPECTED_5_BGM_KEYS:
			AudioManager.call("play_bgm", zk, 0.2)
			expect_eq(str(AudioManager.get("current_bgm")), zk, "current_bgm tracks %s" % zk)
		for ch in AudioManager.get_children():
			if ch is AudioStreamPlayer and str(ch.name).to_lower().contains("bgm"):
				expect_false((ch as AudioStreamPlayer).playing, "BGM player does not play in headless muted mode")
		AudioManager.call("stop_bgm")
	end_case()

	begin_case("OT1-F12-04", "TitleScreen & 4 map scenes trigger zone-appropriate BGM automatically")
	expect_true(ResourceLoader.exists("res://scenes/title_screen.tscn"), "title_screen.tscn exists")
	if ResourceLoader.exists("res://scenes/title_screen.tscn"):
		var t_packed := ResourceLoader.load("res://scenes/title_screen.tscn") as PackedScene
		var t_node := t_packed.instantiate()
		add_child(t_node)
		await get_tree().process_frame
		await get_tree().process_frame
		expect_eq(str(AudioManager.get("current_bgm")), "title", "TitleScreen sets current_bgm=title")
		remove_child(t_node)
		t_node.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	var ctx := await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	expect_eq(str(AudioManager.get("current_bgm")), "house", "House sets current_bgm=house")
	await switch_map(main_node, "home_yard", "from_house")
	expect_eq(str(AudioManager.get("current_bgm")), "home_yard", "HomeYard sets current_bgm=home_yard")
	await switch_map(main_node, "mountain", "from_yard")
	expect_eq(str(AudioManager.get("current_bgm")), "mountain", "Mountain sets current_bgm=mountain")
	await switch_map(main_node, "town_market", "from_home")
	expect_eq(str(AudioManager.get("current_bgm")), "town_market", "TownMarket sets current_bgm=town_market")
	if AudioManager.has_method("stop_bgm"):
		AudioManager.call("stop_bgm")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F12-05", "Calling play_bgm with already-active current_bgm is idempotent")
	if AudioManager.has_method("play_bgm"):
		AudioManager.call("play_bgm", "home_yard", 0.5)
		AudioManager.call("play_bgm", "home_yard", 0.5)
		expect_eq(str(AudioManager.get("current_bgm")), "home_yard", "current_bgm remains home_yard")
		AudioManager.call("stop_bgm")
	else:
		expect_true(false, "AudioManager.play_bgm missing")
	end_case()


# ==============================================================================
# F13: Upgraded & New SFX + Gameplay/UI Triggers
# ==============================================================================
func _run_f13() -> void:
	begin_case("OT1-F13-01", "AudioManager.SFX_PATHS contains all 12 SFX keys & valid WAV files")
	var sfx_paths: Variant = get_script_const(AudioManager, "SFX_PATHS")
	expect_true(sfx_paths is Dictionary, "AudioManager.SFX_PATHS exists")
	if sfx_paths is Dictionary:
		var d := sfx_paths as Dictionary
		for sk in EXPECTED_12_SFX_KEYS:
			expect_true(d.has(sk), "SFX_PATHS contains %s" % sk)
			var p := str(d.get(sk, ""))
			expect_true(is_valid_wav_file(p), "Valid WAV header & size for %s (%s)" % [sk, p])
			expect_true(AudioManager.play_sfx(sk), "play_sfx(%s) returns true" % sk)
	end_case()

	begin_case("OT1-F13-02", "Farming right-click & [E] actions trigger till, plant, water, harvest SFX")
	var ctx := await boot_story_main(true)
	var main_node := ctx.get("main", null) as Node
	var yard := await switch_map(main_node, "home_yard", "from_house")
	var player := yard.get_node_or_null("YSortWorld/Player") as CharacterBody2D if yard else null
	expect_true(yard != null and player != null, "HomeYard and Player loaded")
	if yard != null and player != null:
		var cpos := HomeYardLayoutData.get_cell_world_pos(Vector2i(0, 0))
		await snap_player_to(player, cpos + Vector2(0.0, 26.0))
		var spos := world_to_screen(yard, cpos)
		var s_hoe := find_inventory_slot("hoe")
		var s_seed := find_inventory_slot("apple_seed")
		var s_wat := find_inventory_slot("watering_can")
		var s_sic := find_inventory_slot("sickle")
		expect_true(s_hoe >= 0 and s_hoe < 9 and s_seed >= 0 and s_seed < 9 and s_wat >= 0 and s_wat < 9 and s_sic >= 0 and s_sic < 9,
			"hoe, apple_seed, watering_can, sickle all in hotbar 0..8")
		if s_hoe >= 0 and s_hoe < 9:
			await send_key(KEY_1 + s_hoe, 1)
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			expect_eq(AudioManager.last_sfx_played, "till", "Till triggers till SFX")

		if s_seed >= 0 and s_seed < 9:
			await send_key(KEY_1 + s_seed, 1)
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			expect_eq(AudioManager.last_sfx_played, "plant", "Plant triggers plant SFX")

		if s_wat >= 0 and s_wat < 9:
			await send_key(KEY_1 + s_wat, 1)
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			expect_eq(AudioManager.last_sfx_played, "water", "Water triggers water SFX")

		GameSession.farm.advance_day()
		GameSession.farm.water(Vector2i(0, 0))
		GameSession.farm.advance_day()
		EventBus.farm_changed.emit()
		await get_tree().process_frame
		if s_sic >= 0 and s_sic < 9:
			await send_key(KEY_1 + s_sic, 1)
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_RIGHT, spos, 1)
			expect_eq(AudioManager.last_sfx_played, "harvest", "Harvest triggers harvest SFX")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F13-03", "Eating breakfast_bun / fruit triggers eat SFX")
	ctx = await boot_main(true)
	GameSession.stamina.current = 50.0
	GameSession.inventory.add_item("breakfast_bun", 1)
	var app_s := find_inventory_slot("apple")
	expect_true(app_s >= 0 and app_s < 9, "apple in hotbar slots 0..8")
	if app_s >= 0 and app_s < 9:
		await send_key(KEY_1 + app_s, 1)
		AudioManager.last_sfx_played = ""
		await send_mouse_click(MOUSE_BUTTON_RIGHT, Vector2(640.0, 360.0), 1)
		expect_eq(AudioManager.last_sfx_played, "eat", "Right-click eating apple fires eat SFX")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F13-04", "Market, inspector, lottery & sleep triggers fire coin, packup, whistle, lottery, abacus")
	ctx = await boot_main(true)
	var market := ctx.get("market", null) as Node
	var ui := ctx.get("ui", null) as Node
	player = ctx.get("player", null) as CharacterBody2D
	expect_true(market != null and player != null and ui != null, "TownMarket, Player and UI loaded")
	if market != null and player != null and ui != null:
		expect_true(await open_empty_stall_via_r(ctx), "Stall opens")
		app_s = find_inventory_slot("apple")
		GameSession.place_inventory_item_on_stall_grid(app_s, 0, 0, 1, 1, 12)
		var done_btns := find_buttons_matching(get_stall_modal(ui), "完成", true)
		if not done_btns.is_empty():
			done_btns[0].pressed.emit()
			await get_tree().process_frame
		var npcs: Array = market.call("get_all_npcs")
		expect_true(not npcs.is_empty(), "Crowd NPCs present")
		if not npcs.is_empty():
			var npc := npcs[0] as Npc2D
			npc.force_start_offer_now(false, "apple")
			AudioManager.last_sfx_played = ""
			await send_key(KEY_E, 1)
			expect_eq(AudioManager.last_sfx_played, "coin", "Sale triggers coin SFX")
		var insp := market.call("get_inspector") as Inspector2D
		expect_true(insp != null, "Inspector2D present")
		if insp != null:
			insp.set_stall_state(true, TownLayoutData.PLAYER_START_POS)
			insp.spawn_near_for_test(TownLayoutData.PLAYER_START_POS + Vector2(-90.0, 0.0), Vector2.RIGHT)
			AudioManager.last_sfx_played = ""
			await get_tree().physics_frame
			await get_tree().physics_frame
			expect_eq(AudioManager.last_sfx_played, "whistle", "Inspector spotting triggers whistle SFX")
		AudioManager.last_sfx_played = ""
		await hold_r_to_pack_up(ctx)
		expect_eq(AudioManager.last_sfx_played, "packup", "Stall packup triggers packup SFX")
		var lot := TownLayoutData.get_building("b_lottery")
		expect_false(lot.is_empty(), "b_lottery building present")
		if not lot.is_empty():
			player.global_position = lot["door_pos"] as Vector2
			await get_tree().physics_frame
			await get_tree().physics_frame
			AudioManager.last_sfx_played = ""
			await send_key(KEY_E, 1)
			expect_eq(AudioManager.last_sfx_played, "lottery", "Lottery kiosk triggers lottery SFX")
			await send_key(KEY_E, 1)
	var house_ctrl := await switch_map(ctx["main"] as Node, "house", "from_yard")
	expect_true(house_ctrl != null, "House loaded")
	if house_ctrl != null:
		var hp := house_ctrl.get_node_or_null("YSortWorld/Player") as CharacterBody2D
		var bed := house_ctrl.get_node_or_null("Area_bed") as Node2D
		expect_true(hp != null and bed != null, "House player and Area_bed present")
		if hp != null and bed != null:
			hp.global_position = bed.global_position
			await get_tree().physics_frame
			await get_tree().physics_frame
			AudioManager.last_sfx_played = ""
			await send_key(KEY_E, 1)
			expect_eq(AudioManager.last_sfx_played, "abacus", "Sleeping at bed triggers abacus SFX")
	await teardown_main_clean(ctx)
	end_case()

	begin_case("OT1-F13-05", "Hotbar/UI clicks trigger ui_click & player movement triggers footstep")
	ctx = await boot_main(true)
	ui = ctx.get("ui", null) as Node
	player = ctx.get("player", null) as CharacterBody2D
	var hb := get_hotbar_hud(ui)
	expect_true(hb != null, "HotbarHUD present")
	if hb != null:
		var slots := get_hotbar_slots(hb)
		expect_true(slots.size() >= 2, "HotbarHUD has >= 2 slots")
		if slots.size() >= 2:
			AudioManager.last_sfx_played = ""
			await send_mouse_click(MOUSE_BUTTON_LEFT, get_control_viewport_rect(slots[1]).get_center(), 1)
			expect_eq(AudioManager.last_sfx_played, "ui_click", "Hotbar click triggers ui_click SFX")
	AudioManager.last_sfx_played = ""
	expect_true(player != null, "Player present")
	if player != null:
		Input.action_press("move_right")
		for _f in range(36):
			await get_tree().physics_frame
		Input.action_release("move_right")
		await get_tree().physics_frame
	expect_eq(AudioManager.last_sfx_played, "footstep", "Walking triggers footstep SFX")
	await teardown_main_clean(ctx)
	end_case()
