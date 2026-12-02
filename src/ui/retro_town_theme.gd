class_name RetroTownTheme
extends RefCounted
## 1990s retro small-town ledger & woven-bamboo UI theme helpers backed by 9-slice textures.

const TEX_PANEL := preload("res://assets/sprites_2d/ui/panel_retro_wood.png")
const TEX_HUD := preload("res://assets/sprites_2d/ui/hud_wooden_ledger.png")
const TEX_SLOT_NORMAL := preload("res://assets/sprites_2d/ui/slot_bamboo_normal.png")
const TEX_SLOT_HOVER := preload("res://assets/sprites_2d/ui/slot_bamboo_hover.png")
const TEX_BTN_WOOD := preload("res://assets/sprites_2d/ui/btn_wood_normal.png")
const TEX_BTN_RED := preload("res://assets/sprites_2d/ui/btn_wood_red.png")
const TEX_BTN_GREEN := preload("res://assets/sprites_2d/ui/btn_wood_green.png")
const TEX_SEAL := preload("res://assets/sprites_2d/ui/seal_badge.png")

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


static func make_clean_panel_style(compact: bool = false) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.955, 0.925, 0.858, 0.97)
	st.border_width_left = 4 if compact else 5
	st.border_width_top = 4 if compact else 5
	st.border_width_right = 4 if compact else 5
	st.border_width_bottom = 5 if compact else 6
	st.border_color = Color(0.36, 0.23, 0.14, 1.0)
	st.corner_radius_top_left = 7
	st.corner_radius_top_right = 7
	st.corner_radius_bottom_left = 7
	st.corner_radius_bottom_right = 7
	st.shadow_color = Color(0.14, 0.09, 0.06, 0.22)
	st.shadow_size = 5
	st.shadow_offset = Vector2(2, 3)
	st.content_margin_left = 14.0 if compact else 20.0
	st.content_margin_top = 12.0 if compact else 16.0
	st.content_margin_right = 14.0 if compact else 20.0
	st.content_margin_bottom = 12.0 if compact else 16.0
	return st


static func make_hud_style() -> StyleBoxTexture:
	var st := StyleBoxTexture.new()
	st.texture = TEX_HUD
	st.texture_margin_left = 18.0
	st.texture_margin_top = 18.0
	st.texture_margin_right = 18.0
	st.texture_margin_bottom = 18.0
	st.content_margin_left = 14.0
	st.content_margin_top = 12.0
	st.content_margin_right = 16.0
	st.content_margin_bottom = 12.0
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


static func make_bamboo_slot_style(hover: bool = false) -> StyleBoxFlat:
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.965, 0.920, 0.815, 0.95) if hover else Color(0.905, 0.855, 0.760, 0.82)
	st.border_width_left = 1
	st.border_width_top = 1
	st.border_width_right = 1
	st.border_width_bottom = 1
	st.border_color = Color(0.72, 0.28, 0.20, 0.65) if hover else Color(0.56, 0.45, 0.34, 0.34)
	st.corner_radius_top_left = 5
	st.corner_radius_top_right = 5
	st.corner_radius_bottom_left = 5
	st.corner_radius_bottom_right = 5
	st.content_margin_left = 4.0
	st.content_margin_top = 4.0
	st.content_margin_right = 4.0
	st.content_margin_bottom = 4.0
	return st


static func make_button(text: String, variant: String = "wood") -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.add_theme_font_size_override("font_size", 13)

	var tex: Texture2D = TEX_BTN_WOOD
	var txt_col := INK_DARK
	if variant == "red":
		tex = TEX_BTN_RED
		txt_col = Color(0.99, 0.96, 0.90, 1.0)
	elif variant == "green":
		tex = TEX_BTN_GREEN
		txt_col = Color(0.98, 0.97, 0.93, 1.0)

	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)

	var normal := StyleBoxTexture.new()
	normal.texture = tex
	normal.texture_margin_left = 12.0
	normal.texture_margin_top = 10.0
	normal.texture_margin_right = 12.0
	normal.texture_margin_bottom = 10.0
	normal.content_margin_left = 12.0
	normal.content_margin_right = 12.0
	normal.content_margin_top = 6.0
	normal.content_margin_bottom = 6.0

	var hover := normal.duplicate() as StyleBoxTexture
	hover.modulate_color = Color(1.08, 1.06, 1.02, 1.0)
	var pressed := normal.duplicate() as StyleBoxTexture
	pressed.modulate_color = Color(0.88, 0.85, 0.80, 1.0)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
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
