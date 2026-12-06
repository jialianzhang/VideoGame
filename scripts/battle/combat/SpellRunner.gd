class_name SpellRunner
extends Node

## 自动法术调度器（负责冷却推进、最近敌索敌与 5 种基础施法模式分发）
## 4★觉醒 / 5★神话追加效果全部委托给 SpellAwakeningEffects，保持本类职责单一。

const CAST_FLASH_DURATION := 0.24
const MIN_COOLDOWN := 0.25

var arena: Node = null
var _cooldowns: Array[float] = []
var _max_cooldowns: Array[float] = []
var _cast_flashes: Array[float] = []


func _ready() -> void:
	EventBus.request_reduce_random_spell_cd.connect(_on_reduce_random_cd)


func reset_cooldowns() -> void:
	_cooldowns.clear()
	_max_cooldowns.clear()
	_cast_flashes.clear()
	for i in range(GameState.spell_slots.size()):
		var slot := GameState.spell_slots[i]
		var td := DataDB.get_spell_tier(slot.id, slot.tier)
		var max_cd := maxf(MIN_COOLDOWN, float(td.get("cooldown", 1.5)))
		_cooldowns.append(0.22 + i * 0.16)
		_max_cooldowns.append(max_cd)
		_cast_flashes.append(0.0)


func _on_reduce_random_cd(seconds: float) -> void:
	if _cooldowns.is_empty():
		return
	var idx := randi() % _cooldowns.size()
	_cooldowns[idx] = maxf(0.05, _cooldowns[idx] - seconds)


func get_slot_cd_ratio(slot_idx: int) -> float:
	if slot_idx < 0 or slot_idx >= _cooldowns.size() or slot_idx >= _max_cooldowns.size():
		return 0.0
	var max_cd := maxf(0.05, _max_cooldowns[slot_idx])
	return clampf(_cooldowns[slot_idx] / max_cd, 0.0, 1.0)


func get_slot_flash(slot_idx: int) -> float:
	if slot_idx < 0 or slot_idx >= _cast_flashes.size():
		return 0.0
	return clampf(_cast_flashes[slot_idx] / CAST_FLASH_DURATION, 0.0, 1.0)


func tick(delta: float, player: Node2D, enemies: Array) -> void:
	if player == null or player.is_dead:
		return
	while _cooldowns.size() < GameState.spell_slots.size():
		_cooldowns.append(0.3)
		_max_cooldowns.append(1.5)
		_cast_flashes.append(0.0)

	var haste := GameState.get_effective_haste()
	for i in range(GameState.spell_slots.size()):
		if _cast_flashes[i] > 0.0:
			_cast_flashes[i] = maxf(0.0, _cast_flashes[i] - delta)
		_cooldowns[i] -= delta * haste
		if _cooldowns[i] <= 0.0:
			var slot := GameState.spell_slots[i]
			var spell := DataDB.get_spell(slot.id)
			var tier_data := DataDB.get_spell_tier(slot.id, slot.tier)
			if spell.is_empty() or tier_data.is_empty():
				_cooldowns[i] = 1.0
				_max_cooldowns[i] = 1.0
				continue
			if _try_cast_spell(spell, tier_data, slot.tier, player, enemies):
				var next_cd := maxf(MIN_COOLDOWN, float(tier_data.get("cooldown", 1.5)))
				_cooldowns[i] = next_cd
				_max_cooldowns[i] = next_cd
				_cast_flashes[i] = CAST_FLASH_DURATION
			else:
				_cooldowns[i] = 0.16


func _find_nearest_enemy(origin: Vector2, max_range: float, enemies: Array) -> Node2D:
	var best: Node2D = null
	var best_d2 := max_range * max_range
	for e in enemies:
		if not is_instance_valid(e) or e.is_dead:
			continue
		var d2 := origin.distance_squared_to(e.global_position)
		if d2 <= best_d2:
			best_d2 = d2
			best = e
	return best


func _try_cast_spell(spell: Dictionary, tier: Dictionary, tier_num: int, player: Node2D, enemies: Array) -> bool:
	var area_mult := GameState.get_area_mult()
	var max_range := float(spell.get("range", 440.0)) * area_mult
	var target := _find_nearest_enemy(player.global_position, max_range, enemies)
	if target == null:
		return false

	var ctx := _build_cast_context(spell, tier, tier_num, player, target, area_mult)
	match str(ctx["pattern"]):
		"melee_arc":
			_cast_melee_arc(ctx, tier)
		"self_aoe":
			_cast_self_aoe(ctx, tier)
		"target_aoe":
			_cast_target_aoe(ctx, spell, tier, target)
		"ground_zone":
			_cast_ground_zone(ctx, tier)
		"projectile":
			_cast_projectile(ctx, spell, tier)

	AudioMgr.play_sfx(str(ctx["sfx"]), -4.0)
	EventBus.spell_cast.emit(spell, tier, player.global_position, target.global_position)
	return true


func _build_cast_context(
	spell: Dictionary,
	tier: Dictionary,
	tier_num: int,
	player: Node2D,
	target: Node2D,
	area_mult: float
) -> Dictionary:
	var spell_id := str(spell.get("id", ""))
	var pattern := str(spell.get("pattern", "target_aoe"))
	var awakened := tier_num >= 4
	var mythic := tier_num >= 5
	var frost_stacks := SpellAwakeningEffects.resolve_frost_stacks(
		spell_id, int(spell.get("frost_stacks", 0)), awakened, mythic
	)

	var tags: Array = ["spell", pattern]
	if bool(spell.get("spawns_creep_on_kill", false)):
		tags.append("curse")
	if frost_stacks > 0:
		tags.append("frost")
	if awakened:
		tags.append("awakened")
	if mythic:
		tags.append("mythic")

	var hdr_tint := (
		Color(1.62, 1.48, 1.75, 1.0) if mythic
		else (Color(1.52, 1.44, 1.25, 1.0) if awakened else Color(1.30, 1.30, 1.30, 1.0))
	)
	var base_dmg := float(tier.get("damage", 20.0)) * GameState.get_damage_mult()
	var origin := player.global_position
	var target_pos := target.global_position

	return {
		"spell_id": spell_id,
		"pattern": pattern,
		"faction": str(spell.get("faction", "lyonar")),
		"fx_id": str(spell.get("fx_id", "")),
		"sfx": str(spell.get("sfx", "")),
		"awakened": awakened,
		"mythic": mythic,
		"base_dmg": base_dmg,
		"effective_dmg": base_dmg,
		"area_mult": area_mult,
		"bonus_crit": float(spell.get("bonus_crit", 0.0)),
		"frost_stacks": frost_stacks,
		"kb": float(tier.get("knockback", 80.0)),
		"tags": tags,
		"origin": origin,
		"target_pos": target_pos,
		"base_dir": (target_pos - origin).normalized(),
		"hdr_tint": hdr_tint,
		"radius": 0.0,
	}


func _cast_melee_arc(ctx: Dictionary, tier: Dictionary) -> void:
	var dir: Vector2 = ctx["base_dir"]
	var hit_pos: Vector2 = ctx["origin"] + dir * 86.0
	var rad := float(tier.get("radius", 122.0)) * float(ctx["area_mult"])
	ctx["radius"] = rad

	EventBus.request_aoe_damage.emit(
		hit_pos, rad, ctx["base_dmg"], ctx["faction"], ctx["tags"],
		ctx["kb"], ctx["frost_stacks"], ctx["bonus_crit"]
	)
	EventBus.request_spawn_fx.emit(ctx["fx_id"], hit_pos, rad / 76.0, dir.angle(), ctx["hdr_tint"])
	var sh := float(tier.get("shield_gain", 0.0))
	if sh > 0.0:
		GameState.add_shield(sh)
	SpellAwakeningEffects.apply(ctx)


func _cast_self_aoe(ctx: Dictionary, tier: Dictionary) -> void:
	var rad := float(tier.get("radius", 162.0)) * float(ctx["area_mult"])
	ctx["radius"] = rad

	EventBus.request_aoe_damage.emit(
		ctx["origin"], rad, ctx["base_dmg"], ctx["faction"], ctx["tags"],
		ctx["kb"], ctx["frost_stacks"], ctx["bonus_crit"]
	)
	EventBus.request_spawn_fx.emit(ctx["fx_id"], ctx["origin"], rad / 88.0, 0.0, ctx["hdr_tint"])
	var heal := float(tier.get("heal", 0.0))
	if heal > 0.0:
		GameState.heal_player(heal)
	SpellAwakeningEffects.apply(ctx)


func _cast_target_aoe(ctx: Dictionary, spell: Dictionary, tier: Dictionary, target: Node2D) -> void:
	var rad := float(tier.get("radius", 110.0)) * float(ctx["area_mult"])
	var dmg: float = ctx["base_dmg"]
	if float(spell.get("creep_bonus_mult", 0.0)) > 0.0 and target.on_creep:
		dmg *= (1.0 + float(spell["creep_bonus_mult"]))
	ctx["radius"] = rad
	ctx["effective_dmg"] = dmg

	EventBus.request_aoe_damage.emit(
		ctx["target_pos"], rad, dmg, ctx["faction"], ctx["tags"],
		ctx["kb"], ctx["frost_stacks"], ctx["bonus_crit"]
	)
	EventBus.request_spawn_fx.emit(ctx["fx_id"], ctx["target_pos"], rad / 72.0, 0.0, ctx["hdr_tint"])
	SpellAwakeningEffects.apply(ctx)


func _cast_ground_zone(ctx: Dictionary, tier: Dictionary) -> void:
	var rad := float(tier.get("radius", 82.0)) * GameState.get_creep_radius_mult()
	var dur := float(tier.get("duration", 6.0)) + GameState.get_creep_duration_bonus()
	var z_dmg := float(tier.get("damage", 10.0))
	var target_pos: Vector2 = ctx["target_pos"]

	if bool(ctx["mythic"]):
		# T5 神话：五芒星铺设 5 块暗影地砖 + 中心黑洞奇点
		for k in range(5):
			var ang := k * (TAU / 5.0)
			EventBus.request_spawn_creep.emit(target_pos + Vector2.RIGHT.rotated(ang) * 96.0, rad, z_dmg, dur)
		EventBus.request_spawn_black_hole.emit(
			target_pos, 235.0 * float(ctx["area_mult"]), z_dmg * 1.35 * GameState.get_damage_mult(), 3.5
		)
	elif bool(ctx["awakened"]):
		for k in range(3):
			var ang := k * (TAU / 3.0)
			EventBus.request_spawn_creep.emit(target_pos + Vector2.RIGHT.rotated(ang) * 72.0, rad, z_dmg, dur)
	else:
		EventBus.request_spawn_creep.emit(target_pos, rad, z_dmg, dur)


func _cast_projectile(ctx: Dictionary, spell: Dictionary, tier: Dictionary) -> void:
	var count := int(tier.get("count", 1))
	var pierce := int(tier.get("pierce", 1)) + GameState.get_bonus_pierce()
	var base_dir: Vector2 = ctx["base_dir"]
	var spd := float(spell.get("proj_speed", 700.0))
	var fan := 0.72 if count >= 7 else (0.52 if count >= 5 else 0.30)
	var fx_id: String = ctx["fx_id"]
	var awakened: bool = ctx["awakened"]
	var mythic: bool = ctx["mythic"]

	var proj_scale := (
		(1.6 if mythic else (1.45 if awakened else 1.25))
		if fx_id == "fx_f1_casterprojectile"
		else (1.28 if mythic else (1.15 if awakened else 0.95))
	)
	var proj_radius := 26.0 if mythic else (24.0 if awakened else 22.0)

	for k in range(count):
		var spread := 0.0 if count == 1 else (float(k) / float(count - 1) - 0.5) * fan
		var crit := randf() < (GameState.get_crit_chance() + float(ctx["bonus_crit"]))
		var pdmg := float(ctx["base_dmg"]) * (GameState.get_crit_dmg() if crit else 1.0)
		var spec := ProjectileSpec.make_player(
			ctx["origin"] + Vector2(0, -28),
			base_dir.rotated(spread),
			spd,
			pdmg,
			crit,
			ctx["faction"],
			ctx["tags"],
			pierce,
			fx_id,
			proj_scale,
			proj_radius,
			ctx["hdr_tint"],
			ctx["frost_stacks"]
		)
		EventBus.request_spawn_projectile.emit(spec)

	SpellAwakeningEffects.apply(ctx)
