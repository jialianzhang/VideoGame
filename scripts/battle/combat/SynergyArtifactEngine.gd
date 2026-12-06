class_name SynergyArtifactEngine
extends Node

## 阵营羁绊与跨流派神器规则总引擎
## 集中收敛原散落在 Player / Enemy / GroundField / SynergyArtifactEngine 中的所有战斗规则：
## 1. 反应式事件触发（冲刺、圣盾吸收/破碎、施法、暴击、击杀、解冻）
## 2. 周期性光环触发（暗影 6 阶地砖回血、霜甲圣徽每秒寒气）
## 3. 伤害修正与状态规则查询（冰霜 2/4 阶、暗影 6 阶、猩红暴击面具）

var arena: Node = null
var _crit_cd_guard: float = 0.0
var _crit_shield_guard: float = 0.0
var _crit_ult_guard: float = 0.0
var _shield_ult_guard: float = 0.0
var _shockwave_guard: float = 0.0
var _winter_chain_guard: float = 0.0
var _corpse_explode_guard: float = 0.0
var _creep_heal_acc: float = 0.0
var _shield_aura_timer: float = 0.0
var _holy_barrage_timer: float = 0.0


func _ready() -> void:
	EventBus.player_dashed.connect(_on_player_dashed)
	EventBus.shield_absorbed_hit.connect(_on_shield_absorbed_hit)
	EventBus.shield_broken.connect(_on_shield_broken)
	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.enemy_unfrozen.connect(_on_enemy_unfrozen)
	EventBus.ultimate_activated.connect(_on_ultimate_activated)


func reset_wave_timers() -> void:
	_crit_cd_guard = 0.0
	_crit_shield_guard = 0.0
	_crit_ult_guard = 0.0
	_shield_ult_guard = 0.0
	_shockwave_guard = 0.0
	_winter_chain_guard = 0.0
	_corpse_explode_guard = 0.0
	_creep_heal_acc = 0.0
	_shield_aura_timer = 0.0
	_holy_barrage_timer = 0.0


func _wave_power_scale() -> float:
	var w := float(maxi(1, GameState.wave) - 1)
	# 平滑对标 Wave 1→10 的 1.00 → 8.60 血量成长曲线，保持大招与羁绊特效全程具备存在感
	return 1.0 + w * 0.42 + w * w * 0.042


func _physics_process(delta: float) -> void:
	if _crit_cd_guard > 0.0:
		_crit_cd_guard -= delta
	if _crit_shield_guard > 0.0:
		_crit_shield_guard -= delta
	if _crit_ult_guard > 0.0:
		_crit_ult_guard -= delta
	if _shield_ult_guard > 0.0:
		_shield_ult_guard -= delta
	if _shockwave_guard > 0.0:
		_shockwave_guard -= delta
	if _winter_chain_guard > 0.0:
		_winter_chain_guard -= delta
	if _corpse_explode_guard > 0.0:
		_corpse_explode_guard -= delta


# ================= 周期性羁绊/神器规则（由 BattleArena 驱动） =================

func tick_player_auras(delta: float, player: PlayerActor) -> void:
	if not is_instance_valid(player) or player.is_dead:
		return

	# 暗影 6 阶（深渊主宰）：踩踏己方暗影地砖每秒持续回血
	if player.standing_on_creep and GameState.get_synergy_tier("abyssian") >= 6:
		_creep_heal_acc += delta
		if _creep_heal_acc >= 0.5:
			_creep_heal_acc -= 0.5
			GameState.heal_player(2.0)

	# 神器：霜甲圣徽（shield_frost_aura）有圣盾时每秒向外散发寒气
	if GameState.shield > 0.0 and GameState.has_rule("shield_frost_aura"):
		_shield_aura_timer += delta
		if _shield_aura_timer >= 1.0:
			_shield_aura_timer = 0.0
			EventBus.request_aoe_damage.emit(
				player.global_position,
				155.0 * GameState.get_area_mult(),
				16.0 * _wave_power_scale() * GameState.get_damage_mult(),
				"vanar",
				["aura", "frost"],
				65.0,
				1,
				0.0
			)
			EventBus.request_spawn_fx.emit("f6_flashfreeze", player.global_position, 1.35, 0.0, Color(0.75, 1.45, 1.85, 0.72))

	# 主将大招：阿杰恩「圣裁壁垒」持续 4s 降下天罚圣剑雨
	if GameState.buffs.is_active(TempBuffState.ULT_HOLY_BARRAGE):
		_holy_barrage_timer += delta
		if _holy_barrage_timer >= 0.42:
			_holy_barrage_timer = 0.0
			var strike_pos := _pick_dense_enemy_pos(player.global_position, 480.0)
			var dmg := 52.0 * _wave_power_scale() * GameState.get_damage_mult()
			EventBus.request_aoe_damage.emit(
				strike_pos, 185.0 * GameState.get_area_mult(), dmg,
				"lyonar", ["ultimate", "src:ultimate"], 190.0, 0, 0.30
			)
			EventBus.request_spawn_fx.emit("pfx_mythic_smite", strike_pos, 1.55, 0.0, Color(1.55, 1.38, 0.78))
			AudioMgr.play_sfx("holy", -2.0)


func _pick_dense_enemy_pos(fallback: Vector2, max_range: float) -> Vector2:
	if arena == null:
		return fallback + Vector2.RIGHT.rotated(randf() * TAU) * 140.0
	var list: Array = arena.enemies
	var best_pos := fallback + Vector2.RIGHT.rotated(randf() * TAU) * 140.0
	var best_score := -1
	for e_raw in list:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		if e.is_dead or e.global_position.distance_to(fallback) > max_range:
			continue
		var score := 5 if e.is_boss else (3 if e.is_elite else 1)
		for other_raw in list:
			if is_instance_valid(other_raw) and not other_raw.is_dead:
				if e.global_position.distance_squared_to(other_raw.global_position) <= 165.0 * 165.0:
					score += 1
		if score > best_score:
			best_score = score
			best_pos = e.global_position
	return best_pos


func _on_ultimate_activated(hero_id: String, pos: Vector2) -> void:
	var dmg_mult := GameState.get_damage_mult()
	var area_mult := GameState.get_area_mult()
	if GameState.has_rule("ult_catalyst") and arena != null and arena.spell_runner != null:
		arena.spell_runner.halve_all_cooldowns()
	EventBus.request_hit_stop.emit(0.055)
	EventBus.request_screen_shake.emit(13.0, 0.32)
	AudioMgr.play_sfx("victory", -1.0)

	var scale := _wave_power_scale()
	match hero_id:
		"lyonar_general":
			GameState.add_shield(round(GameState.max_hp * 0.50))
			GameState.apply_buff(TempBuffState.ULT_HOLY_BARRAGE, 4.0)
			_holy_barrage_timer = 0.42
			var dmg := 92.0 * scale * dmg_mult
			EventBus.request_aoe_damage.emit(pos, 320.0 * area_mult, dmg, "lyonar", ["ultimate", "src:ultimate"], 340.0, 0, 0.35)
			EventBus.request_spawn_fx.emit("fx_f1_sunbloom", pos, 3.2, 0.0, Color(1.75, 1.55, 0.72))
			EventBus.request_floating_text.emit(pos, "★ 裂隙大招 · 圣裁壁垒！", Color("#ffd166"), 1.50)

		"songhai_general":
			GameState.apply_buff(TempBuffState.ULT_SHADOW_DANCE, 3.5)
			var dmg := 88.0 * scale * dmg_mult
			EventBus.request_aoe_damage.emit(pos, 260.0 * area_mult, dmg, "songhai", ["ultimate", "src:ultimate"], 180.0, 0, 0.95)
			EventBus.request_spawn_fx.emit("pfx_mythic_cleave", pos, 2.2, 0.0, Color(1.65, 0.55, 0.72))
			EventBus.request_floating_text.emit(pos, "★ 裂隙大招 · 血月影舞！", Color("#ff6b7a"), 1.50)

		"abyssian_general":
			var center := _pick_dense_enemy_pos(pos, 520.0)
			var bh_dmg := 38.0 * scale * dmg_mult
			EventBus.request_spawn_black_hole.emit(center, 290.0 * area_mult, bh_dmg, 4.2)
			var c_rad := 102.0 * GameState.get_creep_radius_mult()
			var c_dmg := 18.0 * scale
			for k in range(6):
				var ang := k * (TAU / 6.0)
				EventBus.request_spawn_creep.emit(center + Vector2.RIGHT.rotated(ang) * 110.0, c_rad, c_dmg, 8.5 + GameState.get_creep_duration_bonus())
			EventBus.request_aoe_damage.emit(center, 250.0 * area_mult, 96.0 * scale * dmg_mult, "abyssian", ["ultimate", "src:ultimate"], 80.0, 0, 0.25)
			EventBus.request_spawn_fx.emit("fx_f4_shadownova", center, 2.6, 0.0, Color(1.55, 0.55, 1.95))
			EventBus.request_floating_text.emit(pos, "★ 裂隙大招 · 深渊奇点！", Color("#d691ff"), 1.50)

		_:
			GameState.apply_buff(TempBuffState.ULT_ABSOLUTE_ZERO, 4.0)
			var dmg := 92.0 * scale * dmg_mult
			EventBus.request_aoe_damage.emit(pos, 720.0 * area_mult, dmg, "vanar", ["ultimate", "frost", "src:ultimate"], 180.0, 3, 0.25)
			EventBus.request_spawn_fx.emit("f6_fx_winterswake", pos, 3.4, 0.0, Color(0.75, 1.55, 1.95))
			EventBus.request_floating_text.emit(pos, "★ 裂隙大招 · 绝对零度！", Color("#7de8ff"), 1.50)


# ================= 规则查询接口（供 Enemy / GroundField 统一调用） =================

static func compute_enemy_damage_multiplier(is_chilled_or_frozen: bool, is_frozen: bool, tags: Array) -> float:
	var mult := 1.0
	if is_chilled_or_frozen:
		mult *= (1.0 + GameState.get_chilled_bonus_mult())
	if is_frozen and GameState.get_synergy_tier("vanar") >= 4:
		mult *= 1.50
	if is_frozen and GameState.buffs.is_active(TempBuffState.ULT_ABSOLUTE_ZERO):
		mult *= 1.40
	if tags.has("creep") and GameState.get_synergy_tier("abyssian") >= 6:
		mult *= 1.50
	return mult


static func can_frost_trigger_freeze() -> bool:
	return true


static func can_creep_crit() -> bool:
	return GameState.has_rule("creep_can_crit")


# ================= 反应式事件联动 =================

func _on_player_dashed(from_pos: Vector2, to_pos: Vector2) -> void:
	var dmg_mult := GameState.get_damage_mult()
	var area_mult := GameState.get_area_mult()
	var scale := _wave_power_scale()

	# 忍术大招「血月影舞」：每次冲刺触发三段必暴影分身斩
	if GameState.buffs.is_active(TempBuffState.ULT_SHADOW_DANCE):
		var ult_dmg := 50.0 * scale * dmg_mult
		for pos in [from_pos, from_pos.lerp(to_pos, 0.5), to_pos]:
			EventBus.request_aoe_damage.emit(pos, 145.0 * area_mult, ult_dmg, "songhai", ["ultimate", "dash_slash", "src:ultimate"], 120.0, 0, 0.95)
			EventBus.request_spawn_fx.emit("fx_crossslash", pos, 1.65, 0.0, Color(1.9, 0.45, 0.65))
		AudioMgr.play_sfx("slash", 0.5)

	# 忍术 4 阶：冲刺起点与终点触发十字裂斩
	if GameState.get_synergy_tier("songhai") >= 4:
		var slash_dmg := 36.0 * scale * dmg_mult
		for pos in [from_pos, to_pos]:
			EventBus.request_aoe_damage.emit(pos, 122.0 * area_mult, slash_dmg, "songhai", ["synergy", "dash_slash"], 95.0, 0, 0.25)
			EventBus.request_spawn_fx.emit("fx_crossslash", pos, 1.4, 0.0, Color(1.75, 0.65, 0.65))
		AudioMgr.play_sfx("slash", -2.0)

	# 神器：暗影行者之戒（dash_spawns_creep）
	if GameState.has_rule("dash_spawns_creep"):
		var creep_dmg := 16.0 * scale * GameState.count_rule("dash_spawns_creep")
		var rad := 76.0 * GameState.get_creep_radius_mult()
		var dur := 5.5 + GameState.get_creep_duration_bonus()
		for t in [0.15, 0.5, 0.85]:
			EventBus.request_spawn_creep.emit(from_pos.lerp(to_pos, t), rad, creep_dmg, dur)


func _on_shield_absorbed_hit(_amount: float, pos: Vector2) -> void:
	if _shield_ult_guard <= 0.0:
		_shield_ult_guard = 0.40
		GameState.add_ultimate_energy(4.0)
	# 圣光 4 阶：圣盾承伤触发光耀反震波
	if GameState.get_synergy_tier("lyonar") >= 4 and _shockwave_guard <= 0.0:
		_shockwave_guard = 0.45
		var dmg := 46.0 * _wave_power_scale() * GameState.get_damage_mult()
		var rad := 215.0 * GameState.get_area_mult()
		EventBus.request_aoe_damage.emit(pos, rad, dmg, "lyonar", ["synergy", "holy_reflect"], 240.0, 0, 0.1)
		EventBus.request_spawn_fx.emit("fx_f1_aperionssurge", pos, rad / 58.0, 0.0, Color(1.85, 1.6, 0.7))
		EventBus.request_spawn_sparks.emit(pos, Color(1.9, 1.6, 0.6), 14, 280.0)
		AudioMgr.play_sfx("holy", 0.0)


func _on_shield_broken(pos: Vector2) -> void:
	# 圣光 6 阶：破盾引爆全屏旭日新星
	if GameState.get_synergy_tier("lyonar") >= 6:
		var dmg := 135.0 * _wave_power_scale() * GameState.get_damage_mult()
		EventBus.request_aoe_damage.emit(pos, 620.0, dmg, "lyonar", ["synergy", "sun_nova"], 340.0, 0, 0.25)
		EventBus.request_spawn_fx.emit("fx_f1_sunbloom", pos, 4.4, 0.0, Color(1.9, 1.75, 0.85))
		EventBus.request_spawn_fx.emit("pfx_shrine_holy", pos, 2.0, 0.0, Color(1.75, 1.55, 0.8))
		EventBus.request_spawn_ground_scar.emit(pos, "holy", 260.0, Color(1.0, 0.90, 0.52, 0.72))
		EventBus.request_screen_shake.emit(13.0, 0.30)
		AudioMgr.play_sfx("explosion", 0.0)


func _on_spell_cast(spell_data: Dictionary, _tier_data: Dictionary, origin: Vector2, target_pos: Vector2) -> void:
	# 神器：极寒刃舞（frost_cast_fires_darts）
	if str(spell_data.get("faction", "")) == "vanar" and GameState.has_rule("frost_cast_fires_darts"):
		var dir := (target_pos - origin).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.RIGHT
		var count := 2 * GameState.count_rule("frost_cast_fires_darts")
		var dmg := 22.0 * _wave_power_scale() * GameState.get_damage_mult()
		for i in range(count):
			var spread := (float(i) / maxf(1.0, float(count - 1)) - 0.5) * 0.32
			var is_crit := randf() < GameState.get_crit_chance()
			var spec := ProjectileSpec.make_player(
				origin,
				dir.rotated(spread),
				780.0,
				dmg * (GameState.get_crit_dmg() if is_crit else 1.0),
				is_crit,
				"songhai",
				["artifact", "bonus_dart"],
				1 + GameState.get_bonus_pierce(),
				"fx_f2_phoenixfire",
				0.85,
				20.0,
				Color(0.85, 1.65, 1.95)
			)
			EventBus.request_spawn_projectile.emit(spec)


func _on_damage_dealt(_target: Node, _amount: float, is_crit: bool, _faction: String, _tags: Array) -> void:
	if not is_crit:
		return
	if _crit_ult_guard <= 0.0:
		_crit_ult_guard = 0.25
		GameState.add_ultimate_energy(1.5)
	# 忍术 6 阶：暴击随机减法术冷却（防雪球暴走：0.38s ICD / -0.18s）
	if GameState.get_synergy_tier("songhai") >= 6 and _crit_cd_guard <= 0.0:
		_crit_cd_guard = 0.38
		EventBus.request_reduce_random_spell_cd.emit(0.18)

	# 神器：耀阳棱镜（crit_grants_shield）
	if GameState.has_rule("crit_grants_shield") and _crit_shield_guard <= 0.0:
		_crit_shield_guard = 0.28
		GameState.add_shield(2.0 * GameState.count_rule("crit_grants_shield"))


func _on_enemy_killed(_enemy: Node, pos: Vector2, ctx: KillContext) -> void:
	var area_mult := GameState.get_area_mult()
	var dmg_mult := GameState.get_damage_mult()
	var scale := _wave_power_scale()
	GameState.add_ultimate_energy(25.0 if ctx.is_boss else (10.0 if ctx.is_elite else 3.2))

	# 苦痛诅咒或暗影 2 阶：击杀生成暗影地砖
	var spawn_creep := ctx.cursed
	if not spawn_creep and GameState.get_synergy_tier("abyssian") >= 2:
		spawn_creep = randf() < 0.40
	if spawn_creep:
		var rad := 76.0 * GameState.get_creep_radius_mult()
		var creep_dmg := 16.0 * scale
		EventBus.request_spawn_creep.emit(pos, rad, creep_dmg, 6.0 + GameState.get_creep_duration_bonus())

	# 暗影 4 阶或神器碎冰尸爆匣：触发暗影尸爆并扩散新地砖
	var trigger_corpse_explode := (ctx.on_creep and GameState.get_synergy_tier("abyssian") >= 4)
	if ctx.was_frozen and GameState.has_rule("frozen_kill_corpse_explode"):
		trigger_corpse_explode = true
	if trigger_corpse_explode and _corpse_explode_guard <= 0.0:
		_corpse_explode_guard = 0.14
		var explode_dmg := 26.0 * scale * dmg_mult
		var rad := 138.0 * area_mult
		EventBus.request_aoe_damage.emit(pos, rad, explode_dmg, "abyssian", ["synergy", "corpse_explode"], 120.0, 0, 0.1)
		EventBus.request_spawn_fx.emit("fx_f4_shadownova", pos, rad / 78.0, 0.0, Color(1.55, 0.72, 1.95))
		EventBus.request_spawn_ground_scar.emit(pos, "void", rad * 0.85, Color(0.86, 0.50, 1.0, 0.62))
		EventBus.request_spawn_sparks.emit(pos, Color(1.5, 0.55, 1.9), 12, 260.0)
		EventBus.request_spawn_creep.emit(pos, 78.0 * GameState.get_creep_radius_mult(), 16.0 * scale, 6.0 + GameState.get_creep_duration_bonus())
		AudioMgr.play_sfx("shadow", -3.0)

	# 冰霜 4 阶（或绝对零度大招期间）：击杀冻结目标向四周溅射碎冰锥
	if ctx.was_frozen and (GameState.get_synergy_tier("vanar") >= 4 or GameState.buffs.is_active(TempBuffState.ULT_ABSOLUTE_ZERO)):
		var shard_cnt := 8 if GameState.buffs.is_active(TempBuffState.ULT_ABSOLUTE_ZERO) else 4
		var shard_dmg := 30.0 * scale * dmg_mult
		var base_ang := randf() * TAU
		for i in range(shard_cnt):
			var dir := Vector2.RIGHT.rotated(base_ang + i * (TAU / float(shard_cnt)))
			var spec := ProjectileSpec.make_player(
				pos,
				dir,
				690.0,
				shard_dmg,
				false,
				"vanar",
				["synergy", "shatter_shard", "frost"],
				2 + GameState.get_bonus_pierce(),
				"fx_f6_bbs_warbird",
				0.72,
				18.0,
				Color(0.75, 1.65, 2.0),
				1
			)
			EventBus.request_spawn_projectile.emit(spec)

	# 冰霜 6 阶：冻结目标死亡触发永冬连锁
	if ctx.was_frozen and GameState.get_synergy_tier("vanar") >= 6:
		_trigger_winter_chain(pos)


func _on_enemy_unfrozen(_enemy: Node, pos: Vector2) -> void:
	if GameState.get_synergy_tier("vanar") >= 6:
		_trigger_winter_chain(pos)


func _trigger_winter_chain(pos: Vector2) -> void:
	if _winter_chain_guard > 0.0:
		return
	_winter_chain_guard = 0.12
	var dmg := 40.0 * _wave_power_scale() * GameState.get_damage_mult()
	var rad := 165.0 * GameState.get_area_mult()
	EventBus.request_aoe_damage.emit(pos, rad, dmg, "vanar", ["synergy", "winter_chain", "frost"], 100.0, 2, 0.0)
	EventBus.request_spawn_fx.emit("f6_flashfreeze", pos, rad / 60.0, 0.0, Color(0.75, 1.65, 2.0))
	EventBus.request_spawn_fx.emit("pfx_ice_shatter", pos, 1.15, 0.0, Color(0.95, 1.45, 1.85))
	EventBus.request_spawn_ground_scar.emit(pos, "frost", rad * 0.85, Color(0.74, 0.94, 1.0, 0.62))
	AudioMgr.play_sfx("frost", -3.0)
