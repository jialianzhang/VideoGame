class_name BasicEnemyBehaviors
extends RefCounted

## 基础小怪与机制怪 AI 行为集合（追击 / 突袭 / 远程 / 重装冲撞 / 自爆虫 / 护盾祭司 / 分裂体 / 激光狙击手）与统一工厂


static func create_behavior(behavior_id: String) -> EnemyBehavior:
	match behavior_id:
		"boss_zendo":
			return BossZendoBehavior.new()
		"boss_solaris":
			return BossSolarisBehavior.new()
		"boss_juggernaut":
			return BossJuggernautBehavior.new()
		"boss_voidmother":
			return BossVoidmotherBehavior.new()
		"ranged":
			return RangedBehavior.new()
		"rusher":
			return RusherBehavior.new()
		"tank":
			return TankBehavior.new()
		"bomber":
			return BomberBehavior.new()
		"shielder":
			return ShielderBehavior.new()
		"splitter":
			return SplitterBehavior.new()
		"sniper":
			return SniperBehavior.new()
		_:
			return ChaserBehavior.new()


class ChaserBehavior extends EnemyBehavior:
	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var dir: Vector2 = (enemy.target_player.global_position - enemy.global_position).normalized()
		enemy.position += dir * enemy.move_speed * spd_mult * delta
		if enemy.sprite and absf(dir.x) > 0.05:
			enemy.sprite.flip_h = dir.x < 0.0


class RusherBehavior extends EnemyBehavior:
	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		ai_timer -= delta
		var boost := 1.48 if ai_timer < 0.45 else 1.0
		if ai_timer <= 0.0:
			ai_timer = 2.4
		var dir: Vector2 = (enemy.target_player.global_position - enemy.global_position).normalized()
		enemy.position += dir * enemy.move_speed * spd_mult * boost * delta
		if enemy.sprite and absf(dir.x) > 0.05:
			enemy.sprite.flip_h = dir.x < 0.0


class TankBehavior extends EnemyBehavior:
	var _state: String = "chase"
	var _timer: float = 0.0
	var _charge_dir: Vector2 = Vector2.RIGHT
	var _charge_end: Vector2 = Vector2.ZERO

	func setup(_enemy: Node2D) -> void:
		ai_timer = randf_range(2.4, 3.8)

	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
		var dir := to_p.normalized() if to_p.length() > 0.01 else Vector2.RIGHT
		match _state:
			"windup":
				_timer -= delta
				if _timer <= 0.0:
					_state = "charge"
					_timer = 0.42
					AudioMgr.play_sfx("slash", -4.0)
			"charge":
				_timer -= delta
				enemy.position += _charge_dir * (enemy.move_speed * 3.35) * spd_mult * delta
				if _timer <= 0.0:
					_state = "chase"
					ai_timer = 3.5
			_:
				enemy.position += dir * enemy.move_speed * spd_mult * delta
				if enemy.sprite and absf(dir.x) > 0.05:
					enemy.sprite.flip_h = dir.x < 0.0
				ai_timer -= delta
				if ai_timer <= 0.0 and to_p.length() < 420.0:
					_state = "windup"
					_timer = 0.65
					_charge_dir = dir
					_charge_end = enemy.global_position + dir * 280.0

	func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
		if _state != "windup":
			return []
		return [{
			"kind": "dash_line",
			"from": enemy.global_position,
			"to": _charge_end,
			"width": 44.0,
			"progress": clampf(1.0 - _timer / 0.65, 0.0, 1.0),
			"color": Color(2.2, 0.35, 0.18, 0.92),
		}]


class RangedBehavior extends EnemyBehavior:
	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector2.RIGHT
		var pref := float(enemy.data.get("preferred_dist", 360.0))
		if dist > pref + 35.0:
			enemy.position += dir * enemy.move_speed * spd_mult * delta
		elif dist < pref - 80.0:
			enemy.position -= dir * enemy.move_speed * 0.65 * spd_mult * delta
		if enemy.sprite and absf(dir.x) > 0.05:
			enemy.sprite.flip_h = dir.x < 0.0

		ai_timer -= delta
		if ai_timer <= 0.0:
			ai_timer = float(enemy.data.get("shoot_interval", 2.3))
			var pspd := float(enemy.data.get("proj_speed", 340.0)) * float(enemy.proj_speed_scale)
			var spec := ProjectileSpec.make_enemy(
				enemy.global_position,
				dir,
				pspd,
				enemy.contact_damage,
				Color(1.95, 0.35, 0.35),
				10.0
			)
			EventBus.request_spawn_projectile.emit(spec)


class BomberBehavior extends EnemyBehavior:
	const BLAST_RADIUS := 128.0
	const FUSE_TIME := 0.72
	var _primed: bool = false
	var _fuse: float = FUSE_TIME

	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector2.RIGHT
		if not _primed:
			enemy.position += dir * enemy.move_speed * spd_mult * delta
			if enemy.sprite and absf(dir.x) > 0.05:
				enemy.sprite.flip_h = dir.x < 0.0
			if dist <= 125.0:
				_primed = true
				_fuse = FUSE_TIME
				AudioMgr.play_sfx("ui_hover", -2.0, 0.2)
		else:
			_fuse -= delta
			if _fuse <= 0.0:
				EventBus.request_spawn_fx.emit("fx_f4_shadownova", enemy.global_position, 1.55, 0.0, Color(2.0, 0.42, 0.25))
				AudioMgr.play_sfx("explosion", -3.0)
				EventBus.request_screen_shake.emit(7.0, 0.16)
				if is_instance_valid(enemy.target_player) and not enemy.target_player.is_dead:
					if enemy.global_position.distance_to(enemy.target_player.global_position) <= BLAST_RADIUS:
						enemy.target_player.take_damage(enemy.contact_damage * 1.25)
				enemy.self_destruct()

	func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
		if not _primed:
			return []
		return [{
			"kind": "circle",
			"pos": enemy.global_position,
			"radius": BLAST_RADIUS,
			"progress": clampf(1.0 - _fuse / FUSE_TIME, 0.0, 1.0),
			"color": Color(2.3, 0.34, 0.14, 0.96),
		}]


class ShielderBehavior extends EnemyBehavior:
	func setup(_enemy: Node2D) -> void:
		ai_timer = randf_range(1.6, 2.8)

	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector2.RIGHT
		var pref := float(enemy.data.get("preferred_dist", 310.0))
		if dist > pref + 40.0:
			enemy.position += dir * enemy.move_speed * spd_mult * delta
		elif dist < pref - 70.0:
			enemy.position -= dir * enemy.move_speed * 0.65 * spd_mult * delta
		if enemy.sprite and absf(dir.x) > 0.05:
			enemy.sprite.flip_h = dir.x < 0.0

		ai_timer -= delta
		if ai_timer <= 0.0:
			ai_timer = 3.8
			var sh_amt := roundf(enemy.max_hp * 0.45)
			EventBus.request_shield_allies.emit(enemy.global_position, 270.0, sh_amt)
			EventBus.request_spawn_fx.emit("pfx_shrine_holy", enemy.global_position, 1.2, 0.0, Color(1.55, 1.38, 0.72))
			AudioMgr.play_sfx("holy", -5.0)


class SplitterBehavior extends ChaserBehavior:
	func on_death(enemy: Node2D) -> void:
		for s in [-1.0, 1.0]:
			var off := Vector2(s * 36.0, randf_range(-24.0, 24.0))
			EventBus.request_spawn_minion.emit("splitling", enemy.global_position + off, maxf(1.0, enemy.max_hp / 110.0))


class SniperBehavior extends EnemyBehavior:
	const AIM_DURATION := 1.05
	var _aiming: bool = false
	var _aim_timer: float = 0.0
	var _aim_dir: Vector2 = Vector2.RIGHT

	func setup(_enemy: Node2D) -> void:
		ai_timer = randf_range(1.6, 2.8)

	func tick_ai(enemy: Node2D, delta: float, spd_mult: float) -> void:
		var to_p: Vector2 = enemy.target_player.global_position - enemy.global_position
		var dist := to_p.length()
		var dir := to_p.normalized() if dist > 0.01 else Vector2.RIGHT
		if enemy.sprite and absf(dir.x) > 0.05 and not _aiming:
			enemy.sprite.flip_h = dir.x < 0.0

		if _aiming:
			_aim_timer -= delta
			# 前 70% 瞄准阶段跟踪玩家，最后 0.3s 锁定方向以便玩家反应闪避
			if _aim_timer > AIM_DURATION * 0.30:
				_aim_dir = dir
			if _aim_timer <= 0.0:
				_aiming = false
				ai_timer = float(enemy.data.get("shoot_interval", 3.1))
				var pspd := float(enemy.data.get("proj_speed", 760.0)) * float(enemy.proj_speed_scale)
				var spec := ProjectileSpec.make_enemy(
					enemy.global_position,
					_aim_dir,
					pspd,
					enemy.contact_damage * 1.15,
					Color(2.2, 0.25, 0.65),
					11.0
				)
				EventBus.request_spawn_projectile.emit(spec)
				AudioMgr.play_sfx("frost", -2.0)
			return

		var pref := float(enemy.data.get("preferred_dist", 520.0))
		if dist > pref + 45.0:
			enemy.position += dir * enemy.move_speed * spd_mult * delta
		elif dist < pref - 110.0:
			enemy.position -= dir * enemy.move_speed * 0.65 * spd_mult * delta

		ai_timer -= delta
		if ai_timer <= 0.0 and dist < 780.0:
			_aiming = true
			_aim_timer = AIM_DURATION
			_aim_dir = dir

	func get_telegraph_specs(enemy: Node2D) -> Array[Dictionary]:
		if not _aiming:
			return []
		return [{
			"kind": "dash_line",
			"from": enemy.global_position,
			"to": enemy.global_position + _aim_dir * 680.0,
			"width": 16.0,
			"progress": clampf(1.0 - _aim_timer / AIM_DURATION, 0.0, 1.0),
			"color": Color(2.3, 0.22, 0.58, 0.94),
		}]
