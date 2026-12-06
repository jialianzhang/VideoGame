class_name TempBuffState
extends RefCounted

## 局内临时增益统一管理器（消除 Player 与 GameState 双份维护 frenzy 的隐患）
## 后续新增圣坛/符阵/药水增益，只需在 BUFF_DEFS 登记一条元数据即可自动接入计时与 HUD 展示。

const FRENZY := "frenzy"
const SHADOW_BLADE := "shadow_blade"
const SOUL_SIPHON := "soul_siphon"
const SWIFTNESS := "swiftness"
const ULT_HOLY_BARRAGE := "ult_holy_barrage"
const ULT_SHADOW_DANCE := "ult_shadow_dance"
const ULT_ABSOLUTE_ZERO := "ult_absolute_zero"
const ASTRAL_RESONANCE := "astral_resonance"

const BUFF_DEFS: Array[Dictionary] = [
	{"id": FRENZY, "label": "狂暴攻速 %.1fs"},
	{"id": SHADOW_BLADE, "label": "影刃暴击 %.1fs"},
	{"id": SOUL_SIPHON, "label": "噬影吸血 %.1fs"},
	{"id": SWIFTNESS, "label": "疾风 %.1fs"},
	{"id": ASTRAL_RESONANCE, "label": "✦ 星穹共鸣 %.1fs"},
	{"id": ULT_HOLY_BARRAGE, "label": "★ 圣裁剑雨 %.1fs"},
	{"id": ULT_SHADOW_DANCE, "label": "★ 血月影舞 %.1fs"},
	{"id": ULT_ABSOLUTE_ZERO, "label": "★ 绝对零度 %.1fs"},
]

var _timers: Dictionary = {}


func _init() -> void:
	reset()


func reset() -> void:
	_timers.clear()
	for def in BUFF_DEFS:
		_timers[def["id"]] = 0.0


func apply(buff_id: String, duration: float) -> void:
	if duration <= 0.0:
		return
	_timers[buff_id] = maxf(float(_timers.get(buff_id, 0.0)), duration)


func tick(delta: float) -> void:
	for buff_id in _timers.keys():
		var rem := float(_timers[buff_id])
		if rem > 0.0:
			_timers[buff_id] = maxf(0.0, rem - delta)


func is_active(buff_id: String) -> bool:
	return float(_timers.get(buff_id, 0.0)) > 0.0


func get_remaining(buff_id: String) -> float:
	return float(_timers.get(buff_id, 0.0))


func get_active_hud_labels() -> Array[String]:
	var parts: Array[String] = []
	for def in BUFF_DEFS:
		var rem := get_remaining(str(def["id"]))
		if rem > 0.0:
			parts.append(str(def["label"]) % rem)
	return parts
