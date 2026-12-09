class_name FamilyNpc2D
extends CharacterBody2D
## Indoor family NPC (Father / Daughter) that stands still in clean idle poses,
## wanders naturally between room spots without walking in place, and pauses/faces when spoken to.

enum State {
	IDLE,
	WALKING,
	TALKING,
}

@export var move_speed: float = 52.0

var state: State = State.IDLE
var facing_dir: String = "down"
var sprite: AnimatedSprite2D = null
var interact_area: Area2D = null

var _player_ref: Node2D = null
var _walk_bounds: Rect2 = Rect2(200.0, 320.0, 680.0, 220.0)
var _anchors: Array[Vector2] = []
var _target_pos: Vector2 = Vector2.ZERO
var _state_timer: float = 2.0
var _stuck_timer: float = 0.0
var _stuck_anchor: Vector2 = Vector2.ZERO
var _rng := RandomNumberGenerator.new()


func setup(
	p_interact_id: String,
	p_prompt_text: String,
	sf: SpriteFrames,
	p_shadow_tex: Texture2D,
	p_walk_bounds: Rect2,
	p_player: Node2D,
	p_anchors: Array[Vector2] = [],
	p_speed: float = 52.0,
	p_seed: int = 1998
) -> void:
	collision_layer = 2
	collision_mask = 1
	move_speed = p_speed
	_walk_bounds = p_walk_bounds
	_player_ref = p_player
	_anchors = p_anchors.duplicate()
	if p_seed != 0:
		_rng.seed = p_seed
	else:
		_rng.randomize()

	if p_shadow_tex != null:
		var sh := Sprite2D.new()
		sh.texture = p_shadow_tex
		sh.z_index = -1
		sh.position = Vector2(0.0, -4.0)
		sh.scale = Vector2(0.98, 0.74)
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
	csh.radius = 14.0
	col.shape = csh
	col.position = Vector2(0.0, -8.0)
	add_child(col)

	interact_area = Area2D.new()
	interact_area.name = "InteractArea"
	interact_area.collision_layer = 1
	interact_area.collision_mask = 0
	interact_area.set_meta("interact_id", p_interact_id)
	interact_area.set_meta("prompt_text", p_prompt_text)
	var acol := CollisionShape2D.new()
	var ash := CircleShape2D.new()
	ash.radius = 62.0
	acol.shape = ash
	interact_area.add_child(acol)
	add_child(interact_area)

	_state_timer = _rng.randf_range(1.6, 3.0)
	_stuck_anchor = global_position
	_play_idle()


func set_talking(active: bool) -> void:
	if active:
		state = State.TALKING
		velocity = Vector2.ZERO
		if _player_ref != null and is_instance_valid(_player_ref):
			var diff := _player_ref.global_position - global_position
			if absf(diff.x) > absf(diff.y) * 1.15:
				facing_dir = "right" if diff.x >= 0.0 else "left"
			else:
				facing_dir = "down" if diff.y >= 0.0 else "up"
		else:
			facing_dir = "down"
		_play_idle()
	elif state == State.TALKING:
		state = State.IDLE
		facing_dir = "down"
		_state_timer = _rng.randf_range(1.4, 2.8)
		_play_idle()


func _physics_process(delta: float) -> void:
	match state:
		State.TALKING:
			velocity = Vector2.ZERO
			_play_idle()
		State.IDLE:
			velocity = Vector2.ZERO
			_play_idle()
			_state_timer -= delta
			if _state_timer <= 0.0:
				_begin_wander_step()
		State.WALKING:
			if _player_ref != null and is_instance_valid(_player_ref):
				var p_dist := global_position.distance_to(_player_ref.global_position)
				if p_dist < 44.0:
					_enter_idle(1.8)
					return

			var to_target := _target_pos - global_position
			if to_target.length() <= 10.0:
				_enter_idle(_rng.randf_range(2.2, 4.6))
				return

			var dir := to_target.normalized()
			velocity = dir * move_speed
			move_and_slide()
			_update_walk_facing_and_anim(velocity)

			_stuck_timer += delta
			if _stuck_timer >= 0.9:
				if global_position.distance_to(_stuck_anchor) < 10.0:
					_enter_idle(_rng.randf_range(1.5, 3.2))
					return
				_stuck_anchor = global_position
				_stuck_timer = 0.0


func _begin_wander_step() -> void:
	var picked := global_position
	for _attempt in range(8):
		var cand: Vector2
		if not _anchors.is_empty() and _rng.randf() < 0.58:
			cand = _anchors[_rng.randi_range(0, _anchors.size() - 1)]
			cand += Vector2(_rng.randf_range(-24.0, 24.0), _rng.randf_range(-18.0, 18.0))
			cand.x = clampf(cand.x, _walk_bounds.position.x, _walk_bounds.end.x)
			cand.y = clampf(cand.y, _walk_bounds.position.y, _walk_bounds.end.y)
		else:
			cand = Vector2(
				_rng.randf_range(_walk_bounds.position.x, _walk_bounds.end.x),
				_rng.randf_range(_walk_bounds.position.y, _walk_bounds.end.y)
			)
		if cand.distance_to(global_position) >= 56.0:
			picked = cand
			break

	if picked.distance_to(global_position) < 42.0:
		_enter_idle(_rng.randf_range(2.0, 3.5))
		return

	_target_pos = picked
	_stuck_anchor = global_position
	_stuck_timer = 0.0
	state = State.WALKING


func _enter_idle(duration: float) -> void:
	state = State.IDLE
	velocity = Vector2.ZERO
	_state_timer = duration
	_play_idle()


func _update_walk_facing_and_anim(vel: Vector2) -> void:
	if vel.length_squared() < 4.0:
		_play_idle()
		return
	if absf(vel.x) >= absf(vel.y) * 0.75:
		facing_dir = "right" if vel.x >= 0.0 else "left"
	else:
		facing_dir = "down" if vel.y >= 0.0 else "up"
	_play_anim("walk_" + facing_dir)


func _play_idle() -> void:
	var anim_name := "idle_" + facing_dir
	if sprite and sprite.sprite_frames:
		var check_name := "idle_right" if facing_dir == "left" else anim_name
		if not sprite.sprite_frames.has_animation(check_name):
			anim_name = "idle_down"
	_play_anim(anim_name)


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
		elif sprite.sprite_frames.get_animation_loop(actual_anim) and not sprite.is_playing():
			sprite.play()
