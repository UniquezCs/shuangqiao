extends Node2D

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const StallGridCanvas := preload("res://src/ui/stall_grid_canvas.gd")
const BackpackGridView := preload("res://src/ui/backpack_grid_view.gd")
const DraggablePanel := preload("res://src/ui/draggable_panel.gd")
const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownWorldBuilder := preload("res://src/town_2d/town_world_builder.gd")
const CrowdManager := preload("res://src/town_2d/crowd_manager.gd")

const WHOLESALE_IDS: Array[String] = ["apple", "pear", "banana", "grape", "cabbage", "tomato"]
const SHOUT_COOLDOWN_SEC: float = 4.5
const SHOUT_RADIUS_PX: float = 520.0
const HOLD_PACKUP_SEC: float = 0.60
const SHOUT_LINES: Array[String] = [
	"“水灵鲜果刚卸车，过来挑挑看嘞！”",
	"“双桥头自家鲜货，甜脆不贵！”",
	"“红苹果黄鸭梨，称两斤带回家尝鲜！”",
]

const DIALOGUES := {
	"coop": {
		"tag": "双桥镇供销社",
		"lines": "红砖白墙的老供销社，可批量批发鲜果与时蔬补货，装进竹筐后再摆上粗布摊零售。"
	},
	"grocery": {
		"tag": "便民副食百货",
		"lines": "柜台货架满满当当，水果、烟酒与日用百货一应俱全，缺货时随时来调货。"
	},
	"lottery": {
		"tag": "中国体育彩票",
		"lines": "亭窗旁贴着红纸黑字的开奖公告与奖池榜，街坊大叔们总爱顺路花两块买上一注讨个好彩头。"
	},
	"town_gov": {
		"tag": "双桥镇人民政府",
		"lines": "庄重素雅的三层政务小楼，门口红星熠熠，墙边黑板栏贴着今秋个体便民集市的规划公告。"
	},
	"school": {
		"tag": "双桥镇中心小学",
		"lines": "红砖校门内隐约传来朗朗读书声，一到午休和放学点，这条路上最热闹的就是背着书包的学生。"
	},
	"bus_station": {
		"tag": "双桥长途汽车站",
		"lines": "每天从县城拉来南来北往的旅客与货商，车站前总少不了赶车人顺手买份吃食。"
	},
	"factory_gate": {
		"tag": "双桥国营纺织厂",
		"lines": "老红砖厂门口停着几辆工人的二八大杠。一到下班换班点，工友们成群结队涌上中街。"
	},
	"clinic": {
		"tag": "双桥镇卫生院",
		"lines": "干净的白瓷砖社区卫生院，抓药煎药的街坊和探病的大娘常打这儿进出。"
	},
	"post_office": {
		"tag": "中国邮政所",
		"lines": "墨绿邮筒立在门口，汇款单、平信与远方来信每天从这儿收发。"
	},
	"noodle_shop": {
		"tag": "老桥早点面馆",
		"lines": "蒸笼白雾顺着砖檐飘出老远，一碗阳春面配油条是双桥镇早晨最踏实的烟火味。"
	},
	"barber_photo": {
		"tag": "红星理发·红霞照相馆",
		"lines": "三色旋转灯柱转个不停，隔壁橱窗还摆着黑白全家福，过年前后总是排起长队。"
	},
}

var is_evening: bool = false
var _dialogue_open: bool = false
var _active_panel: String = "" # "", "backpack", "stall", "shop"
var _blanket_placed: bool = false
var _placing_blanket: bool = false
var _preview_valid: bool = false
var _preview_reason: String = ""
var _capture_mode: bool = false
var _mood_tween: Tween = null
var _toast_timer: float = 0.0
var _shout_cooldown: float = 0.0
var _shout_bubble_timer: float = 0.0
var _r_hold_active: bool = false
var _r_hold_elapsed: float = 0.0
var _r_hold_consumed: bool = false
var _rng := RandomNumberGenerator.new()
var _lamp_glows: Array[Sprite2D] = []
var _icon_cache: Dictionary = {}

var _crowd_manager: CrowdManager = null
var _hold_packup_ring: HoldPackupRing = null
var _blanket_preview: BlanketPlacementPreview = null

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var colliders_root: StaticBody2D = $CanalAndWorldColliders
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player2D
@onready var camera: Camera2D = $YSortWorld/Player2D/Camera2D
@onready var water_rect: ColorRect = $WaterOverlay
@onready var blanket_stall: BlanketStall2D = $YSortWorld/BlanketStall

@onready var ui_layer: CanvasLayer = $UILayer
@onready var ledger_hud: PanelContainer = $UILayer/LedgerHUD
@onready var hud_vbox: VBoxContainer = $UILayer/LedgerHUD/VBox
@onready var hud_time_row: HBoxContainer = $UILayer/LedgerHUD/VBox/TimeRow
@onready var hud_stamp_badge: Label = $UILayer/LedgerHUD/VBox/TimeRow/StampBadge
@onready var hud_time_label: Label = $UILayer/LedgerHUD/VBox/TimeRow/TimeLabel
@onready var hud_place_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/PlaceLabel
@onready var hud_cash_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/CashLabel
@onready var hud_revenue_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/RevenueLabel
@onready var hud_stall_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/StallStatusLabel
@onready var prompt_pill: PanelContainer = $UILayer/InteractPrompt
@onready var prompt_label: Label = $UILayer/InteractPrompt/PromptLabel
@onready var dialogue_panel: PanelContainer = $UILayer/DialogueCard
@onready var dialogue_tag: Label = $UILayer/DialogueCard/Margin/VBox/Header/TagLabel
@onready var dialogue_body: Label = $UILayer/DialogueCard/Margin/VBox/BodyLabel

var _hud_shout_label: Label = null
var _toast_pill: PanelContainer = null
var _toast_label: Label = null
var _player_shout_pill: PanelContainer = null
var _player_shout_label: Label = null

# Minimal draggable 6x5 = 30-slot backpack modal (items + translucent count ONLY)
var _backpack_panel: DraggablePanel = null
var _backpack_view: BackpackGridView = null

# Spatial 6x4 Stall modal reusing BackpackGridView on the left + aligned blanket grid on the right
var _stall_panel: PanelContainer = null
var _stall_backpack_view: BackpackGridView = null
var _stall_grid_canvas: StallGridCanvas = null
var _stall_sel_label: Label = null
var _stall_price_label: Label = null
var _stall_minus_btn: Button = null
var _stall_plus_btn: Button = null
var _stall_rotate_btn: Button = null
var _stall_return_btn: Button = null
var _selected_stall_item_id: String = ""
var _selected_stall_uid: int = -1

# Shop modal
var _shop_panel: PanelContainer = null
var _shop_title_lbl: Label = null
var _shop_cash_lbl: Label = null
var _shop_list_box: VBoxContainer = null
var _shop_feedback_lbl: Label = null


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
	var status_text: String = "请摆在店前红砖地砖上"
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
			_pill.position = Vector2(-_pill.size.x * 0.5, -76.0)
		queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(-82.0, -38.0), Vector2(164.0, 76.0))
		var fill := Color(0.20, 0.76, 0.38, 0.22) if is_valid else Color(0.88, 0.22, 0.18, 0.24)
		var stroke := Color(0.22, 0.88, 0.42, 0.95) if is_valid else Color(0.95, 0.28, 0.24, 0.95)
		draw_rect(r, fill, true)
		draw_rect(r, stroke, false, 2.5)


func _ready() -> void:
	_rng.randomize()
	TownWorldBuilder.build(self, ysort_world, colliders_root, water_rect, player)
	_setup_procedural_shadows_and_glows()
	_style_retro_hud_and_dialogue()
	_seed_demo_session()
	_build_ledger_modals()
	_build_player_shout_bubble()
	_build_hold_packup_ring()
	if ysort_world:
		_blanket_preview = BlanketPlacementPreview.new()
		ysort_world.add_child(_blanket_preview)
	_setup_crowd_manager()
	_connect_gameplay_signals()

	dialogue_panel.visible = false
	prompt_pill.visible = false
	if blanket_stall:
		blanket_stall.visible = false
	_apply_mood(false, true)
	_refresh_hud()
	_sync_stall_visuals()

	for arg in OS.get_cmdline_user_args():
		if arg == "--capture-demo-shots":
			_capture_mode = true
			break
	if _capture_mode:
		call_deferred("_run_screenshot_capture")


func _setup_crowd_manager() -> void:
	_crowd_manager = CrowdManager.new()
	_crowd_manager.name = "CrowdManager"
	_crowd_manager.npc_spawned.connect(_on_crowd_npc_spawned)
	add_child(_crowd_manager)
	_crowd_manager.setup(ysort_world, player)


func _on_crowd_npc_spawned(npc: Npc2D) -> void:
	if not npc.trade_offer_started.is_connected(_on_npc_trade_started):
		npc.trade_offer_started.connect(_on_npc_trade_started)
	if not npc.trade_offer_timed_out.is_connected(_on_npc_trade_timed_out):
		npc.trade_offer_timed_out.connect(_on_npc_trade_timed_out)
	if not npc.trade_clicked.is_connected(_on_npc_trade_clicked):
		npc.trade_clicked.connect(_on_npc_trade_clicked)


func _style_retro_hud_and_dialogue() -> void:
	if ledger_hud:
		ledger_hud.add_theme_stylebox_override("panel", RetroTownTheme.make_hud_style())
		if hud_vbox and hud_vbox.get_parent() == ledger_hud:
			ledger_hud.remove_child(hud_vbox)
			var row := HBoxContainer.new()
			row.name = "RetroHudRow"
			row.add_theme_constant_override("separation", 8)
			ledger_hud.add_child(row)

			var seal := RetroTownTheme.make_seal_badge("双桥", Vector2(34.0, 38.0))
			var seal_lbl := seal.get_child(0) as Label
			if seal_lbl:
				seal_lbl.add_theme_font_size_override("font_size", 11)
			row.add_child(seal)

			hud_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			hud_vbox.add_theme_constant_override("separation", 4)
			row.add_child(hud_vbox)

	if hud_stamp_badge:
		hud_stamp_badge.visible = false
	if hud_time_label:
		hud_time_label.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	if hud_time_row:
		_hud_shout_label = Label.new()
		_hud_shout_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		_hud_shout_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		_hud_shout_label.add_theme_font_size_override("font_size", 11)
		_hud_shout_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
		_hud_shout_label.text = "[Q]吆喝"
		hud_time_row.add_child(_hud_shout_label)

	if dialogue_panel:
		dialogue_panel.add_theme_stylebox_override("panel", RetroTownTheme.make_panel_style(true))
		dialogue_tag.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
		dialogue_body.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)


func _build_player_shout_bubble() -> void:
	if player == null:
		return
	_player_shout_pill = PanelContainer.new()
	_player_shout_pill.visible = false
	_player_shout_pill.z_index = 35
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.99, 0.95, 0.84, 0.96)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = RetroTownTheme.SEAL_RED
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 4
	sb.content_margin_bottom = 4
	_player_shout_pill.add_theme_stylebox_override("panel", sb)

	_player_shout_label = Label.new()
	_player_shout_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_player_shout_label.add_theme_font_size_override("font_size", 13)
	_player_shout_pill.add_child(_player_shout_label)
	player.add_child(_player_shout_pill)


func _build_hold_packup_ring() -> void:
	if player == null:
		return
	_hold_packup_ring = HoldPackupRing.new()
	_hold_packup_ring.visible = false
	_hold_packup_ring.position = Vector2(-27.0, -165.0)
	var lbl := Label.new()
	lbl.text = "收摊"
	lbl.set_anchors_preset(Control.PRESET_CENTER)
	lbl.anchor_left = 0.5
	lbl.anchor_top = 0.5
	lbl.anchor_right = 0.5
	lbl.anchor_bottom = 0.5
	lbl.offset_left = -14.0
	lbl.offset_top = -8.0
	lbl.offset_right = 14.0
	lbl.offset_bottom = 8.0
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.86, 1.0))
	lbl.add_theme_font_size_override("font_size", 11)
	_hold_packup_ring.add_child(lbl)
	player.add_child(_hold_packup_ring)


func _seed_demo_session() -> void:
	GameSession.cash = 60
	GameSession.inventory.set_capacity(30)
	GameSession.economy.reset_daily_ledger()
	GameSession.stall.close_stall()
	GameSession.stall.placements.clear()
	for i in range(GameSession.stall.max_slots):
		GameSession.stall.unstock_slot(i)
	for i in range(GameSession.inventory.capacity):
		GameSession.inventory.slots[i] = {"item_id": "", "qty": 0}
	GameSession.inventory.add_item("apple", 4)
	GameSession.inventory.add_item("pear", 3)
	GameSession.inventory.add_item("banana", 2)
	GameSession.inventory.add_item("cabbage", 2)
	GameSession.emit_all_signals()


func _connect_gameplay_signals() -> void:
	EventBus.cash_changed.connect(func(_new_cash: int) -> void: _on_state_updated())
	EventBus.inventory_changed.connect(_on_state_updated)
	EventBus.stall_changed.connect(_on_state_updated)


func _get_all_npcs() -> Array[Npc2D]:
	if _crowd_manager == null:
		return []
	return _crowd_manager.get_active_npcs()


func _get_item_icon(item_id: String) -> Texture2D:
	if _icon_cache.has(item_id):
		return _icon_cache[item_id] as Texture2D
	var info := DataRegistry.get_item(item_id)
	var path := str(info.get("icon", ""))
	if not path.is_empty() and ResourceLoader.exists(path):
		var tex := load(path) as Texture2D
		_icon_cache[item_id] = tex
		return tex
	return null


func _on_state_updated() -> void:
	_refresh_hud()
	_sync_stall_visuals()
	_refresh_open_panel()


func _current_district_name() -> String:
	if player == null:
		return "老街"
	var p := player.global_position
	if p.y < 920.0:
		return "北大街"
	if p.y < 1560.0:
		return "新村北街"
	if p.y < 2180.0:
		return "中心中街"
	if p.y < 2730.0:
		return "双桥老街"
	if p.y < 3160.0:
		return "双桥头"
	return "河南"


func _refresh_hud() -> void:
	if hud_place_label:
		hud_place_label.text = _current_district_name()
	hud_cash_label.text = "¥%d" % GameSession.cash
	hud_revenue_label.text = "营收 ¥%d" % GameSession.economy.daily_sales_revenue
	if _blanket_placed:
		var count := GameSession.stall.total_stock()
		hud_stall_label.text = "摆摊(%d)" % count
		hud_stall_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	else:
		hud_stall_label.text = "未摆摊"
		hud_stall_label.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)

	if _hud_shout_label:
		if _shout_cooldown > 0.0:
			_hud_shout_label.text = "冷却%.0fs" % ceilf(_shout_cooldown)
			_hud_shout_label.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
		else:
			_hud_shout_label.text = "[Q]吆喝"
			_hud_shout_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)


func _sync_stall_visuals() -> void:
	if blanket_stall == null:
		return
	blanket_stall.visible = _blanket_placed
	if _blanket_placed:
		blanket_stall.refresh_grid_display(
			GameSession.stall.placements,
			GameSession.stall.grid_cols,
			GameSession.stall.grid_rows
		)


func _on_npc_trade_started(_npc: Npc2D, _offer: Dictionary) -> void:
	pass


func _on_npc_trade_timed_out(_npc: Npc2D, _offer: Dictionary) -> void:
	pass


func _on_npc_trade_clicked(npc: Npc2D) -> void:
	if not npc.has_pending_trade() or not _blanket_placed or player == null:
		return
	if player.global_position.distance_to(blanket_stall.global_position) > 210.0:
		_show_toast("请走回地摊旁再按 [E] 成交或 [F] 拒绝！")
		return
	_accept_npc_trade(npc)


func _find_urgent_pending_npc() -> Npc2D:
	var best: Npc2D = null
	var min_left := INF
	for npc in _get_all_npcs():
		if npc.has_pending_trade():
			var left := npc.get_remaining_patience()
			if left < min_left:
				min_left = left
				best = npc
	return best


func _process(delta: float) -> void:
	if _toast_timer > 0.0:
		_toast_timer -= delta
		if _toast_timer <= 0.0 and _toast_pill:
			_toast_pill.visible = false

	if _shout_cooldown > 0.0:
		_shout_cooldown = maxf(0.0, _shout_cooldown - delta)
		_refresh_hud()

	if _shout_bubble_timer > 0.0 and _player_shout_pill:
		_shout_bubble_timer -= delta
		_player_shout_pill.reset_size()
		_player_shout_pill.position = Vector2(-_player_shout_pill.size.x * 0.5, -148.0)
		if _shout_bubble_timer <= 0.0:
			_player_shout_pill.visible = false

	update_r_hold(delta)
	_refresh_hud()
	if _placing_blanket and not _capture_mode:
		update_blanket_preview_at(get_global_mouse_position())

	if _dialogue_open or not _active_panel.is_empty():
		prompt_pill.visible = false
		return

	# Keep screen clutter-free: only show minimal [E] prompt for shop/lottery doorways
	if player and camera:
		var target: Node = player.call("get_nearest_interactable")
		if target != null and target.has_meta("interact_id"):
			var iid := str(target.get_meta("interact_id", ""))
			if iid == "coop" or iid == "grocery" or iid == "lottery":
				prompt_pill.visible = true
				prompt_label.text = "[E] 彩票 ¥2" if iid == "lottery" else "[E] 进货"
				var screen_pos: Vector2 = get_viewport().get_canvas_transform() * (target as Node2D).global_position
				prompt_pill.reset_size()
				prompt_pill.position = Vector2(
					clampf(screen_pos.x - prompt_pill.size.x * 0.5, 24.0, 1256.0 - prompt_pill.size.x),
					clampf(screen_pos.y - 115.0, 88.0, 620.0)
				)
				return
		prompt_pill.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
		return

	if event.is_action_pressed("cancel"):
		if _placing_blanket:
			cancel_blanket_placement()
			get_viewport().set_input_as_handled()
			return
		if _dialogue_open:
			_close_dialogue()
			get_viewport().set_input_as_handled()
			return
		if not _active_panel.is_empty():
			_close_modal_panel()
			get_viewport().set_input_as_handled()
			return

	if _placing_blanket:
		if event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
			var mb := event as InputEventMouseButton
			if mb.button_index == MOUSE_BUTTON_LEFT:
				confirm_blanket_placement_at(get_global_mouse_position())
				get_viewport().set_input_as_handled()
				return
			elif mb.button_index == MOUSE_BUTTON_RIGHT:
				cancel_blanket_placement()
				get_viewport().set_input_as_handled()
				return
		elif event.is_action_pressed("interact"):
			confirm_blanket_placement_at(get_global_mouse_position())
			get_viewport().set_input_as_handled()
			return

	if _active_panel == "stall" and event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_SPACE:
		if _stall_grid_canvas:
			_stall_grid_canvas.toggle_rotation()
			_update_stall_rotate_btn_label()
			get_viewport().set_input_as_handled()
			return

	# R press vs long-press R lifecycle (also works while stall modal is open!)
	if event.is_action_pressed("manage_stall") and not event.is_echo():
		handle_r_press()
		get_viewport().set_input_as_handled()
		return
	if event.is_action_released("manage_stall"):
		handle_r_release()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_backpack"):
		if _dialogue_open:
			_close_dialogue()
		if _active_panel == "backpack":
			_close_modal_panel()
		else:
			_open_modal_panel("backpack")
		get_viewport().set_input_as_handled()
		return

	# C: Independent Sit / Stand toggle keeping exact current facing direction
	if event.is_action_pressed("toggle_sit"):
		if not _dialogue_open and _active_panel.is_empty():
			_handle_toggle_sit_hotkey()
			get_viewport().set_input_as_handled()
			return

	# Q: Shout / Hawker attraction
	if event.is_action_pressed("shout_hawk"):
		if not _dialogue_open and _active_panel.is_empty():
			_handle_shout_hawk()
			get_viewport().set_input_as_handled()
			return

	# F: Instant Reject pending customer offer (NEVER sits or opens stall!)
	if event.is_action_pressed("reject_trade"):
		if not _dialogue_open and _active_panel.is_empty():
			var pending_npc := _find_urgent_pending_npc()
			if _blanket_placed and pending_npc != null and player and player.global_position.distance_to(blanket_stall.global_position) <= 210.0:
				_reject_npc_trade(pending_npc)
				get_viewport().set_input_as_handled()
				return

	# E: Instant Accept pending customer offer OR world interact
	if event.is_action_pressed("interact") or (
		_dialogue_open and (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE)
	):
		if _dialogue_open:
			_close_dialogue()
		elif not _active_panel.is_empty():
			_close_modal_panel()
		else:
			_try_interact()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		_apply_mood(not is_evening, false)
		get_viewport().set_input_as_handled()


# ==============================================================================
# Simplified R Tap / Mouse-Drag Placement / Hold-R Pack-up Lifecycle
# ==============================================================================

func begin_blanket_placement() -> void:
	if _blanket_placed:
		return
	if _dialogue_open:
		_close_dialogue()
	if not _active_panel.is_empty():
		_close_modal_panel()
	_placing_blanket = true
	if _blanket_preview:
		_blanket_preview.visible = true
	update_blanket_preview_at(get_global_mouse_position())


func cancel_blanket_placement() -> void:
	_placing_blanket = false
	if _blanket_preview:
		_blanket_preview.visible = false
	if _toast_pill:
		_toast_pill.visible = false
		_toast_timer = 0.0


func update_blanket_preview_at(world_pos: Vector2) -> void:
	if player == null:
		return
	var res := TownLayoutData.validate_stall_placement(world_pos, player.global_position)
	_preview_valid = bool(res.get("ok", false))
	_preview_reason = str(res.get("reason", ""))
	if _blanket_preview:
		_blanket_preview.global_position = world_pos
		_blanket_preview.set_status(_preview_valid, _preview_reason)


func confirm_blanket_placement_at(world_pos: Vector2) -> bool:
	update_blanket_preview_at(world_pos)
	if not _preview_valid:
		_show_toast(_preview_reason if not _preview_reason.is_empty() else "此处不能摆摊！")
		return false
	if blanket_stall == null:
		return false

	_placing_blanket = false
	if _blanket_preview:
		_blanket_preview.visible = false
	if _toast_pill:
		_toast_pill.visible = false
		_toast_timer = 0.0
	blanket_stall.global_position = world_pos
	blanket_stall.visible = true
	_blanket_placed = true
	GameSession.stall.open_stall(world_pos)
	if _crowd_manager:
		_crowd_manager.set_stall_active(true, world_pos)
	EventBus.stall_changed.emit()
	_sync_stall_visuals()
	_open_modal_panel("stall")
	return true


func handle_r_press() -> void:
	if _dialogue_open:
		_close_dialogue()
	if not _blanket_placed:
		if _placing_blanket:
			cancel_blanket_placement()
		else:
			begin_blanket_placement()
		_r_hold_active = false
		_r_hold_consumed = true
		return
	_r_hold_active = true
	_r_hold_elapsed = 0.0
	_r_hold_consumed = false


func handle_r_release() -> void:
	if _r_hold_active and not _r_hold_consumed:
		_r_hold_active = false
		_r_hold_elapsed = 0.0
		if _hold_packup_ring:
			_hold_packup_ring.visible = false
		if _active_panel == "stall":
			_close_modal_panel()
		elif _blanket_placed:
			_open_modal_panel("stall")
		return
	_r_hold_active = false
	_r_hold_elapsed = 0.0
	_r_hold_consumed = false
	if _hold_packup_ring:
		_hold_packup_ring.visible = false


func update_r_hold(delta: float) -> void:
	if not _r_hold_active:
		if _hold_packup_ring and _hold_packup_ring.visible:
			_hold_packup_ring.visible = false
		return
	_r_hold_elapsed += delta
	if _hold_packup_ring:
		if _r_hold_elapsed >= 0.10:
			_hold_packup_ring.visible = true
			_hold_packup_ring.ratio = clampf(_r_hold_elapsed / HOLD_PACKUP_SEC, 0.0, 1.0)
			_hold_packup_ring.queue_redraw()
		else:
			_hold_packup_ring.visible = false

	if _r_hold_elapsed >= HOLD_PACKUP_SEC:
		_r_hold_active = false
		_r_hold_consumed = true
		_r_hold_elapsed = 0.0
		if _hold_packup_ring:
			_hold_packup_ring.visible = false
		if _active_panel == "stall":
			_close_modal_panel()
		_pack_up_and_clear_blanket()


func _can_place_blanket_at(pos: Vector2) -> bool:
	if player == null:
		return false
	return bool(TownLayoutData.validate_stall_placement(pos, player.global_position).get("ok", false))


func _place_blanket_for_player() -> bool:
	if player == null or blanket_stall == null:
		return false
	var dir: Vector2 = player.call("get_facing_vector")
	var target_pos: Vector2 = player.global_position + dir * 68.0
	if not _can_place_blanket_at(target_pos):
		var candidates := [
			player.global_position,
			player.global_position + Vector2(0.0, 26.0),
			player.global_position + Vector2(-64.0, 0.0),
			player.global_position + Vector2(64.0, 0.0),
		]
		var found := false
		for c in candidates:
			if _can_place_blanket_at(c):
				target_pos = c
				found = true
				break
		if not found:
			_show_toast("请走到店前红砖地砖上再按 [R] 摆摊！")
			return false
	return confirm_blanket_placement_at(target_pos)


func _pack_up_and_clear_blanket() -> void:
	GameSession.pack_up_stall()
	_blanket_placed = false
	_selected_stall_uid = -1
	_selected_stall_item_id = ""
	if blanket_stall:
		blanket_stall.visible = false
	if player:
		player.call("set_sitting", false)
	if _crowd_manager:
		_crowd_manager.set_stall_active(false, Vector2.ZERO)
	_refresh_hud()
	_sync_stall_visuals()


func _handle_toggle_sit_hotkey() -> void:
	if player == null:
		return
	if bool(player.get("is_sitting")):
		player.call("set_sitting", false)
		return
	player.call("set_sitting", true)


func _handle_shout_hawk() -> Dictionary:
	if player == null:
		return {"ok": false}
	if not _blanket_placed or GameSession.stall.total_stock() <= 0:
		_show_toast("请先按 [R] 铺毯放货再吆喝！")
		return {"ok": false}
	if _shout_cooldown > 0.0:
		return {"ok": false}

	_shout_cooldown = SHOUT_COOLDOWN_SEC
	_refresh_hud()

	if _player_shout_pill and _player_shout_label:
		_player_shout_label.text = SHOUT_LINES[_rng.randi_range(0, SHOUT_LINES.size() - 1)]
		_player_shout_pill.visible = true
		_player_shout_pill.reset_size()
		_player_shout_pill.position = Vector2(-_player_shout_pill.size.x * 0.5, -148.0)
		_shout_bubble_timer = 2.4

	if ysort_world:
		var ring := ShoutWaveRing.new()
		ring.global_position = player.global_position + Vector2(0.0, -18.0)
		ring.max_radius = SHOUT_RADIUS_PX * 0.85
		ring.z_index = 5
		ysort_world.add_child(ring)

	var heard_count := 0
	var approach_count := 0
	for npc in _get_all_npcs():
		var res := npc.on_hear_shout(player.global_position, SHOUT_RADIUS_PX)
		if bool(res.get("heard", false)):
			heard_count += 1
		if bool(res.get("approaching", false)):
			approach_count += 1

	return {"ok": true, "heard": heard_count, "approaching": approach_count}


func _try_interact() -> void:
	if player == null:
		return

	# Priority 1: Direct E confirmation of pending buyer near blanket
	var pending_npc := _find_urgent_pending_npc()
	if _blanket_placed and pending_npc != null and player.global_position.distance_to(blanket_stall.global_position) <= 210.0:
		_accept_npc_trade(pending_npc)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		return
	var key := str(target.get_meta("interact_id", ""))
	if key == "blanket_stall":
		if _blanket_placed:
			_open_modal_panel("stall")
		else:
			if _place_blanket_for_player():
				_open_modal_panel("stall")
	elif key == "coop" or key == "grocery":
		_open_shop_panel(key)
	elif key == "lottery":
		_handle_lottery_kiosk()
	elif DIALOGUES.has(key):
		_open_dialogue(key)


func _accept_npc_trade(npc: Npc2D) -> void:
	if npc == null or not npc.has_pending_trade():
		return
	var offer := npc.get_active_offer()
	var item_id := str(offer.get("item_id", ""))
	var item_name := str(offer.get("item_name", item_id))
	var offer_price := int(offer.get("offer_price", 0))
	var pref_uid := int(offer.get("uid", -1))

	var sale := GameSession.stall.sell_placement_by_item(item_id, pref_uid)
	if sale.is_empty():
		_show_toast("摊位上的 %s 已经售罄啦！" % item_name)
		npc.resolve_trade(false, "哎呀卖完啦，下回赶早~")
		return

	GameSession.add_cash(offer_price)
	GameSession.economy.record_sale(item_id, 1, offer_price)
	EventBus.stall_changed.emit()

	npc.resolve_trade(true, "买一份%s，给您 ¥%d！" % [item_name, offer_price])
	_spawn_floating_profit("+¥%d (%s)" % [offer_price, item_name], Color(0.99, 0.84, 0.24, 1.0))


func _reject_npc_trade(npc: Npc2D) -> void:
	if npc == null or not npc.has_pending_trade():
		return
	var offer := npc.get_active_offer()
	var remark := "这价实在不合适，我再转转~" if bool(offer.get("is_haggle", false)) else "好吧，那我再到前头看看~"
	npc.resolve_trade(false, remark)


func _open_dialogue(key: String) -> void:
	var data: Dictionary = DIALOGUES[key]
	dialogue_tag.text = str(data["tag"])
	dialogue_body.text = str(data["lines"])
	dialogue_panel.visible = true
	_dialogue_open = true
	if player:
		player.movement_locked = true


func _open_custom_dialogue(tag: String, lines: String) -> void:
	dialogue_tag.text = tag
	dialogue_body.text = lines
	dialogue_panel.visible = true
	_dialogue_open = true
	if player:
		player.movement_locked = true


func _close_dialogue() -> void:
	dialogue_panel.visible = false
	_dialogue_open = false
	if player and _active_panel.is_empty():
		player.movement_locked = false


func _handle_lottery_kiosk() -> void:
	var res := GameSession.play_lottery(_rng)
	if not bool(res.get("ok", false)):
		_open_custom_dialogue("中国体育彩票", "“%s，攒点本钱再来碰碰手气吧！”" % str(res.get("reason", "零钱不够")))
		return
	var prize := int(res.get("prize", 0))
	var award_name := str(res.get("name", "谢谢惠顾"))
	if prize > 0:
		_open_custom_dialogue("中国体育彩票 · 喜中彩头", "刮开彩券一看——【%s】，当场兑得奖金 ¥%d！现金现结 ¥%d。" % [award_name, prize, GameSession.cash])
	else:
		_open_custom_dialogue("中国体育彩票", "花费 ¥%d 刮开一注，结果是【%s】。老板笑眯眯地说：“重在参与，下回保准红！”" % [int(res.get("cost", 2)), award_name])


func _open_shop_panel(shop_key: String) -> void:
	if _shop_title_lbl:
		_shop_title_lbl.text = "【供销社批发部 · 进货补给】" if shop_key == "coop" else "【便民副食百货 · 批零专柜】"
	if _shop_feedback_lbl:
		_shop_feedback_lbl.text = "挑些时鲜瓜果装进竹筐，再到街边按 [R] 铺毯摆摊。"
	_open_modal_panel("shop")


func _open_modal_panel(panel_name: String) -> void:
	_active_panel = panel_name
	_backpack_panel.visible = (panel_name == "backpack")
	_stall_panel.visible = (panel_name == "stall")
	_shop_panel.visible = (panel_name == "shop")
	if player:
		player.movement_locked = (panel_name == "stall" or panel_name == "shop")
	_refresh_open_panel()


func _close_modal_panel() -> void:
	_active_panel = ""
	_backpack_panel.visible = false
	_stall_panel.visible = false
	_shop_panel.visible = false
	if player and not _dialogue_open:
		player.movement_locked = false


func _refresh_open_panel() -> void:
	match _active_panel:
		"backpack":
			_populate_backpack_ui()
		"stall":
			_populate_stall_ui()
		"shop":
			_populate_shop_ui()


func _spawn_floating_profit(text: String, color: Color) -> void:
	if ysort_world == null or blanket_stall == null or blanket_stall.float_anchor == null:
		return
	var badge := PanelContainer.new()
	badge.z_index = 40
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.18, 0.12, 0.08, 0.92)
	sb.border_width_left = 2
	sb.border_width_top = 2
	sb.border_width_right = 2
	sb.border_width_bottom = 2
	sb.border_color = color
	sb.corner_radius_top_left = 8
	sb.corner_radius_top_right = 8
	sb.corner_radius_bottom_left = 8
	sb.corner_radius_bottom_right = 8
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	badge.add_theme_stylebox_override("panel", sb)

	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_color_override("font_color", color)
	lbl.add_theme_font_size_override("font_size", 15)
	badge.add_child(lbl)

	ysort_world.add_child(badge)
	badge.reset_size()
	var start_pos: Vector2 = blanket_stall.float_anchor.global_position + Vector2(-badge.size.x * 0.5, -24.0)
	badge.global_position = start_pos

	if _capture_mode:
		return
	var tw := create_tween().set_parallel(true)
	tw.tween_property(badge, "global_position:y", start_pos.y - 46.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "modulate:a", 0.0, 0.45).set_delay(0.95)
	tw.finished.connect(func() -> void: badge.queue_free())


func _show_toast(msg: String) -> void:
	if _toast_pill == null or _toast_label == null:
		return
	_toast_label.text = msg
	_toast_pill.reset_size()
	_toast_pill.position = Vector2(640.0 - _toast_pill.size.x * 0.5, 114.0)
	_toast_pill.visible = true
	_toast_timer = 2.8


# ==============================================================================
# Retro 90s Small-Town UI Builders
# ==============================================================================

func _create_centered_modal(size_px: Vector2, compact: bool = true) -> PanelContainer:
	var p := PanelContainer.new()
	p.visible = false
	p.anchors_preset = Control.PRESET_CENTER
	p.anchor_left = 0.5
	p.anchor_top = 0.5
	p.anchor_right = 0.5
	p.anchor_bottom = 0.5
	p.offset_left = -size_px.x * 0.5
	p.offset_top = -size_px.y * 0.5
	p.offset_right = size_px.x * 0.5
	p.offset_bottom = size_px.y * 0.5
	p.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(compact))
	ui_layer.add_child(p)
	return p


func _clear_children_now(parent_node: Node) -> void:
	for c in parent_node.get_children():
		parent_node.remove_child(c)
		c.queue_free()


func _build_ledger_modals() -> void:
	_build_toast_pill()
	_build_backpack_modal()
	_build_stall_modal()
	_build_shop_modal()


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
	ui_layer.add_child(_toast_pill)


func _build_backpack_modal() -> void:
	_backpack_panel = DraggablePanel.new()
	_backpack_panel.visible = false
	_backpack_panel.drag_handle_height = 44.0
	_backpack_panel.size = Vector2(368.0, 336.0)
	_backpack_panel.position = Vector2(876.0, 128.0)
	_backpack_panel.add_theme_stylebox_override("panel", RetroTownTheme.make_clean_panel_style(true))
	ui_layer.add_child(_backpack_panel)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 6)
	_backpack_panel.add_child(root)

	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_IGNORE
	header.add_theme_constant_override("separation", 8)
	root.add_child(header)

	var seal := RetroTownTheme.make_seal_badge("包袱", Vector2(36.0, 24.0))
	seal.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var seal_lbl := seal.get_child(0) as Label
	if seal_lbl:
		seal_lbl.add_theme_font_size_override("font_size", 11)
	header.add_child(seal)

	var title := Label.new()
	title.text = "随身竹筐"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	title.add_theme_font_size_override("font_size", 14)
	header.add_child(title)

	var close_x := RetroTownTheme.make_button("×", "wood")
	close_x.custom_minimum_size = Vector2(28.0, 24.0)
	close_x.pressed.connect(_close_modal_panel)
	header.add_child(close_x)

	_backpack_view = BackpackGridView.new()
	_backpack_view.tile_size = Vector2(52.0, 50.0)
	_backpack_view.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	root.add_child(_backpack_view)


func _populate_backpack_ui() -> void:
	if _backpack_view:
		_backpack_view.refresh()


func _build_stall_modal() -> void:
	_stall_panel = _create_centered_modal(Vector2(836.0, 452.0), false)
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_stall_panel.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)

	var seal := RetroTownTheme.make_seal_badge("摊位", Vector2(40.0, 28.0))
	header.add_child(seal)

	var title := Label.new()
	title.text = "摆摊上架"
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	title.add_theme_font_size_override("font_size", 17)
	header.add_child(title)

	var close_b := RetroTownTheme.make_button("关闭 [R]", "red")
	close_b.pressed.connect(_close_modal_panel)
	header.add_child(close_b)

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 18)
	root.add_child(split)

	# LEFT column: Reused minimalist BackpackGridView directly on paper (no extra nested card lines!)
	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)

	var l_head := Label.new()
	l_head.text = "随身竹筐"
	l_head.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	l_head.add_theme_font_size_override("font_size", 12)
	left_col.add_child(l_head)

	_stall_backpack_view = BackpackGridView.new()
	_stall_backpack_view.tile_size = Vector2(52.0, 50.0)
	_stall_backpack_view.inventory_updated.connect(_populate_stall_ui)
	left_col.add_child(_stall_backpack_view)

	# RIGHT column: Aligned 6x4 blanket canvas + compact pricing/rotation bar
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
	var bf_st := RetroTownTheme.make_subcard_style(Color(0.32, 0.22, 0.15, 0.96), RetroTownTheme.INK_DARK)
	bf_st.content_margin_left = 4
	bf_st.content_margin_right = 4
	bf_st.content_margin_top = 4
	bf_st.content_margin_bottom = 4
	board_frame.add_theme_stylebox_override("panel", bf_st)
	right_col.add_child(board_frame)

	_stall_grid_canvas = StallGridCanvas.new()
	_stall_grid_canvas.item_selected.connect(_on_stall_grid_item_selected)
	_stall_grid_canvas.placement_returned.connect(func(_uid: int) -> void: _populate_stall_ui())
	_stall_grid_canvas.grid_changed.connect(func() -> void: _populate_stall_ui())
	board_frame.add_child(_stall_grid_canvas)

	var price_card := PanelContainer.new()
	price_card.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	price_card.custom_minimum_size = Vector2(392.0, 0.0)
	price_card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())
	right_col.add_child(price_card)

	var pbar := HBoxContainer.new()
	pbar.add_theme_constant_override("separation", 6)
	price_card.add_child(pbar)

	_stall_sel_label = Label.new()
	_stall_sel_label.text = "点选毯上货物调价"
	_stall_sel_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stall_sel_label.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
	_stall_sel_label.add_theme_font_size_override("font_size", 12)
	pbar.add_child(_stall_sel_label)

	_stall_price_label = Label.new()
	_stall_price_label.text = ""
	_stall_price_label.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_stall_price_label.add_theme_font_size_override("font_size", 13)
	pbar.add_child(_stall_price_label)

	_stall_minus_btn = RetroTownTheme.make_button("-1", "wood")
	_stall_minus_btn.pressed.connect(func() -> void: _adjust_selected_stall_price(-1))
	pbar.add_child(_stall_minus_btn)

	_stall_plus_btn = RetroTownTheme.make_button("+1", "wood")
	_stall_plus_btn.pressed.connect(func() -> void: _adjust_selected_stall_price(1))
	pbar.add_child(_stall_plus_btn)

	_stall_rotate_btn = RetroTownTheme.make_button("旋转 [Space]", "wood")
	_stall_rotate_btn.pressed.connect(func() -> void:
		if _stall_grid_canvas:
			_stall_grid_canvas.toggle_rotation()
			_update_stall_rotate_btn_label()
	)
	pbar.add_child(_stall_rotate_btn)

	_stall_return_btn = RetroTownTheme.make_button("退回", "wood")
	_stall_return_btn.pressed.connect(func() -> void:
		if _selected_stall_uid > 0 and GameSession.return_stall_placement_to_inventory(_selected_stall_uid):
			_selected_stall_uid = -1
			_populate_stall_ui()
	)
	pbar.add_child(_stall_return_btn)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	var hint := Label.new()
	hint.text = "短按 [R] 管摊 · 长按 [R] 收摊"
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	hint.add_theme_font_size_override("font_size", 12)
	footer.add_child(hint)

	var done_btn := RetroTownTheme.make_button("完成", "green")
	done_btn.pressed.connect(_close_modal_panel)
	footer.add_child(done_btn)


func _on_stall_grid_item_selected(item_id: String, uid: int) -> void:
	_selected_stall_item_id = item_id
	_selected_stall_uid = uid
	_update_stall_selection_bar()


func _adjust_selected_stall_price(delta_p: int) -> void:
	if _selected_stall_item_id.is_empty():
		return
	var cur := GameSession.stall.get_item_price(_selected_stall_item_id)
	if cur <= 0:
		return
	GameSession.stall.set_item_price(_selected_stall_item_id, maxi(1, cur + delta_p))
	EventBus.stall_changed.emit()


func _update_stall_rotate_btn_label() -> void:
	if _stall_rotate_btn and _stall_grid_canvas:
		_stall_rotate_btn.text = "旋转%s" % ("(已转)" if _stall_grid_canvas.drag_rotated else "")


func _update_stall_selection_bar() -> void:
	if _stall_sel_label == null:
		return
	_update_stall_rotate_btn_label()
	if _selected_stall_item_id.is_empty() or GameSession.stall.get_item_price(_selected_stall_item_id) <= 0:
		if not GameSession.stall.placements.is_empty():
			var first: Dictionary = GameSession.stall.placements[0]
			_selected_stall_uid = int(first.get("uid", -1))
			_selected_stall_item_id = str(first.get("item_id", ""))
			if _stall_grid_canvas:
				_stall_grid_canvas.selected_uid = _selected_stall_uid
				_stall_grid_canvas.selected_item_id = _selected_stall_item_id
		else:
			_selected_stall_uid = -1
			_selected_stall_item_id = ""
			_stall_sel_label.text = "拖左侧货物上毯"
			_stall_price_label.text = ""
			_stall_minus_btn.disabled = true
			_stall_plus_btn.disabled = true
			_stall_return_btn.disabled = true
			return

	var info := DataRegistry.get_item(_selected_stall_item_id)
	var price := GameSession.stall.get_item_price(_selected_stall_item_id)
	var base_sell := int(info.get("base_sell_price", 10))
	_stall_sel_label.text = "%s(参¥%d)" % [str(info.get("name", _selected_stall_item_id)), base_sell]
	_stall_price_label.text = "¥%d" % price
	_stall_minus_btn.disabled = false
	_stall_plus_btn.disabled = false
	_stall_return_btn.disabled = (_selected_stall_uid <= 0)


func _populate_stall_ui() -> void:
	if _stall_backpack_view:
		_stall_backpack_view.refresh()
	if _stall_grid_canvas:
		_stall_grid_canvas.queue_redraw()
	_update_stall_selection_bar()


func _build_shop_modal() -> void:
	_shop_panel = _create_centered_modal(Vector2(760.0, 490.0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_shop_panel.add_child(root)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 10)
	root.add_child(header)
	header.add_child(RetroTownTheme.make_seal_badge("供销", Vector2(44.0, 32.0)))

	_shop_title_lbl = Label.new()
	_shop_title_lbl.text = "供销社批发部 · 进货补给"
	_shop_title_lbl.add_theme_color_override("font_color", RetroTownTheme.SEAL_RED)
	_shop_title_lbl.add_theme_font_size_override("font_size", 18)
	header.add_child(_shop_title_lbl)

	_shop_cash_lbl = Label.new()
	_shop_cash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shop_cash_lbl.add_theme_color_override("font_color", RetroTownTheme.COOP_GREEN)
	_shop_cash_lbl.add_theme_font_size_override("font_size", 15)
	header.add_child(_shop_cash_lbl)

	root.add_child(HSeparator.new())

	_shop_list_box = VBoxContainer.new()
	_shop_list_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_shop_list_box.add_theme_constant_override("separation", 7)
	root.add_child(_shop_list_box)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_shop_feedback_lbl = Label.new()
	_shop_feedback_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_feedback_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
	_shop_feedback_lbl.add_theme_font_size_override("font_size", 13)
	footer.add_child(_shop_feedback_lbl)

	var close_b := RetroTownTheme.make_button("离开柜台 [E / Esc]", "wood")
	close_b.pressed.connect(_close_modal_panel)
	footer.add_child(close_b)


func _populate_shop_ui() -> void:
	_clear_children_now(_shop_list_box)
	_shop_cash_lbl.text = "现有本金：¥%d" % GameSession.cash

	for item_id in WHOLESALE_IDS:
		var info := DataRegistry.get_item(item_id)
		if info.is_empty():
			continue
		var buy_p := int(info.get("buy_price", 10))
		var sell_p := int(info.get("base_sell_price", 12))
		var in_bag := GameSession.inventory.count_item(item_id)
		var sz := GameSession.get_item_stall_size(item_id)

		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", RetroTownTheme.make_subcard_style())

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 10)
		card.add_child(hbox)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(30.0, 30.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = _get_item_icon(item_id)
		hbox.add_child(ico)

		var name_lbl := Label.new()
		name_lbl.text = "%s (%d×%d)" % [str(info.get("name", item_id)), sz.x, sz.y]
		name_lbl.custom_minimum_size = Vector2(128, 0)
		name_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_DARK)
		name_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(name_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "进价 ¥%d · 参卖 ¥%d · 已有 %d" % [buy_p, sell_p, in_bag]
		price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price_lbl.add_theme_color_override("font_color", RetroTownTheme.INK_MUTED)
		price_lbl.add_theme_font_size_override("font_size", 13)
		hbox.add_child(price_lbl)

		var cap_id: String = str(item_id)
		var b1 := RetroTownTheme.make_button("进货 +1 (¥%d)" % buy_p, "wood")
		b1.pressed.connect(func() -> void: _buy_wholesale(cap_id, 1))
		hbox.add_child(b1)

		var b3 := RetroTownTheme.make_button("进货 +3 (¥%d)" % (buy_p * 3), "red")
		b3.pressed.connect(func() -> void: _buy_wholesale(cap_id, 3))
		hbox.add_child(b3)

		_shop_list_box.add_child(card)


func _buy_wholesale(item_id: String, qty: int) -> void:
	var res := GameSession.buy_shop_item(item_id, qty)
	if bool(res.get("ok", false)):
		_shop_feedback_lbl.text = "进货成功：%s ×%d，花费 ¥%d" % [str(res.get("name", item_id)), qty, int(res.get("cost", 0))]
	else:
		_shop_feedback_lbl.text = "进货失败：%s" % str(res.get("reason", ""))
	_populate_shop_ui()


# ==============================================================================
# Lighting, Environment & Verification Capture
# ==============================================================================

func _apply_mood(evening: bool, immediate: bool) -> void:
	is_evening = evening
	var target_tint := Color(0.56, 0.54, 0.72, 1.0) if evening else Color(1.0, 0.985, 0.95, 1.0)
	var glow_alpha := 0.88 if evening else 0.0
	var dusk_val := 1.0 if evening else 0.0
	hud_time_label.text = "1998·秋 傍晚" if evening else "1998·秋 午后"

	if _mood_tween:
		_mood_tween.kill()

	if immediate:
		canvas_modulate.color = target_tint
		for g in _lamp_glows:
			g.modulate.a = glow_alpha
		if water_rect.material is ShaderMaterial:
			(water_rect.material as ShaderMaterial).set_shader_parameter("dusk_mix", dusk_val)
		return

	_mood_tween = create_tween().set_parallel(true)
	_mood_tween.tween_property(canvas_modulate, "color", target_tint, 0.55).set_trans(Tween.TRANS_SINE)
	for g in _lamp_glows:
		_mood_tween.tween_property(g, "modulate:a", glow_alpha, 0.55)
	if water_rect.material is ShaderMaterial:
		_mood_tween.tween_method(
			func(v: float) -> void:
				(water_rect.material as ShaderMaterial).set_shader_parameter("dusk_mix", v),
			1.0 - dusk_val,
			dusk_val,
			0.55
		)


func _setup_procedural_shadows_and_glows() -> void:
	var sh_img := Image.create(64, 32, false, Image.FORMAT_RGBA8)
	for y in range(32):
		for x in range(64):
			var nx := (float(x) - 31.5) / 30.0
			var ny := (float(y) - 15.5) / 14.0
			var r2 := nx * nx + ny * ny
			var a := clampf((1.0 - r2) * 0.42, 0.0, 0.42)
			sh_img.set_pixel(x, y, Color(0.16, 0.12, 0.09, a))
	var sh_tex := ImageTexture.create_from_image(sh_img)

	for holder in get_tree().get_nodes_in_group("cast_shadow"):
		var s := Sprite2D.new()
		s.texture = sh_tex
		s.z_index = -1
		s.position = holder.get_meta("shadow_offset", Vector2(0, 0))
		s.scale = holder.get_meta("shadow_scale", Vector2(1.0, 1.0))
		holder.add_child(s)

	var gl_img := Image.create(128, 128, false, Image.FORMAT_RGBA8)
	for y in range(128):
		for x in range(128):
			var dx := (float(x) - 63.5) / 62.0
			var dy := (float(y) - 63.5) / 62.0
			var dist := sqrt(dx * dx + dy * dy)
			var a := pow(clampf(1.0 - dist, 0.0, 1.0), 1.8) * 0.85
			gl_img.set_pixel(x, y, Color(1.0, 0.80, 0.36, a))
	var gl_tex := ImageTexture.create_from_image(gl_img)

	var mat := CanvasItemMaterial.new()
	mat.blend_mode = CanvasItemMaterial.BLEND_MODE_ADD

	for shop in get_tree().get_nodes_in_group("shop_glow_anchor"):
		var g := Sprite2D.new()
		g.texture = gl_tex
		g.material = mat
		g.position = shop.get_meta("glow_pos", Vector2(0, -80))
		g.scale = shop.get_meta("glow_scale", Vector2(3.2, 2.0))
		g.z_index = 2
		g.modulate = Color(1.0, 0.90, 0.65, 0.0)
		shop.add_child(g)
		_lamp_glows.append(g)


func _find_slot_with(item_id: String) -> int:
	for i in range(GameSession.inventory.capacity):
		if str(GameSession.inventory.get_slot(i).get("item_id", "")) == item_id:
			return i
	return -1


func _run_screenshot_capture() -> void:
	var out_dir := "/Users/zhangcong/.gemini/antigravity/brain/5f205643-6899-4754-b338-e9244d0dc13c/scratch/demo_v6_review"
	DirAccess.make_dir_recursive_absolute(out_dir)

	var bldgs_node := ysort_world.get_node_or_null("Buildings")
	var bldg_count := bldgs_node.get_child_count() if bldgs_node else 0
	var npcs := _get_all_npcs()
	assert(bldg_count >= 50, "Expected tight wall-to-wall 10x town with >= 50 buildings, got %d" % bldg_count)
	assert(npcs.size() >= 10, "Expected active crowd flow NPCs, got %d" % npcs.size())
	assert(player.collision_layer == 4 and player.collision_mask == 1, "Player must NOT push Layer-2 NPCs")

	# 1. Zoomed-out overview showing wall-to-wall 5-row town, worn asphalt roads, red-brick sidewalks & organic grass
	_apply_mood(false, true)
	var orig_zoom := camera.zoom
	var orig_pos := player.global_position
	camera.position_smoothing_enabled = false
	camera.zoom = Vector2(0.18, 0.175)
	player.global_position = Vector2(3520.0, 2048.0)
	camera.reset_smoothing()
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/01_town_overview_v6.png")

	# 2. Central Crossroads sidewalk + worn asphalt road + NPC detour around blocking player + vertical walking
	camera.zoom = orig_zoom
	player.global_position = Vector2(3280.0, 2402.0)
	camera.reset_smoothing()
	var test_npc: Npc2D = npcs[0]
	test_npc.global_position = Vector2(3140.0, 2402.0)
	var detour_route := PackedVector2Array([Vector2(3140.0, 2402.0), Vector2(3440.0, 2402.0), Vector2(3530.0, 2402.0), Vector2(3530.0, 2900.0)])
	test_npc.start_trip(detour_route, "b_coop", "b_r5_e1", false)
	test_npc.state = Npc2D.State.WALKING_ROUTE
	test_npc.modulate.a = 1.0
	for _f in range(36):
		await get_tree().physics_frame
	# Assert NPC smoothly steered laterally around blocking player (or stayed unpushed on its path)
	var y_dev := absf(test_npc.global_position.y - 2402.0)
	assert(y_dev > 4.0 or test_npc.global_position.distance_to(player.global_position) > 34.0, "NPC should steer smoothly around stationary player")
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/02_street_sidewalk_road_and_npcs.png")

	# 3. Clean minimalist low-line backpack
	_open_modal_panel("backpack")
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/03_clean_minimal_backpack.png")
	_close_modal_panel()

	# 4a. Press R -> mouse-drag placement preview on ASPHALT ROAD must show RED blocked & refuse confirming
	handle_r_press()
	assert(_placing_blanket and not _blanket_placed and _active_panel.is_empty(), "R must enter drag-preview mode first, NOT jump straight into stocking UI")
	handle_r_release()
	var road_pos := Vector2(3280.0, 2555.0)
	assert(not confirm_blanket_placement_at(road_pos), "Worn asphalt road must reject stall placement")
	assert(_placing_blanket and _active_panel.is_empty(), "Rejected click must stay in placement mode")
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/04a_placement_preview_road_blocked.png")

	# 4b. Drag onto STOREFRONT RED-BRICK SIDEWALK -> GREEN valid ghost
	if _toast_pill:
		_toast_pill.visible = false
	var sidewalk_pos := Vector2(3280.0, 2402.0)
	update_blanket_preview_at(sidewalk_pos)
	assert(_preview_valid, "Storefront red-brick sidewalk must allow stall placement")
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/04b_placement_preview_sidewalk_valid.png")

	# 5. Confirm placement on valid sidewalk -> opens blanket AND enters clean stocking UI reusing backpack on LEFT
	assert(confirm_blanket_placement_at(sidewalk_pos), "Confirming valid sidewalk spot must deploy stall")
	assert(_blanket_placed and GameSession.stall.is_open and _active_panel == "stall", "Confirming must open stall & stocking UI")

	var cab_slot := _find_slot_with("cabbage")
	var ban_slot := _find_slot_with("banana")
	var app_slot := _find_slot_with("apple")
	var pear_slot := _find_slot_with("pear")
	assert(not GameSession.place_inventory_item_on_stall_grid(cab_slot, 0, 0, 2, 2).is_empty())
	assert(not GameSession.place_inventory_item_on_stall_grid(ban_slot, 2, 0, 2, 1).is_empty())
	assert(not GameSession.place_inventory_item_on_stall_grid(app_slot, 4, 1, 1, 1).is_empty())
	assert(not GameSession.place_inventory_item_on_stall_grid(pear_slot, 3, 2, 1, 1).is_empty())
	EventBus.stall_changed.emit()

	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/05_confirmed_stall_reuses_clean_backpack.png")
	_close_modal_panel()

	# 6. South Canal bank + organic non-repeating grass with soft painterly edges
	player.global_position = Vector2(3530.0, 3260.0)
	camera.reset_smoothing()
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/06_grass_and_south_canal_edges.png")

	player.global_position = orig_pos
	_pack_up_and_clear_blanket()
	print("V6_OVERHAUL_VERIFIED cash=%d bldgs=%d crowd=%d" % [GameSession.cash, bldg_count, _get_all_npcs().size()])
	get_tree().quit(0)
