class_name BossJuggernautBehavior
extends EnemyBehavior

## 冰原巨像 · 凛冬霸主（第 10 波 / 无尽双 Boss）专属状态机与冰环爆破预警

var _ice_rings: Array[Dictionary] = []


func tick_hazards(enemy: Node2D, delta: float) -> void:
	for i in range(_ice_rings.size() - 1, -1, -1):
		_ice_rings[i]["timer"] = float(_ice_rings[i]["timer"]) - delta
		if float(_ice_rings[i]["timer"]) <= 0.0:
			var ring := _ice_rings[i]
			_ice_rings.remove_at(i)
			EventBus.request_spawn_fx.emit("pfx_boss_ice_burst", ring["pos"], 1.18, 0.0, Color(1.1, 1.35, 1.55))
			AudioMgr.play_sfx("frost", 0.0)
			if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
				if enemy.target_player.global_position.distance_to(ring["pos"]) <= float(ring["radius"]):
					enemy.target_player.take_damage(enemy.contact_damage * 1.1)


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var enraged: bool = enemy.hp < enemy.max_hp * 0.5
	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05:
		enemy.sprite.flip_h = dir.x < 0.0

	var chase_spd: float = enemy.move_speed * (1.28 if enraged else 1.0) * spd_mult
	enemy.position += dir * chase_spd * delta

	ai_timer -= delta
	if ai_timer <= 0.0:
		ai_timer = 1.95 if enraged else 2.55
		var roll := randf()
		if roll < 0.45:
			_cast_frost_fan(enemy, dir, enraged)
		elif roll < 0.78:
			_cast_frost_nova(enemy)
		else:
			_queue_ice_rings(enemy, enraged)


func _cast_frost_fan(enemy: Node2D, dir: Vector2, enraged: bool) -> void:
	var count := 7 if enraged else 5
	var spread := 1.08
	for i in range(count):
		var t := float(i) / float(count - 1) - 0.5
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position + Vector2(0, -30),
			dir.rotated(t * spread),
			360.0,
			enemy.contact_damage * 0.85,
			Color(0.55, 1.55, 2.0),
			12.0
		)
		EventBus.request_spawn_projectile.emit(spec)
	AudioMgr.play_sfx("frost", 1.5)


func _cast_frost_nova(enemy: Node2D) -> void:
	EventBus.request_spawn_fx.emit("pfx_boss_ice_burst", enemy.global_position, 1.85, 0.0, Color(1.15, 1.35, 1.55))
	AudioMgr.play_sfx("explosion", -2.0)
	EventBus.request_screen_shake.emit(11.0, 0.22)
	if enemy.global_position.distance_to(enemy.target_player.global_position) < 220.0:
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


func draw_telegraphs(enemy: Node2D) -> void:
	for ring in _ice_rings:
		var lp := enemy.to_local(ring["pos"])
		var r := float(ring["radius"])
		var progress := clampf(1.0 - float(ring["timer"]) / 1.05, 0.0, 1.0)
		enemy.draw_circle(lp, r * progress, Color(0.35, 0.85, 1.15, 0.24))
		enemy.draw_arc(lp, r, 0.0, TAU, 32, Color(0.75, 1.55, 2.0, 0.95), 2.8)


func get_telegraph_specs(_enemy: Node2D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for ring in _ice_rings:
		specs.append({
			"kind": "circle",
			"pos": ring["pos"],
			"radius": float(ring["radius"]),
			"progress": clampf(1.0 - float(ring["timer"]) / 1.05, 0.0, 1.0),
			"color": Color(0.72, 1.65, 2.2, 0.95),
		})
	return specs
