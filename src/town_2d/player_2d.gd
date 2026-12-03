extends CharacterBody2D

@export var move_speed: float = 215.0
@export var sprint_speed: float = 345.0

var facing_dir: String = "down"
var movement_locked: bool = false
var is_sitting: bool = false
var is_sprinting: bool = false
var _nearby_interactables: Array[Node] = []
var _action_anim_timer: float = 0.0
var _action_anim_name: String = ""

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interact_sensor: Area2D = $InteractSensor


func _ready() -> void:
	if interact_sensor:
		interact_sensor.area_entered.connect(_on_area_entered)
		interact_sensor.area_exited.connect(_on_area_exited)
	_play_anim("idle_" + facing_dir)


func set_sitting(active: bool, face_dir: String = "") -> void:
	_action_anim_timer = 0.0
	is_sitting = active
	if not face_dir.is_empty():
		facing_dir = face_dir
	_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)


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
		_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length() > 0.05:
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
	elif _action_anim_timer > 0.0:
		is_sprinting = false
		velocity = Vector2.ZERO
		_action_anim_timer = maxf(0.0, _action_anim_timer - delta)
		if _action_anim_timer <= 0.0:
			_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
		elif anim_sprite and anim_sprite.animation != _action_anim_name:
			anim_sprite.play(_action_anim_name)
	else:
		is_sprinting = false
		velocity = Vector2.ZERO
		if is_sitting:
			GameSession.recover_sitting_stamina(delta)
		_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)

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
	if anim_sprite.sprite_frames.has_animation(anim_name) and anim_sprite.animation != anim_name:
		anim_sprite.play(anim_name)


func _on_area_entered(area: Area2D) -> void:
	if area.has_meta("interact_id") and not _nearby_interactables.has(area):
		_nearby_interactables.append(area)


func _on_area_exited(area: Area2D) -> void:
	_nearby_interactables.erase(area)
