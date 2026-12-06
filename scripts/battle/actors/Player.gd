class_name PlayerActor
extends Node2D

## 玩家主将实体（负责移动、双层充能缓冲冲刺、残影、二阶觉醒外观、环绕法术印记与受击结算）
## 临时增益计时已统一交由 GameState.buffs 管理；羁绊/神器周期光环已收敛至 SynergyArtifactEngine。

const ARENA_MARGIN := 44.0
const MAX_DASH_CHARGES := 2
const DASH_BUFFER_WINDOW := 0.15

var arena_rect: Rect2 = GameConstants.ARENA_RECT
var hero_data: Dictionary = {}
var sprite: AnimatedSprite2D
var _outline_mat: ShaderMaterial
var _hero_light: PointLight2D
var facing_left: bool = false

# 局内二阶装甲觉醒与环绕法术印记
var is_evolved: bool = false
var _attack_anim_timer: float = 0.0
var _step_dust_timer: float = 0.0
var _orbit_time: float = 0.0
var _orbit_signature: String = ""
var _orbit_sprites: Array[Sprite2D] = []
var _orbit_colors: Array[Color] = []
var _orbit_tiers: Array[int] = []

# 双层充能冲刺 + 0.15s 输入缓冲
var max_dash_charges: int = MAX_DASH_CHARGES
var dash_charges: int = MAX_DASH_CHARGES
var dash_recharge_timer: float = 0.0
var dash_buffer_timer: float = 0.0
var dash_ready_pulse: float = 0.0

var is_dashing: bool = false
var dash_timer: float = 0.0
var dash_dir: Vector2 = Vector2.RIGHT
var dash_start_pos: Vector2 = Vector2.ZERO

var invuln_timer: float = 0.0
var dash_iframe_timer: float = 0.0
var _perfect_dodge_cd: float = 0.0
var hit_flash_timer: float = 0.0
var is_dead: bool = false
var standing_on_creep: bool = false
var _move_vec: Vector2 = Vector2.ZERO
var _faction_color: Color = Color.GOLD

# 360° 全向朝向与自动施法扭身状态（驱动 3D 实时像素主将）
var facing_dir_2d: Vector2 = Vector2(0.0, 1.0)
var visual_yaw: float = 0.0
var cast_facing_dir: Vector2 = Vector2.ZERO
var cast_facing_timer: float = 0.0
var last_cast_pattern: String = "melee_arc"
var cast_anim_nonce: int = 0


func _ready() -> void:
	EventBus.spell_cast.connect(_on_spell_cast)
	EventBus.stats_changed.connect(_on_stats_changed)


func setup(hero_id: String, bounds: Rect2) -> void:
	arena_rect = bounds
	hero_data = DataDB.get_hero(hero_id)
	_faction_color = Color.html(hero_data.get("color", "#f2c94c"))
	position = arena_rect.get_center()
	is_dead = false
	invuln_timer = 0.65
	dash_iframe_timer = 0.0
	_perfect_dodge_cd = 0.0
	max_dash_charges = MAX_DASH_CHARGES
	dash_charges = max_dash_charges
	dash_recharge_timer = 0.0
	dash_buffer_timer = 0.0
	dash_ready_pulse = 0.0
	_attack_anim_timer = 0.0
	is_dashing = false
	_orbit_signature = ""
	facing_dir_2d = Vector2(0.0, 1.0)
	visual_yaw = 0.0
	cast_facing_timer = 0.0
	cast_anim_nonce = 0

	if sprite == null:
		sprite = AnimatedSprite2D.new()
		sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(sprite)

	if _hero_light == null:
		_hero_light = PointLight2D.new()
		_hero_light.texture = SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
		_hero_light.texture_scale = 2.8
		_hero_light.energy = 0.95
		_hero_light.position = Vector2(0, -24)
		add_child(_hero_light)
	_hero_light.color = _faction_color.lerp(Color.WHITE, 0.35)

	is_evolved = _should_be_evolved()
	_apply_hero_visual_form(false)
	_sync_orbit_runes()


func _should_be_evolved() -> bool:
	if GameState.wave >= 5:
		return true
	for fac in GameConstants.FACTIONS:
		if GameState.get_synergy_tier(fac) >= 4:
			return true
	return false


func _apply_hero_visual_form(play_vfx: bool) -> void:
	var uid := (
		str(hero_data.get("tier2_unit_id", hero_data.get("unit_id", "f1_general"))) if is_evolved
		else str(hero_data.get("unit_id", "f1_general"))
	)
	var pack := SpriteLoader.get_unit_pack(uid)
	if not pack.is_empty():
		sprite.sprite_frames = pack["frames"]
		sprite.offset = pack["offset"]
		var sc := 2.1 if is_evolved else 2.0
		sprite.scale = Vector2(sc, sc)
		sprite.play("idle")

	var out_col := (
		Color(_faction_color.r * 1.4, _faction_color.g * 1.4, _faction_color.b * 1.4, 0.96) if is_evolved
		else Color(_faction_color.r * 0.9, _faction_color.g * 0.9, _faction_color.b * 0.9, 0.88)
	)
	_outline_mat = UIHelper.make_pixel_outline_material(out_col, 1.2 if is_evolved else 1.0)
	sprite.material = _outline_mat
	if _hero_light:
		_hero_light.energy = 1.25 if is_evolved else 0.95
		_hero_light.texture_scale = 3.3 if is_evolved else 2.8

	if play_vfx:
		EventBus.request_spawn_fx.emit("pfx_shrine_holy", global_position, 1.55, 0.0, Color(1.65, 1.45, 0.72))
		EventBus.request_spawn_fx.emit("fx_f1_aperionssurge", global_position, 2.0, 0.0, Color(1.75, 1.5, 0.75))
		EventBus.request_floating_text.emit(global_position + Vector2(0, -96), "★ 主将形态觉醒！", Color("#ffd166"), 1.45)
		EventBus.request_hit_stop.emit(0.04)
		EventBus.request_screen_shake.emit(8.0, 0.22)
		AudioMgr.play_sfx("victory", -2.0)


func _on_stats_changed() -> void:
	if not is_inside_tree():
		return
	if not is_evolved and _should_be_evolved():
		is_evolved = true
		_apply_hero_visual_form(true)
	_sync_orbit_runes()


func _on_spell_cast(spell_data: Dictionary, _tier_data: Dictionary, _origin: Vector2, target_pos: Vector2) -> void:
	if is_dead or not is_inside_tree():
		return
	var to_target := target_pos - global_position
	if to_target.length_squared() > 9.0:
		cast_facing_dir = to_target.normalized()
		cast_facing_timer = 0.30
		if absf(to_target.x) > 8.0 and not is_dashing:
			facing_left = to_target.x < 0.0
	last_cast_pattern = str(spell_data.get("pattern", "melee_arc"))
	cast_anim_nonce += 1
	_attack_anim_timer = 0.36
	if sprite and sprite.sprite_frames:
		var use_cast := (
			last_cast_pattern != "melee_arc"
			and last_cast_pattern != "self_aoe"
			and sprite.sprite_frames.has_animation("cast")
		)
		var anim_to_play := "cast" if use_cast else "attack"
		if sprite.sprite_frames.has_animation(anim_to_play):
			sprite.speed_scale = 2.45
			sprite.frame = 0
			sprite.play(anim_to_play)


## 仅在法术槽位发生变化时重建环绕印记节点，避免拾取灵珠/受击时反复销毁重建
func _sync_orbit_runes() -> void:
	var sig := GameState.inventory.build_signature()
	if sig == _orbit_signature:
		return
	_orbit_signature = sig

	for s in _orbit_sprites:
		if is_instance_valid(s):
			s.queue_free()
	_orbit_sprites.clear()
	_orbit_colors.clear()
	_orbit_tiers.clear()

	for slot in GameState.spell_slots:
		var sp := DataDB.get_spell(slot.id)
		var tex := SpriteLoader.get_texture(str(sp.get("icon", "")))
		var orb_sp := Sprite2D.new()
		orb_sp.texture = tex
		orb_sp.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		var sc := 0.44 + float(slot.tier - 1) * 0.06
		orb_sp.scale = Vector2(sc, sc)
		orb_sp.modulate = Color(1.35, 1.35, 1.35, 0.92) if slot.tier >= 4 else Color(1.12, 1.12, 1.12, 0.85)
		add_child(orb_sp)
		_orbit_sprites.append(orb_sp)
		_orbit_colors.append(DataDB.get_faction_color(str(sp.get("faction", "lyonar"))))
		_orbit_tiers.append(slot.tier)


func _physics_process(delta: float) -> void:
	if is_dead:
		return

	var is_frenzy := GameState.buffs.is_active(TempBuffState.FRENZY)
	_orbit_time += delta * (2.2 if is_frenzy else 1.45)
	GameState.tick_temp_buffs(delta)

	if _attack_anim_timer > 0.0:
		_attack_anim_timer = maxf(0.0, _attack_anim_timer - delta)
	if cast_facing_timer > 0.0:
		cast_facing_timer = maxf(0.0, cast_facing_timer - delta)
	_tick_dash_recharge(delta)

	if dash_ready_pulse > 0.0:
		dash_ready_pulse = maxf(0.0, dash_ready_pulse - delta)
	if dash_buffer_timer > 0.0:
		dash_buffer_timer = maxf(0.0, dash_buffer_timer - delta)
	if invuln_timer > 0.0:
		invuln_timer = maxf(0.0, invuln_timer - delta)
	if dash_iframe_timer > 0.0:
		dash_iframe_timer = maxf(0.0, dash_iframe_timer - delta)
	if _perfect_dodge_cd > 0.0:
		_perfect_dodge_cd = maxf(0.0, _perfect_dodge_cd - delta)
	if hit_flash_timer > 0.0:
		hit_flash_timer = maxf(0.0, hit_flash_timer - delta)

	_tick_movement_and_dash(delta, is_frenzy)
	_tick_360_facing(delta)
	_update_orbit_positions()
	_update_visuals(is_frenzy)
	if is_visible_in_tree():
		queue_redraw()


func _tick_dash_recharge(delta: float) -> void:
	if dash_charges >= max_dash_charges:
		return
	var charge_cd := GameState.get_dash_cooldown()
	dash_recharge_timer += delta
	if dash_recharge_timer >= charge_cd:
		dash_recharge_timer -= charge_cd
		dash_charges += 1
		if dash_charges >= max_dash_charges:
			dash_recharge_timer = 0.0
		dash_ready_pulse = 0.36
		AudioMgr.play_sfx("ui_hover", -5.0, 0.06)
		EventBus.dash_charge_ready.emit(dash_charges, max_dash_charges)


func _tick_movement_and_dash(delta: float, is_frenzy: bool) -> void:
	var input_vec := Vector2(
		Input.get_action_strength("move_right") - Input.get_action_strength("move_left"),
		Input.get_action_strength("move_down") - Input.get_action_strength("move_up")
	)
	if input_vec.length_squared() > 1.0:
		input_vec = input_vec.normalized()

	if Input.is_action_just_pressed("ultimate") and GameState.can_cast_ultimate():
		trigger_ultimate()

	if Input.is_action_just_pressed("dash"):
		dash_buffer_timer = DASH_BUFFER_WINDOW

	var free_dash := GameState.buffs.is_active(TempBuffState.ULT_SHADOW_DANCE)
	if dash_buffer_timer > 0.0 and (dash_charges > 0 or free_dash) and not is_dashing:
		dash_buffer_timer = 0.0
		_start_dash(input_vec, free_dash)

	var speed := GameState.get_move_speed(standing_on_creep) * (1.18 if is_frenzy else 1.0) * (1.22 if free_dash else 1.0)
	if is_dashing:
		dash_timer -= delta
		position += dash_dir * speed * 3.2 * delta
		if dash_timer <= 0.0:
			is_dashing = false
			EventBus.request_spawn_micro_fx.emit("pfx_dash_burst", global_position, 0.95, 0.0, Color(1.05, 1.22, 1.38, 0.90))
			EventBus.player_dashed.emit(dash_start_pos, global_position)
	else:
		_move_vec = input_vec
		position += input_vec * speed * delta

	position.x = clampf(position.x, arena_rect.position.x + ARENA_MARGIN, arena_rect.end.x - ARENA_MARGIN)
	position.y = clampf(position.y, arena_rect.position.y + ARENA_MARGIN, arena_rect.end.y - ARENA_MARGIN)


func _update_orbit_positions() -> void:
	var n := _orbit_sprites.size()
	if n == 0:
		return
	var rx := 68.0
	var ry := 34.0
	for i in range(n):
		var s := _orbit_sprites[i]
		if not is_instance_valid(s):
			continue
		var ang := _orbit_time + float(i) * (TAU / float(n))
		s.position = Vector2(cos(ang) * rx, sin(ang) * ry - 30.0)
		s.z_index = 2 if sin(ang) > 0.0 else -2


func _start_dash(input_vec: Vector2, free_dash: bool = false) -> void:
	if not free_dash:
		dash_charges = maxi(0, dash_charges - 1)
	is_dashing = true
	dash_timer = 0.13 if free_dash else 0.165
	invuln_timer = maxf(invuln_timer, 0.25)
	dash_iframe_timer = 0.25
	dash_start_pos = global_position
	if input_vec.length_squared() > 0.01:
		dash_dir = input_vec.normalized()
	elif facing_dir_2d.length_squared() > 0.01:
		dash_dir = facing_dir_2d.normalized()
	else:
		dash_dir = Vector2.LEFT if facing_left else Vector2.RIGHT
	if absf(dash_dir.x) > 0.08:
		facing_left = dash_dir.x < 0.0
	facing_dir_2d = dash_dir
	visual_yaw = StageCoords.dir_to_yaw(dash_dir)
	EventBus.request_spawn_fx.emit("pfx_dash_burst", dash_start_pos, 1.12, 0.0, Color(1.05, 1.25, 1.42, 0.95))
	EventBus.request_spawn_fx.emit("pfx_dash_haste", dash_start_pos + dash_dir * 26.0, 1.15, dash_dir.angle(), Color(1.12, 1.28, 1.48, 0.96))
	AudioMgr.play_sfx("slash", -5.0, 0.15)


func trigger_ultimate() -> bool:
	if is_dead or not GameState.consume_ultimate():
		return false
	invuln_timer = maxf(invuln_timer, 0.60)
	EventBus.ultimate_activated.emit(GameState.hero_id, global_position)
	return true


## 极限冲刺无敌帧内擦弹/穿攻击判定触发精准闪避奖励
func try_trigger_perfect_dodge(threat_pos: Vector2) -> bool:
	if is_dead or dash_iframe_timer <= 0.0 or _perfect_dodge_cd > 0.0:
		return false
	_perfect_dodge_cd = 0.85 if GameState.has_rule("dodge_mirror_burst") else 1.20
	GameState.perfect_dodges += 1
	GameState.add_ultimate_energy(14.0)

	# 成就神器【镜影残羽】：精准闪避爆发 4 道必暴穿透影刃
	if GameState.has_rule("dodge_mirror_burst"):
		var b_dmg := (38.0 + GameState.wave * 9.0) * GameState.get_damage_mult() * GameState.get_crit_dmg()
		for k in range(4):
			var spec := ProjectileSpec.make_player(
				global_position, Vector2.RIGHT.rotated(k * (PI * 0.5) + PI * 0.25),
				780.0, b_dmg, true, "songhai", ["artifact", "perfect_dodge", "src:perfect_dodge"],
				3 + GameState.get_bonus_pierce(), "fx_f2_phoenixfire", 1.15, 22.0, Color(0.85, 1.85, 2.2)
			)
			EventBus.request_spawn_projectile.emit(spec)

	# 立即返还 50% 冲刺充能（满额则直接回 1 层）
	var cd := GameState.get_dash_cooldown()
	if dash_charges < max_dash_charges:
		dash_recharge_timer += cd * 0.50
		if dash_recharge_timer >= cd:
			dash_recharge_timer -= cd
			dash_charges = mini(max_dash_charges, dash_charges + 1)
			if dash_charges >= max_dash_charges:
				dash_recharge_timer = 0.0
			dash_ready_pulse = 0.42
			EventBus.dash_charge_ready.emit(dash_charges, max_dash_charges)

	var fac := str(hero_data.get("faction", "lyonar"))
	var dmg := (28.0 + GameState.wave * 6.0) * GameState.get_damage_mult()
	EventBus.request_aoe_damage.emit(
		global_position,
		155.0 * GameState.get_area_mult(),
		dmg,
		fac,
		["perfect_dodge", "src:perfect_dodge"],
		220.0,
		1 if fac == "vanar" else 0,
		0.35
	)
	EventBus.request_spawn_fx.emit("pfx_dash_burst", global_position, 1.55, 0.0, Color(0.75, 1.65, 2.0, 0.95))
	EventBus.request_spawn_sparks.emit(threat_pos, Color(0.65, 1.65, 2.0), 12, 260.0)
	EventBus.request_floating_text.emit(global_position, "✦ 精准闪避！+能量", Color("#7de8ff"), 1.32)
	EventBus.request_hit_stop.emit(0.042)
	EventBus.request_screen_shake.emit(6.5, 0.14)
	AudioMgr.play_sfx("gold", 0.5, 0.10)
	EventBus.perfect_dodge_triggered.emit(global_position)
	EventBus.stats_changed.emit()
	return true


func _tick_360_facing(delta: float) -> void:
	if is_dashing:
		facing_dir_2d = dash_dir
		visual_yaw = lerp_angle(visual_yaw, StageCoords.dir_to_yaw(dash_dir), minf(1.0, 26.0 * delta))
		return
	if _move_vec.length_squared() > 0.015:
		facing_dir_2d = _move_vec.normalized()
	var target_dir := cast_facing_dir if (cast_facing_timer > 0.0 and cast_facing_dir.length_squared() > 0.01) else facing_dir_2d
	var turn_speed := 24.0 if cast_facing_timer > 0.0 else 16.0
	visual_yaw = lerp_angle(visual_yaw, StageCoords.dir_to_yaw(target_dir), minf(1.0, turn_speed * delta))


func _update_visuals(is_frenzy: bool) -> void:
	if sprite == null:
		return
	if absf(_move_vec.x) > 0.05 and cast_facing_timer <= 0.0:
		facing_left = _move_vec.x < 0.0
	sprite.flip_h = facing_left

	if _attack_anim_timer <= 0.0:
		var moving := _move_vec.length_squared() > 0.02 or is_dashing
		var target_anim := "run" if moving else "idle"
		sprite.speed_scale = (1.55 if is_frenzy else 1.32) if moving else 1.0
		if sprite.animation != target_anim and sprite.sprite_frames.has_animation(target_anim):
			sprite.play(target_anim)

	if _outline_mat != null:
		_outline_mat.set_shader_parameter("flash", 1.0 if hit_flash_timer > 0.0 else 0.0)

	if is_dashing:
		sprite.modulate = Color(1.45, 1.45, 1.9, 0.88)
	elif invuln_timer > 0.0:
		var blink := 0.55 if int(Time.get_ticks_msec() / 60) % 2 == 0 else 1.0
		sprite.modulate = Color(1.0, 1.0, 1.0, blink)
	elif is_frenzy:
		sprite.modulate = Color(1.3, 1.15, 0.95, 1.0)
	else:
		sprite.modulate = Color.WHITE


func take_damage(raw_damage: float) -> void:
	if is_dead:
		return
	if dash_iframe_timer > 0.0:
		try_trigger_perfect_dodge(global_position)
		return
	if invuln_timer > 0.0:
		return
	var mitigated := maxf(1.0, raw_damage - GameState.get_armor())
	var had_shield := GameState.shield > 0.0
	var absorbed := minf(GameState.shield, mitigated)
	GameState.shield = maxf(0.0, GameState.shield - absorbed)
	var hp_lost := mitigated - absorbed
	GameState.hp = maxf(0.0, GameState.hp - hp_lost)

	invuln_timer = 0.55
	hit_flash_timer = 0.14
	AudioMgr.play_sfx("player_hit", -2.0)
	EventBus.request_screen_shake.emit(9.5, 0.18)
	EventBus.request_spawn_sparks.emit(global_position + Vector2(0, -28), Color(1.8, 0.45, 0.45), 10, 240.0)
	EventBus.player_damaged.emit(mitigated, absorbed, hp_lost)

	if absorbed > 0.0:
		EventBus.request_spawn_fx.emit("pfx_shield_block", global_position, 1.15, 0.0, Color(1.5, 1.35, 0.72, 0.95))
		EventBus.shield_absorbed_hit.emit(absorbed, global_position)
		EventBus.request_floating_text.emit(global_position + Vector2(0, -76), "-%d 盾" % int(round(absorbed)), Color("#7fd8ff"), 1.05)
	if hp_lost > 0.0:
		EventBus.request_floating_text.emit(global_position + Vector2(0, -56), "-%d" % int(round(hp_lost)), Color("#ff5a5f"), 1.25)
	if had_shield and GameState.shield <= 0.0:
		EventBus.shield_broken.emit(global_position)

	EventBus.stats_changed.emit()

	if GameState.hp <= 0.0:
		is_dead = true
		if sprite and sprite.sprite_frames.has_animation("death"):
			sprite.play("death")
		EventBus.player_died.emit()


func get_dash_recharge_ratio() -> float:
	if dash_charges >= max_dash_charges:
		return 1.0
	var cd := GameState.get_dash_cooldown()
	if cd <= 0.01:
		return 1.0
	return clampf(dash_recharge_timer / cd, 0.0, 1.0)


func _draw() -> void:
	# 脚底软阴影
	draw_set_transform(Vector2(0, 4), 0.0, Vector2(1.0, 0.45))
	draw_circle(Vector2.ZERO, 38.0, Color(0, 0, 0, 0.55))
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)

	# 阵营光环与二阶觉醒外环
	var ring_col := Color(_faction_color.r * 1.45, _faction_color.g * 1.45, _faction_color.b * 1.45, 0.92)
	draw_arc(Vector2(0, 4), 38.0, 0.0, TAU, 42, ring_col, 2.8)
	if is_evolved:
		draw_arc(Vector2(0, 4), 44.0, _orbit_time, _orbit_time + PI * 1.5, 36, Color(1.7, 1.45, 0.6, 0.72), 2.0)

	# 环绕法术印记底座光晕
	for i in range(_orbit_sprites.size()):
		var s := _orbit_sprites[i]
		if not is_instance_valid(s):
			continue
		var c := _orbit_colors[i]
		var tier := _orbit_tiers[i]
		var r := 18.0 if tier >= 5 else (15.0 if tier >= 4 else 12.0)
		var glow_c := (
			Color(1.95, 0.75, 1.95, 0.72) if tier >= 5
			else (Color(1.85, 1.5, 0.45, 0.55) if tier >= 4 else Color(c.r * 1.25, c.g * 1.25, c.b * 1.25, 0.42))
		)
		draw_circle(s.position, r, Color(c.r * 0.25, c.g * 0.25, c.b * 0.25, 0.58))
		draw_arc(s.position, r, 0.0, TAU, 20, glow_c, 2.6 if tier >= 5 else (2.0 if tier >= 4 else 1.5))
		if tier >= 5:
			draw_arc(s.position, r + 4.0, _orbit_time * 2.5, _orbit_time * 2.5 + PI * 1.2, 16, Color(1.95, 1.65, 0.75, 0.8), 1.6)

	if GameState.shield > 0.0:
		draw_arc(Vector2(0, -34), 54.0, 0.0, TAU, 40, Color(1.5, 1.3, 0.55, 0.65), 2.5)

	if dash_ready_pulse > 0.0:
		var t := 1.0 - (dash_ready_pulse / 0.36)
		var r := lerpf(38.0, 78.0, t)
		draw_arc(Vector2(0, 4), r, 0.0, TAU, 36, Color(0.75, 1.65, 2.0, (1.0 - t) * 0.85), 3.0)

	# 脚底双充能冲刺条
	var pip_w := 18.0
	var pip_h := 5.0
	var gap := 6.0
	var total_w := max_dash_charges * pip_w + (max_dash_charges - 1) * gap
	var start_x := -total_w * 0.5
	var y_pos := 24.0
	for i in range(max_dash_charges):
		var rx := start_x + i * (pip_w + gap)
		draw_rect(Rect2(rx - 1, y_pos - 1, pip_w + 2, pip_h + 2), Color(0.05, 0.07, 0.12, 0.85))
		if i < dash_charges:
			draw_rect(Rect2(rx, y_pos, pip_w, pip_h), Color(0.55, 1.45, 1.8, 0.95))
		elif i == dash_charges:
			var fill := get_dash_recharge_ratio()
			draw_rect(Rect2(rx, y_pos, pip_w * fill, pip_h), Color(0.38, 0.72, 0.92, 0.75))
