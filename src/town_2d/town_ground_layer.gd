class_name TownGroundLayer
extends Node2D
## Renders the 7040x4096 1990s Shuangqiao Town ground using world-space UVs:
## unified Jiangnan grey limestone outer paving (zero red brick aprons, zero grass),
## staggered worn-asphalt roadways with intersection corner fillets & bus lay-by,
## road-safe granite curbstones, centerline dashes & dynamic crosswalks, and canal stonework.

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")

const TEX_ASPHALT := preload("res://assets/sprites_2d/town/tiles/tile_worn_asphalt.png")
const TEX_OUTER_PAVER := preload("res://assets/sprites_2d/town/tiles/tile_outer_paver.png")
const TEX_CANAL_WALL := preload("res://assets/sprites_2d/town/tiles/tile_canal_wall.png")
const TEX_CANAL_WATER := preload("res://assets/sprites_2d/town/tiles/tile_canal_water.png")
const TEX_CURB := preload("res://assets/sprites_2d/town/tiles/tile_stone_curb.png")


func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for old in get_children():
		old.queue_free()
	queue_redraw()


func _draw_world_tiled_poly(tex: Texture2D, pts: PackedVector2Array, tint: Color = Color.WHITE) -> void:
	if tex == null or pts.size() < 3:
		return
	var tw := maxf(1.0, float(tex.get_width()))
	var th := maxf(1.0, float(tex.get_height()))
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	uvs.resize(pts.size())
	cols.resize(pts.size())
	for i in range(pts.size()):
		var pt := pts[i]
		uvs[i] = Vector2(pt.x / tw, pt.y / th)
		cols[i] = tint
	draw_polygon(pts, cols, uvs, tex)


func _draw_world_tiled_rect(tex: Texture2D, rect: Rect2, tint: Color = Color.WHITE) -> void:
	if tex == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	_draw_world_tiled_poly(tex, pts, tint)


func _draw() -> void:
	var w := TownLayoutData.WORLD_SIZE.x
	var h := TownLayoutData.WORLD_SIZE.y
	var canal_bot := TownLayoutData.CANAL_SOUTH_CURB_Y + 30.0

	# 1. Unified Jiangnan limestone outer paving across entire town north & south of canal (zero red bricks, zero grass!)
	_draw_world_tiled_rect(TEX_OUTER_PAVER, Rect2(0.0, 0.0, w, TownLayoutData.CANAL_WALL_Y))
	_draw_world_tiled_rect(TEX_OUTER_PAVER, Rect2(0.0, canal_bot, w, h - canal_bot))

	# 2. Soft ambient-occlusion contact vignette under building bases so facades settle organically onto grey stone paving
	for b in TownLayoutData.get_buildings():
		var bp: Vector2 = b["pos"]
		var bw := float(b["target_w"])
		var ao_pts := PackedVector2Array([
			Vector2(bp.x - bw * 0.48, bp.y - 3.0),
			Vector2(bp.x + bw * 0.48, bp.y - 3.0),
			Vector2(bp.x + bw * 0.48, bp.y + 10.0),
			Vector2(bp.x - bw * 0.48, bp.y + 10.0),
		])
		var ao_cols := PackedColorArray([
			Color(0.16, 0.12, 0.09, 0.22),
			Color(0.16, 0.12, 0.09, 0.22),
			Color(0.16, 0.12, 0.09, 0.0),
			Color(0.16, 0.12, 0.09, 0.0),
		])
		draw_polygon(ao_pts, ao_cols)

	# 4. Canal water, stone embankment wall, and south coping stone
	_draw_world_tiled_rect(TEX_CANAL_WATER, Rect2(0.0, TownLayoutData.CANAL_WATER_TOP, w, TownLayoutData.CANAL_WATER_BOTTOM - TownLayoutData.CANAL_WATER_TOP))
	_draw_world_tiled_rect(TEX_CANAL_WALL, Rect2(0.0, TownLayoutData.CANAL_WALL_Y, w, 132.0))
	_draw_world_tiled_rect(TEX_CURB, Rect2(0.0, TownLayoutData.CANAL_SOUTH_CURB_Y, w, 30.0))
	draw_line(Vector2(0.0, TownLayoutData.CANAL_WALL_Y), Vector2(w, TownLayoutData.CANAL_WALL_Y), Color(0.17, 0.13, 0.12, 0.85), 2.0)
	draw_rect(Rect2(0.0, TownLayoutData.CANAL_WALL_Y + 132.0, w, 18.0), Color(0.09, 0.18, 0.20, 0.28), true)

	# 5. Asphalt roadways (clipped outside canal band) + bus lay-by + intersection corner fillets
	for rd in TownLayoutData.ASPHALT_ROADS:
		var r: Rect2 = rd["rect"]
		if str(rd.get("dir", "")) == "h":
			_draw_world_tiled_rect(TEX_ASPHALT, r)
		else:
			if r.position.y < TownLayoutData.CANAL_WALL_Y:
				var top_h := minf(r.end.y, TownLayoutData.CANAL_WALL_Y) - r.position.y
				if top_h > 0.0:
					_draw_world_tiled_rect(TEX_ASPHALT, Rect2(r.position.x, r.position.y, r.size.x, top_h))
			if r.end.y > canal_bot:
				var bot_y0 := maxf(r.position.y, canal_bot)
				var bot_h := r.end.y - bot_y0
				if bot_h > 0.0:
					_draw_world_tiled_rect(TEX_ASPHALT, Rect2(r.position.x, bot_y0, r.size.x, bot_h))

	_draw_world_tiled_rect(TEX_ASPHALT, TownLayoutData.BUS_LAYBY_RECT)
	for fl in TownLayoutData.get_road_corner_fillets():
		_draw_world_tiled_poly(TEX_ASPHALT, fl["poly"] as PackedVector2Array)

	# 6. Road-safe granite curbstones strictly outside road interiors + curved fillet curbs
	for seg in TownLayoutData.get_curb_segments():
		_draw_curb_rect(seg["rect"] as Rect2, str(seg["dir"]), str(seg["side"]))
	for fl in TownLayoutData.get_road_corner_fillets():
		_draw_fillet_curb(fl)

	# 7. Clean road centerlines (skipping intersections & canal) & dynamic intersection crosswalks
	var stripe_col := Color(0.92, 0.90, 0.84, 0.48)
	for dash in TownLayoutData.get_road_dash_rects():
		draw_rect(dash, stripe_col, true)
	for xw in TownLayoutData.get_crosswalk_rects():
		draw_rect(xw, stripe_col, true)


func _draw_curb_rect(r: Rect2, dir: String, side: String) -> void:
	var stone_col := Color(0.73, 0.70, 0.64, 0.96)
	var sw_edge_col := Color(0.32, 0.27, 0.24, 0.55)
	var rd_edge_col := Color(0.22, 0.20, 0.19, 0.72)
	var joint_col := Color(0.42, 0.38, 0.34, 0.55)
	var gutter_col := Color(0.16, 0.15, 0.15, 0.18)

	draw_rect(r, stone_col, true)
	if dir == "h":
		if side == "top":
			draw_line(Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), sw_edge_col, 1.5)
			draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), rd_edge_col, 1.5)
			draw_rect(Rect2(r.position.x, r.end.y, r.size.x, 6.0), gutter_col, true)
		else:
			draw_line(Vector2(r.position.x, r.position.y), Vector2(r.end.x, r.position.y), rd_edge_col, 1.5)
			draw_line(Vector2(r.position.x, r.end.y), Vector2(r.end.x, r.end.y), sw_edge_col, 1.5)
		var jx := r.position.x + 48.0
		while jx < r.end.x - 12.0:
			draw_line(Vector2(jx, r.position.y + 1.0), Vector2(jx, r.end.y - 1.0), joint_col, 1.0)
			jx += 48.0
	else:
		if side == "left":
			draw_line(Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), sw_edge_col, 1.5)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), rd_edge_col, 1.5)
			draw_rect(Rect2(r.end.x, r.position.y, 5.0, r.size.y), gutter_col, true)
		else:
			draw_line(Vector2(r.position.x, r.position.y), Vector2(r.position.x, r.end.y), rd_edge_col, 1.5)
			draw_line(Vector2(r.end.x, r.position.y), Vector2(r.end.x, r.end.y), sw_edge_col, 1.5)
			draw_rect(Rect2(r.position.x - 5.0, r.position.y, 5.0, r.size.y), gutter_col, true)
		var jy := r.position.y + 48.0
		while jy < r.end.y - 12.0:
			draw_line(Vector2(r.position.x + 1.0, jy), Vector2(r.end.x - 1.0, jy), joint_col, 1.0)
			jy += 48.0


func _draw_fillet_curb(fl: Dictionary) -> void:
	var arc_pts: PackedVector2Array = fl["arc_pts"]
	if arc_pts.size() < 2:
		return
	var cpt: Vector2 = fl["corner"]
	var rad := float(fl["radius"])
	var arc_center := cpt + Vector2(float(fl["sx"]) * rad, float(fl["sy"]) * rad)
	var outer_pts := PackedVector2Array()
	for pt in arc_pts:
		var dir := (pt - arc_center).normalized()
		outer_pts.append(pt - dir * 5.0)
	draw_polyline(outer_pts, Color(0.32, 0.27, 0.24, 0.65), 11.0, true)
	draw_polyline(outer_pts, Color(0.73, 0.70, 0.64, 0.96), 8.5, true)
	draw_polyline(arc_pts, Color(0.22, 0.20, 0.19, 0.70), 1.5, true)
