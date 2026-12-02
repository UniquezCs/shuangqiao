class_name HouseController
extends Node2D
## Controller for 老陈家老屋 interior map (sleep/day transition, ledger, Father & Sister interactions).

const MAP_SIZE := Vector2(1280.0, 768.0)

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _ui_blocked: bool = false
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO
var _last_clock_min: int = -1
var _gift_sprites: Dictionary = {}


func _ready() -> void:
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_family_and_props()
	_setup_interactables()
	_connect_signals()
	AudioManager.set_ambient("")
	EventBus.district_changed.emit("老陈家老屋")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_sync_lighting()


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.inventory_changed.connect(_sync_desk_gifts)


func _on_ui_state_changed(_active_panel: String, _dialogue_open: bool, blocks_movement: bool) -> void:
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if blocks_movement:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _setup_camera_and_spawn() -> void:
	if camera:
		camera.zoom = Vector2(1.0, 1.0)
		camera.offset = Vector2(0.0, -18.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(MAP_SIZE.x)
		camera.limit_bottom = int(MAP_SIZE.y)
		camera.make_current()
	if player:
		match GameSession.current_spawn_id:
			"bed":
				player.global_position = Vector2(340.0, 470.0)
			_:
				player.global_position = Vector2(640.0, 645.0)
		GameSession.current_spawn_id = "default"


func _setup_walls() -> void:
	var wall_body := StaticBody2D.new()
	wall_body.name = "Walls"
	add_child(wall_body)
	var rects := [
		Rect2(0, 0, 1280, 320),     # Back wall & furniture line
		Rect2(0, 725, 1280, 60),    # Bottom border
		Rect2(0, 0, 95, 768),       # Left wall
		Rect2(1185, 0, 95, 768),    # Right wall
		Rect2(72, 420, 118, 175),   # Left ledger sideboard
		Rect2(145, 295, 315, 115),  # Bed footprint
		Rect2(545, 295, 265, 95),   # Hearth footprint
		Rect2(925, 295, 260, 120),  # Study desk footprint
	]
	for r in rects:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		wall_body.add_child(col)


func _make_shadow_sprite() -> Sprite2D:
	var sh_img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in range(24):
		for x in range(48):
			var nx := (float(x) - 23.5) / 22.0
			var ny := (float(y) - 11.5) / 10.5
			var a := clampf((1.0 - (nx * nx + ny * ny)) * 0.38, 0.0, 0.38)
			sh_img.set_pixel(x, y, Color(0.16, 0.12, 0.09, a))
	var sp := Sprite2D.new()
	sp.texture = ImageTexture.create_from_image(sh_img)
	sp.z_index = -1
	sp.position = Vector2(0.0, -4.0)
	sp.scale = Vector2(1.0, 0.9)
	return sp


func _setup_family_and_props() -> void:
	if ysort_world == null:
		return
	if player:
		player.add_child(_make_shadow_sprite())

	var father := Node2D.new()
	father.name = "FatherNPC"
	father.position = Vector2(560.0, 458.0)
	father.add_child(_make_shadow_sprite())
	var f_anim := AnimatedSprite2D.new()
	f_anim.scale = Vector2(0.5, 0.5)
	f_anim.offset = Vector2(0.0, -112.0)
	f_anim.sprite_frames = DataRegistry.load_sprite_frames("res://assets/sprites_2d/npcs/father_sprite_frames.tres")
	if f_anim.sprite_frames != null and f_anim.sprite_frames.has_animation("idle_down"):
		f_anim.play("idle_down")
	father.add_child(f_anim)
	ysort_world.add_child(father)

	var sister := Node2D.new()
	sister.name = "SisterNPC"
	sister.position = Vector2(970.0, 468.0)
	sister.add_child(_make_shadow_sprite())
	var s_anim := AnimatedSprite2D.new()
	s_anim.scale = Vector2(0.5, 0.5)
	s_anim.offset = Vector2(0.0, -112.0)
	s_anim.sprite_frames = DataRegistry.load_sprite_frames("res://assets/sprites_2d/npcs/sister_sprite_frames.tres")
	if s_anim.sprite_frames != null and s_anim.sprite_frames.has_animation("idle_down"):
		s_anim.play("idle_down")
	sister.add_child(s_anim)
	ysort_world.add_child(sister)

	# Desk gift props visible once gifted
	var book_sp := Sprite2D.new()
	book_sp.texture = DataRegistry.load_texture("res://assets/sprites_2d/items/study_book.png")
	book_sp.scale = Vector2(0.28, 0.28)
	book_sp.position = Vector2(1062.0, 305.0)
	book_sp.z_index = 2
	ysort_world.add_child(book_sp)
	_gift_sprites["study_book"] = book_sp

	var tape_sp := Sprite2D.new()
	tape_sp.texture = DataRegistry.load_texture("res://assets/sprites_2d/items/cassette_tape.png")
	tape_sp.scale = Vector2(0.26, 0.26)
	tape_sp.position = Vector2(1110.0, 312.0)
	tape_sp.z_index = 2
	ysort_world.add_child(tape_sp)
	_gift_sprites["cassette_tape"] = tape_sp
	_sync_desk_gifts()


func _sync_desk_gifts() -> void:
	var gifts: Variant = GameSession.family_flags.get("sister_gifts", [])
	var gifted := gifts as Array if gifts is Array else []
	for gid in _gift_sprites.keys():
		var sp := _gift_sprites[gid] as Sprite2D
		if sp:
			sp.visible = gifted.has(gid)


func _setup_interactables() -> void:
	_add_interact_area("bed", Vector2(280.0, 415.0), 62.0, "[E] 歇息入睡（结算本日）")
	_add_interact_area("ledger", Vector2(150.0, 505.0), 56.0, "[E] 翻看家用账本")
	_add_interact_area("father", Vector2(560.0, 458.0), 58.0, "[E] 与父亲老陈交谈")
	_add_interact_area("sister", Vector2(970.0, 468.0), 58.0, "[E] 与妹妹小芸交谈")
	_add_interact_area("exit_yard", Vector2(640.0, 705.0), 66.0, "[E] 出门到院前菜地")


func _add_interact_area(iid: String, pos: Vector2, radius: float, prompt: String) -> void:
	var area := Area2D.new()
	area.name = "Area_" + iid
	area.position = pos
	area.collision_layer = 4
	area.collision_mask = 0
	area.set_meta("interact_id", iid)
	area.set_meta("prompt_text", prompt)
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius
	col.shape = sh
	area.add_child(col)
	add_child(area)


func _process(delta: float) -> void:
	if not _ui_blocked:
		GameSession.clock.tick(delta)
		var cm := int(floor(GameSession.clock.minute_of_day))
		if cm != _last_clock_min:
			_last_clock_min = cm
			EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
		_sync_lighting()

	if _ui_blocked or player == null:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)
		return

	var target: Node = player.call("get_nearest_interactable")
	if target != null and target.has_meta("interact_id"):
		var prompt := str(target.get_meta("prompt_text", "[E] 交互"))
		var spos := get_viewport().get_canvas_transform() * (target as Node2D).global_position
		_emit_prompt_if_changed(true, prompt, spos)
	else:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _sync_lighting() -> void:
	if canvas_modulate:
		var base := GameSession.clock.get_ambient_color()
		# Cozy warm tungsten bulb tint indoors at evening
		canvas_modulate.color = base.lerp(Color(1.0, 0.90, 0.72, 1.0), 0.38 if GameSession.clock.is_evening_lamps_on() else 0.1)


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked or player == null:
		return
	if event.is_action_pressed("interact"):
		_try_interact()
		get_viewport().set_input_as_handled()


func _try_interact() -> void:
	if player == null:
		return
	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		return
	var iid := str(target.get_meta("interact_id", ""))
	match iid:
		"exit_yard":
			EventBus.scene_change_requested.emit("home_yard", "from_house")
		"ledger":
			EventBus.modal_requested.emit("ledger")
		"bed":
			AudioManager.play_sfx("abacus", -3.0)
			GameSession.sleep_and_advance_day()
			_sync_lighting()
		"father":
			_talk_to_father()
		"sister":
			_talk_to_sister()


func _talk_to_father() -> void:
	var portrait := str(DataRegistry.get_world_config().get("portraits", {}).get("father", ""))
	var father_data: Dictionary = DataRegistry.get_day_scripts().get("father", {}) as Dictionary
	if GameSession.bill.favor_debt > 0 and GameSession.cash > 0:
		var rep := GameSession.repay_favor_debt()
		if bool(rep.get("ok", false)):
			var paid := int(rep.get("paid", 0))
			var rem := int(rep.get("remaining", 0))
			if rem == 0:
				EventBus.dialogue_requested.emit("父亲·老陈", portrait, str(father_data.get("debt_repaid", "你把人情债全还清了，王大娘直夸你守信用！")))
			else:
				EventBus.dialogue_requested.emit("父亲·老陈", portrait, "刚先还了王大娘 ¥%d，还剩 ¥%d 人情账，慢慢来不急。" % [paid, rem])
			return
	var daily: Dictionary = father_data.get("daily", {}) as Dictionary
	var line := str(daily.get(str(GameSession.clock.day), daily.get("7", "早出晚归注意安全。")))
	EventBus.dialogue_requested.emit("父亲·老陈", portrait, line)


func _talk_to_sister() -> void:
	var portrait := str(DataRegistry.get_world_config().get("portraits", {}).get("sister", ""))
	var sister_data: Dictionary = DataRegistry.get_day_scripts().get("sister", {}) as Dictionary
	for gid in ["study_book", "cassette_tape"]:
		if GameSession.inventory.count_item(gid) > 0:
			var gres := GameSession.give_sister_gift(gid)
			if bool(gres.get("ok", false)):
				AudioManager.play_sfx("coin", -6.0)
				_sync_desk_gifts()
				var g_line := str(sister_data.get("gift_" + gid, "谢谢哥！"))
				EventBus.dialogue_requested.emit("妹妹·小芸", portrait, g_line)
				return
	var daily: Dictionary = sister_data.get("daily", {}) as Dictionary
	var line := str(daily.get(str(GameSession.clock.day), daily.get("7", "哥，今天也要顺顺利利呀！")))
	EventBus.dialogue_requested.emit("妹妹·小芸", portrait, line)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
