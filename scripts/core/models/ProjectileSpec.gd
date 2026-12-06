class_name ProjectileSpec
extends RefCounted

## 强类型弹道生成参数（供玩家法术、联动飞镖与敌方/Boss 投射物统一复用）

var is_enemy: bool = false
var pos: Vector2 = Vector2.ZERO
var dir: Vector2 = Vector2.RIGHT
var speed: float = 620.0
var damage: float = 15.0
var is_crit: bool = false
var faction: String = "lyonar"
var tags: Array = ["projectile"]
var pierce: int = 1
var frost_stacks: int = 0
var fx_id: String = ""
var scale: float = -1.0  # <= 0 时由 CombatProjectile 按敌我默认缩放
var radius: float = -1.0  # <= 0 时由 CombatProjectile 按敌我默认半径
var lifetime: float = 2.8
var color: Color = Color(1.35, 1.35, 1.35)
var homing: bool = false
var explode_radius: float = 0.0
var spawns_creep: bool = false
var mythic_singularity: bool = false
var burst_id: int = 0


static func make_enemy(
	p_pos: Vector2,
	p_dir: Vector2,
	p_speed: float,
	p_damage: float,
	p_color: Color,
	p_radius: float = 10.0
) -> ProjectileSpec:
	var spec := ProjectileSpec.new()
	spec.is_enemy = true
	spec.pos = p_pos
	spec.dir = p_dir
	spec.speed = p_speed
	spec.damage = p_damage
	spec.color = p_color
	spec.radius = p_radius
	spec.scale = 1.25
	return spec


static func make_player(
	p_pos: Vector2,
	p_dir: Vector2,
	p_speed: float,
	p_damage: float,
	p_is_crit: bool,
	p_faction: String,
	p_tags: Array,
	p_pierce: int,
	p_fx_id: String,
	p_scale: float,
	p_radius: float,
	p_color: Color,
	p_frost_stacks: int = 0
) -> ProjectileSpec:
	var spec := ProjectileSpec.new()
	spec.is_enemy = false
	spec.pos = p_pos
	spec.dir = p_dir
	spec.speed = p_speed
	spec.damage = p_damage
	spec.is_crit = p_is_crit
	spec.faction = p_faction
	spec.tags = p_tags.duplicate()
	spec.pierce = p_pierce
	spec.frost_stacks = p_frost_stacks
	spec.fx_id = p_fx_id
	spec.scale = p_scale
	spec.radius = p_radius
	spec.color = p_color
	return spec
