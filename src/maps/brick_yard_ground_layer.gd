class_name BrickYardGroundLayer
extends Node2D
## Renders 1600x1040 pixel-art Textile Factory Brick Construction Yard ground using 128px B1 tiles.

const BrickYardLayoutData := preload("res://src/maps/brick_yard_layout_data.gd")

const TEX_EARTH := preload("res://assets/sprites_2d/maps/tiles/tile_yard_earth.png")
const TEX_BRICK_PAD := preload("res://assets/sprites_2d/maps/tiles/tile_hearth_brick.png")
const TEX_PAVER := preload("res://assets/sprites_2d/town/tiles/tile_outer_paver.png")


func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	queue_redraw()


func _draw_tiled_rect(tex: Texture2D, rect: Rect2, uv_scale: float = 1.0) -> void:
	if tex == null:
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
	var cols := PackedColorArray([Color.WHITE, Color.WHITE, Color.WHITE, Color.WHITE])
	draw_polygon(pts, cols, uvs, tex)


func _draw() -> void:
	var w := BrickYardLayoutData.MAP_SIZE.x
	var h := BrickYardLayoutData.MAP_SIZE.y
	# Compacted construction earth yard
	_draw_tiled_rect(TEX_EARTH, Rect2(0.0, 0.0, w, h), 1.0)
	# Work apron under scaffolding & mortar zone
	_draw_tiled_rect(TEX_BRICK_PAD, Rect2(500.0, 200.0, 600.0, 265.0), 1.0)
	draw_rect(Rect2(500.0, 200.0, 600.0, 265.0), Color(0.28, 0.19, 0.12, 0.72), false, 3.0)
	# Limestone entry avenue south toward factory gate
	_draw_tiled_rect(TEX_PAVER, Rect2(680.0, 465.0, 240.0, 575.0), 1.0)
	draw_rect(Rect2(680.0, 465.0, 240.0, 575.0), Color(0.24, 0.20, 0.16, 0.55), false, 3.0)
	# Brick stockpile pads
	_draw_tiled_rect(TEX_BRICK_PAD, Rect2(275.0, 425.0, 225.0, 140.0), 1.0)
	_draw_tiled_rect(TEX_BRICK_PAD, Rect2(1105.0, 425.0, 225.0, 140.0), 1.0)
