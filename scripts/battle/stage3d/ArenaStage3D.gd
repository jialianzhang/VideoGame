class_name ArenaStage3D
extends Node3D

## 真·HD-2D 3D 透视宏大竞技场总编排器
## 统一管理 35.5° 英雄透视 Camera3D、轻移轴空气透视、动态程序化天幕 (Sky Shader)、
## Boss 1.45s 不中断拉镜定场演出、放松边缘探出视野、StageBiome3D 四大生态巨构、
## StageEntityBridge 实体同步、StageVfx3D 五层特效以及后处理热浪/飘字投影层。

const SHOCKWAVE_SHADER_PATH := "res://assets/shaders/shockwave_post.gdshader"
const SKY_SHADER_PATH := "res://assets/shaders/env_sky_biome.gdshader"

const BASE_FOV := 40.0
const BASE_PITCH_DEG := -31.5
const CAM_OFFSET_3D := Vector3(0.0, 10.80, 17.70)  # 拉近 28% 黄金视距 (~20.7m)，角色放大约 1.44 倍至 ~9.3% 占屏高，同时保留远景圣堂与苍穹构图
const BOSS_STANCE_OFFSET := Vector3(0.0, 0.95, 1.65)
const BOSS_SWEEP_EXTRA_OFFSET := Vector3(0.0, 2.2, 3.8)

var camera_3d: Camera3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var biome_3d: StageBiome3D
var entity_bridge: StageEntityBridge
var vfx_3d: StageVfx3D

var _sky_mat: ShaderMaterial
var _shockwave_layer: CanvasLayer
var _shockwave_rect: ColorRect
var _shockwave_mat: ShaderMaterial

var _text_layer: CanvasLayer
var _text_canvas: Control
var _floating_texts: Array[Dictionary] = []
var _font: Font

var _focus_pos_2d: Vector2 = GameConstants.ARENA_RECT.get_center()
var _smooth_focus_3d: Vector3 = Vector3.ZERO
var _fov_punch: float = 0.0

# Boss 登场不中断平滑拉镜与宽视野稳态
var _boss_stance_active: bool = false
var _boss_stance_blend: float = 0.0
var _boss_sweep_timer: float = 0.0
var _boss_sweep_duration: float = 1.45
var _base_fog_color: Color = Color(0.09, 0.10, 0.18)
var _boss_fog_color: Color = Color(0.14, 0.07, 0.16)
var _base_sun_energy: float = 1.28


func _ready() -> void:
	_font = UIPalette.get_cjk_font()
	_setup_environment_and_lighting()
	_setup_camera_with_tilt_shift_dof()

	biome_3d = StageBiome3D.new()
	add_child(biome_3d)

	entity_bridge = StageEntityBridge.new()
	add_child(entity_bridge)

	vfx_3d = StageVfx3D.new()
	vfx_3d.mythic_camera_punch_requested.connect(_on_mythic_camera_punch)
	add_child(vfx_3d)

	_setup_post_and_text_layers()


func _setup_environment_and_lighting() -> void:
	world_env = WorldEnvironment.new()
	var env := Environment.new()

	var sky_sh := SpriteLoader.get_shader(SKY_SHADER_PATH)
	if sky_sh != null:
		_sky_mat = ShaderMaterial.new()
		_sky_mat.shader = sky_sh
		var sky := Sky.new()
		sky.sky_material = _sky_mat
		env.background_mode = Environment.BG_SKY
		env.sky = sky
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0.035, 0.04, 0.068, 1.0)

	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.42, 0.44, 0.58, 1.0)
	env.ambient_light_energy = 0.78

	env.tonemap_mode = Environment.TONE_MAPPER_FILMIC
	env.tonemap_exposure = 0.96

	env.glow_enabled = true
	env.glow_intensity = 0.44
	env.glow_strength = 0.82
	env.glow_bloom = 0.09
	env.glow_hdr_threshold = 1.20
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# 轻柔空气透视距离雾：拉出 40m–90m 远景巨构层次，但不糊化剪影
	env.fog_enabled = true
	env.fog_light_color = _base_fog_color
	env.fog_light_energy = 0.72
	env.fog_density = 0.0029
	env.fog_aerial_perspective = 0.35
	world_env.environment = env
	add_child(world_env)

	sun_light = DirectionalLight3D.new()
	sun_light.rotation_degrees = Vector3(-42.0, 30.0, 0.0)
	sun_light.light_color = Color(1.0, 0.95, 0.86)
	sun_light.light_energy = _base_sun_energy
	sun_light.shadow_enabled = true
	sun_light.shadow_bias = 0.036
	sun_light.shadow_normal_bias = 1.45
	sun_light.shadow_blur = 1.35
	sun_light.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
	sun_light.directional_shadow_blend_splits = true
	sun_light.directional_shadow_split_1 = 0.14
	sun_light.directional_shadow_split_2 = 0.34
	sun_light.directional_shadow_split_3 = 0.64
	sun_light.directional_shadow_max_distance = 96.0
	add_child(sun_light)


func _setup_camera_with_tilt_shift_dof() -> void:
	camera_3d = Camera3D.new()
	camera_3d.fov = BASE_FOV
	camera_3d.near = 0.5
	camera_3d.far = 260.0
	camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG, 0.0, 0.0)

	# 轻度 HD-2D 移轴微缩景深：大幅减弱远景糊化，确保远景圣堂/鸟居/冰拱雄伟清晰
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 52.0
	attrs.dof_blur_far_transition = 28.0
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = 11.2
	attrs.dof_blur_near_transition = 3.6
	attrs.dof_blur_amount = 0.020
	camera_3d.attributes = attrs

	_smooth_focus_3d = StageCoords.to_3d(_focus_pos_2d, 0.0)
	camera_3d.position = _smooth_focus_3d + CAM_OFFSET_3D
	camera_3d.current = true
	add_child(camera_3d)


func _setup_post_and_text_layers() -> void:
	_shockwave_layer = CanvasLayer.new()
	_shockwave_layer.layer = 3
	add_child(_shockwave_layer)

	_shockwave_rect = ColorRect.new()
	_shockwave_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shockwave_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_shockwave_mat = ShaderMaterial.new()
	_shockwave_mat.shader = SpriteLoader.get_shader(SHOCKWAVE_SHADER_PATH)
	_shockwave_rect.material = _shockwave_mat
	_shockwave_layer.add_child(_shockwave_rect)

	_text_layer = CanvasLayer.new()
	_text_layer.layer = 4
	add_child(_text_layer)

	_text_canvas = Control.new()
	_text_canvas.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_text_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_text_canvas.draw.connect(_draw_floating_texts_2d)
	_text_layer.add_child(_text_canvas)


func set_stage_active(active: bool) -> void:
	visible = active
	if camera_3d != null:
		camera_3d.current = active
	if _shockwave_rect != null:
		_shockwave_rect.visible = active
	if _text_canvas != null:
		_text_canvas.visible = active


func apply_biome(biome_id: String) -> BiomeDef:
	var def := biome_3d.apply_biome(biome_id)
	vfx_3d.apply_biome_weather(def)
	_boss_stance_active = false
	_boss_stance_blend = 0.0
	_boss_sweep_timer = 0.0

	_configure_sky_and_atmosphere(def)
	return def


func _configure_sky_and_atmosphere(def: BiomeDef) -> void:
	var amb_col := Color(0.42, 0.44, 0.58)
	var sun_col := def.light_color.lerp(Color(1.0, 0.97, 0.92), 0.58)

	match def.id:
		"lyonar":
			_base_fog_color = Color(0.18, 0.15, 0.16)
			_boss_fog_color = Color(0.24, 0.16, 0.10)
			amb_col = Color(0.48, 0.46, 0.52)
			_base_sun_energy = 1.38
			_set_sky_params(0, Color(0.08, 0.10, 0.18), Color(0.32, 0.25, 0.19), Color(1.0, 0.84, 0.44), Color(1.0, 0.62, 0.32))
		"songhai":
			_base_fog_color = Color(0.16, 0.075, 0.10)
			_boss_fog_color = Color(0.24, 0.055, 0.08)
			amb_col = Color(0.48, 0.36, 0.42)
			_base_sun_energy = 1.22
			_set_sky_params(1, Color(0.06, 0.03, 0.08), Color(0.24, 0.08, 0.11), Color(1.0, 0.36, 0.34), Color(1.0, 0.52, 0.32))
		"abyssian":
			_base_fog_color = Color(0.10, 0.055, 0.18)
			_boss_fog_color = Color(0.17, 0.045, 0.26)
			amb_col = Color(0.40, 0.34, 0.56)
			_base_sun_energy = 1.15
			_set_sky_params(2, Color(0.03, 0.015, 0.07), Color(0.13, 0.055, 0.22), Color(0.76, 0.32, 1.0), Color(1.0, 0.38, 0.82))
		_:
			_base_fog_color = Color(0.065, 0.13, 0.22)
			_boss_fog_color = Color(0.055, 0.17, 0.28)
			amb_col = Color(0.38, 0.50, 0.64)
			_base_sun_energy = 1.28
			_set_sky_params(3, Color(0.025, 0.05, 0.12), Color(0.08, 0.17, 0.28), Color(0.28, 0.96, 0.84), Color(0.46, 0.44, 1.0))

	if world_env and world_env.environment:
		world_env.environment.ambient_light_color = amb_col
		world_env.environment.fog_light_color = _base_fog_color
		world_env.environment.background_color = def.void_bg.darkened(0.25)
	if sun_light:
		sun_light.light_color = sun_col
		sun_light.light_energy = _base_sun_energy


func _set_sky_params(mode: int, zenith: Color, horizon: Color, acc1: Color, acc2: Color) -> void:
	if _sky_mat == null:
		return
	_sky_mat.set_shader_parameter("biome_mode", mode)
	_sky_mat.set_shader_parameter("boss_intensity", 0.0)
	_sky_mat.set_shader_parameter("sky_zenith", zenith)
	_sky_mat.set_shader_parameter("sky_horizon", horizon)
	_sky_mat.set_shader_parameter("accent_color", acc1)
	_sky_mat.set_shader_parameter("accent_secondary", acc2)


## Boss 登场时触发 1.45s 不中断平滑拉镜定场 + 远景巨构全线点燃 + 天幕剧变
func trigger_boss_entrance_drama() -> void:
	_boss_stance_active = true
	_boss_sweep_timer = _boss_sweep_duration
	if biome_3d != null:
		biome_3d.set_boss_drama(true)


## 供自动化展示截图立即定位至 Boss 拉镜巅峰态
func debug_set_boss_drama_peak(active: bool) -> void:
	_boss_stance_active = active
	_boss_stance_blend = 1.0 if active else 0.0
	_boss_sweep_timer = _boss_sweep_duration * 0.52 if active else 0.0
	if biome_3d != null:
		biome_3d.set_boss_drama(active)
		biome_3d.boss_drama_intensity = 1.0 if active else 0.0
	_apply_camera_and_atmosphere(0.0, Vector2.ZERO)


func snap_camera_to(pos_2d: Vector2) -> void:
	_focus_pos_2d = _clamp_camera_focus_2d(pos_2d)
	_smooth_focus_3d = StageCoords.to_3d(_focus_pos_2d, 0.0)
	_apply_camera_and_atmosphere(0.0, Vector2.ZERO)


func clear_transient() -> void:
	_floating_texts.clear()
	_fov_punch = 0.0
	_boss_stance_active = false
	_boss_stance_blend = 0.0
	_boss_sweep_timer = 0.0
	if biome_3d != null:
		biome_3d.set_boss_drama(false)
	if camera_3d:
		camera_3d.fov = BASE_FOV
		camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG, 0.0, 0.0)
	entity_bridge.clear_all()
	vfx_3d.clear_transient()
	if _text_canvas:
		_text_canvas.queue_redraw()


func spawn_floating_text(pos_2d: Vector2, text: String, color: Color, scale_val: float) -> void:
	if _floating_texts.size() >= GameConstants.MAX_FLOATING_TEXTS:
		_floating_texts.pop_front()
	_floating_texts.append({
		"world_pos": pos_2d,
		"rise_m": 0.0,
		"text": text,
		"color": color,
		"life": 0.75,
		"max_life": 0.75,
		"scale": scale_val,
	})


func tick_stage(
	delta: float,
	player: PlayerActor,
	shake_offset_2d: Vector2,
	enemies: Array,
	projectiles: Array,
	ground_fields: Array,
	black_holes: Array,
	interactables: Array,
	destructibles: Array,
	orbs: Array
) -> void:
	biome_3d.tick(delta)

	var p_pos := player.global_position if (player != null and is_instance_valid(player)) else _focus_pos_2d
	_focus_pos_2d = _clamp_camera_focus_2d(p_pos)
	var target_f3 := StageCoords.to_3d(_focus_pos_2d, 0.0)
	_smooth_focus_3d = _smooth_focus_3d.lerp(target_f3, minf(1.0, 8.2 * delta))

	if _fov_punch != 0.0:
		_fov_punch = move_toward(_fov_punch, 0.0, 6.8 * delta)

	_boss_stance_blend = move_toward(_boss_stance_blend, 1.0 if _boss_stance_active else 0.0, delta * 1.15)
	if _boss_sweep_timer > 0.0:
		_boss_sweep_timer = maxf(0.0, _boss_sweep_timer - delta)

	_apply_camera_and_atmosphere(delta, shake_offset_2d)

	entity_bridge.sync_frame(delta, player, enemies, ground_fields, interactables, destructibles, orbs)
	vfx_3d.tick(delta, p_pos, projectiles, black_holes)
	vfx_3d.fill_post_shader_params(_shockwave_mat, self, black_holes)
	_tick_floating_texts(delta)


func _apply_camera_and_atmosphere(_delta: float, shake_offset_2d: Vector2) -> void:
	# 计算 1.45s Boss 登场拉镜钟形曲线（0.0->0.45s 平滑拉远，0.45->0.95s 宏大定场，0.95->1.45s 回落至 Boss 宽视野）
	var sweep_k := 0.0
	if _boss_sweep_timer > 0.0:
		var elapsed := _boss_sweep_duration - _boss_sweep_timer
		if elapsed < 0.42:
			sweep_k = smoothstep(0.0, 0.42, elapsed)
		elif elapsed < 0.95:
			sweep_k = 1.0
		else:
			sweep_k = 1.0 - smoothstep(0.95, _boss_sweep_duration, elapsed)

	if camera_3d != null:
		var shake_3d := Vector3(
			shake_offset_2d.x * StageCoords.INV_PPM * 0.85,
			0.0,
			shake_offset_2d.y * StageCoords.INV_PPM * 0.85
		)
		var extra_off := BOSS_STANCE_OFFSET * _boss_stance_blend + BOSS_SWEEP_EXTRA_OFFSET * sweep_k
		var pitch_lift := 0.65 * _boss_stance_blend + 1.85 * sweep_k
		var fov_extra := 1.4 * _boss_stance_blend + 3.0 * sweep_k
		camera_3d.position = _smooth_focus_3d + CAM_OFFSET_3D + extra_off + shake_3d
		camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG + pitch_lift, 0.0, 0.0)
		camera_3d.fov = BASE_FOV + fov_extra + _fov_punch

	var drama_k := biome_3d.boss_drama_intensity if biome_3d != null else 0.0
	if _sky_mat != null:
		_sky_mat.set_shader_parameter("boss_intensity", drama_k)
	if world_env and world_env.environment:
		world_env.environment.fog_light_color = _base_fog_color.lerp(_boss_fog_color, drama_k)
		world_env.environment.fog_density = lerpf(0.0029, 0.0036, drama_k)
	if sun_light != null:
		sun_light.light_energy = _base_sun_energy * lerpf(1.0, 0.84, drama_k)


## 将 2D 逻辑平面坐标投影至当前视口屏幕像素坐标（自动处理摄像机背面安全夹取）
func project_2d_to_screen(pos_2d: Vector2, y_height: float = 0.0) -> Vector2:
	if camera_3d == null or not camera_3d.is_inside_tree():
		return pos_2d
	var p3 := StageCoords.to_3d(pos_2d, y_height)
	if camera_3d.is_position_behind(p3):
		var vp_sz := get_viewport().get_visible_rect().size
		var rel := pos_2d - _focus_pos_2d
		var dir := rel.normalized() if rel.length_squared() > 0.01 else Vector2.DOWN
		return vp_sz * 0.5 + dir * (vp_sz.length() * 1.15)
	return camera_3d.unproject_position(p3)


## 放松北/东/西边缘镜头限制：靠近边缘时允许镜头自然探出，让场外深渊、瀑布、暗河与巨构跃入画框
func _clamp_camera_focus_2d(raw_pos: Vector2) -> Vector2:
	var r := GameConstants.ARENA_RECT
	return Vector2(
		clampf(raw_pos.x, r.position.x + 340.0, r.end.x - 340.0),
		clampf(raw_pos.y, r.position.y + 135.0, r.end.y - 380.0)
	)


func _on_mythic_camera_punch(fov_delta: float) -> void:
	_fov_punch = clampf(_fov_punch + fov_delta, -3.5, 2.5)


func _tick_floating_texts(delta: float) -> void:
	for i in range(_floating_texts.size() - 1, -1, -1):
		var ft := _floating_texts[i]
		ft["life"] = float(ft["life"]) - delta
		ft["rise_m"] = float(ft["rise_m"]) + 1.05 * delta
		if float(ft["life"]) <= 0.0:
			_floating_texts.remove_at(i)
	if _text_canvas != null:
		_text_canvas.queue_redraw()


func _draw_floating_texts_2d() -> void:
	if _font == null:
		return
	for ft in _floating_texts:
		var alpha := clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
		var col: Color = ft["color"]
		col.a = alpha
		var sz := int(round(20.0 * float(ft["scale"])))
		var spos := project_2d_to_screen(ft["world_pos"], 1.45 + float(ft["rise_m"]))
		_text_canvas.draw_string(_font, spos + Vector2(2, 2), ft["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, sz, Color(0, 0, 0, alpha * 0.92))
		_text_canvas.draw_string(_font, spos, ft["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, sz, col)
