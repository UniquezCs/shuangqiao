class_name RetroTownTheme
extends RefCounted
## 1990s retro small-town ledger & woven-bamboo UI theme helpers backed by 9-slice textures.

const TEX_PANEL := preload("res://assets/sprites_2d/ui/panel_retro_wood.png")
const TEX_HUD := preload("res://assets/sprites_2d/ui/hud_wooden_ledger.png")
const TEX_BTN_WOOD := preload("res://assets/sprites_2d/ui/btn_wood_normal.png")
const TEX_BTN_RED := preload("res://assets/sprites_2d/ui/btn_wood_red.png")
const TEX_BTN_GREEN := preload("res://assets/sprites_2d/ui/btn_wood_green.png")
const TEX_SEAL := preload("res://assets/sprites_2d/ui/seal_badge.png")
const TEX_HOTBAR_BAR := preload("res://assets/sprites_2d/ui/hotbar_bar.png")
const TEX_HOTBAR_SLOT_NORMAL := preload("res://assets/sprites_2d/ui/hotbar_slot_normal.png")
const TEX_HOTBAR_SLOT_ACTIVE := preload("res://assets/sprites_2d/ui/hotbar_slot_active.png")

const INK_DARK := Color(0.20, 0.14, 0.10, 1.0)
const INK_MUTED := Color(0.42, 0.32, 0.25, 1.0)
const SEAL_RED := Color(0.69, 0.19, 0.14, 1.0)
const COOP_GREEN := Color(0.16, 0.42, 0.23, 1.0)


static func make_panel_style(compact: bool = false) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_PANEL
	var tm := 26.0 if compact else 32.0
	st.texture_margin_left = tm
	st.texture_margin_top = tm
	st.texture_margin_right = tm
	st.texture_margin_bottom = tm
	st.content_margin_left = 22.0 if compact else 26.0
	st.content_margin_top = 22.0 if compact else 22.0
	st.content_margin_right = 22.0 if compact else 26.0
	st.content_margin_bottom = 20.0 if compact else 22.0
	return st


static func make_clean_panel_style(compact: bool = false) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_PANEL
	var tm := 20.0
	st.texture_margin_left = tm
	st.texture_margin_top = tm
	st.texture_margin_right = tm
	st.texture_margin_bottom = tm
	st.content_margin_left = 20.0 if compact else 24.0
	st.content_margin_top = 18.0 if compact else 20.0
	st.content_margin_right = 20.0 if compact else 24.0
	st.content_margin_bottom = 18.0 if compact else 20.0
	return st


static func make_hud_style() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_HUD
	st.texture_margin_left = 16.0
	st.texture_margin_top = 16.0
	st.texture_margin_right = 16.0
	st.texture_margin_bottom = 16.0
	st.content_margin_left = 18.0
	st.content_margin_top = 14.0
	st.content_margin_right = 18.0
	st.content_margin_bottom = 14.0
	return st


static func make_hotbar_panel_style() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_HOTBAR_BAR
	st.texture_margin_left = 16.0
	st.texture_margin_top = 16.0
	st.texture_margin_right = 16.0
	st.texture_margin_bottom = 16.0
	st.content_margin_left = 10.0
	st.content_margin_top = 7.0
	st.content_margin_right = 10.0
	st.content_margin_bottom = 7.0
	return st


static func make_hotbar_slot_style(selected: bool = false, hover: bool = false, pressed: bool = false) -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_HOTBAR_SLOT_ACTIVE if selected else TEX_HOTBAR_SLOT_NORMAL
	st.texture_margin_left = 12.0
	st.texture_margin_top = 12.0
	st.texture_margin_right = 12.0
	st.texture_margin_bottom = 12.0
	st.content_margin_left = 3.0
	st.content_margin_top = 3.0
	st.content_margin_right = 3.0
	st.content_margin_bottom = 3.0
	if pressed:
		st.modulate_color = Color(0.88, 0.85, 0.80, 1.0)
	elif hover:
		st.modulate_color = Color(1.06, 1.04, 1.00, 1.0)
	return st


static func make_subcard_style(bg: Color = Color(0.968, 0.941, 0.878, 0.96), border: Color = Color(0.48, 0.34, 0.24, 0.72)) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = bg
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 2
	st.border_color = border
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_left = 4
	st.corner_radius_bottom_right = 4
	st.content_margin_left = 10
	st.content_margin_right = 10
	st.content_margin_top = 6
	st.content_margin_bottom = 6
	return st


static func make_woven_tray_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.835, 0.758, 0.630, 0.94)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 3
	st.border_color = Color(0.38, 0.25, 0.16, 0.92)
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	st.content_margin_left = 6.0
	st.content_margin_top = 6.0
	st.content_margin_right = 6.0
	st.content_margin_bottom = 6.0
	return st


static func make_bamboo_slot_style(hover: bool = false, occupied: bool = false, selected: bool = false, pressed: bool = false) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	if pressed:
		st.bg_color = Color(0.910, 0.855, 0.750, 0.98)
		st.border_width_left = 2
		st.border_width_top = 2
		st.border_width_right = 2
		st.border_width_bottom = 1
		st.border_color = SEAL_RED
	elif selected:
		st.bg_color = Color(0.996, 0.962, 0.865, 1.0) if hover else Color(0.992, 0.955, 0.850, 1.0)
		st.border_width_left = 2
		st.border_width_top = 2
		st.border_width_right = 2
		st.border_width_bottom = 2
		st.border_color = SEAL_RED
		st.shadow_size = 1
		st.shadow_color = Color(0.20, 0.13, 0.08, 0.14)
	elif hover:
		st.bg_color = Color(0.992, 0.960, 0.875, 1.0)
		st.border_width_left = 2
		st.border_width_top = 2
		st.border_width_right = 2
		st.border_width_bottom = 2
		st.border_color = Color(0.72, 0.24, 0.16, 0.90)
	elif occupied:
		st.bg_color = Color(0.968, 0.938, 0.868, 0.98)
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 2
		st.border_color = Color(0.46, 0.32, 0.21, 0.82)
		st.shadow_size = 1
		st.shadow_color = Color(0.20, 0.13, 0.08, 0.12)
	else:
		st.bg_color = Color(0.875, 0.812, 0.700, 0.78)
		st.border_width_left = 1
		st.border_width_top = 1
		st.border_width_right = 1
		st.border_width_bottom = 1
		st.border_color = Color(0.52, 0.39, 0.27, 0.48)
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	st.content_margin_left = 4.0
	st.content_margin_top = 4.0
	st.content_margin_right = 4.0
	st.content_margin_bottom = 4.0
	return st


static func make_qty_badge_style() -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.18, 0.11, 0.07, 0.92)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color(0.64, 0.48, 0.30, 0.85)
	st.corner_radius_top_left = 4
	st.corner_radius_top_right = 4
	st.corner_radius_bottom_left = 4
	st.corner_radius_bottom_right = 4
	st.content_margin_left = 4.0
	st.content_margin_top = 0.0
	st.content_margin_right = 4.0
	st.content_margin_bottom = 0.0
	return st


static func make_category_badge_style(category: String) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	match category:
		"tool":
			st.bg_color = Color(0.27, 0.31, 0.37, 0.95)
			st.border_color = Color(0.17, 0.20, 0.25, 0.95)
		"seed":
			st.bg_color = Color(0.18, 0.45, 0.24, 0.95)
			st.border_color = Color(0.11, 0.30, 0.15, 0.95)
		"consumable":
			st.bg_color = Color(0.68, 0.37, 0.13, 0.95)
			st.border_color = Color(0.46, 0.24, 0.08, 0.95)
		_:
			st.bg_color = SEAL_RED
			st.border_color = Color(0.48, 0.12, 0.09, 0.95)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.corner_radius_top_left = 3
	st.corner_radius_top_right = 3
	st.corner_radius_bottom_left = 3
	st.corner_radius_bottom_right = 3
	st.content_margin_left = 4.0
	st.content_margin_top = 0.0
	st.content_margin_right = 4.0
	st.content_margin_bottom = 0.0
	return st


static func make_button(text: String, variant: String = "wood") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 13)

	var tex: Texture2D = TEX_BTN_WOOD
	var txt_col := INK_DARK
	var dis_col := Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.80)
	if variant == "red":
		tex = TEX_BTN_RED
		txt_col = Color(0.99, 0.96, 0.90, 1.0)
		dis_col = Color(0.95, 0.90, 0.84, 0.65)
	elif variant == "green":
		tex = TEX_BTN_GREEN
		txt_col = Color(0.98, 0.97, 0.93, 1.0)
		dis_col = Color(0.95, 0.93, 0.88, 0.65)

	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_color_override("font_disabled_color", dis_col)

	var normal := StyleBoxTexture.new()
	normal.texture = tex
	normal.texture_margin_left = 10.0
	normal.texture_margin_top = 10.0
	normal.texture_margin_right = 10.0
	normal.texture_margin_bottom = 10.0
	normal.content_margin_left = 14.0
	normal.content_margin_right = 14.0
	normal.content_margin_top = 7.0
	normal.content_margin_bottom = 7.0

	var hover := normal.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.08, 1.06, 1.02, 1.0)
	var pressed := normal.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.88, 0.85, 0.80, 1.0)
	var disabled := normal.duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.82, 0.78, 0.72, 0.72)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	return b


static func make_icon_button(text: String, variant: String = "wood", min_size: Vector2 = Vector2(26.0, 26.0)) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", 15)

	var tex: Texture2D = TEX_BTN_WOOD
	var txt_col := INK_DARK
	var dis_col := Color(INK_MUTED.r, INK_MUTED.g, INK_MUTED.b, 0.80)
	if variant == "red":
		tex = TEX_BTN_RED
		txt_col = Color(0.99, 0.96, 0.90, 1.0)
		dis_col = Color(0.95, 0.90, 0.84, 0.65)
	elif variant == "green":
		tex = TEX_BTN_GREEN
		txt_col = Color(0.98, 0.97, 0.93, 1.0)
		dis_col = Color(0.95, 0.93, 0.88, 0.65)

	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)
	b.add_theme_color_override("font_disabled_color", dis_col)

	var normal := StyleBoxTexture.new()
	normal.texture = tex
	normal.texture_margin_left = 8.0
	normal.texture_margin_top = 8.0
	normal.texture_margin_right = 8.0
	normal.texture_margin_bottom = 8.0
	normal.content_margin_left = 2.0
	normal.content_margin_top = 1.0
	normal.content_margin_right = 2.0
	normal.content_margin_bottom = 1.0

	var hover := normal.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.08, 1.06, 1.02, 1.0)
	var pressed := normal.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.88, 0.85, 0.80, 1.0)
	var disabled := normal.duplicate() as StyleBoxTexture
	disabled.modulate_color = Color(0.82, 0.78, 0.72, 0.72)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	b.add_theme_stylebox_override("disabled", disabled)
	return b


static func make_seal_badge(text: String, size_px: Vector2 = Vector2(46.0, 46.0)) -> PanelContainer:
	var p := PanelContainer.new()
	p.custom_minimum_size = size_px
	var st := StyleBoxTexture.new()
	st.texture = TEX_SEAL
	st.texture_margin_left = 8.0
	st.texture_margin_top = 8.0
	st.texture_margin_right = 8.0
	st.texture_margin_bottom = 8.0
	st.content_margin_left = 2.0
	st.content_margin_right = 2.0
	st.content_margin_top = 2.0
	st.content_margin_bottom = 2.0
	p.add_theme_stylebox_override("panel", st)

	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.86, 1.0))
	lbl.add_theme_font_size_override("font_size", 14)
	p.add_child(lbl)
	return p
