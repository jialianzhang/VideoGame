class_name BasicEnemyBehaviors
extends RefCounted

## 基础小怪 AI 行为集合（追击者 / 突袭者 / 远程射手）与统一行为工厂


static func create_behavior(behavior_id: String) -> EnemyBehavior:
	match behavior_id:
		"boss_zendo":
			return BossZendoBehavior.new()
		"boss_juggernaut":
			return BossJuggernautBehavior.new()
		"ranged":
			return RangedBehavior.new()
		"rusher":
			return RusherBehavior.new()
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
			var spec := ProjectileSpec.make_enemy(
				enemy.global_position + Vector2(0, -28),
				dir,
				float(enemy.data.get("proj_speed", 340.0)),
				enemy.contact_damage,
				Color(1.85, 0.35, 0.35),
				10.0
			)
			EventBus.request_spawn_projectile.emit(spec)
