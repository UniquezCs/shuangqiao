class_name MountainGroundLayer
extends Node2D
## Renders the 2880x1800 镇外后山秋林 autumn forest floor:
## seamless autumn meadow grass, layered terrace contours, winding packed-dirt trails,
## stone stepping-stone ford, mountain brook channel, and timber footbridge.

const MountainLayoutData := preload("res://src/maps/mountain_layout_data.gd")

const TEX_GRASS := preload("res://assets/sprites_2d/maps/tiles/tile_autumn_grass.png")
const TEX_TRAIL := preload("res://assets/sprites_2d/maps/tiles/tile_mountain_trail.png")
const TEX_WATER := preload("res://assets/sprites_2d/town/tiles/tile_canal_water.png")
const TEX_BRIDGE := preload("res://assets/sprites_2d/mountain/mtn_timber_bridge.png")


func _ready() -> void:
	z_index = -10
	texture_repeat = CanvasItem.TEXTURE_REPEAT_ENABLED
	for old in get_children():
		old.queue_free()
	var br := Sprite2D.new()
	br.name = "TimberBridge"
	br.texture = TEX_BRIDGE
	br.position = MountainLayoutData.BRIDGE_POS
	br.z_index = 4
	var target_w := 240.0
	var sc := target_w / maxf(1.0, float(TEX_BRIDGE.get_width()))
	br.scale = Vector2(sc, sc)
	add_child(br)
	queue_redraw()


func _draw_tiled_rect(tex: Texture2D, rect: Rect2, uv_scale: float = 0.72, tint: Color = Color.WHITE) -> void:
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


func _draw_trail_segment_pad(pos: Vector2, rad: float, tex: Texture2D = TEX_TRAIL, tint: Color = Color.WHITE) -> void:
	var pts := PackedVector2Array()
	var uvs := PackedVector2Array()
	var cols := PackedColorArray()
	var tw := maxf(1.0, float(tex.get_width()) * 1.0)
	var th := maxf(1.0, float(tex.get_height()) * 1.0)
	var steps := 22
	for i in range(steps):
		var ang := TAU * float(i) / float(steps)
		var pt := pos + Vector2(cos(ang) * rad, sin(ang) * rad * 0.90)
		pts.append(pt)
		uvs.append(Vector2(pt.x / tw, pt.y / th))
		cols.append(tint)
	draw_polygon(pts, cols, uvs, tex)


func _sample_smooth_polyline(poly: PackedVector2Array, step_px: float = 28.0) -> PackedVector2Array:
	if poly.size() < 2:
		return poly
	# Chaikin corner-smoothing pass (2 iterations) then dense uniform resampling for soft curves
	var cur := poly
	for _it in range(2):
		var nxt := PackedVector2Array()
		nxt.append(cur[0])
		for i in range(cur.size() - 1):
			var p0 := cur[i]
			var p1 := cur[i + 1]
			nxt.append(p0.lerp(p1, 0.25))
			nxt.append(p0.lerp(p1, 0.75))
		nxt.append(cur[cur.size() - 1])
		cur = nxt
	var out := PackedVector2Array()
	for i in range(cur.size() - 1):
		var a := cur[i]
		var b := cur[i + 1]
		var dist := a.distance_to(b)
		var count := maxi(1, int(ceil(dist / maxf(8.0, step_px))))
		for j in range(count):
			out.append(a.lerp(b, float(j) / float(count)))
	out.append(cur[cur.size() - 1])
	return out


func _draw_trail_ribbon(poly: PackedVector2Array, width: float) -> void:
	var pts := _sample_smooth_polyline(poly, 24.0)
	if pts.is_empty():
		return
	var half := width * 0.5
	# Soft outer blended verge halos so dirt trail dissolves naturally into autumn grass
	for pt in pts:
		_draw_trail_segment_pad(pt, half + 14.0, TEX_TRAIL, Color(1.0, 1.0, 1.0, 0.24))
	for pt in pts:
		_draw_trail_segment_pad(pt, half + 6.0, TEX_TRAIL, Color(1.0, 1.0, 1.0, 0.48))
	for pt in pts:
		_draw_trail_segment_pad(pt, half, TEX_TRAIL, Color.WHITE)


func _draw() -> void:
	var w := MountainLayoutData.MAP_SIZE.x
	var h := MountainLayoutData.MAP_SIZE.y

	# 1. Autumn hillside grass base (128x128 tile = 64x64 art px * 2)
	_draw_tiled_rect(TEX_GRASS, Rect2(0.0, 0.0, w, h), 1.0)

	# 2. Organic autumn hillside moss & golden grass contour washes (no artificial straight lines)
	var wash_spots := [
		Vector3(460.0, 420.0, 175.0),
		Vector3(980.0, 690.0, 210.0),
		Vector3(640.0, 1120.0, 190.0),
		Vector3(1980.0, 390.0, 195.0),
		Vector3(2340.0, 880.0, 220.0),
		Vector3(1920.0, 1410.0, 185.0),
	]
	for ws in wash_spots:
		_draw_trail_segment_pad(Vector2(ws.x, ws.y), ws.z, TEX_GRASS, Color(0.86, 0.78, 0.56, 0.26))

	# 3. Winding mountain dirt trails & 5 forage glade clearings
	for poly in MountainLayoutData.get_trail_polylines():
		_draw_trail_ribbon(poly, 98.0)
	for spot in MountainLayoutData.FORAGE_SPOTS:
		var sp: Vector2 = spot["pos"]
		_draw_trail_segment_pad(sp + Vector2(0.0, 20.0), 82.0)

	# 4. North-south shallow mountain brook (x=1350..1495) with stone bank edging
	var bx0 := MountainLayoutData.BROOK_X_MIN
	var bx1 := MountainLayoutData.BROOK_X_MAX
	var bank_w := 14.0
	draw_rect(Rect2(bx0 - bank_w, 0.0, (bx1 - bx0) + bank_w * 2.0, h), Color(0.56, 0.52, 0.44, 0.92), true)
	_draw_tiled_rect(TEX_WATER, Rect2(bx0, 0.0, bx1 - bx0, h), 1.0)
	draw_line(Vector2(bx0, 0.0), Vector2(bx0, h), Color(0.28, 0.22, 0.16, 0.80), 2.5)
	draw_line(Vector2(bx1, 0.0), Vector2(bx1, h), Color(0.28, 0.22, 0.16, 0.80), 2.5)

	# 5. Northern flat stepping-stone ford across the brook
	var ford := MountainLayoutData.FORD_WALK_RECT
	for sx in [bx0 + 24.0, bx0 + 72.0, bx0 + 120.0]:
		var sr := Rect2(sx - 18.0, ford.get_center().y - 18.0, 36.0, 36.0)
		draw_rect(sr, Color(0.76, 0.72, 0.64, 1.0), true)
		draw_rect(sr, Color(0.28, 0.22, 0.16, 0.9), false, 2.0)
