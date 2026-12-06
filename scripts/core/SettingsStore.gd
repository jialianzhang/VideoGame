class_name SettingsStore
extends RefCounted

## 玩家偏好设置持久化模块（音量、己方特效透明度、震屏开关、飘字模式、3D 画面品质三档）

const SETTINGS_PATH := "user://rift_survivor_settings.json"

const DMG_TEXT_ALL := 0
const DMG_TEXT_CRITS_ONLY := 1
const DMG_TEXT_OFF := 2

const QUALITY_PERFORMANCE := 0  # 流畅
const QUALITY_BALANCED := 1     # 平衡
const QUALITY_CINEMATIC := 2    # 电影（默认）

var master_volume: float = 1.0
var music_volume: float = 0.85
var sfx_volume: float = 0.90
var vfx_opacity: float = 0.78
var screen_shake_enabled: bool = true
var damage_numbers_mode: int = DMG_TEXT_ALL
var graphics_quality: int = QUALITY_CINEMATIC


static func get_quality_label(tier: int) -> String:
	match tier:
		QUALITY_PERFORMANCE:
			return "流畅"
		QUALITY_BALANCED:
			return "平衡"
		_:
			return "电影"


func load_settings() -> void:
	if not FileAccess.file_exists(SETTINGS_PATH):
		apply_runtime()
		return
	var raw := FileAccess.get_file_as_string(SETTINGS_PATH)
	var parsed: Variant = JSON.parse_string(raw)
	if parsed is Dictionary:
		master_volume = clampf(float(parsed.get("master_volume", 1.0)), 0.0, 1.0)
		music_volume = clampf(float(parsed.get("music_volume", 0.85)), 0.0, 1.0)
		sfx_volume = clampf(float(parsed.get("sfx_volume", 0.90)), 0.0, 1.0)
		vfx_opacity = clampf(float(parsed.get("vfx_opacity", 0.78)), 0.30, 1.0)
		screen_shake_enabled = bool(parsed.get("screen_shake_enabled", true))
		damage_numbers_mode = clampi(int(parsed.get("damage_numbers_mode", DMG_TEXT_ALL)), 0, 2)
		graphics_quality = clampi(int(parsed.get("graphics_quality", QUALITY_CINEMATIC)), 0, 2)
	apply_runtime()


func save_settings() -> void:
	apply_runtime()
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f == null:
		return
	var payload := {
		"master_volume": master_volume,
		"music_volume": music_volume,
		"sfx_volume": sfx_volume,
		"vfx_opacity": vfx_opacity,
		"screen_shake_enabled": screen_shake_enabled,
		"damage_numbers_mode": damage_numbers_mode,
		"graphics_quality": graphics_quality,
	}
	f.store_string(JSON.stringify(payload, "  "))
	f.close()


func apply_runtime() -> void:
	AudioMgr.set_volumes(master_volume, music_volume, sfx_volume)
	if EventBus != null:
		EventBus.graphics_quality_changed.emit(graphics_quality)
