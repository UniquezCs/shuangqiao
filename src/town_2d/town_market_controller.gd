class_name TownMarketController
extends Node2D
## Controller for the main 1990s Shuangqiao Town market map (world interactions, crowd flow, stall placement, lighting).

const RetroTownTheme := preload("res://src/ui/retro_town_theme.gd")
const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")
const TownWorldBuilder := preload("res://src/town_2d/town_world_builder.gd")
const CrowdManager := preload("res://src/town_2d/crowd_manager.gd")
const TownWorldWidgets := preload("res://src/town_2d/town_world_widgets.gd")
const Inspector2D := preload("res://src/town_2d/inspector_2d.gd")
const RainWeatherLayer := preload("res://src/town_2d/rain_weather_layer.gd")

const SHOUT_COOLDOWN_SEC: float = 4.5
const SHOUT_RADIUS_PX: float = 240.0
const HOME_GATE_POS := Vector2(382.0, 860.0)
const HOLD_PACKUP_SEC: float = 0.60
const PACKUP_BASE_SEC: float = 0.35
const PACKUP_PER_ITEM_SEC: float = 0.22
const PACKUP_MAX_SEC: float = 2.80
const FINE_AMOUNT: int = 10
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
var _ui_active_panel: String = ""
var _ui_dialogue_open: bool = false
var _ui_blocked: bool = false
var _blanket_placed: bool = false
var _placing_blanket: bool = false
var _preview_valid: bool = false
var _preview_reason: String = ""
var _mood_tween: Tween = null
var _shout_cooldown: float = 0.0
var _shout_bubble_timer: float = 0.0
var _r_hold_active: bool = false
var _r_hold_elapsed: float = 0.0
var _r_hold_consumed: bool = false
var _rng := RandomNumberGenerator.new()
var _lamp_glows: Array[Sprite2D] = []

var _last_district: String = ""
var _last_shout_display_sec: float = -1.0
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO

var _crowd_manager: CrowdManager = null
var _inspector: Inspector2D = null
var _weather_layer: RainWeatherLayer = null
var _active_haggle_npc: Npc2D = null
var _curfew_warned_day: int = -1
var _warned_2130_day: int = -1
var _triggered_curfew_day: int = -1
var _portal_grace_timer: float = 0.50
var _portal_leaving: bool = false
var _last_clock_minute: int = -1
var _hold_packup_ring: TownWorldWidgets.HoldPackupRing = null
var _blanket_preview: TownWorldWidgets.BlanketPlacementPreview = null
var _player_shout_pill: PanelContainer = null
var _player_shout_label: Label = null
var _fish_overlay: Node2D = null
var _fishing_cast_active: bool = false
var _fishing_cast_timer: float = 0.0
var _fishing_bobber_pos: Vector2 = Vector2.ZERO
var _fishing_pending_payload: Dictionary = {}


class CanalFishOverlay:
	extends Node2D
	var player_pos: Vector2 = Vector2.ZERO
	var fishing_active: bool = false
	var bobber_pos: Vector2 = Vector2.ZERO
	var cast_timer: float = 0.0

	func _draw() -> void:
		if not fishing_active:
			return
		var rod_tip := player_pos + Vector2(8.0, -36.0)
		draw_line(rod_tip, bobber_pos, Color(0.94, 0.90, 0.80, 0.88), 1.5)
		var ripple_r := 6.0 + fmod(cast_timer * 26.0, 18.0)
		draw_arc(bobber_pos, ripple_r, 0.0, TAU, 24, Color(0.88, 0.96, 0.99, 0.75), 1.5)
		draw_circle(bobber_pos + Vector2(0.0, -2.0), 4.5, Color(0.92, 0.22, 0.16, 1.0))
		draw_circle(bobber_pos + Vector2(0.0, 1.5), 3.5, Color(0.98, 0.98, 0.96, 1.0))

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var colliders_root: StaticBody2D = $CanalAndWorldColliders
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D
@onready var water_rect: ColorRect = $WaterOverlay
@onready var blanket_stall: BlanketStall2D = $YSortWorld/BlanketStall


func _ready() -> void:
	_rng.randomize()
	TownWorldBuilder.build(self, ysort_world, colliders_root, water_rect, player)
	_setup_procedural_shadows_and_glows()
	_build_player_shout_bubble()
	_build_hold_packup_ring()
	if ysort_world:
		_blanket_preview = TownWorldWidgets.BlanketPlacementPreview.new()
		ysort_world.add_child(_blanket_preview)
	_setup_crowd_manager()
	_setup_inspector()
	_setup_weather_layer()
	_setup_home_portal()
	_setup_canal_fish_overlay()
	_apply_entry_spawn()
	_connect_signals()
	AudioManager.play_bgm("town_market", 0.5)

	if blanket_stall:
		blanket_stall.visible = false
	_apply_mood(GameSession.clock.is_evening_lamps_on(), true)
	_emit_district_if_changed()
	EventBus.shout_cooldown_changed.emit(0.0)
	_sync_stall_visuals()


func _connect_signals() -> void:
	EventBus.stall_changed.connect(_sync_stall_visuals)
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.weather_changed.connect(_on_weather_changed)
	EventBus.haggle_choice_submitted.connect(_on_haggle_choice_submitted)


func _setup_weather_layer() -> void:
	_weather_layer = RainWeatherLayer.new()
	_weather_layer.name = "RainWeatherLayer"
	_weather_layer.layer = 5
	add_child(_weather_layer)
	_on_weather_changed(GameSession.get_current_weather())


func _on_weather_changed(weather: String) -> void:
	var rainy := (weather == "rain")
	if _weather_layer != null:
		_weather_layer.set_rain(rainy)
	AudioManager.set_ambient("rain" if rainy else "")


func _setup_home_portal() -> void:
	var portal := Area2D.new()
	portal.name = "HomePortal"
	portal.position = HOME_GATE_POS
	portal.collision_layer = 1
	portal.collision_mask = 0
	portal.set_meta("interact_id", "home_portal")
	var col := CollisionShape2D.new()
	var csh := CircleShape2D.new()
	csh.radius = 78.0
	col.shape = csh
	portal.add_child(col)
	add_child(portal)

	var edge := Area2D.new()
	edge.name = "HomeEdgeTrigger"
	edge.position = Vector2(354.0, 815.0)
	edge.collision_layer = 0
	edge.collision_mask = 4
	var ecol := CollisionShape2D.new()
	var esh := RectangleShape2D.new()
	esh.size = Vector2(28.0, 148.0)
	ecol.shape = esh
	edge.add_child(ecol)
	edge.body_entered.connect(_on_home_edge_entered)
	add_child(edge)

	var sign_panel := PanelContainer.new()
	sign_panel.name = "HomeGateSign"
	sign_panel.position = Vector2(362.0, 728.0)
	sign_panel.z_index = 4
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.24, 0.17, 0.11, 0.90)
	sb.border_width_left = 1
	sb.border_width_top = 1
	sb.border_width_right = 1
	sb.border_width_bottom = 1
	sb.border_color = Color(0.84, 0.72, 0.50, 0.85)
	sb.corner_radius_top_left = 4
	sb.corner_radius_top_right = 4
	sb.corner_radius_bottom_left = 4
	sb.corner_radius_bottom_right = 4
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 3
	sb.content_margin_bottom = 3
	sign_panel.add_theme_stylebox_override("panel", sb)
	var slbl := Label.new()
	slbl.text = "← 往小院菜地"
	slbl.add_theme_color_override("font_color", Color(0.99, 0.94, 0.82, 1.0))
	slbl.add_theme_font_size_override("font_size", 11)
	sign_panel.add_child(slbl)
	add_child(sign_panel)


func _on_home_edge_entered(body: Node2D) -> void:
	if _portal_leaving or _portal_grace_timer > 0.0 or _ui_dialogue_open or _ui_blocked or not _ui_active_panel.is_empty():
		return
	if body == player:
		_portal_leaving = true
		call_deferred("_leave_to_home_yard")


func _leave_to_home_yard() -> void:
	if _blanket_placed:
		pack_up_and_clear_blanket()
	EventBus.scene_change_requested.emit("home_yard", "from_town")


func _apply_entry_spawn() -> void:
	_portal_grace_timer = 0.50
	_portal_leaving = false
	if player == null:
		return
	if GameSession.current_spawn_id == "from_home":
		player.global_position = Vector2(452.0, 815.0)
		player.reset_physics_interpolation()
		player.facing_dir = "right"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"
	elif GameSession.current_spawn_id == "from_brick_yard":
		var fb := TownLayoutData.get_building("b_factory_gate")
		var spawn_pos: Vector2 = fb.get("door_pos", Vector2(1800.0, 1280.0)) + Vector2(0.0, 28.0)
		player.global_position = spawn_pos
		player.reset_physics_interpolation()
		player.facing_dir = "down"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _on_ui_state_changed(active_panel: String, dialogue_open: bool, blocks_movement: bool) -> void:
	var was_stall_open := (_ui_active_panel == "stall")
	_ui_active_panel = active_panel
	_ui_dialogue_open = dialogue_open
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if _placing_blanket and (dialogue_open or blocks_movement or not active_panel.is_empty()):
		cancel_blanket_placement()
	if _r_hold_active and (dialogue_open or ((blocks_movement or not active_panel.is_empty()) and active_panel != "stall")):
		_r_hold_active = false
		_r_hold_elapsed = 0.0
		_r_hold_consumed = false
		if _hold_packup_ring:
			_hold_packup_ring.visible = false
	if was_stall_open and active_panel != "stall":
		if (_blanket_placed or GameSession.stall.is_open) and GameSession.stall.total_stock() <= 0:
			pack_up_and_clear_blanket()
			EventBus.toast_requested.emit("摊位未放货，已自动收起摊布", Color.WHITE)
	if dialogue_open or blocks_movement or not active_panel.is_empty():
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _setup_crowd_manager() -> void:
	_crowd_manager = CrowdManager.new()
	_crowd_manager.name = "CrowdManager"
	_crowd_manager.npc_spawned.connect(_on_crowd_npc_spawned)
	add_child(_crowd_manager)
	_crowd_manager.setup(ysort_world, player)


func _on_crowd_npc_spawned(npc: Npc2D) -> void:
	if not npc.trade_clicked.is_connected(_on_npc_trade_clicked):
		npc.trade_clicked.connect(_on_npc_trade_clicked)


func get_all_npcs() -> Array[Npc2D]:
	if _crowd_manager == null:
		return []
	return _crowd_manager.get_active_npcs()


func _setup_inspector() -> void:
	if ysort_world == null:
		return
	_inspector = Inspector2D.new()
	_inspector.name = "Inspector2D"
	ysort_world.add_child(_inspector)
	var sf: SpriteFrames = null
	if ResourceLoader.exists("res://assets/sprites_2d/npcs/inspector_sprite_frames.tres"):
		sf = load("res://assets/sprites_2d/npcs/inspector_sprite_frames.tres") as SpriteFrames
	var sh_img := Image.create(32, 16, false, Image.FORMAT_RGBA8)
	for y in range(16):
		for x in range(32):
			var nx := (float(x) - 15.5) / 14.5
			var ny := (float(y) - 7.5) / 6.5
			var r2 := nx * nx + ny * ny
			var a := clampf((1.0 - r2) * 0.42, 0.0, 0.42)
			sh_img.set_pixel(x, y, Color(0.14, 0.11, 0.08, a))
	var sh_tex := ImageTexture.create_from_image(sh_img)
	_inspector.setup_visuals(sf, sh_tex)
	_inspector.set_player_ref(player)
	_inspector.set_stall_state(_blanket_placed, blanket_stall.global_position if blanket_stall else Vector2.ZERO)
	_inspector.spotted_stall.connect(_on_inspector_spotted_stall)
	_inspector.caught_player.connect(_on_inspector_caught_player)
	_inspector.chase_ended_escaped.connect(_on_inspector_chase_escaped)
	var focus := player.global_position if player else TownLayoutData.PLAYER_START_POS
	_inspector.spawn_from_random_shop(focus)


func get_inspector() -> Inspector2D:
	return _inspector


func spawn_inspector_near_player() -> void:
	if _inspector == null:
		return
	var focus := player.global_position if player else TownLayoutData.PLAYER_START_POS
	_inspector.spawn_from_random_shop(focus)


func _on_inspector_spotted_stall(_insp: Inspector2D) -> void:
	EventBus.toast_requested.emit("城管巡查发现占道摆摊！长按 [R] 收摊，按住 [Shift] 快跑！", Color.WHITE)


func _on_inspector_caught_player(_insp: Inspector2D) -> void:
	var fine := mini(GameSession.cash, FINE_AMOUNT)
	if fine > 0:
		GameSession.spend_cash(fine)
		GameSession.economy.record_fine(fine)
	if _blanket_placed:
		pack_up_and_clear_blanket()
	if _ui_active_panel == "stall" or _ui_active_panel == "haggle":
		EventBus.modal_requested.emit("")
	EventBus.toast_requested.emit("被城管查处占道摆摊！罚款 ¥%d，摊位已收起" % fine, Color.WHITE)
	_spawn_floating_profit("-¥%d 城管罚款" % fine, Color(0.95, 0.28, 0.22, 1.0))


func _on_inspector_chase_escaped(_insp: Inspector2D) -> void:
	GameSession.economy.lifetime_inspector_escapes += 1
	EventBus.toast_requested.emit("成功甩开城管巡查！", Color.WHITE)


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
	_hold_packup_ring = TownWorldWidgets.HoldPackupRing.new()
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


func _current_district_name() -> String:
	if player == null:
		return "双桥老街"
	var p := player.global_position
	if p.y < 940.0:
		return "北大街"
	if p.y < 1880.0:
		return "新村北街"
	if p.y < 2800.0:
		return "中心中街"
	if p.y < 3680.0:
		return "双桥老街"
	if p.y < 4120.0:
		return "双桥头"
	return "河南"


func _emit_district_if_changed() -> void:
	var dist := _current_district_name()
	if dist != _last_district:
		_last_district = dist
		EventBus.district_changed.emit(dist)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)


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
	if _inspector:
		_inspector.set_stall_state(_blanket_placed, blanket_stall.global_position if _blanket_placed else Vector2.ZERO)


func _on_npc_trade_clicked(npc: Npc2D) -> void:
	if _ui_dialogue_open or _ui_blocked or not _ui_active_panel.is_empty() or _placing_blanket:
		return
	if not npc.has_pending_trade() or not _blanket_placed or player == null:
		return
	if player.global_position.distance_to(blanket_stall.global_position) > 210.0:
		EventBus.toast_requested.emit("请走回地摊旁再按 [E] 成交或 [F] 拒绝！", Color.WHITE)
		return
	_accept_npc_trade(npc)


func _find_nearest_pending_npc() -> Npc2D:
	var best: Npc2D = null
	var min_d2 := INF
	var min_left := INF
	var ref_pos := player.global_position if player else (blanket_stall.global_position if blanket_stall else Vector2.ZERO)
	for npc in get_all_npcs():
		if npc.has_pending_trade():
			var d2 := ref_pos.distance_squared_to(npc.global_position)
			var left := npc.get_remaining_patience()
			if d2 < min_d2 - 0.5 or (absf(d2 - min_d2) <= 0.5 and left < min_left):
				min_d2 = d2
				min_left = left
				best = npc
	return best


func _process(delta: float) -> void:
	if _portal_grace_timer > 0.0:
		_portal_grace_timer = maxf(0.0, _portal_grace_timer - delta)

	if not _ui_dialogue_open and not _ui_blocked and _ui_active_panel.is_empty():
		var reached_end := GameSession.clock.tick(delta)
		var cur_min := int(floor(GameSession.clock.minute_of_day))
		if cur_min != _last_clock_minute:
			_last_clock_minute = cur_min
			EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
		var should_evening := GameSession.clock.is_evening_lamps_on()
		if should_evening != is_evening:
			_apply_mood(should_evening, false)
		elif _mood_tween == null or not _mood_tween.is_running():
			if canvas_modulate:
				canvas_modulate.color = GameSession.clock.get_ambient_color()
		if GameSession.clock.minute_of_day >= 1290.0 and _warned_2130_day != GameSession.clock.day and not reached_end:
			_warned_2130_day = GameSession.clock.day
			EventBus.toast_requested.emit("已近晚间九点半，十点前请记得出西门回小院！", Color(1.0, 0.88, 0.62, 1.0))
		if reached_end and _triggered_curfew_day != GameSession.clock.day:
			_triggered_curfew_day = GameSession.clock.day
			EventBus.curfew_triggered.emit(true)

	if _shout_cooldown > 0.0:
		_shout_cooldown = maxf(0.0, _shout_cooldown - delta)
		var display_sec := ceilf(_shout_cooldown) if _shout_cooldown > 0.0 else 0.0
		if display_sec != _last_shout_display_sec:
			_last_shout_display_sec = display_sec
			EventBus.shout_cooldown_changed.emit(_shout_cooldown)

	if _shout_bubble_timer > 0.0 and _player_shout_pill:
		_shout_bubble_timer -= delta
		_player_shout_pill.reset_size()
		_player_shout_pill.position = Vector2(-_player_shout_pill.size.x * 0.5, -148.0)
		if _shout_bubble_timer <= 0.0:
			_player_shout_pill.visible = false

	update_r_hold(delta)
	_emit_district_if_changed()

	if _placing_blanket:
		update_blanket_preview_at(get_global_mouse_position())

	if _fishing_cast_active and player:
		_fishing_cast_timer += delta
		if _fish_overlay:
			_fish_overlay.player_pos = player.global_position
			_fish_overlay.fishing_active = true
			_fish_overlay.bobber_pos = _fishing_bobber_pos
			_fish_overlay.cast_timer = _fishing_cast_timer
			_fish_overlay.queue_redraw()
		if _fishing_cast_timer >= 0.42:
			_fishing_cast_active = false
			if _fish_overlay:
				_fish_overlay.fishing_active = false
				_fish_overlay.queue_redraw()
			AudioManager.play_sfx("splash", -4.0)
			EventBus.fishing_minigame_requested.emit(_fishing_pending_payload)

	if _ui_dialogue_open or _ui_blocked or not _ui_active_panel.is_empty():
		_emit_prompt_if_changed(false, "", Vector2.ZERO)
		return

	if player and camera:
		var target: Node = player.call("get_nearest_interactable")
		if target != null and target.has_meta("interact_id"):
			var iid := str(target.get_meta("interact_id", ""))
			if iid in ["coop", "grocery", "lottery", "home_portal", "factory", "noodle_shop"]:
				var prompt_txt := "[E] 进货"
				if iid == "lottery":
					prompt_txt = "[E] 彩票 ¥2"
				elif iid == "home_portal":
					prompt_txt = "[E] 出西门回小院菜地"
				elif iid == "factory":
					prompt_txt = "[E] 进纺织厂扩建工地（搬砖打工）"
				elif iid == "noodle_shop":
					prompt_txt = "[E] 双桥面馆 · 鲜货收购/肉包"
				var screen_pos: Vector2 = get_viewport().get_canvas_transform() * (target as Node2D).global_position
				_emit_prompt_if_changed(true, prompt_txt, screen_pos)
				return
		if _is_near_canal_bank() and GameSession.inventory.count_item("fishing_rod") > 0:
			var spos: Vector2 = get_viewport().get_canvas_transform() * player.global_position
			_emit_prompt_if_changed(true, "[E / 右键] 在古运河甩竿钓鱼 (-6体力)", spos)
			return
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _unhandled_input(event: InputEvent) -> void:
	var ui_modal_blocking := _ui_dialogue_open or _ui_blocked or not _ui_active_panel.is_empty()

	if event.is_action_pressed("cancel") and _placing_blanket and not ui_modal_blocking:
		cancel_blanket_placement()
		get_viewport().set_input_as_handled()
		return

	if _placing_blanket and not ui_modal_blocking:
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

	var can_manage_stall := not _ui_dialogue_open and ((_ui_active_panel.is_empty() and not _ui_blocked) or _ui_active_panel == "stall")

	# R press vs long-press R lifecycle (also works while stall modal is open)
	if event.is_action_pressed("manage_stall") and not event.is_echo():
		if can_manage_stall:
			handle_r_press()
			get_viewport().set_input_as_handled()
		return
	if event.is_action_released("manage_stall"):
		if _r_hold_active or (_blanket_placed and can_manage_stall):
			handle_r_release()
			get_viewport().set_input_as_handled()
		return

	if ui_modal_blocking:
		return

	# C: Independent Sit / Stand toggle keeping exact current facing direction
	if event.is_action_pressed("toggle_sit"):
		_handle_toggle_sit_hotkey()
		get_viewport().set_input_as_handled()
		return

	# Q: Shout / Hawker attraction
	if event.is_action_pressed("shout_hawk"):
		_handle_shout_hawk()
		get_viewport().set_input_as_handled()
		return

	# F: Instant Reject pending customer offer (nearest)
	if event.is_action_pressed("reject_trade"):
		var pending_npc := _find_nearest_pending_npc()
		if _blanket_placed and pending_npc != null and player and player.global_position.distance_to(blanket_stall.global_position) <= 210.0:
			_reject_npc_trade(pending_npc)
			get_viewport().set_input_as_handled()
			return

	# E: Instant Accept pending customer offer OR world interact
	if event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		_try_interact()
		return

	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_T:
			_apply_mood(not is_evening, false)
			get_viewport().set_input_as_handled()


# ==============================================================================
# R Tap / Mouse-Drag Placement / Hold-R Pack-up Lifecycle
# ==============================================================================

func begin_blanket_placement() -> void:
	if _blanket_placed:
		return
	if not _ui_active_panel.is_empty():
		EventBus.modal_requested.emit("")
	_placing_blanket = true
	if _blanket_preview:
		_blanket_preview.visible = true
	update_blanket_preview_at(get_global_mouse_position())


func cancel_blanket_placement() -> void:
	_placing_blanket = false
	if _blanket_preview:
		_blanket_preview.visible = false
	EventBus.toast_requested.emit("", Color.WHITE)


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
		EventBus.toast_requested.emit(_preview_reason if not _preview_reason.is_empty() else "此处不能摆摊！", Color.WHITE)
		return false
	if blanket_stall == null:
		return false

	_placing_blanket = false
	if _blanket_preview:
		_blanket_preview.visible = false
	EventBus.toast_requested.emit("", Color.WHITE)
	blanket_stall.global_position = world_pos
	blanket_stall.visible = true
	_blanket_placed = true
	var zone_info: Dictionary = TownLayoutData.get_business_zone_at(world_pos)
	var zone_id := str(zone_info.get("id", "street"))
	GameSession.current_zone_id = zone_id
	GameSession.stall.open_stall(world_pos)
	if _crowd_manager:
		_crowd_manager.set_stall_active(true, world_pos)
	if _inspector:
		_inspector.set_stall_state(true, world_pos)
	EventBus.stall_changed.emit()
	_sync_stall_visuals()
	EventBus.modal_requested.emit("stall")
	match zone_id:
		"school":
			EventBus.toast_requested.emit("校门口热区：放学时段水果与板栗更好卖！", Color(0.96, 0.94, 0.72, 1.0))
		"factory":
			EventBus.toast_requested.emit("纺织厂门前热区：工友偏爱实惠果蔬！", Color(0.96, 0.94, 0.72, 1.0))
		"bridge":
			EventBus.toast_requested.emit("双桥头旺铺区：老街坊人流集中！", Color(0.96, 0.94, 0.72, 1.0))
	return true


func handle_r_press() -> void:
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
	var can_toggle_stall := not _ui_dialogue_open and ((_ui_active_panel.is_empty() and not _ui_blocked) or _ui_active_panel == "stall")
	if _r_hold_active and not _r_hold_consumed:
		_r_hold_active = false
		_r_hold_elapsed = 0.0
		if _hold_packup_ring:
			_hold_packup_ring.visible = false
		if _blanket_placed and can_toggle_stall:
			EventBus.modal_requested.emit("stall_toggle")
		return
	_r_hold_active = false
	_r_hold_elapsed = 0.0
	_r_hold_consumed = false
	if _hold_packup_ring:
		_hold_packup_ring.visible = false


func get_packup_duration() -> float:
	var count := GameSession.stall.total_stock() if GameSession.stall else 0
	if count <= 0:
		return 0.30
	return clampf(PACKUP_BASE_SEC + float(count) * PACKUP_PER_ITEM_SEC, PACKUP_BASE_SEC, PACKUP_MAX_SEC)


func update_r_hold(delta: float) -> void:
	if not _r_hold_active or not _blanket_placed:
		_r_hold_active = false
		_r_hold_elapsed = 0.0
		if _hold_packup_ring and _hold_packup_ring.visible:
			_hold_packup_ring.visible = false
		return
	var dur := get_packup_duration()
	_r_hold_elapsed += delta
	if _hold_packup_ring:
		if _r_hold_elapsed >= 0.10:
			_hold_packup_ring.visible = true
			_hold_packup_ring.ratio = clampf(_r_hold_elapsed / dur, 0.0, 1.0)
			_hold_packup_ring.queue_redraw()
		else:
			_hold_packup_ring.visible = false

	if _r_hold_elapsed >= dur:
		_r_hold_active = false
		_r_hold_consumed = true
		_r_hold_elapsed = 0.0
		if _hold_packup_ring:
			_hold_packup_ring.visible = false
		var stall_was_open := (_ui_active_panel == "stall")
		pack_up_and_clear_blanket()
		if stall_was_open:
			EventBus.modal_requested.emit("")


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
			EventBus.toast_requested.emit("请走到灰色石板空地上再按 [R] 摆摊！", Color.WHITE)
			return false
	return confirm_blanket_placement_at(target_pos)


func pack_up_and_clear_blanket() -> void:
	var was_open := _blanket_placed
	_blanket_placed = false
	_active_haggle_npc = null
	GameSession.current_zone_id = "street"
	_r_hold_active = false
	_r_hold_elapsed = 0.0
	_r_hold_consumed = false
	if was_open:
		AudioManager.play_sfx("packup", -4.0)
	if _hold_packup_ring:
		_hold_packup_ring.visible = false
	if blanket_stall:
		blanket_stall.visible = false
	GameSession.pack_up_stall()
	if player:
		player.call("set_sitting", false)
	if _crowd_manager:
		_crowd_manager.set_stall_active(false, Vector2.ZERO)
	if _inspector:
		_inspector.set_stall_state(false, Vector2.ZERO)
	_sync_stall_visuals()


func _handle_toggle_sit_hotkey() -> void:
	if player == null:
		return
	if bool(player.get("is_sitting")):
		player.call("set_sitting", false)
	else:
		player.call("set_sitting", true)


func _handle_shout_hawk() -> Dictionary:
	if player == null:
		return {"ok": false}
	if not _blanket_placed or GameSession.stall.total_stock() <= 0:
		EventBus.toast_requested.emit("请先按 [R] 铺毯放货再吆喝！", Color.WHITE)
		return {"ok": false}
	if _shout_cooldown > 0.0:
		return {"ok": false}

	_shout_cooldown = SHOUT_COOLDOWN_SEC
	_last_shout_display_sec = ceilf(_shout_cooldown)
	EventBus.shout_cooldown_changed.emit(_shout_cooldown)

	if _player_shout_pill and _player_shout_label:
		_player_shout_label.text = SHOUT_LINES[_rng.randi_range(0, SHOUT_LINES.size() - 1)]
		_player_shout_pill.visible = true
		_player_shout_pill.reset_size()
		_player_shout_pill.position = Vector2(-_player_shout_pill.size.x * 0.5, -148.0)
		_shout_bubble_timer = 2.4

	if ysort_world:
		var ring := TownWorldWidgets.ShoutWaveRing.new()
		ring.global_position = player.global_position + Vector2(0.0, -18.0)
		ring.max_radius = SHOUT_RADIUS_PX * 0.92
		ring.z_index = 5
		ysort_world.add_child(ring)

	var heard_count := 0
	var approach_count := 0
	for npc in get_all_npcs():
		var res := npc.on_hear_shout(player.global_position, SHOUT_RADIUS_PX)
		if bool(res.get("heard", false)):
			heard_count += 1
		if bool(res.get("approaching", false)):
			approach_count += 1

	return {"ok": true, "heard": heard_count, "approaching": approach_count}


func _try_interact() -> void:
	if player == null:
		return

	var pending_npc := _find_nearest_pending_npc()
	if _blanket_placed and pending_npc != null and player.global_position.distance_to(blanket_stall.global_position) <= 210.0:
		_accept_npc_trade(pending_npc)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		if _is_near_canal_bank() and GameSession.inventory.count_item("fishing_rod") > 0:
			try_cast_canal_fishing()
		return
	var key := str(target.get_meta("interact_id", ""))
	if key == "home_portal":
		if _blanket_placed:
			pack_up_and_clear_blanket()
		EventBus.scene_change_requested.emit("home_yard", "from_town")
		return
	elif key == "factory":
		if _blanket_placed:
			pack_up_and_clear_blanket()
		EventBus.scene_change_requested.emit("brick_yard", "from_town")
		return
	elif key == "blanket_stall":
		if _blanket_placed:
			EventBus.modal_requested.emit("stall")
		return
	elif key == "coop" or key == "grocery" or key == "noodle_shop":
		EventBus.modal_requested.emit("shop:" + key)
	elif key == "lottery":
		_handle_lottery_kiosk()
	elif DIALOGUES.has(key):
		var data: Dictionary = DIALOGUES[key]
		EventBus.dialogue_requested.emit(str(data["tag"]), "", str(data["lines"]))


func _setup_canal_fish_overlay() -> void:
	var ov := CanalFishOverlay.new()
	ov.name = "CanalFishOverlay"
	ov.z_index = 26
	add_child(ov)
	_fish_overlay = ov


func _is_near_canal_bank() -> bool:
	if player == null:
		return false
	var y := player.global_position.y
	return y >= TownLayoutData.CANAL_WALL_Y - 110.0 and y <= TownLayoutData.CANAL_GRASS_TOP + 110.0


func try_cast_canal_fishing() -> Dictionary:
	if player == null or _fishing_cast_active:
		return {"ok": false}
	if not _is_near_canal_bank():
		EventBus.toast_requested.emit("请走到古运河石栏岸边再甩竿钓鱼！", Color.WHITE)
		return {"ok": false, "reason": "不在运河边"}
	var cast_res := GameSession.start_fishing_cast()
	if not bool(cast_res.get("ok", false)):
		EventBus.toast_requested.emit(str(cast_res.get("reason", "")), Color.WHITE)
		return cast_res
	var used_bait := bool(cast_res.get("used_bait", false))
	var fish_id := GameSession.roll_fish_catch("canal", used_bait, _rng)
	AudioManager.play_sfx("cast_line", -4.0)
	var mid_y := (TownLayoutData.CANAL_WATER_TOP + TownLayoutData.CANAL_WATER_BOTTOM) * 0.5
	var water_y := 2905.0 if player.global_position.y < mid_y else 2988.0
	_fishing_bobber_pos = Vector2(clampf(player.global_position.x, 420.0, TownLayoutData.WORLD_SIZE.x - 420.0), water_y)
	_fishing_pending_payload = {"water_zone": "canal", "fish_id": fish_id, "used_bait": used_bait}
	_fishing_cast_active = true
	_fishing_cast_timer = 0.0
	return {"ok": true, "water_zone": "canal", "fish_id": fish_id, "used_bait": used_bait}


func try_use_active_hotbar_right_click(_screen_pos: Vector2) -> bool:
	if _ui_blocked or _ui_dialogue_open or not _ui_active_panel.is_empty() or _placing_blanket or player == null:
		return false
	var slot: Dictionary = GameSession.inventory.get_active_item()
	if str(slot.get("item_id", "")) == "fishing_rod":
		try_cast_canal_fishing()
		return true
	return false


func _accept_npc_trade(npc: Npc2D) -> void:
	if npc == null or not npc.has_pending_trade():
		return
	var offer := npc.get_active_offer()
	if bool(offer.get("is_regular_haggle", false)) and _active_haggle_npc != npc:
		_active_haggle_npc = npc
		npc.boost_patience_floor(15.0)
		var payload := offer.duplicate(true)
		payload["npc_name"] = npc.display_name
		payload["archetype"] = npc.archetype
		EventBus.haggle_requested.emit(payload)
		return
	var item_id := str(offer.get("item_id", ""))
	var item_name := str(offer.get("item_name", item_id))
	var offer_price := int(offer.get("offer_price", 0))
	var pref_uid := int(offer.get("uid", -1))
	_complete_sale_at_price(npc, item_id, item_name, offer_price, pref_uid, "买一份%s，给您 ¥%d！" % [item_name, offer_price])


func _on_haggle_choice_submitted(choice_id: String) -> void:
	var npc := _active_haggle_npc
	_active_haggle_npc = null
	if npc == null or not is_instance_valid(npc) or not npc.has_pending_trade():
		return
	if choice_id.is_empty() or choice_id == "cancel":
		_reject_npc_trade(npc)
		return
	var offer := npc.get_active_offer()
	var res := npc.resolve_regular_haggle_choice(choice_id)
	if not bool(res.get("accepted", false)):
		npc.resolve_trade(false, str(res.get("reply", "这价不合适，先走啦~")))
		return
	var item_id := str(offer.get("item_id", ""))
	var item_name := str(offer.get("item_name", item_id))
	var final_price := maxi(1, int(res.get("final_price", offer.get("offer_price", 1))))
	var pref_uid := int(offer.get("uid", -1))
	GameSession.economy.lifetime_haggle_wins += 1
	_complete_sale_at_price(npc, item_id, item_name, final_price, pref_uid, str(res.get("reply", "成交！")))


func _complete_sale_at_price(npc: Npc2D, item_id: String, item_name: String, final_price: int, pref_uid: int, remark: String) -> void:
	var sale := GameSession.stall.sell_placement_by_item(item_id, pref_uid)
	if sale.is_empty():
		EventBus.toast_requested.emit("摊位上的 %s 已经售罄啦！" % item_name, Color.WHITE)
		npc.resolve_trade(false, "哎呀卖完啦，下回赶早~")
		return

	AudioManager.play_sfx("coin", -4.0)
	GameSession.add_cash(final_price)
	GameSession.economy.record_sale(item_id, 1, final_price)
	if GameSession.rumor.get_price_multiplier(GameSession.clock.day, item_id, GameSession.current_zone_id) > 1.05:
		GameSession.economy.lifetime_rumor_bonus_sales += 1
	EventBus.stall_changed.emit()

	npc.resolve_trade(true, remark)
	_spawn_floating_profit("+¥%d (%s)" % [final_price, item_name], Color(0.99, 0.84, 0.24, 1.0))

	# Auto-cancel other waiting customers if their wanted item just sold out
	var still_has_item := false
	for p in GameSession.stall.get_placements():
		if str(p.get("item_id", "")) == item_id:
			still_has_item = true
			break
	if not still_has_item:
		for other in get_all_npcs():
			if other != npc and other.has_pending_trade():
				var oo := other.get_active_offer()
				if str(oo.get("item_id", "")) == item_id:
					other.resolve_trade(false, "哎呀卖完了，下回早点来~")


func _reject_npc_trade(npc: Npc2D) -> void:
	if npc == null or not npc.has_pending_trade():
		return
	var offer := npc.get_active_offer()
	var remark := "这价实在不合适，我再转转~" if bool(offer.get("is_haggle", false)) else "好吧，那我再到前头看看~"
	npc.resolve_trade(false, remark)


func _handle_lottery_kiosk() -> void:
	var res := GameSession.play_lottery(_rng)
	if not bool(res.get("ok", false)):
		EventBus.dialogue_requested.emit("中国体育彩票", "", "“%s，攒点本钱再来碰碰手气吧！”" % str(res.get("reason", "零钱不够")))
		return
	AudioManager.play_sfx("lottery", -4.0)
	var prize := int(res.get("prize", 0))
	var award_name := str(res.get("name", "谢谢惠顾"))
	if prize > 0:
		EventBus.dialogue_requested.emit(
			"中国体育彩票 · 喜中彩头",
			"",
			"刮开彩券一看——【%s】，当场兑得奖金 ¥%d！现金现结 ¥%d。" % [award_name, prize, GameSession.cash]
		)
	else:
		EventBus.dialogue_requested.emit(
			"中国体育彩票",
			"",
			"花费 ¥%d 刮开一注，结果是【%s】。老板笑眯眯地说：“重在参与，下回保准红！”" % [int(res.get("cost", 2)), award_name]
		)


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

	var tw := create_tween().set_parallel(true)
	tw.tween_property(badge, "global_position:y", start_pos.y - 46.0, 1.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	tw.tween_property(badge, "modulate:a", 0.0, 0.45).set_delay(0.95)
	tw.finished.connect(func() -> void: badge.queue_free())


# ==============================================================================
# Lighting & Procedural Shadows / Shop Glows
# ==============================================================================

func _apply_mood(evening: bool, immediate: bool) -> void:
	is_evening = evening
	GameSession.clock.minute_of_day = 1080.0 if evening else 870.0
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())

	var target_tint := Color(0.56, 0.54, 0.72, 1.0) if evening else Color(1.0, 0.985, 0.95, 1.0)
	var glow_alpha := 0.88 if evening else 0.0
	var dusk_val := 1.0 if evening else 0.0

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
