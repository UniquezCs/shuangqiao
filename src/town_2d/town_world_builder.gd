class_name TownWorldBuilder
extends RefCounted
## Instantiates the 10x expanded 1990s Shuangqiao Town ground, bridges, canal colliders, and buildings.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownGroundLayer := preload("res://src/town_2d/town_ground_layer.gd")
const TownLayoutStore := preload("res://src/town_2d/town_layout_store.gd")
const BRIDGE_TEX := preload("res://assets/sprites_2d/town/prop_stone_bridge.png")


static func build(scene_root: Node2D, ysort_world: Node2D, colliders_root: StaticBody2D, water_rect: ColorRect, player: CharacterBody2D) -> Dictionary:
	var tex_cache: Dictionary = {}
	for k in TownLayoutData.TEX_PATHS.keys():
		var path := str(TownLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(path):
			tex_cache[k] = load(path) as Texture2D

	var prop_cache: Dictionary = {}
	for pk in TownLayoutData.PROP_TEX_PATHS.keys():
		var ppath := str(TownLayoutData.PROP_TEX_PATHS[pk])
		if ResourceLoader.exists(ppath):
			prop_cache[pk] = load(ppath) as Texture2D

	# 1. Remove legacy static 2240x1260 ground / bridges / colliders if still present
	for legacy_name in ["GroundBase", "BridgeWest", "BridgeEast"]:
		var n := scene_root.get_node_or_null(legacy_name)
		if n != null:
			n.queue_free()

	# 2. Add modular 7040x4096 ground renderer
	var existing_ground := scene_root.get_node_or_null("TownGroundLayer")
	if existing_ground != null:
		existing_ground.queue_free()
	var ground := TownGroundLayer.new()
	ground.name = "TownGroundLayer"
	scene_root.add_child(ground)
	scene_root.move_child(ground, 1)

	# 3. Expand water shimmer shader overlay over full 7040px canal width
	if water_rect:
		water_rect.offset_left = 0.0
		water_rect.offset_top = TownLayoutData.CANAL_WATER_TOP - 8.0
		water_rect.offset_right = TownLayoutData.WORLD_SIZE.x
		water_rect.offset_bottom = TownLayoutData.CANAL_WATER_BOTTOM + 6.0

	# 4. Place the 3 stone arch bridges
	for old_b in scene_root.get_children():
		if old_b.name.begins_with("BridgeSpan_"):
			old_b.queue_free()
	for br in TownLayoutData.BRIDGES:
		var sp := Sprite2D.new()
		sp.name = "BridgeSpan_%s" % str(br["id"])
		sp.texture = BRIDGE_TEX
		sp.z_index = -5
		sp.position = Vector2(float(br["x"]), float(br["y"]))
		sp.scale = br["scale"]
		scene_root.add_child(sp)
		if water_rect:
			scene_root.move_child(sp, water_rect.get_index() + 1)

	# 5. Rebuild world perimeter, dynamic canal colliders, and per-bridge stone railing colliders
	if colliders_root:
		for c in colliders_root.get_children():
			colliders_root.remove_child(c)
			c.queue_free()
		var w := TownLayoutData.WORLD_SIZE.x
		var lim := TownLayoutData.CAMERA_LIMIT_RECT
		var thick := 80.0
		_add_rect_col(colliders_root, Vector2(lim.position.x + lim.size.x * 0.5, lim.position.y - thick * 0.5), Vector2(lim.size.x + thick * 2.0, thick))
		_add_rect_col(colliders_root, Vector2(lim.position.x + lim.size.x * 0.5, lim.end.y + thick * 0.5), Vector2(lim.size.x + thick * 2.0, thick))
		_add_rect_col(colliders_root, Vector2(lim.position.x - thick * 0.5, lim.position.y + lim.size.y * 0.5), Vector2(thick, lim.size.y + thick * 2.0))
		_add_rect_col(colliders_root, Vector2(lim.end.x + thick * 0.5, lim.position.y + lim.size.y * 0.5), Vector2(thick, lim.size.y + thick * 2.0))

		# Sort bridges left-to-right so canal segments cleanly flank each bridge's inner walkway deck
		var sorted_bridges := TownLayoutData.BRIDGES.duplicate()
		sorted_bridges.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return float(a["x"]) < float(b["x"]))

		var canal_y := (TownLayoutData.CANAL_WALL_Y + TownLayoutData.CANAL_GRASS_TOP) * 0.5
		var canal_h := TownLayoutData.CANAL_GRASS_TOP - TownLayoutData.CANAL_WALL_Y - 8.0
		var cursor_x := 0.0
		for br in sorted_bridges:
			var wr: Rect2 = br["walk_rect"]
			var br_x := float(br["x"])
			var br_y := float(br["y"])
			var br_sc: Vector2 = br["scale"]
			if wr.position.x > cursor_x:
				_add_rect_col(colliders_root, Vector2((cursor_x + wr.position.x) * 0.5, canal_y), Vector2(wr.position.x - cursor_x, canal_h))
			cursor_x = maxf(cursor_x, wr.end.x)

			# Explicit left & right stone balustrade colliders matching the visual sprite rails (x=8..42, 120..154 of 162px width)
			var rail_w := maxf(24.0, 36.0 * br_sc.x)
			var rail_h := maxf(wr.size.y - 14.0, 330.0 * br_sc.y - 16.0)
			_add_rect_col(colliders_root, Vector2(wr.position.x - rail_w * 0.5, br_y), Vector2(rail_w, rail_h))
			_add_rect_col(colliders_root, Vector2(wr.end.x + rail_w * 0.5, br_y), Vector2(rail_w, rail_h))
		if cursor_x < w:
			_add_rect_col(colliders_root, Vector2((cursor_x + w) * 0.5, canal_y), Vector2(w - cursor_x, canal_h))

	# 6. Populate all ~56 diverse 1990s buildings under YSortWorld/Buildings
	var buildings_container := ysort_world.get_node_or_null("Buildings") as Node2D
	if buildings_container != null:
		buildings_container.queue_free()
	buildings_container = Node2D.new()
	buildings_container.name = "Buildings"
	buildings_container.y_sort_enabled = true
	ysort_world.add_child(buildings_container)

	for spec in TownLayoutData.get_buildings():
		var tex_key := str(spec.get("tex_key", "courtyard_house"))
		var tex: Texture2D = tex_cache.get(tex_key, tex_cache.get("grocery", null))
		if tex == null:
			continue
		buildings_container.add_child(TownLayoutStore.spawn_building_node(spec, tex))

	# 6b. Populate scattered environmental props under YSortWorld/Props
	var props_container := ysort_world.get_node_or_null("Props") as Node2D
	if props_container != null:
		props_container.queue_free()
	props_container = Node2D.new()
	props_container.name = "Props"
	props_container.y_sort_enabled = true
	ysort_world.add_child(props_container)

	var props_list := TownLayoutData.get_scattered_props()
	for idx in range(props_list.size()):
		var p_spec := props_list[idx]
		var p_type := str(p_spec.get("type", ""))
		var p_tex: Texture2D = prop_cache.get(p_type, null)
		if p_tex == null:
			continue
		props_container.add_child(TownLayoutStore.spawn_prop_node(p_spec, "Prop_%s_%d" % [p_type, idx], p_tex))

	# 6c. Apply permanent layout overrides (active in all builds)
	TownLayoutStore.apply_to_world(buildings_container, props_container, tex_cache, prop_cache)

	# 7. Position Player2D at Central Crossroads & update Camera2D world limits
	if player:
		player.global_position = TownLayoutData.PLAYER_START_POS
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			var lim := TownLayoutData.CAMERA_LIMIT_RECT
			cam.limit_left = int(lim.position.x)
			cam.limit_top = int(lim.position.y)
			cam.limit_right = int(lim.end.x)
			cam.limit_bottom = int(lim.end.y)
			cam.reset_smoothing()

	return {"building_count": buildings_container.get_child_count(), "prop_count": props_container.get_child_count()}


static func _add_rect_col(parent_body: StaticBody2D, center_pos: Vector2, size_vec: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size_vec
	cs.shape = sh
	cs.position = center_pos
	parent_body.add_child(cs)
