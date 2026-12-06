class_name ArenaStage3D
extends Node3D

## 真·HD-2D 3D 透视宏大竞技场总编排器（v3.0）
## 统一管理：
## - 渐进抬头动态英雄镜头（微调 -28.5° 基础俯角 + 随玩家北移平滑抬头展现远景巨构，南移保脚下清晰）
## - Forward+ 三档画质控制（流畅 / 平衡 / 电影[默认]：Volumetric Fog / SSAO / 移轴景深 / 雾带 / 战痕池）
## - 三层动态环境联动（池化地面战痕 StageGroundScars + 波次末段/5★神话光影共振 + 全 5 套 Boss 50% HP 二阶段场地异变）
## - 实景 3D 舞台模式切换（GAMEPLAY 实战 / TITLE_ORBIT 标题主将巡游 / SHOP_PREVIEW 波间商店预演）

const SHOCKWAVE_SHADER_PATH := "res://assets/shaders/shockwave_post.gdshader"
const SKY_SHADER_PATH := "res://assets/shaders/env_sky_biome.gdshader"

const MODE_GAMEPLAY := 0
const MODE_TITLE_ORBIT := 1
const MODE_SHOP_PREVIEW := 2

const BASE_FOV := 41.0
const BASE_PITCH_DEG := -28.5
const CAM_OFFSET_3D := Vector3(0.0, 9.85, 18.20)
const BOSS_STANCE_OFFSET := Vector3(0.0, 0.95, 1.75)
const BOSS_SWEEP_EXTRA_OFFSET := Vector3(0.0, 2.35, 4.10)
const PHASE2_SWEEP_EXTRA_OFFSET := Vector3(0.0, 2.80, 4.85)

var camera_3d: Camera3D
var world_env: WorldEnvironment
var sun_light: DirectionalLight3D
var biome_3d: StageBiome3D
var ground_scars: StageGroundScars
var entity_bridge: StageEntityBridge
var vfx_3d: StageVfx3D

var stage_mode: int = MODE_GAMEPLAY
var current_biome_id: String = GameConstants.DEFAULT_BIOME_ID

var _sky_mat: ShaderMaterial
var _shockwave_layer: CanvasLayer
var _shockwave_rect: ColorRect
var _shockwave_mat: ShaderMaterial
var _fade_layer: CanvasLayer
var _fade_rect: ColorRect
var _fade_alpha: float = 0.0

var _text_layer: CanvasLayer
var _text_canvas: Control
var _floating_texts: Array[Dictionary] = []
var _world_labels: Array[Dictionary] = []
var _had_canvas_items: bool = false
var _font: Font

var _focus_pos_2d: Vector2 = GameConstants.ARENA_RECT.get_center()
var _smooth_focus_3d: Vector3 = Vector3.ZERO
var _north_tilt_blend: float = 0.5
var _fov_punch: float = 0.0

# Boss 1/2 阶段拉镜演出与氛围色温插值
var _boss_stance_active: bool = false
var _boss_stance_blend: float = 0.0
var _boss_sweep_timer: float = 0.0
var _boss_sweep_duration: float = 1.45
var _phase2_active: bool = false
var _phase2_sweep_timer: float = 0.0
var _phase2_sweep_duration: float = 1.35

var _base_fog_color: Color = Color(0.09, 0.10, 0.18)
var _boss_fog_color: Color = Color(0.14, 0.07, 0.16)
var _phase2_fog_color: Color = Color(0.18, 0.05, 0.20)
var _base_sun_color: Color = Color(1.0, 0.95, 0.86)
var _phase2_sun_color: Color = Color(1.0, 0.78, 0.55)
var _base_sun_energy: float = 1.28
var _base_amb_color: Color = Color(0.42, 0.44, 0.58)
var _phase2_amb_color: Color = Color(0.32, 0.26, 0.44)

var _quality_tier: int = SettingsStore.QUALITY_CINEMATIC
var _backdrop_time: float = 0.0
var _wave_tension: float = 0.0
var _mythic_env_flash: float = 0.0

# 供 tools/StageShowcase.tscn 使用的自由/预设相机覆写
var _debug_cam_active: bool = false
var _debug_cam_pos: Vector3 = Vector3.ZERO
var _debug_cam_target: Vector3 = Vector3.ZERO
var _debug_cam_fov: float = BASE_FOV


func _ready() -> void:
	_font = UIPalette.get_cjk_font()
	_setup_environment_and_lighting()
	_setup_camera_with_tilt_shift_dof()

	biome_3d = StageBiome3D.new()
	add_child(biome_3d)

	ground_scars = StageGroundScars.new()
	add_child(ground_scars)

	entity_bridge = StageEntityBridge.new()
	add_child(entity_bridge)

	vfx_3d = StageVfx3D.new()
	vfx_3d.mythic_camera_punch_requested.connect(_on_mythic_camera_punch)
	add_child(vfx_3d)

	_setup_post_and_text_layers()
	_connect_stage_signals()
	apply_graphics_quality(GameState.settings.graphics_quality)


func _connect_stage_signals() -> void:
	if EventBus == null:
		return
	if not EventBus.boss_phase_changed.is_connected(_on_boss_phase_changed):
		EventBus.boss_phase_changed.connect(_on_boss_phase_changed)
	if not EventBus.request_spawn_ground_scar.is_connected(_on_spawn_ground_scar):
		EventBus.request_spawn_ground_scar.connect(_on_spawn_ground_scar)
	if not EventBus.graphics_quality_changed.is_connected(apply_graphics_quality):
		EventBus.graphics_quality_changed.connect(apply_graphics_quality)
	if not EventBus.request_mythic_beat.is_connected(_on_mythic_beat_resonance):
		EventBus.request_mythic_beat.connect(_on_mythic_beat_resonance)
	if not EventBus.ultimate_activated.is_connected(_on_ultimate_scar):
		EventBus.ultimate_activated.connect(_on_ultimate_scar)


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
	env.glow_normalized = false
	env.glow_intensity = 0.56
	env.glow_strength = 0.92
	env.glow_bloom = 0.14
	env.glow_hdr_threshold = 1.12
	env.glow_hdr_scale = 2.0
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SCREEN
	env.set_glow_level(0, 1.0)
	env.set_glow_level(1, 0.85)
	env.set_glow_level(2, 0.42)
	env.set_glow_level(3, 0.16)
	env.set_glow_level(4, 0.0)

	# 轻柔空气透视距离雾：拉出 40m–90m 远景巨构层次，但不糊化剪影
	env.fog_enabled = true
	env.fog_light_color = _base_fog_color
	env.fog_light_energy = 0.72
	env.fog_density = 0.0026
	env.fog_aerial_perspective = 0.32

	# Forward+ 电影档 SSAO 与低密度体积光雾基础参数（由 apply_graphics_quality 实时开关）
	env.ssao_enabled = true
	env.ssao_radius = 1.55
	env.ssao_intensity = 1.10
	env.ssao_power = 1.35
	env.ssao_detail = 0.55

	env.volumetric_fog_enabled = true
	env.volumetric_fog_density = 0.0016
	env.volumetric_fog_albedo = Color(0.76, 0.78, 0.88)
	env.volumetric_fog_emission = _base_fog_color
	env.volumetric_fog_emission_energy = 0.024
	env.volumetric_fog_anisotropy = 0.52
	env.volumetric_fog_length = 125.0
	env.volumetric_fog_ambient_inject = 0.08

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
	camera_3d.far = 280.0
	camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG, 0.0, 0.0)

	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 56.0
	attrs.dof_blur_far_transition = 30.0
	attrs.dof_blur_near_enabled = true
	attrs.dof_blur_near_distance = 10.6
	attrs.dof_blur_near_transition = 3.6
	attrs.dof_blur_amount = 0.018
	camera_3d.attributes = attrs

	_smooth_focus_3d = StageCoords.to_3d(_focus_pos_2d, 0.0)
	camera_3d.position = _smooth_focus_3d + CAM_OFFSET_3D
	camera_3d.current = true
	add_child(camera_3d)


func _setup_post_and_text_layers() -> void:
	_fade_layer = CanvasLayer.new()
	_fade_layer.layer = 2
	add_child(_fade_layer)

	_fade_rect = ColorRect.new()
	_fade_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_fade_rect.color = Color(0.02, 0.025, 0.05, 0.0)
	_fade_rect.visible = false
	_fade_layer.add_child(_fade_rect)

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


func apply_graphics_quality(tier: int) -> void:
	_quality_tier = clampi(tier, SettingsStore.QUALITY_PERFORMANCE, SettingsStore.QUALITY_CINEMATIC)
	if world_env != null and world_env.environment != null:
		var env := world_env.environment
		match _quality_tier:
			SettingsStore.QUALITY_PERFORMANCE:
				env.ssao_enabled = false
				env.volumetric_fog_enabled = false
				env.glow_bloom = 0.08
			SettingsStore.QUALITY_BALANCED:
				env.ssao_enabled = true
				env.ssao_radius = 1.25
				env.ssao_intensity = 0.82
				env.volumetric_fog_enabled = false
				env.glow_bloom = 0.12
			_:
				env.ssao_enabled = true
				env.ssao_radius = 1.55
				env.ssao_intensity = 1.12
				env.volumetric_fog_enabled = true
				env.volumetric_fog_density = 0.0016
				env.glow_bloom = 0.14
	if sun_light != null:
		sun_light.directional_shadow_mode = (
			DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			if _quality_tier == SettingsStore.QUALITY_PERFORMANCE
			else DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS
		)
		sun_light.shadow_blur = 1.0 if _quality_tier == SettingsStore.QUALITY_PERFORMANCE else 1.35
	_apply_camera_dof_for_mode()
	if biome_3d != null:
		biome_3d.apply_graphics_quality(_quality_tier)
	if vfx_3d != null:
		vfx_3d.apply_graphics_quality(_quality_tier)
	if ground_scars != null:
		ground_scars.apply_graphics_quality(_quality_tier)


func _apply_camera_dof_for_mode() -> void:
	if camera_3d == null or not (camera_3d.attributes is CameraAttributesPractical):
		return
	var attrs: CameraAttributesPractical = camera_3d.attributes
	if _quality_tier == SettingsStore.QUALITY_PERFORMANCE:
		attrs.dof_blur_far_enabled = false
		attrs.dof_blur_near_enabled = false
		return
	if stage_mode == MODE_SHOP_PREVIEW:
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 16.0
		attrs.dof_blur_far_transition = 14.0
		attrs.dof_blur_near_enabled = false
		attrs.dof_blur_amount = 0.045 if _quality_tier >= SettingsStore.QUALITY_CINEMATIC else 0.032
	elif stage_mode == MODE_TITLE_ORBIT:
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 68.0
		attrs.dof_blur_far_transition = 34.0
		attrs.dof_blur_near_enabled = true
		attrs.dof_blur_near_distance = 8.0
		attrs.dof_blur_near_transition = 3.0
		attrs.dof_blur_amount = 0.014
	else:
		attrs.dof_blur_far_enabled = true
		attrs.dof_blur_far_distance = 56.0
		attrs.dof_blur_far_transition = 30.0
		attrs.dof_blur_near_enabled = true
		attrs.dof_blur_near_distance = 10.6
		attrs.dof_blur_near_transition = 3.6
		attrs.dof_blur_amount = 0.018 if _quality_tier >= SettingsStore.QUALITY_CINEMATIC else 0.013


func set_stage_active(active: bool) -> void:
	visible = active
	if camera_3d != null:
		camera_3d.current = active
	var is_play := active and stage_mode == MODE_GAMEPLAY
	if _shockwave_rect != null:
		_shockwave_rect.visible = is_play
	if _text_canvas != null:
		_text_canvas.visible = is_play
	if _fade_rect != null and not active:
		_fade_rect.visible = false


## 切换舞台运行模式（实战 / 标题选将慢摇全景 / 波间商店静谧预演）
func set_stage_mode(mode: int, biome_id: String = "", with_crossfade: bool = false) -> void:
	var prev_mode := stage_mode
	stage_mode = mode
	visible = true
	if camera_3d != null:
		camera_3d.current = true

	var target_biome := biome_id if not biome_id.is_empty() else current_biome_id
	var biome_changed := target_biome != current_biome_id
	if biome_changed:
		apply_biome(target_biome)
		if with_crossfade and mode != MODE_GAMEPLAY:
			_fade_alpha = 0.58
			if _fade_rect != null:
				_fade_rect.visible = true
				_fade_rect.color = Color(0.02, 0.025, 0.05, _fade_alpha)

	var is_play := (mode == MODE_GAMEPLAY)
	if entity_bridge != null:
		entity_bridge.visible = is_play
	if ground_scars != null:
		ground_scars.visible = is_play
	if _shockwave_rect != null:
		_shockwave_rect.visible = is_play
	if _text_canvas != null:
		_text_canvas.visible = is_play

	if not is_play and prev_mode == MODE_GAMEPLAY:
		clear_transient()
	_apply_camera_dof_for_mode()
	if not is_play:
		_update_backdrop_camera(0.0)


func set_debug_camera_override(active: bool, cam_pos: Vector3 = Vector3.ZERO, look_target: Vector3 = Vector3.ZERO, fov_val: float = BASE_FOV) -> void:
	_debug_cam_active = active
	_debug_cam_pos = cam_pos
	_debug_cam_target = look_target
	_debug_cam_fov = fov_val
	if active and camera_3d != null:
		camera_3d.position = cam_pos
		camera_3d.fov = fov_val
		if cam_pos.distance_squared_to(look_target) > 0.01:
			camera_3d.look_at(look_target, Vector3.UP)


func _process(delta: float) -> void:
	if not visible:
		return
	if _fade_alpha > 0.0 and _fade_rect != null:
		_fade_alpha = move_toward(_fade_alpha, 0.0, delta * 1.85)
		_fade_rect.color = Color(0.02, 0.025, 0.05, _fade_alpha)
		if _fade_alpha <= 0.005:
			_fade_rect.visible = false

	# 在标题选将页与波间商店期间，自主推进生态动画、天气粒子与慢摇镜头
	if stage_mode != MODE_GAMEPLAY:
		_backdrop_time += delta
		if biome_3d != null:
			biome_3d.tick(delta)
		if vfx_3d != null:
			var center_2d := GameConstants.ARENA_RECT.get_center()
			if stage_mode == MODE_TITLE_ORBIT:
				center_2d.y -= 520.0
			vfx_3d.tick_weather_only(center_2d)
		_update_backdrop_camera(delta)


func _update_backdrop_camera(_delta: float) -> void:
	if camera_3d == null or _debug_cam_active:
		return
	var cx := StageCoords.ARENA_W_3D * 0.5
	var cz := StageCoords.ARENA_D_3D * 0.5
	var t := _backdrop_time
	if stage_mode == MODE_TITLE_ORBIT:
		# 黄金英雄全景慢摇：完整展现北侧圣堂/三重鸟居/悬链巨碑/冰川肋骨/三层星盘与天幕奇观
		var sway_x := sin(t * 0.22) * 7.8
		var bob_y := sin(t * 0.34) * 0.45
		var drift_z := cos(t * 0.17) * 1.6
		camera_3d.fov = 44.0
		camera_3d.position = Vector3(cx + sway_x, 8.2 + bob_y, 14.5 + drift_z)
		camera_3d.look_at(Vector3(cx + sway_x * 0.28, 4.8, -14.0), Vector3.UP)
	elif stage_mode == MODE_SHOP_PREVIEW:
		# 静谧休整高视点：略抬高视角俯瞰即将迎战的下一波生态舞台
		var sway_x := sin(t * 0.14) * 4.5
		camera_3d.fov = 40.0
		camera_3d.position = Vector3(cx + sway_x, 12.6, cz + 11.5)
		camera_3d.look_at(Vector3(cx, 2.2, 2.5), Vector3.UP)


func apply_biome(biome_id: String) -> BiomeDef:
	current_biome_id = biome_id
	var def := biome_3d.apply_biome(biome_id)
	entity_bridge.set_biome(biome_id)
	vfx_3d.apply_biome_weather(def)
	if ground_scars != null:
		ground_scars.clear_all()
	_boss_stance_active = false
	_boss_stance_blend = 0.0
	_boss_sweep_timer = 0.0
	_phase2_active = false
	_phase2_sweep_timer = 0.0
	_wave_tension = 0.0
	_mythic_env_flash = 0.0

	_configure_sky_and_atmosphere(def)
	return def


func _configure_sky_and_atmosphere(def: BiomeDef) -> void:
	_base_amb_color = Color(0.42, 0.44, 0.58)
	_base_sun_color = def.light_color.lerp(Color(1.0, 0.97, 0.92), 0.58)

	match def.id:
		"lyonar":
			_base_fog_color = Color(0.18, 0.15, 0.16)
			_boss_fog_color = Color(0.24, 0.16, 0.10)
			_phase2_fog_color = Color(0.28, 0.14, 0.08)
			_base_amb_color = Color(0.48, 0.46, 0.52)
			_phase2_amb_color = Color(0.46, 0.34, 0.28)
			_phase2_sun_color = Color(1.0, 0.72, 0.36)
			_base_sun_energy = 1.38
			_set_sky_params(0, Color(0.08, 0.10, 0.18), Color(0.32, 0.25, 0.19), Color(1.0, 0.84, 0.44), Color(1.0, 0.62, 0.32))
		"songhai":
			_base_fog_color = Color(0.16, 0.075, 0.10)
			_boss_fog_color = Color(0.24, 0.055, 0.08)
			_phase2_fog_color = Color(0.30, 0.045, 0.075)
			_base_amb_color = Color(0.48, 0.36, 0.42)
			_phase2_amb_color = Color(0.48, 0.20, 0.26)
			_phase2_sun_color = Color(1.0, 0.44, 0.42)
			_base_sun_energy = 1.24
			_set_sky_params(1, Color(0.06, 0.03, 0.08), Color(0.24, 0.08, 0.11), Color(1.0, 0.36, 0.34), Color(1.0, 0.52, 0.32))
		"abyssian":
			_base_fog_color = Color(0.10, 0.055, 0.18)
			_boss_fog_color = Color(0.17, 0.045, 0.26)
			_phase2_fog_color = Color(0.24, 0.04, 0.32)
			_base_amb_color = Color(0.40, 0.34, 0.56)
			_phase2_amb_color = Color(0.42, 0.22, 0.58)
			_phase2_sun_color = Color(0.95, 0.52, 1.0)
			_base_sun_energy = 1.18
			_set_sky_params(2, Color(0.03, 0.015, 0.07), Color(0.13, 0.055, 0.22), Color(0.76, 0.32, 1.0), Color(1.0, 0.38, 0.82))
		"vanar":
			_base_fog_color = Color(0.065, 0.13, 0.22)
			_boss_fog_color = Color(0.055, 0.17, 0.28)
			_phase2_fog_color = Color(0.045, 0.22, 0.30)
			_base_amb_color = Color(0.38, 0.50, 0.64)
			_phase2_amb_color = Color(0.28, 0.56, 0.66)
			_phase2_sun_color = Color(0.62, 0.96, 1.0)
			_base_sun_energy = 1.28
			_set_sky_params(3, Color(0.025, 0.05, 0.12), Color(0.08, 0.17, 0.28), Color(0.28, 0.96, 0.84), Color(0.46, 0.44, 1.0))
		_:
			# 第 5 生态：裂隙穹核（深邃星海靛蓝 + 青蓝/星金时空辉光，彻底柔化地平线边界）
			_base_fog_color = Color(0.032, 0.030, 0.082)
			_boss_fog_color = Color(0.055, 0.040, 0.135)
			_phase2_fog_color = Color(0.082, 0.048, 0.175)
			_base_amb_color = Color(0.36, 0.38, 0.58)
			_phase2_amb_color = Color(0.42, 0.38, 0.64)
			_phase2_sun_color = Color(0.88, 0.92, 1.0)
			_base_sun_energy = 1.32
			_set_sky_params(4, Color(0.015, 0.015, 0.058), Color(0.042, 0.040, 0.115), Color(0.45, 0.92, 1.0), Color(0.76, 0.36, 1.0))

	if world_env and world_env.environment:
		var env := world_env.environment
		env.ambient_light_color = _base_amb_color
		env.fog_light_color = _base_fog_color
		env.volumetric_fog_emission = _base_fog_color
		env.background_color = def.void_bg.darkened(0.25)
	if sun_light:
		sun_light.light_color = _base_sun_color
		sun_light.light_energy = _base_sun_energy


func _set_sky_params(mode: int, zenith: Color, horizon: Color, acc1: Color, acc2: Color) -> void:
	if _sky_mat == null:
		return
	_sky_mat.set_shader_parameter("biome_mode", mode)
	_sky_mat.set_shader_parameter("boss_intensity", 0.0)
	_sky_mat.set_shader_parameter("boss_phase2", 0.0)
	_sky_mat.set_shader_parameter("wave_tension", 0.0)
	_sky_mat.set_shader_parameter("sky_zenith", zenith)
	_sky_mat.set_shader_parameter("sky_horizon", horizon)
	_sky_mat.set_shader_parameter("accent_color", acc1)
	_sky_mat.set_shader_parameter("accent_secondary", acc2)


## Boss 登场时触发 1.45s 不中断平滑拉镜定场 + 远景巨构点燃 + 天幕变化
func trigger_boss_entrance_drama() -> void:
	_boss_stance_active = true
	_boss_sweep_timer = _boss_sweep_duration
	if biome_3d != null:
		biome_3d.set_boss_drama(true)


## Boss 50% HP 进二阶段触发全场景异变（巨构抬升/星环狂转/血月膨大/极光暴走 + 1.35s 广角震慑拉镜）
func trigger_boss_phase2_drama() -> void:
	if _phase2_active:
		return
	_phase2_active = true
	_boss_stance_active = true
	_phase2_sweep_timer = _phase2_sweep_duration
	if biome_3d != null:
		biome_3d.set_boss_phase2(true)
	if vfx_3d != null:
		vfx_3d.set_weather_overdrive(2.15)


func set_wave_tension(tension: float) -> void:
	_wave_tension = clampf(tension, 0.0, 1.0)
	if biome_3d != null:
		biome_3d.set_wave_tension(_wave_tension)


## 供自动化展示脚本（StageShowcase / ManualScreenshotCapture）直接锁定至常态/Boss1/Boss2 巅峰态
func debug_set_boss_drama_peak(active: bool, phase2: bool = false) -> void:
	_boss_stance_active = active or phase2
	_boss_stance_blend = 1.0 if _boss_stance_active else 0.0
	_boss_sweep_timer = _boss_sweep_duration * 0.52 if (active and not phase2) else 0.0
	_phase2_active = phase2
	_phase2_sweep_timer = _phase2_sweep_duration * 0.52 if phase2 else 0.0
	if biome_3d != null:
		biome_3d.set_boss_drama(_boss_stance_active)
		biome_3d.boss_drama_intensity = 1.0 if _boss_stance_active else 0.0
		biome_3d.set_boss_phase2(phase2)
		biome_3d.boss_phase2_intensity = 1.0 if phase2 else 0.0
	if vfx_3d != null:
		vfx_3d.set_weather_overdrive(2.15 if phase2 else 1.0)
	_apply_camera_and_atmosphere(0.0, Vector2.ZERO)


func snap_camera_to(pos_2d: Vector2) -> void:
	_focus_pos_2d = _clamp_camera_focus_2d(pos_2d)
	_smooth_focus_3d = StageCoords.to_3d(_focus_pos_2d, 0.0)
	var r := GameConstants.ARENA_RECT
	_north_tilt_blend = clampf(1.0 - (_focus_pos_2d.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
	_apply_camera_and_atmosphere(0.0, Vector2.ZERO)


func clear_transient() -> void:
	_floating_texts.clear()
	_world_labels.clear()
	_had_canvas_items = false
	_fov_punch = 0.0
	_boss_stance_active = false
	_boss_stance_blend = 0.0
	_boss_sweep_timer = 0.0
	_phase2_active = false
	_phase2_sweep_timer = 0.0
	_wave_tension = 0.0
	_mythic_env_flash = 0.0
	if biome_3d != null:
		biome_3d.set_boss_drama(false)
		biome_3d.set_boss_phase2(false)
		biome_3d.set_wave_tension(0.0)
	if ground_scars != null:
		ground_scars.clear_all()
	if camera_3d and not _debug_cam_active:
		camera_3d.fov = BASE_FOV
		camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG, 0.0, 0.0)
	entity_bridge.clear_all()
	vfx_3d.clear_transient()
	vfx_3d.set_weather_overdrive(1.0)
	if _text_canvas:
		_text_canvas.queue_redraw()


func _on_boss_phase_changed(_boss: Node, phase: int, _boss_id: String) -> void:
	if phase >= 2 and stage_mode == MODE_GAMEPLAY:
		trigger_boss_phase2_drama()


func _on_spawn_ground_scar(pos: Vector2, kind: String, radius_px: float, tint: Color) -> void:
	if ground_scars != null and stage_mode == MODE_GAMEPLAY:
		ground_scars.spawn_scar(pos, kind, radius_px, tint)


func _on_mythic_beat_resonance(pos: Vector2, faction: String, _with_impact_frame: bool) -> void:
	if stage_mode != MODE_GAMEPLAY:
		return
	var fcol := DataDB.get_faction_color(faction)
	_mythic_env_flash = 1.0
	if biome_3d != null:
		biome_3d.trigger_mythic_resonance(fcol.lerp(Color.WHITE, 0.25))
	# 5★ 神话落点同步留下一枚克制渐隐战痕
	if ground_scars != null:
		var scar_kind := "scorch"
		var scar_tint := Color(1.0, 0.85, 0.72, 0.68)
		match faction:
			"lyonar":
				scar_kind = "holy"
				scar_tint = Color(1.0, 0.90, 0.55, 0.66)
			"songhai":
				scar_kind = "scorch"
				scar_tint = Color(1.0, 0.65, 0.58, 0.68)
			"abyssian":
				scar_kind = "void"
				scar_tint = Color(0.88, 0.58, 1.0, 0.70)
			"vanar":
				scar_kind = "frost"
				scar_tint = Color(0.75, 0.94, 1.0, 0.66)
		ground_scars.spawn_scar(pos, scar_kind, 185.0, scar_tint)


func _on_ultimate_scar(hero_id: String, pos: Vector2) -> void:
	if stage_mode != MODE_GAMEPLAY or ground_scars == null:
		return
	var kind := "holy"
	var tint := Color(1.0, 0.92, 0.58, 0.72)
	match hero_id:
		"songhai_general":
			kind = "scorch"
			tint = Color(1.0, 0.58, 0.56, 0.72)
		"abyssian_general":
			kind = "void"
			tint = Color(0.88, 0.52, 1.0, 0.74)
		"vanar_general":
			kind = "frost"
			tint = Color(0.76, 0.95, 1.0, 0.72)
	ground_scars.spawn_scar(pos, kind, 240.0, tint)
	_mythic_env_flash = 1.0
	if biome_3d != null:
		biome_3d.trigger_mythic_resonance(tint)


func spawn_floating_text(pos_2d: Vector2, text: String, color: Color, scale_val: float) -> void:
	var is_crit_num := text.ends_with("!") and text.substr(0, text.length() - 1).is_valid_int()
	var is_plain_num := text.is_valid_int()
	var is_dmg_num := is_plain_num or is_crit_num

	if is_dmg_num:
		var mode := GameState.settings.damage_numbers_mode
		if mode == SettingsStore.DMG_TEXT_OFF:
			return
		if mode == SettingsStore.DMG_TEXT_CRITS_ONLY and not is_crit_num:
			return
		var dmg_val := int(text.substr(0, text.length() - 1) if is_crit_num else text)
		for i in range(_floating_texts.size() - 1, -1, -1):
			var ft := _floating_texts[i]
			if not bool(ft.get("is_dmg", false)):
				continue
			if bool(ft.get("is_crit", false)) != is_crit_num:
				continue
			var age := float(ft["max_life"]) - float(ft["life"])
			if age <= 0.16 and (ft["world_pos"] as Vector2).distance_squared_to(pos_2d) <= 2704.0:
				var next_val := int(ft.get("dmg_val", 0)) + dmg_val
				ft["dmg_val"] = next_val
				ft["text"] = ("%d!" % next_val) if is_crit_num else str(next_val)
				ft["life"] = float(ft["max_life"])
				ft["scale"] = minf(1.65, float(ft["scale"]) + 0.06)
				return

	if _floating_texts.size() >= GameConstants.MAX_FLOATING_TEXTS:
		_floating_texts.pop_front()
	_floating_texts.append({
		"world_pos": pos_2d,
		"rise_m": 0.0,
		"text": text,
		"color": color,
		"life": 0.78 if not is_dmg_num else 0.68,
		"max_life": 0.78 if not is_dmg_num else 0.68,
		"scale": scale_val,
		"is_dmg": is_dmg_num,
		"is_crit": is_crit_num,
		"dmg_val": int(text.substr(0, text.length() - 1) if is_crit_num else (text if is_plain_num else "0")),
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
	orbs: Array,
	spawn_portals: Array = [],
	orbit_rings: Array = []
) -> void:
	biome_3d.tick(delta)
	if ground_scars != null:
		ground_scars.tick(delta)

	var p_pos := player.global_position if (player != null and is_instance_valid(player)) else _focus_pos_2d
	_focus_pos_2d = _clamp_camera_focus_2d(p_pos)
	var target_f3 := StageCoords.to_3d(_focus_pos_2d, 0.0)
	_smooth_focus_3d = _smooth_focus_3d.lerp(target_f3, minf(1.0, 8.2 * delta))

	# 渐进抬头权重：北移平滑拉升至 1.0（优雅露出圣堂/鸟居/冰拱/星盘），南移沉回 0.0（保证走位与预警清晰）
	var r := GameConstants.ARENA_RECT
	var target_north := clampf(1.0 - (_focus_pos_2d.y - r.position.y) / maxf(1.0, r.size.y), 0.0, 1.0)
	_north_tilt_blend = lerpf(_north_tilt_blend, target_north, minf(1.0, 4.2 * delta))

	if _fov_punch != 0.0:
		_fov_punch = move_toward(_fov_punch, 0.0, 6.8 * delta)
	if _mythic_env_flash > 0.0:
		_mythic_env_flash = move_toward(_mythic_env_flash, 0.0, delta * 2.5)

	_boss_stance_blend = move_toward(_boss_stance_blend, 1.0 if _boss_stance_active else 0.0, delta * 1.15)
	if _boss_sweep_timer > 0.0:
		_boss_sweep_timer = maxf(0.0, _boss_sweep_timer - delta)
	if _phase2_sweep_timer > 0.0:
		_phase2_sweep_timer = maxf(0.0, _phase2_sweep_timer - delta)

	_apply_camera_and_atmosphere(delta, shake_offset_2d)

	entity_bridge.sync_frame(delta, player, enemies, ground_fields, interactables, destructibles, orbs, spawn_portals)
	vfx_3d.tick(delta, p_pos, projectiles, black_holes, orbit_rings)
	vfx_3d.fill_post_shader_params(_shockwave_mat, self, black_holes)
	_collect_world_labels(interactables, enemies)
	_tick_floating_texts(delta)


func _compute_bell_curve(timer: float, duration: float) -> float:
	if timer <= 0.0 or duration <= 0.01:
		return 0.0
	var elapsed := duration - timer
	var t1 := duration * 0.30
	var t2 := duration * 0.68
	if elapsed < t1:
		return smoothstep(0.0, t1, elapsed)
	elif elapsed < t2:
		return 1.0
	return 1.0 - smoothstep(t2, duration, elapsed)


func _apply_camera_and_atmosphere(_delta: float, shake_offset_2d: Vector2) -> void:
	var sweep_k := _compute_bell_curve(_boss_sweep_timer, _boss_sweep_duration)
	var p2_sweep_k := _compute_bell_curve(_phase2_sweep_timer, _phase2_sweep_duration)

	if camera_3d != null and not _debug_cam_active and stage_mode == MODE_GAMEPLAY:
		var shake_3d := Vector3(
			shake_offset_2d.x * StageCoords.INV_PPM * 0.85,
			0.0,
			shake_offset_2d.y * StageCoords.INV_PPM * 0.85
		)
		# 渐进抬头构图偏移：北半场略压低机位、微抬头 +3.0°，南半场稳住俯角保走位
		var tilt_pitch := lerpf(-0.9, 3.0, _north_tilt_blend)
		var tilt_off := Vector3(0.0, lerpf(0.30, -0.60, _north_tilt_blend), lerpf(-0.35, 0.95, _north_tilt_blend))

		var extra_off := (
			BOSS_STANCE_OFFSET * _boss_stance_blend
			+ BOSS_SWEEP_EXTRA_OFFSET * sweep_k
			+ PHASE2_SWEEP_EXTRA_OFFSET * p2_sweep_k
			+ tilt_off
		)
		var pitch_lift := 0.70 * _boss_stance_blend + 1.95 * sweep_k + 2.40 * p2_sweep_k + tilt_pitch
		var fov_extra := 1.4 * _boss_stance_blend + 3.0 * sweep_k + 3.6 * p2_sweep_k
		camera_3d.position = _smooth_focus_3d + CAM_OFFSET_3D + extra_off + shake_3d
		camera_3d.rotation_degrees = Vector3(BASE_PITCH_DEG + pitch_lift, 0.0, 0.0)
		camera_3d.fov = BASE_FOV + fov_extra + _fov_punch

	var p1 := biome_3d.boss_drama_intensity if biome_3d != null else 0.0
	var p2 := biome_3d.boss_phase2_intensity if biome_3d != null else 0.0
	var wt := _wave_tension

	if _sky_mat != null:
		_sky_mat.set_shader_parameter("boss_intensity", p1)
		_sky_mat.set_shader_parameter("boss_phase2", p2)
		_sky_mat.set_shader_parameter("wave_tension", wt)
	if world_env and world_env.environment:
		var env := world_env.environment
		var fcol := _base_fog_color.lerp(_boss_fog_color, p1).lerp(_phase2_fog_color, p2)
		env.fog_light_color = fcol
		env.fog_density = lerpf(0.0026, 0.0034, maxf(p1, wt * 0.55)) + 0.0005 * p2
		env.ambient_light_color = _base_amb_color.lerp(_phase2_amb_color, p2)
		if env.volumetric_fog_enabled:
			env.volumetric_fog_emission = fcol
			env.volumetric_fog_density = lerpf(0.0015, 0.0024, maxf(p1 * 0.6, p2))
			env.volumetric_fog_emission_energy = 0.024 + 0.025 * p1 + 0.042 * p2 + 0.045 * _mythic_env_flash
	if sun_light != null:
		sun_light.light_color = _base_sun_color.lerp(_phase2_sun_color, p2)
		sun_light.light_energy = _base_sun_energy * lerpf(1.0, 0.85, p1) * lerpf(1.0, 0.90, p2) * (1.0 - 0.08 * wt) + 0.35 * _mythic_env_flash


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


func _clamp_camera_focus_2d(raw_pos: Vector2) -> Vector2:
	var r := GameConstants.ARENA_RECT
	return Vector2(
		clampf(raw_pos.x, r.position.x + 340.0, r.end.x - 340.0),
		clampf(raw_pos.y, r.position.y + 130.0, r.end.y - 360.0)
	)


func _on_mythic_camera_punch(fov_delta: float) -> void:
	_fov_punch = clampf(_fov_punch + fov_delta, -3.5, 2.5)


func _collect_world_labels(interactables: Array, enemies: Array) -> void:
	_world_labels.clear()
	for it_raw in interactables:
		if not is_instance_valid(it_raw):
			continue
		var it: ArenaInteractable = it_raw
		if it.is_used:
			continue
		var meta := it.get_indicator_meta()
		var ratio := clampf(it.charge / maxf(0.01, it.charge_needed), 0.0, 1.0) if it.kind != "chest" else 0.0
		_world_labels.append({
			"world_pos": it.global_position,
			"y_h": 1.68,
			"text": str(meta.get("label", "机关")),
			"color": meta.get("color", Color("#ffd166")),
			"progress": ratio,
			"show_bar": it.kind != "chest" and it.charge > 0.01,
		})
	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		if e.is_dead or not e.is_elite:
			continue
		var affix_txt: String = str(e.get("affix_label")) if e.get("affix_label") != null else ""
		if not affix_txt.is_empty():
			_world_labels.append({
				"world_pos": e.global_position,
				"y_h": 2.38,
				"text": affix_txt,
				"color": Color("#f3a8ff"),
				"progress": 0.0,
				"show_bar": false,
			})


func _tick_floating_texts(delta: float) -> void:
	for i in range(_floating_texts.size() - 1, -1, -1):
		var ft := _floating_texts[i]
		ft["life"] = float(ft["life"]) - delta
		ft["rise_m"] = float(ft["rise_m"]) + 1.15 * delta
		if float(ft["life"]) <= 0.0:
			_floating_texts.remove_at(i)
	var has_items := not _floating_texts.is_empty() or not _world_labels.is_empty()
	if _text_canvas != null and (has_items or _had_canvas_items):
		_had_canvas_items = has_items
		_text_canvas.queue_redraw()


func _draw_floating_texts_2d() -> void:
	if _font == null:
		return
	var vp_rect := Rect2(Vector2(-40, -40), _text_canvas.size + Vector2(80, 80))

	for wl in _world_labels:
		var spos := project_2d_to_screen(wl["world_pos"], float(wl["y_h"]))
		if not vp_rect.has_point(spos):
			continue
		var txt: String = str(wl["text"])
		var col: Color = wl["color"]
		var fsz := 14
		var tsz := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz)
		var pill_w := tsz.x + 16.0
		var pill_h := 22.0
		var pill_rect := Rect2(spos.x - pill_w * 0.5, spos.y - pill_h * 0.5, pill_w, pill_h)
		_text_canvas.draw_rect(pill_rect, Color(0.04, 0.05, 0.09, 0.82), true)
		_text_canvas.draw_rect(pill_rect, Color(col.r, col.g, col.b, 0.90), false, 1.5)
		_text_canvas.draw_string(_font, Vector2(pill_rect.position.x + 8.0, pill_rect.position.y + 16.0), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, col.lerp(Color.WHITE, 0.25))
		if bool(wl.get("show_bar", false)):
			var bar_w := maxf(54.0, pill_w)
			var bar_rect := Rect2(spos.x - bar_w * 0.5, pill_rect.end.y + 4.0, bar_w, 6.0)
			_text_canvas.draw_rect(bar_rect, Color(0.04, 0.05, 0.09, 0.92), true)
			_text_canvas.draw_rect(Rect2(bar_rect.position, Vector2(bar_w * float(wl["progress"]), 6.0)), col.lerp(Color.WHITE, 0.35), true)

	for ft in _floating_texts:
		var ratio := clampf(float(ft["life"]) / maxf(0.01, float(ft["max_life"])), 0.0, 1.0)
		var alpha := clampf(ratio * 1.45, 0.0, 1.0)
		var col: Color = ft["color"]
		col.a = alpha
		var age := 1.0 - ratio
		var pop := 1.0 + (0.28 * sin(minf(1.0, age * 5.0) * PI) if bool(ft.get("is_crit", false)) else 0.0)
		var sz := int(round(21.0 * float(ft["scale"]) * pop))
		var txt: String = str(ft["text"])
		var tw := _font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz).x
		var spos := project_2d_to_screen(ft["world_pos"], 1.50 + float(ft["rise_m"]))
		var draw_pos := Vector2(spos.x - tw * 0.5, spos.y)
		_text_canvas.draw_string_outline(_font, draw_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, 5, Color(0.03, 0.03, 0.06, alpha * 0.96))
		_text_canvas.draw_string(_font, draw_pos, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, sz, col)
