class_name WildAnimal2D
extends CharacterBody2D
## Live autumn mountain wildlife actor (wild_hare, pheasant, turtledove) with startle/flee AI & slingshot hit target.

signal escaped(animal: WildAnimal2D)

enum State { GRAZING, ALERT, FLEEING, CAUGHT }

const SPECIES_CONFIG := {
	"wild_hare": {"tex": "res://assets/sprites_2d/mountain/hunt_hare.png", "w": 46.0, "speed": 182.0, "hit_r": 26.0, "label": "肥野兔"},
	"pheasant": {"tex": "res://assets/sprites_2d/mountain/hunt_pheasant.png", "w": 52.0, "speed": 154.0, "hit_r": 28.0, "label": "彩羽山鸡"},
	"turtledove": {"tex": "res://assets/sprites_2d/mountain/hunt_turtledove.png", "w": 40.0, "speed": 132.0, "hit_r": 24.0, "label": "林间斑鸠"},
}

var species: String = "wild_hare"
var state: int = State.GRAZING
var home_pos: Vector2 = Vector2.ZERO
var sprite: Sprite2D = null
var _alert_lbl: Label = null
var _wander_target: Vector2 = Vector2.ZERO
var _state_timer: float = 1.5
var _flee_dir: Vector2 = Vector2.RIGHT
var _bob_phase: float = 0.0
var _base_sprite_y: float = -18.0
var _rng := RandomNumberGenerator.new()


func setup(p_species: String, start_pos: Vector2, shadow_tex: Texture2D = null) -> void:
	species = p_species if SPECIES_CONFIG.has(p_species) else "wild_hare"
	home_pos = start_pos
	global_position = start_pos
	_wander_target = start_pos
	_rng.randomize()

	collision_layer = 0
	collision_mask = 1

	var col := CollisionShape2D.new()
	var sh := CircleShape2D.new()
	sh.radius = 12.0
	col.shape = sh
	col.position = Vector2(0.0, -6.0)
	add_child(col)

	if shadow_tex != null:
		var sh_sp := Sprite2D.new()
		sh_sp.texture = shadow_tex
		sh_sp.z_index = -1
		sh_sp.position = Vector2(0.0, -3.0)
		sh_sp.scale = Vector2(0.75, 0.55)
		add_child(sh_sp)

	var cfg: Dictionary = SPECIES_CONFIG[species]
	var tex := load(str(cfg["tex"])) as Texture2D
	sprite = Sprite2D.new()
	sprite.texture = tex
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var tw := float(cfg["w"])
	var sc := tw / maxf(1.0, float(tex.get_width()) if tex != null else 64.0)
	sprite.scale = Vector2(sc, sc)
	var half_h := (float(tex.get_height()) * sc * 0.48) if tex != null else 18.0
	_base_sprite_y = -half_h
	sprite.position = Vector2(0.0, _base_sprite_y)
	add_child(sprite)

	_alert_lbl = Label.new()
	_alert_lbl.text = "！"
	_alert_lbl.visible = false
	_alert_lbl.position = Vector2(-6.0, -half_h * 2.0 - 18.0)
	_alert_lbl.add_theme_color_override("font_color", Color(0.98, 0.25, 0.16, 1.0))
	_alert_lbl.add_theme_font_size_override("font_size", 16)
	add_child(_alert_lbl)


func get_hit_radius() -> float:
	var cfg: Dictionary = SPECIES_CONFIG.get(species, SPECIES_CONFIG["wild_hare"])
	return float(cfg.get("hit_r", 26.0))


func get_display_name() -> String:
	var cfg: Dictionary = SPECIES_CONFIG.get(species, SPECIES_CONFIG["wild_hare"])
	return str(cfg.get("label", species))


func startle_away_from(origin: Vector2) -> void:
	if state == State.CAUGHT:
		return
	var away := global_position - origin
	if away.length() < 4.0:
		away = Vector2.RIGHT.rotated(_rng.randf_range(0.0, TAU))
	_flee_dir = away.normalized()
	state = State.FLEEING
	_state_timer = 3.2
	if _alert_lbl:
		_alert_lbl.visible = true


func tick_wildlife(delta: float, player_pos: Vector2, player_sprinting: bool) -> void:
	if state == State.CAUGHT:
		return
	var detect_r := 185.0 if player_sprinting else 128.0
	var dist := global_position.distance_to(player_pos)
	if dist <= detect_r and state != State.FLEEING:
		startle_away_from(player_pos)

	var cfg: Dictionary = SPECIES_CONFIG.get(species, SPECIES_CONFIG["wild_hare"])
	var max_spd := float(cfg.get("speed", 160.0))

	if state == State.FLEEING:
		velocity = _flee_dir * max_spd
		_state_timer -= delta
		if _state_timer <= 0.0 or global_position.distance_to(home_pos) >= 620.0:
			state = State.CAUGHT
			escaped.emit(self)
			queue_free()
			return
	elif state == State.GRAZING:
		_state_timer -= delta
		if _state_timer <= 0.0:
			var ang := _rng.randf_range(0.0, TAU)
			_wander_target = home_pos + Vector2(cos(ang), sin(ang)) * _rng.randf_range(28.0, 95.0)
			_state_timer = _rng.randf_range(2.2, 4.4)
		var dvec := _wander_target - global_position
		if dvec.length() > 8.0:
			velocity = dvec.normalized() * 44.0
		else:
			velocity = Vector2.ZERO

	move_and_slide()
	if velocity.length() > 8.0 and is_on_wall() and state == State.FLEEING:
		_flee_dir = _flee_dir.rotated(PI * 0.45)

	if sprite:
		if absf(velocity.x) > 2.0:
			sprite.flip_h = velocity.x < 0.0
		var hop_hz := 14.0 if state == State.FLEEING else 6.0
		var hop_amp := 5.0 if state == State.FLEEING else (2.0 if velocity.length() > 4.0 else 0.0)
		_bob_phase += delta * hop_hz
		sprite.position.y = _base_sprite_y - absf(sin(_bob_phase)) * hop_amp
