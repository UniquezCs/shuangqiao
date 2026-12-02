class_name BackpackSlotTile
extends Button
## Minimalist woven-bamboo backpack slot showing only item icon + translucent quantity count,
## supporting drag-swap reordering and returning dragged items from the stall blanket.

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")

const ICONLESS_SHORT_NAMES := {
	"hoe": "铁锄头",
	"watering_can": "水壶",
	"sickle": "镰刀",
	"fertilizer": "复合肥",
	"apple_seed": "苹果苗",
	"pear_seed": "鸭梨苗",
	"banana_seed": "香蕉苗",
	"grape_seed": "葡萄苗",
	"cabbage_seed": "白菜籽",
	"tomato_seed": "番茄籽",
	"cucumber_seed": "黄瓜籽",
	"potato_seed": "土豆种",
}

signal slot_selected(slot_idx: int)
signal slot_swapped(from_idx: int, to_idx: int)
signal stall_item_returned(uid: int)

var slot_idx: int = -1
var item_id: String = ""
var qty: int = 0
var item_size: Vector2i = Vector2i(1, 1)
var icon_tex: Texture2D = null

var _slot_norm: StyleBox = null
var _slot_hov: StyleBox = null
var _slot_pressed: StyleBox = null
var _slot_selected: StyleBox = null
var _is_selected: bool = false


static func _category_meta(category: String) -> Dictionary:
	match category:
		"tool":
			return {"tag": "具", "cat": "tool"}
		"seed":
			return {"tag": "种", "cat": "seed"}
		"consumable":
			return {"tag": "肥", "cat": "consumable"}
		_:
			return {"tag": "货", "cat": "produce"}


static func _short_item_label(p_item_id: String, item_name: String, category: String) -> String:
	if ICONLESS_SHORT_NAMES.has(p_item_id):
		return str(ICONLESS_SHORT_NAMES[p_item_id])
	if item_name.length() <= 3:
		return item_name
	if category == "seed" and (item_name.ends_with("苗") or item_name.ends_with("籽") or item_name.ends_with("种")):
		return item_name.substr(0, 2) + item_name.substr(item_name.length() - 1, 1)
	return item_name.substr(item_name.length() - 3, 3)


func set_selected(selected: bool) -> void:
	_is_selected = selected
	if _is_selected and _slot_selected != null:
		add_theme_stylebox_override("normal", _slot_selected)
		add_theme_stylebox_override("hover", _slot_selected)
		add_theme_stylebox_override("pressed", _slot_pressed if _slot_pressed != null else _slot_selected)
	else:
		if _slot_norm != null:
			add_theme_stylebox_override("normal", _slot_norm)
		if _slot_hov != null:
			add_theme_stylebox_override("hover", _slot_hov)
		if _slot_pressed != null:
			add_theme_stylebox_override("pressed", _slot_pressed)
		elif _slot_hov != null:
			add_theme_stylebox_override("pressed", _slot_hov)


func setup(
	p_idx: int,
	p_id: String,
	p_qty: int,
	p_size: Vector2i,
	p_icon: Texture2D,
	slot_norm: StyleBox,
	slot_hov: StyleBox,
	p_tile_size: Vector2 = Vector2(52.0, 50.0),
	slot_pressed: StyleBox = null,
	slot_selected_style: StyleBox = null,
	p_selected: bool = false
) -> void:
	slot_idx = p_idx
	item_id = p_id
	qty = p_qty
	item_size = p_size
	icon_tex = p_icon
	_slot_norm = slot_norm
	_slot_hov = slot_hov
	_slot_pressed = slot_pressed
	_slot_selected = slot_selected_style

	focus_mode = Control.FOCUS_NONE
	custom_minimum_size = p_tile_size
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if (not p_id.is_empty() and p_qty > 0) else Control.CURSOR_ARROW
	set_selected(p_selected)

	mouse_entered.connect(func() -> void:
		if not item_id.is_empty() and qty > 0:
			slot_selected.emit(slot_idx)
	)
	pressed.connect(func() -> void:
		if not item_id.is_empty() and qty > 0:
			slot_selected.emit(slot_idx)
	)

	if not item_id.is_empty() and qty > 0:
		var info := DataRegistry.get_item(item_id)
		var item_name := str(info.get("name", item_id))
		var category := str(info.get("category", "produce"))
		var max_stack := int(info.get("max_stack", 99))
		tooltip_text = "%s ×%d · 占%d×%d格 · 参卖¥%d" % [
			item_name,
			qty,
			p_size.x,
			p_size.y,
			int(info.get("base_sell_price", 10)),
		]

		if icon_tex != null:
			var ico := TextureRect.new()
			ico.name = "ItemIcon"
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
		else:
			var meta := _category_meta(category)
			var cat_badge := PanelContainer.new()
			cat_badge.name = "CategoryBadge"
			cat_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cat_badge.set_anchors_preset(Control.PRESET_TOP_LEFT)
			cat_badge.offset_left = 4.0
			cat_badge.offset_top = 2.0
			cat_badge.offset_right = 4.0
			cat_badge.offset_bottom = 2.0
			cat_badge.add_theme_stylebox_override("panel", RetroTownTheme.make_category_badge_style(str(meta["cat"])))

			var cat_lbl := Label.new()
			cat_lbl.name = "CategoryLabel"
			cat_lbl.text = str(meta["tag"])
			cat_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cat_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			cat_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cat_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88, 1.0))
			cat_lbl.add_theme_font_size_override("font_size", 9)
			cat_badge.add_child(cat_lbl)
			add_child(cat_badge)

			var badge_lbl := Label.new()
			badge_lbl.name = "ItemShortLabel"
			badge_lbl.text = _short_item_label(item_id, item_name, category)
			badge_lbl.set_anchors_preset(Control.PRESET_FULL_RECT)
			badge_lbl.offset_left = 3.0
			badge_lbl.offset_right = -3.0
			badge_lbl.offset_top = 16.0
			badge_lbl.offset_bottom = -17.0
			badge_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			badge_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			badge_lbl.clip_text = true
			badge_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			badge_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
			badge_lbl.add_theme_font_size_override("font_size", 11)
			add_child(badge_lbl)

		if max_stack > 1 or qty > 1:
			var qty_badge := PanelContainer.new()
			qty_badge.name = "QtyBadge"
			qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qty_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			qty_badge.grow_horizontal = Control.GROW_DIRECTION_BEGIN
			qty_badge.grow_vertical = Control.GROW_DIRECTION_BEGIN
			qty_badge.offset_left = -2.0
			qty_badge.offset_top = -2.0
			qty_badge.offset_right = -2.0
			qty_badge.offset_bottom = -2.0
			qty_badge.add_theme_stylebox_override("panel", RetroTownTheme.make_qty_badge_style())

			var q_lbl := Label.new()
			q_lbl.name = "QtyLabel"
			q_lbl.text = "%d" % qty
			q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			q_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			q_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88, 1.0))
			q_lbl.add_theme_font_size_override("font_size", 10)
			qty_badge.add_child(q_lbl)
			add_child(qty_badge)
	else:
		tooltip_text = ""


func build_drag_preview() -> Control:
	if item_id.is_empty() or qty <= 0:
		return null
	var info := DataRegistry.get_item(item_id)
	var category := str(info.get("category", "produce"))
	var item_name := str(info.get("name", item_id))

	var wrap := PanelContainer.new()
	wrap.name = "DragPreviewCard"
	wrap.custom_minimum_size = Vector2(46.0, 46.0)
	wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.97, 0.93, 0.84, 0.92)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = RetroTownTheme.SEAL_RED
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	st.content_margin_left = 3.0
	st.content_margin_right = 3.0
	st.content_margin_top = 3.0
	st.content_margin_bottom = 3.0
	wrap.add_theme_stylebox_override("panel", st)

	if icon_tex != null:
		var ico := TextureRect.new()
		ico.texture = icon_tex
		ico.custom_minimum_size = Vector2(32.0, 32.0)
		ico.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		ico.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.mouse_filter = Control.MOUSE_FILTER_IGNORE
		wrap.add_child(ico)
	else:
		var box := VBoxContainer.new()
		box.mouse_filter = Control.MOUSE_FILTER_IGNORE
		box.alignment = BoxContainer.ALIGNMENT_CENTER
		box.add_theme_constant_override("separation", 2)
		wrap.add_child(box)

		var meta := _category_meta(category)
		var tag_pill := PanelContainer.new()
		tag_pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_pill.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		tag_pill.add_theme_stylebox_override("panel", RetroTownTheme.make_category_badge_style(str(meta["cat"])))

		var tag_lbl := Label.new()
		tag_lbl.text = str(meta["tag"])
		tag_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		tag_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		tag_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88, 1.0))
		tag_lbl.add_theme_font_size_override("font_size", 9)
		tag_pill.add_child(tag_lbl)
		box.add_child(tag_pill)

		var name_lbl := Label.new()
		name_lbl.text = _short_item_label(item_id, item_name, category)
		name_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		name_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		name_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 10)
		box.add_child(name_lbl)

	return wrap


func _get_drag_data(_at_position: Vector2) -> Variant:
	if item_id.is_empty() or qty <= 0:
		return null
	if get_viewport() != null and get_viewport().gui_is_dragging():
		var preview := build_drag_preview()
		if preview != null:
			set_drag_preview(preview)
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
				slot_swapped.emit(from_idx, slot_idx)
				EventBus.inventory_changed.emit()
	elif src == "stall_grid":
		var uid := int(d.get("uid", -1))
		if uid > 0 and GameSession.return_stall_placement_to_inventory(uid):
			stall_item_returned.emit(uid)
