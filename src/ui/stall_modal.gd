class_name StallModal
extends PanelContainer
## Two-column spatial blanket stall management modal (backpack on left, blanket grid & pricing on right).

signal close_requested()

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackGridView := preload("res://src/ui/backpack_grid_view.gd")
const StallGridCanvas := preload("res://src/ui/stall_grid_canvas.gd")

var _backpack_view: BackpackGridView = null
var _grid_canvas: StallGridCanvas = null
var _price_card: PanelContainer = null
var _sel_label: Label = null
var _price_label: Label = null
var _minus_btn: Button = null
var _plus_btn: Button = null
var _rotate_btn: Button = null
var _return_btn: Button = null
var _hint_label: Label = null

var _selected_item_id: String = ""
var _selected_uid: int = -1


func _ready() -> void:
	visible = false
	add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(false))

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var title := Label.new()
	title.text = "摆摊上架"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	title.add_theme_font_size_override("font_size", 17)
	header.add_child(title)

	var close_b := RetroTownTheme.make_button("关闭 [R]", "wood")
	close_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		close_requested.emit()
	)
	header.add_child(close_b)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)

	var l_head := Label.new()
	l_head.text = "随身竹筐"
	l_head.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	l_head.add_theme_font_size_override("font_size", 12)
	left_col.add_child(l_head)

	_backpack_view = BackpackGridView.new()
	_backpack_view.tile_size = Vector2(52.0, 50.0)
	_backpack_view.inventory_updated.connect(refresh)
	_backpack_view.slot_clicked.connect(_on_backpack_slot_clicked)
	left_col.add_child(_backpack_view)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	split.add_child(right_col)

	var r_head := Label.new()
	r_head.text = "粗布地摊"
	r_head.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	r_head.add_theme_font_size_override("font_size", 12)
	right_col.add_child(r_head)

	var board_frame := PanelContainer.new()
	board_frame.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var bf_st := RetroTownTheme.make_subcard_style(Color(0.26, 0.18, 0.13, 0.98), RetroTownTheme.INK_DARK)
	bf_st.content_margin_left = 6
	bf_st.content_margin_right = 6
	bf_st.content_margin_top = 6
	bf_st.content_margin_bottom = 6
	board_frame.add_theme_stylebox_override("panel", bf_st)
	right_col.add_child(board_frame)

	_grid_canvas = StallGridCanvas.new()
	_grid_canvas.item_selected.connect(func(item_id: String, uid: int) -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_on_grid_item_selected(item_id, uid)
	)
	_grid_canvas.placement_returned.connect(func(_uid: int) -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		refresh()
	)
	_grid_canvas.grid_changed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		refresh()
	)
	board_frame.add_child(_grid_canvas)

	_price_card = PanelContainer.new()
	_price_card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_price_card.custom_minimum_size = Vector2(float(6 * StallGridCanvas.CELL_PX + StallGridCanvas.PAD_X * 2 + 12), 0.0)
	_price_card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())
	right_col.add_child(_price_card)

	var pbar := HBoxContainer.new()
	pbar.add_theme_constant_override("separation", 6)
	_price_card.add_child(pbar)

	_sel_label = Label.new()
	_sel_label.text = "点选毯上货物调价"
	_sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sel_label.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_sel_label.add_theme_font_size_override("font_size", 12)
	pbar.add_child(_sel_label)

	_price_label = Label.new()
	_price_label.text = ""
	_price_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_price_label.add_theme_font_size_override("font_size", 13)
	pbar.add_child(_price_label)

	_minus_btn = RetroTownTheme.make_button("-1", "wood")
	_minus_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_adjust_selected_price(-1)
	)
	pbar.add_child(_minus_btn)

	_plus_btn = RetroTownTheme.make_button("+1", "wood")
	_plus_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_adjust_selected_price(1)
	)
	pbar.add_child(_plus_btn)

	_rotate_btn = RetroTownTheme.make_button("旋转 [Space]", "wood")
	_rotate_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		rotate_selection()
	)
	pbar.add_child(_rotate_btn)

	_return_btn = RetroTownTheme.make_button("退回", "wood")
	_return_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		if _selected_uid > 0 and GameSession.return_stall_placement_to_inventory(_selected_uid):
			_selected_uid = -1
			refresh()
	)
	pbar.add_child(_return_btn)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	var hint := Label.new()
	hint.text = "未放货关闭将自动收起摊布 · 点击或拖左筐鲜果上毯即可开摊"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	hint.add_theme_font_size_override("font_size", 12)
	footer.add_child(hint)
	_hint_label = hint

	var done_btn := RetroTownTheme.make_button("完成", "green")
	done_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		close_requested.emit()
	)
	footer.add_child(done_btn)


func clear_selection() -> void:
	_selected_uid = -1
	_selected_item_id = ""
	if _grid_canvas:
		_grid_canvas.selected_uid = -1
		_grid_canvas.selected_item_id = ""


func rotate_selection() -> void:
	if _grid_canvas:
		_grid_canvas.toggle_rotation()
		_update_rotate_btn_label()


func refresh() -> void:
	if _backpack_view:
		_backpack_view.refresh()
	if _grid_canvas:
		_grid_canvas.sync_grid_size()
	if _price_card:
		_price_card.custom_minimum_size.x = float(GameSession.stall.grid_cols * StallGridCanvas.CELL_PX + StallGridCanvas.PAD_X * 2 + 12)
	_update_selection_bar()
	_center_in_viewport()


func _center_in_viewport() -> void:
	reset_size()
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp_size = get_viewport().get_visible_rect().size
	position = Vector2(
		maxf(12.0, (vp_size.x - size.x) * 0.5),
		maxf(12.0, (vp_size.y - size.y) * 0.5)
	)


func _on_grid_item_selected(item_id: String, uid: int) -> void:
	_selected_item_id = item_id
	_selected_uid = uid
	_update_selection_bar()


func _on_backpack_slot_clicked(slot_idx: int) -> void:
	AudioManager.play_sfx("ui_click", -6.0)
	var rotated := _grid_canvas.drag_rotated if _grid_canvas != null else false
	var res := GameSession.auto_place_inventory_item_on_stall(slot_idx, rotated)
	if not bool(res.get("ok", false)):
		var reason := str(res.get("reason", ""))
		if not reason.is_empty():
			EventBus.toast_requested.emit(reason, Color.WHITE)
		return
	var placed: Dictionary = res.get("placement", {})
	_selected_uid = int(placed.get("uid", -1))
	_selected_item_id = str(placed.get("item_id", ""))
	if _grid_canvas != null:
		_grid_canvas.selected_uid = _selected_uid
		_grid_canvas.selected_item_id = _selected_item_id
	refresh()


func _adjust_selected_price(delta_p: int) -> void:
	if _selected_item_id.is_empty():
		return
	var cur := GameSession.stall.get_item_price(_selected_item_id)
	if cur <= 0:
		return
	GameSession.stall.set_item_price(_selected_item_id, maxi(1, cur + delta_p))
	EventBus.stall_changed.emit()


func _update_rotate_btn_label() -> void:
	if _rotate_btn and _grid_canvas:
		_rotate_btn.text = "旋转%s" % ("(已转)" if _grid_canvas.drag_rotated else "")


func _update_selection_bar() -> void:
	if _sel_label == null:
		return
	_update_rotate_btn_label()
	if _selected_item_id.is_empty() or GameSession.stall.get_item_price(_selected_item_id) <= 0:
		if not GameSession.stall.placements.is_empty():
			var first: Dictionary = GameSession.stall.placements[0]
			_selected_uid = int(first.get("uid", -1))
			_selected_item_id = str(first.get("item_id", ""))
			if _grid_canvas:
				_grid_canvas.selected_uid = _selected_uid
				_grid_canvas.selected_item_id = _selected_item_id
		else:
			_selected_uid = -1
			_selected_item_id = ""
			if _grid_canvas:
				_grid_canvas.selected_uid = -1
				_grid_canvas.selected_item_id = ""
				_grid_canvas.queue_redraw()
			_sel_label.text = "拖左侧货物上毯"
			_price_label.text = ""
			_minus_btn.disabled = true
			_plus_btn.disabled = true
			_return_btn.disabled = true
			if _hint_label:
				_hint_label.text = "未放货关闭将自动收起摊布 · 点击或拖左筐鲜果上毯即可开摊"
			return

	if _hint_label:
		_hint_label.text = "短按 [R] 管摊 · 长按 [R] 收摊"
	var info := DataRegistry.get_item(_selected_item_id)
	var price := GameSession.stall.get_item_price(_selected_item_id)
	var base_sell := int(info.get("base_sell_price", 10))
	_sel_label.text = "%s(参¥%d)" % [str(info.get("name", _selected_item_id)), base_sell]
	_price_label.text = "¥%d" % price
	_minus_btn.disabled = false
	_plus_btn.disabled = false
	_return_btn.disabled = (_selected_uid <= 0)
