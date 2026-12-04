class_name BackpackModal
extends DraggablePanel
## Movable 6-column woven-bamboo backpack modal displaying inventory items and counts.

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackGridView := preload("res://src/ui/backpack_grid_view.gd")

var _backpack_view: BackpackGridView = null


func _ready() -> void:
	visible = false
	drag_handle_height = 44.0
	size = Vector2(368.0, 280.0)
	position = Vector2(876.0, 128.0)
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))

	var root := VBoxContainer.new()
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_theme_constant_override("separation", 6)
	add_child(root)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.alignment = BoxContainer.ALIGNMENT_CENTER
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var title := Label.new()
	title.text = "随身竹筐"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	title.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	title.add_theme_font_size_override("font_size", 15)
	header.add_child(title)

	var close_x := RetroTownTheme.make_icon_button("×", "wood", Vector2(26.0, 26.0))
	close_x.name = "CloseButton"
	close_x.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		close_requested.emit()
	)
	header.add_child(close_x)

	var divider := VBoxContainer.new()
	divider.name = "HeaderDivider"
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.add_theme_constant_override("separation", 1)
	var rule_ink := ColorRect.new()
	rule_ink.mouse_filter = Control.MOUSE_FILTER_IGNORE
	rule_ink.custom_minimum_size = Vector2(0.0, 1.0)
	rule_ink.color = Color(0.38, 0.25, 0.16, 0.30)
	divider.add_child(rule_ink)
	root.add_child(divider)

	_backpack_view = BackpackGridView.new()
	_backpack_view.tile_size = Vector2(52.0, 50.0)
	_backpack_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_backpack_view.slot_clicked.connect(_on_backpack_slot_clicked)
	root.add_child(_backpack_view)

	resized.connect(queue_redraw)
	queue_redraw()


func _draw() -> void:
	pass


func refresh() -> void:
	if _backpack_view == null:
		return
	_backpack_view.refresh()
	reset_size()
	set_clamped_position(position)
	queue_redraw()


func _on_backpack_slot_clicked(slot_idx: int) -> void:
	var slot := GameSession.inventory.get_slot(slot_idx)
	var item_id := str(slot.get("item_id", ""))
	if item_id.is_empty():
		return
	var info := DataRegistry.get_item(item_id)
	var is_consumable := str(info.get("category", "")) == "consumable"
	var can_eat_here := float(info.get("restore_stamina", 0.0)) > 0.0 and (
		is_consumable or GameSession.stamina.current < GameSession.stamina.max_stamina - 0.5
	)
	if can_eat_here:
		var res := GameSession.eat_consumable_slot(slot_idx)
		if bool(res.get("ok", false)):
			AudioManager.play_sfx("eat", -4.0)
			EventBus.toast_requested.emit(
				"吃了一份%s，恢复体力 +%d！" % [str(res.get("name", item_id)), int(round(float(res.get("restored", 0.0))))],
				Color(0.76, 0.96, 0.72, 1.0)
			)
			refresh()
		else:
			AudioManager.play_sfx("ui_click", -6.0)
	else:
		AudioManager.play_sfx("ui_click", -6.0)
