class_name SpellAwakeningEffects
extends RefCounted

## 法术 4★觉醒 / 5★神话质变效果注册表
## 将具体 spell_id 的高阶演出与追加效果从 SpellRunner 主调度中彻底剥离。
## 后续新增法术的觉醒/神话质变时，仅需在此注册对应的处理器函数即可。


## 覆盖部分法术在 4★/5★ 时的霜寒叠加层数
static func resolve_frost_stacks(spell_id: String, base_stacks: int, awakened: bool, mythic: bool) -> int:
	if not awakened:
		return base_stacks
	match spell_id:
		"flash_freeze":
			return 3
		"warbird_lance":
			return 3 if mythic else 2
		_:
			return base_stacks


## 分发法术 4★/5★ 追加效果（ctx 字段见 SpellRunner._build_cast_context）
static func apply(ctx: Dictionary) -> void:
	if not bool(ctx["awakened"]):
		return
	var spell_id: String = str(ctx["spell_id"])
	match spell_id:
		"holy_slash":
			_on_holy_slash(ctx)
		"blade_storm":
			_on_blade_storm(ctx)
		"sun_bloom":
			_on_sun_bloom(ctx)
		"winters_wake":
			_on_winters_wake(ctx)
		"cross_slash":
			_on_cross_slash(ctx)
		"shadow_nova":
			_on_shadow_nova(ctx)
		"flash_freeze":
			_on_flash_freeze(ctx)
		"dawn_beam":
			_on_dawn_beam(ctx)
		"phoenix_dart":
			_on_phoenix_dart(ctx)
		"curse_of_agony":
			_on_curse_of_agony(ctx)
		"warbird_lance":
			_on_warbird_lance(ctx)
		_:
			# 兜底：若未来新增未注册的 self_aoe 法术，默认提供外圈二次爆破
			if str(ctx["pattern"]) == "self_aoe":
				_emit_self_aoe_outer_ring(ctx)


# ================= 圣光阵营 (Lyonar) =================

static func _on_holy_slash(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var area_mult: float = ctx["area_mult"]
	var base_dmg: float = ctx["base_dmg"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]
	var bonus_crit: float = ctx["bonus_crit"]

	# T4 觉醒：以主将为中心引爆大范围金色圣光冲击波
	EventBus.request_aoe_damage.emit(origin, 245.0 * area_mult, base_dmg * 0.65, faction, tags, 185.0, 0, bonus_crit)
	EventBus.request_spawn_fx.emit("fx_f1_aperionssurge", origin, 3.2, 0.0, Color(1.85, 1.6, 0.72))

	# T5 神话：目标点降下天罚圣裁光锤 + 额外圣盾
	if bool(ctx["mythic"]):
		EventBus.request_aoe_damage.emit(target_pos, 210.0 * area_mult, base_dmg * 1.15, faction, tags, 240.0, 0, bonus_crit + 0.25)
		EventBus.request_spawn_fx.emit("pfx_mythic_smite", target_pos, 1.85, 0.0, Color(1.45, 1.38, 1.0))
		GameState.add_shield(18.0)
		EventBus.request_screen_shake.emit(6.0, 0.14)


static func _on_sun_bloom(ctx: Dictionary) -> void:
	_emit_self_aoe_outer_ring(ctx)
	if bool(ctx["mythic"]):
		var target_pos: Vector2 = ctx["target_pos"]
		var area_mult: float = ctx["area_mult"]
		var base_dmg: float = ctx["base_dmg"]
		EventBus.request_aoe_damage.emit(
			target_pos, 250.0 * area_mult, base_dmg * 0.95,
			ctx["faction"], ctx["tags"], 220.0, 0, float(ctx["bonus_crit"]) + 0.2
		)
		EventBus.request_spawn_fx.emit("pfx_mythic_starfall", target_pos, 1.9, 0.0, Color(1.55, 1.4, 0.85))
		GameState.heal_player(8.0)


static func _on_dawn_beam(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	EventBus.request_aoe_damage.emit(
		target_pos, 225.0 * float(ctx["area_mult"]), float(ctx["base_dmg"]) * 0.95,
		ctx["faction"], ctx["tags"], 175.0, 0, float(ctx["bonus_crit"]) + 0.2
	)
	EventBus.request_spawn_fx.emit("pfx_mythic_thunder", target_pos, 1.65, 0.0, Color(1.48, 1.38, 0.95))


# ================= 忍术阵营 (Songhai) =================

static func _on_blade_storm(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var base_dmg: float = ctx["base_dmg"]
	var rad: float = ctx["radius"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]
	var mythic: bool = ctx["mythic"]

	var wave_cnt := 12 if mythic else 6
	for k in range(wave_cnt):
		var ang := k * (TAU / float(wave_cnt))
		var spec := ProjectileSpec.make_player(
			origin + Vector2(0, -24),
			Vector2.RIGHT.rotated(ang),
			720.0 if mythic else 680.0,
			base_dmg * (0.68 if mythic else 0.55),
			randf() < GameState.get_crit_chance(),
			faction,
			tags,
			5 if mythic else 3,
			"fx_f2_phoenixfire",
			1.05 if mythic else 0.9,
			24.0,
			Color(1.85, 0.55, 0.75)
		)
		EventBus.request_spawn_projectile.emit(spec)

	if mythic:
		EventBus.request_aoe_damage.emit(
			origin, rad * 1.35, base_dmg * 0.85,
			faction, tags, 260.0, 0, float(ctx["bonus_crit"]) + 0.4
		)
		EventBus.request_spawn_fx.emit("pfx_mythic_cleave", origin, 2.0, (target_pos - origin).angle(), Color(1.5, 0.95, 1.05))
		EventBus.request_screen_shake.emit(6.5, 0.14)


static func _on_cross_slash(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var rad: float = ctx["radius"]
	var dmg: float = ctx["effective_dmg"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]

	EventBus.request_aoe_damage.emit(target_pos, rad * 1.25, dmg * 0.65, faction, tags, float(ctx["kb"]), 0, float(ctx["bonus_crit"]) + 0.18)
	EventBus.request_spawn_fx.emit("fx_crossslash", target_pos, (rad * 1.35) / 72.0, PI * 0.25, Color(1.75, 0.72, 0.82))

	if bool(ctx["mythic"]):
		EventBus.request_aoe_damage.emit(target_pos, rad * 1.5, dmg * 1.05, faction, tags, 160.0, 0, 0.95)
		EventBus.request_spawn_fx.emit("pfx_mythic_cleave", target_pos, 1.9, (target_pos - origin).angle(), Color(1.5, 0.85, 0.95))


static func _on_phoenix_dart(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	EventBus.request_aoe_damage.emit(
		target_pos, 185.0 * float(ctx["area_mult"]), float(ctx["base_dmg"]) * 1.45,
		ctx["faction"], ctx["tags"], 160.0, 0, float(ctx["bonus_crit"]) + 0.25
	)
	EventBus.request_spawn_fx.emit("pfx_mythic_flame_pillar", target_pos, 1.55, 0.0, Color(1.45, 1.15, 0.95))


# ================= 暗影阵营 (Abyssian) =================

static func _on_shadow_nova(ctx: Dictionary) -> void:
	var target_pos: Vector2 = ctx["target_pos"]
	var rad: float = ctx["radius"]
	var dmg: float = ctx["effective_dmg"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]

	EventBus.request_aoe_damage.emit(target_pos, rad * 1.45, dmg * 0.65, faction, tags, 120.0, 0, float(ctx["bonus_crit"]))
	EventBus.request_spawn_fx.emit("fx_f4_shadownova", target_pos, (rad * 1.5) / 72.0, 0.0, Color(1.75, 0.65, 2.0))

	if bool(ctx["mythic"]):
		EventBus.request_spawn_black_hole.emit(target_pos, 250.0 * float(ctx["area_mult"]), dmg * 0.34, 3.0)


static func _on_curse_of_agony(ctx: Dictionary) -> void:
	var target_pos: Vector2 = ctx["target_pos"]
	EventBus.request_spawn_creep.emit(target_pos, 86.0 * GameState.get_creep_radius_mult(), 24.0, 6.5)

	if bool(ctx["mythic"]):
		EventBus.request_aoe_damage.emit(
			target_pos, 220.0 * float(ctx["area_mult"]), float(ctx["base_dmg"]) * 0.92,
			ctx["faction"], ctx["tags"], 120.0, 0, float(ctx["bonus_crit"]) + 0.15
		)
		EventBus.request_spawn_fx.emit("pfx_mythic_starfall", target_pos, 1.8, 0.0, Color(1.35, 0.72, 1.85))
		EventBus.request_spawn_creep.emit(target_pos + Vector2(68, 0), 92.0 * GameState.get_creep_radius_mult(), 34.0, 7.5)


# ================= 冰霜阵营 (Vanar) =================

static func _on_winters_wake(ctx: Dictionary) -> void:
	_emit_self_aoe_outer_ring(ctx)
	if bool(ctx["mythic"]):
		var origin: Vector2 = ctx["origin"]
		var area_mult: float = ctx["area_mult"]
		var base_dmg: float = ctx["base_dmg"]
		for sign_x in [-1.0, 1.0]:
			var sp_pos := origin + Vector2(sign_x * 165.0, 0.0)
			EventBus.request_aoe_damage.emit(sp_pos, 200.0 * area_mult, base_dmg * 0.9, ctx["faction"], ctx["tags"], 260.0, 3, float(ctx["bonus_crit"]))
			EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", origin, 1.65, 0.0 if sign_x > 0.0 else PI, Color(1.05, 1.38, 1.65))
		EventBus.request_screen_shake.emit(6.5, 0.15)


static func _on_flash_freeze(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var fdir := (target_pos - origin).normalized()
	var mid_pos := target_pos + fdir * 130.0
	EventBus.request_aoe_damage.emit(
		mid_pos, 185.0 * float(ctx["area_mult"]), float(ctx["effective_dmg"]) * 0.95,
		ctx["faction"], ctx["tags"], 140.0, 3, float(ctx["bonus_crit"]) + 0.15
	)
	EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", target_pos, 1.65, fdir.angle(), Color(1.05, 1.4, 1.65))


static func _on_warbird_lance(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	var base_dir: Vector2 = ctx["base_dir"]
	EventBus.request_aoe_damage.emit(
		target_pos, 195.0 * float(ctx["area_mult"]), float(ctx["base_dmg"]) * 0.95,
		ctx["faction"], ctx["tags"], 150.0, 3, float(ctx["bonus_crit"]) + 0.15
	)
	EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", target_pos - base_dir * 70.0, 1.5, base_dir.angle(), Color(1.05, 1.4, 1.65))


# ================= 公共辅助原语 =================

static func _emit_self_aoe_outer_ring(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var rad: float = ctx["radius"]
	var frost_stacks: int = ctx["frost_stacks"]
	EventBus.request_aoe_damage.emit(
		origin, rad * 1.48, float(ctx["base_dmg"]) * 0.62,
		ctx["faction"], ctx["tags"], float(ctx["kb"]) * 1.25,
		3 if frost_stacks > 0 else 0, float(ctx["bonus_crit"])
	)
	EventBus.request_spawn_fx.emit(str(ctx["fx_id"]), origin, (rad * 1.45) / 88.0, 0.4, Color(1.8, 1.65, 1.15))
