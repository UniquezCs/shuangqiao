class_name TownGroundLayer
extends Node2D
## Renders the 7040x4096 1990s Shuangqiao Town ground with unified worn-asphalt roadways,
## top-down red-brick storefront sidewalks, weathered stone curbstones, courtyard infill behind buildings,
## canal stonework, and organic non-repeating shader-backed meadow grass.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")

const TEX_ASPHALT := preload("res://assets/sprites_2d/town/tiles/tile_worn_asphalt.png")
const TEX_REDBRICK := preload("res://assets/sprites_2d/town/tiles/tile_redbrick_paver.png")
const TEX_MEADOW := preload("res://assets/sprites_2d/town/tiles/tile_organic_meadow.png")
const TEX_CANAL_WALL := preload("res://assets/sprites_2d/town/tiles/tile_canal_wall.png")
const TEX_CANAL_WATER := preload("res://assets/sprites_2d/town/tiles/tile_canal_water.png")
const TEX_CURB := preload("res://assets/sprites_2d/town/tiles/tile_stone_curb.png")
const GRASS_SHADER := preload("res://assets/shaders/organic_grass_2d.gdshader")


func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	_mount_organic_meadow_patches()
	queue_redraw()


func _mount_organic_meadow_patches() -> void:
	for old in get_children():
		old.queue_free()

	var bank_y := TownLayoutData.CANAL_SOUTH_CURB_Y + 28.0
	var bank_h := 3424.0 - bank_y
	var zones := [
		{"pos": Vector2(0.0, bank_y), "size": Vector2(1808.0, bank_h + 672.0), "feather": 14.0},
		{"pos": Vector2(2112.0, bank_y), "size": Vector2(1266.0, bank_h), "feather": 12.0},
		{"pos": Vector2(3682.0, bank_y), "size": Vector2(1226.0, bank_h), "feather": 12.0},
		{"pos": Vector2(5212.0, bank_y), "size": Vector2(1828.0, bank_h + 672.0), "feather": 14.0},
		{"pos": Vector2(1816.0, 3726.0), "size": Vector2(3388.0, TownLayoutData.WORLD_SIZE.y - 3726.0), "feather": 16.0},
	]
	for idx in range(zones.size()):
		var z: Dictionary = zones[idx]
		var sz: Vector2 = z["size"]
		var cr := ColorRect.new()
		cr.name = "OrganicMeadow_%d" % idx
		cr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cr.position = z["pos"]
		cr.size = sz
		var mat := ShaderMaterial.new()
		mat.shader = GRASS_SHADER
		mat.set_shader_parameter("grass_tex", TEX_MEADOW)
		mat.set_shader_parameter("rect_size", sz)
		mat.set_shader_parameter("edge_feather_px", float(z["feather"]))
		cr.material = mat
		add_child(cr)


func _draw_tiled(tex: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var uv_sz := Vector2(rect.size.x / tw, rect.size.y / th)
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	var uvs := PackedVector2Array([
		Vector2.ZERO,
		Vector2(uv_sz.x, 0.0),
		uv_sz,
		Vector2(0.0, uv_sz.y),
	])
	draw_polygon(pts, PackedColorArray([tint, tint, tint, tint]), uvs, tex)


func _draw() -> void:
	var w := TownLayoutData.WORLD_SIZE.x
	var h := TownLayoutData.WORLD_SIZE.y

	# 1. Warm olive-earth undertone under south meadow & dark urban slate under city blocks
	draw_rect(Rect2(0.0, 0.0, w, TownLayoutData.CANAL_WALL_Y), Color(0.29, 0.25, 0.22, 1.0), true)
	draw_rect(Rect2(0.0, TownLayoutData.CANAL_GRASS_TOP, w, h - TownLayoutData.CANAL_GRASS_TOP), Color(0.39, 0.46, 0.28, 1.0), true)

	# 2. Courtyard/rooftop slate infill behind building rows (drawn BEFORE sidewalks so vertical brick sidewalks stay crisp!)
	for cr_rect in TownLayoutData.get_building_block_infill_rects():
		draw_rect(cr_rect, Color(0.28, 0.25, 0.23, 1.0), true)
		for y_step in range(int(cr_rect.position.y) + 28, int(cr_rect.end.y) - 18, 44):
			draw_line(Vector2(cr_rect.position.x, float(y_step)), Vector2(cr_rect.end.x, float(y_step)), Color(0.22, 0.19, 0.17, 0.45), 2.0)

	# 3. Red-brick sidewalk aprons & flanking walkways
	for sw in TownLayoutData.get_sidewalk_rects():
		_draw_tiled(TEX_REDBRICK, sw)

	# 4. Canal water, stone embankment wall, and south coping stone
	_draw_tiled(TEX_CANAL_WATER, Rect2(0.0, TownLayoutData.CANAL_WATER_TOP, w, TownLayoutData.CANAL_WATER_BOTTOM - TownLayoutData.CANAL_WATER_TOP))
	_draw_tiled(TEX_CANAL_WALL, Rect2(0.0, TownLayoutData.CANAL_WALL_Y, w, 132.0))
	_draw_tiled(TEX_CURB, Rect2(0.0, TownLayoutData.CANAL_SOUTH_CURB_Y, w, 30.0))
	draw_line(Vector2(0.0, TownLayoutData.CANAL_WALL_Y), Vector2(w, TownLayoutData.CANAL_WALL_Y), Color(0.17, 0.13, 0.12, 0.85), 2.0)
	draw_rect(Rect2(0.0, TownLayoutData.CANAL_WALL_Y + 132.0, w, 18.0), Color(0.09, 0.18, 0.20, 0.28), true)

	# 5. ALL Roads drawn uniformly with worn 1990s asphalt (seamless intersections!)
	for rd in TownLayoutData.ASPHALT_ROADS:
		_draw_tiled(TEX_ASPHALT, rd["rect"] as Rect2)

	# 6. Harmonious weathered granite curbstones (路缘石) along Horizontal Red-Brick Sidewalk <-> Worn Asphalt edges
	#    Skipped over every vertical asphalt road opening so intersections stay seamless!
	var v_gaps := [[468.0, 632.0], [1878.0, 2042.0], [2668.0, 2792.0], [3448.0, 3612.0], [4228.0, 4352.0], [4978.0, 5142.0], [6388.0, 6552.0]]
	for hb in TownLayoutData.SIDEWALK_H_BANDS:
		var edge_y := float(hb["y1"])
		var x0 := float(hb["x0"])
		var x1 := float(hb["x1"])
		if absf(edge_y - 2720.0) < 4.0:
			continue # Riverside promenade directly borders canal wall
		_draw_segmented_curb(x0, x1, edge_y, v_gaps, edge_y >= 1700.0 and edge_y <= 2500.0, edge_y <= 1400.0)

	# Curb along north side of Row 2/3/4 courtyard walls
	for top_road_south_y in [745.0, 1385.0, 2025.0]:
		_draw_segmented_curb(120.0, 6920.0, top_road_south_y - 10.0, v_gaps, false, false, true)

	# Vertical curbstones between horizontal road bands (left & right sides of each vertical asphalt street)
	var v_curb_segs := [
		[430.0, 555.0], [745.0, 1195.0], [1385.0, 1835.0], [2025.0, 2465.0], [2645.0, 2720.0], [3420.0, 3545.0],
	]
	for rd in TownLayoutData.ASPHALT_ROADS:
		if str(rd.get("dir", "")) != "v":
			continue
		var r: Rect2 = rd["rect"]
		for seg in v_curb_segs:
			var sy0 := maxf(r.position.y - 125.0, float(seg[0]))
			var sy1 := minf(r.end.y, float(seg[1]))
			if sy1 - sy0 > 12.0:
				draw_rect(Rect2(r.position.x - 9.0, sy0, 9.0, sy1 - sy0), Color(0.73, 0.70, 0.64, 0.96), true)
				draw_rect(Rect2(r.end.x, sy0, 9.0, sy1 - sy0), Color(0.73, 0.70, 0.64, 0.96), true)

	# 7. Faded 1990s white road lane centerlines & intersection zebra crosswalks
	var stripe_col := Color(0.92, 0.90, 0.84, 0.48)
	for rd in TownLayoutData.ASPHALT_ROADS:
		var r: Rect2 = rd["rect"]
		if str(rd.get("dir", "")) == "h":
			var cy := float(rd["center"])
			var x := r.position.x + 28.0
			while x < r.end.x - 40.0:
				draw_rect(Rect2(x, cy - 2.0, 34.0, 4.0), stripe_col, true)
				x += 82.0
		else:
			var cx := float(rd["center"])
			var y := r.position.y + 28.0
			while y < r.end.y - 40.0:
				if y > TownLayoutData.CANAL_WALL_Y - 12.0 and y < TownLayoutData.CANAL_GRASS_TOP + 12.0:
					y += 82.0
					continue
				draw_rect(Rect2(cx - 2.0, y, 4.0, 34.0), stripe_col, true)
				y += 82.0

	# Zebra crosswalks where horizontal avenues cross vertical bridge avenues
	for cy in [650.0, 1290.0, 1930.0, 2555.0]:
		for cx in [1960.0, 3530.0, 5060.0]:
			for i in range(-3, 4):
				var off := float(i) * 18.0 - 4.0
				draw_rect(Rect2(cx + off, cy - 92.0, 8.0, 18.0), stripe_col, true)
				draw_rect(Rect2(cx + off, cy + 74.0, 8.0, 18.0), stripe_col, true)


func _draw_segmented_curb(x0: float, x1: float, curb_y: float, v_gaps: Array, use_alley_w: bool = true, use_alley_e: bool = true, on_south_side: bool = false) -> void:
	var active_gaps := []
	for g in v_gaps:
		var gx0 := float(g[0])
		if absf(gx0 - 2668.0) < 4.0 and not use_alley_w:
			continue
		if absf(gx0 - 4228.0) < 4.0 and not use_alley_e:
			continue
		if float(g[1]) > x0 and gx0 < x1:
			active_gaps.append(g)

	var spans: Array = []
	var cur := x0
	for g in active_gaps:
		var gx0 := float(g[0])
		var gx1 := float(g[1])
		if gx0 > cur:
			spans.append([cur, gx0])
		cur = maxf(cur, gx1)
	if cur < x1:
		spans.append([cur, x1])

	for sp in spans:
		var sx0 := float(sp[0])
		var sw := float(sp[1]) - sx0
		if sw <= 4.0:
			continue
		# Weathered pale granite curbstone block strip + subtle joint notches & gutter shadow onto asphalt
		draw_rect(Rect2(sx0, curb_y - 2.0, sw, 11.0), Color(0.73, 0.70, 0.64, 0.96), true)
		draw_line(Vector2(sx0, curb_y - 2.0), Vector2(sx0 + sw, curb_y - 2.0), Color(0.32, 0.27, 0.24, 0.55), 1.5)
		draw_line(Vector2(sx0, curb_y + 9.0), Vector2(sx0 + sw, curb_y + 9.0), Color(0.22, 0.20, 0.19, 0.72), 1.5)
		if not on_south_side:
			draw_rect(Rect2(sx0, curb_y + 9.0, sw, 8.0), Color(0.16, 0.15, 0.15, 0.20), true)
		var jx := sx0 + 48.0
		while jx < sx0 + sw - 12.0:
			draw_line(Vector2(jx, curb_y - 1.0), Vector2(jx, curb_y + 8.0), Color(0.42, 0.38, 0.34, 0.55), 1.0)
			jx += 48.0
