class_name GameUIController
extends CanvasLayer
## Persistent HUD, portrait dialogue card, toast notifications, and Phase 1 modals/overlays driven by EventBus.

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const BackpackModal := preload("res://src/ui/backpack_modal.gd")
const StallModal := preload("res://src/ui/stall_modal.gd")
const ShopModal := preload("res://src/ui/shop_modal.gd")
const WorldMapModal := preload("res://src/ui/world_map_modal.gd")
const BrickQteModal := preload("res://src/ui/brick_qte_modal.gd")
const FishingMinigameModal := preload("res://src/ui/fishing_minigame_modal.gd")

@onready var ledger_hud: PanelContainer = $LedgerHUD
@onready var hud_vbox: VBoxContainer = $LedgerHUD/VBox
@onready var hud_time_row: HBoxContainer = $LedgerHUD/VBox/TimeRow
@onready var hud_stamp_badge: Label = $LedgerHUD/VBox/TimeRow/StampBadge
@onready var hud_time_label: Label = $LedgerHUD/VBox/TimeRow/TimeLabel
@onready var hud_place_label: Label = $LedgerHUD/VBox/MoneyRow/PlaceLabel
@onready var hud_cash_label: Label = $LedgerHUD/VBox/MoneyRow/CashLabel
@onready var hud_revenue_label: Label = $LedgerHUD/VBox/MoneyRow/RevenueLabel
@onready var hud_stall_label: Label = $LedgerHUD/VBox/MoneyRow/StallStatusLabel
@onready var prompt_pill: PanelContainer = $InteractPrompt
@onready var prompt_label: Label = $InteractPrompt/PromptLabel
@onready var dialogue_panel: PanelContainer = $DialogueCard
@onready var dialogue_tag: Label = $DialogueCard/Margin/VBox/Header/TagLabel
@onready var dialogue_body: Label = $DialogueCard/Margin/VBox/BodyLabel

var _stamina_bar: ProgressBar = null
var _stamina_fill: StyleBoxFlat = null
var _dialogue_portrait: TextureRect = null

var _toast_pill: PanelContainer = null
var _toast_label: Label = null
var _toast_timer: float = 0.0

var _backpack_modal: BackpackModal = null
var _stall_modal: StallModal = null
var _shop_modal: ShopModal = null
var _world_map_modal: WorldMapModal = null
var _brick_qte_modal: BrickQteModal = null
var _fishing_modal: FishingMinigameModal = null

var _intro_overlay: ColorRect = null
var _intro_title: Label = null
var _intro_body: Label = null
var _intro_btn: Button = null
var _intro_slides: Array = []
var _intro_index: int = 0
var _intro_open: bool = false

var _summary_modal: PanelContainer = null
var _summary_title: Label = null
var _summary_body: Label = null
var _summary_btn: Button = null

var _haggle_modal: PanelContainer = null
var _haggle_portrait: TextureRect = null
var _haggle_title: Label = null
var _haggle_desc: Label = null
var _haggle_btn_hold: Button = null
var _haggle_btn_meet: Button = null
var _haggle_btn_bonus: Button = null

var _seed_modal: PanelContainer = null
var _seed_list_box: VBoxContainer = null
var _pending_seed_cell: Vector2i = Vector2i.ZERO

var _ledger_modal: PanelContainer = null
var _ledger_body: Label = null

var _active_panel: String = ""
var _dialogue_open: bool = false
var _last_district: String = "双桥老街"
var _last_shout_sec: float = 0.0

var _hotbar_hud: PanelContainer = null
var _hotbar_slots: Array[Dictionary] = []


func _ready() -> void:
	_style_hud_and_dialogue()
	_build_toast_pill()
	_build_hotbar_hud()
	_build_modals()
	_build_phase1_overlays()
	_connect_signals()

	dialogue_panel.visible = false
	prompt_pill.visible = false
	_refresh_hud()
	_refresh_hotbar()
	_sync_hotbar_visibility()
	_on_stamina_changed(GameSession.stamina.current, GameSession.stamina.max_stamina)


func get_active_panel() -> String:
	return _active_panel


func is_dialogue_open() -> bool:
	return _dialogue_open


func is_intro_open() -> bool:
	return _intro_open


func get_shop_modal() -> ShopModal:
	return _shop_modal


func get_summary_modal() -> PanelContainer:
	return _summary_modal


func get_haggle_modal() -> PanelContainer:
	return _haggle_modal


func get_world_map_modal() -> WorldMapModal:
	return _world_map_modal


func get_brick_qte_modal() -> BrickQteModal:
	return _brick_qte_modal


func get_fishing_modal() -> FishingMinigameModal:
	return _fishing_modal


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_pill:
			_toast_pill.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _intro_open:
		if event.is_action_pressed("interact") or event.is_action_pressed("cancel") or (
			event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_SPACE
		):
			_advance_intro_slide()
			get_viewport().set_input_as_handled()
		return

	if _active_panel == "haggle":
		if event.is_action_pressed("cancel"):
			_submit_haggle_choice("cancel")
			get_viewport().set_input_as_handled()
			return
		if event is InputEventKey:
			var hk := event as InputEventKey
			if hk.pressed and not hk.echo:
				if hk.keycode == KEY_1 or hk.keycode == KEY_KP_1:
					_submit_haggle_choice("hold")
					get_viewport().set_input_as_handled()
					return
				elif hk.keycode == KEY_2 or hk.keycode == KEY_KP_2 or event.is_action_pressed("interact"):
					_submit_haggle_choice("meet")
					get_viewport().set_input_as_handled()
					return
				elif hk.keycode == KEY_3 or hk.keycode == KEY_KP_3:
					_submit_haggle_choice("bonus")
					get_viewport().set_input_as_handled()
					return
		return

	if event.is_action_pressed("cancel"):
		if _dialogue_open:
			_close_dialogue()
			get_viewport().set_input_as_handled()
			return
		if not _active_panel.is_empty():
			_close_modal_panel()
			get_viewport().set_input_as_handled()
			return

	if _active_panel == "stall" and event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_SPACE:
			if _stall_modal:
				_stall_modal.rotate_selection()
				get_viewport().set_input_as_handled()
				return

	if event.is_action_pressed("toggle_backpack") and not event.is_echo():
		AudioManager.play_sfx("ui_click", -6.0)
		if _dialogue_open:
			_close_dialogue()
		if _active_panel == "backpack":
			_close_modal_panel()
		else:
			_open_modal_panel("backpack")
		get_viewport().set_input_as_handled()
		return

	if (event.is_action_pressed("toggle_map") or (event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_M)) and not event.is_echo():
		AudioManager.play_sfx("ui_click", -6.0)
		if _dialogue_open:
			_close_dialogue()
		if _active_panel == "world_map":
			_close_modal_panel()
		else:
			_open_modal_panel("world_map")
		get_viewport().set_input_as_handled()
		return

	if _active_panel == "brick_qte" or _active_panel == "fishing":
		if event.is_action_pressed("cancel"):
			_close_modal_panel()
			get_viewport().set_input_as_handled()
			return
		var press_space_or_e := event.is_action_pressed("interact") or (
			event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo and (event as InputEventKey).keycode == KEY_SPACE
		)
		if press_space_or_e:
			if _active_panel == "brick_qte" and _brick_qte_modal:
				var qstate := _brick_qte_modal.get_qte_state()
				if bool(qstate.get("active", false)):
					_brick_qte_modal.press_beat()
				else:
					_close_modal_panel()
			elif _active_panel == "fishing" and _fishing_modal:
				var fstate := _fishing_modal.get_fish_state()
				if not bool(fstate.get("active", false)):
					_close_modal_panel()
			get_viewport().set_input_as_handled()
		return

	if _dialogue_open or not _active_panel.is_empty():
		if event is InputEventMouseButton:
			var blocked_mb := event as InputEventMouseButton
			if blocked_mb.pressed and blocked_mb.button_index == MOUSE_BUTTON_RIGHT:
				get_viewport().set_input_as_handled()
				return
		var confirm_close := event.is_action_pressed("interact") or (
			_dialogue_open and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).keycode == KEY_SPACE
		)
		if confirm_close:
			if _dialogue_open:
				_close_dialogue()
			else:
				_close_modal_panel()
			get_viewport().set_input_as_handled()
		return

	# Gameplay Hotbar (1..9 & wheel) + Right-Click item usage
	for i in range(9):
		if event.is_action_pressed("hotbar_%d" % (i + 1)) and not event.is_echo():
			_select_hotbar_slot(i)
			get_viewport().set_input_as_handled()
			return

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed:
			if mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_handle_hotbar_wheel(mb.button_index)
				get_viewport().set_input_as_handled()
				return
			if mb.button_index == MOUSE_BUTTON_RIGHT:
				if _handle_gameplay_right_click(mb.position):
					get_viewport().set_input_as_handled()
				return


func _style_hud_and_dialogue() -> void:
	if ledger_hud:
		ledger_hud.add_theme_stylebox_override("panel", RetroTownTheme.make_hud_style())
		if hud_vbox:
			hud_vbox.add_theme_constant_override("separation", 4)
			_stamina_bar = ProgressBar.new()
			_stamina_bar.name = "StaminaBar"
			_stamina_bar.custom_minimum_size = Vector2(210.0, 6.0)
			_stamina_bar.max_value = 100.0
			_stamina_bar.value = 100.0
			_stamina_bar.show_percentage = false
			var bg_st := StyleBoxFlat.new()
			bg_st.bg_color = Color(0.24, 0.18, 0.13, 0.25)
			bg_st.corner_radius_top_left = 3
			bg_st.corner_radius_top_right = 3
			bg_st.corner_radius_bottom_left = 3
			bg_st.corner_radius_bottom_right = 3
			_stamina_fill = StyleBoxFlat.new()
			_stamina_fill.bg_color = Color(0.29, 0.62, 0.36, 0.92)
			_stamina_fill.corner_radius_top_left = 3
			_stamina_fill.corner_radius_top_right = 3
			_stamina_fill.corner_radius_bottom_left = 3
			_stamina_fill.corner_radius_bottom_right = 3
			_stamina_bar.add_theme_stylebox_override("background", bg_st)
			_stamina_bar.add_theme_stylebox_override("fill", _stamina_fill)
			hud_vbox.add_child(_stamina_bar)

	if hud_stamp_badge:
		hud_stamp_badge.visible = false
	if hud_time_label:
		hud_time_label.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	if hud_place_label:
		hud_place_label.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	if hud_stall_label:
		hud_stall_label.visible = false

	if dialogue_panel:
		dialogue_panel.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
		dialogue_tag.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
		dialogue_body.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
		var hdr := get_node_or_null("DialogueCard/Margin/VBox/Header") as HBoxContainer
		if hdr:
			hdr.add_theme_constant_override("separation", 10)
			_dialogue_portrait = TextureRect.new()
			_dialogue_portrait.name = "Portrait"
			_dialogue_portrait.custom_minimum_size = Vector2(64.0, 64.0)
			_dialogue_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			_dialogue_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			_dialogue_portrait.visible = false
			hdr.add_child(_dialogue_portrait)
			hdr.move_child(_dialogue_portrait, 0)


func _build_toast_pill() -> void:
	_toast_pill = PanelContainer.new()
	_toast_pill.visible = false
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.196, 0.145, 0.114, 0.92)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.92, 0.80, 0.56, 0.85)
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	_toast_pill.add_theme_stylebox_override("panel", sb)

	_toast_label = Label.new()
	_toast_label.add_theme_color_override("font_color", Color(0.99, 0.94, 0.84, 1.0))
	_toast_label.add_theme_font_size_override("font_size", 14)
	_toast_pill.add_child(_toast_label)
	add_child(_toast_pill)


func _build_hotbar_hud() -> void:
	_hotbar_hud = PanelContainer.new()
	_hotbar_hud.name = "HotbarHUD"
	_hotbar_hud.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_hotbar_hud.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_hotbar_hud.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_hotbar_hud.offset_left = -242.0
	_hotbar_hud.offset_right = 242.0
	_hotbar_hud.offset_top = -72.0
	_hotbar_hud.offset_bottom = -10.0
	_hotbar_hud.mouse_filter = Control.MOUSE_FILTER_STOP
	_hotbar_hud.add_theme_stylebox_override("panel", RetroTownTheme.make_hotbar_panel_style())
	_hotbar_hud.gui_input.connect(_on_hotbar_ctrl_gui_input.bind(_hotbar_hud))
	add_child(_hotbar_hud)

	var row := HBoxContainer.new()
	row.name = "SlotsRow"
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 4)
	row.mouse_filter = Control.MOUSE_FILTER_PASS
	_hotbar_hud.add_child(row)

	_hotbar_slots.clear()
	for i in range(9):
		var slot_btn := Button.new()
		slot_btn.name = "HotbarSlot%d" % i
		slot_btn.custom_minimum_size = Vector2(48.0, 48.0)
		slot_btn.focus_mode = Control.FOCUS_NONE
		slot_btn.mouse_filter = Control.MOUSE_FILTER_STOP
		slot_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		slot_btn.pressed.connect(_on_hotbar_slot_clicked.bind(i))
		slot_btn.gui_input.connect(_on_hotbar_ctrl_gui_input.bind(slot_btn))
		row.add_child(slot_btn)

		var icon := TextureRect.new()
		icon.name = "ItemIcon"
		icon.position = Vector2(8.0, 8.0)
		icon.size = Vector2(32.0, 32.0)
		icon.custom_minimum_size = Vector2(32.0, 32.0)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.mouse_filter = Control.MOUSE_FILTER_IGNORE
		slot_btn.add_child(icon)

		var key_lbl := Label.new()
		key_lbl.name = "KeyHintLabel"
		key_lbl.text = "[%d]" % (i + 1)
		key_lbl.position = Vector2(3.0, 1.0)
		key_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		key_lbl.add_theme_font_size_override("font_size", 9)
		key_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
		slot_btn.add_child(key_lbl)

		var qty_badge := PanelContainer.new()
		qty_badge.name = "QtyBadge"
		qty_badge.visible = false
		qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		qty_badge.offset_left = -22.0
		qty_badge.offset_top = -17.0
		qty_badge.offset_right = -2.0
		qty_badge.offset_bottom = -2.0
		qty_badge.add_theme_stylebox_override("panel", RetroTownTheme.make_qty_badge_style())
		slot_btn.add_child(qty_badge)

		var qty_lbl := Label.new()
		qty_lbl.name = "QtyLabel"
		qty_lbl.text = ""
		qty_lbl.visible = false
		qty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		qty_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		qty_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		qty_lbl.add_theme_font_size_override("font_size", 10)
		qty_lbl.add_theme_color_override("font_color", Color(0.99, 0.96, 0.88, 1.0))
		qty_badge.add_child(qty_lbl)

		_hotbar_slots.append({
			"button": slot_btn,
			"icon": icon,
			"key_lbl": key_lbl,
			"qty_badge": qty_badge,
			"qty_lbl": qty_lbl,
		})


func _on_hotbar_ctrl_gui_input(event: InputEvent, owner_ctrl: Control) -> void:
	if _intro_open or _dialogue_open or not _active_panel.is_empty():
		return
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.pressed and (mb.button_index == MOUSE_BUTTON_WHEEL_UP or mb.button_index == MOUSE_BUTTON_WHEEL_DOWN):
			_handle_hotbar_wheel(mb.button_index)
			if owner_ctrl != null:
				owner_ctrl.accept_event()
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _handle_hotbar_wheel(button_index: int) -> void:
	var delta := -1 if button_index == MOUSE_BUTTON_WHEEL_UP else 1
	var next_idx := (GameSession.inventory.active_hotbar_index + delta + 9) % 9
	_select_hotbar_slot(next_idx)


func _on_hotbar_slot_clicked(idx: int) -> void:
	if _intro_open or _dialogue_open or not _active_panel.is_empty():
		return
	_select_hotbar_slot(idx, true)


func _select_hotbar_slot(idx: int, force_click: bool = false) -> void:
	var prev_idx := GameSession.inventory.active_hotbar_index
	GameSession.inventory.set_hotbar_index(idx)
	if force_click or GameSession.inventory.active_hotbar_index != prev_idx:
		AudioManager.play_sfx("ui_click", -6.0)
	EventBus.hotbar_changed.emit(GameSession.inventory.active_hotbar_index)
	_refresh_hotbar()


func _refresh_hotbar() -> void:
	if _hotbar_slots.size() < 9:
		return
	var active_idx := GameSession.inventory.active_hotbar_index
	for i in range(9):
		var refs := _hotbar_slots[i]
		var btn := refs["button"] as Button
		var icon := refs["icon"] as TextureRect
		var key_lbl := refs["key_lbl"] as Label
		var qty_badge := refs["qty_badge"] as PanelContainer
		var qty_lbl := refs["qty_lbl"] as Label
		var slot := GameSession.inventory.get_slot(i)
		var item_id := str(slot.get("item_id", ""))
		var qty := int(slot.get("qty", 0))
		var is_sel := (i == active_idx)

		btn.add_theme_stylebox_override("normal", RetroTownTheme.make_hotbar_slot_style(is_sel, false, false))
		btn.add_theme_stylebox_override("hover", RetroTownTheme.make_hotbar_slot_style(is_sel, true, false))
		btn.add_theme_stylebox_override("pressed", RetroTownTheme.make_hotbar_slot_style(is_sel, false, true))
		if key_lbl:
			key_lbl.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED if is_sel else RetroTownTheme.INK_MUTED)

		if item_id.is_empty() or qty <= 0:
			icon.texture = null
			icon.visible = false
			qty_badge.visible = false
			qty_lbl.visible = false
			qty_lbl.text = ""
			btn.tooltip_text = ""
		else:
			var info := DataRegistry.get_item(item_id)
			var max_stack := int(info.get("max_stack", 99))
			var show_qty := (max_stack > 1 or qty > 1)
			icon.texture = DataRegistry.load_texture(str(info.get("icon", "")))
			icon.visible = (icon.texture != null)
			qty_badge.visible = show_qty
			qty_lbl.visible = show_qty
			qty_lbl.text = str(qty) if show_qty else ""
			btn.tooltip_text = "%s ×%d" % [str(info.get("name", item_id)), qty]


func _sync_hotbar_visibility() -> void:
	if _hotbar_hud != null:
		_hotbar_hud.visible = not (_intro_open or _dialogue_open or not _active_panel.is_empty())


func _get_active_map() -> Node:
	var p := get_parent()
	if p != null and p.has_method("get_active_map"):
		var m: Variant = p.call("get_active_map")
		if m is Node:
			return m as Node
	return null


func _handle_gameplay_right_click(screen_pos: Vector2) -> bool:
	var active_map := _get_active_map()
	if active_map != null:
		var placing: Variant = active_map.get("_placing_blanket")
		if placing is bool and bool(placing):
			return false
		if active_map.has_method("try_use_active_hotbar_right_click"):
			if bool(active_map.call("try_use_active_hotbar_right_click", screen_pos)):
				return true

	var eat_res := GameSession.try_eat_active_hotbar_item()
	if bool(eat_res.get("ok", false)):
		AudioManager.play_sfx("eat", -4.0)
		EventBus.toast_requested.emit(
			"吃了一份%s，恢复体力 +%d！" % [str(eat_res.get("name", "")), int(round(float(eat_res.get("restored", 0.0))))],
			Color(0.76, 0.96, 0.72, 1.0)
		)
		return true
	return false


func _build_modals() -> void:
	_backpack_modal = BackpackModal.new()
	_backpack_modal.close_requested.connect(_close_modal_panel)
	add_child(_backpack_modal)

	_stall_modal = StallModal.new()
	_stall_modal.close_requested.connect(_close_modal_panel)
	add_child(_stall_modal)

	_shop_modal = ShopModal.new()
	_shop_modal.close_requested.connect(_close_modal_panel)
	add_child(_shop_modal)

	_world_map_modal = WorldMapModal.new()
	_world_map_modal.close_requested.connect(_close_modal_panel)
	add_child(_world_map_modal)

	_brick_qte_modal = BrickQteModal.new()
	_brick_qte_modal.close_requested.connect(_close_modal_panel)
	add_child(_brick_qte_modal)

	_fishing_modal = FishingMinigameModal.new()
	_fishing_modal.close_requested.connect(_close_modal_panel)
	add_child(_fishing_modal)


func _build_phase1_overlays() -> void:
	# 1. Day 1 Intro Slides Overlay
	_intro_overlay = ColorRect.new()
	_intro_overlay.name = "IntroOverlay"
	_intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	_intro_overlay.color = Color(0.11, 0.08, 0.06, 0.82)
	_intro_overlay.visible = false
	add_child(_intro_overlay)

	var intro_card := PanelContainer.new()
	intro_card.custom_minimum_size = Vector2(680.0, 320.0)
	intro_card.set_anchors_preset(Control.PRESET_CENTER)
	intro_card.offset_left = -340.0
	intro_card.offset_top = -160.0
	intro_card.offset_right = 340.0
	intro_card.offset_bottom = 160.0
	intro_card.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	_intro_overlay.add_child(intro_card)

	var ivbox := VBoxContainer.new()
	ivbox.add_theme_constant_override("separation", 16)
	intro_card.add_child(ivbox)

	_intro_title = Label.new()
	_intro_title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_intro_title.add_theme_font_size_override("font_size", 22)
	ivbox.add_child(_intro_title)

	ivbox.add_child(HSeparator.new())

	_intro_body = Label.new()
	_intro_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_intro_body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_intro_body.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_intro_body.add_theme_font_size_override("font_size", 16)
	ivbox.add_child(_intro_body)

	var ifoot := HBoxContainer.new()
	ifoot.alignment = BoxContainer.ALIGNMENT_END
	ivbox.add_child(ifoot)
	_intro_btn = RetroTownTheme.make_button("下一页 [E / 空格]", "red")
	_intro_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_advance_intro_slide()
	)
	ifoot.add_child(_intro_btn)

	# 2. Daily Summary & Day 7 Slice Report Modal
	_summary_modal = PanelContainer.new()
	_summary_modal.name = "DailySummaryModal"
	_summary_modal.visible = false
	_summary_modal.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_summary_modal.custom_minimum_size = Vector2(580.0, 0.0)
	_summary_modal.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	add_child(_summary_modal)

	var svbox := VBoxContainer.new()
	svbox.add_theme_constant_override("separation", 12)
	_summary_modal.add_child(svbox)

	_summary_title = Label.new()
	_summary_title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_summary_title.add_theme_font_size_override("font_size", 20)
	svbox.add_child(_summary_title)
	svbox.add_child(HSeparator.new())

	_summary_body = Label.new()
	_summary_body.custom_minimum_size = Vector2(536.0, 0.0)
	_summary_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_summary_body.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_summary_body.add_theme_font_size_override("font_size", 15)
	svbox.add_child(_summary_body)

	var sfoot := HBoxContainer.new()
	sfoot.alignment = BoxContainer.ALIGNMENT_END
	svbox.add_child(sfoot)
	_summary_btn = RetroTownTheme.make_button("迎着晨光醒来 [E]", "green")
	_summary_btn.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_close_modal_panel()
		_show_morning_prompt_toast()
	)
	sfoot.add_child(_summary_btn)

	# 3. 3-Choice Regular Haggle Popup
	_haggle_modal = PanelContainer.new()
	_haggle_modal.name = "HagglePopup"
	_haggle_modal.visible = false
	_haggle_modal.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_haggle_modal.custom_minimum_size = Vector2(540.0, 0.0)
	_haggle_modal.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	add_child(_haggle_modal)

	var hvbox := VBoxContainer.new()
	hvbox.add_theme_constant_override("separation", 10)
	_haggle_modal.add_child(hvbox)

	var htop := HBoxContainer.new()
	htop.add_theme_constant_override("separation", 12)
	hvbox.add_child(htop)

	_haggle_portrait = TextureRect.new()
	_haggle_portrait.custom_minimum_size = Vector2(68.0, 68.0)
	_haggle_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_haggle_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	htop.add_child(_haggle_portrait)

	var hinfo := VBoxContainer.new()
	hinfo.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hinfo.add_theme_constant_override("separation", 4)
	htop.add_child(hinfo)

	_haggle_title = Label.new()
	_haggle_title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_haggle_title.add_theme_font_size_override("font_size", 16)
	hinfo.add_child(_haggle_title)

	_haggle_desc = Label.new()
	_haggle_desc.custom_minimum_size = Vector2(410.0, 0.0)
	_haggle_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_haggle_desc.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_haggle_desc.add_theme_font_size_override("font_size", 14)
	hinfo.add_child(_haggle_desc)

	hvbox.add_child(HSeparator.new())

	_haggle_btn_hold = RetroTownTheme.make_button("[1] 坚持原价", "wood")
	_haggle_btn_hold.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_submit_haggle_choice("hold")
	)
	hvbox.add_child(_haggle_btn_hold)

	_haggle_btn_meet = RetroTownTheme.make_button("[2] 爽快让价", "green")
	_haggle_btn_meet.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_submit_haggle_choice("meet")
	)
	hvbox.add_child(_haggle_btn_meet)

	_haggle_btn_bonus = RetroTownTheme.make_button("[3] 抹零添个小头（好感+）", "red")
	_haggle_btn_bonus.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_submit_haggle_choice("bonus")
	)
	hvbox.add_child(_haggle_btn_bonus)

	# 4. Seed Picker Popup
	_seed_modal = PanelContainer.new()
	_seed_modal.name = "SeedPickerPopup"
	_seed_modal.visible = false
	_seed_modal.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_seed_modal.custom_minimum_size = Vector2(400.0, 0.0)
	_seed_modal.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	add_child(_seed_modal)

	var pvbox := VBoxContainer.new()
	pvbox.add_theme_constant_override("separation", 8)
	_seed_modal.add_child(pvbox)

	var ptitle := Label.new()
	ptitle.text = "选择要播种的菜籽 / 果苗"
	ptitle.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	ptitle.add_theme_font_size_override("font_size", 16)
	pvbox.add_child(ptitle)
	pvbox.add_child(HSeparator.new())

	_seed_list_box = VBoxContainer.new()
	_seed_list_box.add_theme_constant_override("separation", 6)
	pvbox.add_child(_seed_list_box)

	# 5. Home Ledger Modal
	_ledger_modal = PanelContainer.new()
	_ledger_modal.name = "HomeLedgerModal"
	_ledger_modal.visible = false
	_ledger_modal.set_anchors_preset(Control.PRESET_TOP_LEFT)
	_ledger_modal.custom_minimum_size = Vector2(540.0, 0.0)
	_ledger_modal.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	add_child(_ledger_modal)

	var lvbox := VBoxContainer.new()
	lvbox.add_theme_constant_override("separation", 10)
	_ledger_modal.add_child(lvbox)

	var ltitle := Label.new()
	ltitle.text = "老陈家旧账本"
	ltitle.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	ltitle.add_theme_font_size_override("font_size", 19)
	lvbox.add_child(ltitle)
	lvbox.add_child(HSeparator.new())

	_ledger_body = Label.new()
	_ledger_body.custom_minimum_size = Vector2(496.0, 0.0)
	_ledger_body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_ledger_body.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_ledger_body.add_theme_font_size_override("font_size", 14)
	lvbox.add_child(_ledger_body)

	var lfoot := HBoxContainer.new()
	lfoot.alignment = BoxContainer.ALIGNMENT_END
	lvbox.add_child(lfoot)
	var lclose := RetroTownTheme.make_button("合上账本 [E / Esc]", "wood")
	lclose.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_close_modal_panel()
	)
	lfoot.add_child(lclose)


func _connect_signals() -> void:
	EventBus.cash_changed.connect(func(_new_cash: int) -> void: _on_economy_updated())
	EventBus.inventory_changed.connect(_on_economy_updated)
	EventBus.hotbar_changed.connect(func(_idx: int) -> void: _refresh_hotbar())
	EventBus.stall_changed.connect(_on_stall_updated)
	EventBus.clock_changed.connect(_on_clock_changed)
	EventBus.district_changed.connect(_on_district_changed)
	EventBus.shout_cooldown_changed.connect(_on_shout_cooldown_changed)
	EventBus.toast_requested.connect(_on_toast_requested)
	EventBus.dialogue_requested.connect(_on_dialogue_requested)
	EventBus.modal_requested.connect(_on_modal_requested)
	EventBus.world_prompt_updated.connect(_on_world_prompt_updated)
	EventBus.stamina_changed.connect(_on_stamina_changed)
	EventBus.intro_requested.connect(_on_intro_requested)
	EventBus.daily_summary_requested.connect(_on_daily_summary_requested)
	EventBus.haggle_requested.connect(_on_haggle_requested)
	EventBus.brick_qte_requested.connect(_on_brick_qte_requested)
	EventBus.fishing_minigame_requested.connect(_on_fishing_minigame_requested)


func _on_economy_updated() -> void:
	_refresh_hud()
	_refresh_hotbar()
	_refresh_open_panel()


func _on_stall_updated() -> void:
	if not GameSession.stall.is_open and _stall_modal:
		_stall_modal.clear_selection()
	_refresh_hud()
	_refresh_open_panel()


func _on_clock_changed(time_str: String, phase_label: String) -> void:
	if hud_time_label:
		var rain_tag := " · 雨" if GameSession.is_rainy_today() else ""
		hud_time_label.text = "第%d天 · 1998·秋  %s %s%s" % [GameSession.clock.day, time_str, phase_label, rain_tag]


func _on_stamina_changed(current: float, max_val: float) -> void:
	if _stamina_bar == null:
		return
	_stamina_bar.max_value = maxf(1.0, max_val)
	_stamina_bar.value = clampf(current, 0.0, max_val)
	var ratio := _stamina_bar.value / maxf(1.0, max_val)
	if _stamina_fill:
		if ratio > 0.45:
			_stamina_fill.bg_color = Color(0.29, 0.62, 0.36, 0.92)
		elif ratio > 0.20:
			_stamina_fill.bg_color = Color(0.86, 0.58, 0.18, 0.95)
		else:
			_stamina_fill.bg_color = Color(0.78, 0.24, 0.18, 0.95)


func _on_district_changed(district_name: String) -> void:
	_last_district = district_name
	if hud_place_label:
		hud_place_label.text = district_name


func _on_shout_cooldown_changed(remaining_sec: float) -> void:
	_last_shout_sec = maxf(0.0, remaining_sec)


func _on_toast_requested(message: String, color: Color) -> void:
	if _toast_pill == null or _toast_label == null:
		return
	if message.is_empty():
		_toast_pill.visible = false
		_toast_timer = 0.0
		return
	_toast_label.text = message
	_toast_label.add_theme_color_override("font_color", color if color != Color.WHITE else Color(0.99, 0.94, 0.84, 1.0))
	_toast_pill.reset_size()
	var vp_w := 1280.0
	if get_viewport() != null:
		vp_w = get_viewport().get_visible_rect().size.x
	_toast_pill.position = Vector2(clampf(vp_w * 0.5 - _toast_pill.size.x * 0.5, 16.0, vp_w - _toast_pill.size.x - 16.0), 114.0)
	_toast_pill.visible = true
	_toast_timer = 3.2


func _on_dialogue_requested(speaker_name: String, portrait_path: String, text: String) -> void:
	if not _active_panel.is_empty():
		_close_modal_panel()
	if _dialogue_portrait:
		var ptex := DataRegistry.load_texture(portrait_path)
		_dialogue_portrait.texture = ptex
		_dialogue_portrait.visible = (ptex != null)
	if dialogue_tag:
		dialogue_tag.text = speaker_name
	if dialogue_body:
		dialogue_body.text = text
	if dialogue_panel:
		dialogue_panel.visible = true
	_dialogue_open = true
	_sync_hotbar_visibility()
	_emit_ui_state()


func _on_intro_requested(slides: Array) -> void:
	if slides.is_empty():
		return
	_intro_slides = slides.duplicate(true)
	_intro_index = 0
	_intro_open = true
	if _intro_overlay:
		_intro_overlay.visible = true
	_render_intro_slide()
	_sync_hotbar_visibility()
	_emit_ui_state()


func _render_intro_slide() -> void:
	if _intro_index < 0 or _intro_index >= _intro_slides.size():
		return
	var slide := _intro_slides[_intro_index] as Dictionary
	if _intro_title:
		_intro_title.text = str(slide.get("title", "1998 · 双桥镇"))
	if _intro_body:
		_intro_body.text = str(slide.get("body", ""))
	if _intro_btn:
		_intro_btn.text = "开始第一天 [E / 空格]" if _intro_index == _intro_slides.size() - 1 else "下一页 [E / 空格]"


func _advance_intro_slide() -> void:
	_intro_index += 1
	if _intro_index >= _intro_slides.size():
		_intro_open = false
		if _intro_overlay:
			_intro_overlay.visible = false
		_sync_hotbar_visibility()
		_emit_ui_state()
		_show_morning_prompt_toast()
	else:
		_render_intro_slide()


func _show_morning_prompt_toast() -> void:
	var prompts := DataRegistry.get_day_scripts().get("morning_prompts", {}) as Dictionary
	var line := str(prompts.get(str(GameSession.clock.day), ""))
	if not line.is_empty():
		EventBus.toast_requested.emit(line, Color(0.99, 0.92, 0.68, 1.0))


func _on_daily_summary_requested(summary: Dictionary) -> void:
	var finished_day := int(summary.get("day", GameSession.clock.day))
	var rev := int(summary.get("sales_revenue", 0))
	var exp_total := int(summary.get("shop_spent", 0)) + int(summary.get("lottery_spent", 0)) + int(summary.get("fines", 0))
	var profit := int(summary.get("net_profit", 0))
	var end_cash := int(summary.get("ending_cash", GameSession.cash))

	var lines := PackedStringArray([
		"今日摆摊营业额：¥%d   |   进货与开销：¥%d" % [rev, exp_total],
		"今日净收支：%s¥%d   |   手头现钱：¥%d" % ["+" if profit >= 0 else "", profit, end_cash],
	])
	var brick_inc := int(summary.get("brick_income", 0))
	var brick_sh := int(summary.get("brick_shifts", 0))
	var buy_inc := int(summary.get("buyback_income", 0))
	var h_cnt := int(summary.get("hunt_count", 0))
	var f_cnt := int(summary.get("fish_count", 0))
	if brick_inc > 0 or brick_sh > 0 or buy_inc > 0 or h_cnt > 0 or f_cnt > 0:
		lines.append("副业创收：工地搬砖 %d 班 ¥%d   |   面馆/供销直售 ¥%d（猎 %d · 渔 %d）" % [brick_sh, brick_inc, buy_inc, h_cnt, f_cnt])

	if bool(summary.get("forced_late", false)):
		lines.append("【晚间十点强制回家歇息 · 略有疲惫，次日清晨体力 80/100】")

	if summary.has("bill_outcome") and summary["bill_outcome"] is Dictionary:
		var bout := summary["bill_outcome"] as Dictionary
		var fscripts := DataRegistry.get_day_scripts().get("father", {}) as Dictionary
		lines.append("")
		if str(bout.get("branch", "")) == "paid":
			lines.append("【第5天父亲药费 · 按时凑齐 ¥60】")
			lines.append(str(fscripts.get("bill_paid", "老陈按时抓好了药。")))
		else:
			lines.append("【第5天父亲药费 · 街坊赊借垫付】")
			lines.append(str(fscripts.get("bill_debt", "王大娘先垫付了药费。")) % int(bout.get("favor_debt", 0)))

	if summary.has("slice_report") and summary["slice_report"] is Dictionary:
		var rep := summary["slice_report"] as Dictionary
		var titles_raw: Variant = rep.get("titles", [])
		var title_list := titles_raw as Array if titles_raw is Array else []
		var titles_str := "、".join(title_list) if not title_list.is_empty() else "双桥新秀"
		_summary_title.text = "双桥镇 · 七日试水成绩单"
		lines.append("")
		lines.append("七日累计营收：¥%d   |   单日最高净利：¥%d   |   结余现金：¥%d" % [
			int(rep.get("lifetime_revenue", GameSession.economy.lifetime_revenue)),
			int(rep.get("best_day_profit", 0)),
			int(rep.get("ending_cash", end_cash)),
		])
		lines.append("街坊成功议价：%d 次   |   智斗甩脱城管：%d 次   |   借风声溢价成交：%d 笔" % [
			int(rep.get("haggle_wins", 0)),
			int(rep.get("inspector_escapes", 0)),
			GameSession.economy.lifetime_rumor_bonus_sales,
		])
		lines.append("家庭评价：%s   |   女儿礼物：%d 件   |   第5天药费：%s" % [
			titles_str,
			(rep.get("daughter_gifts", rep.get("sister_gifts", [])) as Array).size(),
			"已还清" if int(rep.get("favor_debt", 0)) == 0 else "尚欠人情 ¥%d" % int(rep.get("favor_debt", 0)),
		])
		lines.append("“这一周你用一辆旧木车扛起了家里的急事。双桥镇的风霜与烟火，才刚刚开篇！”")
		_summary_btn.text = "继续在双桥镇自由经营 [E]"
	else:
		_summary_title.text = "第%d天 · 晚间收摊盘账" % finished_day
		_summary_btn.text = "迎着第%d天晨光醒来 [E]" % GameSession.clock.day

	_summary_body.text = "\n".join(lines)
	_open_modal_panel("summary")
	_center_panel(_summary_modal)


func _on_brick_qte_requested(shift_idx: int, max_shifts: int) -> void:
	_open_modal_panel("brick_qte")
	if _brick_qte_modal:
		_brick_qte_modal.start_shift(shift_idx, max_shifts)


func _on_fishing_minigame_requested(payload: Dictionary) -> void:
	_open_modal_panel("fishing")
	if _fishing_modal:
		_fishing_modal.start_fishing(payload)


func _on_haggle_requested(offer: Dictionary) -> void:
	var arch := str(offer.get("archetype", "grandma"))
	var ppath := DataRegistry.get_portrait_path(arch)
	if ppath.is_empty():
		ppath = DataRegistry.get_portrait_path("grandma")
	if _haggle_portrait:
		var ptex := DataRegistry.load_texture(ppath)
		_haggle_portrait.texture = ptex
		_haggle_portrait.visible = (ptex != null)

	var listed := int(offer.get("listed_price", 10))
	var trimmed := int(offer.get("offer_price", listed))
	var mid := maxi(1, int(floor(float(listed + trimmed) * 0.5)))
	var npc_name := str(offer.get("npc_name", "老街坊"))
	var item_name := str(offer.get("item_name", ""))
	if _haggle_title:
		_haggle_title.text = "%s · 熟客议价" % npc_name
	if _haggle_desc:
		_haggle_desc.text = "“老板，这%s标价 ¥%d，看在老街坊份上，¥%d 匀我一份成不成？”" % [item_name, listed, trimmed]
	if _haggle_btn_hold:
		_haggle_btn_hold.text = "[1] 坚持原价 ¥%d（60%% 成交）" % listed
	if _haggle_btn_meet:
		_haggle_btn_meet.text = "[2] 爽快让价 ¥%d（必成 · 好感+1）" % trimmed
	if _haggle_btn_bonus:
		_haggle_btn_bonus.text = "[3] 抹个小头 ¥%d（必成 · 好感+2）" % mid
	_open_modal_panel("haggle")
	_center_panel(_haggle_modal)


func _submit_haggle_choice(choice_id: String) -> void:
	_close_modal_panel()
	EventBus.haggle_choice_submitted.emit(choice_id)


func _open_seed_picker(cell: Vector2i) -> void:
	_pending_seed_cell = cell
	if _seed_list_box == null:
		return
	for c in _seed_list_box.get_children():
		_seed_list_box.remove_child(c)
		c.queue_free()

	for opt in GameSession.get_available_seed_options():
		var crop_id := str(opt["crop_id"])
		var label := "%s（剩余 %d 份）" % [str(opt["name"]), int(opt["qty"])]
		var btn := RetroTownTheme.make_button(label, "green")
		btn.pressed.connect(func() -> void:
			AudioManager.play_sfx("ui_click", -6.0)
			_close_modal_panel()
			var res := GameSession.farm_smart_interact(_pending_seed_cell, crop_id)
			if bool(res.get("ok", false)):
				var action := str(res.get("action", ""))
				var sfx := "plant" if action == "plant" else ("harvest" if action == "harvest" else str(res.get("sfx", "till")))
				AudioManager.play_sfx(sfx, -4.0)
				EventBus.toast_requested.emit(str(res.get("msg", "播下种子！")), Color(0.84, 0.96, 0.78, 1.0))
			elif not str(res.get("reason", "")).is_empty():
				EventBus.toast_requested.emit(str(res["reason"]), Color.WHITE)
		)
		_seed_list_box.add_child(btn)

	var cancel_b := RetroTownTheme.make_button("先不种了 [Esc]", "wood")
	cancel_b.pressed.connect(func() -> void:
		AudioManager.play_sfx("ui_click", -6.0)
		_close_modal_panel()
	)
	_seed_list_box.add_child(cancel_b)

	_open_modal_panel("seed_picker")
	_center_panel(_seed_modal)


func _refresh_home_ledger() -> void:
	if _ledger_body == null:
		return
	var rumor := GameSession.get_current_rumor()
	var weather_zh := "小雨（自动湿润菜地）" if GameSession.is_rainy_today() else "晴朗"
	var bill_str := "第%d天 ¥%d" % [GameSession.bill.due_day, GameSession.bill.amount]
	if GameSession.bill.status == "paid":
		bill_str = "已结清（¥60）"
	elif GameSession.bill.status == "debt_helped":
		bill_str = "王大娘垫付 · 尚欠人情 ¥%d（有现钱可找老陈还上）" % GameSession.bill.favor_debt
	var gifts: Variant = GameSession.family_flags.get("daughter_gifts", GameSession.family_flags.get("sister_gifts", []))
	var g_arr := gifts as Array if gifts is Array else []
	_ledger_body.text = "\n".join([
		"当前日期：第%d天 · 1998·秋  (%s)" % [GameSession.clock.day, GameSession.clock.get_time_string()],
		"今日天气：%s" % weather_zh,
		"今日风声：%s — %s" % [str(rumor.get("title", "")), str(rumor.get("hint", ""))],
		"",
		"家庭药费目标：%s" % bill_str,
		"累计销售营收：¥%d   |   单日最高净利：¥%d" % [GameSession.economy.lifetime_revenue, GameSession.economy.best_day_profit],
		"熟客议价成功：%d 次   |   甩脱城管：%d 次" % [GameSession.economy.lifetime_haggle_wins, GameSession.economy.lifetime_inspector_escapes],
		"送给女儿的礼物：%s" % ("暂无（供销社日常柜台可买参考书与磁带）" if g_arr.is_empty() else ", ".join(g_arr)),
	])


func _on_modal_requested(modal_name: String) -> void:
	if modal_name.is_empty():
		_close_modal_panel()
		return
	if modal_name.begins_with("seed_picker:"):
		var parts := modal_name.split(":")
		if parts.size() >= 3:
			_open_seed_picker(Vector2i(int(parts[1]), int(parts[2])))
		return
	if modal_name == "stall_toggle":
		if _active_panel == "stall":
			_close_modal_panel()
		else:
			_open_modal_panel("stall")
		return
	if modal_name.begins_with("shop:"):
		var shop_key := modal_name.substr(5)
		if _shop_modal:
			_shop_modal.open_for_shop(shop_key)
		_open_modal_panel("shop")
		return
	if modal_name == "shop":
		if _shop_modal:
			_shop_modal.open_for_shop("coop")
		_open_modal_panel("shop")
		return
	_open_modal_panel(modal_name)


func _on_world_prompt_updated(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if prompt_pill == null or prompt_label == null:
		return
	if not p_visible or _dialogue_open or _intro_open or not _active_panel.is_empty():
		prompt_pill.visible = false
		return
	prompt_label.text = text
	prompt_pill.visible = true
	prompt_pill.reset_size()
	var vp_size := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp_size = get_viewport().get_visible_rect().size
	prompt_pill.position = Vector2(
		clampf(screen_pos.x - prompt_pill.size.x * 0.5, 24.0, vp_size.x - 24.0 - prompt_pill.size.x),
		clampf(screen_pos.y - 115.0, 88.0, vp_size.y - 112.0)
	)


func _refresh_hud() -> void:
	if hud_place_label:
		hud_place_label.text = _last_district
	if hud_time_label:
		var rain_tag := " · 雨" if GameSession.is_rainy_today() else ""
		hud_time_label.text = "第%d天 · 1998·秋  %s %s%s" % [GameSession.clock.day, GameSession.clock.get_time_string(), GameSession.clock.get_phase_label(), rain_tag]
	if hud_cash_label:
		hud_cash_label.text = "金钱 ¥%d" % GameSession.cash
	if hud_revenue_label:
		var day_rev := GameSession.economy.daily_sales_revenue + GameSession.economy.daily_brick_income + GameSession.economy.daily_buyback_income
		hud_revenue_label.text = "今日收入 ¥%d" % day_rev
	if hud_stall_label:
		hud_stall_label.visible = false
	if ledger_hud:
		ledger_hud.reset_size()


func _open_modal_panel(panel_name: String) -> void:
	if _dialogue_open:
		_dialogue_open = false
		if dialogue_panel:
			dialogue_panel.visible = false
	_active_panel = panel_name
	if _backpack_modal:
		_backpack_modal.visible = (panel_name == "backpack")
	if _stall_modal:
		_stall_modal.visible = (panel_name == "stall")
	if _shop_modal:
		_shop_modal.visible = (panel_name == "shop")
	if _summary_modal:
		_summary_modal.visible = (panel_name == "summary")
	if _haggle_modal:
		_haggle_modal.visible = (panel_name == "haggle")
	if _seed_modal:
		_seed_modal.visible = (panel_name == "seed_picker")
	if _ledger_modal:
		_ledger_modal.visible = (panel_name == "ledger")
	if _world_map_modal:
		_world_map_modal.visible = (panel_name == "world_map")
	if _brick_qte_modal:
		_brick_qte_modal.visible = (panel_name == "brick_qte")
	if _fishing_modal:
		_fishing_modal.visible = (panel_name == "fishing")
	if prompt_pill and not _active_panel.is_empty():
		prompt_pill.visible = false
	_sync_hotbar_visibility()
	_refresh_open_panel()
	_emit_ui_state()


func _close_modal_panel() -> void:
	_active_panel = ""
	if _backpack_modal:
		_backpack_modal.visible = false
	if _stall_modal:
		_stall_modal.visible = false
	if _shop_modal:
		_shop_modal.visible = false
	if _summary_modal:
		_summary_modal.visible = false
	if _haggle_modal:
		_haggle_modal.visible = false
	if _seed_modal:
		_seed_modal.visible = false
	if _ledger_modal:
		_ledger_modal.visible = false
	if _world_map_modal:
		_world_map_modal.visible = false
	if _brick_qte_modal:
		_brick_qte_modal.visible = false
	if _fishing_modal:
		_fishing_modal.visible = false
	_sync_hotbar_visibility()
	_emit_ui_state()


func _close_dialogue() -> void:
	_dialogue_open = false
	if dialogue_panel:
		dialogue_panel.visible = false
	_sync_hotbar_visibility()
	_emit_ui_state()


func _refresh_open_panel() -> void:
	match _active_panel:
		"backpack":
			if _backpack_modal:
				_backpack_modal.refresh()
		"stall":
			if _stall_modal:
				_stall_modal.refresh()
		"shop":
			if _shop_modal:
				_shop_modal.refresh()
		"ledger":
			_refresh_home_ledger()
			_center_panel(_ledger_modal)
		"world_map":
			if _world_map_modal:
				_world_map_modal.refresh(_query_player_world_pos())


func _query_player_world_pos() -> Vector2:
	var p := get_parent()
	if p != null and p.has_method("get_player_world_pos"):
		var pos_v: Variant = p.call("get_player_world_pos")
		if pos_v is Vector2:
			return pos_v as Vector2
	return Vector2.ZERO


func _center_panel(panel: Control) -> void:
	if panel == null:
		return
	panel.size = Vector2(panel.custom_minimum_size.x, 0.0)
	panel.reset_size()
	var vp := Vector2(1280.0, 720.0)
	if get_viewport() != null:
		vp = get_viewport().get_visible_rect().size
	panel.position = Vector2(
		maxf(12.0, (vp.x - panel.size.x) * 0.5),
		maxf(12.0, (vp.y - panel.size.y) * 0.5)
	)
	panel.call_deferred("set_position", Vector2(
		maxf(12.0, (vp.x - panel.size.x) * 0.5),
		maxf(12.0, (vp.y - panel.size.y) * 0.5)
	))


func _emit_ui_state() -> void:
	var blocks_movement := _dialogue_open or _intro_open or _active_panel in ["stall", "shop", "summary", "haggle", "seed_picker", "ledger", "world_map", "brick_qte", "fishing"]
	EventBus.ui_state_changed.emit(_active_panel, _dialogue_open, blocks_movement)
