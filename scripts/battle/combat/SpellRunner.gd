class_name SpellRunner
extends Node

## 自动法术调度器（负责冷却推进、最近敌索敌与 9 种施法模式分发）
## 支持 melee_arc / self_aoe / target_aoe / ground_zone / projectile / orbit / chain / summon / beam。
## 4★觉醒 / 5★神话追加效果全部委托给 SpellAwakeningEffects，保持本类职责单一。

const CAST_FLASH_DURATION := 0.24
const MIN_COOLDOWN := 0.65
const GLOBAL_CAST_STAGGER := 0.27

var arena: Node = null
var _cooldowns: Array[float] = []
var _max_cooldowns: Array[float] = []
var _cast_flashes: Array[float] = []
var _global_stagger_timer: float = 0.0
var _cast_rr_cursor: int = 0
var _next_burst_id: int = 1


func _ready() -> void:
	EventBus.request_reduce_random_spell_cd.connect(_on_reduce_random_cd)


func reset_cooldowns() -> void:
	_cooldowns.clear()
	_max_cooldowns.clear()
	_cast_flashes.clear()
	_global_stagger_timer = 0.0
	_cast_rr_cursor = 0
	for i in range(GameState.spell_slots.size()):
		var slot := GameState.spell_slots[i]
		var td := DataDB.get_spell_tier(slot.id, slot.tier)
		var max_cd := maxf(MIN_COOLDOWN, float(td.get("cooldown", 1.5)))
		_cooldowns.append(0.18 + i * 0.22)
		_max_cooldowns.append(max_cd)
		_cast_flashes.append(0.0)


func _on_reduce_random_cd(seconds: float) -> void:
	if _cooldowns.is_empty():
		return
	var idx := randi() % _cooldowns.size()
	_cooldowns[idx] = maxf(0.05, _cooldowns[idx] - seconds)


func halve_all_cooldowns() -> void:
	for i in range(_cooldowns.size()):
		_cooldowns[i] = maxf(0.05, _cooldowns[i] * 0.5)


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
	var slot_count := GameState.spell_slots.size()
	while _cooldowns.size() < slot_count:
		_cooldowns.append(0.35)
		_max_cooldowns.append(2.0)
		_cast_flashes.append(0.0)

	if _global_stagger_timer > 0.0:
		_global_stagger_timer = maxf(0.0, _global_stagger_timer - delta)

	var haste := GameState.get_effective_haste()
	for i in range(slot_count):
		if _cast_flashes[i] > 0.0:
			_cast_flashes[i] = maxf(0.0, _cast_flashes[i] - delta)
		if _cooldowns[i] > 0.0:
			_cooldowns[i] = maxf(0.0, _cooldowns[i] - delta * haste)

	if _global_stagger_timer > 0.0 or slot_count <= 0:
		return

	# 轮询微错峰调度：单帧最多触发 1 枚法术，以 0.18s 节奏交错施放，避免多槽同帧轰炸堆叠
	for offset in range(slot_count):
		var idx := (_cast_rr_cursor + offset) % slot_count
		if _cooldowns[idx] > 0.0:
			continue
		var slot := GameState.spell_slots[idx]
		var spell := DataDB.get_spell(slot.id)
		var tier_data := DataDB.get_spell_tier(slot.id, slot.tier)
		if spell.is_empty() or tier_data.is_empty():
			_cooldowns[idx] = 1.0
			_max_cooldowns[idx] = 1.0
			continue
		if _try_cast_spell(spell, tier_data, slot.tier, player, enemies):
			var next_cd := maxf(MIN_COOLDOWN, float(tier_data.get("cooldown", 1.5)))
			_cooldowns[idx] = next_cd
			_max_cooldowns[idx] = next_cd
			_cast_flashes[idx] = CAST_FLASH_DURATION
			_global_stagger_timer = GLOBAL_CAST_STAGGER
			_cast_rr_cursor = (idx + 1) % slot_count
			break
		else:
			_cooldowns[idx] = 0.20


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
		"orbit":
			_cast_orbit(ctx, tier)
		"chain":
			_cast_chain(ctx, tier, target, enemies)
		"summon":
			_cast_summon(ctx, spell, tier)
		"beam":
			_cast_beam(ctx, tier, enemies)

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

	var tags: Array = ["spell", pattern, "src:" + spell_id]
	if bool(spell.get("spawns_creep_on_kill", false)):
		tags.append("curse")
	if frost_stacks > 0:
		tags.append("frost")
	if awakened:
		tags.append("awakened")
	if mythic:
		tags.append("mythic")

	var hdr_tint := (
		Color(1.38, 1.32, 1.42, 1.0) if mythic
		else (Color(1.22, 1.18, 1.12, 1.0) if awakened else Color(1.06, 1.06, 1.06, 1.0))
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
	var hit_pos: Vector2 = ctx["origin"] + dir * 82.0
	var rad := float(tier.get("radius", 122.0)) * float(ctx["area_mult"])
	ctx["radius"] = rad

	EventBus.request_aoe_damage.emit(
		hit_pos, rad, ctx["base_dmg"], ctx["faction"], ctx["tags"],
		ctx["kb"], ctx["frost_stacks"], ctx["bonus_crit"]
	)
	EventBus.request_spawn_fx.emit(ctx["fx_id"], ctx["origin"] + dir * 28.0, rad / 90.0, dir.angle(), ctx["hdr_tint"])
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
	var spell_id: String = str(ctx["spell_id"])
	if spell_id == "sun_bloom":
		EventBus.request_spawn_fx.emit("pfx_holy_sunburst", ctx["origin"], rad / 118.0, 0.0, ctx["hdr_tint"])
		EventBus.request_spawn_fx.emit("pfx_holy_heal_aoe", ctx["origin"], rad / 128.0, 0.0, ctx["hdr_tint"])
	elif spell_id == "winters_wake":
		EventBus.request_spawn_fx.emit("pfx_blizzard_vortex", ctx["origin"], rad / 120.0, 0.0, ctx["hdr_tint"])
		EventBus.request_spawn_fx.emit("pfx_snowflake_burst", ctx["origin"], rad / 132.0, 0.0, ctx["hdr_tint"])
	else:
		EventBus.request_spawn_fx.emit(ctx["fx_id"], ctx["origin"], rad / 115.0, 0.0, ctx["hdr_tint"])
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
	var spell_id: String = str(ctx["spell_id"])
	if spell_id == "flash_freeze":
		EventBus.request_spawn_fx.emit("pfx_frost_nova", ctx["target_pos"], rad / 115.0, 0.0, ctx["hdr_tint"])
		EventBus.request_spawn_fx.emit("pfx_ice_freeze", ctx["target_pos"], rad / 110.0, 0.0, ctx["hdr_tint"])
	else:
		EventBus.request_spawn_fx.emit(ctx["fx_id"], ctx["target_pos"], rad / 96.0, 0.0, ctx["hdr_tint"])
	SpellAwakeningEffects.apply(ctx)


func _cast_ground_zone(ctx: Dictionary, tier: Dictionary) -> void:
	var rad := float(tier.get("radius", 82.0)) * GameState.get_creep_radius_mult()
	var dur := float(tier.get("duration", 6.0)) + GameState.get_creep_duration_bonus()
	var z_dmg := float(tier.get("damage", 10.0))
	var target_pos: Vector2 = ctx["target_pos"]

	# 落地暗影冲击：补强暗影流派前期即时打击感与补刀效率
	EventBus.request_aoe_damage.emit(
		target_pos,
		rad * 1.12,
		z_dmg * 1.20 * GameState.get_damage_mult(),
		str(ctx["faction"]),
		ctx["tags"],
		float(ctx["kb"]),
		0,
		float(ctx["bonus_crit"])
	)
	EventBus.request_spawn_fx.emit("pfx_creep_hands", target_pos, clampf(rad / 85.0, 0.95, 1.45), 0.0, ctx["hdr_tint"])
	if bool(ctx["mythic"]):
		for k in range(5):
			var ang := k * (TAU / 5.0)
			EventBus.request_spawn_creep.emit(target_pos + Vector2.RIGHT.rotated(ang) * 96.0, rad, z_dmg, dur)
		EventBus.request_spawn_black_hole.emit(
			target_pos, 235.0 * float(ctx["area_mult"]), z_dmg * 1.05 * GameState.get_damage_mult(), 3.5
		)
		EventBus.request_mythic_beat.emit(target_pos, "abyssian", true)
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
	var fan := 0.64 if count >= 6 else (0.48 if count >= 4 else (0.28 if count == 3 else 0.14))
	var fx_id: String = ctx["fx_id"]
	var awakened: bool = ctx["awakened"]
	var mythic: bool = ctx["mythic"]
	var burst_id := _next_burst_id
	_next_burst_id += 1

	var proj_scale := (
		(1.42 if mythic else (1.28 if awakened else 1.12))
		if fx_id == "pfx_proj_holy"
		else (1.25 if mythic else (1.12 if awakened else 0.98))
	)
	var proj_radius := 26.0 if mythic else (24.0 if awakened else 22.0)

	for k in range(count):
		var spread := 0.0 if count == 1 else (float(k) / float(count - 1) - 0.5) * fan
		var crit := randf() < (GameState.get_crit_chance() + float(ctx["bonus_crit"]))
		var pdmg := float(ctx["base_dmg"]) * (GameState.get_crit_dmg() if crit else 1.0)
		var spec := ProjectileSpec.make_player(
			ctx["origin"],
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
		spec.burst_id = burst_id
		EventBus.request_spawn_projectile.emit(spec)

	SpellAwakeningEffects.apply(ctx)


func _cast_orbit(ctx: Dictionary, tier: Dictionary) -> void:
	var blade_count := int(tier.get("count", 2))
	var rad := float(tier.get("radius", 120.0)) * float(ctx["area_mult"])
	var dur := float(tier.get("duration", 2.8))
	var sh := float(tier.get("shield_gain", 0.0))
	if sh > 0.0:
		GameState.add_shield(sh)
	EventBus.request_spawn_orbit_blades.emit({
		"count": blade_count,
		"radius": rad,
		"damage": float(ctx["base_dmg"]),
		"duration": dur,
		"speed": 4.5 if bool(ctx["awakened"]) else 3.4,
		"faction": str(ctx["faction"]),
		"tags": ctx["tags"],
		"bonus_crit": float(ctx["bonus_crit"]),
		"awakened": bool(ctx["awakened"]),
		"mythic": bool(ctx["mythic"]),
	})
	EventBus.request_spawn_fx.emit("pfx_shrine_holy", ctx["origin"], 1.25, 0.0, Color(1.55, 1.38, 0.72))
	SpellAwakeningEffects.apply(ctx)


func _cast_chain(ctx: Dictionary, tier: Dictionary, first_target: Node2D, enemies: Array) -> void:
	var bounces := int(tier.get("bounces", 4))
	var jump_rad := float(tier.get("radius", 250.0)) * float(ctx["area_mult"])
	var arcs := 2 if bool(ctx["awakened"]) else 1
	var col := Color(1.95, 0.38, 0.58, 1.0) if bool(ctx["mythic"]) else Color(1.85, 0.45, 0.55, 1.0)

	for arc_i in range(arcs):
		var visited: Dictionary = {}
		var curr_pos: Vector2 = ctx["origin"]
		var curr_target: Node2D = first_target if arc_i == 0 else _find_next_chain_target(ctx["origin"], jump_rad * 1.4, enemies, {first_target.get_instance_id(): true})
		if curr_target == null:
			curr_target = first_target
		var left := bounces
		var last_pos: Vector2 = curr_target.global_position

		while left > 0 and is_instance_valid(curr_target) and not curr_target.is_dead:
			visited[curr_target.get_instance_id()] = true
			var tpos: Vector2 = curr_target.global_position
			last_pos = tpos
			EventBus.request_spawn_beam_fx.emit(curr_pos, tpos, 42.0 if bool(ctx["mythic"]) else 30.0, col, 0.28)
			EventBus.request_spawn_fx.emit("pfx_zap_hit", tpos, 1.05, 0.0, col)

			var crit := randf() < clampf(GameState.get_crit_chance() + float(ctx["bonus_crit"]), 0.0, 0.95)
			var dmg := float(ctx["base_dmg"]) * (GameState.get_crit_dmg() if crit else 1.0)
			curr_target.take_damage(dmg, crit, str(ctx["faction"]), ctx["tags"], (tpos - curr_pos).normalized(), 60.0, 0)
			if crit and left < 14:
				left += 1
			left -= 1
			curr_pos = tpos
			curr_target = _find_next_chain_target(curr_pos, jump_rad, enemies, visited)

		if bool(ctx["mythic"]):
			EventBus.request_spawn_fx.emit("pfx_mythic_thunder", last_pos, 1.60, 0.0, Color(1.35, 1.05, 1.15))
			EventBus.request_delayed_impact.emit({
				"delay": 0.14,
				"pos": last_pos,
				"radius": 165.0 * float(ctx["area_mult"]),
				"damage": float(ctx["base_dmg"]) * 0.72,
				"faction": str(ctx["faction"]),
				"tags": ctx["tags"],
				"knockback": 150.0,
				"frost_stacks": 0,
				"bonus_crit": 0.50,
				"shake_strength": 6.5,
				"shake_dur": 0.16,
				"mythic_beat": true,
				"impact_frame": true,
				"on_impact_fx": "pfx_cross_slash",
				"on_impact_fx_scale": 1.45,
			})


func _find_next_chain_target(from_pos: Vector2, max_rad: float, enemies: Array, visited: Dictionary) -> Node2D:
	var best: Node2D = null
	var best_d2 := max_rad * max_rad
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		if e.is_dead or visited.has(e.get_instance_id()):
			continue
		var d2 := from_pos.distance_squared_to(e.global_position)
		if d2 <= best_d2:
			best_d2 = d2
			best = e
	return best


func _cast_summon(ctx: Dictionary, spell: Dictionary, tier: Dictionary) -> void:
	var count := int(tier.get("count", 2))
	var spd := float(spell.get("proj_speed", 430.0))
	var exp_rad := float(tier.get("radius", 92.0)) * float(ctx["area_mult"])
	var base_dir: Vector2 = ctx["base_dir"]
	var mythic: bool = ctx["mythic"]
	var burst_id := _next_burst_id
	_next_burst_id += 1

	for k in range(count):
		var ang := base_dir.angle() + (float(k) / float(maxi(1, count)) - 0.5) * 1.65
		var crit := randf() < (GameState.get_crit_chance() + float(ctx["bonus_crit"]))
		var dmg := float(ctx["base_dmg"]) * (GameState.get_crit_dmg() if crit else 1.0)
		var is_giant := mythic and k == 0
		var spec := ProjectileSpec.make_player(
			ctx["origin"] + Vector2.RIGHT.rotated(ang) * 28.0,
			Vector2.RIGHT.rotated(ang),
			spd * (0.92 if is_giant else 1.0),
			dmg * (1.55 if is_giant else 1.0),
			crit,
			str(ctx["faction"]),
			ctx["tags"],
			1,
			"pfx_proj_wraith",
			1.55 if is_giant else 1.12,
			30.0 if is_giant else 22.0,
			Color(1.35, 1.05, 1.45) if is_giant else Color(1.18, 1.05, 1.32),
			0
		)
		spec.lifetime = 3.6
		spec.homing = true
		spec.explode_radius = exp_rad * (1.35 if is_giant else 1.0)
		spec.spawns_creep = true
		spec.mythic_singularity = is_giant
		spec.burst_id = burst_id
		EventBus.request_spawn_projectile.emit(spec)


func _cast_beam(ctx: Dictionary, tier: Dictionary, enemies: Array) -> void:
	var length := float(tier.get("length", 640.0)) * float(ctx["area_mult"])
	var width := float(tier.get("width", 60.0)) * float(ctx["area_mult"])
	var origin: Vector2 = ctx["origin"]
	var base_dir: Vector2 = ctx["base_dir"]
	var awakened: bool = ctx["awakened"]
	var mythic: bool = ctx["mythic"]
	var dirs: Array[Vector2] = [base_dir]
	if mythic:
		dirs = [base_dir.rotated(-0.24), base_dir, base_dir.rotated(0.24)]

	var beam_col := Color(0.55, 1.65, 2.25, 1.0)
	var refracted: Array[Node2D] = []
	var beam_hit_counts: Dictionary = {}

	for d in dirs:
		var end_pos := origin + d * length
		EventBus.request_spawn_beam_fx.emit(origin, end_pos, width, beam_col, 0.34)
		for e_raw in enemies.duplicate():
			if not is_instance_valid(e_raw):
				continue
			var e: EnemyActor = e_raw
			if e.is_dead:
				continue
			var proj := (e.global_position - origin).dot(d)
			if proj < -20.0 or proj > length + e.radius:
				continue
			var closest := origin + d * clampf(proj, 0.0, length)
			if closest.distance_to(e.global_position) <= width * 0.5 + e.radius:
				var eid := e.get_instance_id()
				var prev_hits := int(beam_hit_counts.get(eid, 0))
				beam_hit_counts[eid] = prev_hits + 1
				var beam_mult := 1.0 if prev_hits == 0 else 0.35
				var was_frz := e.frozen_timer > 0.0
				var crit := randf() < clampf(GameState.get_crit_chance() + float(ctx["bonus_crit"]), 0.0, 0.95)
				var dmg := float(ctx["base_dmg"]) * beam_mult * (GameState.get_crit_dmg() if crit else 1.0)
				e.take_damage(dmg, crit, str(ctx["faction"]), ctx["tags"], d, 95.0, int(ctx["frost_stacks"]))
				if awakened and was_frz and not refracted.has(e) and refracted.size() < 3:
					refracted.append(e)
		if mythic:
			EventBus.request_aoe_damage.emit(origin + d * (length * 0.55), 140.0 * float(ctx["area_mult"]), float(ctx["base_dmg"]) * 0.42, "vanar", ctx["tags"], 120.0, 2, 0.15)
			EventBus.request_spawn_fx.emit("pfx_ice_shatter", origin + d * (length * 0.55), 1.45, d.angle(), Color(1.15, 1.28, 1.42))
			EventBus.request_mythic_beat.emit(origin + d * (length * 0.55), "vanar", false)

	# 4★ 觉醒折射：从被命中的冻结目标向邻近敌人折射极光分支
	for src_e in refracted:
		if not is_instance_valid(src_e):
			continue
		var nxt := _find_next_chain_target(src_e.global_position, 280.0, enemies, {src_e.get_instance_id(): true})
		if nxt != null and is_instance_valid(nxt) and not nxt.is_dead:
			EventBus.request_spawn_beam_fx.emit(src_e.global_position, nxt.global_position, 30.0, Color(0.75, 1.85, 2.4, 1.0), 0.28)
			nxt.take_damage(float(ctx["base_dmg"]) * 0.62, false, "vanar", ctx["tags"], (nxt.global_position - src_e.global_position).normalized(), 70.0, 2)
