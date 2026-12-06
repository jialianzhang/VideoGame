class_name StageBiomeSonghai
extends RefCounted

## 绯红忍庭 · 血月鸟居圣域 3D 巨构建造器（v3.0 Pixel PBR + 石灯笼立牌 + Boss 二阶段血月妖焰异变）
## 标志奇观：
## - 三重递进朱红巨型大鸟居（直指血月）+ 倒角石垣与悬空暗木朱桥
## - 四面弧形翘角飞檐楼阁 + 暖光和纸格栅窗 + 6 株虬曲绯红巨樱树 + 6 座 HD-2D 石灯笼立牌
## - Boss 二阶段（影刃剑圣 <50% HP）：血月天幕膨大染赤、鸟居与灯火光源转为炽红妖焰、双道灵瀑高能燃红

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
	var sakura_tex: Texture2D = mats["sakura_tex"]
	var lantern_tex: Texture2D = mats.get("lantern_songhai_tex", null)
	var mist_tex: Texture2D = mats["mist_tex"]

	var bark_mat := StageArchKit.make_pixel_mat(mats["wall_tex"], Color(0.28, 0.16, 0.20), 0.94, 0.04, Color.BLACK, 0.38, mats.get("wall_n", null))

	# 1. 零共面石垣基座 + 精致沉降石坎 + 四向观景露台
	StageArchKit.build_floating_platform_skirt(parent, w, d, wall_mat, dark_mat, cap_mat, trim_mat)

	# 2. 正北朝圣悬空暗木朱桥（严格起于 z=-1.14 且顶面 y=-0.10，与主托盘零共面！）
	StageArchKit.spawn_bevel_box(parent, Vector3(7.4, 0.84, 33.4), Vector3(cx, -0.52, -17.84), cap_mat, false, Vector3.ZERO, 0.08)
	StageArchKit.spawn_bevel_box(parent, Vector3(0.42, 0.58, 33.2), Vector3(cx - 3.6, 0.20, -17.84), pillar_mat, false, Vector3.ZERO, 0.05)
	StageArchKit.spawn_bevel_box(parent, Vector3(0.42, 0.58, 33.2), Vector3(cx + 3.6, 0.20, -17.84), pillar_mat, false, Vector3.ZERO, 0.05)
	for bz: float in [-6.5, -14.5, -22.5, -30.5]:
		StageArchKit.spawn_bevel_box(parent, Vector3(2.2, 13.0, 2.2), Vector3(cx - 2.6, -7.2, bz), dark_mat, false, Vector3.ZERO, 0.16)
		StageArchKit.spawn_bevel_box(parent, Vector3(2.2, 13.0, 2.2), Vector3(cx + 2.6, -7.2, bz), dark_mat, false, Vector3.ZERO, 0.16)

	# 三重递进朱红巨型大鸟居（直指正北血月，尺寸与间距精调适配渐进抬头视角）
	_spawn_grand_torii(parent, Vector3(cx, 0.0, -2.1), 9.4, 7.2, pillar_mat, dark_mat, roof_mat, glow_mat, ctx)
	_spawn_grand_torii(parent, Vector3(cx, -0.05, -12.6), 12.4, 10.6, pillar_mat, dark_mat, roof_mat, glow_mat, ctx)
	_spawn_grand_torii(parent, Vector3(cx, -0.20, -26.0), 16.8, 15.2, pillar_mat, dark_mat, roof_mat, glow_mat, ctx)

	# 3. 北侧左右对称弧形翘角飞檐楼阁 + 角楼小亭 + 虬曲巨樱树 + HD-2D 石灯笼立牌
	for sx: float in [-1.0, 1.0]:
		var px: float = cx + sx * 16.5
		_spawn_pagoda_pavilion(parent, Vector3(px, 0.0, -4.4), 1.0, wall_mat, dark_mat, pillar_mat, roof_mat, cap_mat, accent_mat, ctx)
		_spawn_pagoda_pavilion(parent, Vector3(cx + sx * 28.8, 0.0, -3.0), 0.72, wall_mat, dark_mat, pillar_mat, roof_mat, cap_mat, accent_mat, ctx)

		StageArchKit.spawn_bevel_box(parent, Vector3(21.6, 1.95, 1.18), Vector3(cx + sx * 17.6, 0.975, -1.25), wall_mat, true, Vector3.ZERO, 0.10)
		StageArchKit.spawn_bevel_box(parent, Vector3(22.1, 0.30, 1.56), Vector3(cx + sx * 17.6, 2.12, -1.25), cap_mat, false, Vector3.ZERO, 0.06)
		StageArchKit.spawn_box(parent, Vector3(21.6, 0.14, 0.12), Vector3(cx + sx * 17.6, 1.92, -0.62), trim_mat, false)

		# 北侧近边精绘 HD-2D 石灯笼（夹道点亮朱桥入口与楼阁前方）
		if lantern_tex != null:
			StageArchKit.spawn_hd2d_prop(parent, Vector3(cx + sx * 6.8, 0.0, -2.5), 3.4, lantern_tex, wall_mat, cap_mat, Color(1.0, 0.62, 0.42), ctx, 0.42, false)
			StageArchKit.spawn_hd2d_prop(parent, Vector3(cx + sx * 21.5, 0.0, -2.3), 3.1, lantern_tex, wall_mat, cap_mat, Color(1.0, 0.62, 0.42), ctx, 0.38, false)

		StageArchKit.spawn_gnarled_sakura_tree(parent, Vector3(cx + sx * 10.6, -0.2, -3.4), Vector2(-sx * 0.45, 0.90), 1.08, sakura_tex, bark_mat, sx * 1.4)
		StageArchKit.spawn_gnarled_sakura_tree(parent, Vector3(cx + sx * 23.6, -0.2, -3.0), Vector2(-sx * 0.35, 0.92), 0.98, sakura_tex, bark_mat, sx * 2.8)

		for bx: float in [cx + sx * 7.5, cx + sx * 22.8]:
			StageArchKit.spawn_wind_banner(parent, 1.55, 4.2, Vector3(bx, 5.5, -0.42), 0.0, banner_tex, cap_mat, bx * 0.4, 0.28)

	# 4. 东西两侧观景露台小鸟居 + 悬崖探出巨樱树 + 石灯笼 + 悬灯索链 + 延伸木石观景栈桥
	for side_dir: float in [-1.0, 1.0]:
		var ex: float = -0.82 if side_dir < 0.0 else w + 0.82
		var side_t := _spawn_grand_torii(parent, Vector3(ex + side_dir * 3.1, -0.05, cz), 7.6, 6.8, pillar_mat, dark_mat, roof_mat, glow_mat, ctx)
		side_t.rotation_degrees.y = 90.0
		StageArchKit.spawn_gnarled_sakura_tree(parent, Vector3(ex + side_dir * 2.4, -0.2, cz - 8.2), Vector2(-side_dir * 0.85, 0.45), 1.02, sakura_tex, bark_mat, side_dir * 3.2)
		if lantern_tex != null:
			StageArchKit.spawn_hd2d_prop(parent, Vector3(ex + side_dir * 2.1, -0.05, cz + 5.6), 3.2, lantern_tex, wall_mat, cap_mat, Color(1.0, 0.62, 0.42), ctx, 0.40, false)

		var deck_x: float = ex + side_dir * 8.6
		StageArchKit.spawn_bevel_box(parent, Vector3(6.8, 0.65, 5.0), Vector3(deck_x, -0.48, cz), cap_mat, false, Vector3.ZERO, 0.08)
		for b_dz: float in [-2.35, 2.35]:
			StageArchKit.spawn_bevel_box(parent, Vector3(6.8, 0.42, 0.32), Vector3(deck_x, 0.06, cz + b_dz), pillar_mat, false, Vector3.ZERO, 0.05)

		for lz: float in [4.5, 11.5, 24.5, 31.5]:
			var lpos := Vector3(ex + side_dir * 0.48, 0.0, lz)
			StageArchKit.spawn_cylinder(parent, 0.20, 0.26, 3.7, 6, lpos + Vector3(0.0, 1.85, 0.0), pillar_mat, true)
			StageArchKit.spawn_bevel_box(parent, Vector3(1.05, 0.20, 1.05), lpos + Vector3(0.0, 3.82, 0.0), cap_mat, false, Vector3.ZERO, 0.04)
			StageArchKit.spawn_cylinder(parent, 0.34, 0.30, 0.72, 8, lpos + Vector3(0.0, 3.22, 0.0), glow_mat, false)
		StageArchKit.spawn_hanging_chain(parent, Vector3(ex + side_dir * 0.48, 3.55, 4.5), Vector3(ex + side_dir * 0.48, 3.55, 11.5), 0.82, 12, dark_mat, Vector3(0.12, 0.55, 0.12))
		StageArchKit.spawn_hanging_chain(parent, Vector3(ex + side_dir * 0.48, 3.55, 24.5), Vector3(ex + side_dir * 0.48, 3.55, 31.5), 0.82, 12, dark_mat, Vector3(0.12, 0.55, 0.12))

	# 5. 南侧全低矮零遮挡外景
	for sx_s: float in [-1.0, 1.0]:
		StageArchKit.spawn_bevel_box(parent, Vector3(0.85, 0.26, 0.85), Vector3(cx + sx_s * 7.4, 0.13, d + 1.55), dark_mat, false, Vector3.ZERO, 0.05)
		StageArchKit.spawn_cylinder(parent, 0.24, 0.24, 0.18, 6, Vector3(cx + sx_s * 7.4, 0.35, d + 1.55), glow_mat, false)
		var s_isl := StageArchKit.spawn_floating_island(parent, 4.2, 7.5, Vector3(cx + sx_s * 17.5, -4.4, d + 11.0), dark_mat, cap_mat, trim_mat, ctx, 0.0, 0.0)
		StageArchKit.spawn_cylinder(s_isl, 0.45, 0.52, 1.6, 6, Vector3(0.0, 0.8, 0.0), pillar_mat, false)
		StageArchKit.spawn_cylinder(s_isl, 0.36, 0.36, 0.62, 6, Vector3(0.0, 1.85, 0.0), glow_mat, false)

	# 6. 绯红月辉光束（Boss 二阶段化作猩红妖月血柱）+ 多层雾谷流云带
	var ray_col := Color(1.0, 0.46, 0.42, 1.0)
	var ray_p2 := Color(1.0, 0.14, 0.20, 1.0)
	StageArchKit.spawn_god_ray(parent, 7.2, 28.0, Vector3(cx, 12.0, -15.0), Vector3(14.0, 0.0, 0.0), ray_col, 0.30, ctx, ray_p2)
	var mist_col := Color(0.88, 0.42, 0.48, 0.38)
	StageArchKit.spawn_mist_ribbon(parent, 136.0, 14.0, Vector3(cx, -5.8, -16.0), Vector3(-14.0, 0.0, 0.0), mist_tex, mist_col, 0.036, 0.56, 3.2, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 160.0, 16.0, Vector3(cx, -3.2, -38.0), Vector3(-10.0, 0.0, 0.0), mist_tex, mist_col, -0.028, 0.52, 3.5, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 100.0, 11.0, Vector3(cx, -8.2, d + 10.0), Vector3(-18.0, 0.0, 0.0), mist_tex, mist_col, 0.025, 0.44, 2.8, ctx)

	# 7. 连绵起伏青灰远山脊 + 双道发光灵瀑 + 山腰灯火楼阁
	var mtn_mat := StageArchKit.make_uv_pixel_mat(mats["wall_tex"], Color(0.42, 0.24, 0.30), 0.94, 0.04, Color.BLACK, mats.get("wall_n", null))
	var fall_mat := StageArchKit.make_emissive_mat(Color(0.85, 0.52, 0.58), Color(1.15, 0.54, 0.60), 0.2, 0.80)
	StageArchKit.register_drama_mat(ctx, fall_mat, 0.62, 1.35, 2.25)
	for sx: float in [-1.0, 1.0]:
		var ridge_near := StageMeshBuilder.build_mountain_ridge(56.0, 30.0, 22.0, 21 if sx < 0.0 else 29, 24)
		var ridge_far := StageMeshBuilder.build_mountain_ridge(78.0, 44.0, 28.0, 37 if sx < 0.0 else 43, 28)
		StageArchKit.spawn_mesh(parent, ridge_near, Vector3(cx + sx * 39.0, -14.5, -44.0), mtn_mat, false, Vector3(0.0, sx * -12.0, 0.0))
		StageArchKit.spawn_mesh(parent, ridge_far, Vector3(cx + sx * 54.0, -14.5, -66.0), dark_mat, false, Vector3(0.0, sx * -6.0, 0.0))
		StageArchKit.spawn_box(parent, Vector3(3.2, 24.0, 0.85), Vector3(cx + sx * 24.5, -2.5, -36.0), fall_mat, false, Vector3(8.0, sx * -14.0, 0.0))
		StageArchKit.spawn_mist_ribbon(parent, 16.0, 7.5, Vector3(cx + sx * 24.5, -11.0, -34.5), Vector3(-10.0, 0.0, 0.0), mist_tex, Color(1.0, 0.62, 0.65, 0.55), 0.06, 0.65, 1.5, ctx)
		var shrine_isl := StageArchKit.spawn_floating_island(parent, 5.2, 11.0, Vector3(cx + sx * 31.0, 3.5, -34.0), dark_mat, cap_mat, trim_mat, ctx, 0.0, 0.0)
		_spawn_pagoda_pavilion(shrine_isl, Vector3.ZERO, 0.78, wall_mat, dark_mat, pillar_mat, roof_mat, cap_mat, accent_mat, ctx)

	# 8. MultiMesh 沿桥悬灯 + 44 盏深渊雾谷漂浮暖光河灯
	var lantern_xforms: Array[Transform3D] = []
	for sx: float in [-1.0, 1.0]:
		for i in range(14):
			var lx: float = cx + sx * (5.2 + float(i) * 1.55)
			var lz := -3.5 - float(i) * 2.5
			var ly := 1.4 + sin(float(i) * 0.6) * 0.8 + float(i) * 0.22
			lantern_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.48, 0.90, 0.48)), Vector3(lx, ly, lz)))
	var rng := RandomNumberGenerator.new()
	rng.seed = 2048
	for _r in range(44):
		var ang := rng.randf_range(0.0, TAU)
		var dist_r := rng.randf_range(33.0, 66.0)
		var rlx := cx + cos(ang) * dist_r * 1.15
		var rlz := cz + sin(ang) * dist_r * 0.85
		lantern_xforms.append(Transform3D(Basis.IDENTITY.scaled(Vector3(0.68, 0.52, 0.68)), Vector3(rlx, -14.2, rlz)))
	var lantern_mesh := CylinderMesh.new()
	lantern_mesh.top_radius = 0.45
	lantern_mesh.bottom_radius = 0.35
	lantern_mesh.height = 1.0
	lantern_mesh.radial_segments = 8
	StageArchKit.spawn_multimesh_scatter(parent, lantern_mesh, glow_mat, lantern_xforms, false)


static func _spawn_grand_torii(
	parent: Node3D,
	pos: Vector3,
	span_w: float,
	height: float,
	pillar_mat: Material,
	dark_mat: Material,
	roof_mat: Material,
	glow_mat: Material,
	ctx: Dictionary
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	parent.add_child(root)

	var half_w := span_w * 0.42
	var col_r := clampf(height * 0.055, 0.36, 1.0)
	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_bevel_box(root, Vector3(col_r * 3.1, height * 0.16, col_r * 3.1), Vector3(sx * half_w, height * 0.08, 0.0), dark_mat, true, Vector3.ZERO, 0.12)
		StageArchKit.spawn_cylinder(root, col_r * 0.92, col_r * 1.05, height * 0.95, 10, Vector3(sx * half_w, height * 0.475, 0.0), pillar_mat, true)
	StageArchKit.spawn_bevel_box(root, Vector3(span_w * 1.12, height * 0.082, col_r * 1.38), Vector3(0.0, height * 0.77, 0.0), pillar_mat, true, Vector3.ZERO, 0.08)
	StageArchKit.spawn_bevel_box(root, Vector3(span_w * 0.16, height * 0.18, col_r * 1.68), Vector3(0.0, height * 0.86, 0.0), dark_mat, true, Vector3.ZERO, 0.06)
	StageArchKit.spawn_box(root, Vector3(span_w * 0.10, height * 0.10, col_r * 1.84), Vector3(0.0, height * 0.86, 0.0), glow_mat, false)
	StageArchKit.spawn_bevel_box(root, Vector3(span_w * 1.26, height * 0.095, col_r * 2.05), Vector3(0.0, height * 0.96, 0.0), pillar_mat, true, Vector3.ZERO, 0.08)
	var kasagi_mesh := StageMeshBuilder.build_curved_pagoda_roof(span_w * 1.50, col_r * 3.0, height * 0.09, height * 0.085, 6)
	StageArchKit.spawn_mesh(root, kasagi_mesh, Vector3(0.0, height * 1.01, 0.0), roof_mat, false)
	if height <= 12.0:
		StageArchKit.spawn_omni_light(root, Vector3(0.0, height * 0.62, 1.4), Color(1.0, 0.48, 0.36), 2.1, 17.0, ctx, 1.75, Color(1.0, 0.16, 0.22))
	return root


static func _spawn_pagoda_pavilion(
	parent: Node3D,
	pos: Vector3,
	sc: float,
	wall_mat: Material,
	dark_mat: Material,
	pillar_mat: Material,
	roof_mat: Material,
	cap_mat: Material,
	accent_mat: Material,
	ctx: Dictionary
) -> Node3D:
	var root := Node3D.new()
	root.position = pos
	root.scale = Vector3.ONE * sc
	parent.add_child(root)

	StageArchKit.spawn_bevel_box(root, Vector3(8.2, 1.95, 7.2), Vector3(0.0, 0.975, 0.0), dark_mat, true, Vector3.ZERO, 0.16)
	StageArchKit.spawn_bevel_box(root, Vector3(8.5, 0.24, 7.5), Vector3(0.0, 2.06, 0.0), cap_mat, false, Vector3.ZERO, 0.06)
	StageArchKit.spawn_bevel_box(root, Vector3(6.8, 4.0, 5.8), Vector3(0.0, 4.18, 0.0), wall_mat, true, Vector3.ZERO, 0.14)
	var win_qm := QuadMesh.new()
	win_qm.size = Vector2(4.8, 2.5)
	StageArchKit.spawn_mesh(root, win_qm, Vector3(0.0, 4.15, 2.98), accent_mat, false)
	var roof1 := StageMeshBuilder.build_curved_pagoda_roof(11.6, 9.8, 2.1, 0.88, 8)
	StageArchKit.spawn_mesh(root, roof1, Vector3(0.0, 6.22, 0.0), roof_mat, false)

	StageArchKit.spawn_bevel_box(root, Vector3(4.6, 3.0, 4.0), Vector3(0.0, 8.35, 0.0), pillar_mat, true, Vector3.ZERO, 0.12)
	var win2_qm := QuadMesh.new()
	win2_qm.size = Vector2(3.1, 1.75)
	StageArchKit.spawn_mesh(root, win2_qm, Vector3(0.0, 8.35, 2.08), accent_mat, false)
	var roof2 := StageMeshBuilder.build_curved_pagoda_roof(8.8, 7.6, 2.6, 0.78, 8)
	StageArchKit.spawn_mesh(root, roof2, Vector3(0.0, 9.95, 0.0), roof_mat, false)
	StageArchKit.spawn_cylinder(root, 0.12, 0.24, 2.3, 6, Vector3(0.0, 13.4, 0.0), cap_mat, false)

	if sc >= 0.9:
		StageArchKit.spawn_omni_light(root, Vector3(0.0, 4.4, 4.6), Color(1.0, 0.62, 0.35), 2.0, 14.0, ctx, 1.7, Color(1.0, 0.22, 0.24))
	return root
