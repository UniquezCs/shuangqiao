class_name BlanketStall2D
extends Node2D
## Coarse-cloth ground blanket stall rendering placed 2D items cleanly (no price/qty text tags).

const BLANKET_TEX := preload("res://assets/sprites_2d/town/prop_stall_blanket.png")

var displayed_counts: Dictionary = {}
var float_anchor: Marker2D = null

var _blanket_sprite: Sprite2D = null
var _goods_container: Node2D = null
var _interact_area: Area2D = null
var _interact_col: CollisionShape2D = null
var _icon_cache: Dictionary = {}
var _shadow_tex: Texture2D = null


func _ready() -> void:
	_build_shadow_tex()
	_build_nodes()
	visibility_changed.connect(_sync_interact_area)
	_sync_interact_area()


func _build_shadow_tex() -> void:
	var img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(32):
			var nx := (float(x) - 15.5) / 14.5
			var ny := (float(y) - 7.5) / 6.5
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.34, 0.0, 0.34)
			img.set_pixel(x, y, Color(0.16, 0.11, 0.07, a))
	_shadow_tex = ImageTexture.create_from_image(img)


func _build_nodes() -> void:
	_blanket_sprite = Sprite2D.new()
	_blanket_sprite.name = "BlanketSprite"
	_blanket_sprite.texture = BLANKET_TEX
	_blanket_sprite.scale = Vector2(1.0, 1.0)
	_blanket_sprite.z_index = -2
	add_child(_blanket_sprite)

	_goods_container = Node2D.new()
	_goods_container.name = "GoodsContainer"
	_goods_container.z_index = -1
	add_child(_goods_container)

	float_anchor = Marker2D.new()
	float_anchor.name = "FloatAnchor"
	float_anchor.position = Vector2(0.0, -74.0)
	add_child(float_anchor)

	_interact_area = Area2D.new()
	_interact_area.name = "InteractArea"
	_interact_area.add_to_group("interact_trigger")
	_interact_area.set_meta("interact_id", "blanket_stall")
	_interact_area.set_meta("interact_title", "粗布地摊")
	var col := CollisionShape2D.new()
	var circ := CircleShape2D.new()
	circ.radius = 96.0
	col.shape = circ
	_interact_col = col
	_interact_area.add_child(col)
	add_child(_interact_area)


func _sync_interact_area() -> void:
	var active := is_visible_in_tree()
	if _interact_area:
		_interact_area.monitoring = active
		_interact_area.monitorable = active
	if _interact_col:
		_interact_col.disabled = not active


func _load_item_texture(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D
	var info := DataRegistry.get_item(item_id)
	var icon_path := str(info.get("icon", ""))
	if not icon_path.is_empty() and ResourceLoader.exists(icon_path):
		var tex := load(icon_path) as Texture2D
		_icon_cache[item_id] = tex
		return tex
	return null


func _grid_to_local(gx: float, gy: float, cols: int, rows: int) -> Vector2:
	# Maps normalized 6x4 coordinates onto the rectangular usable linen surface of prop_stall_blanket.png (336x160 @ 0.5x = 168x80)
	var u := clampf(gx / float(maxi(1, cols)), 0.0, 1.0)
	var v := clampf(gy / float(maxi(1, rows)), 0.0, 1.0)
	var local_x := lerpf(-74.0, 74.0, u)
	var local_y := lerpf(-32.0, 32.0, v)
	return Vector2(local_x, local_y)


func refresh_grid_display(placements: Array[Dictionary], cols: int = 6, rows: int = 4) -> void:
	if _goods_container == null:
		return
	for c in _goods_container.get_children():
		_goods_container.remove_child(c)
		c.queue_free()
	displayed_counts.clear()

	# Sort back-to-front so lower-row items naturally overlap upper-row items
	var sorted := placements.duplicate()
	sorted.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var ay := float(a.get("y", 0)) + float(a.get("h", 1)) * 0.5
		var by := float(b.get("y", 0)) + float(b.get("h", 1)) * 0.5
		return ay < by
	)

	for p in sorted:
		var item_id := str(p.get("item_id", ""))
		if item_id.is_empty():
			continue
		displayed_counts[item_id] = int(displayed_counts.get(item_id, 0)) + 1

		var tex := _load_item_texture(item_id)
		if tex == null:
			continue

		var px := float(p.get("x", 0))
		var py := float(p.get("y", 0))
		var pw := maxf(1.0, float(p.get("w", 1)))
		var ph := maxf(1.0, float(p.get("h", 1)))
		var center := _grid_to_local(px + pw * 0.5, py + ph * 0.5, cols, rows)

		# Target footprint size on the 168x80 rectangular world blanket
		var cell_w := 24.0
		var cell_h := 16.0
		var target_px := Vector2(pw * cell_w * 0.92, ph * cell_h * 0.95)
		var tex_sz := tex.get_size()
		var scale_factor := minf(target_px.x / maxf(1.0, tex_sz.x), target_px.y / maxf(1.0, tex_sz.y))

		if _shadow_tex != null:
			var sh := Sprite2D.new()
			sh.texture = _shadow_tex
			sh.position = center + Vector2(0.0, target_px.y * 0.24)
			sh.scale = Vector2(maxf(0.55, target_px.x / 28.0), maxf(0.45, target_px.y / 24.0))
			_goods_container.add_child(sh)

		var sp := Sprite2D.new()
		sp.texture = tex
		sp.position = center
		sp.scale = Vector2(scale_factor, scale_factor)
		_goods_container.add_child(sp)
