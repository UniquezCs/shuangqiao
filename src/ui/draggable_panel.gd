class_name DraggablePanel
extends PanelContainer
## Movable retro panel dragged by its top header area and clamped inside the 1280x720 viewport.

@export var drag_handle_height: float = 54.0

var _dragging: bool = false
var _drag_offset: Vector2 = Vector2.ZERO


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT:
			if mb.pressed and mb.position.y <= drag_handle_height:
				_dragging = true
				_drag_offset = get_global_mouse_position() - global_position
				accept_event()
			elif not mb.pressed and _dragging:
				_dragging = false
				accept_event()
	elif event is InputEventMouseMotion and _dragging:
		set_clamped_position(get_global_mouse_position() - _drag_offset)
		accept_event()


func set_clamped_position(target_pos: Vector2) -> void:
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp_size = get_viewport_rect().size
	var max_x := maxf(12.0, vp_size.x - size.x - 12.0)
	var max_y := maxf(12.0, vp_size.y - size.y - 12.0)
	position = Vector2(clampf(target_pos.x, 12.0, max_x), clampf(target_pos.y, 12.0, max_y))
