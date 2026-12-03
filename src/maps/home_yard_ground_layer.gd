class_name HomeYardGroundLayer
extends Node2D
## Renders the 2400x1500 strictly orthographic 家门前菜地 ground using world-space UVs:
## autumn meadow perimeter, packed sunlit earthen courtyard, cottage stone patio & central garden walkway,
## east mountain dirt path, and twin 4x3 timber-framed raised vegetable beds.

const HomeYardLayoutData := preload("res://src/maps/home_yard_layout_data.gd")

const TEX_GRASS := preload("res://assets/sprites_2d/maps/tiles/tile_autumn_grass.png")
const TEX_EARTH := preload("res://assets/sprites_2d/maps/tiles/tile_yard_earth.png")
const TEX_PAVER := preload("res://assets/sprites_2d/town/tiles/tile_outer_paver.png")
const TEX_TRAIL := preload("res://assets/sprites_2d/maps/tiles/tile_mountain_trail.png")


func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	queue_redraw()


func _draw_tiled_rect(tex: Texture2D, rect: Rect2, uv_scale: float = 0.65, tint: Color = Color.WHITE) -> void:
	if tex == null or rect.size.x <= 0.0 or rect.size.y <= 0.0:
		return
	var tw := maxf(1.0, float(tex.get_width()) * uv_scale)
	var th := maxf(1.0, float(tex.get_height()) * uv_scale)
	var pts := PackedVector2Array([
		rect.position,
		Vector2(rect.end.x, rect.position.y),
		rect.end,
		Vector2(rect.position.x, rect.end.y),
	])
	var uvs := PackedVector2Array([
		Vector2(rect.position.x / tw, rect.position.y / th),
		Vector2(rect.end.x / tw, rect.position.y / th),
		Vector2(rect.end.x / tw, rect.end.y / th),
		Vector2(rect.position.x / tw, rect.end.y / th),
	])
	var cols := PackedColorArray([tint, tint, tint, tint])
	draw_polygon(pts, cols, uvs, tex)


func _draw_raised_bed(bed_rect: Rect2) -> void:
	var ink := Color(0.25, 0.16, 0.10, 0.90)
	# Contact shadow slightly below raised bed
	draw_rect(Rect2(bed_rect.position + Vector2(3.0, 5.0), bed_rect.size), Color(0.16, 0.11, 0.07, 0.18), true)
	# Outer timber frame
	draw_rect(bed_rect, Color(0.55, 0.39, 0.24, 1.0), true)
	draw_rect(bed_rect, ink, false, 2.5)
	# Inner loamy soil pad
	var inner := bed_rect.grow(-8.0)
	_draw_tiled_rect(TEX_EARTH, inner, 0.55, Color(0.84, 0.72, 0.58, 1.0))
	draw_rect(inner, Color(0.36, 0.24, 0.14, 0.75), false, 1.6)
	# Neat timber corner posts
	for cp in [
		bed_rect.position,
		Vector2(bed_rect.end.x - 10.0, bed_rect.position.y),
		Vector2(bed_rect.position.x, bed_rect.end.y - 10.0),
		bed_rect.end - Vector2(10.0, 10.0),
	]:
		draw_rect(Rect2(cp, Vector2(10.0, 10.0)), Color(0.45, 0.30, 0.18, 1.0), true)
		draw_rect(Rect2(cp, Vector2(10.0, 10.0)), ink, false, 1.5)


func _draw() -> void:
	var w := HomeYardLayoutData.MAP_SIZE.x
	var h := HomeYardLayoutData.MAP_SIZE.y
	var ink := Color(0.26, 0.18, 0.11, 0.75)

	# 1. Autumn grass field base across entire 2400x1500
	_draw_tiled_rect(TEX_GRASS, Rect2(0.0, 0.0, w, h), 0.72)

	# 2. Packed earthen courtyard interior + soft grassy border transition
	var cy := HomeYardLayoutData.COURTYARD_RECT
	draw_rect(cy.grow(10.0), Color(0.68, 0.56, 0.34, 0.28), true)
	_draw_tiled_rect(TEX_EARTH, cy, 0.65)
	draw_rect(cy, Color(0.45, 0.34, 0.20, 0.35), false, 2.0)

	# 3. East dirt footpath connecting courtyard to Mountain
	var mp := HomeYardLayoutData.MOUNTAIN_PATH_RECT
	_draw_tiled_rect(TEX_TRAIL, mp, 0.62)
	draw_line(Vector2(mp.position.x + 20.0, mp.position.y), Vector2(mp.end.x, mp.position.y), Color(0.44, 0.34, 0.22, 0.35), 2.5)
	draw_line(Vector2(mp.position.x + 20.0, mp.end.y), Vector2(mp.end.x, mp.end.y), Color(0.44, 0.34, 0.22, 0.35), 2.5)

	# 4. Limestone front patio under cottage + seamless N-S garden walkway down to Shuangqiao Town
	var patio := HomeYardLayoutData.PATIO_RECT
	var walk := HomeYardLayoutData.TOWN_WALKWAY_RECT
	_draw_tiled_rect(TEX_PAVER, patio, 0.42)
	_draw_tiled_rect(TEX_PAVER, walk, 0.42)
	# Outer patio perimeter borders (leaving x=walk.position.x..walk.end.x cleanly open!)
	draw_line(patio.position, Vector2(patio.end.x, patio.position.y), ink, 2.0)
	draw_line(patio.position, Vector2(patio.position.x, patio.end.y), ink, 2.0)
	draw_line(Vector2(patio.end.x, patio.position.y), patio.end, ink, 2.0)
	draw_line(Vector2(patio.position.x, patio.end.y), Vector2(walk.position.x, patio.end.y), ink, 2.0)
	draw_line(Vector2(walk.end.x, patio.end.y), patio.end, ink, 2.0)
	draw_line(Vector2(walk.position.x, walk.position.y), Vector2(walk.position.x, walk.end.y), ink, 2.0)
	draw_line(Vector2(walk.end.x, walk.position.y), Vector2(walk.end.x, walk.end.y), ink, 2.0)

	# Stone border curbing alongside patio outer flanks only (not crossing central walkway!)
	draw_rect(Rect2(patio.position.x, patio.end.y - 6.0, walk.position.x - patio.position.x, 7.0), Color(0.66, 0.63, 0.56, 0.85), true)
	draw_rect(Rect2(walk.end.x, patio.end.y - 6.0, patio.end.x - walk.end.x, 7.0), Color(0.66, 0.63, 0.56, 0.85), true)

	# 5. Subtle AO strip beneath cottage foundation (cottage bottom at x=880..1520, y=518)
	var ao_pts := PackedVector2Array([
		Vector2(885.0, 504.0),
		Vector2(1515.0, 504.0),
		Vector2(1515.0, 526.0),
		Vector2(885.0, 526.0),
	])
	var ao_cols := PackedColorArray([
		Color(0.14, 0.10, 0.06, 0.24),
		Color(0.14, 0.10, 0.06, 0.24),
		Color(0.14, 0.10, 0.06, 0.0),
		Color(0.14, 0.10, 0.06, 0.0),
	])
	draw_polygon(ao_pts, ao_cols)

	# 6. Twin 4x3 raised vegetable beds strictly symmetric on west & east sides of central walkway
	_draw_raised_bed(HomeYardLayoutData.WEST_BED_RECT)
	_draw_raised_bed(HomeYardLayoutData.EAST_BED_RECT)
