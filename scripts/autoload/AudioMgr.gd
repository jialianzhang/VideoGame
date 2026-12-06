extends Node

## 全局音频管理器（BGM 淡入淡出循环播放 + 14 通道轮询音效池 + 独立音量控制 + 同名音效节流）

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
var _last_music_track: String = ""
var _last_play_ms: Dictionary = {}
var muted: bool = false:
	set(v):
		muted = v
		if muted:
			if _music_tween and _music_tween.is_valid():
				_music_tween.kill()
			if _music_player:
				_music_player.stop()
				_music_player.stream = null
			_current_music = ""

var master_volume: float = 1.0
var music_volume: float = 1.0
var sfx_volume: float = 1.0
var _music_tween: Tween = null


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player = AudioStreamPlayer.new()
	_music_player.process_mode = Node.PROCESS_MODE_ALWAYS
	_music_player.volume_db = _effective_music_db()
	add_child(_music_player)

	for _i in range(SFX_POOL_SIZE):
		var p := AudioStreamPlayer.new()
		p.process_mode = Node.PROCESS_MODE_ALWAYS
		p.volume_db = _effective_sfx_db(0.0)
		add_child(p)
		_sfx_players.append(p)


func _exit_tree() -> void:
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player:
		_music_player.stop()
		_music_player.stream = null
	for p in _sfx_players:
		if is_instance_valid(p):
			p.stop()
			p.stream = null
	_sfx_cache.clear()
	_music_cache.clear()


func _effective_music_db() -> float:
	var lin := clampf(master_volume * music_volume, 0.0, 1.5)
	if lin <= 0.001 or muted:
		return -80.0
	return MUSIC_VOLUME_DB + linear_to_db(lin)


func _effective_sfx_db(offset_db: float) -> float:
	var lin := clampf(master_volume * sfx_volume, 0.0, 1.5)
	if lin <= 0.001 or muted:
		return -80.0
	return SFX_BASE_VOLUME_DB + offset_db + linear_to_db(lin)


func set_volumes(master: float, music: float, sfx: float) -> void:
	master_volume = clampf(master, 0.0, 1.0)
	music_volume = clampf(music, 0.0, 1.0)
	sfx_volume = clampf(sfx, 0.0, 1.0)
	if _music_player:
		_music_player.volume_db = _effective_music_db()


func toggle_mute() -> bool:
	muted = not muted
	if muted:
		if _music_player:
			_music_player.stop()
		_current_music = ""
	else:
		if not _last_music_track.is_empty():
			play_music(_last_music_track)
	return muted


func play_music(track_name: String) -> void:
	if not track_name.is_empty():
		_last_music_track = track_name
	if muted or track_name.is_empty() or track_name == _current_music:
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
	if DisplayServer.get_name() == "headless":
		return
	var target_db := _effective_music_db()
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	_music_player.stream = stream
	_music_player.volume_db = target_db - 18.0
	_music_player.play()
	if is_inside_tree():
		_music_tween = create_tween()
		_music_tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
		_music_tween.tween_property(_music_player, "volume_db", target_db, 0.28)
	else:
		_music_player.volume_db = target_db


func stop_music() -> void:
	_current_music = ""
	if _music_tween and _music_tween.is_valid():
		_music_tween.kill()
	if _music_player:
		_music_player.stop()


func play_sfx(sfx_name: String, volume_offset_db: float = 0.0, pitch_jitter: float = 0.08) -> void:
	if muted or sfx_name.is_empty() or master_volume * sfx_volume <= 0.001:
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
	player.volume_db = _effective_sfx_db(volume_offset_db)
	player.pitch_scale = randf_range(1.0 - pitch_jitter, 1.0 + pitch_jitter)
	player.play()
