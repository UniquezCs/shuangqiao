class_name HouseGroundLayer
extends Node2D
## Renders the 1600x960 orthographic interior floor (seamless wood planks + hearth clay bricks),
## woven bedroom mat, wainscoting north wall with sunlit wooden lattice windows, and south doorway threshold.

const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")

const TEX_WOOD := preload("res://assets/sprites_2d/maps/tiles/tile_wood_floor.png")
const TEX_HEARTH := preload("res://assets/sprites_2d/maps/tiles/tile_hearth_brick.png")
const TEX_THRESHOLD := preload("res://assets/sprites_2d/town/tiles/tile_outer_paver.png")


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


func _draw() -> void:
	var w := HouseLayoutData.MAP_SIZE.x
	var h := HouseLayoutData.MAP_SIZE.y
	var ink := Color(0.24, 0.16, 0.10, 0.92)

	# 1. Warm timber interior floorboards across entire house floor (512 * 0.50 = 256 world = 128 art px * 2)
	_draw_tiled_rect(TEX_WOOD, Rect2(70.0, 200.0, w - 140.0, h - 246.0), 0.50)

	# 2. Kitchen hearth clay-brick pad in NE corner with crisp pixel wood edging strip
	var hr := HouseLayoutData.HEARTH_FLOOR_RECT
	_draw_tiled_rect(TEX_HEARTH, hr, 0.50)
	draw_rect(hr, Color(0.24, 0.16, 0.10, 0.92), false, 4.0)

	# 3. Woven straw bedroom mat & central living hall cotton-linen rug (2px pixel-stepped borders)
	var rug := HouseLayoutData.RUG_RECT
	draw_rect(rug, Color(0.87, 0.78, 0.59, 0.96), true)
	for ry in range(int(rug.position.y) + 12, int(rug.end.y) - 8, 14):
		draw_rect(Rect2(rug.position.x + 8.0, float(ry), rug.size.x - 16.0, 2.0), Color(0.75, 0.64, 0.44, 0.48), true)
	draw_rect(rug.grow(-6.0), Color(0.74, 0.40, 0.24, 0.82), false, 4.0)
	draw_rect(rug, ink, false, 2.0)

	var hall_rug := Rect2(640.0, 515.0, 320.0, 170.0)
	draw_rect(hall_rug, Color(0.83, 0.72, 0.54, 0.94), true)
	for rx in range(int(hall_rug.position.x) + 14, int(hall_rug.end.x) - 10, 18):
		draw_rect(Rect2(float(rx), hall_rug.position.y + 8.0, 2.0, hall_rug.size.y - 16.0), Color(0.72, 0.58, 0.40, 0.44), true)
	draw_rect(hall_rug.grow(-6.0), Color(0.60, 0.28, 0.19, 0.80), false, 4.0)
	draw_rect(hall_rug, ink, false, 2.0)

	# 4. North plaster wall (y=16..126) + warm wooden wainscoting (y=126..216)
	draw_rect(Rect2(68.0, 16.0, w - 136.0, 110.0), Color(0.90, 0.85, 0.75, 1.0), true)
	draw_rect(Rect2(68.0, 126.0, w - 136.0, 90.0), Color(0.58, 0.40, 0.25, 1.0), true)
	for x in range(84, int(w) - 70, 36):
		draw_rect(Rect2(float(x), 126.0, 2.0, 90.0), Color(0.36, 0.24, 0.15, 0.58), true)
	draw_rect(Rect2(68.0, 124.0, w - 136.0, 4.0), ink, true)
	draw_rect(Rect2(68.0, 214.0, w - 136.0, 4.0), ink, true)

	# Sunlit wooden lattice windows along north wall
	for wx in [300.0, 800.0, 1290.0]:
		var win_r := Rect2(wx - 74.0, 34.0, 148.0, 80.0)
		draw_rect(win_r, Color(0.86, 0.93, 0.88, 0.96), true)
		draw_rect(win_r, Color(0.34, 0.22, 0.14, 1.0), false, 4.0)
		draw_rect(Rect2(wx - 2.0, win_r.position.y, 4.0, win_r.size.y), ink, true)
		draw_rect(Rect2(wx - 38.0, win_r.position.y, 2.0, win_r.size.y), ink, true)
		draw_rect(Rect2(wx + 36.0, win_r.position.y, 2.0, win_r.size.y), ink, true)
		draw_rect(Rect2(win_r.position.x, win_r.position.y + 38.0, win_r.size.x, 4.0), ink, true)

	# Center wall scroll calligraphy plaque above Baxiang table
	draw_rect(Rect2(752.0, 28.0, 96.0, 118.0), Color(0.95, 0.91, 0.80, 1.0), true)
	draw_rect(Rect2(752.0, 28.0, 96.0, 118.0), Color(0.46, 0.24, 0.16, 0.95), false, 4.0)
	draw_rect(Rect2(764.0, 44.0, 72.0, 82.0), Color(0.88, 0.84, 0.72, 1.0), true)

	# 5. Cutaway perimeter walls (left, right, south flanking doorway gap x=706..894)
	var wall_col := Color(0.10, 0.08, 0.07, 1.0)
	draw_rect(Rect2(66.0, 14.0, 12.0, h - 60.0), wall_col, true)
	draw_rect(Rect2(w - 78.0, 14.0, 12.0, h - 60.0), wall_col, true)
	draw_rect(Rect2(66.0, h - 58.0, 644.0, 12.0), wall_col, true)
	draw_rect(Rect2(890.0, h - 58.0, w - 890.0 - 66.0, 12.0), wall_col, true)
	draw_rect(Rect2(78.0, 216.0, 2.0, h - 274.0), ink, true)
	draw_rect(Rect2(w - 80.0, 216.0, 2.0, h - 274.0), ink, true)

	# 6. South limestone threshold & wooden sill leading out to HomeYard
	_draw_tiled_rect(TEX_THRESHOLD, Rect2(710.0, h - 62.0, 180.0, 62.0), 0.50)
	draw_rect(Rect2(704.0, h - 64.0, 192.0, 12.0), Color(0.48, 0.34, 0.21, 1.0), true)
	draw_rect(Rect2(704.0, h - 64.0, 192.0, 12.0), ink, false, 2.0)

	# 7. Crisp stepped pixel AO band along north wainscoting base
	draw_rect(Rect2(78.0, 216.0, w - 156.0, 6.0), Color(0.14, 0.09, 0.06, 0.24), true)
	draw_rect(Rect2(78.0, 222.0, w - 156.0, 6.0), Color(0.14, 0.09, 0.06, 0.12), true)
