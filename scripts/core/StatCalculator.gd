class_name StatCalculator
extends RefCounted

## 角色属性与神器规则缓存计算器
## 仅对“构筑静态聚合项”（神器词条求和、rule_flag 计数）做脏标记缓存，
## 动态项（临时 Buff、暗影地砖数量、踩地砖状态）即时叠加，兼顾性能与 100% 数值等价。

var _dirty: bool = true
var _artifact_stats: Dictionary = {}
var _rule_counts: Dictionary = {}
var _cached_artifacts_ref: Array[String] = []


func mark_dirty() -> void:
	_dirty = true


func _ensure_cache(artifacts: Array[String]) -> void:
	if not _dirty and _cached_artifacts_ref.size() == artifacts.size():
		return
	_dirty = false
	_artifact_stats.clear()
	_rule_counts.clear()
	_cached_artifacts_ref = artifacts.duplicate()

	for aid in artifacts:
		var art := DataDB.get_artifact(aid)
		if art.is_empty():
			continue
		var flag := str(art.get("rule_flag", ""))
		if not flag.is_empty():
			_rule_counts[flag] = int(_rule_counts.get(flag, 0)) + 1
		var stats: Dictionary = art.get("stats", {})
		for key in stats.keys():
			_artifact_stats[key] = float(_artifact_stats.get(key, 0.0)) + float(stats[key])


func has_rule(artifacts: Array[String], flag: String) -> bool:
	_ensure_cache(artifacts)
	return int(_rule_counts.get(flag, 0)) > 0


func count_rule(artifacts: Array[String], flag: String) -> int:
	_ensure_cache(artifacts)
	return int(_rule_counts.get(flag, 0))


func _stat_sum(artifacts: Array[String], stat_key: String) -> float:
	_ensure_cache(artifacts)
	return float(_artifact_stats.get(stat_key, 0.0))


func get_computed_max_hp(hero_id: String, artifacts: Array[String]) -> float:
	var hero := DataDB.get_hero(hero_id)
	var base := float(hero.get("max_hp", 100.0)) + _stat_sum(artifacts, "max_hp")
	var mult := maxf(0.45, 1.0 + _stat_sum(artifacts, "max_hp_mult"))
	return maxf(40.0, round(base * mult))


func get_wave_start_shield(hero_id: String, artifacts: Array[String], lyonar_tier: int) -> float:
	var hero := DataDB.get_hero(hero_id)
	var base := float(hero.get("start_shield", 0.0)) + _stat_sum(artifacts, "start_shield")
	if lyonar_tier >= 2:
		base += get_computed_max_hp(hero_id, artifacts) * 0.20
	return round(base)


func get_damage_mult(artifacts: Array[String], active_creep_count: int, high_tier_count: int = 0) -> float:
	var mult := 1.0 + _stat_sum(artifacts, "damage_mult")
	var stacks := count_rule(artifacts, "creep_scales_damage")
	if stacks > 0:
		mult += minf(0.80, float(active_creep_count) * 0.05 * float(stacks))
	if has_rule(artifacts, "star_crown_scale") and high_tier_count > 0:
		mult += float(high_tier_count) * 0.10
	return maxf(0.4, mult)


func get_haste(artifacts: Array[String], high_tier_count: int = 0) -> float:
	var h := 1.0 + _stat_sum(artifacts, "haste")
	if has_rule(artifacts, "star_crown_scale") and high_tier_count > 0:
		h += float(high_tier_count) * 0.05
	return clampf(h, 0.5, 1.65)


func get_crit_chance(hero_id: String, artifacts: Array[String], songhai_tier: int, buffs: TempBuffState) -> float:
	var hero := DataDB.get_hero(hero_id)
	var c := float(hero.get("crit_chance", 0.08)) + _stat_sum(artifacts, "crit_chance")
	if songhai_tier >= 2:
		c += 0.15
	if buffs.is_active(TempBuffState.SHADOW_BLADE):
		c += 0.25
	if buffs.is_active(TempBuffState.ASTRAL_RESONANCE):
		c += 0.15
	return clampf(c, 0.0, 0.95)


func get_crit_dmg(artifacts: Array[String], buffs: TempBuffState) -> float:
	var bonus := 0.35 if buffs.is_active(TempBuffState.SHADOW_BLADE) else 0.0
	return 1.75 + _stat_sum(artifacts, "crit_dmg") + bonus


func get_move_speed(
	hero_id: String,
	artifacts: Array[String],
	abyssian_tier: int,
	buffs: TempBuffState,
	standing_on_creep: bool
) -> float:
	var hero := DataDB.get_hero(hero_id)
	var spd := float(hero.get("move_speed", 295.0)) * (1.0 + _stat_sum(artifacts, "speed_mult"))
	if standing_on_creep and abyssian_tier >= 6:
		spd *= 1.25
	if buffs.is_active(TempBuffState.SHADOW_BLADE):
		spd *= 1.15
	if buffs.is_active(TempBuffState.SWIFTNESS):
		spd *= 1.18
	if buffs.is_active(TempBuffState.ASTRAL_RESONANCE):
		spd *= 1.15
	return clampf(spd, 160.0, 620.0)


func get_dash_cooldown(hero_id: String, artifacts: Array[String], songhai_tier: int) -> float:
	var hero := DataDB.get_hero(hero_id)
	var cd := float(hero.get("dash_cooldown", 1.20))
	var cdr := _stat_sum(artifacts, "dash_cdr")
	if songhai_tier >= 2:
		cdr += 0.20
	return maxf(0.38, cd * (1.0 - minf(0.65, cdr)))


func get_area_mult(artifacts: Array[String]) -> float:
	return maxf(0.6, 1.0 + _stat_sum(artifacts, "area_mult"))


func get_creep_radius_mult(hero_id: String, artifacts: Array[String]) -> float:
	var hero := DataDB.get_hero(hero_id)
	return float(hero.get("creep_radius_mult", 1.0)) * get_area_mult(artifacts)


func get_creep_duration_bonus(artifacts: Array[String]) -> float:
	return _stat_sum(artifacts, "creep_duration_bonus")


func get_freeze_duration(hero_id: String, vanar_tier: int = 2) -> float:
	var hero := DataDB.get_hero(hero_id)
	var base := 1.8 if vanar_tier >= 2 else 1.25
	return base + float(hero.get("freeze_bonus_duration", 0.0))


func get_chilled_bonus_mult(hero_id: String) -> float:
	var hero := DataDB.get_hero(hero_id)
	return float(hero.get("chilled_dmg_mult", 0.0))


func get_armor(artifacts: Array[String]) -> float:
	return _stat_sum(artifacts, "armor")


func get_bonus_pierce(artifacts: Array[String]) -> int:
	return int(round(_stat_sum(artifacts, "bonus_pierce")))


func get_pickup_radius(artifacts: Array[String]) -> float:
	return 140.0 * (1.0 + _stat_sum(artifacts, "pickup_mult"))


func get_gold_mult(artifacts: Array[String]) -> float:
	return 1.0 + _stat_sum(artifacts, "gold_mult")


func get_free_rerolls(artifacts: Array[String]) -> int:
	return int(round(_stat_sum(artifacts, "free_rerolls")))


func get_bonus_orb_chance(hero_id: String) -> float:
	var hero := DataDB.get_hero(hero_id)
	return float(hero.get("bonus_orb_chance", 0.0))
