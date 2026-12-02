extends Node
## Lightweight SFX & ambient audio manager loading WAV assets safely across windowed and headless runs.

const SFX_PATHS := {
	"coin": "res://assets/audio/sfx/sfx_coin.wav",
	"whistle": "res://assets/audio/sfx/sfx_whistle.wav",
	"packup": "res://assets/audio/sfx/sfx_packup.wav",
	"till": "res://assets/audio/sfx/sfx_till.wav",
	"water": "res://assets/audio/sfx/sfx_water.wav",
	"lottery": "res://assets/audio/sfx/sfx_lottery.wav",
	"abacus": "res://assets/audio/sfx/sfx_abacus.wav",
}

const AMB_PATHS := {
	"rain": "res://assets/audio/amb/amb_rain.wav",
}

var muted: bool = false
var last_sfx_played: String = ""
var current_ambient: String = ""

var _sfx_pool: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _amb_player: AudioStreamPlayer = null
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


func play_sfx(key: String, volume_db: float = -4.0) -> bool:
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
	player.play()
	return true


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
	if st is AudioStreamWAV:
		(st as AudioStreamWAV).loop_mode = AudioStreamWAV.LOOP_FORWARD
		(st as AudioStreamWAV).loop_begin = 0
		(st as AudioStreamWAV).loop_end = int((st as AudioStreamWAV).data.size() / 2)
	_amb_player.stream = st
	_amb_player.volume_db = volume_db
	_amb_player.play()
