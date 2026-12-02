class_name BackpackSlotTile
extends Button
## Minimalist woven-bamboo backpack slot showing only item icon + translucent quantity count,
## supporting drag-swap reordering and returning dragged items from the stall blanket.

signal slot_selected(slot_idx: int)
signal slot_swapped(from_idx: int, to_idx: int)
signal stall_item_returned(uid: int)

var slot_idx: int = -1
var item_id: String = ""
var qty: int = 0
var item_size: Vector2i = Vector2i(1, 1)
var icon_tex: Texture2D = null


func setup(p_idx: int, p_id: String, p_qty: int, p_size: Vector2i, p_icon: Texture2D, slot_norm: StyleBox, slot_hov: StyleBox, p_tile_size: Vector2 = Vector2(52.0, 50.0)) -> void:
	slot_idx = p_idx
	item_id = p_id
	qty = p_qty
	item_size = p_size
	icon_tex = p_icon

	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = p_tile_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not p_id.is_empty() and p_qty > 0) else Control.CURSOR_ARROW
	add_theme_stylebox_override("normal", slot_norm)
	add_theme_stylebox_override("hover", slot_hov)
	add_theme_stylebox_override("pressed", slot_hov)

	mouse_entered.connect(func() -> void: slot_selected.emit(slot_idx))
	pressed.connect(func() -> void: slot_selected.emit(slot_idx))

	if not item_id.is_empty() and qty > 0:
		var info := DataRegistry.get_item(item_id)
		tooltip_text = "%s ×%d · 占%d×%d格 · 参卖¥%d" % [
			str(info.get("name", item_id)),
			qty,
			p_size.x,
			p_size.y,
			int(info.get("base_sell_price", 10)),
		]

		var ico := TextureRect.new()
		ico.set_anchors_preset(Control.PRESET_CENTER)
		ico.anchor_left = 0.5
		ico.anchor_top = 0.5
		ico.anchor_right = 0.5
		ico.anchor_bottom = 0.5
		ico.offset_left = -16.0
		ico.offset_top = -16.0
		ico.offset_right = 16.0
		ico.offset_bottom = 16.0
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = icon_tex
		add_child(ico)

		var qty_badge := PanelContainer.new()
		qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		qty_badge.anchor_left = 1.0
		qty_badge.anchor_top = 1.0
		qty_badge.anchor_right = 1.0
		qty_badge.anchor_bottom = 1.0
		qty_badge.offset_left = -20.0
		qty_badge.offset_top = -15.0
		qty_badge.offset_right = -2.0
		qty_badge.offset_bottom = -2.0
		var qb_st := StyleBoxFlat.new()
		qb_st.bg_color = Color(0.18, 0.12, 0.08, 0.30)
		qb_st.corner_radius_top_left = 3
		qb_st.corner_radius_top_right = 3
		qb_st.corner_radius_bottom_left = 3
		qb_st.corner_radius_bottom_right = 3
		qb_st.content_margin_left = 3
		qb_st.content_margin_right = 3
		qb_st.content_margin_top = 0
		qb_st.content_margin_bottom = 0
		qty_badge.add_theme_stylebox_override("panel", qb_st)

		var q_lbl := Label.new()
		q_lbl.text = "%d" % qty
		q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		q_lbl.add_theme_color_override("font_color", Color(0.99, 0.97, 0.90, 0.90))
		q_lbl.add_theme_font_size_override("font_size", 10)
		qty_badge.add_child(q_lbl)
		add_child(qty_badge)
	else:
		tooltip_text = ""


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id.is_empty() or qty <= 0:
		return null
	var ico := TextureRect.new()
	ico.texture = icon_tex
	ico.custom_minimum_size = Vector2(36.0, 36.0)
	ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	set_drag_preview(ico)
	return {
		"source": "backpack_slot",
		"slot_idx": slot_idx,
		"inv_slot": slot_idx,
		"item_id": item_id,
		"w": item_size.x,
		"h": item_size.y,
	}


func _can_drop_data(_at_position: Vector2, data: Variant) -> bool:
	if not (data is Dictionary):
		return false
	var src := str((data as Dictionary).get("source", ""))
	return src == "backpack_slot" or src == "stall_grid"


func _drop_data(_at_position: Vector2, data: Variant) -> void:
	if not (data is Dictionary):
		return
	var d := data as Dictionary
	var src := str(d.get("source", ""))
	if src == "backpack_slot":
		var from_idx := int(d.get("slot_idx", -1))
		if from_idx >= 0 and from_idx != slot_idx:
			if GameSession.inventory.swap_slots(from_idx, slot_idx):
				EventBus.inventory_changed.emit()
				slot_swapped.emit(from_idx, slot_idx)
	elif src == "stall_grid":
		var uid := int(d.get("uid", -1))
		if uid > 0 and GameSession.return_stall_placement_to_inventory(uid):
			stall_item_returned.emit(uid)
