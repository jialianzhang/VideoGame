class_name BossSolarisBehavior
extends EnemyBehavior

## 耀阳裁决官 · 索尔菲斯特（圣光金殿 · 第 5 波轮换中阶 Boss / 无尽双 Boss）
## 技能组：十字圣光长廊激光（地面双线预警）、天降圣矛阵、圣盾冲锋环爆；50% HP 进二阶段解锁八向交叉裁决。

const CORRIDOR_WINDUP := 0.85
const CORRIDOR_WIDTH := 76.0
const CORRIDOR_LEN := 880.0
const NOVA_WINDUP := 0.78
const NOVA_RADIUS := 215.0

var _state: String = "chase"
var _state_timer: float = 0.0
var _corridor_angles: Array[float] = []
var _spear_rings: Array[Dictionary] = []
var _phase2_announced: bool = false


func tick_hazards(enemy: Node2D, delta: float) -> void:
	for i in range(_spear_rings.size() - 1, -1, -1):
		_spear_rings[i]["timer"] = float(_spear_rings[i]["timer"]) - delta
		if float(_spear_rings[i]["timer"]) <= 0.0:
			var ring := _spear_rings[i]
			_spear_rings.remove_at(i)
			EventBus.request_spawn_fx.emit("pfx_mythic_smite", ring["pos"], 1.35, 0.0, Color(1.65, 1.42, 0.72))
			EventBus.request_spawn_ground_scar.emit(ring["pos"], "holy", float(ring["radius"]) * 0.9, Color(1.0, 0.88, 0.52, 0.65))
			AudioMgr.play_sfx("holy", 0.5)
			if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
				if enemy.target_player.global_position.distance_to(ring["pos"]) <= float(ring["radius"]):
					enemy.target_player.take_damage(enemy.contact_damage * 1.15)


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var enraged: bool = enemy.hp < enemy.max_hp * 0.5
	if enraged and not _phase2_announced:
		_phase2_announced = true
		enemy.add_enemy_shield(enemy.max_hp * 0.14)
		EventBus.boss_phase_changed.emit(enemy, 2, "boss_solaris")
		EventBus.request_spawn_ground_scar.emit(enemy.global_position, "holy", 230.0, Color(1.0, 0.86, 0.48, 0.72))
		EventBus.request_floating_text.emit(enemy.global_position, "★ 耀阳审判 · 交叉裁决启动！", Color("#ffd166"), 1.48)
		EventBus.request_screen_shake.emit(11.0, 0.25)
		AudioMgr.play_sfx("victory", -2.0)

	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05 and _state == "chase":
		enemy.sprite.flip_h = dir.x < 0.0

	match _state:
		"telegraph_corridor":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_corridor_lasers(enemy)
				_state = "chase"
				ai_timer = 1.95 if enraged else 2.55
			return
		"telegraph_nova":
			_state_timer -= delta
			if _state_timer <= 0.0:
				_execute_holy_nova(enemy, enraged)
				_state = "chase"
				ai_timer = 2.00 if enraged else 2.55
			return

	enemy.position += dir * enemy.move_speed * (1.18 if enraged else 1.0) * spd_mult * delta
	ai_timer -= delta
	if ai_timer <= 0.0:
		var roll := randf()
		if roll < 0.44:
			_state = "telegraph_corridor"
			_state_timer = CORRIDOR_WINDUP
			var base_a := 0.0 if (not enraged or randf() < 0.5) else PI * 0.25
			_corridor_angles = [base_a, base_a + PI * 0.5]
			if enraged:
				_corridor_angles.append(base_a + PI * 0.25)
			if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
				enemy.sprite.play("attack")
		elif roll < 0.74:
			_state = "telegraph_nova"
			_state_timer = NOVA_WINDUP
			enemy.add_enemy_shield(enemy.max_hp * 0.07)
			if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
				enemy.sprite.play("attack")
		else:
			_queue_spear_rings(enemy, enraged)
			ai_timer = 1.95 if enraged else 2.45


func _execute_corridor_lasers(enemy: Node2D) -> void:
	var origin: Vector2 = enemy.global_position
	var hit_player := false
	for ang in _corridor_angles:
		var d := Vector2.RIGHT.rotated(ang)
		var p_a := origin - d * (CORRIDOR_LEN * 0.5)
		var p_b := origin + d * (CORRIDOR_LEN * 0.5)
		EventBus.request_spawn_beam_fx.emit(p_a, p_b, CORRIDOR_WIDTH, Color(2.2, 1.55, 0.35, 1.0), 0.36)
		if not hit_player and is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
			var ppos: Vector2 = enemy.target_player.global_position
			var proj := (ppos - p_a).dot(d)
			if proj >= 0.0 and proj <= CORRIDOR_LEN:
				var closest := p_a + d * proj
				if closest.distance_to(ppos) <= CORRIDOR_WIDTH * 0.5 + 18.0:
					hit_player = true
	if hit_player:
		enemy.target_player.take_damage(enemy.contact_damage * 1.25)
	AudioMgr.play_sfx("holy", 1.5)
	EventBus.request_screen_shake.emit(10.0, 0.22)


func _execute_holy_nova(enemy: Node2D, enraged: bool) -> void:
	EventBus.request_spawn_fx.emit("fx_f1_sunbloom", enemy.global_position, 2.2, 0.0, Color(1.75, 1.48, 0.65))
	AudioMgr.play_sfx("explosion", -1.5)
	EventBus.request_screen_shake.emit(9.5, 0.20)
	if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
		if enemy.global_position.distance_to(enemy.target_player.global_position) <= NOVA_RADIUS:
			enemy.target_player.take_damage(enemy.contact_damage * 1.15)
	var cnt := 10 if enraged else 8
	for i in range(cnt):
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position,
			Vector2.RIGHT.rotated(i * (TAU / float(cnt))),
			350.0,
			enemy.contact_damage * 0.85,
			Color(2.1, 1.38, 0.25),
			11.0
		)
		EventBus.request_spawn_projectile.emit(spec)


func _queue_spear_rings(enemy: Node2D, enraged: bool) -> void:
	var rings := 5 if enraged else 3
	var rect: Rect2 = enemy.arena_rect
	for i in range(rings):
		var off := Vector2(randf_range(-260.0, 260.0), randf_range(-190.0, 190.0))
		var p: Vector2 = enemy.target_player.global_position + (Vector2.ZERO if i == 0 else off)
		p.x = clampf(p.x, rect.position.x + 80.0, rect.end.x - 80.0)
		p.y = clampf(p.y, rect.position.y + 80.0, rect.end.y - 80.0)
		_spear_rings.append({"pos": p, "timer": 0.98, "radius": 92.0})


func on_death(_enemy: Node2D) -> void:
	_spear_rings.clear()
	_state = "chase"


func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for ring in _spear_rings:
		specs.append({
			"kind": "circle",
			"pos": ring["pos"],
			"radius": float(ring["radius"]),
			"progress": clampf(1.0 - float(ring["timer"]) / 0.98, 0.0, 1.0),
			"color": Color(2.2, 0.52, 0.18, 0.95),
		})
	if _state == "telegraph_corridor":
		var prog := clampf(1.0 - _state_timer / CORRIDOR_WINDUP, 0.0, 1.0)
		for ang in _corridor_angles:
			var d := Vector2.RIGHT.rotated(ang)
			specs.append({
				"kind": "dash_line",
				"from": enemy.global_position - d * (CORRIDOR_LEN * 0.5),
				"to": enemy.global_position + d * (CORRIDOR_LEN * 0.5),
				"width": CORRIDOR_WIDTH,
				"progress": prog,
				"color": Color(2.3, 0.45, 0.15, 0.96),
			})
	elif _state == "telegraph_nova":
		specs.append({
			"kind": "circle",
			"pos": enemy.global_position,
			"radius": NOVA_RADIUS,
			"progress": clampf(1.0 - _state_timer / NOVA_WINDUP, 0.0, 1.0),
			"color": Color(2.2, 0.36, 0.20, 0.96),
		})
	return specs
