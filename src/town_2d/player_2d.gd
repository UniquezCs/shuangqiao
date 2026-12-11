extends CharacterBody2D

const HANDDRAWN_FRAMES_PATH := "res://assets/sprites_handdrawn/player/player_handdrawn_sprite_frames.tres"

@export var move_speed: float = 215.0
@export var sprint_speed: float = 345.0
@export var use_handdrawn_skin: bool = true

var facing_dir: String = "down"
var movement_locked: bool = false
var is_sitting: bool = false
var is_sprinting: bool = false
var _nearby_interactables: Array[Node] = []
var _action_anim_timer: float = 0.0
var _action_anim_name: String = ""
var _held_bob_time: float = 0.0
var _footstep_timer: float = 0.12
var _footstep_rng := RandomNumberGenerator.new()
var _default_sprite_frames: SpriteFrames = null

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interact_sensor: Area2D = $InteractSensor
@onready var held_item_sprite: Sprite2D = get_node_or_null("HeldItemSprite") as Sprite2D


func _ready() -> void:
	_footstep_rng.randomize()
	if anim_sprite:
		_default_sprite_frames = anim_sprite.sprite_frames
	if interact_sensor:
		interact_sensor.area_entered.connect(_on_area_entered)
		interact_sensor.area_exited.connect(_on_area_exited)
	if not EventBus.hotbar_changed.is_connected(_on_hotbar_or_inv_changed):
		EventBus.hotbar_changed.connect(_on_hotbar_or_inv_changed)
	if not EventBus.inventory_changed.is_connected(_on_inventory_changed):
		EventBus.inventory_changed.connect(_on_inventory_changed)
	if use_handdrawn_skin:
		set_handdrawn_skin(true)
	else:
		_play_anim("idle_" + facing_dir)
	_sync_held_item()


func set_handdrawn_skin(enabled: bool) -> void:
	if anim_sprite == null:
		return
	if enabled:
		if _default_sprite_frames == null:
			_default_sprite_frames = anim_sprite.sprite_frames
		var hd_frames := ResourceLoader.load(HANDDRAWN_FRAMES_PATH) as SpriteFrames
		if hd_frames != null:
			anim_sprite.sprite_frames = hd_frames
			anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
			use_handdrawn_skin = true
	else:
		if _default_sprite_frames != null:
			anim_sprite.sprite_frames = _default_sprite_frames
		anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_PARENT_NODE
		use_handdrawn_skin = false

	var target := "idle_" + facing_dir
	if velocity.length() > 1.0 and not movement_locked:
		target = ("run_" if (is_sprinting and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation("run_" + facing_dir)) else "walk_") + facing_dir
	elif is_sitting:
		target = "sit_" + facing_dir
	anim_sprite.stop()
	_play_anim(target)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var kev := event as InputEventKey
		if kev.pressed and not kev.echo and kev.keycode == KEY_F8:
			set_handdrawn_skin(not use_handdrawn_skin)
			if get_viewport() != null:
				get_viewport().set_input_as_handled()


func _exit_tree() -> void:
	if EventBus.hotbar_changed.is_connected(_on_hotbar_or_inv_changed):
		EventBus.hotbar_changed.disconnect(_on_hotbar_or_inv_changed)
	if EventBus.inventory_changed.is_connected(_on_inventory_changed):
		EventBus.inventory_changed.disconnect(_on_inventory_changed)


func _on_hotbar_or_inv_changed(_idx: int) -> void:
	_sync_held_item()


func _on_inventory_changed() -> void:
	_sync_held_item()


func _sync_held_item() -> void:
	if held_item_sprite == null:
		return
	# Keep player hands visually clear while preserving active hotbar sync and item usage.
	held_item_sprite.texture = null
	held_item_sprite.visible = false


func _update_held_item_transform(delta: float, is_moving_now: bool) -> void:
	if held_item_sprite == null or not held_item_sprite.visible:
		return
	var base := Vector2(18.0, -44.0)
	match facing_dir:
		"up":
			base = Vector2(-18.0, -48.0)
			held_item_sprite.flip_h = false
			held_item_sprite.z_index = -1
		"right":
			base = Vector2(19.0, -46.0)
			held_item_sprite.flip_h = false
			held_item_sprite.z_index = 1
		"left":
			base = Vector2(-19.0, -46.0)
			held_item_sprite.flip_h = true
			held_item_sprite.z_index = 1
		_:
			base = Vector2(18.0, -44.0)
			held_item_sprite.flip_h = false
			held_item_sprite.z_index = 1
	if is_sitting:
		base.y += 4.0
	if is_moving_now and not movement_locked:
		_held_bob_time += delta * (14.0 if is_sprinting else 10.0)
		var amp := 2.4 if is_sprinting else 1.8
		base.y += sin(_held_bob_time) * amp
		held_item_sprite.rotation = sin(_held_bob_time) * 0.06 * (-1.0 if facing_dir == "left" else 1.0)
	else:
		_held_bob_time = 0.0
		held_item_sprite.rotation = 0.0
	held_item_sprite.position = base


func set_sitting(active: bool, face_dir: String = "") -> void:
	_action_anim_timer = 0.0
	is_sitting = active
	if not face_dir.is_empty():
		facing_dir = face_dir
	_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
	_update_held_item_transform(0.0, false)


func play_action_anim(action_prefix: String, duration: float = 0.38, face_dir: String = "") -> void:
	if not face_dir.is_empty():
		facing_dir = face_dir
	is_sitting = false
	var aname := action_prefix + "_" + facing_dir
	if anim_sprite != null and anim_sprite.sprite_frames != null and anim_sprite.sprite_frames.has_animation(aname):
		_action_anim_name = aname
		_action_anim_timer = duration
		anim_sprite.stop()
		anim_sprite.play(aname)
	else:
		_play_anim("idle_" + facing_dir)
	_update_held_item_transform(0.0, false)


func get_facing_vector() -> Vector2:
	match facing_dir:
		"left":
			return Vector2.LEFT
		"right":
			return Vector2.RIGHT
		"up":
			return Vector2.UP
		_:
			return Vector2.DOWN


func _physics_process(delta: float) -> void:
	if movement_locked:
		velocity = Vector2.ZERO
		is_sprinting = false
		_action_anim_timer = 0.0
		_footstep_timer = 0.12
		_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
		_update_held_item_transform(delta, false)
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	var is_moving_now := false
	if input_vec.length() > 0.05:
		is_moving_now = true
		_action_anim_timer = 0.0
		is_sitting = false
		var shift_held := Input.is_action_pressed("sprint") or Input.is_key_pressed(KEY_SHIFT)
		var can_sprint := shift_held and GameSession.stamina.current > 0.05
		if can_sprint:
			can_sprint = GameSession.drain_sprint_stamina(delta)
		is_sprinting = can_sprint
		var cur_speed := sprint_speed if is_sprinting else move_speed
		velocity = input_vec.normalized() * cur_speed
		if absf(input_vec.x) > 0.05:
			facing_dir = "right" if input_vec.x > 0.0 else "left"
		else:
			facing_dir = "down" if input_vec.y > 0.0 else "up"
		var anim_prefix := "run_" if (is_sprinting and anim_sprite and anim_sprite.sprite_frames and anim_sprite.sprite_frames.has_animation("run_" + facing_dir)) else "walk_"
		_play_anim(anim_prefix + facing_dir)
		_footstep_timer -= delta
		if _footstep_timer <= 0.0:
			AudioManager.play_sfx("footstep", -11.0, _footstep_rng.randf_range(0.94, 1.06))
			_footstep_timer = 0.26 if is_sprinting else 0.35
	elif _action_anim_timer > 0.0:
		is_sprinting = false
		velocity = Vector2.ZERO
		_footstep_timer = 0.12
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer <= 0.0:
			_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
		elif anim_sprite and anim_sprite.animation != _action_anim_name:
			anim_sprite.play(_action_anim_name)
	else:
		is_sprinting = false
		velocity = Vector2.ZERO
		_footstep_timer = 0.12
		if is_sitting:
			GameSession.recover_sitting_stamina(delta)
		_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)

	_update_held_item_transform(delta, is_moving_now)
	move_and_slide()


func get_nearest_interactable() -> Node:
	var best: Node = null
	var best_d2: float = INF
	for node in _nearby_interactables:
		if not is_instance_valid(node):
			continue
		var node2d := node as Node2D
		if node2d == null:
			continue
		var d2 := global_position.distance_squared_to(node2d.global_position)
		if d2 < best_d2:
			best_d2 = d2
			best = node
	return best


func _play_anim(anim_name: String) -> void:
	if anim_sprite == null or anim_sprite.sprite_frames == null:
		return
	var resolved := anim_name
	if not anim_sprite.sprite_frames.has_animation(resolved):
		resolved = "idle_" + facing_dir
	if anim_sprite.sprite_frames.has_animation(resolved) and (anim_sprite.animation != resolved or not anim_sprite.is_playing()):
		anim_sprite.play(resolved)


func _on_area_entered(area: Area2D) -> void:
	if area.has_meta("interact_id") and not _nearby_interactables.has(area):
		_nearby_interactables.append(area)


func _on_area_exited(area: Area2D) -> void:
	_nearby_interactables.erase(area)
