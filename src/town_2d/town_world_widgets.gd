class_name TownWorldWidgets
extends RefCounted
## Reusable world-space visual feedback widgets (shout rings, hold-R packup progress, blanket placement ghost).


class ShoutWaveRing:
	extends Node2D
	var current_radius: float = 24.0
	var max_radius: float = 460.0
	var ring_alpha: float = 0.85

	func _process(delta: float) -> void:
		current_radius += 620.0 * delta
		ring_alpha = clampf(1.0 - (current_radius / maxf(1.0, max_radius)), 0.0, 1.0) * 0.85
		queue_redraw()
		if current_radius >= max_radius:
			queue_free()

	func _draw() -> void:
		draw_arc(Vector2.ZERO, current_radius, 0.0, TAU, 64, Color(0.98, 0.84, 0.34, ring_alpha), 3.5, true)
		if current_radius > 48.0:
			draw_arc(Vector2.ZERO, current_radius - 36.0, 0.0, TAU, 56, Color(0.95, 0.56, 0.24, ring_alpha * 0.55), 2.0, true)


class HoldPackupRing:
	extends Control
	var ratio: float = 0.0

	func _init() -> void:
		custom_minimum_size = Vector2(54.0, 54.0)
		size = Vector2(54.0, 54.0)
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		z_index = 45

	func _draw() -> void:
		var center := size * 0.5
		var r := 20.0
		draw_circle(center, r + 4.0, Color(0.16, 0.11, 0.08, 0.88))
		draw_arc(center, r, 0.0, TAU, 36, Color(0.95, 0.90, 0.82, 0.24), 4.0, true)
		var sweep := TAU * clampf(ratio, 0.0, 1.0)
		if sweep > 0.02:
			draw_arc(center, r, -PI * 0.5, -PI * 0.5 + sweep, 36, Color(0.86, 0.28, 0.20, 1.0), 4.2, true)


class BlanketPlacementPreview:
	extends Node2D
	const BLANKET_TEX := preload("res://assets/sprites_2d/town/prop_stall_blanket.png")
	var is_valid: bool = false
	var status_text: String = "请摆在灰色石板空地上"
	var _spr: Sprite2D = null
	var _pill: PanelContainer = null
	var _pill_style: StyleBoxFlat = null
	var _lbl: Label = null

	func _init() -> void:
		z_index = 22
		visible = false

	func _ready() -> void:
		_spr = Sprite2D.new()
		_spr.texture = BLANKET_TEX
		_spr.scale = Vector2(1.0, 1.0)
		add_child(_spr)

		_pill = PanelContainer.new()
		_pill.z_index = 26
		_pill_style = StyleBoxFlat.new()
		_pill_style.bg_color = Color(0.16, 0.12, 0.10, 0.90)
		_pill_style.border_width_left = 2
		_pill_style.border_width_top = 2
		_pill_style.border_width_right = 2
		_pill_style.border_width_bottom = 2
		_pill_style.border_color = Color(0.90, 0.30, 0.25, 1.0)
		_pill_style.corner_radius_top_left = 6
		_pill_style.corner_radius_top_right = 6
		_pill_style.corner_radius_bottom_left = 6
		_pill_style.corner_radius_bottom_right = 6
		_pill_style.content_margin_left = 8
		_pill_style.content_margin_right = 8
		_pill_style.content_margin_top = 3
		_pill_style.content_margin_bottom = 3
		_pill.add_theme_stylebox_override("panel", _pill_style)

		_lbl = Label.new()
		_lbl.add_theme_font_size_override("font_size", 12)
		_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.90, 1.0))
		_pill.add_child(_lbl)
		add_child(_pill)

	func set_status(p_valid: bool, p_text: String) -> void:
		is_valid = p_valid
		status_text = p_text
		if _spr:
			_spr.modulate = Color(0.46, 0.96, 0.56, 0.78) if is_valid else Color(0.96, 0.34, 0.28, 0.76)
		if _pill_style:
			_pill_style.border_color = Color(0.24, 0.78, 0.40, 1.0) if is_valid else Color(0.92, 0.28, 0.22, 1.0)
		if _lbl:
			_lbl.text = status_text
			_lbl.add_theme_color_override("font_color", Color(0.76, 1.0, 0.80, 1.0) if is_valid else Color(1.0, 0.82, 0.78, 1.0))
		if _pill:
			_pill.reset_size()
			_pill.position = Vector2(-_pill.size.x * 0.5, -72.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(-82.0, -38.0), Vector2(164.0, 76.0))
		var fill := Color(0.20, 0.76, 0.38, 0.22) if is_valid else Color(0.88, 0.22, 0.18, 0.24)
		var stroke := Color(0.22, 0.88, 0.42, 0.95) if is_valid else Color(0.95, 0.28, 0.24, 0.95)
		draw_rect(r, fill, true)
		draw_rect(r, stroke, false, 2.5)
