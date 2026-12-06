class_name StageBiomeAbyssian
extends RefCounted

## 暗影深渊 · 锁链裂隙祭坛 3D 巨构建造器（360° 精雕零闪烁版）
## 标志奇观：
## - 断裂黑曜石裂隙巨门 + 悬浮碎裂拱心符印 + 4 座悬链浮空巨碑（外环绕缓慢自转的发光符文光环！）
## - 多面体锐利紫晶簇 + 断裂古代石拱桥残段 + 紫黑深渊流动幽雾带
## - 连绵暗渊绝壁远山脊 + 一体无缝弯曲双黑曜角塔
## - 东西悬崖延伸紫晶祭坛与零遮挡低矮南侧倒悬铁链/下沉断桥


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
	var rune_ring_tex: Texture2D = mats["rune_ring_tex"]

	var crystal_mat := StageArchKit.make_emissive_mat(Color(0.56, 0.24, 0.96), Color(0.88, 0.30, 1.42), 0.22, 0.92, 0.26)
	StageArchKit.register_drama_mat(ctx, crystal_mat, 0.68, 1.75)

	# 1. 零共面裂崖黑曜石悬空岛台 + 底部参差倒刺岩锥
	StageArchKit.build_floating_platform_skirt(parent, w, d, wall_mat, dark_mat, cap_mat, trim_mat)
	for sx: float in [-1.0, 1.0]:
		for sp_x: float in [cx + sx * 10.0, cx + sx * 22.0, cx + sx * 28.5]:
			StageArchKit.spawn_cylinder(parent, 2.0, 0.22, 11.2, 5, Vector3(sp_x, -7.4, -1.65), dark_mat, false)
			StageArchKit.spawn_cylinder(parent, 1.6, 0.20, 9.2, 5, Vector3(sp_x, -6.5, d + 1.55), dark_mat, false)

	# 2. 北侧断裂裂隙巨门（双斜立黑曜巨塔 + 悬浮符印拱心石 + 零共面断壁）
	var tower_rune_mat := StageArchKit.make_emissive_mat(Color(0.55, 0.22, 0.92), Color(0.85, 0.28, 1.38), 0.25)
	StageArchKit.register_drama_mat(ctx, tower_rune_mat, 0.72, 1.85)
	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_box(parent, Vector3(3.2, 13.2, 3.4), Vector3(cx + sx * 6.8, 6.4, -2.65), wall_mat, true, Vector3(0.0, 0.0, -sx * 9.0))
		StageArchKit.spawn_box(parent, Vector3(0.36, 10.6, 3.58), Vector3(cx + sx * 6.2, 6.2, -2.65), tower_rune_mat, false, Vector3(0.0, 0.0, -sx * 9.0))
		# 低矮黑曜石断壁 + 温润盖顶（不与巨塔共面）
		StageArchKit.spawn_box(parent, Vector3(11.0, 2.05, 1.5), Vector3(cx + sx * 16.5, 1.025, -1.75), wall_mat, true)
		StageArchKit.spawn_box(parent, Vector3(11.3, 0.22, 1.7), Vector3(cx + sx * 16.5, 2.16, -1.75), cap_mat, false)
		StageArchKit.spawn_box(parent, Vector3(4.6, 4.1, 1.85), Vector3(cx + sx * 24.8, 2.05, -2.05), dark_mat, true, Vector3(0.0, 0.0, -sx * 7.0))
		for bx: float in [cx + sx * 11.8, cx + sx * 21.5]:
			StageArchKit.spawn_wind_banner(parent, 1.55, 4.2, Vector3(bx, 5.4, -0.58), 0.0, banner_tex, cap_mat, bx * 0.5, 0.34)

	# 悬浮于北门正中上空的碎裂拱心石与发光裂隙符印 + 水平自转符文光环
	var keystone := Node3D.new()
	keystone.position = Vector3(cx, 8.6, -2.85)
	parent.add_child(keystone)
	StageArchKit.spawn_box(keystone, Vector3(4.8, 3.1, 2.2), Vector3.ZERO, wall_mat, false, Vector3(0.0, 0.0, 4.0))
	var seal_qm := QuadMesh.new()
	seal_qm.size = Vector2(2.8, 2.8)
	StageArchKit.spawn_mesh(keystone, seal_qm, Vector3(0.0, 0.0, 1.22), accent_mat, false)
	StageArchKit.spawn_hovering_rune_ring(keystone, 7.2, Vector3(0.0, -1.9, 0.0), rune_ring_tex, Color(0.86, 0.45, 1.0, 0.72), 0.38, ctx)
	StageArchKit.register_floater(ctx, keystone, 0.42, 1.05, 0.4)
	StageArchKit.spawn_omni_light(parent, Vector3(cx, 8.5, -0.5), Color(0.78, 0.36, 1.0), 2.5, 20.0, ctx, 1.95)

	# 3. 四座由巨型黑色 3D 悬链斜拉固定在深渊上空的浮空黑曜巨碑（每座外围环绕自转发光符文环！）
	var chain_mat := StageArchKit.make_pixel_mat(null, Color(0.18, 0.14, 0.25), 0.45, 0.72)
	var monolith_specs := [
		{"pos": Vector3(cx - 17.5, 4.0, -10.8), "anchor": Vector3(cx - 13.0, 2.1, -1.35), "h": 13.5, "spin": 0.32},
		{"pos": Vector3(cx + 17.5, 4.2, -10.8), "anchor": Vector3(cx + 13.0, 2.1, -1.35), "h": 13.5, "spin": -0.32},
		{"pos": Vector3(-10.2, 2.6, cz - 3.5), "anchor": Vector3(-1.35, 1.3, cz - 2.0), "h": 11.5, "spin": 0.28},
		{"pos": Vector3(w + 10.2, 2.8, cz - 3.5), "anchor": Vector3(w + 1.35, 1.3, cz - 2.0), "h": 11.5, "spin": -0.28},
	]
	for idx in range(monolith_specs.size()):
		var spec: Dictionary = monolith_specs[idx]
		var mpos: Vector3 = spec["pos"]
		var anchor: Vector3 = spec["anchor"]
		var mh: float = spec["h"]

		var mono := Node3D.new()
		mono.position = mpos
		parent.add_child(mono)
		StageArchKit.spawn_cylinder(mono, 1.35, 2.55, mh * 0.65, 6, Vector3(0.0, mh * 0.15, 0.0), pillar_mat, false)
		StageArchKit.spawn_cylinder(mono, 2.45, 0.25, mh * 0.45, 6, Vector3(0.0, -mh * 0.40, 0.0), dark_mat, false)
		StageArchKit.spawn_cylinder(mono, 2.70, 2.70, 0.46, 6, Vector3(0.0, mh * 0.18, 0.0), glow_mat, false)
		StageArchKit.spawn_hovering_rune_ring(mono, 8.2, Vector3(0.0, mh * 0.02, 0.0), rune_ring_tex, Color(0.84, 0.42, 1.0, 0.78), float(spec["spin"]), ctx)
		StageArchKit.register_floater(ctx, mono, 0.38, 0.85, float(idx) * 1.6)

		StageArchKit.spawn_hanging_chain(parent, anchor, mpos + Vector3(0.0, mh * 0.12, 0.0), 1.80, 20, chain_mat, Vector3(0.36, 0.80, 0.24))
		StageArchKit.spawn_box(parent, Vector3(2.0, 2.5, 2.0), anchor - Vector3(0.0, 0.55, 0.0), dark_mat, true)
		StageArchKit.spawn_box(parent, Vector3(2.25, 0.28, 2.25), anchor + Vector3(0.0, 0.84, 0.0), cap_mat, false)

	# 4. 东西延伸耳台锐利多面体紫晶簇 + 断裂古代石拱桥残段
	var crys_big := StageMeshBuilder.build_faceted_crystal(1.05, 5.8, 301)
	var crys_med := StageMeshBuilder.build_faceted_crystal(0.68, 3.8, 309)
	for side_dir: float in [-1.0, 1.0]:
		var ex: float = -3.8 if side_dir < 0.0 else w + 3.8
		for dz_off: float in [-4.8, 4.8]:
			StageArchKit.spawn_mesh(parent, crys_big, Vector3(ex, -0.10, cz + dz_off), pillar_mat, true, Vector3(0.0, dz_off * 12.0, side_dir * 11.0))
			StageArchKit.spawn_mesh(parent, crys_med, Vector3(ex - side_dir * 0.75, -0.10, cz + dz_off * 0.82), crystal_mat, false, Vector3(6.0, 34.0, -side_dir * 16.0))
		# 悬崖外侧悬浮断桥残石段
		var rem := Node3D.new()
		rem.position = Vector3(ex + side_dir * 7.8, -0.9, cz + 3.8)
		parent.add_child(rem)
		StageArchKit.spawn_box(rem, Vector3(6.2, 0.9, 4.4), Vector3.ZERO, cap_mat, false, Vector3(3.0, side_dir * 8.0, side_dir * -6.0))
		StageArchKit.spawn_mesh(rem, crys_med, Vector3(side_dir * 1.6, 0.35, 1.4), crystal_mat, false)
		StageArchKit.register_floater(ctx, rem, 0.34, 0.72, side_dir * 2.1)

	# 5. 南侧全低矮零遮挡外景（低矮暗晶灯桩 y ≤ 0.35 + 悬崖下方倒悬铁链与下沉浮空断桥 y = -4.5）
	for sx_s: float in [-1.0, 1.0]:
		StageArchKit.spawn_box(parent, Vector3(0.95, 0.24, 0.95), Vector3(cx + sx_s * 7.5, 0.12, d + 1.58), dark_mat, false)
		StageArchKit.spawn_cylinder(parent, 0.18, 0.28, 0.20, 5, Vector3(cx + sx_s * 7.5, 0.34, d + 1.58), crystal_mat, false)
		var s_isl := StageArchKit.spawn_floating_island(parent, 4.6, 8.5, Vector3(cx + sx_s * 18.5, -4.6, d + 11.8), dark_mat, cap_mat, trim_mat, ctx, 0.42, sx_s * 2.3)
		StageArchKit.spawn_mesh(s_isl, crys_med, Vector3(0.0, -0.1, 0.0), crystal_mat, false)
		StageArchKit.spawn_hanging_chain(parent, Vector3(cx + sx_s * 11.5, -1.35, d + 1.4), Vector3(cx + sx_s * 17.5, -4.2, d + 10.5), 1.4, 14, chain_mat, Vector3(0.28, 0.65, 0.20))

	# 6. 紫色裂隙冲天光柱 + 流动深渊紫雾带
	var ray_col := Color(0.82, 0.34, 1.0, 1.0)
	StageArchKit.spawn_god_ray(parent, 6.2, 34.0, Vector3(cx, 15.0, -14.0), Vector3.ZERO, ray_col, 0.34, ctx)
	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_god_ray(parent, 3.6, 26.0, Vector3(cx + sx * 17.5, 13.0, -10.8), Vector3(0.0, 0.0, -sx * 8.0), ray_col, 0.24, ctx)

	var abyss_mist := Color(0.54, 0.22, 0.85, 0.42)
	StageArchKit.spawn_mist_ribbon(parent, 138.0, 14.0, Vector3(cx, -6.5, -16.0), Vector3(-16.0, 0.0, 0.0), mist_tex, abyss_mist, 0.038, 0.56, 3.4)
	StageArchKit.spawn_mist_ribbon(parent, 165.0, 18.0, Vector3(cx, -2.5, -42.0), Vector3(-12.0, 0.0, 0.0), mist_tex, abyss_mist, -0.028, 0.52, 3.8)
	StageArchKit.spawn_mist_ribbon(parent, 100.0, 11.0, Vector3(cx, -8.5, d + 10.0), Vector3(-18.0, 0.0, 0.0), mist_tex, abyss_mist, 0.024, 0.46, 2.8)

	# 7. 环绕深渊的 8 座精雕碎裂浮空岛屿（带断拱门残骸 + 锐利紫晶簇）
	var isl_coords := [
		Vector3(cx - 32.0, -3.5, -26.0),
		Vector3(cx + 32.0, -2.5, -28.0),
		Vector3(cx - 12.0, -4.0, -35.0),
		Vector3(cx + 12.0, -3.2, -37.0),
		Vector3(-23.0, -4.5, 5.0),
		Vector3(w + 23.0, -4.2, 7.0),
		Vector3(-20.0, -5.5, 27.0),
		Vector3(w + 20.0, -5.0, 29.0),
	]
	for i in range(isl_coords.size()):
		var ip: Vector3 = isl_coords[i]
		var isl := StageArchKit.spawn_floating_island(parent, 4.8 + float(i % 3) * 1.4, 11.5, ip, dark_mat, cap_mat, trim_mat, ctx, 0.48, float(i) * 1.1)
		StageArchKit.spawn_mesh(isl, crys_big, Vector3(0.0, -0.1, 0.0), pillar_mat, false, Vector3(0.0, float(i) * 42.0, (1.0 if i % 2 == 0 else -1.0) * 10.0))
		StageArchKit.spawn_mesh(isl, crys_med, Vector3(1.5, -0.1, 1.2), crystal_mat, false, Vector3(8.0, float(i) * 28.0, -14.0))
		if i < 4:
			StageArchKit.spawn_hovering_rune_ring(isl, 6.2, Vector3(0.0, 2.8, 0.0), rune_ring_tex, Color(0.82, 0.36, 1.0, 0.56), 0.26 * (1.0 if i % 2 == 0 else -1.0), ctx)

	# 8. 极远景连绵暗渊绝壁山脊 + 一体无缝双弯角黑曜石巨塔 (z = -62)
	var ab_ridge_l := StageMeshBuilder.build_mountain_ridge(68.0, 32.0, 24.0, 53, 24)
	var ab_ridge_r := StageMeshBuilder.build_mountain_ridge(68.0, 34.0, 24.0, 59, 24)
	StageArchKit.spawn_mesh(parent, ab_ridge_l, Vector3(cx - 46.0, -14.5, -62.0), dark_mat, false)
	StageArchKit.spawn_mesh(parent, ab_ridge_r, Vector3(cx + 46.0, -14.5, -62.0), dark_mat, false)

	for sx: float in [-1.0, 1.0]:
		var horn_mesh := StageMeshBuilder.build_curved_rib(26.0, 54.0, 6.2, 0.65, sx, 14, 6, 0.34)
		StageArchKit.spawn_mesh(parent, horn_mesh, Vector3(cx, -12.0, -62.0), wall_mat, false, Vector3.ZERO, Vector3.ONE, 18.0)
		var horn_vein := StageMeshBuilder.build_curved_rib(24.2, 46.0, 1.25, 0.25, sx, 12, 5, 0.38)
		StageArchKit.spawn_mesh(parent, horn_vein, Vector3(cx, -10.0, -58.5), crystal_mat, false, Vector3.ZERO, Vector3.ONE, 18.0)

	# 9. MultiMesh 悬浮黑曜多面体碎岩环带 (90 块单 Draw Call + 宽裕安全 AABB)
	var rng := RandomNumberGenerator.new()
	rng.seed = 3037
	var shard_xforms: Array[Transform3D] = []
	for _i in range(90):
		var ang := rng.randf_range(-PI * 0.98, -PI * 0.02)
		var dist_r := rng.randf_range(28.0, 72.0)
		var sx_p := cx + cos(ang) * dist_r * 1.25
		var sz_p := cz + sin(ang) * dist_r
		var sy_p := rng.randf_range(-10.0, 15.0)
		var sc := Vector3(rng.randf_range(0.55, 2.0), rng.randf_range(0.9, 3.4), rng.randf_range(0.55, 2.0))
		var basis := Basis.from_euler(Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(0.0, TAU), rng.randf_range(-0.6, 0.6))).scaled(sc)
		shard_xforms.append(Transform3D(basis, Vector3(sx_p, sy_p, sz_p)))
	var shard_mesh := StageMeshBuilder.build_faceted_crystal(0.75, 1.85, 313)
	StageArchKit.spawn_multimesh_scatter(parent, shard_mesh, wall_mat, shard_xforms, false)
