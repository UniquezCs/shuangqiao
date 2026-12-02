class_name TownWorldBuilder
extends RefCounted
## Instantiates the 10x expanded 1990s Shuangqiao Town ground, bridges, canal colliders, and buildings.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownGroundLayer := preload("res://src/town_2d/town_ground_layer.gd")
const BRIDGE_TEX := preload("res://assets/sprites_2d/town/prop_stone_bridge.png")


static func build(scene_root: Node2D, ysort_world: Node2D, colliders_root: StaticBody2D, water_rect: ColorRect, player: CharacterBody2D) -> Dictionary:
	var tex_cache: Dictionary = {}
	for k in TownLayoutData.TEX_PATHS.keys():
		var path := str(TownLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(path):
			tex_cache[k] = load(path) as Texture2D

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

	# 5. Rebuild world perimeter + 4-segment canal colliders (leaving bridges open!)
	if colliders_root:
		for c in colliders_root.get_children():
			colliders_root.remove_child(c)
			c.queue_free()
		var w := TownLayoutData.WORLD_SIZE.x
		var h := TownLayoutData.WORLD_SIZE.y
		_add_rect_col(colliders_root, Vector2(w * 0.5, 24.0), Vector2(w, 48.0))
		_add_rect_col(colliders_root, Vector2(w * 0.5, h - 24.0), Vector2(w, 48.0))
		_add_rect_col(colliders_root, Vector2(24.0, h * 0.5), Vector2(48.0, h))
		_add_rect_col(colliders_root, Vector2(w - 24.0, h * 0.5), Vector2(48.0, h))

		# 4 Canal segments across the 3 bridges (bridges at x=1960, 3530, 5060 with +/-76 half-width)
		var canal_y := (TownLayoutData.CANAL_WALL_Y + TownLayoutData.CANAL_GRASS_TOP) * 0.5
		var canal_h := TownLayoutData.CANAL_GRASS_TOP - TownLayoutData.CANAL_WALL_Y - 12.0
		var spans := [
			[0.0, 1882.0],
			[2038.0, 3452.0],
			[3608.0, 4982.0],
			[5138.0, w],
		]
		for span in spans:
			var x0 := float(span[0])
			var x1 := float(span[1])
			_add_rect_col(colliders_root, Vector2((x0 + x1) * 0.5, canal_y), Vector2(x1 - x0, canal_h))

	# 6. Populate all ~56 diverse 1990s buildings under YSortWorld/Buildings
	var buildings_container := ysort_world.get_node_or_null("Buildings") as Node2D
	if buildings_container != null:
		buildings_container.queue_free()
	buildings_container = Node2D.new()
	buildings_container.name = "Buildings"
	buildings_container.y_sort_enabled = true
	ysort_world.add_child(buildings_container)

	var placed_list: Array[Dictionary] = []
	for spec in TownLayoutData.get_buildings():
		var tex_key := str(spec.get("tex_key", "courtyard_house"))
		var tex: Texture2D = tex_cache.get(tex_key, null)
		if tex == null:
			tex = tex_cache.get("grocery", null)
		if tex == null:
			continue

		var target_w := float(spec.get("target_w", 280.0))
		var sc := target_w / maxf(1.0, float(tex.get_width()))
		var vis_h := float(tex.get_height()) * sc
		var pos: Vector2 = spec["pos"]

		var body := StaticBody2D.new()
		body.name = str(spec["id"])
		body.position = pos
		body.add_to_group("cast_shadow")
		body.set_meta("shadow_scale", Vector2(clampf(target_w / 100.0, 2.2, 5.2), 1.6))
		body.set_meta("shadow_offset", Vector2(0.0, 2.0))

		var spr := Sprite2D.new()
		spr.texture = tex
		spr.scale = Vector2(sc, sc)
		spr.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
		body.add_child(spr)

		var col := CollisionShape2D.new()
		var rect_sh := RectangleShape2D.new()
		var col_h := clampf(vis_h * 0.34, 72.0, 128.0)
		rect_sh.size = Vector2(maxf(40.0, target_w - 10.0), col_h)
		col.shape = rect_sh
		col.position = Vector2(0.0, -col_h * 0.5 - 4.0)
		body.add_child(col)

		var interact_id := str(spec.get("interact_id", ""))
		if not interact_id.is_empty():
			body.add_to_group("shop_glow_anchor")
			body.set_meta("glow_pos", Vector2(0.0, -vis_h * 0.25))
			body.set_meta("glow_scale", Vector2(clampf(target_w / 120.0, 2.0, 3.8), 1.8))

			var area := Area2D.new()
			area.name = "InteractArea"
			area.position = Vector2(0.0, 20.0)
			area.add_to_group("interact_trigger")
			area.set_meta("interact_id", interact_id)
			area.set_meta("interact_title", str(spec.get("label", interact_id)))
			var acol := CollisionShape2D.new()
			var acirc := CircleShape2D.new()
			acirc.radius = 68.0
			acol.shape = acirc
			area.add_child(acol)
			body.add_child(area)

		buildings_container.add_child(body)
		placed_list.append(spec)

	# 7. Position Player2D at Central Crossroads & update Camera2D world limits
	if player:
		player.global_position = TownLayoutData.PLAYER_START_POS
		var cam := player.get_node_or_null("Camera2D") as Camera2D
		if cam:
			cam.limit_left = 0
			cam.limit_top = 0
			cam.limit_right = int(TownLayoutData.WORLD_SIZE.x)
			cam.limit_bottom = int(TownLayoutData.WORLD_SIZE.y)
			cam.reset_smoothing()

	return {"building_count": placed_list.size()}


static func _add_rect_col(parent_body: StaticBody2D, center_pos: Vector2, size_vec: Vector2) -> void:
	var cs := CollisionShape2D.new()
	var sh := RectangleShape2D.new()
	sh.size = size_vec
	cs.shape = sh
	cs.position = center_pos
	parent_body.add_child(cs)
