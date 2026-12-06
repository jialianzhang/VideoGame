class_name GroundField
extends Node2D

## 暗影地砖持续伤害区域（周期对范围内敌人造成暗影 DoT，受神器 creep_can_crit 影响）

const TICK_INTERVAL := 0.55
const FADE_DURATION := 0.80

var radius: float = 82.0
var tick_damage: float = 10.0
var duration: float = 6.0

var _tick_timer: float = 0.15
var _sprite: AnimatedSprite2D


func setup(pos: Vector2, r: float, dmg: float, dur: float) -> void:
	position = pos
	radius = r
	tick_damage = dmg
	duration = dur
	z_index = -5

	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var frames := SpriteLoader.get_fx_frames("fx_shadowcreep")
	if frames != null:
		frames.set_animation_loop("play", true)
		_sprite.sprite_frames = frames
		_sprite.play("play")
	var sc := clampf(radius / 58.0, 1.0, 2.5)
	_sprite.scale = Vector2(sc, sc * 0.72)
	_sprite.modulate = Color(1.25, 0.72, 1.65, 0.78)
	add_child(_sprite)


func _physics_process(delta: float) -> void:
	duration -= delta
	if duration <= 0.0:
		queue_free()
		return
	if duration < FADE_DURATION and _sprite != null:
		_sprite.modulate.a = clampf(duration / FADE_DURATION * 0.78, 0.0, 0.78)

	_tick_timer -= delta
	if _tick_timer <= 0.0:
		_tick_timer = TICK_INTERVAL
		var tags := ["creep", "dot", "src:shadow_creep"]
		if not SynergyArtifactEngine.can_creep_crit():
			tags.append("no_crit")
		EventBus.request_aoe_damage.emit(
			global_position,
			radius,
			tick_damage * GameState.get_damage_mult(),
			"abyssian",
			tags,
			0.0,
			0,
			0.0
		)
	if is_visible_in_tree():
		queue_redraw()


func _draw() -> void:
	var alpha := clampf(duration / FADE_DURATION, 0.0, 1.0) * 0.36
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.65))
	draw_circle(Vector2.ZERO, radius, Color(0.50, 0.16, 0.78, alpha))
	draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(1.35, 0.58, 1.85, alpha * 2.1), 2.4)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
