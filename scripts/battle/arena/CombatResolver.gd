class_name CombatResolver
extends RefCounted

## 战斗物理与伤害结算子系统
## 负责敌群防重叠推挤、弹道命中判定、AoE 伤害结算、暗影地砖占位检测及神话黑洞牵引结算。

var ground_fields: Array = []
var black_holes: Array[Dictionary] = []
var projectiles: Array = []
var orbit_rings: Array[Dictionary] = []
var pending_impacts: Array[Dictionary] = []

var _field_layer: Node2D
var _proj_layer: Node2D
var _orb_system: OrbLootSystem


func setup(field_layer: Node2D, proj_layer: Node2D, orb_system: OrbLootSystem) -> void:
	_field_layer = field_layer
	_proj_layer = proj_layer
	_orb_system = orb_system


func clear() -> void:
	ground_fields.clear()
	black_holes.clear()
	projectiles.clear()
	orbit_rings.clear()
	pending_impacts.clear()
	GameState.active_creep_count = 0


func schedule_delayed_impact(cfg: Dictionary) -> void:
	var item := cfg.duplicate(true)
	item["timer"] = maxf(0.0, float(cfg.get("delay", 0.0)))
	pending_impacts.append(item)


func update_pending_impacts(
	delta: float,
	enemies: Array,
	destructibles: Array,
	player: PlayerActor,
	is_active_fn: Callable
) -> void:
	for i in range(pending_impacts.size() - 1, -1, -1):
		var item := pending_impacts[i]
		item["timer"] = float(item["timer"]) - delta
		if float(item["timer"]) > 0.0:
			continue
		pending_impacts.remove_at(i)
		if not is_active_fn.call():
			return

		var pos: Vector2 = item.get("pos", Vector2.ZERO)
		var rad: float = float(item.get("radius", 160.0))
		var dmg: float = float(item.get("damage", 0.0))
		var faction: String = str(item.get("faction", "lyonar"))
		var tags: Array = item.get("tags", ["spell", "mythic"])
		var kb: float = float(item.get("knockback", 160.0))
		var frost: int = int(item.get("frost_stacks", 0))
		var bonus_crit: float = float(item.get("bonus_crit", 0.0))

		if dmg > 0.0 and rad > 0.0:
			apply_aoe_damage(
				pos, rad, dmg, faction, tags, kb, frost, bonus_crit,
				enemies, destructibles, player, is_active_fn
			)
			if not is_active_fn.call():
				return

		var shake_s: float = float(item.get("shake_strength", 0.0))
		if shake_s > 0.0:
			EventBus.request_screen_shake.emit(shake_s, float(item.get("shake_dur", 0.16)))

		var hs: float = float(item.get("hit_stop", 0.0))
		if hs > 0.0:
			EventBus.request_hit_stop.emit(hs)

		if bool(item.get("mythic_beat", false)):
			EventBus.request_mythic_beat.emit(pos, faction, bool(item.get("impact_frame", true)))

		var extra_fx: String = str(item.get("on_impact_fx", ""))
		if not extra_fx.is_empty():
			EventBus.request_spawn_fx.emit(
				extra_fx,
				pos,
				float(item.get("on_impact_fx_scale", 1.35)),
				float(item.get("on_impact_fx_rot", 0.0)),
				item.get("on_impact_fx_tint", Color(1.15, 1.15, 1.15, 1.0))
			)

		if bool(item.get("spawn_creep", false)):
			spawn_creep(
				pos,
				float(item.get("creep_radius", 88.0)),
				float(item.get("creep_dmg", 28.0)),
				float(item.get("creep_dur", 7.0))
			)

		if bool(item.get("spawn_black_hole", false)):
			spawn_black_hole(
				pos,
				float(item.get("bh_radius", 230.0)),
				float(item.get("bh_dmg", 42.0)),
				float(item.get("bh_dur", 3.0))
			)

		var sfx_name: String = str(item.get("sfx", ""))
		if not sfx_name.is_empty():
			AudioMgr.play_sfx(sfx_name, -2.5)


func prune_invalid() -> void:
	ground_fields = ground_fields.filter(func(f): return is_instance_valid(f))
	projectiles = projectiles.filter(func(p): return is_instance_valid(p))
	GameState.active_creep_count = ground_fields.size()


func spawn_creep(pos: Vector2, rad: float, dmg: float, dur: float) -> void:
	if ground_fields.size() >= GameConstants.MAX_GROUND_FIELDS:
		var oldest: Node = ground_fields.pop_front()
		if is_instance_valid(oldest):
			oldest.queue_free()
	var gf := GroundField.new()
	_field_layer.add_child(gf)
	gf.setup(pos, rad, dmg, dur)
	ground_fields.append(gf)


func spawn_black_hole(pos: Vector2, rad: float, dmg: float, dur: float) -> void:
	if black_holes.size() >= GameConstants.MAX_BLACK_HOLES:
		var oldest: Dictionary = black_holes.pop_front()
		var old_spr: Variant = oldest.get("sprite", null)
		if is_instance_valid(old_spr):
			old_spr.queue_free()
	var spr := SpriteLoader.make_fx_sprite(
		"pfx_mythic_black_hole",
		clampf(rad / 120.0, 1.35, 2.3),
		Color(1.25, 1.0, 1.45, 0.94),
		true
	)
	if spr:
		spr.position = pos
		_field_layer.add_child(spr)
		spr.play("play")
	black_holes.append({
		"pos": pos,
		"radius": rad,
		"damage": dmg,
		"life": dur,
		"max_life": dur,
		"tick": 0.12,
		"sprite": spr,
	})


func spawn_projectile(spec: ProjectileSpec) -> void:
	var proj := CombatProjectile.new()
	_proj_layer.add_child(proj)
	proj.setup(spec)
	projectiles.append(proj)


func spawn_orbit_blades(cfg: Dictionary) -> void:
	# 保留最多 2 组活跃环刃，防止叠满屏
	if orbit_rings.size() >= 2:
		orbit_rings.pop_front()
	orbit_rings.append({
		"count": int(cfg.get("count", 2)),
		"radius": float(cfg.get("radius", 120.0)),
		"damage": float(cfg.get("damage", 20.0)),
		"life": float(cfg.get("duration", 2.8)),
		"max_life": float(cfg.get("duration", 2.8)),
		"angle": randf() * TAU,
		"speed": float(cfg.get("speed", 3.5)),
		"faction": str(cfg.get("faction", "lyonar")),
		"tags": cfg.get("tags", ["spell", "orbit", "src:aegis_orbit"]),
		"bonus_crit": float(cfg.get("bonus_crit", 0.0)),
		"mythic": bool(cfg.get("mythic", false)),
		"mythic_spear_cd": 0.45,
		"hit_cds": {},
		"blade_positions": [],
	})


func update_orbit_blades(
	delta: float,
	player: PlayerActor,
	enemies: Array,
	is_active_fn: Callable
) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return
	var p_pos := player.global_position
	for i in range(orbit_rings.size() - 1, -1, -1):
		var ring := orbit_rings[i]
		ring["life"] = float(ring["life"]) - delta
		if float(ring["life"]) <= 0.0:
			orbit_rings.remove_at(i)
			continue
		ring["angle"] = float(ring["angle"]) + float(ring["speed"]) * delta
		var hit_cds: Dictionary = ring["hit_cds"]
		for k in hit_cds.keys():
			hit_cds[k] = float(hit_cds[k]) - delta
			if float(hit_cds[k]) <= 0.0:
				hit_cds.erase(k)

		var cnt := int(ring["count"])
		var rad := float(ring["radius"])
		var base_ang := float(ring["angle"])
		var positions: Array[Vector2] = []
		for b in range(cnt):
			var ang := base_ang + float(b) * (TAU / float(maxi(1, cnt)))
			var bpos := p_pos + Vector2.RIGHT.rotated(ang) * rad
			positions.append(bpos)

			# 环刃格挡敌方弹幕
			for p_raw in projectiles:
				if not is_instance_valid(p_raw):
					continue
				var pr: CombatProjectile = p_raw
				if pr.is_enemy and not pr.is_queued_for_deletion():
					if pr.position.distance_to(bpos) <= pr.radius + 32.0:
						EventBus.request_spawn_micro_fx.emit("pfx_shield_block", bpos, 0.72, 0.0, Color(1.55, 1.38, 0.65, 0.9))
						pr.queue_free()

			# 环刃切割近身敌人
			for e_raw in enemies:
				if not is_instance_valid(e_raw):
					continue
				var e: EnemyActor = e_raw
				if e.is_dead:
					continue
				var eid := e.get_instance_id()
				if hit_cds.has(eid):
					continue
				if e.global_position.distance_to(bpos) <= e.radius + 32.0:
					hit_cds[eid] = 0.42
					var crit := randf() < clampf(GameState.get_crit_chance() + float(ring["bonus_crit"]), 0.0, 0.95)
					var dmg := float(ring["damage"]) * (GameState.get_crit_dmg() if crit else 1.0)
					e.take_damage(dmg, crit, str(ring["faction"]), ring["tags"], (e.global_position - p_pos).normalized(), 110.0, 0)
					if not is_active_fn.call():
						return
		ring["blade_positions"] = positions

		# 5★ 神话环刃周期向外弹射穿透圣光长枪
		if bool(ring["mythic"]):
			ring["mythic_spear_cd"] = float(ring["mythic_spear_cd"]) - delta
			if float(ring["mythic_spear_cd"]) <= 0.0:
				ring["mythic_spear_cd"] = 0.62
				for b_idx in range(mini(3, positions.size())):
					var bp: Vector2 = positions[b_idx]
					var out_dir := (bp - p_pos).normalized()
					var spec := ProjectileSpec.make_player(
						bp, out_dir, 740.0, float(ring["damage"]) * 0.92,
						randf() < GameState.get_crit_chance(), "lyonar", ring["tags"],
						4 + GameState.get_bonus_pierce(), "pfx_proj_holy", 1.15, 22.0, Color(1.25, 1.18, 0.95)
					)
					EventBus.request_spawn_projectile.emit(spec)


func shield_nearby_allies(pos: Vector2, rad: float, amount: float, enemies: Array) -> void:
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		if e.is_dead or e.is_boss:
			continue
		if e.global_position.distance_to(pos) <= rad:
			e.add_enemy_shield(amount)


func break_destructible(d: ArenaDestructible, player: PlayerActor) -> void:
	if not is_instance_valid(d) or d.is_broken:
		return
	var drop_pos := d.global_position
	var res := d.shatter(player)
	if res.is_empty():
		return
	_orb_system.spawn_orb_burst(
		drop_pos,
		int(res.get("orb_count", 2)),
		int(res.get("orb_value", 6)),
		90.0,
		195.0
	)


func update_black_holes(
	delta: float,
	enemies: Array,
	destructibles: Array,
	player: PlayerActor,
	is_active_fn: Callable
) -> void:
	for i in range(black_holes.size() - 1, -1, -1):
		var bh := black_holes[i]
		bh["life"] = float(bh["life"]) - delta
		var spr: Variant = bh.get("sprite", null)
		if float(bh["life"]) <= 0.0:
			if is_instance_valid(spr):
				spr.queue_free()
			black_holes.remove_at(i)
			continue
		if float(bh["life"]) < 0.55 and is_instance_valid(spr):
			spr.modulate.a = clampf(float(bh["life"]) / 0.55, 0.0, 1.0)

		var bh_pos: Vector2 = bh["pos"]
		var bh_rad := float(bh["radius"])
		for e_raw in enemies:
			if not is_instance_valid(e_raw):
				continue
			var e: EnemyActor = e_raw
			if e.is_dead or e.is_boss:
				continue
			var to_c := bh_pos - e.global_position
			var dist := to_c.length()
			if dist > 18.0 and dist <= bh_rad * 1.25:
				var pull_mult := 0.55 if e.is_elite else 1.0
				e.position += (to_c / dist) * 215.0 * pull_mult * delta

		bh["tick"] = float(bh["tick"]) - delta
		if float(bh["tick"]) <= 0.0:
			bh["tick"] = 0.55
			apply_aoe_damage(
				bh_pos, bh_rad * 0.9, float(bh["damage"]),
				"abyssian", ["mythic", "black_hole", "dot"], 0.0, 0, 0.12,
				enemies, destructibles, player, is_active_fn
			)
			if not is_active_fn.call():
				return


func update_creep_occupancy(player: PlayerActor, enemies: Array) -> void:
	player.standing_on_creep = false
	for f in ground_fields:
		if is_instance_valid(f) and player.global_position.distance_squared_to(f.global_position) <= f.radius * f.radius:
			player.standing_on_creep = true
			break

	for e in enemies:
		if not is_instance_valid(e) or e.is_dead:
			continue
		e.on_creep = false
		for f in ground_fields:
			if is_instance_valid(f) and e.global_position.distance_squared_to(f.global_position) <= f.radius * f.radius:
				e.on_creep = true
				break


func separate_enemies(delta: float, enemies: Array) -> void:
	var count := enemies.size()
	for i in range(count):
		var a_raw: Variant = enemies[i]
		if not is_instance_valid(a_raw):
			continue
		var a: EnemyActor = a_raw
		if a.is_dead:
			continue
		for j in range(i + 1, count):
			var b_raw: Variant = enemies[j]
			if not is_instance_valid(b_raw):
				continue
			var b: EnemyActor = b_raw
			if b.is_dead:
				continue
			var diff := a.position - b.position
			var min_dist := (a.radius + b.radius) * 0.80
			var d2 := diff.length_squared()
			if d2 > 0.001 and d2 < min_dist * min_dist:
				var d := sqrt(d2)
				var push := (diff / d) * (min_dist - d) * 3.0 * delta
				if not a.is_boss:
					a.position += push
				if not b.is_boss:
					b.position -= push


func resolve_projectiles(
	player: PlayerActor,
	enemies: Array,
	destructibles: Array,
	is_active_fn: Callable
) -> void:
	var active_bounds := GameConstants.ARENA_RECT.grow(80.0)
	for p_raw in projectiles:
		if not is_instance_valid(p_raw):
			continue
		var p: CombatProjectile = p_raw
		if p.is_queued_for_deletion():
			continue
		if not active_bounds.has_point(p.position):
			p.queue_free()
			continue

		if p.is_enemy:
			if is_instance_valid(player) and not player.is_dead:
				var d_p := p.position.distance_to(player.position)
				if player.dash_iframe_timer > 0.0 and d_p <= p.radius + 38.0:
					player.try_trigger_perfect_dodge(p.position)
				elif d_p <= p.radius + 22.0:
					player.take_damage(p.damage)
					p.queue_free()
		else:
			# 追踪型召唤魔灵自动转向最近敌人
			if p.homing:
				var best_e: EnemyActor = null
				var best_d2 := 520.0 * 520.0
				for e_raw in enemies:
					if is_instance_valid(e_raw) and not e_raw.is_dead:
						var d2 := p.position.distance_squared_to(e_raw.global_position)
						if d2 < best_d2:
							best_d2 = d2
							best_e = e_raw
				if best_e != null:
					var desired := (best_e.global_position - p.position).normalized() * p.move_speed
					p.velocity = p.velocity.lerp(desired, 0.14).normalized() * p.move_speed

			# 玩家弹道可顺带击碎可破坏遗物，且不消耗穿透次数
			for d_raw in destructibles:
				if not is_instance_valid(d_raw):
					continue
				var d: ArenaDestructible = d_raw
				if not d.is_broken and p.position.distance_to(d.global_position) <= p.radius + d.radius:
					break_destructible(d, player)

			for e_raw in enemies:
				if not is_instance_valid(e_raw):
					continue
				var e: EnemyActor = e_raw
				if e.is_dead or p.has_hit(e.get_instance_id()):
					continue
				if p.position.distance_to(e.position) <= p.radius + e.radius:
					var volley_mult := e.consume_volley_hit_mult(p.burst_id)
					if p.explode_radius > 0.0:
						apply_aoe_damage(
							p.position, p.explode_radius, p.damage * volley_mult, p.faction, p.tags, 95.0, p.frost_stacks, 0.0,
							enemies, destructibles, player, is_active_fn
						)
						var exp_fx := "pfx_shadow_nova" if p.mythic_singularity else "pfx_shadow_implosion"
						EventBus.request_spawn_fx.emit(exp_fx, p.position, p.explode_radius / 84.0, 0.0, Color(1.25, 1.05, 1.35))
						if p.spawns_creep:
							spawn_creep(p.position, 76.0 * GameState.get_creep_radius_mult(), 14.0 + GameState.wave * 3.0, 5.5 + GameState.get_creep_duration_bonus())
						if p.mythic_singularity:
							spawn_black_hole(p.position, 215.0 * GameState.get_area_mult(), p.damage * 0.30, 2.6)
							EventBus.request_mythic_beat.emit(p.position, "abyssian", true)
						p.queue_free()
						break
					var was_cursed := e.cursed
					e.take_damage(p.damage * volley_mult, p.is_crit, p.faction, p.tags, p.velocity, 80.0, p.frost_stacks)
					if not was_cursed and is_instance_valid(e) and e.cursed and not e.is_dead:
						EventBus.request_spawn_fx.emit("pfx_shadow_curse", e.global_position, 0.95, 0.0, Color(1.2, 1.0, 1.35))
					if not is_active_fn.call():
						return
					if p.mark_hit(e.get_instance_id()):
						break


func apply_aoe_damage(
	pos: Vector2,
	rad: float,
	damage: float,
	faction: String,
	tags: Array,
	knockback: float,
	frost_stacks: int,
	bonus_crit: float,
	enemies: Array,
	destructibles: Array,
	player: PlayerActor,
	is_active_fn: Callable
) -> void:
	for d_raw in destructibles:
		if not is_instance_valid(d_raw):
			continue
		var d: ArenaDestructible = d_raw
		if not d.is_broken and d.global_position.distance_to(pos) <= rad + d.radius:
			break_destructible(d, player)

	var no_crit := tags.has("no_crit")
	var crit_chance := 0.0 if no_crit else clampf(GameState.get_crit_chance() + bonus_crit, 0.0, 0.95)
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		if e.is_dead:
			continue
		if e.global_position.distance_to(pos) <= rad + e.radius * 0.65:
			var is_crit := (not no_crit) and (randf() < crit_chance)
			var final_dmg := damage * (GameState.get_crit_dmg() if is_crit else 1.0)
			e.take_damage(final_dmg, is_crit, faction, tags, e.global_position - pos, knockback, frost_stacks)
			if not is_active_fn.call():
				return
