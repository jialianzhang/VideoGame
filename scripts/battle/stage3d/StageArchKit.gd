class_name StageArchKit
extends RefCounted

## HD-2D 像素贴图 3D 巨构通用建筑构件工厂（零闪烁精雕版）
## 重点保障：
## - 全部 3D 像素材质启用 TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC，保像素味且彻底根治移动摩尔纹
## - 严控平台裙边/耳台/台阶/尖拱分段阶差，彻底杜绝共面 Z-fighting
## - 所有风动战旗、雾带、像素树冠与 MultiMesh 均赋予宽裕 extra_cull_margin 与显式安全包围盒，根治边缘视锥剔除弹跳

const BANNER_SHADER_PATH := "res://assets/shaders/env_banner_wind.gdshader"
const GOD_RAY_SHADER_PATH := "res://assets/shaders/env_god_ray.gdshader"
const MIST_SHADER_PATH := "res://assets/shaders/env_mist_ribbon.gdshader"
const BILLBOARD_SHADER_PATH := "res://assets/shaders/hd2d_billboard_sprite.gdshader"


## 创建世界空间三平面投影像素材质（启用 GPU Mipmap 各向异性像素滤波，彻底消除斜角移动闪烁）
static func make_pixel_mat(
	tex: Texture2D,
	tint: Color = Color.WHITE,
	rough: float = 0.84,
	metal: float = 0.12,
	emission: Color = Color.BLACK,
	triplanar_scale: float = 0.25
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		m.uv1_triplanar = true
		m.uv1_world_triplanar = true
		m.uv1_scale = Vector3(triplanar_scale, triplanar_scale, triplanar_scale)
	m.roughness = rough
	m.metallic = metal
	if emission.r > 0.005 or emission.g > 0.005 or emission.b > 0.005:
		m.emission_enabled = true
		m.emission = emission
	return m


## 创建普通 UV 映射像素屋瓦/曲面材质（用于飞檐屋顶与连绵山脊 ArrayMesh）
static func make_uv_pixel_mat(
	tex: Texture2D,
	tint: Color = Color.WHITE,
	rough: float = 0.84,
	metal: float = 0.10,
	emission: Color = Color.BLACK
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	m.roughness = rough
	m.metallic = metal
	if emission.r > 0.005 or emission.g > 0.005 or emission.b > 0.005:
		m.emission_enabled = true
		m.emission = emission
	return m


## 创建高对比自发光或半透明晶体/光核材质
static func make_emissive_mat(
	albedo: Color,
	emission_hdr: Color,
	rough: float = 0.28,
	alpha: float = 1.0,
	metal: float = 0.18
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = Color(albedo.r, albedo.g, albedo.b, alpha)
	if alpha < 0.99:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.roughness = rough
	m.metallic = metal
	m.emission_enabled = true
	m.emission = emission_hdr
	return m


## 创建贴图面板材质（彩绘玫瑰窗、和纸暖光窗、符文石碑等）
static func make_panel_mat(
	tex: Texture2D,
	emission_mult: float = 0.85,
	tint: Color = Color.WHITE
) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = tint
	if tex != null:
		m.albedo_texture = tex
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		m.alpha_scissor_threshold = 0.35
		m.emission_enabled = true
		m.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		m.emission_texture = tex
		m.emission = tint
		m.emission_energy_multiplier = emission_mult
	m.roughness = 0.48
	return m


## 注册受 Boss 剧变演出驱动的高光材质
static func register_drama_mat(ctx: Dictionary, mat: StandardMaterial3D, base_energy: float, boss_energy: float) -> void:
	if mat == null:
		return
	mat.emission_enabled = true
	mat.emission_energy_multiplier = base_energy
	(ctx["drama_mats"] as Array).append({
		"mat": mat,
		"base": base_energy,
		"boss": boss_energy,
	})


## 注册受 Boss 剧变演出驱动的场景点光源
static func register_drama_light(ctx: Dictionary, light: Light3D, base_energy: float, boss_energy: float) -> void:
	if light == null:
		return
	(ctx["drama_lights"] as Array).append({
		"light": light,
		"base": base_energy,
		"boss": boss_energy,
	})


## 注册周期上下缓慢悬浮律动的 3D 浮岛或巨碑
static func register_floater(ctx: Dictionary, node: Node3D, amp: float, speed: float, phase: float) -> void:
	if node == null:
		return
	(ctx["floaters"] as Array).append({
		"node": node,
		"base_y": node.position.y,
		"amp": amp,
		"speed": speed,
		"phase": phase,
	})


## 注册缓慢绕 Y 轴自转的悬浮符文环等立体装饰
static func register_spinner(ctx: Dictionary, node: Node3D, speed_rad: float) -> void:
	if node == null or not ctx.has("spinners"):
		return
	(ctx["spinners"] as Array).append({
		"node": node,
		"speed": speed_rad,
	})


static func spawn_mesh(
	parent: Node3D,
	mesh: Mesh,
	pos: Vector3,
	mat: Material,
	cast_sh: bool = false,
	rot_deg: Vector3 = Vector3.ZERO,
	sc: Vector3 = Vector3.ONE,
	cull_margin: float = 4.0
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = sc
	mi.material_override = mat
	mi.extra_cull_margin = cull_margin
	mi.ignore_occlusion_culling = true
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func spawn_box(
	parent: Node3D,
	sz: Vector3,
	pos: Vector3,
	mat: Material,
	cast_sh: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = sz
	return spawn_mesh(parent, bm, pos, mat, cast_sh, rot_deg, Vector3.ONE, 2.5)


static func spawn_cylinder(
	parent: Node3D,
	r_top: float,
	r_bot: float,
	height: float,
	segs: int,
	pos: Vector3,
	mat: Material,
	cast_sh: bool = true,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var cm := CylinderMesh.new()
	cm.top_radius = r_top
	cm.bottom_radius = r_bot
	cm.height = height
	cm.radial_segments = segs
	return spawn_mesh(parent, cm, pos, mat, cast_sh, rot_deg, Vector3.ONE, 2.5)


static func spawn_omni_light(
	parent: Node3D,
	pos: Vector3,
	col: Color,
	energy: float,
	rng_range: float,
	ctx: Dictionary = {},
	boss_mult: float = 1.65
) -> OmniLight3D:
	var lt := OmniLight3D.new()
	lt.position = pos
	lt.light_color = Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0))
	lt.light_energy = energy
	lt.omni_range = rng_range
	lt.omni_attenuation = 1.28
	lt.shadow_enabled = false
	parent.add_child(lt)
	if not ctx.is_empty():
		register_drama_light(ctx, lt, energy, energy * boss_mult)
	return lt


## 多层悬空神坛基座裙边（零共面阶差设计：主托盘 y_top=-0.04，耳台/南阶 y_top=-0.10 且水平外错绝不侵入主托盘！）
static func build_floating_platform_skirt(
	parent: Node3D,
	w: float,
	d: float,
	wall_mat: Material,
	dark_mat: Material,
	cap_mat: Material,
	trim_mat: Material
) -> void:
	var cx := w * 0.5
	var cz := d * 0.5
	# 1. 上层主石台托盘 (x ∈ [-1.1, w+1.1], z ∈ [-1.1, d+1.1], y ∈ [-1.44, -0.04])
	spawn_box(parent, Vector3(w + 2.2, 1.40, d + 2.2), Vector3(cx, -0.74, cz), wall_mat, false)
	# 边缘温润饰带包框（四条独立外围边梁，不穿透托盘顶面）
	spawn_box(parent, Vector3(w + 2.56, 0.24, 0.22), Vector3(cx, -0.18, -1.21), trim_mat, false)
	spawn_box(parent, Vector3(w + 2.56, 0.24, 0.22), Vector3(cx, -0.18, d + 1.21), trim_mat, false)
	spawn_box(parent, Vector3(0.22, 0.24, d + 2.20), Vector3(-1.21, -0.18, cz), trim_mat, false)
	spawn_box(parent, Vector3(0.22, 0.24, d + 2.20), Vector3(w + 1.21, -0.18, cz), trim_mat, false)

	# 2. 二级与三级收窄悬崖岩基
	spawn_box(parent, Vector3(w - 1.4, 3.8, d - 1.4), Vector3(cx, -3.34, cz), dark_mat, false)
	spawn_box(parent, Vector3(w - 8.0, 6.4, d - 6.6), Vector3(cx, -8.44, cz), dark_mat, false)

	# 3. 东西延伸礼仪露台（严格外错：起始于 x=-1.14 / w+1.14，顶面 y=-0.10，与主托盘零共面！）
	for side_dir: float in [-1.0, 1.0]:
		var deck_cx: float = (-3.64) if side_dir < 0.0 else (w + 3.64)
		spawn_box(parent, Vector3(4.92, 1.25, 12.2), Vector3(deck_cx, -0.725, cz), cap_mat, false)
		spawn_box(parent, Vector3(5.05, 0.20, 12.45), Vector3(deck_cx + side_dir * 0.12, -0.24, cz), trim_mat, false)
		spawn_box(parent, Vector3(3.4, 4.6, 8.8), Vector3(deck_cx + side_dir * 0.2, -3.65, cz), dark_mat, false)
		# 露台底部雕花承重拱托
		for dz_b: float in [-4.0, 0.0, 4.0]:
			spawn_box(parent, Vector3(2.8, 1.6, 1.1), Vector3(deck_cx - side_dir * 0.6, -2.15, cz + dz_b), wall_mat, false, Vector3(0.0, 0.0, side_dir * 24.0))

	# 4. 南侧朝圣下沉石阶与精致低矮外沿（全部严格低于 y=0.28 或位于悬崖下方，100% 零遮挡南侧走位！）
	for step_i in range(5):
		var sw := 12.4 - float(step_i) * 1.15
		var sy := -0.45 - float(step_i) * 0.56
		var sz := d + 2.05 + float(step_i) * 1.72
		spawn_box(parent, Vector3(sw, 0.68, 1.66), Vector3(cx, sy, sz), cap_mat, false)
		# 阶梯两侧低矮石护墩（高度绝不超过 y = 0.28）
		if step_i < 4:
			for sx_s: float in [-1.0, 1.0]:
				spawn_box(parent, Vector3(0.75, 0.52, 1.50), Vector3(cx + sx_s * (sw * 0.5 + 0.42), sy + 0.36, sz), wall_mat, false)
	# 南侧悬崖下沉式雕花承重桥墩 (y < -1.2)
	for sx_p: float in [-1.0, 1.0]:
		for px_off: float in [6.8, 16.5, 25.0]:
			spawn_box(parent, Vector3(1.8, 7.5, 1.8), Vector3(cx + sx_p * px_off, -4.9, d + 1.85), dark_mat, false)
			spawn_box(parent, Vector3(2.05, 0.28, 2.05), Vector3(cx + sx_p * px_off, -1.05, d + 1.85), cap_mat, false)


## 构造零 Z-fighting 多段哥特尖拱门（奇偶拱段施加深度阶差消除接缝共面闪烁）
static func spawn_pointed_arch(
	parent: Node3D,
	span_w: float,
	leg_h: float,
	peak_extra_h: float,
	depth: float,
	thickness: float,
	wall_mat: Material,
	cap_mat: Material,
	pos: Vector3,
	yaw_deg: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	var half_w := span_w * 0.5
	# 左右立柱 + 温润石帽（无斜纹杂色）
	spawn_box(root, Vector3(thickness, leg_h, depth), Vector3(-half_w, leg_h * 0.5, 0.0), wall_mat, true)
	spawn_box(root, Vector3(thickness, leg_h, depth), Vector3(half_w, leg_h * 0.5, 0.0), wall_mat, true)
	spawn_box(root, Vector3(thickness * 1.24, 0.36, depth * 1.18), Vector3(-half_w, leg_h + 0.18, 0.0), cap_mat, false)
	spawn_box(root, Vector3(thickness * 1.24, 0.36, depth * 1.18), Vector3(half_w, leg_h + 0.18, 0.0), cap_mat, false)

	var segs := 4
	for side: float in [-1.0, 1.0]:
		for i in range(segs):
			var t0 := float(i) / float(segs)
			var t1 := float(i + 1) / float(segs)
			var p0 := Vector2(side * lerpf(half_w, 0.0, pow(t0, 1.15)), leg_h + peak_extra_h * sin(t0 * PI * 0.5))
			var p1 := Vector2(side * lerpf(half_w, 0.0, pow(t1, 1.15)), leg_h + peak_extra_h * sin(t1 * PI * 0.5))
			var mid := (p0 + p1) * 0.5
			var seg_len := p0.distance_to(p1) + 0.18
			var ang_z := atan2(p1.y - p0.y, p1.x - p0.x)
			# 奇偶微阶差：彻底杜绝前后共面 Z-fighting
			var seg_depth := depth * (0.94 if (i % 2 == 0) else 0.88)
			spawn_box(
				root,
				Vector3(seg_len, thickness * 0.84, seg_depth),
				Vector3(mid.x, mid.y, 0.0),
				wall_mat,
				false,
				Vector3(0.0, 0.0, rad_to_deg(ang_z))
			)
	# 拱顶拱心石（独立最外层深度）
	spawn_box(root, Vector3(thickness * 0.92, thickness * 1.22, depth * 1.14), Vector3(0.0, leg_h + peak_extra_h, 0.0), cap_mat, false)
	return root


## 构造 HD-2D 精绘像素立牌雕塑（立体多层大理石基座 + 抗闪烁像素天使/守护像立牌）
static func spawn_hd2d_statue(
	parent: Node3D,
	pos: Vector3,
	height_m: float,
	statue_tex: Texture2D,
	wall_mat: Material,
	cap_mat: Material,
	glow_col: Color,
	ctx: Dictionary = {}
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	# 双阶石座
	spawn_box(root, Vector3(2.4, 0.45, 2.4), Vector3(0.0, 0.225, 0.0), wall_mat, true)
	spawn_box(root, Vector3(1.85, 0.52, 1.85), Vector3(0.0, 0.71, 0.0), cap_mat, true)

	if statue_tex != null:
		var aspect := float(statue_tex.get_width()) / maxf(1.0, float(statue_tex.get_height()))
		var qm := StageCoords.make_standing_quad(height_m * aspect, height_m)
		var mat := StandardMaterial3D.new()
		mat.albedo_texture = statue_tex
		mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		mat.alpha_scissor_threshold = 0.35
		mat.cull_mode = BaseMaterial3D.CULL_DISABLED
		mat.roughness = 0.65
		mat.emission_enabled = true
		mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
		mat.emission_texture = statue_tex
		mat.emission = glow_col.lerp(Color.WHITE, 0.55)
		mat.emission_energy_multiplier = 0.28
		var mi := spawn_mesh(root, qm, Vector3(0.0, 0.94, 0.0), mat, true, Vector3(rad_to_deg(StageCoords.BILLBOARD_TILT_RAD), 0.0, 0.0), Vector3.ONE, 6.0)
		mi.name = "HD2DStatue"
		if not ctx.is_empty():
			register_drama_mat(ctx, mat, 0.28, 0.72)
	return root


## 构造虬曲苍劲的悬崖绯红巨樱树（3D 弯曲暗木枝干 + 多层次风动 HD-2D 像素樱花冠）
static func spawn_gnarled_sakura_tree(
	parent: Node3D,
	pos: Vector3,
	lean_dir: Vector2,
	sc: float,
	foliage_tex: Texture2D,
	bark_mat: Material,
	phase: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * sc
	parent.add_child(root)

	var ldir := lean_dir.normalized() if lean_dir.length_squared() > 0.01 else Vector2(0.0, 1.0)
	var yaw := atan2(ldir.x, ldir.y)
	root.rotation.y = yaw

	# 弯曲主干 + 两大探出枝杈
	spawn_cylinder(root, 0.42, 0.68, 3.2, 6, Vector3(0.0, 1.4, 0.0), bark_mat, false, Vector3(14.0, 0.0, -8.0))
	spawn_cylinder(root, 0.24, 0.40, 3.4, 6, Vector3(-0.35, 3.8, 0.95), bark_mat, false, Vector3(36.0, 0.0, 12.0))
	spawn_cylinder(root, 0.18, 0.30, 2.8, 5, Vector3(0.85, 3.4, 0.65), bark_mat, false, Vector3(28.0, 0.0, -34.0))
	spawn_cylinder(root, 0.16, 0.24, 2.4, 5, Vector3(-1.05, 4.3, 1.65), bark_mat, false, Vector3(44.0, 0.0, 30.0))

	if foliage_tex != null:
		var sh := SpriteLoader.get_shader(BANNER_SHADER_PATH)
		var canopy_specs := [
			{"pos": Vector3(-0.3, 5.8, 2.2), "w": 4.6, "h": 3.8, "rot": Vector3(-16.0, -yaw * 57.2958, 0.0)},
			{"pos": Vector3(1.5, 4.9, 1.3), "w": 3.8, "h": 3.2, "rot": Vector3(-16.0, -yaw * 57.2958, 0.0)},
			{"pos": Vector3(-1.8, 5.2, 2.5), "w": 3.6, "h": 3.0, "rot": Vector3(-16.0, -yaw * 57.2958, 0.0)},
			{"pos": Vector3(0.2, 6.8, 1.4), "w": 3.5, "h": 2.9, "rot": Vector3(-16.0, -yaw * 57.2958, 0.0)},
		]
		for i in range(canopy_specs.size()):
			var cs: Dictionary = canopy_specs[i]
			var pm := PlaneMesh.new()
			pm.size = Vector2(float(cs["w"]), float(cs["h"]))
			pm.subdivide_width = 3
			pm.subdivide_depth = 4
			pm.orientation = PlaneMesh.FACE_Z

			var mat: Material
			if sh != null:
				var sm := ShaderMaterial.new()
				sm.shader = sh
				sm.set_shader_parameter("banner_tex", foliage_tex)
				sm.set_shader_parameter("wind_strength", 0.14)
				sm.set_shader_parameter("wind_speed", 1.8)
				sm.set_shader_parameter("phase_offset", phase + float(i) * 1.1)
				sm.set_shader_parameter("emissive_boost", 0.14)
				mat = sm
			else:
				mat = make_panel_mat(foliage_tex, 0.15)
			spawn_mesh(root, pm, cs["pos"], mat, false, cs["rot"], Vector3.ONE, 8.0)
	return root


## 构造流动半透明立体云雾/寒雾/谷雾带（带超大防剔除安全余量）
static func spawn_mist_ribbon(
	parent: Node3D,
	width: float,
	height: float,
	pos: Vector3,
	rot_deg: Vector3,
	mist_tex: Texture2D,
	mist_col: Color,
	scroll_speed: float = 0.045,
	density: float = 0.45,
	uv_repeat_x: float = 3.0
) -> MeshInstance3D:
	var sh := SpriteLoader.get_shader(MIST_SHADER_PATH)
	if sh == null or mist_tex == null:
		return null
	var qm := QuadMesh.new()
	qm.size = Vector2(width, height)
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("mist_tex", mist_tex)
	mat.set_shader_parameter("mist_color", mist_col)
	mat.set_shader_parameter("scroll_speed", scroll_speed)
	mat.set_shader_parameter("density", density)
	mat.set_shader_parameter("uv_repeat_x", uv_repeat_x)
	return spawn_mesh(parent, qm, pos, mat, false, rot_deg, Vector3.ONE, 14.0)


## 构造悬浮旋转发光符文环（用于暗影深渊巨碑与神坛远景）
static func spawn_hovering_rune_ring(
	parent: Node3D,
	diameter: float,
	pos: Vector3,
	ring_tex: Texture2D,
	tint: Color,
	spin_speed: float,
	ctx: Dictionary = {}
) -> MeshInstance3D:
	if ring_tex == null:
		return null
	var pm := PlaneMesh.new()
	pm.size = Vector2(diameter, diameter)
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = ring_tex
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS_ANISOTROPIC
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.albedo_color = tint
	var mi := spawn_mesh(parent, pm, pos, mat, false, Vector3.ZERO, Vector3.ONE, 8.0)
	if not ctx.is_empty():
		register_spinner(ctx, mi, spin_speed)
	return mi


## 构造带风动着色器的像素巨幅战旗（已加宽安全包围盒，彻底杜绝边缘剔除闪现）
static func spawn_wind_banner(
	parent: Node3D,
	width: float,
	height: float,
	pos: Vector3,
	yaw_deg: float,
	banner_tex: Texture2D,
	cap_mat: Material,
	phase: float = 0.0,
	wind_strength: float = 0.26
) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(holder)

	spawn_box(holder, Vector3(width * 1.16, 0.16, 0.16), Vector3(0.0, 0.0, 0.0), cap_mat, false)

	var pm := PlaneMesh.new()
	pm.size = Vector2(width, height)
	pm.subdivide_width = 4
	pm.subdivide_depth = 10
	pm.orientation = PlaneMesh.FACE_Z

	var sh := SpriteLoader.get_shader(BANNER_SHADER_PATH)
	var mat: Material = null
	if sh != null and banner_tex != null:
		var sm := ShaderMaterial.new()
		sm.shader = sh
		sm.set_shader_parameter("banner_tex", banner_tex)
		sm.set_shader_parameter("wind_strength", wind_strength)
		sm.set_shader_parameter("wind_speed", 2.3)
		sm.set_shader_parameter("phase_offset", phase)
		sm.set_shader_parameter("emissive_boost", 0.18)
		mat = sm
	var mi := spawn_mesh(holder, pm, Vector3(0.0, -height * 0.5, 0.06), mat, false, Vector3.ZERO, Vector3.ONE, 8.0)
	mi.custom_aabb = AABB(Vector3(-width, -height * 0.7, -2.5), Vector3(width * 2.0, height * 1.4, 5.0))
	return holder


## 构造斜射体积光柱（交叉双片 + 大安全包围盒）
static func spawn_god_ray(
	parent: Node3D,
	width: float,
	length: float,
	pos: Vector3,
	rot_deg: Vector3,
	ray_col: Color,
	base_intensity: float,
	ctx: Dictionary = {}
) -> Node3D:
	var holder := Node3D.new()
	holder.position = pos
	holder.rotation_degrees = rot_deg
	parent.add_child(holder)

	var sh := SpriteLoader.get_shader(GOD_RAY_SHADER_PATH)
	if sh == null:
		return holder

	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("ray_color", ray_col)
	mat.set_shader_parameter("intensity", base_intensity)
	mat.set_shader_parameter("speed", 0.34)

	for ry: float in [0.0, 62.0]:
		var qm := QuadMesh.new()
		qm.size = Vector2(width, length)
		spawn_mesh(holder, qm, Vector3.ZERO, mat, false, Vector3(0.0, ry, 0.0), Vector3.ONE, 12.0)

	if not ctx.is_empty():
		(ctx["drama_rays"] as Array).append({
			"mat": mat,
			"base": base_intensity,
			"boss": base_intensity * 1.9,
		})
	return holder


## 使用单个 MultiMeshInstance3D 构造真实悬链线 3D 巨型铁链
static func spawn_hanging_chain(
	parent: Node3D,
	p_start: Vector3,
	p_end: Vector3,
	sag: float,
	link_count: int,
	chain_mat: Material,
	link_scale: Vector3 = Vector3(0.32, 0.72, 0.22)
) -> MultiMeshInstance3D:
	var transforms: Array[Transform3D] = []
	for i in range(link_count):
		var t := (float(i) + 0.5) / float(link_count)
		var pos := p_start.lerp(p_end, t)
		pos.y -= sin(t * PI) * sag
		var next_t := minf(1.0, t + 0.04)
		var next_pos := p_start.lerp(p_end, next_t)
		next_pos.y -= sin(next_t * PI) * sag
		var tangent := (next_pos - pos).normalized()
		if tangent.length_squared() < 0.0001:
			tangent = Vector3.UP
		var up_ref := Vector3.FORWARD if absf(tangent.y) > 0.92 else Vector3.UP
		var x_axis := up_ref.cross(tangent).normalized()
		var z_axis := tangent.cross(x_axis).normalized()
		var basis := Basis(x_axis, tangent, z_axis)
		if i % 2 == 1:
			basis = basis.rotated(tangent, PI * 0.5)
		transforms.append(Transform3D(basis, pos))

	var link_mesh := BoxMesh.new()
	link_mesh.size = link_scale
	return spawn_multimesh_scatter(parent, link_mesh, chain_mat, transforms, false)


## 构造多层精雕浮空岛屿（阶梯顶盖 + 多簇倒锥岩底）
static func spawn_floating_island(
	parent: Node3D,
	radius: float,
	depth: float,
	pos: Vector3,
	rock_mat: Material,
	top_mat: Material,
	trim_mat: Material = null,
	ctx: Dictionary = {},
	bob_amp: float = 0.40,
	bob_phase: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	spawn_cylinder(root, radius, radius * 0.92, 1.25, 8, Vector3(0.0, -0.66, 0.0), top_mat, false)
	if trim_mat != null:
		spawn_cylinder(root, radius * 1.03, radius * 1.03, 0.20, 8, Vector3(0.0, -0.22, 0.0), trim_mat, false)
	spawn_cylinder(root, radius * 0.86, radius * 0.14, depth, 7, Vector3(0.0, -1.32 - depth * 0.5, 0.0), rock_mat, false, Vector3(0.0, 22.0, 0.0))
	spawn_cylinder(root, radius * 0.44, 0.10, depth * 0.72, 6, Vector3(radius * 0.36, -1.2 - depth * 0.36, radius * 0.18), rock_mat, false)
	spawn_cylinder(root, radius * 0.36, 0.10, depth * 0.58, 6, Vector3(-radius * 0.34, -1.2 - depth * 0.29, -radius * 0.22), rock_mat, false)

	if not ctx.is_empty() and bob_amp > 0.01:
		register_floater(ctx, root, bob_amp, 0.52 + fmod(absf(bob_phase), 0.32), bob_phase)
	return root


## 单 Draw Call MultiMesh 批量实例化工具（自动计算精准总 AABB + 宽裕外扩，彻底杜绝边缘剔除闪现）
static func spawn_multimesh_scatter(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	transforms: Array[Transform3D],
	cast_sh: bool = false
) -> MultiMeshInstance3D:
	var mmi := MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	var bounds_init := false
	var min_v := Vector3.ZERO
	var max_v := Vector3.ZERO
	for i in range(transforms.size()):
		var xf := transforms[i]
		mm.set_instance_transform(i, xf)
		var p := xf.origin
		if not bounds_init:
			min_v = p
			max_v = p
			bounds_init = true
		else:
			min_v = min_v.min(p)
			max_v = max_v.max(p)
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.extra_cull_margin = 16.0
	mmi.ignore_occlusion_culling = true
	if bounds_init:
		var pad := Vector3(12.0, 14.0, 12.0)
		mmi.custom_aabb = AABB(min_v - pad, (max_v - min_v) + pad * 2.0)
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_sh else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mmi)
	return mmi
