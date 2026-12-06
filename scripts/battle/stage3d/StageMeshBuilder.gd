class_name StageMeshBuilder
extends RefCounted

## 自定义程序化 3D 精细网格构建器 (ArrayMesh v3.0)
## 彻底告别裸 BoxMesh 与圆柱拼接，为五大生态提供带倒角线脚、凹槽柱身、镂空尖拱与星盘刻度的建筑网格：
## - build_beveled_block       : 带顶底倒角线脚的精雕石块/城墙/基座
## - build_fluted_column       : 带方础/凹槽柱身/柱头的神殿精雕石柱
## - build_gothic_lancet_arch  : 一体成型零 Z-fighting 哥特尖拱外框
## - build_jagged_monolith     : 不规则切割的锯齿黑曜/冻渊悬空巨碑
## - build_astral_ring         : 带倒角与星轨刻度的同心星盘黄铜巨环（裂隙穹核核心）
## - build_curved_pagoda_roof  : 四面下凹翘角东方飞檐屋顶
## - build_mountain_ridge      : 连绵多峰锯齿远山山脊
## - build_curved_rib          : 一体无缝多面弯曲冰川巨肋 / 飞扶壁
## - build_faceted_crystal     : 锐利不对称多面体晶柱

static var _cache: Dictionary = {}


static func _push_tri(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, uv_a: Vector2, uv_b: Vector2, uv_c: Vector2) -> void:
	# Godot 3D 正面为顺时针绕向 (CW)，因此外法线方向为 (c - a) × (b - a)
	var n := (c - a).cross(b - a)
	if n.length_squared() < 0.000001:
		return
	n = n.normalized()
	st.set_normal(n)
	st.set_uv(uv_a)
	st.add_vertex(a)
	st.set_normal(n)
	st.set_uv(uv_b)
	st.add_vertex(b)
	st.set_normal(n)
	st.set_uv(uv_c)
	st.add_vertex(c)


static func _push_quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, u0: float = 0.0, v0: float = 0.0, u1: float = 1.0, v1: float = 1.0) -> void:
	_push_tri(st, a, b, c, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
	_push_tri(st, a, c, d, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))


## 构建带顶底斜倒角与立面收边的精雕石块（中心原点，完全兼容 BoxMesh 定位习惯，彻底告别锐利白模棱角）
static func build_beveled_block(sz: Vector3, bevel: float = 0.14) -> ArrayMesh:
	var b := minf(bevel, minf(sz.x, minf(sz.y, sz.z)) * 0.24)
	var key := "bevel_%.2f_%.2f_%.2f_%.2f" % [sz.x, sz.y, sz.z, b]
	if _cache.has(key):
		return _cache[key]

	var hx := sz.x * 0.5
	var hy := sz.y * 0.5
	var hz := sz.z * 0.5
	var ix := maxf(0.02, hx - b)
	var iz := maxf(0.02, hz - b)
	var iy := maxf(0.02, hy - b)

	# 4 层水平截框：底内框(-hy) -> 下外框(-iy) -> 上外框(+iy) -> 顶内框(+hy)
	var r0 := [Vector3(-ix, -hy, -iz), Vector3(ix, -hy, -iz), Vector3(ix, -hy, iz), Vector3(-ix, -hy, iz)]
	var r1 := [Vector3(-hx, -iy, -hz), Vector3(hx, -iy, -hz), Vector3(hx, -iy, hz), Vector3(-hx, -iy, hz)]
	var r2 := [Vector3(-hx, iy, -hz), Vector3(hx, iy, -hz), Vector3(hx, iy, hz), Vector3(-hx, iy, hz)]
	var r3 := [Vector3(-ix, hy, -iz), Vector3(ix, hy, -iz), Vector3(ix, hy, iz), Vector3(-ix, hy, iz)]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 顶面 (+Y) 与 底面 (-Y)
	var ux := maxf(1.0, sz.x * 0.25)
	var uz := maxf(1.0, sz.z * 0.25)
	_push_quad(st, r3[0], r3[1], r3[2], r3[3], 0.0, 0.0, ux, uz)
	_push_quad(st, r0[3], r0[2], r0[1], r0[0], 0.0, 0.0, ux, uz)

	# 侧面 3 圈（底斜倒角 / 主立面 / 顶斜倒角），按 Godot CW 向外法线绕向
	var rings := [r0, r1, r2, r3]
	var vs := [0.0, b * 0.25, (sz.y - b) * 0.25, sz.y * 0.25]
	for band in range(3):
		var lo: Array = rings[band]
		var hi: Array = rings[band + 1]
		for k in range(4):
			var kn := (k + 1) % 4
			var a: Vector3 = lo[k]
			var b_pt: Vector3 = lo[kn]
			var c_pt: Vector3 = hi[kn]
			var d_pt: Vector3 = hi[k]
			var span := a.distance_to(b_pt) * 0.25
			_push_quad(st, a, b_pt, c_pt, d_pt, 0.0, vs[band], span, vs[band + 1])

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建带底座方础、收分凹槽柱身与阶梯柱头的经典神殿精雕柱（底部在 y=0，顶在 y=height）
static func build_fluted_column(radius: float, height: float, flutes: int = 10) -> ArrayMesh:
	var key := "col_%.2f_%.2f_%d" % [radius, height, flutes]
	if _cache.has(key):
		return _cache[key]

	var segs := maxi(6, flutes)
	var y_levels := [
		0.0,
		height * 0.07,
		height * 0.12,
		height * 0.86,
		height * 0.92,
		height,
	]
	var r_levels := [
		radius * 1.28,
		radius * 1.24,
		radius * 1.00,
		radius * 0.84,
		radius * 1.18,
		radius * 1.26,
	]
	var flute_amp := [0.0, 0.0, 0.06, 0.06, 0.0, 0.0]

	var ring_pts: Array = []
	for li in range(y_levels.size()):
		var ring: Array[Vector3] = []
		var yv := float(y_levels[li])
		var rv := float(r_levels[li])
		var fa := float(flute_amp[li])
		for k in range(segs):
			var ang := float(k) / float(segs) * TAU
			var mod_r := rv * (1.0 - fa * (1.0 if k % 2 == 1 else 0.0))
			ring.append(Vector3(cos(ang) * mod_r, yv, sin(ang) * mod_r))
		ring_pts.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for li in range(y_levels.size() - 1):
		var r_lo: Array = ring_pts[li]
		var r_hi: Array = ring_pts[li + 1]
		var v0 := float(y_levels[li]) / maxf(1.0, height) * 2.0
		var v1 := float(y_levels[li + 1]) / maxf(1.0, height) * 2.0
		for k in range(segs):
			var kn := (k + 1) % segs
			var u0 := float(k) / float(segs) * 2.0
			var u1 := float(k + 1) / float(segs) * 2.0
			_push_quad(st, r_lo[k], r_lo[kn], r_hi[kn], r_hi[k], u0, v0, u1, v1)

	# 封顶盖 (+Y 向外)
	var top_c := Vector3(0.0, height, 0.0)
	var top_r: Array = ring_pts[y_levels.size() - 1]
	for k in range(segs):
		var kn := (k + 1) % segs
		_push_tri(st, top_c, top_r[kn], top_r[k], Vector2(0.5, 0.5), Vector2(0.5, 1.0), Vector2(1.0, 0.5))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建一体成型零 Z-fighting 哥特尖拱外框（无缝弯拱截面，彻底消灭分段盒体接缝闪烁）
static func build_gothic_lancet_arch(
	span_w: float,
	leg_h: float,
	peak_extra_h: float,
	depth: float,
	thickness: float,
	segs_per_side: int = 6
) -> ArrayMesh:
	var key := "garch_%.2f_%.2f_%.2f_%.2f_%.2f_%d" % [span_w, leg_h, peak_extra_h, depth, thickness, segs_per_side]
	if _cache.has(key):
		return _cache[key]

	var half_w := span_w * 0.5
	var hd := depth * 0.5
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 左右两条连续弧线路径：从地面 y=0 垂直上升到 leg_h，再光滑汇合到尖顶 (0, leg_h + peak_extra_h)
	for side: float in [-1.0, 1.0]:
		var inner_pts: Array[Vector2] = []
		var outer_pts: Array[Vector2] = []
		inner_pts.append(Vector2(side * (half_w - thickness * 0.5), 0.0))
		outer_pts.append(Vector2(side * (half_w + thickness * 0.5), 0.0))
		for i in range(segs_per_side + 1):
			var t := float(i) / float(segs_per_side)
			var cx := side * lerpf(half_w, 0.0, pow(t, 1.18))
			var cy := leg_h + peak_extra_h * sin(t * PI * 0.5)
			# 局部外法向量（始终指向拱背外侧：右侧朝 +X/+Y，左侧朝 -X/+Y）
			var tx := -side * 1.18 * pow(maxf(0.01, t), 0.18) * half_w
			var ty := peak_extra_h * (PI * 0.5) * cos(t * PI * 0.5)
			var tang := Vector2(tx, ty).normalized()
			var out_n := Vector2(side * tang.y, -side * tang.x).normalized()
			var th := thickness * lerpf(0.52, 0.44, t)
			inner_pts.append(Vector2(cx, cy) - out_n * th)
			outer_pts.append(Vector2(cx, cy) + out_n * th)

		for i in range(inner_pts.size() - 1):
			var i0 := inner_pts[i]
			var i1 := inner_pts[i + 1]
			var o0 := outer_pts[i]
			var o1 := outer_pts[i + 1]
			var v0 := float(i) * 0.5
			var v1 := float(i + 1) * 0.5
			var fi0 := Vector3(i0.x, i0.y, hd)
			var fi1 := Vector3(i1.x, i1.y, hd)
			var fo0 := Vector3(o0.x, o0.y, hd)
			var fo1 := Vector3(o1.x, o1.y, hd)
			var bi0 := Vector3(i0.x, i0.y, -hd)
			var bi1 := Vector3(i1.x, i1.y, -hd)
			var bo0 := Vector3(o0.x, o0.y, -hd)
			var bo1 := Vector3(o1.x, o1.y, -hd)

			if side > 0.0:
				# 右侧顺时针绕向：前面 (+Z)、背面 (-Z)、外缘、内缘
				_push_quad(st, fi1, fo1, fo0, fi0, 0.0, v1, 1.0, v0)
				_push_quad(st, bo1, bi1, bi0, bo0, 0.0, v1, 1.0, v0)
				_push_quad(st, fo1, bo1, bo0, fo0, 0.0, v1, 1.0, v0)
				_push_quad(st, bi1, fi1, fi0, bi0, 0.0, v1, 1.0, v0)
			else:
				# 左侧镜像保持外法线朝外
				_push_quad(st, fo1, fi1, fi0, fo0, 0.0, v1, 1.0, v0)
				_push_quad(st, bi1, bo1, bo0, bi0, 0.0, v1, 1.0, v0)
				_push_quad(st, bo1, fo1, fo0, bo0, 0.0, v1, 1.0, v0)
				_push_quad(st, fi1, bi1, bi0, fi0, 0.0, v1, 1.0, v0)

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建不规则锯齿切割的浮空黑曜/玄武巨碑（底部倒尖锥 + 不对称肩脊 + 锐利顶端，告别圆筒感）
static func build_jagged_monolith(radius: float, height: float, seed_val: int = 1) -> ArrayMesh:
	var key := "mono_%.2f_%.2f_%d" % [radius, height, seed_val]
	if _cache.has(key):
		return _cache[key]

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 4999 + 13
	var sides := 7
	var half_h := height * 0.5
	var y_bands := [-half_h * 0.48, -half_h * 0.08, half_h * 0.52, half_h * 0.84]
	var r_mults := [0.68, 1.05, 0.86, 0.44]
	var rings: Array = []
	for bi in range(y_bands.size()):
		var ring: Array[Vector3] = []
		for k in range(sides):
			var ang := float(k) / float(sides) * TAU + float(bi) * 0.14
			var jit := rng.randf_range(0.76, 1.24)
			var rr: float = radius * float(r_mults[bi]) * jit
			var yj: float = float(y_bands[bi]) + rng.randf_range(-height * 0.03, height * 0.03)
			ring.append(Vector3(cos(ang) * rr, yj, sin(ang) * rr))
		rings.append(ring)

	var bot_tip := Vector3(rng.randf_range(-0.2, 0.2) * radius, -half_h, rng.randf_range(-0.2, 0.2) * radius)
	var top_tip := Vector3(rng.randf_range(-0.2, 0.2) * radius, half_h, rng.randf_range(-0.2, 0.2) * radius)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for bi in range(rings.size() - 1):
		var lo: Array = rings[bi]
		var hi: Array = rings[bi + 1]
		for k in range(sides):
			var kn := (k + 1) % sides
			_push_quad(st, lo[k], lo[kn], hi[kn], hi[k], float(k) / sides, float(bi), float(k + 1) / sides, float(bi + 1))
	var first_r: Array = rings[0]
	var last_r: Array = rings[rings.size() - 1]
	for k in range(sides):
		var kn := (k + 1) % sides
		_push_tri(st, first_r[kn], first_r[k], bot_tip, Vector2(1, 0), Vector2(0, 0), Vector2(0.5, 1))
		_push_tri(st, last_r[k], last_r[kn], top_tip, Vector2(0, 0), Vector2(1, 0), Vector2(0.5, 1))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建带倒角棱面与外凸星轨刻度的立体星盘黄铜巨环（用于第 5 生态「裂隙穹核」）
static func build_astral_ring(
	radius: float,
	tube_w: float,
	tube_h: float,
	segs: int = 36,
	notches: int = 12
) -> ArrayMesh:
	var key := "aring_%.2f_%.2f_%.2f_%d_%d" % [radius, tube_w, tube_h, segs, notches]
	if _cache.has(key):
		return _cache[key]

	var hw := tube_w * 0.5
	var hh := tube_h * 0.5
	# 六角菱形倒角截面（在径向 R 与 轴向 Y 平面）
	var prof: Array[Vector2] = [
		Vector2(-hw, 0.0),
		Vector2(-hw * 0.55, hh),
		Vector2(hw * 0.55, hh),
		Vector2(hw, 0.0),
		Vector2(hw * 0.55, -hh),
		Vector2(-hw * 0.55, -hh),
	]
	var pcnt := prof.size()
	var rings: Array = []
	for i in range(segs):
		var ang := float(i) / float(segs) * TAU
		var ca := cos(ang)
		var sa := sin(ang)
		var is_notch := (notches > 0) and (i % maxi(1, segs / notches) == 0)
		var notch_sc := 1.42 if is_notch else 1.0
		var ring: Array[Vector3] = []
		for p in prof:
			var r_cur := radius + p.x * notch_sc
			ring.append(Vector3(ca * r_cur, p.y * notch_sc, sa * r_cur))
		rings.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var inx := (i + 1) % segs
		var r0: Array = rings[i]
		var r1: Array = rings[inx]
		var u0 := float(i) / float(segs) * 6.0
		var u1 := float(i + 1) / float(segs) * 6.0
		for k in range(pcnt):
			var kn := (k + 1) % pcnt
			var v0 := float(k) / float(pcnt)
			var v1 := float(k + 1) / float(pcnt)
			_push_quad(st, r0[k], r0[kn], r1[kn], r1[k], u0, v0, u1, v1)

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建四面弧形下凹、四角反翘的东方歇山飞檐屋顶（含底部厚檐防止仰视露空）
static func build_curved_pagoda_roof(
	width_x: float,
	depth_z: float,
	height_y: float,
	eave_lift: float = 0.65,
	segs: int = 8
) -> ArrayMesh:
	var key := "pagoda_%.2f_%.2f_%.2f_%.2f_%d" % [width_x, depth_z, height_y, eave_lift, segs]
	if _cache.has(key):
		return _cache[key]

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	var grid: Array = []
	var half_x := width_x * 0.5
	var half_z := depth_z * 0.5
	for iz in range(segs + 1):
		var row: Array[Vector3] = []
		var v := (float(iz) / float(segs)) * 2.0 - 1.0
		for ix in range(segs + 1):
			var u := (float(ix) / float(segs)) * 2.0 - 1.0
			var t := maxf(absf(u), absf(v))
			var ridge_t := maxf(absf(v), maxf(0.0, absf(u) - 0.16) / 0.84)
			var y_slope := height_y * pow(clampf(1.0 - ridge_t, 0.0, 1.0), 1.42)
			var corner_k := pow(absf(u * v), 1.55) * smoothstep(0.35, 1.0, t)
			var y := y_slope + eave_lift * corner_k
			row.append(Vector3(u * half_x, y, v * half_z))
		grid.append(row)

	for iz in range(segs):
		for ix in range(segs):
			var p00: Vector3 = grid[iz][ix]
			var p10: Vector3 = grid[iz][ix + 1]
			var p01: Vector3 = grid[iz + 1][ix]
			var p11: Vector3 = grid[iz + 1][ix + 1]
			var u0 := float(ix) / float(segs) * 2.5
			var u1 := float(ix + 1) / float(segs) * 2.5
			var v0 := float(iz) / float(segs) * 2.5
			var v1 := float(iz + 1) / float(segs) * 2.5
			_push_tri(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
			_push_tri(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))

	var rim_drop := Vector3(0.0, -0.36, 0.0)
	for ix in range(segs):
		var a0: Vector3 = grid[0][ix]
		var a1: Vector3 = grid[0][ix + 1]
		_push_tri(st, a0, a0 + rim_drop, a1 + rim_drop, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1))
		_push_tri(st, a0, a1 + rim_drop, a1, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0))
		var b0: Vector3 = grid[segs][ix]
		var b1: Vector3 = grid[segs][ix + 1]
		_push_tri(st, b1, b1 + rim_drop, b0 + rim_drop, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1))
		_push_tri(st, b1, b0 + rim_drop, b0, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0))
	for iz in range(segs):
		var l0: Vector3 = grid[iz][0]
		var l1: Vector3 = grid[iz + 1][0]
		_push_tri(st, l1, l1 + rim_drop, l0 + rim_drop, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1))
		_push_tri(st, l1, l0 + rim_drop, l0, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0))
		var r0: Vector3 = grid[iz][segs]
		var r1: Vector3 = grid[iz + 1][segs]
		_push_tri(st, r0, r0 + rim_drop, r1 + rim_drop, Vector2(0, 0), Vector2(0, 1), Vector2(1, 1))
		_push_tri(st, r0, r1 + rim_drop, r1, Vector2(0, 0), Vector2(1, 1), Vector2(1, 0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建连绵多峰锯齿远山山脊网格
static func build_mountain_ridge(
	width_x: float,
	max_height: float,
	depth_z: float,
	peak_seed: int = 1,
	segs: int = 24
) -> ArrayMesh:
	var key := "ridge_%.1f_%.1f_%.1f_%d_%d" % [width_x, max_height, depth_z, peak_seed, segs]
	if _cache.has(key):
		return _cache[key]

	var rng := RandomNumberGenerator.new()
	rng.seed = peak_seed * 7919 + 37

	var ridge_pts: Array[Vector3] = []
	var front_pts: Array[Vector3] = []
	var back_pts: Array[Vector3] = []
	var half_w := width_x * 0.5
	var half_d := depth_z * 0.5

	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var x := lerpf(-half_w, half_w, t)
		var env := pow(sin(t * PI), 0.72)
		var wave := (
			0.56
			+ 0.28 * sin(t * TAU * 2.2 + float(peak_seed) * 1.1)
			+ 0.18 * cos(t * TAU * 4.7 - float(peak_seed) * 0.7)
			+ rng.randf_range(-0.10, 0.14)
		)
		var h := maxf(0.0, max_height * env * clampf(wave, 0.18, 1.12))
		var z_off := sin(t * TAU * 1.6 + float(peak_seed)) * (depth_z * 0.18)
		ridge_pts.append(Vector3(x, h, z_off))
		front_pts.append(Vector3(x, 0.0, z_off + half_d * (0.75 + 0.35 * env)))
		back_pts.append(Vector3(x, 0.0, z_off - half_d * (0.75 + 0.35 * env)))

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var r0 := ridge_pts[i]
		var r1 := ridge_pts[i + 1]
		var f0 := front_pts[i]
		var f1 := front_pts[i + 1]
		var b0 := back_pts[i]
		var b1 := back_pts[i + 1]
		var u0 := float(i) / float(segs) * 4.0
		var u1 := float(i + 1) / float(segs) * 4.0

		_push_tri(st, r0, r1, f1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0))
		_push_tri(st, r0, f1, f0, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
		_push_tri(st, r1, r0, b0, Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u0, 1.0))
		_push_tri(st, r1, b0, b1, Vector2(u1, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建一体成型无缝弯曲冰川巨肋 / 哥特飞扶壁（锐利菱切截面增强晶面光影层次）
static func build_curved_rib(
	span_half: float,
	height: float,
	r_base: float,
	r_tip: float,
	side: float,
	segs: int = 12,
	radial_segs: int = 6,
	inward_gap: float = 0.12
) -> ArrayMesh:
	var key := "rib_%.2f_%.2f_%.2f_%.2f_%.1f_%d_%d_%.2f" % [span_half, height, r_base, r_tip, side, segs, radial_segs, inward_gap]
	if _cache.has(key):
		return _cache[key]

	var centers: Array[Vector3] = []
	var radii: Array[float] = []
	for i in range(segs + 1):
		var t := float(i) / float(segs)
		var cx := side * lerpf(span_half, span_half * inward_gap, pow(t, 1.42))
		var cy := height * sin(t * PI * 0.49)
		var cz := sin(t * PI) * 0.35
		centers.append(Vector3(cx, cy, cz))
		radii.append(lerpf(r_base, r_tip, pow(t, 0.85)))

	var rings: Array = []
	for i in range(segs + 1):
		var c := centers[i]
		var prev_c := centers[maxi(0, i - 1)]
		var next_c := centers[mini(segs, i + 1)]
		var tangent := (next_c - prev_c).normalized()
		var side_n := Vector3(0.0, 0.0, 1.0)
		var binorm := tangent.cross(side_n).normalized()
		side_n = binorm.cross(tangent).normalized()

		var r := radii[i]
		var ring: Array[Vector3] = []
		for k in range(radial_segs):
			var ang := float(k) / float(radial_segs) * TAU
			# 略微压扁并强调切面脊棱，避免冰肋看起来像塑料圆管
			var ridge_sc := 1.18 if (k % 2 == 0) else 0.84
			var pt := c + (binorm * cos(ang) * 1.15 + side_n * sin(ang) * 0.86) * (r * ridge_sc)
			ring.append(pt)
		rings.append(ring)

	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in range(segs):
		var r0: Array = rings[i]
		var r1: Array = rings[i + 1]
		var v0 := float(i) / float(segs) * 3.0
		var v1 := float(i + 1) / float(segs) * 3.0
		for k in range(radial_segs):
			var kn := (k + 1) % radial_segs
			var a: Vector3 = r0[k]
			var b: Vector3 = r0[kn]
			var c_pt: Vector3 = r1[kn]
			var d_pt: Vector3 = r1[k]
			var u0 := float(k) / float(radial_segs)
			var u1 := float(k + 1) / float(radial_segs)
			_push_tri(st, a, d_pt, c_pt, Vector2(u0, v0), Vector2(u0, v1), Vector2(u1, v1))
			_push_tri(st, a, c_pt, b, Vector2(u0, v0), Vector2(u1, v1), Vector2(u1, v0))

	var tip_ring: Array = rings[segs]
	var tip_dir := (centers[segs] - centers[segs - 1]).normalized()
	var apex := centers[segs] + tip_dir * (r_tip * 2.8 + 0.42)
	for k in range(radial_segs):
		var kn := (k + 1) % radial_segs
		_push_tri(st, tip_ring[k], apex, tip_ring[kn], Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector2(1.0, 0.0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建锐利不对称多面体晶柱（冰晶 / 暗影黑曜紫晶 / 时空棱晶）
static func build_faceted_crystal(radius: float, height: float, seed_val: int = 1) -> ArrayMesh:
	var key := "crys_%.2f_%.2f_%d" % [radius, height, seed_val]
	if _cache.has(key):
		return _cache[key]

	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 3571 + 19
	var sides := 6
	var base_ring: Array[Vector3] = []
	var shoulder_ring: Array[Vector3] = []
	for k in range(sides):
		var ang := float(k) / float(sides) * TAU
		var r_jit := radius * rng.randf_range(0.78, 1.18)
		var sh_h := height * rng.randf_range(0.64, 0.78)
		base_ring.append(Vector3(cos(ang) * r_jit * 0.95, 0.0, sin(ang) * r_jit * 0.95))
		shoulder_ring.append(Vector3(cos(ang) * r_jit * 0.72, sh_h, sin(ang) * r_jit * 0.72))

	var apex := Vector3(rng.randf_range(-radius * 0.25, radius * 0.25), height, rng.randf_range(-radius * 0.25, radius * 0.25))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in range(sides):
		var kn := (k + 1) % sides
		_push_tri(st, base_ring[k], base_ring[kn], shoulder_ring[kn], Vector2(0, 0), Vector2(1, 0), Vector2(1, 0.7))
		_push_tri(st, base_ring[k], shoulder_ring[kn], shoulder_ring[k], Vector2(0, 0), Vector2(1, 0.7), Vector2(0, 0.7))
		_push_tri(st, shoulder_ring[k], shoulder_ring[kn], apex, Vector2(0, 0.7), Vector2(1, 0.7), Vector2(0.5, 1.0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh
