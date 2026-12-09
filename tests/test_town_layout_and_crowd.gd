extends Node2D
## Tests for 10x expanded Shuangqiao Town organic layout, R3 red-brick shop coverage,
## unified outer paving & grass removal, road-safe curbstones & dashes, scattered props,
## stall placement rules, and door-to-door pedestrian Dijkstra routing.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownGroundLayer := preload("res://src/town_2d/town_ground_layer.gd")
const TownWorldBuilder := preload("res://src/town_2d/town_world_builder.gd")


func _ready() -> void:
	_test_town_scale_and_road_topology()
	_test_buildings_organic_layout_and_coverage()
	_test_stall_sidewalk_only_validation()
	_test_door_to_door_routing_and_bridges()
	await _test_r3_ground_tiling_curbs_props_and_grass_removal()
	print("test_town_layout_and_crowd: PASS")
	get_tree().quit(0)


func _test_town_scale_and_road_topology() -> void:
	var baseline_area := 2240.0 * 1260.0
	var new_area := TownLayoutData.WORLD_SIZE.x * TownLayoutData.WORLD_SIZE.y
	assert(new_area >= baseline_area * 10.0, "Town area must be >= 10x baseline layout (got %.2fx)" % (new_area / baseline_area))

	var deg: Dictionary = {}
	for k in TownLayoutData.GRAPH_NODES.keys():
		deg[k] = 0
	for e in TownLayoutData.GRAPH_EDGES:
		deg[str(e[0])] = int(deg[str(e[0])]) + 1
		deg[str(e[1])] = int(deg[str(e[1])]) + 1

	var has_crossroads := false
	var has_t_junction := false
	for k in deg.keys():
		if int(deg[k]) >= 4:
			has_crossroads = true
		elif int(deg[k]) == 3:
			has_t_junction = true
	assert(has_crossroads, "Road graph must have 4-way crossroads")
	assert(has_t_junction, "Road graph must have T-junctions")

	assert(TownLayoutData.is_walkable_surface(Vector2(float(TownLayoutData.BRIDGES[1]["x"]), float(TownLayoutData.BRIDGES[1]["y"]))), "Center bridge must be walkable")
	assert(not TownLayoutData.is_walkable_surface(Vector2(2800.0, float(TownLayoutData.BRIDGES[1]["y"]))), "Canal water off-bridge must NOT be walkable")

	# Intricate staggered non-grid road check: >= 8 distinct horizontal road center Ys & asymmetric bridges
	var h_ys := {}
	for rd in TownLayoutData.ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_ys[int(round(float(rd["center"])))] = true
	assert(h_ys.size() >= 8, "Intricate road network must have >= 8 staggered horizontal Ys, got %d" % h_ys.size())
	var bw_x := float(TownLayoutData.BRIDGES[0]["x"])
	var bc_x := float(TownLayoutData.BRIDGES[1]["x"])
	var be_x := float(TownLayoutData.BRIDGES[2]["x"])
	assert(not is_equal_approx(bc_x - bw_x, be_x - bc_x), "Bridges should be asymmetrically placed")


func _test_buildings_organic_layout_and_coverage() -> void:
	var bldgs := TownLayoutData.get_buildings()
	assert(bldgs.size() == 52, "Expected exact roster of 52 buildings, got %d" % bldgs.size())
	var bldg_textures := {}
	for k in TownLayoutData.TEX_PATHS.keys():
		var t := load(str(TownLayoutData.TEX_PATHS[k])) as Texture2D
		assert(t != null, "Missing building texture %s" % str(TownLayoutData.TEX_PATHS[k]))
		if t != null:
			bldg_textures[k] = t

	var cats := {}
	var styles := {}
	var blocks := {}
	var distinct_base_ys := {}
	var interact_count := 0

	for b in bldgs:
		cats[str(b["category"])] = true
		styles[str(b["tex_key"])] = true
		if not str(b.get("interact_id", "")).is_empty():
			interact_count += 1
		var by_key := int(round(float(b["base_y"])))
		distinct_base_ys[by_key] = true

		var blk_key := "%d_%d_%d" % [by_key, int(round((b["block_span"] as Vector2).x)), int(round((b["block_span"] as Vector2).y))]
		if not blocks.has(blk_key):
			blocks[blk_key] = []
		(blocks[blk_key] as Array).append(b)

	for req_cat in ["home", "shop", "school", "gov", "station", "factory", "clinic", "post", "lottery"]:
		assert(cats.has(req_cat), "Missing required town category: %s" % req_cat)
	assert(styles.size() >= 15, "Expected all 15 distinct architectural styles, got %d" % styles.size())
	assert(interact_count == 30, "Expected 30 interactable buildings, got %d" % interact_count)

	for b in bldgs:
		assert(is_zero_approx(float(b["y_offset"])), "All road-hugging buildings must sit flush (y_offset = 0.0), got %s for %s" % [str(b["y_offset"]), str(b["id"])])
		var bt: Texture2D = bldg_textures.get(str(b["tex_key"]), null) as Texture2D
		if bt != null:
			assert(absf(float(b["target_w"]) - float(bt.get_width())) < 0.5,
				"Building %s (%s) must render at Scale=1.0 (target_w=%.1f vs png_w=%d)" % [str(b["id"]), str(b["tex_key"]), float(b["target_w"]), bt.get_width()])
	assert(distinct_base_ys.size() >= 8, "Expected >= 8 distinct road-hugging building rows, got %d" % distinct_base_ys.size())

	# Verify all Row 5 roofs stay south of south canal coping AND no building visual rect overlaps any road
	var canal_bot := TownLayoutData.CANAL_SOUTH_CURB_Y + 30.0
	for b in bldgs:
		var bp: Vector2 = b["pos"]
		var bw := float(b["target_w"])
		var aspect := float(TownLayoutData.TEX_ASPECT.get(str(b["tex_key"]), 0.85))
		var vis_h := bw * aspect
		var vis_top := bp.y - vis_h
		var vis_rect := Rect2(bp.x - bw * 0.5, vis_top, bw, vis_h)
		if bp.y > canal_bot:
			assert(vis_top >= canal_bot,
				"South building %s visual top %.1f overhangs canal coping %.1f" % [str(b["id"]), vis_top, canal_bot])
		for rd in TownLayoutData.ASPHALT_ROADS:
			assert(not vis_rect.intersects((rd["rect"] as Rect2).grow(-1.0)),
				"Building %s visual rect %s overlaps road %s" % [str(b["id"]), str(vis_rect), str(rd["id"])])

	# Verify non-overlapping footprints within blocks, road/bridge clearance, and presence of courtyard gaps
	var found_courtyard_gap := false
	for bk in blocks.keys():
		var arr: Array = blocks[bk]
		arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).x < (b["pos"] as Vector2).x
		)
		for i in range(arr.size()):
			var ba: Dictionary = arr[i]
			var col_a: Rect2 = ba["col_rect"]
			var bs: Vector2 = ba["block_span"]
			var left_edge := (ba["pos"] as Vector2).x - float(ba["target_w"]) * 0.5
			var right_edge := (ba["pos"] as Vector2).x + float(ba["target_w"]) * 0.5
			assert(left_edge >= bs.x - 0.5 and right_edge <= bs.y + 0.5,
				"Building %s exceeds block span [%.1f, %.1f]" % [str(ba["id"]), bs.x, bs.y])

			for rd in TownLayoutData.ASPHALT_ROADS:
				assert(not col_a.intersects(rd["rect"] as Rect2),
					"Building %s collider overlaps road %s" % [str(ba["id"]), str(rd["id"])])
			for br in TownLayoutData.BRIDGES:
				assert(not col_a.intersects(br["walk_rect"] as Rect2),
					"Building %s collider overlaps bridge %s" % [str(ba["id"]), str(br["id"])])

			if i < arr.size() - 1:
				var bb: Dictionary = arr[i + 1]
				var col_b: Rect2 = bb["col_rect"]
				if col_a.intersects(col_b):
					var inter := col_a.intersection(col_b)
					assert(inter.size.x <= 6.0,
						"Unintended collider overlap %.1fpx between %s and %s" % [inter.size.x, str(ba["id"]), str(bb["id"])])
				var right_a := (ba["pos"] as Vector2).x + float(ba["target_w"]) * 0.5
				var left_b := (bb["pos"] as Vector2).x - float(bb["target_w"]) * 0.5
				if left_b - right_a > 4.0:
					found_courtyard_gap = true
	assert(found_courtyard_gap, "Expected intentional courtyard gaps > 4.0px in organic blocks")


func _test_stall_sidewalk_only_validation() -> void:
	var p := TownLayoutData.PLAYER_START_POS
	# Valid: grey stone paving right in front of Coop
	var ok_res := TownLayoutData.validate_stall_placement(p, p)
	assert(bool(ok_res.get("ok", false)), "Grey stone apron must allow stall: %s" % str(ok_res.get("reason", "")))

	# Valid: arbitrary open grey stone plaza south of canal (Requirement 1)
	var south_open := Vector2(3100.0, TownLayoutData.CANAL_GRASS_TOP + 220.0)
	var south_res := TownLayoutData.validate_stall_placement(south_open, south_open)
	assert(bool(south_res.get("ok", false)), "Open grey stone area south of canal must allow stall: %s" % str(south_res.get("reason", "")))

	# Invalid: on worn asphalt road in front of Old Street
	var road_res := TownLayoutData.validate_stall_placement(p + Vector2(0.0, 148.0), p)
	assert(not bool(road_res.get("ok", false)) and str(road_res.get("reason", "")).contains("马路"),
		"Worn asphalt road must reject stall placement")

	# Invalid: vertical bridge avenue asphalt road
	var vroad_res := TownLayoutData.validate_stall_placement(Vector2(float(TownLayoutData.BRIDGES[1]["x"]), p.y), p)
	assert(not bool(vroad_res.get("ok", false)), "Vertical asphalt roadway must reject stall placement")


func _test_door_to_door_routing_and_bridges() -> void:
	var route := TownLayoutData.find_route("b_town_gov", "b_r5_e2")
	assert(route.size() >= 5, "Cross-town route must traverse intersections/bridge")
	var orig := TownLayoutData.get_building("b_town_gov")
	var dest := TownLayoutData.get_building("b_r5_e2")
	assert(route[0].distance_to(orig["door_pos"] as Vector2) < 1.0, "Route must begin at origin door")
	assert(route[route.size() - 1].distance_to(dest["door_pos"] as Vector2) < 1.0, "Route must end at destination door")

	# Verify full connectivity from b_coop to all 78 other buildings
	for b in TownLayoutData.get_buildings():
		var bid := str(b["id"])
		if bid == "b_coop":
			continue
		var r := TownLayoutData.find_route("b_coop", bid)
		assert(r.size() >= 2, "Expected connected route from b_coop to %s" % bid)

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for _i in range(25):
		var trip := TownLayoutData.pick_random_trip(TownLayoutData.PLAYER_START_POS, rng)
		var wp: PackedVector2Array = trip["waypoints"]
		assert(wp.size() >= 3 and str(trip["origin_id"]) != str(trip["dest_id"]))


func _test_r3_ground_tiling_curbs_props_and_grass_removal() -> void:
	# 1. Red bricks canceled: get_shop_brick_rects() is empty and uniform grey stone covers all buildings
	var shop_rects := TownLayoutData.get_shop_brick_rects()
	assert(shop_rects.is_empty(), "Red brick aprons must be canceled (get_shop_brick_rects() empty)")

	var shop_count := 0
	for b in TownLayoutData.get_buildings():
		if str(b["category"]) != "shop":
			continue
		shop_count += 1
		var bid := str(b["id"])
		var bp: Vector2 = b["pos"]
		assert(TownLayoutData.is_point_on_grey_paver(b["door_pos"] as Vector2), "Shop %s door_pos must be on grey paver" % bid)
		assert(TownLayoutData.is_point_on_grey_paver(b["street_pos"] as Vector2), "Shop %s street_pos must be on grey paver" % bid)
		assert(TownLayoutData.is_point_on_grey_paver(Vector2(bp.x, bp.y + 16.0)), "Shop %s front apron must be on grey paver" % bid)
	assert(shop_count == 22, "Expected 22 shop buildings, got %d" % shop_count)

	# 2. Zero curbs inside ASPHALT_ROADS interior or blocking alley mouths rd_v_aw / rd_v_ae
	var curbs := TownLayoutData.get_curb_segments()
	assert(not curbs.is_empty(), "Curb segments must not be empty")
	var bad_probe_pts := [
		Vector2(3560.0, 2680.0),
		Vector2(3560.0, 3435.0),
		Vector2(5880.0, 836.0),
		Vector2(5880.0, 1750.0),
	]
	for seg in curbs:
		var cr: Rect2 = seg["rect"]
		for rd in TownLayoutData.ASPHALT_ROADS:
			var r_inner := (rd["rect"] as Rect2).grow(-0.5)
			assert(not cr.intersects(r_inner), "Curb rect %s intersects road %s interior" % [str(cr), str(rd["id"])])
		for pt in bad_probe_pts:
			var probe := Rect2(pt - Vector2(6.0, 6.0), Vector2(12.0, 12.0))
			assert(not cr.intersects(probe), "Curb rect %s falsely covers probe point %s" % [str(cr), str(pt)])
	for i in range(curbs.size()):
		for j in range(i + 1, curbs.size()):
			var ra: Rect2 = curbs[i]["rect"]
			var rb: Rect2 = curbs[j]["rect"]
			if ra.intersects(rb):
				var inter := ra.intersection(rb)
				assert(inter.size.x * inter.size.y <= 1.0,
					"Curb self-overlap between %s and %s (area=%.1f)" % [str(ra), str(rb), inter.size.x * inter.size.y])

	# 2b. Zero phantom T-junction corner fillets
	var fillets := TownLayoutData.get_road_corner_fillets()
	assert(fillets.size() >= 60, "Expected >= 60 genuine turning fillets, got %d" % fillets.size())
	for fl in fillets:
		var cpt: Vector2 = fl["corner"]
		var sx := float(fl["sx"])
		var sy := float(fl["sy"])
		assert(TownLayoutData.is_point_on_asphalt_road(cpt + Vector2(sx * 8.0, -sy * 8.0)),
			"Phantom T-junction fillet at %s missing horizontal road continuation" % str(cpt))
		assert(TownLayoutData.is_point_on_asphalt_road(cpt + Vector2(-sx * 8.0, sy * 8.0)),
			"Phantom T-junction fillet at %s missing vertical road continuation" % str(cpt))

	# 3. Zero road dashes inside intersection crossings or canal band
	var dashes := TownLayoutData.get_road_dash_rects()
	assert(dashes.size() >= 40, "Expected road dashes across town")
	var h_roads: Array[Rect2] = []
	var v_roads: Array[Rect2] = []
	for rd in TownLayoutData.ASPHALT_ROADS:
		if str(rd["dir"]) == "h":
			h_roads.append(rd["rect"] as Rect2)
		else:
			v_roads.append(rd["rect"] as Rect2)
	var crossings: Array[Rect2] = []
	for hr in h_roads:
		for vr in v_roads:
			if hr.intersects(vr):
				crossings.append(hr.intersection(vr).grow(12.0))
	var canal_band := Rect2(0.0, TownLayoutData.CANAL_WALL_Y, TownLayoutData.WORLD_SIZE.x, TownLayoutData.CANAL_SOUTH_CURB_Y + 30.0 - TownLayoutData.CANAL_WALL_Y)
	for d in dashes:
		assert(not d.intersects(canal_band), "Road dash must not overlap canal band")
		for cx_box in crossings:
			assert(not d.intersects(cx_box), "Road dash %s overlaps intersection interior %s" % [str(d), str(cx_box)])

	# 4. Scattered props clearance against roads, bridges, and PLAYER_START_POS stall zone,
	#    plus full 8-type coverage and Rows 1-4 street/courtyard distribution
	var props := TownLayoutData.get_scattered_props()
	assert(props.size() >= 50, "Expected >= 50 scattered environmental props, got %d" % props.size())
	var prop_type_counts := {}
	for pk in TownLayoutData.PROP_TEX_PATHS.keys():
		prop_type_counts[pk] = 0
	var rows_1_to_4_count := 0
	var p_start := TownLayoutData.PLAYER_START_POS
	var player_stall_zone := Rect2(p_start.x - 82.0, p_start.y - 38.0, 164.0, 76.0)
	for pr in props:
		var ptype := str(pr["type"])
		prop_type_counts[ptype] = int(prop_type_counts.get(ptype, 0)) + 1
		var ppos: Vector2 = pr["pos"]
		if ppos.y < TownLayoutData.CANAL_WALL_Y - 120.0:
			rows_1_to_4_count += 1
		var hw := float(pr["target_w"]) * 0.45
		var pbox := Rect2(ppos.x - hw, ppos.y - 12.0, hw * 2.0, 18.0)
		for rd in TownLayoutData.ASPHALT_ROADS:
			assert(not pbox.intersects(rd["rect"] as Rect2), "Prop %s overlaps road %s" % [ptype, str(rd["id"])])
		for br in TownLayoutData.BRIDGES:
			assert(not pbox.intersects(br["walk_rect"] as Rect2), "Prop %s overlaps bridge %s" % [ptype, str(br["id"])])
		assert(not pbox.intersects(player_stall_zone), "Prop %s overlaps PLAYER_START_POS stall zone" % ptype)
	for pk in TownLayoutData.PROP_TEX_PATHS.keys():
		assert(int(prop_type_counts.get(pk, 0)) >= 1,
			"Expected >= 1 placed instance of prop type %s, got 0" % pk)
	assert(rows_1_to_4_count >= 30,
		"Expected >= 30 scattered props in Rows 1-4 (y < CANAL_WALL_Y - 120), got %d" % rows_1_to_4_count)

	# 5. Outer paving south coverage + zero OrganicMeadow children on TownGroundLayer
	var outer_rects := TownLayoutData.get_outer_paving_rects()
	assert(not outer_rects.is_empty(), "Outer paving rects must not be empty")
	for rd in TownLayoutData.ASPHALT_ROADS:
		var r_inner := (rd["rect"] as Rect2).grow(-0.5)
		for orr in outer_rects:
			assert(not orr.intersects(r_inner), "Outer paving rect must not overlap road %s interior" % str(rd["id"]))
	for south_pt: Vector2 in [Vector2(800.0, 5140.0), Vector2(3100.0, 4240.0), Vector2(5600.0, 4240.0), Vector2(7600.0, 5100.0), Vector2(3100.0, 5200.0)]:
		var covered := false
		for orr in outer_rects:
			if orr.has_point(south_pt):
				covered = true
				break
		assert(covered, "Outer paving must cover south point %s" % str(south_pt))

	var ground := TownGroundLayer.new()
	add_child(ground)
	await get_tree().process_frame
	for ch in ground.get_children():
		assert(not ch.name.begins_with("OrganicMeadow"), "OrganicMeadow grass node must be removed, found %s" % ch.name)
		assert(not (ch is ColorRect), "Unexpected ColorRect child in TownGroundLayer: %s" % ch.name)
	ground.queue_free()
	await get_tree().process_frame

	# 6. Full TownWorldBuilder.build() check
	var root := Node2D.new()
	var water := ColorRect.new()
	water.name = "WaterOverlay"
	root.add_child(water)
	var col_root := StaticBody2D.new()
	col_root.name = "CanalAndWorldColliders"
	root.add_child(col_root)
	var ysort := Node2D.new()
	ysort.name = "YSortWorld"
	root.add_child(ysort)
	add_child(root)

	var build_res := TownWorldBuilder.build(root, ysort, col_root, water, null)
	await get_tree().process_frame
	assert(int(build_res.get("building_count", 0)) == 52, "TownWorldBuilder must place all 52 buildings")
	assert(int(build_res.get("prop_count", 0)) > 0, "TownWorldBuilder must place scattered props")

	# Verify per-bridge balustrade railing colliders and open inner bridge deck
	var col_rects: Array[Rect2] = []
	for ch in col_root.get_children():
		if ch is CollisionShape2D and (ch as CollisionShape2D).shape is RectangleShape2D:
			var cs := ch as CollisionShape2D
			var sz: Vector2 = (cs.shape as RectangleShape2D).size
			col_rects.append(Rect2(cs.position - sz * 0.5, sz))
	for br in TownLayoutData.BRIDGES:
		var wr: Rect2 = br["walk_rect"]
		var bx := float(br["x"])
		var by := float(br["y"])
		var rail_l_hit := false
		var rail_r_hit := false
		var deck_blocked := false
		for cr in col_rects:
			if cr.has_point(Vector2(wr.position.x - 16.0, by)):
				rail_l_hit = true
			if cr.has_point(Vector2(wr.end.x + 16.0, by)):
				rail_r_hit = true
			if cr.has_point(Vector2(bx, by)):
				deck_blocked = true
		assert(rail_l_hit and rail_r_hit, "Bridge %s missing left/right balustrade railing colliders" % str(br["id"]))
		assert(not deck_blocked, "Bridge %s center deck must not be blocked by collider" % str(br["id"]))

	# Verify player sit sheet scale matches standing scale (height >= 190px per cell)
	var sit_tex := load("res://assets/sprites_2d/player/player_sit_sheet.png") as Texture2D
	assert(sit_tex != null, "Missing player_sit_sheet.png")
	if sit_tex != null:
		var sit_img := sit_tex.get_image()
		var max_y := 0
		var min_y := 256
		for y in range(256):
			for x in range(256):
				if sit_img.get_pixel(x, y).a > 0.08:
					min_y = mini(min_y, y)
					max_y = maxi(max_y, y)
		assert(max_y - min_y >= 190, "Player sitting frame too small (h=%d < 190)" % (max_y - min_y))

	var bldgs_node := ysort.get_node_or_null("Buildings")
	var props_node := ysort.get_node_or_null("Props")
	var ground_node := root.get_node_or_null("TownGroundLayer")
	assert(bldgs_node != null and bldgs_node.get_child_count() == 52, "YSortWorld/Buildings must have 52 children")
	assert(props_node != null and props_node.get_child_count() > 0, "YSortWorld/Props must have > 0 children")
	assert(ground_node != null and ground_node.get_child_count() == 0, "TownGroundLayer must have 0 meadow children")

	root.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame
