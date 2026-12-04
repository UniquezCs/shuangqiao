class_name HouseController
extends Node2D
## Controller for 1600x960 3-zone semi-partitioned 老陈家老屋 interior (ground tiling, Y-sorted furniture,
## wandering Father & Daughter, desk gifts, ledger/bed/doorway interactions).

const FamilyNpc2D := preload("res://src/maps/family_npc_2d.gd")
const HouseLayoutData := preload("res://src/maps/house_layout_data.gd")
const HouseGroundLayer := preload("res://src/maps/house_ground_layer.gd")
const PixelAtmosphereLayer := preload("res://src/maps/pixel_atmosphere_layer.gd")

@onready var canvas_modulate: CanvasModulate = $CanvasModulate
@onready var ysort_world: Node2D = $YSortWorld
@onready var player: CharacterBody2D = $YSortWorld/Player
@onready var camera: Camera2D = $YSortWorld/Player/Camera2D

var _father_npc: FamilyNpc2D = null
var _daughter_npc: FamilyNpc2D = null
var _ui_blocked: bool = false
var _door_grace_timer: float = 0.45
var _exit_emitted: bool = false
var _warned_2130_day: int = -1
var _triggered_curfew_day: int = -1
var _last_prompt_visible: bool = false
var _last_prompt_text: String = ""
var _last_prompt_pos: Vector2 = Vector2.ZERO
var _last_clock_min: int = -1
var _gift_sprites: Dictionary = {}


func _ready() -> void:
	_door_grace_timer = 0.45
	_exit_emitted = false
	_setup_ground()
	_setup_camera_and_spawn()
	_setup_walls()
	_setup_furniture_and_family()
	_setup_interactables()
	_connect_signals()
	AudioManager.set_ambient("")
	AudioManager.play_bgm("house", 0.5)
	EventBus.district_changed.emit("老陈家老屋")
	EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
	_sync_lighting()


func _setup_ground() -> void:
	var old_g := get_node_or_null("HouseGroundLayer")
	if old_g != null:
		old_g.queue_free()
	var g := HouseGroundLayer.new()
	g.name = "HouseGroundLayer"
	add_child(g)
	move_child(g, 1)

	var old_atmo := get_node_or_null("PixelAtmosphereLayer")
	if old_atmo != null:
		old_atmo.queue_free()
	var atmo := PixelAtmosphereLayer.new()
	atmo.name = "PixelAtmosphereLayer"
	atmo.z_index = 60
	add_child(atmo)
	atmo.setup("house")


func _connect_signals() -> void:
	EventBus.ui_state_changed.connect(_on_ui_state_changed)
	EventBus.inventory_changed.connect(_sync_desk_gifts)


func _on_ui_state_changed(_active_panel: String, dialogue_open: bool, blocks_movement: bool) -> void:
	_ui_blocked = blocks_movement
	if player:
		player.movement_locked = blocks_movement
	if not dialogue_open:
		if _father_npc:
			_father_npc.set_talking(false)
		if _daughter_npc:
			_daughter_npc.set_talking(false)
	if blocks_movement:
		_emit_prompt_if_changed(false, "", Vector2.ZERO)


func _setup_camera_and_spawn() -> void:
	if camera:
		camera.zoom = HouseLayoutData.CAMERA_ZOOM
		camera.offset = Vector2(0.0, -18.0)
		camera.limit_left = 0
		camera.limit_top = 0
		camera.limit_right = int(HouseLayoutData.MAP_SIZE.x)
		camera.limit_bottom = int(HouseLayoutData.MAP_SIZE.y)
		camera.make_current()
	if player:
		var sp_key := GameSession.current_spawn_id
		var sp_pos: Vector2 = HouseLayoutData.SPAWNS.get(sp_key, HouseLayoutData.SPAWNS["default"])
		player.global_position = sp_pos
		player.reset_physics_interpolation()
		player.facing_dir = "down" if sp_key == "bed" else "up"
		if camera:
			camera.reset_smoothing()
		GameSession.current_spawn_id = "default"


func _setup_walls() -> void:
	var wall_body := StaticBody2D.new()
	wall_body.name = "Walls"
	add_child(wall_body)
	var w := HouseLayoutData.MAP_SIZE.x
	var h := HouseLayoutData.MAP_SIZE.y
	var rects := [
		Rect2(0.0, 0.0, w, 218.0),             # North wall
		Rect2(0.0, h - 58.0, 710.0, 70.0),     # South-left wall (doorway gap x=710..890)
		Rect2(890.0, h - 58.0, w - 890.0, 70.0),
		Rect2(0.0, 0.0, 78.0, h),              # West wall
		Rect2(w - 78.0, 0.0, 78.0, h),         # East wall
	]
	for r in rects:
		var col := CollisionShape2D.new()
		var sh := RectangleShape2D.new()
		sh.size = r.size
		col.shape = sh
		col.position = r.position + r.size * 0.5
		wall_body.add_child(col)


func _make_shadow_tex() -> ImageTexture:
	var sh_small := Image.create(24, 12, false, Image.FORMAT_RGBA8)
	for y in range(12):
		for x in range(24):
			var nx := (float(x) - 11.5) / 10.5
			var ny := (float(y) - 5.5) / 5.0
			var d2 := nx * nx + ny * ny
			if d2 <= 0.58:
				sh_small.set_pixel(x, y, Color(0.14, 0.10, 0.07, 0.34))
			elif d2 <= 0.96:
				sh_small.set_pixel(x, y, Color(0.14, 0.10, 0.07, 0.18))
	sh_small.resize(48, 24, Image.INTERPOLATE_NEAREST)
	return ImageTexture.create_from_image(sh_small)


func _setup_furniture_and_family() -> void:
	if ysort_world == null:
		return
	var shadow_tex := _make_shadow_tex()
	if player:
		var psh := Sprite2D.new()
		psh.texture = shadow_tex
		psh.z_index = -1
		psh.position = Vector2(0.0, -4.0)
		psh.scale = Vector2(1.0, 0.9)
		player.add_child(psh)

	var props_root := Node2D.new()
	props_root.name = "Props"
	props_root.y_sort_enabled = true
	ysort_world.add_child(props_root)

	var furn_col_body := StaticBody2D.new()
	furn_col_body.name = "FurnitureColliders"
	add_child(furn_col_body)

	var tex_cache: Dictionary = {}
	for k in HouseLayoutData.TEX_PATHS.keys():
		var p := str(HouseLayoutData.TEX_PATHS[k])
		if ResourceLoader.exists(p):
			tex_cache[k] = load(p) as Texture2D

	for f in HouseLayoutData.FURNITURE:
		var tex := tex_cache.get(str(f["tex"]), null) as Texture2D
		if tex == null:
			continue
		var fpos: Vector2 = f["pos"]
		var tw := float(f.get("target_w", 160.0))
		var sc := tw / maxf(1.0, float(tex.get_width()))
		var sh := float(tex.get_height()) * sc

		var holder := Node2D.new()
		holder.name = str(f["id"])
		holder.position = fpos
		props_root.add_child(holder)

		var fsh := Sprite2D.new()
		fsh.texture = shadow_tex
		fsh.z_index = -1
		fsh.position = Vector2(0.0, -4.0)
		fsh.scale = Vector2((tw * 0.92) / 44.0, maxf(0.8, (sh * 0.22) / 20.0))
		holder.add_child(fsh)

		var sp := Sprite2D.new()
		sp.texture = tex
		sp.centered = true
		sp.offset = Vector2(0.0, -float(tex.get_height()) * 0.5)
		sp.scale = Vector2(sc, sc)
		holder.add_child(sp)

		var col_sz: Vector2 = f.get("col_size", Vector2(tw * 0.85, 36.0))
		var col_off: Vector2 = f.get("col_offset", Vector2(0.0, -col_sz.y * 0.5))
		var cs := CollisionShape2D.new()
		var rect_sh := RectangleShape2D.new()
		rect_sh.size = col_sz
		cs.shape = rect_sh
		cs.position = fpos + col_off
		furn_col_body.add_child(cs)

	# Wandering family NPCs across living hall & rooms
	_father_npc = FamilyNpc2D.new()
	_father_npc.name = "FatherNPC"
	_father_npc.position = Vector2(690.0, 560.0)
	ysort_world.add_child(_father_npc)
	_father_npc.setup(
		"father",
		"[E] 与父亲老陈交谈",
		DataRegistry.load_sprite_frames("res://assets/sprites_2d/npcs/father_sprite_frames.tres"),
		shadow_tex,
		HouseLayoutData.WALK_BOUNDS,
		player,
		HouseLayoutData.FATHER_WAYPOINTS,
		48.0,
		199801
	)

	_daughter_npc = FamilyNpc2D.new()
	_daughter_npc.name = "DaughterNPC"
	_daughter_npc.position = Vector2(1315.0, 745.0)
	ysort_world.add_child(_daughter_npc)
	_daughter_npc.setup(
		"daughter",
		"[E] 与女儿交谈",
		DataRegistry.load_sprite_frames("res://assets/sprites_2d/npcs/daughter_sprite_frames.tres"),
		shadow_tex,
		HouseLayoutData.WALK_BOUNDS,
		player,
		HouseLayoutData.DAUGHTER_WAYPOINTS,
		54.0,
		199802
	)

	# Desk gift props visible once gifted (resting on top of study_desk at (1365, 855))
	var book_sp := Sprite2D.new()
	book_sp.texture = DataRegistry.load_texture("res://assets/sprites_2d/items/study_book.png")
	book_sp.scale = Vector2(0.20, 0.20)
	book_sp.position = Vector2(1318.0, 860.0)
	book_sp.offset = Vector2(0.0, -340.0)
	book_sp.z_index = 2
	ysort_world.add_child(book_sp)
	_gift_sprites["study_book"] = book_sp

	var tape_sp := Sprite2D.new()
	tape_sp.texture = DataRegistry.load_texture("res://assets/sprites_2d/items/cassette_tape.png")
	tape_sp.scale = Vector2(0.18, 0.18)
	tape_sp.position = Vector2(1412.0, 860.0)
	tape_sp.offset = Vector2(0.0, -360.0)
	tape_sp.z_index = 2
	ysort_world.add_child(tape_sp)
	_gift_sprites["cassette_tape"] = tape_sp
	_sync_desk_gifts()


func _sync_desk_gifts() -> void:
	var gifts: Variant = GameSession.family_flags.get("daughter_gifts", [])
	var gifted := gifts as Array if gifts is Array else []
	for gid in _gift_sprites.keys():
		var sp := _gift_sprites[gid] as Sprite2D
		if sp:
			sp.visible = gifted.has(gid)


func _setup_interactables() -> void:
	_add_interact_area("bed", Vector2(365.0, 415.0), 72.0, "[E] 歇息入睡（结算本日）")
	_add_interact_area("ledger", Vector2(235.0, 695.0), 66.0, "[E] 翻看家用账本")
	_add_interact_area("exit_yard", HouseLayoutData.EXIT_AREA_POS, 78.0, "[E] 出门到院前菜地")

	# Walk-out doorway trigger
	var door_trigger := Area2D.new()
	door_trigger.name = "DoorExitTrigger"
	door_trigger.position = HouseLayoutData.DOOR_TRIGGER_POS
	door_trigger.collision_layer = 0
	door_trigger.collision_mask = 4
	var dcol := CollisionShape2D.new()
	var dsh := RectangleShape2D.new()
	dsh.size = HouseLayoutData.DOOR_TRIGGER_SIZE
	dcol.shape = dsh
	door_trigger.add_child(dcol)
	door_trigger.body_entered.connect(_on_door_body_entered)
	add_child(door_trigger)


func _add_interact_area(iid: String, pos: Vector2, radius: float, prompt: String) -> void:
	var area := Area2D.new()
	area.name = "Area_" + iid
	area.position = pos
	area.collision_layer = 1
	area.collision_mask = 0
	area.set_meta("interact_id", iid)
	area.set_meta("prompt_text", prompt)
	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = radius
	col.shape = sh
	area.add_child(col)
	add_child(area)


func _on_door_body_entered(body: Node2D) -> void:
	if _exit_emitted or _ui_blocked or _door_grace_timer > 0.0:
		return
	if body == player:
		_exit_emitted = true
		call_deferred("_trigger_yard_exit")


func _trigger_yard_exit() -> void:
	EventBus.scene_change_requested.emit("home_yard", "from_house")


func _process(delta: float) -> void:
	if _door_grace_timer > 0.0:
		_door_grace_timer = maxf(0.0, _door_grace_timer - delta)

	if not _ui_blocked:
		var reached_end := GameSession.clock.tick(delta)
		var cm := int(floor(GameSession.clock.minute_of_day))
		if cm != _last_clock_min:
			_last_clock_min = cm
			EventBus.clock_changed.emit(GameSession.clock.get_time_string(), GameSession.clock.get_phase_label())
		_sync_lighting()
		if GameSession.clock.minute_of_day >= 1290.0 and _warned_2130_day != GameSession.clock.day and not reached_end:
			_warned_2130_day = GameSession.clock.day
			EventBus.toast_requested.emit("已近晚间九点半，十点前请记得歇息睡觉！", Color(1.0, 0.88, 0.62, 1.0))
		if reached_end and _triggered_curfew_day != GameSession.clock.day:
			_triggered_curfew_day = GameSession.clock.day
			EventBus.curfew_triggered.emit(false)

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
		canvas_modulate.color = base.lerp(Color(1.0, 0.94, 0.84, 1.0), 0.30 if GameSession.clock.is_evening_lamps_on() else 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if _ui_blocked or player == null:
		return
	if event.is_action_pressed("toggle_sit"):
		player.call("set_sitting", not bool(player.get("is_sitting")))
		var svp := get_viewport()
		if svp != null:
			svp.set_input_as_handled()
		return
	if event.is_action_pressed("interact"):
		var vp := get_viewport()
		if vp != null:
			vp.set_input_as_handled()
		_try_interact()


func _try_interact() -> void:
	if player == null:
		return
	var target: Node = player.call("get_nearest_interactable")
	if target == null:
		return
	var iid := str(target.get_meta("interact_id", ""))
	match iid:
		"exit_yard":
			_exit_emitted = true
			EventBus.scene_change_requested.emit("home_yard", "from_house")
		"ledger":
			EventBus.modal_requested.emit("ledger")
		"bed":
			AudioManager.play_sfx("abacus", -3.0)
			GameSession.sleep_and_advance_day()
			_sync_lighting()
		"father":
			_talk_to_father()
		"daughter":
			_talk_to_daughter()


func _talk_to_father() -> void:
	if _father_npc:
		_father_npc.set_talking(true)
	var portrait := DataRegistry.get_portrait_path("father")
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


func _talk_to_daughter() -> void:
	if _daughter_npc:
		_daughter_npc.set_talking(true)
	var portrait := DataRegistry.get_portrait_path("daughter")
	var daughter_data: Dictionary = DataRegistry.get_day_scripts().get("daughter", {}) as Dictionary
	for gid in ["study_book", "cassette_tape"]:
		if GameSession.inventory.count_item(gid) > 0:
			var gres := GameSession.give_daughter_gift(gid)
			if bool(gres.get("ok", false)):
				AudioManager.play_sfx("coin", -6.0)
				_sync_desk_gifts()
				var g_line := str(daughter_data.get("gift_" + gid, "谢谢爸！"))
				EventBus.dialogue_requested.emit("女儿", portrait, g_line)
				return
	var daily: Dictionary = daughter_data.get("daily", {}) as Dictionary
	var line := str(daily.get(str(GameSession.clock.day), daily.get("7", "爸，今天也要顺顺利利呀！")))
	EventBus.dialogue_requested.emit("女儿", portrait, line)


func _emit_prompt_if_changed(p_visible: bool, text: String, screen_pos: Vector2) -> void:
	if p_visible == _last_prompt_visible and (not p_visible or (text == _last_prompt_text and screen_pos.distance_squared_to(_last_prompt_pos) < 1.0)):
		return
	_last_prompt_visible = p_visible
	_last_prompt_text = text
	_last_prompt_pos = screen_pos
	EventBus.world_prompt_updated.emit(p_visible, text, screen_pos)
