class_name SynergyArtifactEngine
extends Node

## 阵营羁绊与跨流派神器规则总引擎
## 集中收敛原散落在 Player / Enemy / GroundField / SynergyArtifactEngine 中的所有战斗规则：
## 1. 反应式事件触发（冲刺、圣盾吸收/破碎、施法、暴击、击杀、解冻）
## 2. 周期性光环触发（暗影 6 阶地砖回血、霜甲圣徽每秒寒气）
## 3. 伤害修正与状态规则查询（冰霜 2/4 阶、暗影 6 阶、猩红暴击面具）

var _crit_cd_guard: float = 0.0
var _crit_shield_guard: float = 0.0
var _shockwave_guard: float = 0.0
var _creep_heal_acc: float = 0.0
var _shield_aura_timer: float = 0.0


func _ready() -> void:
	EventBus.player_dashed.connect(_on_player_dashed)
	EventBus.shield_absorbed_hit.connect(_on_shield_absorbed_hit)
	EventBus.shield_broken.connect(_on_shield_broken)
	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.damage_dealt.connect(_on_damage_dealt)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.enemy_unfrozen.connect(_on_enemy_unfrozen)


func reset_wave_timers() -> void:
	_crit_cd_guard = 0.0
	_crit_shield_guard = 0.0
	_shockwave_guard = 0.0
	_creep_heal_acc = 0.0
	_shield_aura_timer = 0.0


func _physics_process(delta: float) -> void:
	if _crit_cd_guard > 0.0:
		_crit_cd_guard -= delta
	if _crit_shield_guard > 0.0:
		_crit_shield_guard -= delta
	if _shockwave_guard > 0.0:
		_shockwave_guard -= delta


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
				8.0 * GameState.get_damage_mult(),
				"vanar",
				["aura", "frost"],
				65.0,
				1,
				0.0
			)
			EventBus.request_spawn_fx.emit("f6_flashfreeze", player.global_position, 1.35, 0.0, Color(0.75, 1.45, 1.85, 0.72))


# ================= 规则查询接口（供 Enemy / GroundField 统一调用） =================

static func compute_enemy_damage_multiplier(is_chilled_or_frozen: bool, is_frozen: bool, tags: Array) -> float:
	var mult := 1.0
	if is_chilled_or_frozen:
		mult *= (1.0 + GameState.get_chilled_bonus_mult())
	if is_frozen and GameState.get_synergy_tier("vanar") >= 4:
		mult *= 1.50
	if tags.has("creep") and GameState.get_synergy_tier("abyssian") >= 6:
		mult *= 1.50
	return mult


static func can_frost_trigger_freeze() -> bool:
	return GameState.get_synergy_tier("vanar") >= 2


static func can_creep_crit() -> bool:
	return GameState.has_rule("creep_can_crit")


# ================= 反应式事件联动 =================

func _on_player_dashed(from_pos: Vector2, to_pos: Vector2) -> void:
	var dmg_mult := GameState.get_damage_mult()
	var area_mult := GameState.get_area_mult()

	# 忍术 4 阶：冲刺起点与终点触发十字裂斩
	if GameState.get_synergy_tier("songhai") >= 4:
		var slash_dmg := (26.0 + GameState.wave * 5.0) * dmg_mult
		for pos in [from_pos, to_pos]:
			EventBus.request_aoe_damage.emit(pos, 122.0 * area_mult, slash_dmg, "songhai", ["synergy", "dash_slash"], 95.0, 0, 0.25)
			EventBus.request_spawn_fx.emit("fx_crossslash", pos, 1.4, 0.0, Color(1.75, 0.65, 0.65))
		AudioMgr.play_sfx("slash", -2.0)

	# 神器：暗影行者之戒（dash_spawns_creep）
	if GameState.has_rule("dash_spawns_creep"):
		var creep_dmg := (12.0 + GameState.wave * 2.5) * GameState.count_rule("dash_spawns_creep")
		var rad := 76.0 * GameState.get_creep_radius_mult()
		var dur := 5.5 + GameState.get_creep_duration_bonus()
		for t in [0.15, 0.5, 0.85]:
			EventBus.request_spawn_creep.emit(from_pos.lerp(to_pos, t), rad, creep_dmg, dur)


func _on_shield_absorbed_hit(_amount: float, pos: Vector2) -> void:
	# 圣光 4 阶：圣盾承伤触发光耀反震波
	if GameState.get_synergy_tier("lyonar") >= 4 and _shockwave_guard <= 0.0:
		_shockwave_guard = 0.45
		var dmg := (34.0 + GameState.wave * 7.0) * GameState.get_damage_mult()
		var rad := 215.0 * GameState.get_area_mult()
		EventBus.request_aoe_damage.emit(pos, rad, dmg, "lyonar", ["synergy", "holy_reflect"], 240.0, 0, 0.1)
		EventBus.request_spawn_fx.emit("fx_f1_aperionssurge", pos, rad / 58.0, 0.0, Color(1.85, 1.6, 0.7))
		EventBus.request_spawn_sparks.emit(pos, Color(1.9, 1.6, 0.6), 14, 280.0)
		AudioMgr.play_sfx("holy", 0.0)


func _on_shield_broken(pos: Vector2) -> void:
	# 圣光 6 阶：破盾引爆全屏旭日新星
	if GameState.get_synergy_tier("lyonar") >= 6:
		var dmg := (95.0 + GameState.wave * 18.0) * GameState.get_damage_mult()
		EventBus.request_aoe_damage.emit(pos, 620.0, dmg, "lyonar", ["synergy", "sun_nova"], 340.0, 0, 0.25)
		EventBus.request_spawn_fx.emit("fx_f1_sunbloom", pos, 4.4, 0.0, Color(1.9, 1.75, 0.85))
		EventBus.request_spawn_fx.emit("pfx_shrine_holy", pos, 2.0, 0.0, Color(1.75, 1.55, 0.8))
		EventBus.request_screen_shake.emit(13.0, 0.30)
		AudioMgr.play_sfx("explosion", 0.0)


func _on_spell_cast(spell_data: Dictionary, _tier_data: Dictionary, origin: Vector2, target_pos: Vector2) -> void:
	# 神器：极寒刃舞（frost_cast_fires_darts）
	if str(spell_data.get("faction", "")) == "vanar" and GameState.has_rule("frost_cast_fires_darts"):
		var dir := (target_pos - origin).normalized()
		if dir.length_squared() < 0.01:
			dir = Vector2.RIGHT
		var count := 2 * GameState.count_rule("frost_cast_fires_darts")
		var dmg := (16.0 + GameState.wave * 3.5) * GameState.get_damage_mult()
		for i in range(count):
			var spread := (float(i) / maxf(1.0, float(count - 1)) - 0.5) * 0.32
			var is_crit := randf() < GameState.get_crit_chance()
			var spec := ProjectileSpec.make_player(
				origin + Vector2(0, -26),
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
	# 忍术 6 阶：暴击随机减法术冷却
	if GameState.get_synergy_tier("songhai") >= 6 and _crit_cd_guard <= 0.0:
		_crit_cd_guard = 0.14
		EventBus.request_reduce_random_spell_cd.emit(0.35)

	# 神器：耀阳棱镜（crit_grants_shield）
	if GameState.has_rule("crit_grants_shield") and _crit_shield_guard <= 0.0:
		_crit_shield_guard = 0.28
		GameState.add_shield(2.0 * GameState.count_rule("crit_grants_shield"))


func _on_enemy_killed(_enemy: Node, pos: Vector2, ctx: KillContext) -> void:
	var area_mult := GameState.get_area_mult()
	var dmg_mult := GameState.get_damage_mult()

	# 苦痛诅咒或暗影 2 阶：击杀生成暗影地砖
	var spawn_creep := ctx.cursed
	if not spawn_creep and GameState.get_synergy_tier("abyssian") >= 2:
		spawn_creep = randf() < 0.40
	if spawn_creep:
		var rad := 76.0 * GameState.get_creep_radius_mult()
		var creep_dmg := 11.0 + GameState.wave * 2.2
		EventBus.request_spawn_creep.emit(pos, rad, creep_dmg, 6.0 + GameState.get_creep_duration_bonus())

	# 暗影 4 阶或神器碎冰尸爆匣：触发暗影尸爆并扩散新地砖
	var trigger_corpse_explode := (ctx.on_creep and GameState.get_synergy_tier("abyssian") >= 4)
	if ctx.was_frozen and GameState.has_rule("frozen_kill_corpse_explode"):
		trigger_corpse_explode = true
	if trigger_corpse_explode:
		var explode_dmg := (32.0 + GameState.wave * 6.5) * dmg_mult
		var rad := 138.0 * area_mult
		EventBus.request_aoe_damage.emit(pos, rad, explode_dmg, "abyssian", ["synergy", "corpse_explode"], 120.0, 0, 0.1)
		EventBus.request_spawn_fx.emit("fx_f4_shadownova", pos, rad / 78.0, 0.0, Color(1.55, 0.72, 1.95))
		EventBus.request_spawn_sparks.emit(pos, Color(1.5, 0.55, 1.9), 12, 260.0)
		EventBus.request_spawn_creep.emit(pos, 78.0 * GameState.get_creep_radius_mult(), 12.0 + GameState.wave * 2.2, 6.0 + GameState.get_creep_duration_bonus())
		AudioMgr.play_sfx("shadow", -3.0)

	# 冰霜 4 阶：击杀冻结目标向四周溅射 4 枚碎冰锥
	if ctx.was_frozen and GameState.get_synergy_tier("vanar") >= 4:
		var shard_dmg := (22.0 + GameState.wave * 4.5) * dmg_mult
		var base_ang := randf() * TAU
		for i in range(4):
			var dir := Vector2.RIGHT.rotated(base_ang + i * (PI * 0.5))
			var spec := ProjectileSpec.make_player(
				pos + Vector2(0, -22),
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
	var dmg := (28.0 + GameState.wave * 5.0) * GameState.get_damage_mult()
	var rad := 165.0 * GameState.get_area_mult()
	EventBus.request_aoe_damage.emit(pos, rad, dmg, "vanar", ["synergy", "winter_chain", "frost"], 100.0, 2, 0.0)
	EventBus.request_spawn_fx.emit("f6_flashfreeze", pos, rad / 60.0, 0.0, Color(0.75, 1.65, 2.0))
	EventBus.request_spawn_fx.emit("pfx_ice_shatter", pos, 1.15, 0.0, Color(0.95, 1.45, 1.85))
	AudioMgr.play_sfx("frost", -3.0)
