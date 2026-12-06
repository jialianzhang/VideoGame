class_name EnemyActor
extends Node2D

## 敌人与 Boss 基础实体（负责属性、状态异常、受击/死亡结算与通用血条渲染）
## 具体移动与技能 AI 委托给 _behavior_impl (EnemyBehavior 策略类)。

var enemy_id: String = ""
var data: Dictionary = {}
var arena_rect: Rect2 = GameConstants.ARENA_RECT
var target_player: Node2D = null

var max_hp: float = 30.0
var hp: float = 30.0
var enemy_shield: float = 0.0
var move_speed: float = 120.0
var contact_damage: float = 10.0
var proj_speed_scale: float = 1.0
var radius: float = 28.0
var knockback_resist: float = 0.0
var orb_value: int = 4
var is_boss: bool = false
var is_elite: bool = false
var behavior: String = "chaser"

# 精英词缀系统（极速 / 闪现 / 霜环 / 复仇）
var affixes: Array[String] = []
var affix_label: String = ""
var _affix_blink_cd: float = 3.2
var _affix_ring_cd: float = 3.8
var _affix_ring_windup: float = 0.0

var is_dead: bool = false
var _death_timer: float = 0.0
var knockback_vel: Vector2 = Vector2.ZERO
var hit_flash_timer: float = 0.0
var contact_cd: float = 0.0

# 异常状态与防雪球节流
var chill_stacks: int = 0
var chill_timer: float = 0.0
var frozen_timer: float = 0.0
var _freeze_dr_level: int = 0
var _freeze_dr_reset_timer: float = 0.0
var _freeze_immune_timer: float = 0.0
var _creep_dot_cd: float = 0.0
var _volley_hits: Dictionary = {}
var burn_timer: float = 0.0
var cursed: bool = false
var on_creep: bool = false
var last_hit_faction: String = ""

var sprite: AnimatedSprite2D
var _outline_mat: ShaderMaterial
var _boss_light: PointLight2D
var _ice_sprite: AnimatedSprite2D
var _behavior_impl: EnemyBehavior


func setup(
	eid: String,
	spawn_pos: Vector2,
	hp_scale: float,
	player_ref: Node2D,
	bounds: Rect2,
	make_elite: bool = false,
	dmg_scale: float = 1.0,
	spd_scale: float = 1.0,
	p_proj_speed_scale: float = 1.0
) -> void:
	enemy_id = eid
	data = DataDB.get_enemy(eid)
	arena_rect = bounds
	target_player = player_ref
	position = spawn_pos

	is_boss = bool(data.get("is_boss", false))
	is_elite = make_elite and not is_boss
	behavior = str(data.get("behavior", "chaser"))
	max_hp = round(float(data.get("hp", 36.0)) * hp_scale * (3.4 if is_elite else 1.0))
	hp = max_hp
	enemy_shield = 0.0
	move_speed = float(data.get("speed", 120.0)) * spd_scale * (1.12 if is_elite else 1.0)
	contact_damage = round(float(data.get("damage", 10.0)) * dmg_scale * (1.35 if is_elite else 1.0))
	proj_speed_scale = p_proj_speed_scale
	radius = float(data.get("radius", 28.0)) * (1.25 if is_elite else 1.0)
	knockback_resist = maxf(float(data.get("knockback_resist", 0.0)), 0.68 if is_elite else 0.0)
	orb_value = maxi(int(data.get("orb_value", 4)) * 3, 14) if is_elite else int(data.get("orb_value", 4))

	_roll_elite_affixes()
	_behavior_impl = BasicEnemyBehaviors.create_behavior(behavior)
	_behavior_impl.setup(self)

	_build_visuals()


func _roll_elite_affixes() -> void:
	affixes.clear()
	affix_label = ""
	if not is_elite:
		return
	var pool := ["swift", "blink", "frost_ring", "vengeful"]
	pool.shuffle()
	var cnt := 2 if GameState.danger_level >= 2 and randf() < 0.55 else 1
	var names := {"swift": "极速", "blink": "闪现", "frost_ring": "霜环", "vengeful": "复仇"}
	var lbls: PackedStringArray = []
	for i in range(cnt):
		var af: String = pool[i]
		affixes.append(af)
		lbls.append(str(names.get(af, af)))
		if af == "swift":
			move_speed *= 1.32
	affix_label = "★ " + " · ".join(lbls)


func add_enemy_shield(amount: float) -> void:
	if is_dead or amount <= 0.0:
		return
	enemy_shield = minf(max_hp * 0.60, enemy_shield + amount)


func self_destruct() -> void:
	if is_dead:
		return
	is_dead = true
	_death_timer = 0.25
	queue_free()


func get_all_telegraph_specs() -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	if _behavior_impl != null:
		specs.append_array(_behavior_impl.get_telegraph_specs(self))
	if _affix_ring_windup > 0.0:
		specs.append({
			"kind": "circle",
			"pos": global_position,
			"radius": 145.0,
			"progress": clampf(1.0 - _affix_ring_windup / 1.0, 0.0, 1.0),
			"color": Color(1.9, 0.45, 2.2, 0.94),
		})
	return specs


func _build_visuals() -> void:
	sprite = AnimatedSprite2D.new()
	sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var out_col := (
		Color(1.5, 0.25, 0.35, 0.95) if is_boss
		else (Color(1.65, 0.65, 1.9, 0.98) if is_elite else Color(0.05, 0.04, 0.09, 0.90))
	)
	_outline_mat = UIHelper.make_pixel_outline_material(out_col, 1.3 if (is_boss or is_elite) else 1.0)
	sprite.material = _outline_mat
	add_child(sprite)

	if is_boss or is_elite:
		_boss_light = PointLight2D.new()
		_boss_light.texture = SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
		_boss_light.texture_scale = 3.2 if is_boss else 1.85
		_boss_light.energy = 1.2 if is_boss else 0.85
		_boss_light.color = (Color("#ff4d6d") if behavior == "boss_zendo" else Color("#56ccf2")) if is_boss else Color("#e07aff")
		_boss_light.position = Vector2(0, -32 if is_boss else -22)
		add_child(_boss_light)

	var pack := SpriteLoader.get_unit_pack(str(data.get("unit_id", "f4_abyssiansentinel")))
	if not pack.is_empty():
		sprite.sprite_frames = pack["frames"]
		sprite.offset = pack["offset"]
		var sc := float(data.get("scale", 1.85)) * (1.36 if is_elite else 1.0)
		sprite.scale = Vector2(sc, sc)
		sprite.play("run")


func _physics_process(delta: float) -> void:
	if is_dead:
		_death_timer -= delta
		if _death_timer <= 0.0:
			queue_free()
		return

	if contact_cd > 0.0:
		contact_cd -= delta
	if hit_flash_timer > 0.0:
		hit_flash_timer -= delta
	if _creep_dot_cd > 0.0:
		_creep_dot_cd = maxf(0.0, _creep_dot_cd - delta)
	if burn_timer > 0.0:
		burn_timer = maxf(0.0, burn_timer - delta)

	_tick_frost_status(delta)

	if knockback_vel.length_squared() > 4.0:
		position += knockback_vel * delta
		knockback_vel = knockback_vel.move_toward(Vector2.ZERO, 880.0 * delta)

	if _behavior_impl != null:
		_behavior_impl.tick_hazards(self, delta)
		if frozen_timer <= 0.0 and is_instance_valid(target_player) and not target_player.is_dead:
			var slow_ratio := 0.60 if GameState.get_synergy_tier("vanar") >= 2 else 0.72
			var spd_mult := slow_ratio if chill_stacks > 0 else 1.0
			if on_creep and not is_boss:
				spd_mult *= 0.82
			_behavior_impl.tick_ai(self, delta, spd_mult)
			_tick_elite_affixes(delta)

	position.x = clampf(position.x, arena_rect.position.x + 28.0, arena_rect.end.x - 28.0)
	position.y = clampf(position.y, arena_rect.position.y + 28.0, arena_rect.end.y - 28.0)

	# 接触碰撞伤害玩家
	if contact_cd <= 0.0 and is_instance_valid(target_player) and not target_player.is_dead:
		if global_position.distance_to(target_player.global_position) < radius + 24.0:
			target_player.take_damage(contact_damage)
			contact_cd = 0.65

	_update_visuals()
	if is_visible_in_tree():
		queue_redraw()


func _tick_frost_status(delta: float) -> void:
	if frozen_timer > 0.0:
		frozen_timer -= delta
		if frozen_timer <= 0.0:
			chill_stacks = 0
			if is_boss:
				_freeze_dr_reset_timer = 6.0
				_freeze_immune_timer = 2.2
			elif is_elite:
				_freeze_dr_reset_timer = 5.5
				_freeze_immune_timer = 1.2
			_set_ice_overlay(false)
			EventBus.request_spawn_fx.emit("pfx_ice_shatter", global_position + Vector2(0, -16), 0.9 if not is_boss else 1.35, 0.0, Color(0.95, 1.35, 1.65))
			EventBus.enemy_unfrozen.emit(self, global_position)
	else:
		if _freeze_immune_timer > 0.0:
			_freeze_immune_timer = maxf(0.0, _freeze_immune_timer - delta)
		if _freeze_dr_reset_timer > 0.0:
			_freeze_dr_reset_timer -= delta
			if _freeze_dr_reset_timer <= 0.0:
				_freeze_dr_level = 0
		if chill_timer > 0.0:
			chill_timer -= delta
			if chill_timer <= 0.0:
				chill_stacks = 0


func apply_frost(stacks: int) -> void:
	if is_dead or stacks <= 0:
		return
	chill_timer = 3.2
	if frozen_timer > 0.0:
		return
	chill_stacks = mini(3, chill_stacks + stacks)
	if chill_stacks >= 3:
		if _freeze_immune_timer > 0.0:
			chill_stacks = 2
			return
		var dur := GameState.get_freeze_duration()
		if is_boss:
			dur *= 0.45
		if is_elite or is_boss:
			const DR_TABLE := [1.0, 0.55, 0.30]
			dur *= float(DR_TABLE[mini(_freeze_dr_level, 2)])
			_freeze_dr_level = mini(2, _freeze_dr_level + 1)
			_freeze_dr_reset_timer = 6.0 if is_boss else 5.5
		frozen_timer = dur
		_set_ice_overlay(true)
		EventBus.request_spawn_micro_fx.emit("pfx_hit_spark", global_position + Vector2(0, -24), 0.9, randf() * TAU, Color(0.7, 1.35, 1.85))
		EventBus.enemy_frozen.emit(self, global_position)


## 同一次扇形/追踪齐射多枚弹道命中同一目标时的防散弹秒杀递减（群怪各自仍享 100% 伤害）
func consume_volley_hit_mult(burst_id: int) -> float:
	if burst_id <= 0:
		return 1.0
	if _volley_hits.size() > 24:
		_volley_hits.clear()
	var prev := int(_volley_hits.get(burst_id, 0))
	_volley_hits[burst_id] = prev + 1
	if prev == 0:
		return 1.0
	if prev == 1:
		return 0.40
	return 0.20


func _set_ice_overlay(active: bool) -> void:
	if active:
		if _ice_sprite == null:
			var sc := 1.65 if is_boss else 1.05
			_ice_sprite = SpriteLoader.make_fx_sprite("pfx_ice_crystal", sc, Color(1.05, 1.22, 1.35, 0.85), true)
			if _ice_sprite:
				_ice_sprite.position = Vector2(0.0, -24.0 if not is_boss else -46.0)
				_ice_sprite.play("play")
				add_child(_ice_sprite)
		elif is_instance_valid(_ice_sprite):
			_ice_sprite.visible = true
	elif is_instance_valid(_ice_sprite):
		_ice_sprite.visible = false


func take_damage(
	amount: float,
	is_crit: bool,
	faction: String,
	tags: Array,
	kb_dir: Vector2 = Vector2.ZERO,
	kb_force: float = 0.0,
	frost_stacks: int = 0
) -> void:
	if is_dead:
		return

	# 重叠暗影地砖 DoT 节流：单块按 0.55s 全额生效，多块重叠最高加速至 0.28s/跳（~2x），防止十几块叠爆 Boss
	if tags.has("creep") and tags.has("dot"):
		if _creep_dot_cd > 0.0:
			return
		_creep_dot_cd = 0.28

	var dmg_mult := SynergyArtifactEngine.compute_enemy_damage_multiplier(
		chill_stacks > 0 or frozen_timer > 0.0,
		frozen_timer > 0.0,
		tags
	)
	if (is_elite or is_boss) and GameState.has_rule("apex_slayer"):
		dmg_mult *= 1.28
	var final_dmg := maxf(1.0, round(amount * dmg_mult))
	if enemy_shield > 0.0:
		var abs_sh := minf(enemy_shield, final_dmg)
		enemy_shield -= abs_sh
		hp -= (final_dmg - abs_sh)
	else:
		hp -= final_dmg
	GameState.total_damage += final_dmg
	var src_id := "other"
	for t_raw in tags:
		var ts := str(t_raw)
		if ts.begins_with("src:"):
			src_id = ts.substr(4)
			break
	if src_id == "other":
		if tags.has("creep"):
			src_id = "shadow_creep"
		elif tags.has("synergy"):
			src_id = "synergy_" + faction
		elif tags.has("artifact"):
			src_id = "artifact"
	GameState.record_damage(src_id, final_dmg)
	hit_flash_timer = 0.09
	last_hit_faction = faction
	if faction == "songhai" or tags.has("burn"):
		burn_timer = maxf(burn_timer, 1.8)

	if tags.has("curse"):
		cursed = true

	if frost_stacks > 0:
		apply_frost(frost_stacks)

	if kb_force > 0.0 and kb_dir.length_squared() > 0.01:
		knockback_vel += kb_dir.normalized() * kb_force * (1.0 - knockback_resist)

	_emit_hit_feedback(final_dmg, is_crit, faction)
	EventBus.damage_dealt.emit(self, final_dmg, is_crit, faction, tags)

	if hp <= 0.0:
		_die()


func _emit_hit_feedback(final_dmg: float, is_crit: bool, faction: String) -> void:
	var fcol := DataDB.get_faction_color(faction)
	if is_crit:
		EventBus.request_spawn_fx.emit("pfx_crit_hit", global_position, 0.78 if not is_boss else 1.05, randf_range(-0.35, 0.35), Color(1.35, 1.25, 0.95))
	else:
		var soft_tint := fcol.lerp(Color.WHITE, 0.45)
		EventBus.request_spawn_micro_fx.emit("pfx_hit_spark", global_position + Vector2(randf_range(-8, 8), randf_range(-8, 8)), 0.68, randf() * TAU, soft_tint)

	var txt_col := Color("#ffe066") if is_crit else (Color("#8be9fd") if frozen_timer > 0.0 else Color.WHITE)
	var txt := "%d!" % int(final_dmg) if is_crit else "%d" % int(final_dmg)
	EventBus.request_floating_text.emit(
		global_position + Vector2(randf_range(-18, 18), randf_range(-10, 10)),
		txt,
		txt_col,
		1.35 if is_crit else 1.0
	)


func _die() -> void:
	if is_dead:
		return
	is_dead = true
	_death_timer = 0.42
	if _behavior_impl != null:
		_behavior_impl.on_death(self)
	_set_ice_overlay(false)
	GameState.kills += 1
	AudioMgr.play_sfx("enemy_death", -5.0, 0.14)

	if is_boss:
		EventBus.request_hit_stop.emit(0.065)
		EventBus.request_spawn_fx.emit("pfx_boss_death", global_position, 1.55, 0.0, Color(1.35, 1.22, 1.05))
	elif frozen_timer > 0.0:
		EventBus.request_spawn_fx.emit("pfx_ice_shatter", global_position, 1.12, 0.0, Color(1.15, 1.32, 1.48))
	elif last_hit_faction == "songhai" or burn_timer > 0.0:
		EventBus.request_spawn_fx.emit("pfx_kill_burn", global_position, 0.88 if not is_elite else 1.25, 0.0, Color(1.28, 1.12, 1.0))
	elif last_hit_faction == "abyssian" or cursed or on_creep:
		EventBus.request_spawn_fx.emit("pfx_kill_soul", global_position, 1.05 if not is_elite else 1.35, 0.0, Color(1.22, 1.05, 1.38))
	else:
		EventBus.request_spawn_fx.emit("pfx_death_poof", global_position, 0.98 if not is_elite else 1.28, 0.0, Color(1.22, 1.16, 1.05))

	if affixes.has("vengeful"):
		for i in range(6):
			var spec := ProjectileSpec.make_enemy(
				global_position, Vector2.RIGHT.rotated(i * (TAU / 6.0)),
				330.0 * proj_speed_scale, contact_damage * 0.75, Color(2.0, 0.4, 1.65), 10.0
			)
			EventBus.request_spawn_projectile.emit(spec)

	if sprite and sprite.sprite_frames.has_animation("death"):
		sprite.play("death")

	var ctx := KillContext.new(enemy_id, is_boss, is_elite, orb_value, frozen_timer > 0.0, on_creep, cursed)
	EventBus.enemy_killed.emit(self, global_position, ctx)


func _tick_elite_affixes(delta: float) -> void:
	if affixes.is_empty():
		return
	if affixes.has("blink"):
		_affix_blink_cd -= delta
		if _affix_blink_cd <= 0.0:
			_affix_blink_cd = 4.2
			var to_p := target_player.global_position - global_position
			if to_p.length() > 180.0:
				EventBus.request_spawn_fx.emit("fx_f2_bbs_blink", global_position, 1.1, 0.0, Color(1.6, 0.55, 1.95))
				position += to_p.normalized() * minf(210.0, to_p.length() - 95.0)
	if affixes.has("frost_ring"):
		if _affix_ring_windup > 0.0:
			_affix_ring_windup -= delta
			if _affix_ring_windup <= 0.0:
				EventBus.request_spawn_fx.emit("pfx_boss_ice_burst", global_position, 1.35, 0.0, Color(1.25, 0.65, 1.95))
				if target_player.global_position.distance_to(global_position) <= 145.0:
					target_player.take_damage(contact_damage * 0.95)
		else:
			_affix_ring_cd -= delta
			if _affix_ring_cd <= 0.0:
				_affix_ring_cd = 4.6
				_affix_ring_windup = 1.0


func _update_visuals() -> void:
	if sprite == null:
		return
	if _outline_mat != null:
		_outline_mat.set_shader_parameter("flash", 1.0 if hit_flash_timer > 0.0 else 0.0)
	if frozen_timer > 0.0:
		sprite.modulate = Color(0.65, 1.25, 1.85, 1.0)
		sprite.pause()
	elif chill_stacks > 0:
		sprite.modulate = Color(0.75, 0.95, 1.25, 1.0)
		if not sprite.is_playing():
			sprite.play()
	else:
		sprite.modulate = Color.WHITE
		if not sprite.is_playing() and sprite.sprite_frames.has_animation("run"):
			sprite.play("run")


func _draw() -> void:
	if is_dead:
		return

	# 脚底接触阴影 + 精英紫光环
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, radius * 0.95, Color(0, 0, 0, 0.48))
	if is_elite:
		draw_arc(Vector2.ZERO, radius + 5.0, 0.0, TAU, 28, Color(1.65, 0.72, 1.95, 0.85), 2.8)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 委托具体行为绘制 Boss 专属地面预警
	if _behavior_impl != null:
		_behavior_impl.draw_telegraphs(self)

	if frozen_timer > 0.0:
		draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.5))
		draw_arc(Vector2.ZERO, radius + 6.0, 0.0, TAU, 24, Color(0.65, 1.45, 1.95, 0.72), 2.2)
		draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 血条（受伤怪或精英/Boss 常显）
	if hp < max_hp or is_elite:
		var bw := 84.0 if is_boss else (64.0 if is_elite else 46.0)
		var bh := 8.0 if is_boss else (6.5 if is_elite else 5.0)
		var y_off := -105.0 if is_boss else (-84.0 if is_elite else -66.0)
		var ratio := clampf(hp / max_hp, 0.0, 1.0)
		draw_rect(Rect2(-bw * 0.5 - 1, y_off - 1, bw + 2, bh + 2), Color(0.05, 0.05, 0.09, 0.9))
		var bar_col := Color(1.6, 0.35, 0.5) if is_boss else (Color("#e07aff") if is_elite else Color("#e63946"))
		draw_rect(Rect2(-bw * 0.5, y_off, bw * ratio, bh), bar_col)
