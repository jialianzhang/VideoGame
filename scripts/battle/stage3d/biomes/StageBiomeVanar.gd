class_name StageBiomeVanar
extends RefCounted

## 极寒冰原 · 极光冻渊要塞 3D 巨构建造器（360° 精雕零闪烁版）
## 标志奇观：
## - 3 组一体成型无缝弯曲冰川肋骨穹拱 ArrayMesh（彻底消除半透明叠片深度排序闪烁！）
## - 冰封古堡双烽火瞭望塔 + 透明圆形冰雕符印 + 东西悬崖古冰遗迹拱门与锐利多面体冰晶簇
## - 连绵锯齿极地雪山脊线（取代六棱锥山！）+ 悬崖冰瀑 + 流动幽蓝寒雾带
## - 零遮挡低矮南侧冻石断桥与悬崖下方漂浮冰山群


static func build(parent: Node3D, _def: BiomeDef, mats: Dictionary, ctx: Dictionary) -> void:
	var w := StageCoords.ARENA_W_3D
	var d := StageCoords.ARENA_D_3D
	var cx := w * 0.5
	var cz := d * 0.5

	var wall_mat: StandardMaterial3D = mats["wall"]
	var dark_mat: StandardMaterial3D = mats["dark"]
	var cap_mat: StandardMaterial3D = mats["cap"]
	var roof_mat: StandardMaterial3D = mats["roof"]
	var pillar_mat: StandardMaterial3D = mats["pillar"]
	var trim_mat: StandardMaterial3D = mats["trim"]
	var glow_mat: StandardMaterial3D = mats["glow"]
	var accent_mat: StandardMaterial3D = mats["accent"]
	var banner_tex: Texture2D = mats["banner_tex"]
	var mist_tex: Texture2D = mats["mist_tex"]

	# 冰川巨肋与晶簇专属半透明/不透明防闪冰晶材质（肋骨改用不透明冰玉光泽质感，彻底根除 Alpha 排序抖动，同时晶莹剔透！）
	var ice_rib_mat := StageArchKit.make_emissive_mat(
		Color(0.46, 0.85, 1.0),
		Color(0.24, 0.68, 1.12),
		0.14,
		1.0,
		0.28
	)
	StageArchKit.register_drama_mat(ctx, ice_rib_mat, 0.50, 1.35)

	# 1. 零共面玄武岩冻崖悬空基座 + 边缘倒挂锐利冰凌裙边（外错 1.25m 绝不与托盘共面）
	StageArchKit.build_floating_platform_skirt(parent, w, d, wall_mat, dark_mat, cap_mat, trim_mat)
	var icicle_xforms: Array[Transform3D] = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 4049
	for ix in range(0, 58, 3):
		for sz_edge: float in [-1.28, d + 1.28]:
			var h_ic := rng.randf_range(2.2, 5.8)
			icicle_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.72, h_ic, 0.72)), Vector3(float(ix) + 1.0, -0.78 - h_ic * 0.5, sz_edge)))
	for iz in range(0, 36, 3):
		for sx_edge: float in [-1.28, w + 1.28]:
			var h_ic := rng.randf_range(2.0, 5.2)
			icicle_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.72, h_ic, 0.72)), Vector3(sx_edge, -0.78 - h_ic * 0.5, float(iz) + 1.0)))
	var icicle_mesh := CylinderMesh.new()
	icicle_mesh.top_radius = 0.55
	icicle_mesh.bottom_radius = 0.04
	icicle_mesh.height = 1.0
	icicle_mesh.radial_segments = 5
	StageArchKit.spawn_multimesh_scatter(parent, icicle_mesh, ice_rib_mat, icicle_xforms, false)

	# 2. 北侧震撼标志：3 组一体无缝弯曲冰川肋骨穹拱 ArrayMesh（零接缝、零叠片闪烁！）
	_spawn_seamless_glacial_arch(parent, Vector3(cx, -0.8, -3.4), 8.6, 9.6, 1.55, ice_rib_mat, pillar_mat)
	_spawn_seamless_glacial_arch(parent, Vector3(cx, -1.2, -14.2), 11.2, 14.0, 2.05, ice_rib_mat, pillar_mat)
	_spawn_seamless_glacial_arch(parent, Vector3(cx, -1.6, -27.2), 14.5, 19.2, 2.55, ice_rib_mat, pillar_mat)

	# 3. 北侧冰封要塞双烽火瞭望塔 + 冰雕符印 + 悬崖冰瀑
	for sx: float in [-1.0, 1.0]:
		var tx: float = cx + sx * 15.8
		StageArchKit.spawn_box(parent, Vector3(4.2, 8.2, 4.2), Vector3(tx, 4.1, -2.75), wall_mat, true)
		StageArchKit.spawn_box(parent, Vector3(4.7, 0.45, 4.7), Vector3(tx, 8.42, -2.75), cap_mat, false)
		StageArchKit.spawn_cylinder(parent, 0.25, 2.2, 2.2, 4, Vector3(tx, 9.75, -2.75), roof_mat, false, Vector3(0.0, 45.0, 0.0))
		StageArchKit.spawn_cylinder(parent, 0.22, 1.05, 3.0, 6, Vector3(tx, 11.3, -2.75), glow_mat, false)
		StageArchKit.spawn_omni_light(parent, Vector3(tx, 9.6, 0.2), Color(0.45, 0.88, 1.0), 2.5, 20.0, ctx, 1.85)

		# 透明圆形发光冰雕符印
		var seal_qm := QuadMesh.new()
		seal_qm.size = Vector2(2.75, 2.75)
		StageArchKit.spawn_mesh(parent, seal_qm, Vector3(tx, 5.1, -0.55), accent_mat, false)

		# 外翼冻岩城墙（独立温润 cap_mat 顶面）+ 多面体冰晶簇
		StageArchKit.spawn_box(parent, Vector3(12.2, 3.2, 1.65), Vector3(cx + sx * 24.4, 1.6, -1.85), wall_mat, true)
		StageArchKit.spawn_box(parent, Vector3(12.5, 0.26, 1.85), Vector3(cx + sx * 24.4, 3.33, -1.85), cap_mat, false)
		_spawn_faceted_ice_cluster(parent, Vector3(cx + sx * 27.6, 0.0, -2.6), 1.45, ice_rib_mat, glow_mat, 411 if sx < 0.0 else 419)

		# 悬崖侧冰瀑垂落进深渊
		StageArchKit.spawn_box(parent, Vector3(2.8, 13.5, 0.65), Vector3(cx + sx * 22.0, -7.2, -2.2), ice_rib_mat, false, Vector3(6.0, 0.0, 0.0))

		for bx: float in [cx + sx * 10.5, cx + sx * 22.0]:
			StageArchKit.spawn_wind_banner(parent, 1.60, 4.4, Vector3(bx, 6.0, -0.52), 0.0, banner_tex, cap_mat, bx * 0.42, 0.30)

	# 4. 东西延伸古冰桥头堡 + 古代冰封遗迹残垣与多面体冰簇
	for side_dir: float in [-1.0, 1.0]:
		var ex: float = -0.82 if side_dir < 0.0 else w + 0.82
		_spawn_seamless_glacial_arch(parent, Vector3(ex + side_dir * 3.4, -0.4, cz), 5.0, 6.8, 1.10, ice_rib_mat, pillar_mat, 90.0)
		for cz_off: float in [-11.5, 11.5]:
			_spawn_faceted_ice_cluster(parent, Vector3(ex + side_dir * 1.6, -0.05, cz + cz_off), 1.08, ice_rib_mat, glow_mat, int(absf(cz_off) * 17))
		# 东西悬崖外冰封古遗迹尖拱残骸 + 延伸断桥
		var ruin_x: float = ex + side_dir * 9.8
		StageArchKit.spawn_box(parent, Vector3(7.6, 0.78, 5.2), Vector3(ruin_x, -0.52, cz), cap_mat, false)
		StageArchKit.spawn_pointed_arch(parent, 5.4, 4.2, 2.4, 1.35, 0.82, dark_mat, cap_mat, Vector3(ruin_x + side_dir * 2.4, -0.15, cz), 90.0)
		_spawn_faceted_ice_cluster(parent, Vector3(ruin_x + side_dir * 1.4, -0.1, cz - 3.6), 1.25, ice_rib_mat, glow_mat, 463 if side_dir < 0.0 else 479)

	# 5. 南侧全低矮零遮挡外景（矮冰焰灯标 y ≤ 0.34 + 悬崖下方漂浮冰山群 y = -4.8）
	for sx_s: float in [-1.0, 1.0]:
		StageArchKit.spawn_box(parent, Vector3(0.92, 0.24, 0.92), Vector3(cx + sx_s * 7.5, 0.12, d + 1.58), cap_mat, false)
		StageArchKit.spawn_cylinder(parent, 0.18, 0.28, 0.20, 6, Vector3(cx + sx_s * 7.5, 0.34, d + 1.58), glow_mat, false)
		var berg := StageArchKit.spawn_floating_island(parent, 5.0, 7.2, Vector3(cx + sx_s * 18.0, -4.8, d + 11.5), dark_mat, ice_rib_mat, cap_mat, ctx, 0.25, sx_s * 1.7)
		_spawn_faceted_ice_cluster(berg, Vector3(0.0, -0.1, 0.0), 0.72, ice_rib_mat, glow_mat, 491)

	# 6. 极光光柱 + 多层幽蓝流动寒雾带
	var aur_ray_a := Color(0.36, 0.96, 0.92, 1.0)
	var aur_ray_b := Color(0.42, 0.62, 1.0, 1.0)
	StageArchKit.spawn_god_ray(parent, 7.2, 30.0, Vector3(cx, 14.0, -14.0), Vector3(12.0, 0.0, -14.0), aur_ray_a, 0.28, ctx)
	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_god_ray(parent, 5.0, 26.0, Vector3(cx + sx * 18.0, 12.0, -18.0), Vector3(14.0, 0.0, sx * 18.0), aur_ray_b, 0.24, ctx)

	var frost_mist := Color(0.45, 0.82, 1.0, 0.38)
	StageArchKit.spawn_mist_ribbon(parent, 138.0, 14.0, Vector3(cx, -6.2, -16.0), Vector3(-16.0, 0.0, 0.0), mist_tex, frost_mist, -0.036, 0.56, 3.4)
	StageArchKit.spawn_mist_ribbon(parent, 165.0, 17.0, Vector3(cx, -2.8, -40.0), Vector3(-12.0, 0.0, 0.0), mist_tex, frost_mist, 0.026, 0.52, 3.6)
	StageArchKit.spawn_mist_ribbon(parent, 100.0, 11.0, Vector3(cx, -8.2, d + 10.0), Vector3(-18.0, 0.0, 0.0), mist_tex, frost_mist, -0.024, 0.45, 2.8)

	# 7. 正北零共面古玄武岩断桥 + 连绵锯齿极地雪山脊线（彻底取代六棱锥山！）
	StageArchKit.spawn_box(parent, Vector3(7.6, 0.86, 15.2), Vector3(cx, -0.54, -8.8), cap_mat, false)
	StageArchKit.spawn_box(parent, Vector3(0.36, 0.40, 15.0), Vector3(cx - 3.7, 0.08, -8.8), wall_mat, false)
	StageArchKit.spawn_box(parent, Vector3(0.36, 0.40, 15.0), Vector3(cx + 3.7, 0.08, -8.8), wall_mat, false)
	StageArchKit.spawn_box(parent, Vector3(7.2, 0.86, 13.0), Vector3(cx, -1.25, -31.0), cap_mat, false, Vector3(4.0, 0.0, -3.0))
	for bz: float in [-9.0, -15.5, -28.0, -36.0]:
		StageArchKit.spawn_box(parent, Vector3(2.8, 14.0, 2.8), Vector3(cx - 3.2, -7.6, bz), dark_mat, false)
		StageArchKit.spawn_box(parent, Vector3(2.8, 14.0, 2.8), Vector3(cx + 3.2, -7.6, bz), dark_mat, false)

	var snow_mtn_mat := StageArchKit.make_uv_pixel_mat(mats["wall_tex"], Color(0.55, 0.74, 0.92), 0.78, 0.12)
	for sx: float in [-1.0, 1.0]:
		var mtn_near := StageMeshBuilder.build_mountain_ridge(58.0, 34.0, 24.0, 71 if sx < 0.0 else 79, 26)
		var mtn_far := StageMeshBuilder.build_mountain_ridge(82.0, 48.0, 28.0, 83 if sx < 0.0 else 89, 28)
		StageArchKit.spawn_mesh(parent, mtn_near, Vector3(cx + sx * 38.0, -14.5, -48.0), snow_mtn_mat, false, Vector3(0.0, sx * -10.0, 0.0))
		StageArchKit.spawn_mesh(parent, mtn_far, Vector3(cx + sx * 54.0, -14.5, -68.0), dark_mat, false, Vector3(0.0, sx * -5.0, 0.0))

	# 8. MultiMesh 多面体冰渊尖峰群 (80 根单 Draw Call + 防剔除 AABB)
	var spire_xforms: Array[Transform3D] = []
	for _i in range(80):
		var ang := rng.randf_range(-PI * 0.96, -PI * 0.04)
		var dist_r := rng.randf_range(30.0, 72.0)
		var sx_p := cx + cos(ang) * dist_r * 1.25
		var sz_p := cz + sin(ang) * dist_r
		var sh := rng.randf_range(3.5, 11.2)
		var sr := rng.randf_range(0.65, 1.75)
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.22, 0.22), rng.randf_range(0.0, TAU), rng.randf_range(-0.22, 0.22))).scaled(Vector3(sr, sh, sr))
		spire_xforms.append(Transform3D(b, Vector3(sx_p, -13.0, sz_p)))
	var spire_mesh := StageMeshBuilder.build_faceted_crystal(0.85, 1.0, 457)
	StageArchKit.spawn_multimesh_scatter(parent, spire_mesh, ice_rib_mat, spire_xforms, false)


## 一体成型无缝弯曲冰川肋骨穹拱（单网格绝无半透明叠片闪烁！）
static func _spawn_seamless_glacial_arch(
	parent: Node3D,
	pos: Vector3,
	span_half: float,
	height: float,
	thickness: float,
	ice_mat: Material,
	base_mat: Material,
	yaw_deg: float = 0.0
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.rotation_degrees = Vector3(0.0, yaw_deg, 0.0)
	parent.add_child(root)

	for side: float in [-1.0, 1.0]:
		StageArchKit.spawn_cylinder(root, thickness * 1.18, thickness * 1.62, 3.0, 6, Vector3(side * span_half, 1.1, 0.0), base_mat, false)
		var rib_mesh := StageMeshBuilder.build_curved_rib(span_half, height, thickness * 0.96, thickness * 0.16, side, 12, 6, 0.14)
		StageArchKit.spawn_mesh(root, rib_mesh, Vector3.ZERO, ice_mat, false, Vector3.ZERO, Vector3.ONE, 12.0)
	return root


static func _spawn_faceted_ice_cluster(
	parent: Node3D,
	pos: Vector3,
	sc: float,
	ice_mat: Material,
	glow_mat: Material,
	seed_val: int
) -> void:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * sc
	parent.add_child(root)

	var m_main := StageMeshBuilder.build_faceted_crystal(0.95, 5.2, seed_val)
	var m_l := StageMeshBuilder.build_faceted_crystal(0.65, 3.8, seed_val + 7)
	var m_r := StageMeshBuilder.build_faceted_crystal(0.62, 3.4, seed_val + 13)
	StageArchKit.spawn_mesh(root, m_main, Vector3.ZERO, ice_mat, true, Vector3(4.0, 12.0, -6.0))
	StageArchKit.spawn_mesh(root, m_l, Vector3(-0.92, 0.0, 0.35), ice_mat, false, Vector3(-6.0, 35.0, 22.0))
	StageArchKit.spawn_mesh(root, m_r, Vector3(0.90, 0.0, 0.25), glow_mat, false, Vector3(8.0, -25.0, -24.0))
