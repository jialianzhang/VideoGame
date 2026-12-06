class_name CombatProjectile
extends Node2D

## 战斗弹道实体（由强类型 ProjectileSpec 初始化，支持穿透记录与敌我高可读性表现）

var is_enemy: bool = false
var velocity: Vector2 = Vector2.ZERO
var damage: float = 15.0
var is_crit: bool = false
var faction: String = "lyonar"
var tags: Array = []
var pierce_left: int = 1
var frost_stacks: int = 0
var radius: float = 16.0
var lifetime: float = 2.4
var color: Color = Color.WHITE
var homing: bool = false
var explode_radius: float = 0.0
var spawns_creep: bool = false
var mythic_singularity: bool = false
var move_speed: float = 600.0
var fx_id: String = ""
var fx_scale: float = 1.0
var burst_id: int = 0

var _hit_ids: Dictionary = {}
var _sprite: AnimatedSprite2D


func setup(spec: ProjectileSpec) -> void:
	is_enemy = spec.is_enemy
	position = spec.pos
	var dir := spec.dir.normalized() if spec.dir.length_squared() > 0.0001 else Vector2.RIGHT
	velocity = dir * spec.speed
	damage = spec.damage
	is_crit = spec.is_crit
	faction = spec.faction
	tags = spec.tags.duplicate()
	pierce_left = spec.pierce
	frost_stacks = spec.frost_stacks
	radius = spec.radius if spec.radius > 0.0 else (11.0 if is_enemy else 18.0)
	lifetime = spec.lifetime
	color = spec.color
	homing = spec.homing
	explode_radius = spec.explode_radius
	spawns_creep = spec.spawns_creep
	mythic_singularity = spec.mythic_singularity
	move_speed = spec.speed
	burst_id = spec.burst_id

	fx_id = spec.fx_id
	if is_enemy and fx_id.is_empty():
		fx_id = _resolve_enemy_fx_id(color)
	fx_scale = spec.scale if spec.scale > 0.0 else (1.25 if is_enemy else 0.95)

	if not fx_id.is_empty():
		var tint := Color(1.25, 1.25, 1.25, 1.0) if is_enemy else color
		_sprite = SpriteLoader.make_fx_sprite(fx_id, fx_scale, tint, true)
		if _sprite != null:
			_sprite.rotation = dir.angle()
			_sprite.play("play")
			add_child(_sprite)


func _resolve_enemy_fx_id(col: Color) -> String:
	if col.b > col.r * 1.25:
		return "pfx_proj_frost"
	if col.b > 1.0 and col.g < 0.75:
		return "pfx_proj_shadow"
	return "pfx_proj_crimson"


func _physics_process(delta: float) -> void:
	position += velocity * delta
	lifetime -= delta
	if lifetime <= 0.0:
		queue_free()
		return
	if is_visible_in_tree():
		queue_redraw()


func has_hit(node_id: int) -> bool:
	return _hit_ids.has(node_id)


func mark_hit(node_id: int) -> bool:
	_hit_ids[node_id] = true
	pierce_left -= 1
	if pierce_left <= 0:
		queue_free()
		return true
	return false


func _draw() -> void:
	if is_enemy:
		# 敌方弹道暗底衬圈，确保混战中轮廓清晰可辨
		if _sprite != null:
			draw_circle(Vector2.ZERO, radius + 3.0, Color(0.04, 0.02, 0.06, 0.42))
		else:
			draw_circle(Vector2.ZERO, radius + 5.5, Color(color.r, color.g, color.b, 0.28))
			draw_circle(Vector2.ZERO, radius, color)
			draw_circle(Vector2.ZERO, radius * 0.45, Color(2.0, 1.9, 1.9))
	elif _sprite == null:
		draw_circle(Vector2.ZERO, radius * 0.72, color)
		draw_circle(Vector2.ZERO, radius * 0.36, Color(1.8, 1.8, 1.8))
	else:
		var tail := -velocity.normalized() * 18.0
		draw_line(Vector2.ZERO, tail, Color(color.r, color.g, color.b, 0.32), 3.5)
