extends Node
## Lightweight SFX, BGM & ambient audio manager loading WAV assets safely across windowed and headless runs.

const SFX_PATHS := {
	"coin": "res://assets/audio/sfx/sfx_coin.wav",
	"whistle": "res://assets/audio/sfx/sfx_whistle.wav",
	"packup": "res://assets/audio/sfx/sfx_packup.wav",
	"till": "res://assets/audio/sfx/sfx_till.wav",
	"water": "res://assets/audio/sfx/sfx_water.wav",
	"lottery": "res://assets/audio/sfx/sfx_lottery.wav",
	"abacus": "res://assets/audio/sfx/sfx_abacus.wav",
	"eat": "res://assets/audio/sfx/sfx_eat.wav",
	"plant": "res://assets/audio/sfx/sfx_plant.wav",
	"harvest": "res://assets/audio/sfx/sfx_harvest.wav",
	"ui_click": "res://assets/audio/sfx/sfx_ui_click.wav",
	"footstep": "res://assets/audio/sfx/sfx_footstep.wav",
	"slingshot": "res://assets/audio/sfx/sfx_slingshot.wav",
	"hunt_hit": "res://assets/audio/sfx/sfx_hunt_hit.wav",
	"trap_snap": "res://assets/audio/sfx/sfx_trap_snap.wav",
	"cast_line": "res://assets/audio/sfx/sfx_cast_line.wav",
	"splash": "res://assets/audio/sfx/sfx_splash.wav",
	"fish_catch": "res://assets/audio/sfx/sfx_fish_catch.wav",
	"brick_hit": "res://assets/audio/sfx/sfx_brick_hit.wav",
	"brick_pay": "res://assets/audio/sfx/sfx_brick_pay.wav",
}

const BGM_PATHS := {
	"title": "res://assets/audio/bgm/bgm_title.wav",
	"house": "res://assets/audio/bgm/bgm_house.wav",
	"home_yard": "res://assets/audio/bgm/bgm_home_yard.wav",
	"town_market": "res://assets/audio/bgm/bgm_town_market.wav",
	"mountain": "res://assets/audio/bgm/bgm_mountain.wav",
	"brick_yard": "res://assets/audio/bgm/bgm_brick_yard.wav",
}

const AMB_PATHS := {
	"rain": "res://assets/audio/amb/amb_rain.wav",
}

var muted: bool = false
var last_sfx_played: String = ""
var current_ambient: String = ""
var current_bgm: String = ""

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _amb_player: AudioStreamPlayer = null
var _bgm_players: Array[AudioStreamPlayer] = []
var _active_bgm_idx: int = 0
var _bgm_tween: Tween = null
var _stream_cache: Dictionary = {}


func _ready() -> void:
	for i in range(4):
		var p := AudioStreamPlayer.new()
		p.name = "SfxPlayer_%d" % i
		add_child(p)
		_sfx_pool.append(p)
	_amb_player = AudioStreamPlayer.new()
	_amb_player.name = "AmbientPlayer"
	add_child(_amb_player)
	for i in range(2):
		var bp := AudioStreamPlayer.new()
		bp.name = "BgmPlayer_%d" % i
		add_child(bp)
		_bgm_players.append(bp)
	muted = (DisplayServer.get_name() == "headless")


func _load_stream(path: String) -> AudioStream:
	if _stream_cache.has(path):
		return _stream_cache[path] as AudioStream
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var st: AudioStream = ResourceLoader.load(path) as AudioStream
	if st != null:
		_stream_cache[path] = st
	return st


func _configure_wav_loop(st: AudioStream) -> void:
	if st is AudioStreamWAV:
		var wav := st as AudioStreamWAV
		wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
		wav.loop_begin = 0
		wav.loop_end = maxi(1, int(round(wav.get_length() * float(wav.mix_rate))))


func play_sfx(key: String, volume_db: float = -4.0, pitch_scale: float = 1.0) -> bool:
	var path := str(SFX_PATHS.get(key, ""))
	if path.is_empty():
		return false
	last_sfx_played = key
	if muted or _sfx_pool.is_empty():
		return FileAccess.file_exists(path)
	var st := _load_stream(path)
	if st == null:
		return false
	var player := _sfx_pool[_sfx_cursor % _sfx_pool.size()]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_pool.size()
	player.stream = st
	player.volume_db = volume_db
	player.pitch_scale = pitch_scale
	player.play()
	return true


func play_bgm(zone_id: String, fade_sec: float = 0.5, volume_db: float = -10.0) -> bool:
	if zone_id.is_empty():
		return false
	var path := str(BGM_PATHS.get(zone_id, ""))
	if path.is_empty() or not FileAccess.file_exists(path):
		return false
	if zone_id == current_bgm:
		if muted:
			return true
		if _bgm_players.size() > _active_bgm_idx and _bgm_players[_active_bgm_idx].playing:
			return true
	current_bgm = zone_id
	if muted or _bgm_players.size() < 2:
		for bp in _bgm_players:
			if bp.playing:
				bp.stop()
		return true
	var st := _load_stream(path)
	if st == null:
		current_bgm = ""
		return false
	_configure_wav_loop(st)
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = null

	var old_player := _bgm_players[_active_bgm_idx]
	_active_bgm_idx = 1 - _active_bgm_idx
	var new_player := _bgm_players[_active_bgm_idx]
	if new_player.playing:
		new_player.stop()
	new_player.stream = st

	if fade_sec <= 0.0:
		old_player.stop()
		old_player.stream = null
		new_player.volume_db = volume_db
		new_player.play()
		return true

	new_player.volume_db = -40.0
	new_player.play()
	_bgm_tween = create_tween().set_parallel(true)
	_bgm_tween.tween_property(new_player, "volume_db", volume_db, fade_sec)
	if old_player.playing:
		_bgm_tween.tween_property(old_player, "volume_db", -45.0, fade_sec)
		_bgm_tween.finished.connect(func() -> void:
			if is_instance_valid(old_player) and old_player != _bgm_players[_active_bgm_idx]:
				old_player.stop()
				old_player.stream = null
		)
	else:
		old_player.stream = null
	return true


func stop_bgm(fade_sec: float = 0.4) -> void:
	current_bgm = ""
	if _bgm_tween != null and _bgm_tween.is_valid():
		_bgm_tween.kill()
	_bgm_tween = null
	if _bgm_players.is_empty():
		return
	if muted or fade_sec <= 0.0:
		for bp in _bgm_players:
			if bp.playing:
				bp.stop()
			bp.stream = null
		return
	var playing_players: Array[AudioStreamPlayer] = []
	for bp in _bgm_players:
		if bp.playing:
			playing_players.append(bp)
		else:
			bp.stream = null
	if playing_players.is_empty():
		return
	_bgm_tween = create_tween().set_parallel(true)
	for bp in playing_players:
		_bgm_tween.tween_property(bp, "volume_db", -45.0, fade_sec)
	_bgm_tween.finished.connect(func() -> void:
		if current_bgm.is_empty():
			for bp in playing_players:
				if is_instance_valid(bp):
					bp.stop()
					bp.stream = null
	)


func set_ambient(key: String, volume_db: float = -13.0) -> void:
	if key == current_ambient:
		return
	current_ambient = key
	if _amb_player == null:
		return
	if key.is_empty():
		_amb_player.stop()
		_amb_player.stream = null
		return
	if muted:
		return
	var path := str(AMB_PATHS.get(key, ""))
	var st := _load_stream(path)
	if st == null:
		return
	_configure_wav_loop(st)
	_amb_player.stream = st
	_amb_player.volume_db = volume_db
	_amb_player.play()
