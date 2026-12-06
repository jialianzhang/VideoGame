class_name StageBiomeRiftCore
extends RefCounted

## 裂隙穹核 · 时空星盘终战圣殿 3D 巨构建造器（第 5 终极生态：D5 双霸主 & 无尽每 5 波双 Boss 专属）
## 标志奇观：
## - 正北三层嵌套反向旋转的立体黄铜星盘巨环（build_astral_ring）环抱悬浮菲涅尔时空棱晶奇点核心
## - 四象限悬浮四大阵营破碎圣殿残垣（西北圣光尖拱 / 东北绯红断鸟居 / 东西暗影锁链巨碑与冰川断肋）
## - 4 座 HD-2D 星穹星盘立柱 + 断裂时空石桥 + 漂浮星尘碎石星环
## - 双霸主二阶段异变：三层星盘巨环 4x 狂转、核心棱晶拔升 3.2m 震颤、四阵营残垣光核全面点燃

static func build(parent: Node3D, _def: BiomeDef, mats: Dictionary, ctx: Dictionary) -> void:
	var w := StageCoords.ARENA_W_3D
	var d := StageCoords.ARENA_D_3D
	var cx := w * 0.5
	var cz := d * 0.5

	var wall_mat: StandardMaterial3D = mats["wall"]
	var dark_mat: StandardMaterial3D = mats["dark"]
	var cap_mat: StandardMaterial3D = mats["cap"]
	var pillar_mat: StandardMaterial3D = mats["pillar"]
	var trim_mat: StandardMaterial3D = mats["trim"]
	var glow_mat: StandardMaterial3D = mats["glow"]
	var accent_mat: StandardMaterial3D = mats["accent"]
	var banner_tex: Texture2D = mats["banner_tex"]
	var mist_tex: Texture2D = mats["mist_tex"]
	var astro_ring_tex: Texture2D = mats.get("astrolabe_ring_tex", mats["rune_ring_tex"])
	var pylon_tex: Texture2D = mats.get("astral_pylon_rift_tex", null)

	# 专属高光泽星盘黄铜材质 + 时空棱晶菲涅尔材质 + 四阵营残垣光核材质
	var brass_mat := StageArchKit.make_pixel_mat(
		mats["trim_tex"], Color(1.0, 0.92, 0.72), 0.30, 0.76, Color(0.32, 0.24, 0.08), 0.36,
		mats.get("trim_n", null), mats.get("trim_r", null)
	)
	StageArchKit.register_drama_mat(ctx, brass_mat, 0.42, 0.95, 1.55)

	var prism_cyan := StageArchKit.make_crystal_mat(
		Color(0.10, 0.36, 0.62), Color(0.45, 0.96, 1.0), Color(1.0, 0.94, 0.76), 0.72, 2.0, 1.55, ctx
	)
	var prism_violet := StageArchKit.make_crystal_mat(
		Color(0.28, 0.10, 0.56), Color(0.84, 0.46, 1.0), Color(0.65, 0.96, 1.0), 0.64, 2.1, 1.42, ctx
	)
	var rem_gold := StageArchKit.make_emissive_mat(Color(1.0, 0.88, 0.46), Color(1.3, 0.98, 0.36), 0.25)
	var rem_crimson := StageArchKit.make_emissive_mat(Color(1.0, 0.42, 0.48), Color(1.4, 0.36, 0.42), 0.25)
	var rem_violet := StageArchKit.make_emissive_mat(Color(0.82, 0.45, 1.0), Color(1.2, 0.36, 1.6), 0.25)
	var rem_frost := StageArchKit.make_emissive_mat(Color(0.55, 0.94, 1.0), Color(0.46, 1.18, 1.48), 0.22)
	for rm in [rem_gold, rem_crimson, rem_violet, rem_frost]:
		StageArchKit.register_drama_mat(ctx, rm, 0.68, 1.45, 2.45)

	# 1. 零共面宇宙黑曜石悬空圣坛 + 精致沉降石坎
	StageArchKit.build_floating_platform_skirt(parent, w, d, wall_mat, dark_mat, cap_mat, brass_mat)

	# 2. 北侧对称断裂星穹柱廊 + HD-2D 星盘立柱 + 飘扬星穹战旗
	for sx: float in [-1.0, 1.0]:
		# 内侧双座星穹方尖双柱（围合正北星盘大视野，完全敞开中门！）
		StageArchKit.spawn_fluted_column(parent, 0.72, 7.6, Vector3(cx + sx * 6.8, 0.0, -2.1), pillar_mat, true, 12)
		StageArchKit.spawn_bevel_box(parent, Vector3(1.85, 0.34, 1.85), Vector3(cx + sx * 6.8, 7.75, -2.1), brass_mat, false, Vector3.ZERO, 0.08)
		StageArchKit.spawn_mesh(parent, StageMeshBuilder.build_faceted_crystal(0.56, 2.2, 511 if sx < 0.0 else 521), Vector3(cx + sx * 6.8, 7.9, -2.1), prism_cyan, false)

		# 低矮倒角护栏（y = 1.25m，保证正北三层星盘与星海奇点 100% 通透可见）
		StageArchKit.spawn_bevel_box(parent, Vector3(15.6, 1.15, 1.15), Vector3(cx + sx * 16.0, 0.58, -1.65), wall_mat, true, Vector3.ZERO, 0.10)
		StageArchKit.spawn_bevel_box(parent, Vector3(16.0, 0.22, 1.32), Vector3(cx + sx * 16.0, 1.25, -1.65), cap_mat, false, Vector3.ZERO, 0.05)
		StageArchKit.spawn_box(parent, Vector3(15.6, 0.12, 0.12), Vector3(cx + sx * 16.0, 1.10, -1.04), brass_mat, false)

		if pylon_tex != null:
			StageArchKit.spawn_hd2d_prop(parent, Vector3(cx + sx * 10.6, 0.0, -2.4), 4.2, pylon_tex, wall_mat, cap_mat, Color(0.55, 0.92, 1.0), ctx, 0.44, false)
		for bx: float in [cx + sx * 14.5, cx + sx * 23.5]:
			StageArchKit.spawn_wind_banner(parent, 1.55, 4.2, Vector3(bx, 5.4, -0.50), 0.0, banner_tex, brass_mat, bx * 0.35, 0.28)

	# 正北向外延伸的悬浮断裂时空石阶桥（直通巨型星盘奇点）
	for step_i in range(4):
		var bz := -4.6 - float(step_i) * 4.6
		var by := -0.42 + float(step_i) * 0.28
		var seg := Node3D.new()
		seg.position = Vector3(cx, by, bz)
		parent.add_child(seg)
		StageArchKit.spawn_bevel_box(seg, Vector3(6.6 - float(step_i) * 0.45, 0.62, 3.2), Vector3.ZERO, cap_mat, false, Vector3(0.0, 0.0, (1.0 if step_i % 2 == 0 else -1.0) * 1.8), 0.08)
		StageArchKit.spawn_box(seg, Vector3(6.7 - float(step_i) * 0.45, 0.14, 0.16), Vector3(0.0, 0.28, 1.55), brass_mat, false)
		StageArchKit.register_floater(ctx, seg, 0.24, 0.95 + float(step_i) * 0.18, float(step_i) * 1.3)

	# 3. 正北震撼奇观：三层嵌套反向旋转立体星盘黄铜巨环 + 悬浮菲涅尔时空奇点棱晶核心（精准锚定常态北移画框中上区！）
	var core_root := Node3D.new()
	core_root.position = Vector3(cx, 6.8, -22.5)
	parent.add_child(core_root)
	StageArchKit.register_floater(ctx, core_root, 0.42, 0.65, 0.0)
	StageArchKit.register_phase2_riser(ctx, core_root, Vector3(0.0, 2.6, 0.0), 0.12)

	# 外环（直径 25.6m，黄铜星环，缓慢斜轴旋转）
	var ring_outer_pivot := Node3D.new()
	ring_outer_pivot.rotation_degrees = Vector3(66.0, 0.0, 14.0)
	core_root.add_child(ring_outer_pivot)
	StageArchKit.spawn_mesh(ring_outer_pivot, StageMeshBuilder.build_astral_ring(12.8, 0.98, 0.86, 40, 12), Vector3.ZERO, brass_mat, false, Vector3.ZERO, Vector3.ONE, 22.0)
	StageArchKit.register_spinner(ctx, ring_outer_pivot, 0.18, Vector3.UP, 3.8)

	# 中环（直径 18.4m，反向旋转 + 发光青蓝刻度）
	var ring_mid_pivot := Node3D.new()
	ring_mid_pivot.rotation_degrees = Vector3(-52.0, 24.0, -18.0)
	core_root.add_child(ring_mid_pivot)
	StageArchKit.spawn_mesh(ring_mid_pivot, StageMeshBuilder.build_astral_ring(9.2, 0.78, 0.72, 36, 8), Vector3.ZERO, prism_cyan, false, Vector3.ZERO, Vector3.ONE, 18.0)
	StageArchKit.register_spinner(ctx, ring_mid_pivot, -0.32, Vector3.UP, 4.0)

	# 内环（直径 11.4m，黄金星盘环 + 全息贴图光环）
	var ring_inner_pivot := Node3D.new()
	ring_inner_pivot.rotation_degrees = Vector3(84.0, 0.0, 0.0)
	core_root.add_child(ring_inner_pivot)
	StageArchKit.spawn_mesh(ring_inner_pivot, StageMeshBuilder.build_astral_ring(5.7, 0.62, 0.58, 28, 6), Vector3.ZERO, brass_mat, false, Vector3.ZERO, Vector3.ONE, 14.0)
	StageArchKit.register_spinner(ctx, ring_inner_pivot, 0.52, Vector3.UP, 4.2)

	# 核心双尖时空棱晶 + 星穹眼贴图
	var core_gem := Node3D.new()
	core_root.add_child(core_gem)
	StageArchKit.spawn_mesh(core_gem, StageMeshBuilder.build_faceted_crystal(1.95, 4.4, 541), Vector3(0.0, 0.0, 0.0), prism_cyan, false)
	StageArchKit.spawn_mesh(core_gem, StageMeshBuilder.build_faceted_crystal(1.95, 4.4, 547), Vector3(0.0, 0.0, 0.0), prism_violet, false, Vector3(180.0, 30.0, 0.0))
	StageArchKit.register_spinner(ctx, core_gem, 0.42, Vector3.UP, 3.6)

	var eye_qm := QuadMesh.new()
	eye_qm.size = Vector2(6.4, 6.4)
	StageArchKit.spawn_mesh(core_root, eye_qm, Vector3(0.0, 0.0, 2.4), accent_mat, false, Vector3.ZERO, Vector3.ONE, 10.0)
	StageArchKit.spawn_hovering_rune_ring(core_root, 15.2, Vector3(0.0, -4.4, 0.0), astro_ring_tex, Color(0.62, 0.94, 1.0, 0.72), -0.22, ctx)
	StageArchKit.spawn_omni_light(parent, Vector3(cx, 8.2, -14.0), Color(0.65, 0.88, 1.0), 2.8, 26.0, ctx, 1.85, Color(1.0, 0.82, 0.42))

	# 4. 四大阵营时空破碎残垣浮岛（环绕四象限并向裂隙穹核汇聚！）
	# 4A. 西北：圣光金殿破碎哥特尖拱残垣
	var nw_isl := StageArchKit.spawn_floating_island(parent, 6.4, 12.0, Vector3(cx - 24.5, 0.5, -16.5), dark_mat, cap_mat, brass_mat, ctx, 0.36, 0.4)
	StageArchKit.spawn_pointed_arch(nw_isl, 6.2, 4.4, 2.6, 1.5, 0.88, wall_mat, cap_mat, Vector3.ZERO, 28.0)
	StageArchKit.spawn_cylinder(nw_isl, 0.45, 0.45, 3.6, 8, Vector3(0.0, 3.0, 0.0), rem_gold, false)
	StageArchKit.spawn_omni_light(nw_isl, Vector3(0.0, 4.2, 1.5), Color(1.0, 0.84, 0.44), 1.8, 15.0, ctx, 1.75)

	# 4B. 东北：绯红忍庭悬浮断鸟居残垣
	var ne_isl := StageArchKit.spawn_floating_island(parent, 6.4, 12.0, Vector3(cx + 24.5, 0.8, -16.5), dark_mat, cap_mat, brass_mat, ctx, 0.36, 1.9)
	StageArchKit.spawn_cylinder(ne_isl, 0.42, 0.50, 6.4, 8, Vector3(-2.6, 3.2, 0.0), rem_crimson, false, Vector3(0.0, -26.0, 4.0))
	StageArchKit.spawn_cylinder(ne_isl, 0.42, 0.50, 6.4, 8, Vector3(2.6, 3.2, 0.0), rem_crimson, false, Vector3(0.0, -26.0, -3.0))
	var torii_cap := StageMeshBuilder.build_curved_pagoda_roof(9.2, 1.6, 0.85, 0.65, 6)
	StageArchKit.spawn_mesh(ne_isl, torii_cap, Vector3(0.0, 6.4, 0.0), dark_mat, false, Vector3(0.0, -26.0, 0.0))
	StageArchKit.spawn_omni_light(ne_isl, Vector3(0.0, 4.2, 1.5), Color(1.0, 0.38, 0.44), 1.8, 15.0, ctx, 1.75)

	# 4C. 西翼耳台：暗影深渊锯齿巨碑 + 悬浮符文环 + 铁链
	var chain_mat := StageArchKit.make_pixel_mat(null, Color(0.24, 0.20, 0.34), 0.38, 0.78)
	var w_isl := StageArchKit.spawn_floating_island(parent, 5.2, 10.5, Vector3(-11.5, 1.2, cz - 1.5), dark_mat, cap_mat, brass_mat, ctx, 0.42, 3.1)
	StageArchKit.spawn_mesh(w_isl, StageMeshBuilder.build_jagged_monolith(2.1, 10.2, 563), Vector3(0.0, 4.2, 0.0), wall_mat, false)
	StageArchKit.spawn_mesh(w_isl, StageMeshBuilder.build_faceted_crystal(0.85, 3.6, 569), Vector3(1.6, 0.0, 1.4), prism_violet, false)
	StageArchKit.spawn_hovering_rune_ring(w_isl, 7.2, Vector3(0.0, 3.8, 0.0), astro_ring_tex, Color(0.84, 0.46, 1.0, 0.75), 0.36, ctx)
	StageArchKit.spawn_hanging_chain(parent, Vector3(-1.35, 1.2, cz - 1.5), Vector3(-10.5, 4.5, cz - 1.5), 1.5, 16, chain_mat, Vector3(0.32, 0.72, 0.22))
	StageArchKit.spawn_omni_light(w_isl, Vector3(1.5, 4.0, 1.0), Color(0.78, 0.38, 1.0), 1.7, 14.0, ctx, 1.75)

	# 4D. 东翼耳台：极寒冰原悬浮菲涅尔冰川断肋 + 冰晶簇
	var e_isl := StageArchKit.spawn_floating_island(parent, 5.2, 10.5, Vector3(w + 11.5, 1.2, cz - 1.5), dark_mat, cap_mat, brass_mat, ctx, 0.42, 4.6)
	var e_rib := StageMeshBuilder.build_curved_rib(4.2, 8.8, 1.15, 0.18, -1.0, 10, 6, 0.15)
	StageArchKit.spawn_mesh(e_isl, e_rib, Vector3(1.8, -0.2, 0.0), prism_cyan, false, Vector3(0.0, 22.0, 0.0))
	StageArchKit.spawn_mesh(e_isl, StageMeshBuilder.build_faceted_crystal(0.95, 4.6, 577), Vector3(-1.2, -0.1, 1.4), prism_cyan, false)
	StageArchKit.spawn_cylinder(e_isl, 0.40, 0.40, 2.8, 6, Vector3(0.0, 1.4, 0.0), rem_frost, false)
	StageArchKit.spawn_omni_light(e_isl, Vector3(-1.5, 4.0, 1.0), Color(0.42, 0.92, 1.0), 1.7, 14.0, ctx, 1.75)

	# 东西近边 HD-2D 星盘立柱与矮石柱廊
	for side_dir: float in [-1.0, 1.0]:
		var ex: float = -0.82 if side_dir < 0.0 else w + 0.82
		if pylon_tex != null:
			StageArchKit.spawn_hd2d_prop(parent, Vector3(ex + side_dir * 2.4, -0.05, cz + 5.2), 3.9, pylon_tex, wall_mat, cap_mat, Color(0.55, 0.92, 1.0), ctx, 0.42, false)
		for pz: float in [4.0, 11.0, 25.0, 32.0]:
			var ph := 4.4 if pz < 15.0 else 2.6
			StageArchKit.spawn_fluted_column(parent, 0.46, ph, Vector3(ex + side_dir * 0.65, 0.0, pz), pillar_mat, true, 10)
			StageArchKit.spawn_mesh(parent, StageMeshBuilder.build_faceted_crystal(0.32, 1.1, int(pz * 13)), Vector3(ex + side_dir * 0.65, ph, pz), prism_cyan if side_dir > 0.0 else prism_violet, false)

	# 5. 南侧全低矮零遮挡外景 + 悬崖下方星盘浮石
	for sx_s: float in [-1.0, 1.0]:
		StageArchKit.spawn_bevel_box(parent, Vector3(0.92, 0.24, 0.92), Vector3(cx + sx_s * 7.5, 0.12, d + 1.58), cap_mat, false, Vector3.ZERO, 0.05)
		StageArchKit.spawn_cylinder(parent, 0.20, 0.26, 0.20, 6, Vector3(cx + sx_s * 7.5, 0.34, d + 1.58), glow_mat, false)
		var s_isl := StageArchKit.spawn_floating_island(parent, 4.4, 8.2, Vector3(cx + sx_s * 18.0, -4.6, d + 11.5), dark_mat, cap_mat, brass_mat, ctx, 0.38, sx_s * 2.2)
		StageArchKit.spawn_mesh(s_isl, StageMeshBuilder.build_faceted_crystal(0.75, 2.8, 587), Vector3.ZERO, prism_cyan if sx_s > 0.0 else prism_violet, false)

	# 6. 双色时空体积光束（青蓝与星金交错，二阶段暴走）+ 流动星云雾带
	StageArchKit.spawn_god_ray(parent, 7.6, 36.0, Vector3(cx, 15.0, -24.5), Vector3(10.0, 0.0, 0.0), Color(0.55, 0.94, 1.0, 1.0), 0.36, ctx, Color(1.0, 0.84, 0.44, 1.0))
	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_god_ray(parent, 4.4, 28.0, Vector3(cx + sx * 24.5, 13.0, -16.5), Vector3(12.0, 0.0, -sx * 16.0), Color(0.96, 0.80, 0.42, 1.0) if sx < 0.0 else Color(0.84, 0.44, 1.0, 1.0), 0.25, ctx)

	var star_mist := Color(0.46, 0.42, 0.88, 0.38)
	StageArchKit.spawn_mist_ribbon(parent, 142.0, 15.0, Vector3(cx, -6.0, -16.0), Vector3(-16.0, 0.0, 0.0), mist_tex, star_mist, 0.032, 0.54, 3.4, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 170.0, 18.0, Vector3(cx, -2.0, -44.0), Vector3(-12.0, 0.0, 0.0), mist_tex, Color(0.40, 0.72, 0.95, 0.34), -0.026, 0.50, 3.8, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 102.0, 11.0, Vector3(cx, -8.2, d + 10.0), Vector3(-18.0, 0.0, 0.0), mist_tex, star_mist, 0.024, 0.44, 2.8, ctx)

	# 7. MultiMesh 环绕星海的漂浮碎裂神殿晶石环带（96 块单 Draw Call）
	var rng := RandomNumberGenerator.new()
	rng.seed = 5059
	var shard_xforms: Array[Transform3D] = []
	for _i in range(96):
		var ang := rng.randf_range(-PI * 0.98, -PI * 0.02)
		var dist_r := rng.randf_range(32.0, 74.0)
		var sx_p := cx + cos(ang) * dist_r * 1.28
		var sz_p := cz + sin(ang) * dist_r
		var sy_p := rng.randf_range(-10.0, 17.0)
		var sc := Vector3(rng.randf_range(0.55, 1.9), rng.randf_range(1.1, 3.8), rng.randf_range(0.55, 1.9))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(0.0, TAU), rng.randf_range(-0.5, 0.5))).scaled(sc)
		shard_xforms.append(Transform3D(basis, Vector3(sx_p, sy_p, sz_p)))
	var shard_mesh := StageMeshBuilder.build_faceted_crystal(0.72, 1.95, 593)
	StageArchKit.spawn_multimesh_scatter(parent, shard_mesh, wall_mat, shard_xforms, false)
