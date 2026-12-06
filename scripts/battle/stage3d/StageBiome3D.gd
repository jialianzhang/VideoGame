class_name StageBiome3D
extends Node3D

## 真·HD-2D 3D 宏大生态神殿竞技场总构建器（v3.0：5 大生态 PBR + Boss 1/2 阶段异变 + 波次末段/神话共振）
## 职责：
## - 加载五大生态专属 1856×1152 非重复像素大构图地面 + 像素法线贴图 + RGB 材质遮罩 + 云影/水冰菲涅尔着色器
## - 构建万丈深渊动态底层 (云海 / 雾谷流水 / 紫焰暗河 / 冰渊寒雾 / 旋转星河)
## - 调度五大生态独立 3D 巨构建造器 (Lyonar / Songhai / Abyssian / Vanar / RiftCore)
## - 管理外圈守卫方尖碑、跃动双缓冲 PixelFX 火盆、浮岛律动、Boss 1/2 阶段异变与画质档位联动

const BILLBOARD_SHADER_PATH := "res://assets/shaders/hd2d_billboard_sprite.gdshader"
const BEAM_SHADER_PATH := "res://assets/shaders/mythic_beam_3d.gdshader"
const FLOOR_SHADER_PATH := "res://assets/shaders/env_floor_grand.gdshader"
const ABYSS_SHADER_PATH := "res://assets/shaders/env_abyss_surface.gdshader"
const ARCH_TEX_ROOT := "res://assets/art/arena/arch/"

const PILLAR_CELLS: Array[Vector2i] = [
	Vector2i(11, 1), Vector2i(46, 1),
	Vector2i(1, 9), Vector2i(56, 9),
	Vector2i(1, 26), Vector2i(56, 26),
	Vector2i(12, 34), Vector2i(45, 34),
]

const BRAZIER_CELLS: Array[Vector2i] = [
	Vector2i(23, 1), Vector2i(34, 1),
	Vector2i(1, 14), Vector2i(1, 21),
	Vector2i(56, 14), Vector2i(56, 21),
	Vector2i(23, 34), Vector2i(34, 34),
]

const LANDMARK_ANCHORS_M: Array[Vector2] = [
	Vector2(29.0, 6.2),   # 北侧主圣门正前迎宾台
	Vector2(29.0, 29.8),  # 南侧朝圣石阶迎宾台
	Vector2(9.5, 18.0),   # 西翼延伸耳台内厅
	Vector2(48.5, 18.0),  # 东翼延伸耳台内厅
	Vector2(17.5, 10.0),  # 西北庭院圣坛位
	Vector2(40.5, 10.0),  # 东北庭院圣坛位
	Vector2(17.5, 26.0),  # 西南庭院圣坛位
	Vector2(40.5, 26.0),  # 东南庭院圣坛位
]

var current_biome_def: BiomeDef = BiomeDef.new()
var boss_drama_intensity: float = 0.0
var boss_phase2_intensity: float = 0.0
var wave_tension_intensity: float = 0.0

var _floor_mesh: MeshInstance3D
var _floor_mat: ShaderMaterial
var _abyss_mesh: MeshInstance3D
var _abyss_mat: ShaderMaterial
var _sigil_mesh: MeshInstance3D
var _outer_ring_mesh: MeshInstance3D
var _arch_root: Node3D
var _props_root: Node3D

var _flicker_lights: Array[OmniLight3D] = []
var _animated_billboards: Array[Dictionary] = []
var _drama_mats: Array = []
var _drama_lights: Array = []
var _drama_rays: Array = []
var _crystal_mats: Array = []
var _mist_nodes: Array = []
var _floaters: Array = []
var _spinners: Array = []
var _phase2_risers: Array = []

var _boss_drama_target: float = 0.0
var _boss_phase2_target: float = 0.0
var _wave_tension_target: float = 0.0
var _mythic_flash: float = 0.0
var _mythic_tint: Color = Color(1.0, 0.9, 0.55)
var _quality_tier: int = 2
var _env_time: float = 0.0


func _ready() -> void:
	_build_base_surfaces()


func _build_base_surfaces() -> void:
	var cx := StageCoords.ARENA_W_3D * 0.5
	var cz := StageCoords.ARENA_D_3D * 0.5

	_abyss_mesh = MeshInstance3D.new()
	_abyss_mesh.mesh = StageCoords.make_ground_quad(340.0, 260.0)
	_abyss_mesh.position = Vector3(cx, -15.0, cz - 35.0)
	_abyss_mesh.extra_cull_margin = 40.0
	_abyss_mesh.ignore_occlusion_culling = true
	_abyss_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_abyss_mesh)

	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.mesh = StageCoords.make_ground_quad(StageCoords.ARENA_W_3D, StageCoords.ARENA_D_3D)
	_floor_mesh.position = Vector3(cx, 0.0, cz)
	_floor_mesh.extra_cull_margin = 24.0
	_floor_mesh.ignore_occlusion_culling = true
	_floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor_mesh)

	_sigil_mesh = MeshInstance3D.new()
	_sigil_mesh.mesh = StageCoords.make_ground_quad(6.6, 6.6)
	_sigil_mesh.position = Vector3(cx, 0.018, cz)
	_sigil_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sigil_mesh)

	_outer_ring_mesh = MeshInstance3D.new()
	_outer_ring_mesh.mesh = StageCoords.make_ground_quad(9.2, 9.2)
	_outer_ring_mesh.position = Vector3(cx, 0.024, cz)
	_outer_ring_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_outer_ring_mesh)

	_arch_root = Node3D.new()
	add_child(_arch_root)

	_props_root = Node3D.new()
	add_child(_props_root)


func apply_biome(biome_id: String) -> BiomeDef:
	current_biome_def = DataDB.get_biome(biome_id)
	_boss_drama_target = 0.0
	boss_drama_intensity = 0.0
	_boss_phase2_target = 0.0
	boss_phase2_intensity = 0.0
	_wave_tension_target = 0.0
	wave_tension_intensity = 0.0
	_mythic_flash = 0.0

	_update_floor_and_abyss_materials(current_biome_def)
	_rebuild_3d_architecture(current_biome_def)
	_rebuild_3d_props(current_biome_def)
	apply_graphics_quality(_quality_tier)
	return current_biome_def


func set_boss_drama(active: bool) -> void:
	_boss_drama_target = 1.0 if active else 0.0
	if not active:
		_boss_phase2_target = 0.0


func set_boss_phase2(active: bool) -> void:
	_boss_phase2_target = 1.0 if active else 0.0
	if active:
		_boss_drama_target = 1.0


func set_wave_tension(tension: float) -> void:
	_wave_tension_target = clampf(tension, 0.0, 1.0)


func trigger_mythic_resonance(tint: Color) -> void:
	_mythic_flash = 1.0
	_mythic_tint = tint


func apply_graphics_quality(tier: int) -> void:
	_quality_tier = clampi(tier, 0, 2)
	# 雾带随画质分级：电影=100%，平衡=72%，流畅=35%（保留空间氛围同时大幅减低填充率）
	var mist_mult := 1.0 if _quality_tier >= 2 else (0.72 if _quality_tier == 1 else 0.36)
	for entry in _mist_nodes:
		var mn: Node3D = entry.get("node", null)
		var mmat: ShaderMaterial = entry.get("mat", null)
		if is_instance_valid(mn) and mmat != null:
			mn.visible = _quality_tier >= 1 or float(entry.get("base_density", 0.5)) >= 0.52
			mmat.set_shader_parameter("density", float(entry.get("base_density", 0.45)) * mist_mult)
	if _floor_mat != null:
		_floor_mat.set_shader_parameter("cloud_shadow_strength", 0.18 if _quality_tier >= 1 else 0.08)
		_floor_mat.set_shader_parameter("normal_depth", 0.90 if _quality_tier >= 1 else 0.55)


func get_landmark_anchors_2d() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pt_m in LANDMARK_ANCHORS_M:
		out.append(pt_m * StageCoords.PIXELS_PER_METER)
	return out


func tick(delta: float) -> void:
	_env_time += delta
	boss_drama_intensity = move_toward(boss_drama_intensity, _boss_drama_target, delta * 1.15)
	boss_phase2_intensity = move_toward(boss_phase2_intensity, _boss_phase2_target, delta * 0.95)
	wave_tension_intensity = move_toward(wave_tension_intensity, _wave_tension_target, delta * 0.85)
	if _mythic_flash > 0.0:
		_mythic_flash = move_toward(_mythic_flash, 0.0, delta * 2.4)

	var p1 := boss_drama_intensity
	var p2 := boss_phase2_intensity

	if _outer_ring_mesh != null:
		_outer_ring_mesh.rotation.y = _env_time * (0.18 + 0.22 * p1 + 0.55 * p2)

	if _floor_mat != null:
		_floor_mat.set_shader_parameter("boss_intensity", p1)
		_floor_mat.set_shader_parameter("boss_phase2", p2)
		_floor_mat.set_shader_parameter("wave_tension", wave_tension_intensity)
		_floor_mat.set_shader_parameter("mythic_flash", _mythic_flash)
		_floor_mat.set_shader_parameter("mythic_tint", _mythic_tint)
	if _abyss_mat != null:
		_abyss_mat.set_shader_parameter("boss_intensity", p1)
		_abyss_mat.set_shader_parameter("boss_phase2", p2)

	for cm in _crystal_mats:
		if cm != null:
			cm.set_shader_parameter("boss_intensity", p1)
			cm.set_shader_parameter("boss_phase2", p2)

	# 浮空岛与悬吊黑曜巨碑缓慢呼吸律动（兼容二阶段抬升基础位移）
	for fl in _floaters:
		var n: Node3D = fl["node"]
		if is_instance_valid(n):
			var bob := sin(_env_time * float(fl["speed"]) + float(fl["phase"])) * float(fl["amp"]) * (1.0 + 0.45 * p2)
			n.position.y = float(fl["base_y"]) + bob

	# Boss 二阶段专属巨构抬升 + 震颤演出（叠加在 base_pos 或 floater 之上）
	for pr in _phase2_risers:
		var rn: Node3D = pr["node"]
		if not is_instance_valid(rn):
			continue
		var bp: Vector3 = pr["base_pos"]
		var dp: Vector3 = pr["delta_pos"]
		var tr_amp: float = float(pr["tremor"]) * p2
		var tr_off := Vector3.ZERO
		if tr_amp > 0.001:
			var ph := float(pr["phase"])
			tr_off = Vector3(
				sin(_env_time * 24.0 + ph) * tr_amp,
				cos(_env_time * 19.0 + ph * 1.3) * tr_amp * 0.5,
				sin(_env_time * 21.0 - ph) * tr_amp
			)
		var smooth_p2 := smoothstep(0.0, 1.0, p2)
		rn.position.x = bp.x + dp.x * smooth_p2 + tr_off.x
		rn.position.z = bp.z + dp.z * smooth_p2 + tr_off.z
		# 若节点同时是 floater，则叠加 y 抬升；否则直接设置 y
		if _has_floater_node(rn):
			rn.position.y += dp.y * smooth_p2 + tr_off.y
		else:
			rn.position.y = bp.y + dp.y * smooth_p2 + tr_off.y

	# 悬浮符文环 / 圣光轮 / 星盘巨环自转（二阶段倍速狂转！）
	for sp in _spinners:
		var sn: Node3D = sp["node"]
		if is_instance_valid(sn):
			var spd := float(sp["speed"]) * lerpf(1.0, float(sp.get("p2_mult", 3.0)), p2)
			var axis: Vector3 = sp.get("axis", Vector3.UP)
			sn.rotate_object_local(axis, spd * delta)

	# Boss 1/2 阶段 + 神话爆发驱动：远景符文塔/灯笼/光柱/氛围光源能量与色温实时跃升
	for dm in _drama_mats:
		var mat: StandardMaterial3D = dm["mat"]
		if mat != null:
			var e_p1 := lerpf(float(dm["base"]), float(dm["boss"]), p1)
			var e_p2 := lerpf(e_p1, float(dm.get("phase2", float(dm["boss"]) * 1.48)), p2)
			mat.emission_energy_multiplier = e_p2 + _mythic_flash * 0.65
	for dl in _drama_lights:
		var lt: Light3D = dl["light"]
		if is_instance_valid(lt):
			var e_p1 := lerpf(float(dl["base"]), float(dl["boss"]), p1)
			var e_p2 := lerpf(e_p1, float(dl.get("phase2", float(dl["boss"]) * 1.45)), p2)
			lt.light_energy = e_p2 + _mythic_flash * 0.95
			var bc: Color = dl.get("base_col", lt.light_color)
			var p2c: Color = dl.get("phase2_col", bc)
			lt.light_color = bc.lerp(p2c, p2)
	for dr in _drama_rays:
		var rmat: ShaderMaterial = dr["mat"]
		if rmat != null:
			var i_p1 := lerpf(float(dr["base"]), float(dr["boss"]), p1)
			var i_p2 := lerpf(i_p1, float(dr.get("phase2", float(dr["boss"]) * 1.5)), p2)
			rmat.set_shader_parameter("intensity", i_p2 + _mythic_flash * 0.35)
			var rc_b: Color = dr.get("base_col", Color.WHITE)
			var rc_2: Color = dr.get("phase2_col", rc_b)
			rmat.set_shader_parameter("ray_color", rc_b.lerp(rc_2, p2))

	# 边缘火盆与守卫碑摇曳灯光
	var drama_mult := 1.0 + 0.36 * p1 + 0.58 * p2 + 0.16 * wave_tension_intensity + 0.45 * _mythic_flash
	for i in range(_flicker_lights.size()):
		var lt := _flicker_lights[i]
		if is_instance_valid(lt):
			var base_e := float(lt.get_meta("base_energy", 1.8))
			lt.light_energy = base_e * drama_mult * (0.88 + 0.16 * sin(_env_time * (6.0 + 3.0 * p2) + float(i) * 1.5))

	# 守卫方尖碑 & 火盆双缓冲 PixelFX 序列帧推进
	for entry in _animated_billboards:
		if bool(entry.get("dual", false)):
			var pack: Dictionary = entry["pack"]
			var cnt: int = int(entry["count"])
			var fps: float = float(entry["fps"])
			if cnt <= 0:
				continue
			var idx := int(floor((_env_time * fps) + float(entry["phase"]))) % cnt
			StageVfx3D.set_dual_frame_index(entry["color_mat"], entry["light_mat"], pack, idx)
			continue
		var mat: ShaderMaterial = entry["mat"]
		var frames: SpriteFrames = entry["frames"]
		var anim: String = entry["anim"]
		var fps: float = entry["fps"]
		var count: int = entry["count"]
		if count <= 0 or mat == null:
			continue
		var idx := int(floor((_env_time * fps) + float(entry["phase"]))) % count
		var ftex := frames.get_frame_texture(anim, idx)
		if ftex is AtlasTexture:
			var at: AtlasTexture = ftex
			var asz := Vector2(at.atlas.get_size())
			mat.set_shader_parameter("uv_offset", at.region.position / asz)
			mat.set_shader_parameter("uv_scale", at.region.size / asz)


func _has_floater_node(target: Node3D) -> bool:
	for fl in _floaters:
		if fl["node"] == target:
			return true
	return false


func _update_floor_and_abyss_materials(def: BiomeDef) -> void:
	# 1. 万丈深渊底层动态着色器（5 大生态）
	var abyss_sh := SpriteLoader.get_shader(ABYSS_SHADER_PATH)
	if abyss_sh != null:
		_abyss_mat = ShaderMaterial.new()
		_abyss_mat.shader = abyss_sh
		_abyss_mat.render_priority = -20
		_abyss_mat.set_shader_parameter("arena_center_xz", Vector2(StageCoords.ARENA_W_3D * 0.5, StageCoords.ARENA_D_3D * 0.5))
		_abyss_mat.set_shader_parameter("boss_intensity", 0.0)
		_abyss_mat.set_shader_parameter("boss_phase2", 0.0)
		match def.id:
			"lyonar":
				_abyss_mat.set_shader_parameter("abyss_mode", 0)
				_abyss_mat.set_shader_parameter("base_color", Color(0.055, 0.058, 0.10, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.18, 0.16, 0.22, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.95, 0.76, 0.42, 1.0))
			"songhai":
				_abyss_mat.set_shader_parameter("abyss_mode", 1)
				_abyss_mat.set_shader_parameter("base_color", Color(0.055, 0.028, 0.048, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.16, 0.075, 0.105, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.95, 0.44, 0.46, 1.0))
			"abyssian":
				_abyss_mat.set_shader_parameter("abyss_mode", 2)
				_abyss_mat.set_shader_parameter("base_color", Color(0.032, 0.018, 0.062, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.10, 0.048, 0.18, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.86, 0.32, 1.15, 1.0))
			"vanar":
				_abyss_mat.set_shader_parameter("abyss_mode", 3)
				_abyss_mat.set_shader_parameter("base_color", Color(0.025, 0.052, 0.095, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.075, 0.15, 0.24, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.42, 0.88, 1.05, 1.0))
			_:
				_abyss_mat.set_shader_parameter("abyss_mode", 4)
				_abyss_mat.set_shader_parameter("base_color", Color(0.025, 0.022, 0.065, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.095, 0.072, 0.22, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.45, 0.86, 1.15, 1.0))
		_abyss_mesh.material_override = _abyss_mat
	else:
		var fallback_void := StandardMaterial3D.new()
		fallback_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fallback_void.albedo_color = def.void_bg.darkened(0.2)
		_abyss_mesh.material_override = fallback_void

	# 2. 主战场 1856×1152 非重复像素 PBR 大构图地面（Albedo + Normal + Mask）
	var grand_floor_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "floor_grand_%s.png" % def.id)
	var grand_mask_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "floor_mask_%s.png" % def.id)
	var grand_normal_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "floor_normal_%s.png" % def.id)
	var floor_sh := SpriteLoader.get_shader(FLOOR_SHADER_PATH)
	if floor_sh != null and grand_floor_tex != null and grand_mask_tex != null:
		_floor_mat = ShaderMaterial.new()
		_floor_mat.shader = floor_sh
		_floor_mat.set_shader_parameter("floor_albedo", grand_floor_tex)
		_floor_mat.set_shader_parameter("floor_mask", grand_mask_tex)
		if grand_normal_tex != null:
			_floor_mat.set_shader_parameter("floor_normal", grand_normal_tex)
		_floor_mat.set_shader_parameter("normal_depth", 0.90)
		var g_col := Color(
			clampf(def.trim_color.r, 0.2, 1.35),
			clampf(def.trim_color.g, 0.2, 1.35),
			clampf(def.trim_color.b, 0.2, 1.35),
			1.0
		)
		var p2_col := g_col
		var refl_col := Color(0.62, 0.72, 0.92, 1.0)
		var shimmer := 0.0
		match def.id:
			"lyonar":
				p2_col = Color(1.4, 0.85, 0.35, 1.0)
				refl_col = Color(0.95, 0.82, 0.56, 1.0)
				shimmer = 0.45
			"songhai":
				p2_col = Color(1.45, 0.24, 0.28, 1.0)
				refl_col = Color(0.96, 0.46, 0.52, 1.0)
				shimmer = 0.95
			"abyssian":
				p2_col = Color(1.45, 0.38, 1.35, 1.0)
				refl_col = Color(0.68, 0.38, 0.96, 1.0)
			"vanar":
				p2_col = Color(0.45, 1.38, 1.25, 1.0)
				refl_col = Color(0.55, 0.88, 1.0, 1.0)
				shimmer = 0.65
			_:
				p2_col = Color(0.68, 1.28, 1.45, 1.0)
				refl_col = Color(0.76, 0.84, 1.0, 1.0)
				shimmer = 0.35

		_floor_mat.set_shader_parameter("glow_tint", g_col)
		_floor_mat.set_shader_parameter("phase2_glow_tint", p2_col)
		_floor_mat.set_shader_parameter("reflect_tint", refl_col)
		_floor_mat.set_shader_parameter("glow_strength", 0.54 if def.id in ["abyssian", "rift_core"] else 0.34)
		_floor_mat.set_shader_parameter("pulse_speed", 2.1 if def.id in ["abyssian", "rift_core"] else 1.4)
		_floor_mat.set_shader_parameter("water_shimmer", shimmer)
		_floor_mat.set_shader_parameter("cloud_shadow_strength", 0.18)
		_floor_mat.set_shader_parameter("wave_tension", 0.0)
		_floor_mat.set_shader_parameter("boss_intensity", 0.0)
		_floor_mat.set_shader_parameter("boss_phase2", 0.0)
		_floor_mat.set_shader_parameter("mythic_flash", 0.0)
		_floor_mesh.material_override = _floor_mat
	elif grand_floor_tex != null:
		var fmat := StandardMaterial3D.new()
		fmat.albedo_texture = grand_floor_tex
		fmat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		fmat.roughness = 0.80
		_floor_mesh.material_override = fmat

	# 3. 中心圣坛大法阵与动态外环
	var sigil_tex := SpriteLoader.get_texture(def.sigil_path)
	if sigil_tex != null:
		var smat := StandardMaterial3D.new()
		smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		smat.albedo_texture = sigil_tex
		smat.albedo_color = Color(1.0, 1.0, 1.0, 0.72)
		smat.emission_enabled = true
		smat.emission = def.trim_color * 0.24
		smat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		_sigil_mesh.material_override = smat

	var ring_shader := SpriteLoader.get_shader(BEAM_SHADER_PATH)
	if ring_shader != null:
		var rmat := ShaderMaterial.new()
		rmat.shader = ring_shader
		rmat.set_shader_parameter("radial_disc", true)
		rmat.set_shader_parameter("primary_color", def.trim_color)
		rmat.set_shader_parameter("core_color", def.light_color.lerp(Color.WHITE, 0.45))
		rmat.set_shader_parameter("intensity", 0.46)
		rmat.set_shader_parameter("dissolve", 0.38)
		_outer_ring_mesh.material_override = rmat


func _rebuild_3d_architecture(def: BiomeDef) -> void:
	for c in _arch_root.get_children():
		c.queue_free()
	_drama_mats.clear()
	_drama_lights.clear()
	_drama_rays.clear()
	_crystal_mats.clear()
	_mist_nodes.clear()
	_floaters.clear()
	_spinners.clear()
	_phase2_risers.clear()

	var bid := def.id
	var wall_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s.png" % bid)
	var wall_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s_n.png" % bid)
	var wall_r := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s_r.png" % bid)
	var pillar_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "pillar_%s.png" % bid)
	var pillar_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "pillar_%s_n.png" % bid)
	var pillar_r := SpriteLoader.get_texture(ARCH_TEX_ROOT + "pillar_%s_r.png" % bid)
	var trim_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "trim_%s.png" % bid)
	var trim_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "trim_%s_n.png" % bid)
	var trim_r := SpriteLoader.get_texture(ARCH_TEX_ROOT + "trim_%s_r.png" % bid)
	var cap_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "cap_%s.png" % bid)
	var cap_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "cap_%s_n.png" % bid)
	var cap_r := SpriteLoader.get_texture(ARCH_TEX_ROOT + "cap_%s_r.png" % bid)
	var roof_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "roof_%s.png" % bid)
	var roof_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "roof_%s_n.png" % bid)
	var roof_r := SpriteLoader.get_texture(ARCH_TEX_ROOT + "roof_%s_r.png" % bid)
	var banner_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "banner_%s.png" % bid)
	var accent_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "accent_%s.png" % bid)

	var ctx := {
		"drama_mats": _drama_mats,
		"drama_lights": _drama_lights,
		"drama_rays": _drama_rays,
		"crystal_mats": _crystal_mats,
		"mist_nodes": _mist_nodes,
		"floaters": _floaters,
		"spinners": _spinners,
		"phase2_risers": _phase2_risers,
	}

	var wall_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.96, 0.96, 0.98), 0.84, 0.14, Color.BLACK, 0.24, wall_n, wall_r, 0.95)
	var dark_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.54, 0.54, 0.60), 0.92, 0.08, Color.BLACK, 0.18, wall_n, wall_r, 0.85)
	var cap_mat := StageArchKit.make_pixel_mat(cap_tex, Color(0.95, 0.95, 0.97), 0.80, 0.18, Color.BLACK, 0.28, cap_n, cap_r, 0.82)
	var roof_mat := StageArchKit.make_uv_pixel_mat(roof_tex, Color(0.96, 0.96, 0.98), 0.76, 0.20, Color.BLACK, roof_n, roof_r, 1.05)
	var pillar_mat := StageArchKit.make_pixel_mat(pillar_tex, Color(0.98, 0.98, 1.0), 0.78, 0.20, Color.BLACK, 0.30, pillar_n, pillar_r, 0.95)
	var trim_mat := StageArchKit.make_pixel_mat(trim_tex, Color(1.0, 1.0, 1.0), 0.42, 0.48, def.trim_color * 0.20, 0.34, trim_n, trim_r, 0.88)
	var glow_mat := StageArchKit.make_emissive_mat(
		def.light_color.lerp(Color.WHITE, 0.35),
		def.trim_color * 0.92,
		0.22
	)
	var accent_mat := StageArchKit.make_panel_mat(accent_tex, 0.86)

	StageArchKit.register_drama_mat(ctx, glow_mat, 0.82, 1.75, 2.65)
	StageArchKit.register_drama_mat(ctx, accent_mat, 0.82, 1.60, 2.35)

	var mats := {
		"wall": wall_mat,
		"dark": dark_mat,
		"cap": cap_mat,
		"roof": roof_mat,
		"pillar": pillar_mat,
		"trim": trim_mat,
		"glow": glow_mat,
		"accent": accent_mat,
		"wall_tex": wall_tex,
		"wall_n": wall_n,
		"trim_tex": trim_tex,
		"trim_n": trim_n,
		"trim_r": trim_r,
		"banner_tex": banner_tex,
		"sakura_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "foliage_sakura.png"),
		"statue_lyonar_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "statue_lyonar.png"),
		"lantern_songhai_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "lantern_songhai.png"),
		"ice_monolith_vanar_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "ice_monolith_vanar.png"),
		"void_brazier_abyssian_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "void_brazier_abyssian.png"),
		"astral_pylon_rift_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "astral_pylon_rift.png"),
		"mist_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "mist_ribbon.png"),
		"rune_ring_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "rune_ring_abyss.png"),
		"astrolabe_ring_tex": SpriteLoader.get_texture(ARCH_TEX_ROOT + "astrolabe_ring.png"),
	}

	match bid:
		"lyonar":
			StageBiomeLyonar.build(_arch_root, def, mats, ctx)
		"songhai":
			StageBiomeSonghai.build(_arch_root, def, mats, ctx)
		"abyssian":
			StageBiomeAbyssian.build(_arch_root, def, mats, ctx)
		"vanar":
			StageBiomeVanar.build(_arch_root, def, mats, ctx)
		"rift_core":
			StageBiomeRiftCore.build(_arch_root, def, mats, ctx)
		_:
			StageBiomeAbyssian.build(_arch_root, def, mats, ctx)


func _rebuild_3d_props(def: BiomeDef) -> void:
	for c in _props_root.get_children():
		c.queue_free()
	_flicker_lights.clear()
	_animated_billboards.clear()

	var wall_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s.png" % def.id)
	var wall_n := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s_n.png" % def.id)
	var stone_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.86, 0.86, 0.92), 0.78, 0.18, Color.BLACK, 0.42, wall_n)
	var glow_mat := StageArchKit.make_emissive_mat(Color.WHITE, def.trim_color * 0.85, 0.25)

	var pack := SpriteLoader.get_unit_pack(def.pillar_unit)
	for cell in PILLAR_CELLS:
		var p3 := Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
		var holder := Node3D.new()
		holder.position = p3
		_props_root.add_child(holder)

		StageArchKit.spawn_bevel_box(holder, Vector3(1.24, 0.36, 1.24), Vector3(0.0, 0.18, 0.0), stone_mat, true, Vector3.ZERO, 0.07)
		if not pack.is_empty():
			var anim := "breathing" if (pack["frames"] as SpriteFrames).has_animation("breathing") else "idle"
			_attach_animated_billboard(holder, pack["frames"], anim, 2.45, Color.WHITE, def.trim_color * 0.55, 0.45, Vector3(0.0, 0.24, 0.05))
		else:
			StageArchKit.spawn_bevel_box(holder, Vector3(0.65, 2.4, 0.65), Vector3(0.0, 1.38, 0.0), stone_mat, true, Vector3.ZERO, 0.08)
			StageArchKit.spawn_box(holder, Vector3(0.26, 1.6, 0.72), Vector3(0.0, 1.45, 0.0), glow_mat, false)

		_spawn_prop_light(holder, Vector3(0.0, 1.9, 0.35), def.light_color, 1.55, 7.6)

	var brazier_pack := SpriteLoader.get_fx_pack(def.brazier_fx)
	for cell in BRAZIER_CELLS:
		var p3 := Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
		var holder := Node3D.new()
		holder.position = p3
		_props_root.add_child(holder)

		StageArchKit.spawn_cylinder(holder, 0.52, 0.64, 0.66, 8, Vector3(0.0, 0.33, 0.0), stone_mat, true)
		if not brazier_pack.is_empty():
			_attach_dual_pixelfx_billboard(holder, brazier_pack, 2.05, Vector3(0.0, 0.52, 0.02))
		_spawn_prop_light(holder, Vector3(0.0, 1.55, 0.15), def.light_color, 2.25, 9.2)


func _attach_dual_pixelfx_billboard(parent: Node3D, pack: Dictionary, height_m: float, offset: Vector3) -> void:
	var cell_sz: Vector2 = pack["cell_size"]
	var aspect := cell_sz.x / maxf(1.0, cell_sz.y)
	var cnt := maxi(1, int(pack.get("count", 1)))
	var fps := maxf(8.0, float(pack.get("fps", 16.0)))

	var mi := MeshInstance3D.new()
	mi.mesh = StageCoords.make_standing_quad(height_m * aspect, height_m)
	mi.position = offset
	mi.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	mi.extra_cull_margin = 8.0
	mi.ignore_occlusion_culling = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mats := StageVfx3D.create_dual_material_pair(6)
	var cmat: ShaderMaterial = mats["color_mat"]
	var lmat: ShaderMaterial = mats["light_mat"]
	StageVfx3D.bind_pack_to_dual_materials(cmat, lmat, pack, Color(1.18, 1.15, 1.10, 1.0), 1.0, false, 1.15)
	StageVfx3D.set_dual_frame_index(cmat, lmat, pack, 0)
	mi.material_override = cmat
	parent.add_child(mi)

	_animated_billboards.append({
		"dual": true,
		"pack": pack,
		"color_mat": cmat,
		"light_mat": lmat,
		"fps": fps,
		"count": cnt,
		"phase": randf() * float(cnt),
	})


func _attach_animated_billboard(
	parent: Node3D,
	frames: SpriteFrames,
	anim: String,
	height_m: float,
	mod_col: Color,
	outline_col: Color,
	self_illum: float,
	offset: Vector3,
	outline_w: float = 1.0
) -> void:
	if frames == null or not frames.has_animation(anim):
		return
	var fcount := frames.get_frame_count(anim)
	if fcount <= 0:
		return
	var first_tex := frames.get_frame_texture(anim, 0)
	if not (first_tex is AtlasTexture):
		return
	var at: AtlasTexture = first_tex
	var aspect := at.region.size.x / maxf(1.0, at.region.size.y)

	var mi := MeshInstance3D.new()
	mi.mesh = StageCoords.make_standing_quad(height_m * aspect, height_m)
	mi.position = offset
	mi.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	mi.extra_cull_margin = 8.0
	mi.ignore_occlusion_culling = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if outline_w > 0.05 else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var sm := ShaderMaterial.new()
	sm.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	sm.set_shader_parameter("sprite_tex", at.atlas)
	var asz := Vector2(at.atlas.get_size())
	sm.set_shader_parameter("uv_offset", at.region.position / asz)
	sm.set_shader_parameter("uv_scale", at.region.size / asz)
	sm.set_shader_parameter("modulate_color", mod_col)
	sm.set_shader_parameter("outline_color", outline_col)
	sm.set_shader_parameter("outline_width", outline_w)
	sm.set_shader_parameter("self_illum", self_illum)
	mi.material_override = sm
	parent.add_child(mi)

	_animated_billboards.append({
		"mat": sm,
		"frames": frames,
		"anim": anim,
		"fps": frames.get_animation_speed(anim),
		"count": fcount,
		"phase": randf() * float(fcount),
	})


func _spawn_prop_light(parent: Node3D, pos: Vector3, col: Color, energy: float, rng_range: float) -> void:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0))
	lt.light_energy = energy
	lt.omni_range = rng_range
	lt.omni_attenuation = 1.3
	lt.shadow_enabled = false
	lt.set_meta("base_energy", energy)
	parent.add_child(lt)
	_flicker_lights.append(lt)
