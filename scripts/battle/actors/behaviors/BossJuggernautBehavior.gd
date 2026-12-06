class_name BossJuggernautBehavior
extends EnemyBehavior

## 冰原巨像 · 凛冬霸主（第 10 波 / 无尽双 Boss）专属状态机与全技能预警绘制
## 冰环爆破、近身冰霜新星、扇形冰锥均具备清晰前摇预警，保证近战构筑公平博弈。

const FROST_NOVA_RADIUS := 220.0
const NOVA_WINDUP := 0.78
const FAN_WINDUP := 0.52

var _ice_rings: Array[Dictionary] = []
var _state: String = "chase"
var _state_timer: float = 0.0
var _fan_dir: Vector2 = Vector2.RIGHT
var _phase2_announced: bool = false


func tick_hazards(enemy: Node2D, delta: float) -> void:
	for i in range(_ice_rings.size() - 1, -1, -1):
		_ice_rings[i]["timer"] = float(_ice_rings[i]["timer"]) - delta
		if float(_ice_rings[i]["timer"]) <= 0.0:
			var ring := _ice_rings[i]
			_ice_rings.remove_at(i)
			EventBus.request_spawn_fx.emit("pfx_boss_ice_burst", ring["pos"], 1.18, 0.0, Color(1.1, 1.35, 1.55))
			EventBus.request_spawn_ground_scar.emit(ring["pos"], "frost", float(ring["radius"]) * 0.88, Color(0.75, 0.94, 1.0, 0.65))
			AudioMgr.play_sfx("frost", 0.0)
			if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
				if enemy.target_player.global_position.distance_to(ring["pos"]) <= float(ring["radius"]):
					enemy.target_player.take_damage(enemy.contact_damage * 1.1)


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var enraged: bool = enemy.hp < enemy.max_hp * 0.5
	if enraged and not _phase2_announced:
		_phase2_announced = true
		EventBus.boss_phase_changed.emit(enemy, 2, "boss_borealjuggernaut")
		EventBus.request_spawn_ground_scar.emit(enemy.global_position, "frost", 240.0, Color(0.72, 0.96, 1.0, 0.72))
		EventBus.request_floating_text.emit(enemy.global_position, "★ 凛冬狂怒 · 极寒领域展开！", Color("#7de8ff"), 1.48)
		EventBus.request_screen_shake.emit(12.0, 0.28)
		AudioMgr.play_sfx("explosion", -1.0)

	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05 and _state == "chase":
		enemy.sprite.flip_h = dir.x < 0.0

	match _state:
		"telegraph_nova":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_frost_nova(enemy)
				_state = "chase"
				ai_timer = 1.90 if enraged else 2.45
			return
		"telegraph_fan":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_frost_fan(enemy, _fan_dir, enraged)
				_state = "chase"
				ai_timer = 1.85 if enraged else 2.40
			return

	var chase_spd: float = enemy.move_speed * (1.28 if enraged else 1.0) * spd_mult
	enemy.position += dir * chase_spd * delta

	ai_timer -= delta
	if ai_timer <= 0.0:
		var roll := randf()
		if roll < 0.42:
			_state = "telegraph_fan"
			_state_timer = FAN_WINDUP
			_fan_dir = dir
			if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
				enemy.sprite.play("attack")
		elif roll < 0.72:
			_state = "telegraph_nova"
			_state_timer = NOVA_WINDUP
			if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
				enemy.sprite.play("attack")
		else:
			_queue_ice_rings(enemy, enraged)
			ai_timer = 1.95 if enraged else 2.55


func _execute_frost_fan(enemy: Node2D, dir: Vector2, enraged: bool) -> void:
	var count := 7 if enraged else 5
	var spread := 1.08
	for i in range(count):
		var t := float(i) / float(count - 1) - 0.5
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position,
			dir.rotated(t * spread),
			370.0 if enraged else 355.0,
			enemy.contact_damage * 0.85,
			Color(2.0, 0.42, 0.72),
			12.0
		)
		EventBus.request_spawn_projectile.emit(spec)
	AudioMgr.play_sfx("frost", 1.5)


func _execute_frost_nova(enemy: Node2D) -> void:
	EventBus.request_spawn_fx.emit("pfx_boss_ice_burst", enemy.global_position, 1.85, 0.0, Color(1.15, 1.35, 1.55))
	AudioMgr.play_sfx("explosion", -2.0)
	EventBus.request_screen_shake.emit(11.0, 0.22)
	if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
		if enemy.global_position.distance_to(enemy.target_player.global_position) <= FROST_NOVA_RADIUS:
			enemy.target_player.take_damage(enemy.contact_damage * 1.2)


func _queue_ice_rings(enemy: Node2D, enraged: bool) -> void:
	var rings := 5 if enraged else 3
	var rect: Rect2 = enemy.arena_rect
	for i in range(rings):
		var offset := Vector2(randf_range(-280.0, 280.0), randf_range(-190.0, 190.0))
		var p: Vector2 = enemy.target_player.global_position + (Vector2.ZERO if i == 0 else offset)
		p.x = clampf(p.x, rect.position.x + 80.0, rect.end.x - 80.0)
		p.y = clampf(p.y, rect.position.y + 80.0, rect.end.y - 80.0)
		_ice_rings.append({"pos": p, "timer": 1.05, "radius": 96.0})


func on_death(_enemy: Node2D) -> void:
	_ice_rings.clear()
	_state = "chase"


func draw_telegraphs(enemy: Node2D) -> void:
	for ring in _ice_rings:
		var lp := enemy.to_local(ring["pos"])
		var r := float(ring["radius"])
		var progress := clampf(1.0 - float(ring["timer"]) / 1.05, 0.0, 1.0)
		enemy.draw_circle(lp, r * progress, Color(1.0, 0.32, 0.52, 0.24))
		enemy.draw_arc(lp, r, 0.0, TAU, 32, Color(2.0, 0.38, 0.58, 0.95), 2.8)
	if _state == "telegraph_nova":
		var prog := clampf(1.0 - _state_timer / NOVA_WINDUP, 0.0, 1.0)
		enemy.draw_circle(Vector2.ZERO, FROST_NOVA_RADIUS * prog, Color(1.0, 0.35, 0.25, 0.24))
		enemy.draw_arc(Vector2.ZERO, FROST_NOVA_RADIUS, 0.0, TAU, 36, Color(2.1, 0.35, 0.22, 0.95), 3.0)


func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for ring in _ice_rings:
		specs.append({
			"kind": "circle",
			"pos": ring["pos"],
			"radius": float(ring["radius"]),
			"progress": clampf(1.0 - float(ring["timer"]) / 1.05, 0.0, 1.0),
			"color": Color(2.2, 0.32, 0.56, 0.96),
		})
	if _state == "telegraph_nova":
		specs.append({
			"kind": "circle",
			"pos": enemy.global_position,
			"radius": FROST_NOVA_RADIUS,
			"progress": clampf(1.0 - _state_timer / NOVA_WINDUP, 0.0, 1.0),
			"color": Color(2.3, 0.38, 0.16, 0.96),
		})
	elif _state == "telegraph_fan":
		var prog := clampf(1.0 - _state_timer / FAN_WINDUP, 0.0, 1.0)
		for side in [-0.54, 0.0, 0.54]:
			var ray_dir := _fan_dir.rotated(side)
			specs.append({
				"kind": "dash_line",
				"from": enemy.global_position,
				"to": enemy.global_position + ray_dir * 380.0,
				"radius": 24.0,
				"progress": prog,
				"color": Color(2.2, 0.35, 0.62, 0.92),
			})
	return specs
