class_name Inspector2D
extends CharacterBody2D
## Urban management patrol inspector (城管): emerges randomly from a shop/civic doorway,
## patrols street routes with a directional field of view, spots illegal stalls, chases the
## player, and issues a fine upon catching up — or gives up if the player packs up & runs away.

signal spotted_stall(inspector: Inspector2D)
signal caught_player(inspector: Inspector2D)
signal chase_ended_escaped(inspector: Inspector2D)

const TownLayoutData := preload("res://src/town_2d/town_layout_data.gd")

enum State {
	EMERGING,
	PATROLLING,
	CHASING,
	RETURNING,
}

const PATROL_SPEED: float = 82.0
const CHASE_SPEED: float = 268.0
const VISION_RANGE: float = 320.0
const VISION_HALF_COS: float = 0.42
const PROXIMITY_SENSE_PX: float = 115.0
const CATCH_RADIUS_PX: float = 44.0
const ESCAPE_DISTANCE_PX: float = 520.0
const ESCAPE_LOST_SIGHT_SEC: float = 4.5
const FINE_COOLDOWN_SEC: float = 18.0

var state: State = State.EMERGING
var facing_dir: Vector2 = Vector2.DOWN
var route_waypoints: PackedVector2Array = PackedVector2Array()
var _route_idx: int = 0
var _last_h_dir: float = 1.0
var _state_timer: float = 0.0
var _lost_sight_timer: float = 0.0
var _fine_cooldown: float = 0.0
var _whistle_alerted: bool = false
var _rain_greeted_day: int = -1
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()

var _player_ref: Node2D = null
var _stall_active: bool = false
var _stall_pos: Vector2 = Vector2.ZERO

var sprite: AnimatedSprite2D = null
var _bubble_panel: PanelContainer = null
var _bubble_label: Label = null
var _bubble_timer: float = 0.0


func _ready() -> void:
	_rng.randomize()
	collision_layer = 2
	collision_mask = 1
	_build_overhead_bubble()
	_stuck_anchor = global_position


func setup_visuals(sf: SpriteFrames, shadow_tex: Texture2D) -> void:
	if shadow_tex != null:
		var sh := Sprite2D.new()
		sh.texture = shadow_tex
		sh.z_index = -1
		sh.position = Vector2(0.0, -4.0)
		sh.scale = Vector2(0.84, 0.66)
		add_child(sh)

	sprite = AnimatedSprite2D.new()
	sprite.name = "AnimatedSprite2D"
	sprite.scale = Vector2(0.5, 0.5)
	sprite.offset = Vector2(0.0, -112.0)
	if sf != null:
		sprite.sprite_frames = sf
		sprite.animation = &"idle_down"
	add_child(sprite)

	var col := CollisionShape2D.new()
	var csh := CircleShape2D.new()
	csh.radius = 15.0
	col.shape = csh
	col.position = Vector2(0.0, -8.0)
	add_child(col)


func set_player_ref(p_player: Node2D) -> void:
	_player_ref = p_player


func set_stall_state(active: bool, pos: Vector2) -> void:
	_stall_active = active
	if active and pos != Vector2.ZERO:
		_stall_pos = pos


func spawn_from_random_shop(near_pos: Vector2) -> void:
	var shops: Array[Dictionary] = []
	for b in TownLayoutData.get_buildings():
		var cat := str(b.get("category", ""))
		if cat == "shop" or cat == "gov":
			if str(b.get("id", "")) == "b_coop":
				continue
			var dp: Vector2 = b["door_pos"]
			if dp.distance_to(near_pos) <= 1450.0:
				shops.append(b)
	if shops.is_empty():
		for b in TownLayoutData.get_buildings():
			if str(b.get("category", "")) == "shop":
				shops.append(b)
	if shops.is_empty():
		return

	var orig: Dictionary = shops[_rng.randi_range(0, shops.size() - 1)]
	var all_bldgs := TownLayoutData.get_buildings()
	var dest: Dictionary = all_bldgs[_rng.randi_range(0, all_bldgs.size() - 1)]
	var wp := TownLayoutData.find_route(str(orig["id"]), str(dest["id"]), 0.0)
	if wp.size() < 2:
		global_position = orig["door_pos"]
		route_waypoints = PackedVector2Array([global_position, orig["street_pos"]])
	else:
		route_waypoints = wp
		global_position = route_waypoints[0]
	_route_idx = 1 if route_waypoints.size() > 1 else 0
	state = State.EMERGING
	_state_timer = 0.55
	modulate.a = 0.0
	facing_dir = Vector2.DOWN
	_stuck_anchor = global_position
	show_bubble("市场巡查中…", 2.0)


func spawn_near_for_test(world_pos: Vector2, dir: Vector2 = Vector2.RIGHT) -> void:
	global_position = world_pos
	facing_dir = dir.normalized() if dir.length_squared() > 0.001 else Vector2.RIGHT
	state = State.PATROLLING
	modulate.a = 1.0
	_fine_cooldown = 0.0
	_lost_sight_timer = 0.0
	route_waypoints = PackedVector2Array([world_pos, world_pos + facing_dir * 240.0])
	_route_idx = 1


func _pick_next_patrol_route() -> void:
	var focus := _player_ref.global_position if _player_ref else TownLayoutData.PLAYER_START_POS
	var trip := TownLayoutData.pick_random_trip(focus, _rng, 1600.0)
	var wp: PackedVector2Array = trip.get("waypoints", PackedVector2Array())
	if wp.size() >= 2:
		route_waypoints = wp
		_route_idx = 1


func show_bubble(text: String, duration: float = 2.6) -> void:
	if _bubble_panel == null or _bubble_label == null:
		return
	_bubble_label.text = text
	_bubble_panel.visible = true
	_bubble_timer = duration
	_reposition_bubble()


func _reposition_bubble() -> void:
	if _bubble_panel and _bubble_panel.visible:
		_bubble_panel.reset_size()
		_bubble_panel.position = Vector2(-_bubble_panel.size.x * 0.5, -148.0)


func can_see_illegal_stall() -> bool:
	if not _stall_active or _fine_cooldown > 0.0 or GameSession.is_rainy_today():
		return false
	var targets: Array[Vector2] = [_stall_pos]
	if _player_ref and is_instance_valid(_player_ref):
		targets.append(_player_ref.global_position)
	for tgt in targets:
		var diff := tgt - global_position
		var dist := diff.length()
		if dist <= PROXIMITY_SENSE_PX:
			return true
		if dist <= VISION_RANGE:
			var dot := facing_dir.normalized().dot(diff / maxf(1.0, dist))
			if dot >= VISION_HALF_COS:
				return true
	return false


func _physics_process(delta: float) -> void:
	if _fine_cooldown > 0.0:
		_fine_cooldown = maxf(0.0, _fine_cooldown - delta)

	if _bubble_timer > 0.0:
		_bubble_timer -= delta
		if _bubble_timer <= 0.0 and state != State.CHASING and _bubble_panel:
			_bubble_panel.visible = false
	_reposition_bubble()

	match state:
		State.EMERGING:
			_state_timer -= delta
			modulate.a = clampf(1.0 - (_state_timer / 0.55), 0.0, 1.0)
			velocity = Vector2(0.0, PATROL_SPEED * 0.55)
			facing_dir = Vector2.DOWN
			move_and_slide()
			_play_walk_anim(velocity)
			if _state_timer <= 0.0:
				modulate.a = 1.0
				state = State.PATROLLING
				_stuck_anchor = global_position

		State.PATROLLING:
			if GameSession.is_rainy_today() and _player_ref and is_instance_valid(_player_ref) and _rain_greeted_day != GameSession.clock.day:
				if global_position.distance_to(_player_ref.global_position) <= 230.0:
					_rain_greeted_day = GameSession.clock.day
					show_bubble("下这么大雨还出来摆摊？找个屋檐躲躲雨，今儿不贴条！", 3.6)

			if _stall_active and not GameSession.is_rainy_today():
				var d_stall := global_position.distance_to(_stall_pos)
				if d_stall <= 440.0 and not _whistle_alerted:
					_whistle_alerted = true
					AudioManager.play_sfx("whistle", -5.0)
					show_bubble("前面好像有人占道？过去看看…", 2.4)
				elif d_stall > 560.0:
					_whistle_alerted = false
			else:
				_whistle_alerted = false

			if can_see_illegal_stall():
				state = State.CHASING
				_lost_sight_timer = 0.0
				AudioManager.play_sfx("whistle", -2.0)
				show_bubble("! 站住！不许占道摆摊！", 4.0)
				if _player_ref != null and is_instance_valid(_player_ref):
					var chase_v := (_player_ref.global_position - global_position).normalized() * CHASE_SPEED
					facing_dir = chase_v.normalized()
					_play_run_anim(chase_v)
				spotted_stall.emit(self)
				return

			if route_waypoints.is_empty() or _route_idx >= route_waypoints.size():
				_pick_next_patrol_route()
				return
			var wp := route_waypoints[_route_idx]
			var to_wp := wp - global_position
			if to_wp.length() <= 18.0:
				_route_idx += 1
				if _route_idx >= route_waypoints.size():
					_pick_next_patrol_route()
				return
			var dir := to_wp.normalized()
			facing_dir = dir
			velocity = dir * PATROL_SPEED
			move_and_slide()
			_play_walk_anim(velocity)

			_stuck_timer += delta
			if _stuck_timer >= 2.5:
				if global_position.distance_to(_stuck_anchor) < 12.0:
					_route_idx += 1
				_stuck_anchor = global_position
				_stuck_timer = 0.0

		State.CHASING:
			if _player_ref == null or not is_instance_valid(_player_ref):
				state = State.PATROLLING
				_play_walk_anim(facing_dir * PATROL_SPEED)
				return
			var to_p := _player_ref.global_position - global_position
			var dist := to_p.length()
			if dist <= CATCH_RADIUS_PX:
				velocity = Vector2.ZERO
				_fine_cooldown = FINE_COOLDOWN_SEC
				state = State.RETURNING
				_state_timer = 4.0
				_play_walk_anim(-facing_dir * PATROL_SPEED)
				show_bubble("占道罚款！下回注意秩序！", 3.2)
				caught_player.emit(self)
				return

			if not _stall_active and dist >= ESCAPE_DISTANCE_PX:
				velocity = Vector2.ZERO
				state = State.PATROLLING
				_play_walk_anim(facing_dir * PATROL_SPEED)
				show_bubble("算你跑得快，下回别乱摆了！", 2.6)
				chase_ended_escaped.emit(self)
				return

			if not _stall_active:
				_lost_sight_timer += delta
				if _lost_sight_timer >= ESCAPE_LOST_SIGHT_SEC:
					state = State.PATROLLING
					_play_walk_anim(facing_dir * PATROL_SPEED)
					show_bubble("下次别再违章占道！", 2.4)
					chase_ended_escaped.emit(self)
					return
			else:
				_lost_sight_timer = 0.0

			var chase_dir := to_p / maxf(1.0, dist)
			facing_dir = chase_dir
			velocity = chase_dir * CHASE_SPEED
			move_and_slide()
			_play_run_anim(velocity)

		State.RETURNING:
			_state_timer -= delta
			var away := Vector2(1.0, 0.0) if (int(global_position.x) % 2 == 0) else Vector2(-1.0, 0.0)
			if _player_ref and is_instance_valid(_player_ref) and global_position.distance_to(_player_ref.global_position) > 10.0:
				away = (global_position - _player_ref.global_position).normalized()
			facing_dir = away
			velocity = away * PATROL_SPEED
			move_and_slide()
			_play_walk_anim(velocity)
			if _state_timer <= 0.0:
				state = State.PATROLLING
				_pick_next_patrol_route()


func _play_walk_anim(vel: Vector2) -> void:
	_play_move_anim(vel, "walk")


func _play_run_anim(vel: Vector2) -> void:
	_play_move_anim(vel, "run")


func _play_move_anim(vel: Vector2, prefix: String) -> void:
	if sprite == null or sprite.sprite_frames == null:
		return
	if vel.length_squared() < 0.25:
		var idle_dir := "down"
		if absf(facing_dir.x) > absf(facing_dir.y) * 0.9:
			idle_dir = "right" if facing_dir.x >= 0.0 else "left"
		elif facing_dir.y < 0.0:
			idle_dir = "up"
		_play_anim("idle_" + idle_dir)
		return
	if absf(vel.x) > 4.0:
		_last_h_dir = 1.0 if vel.x >= 0.0 else -1.0
	var dir_name := ""
	if absf(vel.y) > absf(vel.x) * 1.1 and absf(vel.y) > 4.0:
		dir_name = "down" if vel.y > 0.0 else "up"
	else:
		dir_name = "right" if _last_h_dir >= 0.0 else "left"
	var anim := "%s_%s" % [prefix, dir_name]
	if prefix == "run":
		var check_anim := "run_right" if dir_name == "left" else anim
		if not sprite.sprite_frames.has_animation(check_anim):
			anim = "walk_%s" % dir_name
	_play_anim(anim)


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


func _build_overhead_bubble() -> void:
	_bubble_panel = PanelContainer.new()
	_bubble_panel.visible = false
	_bubble_panel.z_index = 34
	var st := StyleBoxFlat.new()
	st.bg_color = Color(0.99, 0.94, 0.84, 0.97)
	st.border_width_left = 2
	st.border_width_top = 2
	st.border_width_right = 2
	st.border_width_bottom = 2
	st.border_color = Color(0.722, 0.231, 0.165, 1.0)
	st.corner_radius_top_left = 6
	st.corner_radius_top_right = 6
	st.corner_radius_bottom_left = 6
	st.corner_radius_bottom_right = 6
	st.content_margin_left = 8
	st.content_margin_right = 8
	st.content_margin_top = 4
	st.content_margin_bottom = 4
	_bubble_panel.add_theme_stylebox_override("panel", st)

	_bubble_label = Label.new()
	_bubble_label.add_theme_color_override("font_color", Color(0.69, 0.19, 0.14, 1.0))
	_bubble_label.add_theme_font_size_override("font_size", 11)
	_bubble_panel.add_child(_bubble_label)
	add_child(_bubble_panel)
