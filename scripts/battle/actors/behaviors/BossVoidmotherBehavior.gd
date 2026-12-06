class_name BossVoidmotherBehavior
extends EnemyBehavior

## 虚空母巢主宰 · 暗影领主（暗影深渊 · 第 10 波轮换终阶 Boss / 无尽双 Boss）
## 技能组：虚空爆虫潮召唤、深渊腐蚀裂隙爆破、引力坍缩奇点（持续拉扯 + 260px 终结爆破 + 12 向螺旋弹幕）。

const SINGULARITY_WINDUP := 0.98
const SINGULARITY_RADIUS := 255.0

var _state: String = "chase"
var _state_timer: float = 0.0
var _void_rings: Array[Dictionary] = []
var _phase2_announced: bool = false


func tick_hazards(enemy: Node2D, delta: float) -> void:
	for i in range(_void_rings.size() - 1, -1, -1):
		_void_rings[i]["timer"] = float(_void_rings[i]["timer"]) - delta
		if float(_void_rings[i]["timer"]) <= 0.0:
			var ring := _void_rings[i]
			_void_rings.remove_at(i)
			EventBus.request_spawn_fx.emit("fx_f4_shadownova", ring["pos"], 1.55, 0.0, Color(1.55, 0.45, 2.0))
			AudioMgr.play_sfx("shadow", 0.5)
			if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
				if enemy.target_player.global_position.distance_to(ring["pos"]) <= float(ring["radius"]):
					enemy.target_player.take_damage(enemy.contact_damage * 1.15)


func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
	var enraged: bool = enemy.hp < enemy.max_hp * 0.5
	if enraged and not _phase2_announced:
		_phase2_announced = true
		EventBus.boss_phase_changed.emit(enemy, 2, "boss_voidmother")
		EventBus.request_spawn_ground_scar.emit(enemy.global_position, "void", 240.0, Color(0.88, 0.52, 1.0, 0.72))
		EventBus.request_floating_text.emit(enemy.global_position, "★ 虚空母巢苏醒 · 吞噬坍缩！", Color("#d691ff"), 1.50)
		EventBus.request_screen_shake.emit(13.0, 0.30)
		AudioMgr.play_sfx("explosion", -1.0)

	var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
	var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
	if enemy.sprite and absf(dir.x) > 0.05 and _state == "chase":
		enemy.sprite.flip_h = dir.x < 0.0

	if _state == "telegraph_singularity":
		_state_timer -= delta
		# 温和引力拉扯玩家（可通过冲刺或反向走位逃出爆破圈）
		if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead and not enemy.target_player.is_dashing:
			var p_to_b: Vector2 = enemy.global_position - enemy.target_player.global_position
			var dist := p_to_b.length()
			if dist > 45.0 and dist < 560.0:
				enemy.target_player.position += (p_to_b / dist) * (135.0 if enraged else 105.0) * delta
		if _state_timer <= 0.0:
			_execute_singularity(enemy, enraged)
			_state = "chase"
			ai_timer = 2.05 if enraged else 2.65
		return

	enemy.position += dir * enemy.move_speed * (1.22 if enraged else 1.0) * spd_mult * delta
	ai_timer -= delta
	if ai_timer <= 0.0:
		var roll := randf()
		if roll < 0.38:
			_state = "telegraph_singularity"
			_state_timer = SINGULARITY_WINDUP
			if enemy.sprite and enemy.sprite.sprite_frames.has_animation("attack"):
				enemy.sprite.play("attack")
		elif roll < 0.72:
			_queue_void_rings(enemy, enraged)
			ai_timer = 1.95 if enraged else 2.45
		else:
			_summon_void_brood(enemy, enraged)
			ai_timer = 2.40 if enraged else 2.95


func _execute_singularity(enemy: Node2D, enraged: bool) -> void:
	EventBus.request_spawn_fx.emit("fx_f4_shadownova", enemy.global_position, 2.75, 0.0, Color(1.65, 0.42, 2.0))
	EventBus.request_spawn_ground_scar.emit(enemy.global_position, "void", SINGULARITY_RADIUS * 0.92, Color(0.86, 0.48, 1.0, 0.72))
	AudioMgr.play_sfx("explosion", 0.0)
	EventBus.request_screen_shake.emit(13.0, 0.28)
	if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
		if enemy.global_position.distance_to(enemy.target_player.global_position) <= SINGULARITY_RADIUS:
			enemy.target_player.take_damage(enemy.contact_damage * 1.25)

	var cnt := 12 if enraged else 9
	var rot_off := randf() * TAU
	for i in range(cnt):
		var spec := ProjectileSpec.make_enemy(
			enemy.global_position,
			Vector2.RIGHT.rotated(rot_off + i * (TAU / float(cnt))),
			355.0 if enraged else 330.0,
			enemy.contact_damage * 0.85,
			Color(2.0, 0.32, 1.55),
			12.0
		)
		EventBus.request_spawn_projectile.emit(spec)
	if enraged:
		EventBus.request_spawn_minion.emit("bomber", enemy.global_position + Vector2(90, 0), 4.2)
		EventBus.request_spawn_minion.emit("bomber", enemy.global_position + Vector2(-90, 0), 4.2)


func _queue_void_rings(enemy: Node2D, enraged: bool) -> void:
	var rings := 5 if enraged else 3
	var rect: Rect2 = enemy.arena_rect
	for i in range(rings):
		var off := Vector2(randf_range(-290.0, 290.0), randf_range(-200.0, 200.0))
		var p: Vector2 = enemy.target_player.global_position + (Vector2.ZERO if i == 0 else off)
		p.x = clampf(p.x, rect.position.x + 80.0, rect.end.x - 80.0)
		p.y = clampf(p.y, rect.position.y + 80.0, rect.end.y - 80.0)
		_void_rings.append({"pos": p, "timer": 1.05, "radius": 106.0})


func _summon_void_brood(enemy: Node2D, enraged: bool) -> void:
	var cnt := 3 if enraged else 2
	for i in range(cnt):
		var ang := randf() * TAU
		var sp_pos: Vector2 = enemy.global_position + Vector2.RIGHT.rotated(ang) * 115.0
		var eid := "bomber" if i == 0 else "splitling"
		EventBus.request_spawn_minion.emit(eid, sp_pos, 4.5 if enraged else 3.6)
	EventBus.request_spawn_fx.emit("pfx_boss_spawn", enemy.global_position, 1.5, 0.0, Color(1.5, 0.45, 2.0))
	AudioMgr.play_sfx("shadow", 0.5)


func on_death(_enemy: Node2D) -> void:
	_void_rings.clear()
	_state = "chase"


func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
	var specs: Array[Dictionary] = []
	for ring in _void_rings:
		specs.append({
			"kind": "circle",
			"pos": ring["pos"],
			"radius": float(ring["radius"]),
			"progress": clampf(1.0 - float(ring["timer"]) / 1.05, 0.0, 1.0),
			"color": Color(2.2, 0.25, 0.85, 0.96),
		})
	if _state == "telegraph_singularity":
		specs.append({
			"kind": "circle",
			"pos": enemy.global_position,
			"radius": SINGULARITY_RADIUS,
			"progress": clampf(1.0 - _state_timer / SINGULARITY_WINDUP, 0.0, 1.0),
			"color": Color(2.3, 0.28, 0.42, 0.96),
		})
	return specs
