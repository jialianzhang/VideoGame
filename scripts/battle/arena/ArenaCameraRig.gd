class_name ArenaCameraRig
extends RefCounted

## 竞技场摄像机、HD-2D HDR 泛光环境、震屏与受击顿帧控制器

var camera: Camera2D
var world_env: WorldEnvironment
var canvas_mod: CanvasModulate

var _shake_strength: float = 0.0
var _shake_timer: float = 0.0
var _hit_stop_timer: float = 0.0


func setup(parent: Node2D, enable_2d_env: bool = false) -> void:
	if enable_2d_env:
		world_env = WorldEnvironment.new()
		var env := Environment.new()
		env.background_mode = Environment.BG_CANVAS
		env.glow_enabled = true
		env.glow_intensity = 0.52
		env.glow_strength = 0.86
		env.glow_bloom = 0.16
		env.glow_hdr_threshold = 1.05
		env.glow_blend_mode = Environment.GLOW_BLEND_MODE_ADDITIVE
		world_env.environment = env
		parent.add_child(world_env)

		canvas_mod = CanvasModulate.new()
		canvas_mod.color = Color(0.84, 0.86, 0.92, 1.0)
		parent.add_child(canvas_mod)

	camera = Camera2D.new()
	camera.enabled = enable_2d_env
	camera.position_smoothing_enabled = true
	camera.position_smoothing_speed = 7.5
	camera.limit_left = -260
	camera.limit_right = int(GameConstants.ARENA_RECT.end.x) + 260
	camera.limit_top = -240
	camera.limit_bottom = int(GameConstants.ARENA_RECT.end.y) + 220
	camera.position = GameConstants.ARENA_RECT.get_center()
	parent.add_child(camera)


func reset() -> void:
	_hit_stop_timer = 0.0
	_shake_timer = 0.0
	_shake_strength = 0.0
	if camera:
		camera.offset = Vector2.ZERO


func snap_to(target_pos: Vector2) -> void:
	if camera:
		camera.position = target_pos
		camera.reset_smoothing()


func follow(target_pos: Vector2) -> void:
	if camera:
		camera.position = target_pos


func trigger_shake(strength: float, duration: float) -> void:
	if not GameState.settings.screen_shake_enabled:
		return
	_shake_strength = maxf(_shake_strength, strength)
	_shake_timer = maxf(_shake_timer, duration)


func trigger_hit_stop(duration: float) -> void:
	_hit_stop_timer = maxf(_hit_stop_timer, duration)


## 推进顿帧与震屏；返回 true 表示本帧处于顿帧定格状态，调用方应跳过物理模拟
func tick_and_check_hit_stop(delta: float) -> bool:
	if _hit_stop_timer > 0.0:
		_hit_stop_timer -= delta
		if _shake_timer > 0.0:
			_shake_timer -= delta
			camera.offset = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		return true

	if _shake_timer > 0.0:
		_shake_timer -= delta
		camera.offset = Vector2(randf_range(-_shake_strength, _shake_strength), randf_range(-_shake_strength, _shake_strength))
		if _shake_timer <= 0.0:
			camera.offset = Vector2.ZERO
			_shake_strength = 0.0
	return false
