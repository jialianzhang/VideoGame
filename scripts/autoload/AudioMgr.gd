extends Node

## 全局音频管理器（BGM 循环播放 + 14 通道轮询音效池 + 同名音效节流）

const SFX_POOL_SIZE := 14
const MUSIC_VOLUME_DB := -10.0
const SFX_BASE_VOLUME_DB := -6.0
const SFX_THROTTLE_MS := 45

var _music_player: AudioStreamPlayer
var _sfx_players: Array[AudioStreamPlayer] = []
var _sfx_cursor: int = 0
var _sfx_cache: Dictionary = {}
var _music_cache: Dictionary = {}
var _current_music: String = ""
var _last_play_ms: Dictionary = {}
var muted: bool = false


func _ready() -> void:
	_music_player = AudioStreamPlayer.new()
	_music_player.volume_db = MUSIC_VOLUME_DB
	add_child(_music_player)

	for _i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.volume_db = SFX_BASE_VOLUME_DB
		add_child(p)
		_sfx_players.append(p)


func _exit_tree() -> void:
	if _music_player:
		_music_player.stop()
		_music_player.stream = null
	for p in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_cache.clear()
	_music_cache.clear()


func toggle_mute() -> bool:
	muted = not muted
	if muted:
		stop_music()
	return muted


func play_music(track_name: String) -> void:
	if muted or track_name == _current_music:
		return
	var path := "res://assets/audio/music/%s.ogg" % track_name
	var stream: AudioStream = _music_cache.get(track_name, null)
	if stream == null and ResourceLoader.exists(path):
		stream = load(path)
		if stream is AudioStreamOggVorbis:
			stream.loop = true
		_music_cache[track_name] = stream
	if stream == null:
		return
	_current_music = track_name
	_music_player.stream = stream
	_music_player.play()


func stop_music() -> void:
	_current_music = ""
	if _music_player:
		_music_player.stop()


func play_sfx(sfx_name: String, volume_offset_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	if muted or sfx_name.is_empty():
		return
	var now := Time.get_ticks_msec()
	if now - int(_last_play_ms.get(sfx_name, 0)) < SFX_THROTTLE_MS:
		return
	_last_play_ms[sfx_name] = now

	var stream: AudioStream = _sfx_cache.get(sfx_name, null)
	if stream == null:
		var path := "res://assets/audio/sfx/%s.wav" % sfx_name
		if ResourceLoader.exists(path):
			stream = load(path)
			_sfx_cache[sfx_name] = stream
	if stream == null:
		return

	var player := _sfx_players[_sfx_cursor]
	_sfx_cursor = (_sfx_cursor + 1) % _sfx_players.size()
	player.stream = stream
	player.volume_db = SFX_BASE_VOLUME_DB + volume_offset_db
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()
