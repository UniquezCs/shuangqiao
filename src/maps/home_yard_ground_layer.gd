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


func _draw_tiled_rect(tex: Texture2D, rect: Rect2, uv_scale: float = 0.50, tint: Color = Color.WHITE) -> void:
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
	var ink := Color(0.24, 0.15, 0.09, 0.96)
	# Crisp 2px pixel-stepped drop shadow beneath raised bed
	draw_rect(Rect2(bed_rect.position + Vector2(4.0, 6.0), bed_rect.size), Color(0.14, 0.10, 0.07, 0.24), true)
	# Outer timber frame with highlight top lip
	draw_rect(bed_rect, Color(0.54, 0.38, 0.22, 1.0), true)
	draw_rect(Rect2(bed_rect.position + Vector2(2.0, 2.0), Vector2(bed_rect.size.x - 4.0, 4.0)), Color(0.68, 0.50, 0.30, 1.0), true)
	draw_rect(bed_rect, ink, false, 2.0)
	# Inner loamy soil pad at 1.0x scale (128x128 world = 64x64 art px * 2)
	var inner := bed_rect.grow(-8.0)
	_draw_tiled_rect(TEX_EARTH, inner, 1.0, Color(0.84, 0.72, 0.58, 1.0))
	draw_rect(inner, Color(0.32, 0.21, 0.12, 0.88), false, 2.0)
	# Neat timber corner posts
	for cp in [
		bed_rect.position,
		Vector2(bed_rect.end.x - 10.0, bed_rect.position.y),
		Vector2(bed_rect.position.x, bed_rect.end.y - 10.0),
		bed_rect.end - Vector2(10.0, 10.0),
	]:
		draw_rect(Rect2(cp, Vector2(10.0, 10.0)), Color(0.42, 0.28, 0.16, 1.0), true)
		draw_rect(Rect2(cp, Vector2(10.0, 10.0)), ink, false, 2.0)


func _draw() -> void:
	var w := HomeYardLayoutData.MAP_SIZE.x
	var h := HomeYardLayoutData.MAP_SIZE.y
	var ink := Color(0.24, 0.16, 0.10, 0.85)

	# 1. Autumn grass field base across entire 2400x1500 (128x128 tile = 64x64 art px * 2)
	_draw_tiled_rect(TEX_GRASS, Rect2(0.0, 0.0, w, h), 1.0)

	# 2. Packed earthen courtyard interior + stepped pixel soil rim
	var cy := HomeYardLayoutData.COURTYARD_RECT
	draw_rect(cy.grow(6.0), Color(0.58, 0.46, 0.28, 0.34), true)
	_draw_tiled_rect(TEX_EARTH, cy, 1.0)
	draw_rect(cy, Color(0.42, 0.30, 0.18, 0.45), false, 2.0)

	# 3. East dirt footpath connecting courtyard to Mountain
	var mp := HomeYardLayoutData.MOUNTAIN_PATH_RECT
	_draw_tiled_rect(TEX_TRAIL, mp, 1.0)
	draw_rect(Rect2(mp.position.x + 20.0, mp.position.y, mp.size.x - 20.0, 2.0), Color(0.40, 0.30, 0.18, 0.40), true)
	draw_rect(Rect2(mp.position.x + 20.0, mp.end.y - 2.0, mp.size.x - 20.0, 2.0), Color(0.40, 0.30, 0.18, 0.40), true)

	# 4. Limestone front patio under cottage + seamless N-S garden walkway down to Shuangqiao Town
	var patio := HomeYardLayoutData.PATIO_RECT
	var walk := HomeYardLayoutData.TOWN_WALKWAY_RECT
	_draw_tiled_rect(TEX_PAVER, patio, 1.0)
	_draw_tiled_rect(TEX_PAVER, walk, 1.0)
	# Crisp 2px pixel patio borders (walkway left cleanly open)
	draw_rect(Rect2(patio.position, Vector2(patio.size.x, 2.0)), ink, true)
	draw_rect(Rect2(patio.position, Vector2(2.0, patio.size.y)), ink, true)
	draw_rect(Rect2(Vector2(patio.end.x - 2.0, patio.position.y), Vector2(2.0, patio.size.y)), ink, true)
	draw_rect(Rect2(Vector2(walk.position.x, walk.position.y), Vector2(2.0, walk.size.y)), ink, true)
	draw_rect(Rect2(Vector2(walk.end.x - 2.0, walk.position.y), Vector2(2.0, walk.size.y)), ink, true)

	# Stone border curbing alongside patio outer flanks
	draw_rect(Rect2(patio.position.x, patio.end.y - 6.0, walk.position.x - patio.position.x, 6.0), Color(0.58, 0.56, 0.50, 0.92), true)
	draw_rect(Rect2(walk.end.x, patio.end.y - 6.0, patio.end.x - walk.end.x, 6.0), Color(0.58, 0.56, 0.50, 0.92), true)
	draw_rect(Rect2(patio.position.x, patio.end.y - 6.0, walk.position.x - patio.position.x, 2.0), ink, true)
	draw_rect(Rect2(walk.end.x, patio.end.y - 6.0, patio.end.x - walk.end.x, 2.0), ink, true)

	# 5. Stepped pixel AO strip beneath cottage foundation (x=885..1515, y=506..522)
	draw_rect(Rect2(886.0, 508.0, 628.0, 6.0), Color(0.14, 0.10, 0.06, 0.28), true)
	draw_rect(Rect2(886.0, 514.0, 628.0, 6.0), Color(0.14, 0.10, 0.06, 0.14), true)

	# 6. Twin 4x3 raised vegetable beds strictly symmetric on west & east sides of central walkway
	_draw_raised_bed(HomeYardLayoutData.WEST_BED_RECT)
	_draw_raised_bed(HomeYardLayoutData.EAST_BED_RECT)
