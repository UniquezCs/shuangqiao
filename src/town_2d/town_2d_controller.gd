extends Node2D

const WHOLESALE_IDS: Array[String] = ["apple", "pear", "banana", "grape", "cabbage", "tomato"]

const DIALOGUES := {
	"grandma": {
		"tag": "街坊·王大娘",
		"lines": "“小陈今儿摆地摊呀！你铺开粗布毯、摆上鲜果开张，我就过去挑两斤红苹果，兴许还得跟你讲讲价哩！”"
	},
	"student": {
		"tag": "镇中心小学·小芸",
		"lines": "“叔叔好！你把地摊铺在青石板街上开张后，我逛过去挑水果，记得 12 秒内点我确认收钱哦！”"
	},
	"blanket_stall": {
		"tag": "粗布地摊",
		"lines": "麻布地摊铺得平整亮堂。按 [F] 上架调价，有街坊驻足选购时在旁按 [E] 确认成交。"
	},
	"coop": {
		"tag": "双桥镇供销社",
		"lines": "红砖白墙的老供销社，可批量批发鲜果与时蔬补货，装进背包后再铺地摊零售赚取差价。"
	},
	"grocery": {
		"tag": "便民副食店",
		"lines": "蓝色条纹遮阳棚下冷柜与果筐齐全，也能随时按批发价调货。"
	},
	"lottery": {
		"tag": "中国体育彩票",
		"lines": "亭窗旁贴着红纸黑字的开奖公告与奖池榜，街坊大叔们总爱顺路花两块买上一注讨个好彩头。"
	},
}

var is_evening: bool = false
var _dialogue_open: bool = false
var _active_panel: String = "" # "", "backpack", "stall", "shop", "trade"
var _active_talk_npc: Npc2D = null
var _trade_npc: Npc2D = null
var _blanket_placed: bool = false
var _selected_bag_slot: int = -1
var _capture_mode: bool = false
var _mood_tween: Tween = null
var _toast_timer: float = 0.0
var _rng := RandomNumberGenerator.new()
var _lamp_glows: Array[Sprite2D] = []
var _street_obstacles: Array[Node2D] = []
var _icon_cache: Dictionary = {}

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player2D
@onready var camera: Camera2D = $YSortWorld/Player2D/Camera2D
@onready var water_rect: ColorRect = $WaterOverlay
@onready var blanket_stall: BlanketStall2D = $YSortWorld/BlanketStall
@onready var grandma_npc: Npc2D = $YSortWorld/GrandmaNPC
@onready var student_npc: Npc2D = $YSortWorld/StudentNPC

@onready var ui_layer: CanvasLayer = $UILayer
@onready var hud_time_label: Label = $UILayer/LedgerHUD/VBox/TimeRow/TimeLabel
@onready var hud_cash_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/CashLabel
@onready var hud_revenue_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/RevenueLabel
@onready var hud_stall_label: Label = $UILayer/LedgerHUD/VBox/MoneyRow/StallStatusLabel
@onready var prompt_pill: PanelContainer = $UILayer/InteractPrompt
@onready var prompt_label: Label = $UILayer/InteractPrompt/PromptLabel
@onready var dialogue_panel: PanelContainer = $UILayer/DialogueCard
@onready var dialogue_tag: Label = $UILayer/DialogueCard/Margin/VBox/Header/TagLabel
@onready var dialogue_body: Label = $UILayer/DialogueCard/Margin/VBox/BodyLabel

var _toast_pill: PanelContainer = null
var _toast_label: Label = null

# Backpack modal (icon grid + bottom detail strip)
var _backpack_panel: PanelContainer = null
var _backpack_summary_lbl: Label = null
var _backpack_grid: GridContainer = null
var _backpack_detail_icon: TextureRect = null
var _backpack_detail_title: Label = null
var _backpack_detail_desc: Label = null

# Stall modal
var _stall_panel: PanelContainer = null
var _stall_slots_box: VBoxContainer = null
var _stall_bag_box: VBoxContainer = null
var _stall_toggle_btn: Button = null
var _stall_pack_btn: Button = null
var _stall_status_hint: Label = null

# Shop modal
var _shop_panel: PanelContainer = null
var _shop_title_lbl: Label = null
var _shop_cash_lbl: Label = null
var _shop_list_box: VBoxContainer = null
var _shop_feedback_lbl: Label = null

# Trade confirmation modal
var _trade_panel: PanelContainer = null
var _trade_tag_lbl: Label = null
var _trade_timer_lbl: Label = null
var _trade_bar: ProgressBar = null
var _trade_bar_fill: StyleBoxFlat = null
var _trade_icon: TextureRect = null
var _trade_item_lbl: Label = null
var _trade_price_lbl: Label = null
var _trade_profit_lbl: Label = null
var _trade_accept_btn: Button = null
var _trade_reject_btn: Button = null


func _ready() -> void:
	_rng.randomize()
	_collect_street_obstacles()
	_setup_procedural_shadows_and_glows()
	_setup_willow_phases()
	_setup_interactable_labels()
	_seed_demo_session()
	_build_ledger_modals()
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


func _collect_street_obstacles() -> void:
	for node_name in ["Streetlamp1", "Streetlamp2", "Streetlamp3", "WillowWest", "WillowMid", "WillowEast", "VintageBicycle", "CrateBasketWest", "CrateBasketEast"]:
		var n := ysort_world.get_node_or_null(node_name) as Node2D
		if n != null:
			_street_obstacles.append(n)


func _seed_demo_session() -> void:
	GameSession.cash = 60
	GameSession.economy.reset_daily_ledger()
	GameSession.stall.close_stall()
	for i in range(GameSession.stall.max_slots):
		GameSession.stall.unstock_slot(i)
	for i in range(GameSession.inventory.capacity):
		GameSession.inventory.slots[i] = {"item_id": "", "qty": 0}
	GameSession.inventory.add_item("apple", 4)
	GameSession.inventory.add_item("pear", 3)
	GameSession.inventory.add_item("banana", 2)
	GameSession.inventory.add_item("cabbage", 3)
	GameSession.emit_all_signals()


func _connect_gameplay_signals() -> void:
	EventBus.cash_changed.connect(func(_new_cash: int) -> void: _on_state_updated())
	EventBus.inventory_changed.connect(_on_state_updated)
	EventBus.stall_changed.connect(_on_state_updated)

	for npc in _get_all_npcs():
		npc.trade_offer_started.connect(_on_npc_trade_started)
		npc.trade_offer_timed_out.connect(_on_npc_trade_timed_out)
		npc.trade_clicked.connect(_on_npc_trade_clicked)


func _get_all_npcs() -> Array[Npc2D]:
	var list: Array[Npc2D] = []
	if grandma_npc:
		list.append(grandma_npc)
	if student_npc:
		list.append(student_npc)
	return list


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


func _refresh_hud() -> void:
	hud_cash_label.text = "现金 ¥%d" % GameSession.cash
	hud_revenue_label.text = "今日营收 ¥%d" % GameSession.economy.daily_sales_revenue
	if _blanket_placed and GameSession.stall.is_open:
		var count := GameSession.stall.total_stock()
		hud_stall_label.text = "地摊营业中 (%d件)" % count
		hud_stall_label.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	elif _blanket_placed:
		hud_stall_label.text = "地摊已铺 · 未开张"
		hud_stall_label.add_theme_color_override("font_color", Color(0.45, 0.36, 0.28, 1.0))
	else:
		hud_stall_label.text = "未铺毯摆摊"
		hud_stall_label.add_theme_color_override("font_color", Color(0.45, 0.36, 0.28, 1.0))


func _sync_stall_visuals() -> void:
	if blanket_stall == null:
		return
	blanket_stall.visible = _blanket_placed
	if _blanket_placed:
		blanket_stall.refresh_goods_display(GameSession.stall.slots, GameSession.stall.is_open)


func _on_npc_trade_started(npc: Npc2D, offer: Dictionary) -> void:
	if _blanket_placed and player and player.global_position.distance_to(blanket_stall.global_position) > 220.0:
		_show_toast("%s 在地摊旁想买 %s，赶快回去确认！" % [npc.display_name, str(offer.get("item_name", ""))])


func _on_npc_trade_timed_out(npc: Npc2D, _offer: Dictionary) -> void:
	if _active_panel == "trade" and _trade_npc == npc:
		_close_modal_panel()
	_show_toast("%s 等得不耐烦走啦！" % npc.display_name)


func _on_npc_trade_clicked(npc: Npc2D) -> void:
	if not npc.has_pending_trade():
		return
	if not _blanket_placed or player == null:
		return
	if player.global_position.distance_to(blanket_stall.global_position) > 175.0:
		_show_toast("请走回地摊旁再确认交易！")
		return
	_open_trade_card(npc)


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

	if _active_panel == "trade":
		if _trade_npc == null or not _trade_npc.has_pending_trade():
			_close_modal_panel()
		else:
			_update_trade_card_timer()

	if _dialogue_open or not _active_panel.is_empty():
		prompt_pill.visible = false
		return

	if player and camera:
		# Prioritize waiting customer prompt when standing near blanket
		var pending_npc := _find_urgent_pending_npc()
		if _blanket_placed and pending_npc != null and player.global_position.distance_to(blanket_stall.global_position) <= 175.0:
			var offer := pending_npc.get_active_offer()
			prompt_pill.visible = true
			prompt_label.text = "[E] 确认%s · %s ¥%d (%.0fs)" % [
				pending_npc.display_name,
				str(offer.get("item_name", "")),
				int(offer.get("offer_price", 0)),
				ceilf(pending_npc.get_remaining_patience()),
			]
			var s_pos: Vector2 = get_viewport().get_canvas_transform() * pending_npc.global_position
			prompt_pill.reset_size()
			prompt_pill.position = Vector2(
				clampf(s_pos.x - prompt_pill.size.x * 0.5, 24.0, 1256.0 - prompt_pill.size.x),
				clampf(s_pos.y - 196.0, 86.0, 620.0)
			)
			return

		var target: Node = player.call("get_nearest_interactable")
		if target != null and target.has_meta("interact_title"):
			var iid := str(target.get_meta("interact_id", ""))
			if iid == "blanket_stall" and bool(player.get("is_sitting")):
				prompt_pill.visible = false
				return
			prompt_pill.visible = true
			var title := str(target.get_meta("interact_title", ""))
			var action_verb := "查看"
			if iid == "blanket_stall":
				action_verb = "坐下/管摊"
			elif iid == "coop" or iid == "grocery":
				action_verb = "进货补给"
			elif iid == "lottery":
				action_verb = "买一注 ¥2"
			elif iid == "grandma" or iid == "student":
				action_verb = "交谈"
			prompt_label.text = "[E] %s · %s" % [action_verb, title]
			var screen_pos: Vector2 = get_viewport().get_canvas_transform() * (target as Node2D).global_position
			prompt_pill.reset_size()
			prompt_pill.position = Vector2(
				clampf(screen_pos.x - prompt_pill.size.x * 0.5, 24.0, 1256.0 - prompt_pill.size.x),
				clampf(screen_pos.y - 125.0, 86.0, 620.0)
			)
		else:
			prompt_pill.visible = false


func _unhandled_input(event: InputEvent) -> void:
	if _capture_mode:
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

	if event.is_action_pressed("toggle_backpack"):
		if _dialogue_open:
			_close_dialogue()
		if _active_panel == "backpack":
			_close_modal_panel()
		else:
			_open_modal_panel("backpack")
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("toggle_stall"):
		if _dialogue_open:
			_close_dialogue()
		if _active_panel == "stall":
			_close_modal_panel()
		else:
			_handle_stall_hotkey()
		get_viewport().set_input_as_handled()
		return

	if event.is_action_pressed("interact") or (
		_dialogue_open and (event is InputEventKey and event.pressed and event.keycode == KEY_SPACE)
	):
		if _dialogue_open:
			_close_dialogue()
		elif not _active_panel.is_empty() and _active_panel != "trade":
			_close_modal_panel()
		elif _active_panel.is_empty():
			_try_interact()
		get_viewport().set_input_as_handled()
	elif event is InputEventKey and event.pressed and not event.echo and event.keycode == KEY_T:
		_apply_mood(not is_evening, false)
		get_viewport().set_input_as_handled()


func _can_place_blanket_at(pos: Vector2) -> bool:
	if pos.x < 150.0 or pos.x > 2090.0 or pos.y < 365.0 or pos.y > 625.0:
		return false
	for obs in _street_obstacles:
		if obs.name.begins_with("Streetlamp"):
			if absf(pos.x - obs.global_position.x) < 60.0 and pos.y > obs.global_position.y - 210.0 and pos.y < obs.global_position.y + 30.0:
				return false
		elif pos.distance_to(obs.global_position) < 76.0:
			return false
	return true


func _face_dir_toward(from_pos: Vector2, to_pos: Vector2) -> String:
	var delta := to_pos - from_pos
	if absf(delta.x) > absf(delta.y):
		return "right" if delta.x >= 0.0 else "left"
	return "down" if delta.y >= 0.0 else "up"


func _place_blanket_for_player() -> bool:
	if player == null or blanket_stall == null:
		return false
	var dir: Vector2 = player.call("get_facing_vector")
	var target_pos: Vector2 = player.global_position + dir * 76.0
	if not _can_place_blanket_at(target_pos):
		var nudged := Vector2(clampf(target_pos.x, 160.0, 2080.0), clampf(target_pos.y, 370.0, 620.0))
		if not _can_place_blanket_at(nudged):
			_show_toast("此处空间不足，请走到青石板街空地再按 F 铺毯摆摊！")
			return false
		target_pos = nudged

	blanket_stall.global_position = target_pos
	blanket_stall.visible = true
	_blanket_placed = true
	GameSession.stall.stall_position = target_pos
	var sit_face := _face_dir_toward(player.global_position, target_pos)
	player.call("set_sitting", true, sit_face)
	for npc in _get_all_npcs():
		npc.set_stall_active(true, target_pos)
	_refresh_hud()
	_sync_stall_visuals()
	return true


func _pack_up_and_clear_blanket() -> void:
	GameSession.pack_up_stall()
	_blanket_placed = false
	if blanket_stall:
		blanket_stall.visible = false
	if player:
		player.call("set_sitting", false)
	for npc in _get_all_npcs():
		npc.set_stall_active(false, Vector2.ZERO)
	if _active_panel == "trade":
		_close_modal_panel()
	_refresh_hud()
	_sync_stall_visuals()


func _handle_stall_hotkey() -> void:
	if not _blanket_placed:
		if not _place_blanket_for_player():
			return
	elif player and player.global_position.distance_to(blanket_stall.global_position) <= 165.0:
		var sit_face := _face_dir_toward(player.global_position, blanket_stall.global_position)
		player.call("set_sitting", true, sit_face)
	_open_modal_panel("stall")


func _try_interact() -> void:
	if player == null:
		return

	# Priority 1: Pending buyer confirmation if near blanket
	var pending_npc := _find_urgent_pending_npc()
	if _blanket_placed and pending_npc != null and player.global_position.distance_to(blanket_stall.global_position) <= 175.0:
		_open_trade_card(pending_npc)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		return
	var key := str(target.get_meta("interact_id", ""))
	if key == "blanket_stall":
		_handle_stall_hotkey()
	elif key == "coop" or key == "grocery":
		_open_shop_panel(key)
	elif key == "lottery":
		_handle_lottery_kiosk()
	elif DIALOGUES.has(key):
		_open_dialogue(key)


func _open_dialogue(key: String) -> void:
	var data: Dictionary = DIALOGUES[key]
	dialogue_tag.text = str(data["tag"])
	var body_text := str(data["lines"])
	if (key == "grandma" or key == "student") and _blanket_placed and GameSession.stall.is_open and GameSession.stall.total_stock() > 0:
		body_text = "“瞧你粗布地摊已经支起来啦！我这就过去挑点新鲜的，摊前按 [E] 跟我就成交咯！”"
	dialogue_body.text = body_text
	dialogue_panel.visible = true
	_dialogue_open = true
	_active_talk_npc = null
	if key == "grandma" and grandma_npc and not grandma_npc.has_pending_trade():
		_active_talk_npc = grandma_npc
		grandma_npc.set_talking(true)
	elif key == "student" and student_npc and not student_npc.has_pending_trade():
		_active_talk_npc = student_npc
		student_npc.set_talking(true)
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
	if _active_talk_npc:
		_active_talk_npc.set_talking(false)
		_active_talk_npc = null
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
		_shop_title_lbl.text = "【供销社批发部 · 进货补给】" if shop_key == "coop" else "【便民副食店 · 批零专柜】"
	if _shop_feedback_lbl:
		_shop_feedback_lbl.text = "挑些时鲜瓜果装进背包，再到青石板空地按 [F] 铺毯摆摊。"
	_open_modal_panel("shop")


func _open_modal_panel(panel_name: String) -> void:
	_active_panel = panel_name
	_backpack_panel.visible = (panel_name == "backpack")
	_stall_panel.visible = (panel_name == "stall")
	_shop_panel.visible = (panel_name == "shop")
	_trade_panel.visible = (panel_name == "trade")
	if player:
		player.movement_locked = true
	_refresh_open_panel()


func _close_modal_panel() -> void:
	_active_panel = ""
	_trade_npc = null
	_backpack_panel.visible = false
	_stall_panel.visible = false
	_shop_panel.visible = false
	_trade_panel.visible = false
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


func _open_trade_card(npc: Npc2D) -> void:
	if not npc.has_pending_trade():
		return
	npc.boost_patience_floor(3.0)
	_trade_npc = npc
	var offer := npc.get_active_offer()
	var item_id := str(offer.get("item_id", ""))
	var item_name := str(offer.get("item_name", item_id))
	var listed := int(offer.get("listed_price", 0))
	var offer_price := int(offer.get("offer_price", listed))
	var is_haggle := bool(offer.get("is_haggle", false))
	var info := DataRegistry.get_item(item_id)
	var buy_p := int(info.get("buy_price", 0))
	var profit := offer_price - buy_p

	if is_haggle:
		_trade_tag_lbl.text = "【街坊砍价！· %s】" % npc.display_name
		_trade_tag_lbl.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
		_trade_price_lbl.text = "挂牌原价 ¥%d  →  还价 ¥%d（让利 ¥%d）" % [listed, offer_price, listed - offer_price]
		_trade_accept_btn.text = "同意砍价成交 (+¥%d)" % offer_price
	else:
		_trade_tag_lbl.text = "【交易确认 · %s】" % npc.display_name
		_trade_tag_lbl.add_theme_color_override("font_color", Color(0.20, 0.44, 0.26, 1.0))
		_trade_price_lbl.text = "按挂牌价成交：¥%d" % offer_price
		_trade_accept_btn.text = "确认成交 (+¥%d)" % offer_price

	_trade_icon.texture = _get_item_icon(item_id)
	_trade_item_lbl.text = "%s ×1" % item_name
	_trade_profit_lbl.text = "批发进价 ¥%d · 本单净利 +%d 元" % [buy_p, profit]
	_trade_profit_lbl.add_theme_color_override(
		"font_color",
		Color(0.18, 0.48, 0.26, 1.0) if profit >= 0 else Color(0.722, 0.231, 0.165, 1.0)
	)
	_open_modal_panel("trade")
	_update_trade_card_timer()


func _update_trade_card_timer() -> void:
	if _trade_npc == null:
		return
	var left := _trade_npc.get_remaining_patience()
	var dur := maxf(0.1, _trade_npc.patience_duration)
	var ratio := clampf(left / dur, 0.0, 1.0)
	_trade_timer_lbl.text = "剩余 %.1f 秒" % left
	_trade_bar.value = ratio * 100.0
	if ratio > 0.5:
		_trade_bar_fill.bg_color = Color(0.24, 0.64, 0.36, 1.0)
	elif ratio > 0.25:
		_trade_bar_fill.bg_color = Color(0.88, 0.60, 0.16, 1.0)
	else:
		_trade_bar_fill.bg_color = Color(0.82, 0.24, 0.18, 1.0)


func _on_trade_accept_pressed() -> void:
	if _trade_npc == null or not _trade_npc.has_pending_trade():
		_close_modal_panel()
		return
	var npc := _trade_npc
	var offer := npc.get_active_offer()
	var item_id := str(offer.get("item_id", ""))
	var item_name := str(offer.get("item_name", item_id))
	var offer_price := int(offer.get("offer_price", 0))
	var pref_slot := int(offer.get("slot_idx", 0))

	# Verify stock exists in preferred slot or fallback matching slot
	var real_slot := -1
	if pref_slot >= 0 and pref_slot < GameSession.stall.max_slots:
		var ps: Dictionary = GameSession.stall.slots[pref_slot]
		if str(ps.get("item_id", "")) == item_id and int(ps.get("qty", 0)) > 0:
			real_slot = pref_slot
	if real_slot == -1:
		for e in GameSession.stall.get_stocked_entries():
			if str(e["item_id"]) == item_id:
				real_slot = int(e["slot_idx"])
				break

	if real_slot == -1:
		_show_toast("摊位上的 %s 已经售罄啦！" % item_name)
		npc.resolve_trade(false, "哎呀卖完啦，下回赶早~")
		_close_modal_panel()
		return

	var sale := GameSession.stall.sell_from_slot(real_slot, 1)
	if sale.is_empty():
		_close_modal_panel()
		return

	GameSession.add_cash(offer_price)
	GameSession.economy.record_sale(item_id, 1, offer_price)
	EventBus.stall_changed.emit()

	npc.resolve_trade(true, "买一份%s，给您 ¥%d！" % [item_name, offer_price])
	_spawn_floating_profit("+¥%d (%s)" % [offer_price, item_name], Color(0.99, 0.84, 0.24, 1.0))
	_close_modal_panel()


func _on_trade_reject_pressed() -> void:
	if _trade_npc != null and _trade_npc.has_pending_trade():
		_trade_npc.resolve_trade(false, "好吧，那我再到前头转转~")
	_close_modal_panel()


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
	_toast_pill.position = Vector2(640.0 - _toast_pill.size.x * 0.5, 92.0)
	_toast_pill.visible = true
	_toast_timer = 2.6


# ==============================================================================
# Rice-Paper Ledger UI Builders
# ==============================================================================

func _make_paper_style(bg: Color = Color(0.961, 0.933, 0.878, 0.97), border: Color = Color(0.231, 0.165, 0.118, 1.0), radius: int = 6) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_width_left = 2
	s.border_width_top = 2
	s.border_width_right = 2
	s.border_width_bottom = 2
	s.border_color = border
	s.corner_radius_top_left = radius
	s.corner_radius_top_right = radius
	s.corner_radius_bottom_left = radius
	s.corner_radius_bottom_right = radius
	s.content_margin_left = 14
	s.content_margin_right = 14
	s.content_margin_top = 10
	s.content_margin_bottom = 10
	s.shadow_color = Color(0.14, 0.09, 0.06, 0.28)
	s.shadow_size = 8
	s.shadow_offset = Vector2(2, 4)
	return s


func _make_btn(text: String, accent: Color = Color(0.89, 0.82, 0.71, 1.0), txt_col: Color = Color(0.2, 0.14, 0.1, 1.0)) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 13)
	b.add_theme_color_override("font_color", txt_col)
	b.add_theme_color_override("font_hover_color", txt_col)
	b.add_theme_color_override("font_pressed_color", txt_col)

	var normal := StyleBoxFlat.new()
	normal.bg_color = accent
	normal.border_width_left = 1
	normal.border_width_top = 1
	normal.border_width_right = 1
	normal.border_width_bottom = 2
	normal.border_color = Color(0.28, 0.20, 0.15, 0.9)
	normal.corner_radius_top_left = 4
	normal.corner_radius_top_right = 4
	normal.corner_radius_bottom_left = 4
	normal.corner_radius_bottom_right = 4
	normal.content_margin_left = 10
	normal.content_margin_right = 10
	normal.content_margin_top = 5
	normal.content_margin_bottom = 5

	var hover := normal.duplicate() as StyleBoxFlat
	hover.bg_color = accent.lightened(0.09)
	var pressed := normal.duplicate() as StyleBoxFlat
	pressed.bg_color = accent.darkened(0.10)

	b.add_theme_stylebox_override("normal", normal)
	b.add_theme_stylebox_override("hover", hover)
	b.add_theme_stylebox_override("pressed", pressed)
	return b


func _create_centered_modal(size_px: Vector2) -> PanelContainer:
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
	p.add_theme_stylebox_override("panel", _make_paper_style())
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
	_build_trade_modal()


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
	_backpack_panel = _create_centered_modal(Vector2(560.0, 560.0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	_backpack_panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "【随身竹筐背包】"
	title.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	title.add_theme_font_size_override("font_size", 18)
	header.add_child(title)

	_backpack_summary_lbl = Label.new()
	_backpack_summary_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_backpack_summary_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_backpack_summary_lbl.add_theme_color_override("font_color", Color(0.36, 0.28, 0.22, 1.0))
	_backpack_summary_lbl.add_theme_font_size_override("font_size", 13)
	header.add_child(_backpack_summary_lbl)

	root.add_child(HSeparator.new())

	_backpack_grid = GridContainer.new()
	_backpack_grid.columns = 4
	_backpack_grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_backpack_grid.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_backpack_grid.add_theme_constant_override("h_separation", 10)
	_backpack_grid.add_theme_constant_override("v_separation", 8)
	root.add_child(_backpack_grid)

	# Bottom detail bar (reveals full name/prices/description on hover or click)
	var detail_card := PanelContainer.new()
	var dst := _make_paper_style(Color(0.92, 0.87, 0.78, 0.9), Color(0.45, 0.34, 0.26, 0.65), 4)
	dst.shadow_size = 0
	dst.content_margin_left = 10
	dst.content_margin_right = 10
	dst.content_margin_top = 6
	dst.content_margin_bottom = 6
	detail_card.add_theme_stylebox_override("panel", dst)
	root.add_child(detail_card)

	var dbox := HBoxContainer.new()
	dbox.add_theme_constant_override("separation", 10)
	detail_card.add_child(dbox)

	_backpack_detail_icon = TextureRect.new()
	_backpack_detail_icon.custom_minimum_size = Vector2(44.0, 44.0)
	_backpack_detail_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_backpack_detail_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	dbox.add_child(_backpack_detail_icon)

	var dvbox := VBoxContainer.new()
	dvbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	dvbox.add_theme_constant_override("separation", 2)
	dbox.add_child(dvbox)

	_backpack_detail_title = Label.new()
	_backpack_detail_title.add_theme_color_override("font_color", Color(0.20, 0.14, 0.10, 1.0))
	_backpack_detail_title.add_theme_font_size_override("font_size", 14)
	dvbox.add_child(_backpack_detail_title)

	_backpack_detail_desc = Label.new()
	_backpack_detail_desc.add_theme_color_override("font_color", Color(0.40, 0.32, 0.26, 1.0))
	_backpack_detail_desc.add_theme_font_size_override("font_size", 12)
	dvbox.add_child(_backpack_detail_desc)

	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 12)
	root.add_child(footer)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var to_stall := _make_btn("铺毯摆摊 [F]", Color(0.76, 0.31, 0.22, 1.0), Color(0.99, 0.96, 0.90, 1.0))
	to_stall.pressed.connect(func() -> void: _handle_stall_hotkey())
	footer.add_child(to_stall)

	var close_b := _make_btn("关闭 [B / Esc]")
	close_b.pressed.connect(_close_modal_panel)
	footer.add_child(close_b)


func _select_backpack_slot(slot_idx: int) -> void:
	_selected_bag_slot = slot_idx
	if slot_idx < 0 or slot_idx >= GameSession.inventory.capacity:
		_backpack_detail_icon.texture = null
		_backpack_detail_title.text = "背包暂未选中物品"
		_backpack_detail_desc.text = "悬停或点击任意果蔬格可查看批发进价、参考卖价与说明。"
		return
	var slot := GameSession.inventory.get_slot(slot_idx)
	var item_id := str(slot.get("item_id", ""))
	var qty := int(slot.get("qty", 0))
	if item_id.is_empty() or qty <= 0:
		_backpack_detail_icon.texture = null
		_backpack_detail_title.text = "空竹筐格 %02d" % (slot_idx + 1)
		_backpack_detail_desc.text = "可到北侧双桥镇供销社或便民副食店按批发价补货。"
		return
	var info := DataRegistry.get_item(item_id)
	_backpack_detail_icon.texture = _get_item_icon(item_id)
	_backpack_detail_title.text = "%s ×%d  ·  进价 ¥%d  ·  参考卖价 ¥%d" % [
		str(info.get("name", item_id)),
		qty,
		int(info.get("buy_price", 0)),
		int(info.get("base_sell_price", 0)),
	]
	_backpack_detail_desc.text = str(info.get("description", ""))


func _populate_backpack_ui() -> void:
	_clear_children_now(_backpack_grid)

	var used := 0
	var total_items := 0
	var first_occupied := -1
	for i in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(i)
		var item_id := str(slot.get("item_id", ""))
		var qty := int(slot.get("qty", 0))
		var has_item := not item_id.is_empty() and qty > 0
		if has_item:
			used += 1
			total_items += qty
			if first_occupied == -1:
				first_occupied = i

		var tile := Button.new()
		tile.focus_mode = Control.FOCUS_NONE
		tile.custom_minimum_size = Vector2(114.0, 82.0)
		tile.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		var bg_col := Color(0.99, 0.97, 0.92, 1.0) if has_item else Color(0.90, 0.86, 0.78, 0.65)
		var normal := _make_paper_style(bg_col, Color(0.42, 0.32, 0.24, 0.7), 5)
		normal.shadow_size = 0
		normal.content_margin_left = 4
		normal.content_margin_right = 4
		normal.content_margin_top = 4
		normal.content_margin_bottom = 4
		var hover := normal.duplicate() as StyleBoxFlat
		hover.border_color = Color(0.722, 0.231, 0.165, 1.0)
		hover.bg_color = Color(1.0, 0.98, 0.92, 1.0)
		tile.add_theme_stylebox_override("normal", normal)
		tile.add_theme_stylebox_override("hover", hover)
		tile.add_theme_stylebox_override("pressed", hover)

		var cap_i: int = i
		tile.mouse_entered.connect(func() -> void: _select_backpack_slot(cap_i))
		tile.pressed.connect(func() -> void: _select_backpack_slot(cap_i))

		if has_item:
			var icon_rect := TextureRect.new()
			icon_rect.set_anchors_preset(Control.PRESET_CENTER)
			icon_rect.anchor_left = 0.5
			icon_rect.anchor_top = 0.5
			icon_rect.anchor_right = 0.5
			icon_rect.anchor_bottom = 0.5
			icon_rect.offset_left = -28.0
			icon_rect.offset_top = -28.0
			icon_rect.offset_right = 28.0
			icon_rect.offset_bottom = 28.0
			icon_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
			icon_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			icon_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			icon_rect.texture = _get_item_icon(item_id)
			tile.add_child(icon_rect)

			var qty_badge := PanelContainer.new()
			qty_badge.mouse_filter = Control.MOUSE_FILTER_IGNORE
			qty_badge.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
			qty_badge.anchor_left = 1.0
			qty_badge.anchor_top = 1.0
			qty_badge.anchor_right = 1.0
			qty_badge.anchor_bottom = 1.0
			qty_badge.offset_left = -36.0
			qty_badge.offset_top = -22.0
			qty_badge.offset_right = -4.0
			qty_badge.offset_bottom = -4.0
			var qb_st := StyleBoxFlat.new()
			qb_st.bg_color = Color(0.20, 0.14, 0.10, 0.88)
			qb_st.corner_radius_top_left = 4
			qb_st.corner_radius_top_right = 4
			qb_st.corner_radius_bottom_left = 4
			qb_st.corner_radius_bottom_right = 4
			qb_st.content_margin_left = 4
			qb_st.content_margin_right = 4
			qb_st.content_margin_top = 1
			qb_st.content_margin_bottom = 1
			qty_badge.add_theme_stylebox_override("panel", qb_st)

			var q_lbl := Label.new()
			q_lbl.text = "×%d" % qty
			q_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			q_lbl.add_theme_color_override("font_color", Color(0.99, 0.95, 0.84, 1.0))
			q_lbl.add_theme_font_size_override("font_size", 11)
			qty_badge.add_child(q_lbl)
			tile.add_child(qty_badge)
		else:
			var empty_lbl := Label.new()
			empty_lbl.set_anchors_preset(Control.PRESET_CENTER)
			empty_lbl.anchor_left = 0.5
			empty_lbl.anchor_top = 0.5
			empty_lbl.anchor_right = 0.5
			empty_lbl.anchor_bottom = 0.5
			empty_lbl.offset_left = -16.0
			empty_lbl.offset_top = -10.0
			empty_lbl.offset_right = 16.0
			empty_lbl.offset_bottom = 10.0
			empty_lbl.text = "%02d" % (i + 1)
			empty_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			empty_lbl.add_theme_color_override("font_color", Color(0.64, 0.58, 0.50, 0.8))
			empty_lbl.add_theme_font_size_override("font_size", 12)
			tile.add_child(empty_lbl)

		_backpack_grid.add_child(tile)

	_backpack_summary_lbl.text = "占用 %d / %d 格 · 共 %d 件 · 现金 ¥%d" % [used, GameSession.inventory.capacity, total_items, GameSession.cash]
	if _selected_bag_slot >= 0 and not str(GameSession.inventory.get_slot(_selected_bag_slot).get("item_id", "")).is_empty():
		_select_backpack_slot(_selected_bag_slot)
	else:
		_select_backpack_slot(first_occupied)


func _build_stall_modal() -> void:
	_stall_panel = _create_centered_modal(Vector2(860.0, 495.0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_stall_panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	var title := Label.new()
	title.text = "【粗布地摊 · 摆货定价与营业】"
	title.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	title.add_theme_font_size_override("font_size", 18)
	header.add_child(title)

	_stall_status_hint = Label.new()
	_stall_status_hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stall_status_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_stall_status_hint.add_theme_color_override("font_color", Color(0.35, 0.27, 0.20, 1.0))
	_stall_status_hint.add_theme_font_size_override("font_size", 13)
	header.add_child(_stall_status_hint)

	root.add_child(HSeparator.new())

	var split := HBoxContainer.new()
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	split.add_theme_constant_override("separation", 16)
	root.add_child(split)

	var left_col := VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.add_theme_constant_override("separation", 6)
	split.add_child(left_col)
	var l_head := Label.new()
	l_head.text = "地摊 4 格货位（实物件数随买卖实时增减）"
	l_head.add_theme_color_override("font_color", Color(0.28, 0.20, 0.15, 1.0))
	l_head.add_theme_font_size_override("font_size", 13)
	left_col.add_child(l_head)
	_stall_slots_box = VBoxContainer.new()
	_stall_slots_box.add_theme_constant_override("separation", 6)
	left_col.add_child(_stall_slots_box)

	var right_col := VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	split.add_child(right_col)
	var r_head := Label.new()
	r_head.text = "背包现货（一键铺上粗布毯）"
	r_head.add_theme_color_override("font_color", Color(0.28, 0.20, 0.15, 1.0))
	r_head.add_theme_font_size_override("font_size", 13)
	right_col.add_child(r_head)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_child(scroll)
	_stall_bag_box = VBoxContainer.new()
	_stall_bag_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stall_bag_box.add_theme_constant_override("separation", 6)
	scroll.add_child(_stall_bag_box)

	root.add_child(HSeparator.new())
	var footer := HBoxContainer.new()
	footer.add_theme_constant_override("separation", 10)
	root.add_child(footer)

	_stall_toggle_btn = _make_btn("开张营业", Color(0.22, 0.54, 0.34, 1.0), Color(0.98, 0.97, 0.93, 1.0))
	_stall_toggle_btn.pressed.connect(func() -> void:
		if GameSession.stall.is_open:
			GameSession.stall.close_stall()
		else:
			GameSession.stall.open_stall(blanket_stall.global_position)
		EventBus.stall_changed.emit()
	)
	footer.add_child(_stall_toggle_btn)

	_stall_pack_btn = _make_btn("收摊起身（货回背包）")
	_stall_pack_btn.pressed.connect(func() -> void:
		_pack_up_and_clear_blanket()
		_close_modal_panel()
	)
	footer.add_child(_stall_pack_btn)

	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(spacer)

	var close_b := _make_btn("关闭 [F / Esc]")
	close_b.pressed.connect(_close_modal_panel)
	footer.add_child(close_b)


func _populate_stall_ui() -> void:
	_clear_children_now(_stall_slots_box)
	_clear_children_now(_stall_bag_box)

	_stall_status_hint.text = "当前：%s · 毯上共 %d 件货物" % [
		("营业中（顾客上门后按 E 确认）" if GameSession.stall.is_open else "暂休中"),
		GameSession.stall.total_stock()
	]
	_stall_toggle_btn.text = "暂停营业" if GameSession.stall.is_open else "开张营业！"

	for idx in range(GameSession.stall.max_slots):
		var s: Dictionary = GameSession.stall.slots[idx]
		var item_id := str(s.get("item_id", ""))
		var qty := int(s.get("qty", 0))
		var price := int(s.get("unit_price", 0))

		var row_card := PanelContainer.new()
		var st := _make_paper_style(Color(0.99, 0.97, 0.92, 1.0), Color(0.45, 0.34, 0.26, 0.65), 4)
		st.shadow_size = 0
		st.content_margin_left = 10
		st.content_margin_right = 10
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		row_card.add_theme_stylebox_override("panel", st)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		row_card.add_child(hbox)

		if item_id.is_empty() or qty <= 0:
			var empty := Label.new()
			empty.text = "摊位格 %d：空置（从右侧背包选择货物上架）" % (idx + 1)
			empty.add_theme_color_override("font_color", Color(0.60, 0.53, 0.45, 1.0))
			empty.add_theme_font_size_override("font_size", 12)
			hbox.add_child(empty)
		else:
			var ico := TextureRect.new()
			ico.custom_minimum_size = Vector2(28.0, 28.0)
			ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
			ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
			ico.texture = _get_item_icon(item_id)
			hbox.add_child(ico)

			var info := DataRegistry.get_item(item_id)
			var base_sell := int(info.get("base_sell_price", 10))
			var lbl := Label.new()
			lbl.text = "%s ×%d  (参¥%d)" % [str(info.get("name", item_id)), qty, base_sell]
			lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			lbl.add_theme_color_override("font_color", Color(0.2, 0.14, 0.1, 1.0))
			lbl.add_theme_font_size_override("font_size", 13)
			hbox.add_child(lbl)

			var p_lbl := Label.new()
			p_lbl.text = "¥%d" % price
			p_lbl.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
			p_lbl.add_theme_font_size_override("font_size", 14)
			hbox.add_child(p_lbl)

			var slot_cap: int = idx
			var cur_p: int = price
			var minus_b := _make_btn("-1")
			minus_b.pressed.connect(func() -> void:
				GameSession.stall.set_slot_price(slot_cap, cur_p - 1)
				EventBus.stall_changed.emit()
			)
			hbox.add_child(minus_b)

			var plus_b := _make_btn("+1")
			plus_b.pressed.connect(func() -> void:
				GameSession.stall.set_slot_price(slot_cap, cur_p + 1)
				EventBus.stall_changed.emit()
			)
			hbox.add_child(plus_b)

			var ret_b := _make_btn("下架")
			ret_b.pressed.connect(func() -> void:
				GameSession.return_stall_slot_to_inventory(slot_cap)
			)
			hbox.add_child(ret_b)

		_stall_slots_box.add_child(row_card)

	var any_bag := false
	for inv_idx in range(GameSession.inventory.capacity):
		var slot := GameSession.inventory.get_slot(inv_idx)
		var item_id := str(slot.get("item_id", ""))
		var qty := int(slot.get("qty", 0))
		if item_id.is_empty() or qty <= 0:
			continue
		var info := DataRegistry.get_item(item_id)
		var base_sell := int(info.get("base_sell_price", 0))
		if base_sell <= 0:
			continue
		any_bag = true
		var default_price := base_sell + 2

		var card := PanelContainer.new()
		var st2 := _make_paper_style(Color(0.98, 0.96, 0.90, 1.0), Color(0.45, 0.34, 0.26, 0.55), 4)
		st2.shadow_size = 0
		st2.content_margin_left = 10
		st2.content_margin_right = 10
		st2.content_margin_top = 6
		st2.content_margin_bottom = 6
		card.add_theme_stylebox_override("panel", st2)

		var hbox := HBoxContainer.new()
		hbox.add_theme_constant_override("separation", 6)
		card.add_child(hbox)

		var ico := TextureRect.new()
		ico.custom_minimum_size = Vector2(28.0, 28.0)
		ico.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ico.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		ico.texture = _get_item_icon(item_id)
		hbox.add_child(ico)

		var lbl := Label.new()
		lbl.text = "%s ×%d  (标¥%d)" % [str(info.get("name", item_id)), qty, default_price]
		lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		lbl.add_theme_color_override("font_color", Color(0.2, 0.14, 0.1, 1.0))
		lbl.add_theme_font_size_override("font_size", 13)
		hbox.add_child(lbl)

		var cap_inv: int = inv_idx
		var cap_qty: int = qty
		var cap_price: int = default_price
		var add2 := _make_btn("上架+2", Color(0.84, 0.72, 0.52, 1.0))
		add2.pressed.connect(func() -> void:
			GameSession.move_inventory_to_stall(cap_inv, mini(2, cap_qty), cap_price)
		)
		hbox.add_child(add2)

		var add_all := _make_btn("全上")
		add_all.pressed.connect(func() -> void:
			GameSession.move_inventory_to_stall(cap_inv, cap_qty, cap_price)
		)
		hbox.add_child(add_all)

		_stall_bag_box.add_child(card)

	if not any_bag:
		var empty_bag := Label.new()
		empty_bag.text = "背包暂无可售商品，可去北侧供销社或副食店进货。"
		empty_bag.autowrap_mode = TextServer.AUTOWRAP_WORD
		empty_bag.add_theme_color_override("font_color", Color(0.55, 0.45, 0.38, 1.0))
		empty_bag.add_theme_font_size_override("font_size", 13)
		_stall_bag_box.add_child(empty_bag)


func _build_shop_modal() -> void:
	_shop_panel = _create_centered_modal(Vector2(740.0, 470.0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_shop_panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_shop_title_lbl = Label.new()
	_shop_title_lbl.text = "【供销社批发部 · 进货补给】"
	_shop_title_lbl.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	_shop_title_lbl.add_theme_font_size_override("font_size", 18)
	header.add_child(_shop_title_lbl)

	_shop_cash_lbl = Label.new()
	_shop_cash_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shop_cash_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_shop_cash_lbl.add_theme_color_override("font_color", Color(0.18, 0.42, 0.24, 1.0))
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
	_shop_feedback_lbl.add_theme_color_override("font_color", Color(0.36, 0.28, 0.22, 1.0))
	_shop_feedback_lbl.add_theme_font_size_override("font_size", 13)
	footer.add_child(_shop_feedback_lbl)

	var close_b := _make_btn("离开柜台 [E / Esc]")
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

		var card := PanelContainer.new()
		var st := _make_paper_style(Color(0.99, 0.97, 0.92, 1.0), Color(0.45, 0.34, 0.26, 0.6), 4)
		st.shadow_size = 0
		st.content_margin_left = 12
		st.content_margin_right = 12
		st.content_margin_top = 6
		st.content_margin_bottom = 6
		card.add_theme_stylebox_override("panel", st)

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
		name_lbl.text = "%s" % str(info.get("name", item_id))
		name_lbl.custom_minimum_size = Vector2(105, 0)
		name_lbl.add_theme_color_override("font_color", Color(0.2, 0.14, 0.1, 1.0))
		name_lbl.add_theme_font_size_override("font_size", 14)
		hbox.add_child(name_lbl)

		var price_lbl := Label.new()
		price_lbl.text = "批发进价 ¥%d  ·  街坊参考卖价 ¥%d  ·  背包已有 %d" % [buy_p, sell_p, in_bag]
		price_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		price_lbl.add_theme_color_override("font_color", Color(0.32, 0.25, 0.20, 1.0))
		price_lbl.add_theme_font_size_override("font_size", 13)
		hbox.add_child(price_lbl)

		var cap_id: String = str(item_id)
		var b1 := _make_btn("进货 +1 (¥%d)" % buy_p, Color(0.84, 0.72, 0.52, 1.0))
		b1.pressed.connect(func() -> void: _buy_wholesale(cap_id, 1))
		hbox.add_child(b1)

		var b3 := _make_btn("进货 +3 (¥%d)" % (buy_p * 3), Color(0.76, 0.31, 0.22, 1.0), Color(0.99, 0.96, 0.90, 1.0))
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


func _build_trade_modal() -> void:
	_trade_panel = _create_centered_modal(Vector2(470.0, 265.0))
	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	_trade_panel.add_child(root)

	var header := HBoxContainer.new()
	root.add_child(header)
	_trade_tag_lbl = Label.new()
	_trade_tag_lbl.text = "【交易确认】"
	_trade_tag_lbl.add_theme_font_size_override("font_size", 17)
	header.add_child(_trade_tag_lbl)

	_trade_timer_lbl = Label.new()
	_trade_timer_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_timer_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_trade_timer_lbl.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	_trade_timer_lbl.add_theme_font_size_override("font_size", 14)
	header.add_child(_trade_timer_lbl)

	_trade_bar = ProgressBar.new()
	_trade_bar.show_percentage = false
	_trade_bar.custom_minimum_size = Vector2(0.0, 10.0)
	_trade_bar.max_value = 100.0
	_trade_bar.value = 100.0
	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.84, 0.78, 0.68, 1.0)
	bar_bg.corner_radius_top_left = 4
	bar_bg.corner_radius_top_right = 4
	bar_bg.corner_radius_bottom_left = 4
	bar_bg.corner_radius_bottom_right = 4
	_trade_bar.add_theme_stylebox_override("background", bar_bg)
	_trade_bar_fill = StyleBoxFlat.new()
	_trade_bar_fill.bg_color = Color(0.24, 0.64, 0.36, 1.0)
	_trade_bar_fill.corner_radius_top_left = 4
	_trade_bar_fill.corner_radius_top_right = 4
	_trade_bar_fill.corner_radius_bottom_left = 4
	_trade_bar_fill.corner_radius_bottom_right = 4
	_trade_bar.add_theme_stylebox_override("fill", _trade_bar_fill)
	root.add_child(_trade_bar)

	var body_card := PanelContainer.new()
	var bst := _make_paper_style(Color(0.99, 0.97, 0.92, 1.0), Color(0.45, 0.34, 0.26, 0.65), 4)
	bst.shadow_size = 0
	bst.content_margin_left = 12
	bst.content_margin_right = 12
	bst.content_margin_top = 10
	bst.content_margin_bottom = 10
	body_card.add_theme_stylebox_override("panel", bst)
	root.add_child(body_card)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	body_card.add_child(row)

	_trade_icon = TextureRect.new()
	_trade_icon.custom_minimum_size = Vector2(58.0, 58.0)
	_trade_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_trade_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row.add_child(_trade_icon)

	var info_vb := VBoxContainer.new()
	info_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info_vb.add_theme_constant_override("separation", 4)
	row.add_child(info_vb)

	_trade_item_lbl = Label.new()
	_trade_item_lbl.add_theme_color_override("font_color", Color(0.20, 0.14, 0.10, 1.0))
	_trade_item_lbl.add_theme_font_size_override("font_size", 16)
	info_vb.add_child(_trade_item_lbl)

	_trade_price_lbl = Label.new()
	_trade_price_lbl.add_theme_color_override("font_color", Color(0.722, 0.231, 0.165, 1.0))
	_trade_price_lbl.add_theme_font_size_override("font_size", 14)
	info_vb.add_child(_trade_price_lbl)

	_trade_profit_lbl = Label.new()
	_trade_profit_lbl.add_theme_font_size_override("font_size", 13)
	info_vb.add_child(_trade_profit_lbl)

	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 12)
	root.add_child(actions)

	_trade_accept_btn = _make_btn("确认成交", Color(0.22, 0.54, 0.34, 1.0), Color(0.98, 0.97, 0.93, 1.0))
	_trade_accept_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_accept_btn.pressed.connect(_on_trade_accept_pressed)
	actions.add_child(_trade_accept_btn)

	_trade_reject_btn = _make_btn("拒绝不卖", Color(0.84, 0.72, 0.58, 1.0))
	_trade_reject_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_trade_reject_btn.pressed.connect(_on_trade_reject_pressed)
	actions.add_child(_trade_reject_btn)


# ==============================================================================
# Lighting, Environment & Verification Capture
# ==============================================================================

func _apply_mood(evening: bool, immediate: bool) -> void:
	is_evening = evening
	var target_tint := Color(0.56, 0.54, 0.72, 1.0) if evening else Color(1.0, 0.985, 0.95, 1.0)
	var glow_alpha := 0.88 if evening else 0.0
	var dusk_val := 1.0 if evening else 0.0
	hud_time_label.text = "1998年 · 初秋 · 傍晚华灯" if evening else "1998年 · 初秋 · 午后"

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

	for lamp in get_tree().get_nodes_in_group("streetlamp_glow_anchor"):
		var g := Sprite2D.new()
		g.texture = gl_tex
		g.material = mat
		g.position = Vector2(0, -182)
		g.scale = Vector2(2.6, 2.6)
		g.z_index = 4
		g.modulate.a = 0.0
		lamp.add_child(g)
		_lamp_glows.append(g)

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


func _setup_willow_phases() -> void:
	var idx := 0
	for tree in get_tree().get_nodes_in_group("willow_sway"):
		var sp := tree as Sprite2D
		if sp and sp.material is ShaderMaterial:
			var dup := sp.material.duplicate() as ShaderMaterial
			dup.set_shader_parameter("phase_offset", float(idx) * 2.1)
			sp.material = dup
		idx += 1


func _setup_interactable_labels() -> void:
	var titles := {
		"grandma": "王大娘",
		"student": "学生小芸",
		"blanket_stall": "粗布地摊",
		"coop": "双桥镇供销社",
		"grocery": "便民副食店",
		"lottery": "中国体育彩票",
	}
	for area in get_tree().get_nodes_in_group("interact_trigger"):
		var iid := str(area.get_meta("interact_id", ""))
		if titles.has(iid):
			area.set_meta("interact_title", titles[iid])


func _run_screenshot_capture() -> void:
	var out_dir := "/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf/sprites_2d_review"
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Wholesale purchase (tomato x2: cash 60 -> 40) + Backpack Icon UI
	var shop_res := GameSession.buy_shop_item("tomato", 2)
	assert(bool(shop_res.get("ok", false)), "Wholesale tomato x2 must succeed")
	assert(GameSession.cash == 40, "Cash must be 40 after tomato purchase")
	assert(GameSession.inventory.count_item("tomato") == 2, "Backpack must have 2 tomatoes")
	_apply_mood(false, true)
	_open_modal_panel("backpack")
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/town_2d_v2_backpack_icons.png")
	_close_modal_panel()

	# 2. Player faces DOWN at (975, 505), lays blanket in front, sits on stool, stocks 4 apples + 3 pears
	player.global_position = Vector2(975.0, 505.0)
	player.facing_dir = "down"
	if camera:
		camera.reset_smoothing()
	assert(_place_blanket_for_player(), "Blanket placement in front of player must succeed")
	assert(bool(player.get("is_sitting")), "Player must sit after placing blanket")
	assert(blanket_stall.visible, "BlanketStall must be visible on street")
	assert(blanket_stall.global_position.distance_to(Vector2(975.0, 581.0)) < 2.0, "Blanket must land in front of facing_dir down")

	var apple_slot := -1
	var pear_slot := -1
	for i in range(GameSession.inventory.capacity):
		var sl := GameSession.inventory.get_slot(i)
		if str(sl.get("item_id", "")) == "apple" and apple_slot == -1:
			apple_slot = i
		elif str(sl.get("item_id", "")) == "pear" and pear_slot == -1:
			pear_slot = i
	assert(apple_slot >= 0 and pear_slot >= 0, "Seeded apple & pear required")
	assert(GameSession.move_inventory_to_stall(apple_slot, 4, 16), "Stock apple x4 failed")
	assert(GameSession.move_inventory_to_stall(pear_slot, 3, 18), "Stock pear x3 failed")
	GameSession.stall.open_stall(blanket_stall.global_position)
	EventBus.stall_changed.emit()

	assert(int(blanket_stall.displayed_counts.get("apple", 0)) == 4, "Blanket must visually display 4 apples")
	assert(int(blanket_stall.displayed_counts.get("pear", 0)) == 3, "Blanket must visually display 3 pears")

	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/town_2d_v2_blanket_sit.png")

	# 3. Position Grandma & Xiaoyun at blanket sides, trigger Grandma haggle (16 -> <=15) & Xiaoyun normal offer
	grandma_npc.global_position = blanket_stall.global_position + grandma_npc.stall_stop_offset
	student_npc.global_position = blanket_stall.global_position + student_npc.stall_stop_offset
	assert(grandma_npc.force_start_offer_now(true, "apple"), "Grandma haggle offer must start")
	assert(student_npc.force_start_offer_now(false, "pear"), "Student offer must start")
	var gm_offer := grandma_npc.get_active_offer()
	var haggle_price := int(gm_offer.get("offer_price", 0))
	assert(bool(gm_offer.get("is_haggle", false)) and haggle_price < 16 and haggle_price >= 13, "Haggle price must be 13..15")

	_open_trade_card(grandma_npc)
	await get_tree().process_frame
	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/town_2d_v2_haggle_card.png")

	# 4. Confirm Grandma's haggle (+haggle_price), verify real-time apple decrease (4 -> 3) & Xiaoyun timeout!
	_on_trade_accept_pressed()
	assert(GameSession.cash == 40 + haggle_price, "Cash must update cleanly with haggle revenue")
	assert(GameSession.economy.daily_sales_revenue == haggle_price, "Daily sales revenue must match haggle price")
	assert(int(GameSession.stall.slots[0].get("qty", 0)) == 3, "Stall apple slot qty must drop 4 -> 3")
	assert(int(blanket_stall.displayed_counts.get("apple", 0)) == 3, "Blanket visual apple sprites must drop 4 -> 3")

	# Expire Xiaoyun's patience bar cleanly
	student_npc._patience_left = 0.02
	for _i in range(6):
		await get_tree().physics_frame
		await get_tree().process_frame
	assert(not student_npc.has_pending_trade(), "Xiaoyun pending trade must clear after 12s timeout")
	assert(GameSession.cash == 40 + haggle_price, "Cash must not change when customer times out")

	await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir + "/town_2d_v2_post_sale_and_timeout.png")

	# 5. Pack up blanket stall -> sits player up & returns remaining stock cleanly
	_pack_up_and_clear_blanket()
	assert(not blanket_stall.visible, "Blanket must hide on pack-up")
	assert(not bool(player.get("is_sitting")), "Player must stand up on pack-up")
	assert(GameSession.stall.get_stocked_entries().is_empty(), "Stall must be empty after pack-up")
	assert(GameSession.inventory.count_item("apple") == 3, "3 leftover apples must return to backpack")
	assert(GameSession.inventory.count_item("pear") == 3, "3 leftover pears must return to backpack")

	print("V2_CORE_LOOP_VERIFIED cash=%d haggle_price=%d" % [GameSession.cash, haggle_price])
	print("CAPTURED_DEMO_SHOTS_OK")
	get_tree().quit(0)
