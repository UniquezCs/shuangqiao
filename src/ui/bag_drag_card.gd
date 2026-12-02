class_name BagDragCard
extends PanelContainer
## Draggable retro bamboo inventory item card for placing produce onto the 6x4 stall blanket.

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")

var inv_slot: int = -1
var item_id: String = ""
var item_name: String = ""
var qty: int = 0
var stall_w: int = 1
var stall_h: int = 1
var icon_tex: Texture2D = null


func setup(p_slot: int, p_id: String, p_name: String, p_qty: int, p_size: Vector2i, p_price: int, p_icon: Texture2D) -> void:
	inv_slot = p_slot
	item_id = p_id
	item_name = p_name
	qty = p_qty
	stall_w = p_size.x
	stall_h = p_size.y
	icon_tex = p_icon

	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_DRAG
	add_theme_stylebox_override("panel", RetroTownTheme.make_bamboo_slot_style(false))

	var hbox := HBoxContainer.new()
	hbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hbox.add_theme_constant_override("separation", 8)
	add_child(hbox)

	var ico := TextureRect.new()
	ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ico.custom_minimum_size = Vector2(36.0, 36.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.texture = icon_tex
	hbox.add_child(ico)

	var v := VBoxContainer.new()
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	v.add_theme_constant_override("separation", 1)
	hbox.add_child(v)

	var top := Label.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.text = "%s  ×%d" % [item_name, qty]
	top.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	top.add_theme_font_size_override("font_size", 14)
	v.add_child(top)

	var sub := Label.new()
	sub.mouse_filter = Control.MOUSE_FILTER_IGNORE
	sub.text = "占 %d×%d 格 · 建议价 ¥%d · 拖到左毯" % [stall_w, stall_h, p_price]
	sub.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	sub.add_theme_font_size_override("font_size", 11)
	v.add_child(sub)


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id.is_empty() or qty <= 0:
		return null
	var preview := PanelContainer.new()
	preview.custom_minimum_size = Vector2(stall_w * 56.0, stall_h * 56.0)
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.98, 0.94, 0.84, 0.85)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = RetroTownTheme.SEAL_RED
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	preview.add_theme_stylebox_override("panel", st)

	var ico := TextureRect.new()
	ico.texture = icon_tex
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ico.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ico.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.add_child(ico)
	set_drag_preview(preview)

	return {
		"source": "backpack_card",
		"inv_slot": inv_slot,
		"item_id": item_id,
		"w": stall_w,
		"h": stall_h,
	}
