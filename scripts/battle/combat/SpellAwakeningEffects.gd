class_name SpellAwakeningEffects
extends RefCounted

## 法术 4★觉醒 / 5★神话质变效果注册表（双缓冲 PixelFX + 分级对拍延迟出伤版）
## 4★/5★ 带蓄力/坠落前摇的史诗特效通过 EventBus.request_delayed_impact 严格对拍落点帧：
## 前摇地裂/瞄准在 t=0 播映 → 落点瞬间同步触发 AoE 伤害、击退、震屏、热浪震波与冲击帧！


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
		"aegis_orbit":
			if bool(ctx["awakened"]):
				GameState.add_shield(10.0)
				EventBus.request_spawn_fx.emit("pfx_divine_shield", ctx["origin"], 1.15, 0.0, Color(1.25, 1.18, 0.92))
		_:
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

	# T4 觉醒：日轮金光爆破
	EventBus.request_aoe_damage.emit(origin, 245.0 * area_mult, base_dmg * 0.42, faction, tags, 165.0, 0, bonus_crit)
	EventBus.request_spawn_fx.emit("pfx_holy_sunburst", origin, 1.85, 0.0, Color(1.32, 1.24, 0.96))
	EventBus.request_spawn_fx.emit("pfx_holy_heal_aoe", origin, 1.35, 0.0, Color(1.25, 1.18, 0.92))
	EventBus.request_spawn_ground_scar.emit(origin, "holy", 175.0 * area_mult, Color(1.0, 0.88, 0.52, 0.58))

	# T5 神话：天罚圣裁光锤（0.42s 瞄准闪光+坠落 → 精准落锤帧爆破+冲击帧！）
	if bool(ctx["mythic"]):
		EventBus.request_spawn_fx.emit("pfx_mythic_smite", target_pos, 1.75, 0.0, Color(1.38, 1.32, 1.05))
		GameState.add_shield(18.0)
		EventBus.request_delayed_impact.emit({
			"delay": 0.42,
			"pos": target_pos,
			"radius": 215.0 * area_mult,
			"damage": base_dmg * 0.72,
			"faction": faction,
			"tags": tags,
			"knockback": 245.0,
			"frost_stacks": 0,
			"bonus_crit": bonus_crit + 0.25,
			"shake_strength": 7.0,
			"shake_dur": 0.16,
			"hit_stop": 0.035,
			"mythic_beat": true,
			"impact_frame": true,
			"sfx": "holy",
		})


static func _on_sun_bloom(ctx: Dictionary) -> void:
	_emit_self_aoe_outer_ring(ctx)
	if bool(ctx["mythic"]):
		var target_pos: Vector2 = ctx["target_pos"]
		var area_mult: float = ctx["area_mult"]
		var base_dmg: float = ctx["base_dmg"]
		GameState.heal_player(8.0)
		EventBus.request_spawn_fx.emit("pfx_mythic_starfall", target_pos, 1.75, 0.0, Color(1.35, 1.28, 0.98))
		EventBus.request_delayed_impact.emit({
			"delay": 0.34,
			"pos": target_pos,
			"radius": 255.0 * area_mult,
			"damage": base_dmg * 0.68,
			"faction": ctx["faction"],
			"tags": ctx["tags"],
			"knockback": 225.0,
			"frost_stacks": 0,
			"bonus_crit": float(ctx["bonus_crit"]) + 0.2,
			"shake_strength": 6.5,
			"shake_dur": 0.16,
			"mythic_beat": true,
			"impact_frame": true,
			"sfx": "holy",
		})


static func _on_dawn_beam(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	# 5★ 神话：圣雷落柱（0.46s 地面法阵充能+先导雷丝 → 粗壮圣雷三连闪击爆发！）
	EventBus.request_spawn_fx.emit("pfx_mythic_lightning_holy", target_pos, 1.65, 0.0, Color(1.38, 1.30, 1.02))
	EventBus.request_delayed_impact.emit({
		"delay": 0.46,
		"pos": target_pos,
		"radius": 230.0 * float(ctx["area_mult"]),
		"damage": float(ctx["base_dmg"]) * 0.72,
		"faction": ctx["faction"],
		"tags": ctx["tags"],
		"knockback": 185.0,
		"frost_stacks": 0,
		"bonus_crit": float(ctx["bonus_crit"]) + 0.2,
		"shake_strength": 6.8,
		"shake_dur": 0.16,
		"hit_stop": 0.032,
		"mythic_beat": true,
		"impact_frame": true,
		"sfx": "holy",
	})


# ================= 忍术阵营 (Songhai) =================

static func _on_blade_storm(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var base_dmg: float = ctx["base_dmg"]
	var rad: float = ctx["radius"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]
	var mythic: bool = ctx["mythic"]
	var aim_ang := (target_pos - origin).angle()

	EventBus.request_spawn_fx.emit("pfx_dagger_flurry", origin, 1.25, aim_ang, Color(1.25, 1.05, 1.08))

	var wave_cnt := 10 if mythic else 6
	for k in range(wave_cnt):
		var ang := k * (TAU / float(wave_cnt))
		var spec := ProjectileSpec.make_player(
			origin,
			Vector2.RIGHT.rotated(ang),
			720.0 if mythic else 680.0,
			base_dmg * (0.48 if mythic else 0.42),
			randf() < GameState.get_crit_chance(),
			faction,
			tags,
			5 if mythic else 3,
			"pfx_proj_fireball",
			1.08 if mythic else 0.92,
			24.0,
			Color(1.28, 1.05, 1.08)
		)
		EventBus.request_spawn_projectile.emit(spec)

	if mythic:
		EventBus.request_spawn_fx.emit("pfx_mythic_fire_tornado", origin, 1.55, 0.0, Color(1.30, 1.12, 1.02))
		EventBus.request_spawn_fx.emit("pfx_mythic_cleave", origin, 1.75, aim_ang, Color(1.32, 1.08, 1.05))
		EventBus.request_delayed_impact.emit({
			"delay": 0.30,
			"pos": origin,
			"radius": rad * 1.38,
			"damage": base_dmg * 0.62,
			"faction": faction,
			"tags": tags,
			"knockback": 265.0,
			"frost_stacks": 0,
			"bonus_crit": float(ctx["bonus_crit"]) + 0.4,
			"shake_strength": 7.0,
			"shake_dur": 0.16,
			"hit_stop": 0.032,
			"mythic_beat": true,
			"impact_frame": true,
			"sfx": "slash",
		})


static func _on_cross_slash(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var rad: float = ctx["radius"]
	var dmg: float = ctx["effective_dmg"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]

	EventBus.request_aoe_damage.emit(target_pos, rad * 1.25, dmg * 0.42, faction, tags, float(ctx["kb"]), 0, float(ctx["bonus_crit"]) + 0.14)
	EventBus.request_spawn_fx.emit("pfx_cross_slash", target_pos, (rad * 1.28) / 86.0, PI, Color(1.30, 1.05, 1.10))

	if bool(ctx["mythic"]):
		var aim_ang := (target_pos - origin).angle()
		EventBus.request_spawn_fx.emit("pfx_mythic_cleave", target_pos, 1.75, aim_ang, Color(1.35, 1.05, 1.08))
		EventBus.request_delayed_impact.emit({
			"delay": 0.30,
			"pos": target_pos,
			"radius": rad * 1.52,
			"damage": dmg * 0.68,
			"faction": faction,
			"tags": tags,
			"knockback": 175.0,
			"frost_stacks": 0,
			"bonus_crit": 0.50,
			"shake_strength": 6.8,
			"shake_dur": 0.15,
			"hit_stop": 0.035,
			"mythic_beat": true,
			"impact_frame": true,
			"sfx": "slash",
		})


static func _on_phoenix_dart(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	# 5★ 神话：天降烈焰陨石（0.48s 彗星尾迹坠落 → 撞地炸裂+焦坑+飞石+冲击帧！）
	EventBus.request_spawn_fx.emit("pfx_mythic_meteor", target_pos, 1.58, 0.0, Color(1.35, 1.18, 1.02))
	EventBus.request_delayed_impact.emit({
		"delay": 0.48,
		"pos": target_pos,
		"radius": 205.0 * float(ctx["area_mult"]),
		"damage": float(ctx["base_dmg"]) * 0.90,
		"faction": ctx["faction"],
		"tags": ctx["tags"],
		"knockback": 210.0,
		"frost_stacks": 0,
		"bonus_crit": float(ctx["bonus_crit"]) + 0.25,
		"shake_strength": 7.6,
		"shake_dur": 0.18,
		"hit_stop": 0.04,
		"mythic_beat": true,
		"impact_frame": true,
		"sfx": "slash",
	})


# ================= 暗影阵营 (Abyssian) =================

static func _on_shadow_nova(ctx: Dictionary) -> void:
	var target_pos: Vector2 = ctx["target_pos"]
	var rad: float = ctx["radius"]
	var dmg: float = ctx["effective_dmg"]
	var faction: String = ctx["faction"]
	var tags: Array = ctx["tags"]

	# T4 觉醒：深渊向心坍缩二段爆破（对拍 0.48s 坍缩引爆瞬间！）
	EventBus.request_spawn_fx.emit("pfx_shadow_implosion", target_pos, (rad * 1.38) / 100.0, 0.0, Color(1.28, 1.05, 1.38))
	EventBus.request_delayed_impact.emit({
		"delay": 0.48,
		"pos": target_pos,
		"radius": rad * 1.48,
		"damage": dmg * 0.44,
		"faction": faction,
		"tags": tags,
		"knockback": 115.0,
		"frost_stacks": 0,
		"bonus_crit": float(ctx["bonus_crit"]),
		"shake_strength": 5.5 if not bool(ctx["mythic"]) else 7.2,
		"shake_dur": 0.14,
		"mythic_beat": bool(ctx["mythic"]),
		"impact_frame": bool(ctx["mythic"]),
		"spawn_black_hole": bool(ctx["mythic"]),
		"bh_radius": 250.0 * float(ctx["area_mult"]),
		"bh_dmg": dmg * 0.24,
		"bh_dur": 3.0,
		"sfx": "shadow",
	})


static func _on_curse_of_agony(ctx: Dictionary) -> void:
	var target_pos: Vector2 = ctx["target_pos"]
	EventBus.request_spawn_creep.emit(target_pos, 86.0 * GameState.get_creep_radius_mult(), 42.0, 6.5)
	EventBus.request_spawn_fx.emit("pfx_shadow_curse", target_pos, 1.25, 0.0, Color(1.25, 1.05, 1.38))

	if bool(ctx["mythic"]):
		EventBus.request_spawn_fx.emit("pfx_mythic_starfall_shadow", target_pos, 1.72, 0.0, Color(1.30, 1.02, 1.42))
		EventBus.request_delayed_impact.emit({
			"delay": 0.34,
			"pos": target_pos,
			"radius": 225.0 * float(ctx["area_mult"]),
			"damage": float(ctx["base_dmg"]) * 0.66,
			"faction": ctx["faction"],
			"tags": ctx["tags"],
			"knockback": 120.0,
			"frost_stacks": 0,
			"bonus_crit": float(ctx["bonus_crit"]) + 0.15,
			"shake_strength": 6.5,
			"shake_dur": 0.16,
			"mythic_beat": true,
			"impact_frame": true,
			"on_impact_fx": "pfx_shadow_tendrils",
			"on_impact_fx_scale": 1.45,
			"on_impact_fx_tint": Color(1.25, 1.05, 1.38),
			"spawn_creep": true,
			"creep_radius": 92.0 * GameState.get_creep_radius_mult(),
			"creep_dmg": 64.0,
			"creep_dur": 7.5,
			"sfx": "shadow",
		})


# ================= 冰霜阵营 (Vanar) =================

static func _on_winters_wake(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var rad: float = ctx["radius"]
	EventBus.request_aoe_damage.emit(
		origin, rad * 1.48, float(ctx["base_dmg"]) * 0.42,
		ctx["faction"], ctx["tags"], float(ctx["kb"]) * 1.15,
		3, float(ctx["bonus_crit"])
	)
	EventBus.request_spawn_fx.emit("pfx_frost_nova", origin, (rad * 1.25) / 115.0, 0.0, Color(1.18, 1.28, 1.38))

	if bool(ctx["mythic"]):
		var area_mult: float = ctx["area_mult"]
		var base_dmg: float = ctx["base_dmg"]
		for sign_x in [-1.0, 1.0]:
			var sp_pos := origin + Vector2(sign_x * 165.0, 0.0)
			var ang := 0.0 if sign_x > 0.0 else PI
			EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", origin, 1.65, ang, Color(1.18, 1.28, 1.40))
			EventBus.request_delayed_impact.emit({
				"delay": 0.22,
				"pos": sp_pos,
				"radius": 205.0 * area_mult,
				"damage": base_dmg * 0.62,
				"faction": ctx["faction"],
				"tags": ctx["tags"],
				"knockback": 220.0,
				"frost_stacks": 3,
				"bonus_crit": float(ctx["bonus_crit"]),
				"shake_strength": 6.8 if sign_x > 0.0 else 0.0,
				"shake_dur": 0.15,
				"mythic_beat": sign_x > 0.0,
				"impact_frame": sign_x > 0.0,
				"sfx": "frost" if sign_x > 0.0 else "",
			})


static func _on_flash_freeze(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var origin: Vector2 = ctx["origin"]
	var target_pos: Vector2 = ctx["target_pos"]
	var fdir := (target_pos - origin).normalized()
	var mid_pos := target_pos + fdir * 130.0
	EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", target_pos, 1.65, fdir.angle(), Color(1.18, 1.28, 1.40))
	EventBus.request_delayed_impact.emit({
		"delay": 0.22,
		"pos": mid_pos,
		"radius": 190.0 * float(ctx["area_mult"]),
		"damage": float(ctx["effective_dmg"]) * 0.64,
		"faction": ctx["faction"],
		"tags": ctx["tags"],
		"knockback": 135.0,
		"frost_stacks": 3,
		"bonus_crit": float(ctx["bonus_crit"]) + 0.15,
		"shake_strength": 6.2,
		"shake_dur": 0.14,
		"mythic_beat": true,
		"impact_frame": true,
		"sfx": "frost",
	})


static func _on_warbird_lance(ctx: Dictionary) -> void:
	if not bool(ctx["mythic"]):
		return
	var target_pos: Vector2 = ctx["target_pos"]
	var base_dir: Vector2 = ctx["base_dir"]
	# 5★ 神话：高空巨型冰锥坠落砸地碎裂 + 迸发极寒冰刺波！
	EventBus.request_spawn_fx.emit("pfx_mythic_icicle_fall", target_pos, 1.65, 0.0, Color(1.18, 1.28, 1.42))
	EventBus.request_delayed_impact.emit({
		"delay": 0.40,
		"pos": target_pos,
		"radius": 200.0 * float(ctx["area_mult"]),
		"damage": float(ctx["base_dmg"]) * 0.68,
		"faction": ctx["faction"],
		"tags": ctx["tags"],
		"knockback": 150.0,
		"frost_stacks": 3,
		"bonus_crit": float(ctx["bonus_crit"]) + 0.15,
		"shake_strength": 6.4,
		"shake_dur": 0.15,
		"mythic_beat": true,
		"impact_frame": true,
		"on_impact_fx": "pfx_mythic_ice_spikes",
		"on_impact_fx_scale": 1.45,
		"on_impact_fx_rot": base_dir.angle(),
		"on_impact_fx_tint": Color(1.18, 1.28, 1.40),
		"sfx": "frost",
	})


# ================= 公共辅助原语 =================

static func _emit_self_aoe_outer_ring(ctx: Dictionary) -> void:
	var origin: Vector2 = ctx["origin"]
	var rad: float = ctx["radius"]
	var frost_stacks: int = ctx["frost_stacks"]
	EventBus.request_aoe_damage.emit(
		origin, rad * 1.48, float(ctx["base_dmg"]) * 0.42,
		ctx["faction"], ctx["tags"], float(ctx["kb"]) * 1.15,
		3 if frost_stacks > 0 else 0, float(ctx["bonus_crit"])
	)
	var fx_id := "pfx_holy_heal_aoe" if str(ctx["spell_id"]) == "sun_bloom" else str(ctx["fx_id"])
	EventBus.request_spawn_fx.emit(fx_id, origin, (rad * 1.35) / 115.0, 0.0, Color(1.28, 1.22, 1.02))
