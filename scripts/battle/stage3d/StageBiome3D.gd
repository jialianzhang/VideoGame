class_name StageBiome3D
extends Node3D

## 真·HD-2D 3D 宏大生态神殿竞技场总构建器
## 职责：
## - 加载四大生态专属 1856×1152 非重复大构图地面贴图 + RGB 材质遮罩 + 高级地面像素着色器
## - 构建万丈深渊动态底层 (云海 / 雾谷流水 / 紫焰暗河 / 冰渊寒雾)
## - 调度四大生态独立 3D 巨构建造器 (StageBiomeLyonar / Songhai / Abyssian / Vanar)
## - 管理外圈守卫方尖碑、跃动 PixelFX 火盆、浮岛律动与 Boss 剧变演出能量跃升
## - 对外暴露 8 个建筑仪式地标槽位供 WaveDirector 锚定刷新宝箱/圣坛/生态符阵

const BILLBOARD_SHADER_PATH := "res://assets/shaders/hd2d_billboard_sprite.gdshader"
const BEAM_SHADER_PATH := "res://assets/shaders/mythic_beam_3d.gdshader"
const FLOOR_SHADER_PATH := "res://assets/shaders/env_floor_grand.gdshader"
const ABYSS_SHADER_PATH := "res://assets/shaders/env_abyss_surface.gdshader"
const ARCH_TEX_ROOT := "res://assets/art/arena/arch/"

# 严格贴合 58×36 外圈边缘的 8 座守卫方尖碑与 8 座祭坛火盆（中场 100% 通透）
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

# 8 个具备建筑仪式感的地标交互锚点（单位：米，与 floor_grand_<biome>.png 地面圣坛雕纹严丝合缝）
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
var _floaters: Array = []
var _spinners: Array = []

var _boss_drama_target: float = 0.0
var _env_time: float = 0.0


func _ready() -> void:
	_build_base_surfaces()


func _build_base_surfaces() -> void:
	var cx := StageCoords.ARENA_W_3D * 0.5
	var cz := StageCoords.ARENA_D_3D * 0.5

	# 1. 万丈深渊辽阔底层平面 (y = -15.0m, 340m × 260m 承接云海/暗河/寒雾着色器)
	_abyss_mesh = MeshInstance3D.new()
	_abyss_mesh.mesh = StageCoords.make_ground_quad(340.0, 260.0)
	_abyss_mesh.position = Vector3(cx, -15.0, cz - 35.0)
	_abyss_mesh.extra_cull_margin = 40.0
	_abyss_mesh.ignore_occlusion_culling = true
	_abyss_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_abyss_mesh)

	# 2. 58m × 36m 宏大主战场地面（采样非重复大尺度像素构图）
	_floor_mesh = MeshInstance3D.new()
	_floor_mesh.mesh = StageCoords.make_ground_quad(StageCoords.ARENA_W_3D, StageCoords.ARENA_D_3D)
	_floor_mesh.position = Vector3(cx, 0.0, cz)
	_floor_mesh.extra_cull_margin = 24.0
	_floor_mesh.ignore_occlusion_culling = true
	_floor_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_floor_mesh)

	# 3. 中心圣坛大法阵与缓慢旋转的能量外环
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

	_update_floor_and_abyss_materials(current_biome_def)
	_rebuild_3d_architecture(current_biome_def)
	_rebuild_3d_props(current_biome_def)
	return current_biome_def


func set_boss_drama(active: bool) -> void:
	_boss_drama_target = 1.0 if active else 0.0


## 返回 2D 逻辑像素坐标系下的 8 个建筑地标槽位（供 WaveDirector 锚定交互机关）
func get_landmark_anchors_2d() -> Array[Vector2]:
	var out: Array[Vector2] = []
	for pt_m in LANDMARK_ANCHORS_M:
		out.append(pt_m * StageCoords.PIXELS_PER_METER)
	return out


func tick(delta: float) -> void:
	_env_time += delta
	boss_drama_intensity = move_toward(boss_drama_intensity, _boss_drama_target, delta * 1.15)

	if _outer_ring_mesh != null:
		_outer_ring_mesh.rotation.y = _env_time * (0.18 + 0.24 * boss_drama_intensity)

	if _floor_mat != null:
		_floor_mat.set_shader_parameter("boss_intensity", boss_drama_intensity)
	if _abyss_mat != null:
		_abyss_mat.set_shader_parameter("boss_intensity", boss_drama_intensity)

	# 浮空岛与悬吊黑曜巨碑缓慢呼吸律动
	for fl in _floaters:
		var n: Node3D = fl["node"]
		if is_instance_valid(n):
			n.position.y = float(fl["base_y"]) + sin(_env_time * float(fl["speed"]) + float(fl["phase"])) * float(fl["amp"])

	# 悬浮符文环等自转立体景物
	for sp in _spinners:
		var sn: Node3D = sp["node"]
		if is_instance_valid(sn):
			sn.rotation.y += float(sp["speed"]) * delta

	# Boss 剧变驱动：远景符文塔/灯笼/光柱/氛围光源能量实时跃升
	for dm in _drama_mats:
		var mat: StandardMaterial3D = dm["mat"]
		if mat != null:
			mat.emission_energy_multiplier = lerpf(float(dm["base"]), float(dm["boss"]), boss_drama_intensity)
	for dl in _drama_lights:
		var lt: Light3D = dl["light"]
		if is_instance_valid(lt):
			lt.light_energy = lerpf(float(dl["base"]), float(dl["boss"]), boss_drama_intensity)
	for dr in _drama_rays:
		var rmat: ShaderMaterial = dr["mat"]
		if rmat != null:
			rmat.set_shader_parameter("intensity", lerpf(float(dr["base"]), float(dr["boss"]), boss_drama_intensity))

	# 边缘火盆与守卫碑摇曳灯光
	var drama_mult := 1.0 + 0.42 * boss_drama_intensity
	for i in range(_flicker_lights.size()):
		var lt := _flicker_lights[i]
		if is_instance_valid(lt):
			var base_e := float(lt.get_meta("base_energy", 1.8))
			lt.light_energy = base_e * drama_mult * (0.88 + 0.16 * sin(_env_time * 6.0 + float(i) * 1.5))

	# 守卫方尖碑 & 火盆 PixelFX 序列帧推进
	for entry in _animated_billboards:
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


func _update_floor_and_abyss_materials(def: BiomeDef) -> void:
	# 1. 万丈深渊底层动态着色器
	var abyss_sh := SpriteLoader.get_shader(ABYSS_SHADER_PATH)
	if abyss_sh != null:
		_abyss_mat = ShaderMaterial.new()
		_abyss_mat.shader = abyss_sh
		_abyss_mat.set_shader_parameter("arena_center_xz", Vector2(StageCoords.ARENA_W_3D * 0.5, StageCoords.ARENA_D_3D * 0.5))
		_abyss_mat.set_shader_parameter("boss_intensity", 0.0)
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
			_:
				_abyss_mat.set_shader_parameter("abyss_mode", 3)
				_abyss_mat.set_shader_parameter("base_color", Color(0.025, 0.052, 0.095, 1.0))
				_abyss_mat.set_shader_parameter("mid_color", Color(0.075, 0.15, 0.24, 1.0))
				_abyss_mat.set_shader_parameter("glow_color", Color(0.42, 0.88, 1.05, 1.0))
		_abyss_mesh.material_override = _abyss_mat
	else:
		var fallback_void := StandardMaterial3D.new()
		fallback_void.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fallback_void.albedo_color = def.void_bg.darkened(0.2)
		_abyss_mesh.material_override = fallback_void

	# 2. 主战场 1856×1152 非重复像素大构图地面
	var grand_floor_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "floor_grand_%s.png" % def.id)
	var grand_mask_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "floor_mask_%s.png" % def.id)
	var floor_sh := SpriteLoader.get_shader(FLOOR_SHADER_PATH)
	if floor_sh != null and grand_floor_tex != null and grand_mask_tex != null:
		_floor_mat = ShaderMaterial.new()
		_floor_mat.shader = floor_sh
		_floor_mat.set_shader_parameter("floor_albedo", grand_floor_tex)
		_floor_mat.set_shader_parameter("floor_mask", grand_mask_tex)
		_floor_mat.set_shader_parameter("glow_tint", Color(
			clampf(def.trim_color.r, 0.2, 1.4),
			clampf(def.trim_color.g, 0.2, 1.4),
			clampf(def.trim_color.b, 0.2, 1.4),
			1.0
		))
		_floor_mat.set_shader_parameter("glow_strength", 0.58 if def.id == "abyssian" else 0.36)
		_floor_mat.set_shader_parameter("pulse_speed", 2.2 if def.id == "abyssian" else 1.4)
		_floor_mat.set_shader_parameter("water_shimmer", 0.95 if def.id == "songhai" else (0.55 if def.id == "vanar" else 0.0))
		_floor_mat.set_shader_parameter("boss_intensity", 0.0)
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
	_floaters.clear()
	_spinners.clear()

	var wall_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s.png" % def.id)
	var pillar_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "pillar_%s.png" % def.id)
	var trim_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "trim_%s.png" % def.id)
	var cap_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "cap_%s.png" % def.id)
	var roof_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "roof_%s.png" % def.id)
	var banner_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "banner_%s.png" % def.id)
	var accent_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "accent_%s.png" % def.id)
	var sakura_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "foliage_sakura.png")
	var statue_lyonar_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "statue_lyonar.png")
	var mist_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "mist_ribbon.png")
	var rune_ring_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "rune_ring_abyss.png")

	var ctx := {
		"drama_mats": _drama_mats,
		"drama_lights": _drama_lights,
		"drama_rays": _drama_rays,
		"floaters": _floaters,
		"spinners": _spinners,
	}

	var wall_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.96, 0.96, 0.98), 0.84, 0.12, Color.BLACK, 0.24)
	var dark_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.54, 0.54, 0.60), 0.92, 0.08, Color.BLACK, 0.18)
	var cap_mat := StageArchKit.make_pixel_mat(cap_tex, Color(0.95, 0.95, 0.97), 0.80, 0.16, Color.BLACK, 0.28)
	var roof_mat := StageArchKit.make_uv_pixel_mat(roof_tex, Color(0.96, 0.96, 0.98), 0.76, 0.18)
	var pillar_mat := StageArchKit.make_pixel_mat(pillar_tex, Color(0.98, 0.98, 1.0), 0.78, 0.18, Color.BLACK, 0.30)
	var trim_mat := StageArchKit.make_pixel_mat(trim_tex, Color(1.0, 1.0, 1.0), 0.44, 0.42, def.trim_color * 0.20, 0.34)
	var glow_mat := StageArchKit.make_emissive_mat(
		def.light_color.lerp(Color.WHITE, 0.35),
		def.trim_color * 0.92,
		0.22
	)
	var accent_mat := StageArchKit.make_panel_mat(accent_tex, 0.86)

	StageArchKit.register_drama_mat(ctx, glow_mat, 0.82, 1.88)
	StageArchKit.register_drama_mat(ctx, accent_mat, 0.82, 1.65)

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
		"banner_tex": banner_tex,
		"sakura_tex": sakura_tex,
		"statue_lyonar_tex": statue_lyonar_tex,
		"mist_tex": mist_tex,
		"rune_ring_tex": rune_ring_tex,
	}

	match def.id:
		"lyonar":
			StageBiomeLyonar.build(_arch_root, def, mats, ctx)
		"songhai":
			StageBiomeSonghai.build(_arch_root, def, mats, ctx)
		"abyssian":
			StageBiomeAbyssian.build(_arch_root, def, mats, ctx)
		"vanar":
			StageBiomeVanar.build(_arch_root, def, mats, ctx)
		_:
			StageBiomeAbyssian.build(_arch_root, def, mats, ctx)


func _rebuild_3d_props(def: BiomeDef) -> void:
	for c in _props_root.get_children():
		c.queue_free()
	_flicker_lights.clear()
	_animated_billboards.clear()

	var wall_tex := SpriteLoader.get_texture(ARCH_TEX_ROOT + "wall_%s.png" % def.id)
	var stone_mat := StageArchKit.make_pixel_mat(wall_tex, Color(0.86, 0.86, 0.92), 0.78, 0.18, Color.BLACK, 0.42)
	var glow_mat := StageArchKit.make_emissive_mat(Color.WHITE, def.trim_color * 0.85, 0.25)

	# 8 座外圈守卫方尖碑 + 像素底座
	var pack := SpriteLoader.get_unit_pack(def.pillar_unit)
	for cell in PILLAR_CELLS:
		var p3 := Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
		var holder := Node3D.new()
		holder.position = p3
		_props_root.add_child(holder)

		StageArchKit.spawn_box(holder, Vector3(1.22, 0.36, 1.22), Vector3(0.0, 0.18, 0.0), stone_mat, true)
		if not pack.is_empty():
			var anim := "breathing" if (pack["frames"] as SpriteFrames).has_animation("breathing") else "idle"
			_attach_animated_billboard(holder, pack["frames"], anim, 2.45, Color.WHITE, def.trim_color * 0.55, 0.45, Vector3(0.0, 0.24, 0.05))
		else:
			StageArchKit.spawn_box(holder, Vector3(0.65, 2.4, 0.65), Vector3(0.0, 1.38, 0.0), stone_mat, true)
			StageArchKit.spawn_box(holder, Vector3(0.26, 1.6, 0.72), Vector3(0.0, 1.45, 0.0), glow_mat, false)

		_spawn_prop_light(holder, Vector3(0.0, 1.9, 0.35), def.light_color, 1.55, 7.6)

	# 8 座 3D 祭坛火盆 + PixelFX 跃动火焰 + 暖光闪烁
	var brazier_pack := SpriteLoader.get_fx_pack(def.brazier_fx)
	for cell in BRAZIER_CELLS:
		var p3 := Vector3(float(cell.x) + 0.5, 0.0, float(cell.y) + 0.5)
		var holder := Node3D.new()
		holder.position = p3
		_props_root.add_child(holder)

		StageArchKit.spawn_cylinder(holder, 0.52, 0.64, 0.66, 8, Vector3(0.0, 0.33, 0.0), stone_mat, true)
		if not brazier_pack.is_empty():
			_attach_animated_billboard(
				holder,
				brazier_pack["frames"],
				"play",
				1.75,
				Color(1.35, 1.25, 1.15, 1.0),
				Color(0, 0, 0, 0),
				1.25,
				Vector3(0.0, 0.48, 0.02),
				0.0
			)
		_spawn_prop_light(holder, Vector3(0.0, 1.55, 0.15), def.light_color, 2.25, 9.2)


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
