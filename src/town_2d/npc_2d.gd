class_name Npc2D
extends CharacterBody2D
## Autonomous street-strolling & blanket-stall customer NPC with 12s trade confirmation & haggling.

signal trade_offer_started(npc: Npc2D, offer: Dictionary)
signal trade_offer_timed_out(npc: Npc2D, offer: Dictionary)
signal trade_clicked(npc: Npc2D)

enum State {
	PATROL_WALK,
	PATROL_PAUSE,
	APPROACH_STALL,
	BROWSING,
	WAITING_CONFIRM,
	TALKING,
}

@export var npc_id: String = "grandma"
@export var display_name: String = "王大娘"
@export var move_speed: float = 58.0
@export var patrol_min_x: float = 680.0
@export var patrol_max_x: float = 1120.0
@export var home_y: float = 590.0
@export var preferred_items: PackedStringArray = PackedStringArray(["apple", "pear"])
@export var stall_stop_offset: Vector2 = Vector2(-108, 22)
@export var patience_duration: float = 12.0
@export var price_tolerance: float = 1.15
@export var haggle_chance: float = 0.55

@onready var sprite: AnimatedSprite2D = $AnimatedSprite2D

var state: State = State.PATROL_WALK
var _patrol_dir: float = 1.0
var _state_timer: float = 0.0
var _shop_cooldown: float = 2.0
var _approach_timeout: float = 0.0
var _stall_active_on_ground: bool = false
var _stall_anchor: Vector2 = Vector2(1115.0, 591.0)
var _active_offer: Dictionary = {}
var _patience_left: float = 0.0
var _rng := RandomNumberGenerator.new()

var _overhead_box: VBoxContainer = null
var _bubble_btn: Button = null
var _patience_bar: ProgressBar = null
var _bar_fill_style: StyleBoxFlat = null
var _bubble_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	_patrol_dir = 1.0 if npc_id == "grandma" else -1.0
	_state_timer = _rng.randf_range(2.2, 4.0)
	_build_overhead_ui()
	_play_anim("walk_right" if _patrol_dir > 0.0 else "walk_left")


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
		_play_anim("idle_down")
	else:
		if state == State.TALKING:
			state = State.PATROL_PAUSE
			_state_timer = 1.2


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
		_enter_pause()


func resolve_trade(accepted: bool, remark: String) -> void:
	_clear_pending_offer()
	_shop_cooldown = 7.5
	if not remark.is_empty():
		show_bubble(remark, 2.8)
	_enter_pause()
	if not accepted:
		_patrol_dir = -1.0 if global_position.x <= _stall_anchor.x else 1.0


func force_start_offer_now(force_haggle: bool = false, prefer_item: String = "") -> bool:
	_stall_active_on_ground = true
	var offer := _try_build_offer(force_haggle, prefer_item)
	if offer.is_empty():
		return false
	_enter_waiting_confirm(offer)
	return true


func show_bubble(text: String, duration: float = 2.4) -> void:
	if _bubble_btn == null or _overhead_box == null:
		return
	_bubble_btn.text = text
	_bubble_btn.visible = true
	_overhead_box.visible = true
	_bubble_timer = duration
	_reposition_overhead_ui()


func _physics_process(delta: float) -> void:
	if _shop_cooldown > 0.0:
		_shop_cooldown = maxf(0.0, _shop_cooldown - delta)

	if state != State.WAITING_CONFIRM and _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and _overhead_box:
			_bubble_btn.visible = false
			if not _patience_bar.visible:
				_overhead_box.visible = false

	_reposition_overhead_ui()

	if state == State.TALKING:
		velocity = Vector2.ZERO
		_play_anim("idle_down")
		return

	var stall_ready: bool = _stall_active_on_ground and GameSession.stall.is_open and not GameSession.stall.get_stocked_entries().is_empty()

	match state:
		State.PATROL_WALK:
			if stall_ready and _shop_cooldown <= 0.0:
				state = State.APPROACH_STALL
				_approach_timeout = 10.0
				return

			var target_y_delta: float = clampf((home_y - global_position.y) * 1.4, -18.0, 18.0)
			velocity = Vector2(_patrol_dir * move_speed, target_y_delta)
			move_and_slide()

			if global_position.x <= patrol_min_x:
				global_position.x = patrol_min_x
				_patrol_dir = 1.0
				_enter_pause()
			elif global_position.x >= patrol_max_x:
				global_position.x = patrol_max_x
				_patrol_dir = -1.0
				_enter_pause()
			elif get_slide_collision_count() > 0:
				_patrol_dir = -_patrol_dir
				_enter_pause()
			else:
				_play_anim("walk_right" if _patrol_dir >= 0.0 else "walk_left")
				_state_timer -= delta
				if _state_timer <= 0.0:
					_enter_pause()

		State.PATROL_PAUSE:
			velocity = Vector2.ZERO
			_play_anim("idle_down")
			if stall_ready and _shop_cooldown <= 0.0:
				state = State.APPROACH_STALL
				_approach_timeout = 10.0
				return
			_state_timer -= delta
			if _state_timer <= 0.0:
				state = State.PATROL_WALK
				_state_timer = _rng.randf_range(2.6, 5.2)

		State.APPROACH_STALL:
			if not stall_ready:
				_enter_pause()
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

			var dir: Vector2 = to_dest.normalized()
			velocity = dir * (move_speed * 1.15)
			move_and_slide()
			if absf(velocity.x) > 4.0:
				_play_anim("walk_right" if velocity.x >= 0.0 else "walk_left")
			else:
				_play_anim("walk_right" if dest.x >= global_position.x else "walk_left")

		State.BROWSING:
			velocity = Vector2.ZERO
			_play_anim("idle_down")
			if not stall_ready:
				_enter_pause()
				return
			_state_timer -= delta
			if _state_timer <= 0.0:
				var offer := _try_build_offer(false, "")
				if offer.is_empty():
					_shop_cooldown = 7.0
					show_bubble("价格有点小贵，再逛逛~", 2.4)
					_enter_pause()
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
				_shop_cooldown = 7.5
				show_bubble("老板人呢？不等了，去别家看看~", 2.8)
				_enter_pause()
				_patrol_dir = -1.0 if global_position.x <= _stall_anchor.x else 1.0
				trade_offer_timed_out.emit(self, expired)


func _try_build_offer(force_haggle: bool, prefer_item: String) -> Dictionary:
	var stocked := GameSession.stall.get_stocked_entries()
	if stocked.is_empty():
		return {}

	var chosen: Dictionary = {}
	if not prefer_item.is_empty():
		for entry in stocked:
			if str(entry["item_id"]) == prefer_item:
				chosen = entry
				break
	if chosen.is_empty():
		for pref in preferred_items:
			for entry in stocked:
				if str(entry["item_id"]) == str(pref):
					chosen = entry
					break
			if not chosen.is_empty():
				break
	if chosen.is_empty():
		chosen = stocked[0]

	var item_id := str(chosen["item_id"])
	var slot_idx := int(chosen["slot_idx"])
	var listed_price := int(chosen["unit_price"])
	var info := DataRegistry.get_item(item_id)
	var item_name := str(info.get("name", item_id))
	var base_sell := maxi(1, int(info.get("base_sell_price", 10)))
	var max_accept := int(round(float(base_sell) * 1.45))

	if not force_haggle and listed_price > max_accept:
		return {}

	var is_haggle := force_haggle or (
		listed_price > 1 and (
			listed_price > int(round(float(base_sell) * price_tolerance))
			or _rng.randf() < haggle_chance
		)
	)
	var offer_price := listed_price
	if is_haggle:
		var trim := mini(listed_price - 1, _rng.randi_range(1, 3))
		offer_price = maxi(1, listed_price - trim)

	return {
		"slot_idx": slot_idx,
		"item_id": item_id,
		"item_name": item_name,
		"listed_price": listed_price,
		"offer_price": offer_price,
		"is_haggle": is_haggle,
		"qty": 1,
	}


func _enter_waiting_confirm(offer: Dictionary) -> void:
	_active_offer = offer
	_patience_left = patience_duration
	state = State.WAITING_CONFIRM
	velocity = Vector2.ZERO
	_play_anim("idle_down")
	var item_name := str(offer.get("item_name", ""))
	var offer_price := int(offer.get("offer_price", 0))
	if bool(offer.get("is_haggle", false)):
		_bubble_btn.text = "%s ¥%d 拿一份行不？[E]" % [item_name, offer_price]
	else:
		_bubble_btn.text = "买份%s ¥%d [E确认]" % [item_name, offer_price]
	_bubble_btn.visible = true
	_patience_bar.visible = true
	_overhead_box.visible = true
	_update_patience_visual()
	_reposition_overhead_ui()
	trade_offer_started.emit(self, offer.duplicate())


func _clear_pending_offer() -> void:
	_active_offer.clear()
	_patience_left = 0.0
	if _patience_bar:
		_patience_bar.visible = false
	if _bubble_btn and _bubble_timer <= 0.0:
		_bubble_btn.visible = false
	if _overhead_box and _bubble_timer <= 0.0:
		_overhead_box.visible = false


func _update_patience_visual() -> void:
	if _patience_bar == null or _bar_fill_style == null:
		return
	var ratio := clampf(_patience_left / maxf(0.1, patience_duration), 0.0, 1.0)
	_patience_bar.value = ratio * 100.0
	if ratio > 0.5:
		_bar_fill_style.bg_color = Color(0.24, 0.64, 0.36, 1.0)
	elif ratio > 0.25:
		_bar_fill_style.bg_color = Color(0.88, 0.60, 0.16, 1.0)
	else:
		_bar_fill_style.bg_color = Color(0.82, 0.24, 0.18, 1.0)


func _reposition_overhead_ui() -> void:
	if _overhead_box and _overhead_box.visible:
		_overhead_box.reset_size()
		_overhead_box.position = Vector2(-_overhead_box.size.x * 0.5, -148.0)


func _enter_pause() -> void:
	state = State.PATROL_PAUSE
	velocity = Vector2.ZERO
	_state_timer = _rng.randf_range(1.4, 2.6)
	_play_anim("idle_down")


func _play_anim(anim_name: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if sprite.sprite_frames.has_animation(anim_name) and sprite.animation != anim_name:
		sprite.play(anim_name)
	elif not sprite.is_playing():
		sprite.play()


func _build_overhead_ui() -> void:
	_overhead_box = VBoxContainer.new()
	_overhead_box.visible = false
	_overhead_box.z_index = 28
	_overhead_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_overhead_box.add_theme_constant_override("separation", 3)

	_bubble_btn = Button.new()
	_bubble_btn.focus_mode = Control.FOCUS_NONE
	_bubble_btn.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	_bubble_btn.add_theme_font_size_override("font_size", 12)
	_bubble_btn.add_theme_color_override("font_color", Color(0.2, 0.14, 0.1, 1.0))
	_bubble_btn.add_theme_color_override("font_hover_color", Color(0.722, 0.231, 0.165, 1.0))

	var style := StyleBoxFlat.new()
	style.bg_color = Color(0.973, 0.949, 0.894, 0.96)
	style.border_width_left = 2
	style.border_width_top = 2
	style.border_width_right = 2
	style.border_width_bottom = 2
	style.border_color = Color(0.231, 0.165, 0.118, 1.0)
	style.corner_radius_top_left = 6
	style.corner_radius_top_right = 6
	style.corner_radius_bottom_left = 6
	style.corner_radius_bottom_right = 6
	style.content_margin_left = 9
	style.content_margin_right = 9
	style.content_margin_top = 3
	style.content_margin_bottom = 3
	var hover := style.duplicate() as StyleBoxFlat
	hover.bg_color = Color(1.0, 0.96, 0.84, 1.0)
	_bubble_btn.add_theme_stylebox_override("normal", style)
	_bubble_btn.add_theme_stylebox_override("hover", hover)
	_bubble_btn.add_theme_stylebox_override("pressed", hover)
	_bubble_btn.pressed.connect(func() -> void:
		if has_pending_trade():
			trade_clicked.emit(self)
	)
	_overhead_box.add_child(_bubble_btn)

	_patience_bar = ProgressBar.new()
	_patience_bar.visible = false
	_patience_bar.show_percentage = false
	_patience_bar.custom_minimum_size = Vector2(110.0, 8.0)
	_patience_bar.max_value = 100.0
	_patience_bar.value = 100.0
	_patience_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER

	var bar_bg := StyleBoxFlat.new()
	bar_bg.bg_color = Color(0.20, 0.15, 0.12, 0.85)
	bar_bg.border_width_left = 1
	bar_bg.border_width_top = 1
	bar_bg.border_width_right = 1
	bar_bg.border_width_bottom = 1
	bar_bg.border_color = Color(0.95, 0.90, 0.82, 0.85)
	bar_bg.corner_radius_top_left = 3
	bar_bg.corner_radius_top_right = 3
	bar_bg.corner_radius_bottom_left = 3
	bar_bg.corner_radius_bottom_right = 3
	_patience_bar.add_theme_stylebox_override("background", bar_bg)

	_bar_fill_style = StyleBoxFlat.new()
	_bar_fill_style.bg_color = Color(0.24, 0.64, 0.36, 1.0)
	_bar_fill_style.corner_radius_top_left = 2
	_bar_fill_style.corner_radius_top_right = 2
	_bar_fill_style.corner_radius_bottom_left = 2
	_bar_fill_style.corner_radius_bottom_right = 2
	_patience_bar.add_theme_stylebox_override("fill", _bar_fill_style)
	_overhead_box.add_child(_patience_bar)

	add_child(_overhead_box)
