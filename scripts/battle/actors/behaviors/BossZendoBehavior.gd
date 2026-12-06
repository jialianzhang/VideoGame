class_name BossZendoBehavior
extends EnemyBehavior

## 影刃剑圣 · 禅道（第 5 波 / 无尽双 Boss）专属状态机与瞬移斩预警绘制

var _state: String = "chase"
var _state_timer: float = 0.0
var _telegraph_pos: Vector2 = Vector2.ZERO


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05 and _state == "chase":
		enemy.sprite.flip_h = dir.x < 0.0

	match _state:
		"chase":
			enemy.position += dir * enemy.move_speed * spd_mult * delta
			ai_timer -= delta
			if ai_timer <= 0.0:
				_begin_dash_telegraph(enemy, dir)
		"telegraph_dash":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_blink_slash(enemy)


func _begin_dash_telegraph(enemy: Node2D, dir: Vector2) -> void:
	_state = "telegraph_dash"
	_state_timer = 0.72
	_telegraph_pos = enemy.global_position + dir * 400.0
	var rect: Rect2 = enemy.arena_rect
	_telegraph_pos.x = clampf(_telegraph_pos.x, rect.position.x + 50.0, rect.end.x - 50.0)
	_telegraph_pos.y = clampf(_telegraph_pos.y, rect.position.y + 50.0, rect.end.y - 50.0)
	if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
		enemy.sprite.play("attack")


func _execute_blink_slash(enemy: Node2D) -> void:
	EventBus.request_spawn_fx.emit("pfx_dash_burst", enemy.global_position, 1.55, 0.0, Color(1.5, 0.65, 0.7))
	EventBus.request_spawn_fx.emit("fx_f2_bbs_blink", enemy.global_position, 1.4, 0.0, Color(1.65, 0.55, 0.55))
	enemy.position = _telegraph_pos
	EventBus.request_spawn_fx.emit("fx_crossslash", enemy.global_position, 2.0, 0.0, Color(1.5, 0.85, 0.85))
	AudioMgr.play_sfx("slash", 2.0)
	EventBus.request_screen_shake.emit(8.5, 0.18)

	if enemy.global_position.distance_to(enemy.target_player.global_position) < 135.0:
		enemy.target_player.take_damage(enemy.contact_damage * 1.25)

	for i in range(8):
		var ang := i * (TAU / 8.0)
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position + Vector2(0, -24),
			Vector2.RIGHT.rotated(ang),
			350.0,
			enemy.contact_damage * 0.85,
			Color(1.9, 0.35, 0.5),
			11.0
		)
		EventBus.request_spawn_projectile.emit(spec)

	_state = "chase"
	ai_timer = 2.55
	if enemy.sprite and enemy.sprite.sprite_frames.has_animation("run"):
		enemy.sprite.play("run")


func draw_telegraphs(enemy: Node2D) -> void:
	if _state != "telegraph_dash":
		return
	var local_end := enemy.to_local(_telegraph_pos)
	enemy.draw_line(Vector2.ZERO, local_end, Color(1.8, 0.25, 0.3, 0.9), 5.0)
	enemy.draw_arc(local_end, 58.0, 0.0, TAU, 32, Color(1.9, 0.3, 0.35, 0.95), 3.0)


func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
	if _state != "telegraph_dash":
		return []
	return [{
		"kind": "dash_line",
		"from": enemy.global_position,
		"to": _telegraph_pos,
		"radius": 68.0,
		"progress": clampf(1.0 - _state_timer / 0.72, 0.0, 1.0),
		"color": Color(2.1, 0.28, 0.36, 0.96),
	}]
