extends Node2D
## Tests for 10x expanded Shuangqiao Town layout, tight wall-to-wall building packing,
## worn-asphalt vs red-brick sidewalk stall rules, and door-to-door pedestrian Dijkstra routing.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")


func _ready() -> void:
	_test_town_scale_and_road_topology()
	_test_buildings_wall_to_wall_and_coverage()
	_test_stall_sidewalk_only_validation()
	_test_door_to_door_routing_and_bridges()
	print("test_town_layout_and_crowd: PASS")
	get_tree().quit(0)


func _test_town_scale_and_road_topology() -> void:
	var old_area := 2240.0 * 1260.0
	var new_area := TownLayoutData.WORLD_SIZE.x * TownLayoutData.WORLD_SIZE.y
	assert(new_area >= old_area * 10.0, "Town area must be >= 10x old demo (got %.2fx)" % (new_area / old_area))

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

	assert(TownLayoutData.is_walkable_surface(Vector2(3530.0, 2880.0)), "Center bridge must be walkable")
	assert(not TownLayoutData.is_walkable_surface(Vector2(2800.0, 2880.0)), "Canal water off-bridge must NOT be walkable")


func _test_buildings_wall_to_wall_and_coverage() -> void:
	var bldgs := TownLayoutData.get_buildings()
	assert(bldgs.size() >= 50, "Expected tight wall-to-wall roster of >= 50 buildings, got %d" % bldgs.size())

	var cats := {}
	var styles := {}
	var blocks := {}
	for b in bldgs:
		cats[str(b["category"])] = true
		styles[str(b["tex_key"])] = true
		var blk_key := "%d_%d_%d" % [int(round((b["pos"] as Vector2).y)), int(round((b["block_span"] as Vector2).x)), int(round((b["block_span"] as Vector2).y))]
		if not blocks.has(blk_key):
			blocks[blk_key] = []
		(blocks[blk_key] as Array).append(b)

	for req_cat in ["home", "shop", "school", "gov", "station", "factory", "clinic", "post", "lottery"]:
		assert(cats.has(req_cat), "Missing required town category: %s" % req_cat)
	assert(styles.size() >= 15, "Expected all 15 distinct architectural styles, got %d" % styles.size())

	# Verify wall-to-wall flush seams within every block segment (zero exposed ground gaps between buildings)
	for bk in blocks.keys():
		var arr: Array = blocks[bk]
		arr.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
			return (a["pos"] as Vector2).x < (b["pos"] as Vector2).x
		)
		for i in range(arr.size() - 1):
			var ba: Dictionary = arr[i]
			var bb: Dictionary = arr[i + 1]
			var right_a := (ba["pos"] as Vector2).x + float(ba["target_w"]) * 0.5
			var left_b := (bb["pos"] as Vector2).x - float(bb["target_w"]) * 0.5
			assert(left_b - right_a <= 1.0,
				"Exposed gap %.1fpx between %s and %s inside block %s" % [left_b - right_a, str(ba["id"]), str(bb["id"]), bk])


func _test_stall_sidewalk_only_validation() -> void:
	var p := TownLayoutData.PLAYER_START_POS
	# Valid: storefront red-brick sidewalk right in front of Coop
	var ok_res := TownLayoutData.validate_stall_placement(Vector2(3280.0, 2402.0), p)
	assert(bool(ok_res.get("ok", false)), "Storefront red-brick sidewalk must allow stall: %s" % str(ok_res.get("reason", "")))

	# Invalid: on worn asphalt road in front of Old Street
	var road_res := TownLayoutData.validate_stall_placement(Vector2(3280.0, 2555.0), p)
	assert(not bool(road_res.get("ok", false)) and str(road_res.get("reason", "")).contains("马路"),
		"Worn asphalt road must reject stall placement")

	# Invalid: vertical bridge avenue asphalt road
	var vroad_res := TownLayoutData.validate_stall_placement(Vector2(3530.0, 2402.0), p)
	assert(not bool(vroad_res.get("ok", false)), "Vertical asphalt roadway must reject stall placement")


func _test_door_to_door_routing_and_bridges() -> void:
	var route := TownLayoutData.find_route("b_town_gov", "b_r5_e2")
	assert(route.size() >= 5, "Cross-town route must traverse intersections/bridge")
	var orig := TownLayoutData.get_building("b_town_gov")
	var dest := TownLayoutData.get_building("b_r5_e2")
	assert(route[0].distance_to(orig["door_pos"] as Vector2) < 1.0, "Route must begin at origin door")
	assert(route[route.size() - 1].distance_to(dest["door_pos"] as Vector2) < 1.0, "Route must end at destination door")

	var rng := RandomNumberGenerator.new()
	rng.seed = 2026
	for _i in range(25):
		var trip := TownLayoutData.pick_random_trip(TownLayoutData.PLAYER_START_POS, rng)
		var wp: PackedVector2Array = trip["waypoints"]
		assert(wp.size() >= 3 and str(trip["origin_id"]) != str(trip["dest_id"]))
