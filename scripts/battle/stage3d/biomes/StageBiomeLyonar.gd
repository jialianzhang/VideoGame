class_name StageBiomeLyonar
extends RefCounted

## 圣光金殿 · 云巅大圣堂 3D 巨构建造器（v3.0 Pixel PBR + 精雕尖拱 + Boss 二阶段日蚀圣裁异变）
## 标志奇观：
## - 全倒角线脚柱廊 + 一体无缝哥特尖拱 + 凹槽神殿石柱 + 像素 PBR 法线/粗糙度立体受光
## - 黄金构图重校：玫瑰彩绘玻璃窗、双钟楼、4 座翼天使立牌与正北 48m 擎天圣剑完整落入渐进抬头视野
## - Boss 二阶段（耀阳裁决官 <50% HP）：远景圣剑光核升起全燃、背后的巨型圣光轮倍速狂转、斜射圣光转为炽金日蚀倾泻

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
	var statue_tex: Texture2D = mats["statue_lyonar_tex"]
	var mist_tex: Texture2D = mats["mist_tex"]

	var solar_crystal := StageArchKit.make_crystal_mat(
		Color(0.55, 0.36, 0.08),
		Color(1.0, 0.88, 0.42),
		Color(1.0, 0.96, 0.78),
		0.65, 2.0, 1.35, ctx
	)

	# 1. 零共面多层悬空神坛基座 + 精致沉降石坎 + 四向礼仪露台
	StageArchKit.build_floating_platform_skirt(parent, w, d, wall_mat, dark_mat, cap_mat, trim_mat)

	# 2. 北侧通透云巅大圣堂立面（无缝哥特尖拱 + 倒角石栏 + 凹槽石柱）
	StageArchKit.spawn_pointed_arch(parent, 8.8, 4.4, 3.0, 2.3, 1.28, wall_mat, cap_mat, Vector3(cx, 0.0, -2.05), 0.0)
	for sx_b: float in [-1.0, 1.0]:
		var bar_cx: float = cx + sx_b * 15.6
		StageArchKit.spawn_bevel_box(parent, Vector3(17.6, 1.28, 1.08), Vector3(bar_cx, 0.64, -1.65), wall_mat, true, Vector3.ZERO, 0.10)
		StageArchKit.spawn_bevel_box(parent, Vector3(17.9, 0.24, 1.26), Vector3(bar_cx, 1.38, -1.65), cap_mat, false, Vector3.ZERO, 0.06)
		StageArchKit.spawn_box(parent, Vector3(17.6, 0.14, 0.10), Vector3(bar_cx, 1.22, -1.06), trim_mat, false)

	# 发光哥特玫瑰彩绘玻璃窗（精准压低至 y=4.65，稳落渐进抬头镜头黄金上半屏！）
	StageArchKit.spawn_cylinder(parent, 2.15, 2.15, 0.48, 16, Vector3(cx, 4.75, -2.22), cap_mat, false, Vector3(90.0, 0.0, 0.0))
	var rose_qm := QuadMesh.new()
	rose_qm.size = Vector2(3.80, 3.80)
	StageArchKit.spawn_mesh(parent, rose_qm, Vector3(cx, 4.75, -1.86), accent_mat, false, Vector3.ZERO, Vector3.ONE, 6.0)
	StageArchKit.spawn_omni_light(parent, Vector3(cx, 5.2, -0.2), Color(1.0, 0.85, 0.48), 2.3, 19.0, ctx, 1.75, Color(1.0, 0.62, 0.24))

	# 圣堂主双钟楼尖塔 + 无缝弯曲飞扶壁 + 圣光翼天使雕像
	for sx: float in [-1.0, 1.0]:
		var tx: float = cx + sx * 6.0
		StageArchKit.spawn_bevel_box(parent, Vector3(2.9, 8.8, 3.0), Vector3(tx, 4.4, -2.35), wall_mat, true, Vector3.ZERO, 0.18)
		StageArchKit.spawn_bevel_box(parent, Vector3(3.35, 0.38, 3.45), Vector3(tx, 8.98, -2.35), cap_mat, false, Vector3.ZERO, 0.09)
		StageArchKit.spawn_cylinder(parent, 0.14, 1.75, 5.4, 4, Vector3(tx, 11.85, -2.35), roof_mat, false, Vector3(0.0, 45.0, 0.0))
		StageArchKit.spawn_mesh(parent, StageMeshBuilder.build_faceted_crystal(0.42, 1.85, 110 if sx < 0.0 else 117), Vector3(tx, 9.2, -2.35), solar_crystal, false)

		# 侧翼通透双连无缝尖拱柱廊
		var side_arch_x: float = cx + sx * 13.8
		StageArchKit.spawn_pointed_arch(parent, 6.0, 4.6, 2.35, 1.48, 0.82, wall_mat, cap_mat, Vector3(side_arch_x, 0.0, -1.95), 0.0)
		var outer_arch_x: float = cx + sx * 21.8
		StageArchKit.spawn_pointed_arch(parent, 5.6, 4.2, 2.05, 1.48, 0.82, wall_mat, cap_mat, Vector3(outer_arch_x, 0.0, -1.95), 0.0)

		# 精雕凹槽神殿柱 + 无缝弯曲飞扶壁拱肋向云海延伸
		for fx_off: float in [9.8, 17.8, 25.8]:
			var bx: float = cx + sx * fx_off
			StageArchKit.spawn_fluted_column(parent, 0.60, 6.6, Vector3(bx, 0.0, -2.15), pillar_mat, true, 10)
			StageArchKit.spawn_bevel_box(parent, Vector3(1.48, 0.30, 1.60), Vector3(bx, 6.74, -2.15), cap_mat, false, Vector3.ZERO, 0.06)
			var rib_mesh := StageMeshBuilder.build_curved_rib(3.6, 4.2, 0.36, 0.24, sx, 8, 5, 0.15)
			StageArchKit.spawn_mesh(parent, rib_mesh, Vector3(bx, 1.8, -3.5), wall_mat, false, Vector3(0.0, -sx * 90.0, 0.0), Vector3.ONE, 6.0)

		# 北侧翼天使持剑雕像（前移靠近北拱两侧，中场北移即可清晰入画！）
		StageArchKit.spawn_hd2d_prop(parent, Vector3(cx + sx * 9.8, 0.0, -3.9), 5.6, statue_tex, wall_mat, cap_mat, Color(1.0, 0.86, 0.48), ctx, 0.32, true)
		StageArchKit.spawn_hd2d_prop(parent, Vector3(cx + sx * 17.8, 0.0, -3.9), 4.8, statue_tex, wall_mat, cap_mat, Color(1.0, 0.86, 0.48), ctx, 0.28, true)

		# 飘扬金红巨幅圣堂战旗
		for banner_x: float in [cx + sx * 6.0, cx + sx * 17.8, cx + sx * 25.8]:
			StageArchKit.spawn_wind_banner(parent, 1.55, 4.2, Vector3(banner_x, 5.4, -0.50), 0.0, banner_tex, cap_mat, banner_x * 0.35, 0.24)

	# 3. 东西两侧精雕凹槽柱廊 + 延伸露台天使圣像 + 外探悬空圣桥
	for side_dir: float in [-1.0, 1.0]:
		var ex: float = -0.82 if side_dir < 0.0 else w + 0.82
		for seg_z: float in [5.5, 30.5]:
			StageArchKit.spawn_bevel_box(parent, Vector3(0.84, 0.90, 10.6), Vector3(ex, 0.45, seg_z), wall_mat, true, Vector3.ZERO, 0.09)
			StageArchKit.spawn_bevel_box(parent, Vector3(1.04, 0.20, 10.8), Vector3(ex, 0.99, seg_z), cap_mat, false, Vector3.ZERO, 0.05)
		for pz: float in [2.5, 10.6, 13.4, 22.6, 25.4, 33.4]:
			var ph: float = 6.4 if (pz < 14.0) else (4.0 if pz < 26.0 else 2.5)
			StageArchKit.spawn_fluted_column(parent, 0.56, ph, Vector3(ex + side_dir * 0.65, 0.0, pz), pillar_mat, true, 10)
			StageArchKit.spawn_bevel_box(parent, Vector3(1.52, 0.30, 1.52), Vector3(ex + side_dir * 0.65, ph + 0.14, pz), cap_mat, false, Vector3.ZERO, 0.06)

		StageArchKit.spawn_pointed_arch(parent, 6.8, 5.0, 3.0, 1.48, 0.90, wall_mat, cap_mat, Vector3(ex + side_dir * 3.1, 0.0, cz), 90.0)
		StageArchKit.spawn_hd2d_prop(parent, Vector3(ex + side_dir * 4.2, -0.08, cz), 5.1, statue_tex, wall_mat, cap_mat, Color(1.0, 0.86, 0.48), ctx, 0.30, true)
		StageArchKit.spawn_wind_banner(parent, 1.50, 3.8, Vector3(ex + side_dir * 2.1, 5.0, cz - 3.4), 90.0 if side_dir < 0.0 else -90.0, banner_tex, cap_mat, side_dir * 3.1, 0.25)

		var bridge_x: float = ex + side_dir * 9.8
		StageArchKit.spawn_bevel_box(parent, Vector3(8.5, 0.72, 5.6), Vector3(bridge_x, -0.52, cz), cap_mat, false, Vector3.ZERO, 0.09)
		for b_dz: float in [-2.65, 2.65]:
			StageArchKit.spawn_bevel_box(parent, Vector3(8.5, 0.48, 0.38), Vector3(bridge_x, 0.08, cz + b_dz), wall_mat, false, Vector3.ZERO, 0.06)
			StageArchKit.spawn_fluted_column(parent, 0.24, 1.6, Vector3(bridge_x + side_dir * 3.8, 0.1, cz + b_dz), pillar_mat, false, 8)
			StageArchKit.spawn_cylinder(parent, 0.30, 0.30, 0.55, 6, Vector3(bridge_x + side_dir * 3.8, 1.85, cz + b_dz), glow_mat, false)

	# 4. 南侧全低矮下沉外景（零遮挡保证：y ≤ 0.34）
	for sx_s: float in [-1.0, 1.0]:
		StageArchKit.spawn_bevel_box(parent, Vector3(0.92, 0.30, 0.92), Vector3(cx + sx_s * 7.2, 0.15, d + 1.55), cap_mat, false, Vector3.ZERO, 0.06)
		StageArchKit.spawn_cylinder(parent, 0.22, 0.26, 0.18, 6, Vector3(cx + sx_s * 7.2, 0.36, d + 1.55), glow_mat, false)
		var s_isl := StageArchKit.spawn_floating_island(parent, 4.4, 8.0, Vector3(cx + sx_s * 18.0, -4.4, d + 11.5), dark_mat, cap_mat, trim_mat, ctx, 0.32, sx_s * 1.8)
		StageArchKit.spawn_fluted_column(s_isl, 0.50, 2.4, Vector3.ZERO, pillar_mat, false, 8)
		StageArchKit.spawn_cylinder(s_isl, 0.35, 0.35, 0.65, 6, Vector3(0.0, 2.7, 0.0), glow_mat, false)

	# 5. 多层流动金色立体云雾带（接入画质档位 mist_nodes）
	var cloud_col := Color(0.95, 0.84, 0.62, 0.42)
	StageArchKit.spawn_mist_ribbon(parent, 128.0, 14.0, Vector3(cx, -5.5, -13.0), Vector3(-16.0, 0.0, 0.0), mist_tex, cloud_col, 0.032, 0.58, 3.2, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 155.0, 18.0, Vector3(cx, -1.5, -36.0), Vector3(-12.0, 0.0, 0.0), mist_tex, cloud_col, -0.024, 0.52, 3.6, ctx)
	for sx_m: float in [-1.0, 1.0]:
		StageArchKit.spawn_mist_ribbon(parent, 58.0, 11.0, Vector3(cx + sx_m * 42.0, -6.5, cz), Vector3(-14.0, sx_m * -75.0, 0.0), mist_tex, cloud_col, 0.028 * sx_m, 0.48, 2.4, ctx)
	StageArchKit.spawn_mist_ribbon(parent, 96.0, 10.0, Vector3(cx, -7.8, d + 10.0), Vector3(-18.0, 0.0, 0.0), mist_tex, cloud_col, 0.022, 0.44, 2.8, ctx)

	# 6. 斜射金色体积圣光柱 (God Rays —— Boss 二阶段转为炽金日蚀强光束)
	var ray_col := Color(1.0, 0.88, 0.54, 1.0)
	var ray_p2 := Color(1.0, 0.62, 0.24, 1.0)
	for rx: float in [cx - 14.0, cx, cx + 14.0]:
		StageArchKit.spawn_god_ray(parent, 5.4, 26.0, Vector3(rx + 2.5, 11.2, -5.8), Vector3(18.0, 0.0, -22.0), ray_col, 0.34, ctx, ray_p2)

	# 7. 中远景精雕浮空圣堂群
	var island_specs := [
		Vector3(cx - 27.0, -2.5, -18.0),
		Vector3(cx + 27.0, -1.8, -19.5),
		Vector3(cx - 42.0, 1.8, -34.0),
		Vector3(cx + 42.0, 2.4, -33.0),
		Vector3(-21.0, -3.5, 10.0),
		Vector3(w + 21.0, -3.2, 12.0),
		Vector3(-19.0, -5.0, 27.0),
		Vector3(w + 19.0, -4.6, 28.0),
	]
	for idx in range(island_specs.size()):
		var ipos: Vector3 = island_specs[idx]
		var rad := 6.4 if idx < 4 else 4.8
		var isl := StageArchKit.spawn_floating_island(parent, rad, 13.0, ipos, dark_mat, cap_mat, trim_mat, ctx, 0.32, float(idx) * 1.3)
		StageArchKit.spawn_bevel_box(isl, Vector3(3.8, 7.6, 3.8), Vector3(0.0, 3.8, 0.0), wall_mat, false, Vector3.ZERO, 0.22)
		StageArchKit.spawn_bevel_box(isl, Vector3(4.3, 0.38, 4.3), Vector3(0.0, 7.78, 0.0), cap_mat, false, Vector3.ZERO, 0.09)
		StageArchKit.spawn_bevel_box(isl, Vector3(2.4, 3.2, 2.4), Vector3(0.0, 9.5, 0.0), pillar_mat, false, Vector3.ZERO, 0.14)
		StageArchKit.spawn_cylinder(isl, 0.18, 2.0, 7.4, 4, Vector3(0.0, 14.8, 0.0), roof_mat, false, Vector3(0.0, 45.0, 0.0))
		StageArchKit.spawn_cylinder(isl, 0.65, 0.65, 2.6, 8, Vector3(0.0, 9.6, 0.0), glow_mat, false)

	# 8. 正北极远景巨构：云巅擎天圣剑大圣堂 + 动态旋转金色圣光轮 + 两侧云崖远山脊
	var ridge_mesh_l := StageMeshBuilder.build_mountain_ridge(68.0, 22.0, 22.0, 11, 22)
	var ridge_mesh_r := StageMeshBuilder.build_mountain_ridge(68.0, 24.0, 22.0, 17, 22)
	StageArchKit.spawn_mesh(parent, ridge_mesh_l, Vector3(cx - 48.0, -14.0, -64.0), dark_mat, false)
	StageArchKit.spawn_mesh(parent, ridge_mesh_r, Vector3(cx + 48.0, -14.0, -64.0), dark_mat, false)

	var titan := Node3D.new()
	titan.position = Vector3(cx, -10.5, -52.0)  # 略微前移压低，让圣剑与光轮在渐进抬头视角下雄伟入画！
	parent.add_child(titan)
	StageArchKit.spawn_bevel_box(titan, Vector3(26.0, 16.0, 11.0), Vector3(0.0, 8.0, 0.0), dark_mat, false, Vector3.ZERO, 0.55)
	StageArchKit.spawn_bevel_box(titan, Vector3(15.0, 22.0, 8.5), Vector3(0.0, 14.0, 0.0), wall_mat, false, Vector3.ZERO, 0.45)
	StageArchKit.spawn_bevel_box(titan, Vector3(16.6, 0.90, 9.6), Vector3(0.0, 25.4, 0.0), cap_mat, false, Vector3.ZERO, 0.22)

	# 圣剑组件（Boss 二阶段升起 3.2m 并爆燃光核！）
	var sword_root := Node3D.new()
	sword_root.position = Vector3(0.0, 0.0, 0.0)
	titan.add_child(sword_root)
	StageArchKit.spawn_bevel_box(sword_root, Vector3(2.8, 28.0, 1.8), Vector3(0.0, 31.0, 0.0), cap_mat, false, Vector3.ZERO, 0.22)
	StageArchKit.spawn_box(sword_root, Vector3(1.15, 24.5, 2.15), Vector3(0.0, 30.2, 0.0), solar_crystal, false)
	StageArchKit.spawn_bevel_box(sword_root, Vector3(14.5, 2.1, 2.3), Vector3(0.0, 24.5, 0.0), cap_mat, false, Vector3.ZERO, 0.25)
	StageArchKit.register_phase2_riser(ctx, sword_root, Vector3(0.0, 3.2, 0.0), 0.08)

	# 巨型金色圣光轮（正面 Z 轴慢转，Boss 二阶段 3.5x 加速狂转！）
	var halo_wheel := Node3D.new()
	halo_wheel.position = Vector3(0.0, 27.5, -2.8)
	titan.add_child(halo_wheel)
	var wheel_ring := StageMeshBuilder.build_astral_ring(14.5, 0.95, 0.85, 32, 12)
	StageArchKit.spawn_mesh(halo_wheel, wheel_ring, Vector3.ZERO, glow_mat, false, Vector3(90.0, 0.0, 0.0), Vector3.ONE, 18.0)
	for k in range(12):
		var a := float(k) / 12.0 * TAU
		var rp := Vector3(cos(a) * 16.2, sin(a) * 16.2, 0.0)
		StageArchKit.spawn_box(halo_wheel, Vector3(3.0, 0.95, 0.85), rp, glow_mat, false, Vector3(0.0, 0.0, rad_to_deg(a)))
	StageArchKit.register_spinner(ctx, halo_wheel, 0.14, Vector3.FORWARD, 3.6)
	StageArchKit.register_phase2_riser(ctx, halo_wheel, Vector3(0.0, 2.6, 0.0), 0.0)

	for sx: float in [-1.0, 1.0]:
		StageArchKit.spawn_bevel_box(titan, Vector3(5.8, 30.0, 5.8), Vector3(sx * 17.5, 15.0, 2.6), wall_mat, false, Vector3.ZERO, 0.35)
		StageArchKit.spawn_cylinder(titan, 0.30, 3.4, 13.0, 4, Vector3(sx * 17.5, 36.5, 2.6), roof_mat, false, Vector3(0.0, 45.0, 0.0))

	# 9. MultiMesh 浮空圣石群
	var rng := RandomNumberGenerator.new()
	rng.seed = 1017
	var rock_xforms: Array[Transform3D] = []
	for _i in range(64):
		var ang := rng.randf_range(-PI * 0.92, -PI * 0.08)
		var dist_r := rng.randf_range(34.0, 74.0)
		var rx := cx + cos(ang) * dist_r * 1.25
		var rz := cz + sin(ang) * dist_r
		var ry := rng.randf_range(-9.5, 8.5)
		var sc := Vector3(rng.randf_range(0.8, 2.5), rng.randf_range(1.2, 4.0), rng.randf_range(0.8, 2.5))
		var b := Basis.from_euler(Vector3(rng.randf_range(-0.2, 0.2), rng.randf_range(0.0, TAU), rng.randf_range(-0.2, 0.2))).scaled(sc)
		rock_xforms.append(Transform3D(b, Vector3(rx, ry, rz)))
	var rock_mesh := StageMeshBuilder.build_faceted_crystal(0.85, 2.2, 101)
	StageArchKit.spawn_multimesh_scatter(parent, rock_mesh, wall_mat, rock_xforms, false)
