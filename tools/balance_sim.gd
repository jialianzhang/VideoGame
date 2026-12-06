extends Node

## 无头战斗平衡遥测压测工具（直接驱动真实 BattleArena 确定性战斗循环）
## 运行命令：
## godot --headless --path . res://tools/BalanceSim.tscn
##
## 验收标尺（来自平衡重构方案）：
## - 满槽 6 法术施法节奏：2.0 - 3.8 次/秒（同 0.10s 窗口最多 1 次施法）
## - 普通小怪击杀耗时 (TTK)：1.5 - 2.5 秒（约 2-3 次命中）
## - 重装怪 / 精英怪 TTK：5.0 - 8.0 秒
## - Wave 5 中期 Boss 击杀耗时：25 - 35 秒
## - Wave 10 终极 Boss 击杀耗时：45 - 65 秒

const SIM_DT := 1.0 / 30.0
const TANK_IDS := ["rhyno", "abomination"]
const SIM_SEEDS := [20261206, 20261207, 20261208]

var _arena: BattleArena
var _sim_time: float = 0.0
var _casts: int = 0
var _cast_times: Array[float] = []
var _first_hit_t: Dictionary = {}
var _hit_counts: Dictionary = {}
var _mob_ttks: Array[float] = []
var _mob_hits: Array[int] = []
var _tank_ttks: Array[float] = []
var _elite_ttks: Array[float] = []
var _boss_spawn_t: float = -1.0
var _boss_kill_t: float = -1.0
var _boss_frozen_time: float = 0.0
var _boss_max_hp: float = 0.0
var _boss_id_seen: String = ""
var _player_hits: int = 0
var _player_raw_dmg: float = 0.0
var _kills: int = 0
var _total_dmg: float = 0.0


func _ready() -> void:
	AudioMgr.muted = true

	var had_records := FileAccess.file_exists(GameState.RECORDS_PATH)
	var saved_records := FileAccess.get_file_as_string(GameState.RECORDS_PATH) if had_records else ""
	var had_settings := FileAccess.file_exists(SettingsStore.SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SettingsStore.SETTINGS_PATH) if had_settings else ""

	_arena = BattleArena.new()
	_arena.process_mode = Node.PROCESS_MODE_DISABLED
	add_child(_arena)
	await get_tree().process_frame

	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.player_damaged.connect(_on_player_damaged)

	print("========================================================================================")
	print("RIFT SURVIVOR - HEADLESS BALANCE TELEMETRY SIMULATOR")
	print("========================================================================================")

	var scenarios := _build_scenarios()
	var results: Array[Dictionary] = []
	for sc in scenarios:
		var runs: Array[Dictionary] = []
		for s_val in SIM_SEEDS:
			runs.append(await _run_scenario(sc, int(s_val)))
		var res := _merge_runs(runs)
		results.append(res)
		_print_result_line(res)

	print("----------------------------------------------------------------------------------------")
	_print_summary_verdict(results)
	print("========================================================================================")

	_arena.clear_arena()
	_arena.queue_free()
	await get_tree().process_frame

	_restore_or_remove(GameState.RECORDS_PATH, had_records, saved_records)
	_restore_or_remove(SettingsStore.SETTINGS_PATH, had_settings, saved_settings)
	get_tree().quit(0)


func _restore_or_remove(path: String, had_file: bool, saved: String) -> void:
	if had_file:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(saved)
			f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _build_scenarios() -> Array[Dictionary]:
	return [
		# 1. Wave 1 四英雄开荒对比（单 1★ 初始法术，无神器）
		{
			"name": "W1_Lyonar_Start",
			"group": "wave1",
			"hero": "lyonar_general",
			"wave": 1,
			"duration": 30.0,
			"slots": [["holy_slash", 1]],
			"artifacts": [],
			"use_ult": false,
		},
		{
			"name": "W1_Songhai_Start",
			"group": "wave1",
			"hero": "songhai_general",
			"wave": 1,
			"duration": 30.0,
			"slots": [["cross_slash", 1]],
			"artifacts": [],
			"use_ult": false,
		},
		{
			"name": "W1_Abyssian_Start",
			"group": "wave1",
			"hero": "abyssian_general",
			"wave": 1,
			"duration": 30.0,
			"slots": [["shadow_creep", 1]],
			"artifacts": [],
			"use_ult": false,
		},
		{
			"name": "W1_Vanar_Start",
			"group": "wave1",
			"hero": "vanar_general",
			"wave": 1,
			"duration": 30.0,
			"slots": [["flash_freeze", 1]],
			"artifacts": [],
			"use_ult": false,
		},
		# 2. Wave 3 前中期过渡（3 槽 1★-2★ + 2 神器）
		{
			"name": "W3_Lyonar_MidEarly",
			"group": "wave3",
			"hero": "lyonar_general",
			"wave": 3,
			"duration": 35.0,
			"slots": [["holy_slash", 2], ["dawn_beam", 2], ["sun_bloom", 1]],
			"artifacts": ["snow_piercer", "arclyte_regalia"],
			"use_ult": false,
		},
		{
			"name": "W3_Songhai_MidEarly",
			"group": "wave3",
			"hero": "songhai_general",
			"wave": 3,
			"duration": 35.0,
			"slots": [["phoenix_dart", 2], ["cross_slash", 2], ["shadow_chain", 1]],
			"artifacts": ["cyclone_mask", "snow_piercer"],
			"use_ult": false,
		},
		# 3. Wave 5 中期 Boss 战（5 槽 2★-3★ + 3 神器，允许自然开大）
		{
			"name": "W5_Boss_Zendo_Lyonar",
			"group": "wave5_boss",
			"hero": "lyonar_general",
			"wave": 5,
			"mid_boss": "boss_shinkagezendo",
			"duration": 65.0,
			"slots": [["holy_slash", 3], ["dawn_beam", 2], ["sun_bloom", 2], ["aegis_orbit", 2], ["phoenix_dart", 2]],
			"artifacts": ["snow_piercer", "arclyte_regalia", "swift_seal"],
			"use_ult": true,
		},
		{
			"name": "W5_Boss_Solaris_Vanar",
			"group": "wave5_boss",
			"hero": "vanar_general",
			"wave": 5,
			"mid_boss": "boss_solaris",
			"duration": 65.0,
			"slots": [["flash_freeze", 3], ["warbird_lance", 2], ["winters_wake", 2], ["aurora_beam", 2], ["shadow_chain", 2]],
			"artifacts": ["snow_piercer", "ghost_azalea", "swift_seal"],
			"use_ult": true,
		},
		# 4. Wave 8 后期 6 槽清场与精英测试（含忍术 6★ 减 CD 与暗影铺场）
		{
			"name": "W8_Songhai_Crit6",
			"group": "wave8",
			"hero": "songhai_general",
			"wave": 8,
			"duration": 35.0,
			"slots": [["phoenix_dart", 4], ["cross_slash", 4], ["blade_storm", 3], ["shadow_chain", 3], ["holy_slash", 3], ["flash_freeze", 3]],
			"artifacts": ["cyclone_mask", "gorehorn_mark", "snow_piercer", "swift_seal", "overload_grimoire", "sun_crit_prism"],
			"use_ult": true,
			"spawn_extra_elite": true,
		},
		{
			"name": "W8_Abyssian_Creep6",
			"group": "wave8",
			"hero": "abyssian_general",
			"wave": 8,
			"duration": 35.0,
			"slots": [["shadow_creep", 4], ["shadow_nova", 4], ["curse_of_agony", 3], ["wraith_swarm", 3], ["flash_freeze", 3], ["dawn_beam", 3]],
			"artifacts": ["soul_furnace", "ghost_azalea", "snow_piercer", "swift_seal", "crimson_crit_mask", "cyclone_mask"],
			"use_ult": true,
			"spawn_extra_elite": true,
		},
		# 5. Wave 10 终极 Boss 战（标准 D0 4★ 与 成型 4★/5★ 双档位 + 四阵营全覆盖）
		{
			"name": "W10_Boss_Jugg_Lyonar_Std4",
			"group": "wave10_boss",
			"hero": "lyonar_general",
			"wave": 10,
			"final_boss": "boss_borealjuggernaut",
			"duration": 95.0,
			"slots": [["holy_slash", 4], ["dawn_beam", 4], ["sun_bloom", 3], ["aegis_orbit", 3], ["warbird_lance", 3], ["shadow_chain", 3]],
			"artifacts": ["snow_piercer", "gorehorn_mark", "cyclone_mask", "swift_seal", "arclyte_regalia", "ghost_azalea", "frost_aegis_plate"],
			"use_ult": true,
		},
		{
			"name": "W10_Boss_Void_Lyonar_Std4",
			"group": "wave10_boss",
			"hero": "lyonar_general",
			"wave": 10,
			"final_boss": "boss_voidmother",
			"duration": 95.0,
			"slots": [["holy_slash", 4], ["dawn_beam", 4], ["sun_bloom", 3], ["aegis_orbit", 3], ["warbird_lance", 3], ["shadow_chain", 3]],
			"artifacts": ["snow_piercer", "gorehorn_mark", "cyclone_mask", "swift_seal", "arclyte_regalia", "ghost_azalea", "frost_aegis_plate"],
			"use_ult": true,
		},
		{
			"name": "W10_Boss_Void_Vanar_5Star",
			"group": "wave10_boss",
			"hero": "vanar_general",
			"wave": 10,
			"final_boss": "boss_voidmother",
			"duration": 95.0,
			"slots": [["flash_freeze", 5], ["warbird_lance", 5], ["winters_wake", 4], ["aurora_beam", 4], ["shadow_chain", 4], ["dawn_beam", 4]],
			"artifacts": ["snow_piercer", "gorehorn_mark", "cyclone_mask", "swift_seal", "ghost_azalea", "frost_blade_dance", "frost_corpse_box", "overload_grimoire"],
			"use_ult": true,
		},
		{
			"name": "W10_Boss_Jugg_Songhai_5Star",
			"group": "wave10_boss",
			"hero": "songhai_general",
			"wave": 10,
			"final_boss": "boss_borealjuggernaut",
			"duration": 95.0,
			"slots": [["phoenix_dart", 5], ["cross_slash", 5], ["blade_storm", 4], ["shadow_chain", 4], ["dawn_beam", 4], ["warbird_lance", 4]],
			"artifacts": ["cyclone_mask", "gorehorn_mark", "snow_piercer", "swift_seal", "overload_grimoire", "sun_crit_prism", "star_crown", "apex_emblem"],
			"use_ult": true,
		},
		{
			"name": "W10_Boss_Void_Abyssian_5Star",
			"group": "wave10_boss",
			"hero": "abyssian_general",
			"wave": 10,
			"final_boss": "boss_voidmother",
			"duration": 95.0,
			"slots": [["shadow_creep", 5], ["shadow_nova", 5], ["curse_of_agony", 4], ["wraith_swarm", 4], ["flash_freeze", 4], ["sun_bloom", 4]],
			"artifacts": ["soul_furnace", "ghost_azalea", "crimson_crit_mask", "cyclone_mask", "gorehorn_mark", "snow_piercer", "swift_seal", "overload_grimoire"],
			"use_ult": true,
		},
	]


func _reset_metrics() -> void:
	_sim_time = 0.0
	_casts = 0
	_cast_times.clear()
	_first_hit_t.clear()
	_hit_counts.clear()
	_mob_ttks.clear()
	_mob_hits.clear()
	_tank_ttks.clear()
	_elite_ttks.clear()
	_boss_spawn_t = -1.0
	_boss_kill_t = -1.0
	_boss_frozen_time = 0.0
	_boss_max_hp = 0.0
	_boss_id_seen = ""
	_player_hits = 0
	_player_raw_dmg = 0.0
	_kills = 0
	_total_dmg = 0.0


func _run_scenario(sc: Dictionary, rng_seed: int = 20261206) -> Dictionary:
	seed(rng_seed)
	_reset_metrics()

	GameState.danger_level = 0
	GameState.start_new_run(str(sc["hero"]))
	if sc.has("mid_boss"):
		GameState.run_mid_boss = str(sc["mid_boss"])
	if sc.has("final_boss"):
		GameState.run_final_boss = str(sc["final_boss"])

	var spell_slots: Array[SpellSlot] = []
	for pair in sc["slots"]:
		spell_slots.append(SpellSlot.new(str(pair[0]), int(pair[1]), 0))
	var arts: Array[String] = []
	for a in sc["artifacts"]:
		arts.append(str(a))
	GameState.set_debug_loadout(spell_slots, arts, 0, 0, 0, 0)

	var wave_num := int(sc["wave"])
	_arena.start_wave(wave_num)
	if _arena.stage_3d != null:
		_arena.stage_3d.set_stage_active(false)
	GameState.ultimate_energy = 25.0

	if bool(sc.get("spawn_extra_elite", false)):
		var wave_cfg := DataDB.get_wave(wave_num)
		var hps := float(wave_cfg.get("hp_scale", 1.0))
		_arena.debug_spawn_enemy("rhyno", _arena.player.position + Vector2(260, -80), hps, true)
		_arena.debug_spawn_enemy("azurite_lion", _arena.player.position + Vector2(-240, 110), hps, true)

	var max_dur := float(sc["duration"])
	var use_ult := bool(sc.get("use_ult", false))
	var is_boss_wave := (wave_num == 5 or wave_num == 10)
	var orbit_angle := 0.0
	var sim_dash_cd := 0.0
	var step_idx := 0

	while _sim_time < max_dur and _arena.wave_active:
		_step_sim(SIM_DT, orbit_angle, use_ult, sim_dash_cd)
		orbit_angle += SIM_DT * 0.95
		sim_dash_cd = maxf(0.0, sim_dash_cd - SIM_DT)
		if use_ult and GameState.buffs.is_active(TempBuffState.ULT_SHADOW_DANCE) and sim_dash_cd <= 0.0:
			if is_instance_valid(_arena.player) and not _arena.player.is_dashing:
				_arena.player._start_dash(Vector2.RIGHT.rotated(orbit_angle + PI * 0.5), true)
				sim_dash_cd = 0.45

		_sim_time += SIM_DT
		step_idx += 1
		if step_idx % 12 == 0:
			await get_tree().process_frame

		if is_boss_wave and _boss_kill_t > 0.0:
			break

	var boss_hp_pct := 0.0
	if is_boss_wave and _boss_kill_t < 0.0 and is_instance_valid(_arena.active_boss) and not _arena.active_boss.is_dead:
		boss_hp_pct = (_arena.active_boss.hp / maxf(1.0, _arena.active_boss.max_hp)) * 100.0

	var elapsed := maxf(0.1, _sim_time)
	var boss_fight_dur := (_boss_kill_t - _boss_spawn_t) if (_boss_spawn_t >= 0.0 and _boss_kill_t >= 0.0) else ((elapsed - _boss_spawn_t) if _boss_spawn_t >= 0.0 else 0.0)

	var res := {
		"name": str(sc["name"]),
		"group": str(sc["group"]),
		"wave": wave_num,
		"elapsed": elapsed,
		"casts": _casts,
		"casts_per_sec": float(_casts) / elapsed,
		"max_burst_100ms": _compute_max_burst(0.10),
		"haste": GameState.get_effective_haste(),
		"kills": _kills,
		"dps": _total_dmg / elapsed,
		"mob_ttk_avg": _avg_f(_mob_ttks),
		"mob_ttk_med": _med_f(_mob_ttks),
		"mob_hits_avg": _avg_i(_mob_hits),
		"mob_samples": _mob_ttks.size(),
		"tank_ttk_avg": _avg_f(_tank_ttks),
		"tank_samples": _tank_ttks.size(),
		"elite_ttk_avg": _avg_f(_elite_ttks),
		"elite_samples": _elite_ttks.size(),
		"is_boss_wave": is_boss_wave,
		"boss_id": _boss_id_seen,
		"boss_max_hp": _boss_max_hp,
		"boss_killed": _boss_kill_t >= 0.0,
		"boss_ttk": (_boss_kill_t - _boss_spawn_t) if (_boss_spawn_t >= 0.0 and _boss_kill_t >= 0.0) else -1.0,
		"boss_hp_left_pct": boss_hp_pct,
		"boss_freeze_pct": (_boss_frozen_time / maxf(0.1, boss_fight_dur)) * 100.0 if is_boss_wave else 0.0,
		"player_hits": _player_hits,
		"player_raw_dmg": _player_raw_dmg,
	}
	_arena.clear_arena()
	await get_tree().process_frame
	return res


func _step_sim(dt: float, orbit_angle: float, use_ult: bool, _sim_dash_cd: float) -> void:
	var p := _arena.player
	if not is_instance_valid(p) or p.is_dead:
		return

	# 模拟真实走位：环绕 Boss 或最近敌人保持约 185px 中近程接敌距离
	_drive_player_kiting(p, dt, orbit_angle)

	if use_ult and GameState.can_cast_ultimate():
		p.trigger_ultimate()

	p._physics_process(dt)
	_arena.synergy_engine._physics_process(dt)

	for proj in _arena.combat_resolver.projectiles.duplicate():
		if is_instance_valid(proj) and not proj.is_queued_for_deletion():
			proj._physics_process(dt)

	for gf in _arena.combat_resolver.ground_fields.duplicate():
		if is_instance_valid(gf) and not gf.is_queued_for_deletion():
			gf._physics_process(dt)

	for e_raw in _arena.enemies.duplicate():
		if is_instance_valid(e_raw) and not e_raw.is_queued_for_deletion():
			var e: EnemyActor = e_raw
			if e.is_boss and not e.is_dead and e.frozen_timer > 0.0:
				_boss_frozen_time += dt
			e._physics_process(dt)

	_arena._physics_process(dt)

	# 压测保持玩家不死以完整测量 DPS/TTK，但允许护盾触发与承伤统计
	if is_instance_valid(p):
		GameState.hp = GameState.max_hp
		p.is_dead = false


func _drive_player_kiting(p: PlayerActor, dt: float, orbit_angle: float) -> void:
	if p.is_dashing:
		return
	var focus: EnemyActor = null
	if is_instance_valid(_arena.active_boss) and not _arena.active_boss.is_dead:
		focus = _arena.active_boss
	else:
		var best_d2 := INF
		for e_raw in _arena.enemies:
			if not is_instance_valid(e_raw) or e_raw.is_dead or e_raw.is_queued_for_deletion():
				continue
			var d2 := p.position.distance_squared_to(e_raw.position)
			if d2 < best_d2:
				best_d2 = d2
				focus = e_raw

	var spd := GameState.get_move_speed(p.standing_on_creep)
	var rect := GameConstants.ARENA_RECT
	var center := rect.get_center()
	var move_dir := Vector2.ZERO

	if focus != null:
		var desired_dist := 185.0 if focus.is_boss else 148.0
		var to_focus := focus.position - p.position
		var dist := to_focus.length()
		var radial := to_focus.normalized() if dist > 1.0 else Vector2.RIGHT
		var tangent := Vector2(-radial.y, radial.x)
		if dist > desired_dist + 45.0:
			move_dir = (radial * 0.80 + tangent * 0.60).normalized()
		elif dist < desired_dist - 45.0:
			move_dir = (-radial * 0.72 + tangent * 0.69).normalized()
		else:
			move_dir = tangent
		# 轻微向场心拉回，避免贴墙卡角
		var to_center := center - p.position
		if to_center.length() > 750.0:
			move_dir = (move_dir + to_center.normalized() * 0.55).normalized()
	else:
		var patrol := center + Vector2(cos(orbit_angle), sin(orbit_angle)) * 220.0
		move_dir = (patrol - p.position).normalized()

	p._move_vec = move_dir
	p.position += move_dir * spd * dt
	p.position.x = clampf(p.position.x, rect.position.x + 120.0, rect.end.x - 120.0)
	p.position.y = clampf(p.position.y, rect.position.y + 120.0, rect.end.y - 120.0)


func _on_spell_cast(_spell: Dictionary, _tier: Dictionary, _origin: Vector2, _target: Vector2) -> void:
	_casts += 1
	_cast_times.append(_sim_time)


func _on_damage_dealt(target: Node, amount: float, _is_crit: bool, _faction: String, _tags: Array) -> void:
	_total_dmg += amount
	if is_instance_valid(target):
		var id := target.get_instance_id()
		if not _first_hit_t.has(id):
			_first_hit_t[id] = _sim_time
		_hit_counts[id] = int(_hit_counts.get(id, 0)) + 1


func _on_boss_spawned(boss: Node, _info: Dictionary) -> void:
	if _boss_spawn_t < 0.0:
		_boss_spawn_t = _sim_time
	if is_instance_valid(boss) and boss is EnemyActor:
		_boss_max_hp = (boss as EnemyActor).max_hp
		_boss_id_seen = (boss as EnemyActor).enemy_id


func _on_enemy_killed(enemy: Node, _pos: Vector2, ctx: KillContext) -> void:
	_kills += 1
	if ctx.is_boss:
		if _boss_kill_t < 0.0:
			_boss_kill_t = _sim_time
		return
	if not is_instance_valid(enemy):
		return
	var id := enemy.get_instance_id()
	if not _first_hit_t.has(id):
		return
	var ttk := maxf(0.0, _sim_time - float(_first_hit_t[id]))
	var hits := int(_hit_counts.get(id, 1))
	if ctx.is_elite:
		_elite_ttks.append(ttk)
	elif TANK_IDS.has(ctx.enemy_id):
		_tank_ttks.append(ttk)
	else:
		_mob_ttks.append(ttk)
		_mob_hits.append(hits)


func _on_player_damaged(mitigated: float, _absorbed: float, _hp_lost: float) -> void:
	_player_hits += 1
	_player_raw_dmg += mitigated


func _compute_max_burst(window: float) -> int:
	var best := 0
	var left := 0
	for right in range(_cast_times.size()):
		while _cast_times[right] - _cast_times[left] > window:
			left += 1
		best = maxi(best, right - left + 1)
	return best


func _avg_f(arr: Array[float]) -> float:
	if arr.is_empty():
		return -1.0
	var s := 0.0
	for v in arr:
		s += v
	return s / float(arr.size())


func _med_f(arr: Array[float]) -> float:
	if arr.is_empty():
		return -1.0
	var cp := arr.duplicate()
	cp.sort()
	return cp[cp.size() / 2]


func _avg_i(arr: Array[int]) -> float:
	if arr.is_empty():
		return -1.0
	var s := 0.0
	for v in arr:
		s += float(v)
	return s / float(arr.size())


func _merge_runs(runs: Array[Dictionary]) -> Dictionary:
	if runs.is_empty():
		return {}
	if runs.size() == 1:
		return runs[0]
	var base: Dictionary = runs[0].duplicate(true)
	var n := float(runs.size())
	var sum_cps := 0.0
	var max_b100 := 0
	var sum_kills := 0.0
	var sum_dps := 0.0
	var mob_ttks: Array[float] = []
	var mob_meds: Array[float] = []
	var mob_hits: Array[float] = []
	var mob_samples := 0
	var tank_ttks: Array[float] = []
	var tank_samples := 0
	var elite_ttks: Array[float] = []
	var elite_samples := 0
	var boss_ttks: Array[float] = []
	var boss_frz := 0.0
	var boss_kills := 0
	var boss_hp_left := 0.0
	for r in runs:
		sum_cps += float(r["casts_per_sec"])
		max_b100 = maxi(max_b100, int(r["max_burst_100ms"]))
		sum_kills += float(r["kills"])
		sum_dps += float(r["dps"])
		if float(r["mob_ttk_avg"]) >= 0.0:
			mob_ttks.append(float(r["mob_ttk_avg"]))
		if float(r["mob_ttk_med"]) >= 0.0:
			mob_meds.append(float(r["mob_ttk_med"]))
		if float(r["mob_hits_avg"]) >= 0.0:
			mob_hits.append(float(r["mob_hits_avg"]))
		mob_samples += int(r["mob_samples"])
		if float(r["tank_ttk_avg"]) >= 0.0:
			tank_ttks.append(float(r["tank_ttk_avg"]))
		tank_samples += int(r["tank_samples"])
		if float(r["elite_ttk_avg"]) >= 0.0:
			elite_ttks.append(float(r["elite_ttk_avg"]))
		elite_samples += int(r["elite_samples"])
		if bool(r["boss_killed"]):
			boss_kills += 1
			boss_ttks.append(float(r["boss_ttk"]))
		else:
			boss_hp_left += float(r["boss_hp_left_pct"])
		boss_frz += float(r["boss_freeze_pct"])
	base["casts_per_sec"] = sum_cps / n
	base["max_burst_100ms"] = max_b100
	base["kills"] = int(round(sum_kills / n))
	base["dps"] = sum_dps / n
	base["mob_ttk_avg"] = _avg_f(mob_ttks)
	base["mob_ttk_med"] = _avg_f(mob_meds)
	base["mob_hits_avg"] = _avg_f(mob_hits)
	base["mob_samples"] = mob_samples
	base["tank_ttk_avg"] = _avg_f(tank_ttks)
	base["tank_samples"] = tank_samples
	base["elite_ttk_avg"] = _avg_f(elite_ttks)
	base["elite_samples"] = elite_samples
	base["boss_killed"] = boss_kills == runs.size()
	base["boss_ttk"] = _avg_f(boss_ttks)
	base["boss_hp_left_pct"] = boss_hp_left / maxf(1.0, float(runs.size() - boss_kills))
	base["boss_freeze_pct"] = boss_frz / n
	return base


func _fmt_opt(val: float, suffix: String = "s") -> String:
	return ("%.2f%s" % [val, suffix]) if val >= 0.0 else "n/a"


func _print_result_line(r: Dictionary) -> void:
	var boss_str := ""
	if bool(r["is_boss_wave"]):
		if bool(r["boss_killed"]):
			boss_str = " | Boss=%s(%.0f) KILL=%.1fs Frz=%.1f%%" % [str(r["boss_id"]), float(r["boss_max_hp"]), float(r["boss_ttk"]), float(r["boss_freeze_pct"])]
		else:
			boss_str = " | Boss=%s(%.0f) ALIVE(%.1f%%) Frz=%.1f%%" % [str(r["boss_id"]), float(r["boss_max_hp"]), float(r["boss_hp_left_pct"]), float(r["boss_freeze_pct"])]
	var tank_str := (" TankTTK=%s(%d)" % [_fmt_opt(float(r["tank_ttk_avg"])), int(r["tank_samples"])]) if int(r["tank_samples"]) > 0 else ""
	var elite_str := (" EliteTTK=%s(%d)" % [_fmt_opt(float(r["elite_ttk_avg"])), int(r["elite_samples"])]) if int(r["elite_samples"]) > 0 else ""
	print(
		"%-28s | Cast=%.2f/s(b100=%d h=%.2f) | Kills=%3d DPS=%6.0f | MobTTK=%s(med=%s hits=%.1f n=%d)%s%s%s"
		% [
			str(r["name"]),
			float(r["casts_per_sec"]),
			int(r["max_burst_100ms"]),
			float(r["haste"]),
			int(r["kills"]),
			float(r["dps"]),
			_fmt_opt(float(r["mob_ttk_avg"])),
			_fmt_opt(float(r["mob_ttk_med"])),
			float(r["mob_hits_avg"]),
			int(r["mob_samples"]),
			tank_str,
			elite_str,
			boss_str,
		]
	)


func _print_summary_verdict(results: Array[Dictionary]) -> void:
	var max_6slot_cps := 0.0
	var max_burst := 0
	for r in results:
		max_burst = maxi(max_burst, int(r["max_burst_100ms"]))
		if str(r["group"]) in ["wave8", "wave10_boss"]:
			max_6slot_cps = maxf(max_6slot_cps, float(r["casts_per_sec"]))
	print("CHECK_SUMMARY | max_6slot_casts_per_sec=%.2f (target 2.0-3.8) | max_casts_in_100ms=%d (target 1)" % [max_6slot_cps, max_burst])
