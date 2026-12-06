class_name StageMeshBuilder
extends RefCounted

## 自定义程序化 3D 精细网格构建器 (ArrayMesh)
## 彻底告别粗块方盒与六棱锥，为四大生态提供：
## - 真正四面下凹翘角的东方飞檐屋顶 (build_curved_pagoda_roof)
## - 连绵多峰锯齿远山山脊 (build_mountain_ridge)
## - 一体无缝弯曲冰川巨肋 / 哥特飞扶壁 (build_curved_rib) —— 彻底消除分段叠加闪烁
## - 锐利不对称多面体晶簇 (build_faceted_crystal)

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
			# 屋脊略长形成歇山感，坡面呈优雅下凹抛物曲线，四角外沿平滑上翘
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
			# 顺时针向外法线 (+Y 朝上)
			_push_tri(st, p00, p10, p11, Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1))
			_push_tri(st, p00, p11, p01, Vector2(u0, v0), Vector2(u1, v1), Vector2(u0, v1))

	# 下檐厚度封边，确保低仰角看向屋檐下方扎实厚重
	var rim_drop := Vector3(0.0, -0.34, 0.0)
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


## 构建连绵多峰锯齿远山山脊网格（取代生硬六棱锥山）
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

		# 迎向镜头的南侧阳面山坡（法线朝 +Z/+Y）
		_push_tri(st, r0, r1, f1, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0))
		_push_tri(st, r0, f1, f0, Vector2(u0, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0))
		# 背侧山坡
		_push_tri(st, r1, r0, b0, Vector2(u1, 0.0), Vector2(u0, 0.0), Vector2(u0, 1.0))
		_push_tri(st, r1, b0, b1, Vector2(u1, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建一体成型无缝弯曲冰川巨肋 / 弯角黑曜塔尖（单网格无叠片，彻底根除半透明排序闪烁）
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
			var pt := c + (binorm * cos(ang) + side_n * sin(ang)) * r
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

	# 封闭尖端锥顶 (CW 向外)
	var tip_ring: Array = rings[segs]
	var tip_dir := (centers[segs] - centers[segs - 1]).normalized()
	var apex := centers[segs] + tip_dir * (r_tip * 2.8 + 0.35)
	for k in range(radial_segs):
		var kn := (k + 1) % radial_segs
		_push_tri(st, tip_ring[k], apex, tip_ring[kn], Vector2(0.0, 0.0), Vector2(0.5, 1.0), Vector2(1.0, 0.0))

	var mesh := st.commit()
	_cache[key] = mesh
	return mesh


## 构建锐利不对称多面体晶柱（冰晶 / 暗影黑曜紫晶）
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
