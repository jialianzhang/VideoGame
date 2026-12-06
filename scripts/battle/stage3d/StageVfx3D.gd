class_name StageVfx3D
extends Node3D

## 双缓冲 3D PixelFX 华丽特效总控与 MythicDirector 演出导演系统
## 架构：
## - 真·双缓冲渲染（Color 基础像素色层 + 独立 Light 加法辉光层，零 ALPHA_SCISSOR 硬切，直连 HDR Bloom）
## - 三类空间姿态自动分发（billboard 精确锚点立牌 / directional 360° 交叉双面飞行面 / ground 反压扁贴地投影）
## - 全对象池化（96 槽双通 PixelFX 池 + 弹道/黑洞/环刃动画池 + 像素方块 GPUParticles3D + 动态点光源池）
## - 5★ 神话大招与 Boss 击杀的瞬态冲击帧（Impact Frame）+ 屏幕热浪震波 + 黑洞引力透镜

const VFX_COLOR_SHADER_PATH := "res://assets/shaders/vfx_pixelfx_color_3d.gdshader"
const VFX_LIGHT_SHADER_PATH := "res://assets/shaders/vfx_pixelfx_light_3d.gdshader"

const PX_PER_METER_VFX := 56.0
const MAX_FX_SLOTS := 96
const MAX_BURST_EMITTERS := 18
const MAX_FLASH_LIGHTS := 12
const MAX_PROJ_LIGHTS := 10
const MYTHIC_DIRECTOR_CD := 4.2
const IMPACT_FRAME_CD := 4.5
const IMPACT_FRAME_DUR := 0.095

signal mythic_camera_punch_requested(fov_delta: float)

var _fx_root: Node3D
var _projs_root: Node3D
var _beams_root: Node3D
var _orbitals_root: Node3D
var _black_holes_root: Node3D
var _particles_root: Node3D
var _lights_root: Node3D

var _unit_centered_quad: QuadMesh
var _unit_sphere_mesh: SphereMesh
var _pixel_spark_tex: ImageTexture

var _weather_particles: GPUParticles3D
var _burst_pool: Array[GPUParticles3D] = []
var _burst_cursor: int = 0
var _flash_lights: Array[Dictionary] = []
var _proj_lights: Array[OmniLight3D] = []

var _fx_pool: Array[Dictionary] = []
var _active_fx_indices: Array[int] = []
var _proj_views: Dictionary = {}
var _black_hole_views: Dictionary = {}
var _orbital_views: Array[Dictionary] = []
var _active_line_beams: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []

var _mythic_director_cd: float = 0.0
var _mythic_dim_timer: float = 0.0
var _mythic_dim_max: float = 0.42
var _mythic_focus_pos2d: Vector2 = Vector2.ZERO
var _mythic_tint: Color = Color(0.05, 0.04, 0.10, 1.0)

var _impact_frame_cd: float = 0.0
var _impact_frame_timer: float = 0.0
var _impact_focus_pos2d: Vector2 = Vector2.ZERO
var _impact_accent: Color = Color(1.0, 0.90, 0.45, 1.0)
var _time: float = 0.0


## 公共静态工厂：创建双缓冲 PixelFX 3D 材质对（Color 主材质 + next_pass Light 加法辉光材质）
## 供 StageVfx3D、StageEntityBridge（传送门/地砖/状态/灵珠）及 StageBiome3D（火盆）共享复用
static func create_dual_material_pair(render_prio: int = 8) -> Dictionary:
	var cmat := ShaderMaterial.new()
	cmat.shader = SpriteLoader.get_shader(VFX_COLOR_SHADER_PATH)
	cmat.render_priority = render_prio

	var lmat := ShaderMaterial.new()
	lmat.shader = SpriteLoader.get_shader(VFX_LIGHT_SHADER_PATH)
	lmat.render_priority = render_prio + 1
	cmat.next_pass = lmat

	return {"color_mat": cmat, "light_mat": lmat}


## 将 pack 贴图、网格尺寸与双缓冲色调参数绑定至材质对
static func bind_pack_to_dual_materials(
	color_mat: ShaderMaterial,
	light_mat: ShaderMaterial,
	pack: Dictionary,
	tint: Color,
	opacity_mult: float,
	flip_h: bool = false,
	glow_mult: float = 1.0
) -> void:
	var cols := maxi(1, int(pack.get("cols", 1)))
	var rows := maxi(1, int(pack.get("rows", 1)))
	var uv_sc := Vector2(1.0 / float(cols), 1.0 / float(rows))
	var color_sheet: Texture2D = pack.get("color_sheet", null)
	var light_sheet: Texture2D = pack.get("light_sheet", null)
	var has_light := bool(pack.get("has_light", false)) and light_sheet != null
	var is_pfx := bool(pack.get("is_pixelfx", false))

	var max_c := maxf(0.01, maxf(tint.r, maxf(tint.g, tint.b)))
	var norm_tint := Color(tint.r / max_c, tint.g / max_c, tint.b / max_c, clampf(tint.a, 0.0, 1.0))
	var hdr_gain := clampf(max_c, 0.85, 1.65)
	var eff_op := clampf(opacity_mult * tint.a, 0.0, 1.0)

	# PixelFX 保留原生多层次配色（暗芯/灰烟/冷暖对比），仅施加柔和阵营色调倾向
	var base_mod := Color.WHITE.lerp(norm_tint, 0.28 if is_pfx else 0.90)
	base_mod.a = 1.0
	color_mat.set_shader_parameter("sprite_tex", color_sheet)
	color_mat.set_shader_parameter("uv_scale", uv_sc)
	color_mat.set_shader_parameter("uv_offset", Vector2.ZERO)
	color_mat.set_shader_parameter("flip_h", flip_h)
	color_mat.set_shader_parameter("modulate_color", base_mod)
	color_mat.set_shader_parameter("opacity", eff_op)
	color_mat.set_shader_parameter("color_boost", 1.08 if is_pfx else 1.25)

	if has_light:
		if color_mat.next_pass != light_mat:
			color_mat.next_pass = light_mat
		var glow_mod := Color.WHITE.lerp(norm_tint, 0.36)
		glow_mod.a = 1.0
		var base_glow := float(pack.get("glow_boost", 1.95))
		light_mat.set_shader_parameter("light_tex", light_sheet)
		light_mat.set_shader_parameter("uv_scale", uv_sc)
		light_mat.set_shader_parameter("uv_offset", Vector2.ZERO)
		light_mat.set_shader_parameter("flip_h", flip_h)
		light_mat.set_shader_parameter("glow_tint", glow_mod)
		light_mat.set_shader_parameter("glow_energy", clampf(base_glow * hdr_gain * glow_mult, 0.6, 4.4))
		light_mat.set_shader_parameter("halo_lift", 1.04)
		light_mat.set_shader_parameter("opacity", eff_op)
	else:
		color_mat.next_pass = null


## 按帧索引更新双缓冲材质 UV 偏移（零 AtlasTexture 分配）
static func set_dual_frame_index(
	color_mat: ShaderMaterial,
	light_mat: ShaderMaterial,
	pack: Dictionary,
	frame_idx: int
) -> void:
	var cols := maxi(1, int(pack.get("cols", 1)))
	var rows := maxi(1, int(pack.get("rows", 1)))
	var cnt := maxi(1, int(pack.get("count", 1)))
	var idx := clampi(frame_idx, 0, cnt - 1)
	var uv_off := Vector2(float(idx % cols) / float(cols), float(idx / cols) / float(rows))
	color_mat.set_shader_parameter("uv_offset", uv_off)
	if color_mat.next_pass == light_mat:
		light_mat.set_shader_parameter("uv_offset", uv_off)


func _ready() -> void:
	_fx_root = Node3D.new()
	add_child(_fx_root)
	_projs_root = Node3D.new()
	add_child(_projs_root)
	_beams_root = Node3D.new()
	add_child(_beams_root)
	_orbitals_root = Node3D.new()
	add_child(_orbitals_root)
	_black_holes_root = Node3D.new()
	add_child(_black_holes_root)
	_particles_root = Node3D.new()
	add_child(_particles_root)
	_lights_root = Node3D.new()
	add_child(_lights_root)

	_unit_centered_quad = QuadMesh.new()
	_unit_centered_quad.size = Vector2(1.0, 1.0)

	_unit_sphere_mesh = SphereMesh.new()
	_unit_sphere_mesh.radius = 1.0
	_unit_sphere_mesh.height = 2.0
	_unit_sphere_mesh.radial_segments = 12
	_unit_sphere_mesh.rings = 6

	_pixel_spark_tex = _build_pixel_square_texture()
	_init_fx_pool()
	_init_weather_particles()
	_init_burst_pool()
	_init_light_pools()


func clear_transient() -> void:
	for slot in _fx_pool:
		slot["active"] = false
		(slot["holder"] as Node3D).visible = false
	_active_fx_indices.clear()

	for item in _active_line_beams:
		var n: Node = item.get("node", null)
		if is_instance_valid(n):
			n.queue_free()
	_active_line_beams.clear()

	for ob in _orbital_views:
		(ob["holder"] as Node3D).visible = false

	for k in _proj_views.keys():
		var pn: Node = _proj_views[k].get("node", null)
		if is_instance_valid(pn):
			pn.queue_free()
	_proj_views.clear()

	for k in _black_hole_views.keys():
		var bn: Node = _black_hole_views[k].get("holder", null)
		if is_instance_valid(bn):
			bn.queue_free()
	_black_hole_views.clear()

	for lt in _proj_lights:
		lt.visible = false
	for fl in _flash_lights:
		(fl["light"] as OmniLight3D).visible = false
		fl["life"] = 0.0

	_shockwaves.clear()
	_mythic_dim_timer = 0.0
	_mythic_director_cd = 0.0
	_impact_frame_timer = 0.0
	_impact_frame_cd = 0.0


func apply_biome_weather(def: BiomeDef) -> void:
	if _weather_particles == null:
		return
	var pm := _weather_particles.process_material as ParticleProcessMaterial
	if pm == null:
		return
	var col := def.mote_color
	col.a = clampf(col.a * 1.25, 0.38, 0.92)
	pm.color = col
	_weather_particles.speed_scale = 1.0
	match def.mote_kind:
		"snow":
			pm.gravity = Vector3(-1.4, -2.2, 0.8)
			pm.scale_min = 0.055
			pm.scale_max = 0.115
		"petal":
			pm.gravity = Vector3(1.6, -1.5, 0.9)
			pm.scale_min = 0.065
			pm.scale_max = 0.125
		"wisp":
			pm.gravity = Vector3(0.0, 1.35, -0.3)
			pm.scale_min = 0.05
			pm.scale_max = 0.105
		"astral":
			pm.gravity = Vector3(0.45, 1.65, -0.45)
			pm.scale_min = 0.055
			pm.scale_max = 0.125
		_:
			pm.gravity = Vector3(0.2, 0.95, 0.0)
			pm.scale_min = 0.045
			pm.scale_max = 0.095


func apply_graphics_quality(tier: int) -> void:
	if _weather_particles == null:
		return
	_weather_particles.amount_ratio = 1.0 if tier >= 2 else (0.72 if tier == 1 else 0.42)


func set_weather_overdrive(speed_mult: float) -> void:
	if _weather_particles == null:
		return
	_weather_particles.speed_scale = clampf(speed_mult, 0.5, 2.8)


func tick_weather_only(focus_pos_2d: Vector2) -> void:
	if _weather_particles != null:
		_weather_particles.position = StageCoords.to_3d(focus_pos_2d, 5.5)


# ================= 施法与高阶节拍演出入口 =================

## 常规施法时仅补充物理感动态点光与少量像素火星，彻底告别素面圆柱/圆盘/低模圆锥抢风头
func on_spell_cast(spell: Dictionary, tier: Dictionary, origin: Vector2, target_pos: Vector2) -> void:
	var faction := str(spell.get("faction", "lyonar"))
	var pattern := str(spell.get("pattern", "target_aoe"))
	var tier_num := int(tier.get("tier", 1))
	var awakened := tier_num >= 4
	var mythic := tier_num >= 5
	var fcol := DataDB.get_faction_color(faction)
	var dir := (target_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT

	var focus := target_pos if (pattern == "target_aoe" or pattern == "ground_zone") else (origin + dir * 56.0 if pattern == "melee_arc" else origin)
	_spawn_flash_light(focus, fcol.lerp(Color.WHITE, 0.25), 2.8 if mythic else (1.9 if awakened else 1.25), 8.2 if mythic else 6.0, 0.30 if mythic else 0.20)

	# 4★ 觉醒即时震波，5★ 神话震波/冲击帧交由精准延迟落点 trigger_mythic_beat 对拍释放
	if awakened and not mythic:
		_spawn_shockwave(focus, 0.22, 0.018, 0.32)

	var spark_amt := 0.95 if mythic else (0.65 if awakened else 0.38)
	_emit_gpu_burst(focus, fcol.lerp(Color.WHITE, 0.38), 1.35 if mythic else (1.05 if awakened else 0.80), spark_amt)


## 5★ 神话落点爆发瞬间或 Boss 击杀瞬间调用：同步点燃强动态光、热浪冲击波、聚光暗场与像素冲击帧
func trigger_mythic_beat(pos_2d: Vector2, faction: String, with_impact_frame: bool = true) -> void:
	var fcol := DataDB.get_faction_color(faction)
	_spawn_flash_light(pos_2d, fcol.lerp(Color.WHITE, 0.35), 4.2, 12.5, 0.52)
	_spawn_shockwave(pos_2d, 0.36, 0.032, 0.46)
	_emit_gpu_burst(pos_2d, fcol.lerp(Color.WHITE, 0.45), 1.55, 1.0)
	var dim_tint := Color(fcol.r * 0.14, fcol.g * 0.11, fcol.b * 0.16, 1.0)
	_trigger_mythic_spotlight(pos_2d, dim_tint)
	if with_impact_frame:
		trigger_impact_frame(pos_2d, fcol.lerp(Color.WHITE, 0.45), false)


func trigger_impact_frame(pos_2d: Vector2, accent_col: Color, force: bool = false) -> void:
	if not force and _impact_frame_cd > 0.0:
		return
	if GameState.settings.vfx_opacity < 0.35:
		return
	_impact_frame_cd = IMPACT_FRAME_CD
	_impact_frame_timer = IMPACT_FRAME_DUR
	_impact_focus_pos2d = pos_2d
	_impact_accent = accent_col


## 核心双缓冲 PixelFX 3D 播映器（全池化、零新节点分配、三类空间姿态自动适配）
func spawn_fx_3d(
	fx_id: String,
	pos: Vector2,
	scale_val: float,
	rotation_val: float,
	tint: Color,
	is_micro: bool = false
) -> void:
	var pack := SpriteLoader.get_fx_pack(fx_id)
	if pack.is_empty():
		return

	var slot_idx := _acquire_fx_slot(is_micro)
	if slot_idx < 0:
		return

	var slot := _fx_pool[slot_idx]
	var count := maxi(1, int(pack.get("count", 1)))
	var fps := maxf(8.0, float(pack.get("fps", 22.0)))
	var dur := float(count) / fps
	var cell_sz: Vector2 = pack["cell_size"]
	var pivot_uv: Vector2 = pack.get("pivot_uv", Vector2(0.5, 0.5))
	var mode: String = str(pack.get("mode", "billboard"))
	var resolved_id: String = str(pack.get("id", fx_id))
	var pack_sc: float = float(pack.get("scale_mult", 1.0))

	var is_epic := resolved_id.begins_with("pfx_mythic_") or resolved_id.begins_with("pfx_boss_")
	var max_h := 9.2 if is_epic else (2.45 if is_micro else 5.4)
	var min_h := 0.42 if is_micro else 0.60
	var h_m := clampf((cell_sz.y * scale_val * pack_sc) / PX_PER_METER_VFX, min_h, max_h)
	var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))

	var holder: Node3D = slot["holder"]
	var quad_a: MeshInstance3D = slot["quad_a"]
	var quad_b: MeshInstance3D = slot["quad_b"]
	var color_mat: ShaderMaterial = slot["color_mat"]
	var light_mat: ShaderMaterial = slot["light_mat"]

	var prio := 2 if mode == "ground" else (14 if (is_micro or resolved_id == "pfx_crit_hit") else 8)
	color_mat.render_priority = prio
	light_mat.render_priority = prio + 1

	var vfx_op := GameState.settings.vfx_opacity
	var flip_h := false
	var pu := pivot_uv.x
	var pv := pivot_uv.y
	var glow_boost_mult := 1.22 if is_epic else (1.05 if not is_micro else 0.92)

	match mode:
		"ground":
			var y_off := 0.045 + float(slot_idx % 6) * 0.004
			holder.position = StageCoords.to_3d(pos, y_off)
			holder.rotation = Vector3(0.0, rotation_val * 0.15 if absf(rotation_val) > 0.01 else 0.0, 0.0)
			# 抵消 31.5° 俯视角造成的二次压扁，还原 pixelfx 饱满圆形地面透视（必须使用 scaled_local 缩放局部列轴）
			var d_z := maxf(h_m, w_m * 0.88)
			var g_basis := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
			quad_a.transform = Transform3D(
				g_basis.scaled_local(Vector3(w_m, d_z, 1.0)),
				Vector3((0.5 - pu) * w_m, 0.0, (0.5 - pv) * d_z)
			)
			quad_b.visible = false

		"directional":
			var dir_2d := Vector2.RIGHT.rotated(rotation_val)
			var yaw := atan2(dir_2d.x, dir_2d.y)
			var is_symmetric := absf(pv - 0.5) < 0.24
			var y_base := 0.72 if is_symmetric else (0.08 if pv >= 0.76 else 0.52)
			holder.position = StageCoords.to_3d(pos, y_base)
			holder.rotation = Vector3(0.0, yaw, 0.0)

			var v_basis := Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0))
			if not is_symmetric:
				# 地面/斜劈方向技微倾 22° 面向镜头，确保纯南北释放依然清晰立体
				var tilt_sign := 1.0 if dir_2d.x >= 0.0 else -1.0
				v_basis = Basis(Vector3.FORWARD, tilt_sign * 0.36) * v_basis
			var v_y_shift := (pv - 0.5) * h_m
			if not is_symmetric:
				var min_vy := y_base + v_y_shift - 0.5 * h_m
				if min_vy < 0.05:
					v_y_shift += (0.05 - min_vy)
			quad_a.transform = Transform3D(
				v_basis.scaled_local(Vector3(w_m, h_m, 1.0)),
				Vector3(0.0, v_y_shift, (0.5 - pu) * w_m)
			)

			if is_symmetric:
				quad_b.visible = true
				var h_basis := Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0))
				quad_b.transform = Transform3D(
					h_basis.scaled_local(Vector3(w_m, h_m, 1.0)),
					Vector3((0.5 - pv) * h_m, 0.0, (0.5 - pu) * w_m)
				)
			else:
				quad_b.visible = false

		_:
			# 精确像素锚点 HD-2D 立牌：防地面 y=0 硬切补偿，完整保留冲击圆环/火球底缘
			flip_h = absf(rotation_val) > 0.01 and cos(rotation_val) < -0.15
			var y_anchor := 0.08 if pv >= 0.72 else 0.68
			var y_shift := (pv - 0.5) * h_m
			var bottom_y := y_anchor + (y_shift - 0.5 * h_m) * 0.945
			if bottom_y < 0.05:
				y_anchor += (0.05 - bottom_y)
			holder.position = StageCoords.to_3d(pos, y_anchor)
			holder.rotation = Vector3(StageCoords.BILLBOARD_TILT_RAD, 0.0, 0.0)
			var eff_pu := (1.0 - pu) if flip_h else pu
			quad_a.transform = Transform3D(
				Basis.IDENTITY.scaled_local(Vector3(w_m, h_m, 1.0)),
				Vector3((0.5 - eff_pu) * w_m, y_shift, 0.0)
			)
			quad_b.visible = false

	bind_pack_to_dual_materials(color_mat, light_mat, pack, tint, vfx_op, flip_h, glow_boost_mult)
	set_dual_frame_index(color_mat, light_mat, pack, 0)
	holder.visible = true

	slot["active"] = true
	slot["is_micro"] = is_micro
	slot["pack"] = pack
	slot["fps"] = fps
	slot["count"] = count
	slot["last_frame"] = 0
	slot["elapsed"] = 0.0
	slot["dur"] = dur
	_active_fx_indices.append(slot_idx)

	if not is_micro and (is_epic or scale_val >= 1.15):
		_spawn_flash_light(pos, tint, clampf(scale_val * (1.8 if is_epic else 1.15), 1.4, 3.8), 9.5 if is_epic else 6.8, minf(0.42, dur))
	if resolved_id == "pfx_dash_burst":
		_spawn_shockwave(pos, 0.15, 0.013, 0.22)
	elif resolved_id == "pfx_boss_death":
		trigger_mythic_beat(pos, "songhai", true)


func spawn_sparks_3d(pos: Vector2, color: Color, count: int, _speed: float) -> void:
	var scale_f := clampf(float(count) / 8.0, 0.45, 1.35)
	var amt_ratio := clampf(float(count) / 14.0, 0.24, 1.0)
	_emit_gpu_burst(pos, color, scale_f, amt_ratio)


## 3D 双缓冲 PixelFX 水平射线 / 影雷弧链（自动区分极光炮 pfx_aurora_beam 与影雷 pfx_chain_lightning）
func spawn_beam_3d(
	from_pos: Vector2,
	to_pos: Vector2,
	width_px: float,
	color: Color,
	dur: float,
	fx_id: String = ""
) -> void:
	var chosen_id := fx_id
	if chosen_id.is_empty():
		chosen_id = "pfx_chain_lightning" if color.r > color.b else "pfx_aurora_beam"
	var pack := SpriteLoader.get_fx_pack(chosen_id)
	if pack.is_empty():
		return

	var p_from := StageCoords.to_3d(from_pos, 0.76)
	var p_to := StageCoords.to_3d(to_pos, 0.76)
	var diff := p_to - p_from
	var dist := maxf(0.45, diff.length())
	var thickness := clampf(StageCoords.len_3d(width_px) * 1.45, 0.85, 2.8)
	var yaw := atan2(diff.x, diff.z)

	var holder := Node3D.new()
	holder.position = (p_from + p_to) * 0.5
	holder.rotation = Vector3(0.0, yaw, 0.0)
	_beams_root.add_child(holder)

	var mats := create_dual_material_pair(9)
	var cmat: ShaderMaterial = mats["color_mat"]
	var lmat: ShaderMaterial = mats["light_mat"]
	bind_pack_to_dual_materials(cmat, lmat, pack, color, GameState.settings.vfx_opacity, false, 1.25)
	set_dual_frame_index(cmat, lmat, pack, 0)

	# 交叉双面射线：俯视与侧视均呈现饱满像素电弧/极光（scaled_local 精确沿 +Z 拉伸全长）
	var qa := MeshInstance3D.new()
	qa.mesh = _unit_centered_quad
	qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	qa.material_override = cmat
	qa.transform = Transform3D(
		Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0)).scaled_local(Vector3(dist, thickness, 1.0)),
		Vector3.ZERO
	)
	holder.add_child(qa)

	var qb := MeshInstance3D.new()
	qb.mesh = _unit_centered_quad
	qb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	qb.material_override = cmat
	qb.transform = Transform3D(
		Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)).scaled_local(Vector3(dist, thickness, 1.0)),
		Vector3.ZERO
	)
	holder.add_child(qb)

	_active_line_beams.append({
		"node": holder,
		"qa": qa,
		"qb": qb,
		"color_mat": cmat,
		"light_mat": lmat,
		"pack": pack,
		"base_len": dist,
		"base_thick": thickness,
		"elapsed": 0.0,
		"dur": maxf(0.16, dur),
	})
	_spawn_flash_light(from_pos.lerp(to_pos, 0.5), color, 2.1, 7.2, minf(0.26, dur))


# ================= 帧推进与实体特效同步 =================

func tick(delta: float, player_pos_2d: Vector2, projectiles: Array, black_holes: Array, orbit_rings: Array = []) -> void:
	_time += delta
	if _mythic_director_cd > 0.0:
		_mythic_director_cd = maxf(0.0, _mythic_director_cd - delta)
	if _mythic_dim_timer > 0.0:
		_mythic_dim_timer = maxf(0.0, _mythic_dim_timer - delta)
	if _impact_frame_cd > 0.0:
		_impact_frame_cd = maxf(0.0, _impact_frame_cd - delta)
	if _impact_frame_timer > 0.0:
		_impact_frame_timer = maxf(0.0, _impact_frame_timer - delta)

	if _weather_particles != null:
		_weather_particles.position = StageCoords.to_3d(player_pos_2d, 5.5)

	_tick_fx_pool(delta)
	_tick_line_beams(delta)
	_tick_flash_lights(delta)
	_tick_shockwaves(delta)
	_sync_projectiles_3d(projectiles)
	_sync_black_holes_3d(black_holes)
	_sync_orbitals_3d(orbit_rings, player_pos_2d)


func fill_post_shader_params(post_mat: ShaderMaterial, stage: Node, black_holes: Array) -> void:
	if post_mat == null:
		return
	var vp := get_viewport()
	if vp == null:
		return
	var vp_sz := Vector2(vp.get_visible_rect().size)
	if vp_sz.x < 10.0 or vp_sz.y < 10.0:
		return
	post_mat.set_shader_parameter("aspect_ratio", vp_sz.x / vp_sz.y)

	var centers: Array[Vector4] = []
	var params: Array[Vector4] = []

	for bh in black_holes:
		if centers.size() >= 4:
			break
		var bh_pos: Vector2 = bh["pos"]
		var spos: Vector2 = stage.call("project_2d_to_screen", bh_pos, 0.35)
		var uv := spos / vp_sz
		var life_fade := clampf(float(bh["life"]) / 0.5, 0.0, 1.0)
		centers.append(Vector4(uv.x, uv.y, 0.20, 0.06))
		params.append(Vector4(0.036 * life_fade, 0.005 * life_fade, 1.0, 1.0))

	for sw in _shockwaves:
		if centers.size() >= 4:
			break
		var spos: Vector2 = stage.call("project_2d_to_screen", sw["pos"], 0.3)
		var uv := spos / vp_sz
		var t := 1.0 - clampf(float(sw["life"]) / float(sw["max_life"]), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, t)
		var rad := lerpf(0.02, float(sw["max_rad"]), ease(t, 0.45))
		centers.append(Vector4(uv.x, uv.y, rad, 0.045))
		params.append(Vector4(float(sw["strength"]) * fade, 0.0042 * fade, 1.0, 0.0))

	while centers.size() < 4:
		centers.append(Vector4.ZERO)
		params.append(Vector4.ZERO)

	post_mat.set_shader_parameter("wave_centers", centers)
	post_mat.set_shader_parameter("wave_params", params)

	if _mythic_dim_timer > 0.0:
		var ratio := clampf(_mythic_dim_timer / _mythic_dim_max, 0.0, 1.0)
		var spot_spos: Vector2 = stage.call("project_2d_to_screen", _mythic_focus_pos2d, 0.6)
		post_mat.set_shader_parameter("mythic_dim", sin(ratio * PI) * 0.52)
		post_mat.set_shader_parameter("spotlight_uv", spot_spos / vp_sz)
		post_mat.set_shader_parameter("mythic_tint", _mythic_tint)
	else:
		post_mat.set_shader_parameter("mythic_dim", 0.0)

	if _impact_frame_timer > 0.0:
		var phase := 1.0 - clampf(_impact_frame_timer / IMPACT_FRAME_DUR, 0.0, 1.0)
		var strength := (1.0 - smoothstep(0.68, 1.0, phase)) * clampf(GameState.settings.vfx_opacity * 0.92, 0.0, 0.88)
		var imp_spos: Vector2 = stage.call("project_2d_to_screen", _impact_focus_pos2d, 0.7)
		post_mat.set_shader_parameter("impact_flash", strength)
		post_mat.set_shader_parameter("impact_phase", phase)
		post_mat.set_shader_parameter("impact_uv", imp_spos / vp_sz)
		post_mat.set_shader_parameter("impact_accent", _impact_accent)
	else:
		post_mat.set_shader_parameter("impact_flash", 0.0)


# ================= 3D 像素弹道 / 黑洞 / 圣盾环刃同步 =================

func _sync_projectiles_3d(projectiles: Array) -> void:
	var seen: Dictionary = {}
	var light_idx := 0

	for p_raw in projectiles:
		if not is_instance_valid(p_raw):
			continue
		var p: CombatProjectile = p_raw
		if p.is_queued_for_deletion():
			continue
		var iid := p.get_instance_id()
		seen[iid] = true
		if not _proj_views.has(iid):
			_proj_views[iid] = _create_projectile_view_3d(p)

		var v: Dictionary = _proj_views[iid]
		var node: Node3D = v["node"]
		var y_h := 0.58 if p.is_enemy else 0.74
		node.position = StageCoords.to_3d(p.position, y_h)

		if not p.is_enemy:
			var is_billboard := bool(v.get("is_billboard", false))
			if is_billboard:
				node.rotation = Vector3(StageCoords.BILLBOARD_TILT_RAD, 0.0, 0.0)
			elif p.velocity.length_squared() > 1.0:
				var d3 := Vector3(p.velocity.x, 0.0, p.velocity.y).normalized()
				node.rotation = Vector3(0.0, atan2(d3.x, d3.z), 0.0)

			var pack: Dictionary = v["pack"]
			if not pack.is_empty():
				var fps := float(v["fps"])
				var cnt := int(v["count"])
				var fi := int(floor((_time + float(v["phase"])) * fps)) % cnt
				if fi != int(v["last_frame"]):
					v["last_frame"] = fi
					set_dual_frame_index(v["color_mat"], v["light_mat"], pack, fi)

			if light_idx < _proj_lights.size():
				var lt := _proj_lights[light_idx]
				lt.visible = true
				lt.position = node.position + Vector3(0.0, 0.25, 0.0)
				var fcol := DataDB.get_faction_color(p.faction)
				lt.light_color = fcol.lerp(Color.WHITE, 0.35)
				lt.light_energy = 1.85 if p.is_crit else 1.25
				light_idx += 1

	for k in range(light_idx, _proj_lights.size()):
		_proj_lights[k].visible = false

	for iid in _proj_views.keys():
		if not seen.has(iid):
			var old_n: Node = _proj_views[iid].get("node", null)
			if is_instance_valid(old_n):
				old_n.queue_free()
			_proj_views.erase(iid)


func _create_projectile_view_3d(p: CombatProjectile) -> Dictionary:
	var holder := Node3D.new()
	_projs_root.add_child(holder)

	if p.is_enemy:
		# L1 危险置顶：深黑高反差外环 + 高亮穿透内芯（保证任何 PixelFX 爆发下弹幕清晰可躲）
		var r_m := maxf(0.26, StageCoords.len_3d(p.radius * 1.55))
		var halo := MeshInstance3D.new()
		halo.mesh = _unit_sphere_mesh
		halo.scale = Vector3.ONE * r_m
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hmat := StandardMaterial3D.new()
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.no_depth_test = true
		hmat.render_priority = 24
		hmat.albedo_color = Color(0.02, 0.01, 0.04, 0.92)
		halo.material_override = hmat
		holder.add_child(halo)

		var core := MeshInstance3D.new()
		core.mesh = _unit_sphere_mesh
		core.scale = Vector3.ONE * (r_m * 0.66)
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.no_depth_test = true
		cmat.render_priority = 25
		cmat.albedo_color = Color(maxf(1.85, p.color.r * 1.55), clampf(p.color.g * 1.15, 0.18, 1.35), maxf(0.32, p.color.b * 1.25), 1.0)
		core.material_override = cmat
		holder.add_child(core)
		return {"node": holder, "pack": {}}

	# 玩家弹道：全部采用双缓冲 PixelFX 动画序列帧（火球 / 冰矛 / 金光箭 / 虚空球 / 幽灵骷髅）
	var fx_key := p.fx_id
	if fx_key.is_empty():
		match p.faction:
			"lyonar": fx_key = "pfx_proj_holy"
			"songhai": fx_key = "pfx_proj_fireball"
			"abyssian": fx_key = "pfx_proj_void_orb"
			_: fx_key = "pfx_proj_ice_lance"

	var pack := SpriteLoader.get_fx_pack(fx_key)
	if pack.is_empty():
		pack = SpriteLoader.get_fx_pack("pfx_proj_fireball")

	var cell_sz: Vector2 = pack["cell_size"]
	var pivot_uv: Vector2 = pack.get("pivot_uv", Vector2(0.5, 0.5))
	var mode: String = str(pack.get("mode", "directional"))
	var sc := p.fx_scale * float(pack.get("scale_mult", 1.0))
	if p.tags.has("mythic"):
		sc *= 1.18
	elif p.tags.has("awakened"):
		sc *= 1.08

	var h_m := clampf((cell_sz.y * sc) / 48.0, 0.72, 2.65)
	var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))

	var mats := create_dual_material_pair(10)
	var color_mat: ShaderMaterial = mats["color_mat"]
	var light_mat: ShaderMaterial = mats["light_mat"]
	bind_pack_to_dual_materials(color_mat, light_mat, pack, p.color, GameState.settings.vfx_opacity, false, 1.15 if p.is_crit else 1.0)
	set_dual_frame_index(color_mat, light_mat, pack, 0)

	var is_billboard := (mode == "billboard")
	if is_billboard:
		var qa := MeshInstance3D.new()
		qa.mesh = _unit_centered_quad
		qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qa.material_override = color_mat
		qa.transform = Transform3D(
			Basis.IDENTITY.scaled_local(Vector3(w_m, h_m, 1.0)),
			Vector3((0.5 - pivot_uv.x) * w_m, (pivot_uv.y - 0.5) * h_m, 0.0)
		)
		holder.add_child(qa)
	else:
		# 交叉双面像素弹道：俯视与侧视皆饱满锋利
		var qa := MeshInstance3D.new()
		qa.mesh = _unit_centered_quad
		qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qa.material_override = color_mat
		qa.transform = Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 1.0, 0.0), Vector3(-1.0, 0.0, 0.0)).scaled_local(Vector3(w_m, h_m, 1.0)),
			Vector3(0.0, (pivot_uv.y - 0.5) * h_m, (0.5 - pivot_uv.x) * w_m)
		)
		holder.add_child(qa)

		var qb := MeshInstance3D.new()
		qb.mesh = _unit_centered_quad
		qb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qb.material_override = color_mat
		qb.transform = Transform3D(
			Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)).scaled_local(Vector3(w_m, h_m, 1.0)),
			Vector3((0.5 - pivot_uv.y) * h_m, 0.0, (0.5 - pivot_uv.x) * w_m)
		)
		holder.add_child(qb)

	return {
		"node": holder,
		"pack": pack,
		"color_mat": color_mat,
		"light_mat": light_mat,
		"fps": maxf(10.0, float(pack.get("fps", 24.0))),
		"count": maxi(1, int(pack.get("count", 1))),
		"last_frame": 0,
		"phase": randf() * 2.0,
		"is_billboard": is_billboard,
	}


## 在 3D 舞台实装真·双缓冲 PixelFX 吸积盘黑洞 (shadow/black-hole) + 动态紫光
func _sync_black_holes_3d(black_holes: Array) -> void:
	var seen: Dictionary = {}
	var pack := SpriteLoader.get_fx_pack("pfx_mythic_black_hole")
	if pack.is_empty():
		return

	var cell_sz: Vector2 = pack["cell_size"]
	var pivot_uv: Vector2 = pack.get("pivot_uv", Vector2(0.5, 0.5))
	var fps := maxf(10.0, float(pack.get("fps", 18.0)))
	var cnt := maxi(1, int(pack.get("count", 1)))

	for i in range(black_holes.size()):
		var bh: Dictionary = black_holes[i]
		if not bh.has("vfx3d_id"):
			bh["vfx3d_id"] = int(Time.get_ticks_usec()) + i * 97
		var bid: int = int(bh["vfx3d_id"])
		seen[bid] = true

		if not _black_hole_views.has(bid):
			var holder := Node3D.new()
			holder.position = StageCoords.to_3d(bh["pos"], 1.15)
			holder.rotation = Vector3(StageCoords.BILLBOARD_TILT_RAD, 0.0, 0.0)
			_black_holes_root.add_child(holder)

			var rad_m := clampf(StageCoords.len_3d(float(bh["radius"])) * 1.45, 3.6, 7.0)
			var w_m := rad_m
			var h_m := w_m * (cell_sz.y / maxf(1.0, cell_sz.x))

			var mats := create_dual_material_pair(9)
			var cmat: ShaderMaterial = mats["color_mat"]
			var lmat: ShaderMaterial = mats["light_mat"]
			bind_pack_to_dual_materials(cmat, lmat, pack, Color(1.25, 0.95, 1.45, 1.0), GameState.settings.vfx_opacity, false, 1.25)

			var qa := MeshInstance3D.new()
			qa.mesh = _unit_centered_quad
			qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			qa.material_override = cmat
			qa.transform = Transform3D(
				Basis.IDENTITY.scaled(Vector3(w_m, h_m, 1.0)),
				Vector3((0.5 - pivot_uv.x) * w_m, (pivot_uv.y - 0.5) * h_m, 0.0)
			)
			holder.add_child(qa)

			var lt := OmniLight3D.new()
			lt.light_color = Color(0.68, 0.25, 1.0)
			lt.light_energy = 2.8
			lt.omni_range = 10.5
			lt.shadow_enabled = false
			holder.add_child(lt)

			_black_hole_views[bid] = {
				"holder": holder,
				"color_mat": cmat,
				"light_mat": lmat,
				"light": lt,
				"last_frame": -1,
			}

		var v: Dictionary = _black_hole_views[bid]
		var life_ratio := clampf(float(bh["life"]) / 0.45, 0.0, 1.0)
		var fi := int(floor(_time * fps)) % cnt
		if fi != int(v["last_frame"]):
			v["last_frame"] = fi
			set_dual_frame_index(v["color_mat"], v["light_mat"], pack, fi)
		var eff_op := life_ratio * GameState.settings.vfx_opacity
		(v["color_mat"] as ShaderMaterial).set_shader_parameter("opacity", eff_op)
		(v["light_mat"] as ShaderMaterial).set_shader_parameter("opacity", eff_op)
		(v["light"] as OmniLight3D).light_energy = 2.8 * life_ratio

	for bid in _black_hole_views.keys():
		if not seen.has(bid):
			var old_n: Node = _black_hole_views[bid].get("holder", null)
			if is_instance_valid(old_n):
				old_n.queue_free()
			_black_hole_views.erase(bid)


## 圣盾环刃升级为双缓冲 PixelFX 疾旋圣轮 (projectiles/energy-disc)
func _sync_orbitals_3d(orbit_rings: Array, player_pos_2d: Vector2) -> void:
	var pack := SpriteLoader.get_fx_pack("pfx_orbit_holy")
	if pack.is_empty():
		return
	var cell_sz: Vector2 = pack["cell_size"]
	var fps := maxf(12.0, float(pack.get("fps", 26.0)))
	var cnt := maxi(1, int(pack.get("count", 1)))
	var fi := int(floor(_time * fps)) % cnt
	var idx := 0

	for ring in orbit_rings:
		var positions: Array = ring.get("blade_positions", [])
		var is_mythic := bool(ring.get("mythic", false))
		for bp in positions:
			if idx >= _orbital_views.size():
				var holder := Node3D.new()
				_orbitals_root.add_child(holder)
				var mats := create_dual_material_pair(9)
				var cmat: ShaderMaterial = mats["color_mat"]
				var lmat: ShaderMaterial = mats["light_mat"]
				bind_pack_to_dual_materials(cmat, lmat, pack, Color(1.35, 1.22, 0.85, 1.0), GameState.settings.vfx_opacity, false, 1.2)
				var qa := MeshInstance3D.new()
				qa.mesh = _unit_centered_quad
				qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				qa.material_override = cmat
				var h_m := 1.15
				var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))
				qa.transform = Transform3D(
					Basis(Vector3(0.0, 0.0, 1.0), Vector3(-1.0, 0.0, 0.0), Vector3(0.0, 1.0, 0.0)).scaled_local(Vector3(w_m, h_m, 1.0)),
					Vector3.ZERO
				)
				holder.add_child(qa)
				_orbital_views.append({"holder": holder, "color_mat": cmat, "light_mat": lmat})

			var ov := _orbital_views[idx]
			var holder: Node3D = ov["holder"]
			holder.visible = true
			var b2: Vector2 = bp
			holder.position = StageCoords.to_3d(b2, 0.68)
			var tangent := (b2 - player_pos_2d).normalized().rotated(PI * 0.5)
			holder.rotation = Vector3(0.0, atan2(tangent.x, tangent.y), 0.0)
			holder.scale = Vector3.ONE * (1.22 if is_mythic else 0.96)
			set_dual_frame_index(ov["color_mat"], ov["light_mat"], pack, (fi + idx * 2) % cnt)
			idx += 1

	for k in range(idx, _orbital_views.size()):
		(_orbital_views[k]["holder"] as Node3D).visible = false


# ================= 内部对象池推进 =================

func _acquire_fx_slot(is_micro: bool) -> int:
	for i in range(_fx_pool.size()):
		if not bool(_fx_pool[i]["active"]):
			return i
	if is_micro:
		return -1
	if _active_fx_indices.is_empty():
		return -1
	# 优先回收最老的微效槽位，保护大招播放完整
	for j in range(_active_fx_indices.size()):
		var cand := _active_fx_indices[j]
		if bool(_fx_pool[cand]["is_micro"]):
			_active_fx_indices.remove_at(j)
			return cand
	return _active_fx_indices.pop_front()


func _tick_fx_pool(delta: float) -> void:
	for i in range(_active_fx_indices.size() - 1, -1, -1):
		var slot_idx := _active_fx_indices[i]
		var slot := _fx_pool[slot_idx]
		slot["elapsed"] = float(slot["elapsed"]) + delta
		if float(slot["elapsed"]) >= float(slot["dur"]):
			slot["active"] = false
			(slot["holder"] as Node3D).visible = false
			_active_fx_indices.remove_at(i)
			continue
		var fi := mini(int(floor(float(slot["elapsed"]) * float(slot["fps"]))), int(slot["count"]) - 1)
		if fi != int(slot["last_frame"]):
			slot["last_frame"] = fi
			set_dual_frame_index(slot["color_mat"], slot["light_mat"], slot["pack"], fi)


func _tick_line_beams(delta: float) -> void:
	for i in range(_active_line_beams.size() - 1, -1, -1):
		var b := _active_line_beams[i]
		b["elapsed"] = float(b["elapsed"]) + delta
		var t := float(b["elapsed"]) / maxf(0.05, float(b["dur"]))
		var node: Node3D = b["node"]
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_line_beams.remove_at(i)
			continue
		var pack: Dictionary = b["pack"]
		var cnt := maxi(1, int(pack.get("count", 1)))
		var fi := mini(int(floor(t * float(cnt))), cnt - 1)
		set_dual_frame_index(b["color_mat"], b["light_mat"], pack, fi)
		var fade := (1.0 - smoothstep(0.68, 1.0, t)) * GameState.settings.vfx_opacity
		(b["color_mat"] as ShaderMaterial).set_shader_parameter("opacity", fade)
		(b["light_mat"] as ShaderMaterial).set_shader_parameter("opacity", fade)


func _trigger_mythic_spotlight(focus_pos_2d: Vector2, tint: Color) -> void:
	if _mythic_director_cd > 0.0:
		return
	_mythic_director_cd = MYTHIC_DIRECTOR_CD
	_mythic_dim_timer = _mythic_dim_max
	_mythic_focus_pos2d = focus_pos_2d
	_mythic_tint = tint
	mythic_camera_punch_requested.emit(-2.6)


func _spawn_shockwave(pos_2d: Vector2, max_rad_uv: float, strength: float, dur: float) -> void:
	if _shockwaves.size() >= 4:
		_shockwaves.pop_front()
	_shockwaves.append({
		"pos": pos_2d,
		"max_rad": max_rad_uv,
		"strength": strength,
		"life": dur,
		"max_life": dur,
	})


func _spawn_flash_light(pos_2d: Vector2, col: Color, energy: float, rng_range: float, dur: float) -> void:
	for fl in _flash_lights:
		if float(fl["life"]) <= 0.0:
			var lt: OmniLight3D = fl["light"]
			lt.visible = true
			lt.position = StageCoords.to_3d(pos_2d, 1.35)
			var max_c := maxf(1.0, maxf(col.r, maxf(col.g, col.b)))
			lt.light_color = Color(clampf(col.r / max_c, 0.0, 1.0), clampf(col.g / max_c, 0.0, 1.0), clampf(col.b / max_c, 0.0, 1.0))
			lt.light_energy = energy
			lt.omni_range = rng_range
			fl["base_e"] = energy
			fl["life"] = dur
			fl["max_life"] = dur
			return


func _emit_gpu_burst(pos_2d: Vector2, col: Color, scale_mult: float, amount_ratio: float = 0.85) -> void:
	if _burst_pool.is_empty():
		return
	var gp := _burst_pool[_burst_cursor]
	_burst_cursor = (_burst_cursor + 1) % _burst_pool.size()
	gp.position = StageCoords.to_3d(pos_2d, 0.55)
	gp.amount_ratio = amount_ratio
	var pm := gp.process_material as ParticleProcessMaterial
	if pm != null:
		pm.color = Color(maxf(1.15, col.r * 1.45), maxf(0.95, col.g * 1.35), maxf(0.95, col.b * 1.45), 0.96)
		pm.initial_velocity_min = 3.0 * scale_mult
		pm.initial_velocity_max = 7.6 * scale_mult
	gp.restart()
	gp.emitting = true


func _tick_flash_lights(delta: float) -> void:
	for fl in _flash_lights:
		if float(fl["life"]) <= 0.0:
			continue
		fl["life"] = float(fl["life"]) - delta
		var lt: OmniLight3D = fl["light"]
		if float(fl["life"]) <= 0.0:
			lt.visible = false
		else:
			var ratio := clampf(float(fl["life"]) / maxf(0.02, float(fl["max_life"])), 0.0, 1.0)
			lt.light_energy = float(fl["base_e"]) * ratio


func _tick_shockwaves(delta: float) -> void:
	for i in range(_shockwaves.size() - 1, -1, -1):
		_shockwaves[i]["life"] = float(_shockwaves[i]["life"]) - delta
		if float(_shockwaves[i]["life"]) <= 0.0:
			_shockwaves.remove_at(i)


# ================= 对象池与像素粒子初始化 =================

func _init_fx_pool() -> void:
	for _i in range(MAX_FX_SLOTS):
		var holder := Node3D.new()
		holder.visible = false
		_fx_root.add_child(holder)

		var mats := create_dual_material_pair(8)
		var cmat: ShaderMaterial = mats["color_mat"]
		var lmat: ShaderMaterial = mats["light_mat"]

		var qa := MeshInstance3D.new()
		qa.mesh = _unit_centered_quad
		qa.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qa.material_override = cmat
		holder.add_child(qa)

		var qb := MeshInstance3D.new()
		qb.mesh = _unit_centered_quad
		qb.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		qb.material_override = cmat
		qb.visible = false
		holder.add_child(qb)

		_fx_pool.append({
			"active": false,
			"is_micro": false,
			"holder": holder,
			"quad_a": qa,
			"quad_b": qb,
			"color_mat": cmat,
			"light_mat": lmat,
			"pack": {},
			"fps": 24.0,
			"count": 1,
			"last_frame": 0,
			"elapsed": 0.0,
			"dur": 0.5,
		})


## 生成 4×4 硬边亮芯像素方块贴图，替代原模糊渐变圆点，全面统一像素美学
func _build_pixel_square_texture() -> ImageTexture:
	var img := Image.create(4, 4, false, Image.FORMAT_RGBA8)
	img.fill(Color(1.0, 1.0, 1.0, 0.92))
	img.set_pixel(0, 0, Color(1.0, 1.0, 1.0, 0.0))
	img.set_pixel(3, 0, Color(1.0, 1.0, 1.0, 0.0))
	img.set_pixel(0, 3, Color(1.0, 1.0, 1.0, 0.0))
	img.set_pixel(3, 3, Color(1.0, 1.0, 1.0, 0.0))
	return ImageTexture.create_from_image(img)


func _make_pixel_particle_curve() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 1.0))
	curve.add_point(Vector2(0.60, 0.85))
	curve.add_point(Vector2(1.0, 0.0))
	var ctex := CurveTexture.new()
	ctex.curve = curve
	return ctex


func _init_weather_particles() -> void:
	var fade_curve := _make_pixel_particle_curve()
	_weather_particles = GPUParticles3D.new()
	_weather_particles.amount = 96
	_weather_particles.lifetime = 4.2
	_weather_particles.preprocess = 2.0
	_weather_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(15.0, 4.0, 11.5)
	pm.gravity = Vector3(0.0, -1.2, 0.3)
	pm.scale_min = 0.08
	pm.scale_max = 0.16
	pm.scale_curve = fade_curve
	_weather_particles.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.16, 0.16)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _pixel_spark_tex
	qm.material = m
	_weather_particles.draw_pass_1 = qm
	_particles_root.add_child(_weather_particles)


func _init_burst_pool() -> void:
	var fade_curve := _make_pixel_particle_curve()
	var shared_quad := QuadMesh.new()
	shared_quad.size = Vector2(0.14, 0.14)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = _pixel_spark_tex
	shared_quad.material = m

	for _i in range(MAX_BURST_EMITTERS):
		var gp := GPUParticles3D.new()
		gp.one_shot = true
		gp.explosiveness = 0.94
		gp.amount = 22
		gp.lifetime = 0.36
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 80.0
		pm.initial_velocity_min = 3.0
		pm.initial_velocity_max = 7.4
		pm.gravity = Vector3(0.0, -14.5, 0.0)
		pm.damping_min = 3.5
		pm.damping_max = 6.5
		pm.scale_min = 0.55
		pm.scale_max = 1.15
		pm.scale_curve = fade_curve
		gp.process_material = pm
		gp.draw_pass_1 = shared_quad
		_particles_root.add_child(gp)
		_burst_pool.append(gp)


func _init_light_pools() -> void:
	for _i in range(MAX_FLASH_LIGHTS):
		var lt := OmniLight3D.new()
		lt.visible = false
		lt.shadow_enabled = false
		lt.omni_attenuation = 1.35
		_lights_root.add_child(lt)
		_flash_lights.append({"light": lt, "life": 0.0, "max_life": 0.25, "base_e": 2.0})

	for _i in range(MAX_PROJ_LIGHTS):
		var plt := OmniLight3D.new()
		plt.visible = false
		plt.shadow_enabled = false
		plt.omni_range = 4.8
		plt.omni_attenuation = 1.4
		_lights_root.add_child(plt)
		_proj_lights.append(plt)
