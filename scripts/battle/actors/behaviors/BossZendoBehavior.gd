class_name BossZendoBehavior
extends EnemyBehavior

## 影刃剑圣 · 禅道（第 5 波 / 无尽双 Boss）专属状态机与瞬移斩预警绘制
## 二阶段（HP < 50%）解锁影分身二连瞬移斩。

const BLINK_SLASH_RADIUS := 135.0
const TELEGRAPH_DURATION := 0.72

var _state: String = "chase"
var _state_timer: float = 0.0
var _telegraph_pos: Vector2 = Vector2.ZERO
var _combo_remaining: int = 0
var _phase2_announced: bool = false


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var enraged: bool = enemy.hp < enemy.max_hp * 0.5
	if enraged and not _phase2_announced:
		_phase2_announced = true
		EventBus.boss_phase_changed.emit(enemy, 2, "boss_shinkagezendo")
		EventBus.request_spawn_ground_scar.emit(enemy.global_position, "scorch", 210.0, Color(1.0, 0.52, 0.55, 0.70))
		EventBus.request_floating_text.emit(enemy.global_position, "★ 影刃狂怒 · 二连瞬移斩！", Color("#ff5c8a"), 1.48)
		EventBus.request_screen_shake.emit(10.0, 0.24)
		AudioMgr.play_sfx("explosion", -2.0)

	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05 and _state == "chase":
		enemy.sprite.flip_h = dir.x < 0.0

	match _state:
		"chase":
			var chase_mult := 1.18 if enraged else 1.0
			enemy.position += dir * enemy.move_speed * chase_mult * spd_mult * delta
			ai_timer -= delta
			if ai_timer <= 0.0:
				_combo_remaining = 2 if enraged else 1
				_begin_dash_telegraph(enemy, dir, enraged)
		"telegraph_dash":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_blink_slash(enemy, enraged)


func _begin_dash_telegraph(enemy: Node2D, dir: Vector2, enraged: bool) -> void:
	_state = "telegraph_dash"
	_state_timer = 0.58 if (enraged and _combo_remaining == 1) else TELEGRAPH_DURATION
	var dash_len := 420.0 if enraged else 400.0
	_telegraph_pos = enemy.global_position + dir * dash_len
	var rect: Rect2 = enemy.arena_rect
	_telegraph_pos.x = clampf(_telegraph_pos.x, rect.position.x + 60.0, rect.end.x - 60.0)
	_telegraph_pos.y = clampf(_telegraph_pos.y, rect.position.y + 60.0, rect.end.y - 60.0)
	if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
		enemy.sprite.play("attack")


func _execute_blink_slash(enemy: Node2D, enraged: bool) -> void:
	EventBus.request_spawn_fx.emit("pfx_dash_burst", enemy.global_position, 1.55, 0.0, Color(1.5, 0.65, 0.7))
	EventBus.request_spawn_fx.emit("fx_f2_bbs_blink", enemy.global_position, 1.4, 0.0, Color(1.65, 0.55, 0.55))
	enemy.position = _telegraph_pos
	EventBus.request_spawn_fx.emit("fx_crossslash", enemy.global_position, 2.0, 0.0, Color(1.5, 0.85, 0.85))
	EventBus.request_spawn_ground_scar.emit(enemy.global_position, "scorch", BLINK_SLASH_RADIUS, Color(0.95, 0.52, 0.55, 0.62))
	AudioMgr.play_sfx("slash", 2.0)
	EventBus.request_screen_shake.emit(8.5, 0.18)

	if enemy.global_position.distance_to(enemy.target_player.global_position) <= BLINK_SLASH_RADIUS:
		enemy.target_player.take_damage(enemy.contact_damage * 1.25)

	var bullet_cnt := 10 if enraged else 8
	for i in range(bullet_cnt):
		var ang := i * (TAU / float(bullet_cnt))
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position,
			Vector2.RIGHT.rotated(ang),
			365.0 if enraged else 350.0,
			enemy.contact_damage * 0.85,
			Color(1.9, 0.35, 0.5),
			11.0
		)
		EventBus.request_spawn_projectile.emit(spec)

	_combo_remaining -= 1
	if _combo_remaining > 0 and is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
		var next_dir: Vector2 = (enemy.target_player.global_position - enemy.global_position).normalized()
		if next_dir.length_squared() < 0.01:
			next_dir = Vector2.RIGHT
		_begin_dash_telegraph(enemy, next_dir, enraged)
		return

	_state = "chase"
	ai_timer = 2.05 if enraged else 2.55
	if enemy.sprite and enemy.sprite.sprite_frames.has_animation("run"):
		enemy.sprite.play("run")


func draw_telegraphs(enemy: Node2D) -> void:
	if _state != "telegraph_dash":
		return
	var local_end := enemy.to_local(_telegraph_pos)
	enemy.draw_line(Vector2.ZERO, local_end, Color(1.8, 0.25, 0.3, 0.9), 5.0)
	enemy.draw_arc(local_end, BLINK_SLASH_RADIUS, 0.0, TAU, 36, Color(1.9, 0.3, 0.35, 0.95), 3.0)


func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
	if _state != "telegraph_dash":
		return []
	var prog := clampf(1.0 - _state_timer / TELEGRAPH_DURATION, 0.0, 1.0)
	return [
		{
			"kind": "dash_line",
			"from": enemy.global_position,
			"to": _telegraph_pos,
			"radius": BLINK_SLASH_RADIUS,
			"progress": prog,
			"color": Color(2.2, 0.36, 0.14, 0.96),
		},
		{
			"kind": "circle",
			"pos": _telegraph_pos,
			"radius": BLINK_SLASH_RADIUS,
			"progress": prog,
			"color": Color(2.2, 0.25, 0.42, 0.96),
		},
	]
