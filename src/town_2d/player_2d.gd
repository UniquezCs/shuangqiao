extends CharacterBody2D

@export var move_speed: float = 215.0

var facing_dir: String = "down"
var movement_locked: bool = false
var is_sitting: bool = false
var _nearby_interactables: Array[Node] = []

@onready var anim_sprite: AnimatedSprite2D = $AnimatedSprite2D
@onready var interact_sensor: Area2D = $InteractSensor


func _ready() -> void:
	if interact_sensor:
		interact_sensor.area_entered.connect(_on_area_entered)
		interact_sensor.area_exited.connect(_on_area_exited)
	_play_anim("idle_" + facing_dir)


func set_sitting(active: bool, face_dir: String = "") -> void:
	is_sitting = active
	if not face_dir.is_empty():
		facing_dir = face_dir
	_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)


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


func _physics_process(_delta: float) -> void:
	if movement_locked:
		velocity = Vector2.ZERO
		_play_anim(("sit_" if is_sitting else "idle_") + facing_dir)
		return

	var input_vec := Input.get_vector("move_left", "move_right", "move_up", "move_down")
	if input_vec.length() > 0.05:
		is_sitting = false
		velocity = input_vec.normalized() * move_speed
		if absf(input_vec.x) > absf(input_vec.y) * 1.15:
			facing_dir = "right" if input_vec.x > 0.0 else "left"
		else:
			facing_dir = "down" if input_vec.y > 0.0 else "up"
		_play_anim("walk_" + facing_dir)
	else:
		velocity = Vector2.ZERO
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
