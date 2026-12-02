class_name BlanketStall2D
extends Node2D
## Coarse-cloth ground blanket stall that renders individual stocked produce items in real time.

const BLANKET_TEX := preload("res://assets/sprites_2d/town/prop_stall_blanket.png")

const QUADRANT_CENTERS: Array[Vector2] = [
	Vector2(-48.0, -24.0),
	Vector2(48.0, -24.0),
	Vector2(-48.0, 22.0),
	Vector2(48.0, 22.0),
]

const PILE_OFFSETS: Array[Vector2] = [
	Vector2(-15.0, -7.0),
	Vector2(0.0, -9.0),
	Vector2(15.0, -7.0),
	Vector2(-11.0, 6.0),
	Vector2(4.0, 7.0),
	Vector2(17.0, 5.0),
]

var displayed_counts: Dictionary = {}
var float_anchor: Marker2D = null

var _blanket_sprite: Sprite2D = null
var _goods_container: Node2D = null
var _banner_panel: PanelContainer = null
var _banner_label: Label = null
var _interact_area: Area2D = null
var _icon_cache: Dictionary = {}


func _ready() -> void:
	_build_nodes()


func _build_nodes() -> void:
	_blanket_sprite = Sprite2D.new()
	_blanket_sprite.name = "BlanketSprite"
	_blanket_sprite.texture = BLANKET_TEX
	_blanket_sprite.z_index = -2
	add_child(_blanket_sprite)

	_goods_container = Node2D.new()
	_goods_container.name = "GoodsContainer"
	_goods_container.z_index = -1
	add_child(_goods_container)

	_banner_panel = PanelContainer.new()
	_banner_panel.name = "BannerPanel"
	_banner_panel.z_index = 14
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.722, 0.231, 0.165, 0.94)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(0.961, 0.933, 0.878, 0.95)
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_left = 4
	st.corner_radius_bottom_right = 4
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 3
	st.content_margin_bottom = 3
	_banner_panel.add_theme_stylebox_override("panel", st)

	_banner_label = Label.new()
	_banner_label.text = "「地摊已铺 · 暂休」"
	_banner_label.add_theme_color_override("font_color", Color(0.99, 0.96, 0.89, 1.0))
	_banner_label.add_theme_font_size_override("font_size", 12)
	_banner_panel.add_child(_banner_label)
	add_child(_banner_panel)
	_banner_panel.reset_size()
	_banner_panel.position = Vector2(-_banner_panel.size.x * 0.5, -104.0)

	float_anchor = Marker2D.new()
	float_anchor.name = "FloatAnchor"
	float_anchor.position = Vector2(0.0, -86.0)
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
	_interact_area.add_child(col)
	add_child(_interact_area)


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


func refresh_goods_display(slots: Array[Dictionary], is_open: bool) -> void:
	if _goods_container == null:
		return
	for c in _goods_container.get_children():
		_goods_container.remove_child(c)
		c.queue_free()
	displayed_counts.clear()

	var total_stock := 0
	for i in range(mini(slots.size(), QUADRANT_CENTERS.size())):
		var s: Dictionary = slots[i]
		var item_id := str(s.get("item_id", ""))
		var qty := int(s.get("qty", 0))
		var unit_price := int(s.get("unit_price", 0))
		if item_id.is_empty() or qty <= 0:
			continue

		total_stock += qty
		var visual_n := mini(qty, 6)
		displayed_counts[item_id] = visual_n

		var center: Vector2 = QUADRANT_CENTERS[i]
		var tex := _load_item_texture(item_id)
		if tex != null:
			for k in range(visual_n):
				var sp := Sprite2D.new()
				sp.texture = tex
				sp.scale = Vector2(0.24, 0.24)
				sp.position = center + PILE_OFFSETS[k]
				_goods_container.add_child(sp)

		# Small cream price & quantity paper tag at bottom of each quadrant
		var tag := PanelContainer.new()
		var tst := StyleBoxFlat.new()
		tst.bg_color = Color(0.976, 0.949, 0.890, 0.94)
		tst.border_width_left = 1
		tst.border_width_top = 1
		tst.border_width_right = 1
		tst.border_width_bottom = 1
		tst.border_color = Color(0.28, 0.20, 0.14, 0.9)
		tst.corner_radius_top_left = 3
		tst.corner_radius_top_right = 3
		tst.corner_radius_bottom_left = 3
		tst.corner_radius_bottom_right = 3
		tst.content_margin_left = 4
		tst.content_margin_right = 4
		tst.content_margin_top = 1
		tst.content_margin_bottom = 1
		tag.add_theme_stylebox_override("panel", tst)

		var lbl := Label.new()
		lbl.text = "¥%d ×%d" % [unit_price, qty]
		lbl.add_theme_color_override("font_color", Color(0.22, 0.14, 0.10, 1.0))
		lbl.add_theme_font_size_override("font_size", 10)
		tag.add_child(lbl)
		_goods_container.add_child(tag)
		tag.reset_size()
		tag.position = center + Vector2(-tag.size.x * 0.5, 11.0)

	if _banner_label and _banner_panel:
		if is_open and total_stock > 0:
			_banner_label.text = "「地摊营业中」"
		elif is_open:
			_banner_label.text = "「营业中 · 待补货」"
		else:
			_banner_label.text = "「地摊已铺 · 暂休」"
		_banner_panel.reset_size()
		_banner_panel.position = Vector2(-_banner_panel.size.x * 0.5, -104.0)
