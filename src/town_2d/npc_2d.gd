class_name Npc2D
extends CharacterBody2D
## Door-to-door pedestrian & blanket-stall customer NPC with true 4-direction walk animations,
## automatic smooth detour steering around a blocking player, and inline E/F trade ring.

signal trade_offer_started(npc: Npc2D, offer: Dictionary)
signal trade_offer_timed_out(npc: Npc2D, offer: Dictionary)
signal trade_clicked(npc: Npc2D)
signal trip_finished(npc: Npc2D)

enum State {
	EMERGING,
	WALKING_ROUTE,
	APPROACH_STALL,
	BROWSING,
	WAITING_CONFIRM,
	TALKING,
	ENTERING_DEST,
}

@export var npc_id: String = "grandma"
@export var archetype: String = "grandma"
@export var display_name: String = "王大娘"
@export var move_speed: float = 64.0
@export var preferred_items: PackedStringArray = PackedStringArray(["apple", "pear"])
@export var stall_stop_offset: Vector2 = Vector2(-108, 22)
@export var patience_duration: float = 12.0
@export var price_tolerance: float = 1.15
@export var haggle_chance: float = 0.55
@export var base_desire: float = 14.0
@export var desire_threshold: float = 65.0
@export var desire_decay_per_sec: float = 2.4
@export var post_trade_cooldown: float = 20.0

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

const PASSIVE_NOTICE_RADIUS: float = 120.0

var state: State = State.EMERGING
var buy_desire: float = 14.0
var has_bought_this_trip: bool = false
var passed_stall_without_buying: bool = false
var knows_stall_open: bool = false
var _trip_willing_roll: float = 0.5
var archetype_config: Dictionary = {}
var origin_bldg_id: String = ""
var dest_bldg_id: String = ""
var route_waypoints: PackedVector2Array = PackedVector2Array()

var _route_idx: int = 0
var _last_h_dir: float = 1.0
var _facing_dir: String = "down"
var _state_timer: float = 0.0
var _shop_cooldown: float = 4.0
var _interest_check_timer: float = 3.5
var _approach_timeout: float = 0.0
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO
var _avoid_side: float = 0.0
var _player_ref: Node2D = null
var _stall_active_on_ground: bool = false
var _stall_anchor: Vector2 = Vector2.ZERO
var _active_offer: Dictionary = {}
var _patience_left: float = 0.0
var _rng := RandomNumberGenerator.new()

var _overhead_box: PanelContainer = null
var _bubble_btn: Button = null
var _bubble_normal_style: StyleBoxFlat = null
var _patience_bar: ProgressBar = null
var _patience_fill_style: StyleBoxFlat = null
var _offer_base_text: String = ""
var _last_countdown_sec: int = -1
var _bubble_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	buy_desire = _rng.randf_range(8.0, 20.0)
	_trip_willing_roll = _rng.randf()
	_shop_cooldown = _rng.randf_range(1.5, 4.0)
	_interest_check_timer = 0.3
	_build_overhead_ui()
	_stuck_anchor = global_position


func set_player_ref(p_player: Node2D) -> void:
	_player_ref = p_player


func configure_archetype(cfg: Dictionary, chosen_name: String, chosen_speed: float) -> void:
	archetype_config = cfg.duplicate(true)
	archetype = str(cfg.get("id", archetype))
	display_name = chosen_name
	move_speed = chosen_speed
	var prefs_raw: Variant = cfg.get("preferred_items", [])
	if prefs_raw is Array:
		var prefs_arr: Array[String] = []
		for p in prefs_raw:
			prefs_arr.append(str(p))
		preferred_items = PackedStringArray(prefs_arr)
	price_tolerance = float(cfg.get("price_tolerance", price_tolerance))
	haggle_chance = float(cfg.get("haggle_chance", haggle_chance))


func start_trip(waypoints: PackedVector2Array, p_origin_id: String, p_dest_id: String, start_midway: bool = false) -> void:
	route_waypoints = waypoints
	origin_bldg_id = p_origin_id
	dest_bldg_id = p_dest_id
	has_bought_this_trip = false
	passed_stall_without_buying = false
	knows_stall_open = false
	_trip_willing_roll = _rng.randf()
	if route_waypoints.is_empty():
		return

	if start_midway and route_waypoints.size() >= 3:
		var mid_idx := _rng.randi_range(1, route_waypoints.size() - 2)
		var p_a := route_waypoints[mid_idx]
		var p_b := route_waypoints[mid_idx + 1]
		global_position = p_a.lerp(p_b, _rng.randf_range(0.15, 0.75))
		_route_idx = mid_idx + 1
		modulate.a = 1.0
		state = State.WALKING_ROUTE
		_play_walk_anim(p_b - p_a)
	else:
		global_position = route_waypoints[0]
		_route_idx = 1 if route_waypoints.size() > 1 else 0
		modulate.a = 0.0
		state = State.EMERGING
		_state_timer = 0.42
		_play_walk_anim(Vector2(0.0, 1.0))
	_stuck_anchor = global_position
	_stuck_timer = 0.0


func set_stall_active(active: bool, pos: Vector2) -> void:
	_stall_active_on_ground = active
	if pos != Vector2.ZERO:
		_stall_anchor = pos
	if not active:
		cancel_pending_trade()


func set_talking(active: bool) -> void:
	if active:
		state = State.TALKING
		velocity = Vector2.ZERO
		if _player_ref != null and is_instance_valid(_player_ref):
			var diff := _player_ref.global_position - global_position
			if absf(diff.x) > absf(diff.y) * 1.15:
				_facing_dir = "right" if diff.x >= 0.0 else "left"
			else:
				_facing_dir = "down" if diff.y >= 0.0 else "up"
		else:
			_facing_dir = "down"
		_play_anim("idle_" + _facing_dir)
	elif state == State.TALKING:
		_resume_route()


func has_pending_trade() -> bool:
	return state == State.WAITING_CONFIRM and not _active_offer.is_empty()


func get_active_offer() -> Dictionary:
	return _active_offer.duplicate()


func get_remaining_patience() -> float:
	return _patience_left


func boost_patience_floor(min_sec: float = 3.0) -> void:
	if has_pending_trade() and _patience_left < min_sec:
		_patience_left = min_sec
		_update_patience_visual()


func cancel_pending_trade() -> void:
	_clear_pending_offer()
	if state == State.APPROACH_STALL or state == State.BROWSING or state == State.WAITING_CONFIRM:
		_resume_route()


func resolve_trade(accepted: bool, remark: String) -> void:
	_clear_pending_offer()
	knows_stall_open = true
	passed_stall_without_buying = true
	if accepted:
		has_bought_this_trip = true
	buy_desire = base_desire * 0.4
	_shop_cooldown = _rng.randf_range(post_trade_cooldown - 2.0, post_trade_cooldown + 4.0)
	if not remark.is_empty():
		show_bubble(remark, 2.8)
	_resume_route()
	if not accepted and route_waypoints.is_empty():
		_last_h_dir = -1.0 if global_position.x <= _stall_anchor.x else 1.0


func _wants_to_buy_current_stall() -> bool:
	if has_bought_this_trip or passed_stall_without_buying:
		return false
	if not _stall_active_on_ground or not GameSession.stall.is_open:
		return false
	var stocked := GameSession.stall.get_stocked_entries()
	if stocked.is_empty():
		return false
	var threshold := 0.56
	match archetype:
		"grandma":
			threshold = 0.44
		"worker":
			threshold = 0.52
		"student":
			threshold = 0.54
		_:
			threshold = 0.58
	if _has_preferred_item_stocked():
		threshold -= 0.22
	var bonus: float = GameSession.npc_flow.desire_bonus_for_stock(stocked, preferred_items)
	var eff_roll := _trip_willing_roll - clampf(bonus * 0.005, 0.0, 0.14)
	return eff_roll <= (1.0 - threshold)


func on_hear_shout(origin: Vector2, max_radius: float = 240.0) -> Dictionary:
	if state == State.WAITING_CONFIRM or state == State.TALKING or state == State.BROWSING or state == State.ENTERING_DEST or state == State.APPROACH_STALL:
		return {"heard": false, "desire": buy_desire, "approaching": false}
	if has_bought_this_trip or passed_stall_without_buying:
		return {"heard": false, "desire": buy_desire, "approaching": false}
	var dist := global_position.distance_to(origin)
	if dist > max_radius:
		return {"heard": false, "desire": buy_desire, "approaching": false}
	if knows_stall_open:
		return {"heard": true, "desire": buy_desire, "approaching": false}

	# Shouting only brings awareness of the stall; it never alters innate purchase willingness.
	knows_stall_open = true
	var stall_ready: bool = _stall_active_on_ground and GameSession.stall.is_open and not GameSession.stall.get_stocked_entries().is_empty()
	if stall_ready and _wants_to_buy_current_stall():
		state = State.APPROACH_STALL
		_approach_timeout = 13.0
		_shop_cooldown = 0.0
		show_bubble("听着新鲜，过去瞧瞧~" if archetype == "grandma" else "前面有摊子，过去看看！", 2.2)
		return {"heard": true, "desire": buy_desire, "approaching": true}

	passed_stall_without_buying = true
	if global_position.x != origin.x:
		_last_h_dir = 1.0 if origin.x > global_position.x else -1.0
	return {"heard": true, "desire": buy_desire, "approaching": false}


func _has_preferred_item_stocked() -> bool:
	var stocked := GameSession.stall.get_stocked_entries()
	for pref in preferred_items:
		for entry in stocked:
			if str(entry.get("item_id", "")) == str(pref):
				return true
	return false


func force_start_offer_now(force_haggle: bool = false, prefer_item: String = "") -> bool:
	_stall_active_on_ground = true
	var offer := _try_build_offer(force_haggle, prefer_item, force_haggle)
	if offer.is_empty():
		return false
	_enter_waiting_confirm(offer)
	return true


func show_bubble(text: String, duration: float = 2.4) -> void:
	if _bubble_btn == null or _overhead_box == null:
		return
	if _bubble_normal_style:
		_bubble_normal_style.border_color = Color(0.231, 0.165, 0.118, 1.0)
	_offer_base_text = ""
	_last_countdown_sec = -1
	_bubble_btn.text = text
	_bubble_btn.visible = true
	if _patience_bar:
		_patience_bar.visible = false
	_overhead_box.visible = true
	_bubble_timer = duration
	_reposition_overhead_ui()


func _evaluate_passive_interest(delta: float, stall_ready: bool) -> bool:
	if not stall_ready or _shop_cooldown > 0.0 or has_bought_this_trip or passed_stall_without_buying or knows_stall_open:
		return false
	_interest_check_timer -= delta
	if _interest_check_timer > 0.0:
		return false
	_interest_check_timer = 0.35

	var dist := global_position.distance_to(_stall_anchor)
	if dist > PASSIVE_NOTICE_RADIUS:
		return false
	knows_stall_open = true
	if _wants_to_buy_current_stall():
		return true
	passed_stall_without_buying = true
	return false


func _apply_player_avoidance(desired_dir: Vector2) -> Vector2:
	if _player_ref == null or not is_instance_valid(_player_ref):
		_avoid_side = 0.0
		return desired_dir
	var to_player := _player_ref.global_position - global_position
	var dist := to_player.length()
	if dist > 112.0:
		_avoid_side = 0.0
		return desired_dir
	if dist >= 88.0:
		return desired_dir

	var p_dir := to_player / maxf(1.0, dist)
	# Only steer if the player is roughly ahead or very close
	if p_dir.dot(desired_dir) <= -0.25 and dist > 48.0:
		return desired_dir

	var perp_pos := Vector2(-desired_dir.y, desired_dir.x)
	if is_zero_approx(_avoid_side):
		_avoid_side = 1.0 if perp_pos.dot(to_player) <= 0.0 else -1.0
	var perp := perp_pos * _avoid_side

	var avoid_weight := clampf((88.0 - dist) / 48.0, 0.25, 1.0)
	var radial := -p_dir * clampf((54.0 - dist) / 36.0, 0.0, 0.95)
	var steered := desired_dir * (1.0 - 0.55 * avoid_weight) + perp * (1.18 * avoid_weight) + radial
	return steered.normalized() if steered.length_squared() > 0.001 else perp


func _physics_process(delta: float) -> void:
	if _shop_cooldown > 0.0:
		_shop_cooldown = maxf(0.0, _shop_cooldown - delta)

	if state == State.WALKING_ROUTE:
		if buy_desire > base_desire:
			buy_desire = maxf(base_desire, buy_desire - desire_decay_per_sec * delta)

	if state != State.WAITING_CONFIRM and _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and _overhead_box:
			_bubble_btn.visible = false
			if _patience_bar == null or not _patience_bar.visible:
				_overhead_box.visible = false

	_reposition_overhead_ui()

	if state == State.TALKING:
		velocity = Vector2.ZERO
		_play_anim("idle_" + _facing_dir)
		return

	var stall_ready: bool = _stall_active_on_ground and GameSession.stall.is_open and not GameSession.stall.get_stocked_entries().is_empty()

	match state:
		State.EMERGING:
			_state_timer -= delta
			modulate.a = clampf(1.0 - (_state_timer / 0.42), 0.0, 1.0)
			velocity = Vector2(0.0, move_speed * 0.55)
			move_and_slide()
			_play_walk_anim(velocity)
			if _state_timer <= 0.0:
				modulate.a = 1.0
				state = State.WALKING_ROUTE
				_stuck_anchor = global_position
				_stuck_timer = 0.0

		State.WALKING_ROUTE:
			if _evaluate_passive_interest(delta, stall_ready):
				state = State.APPROACH_STALL
				_approach_timeout = 13.0
				return

			if route_waypoints.is_empty() or _route_idx >= route_waypoints.size():
				_begin_entering_dest()
				return

			var wp: Vector2 = route_waypoints[_route_idx]
			var to_wp := wp - global_position
			if to_wp.length() <= 16.0:
				_route_idx += 1
				if _route_idx >= route_waypoints.size():
					_begin_entering_dest()
				return

			var dir := _apply_player_avoidance(to_wp.normalized())
			velocity = dir * move_speed
			move_and_slide()
			_play_walk_anim(velocity)

			_stuck_timer += delta
			if _stuck_timer >= 2.5:
				if global_position.distance_to(_stuck_anchor) < 12.0:
					_route_idx += 1
					if _route_idx >= route_waypoints.size():
						_begin_entering_dest()
				_stuck_anchor = global_position
				_stuck_timer = 0.0

		State.ENTERING_DEST:
			_state_timer -= delta
			modulate.a = clampf(_state_timer / 0.35, 0.0, 1.0)
			velocity = Vector2(0.0, -move_speed * 0.45)
			move_and_slide()
			_play_walk_anim(velocity)
			if _state_timer <= 0.0:
				modulate.a = 0.0
				trip_finished.emit(self)

		State.APPROACH_STALL:
			if not stall_ready:
				_resume_route()
				return
			_approach_timeout -= delta
			var dest: Vector2 = _stall_anchor + stall_stop_offset
			var to_dest: Vector2 = dest - global_position
			if to_dest.length() <= 14.0 or _approach_timeout <= 0.0:
				velocity = Vector2.ZERO
				state = State.BROWSING
				_state_timer = 0.85
				_play_anim("idle_down")
				show_bubble("挑挑看新鲜货~", 1.2)
				return

			var dir := _apply_player_avoidance(to_dest.normalized())
			velocity = dir * (move_speed * 1.15)
			move_and_slide()
			_play_walk_anim(velocity)

		State.BROWSING:
			velocity = Vector2.ZERO
			_play_anim("idle_down")
			if not stall_ready:
				_resume_route()
				return
			_state_timer -= delta
			if _state_timer <= 0.0:
				var offer := _try_build_offer(false, "", true)
				if offer.is_empty():
					_shop_cooldown = 8.0
					show_bubble("价格有点小贵，再逛逛~", 2.2)
					_resume_route()
				else:
					_enter_waiting_confirm(offer)

		State.WAITING_CONFIRM:
			velocity = Vector2.ZERO
			_play_anim("idle_down")
			if not stall_ready:
				cancel_pending_trade()
				return
			_patience_left = maxf(0.0, _patience_left - delta)
			_update_patience_visual()
			if _patience_left <= 0.0:
				var expired := _active_offer.duplicate()
				_clear_pending_offer()
				knows_stall_open = true
				passed_stall_without_buying = true
				buy_desire = base_desire * 0.4
				_shop_cooldown = _rng.randf_range(post_trade_cooldown - 2.0, post_trade_cooldown + 4.0)
				show_bubble("老板人呢？不等了，忙别的去~", 2.6)
				_resume_route()
				trade_offer_timed_out.emit(self, expired)


func _begin_entering_dest() -> void:
	state = State.ENTERING_DEST
	_state_timer = 0.35
	velocity = Vector2.ZERO


func _resume_route() -> void:
	state = State.WALKING_ROUTE
	modulate.a = 1.0
	_stuck_anchor = global_position
	_stuck_timer = 0.0


func _try_build_offer(force_haggle: bool, prefer_item: String, allow_regular_popup: bool = false) -> Dictionary:
	var stocked := GameSession.stall.get_stocked_entries()
	if stocked.is_empty():
		return {}

	var cfg := archetype_config
	if cfg.is_empty():
		var prefs: Array[String] = []
		for pref in preferred_items:
			prefs.append(str(pref))
		cfg = {
			"id": archetype,
			"preferred_items": prefs,
			"price_tolerance": price_tolerance,
			"haggle_chance": haggle_chance,
		}

	var first_item := prefer_item if not prefer_item.is_empty() else str(stocked[0].get("item_id", ""))
	var p_mult := GameSession.rumor.get_price_multiplier(GameSession.clock.day, first_item, GameSession.current_zone_id)
	var offer := GameSession.npc_flow.build_stall_trade_offer(
		cfg,
		stocked,
		Callable(DataRegistry, "get_item"),
		_rng,
		force_haggle,
		prefer_item,
		p_mult,
		GameSession.current_zone_id
	)
	if not offer.is_empty() and not allow_regular_popup:
		offer["is_regular_haggle"] = false
	return offer


func resolve_regular_haggle_choice(choice_id: String) -> Dictionary:
	if not has_pending_trade():
		return {"accepted": false, "final_price": 0, "reply": ""}
	return GameSession.npc_flow.resolve_regular_haggle(_active_offer, choice_id, _rng)


func _enter_waiting_confirm(offer: Dictionary) -> void:
	_active_offer = offer
	_patience_left = patience_duration
	_last_countdown_sec = -1
	state = State.WAITING_CONFIRM
	velocity = Vector2.ZERO
	_play_anim("idle_down")
	var item_name := str(offer.get("item_name", ""))
	var listed_price := int(offer.get("listed_price", 0))
	var offer_price := int(offer.get("offer_price", 0))
	if bool(offer.get("is_regular_haggle", false)):
		_offer_base_text = "%s 还价¥%d (原¥%d) [E]议价" % [item_name, offer_price, listed_price]
		if _bubble_normal_style:
			_bubble_normal_style.border_color = Color(0.722, 0.231, 0.165, 1.0)
	elif bool(offer.get("is_haggle", false)):
		_offer_base_text = "%s 还价¥%d (原¥%d) E/F" % [item_name, offer_price, listed_price]
		if _bubble_normal_style:
			_bubble_normal_style.border_color = Color(0.722, 0.231, 0.165, 1.0)
	else:
		_offer_base_text = "%s ¥%d E/F" % [item_name, offer_price]
		if _bubble_normal_style:
			_bubble_normal_style.border_color = Color(0.18, 0.48, 0.26, 1.0)
	_bubble_btn.visible = true
	if _patience_bar:
		_patience_bar.visible = true
	_overhead_box.visible = true
	_update_patience_visual()
	_reposition_overhead_ui()
	trade_offer_started.emit(self, offer.duplicate())


func _clear_pending_offer() -> void:
	_active_offer.clear()
	_patience_left = 0.0
	_offer_base_text = ""
	_last_countdown_sec = -1
	if _patience_bar:
		_patience_bar.visible = false
	if _bubble_btn and _bubble_timer <= 0.0:
		_bubble_btn.visible = false
	if _overhead_box and _bubble_timer <= 0.0:
		_overhead_box.visible = false


func _update_patience_visual() -> void:
	var sec := ceili(_patience_left)
	if not _offer_base_text.is_empty() and _bubble_btn and sec != _last_countdown_sec:
		_last_countdown_sec = sec
		_bubble_btn.text = "%s · %ds" % [_offer_base_text, sec]
		_reposition_overhead_ui()
	if _patience_bar == null:
		return
	var ratio := clampf(_patience_left / maxf(0.1, patience_duration), 0.0, 1.0)
	_patience_bar.value = ratio
	if _patience_fill_style:
		if ratio > 0.5:
			_patience_fill_style.bg_color = Color(0.24, 0.68, 0.36, 1.0)
		elif ratio > 0.25:
			_patience_fill_style.bg_color = Color(0.92, 0.62, 0.16, 1.0)
		else:
			_patience_fill_style.bg_color = Color(0.86, 0.24, 0.18, 1.0)


func _reposition_overhead_ui() -> void:
	if _overhead_box and _overhead_box.visible:
		_overhead_box.reset_size()
		_overhead_box.position = Vector2(-_overhead_box.size.x * 0.5, -148.0)


func _play_walk_anim(vel: Vector2) -> void:
	if vel.length_squared() < 0.25:
		_play_anim("idle_" + _facing_dir)
		return
	if absf(vel.x) > 4.0:
		_last_h_dir = 1.0 if vel.x >= 0.0 else -1.0
	if absf(vel.y) > absf(vel.x) * 1.1 and absf(vel.y) > 4.0:
		_facing_dir = "down" if vel.y > 0.0 else "up"
	else:
		_facing_dir = "right" if _last_h_dir >= 0.0 else "left"
	_play_anim("walk_" + _facing_dir)


func _play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	var actual_anim := anim_name
	if actual_anim.ends_with("_left"):
		sprite.flip_h = true
		actual_anim = actual_anim.substr(0, actual_anim.length() - 5) + "_right"
	else:
		sprite.flip_h = false
	if sprite.sprite_frames.has_animation(actual_anim):
		if sprite.animation != actual_anim:
			sprite.play(actual_anim)
		elif not sprite.is_playing():
			sprite.play()


func _build_overhead_ui() -> void:
	_overhead_box = PanelContainer.new()
	_overhead_box.name = "FusedTradeBubble"
	_overhead_box.visible = false
	_overhead_box.z_index = 28

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.973, 0.949, 0.894, 0.97)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.231, 0.165, 0.118, 1.0)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 8
	style.content_margin_right = 8
	style.content_margin_top = 4
	style.content_margin_bottom = 4
	_bubble_normal_style = style
	_overhead_box.add_theme_stylebox_override("panel", style)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 3)
	_overhead_box.add_child(vbox)

	_bubble_btn = Button.new()
	_bubble_btn.flat = true
	_bubble_btn.focus_mode = Control.FOCUS_NONE
	_bubble_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble_btn.add_theme_font_size_override("font_size", 11)
	_bubble_btn.add_theme_color_override("font_color", Color(0.2, 0.14, 0.1, 1.0))
	_bubble_btn.add_theme_color_override("font_hover_color", Color(0.722, 0.231, 0.165, 1.0))
	var empty_st := StyleBoxEmpty.new()
	_bubble_btn.add_theme_stylebox_override("normal", empty_st)
	_bubble_btn.add_theme_stylebox_override("hover", empty_st)
	_bubble_btn.add_theme_stylebox_override("pressed", empty_st)
	_bubble_btn.pressed.connect(func() -> void:
		if has_pending_trade():
			trade_clicked.emit(self)
	)
	vbox.add_child(_bubble_btn)

	_patience_bar = ProgressBar.new()
	_patience_bar.name = "IntegratedPatienceBar"
	_patience_bar.visible = false
	_patience_bar.show_percentage = false
	_patience_bar.min_value = 0.0
	_patience_bar.max_value = 1.0
	_patience_bar.value = 1.0
	_patience_bar.custom_minimum_size = Vector2(0.0, 4.0)
	_patience_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bg_st := StyleBoxFlat.new()
	bg_st.bg_color = Color(0.84, 0.78, 0.68, 0.85)
	bg_st.corner_radius_top_left = 2
	bg_st.corner_radius_top_right = 2
	bg_st.corner_radius_bottom_left = 2
	bg_st.corner_radius_bottom_right = 2
	_patience_fill_style = StyleBoxFlat.new()
	_patience_fill_style.bg_color = Color(0.24, 0.68, 0.36, 1.0)
	_patience_fill_style.corner_radius_top_left = 2
	_patience_fill_style.corner_radius_top_right = 2
	_patience_fill_style.corner_radius_bottom_left = 2
	_patience_fill_style.corner_radius_bottom_right = 2
	_patience_bar.add_theme_stylebox_override("background", bg_st)
	_patience_bar.add_theme_stylebox_override("fill", _patience_fill_style)
	vbox.add_child(_patience_bar)

	add_child(_overhead_box)
