extends Node

## 全局战斗与流程事件总线
## 明确区分为三组：战斗事实事件（只广播发生了什么）、局内流程事件、竞技场执行请求。

# ================= 1. 战斗事实事件（驱动羁绊、神器联动与掉落） =================
signal player_dashed(from_pos: Vector2, to_pos: Vector2)
signal dash_charge_ready(charges: int, max_charges: int)
signal perfect_dodge_triggered(pos: Vector2)
signal ultimate_activated(hero_id: String, pos: Vector2)
signal ultimate_energy_changed(energy: float, max_energy: float)
signal player_damaged(raw_damage: float, shield_absorbed: float, hp_lost: float)
signal shield_absorbed_hit(amount: float, pos: Vector2)
signal shield_broken(pos: Vector2)
signal player_healed(amount: float, overflow: float)
signal player_died()

signal spell_cast(spell_data: Dictionary, tier_data: Dictionary, origin: Vector2, target_pos: Vector2)
signal damage_dealt(target: Node, amount: float, is_crit: bool, faction: String, tags: Array)
signal enemy_frozen(enemy: Node, pos: Vector2)
signal enemy_unfrozen(enemy: Node, pos: Vector2)
signal enemy_killed(enemy: Node, pos: Vector2, ctx: KillContext)
signal orb_collected(gold_amount: int)
signal destructible_broken(pos: Vector2, biome: String)

# ================= 2. 波次与状态变更事件（驱动 UI 刷新与页面流转） =================
signal wave_started(wave_num: int, wave_data: Dictionary)
signal boss_spawned(boss: Node, boss_data: Dictionary)
signal boss_phase_changed(boss: Node, phase: int, boss_id: String)
signal wave_completed(wave_num: int)
signal run_victory()
signal stats_changed()
signal graphics_quality_changed(quality_tier: int)

# ================= 3. 竞技场执行请求（解耦施法/羁绊/敌人对场内系统的调用） =================
signal request_spawn_creep(pos: Vector2, radius: float, damage: float, duration: float)
signal request_spawn_black_hole(pos: Vector2, radius: float, damage: float, duration: float)
signal request_spawn_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color)
signal request_spawn_micro_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color)
signal request_aoe_damage(
	pos: Vector2,
	radius: float,
	damage: float,
	faction: String,
	tags: Array,
	knockback: float,
	frost_stacks: int,
	bonus_crit: float
)
signal request_spawn_projectile(spec: ProjectileSpec)
signal request_reduce_random_spell_cd(seconds: float)
signal request_screen_shake(strength: float, duration: float)
signal request_hit_stop(duration: float)
signal request_spawn_sparks(pos: Vector2, color: Color, count: int, speed: float)
signal request_floating_text(pos: Vector2, text: String, color: Color, scale_val: float)
signal request_spawn_minion(eid: String, pos: Vector2, hp_scale: float)
signal request_spawn_beam_fx(from_pos: Vector2, to_pos: Vector2, width_px: float, color: Color, dur: float)
signal request_spawn_orbit_blades(cfg: Dictionary)
signal request_shield_allies(pos: Vector2, radius: float, shield_amount: float)
signal request_delayed_impact(cfg: Dictionary)
signal request_mythic_beat(pos: Vector2, faction: String, with_impact_frame: bool)
signal request_spawn_ground_scar(pos: Vector2, kind: String, radius_px: float, tint: Color)
