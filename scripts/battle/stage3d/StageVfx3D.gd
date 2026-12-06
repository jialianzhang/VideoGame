class_name StageVfx3D
extends Node3D

## 五层复合 3D 华丽技能特效与 MythicDirector 神话大招导演系统
## Layer 1: 施法前摇阵营法阵与渐隐地面焦痕/冰裂贴花
## Layer 2: 3D 立体弧面刀光网格 (slash_arc_3d) + 动态点光源流光弹道 + 敌方弹幕穿透置顶
## Layer 3: GPUParticles3D 立体粒子爆射池 + 3D 体积生态天气微粒 + PixelFX 3D 序列帧立牌
## Layer 4: 屏幕空间径向热浪冲击波与黑洞引力透镜 (shockwave_post)
## Layer 5: 4★/5★ 天罚光柱/冰刺阵列与内置冷却防频闪聚光暗场 (MythicDirector)

const BILLBOARD_SHADER_PATH := "res://assets/shaders/hd2d_billboard_sprite.gdshader"
const SLASH_SHADER_PATH := "res://assets/shaders/slash_arc_3d.gdshader"
const BEAM_SHADER_PATH := "res://assets/shaders/mythic_beam_3d.gdshader"

const MAX_BURST_EMITTERS := 18
const MAX_FLASH_LIGHTS := 10
const MAX_PROJ_LIGHTS := 10
const MAX_GROUND_SCARS := 28
const MAX_FX_BILLBOARDS := 72
const MYTHIC_DIRECTOR_CD := 4.5

signal mythic_camera_punch_requested(fov_delta: float)

var _scars_root: Node3D
var _slashes_root: Node3D
var _beams_root: Node3D
var _fx_billboards_root: Node3D
var _projs_root: Node3D
var _particles_root: Node3D
var _lights_root: Node3D

var _slash_crescent_mesh: ArrayMesh
var _weather_particles: GPUParticles3D
var _burst_pool: Array[GPUParticles3D] = []
var _burst_cursor: int = 0
var _flash_lights: Array[Dictionary] = []
var _proj_lights: Array[OmniLight3D] = []
var _proj_views: Dictionary = {}

var _active_slashes: Array[Dictionary] = []
var _active_beams: Array[Dictionary] = []
var _active_scars: Array[Dictionary] = []
var _active_fx_sprites: Array[Dictionary] = []
var _shockwaves: Array[Dictionary] = []

var _mythic_director_cd: float = 0.0
var _mythic_dim_timer: float = 0.0
var _mythic_dim_max: float = 0.44
var _mythic_focus_pos2d: Vector2 = Vector2.ZERO
var _mythic_tint: Color = Color(0.05, 0.04, 0.10, 1.0)
var _time: float = 0.0


func _ready() -> void:
	_scars_root = Node3D.new()
	add_child(_scars_root)
	_slashes_root = Node3D.new()
	add_child(_slashes_root)
	_beams_root = Node3D.new()
	add_child(_beams_root)
	_fx_billboards_root = Node3D.new()
	add_child(_fx_billboards_root)
	_projs_root = Node3D.new()
	add_child(_projs_root)
	_particles_root = Node3D.new()
	add_child(_particles_root)
	_lights_root = Node3D.new()
	add_child(_lights_root)

	_slash_crescent_mesh = _build_crescent_slash_mesh()
	_init_weather_particles()
	_init_burst_pool()
	_init_light_pools()


func clear_transient() -> void:
	for arr in [_active_slashes, _active_beams, _active_scars, _active_fx_sprites]:
		for item in arr:
			var n: Node = item.get("node", null)
			if is_instance_valid(n):
				n.queue_free()
		arr.clear()

	for k in _proj_views.keys():
		var pn: Node = _proj_views[k].get("node", null)
		if is_instance_valid(pn):
			pn.queue_free()
	_proj_views.clear()

	for lt in _proj_lights:
		lt.visible = false
	for fl in _flash_lights:
		(fl["light"] as OmniLight3D).visible = false
		fl["life"] = 0.0

	_shockwaves.clear()
	_mythic_dim_timer = 0.0
	_mythic_director_cd = 0.0


func apply_biome_weather(def: BiomeDef) -> void:
	if _weather_particles == null:
		return
	var pm := _weather_particles.process_material as ParticleProcessMaterial
	if pm == null:
		return
	var col := def.mote_color
	col.a = clampf(col.a * 1.25, 0.35, 0.92)
	pm.color = col
	match def.mote_kind:
		"snow":
			pm.gravity = Vector3(-1.4, -2.2, 0.8)
			pm.scale_min = 0.06
			pm.scale_max = 0.13
		"petal":
			pm.gravity = Vector3(1.6, -1.5, 0.9)
			pm.scale_min = 0.07
			pm.scale_max = 0.14
		"wisp":
			pm.gravity = Vector3(0.0, 1.35, -0.3)
			pm.scale_min = 0.05
			pm.scale_max = 0.12
		_:
			pm.gravity = Vector3(0.2, 0.95, 0.0)
			pm.scale_min = 0.05
			pm.scale_max = 0.10


# ================= 施法与事件驱动华丽演出入口 =================

func on_spell_cast(spell: Dictionary, tier: Dictionary, origin: Vector2, target_pos: Vector2) -> void:
	var spell_id := str(spell.get("id", ""))
	var faction := str(spell.get("faction", "lyonar"))
	var pattern := str(spell.get("pattern", "target_aoe"))
	var tier_num := int(tier.get("tier", 1))
	var awakened := tier_num >= 4
	var mythic := tier_num >= 5
	var fcol := DataDB.get_faction_color(faction)
	var dir := (target_pos - origin).normalized()
	if dir.length_squared() < 0.01:
		dir = Vector2.RIGHT

	# Layer 1: 施法者脚底展开精巧阵营符文法阵（大招时爆发扩张）
	var sigil_r := 1.35 if mythic else (0.98 if awakened else 0.68)
	_spawn_ground_disc(origin, sigil_r, fcol * 1.5, fcol.lerp(Color.WHITE, 0.65), 0.36, 4.5, false)

	# Layer 2: 小巧英雄 × 宏大大招反差——1-3★ 普攻刀光利落收紧，4-5★ 觉醒/神话跨屏磅礴释放
	var rad_m := StageCoords.len_3d(float(tier.get("radius", 130.0)) * GameState.get_area_mult())
	match spell_id:
		"holy_slash":
			var hit_p := origin + dir * 64.0
			var base_slash_r := maxf(2.1, rad_m * 1.15) if awakened else maxf(1.28, rad_m * 0.78)
			_spawn_3d_slash(hit_p, dir, base_slash_r, 0.0, Color(2.2, 2.0, 1.35), Color(1.55, 1.05, 0.25), 0.26)
			if awakened:
				_spawn_3d_slash(origin, dir.rotated(0.35), maxf(3.0, rad_m * 1.55), 0.42, Color(2.4, 2.1, 1.5), Color(1.75, 1.25, 0.35), 0.34)
				_spawn_shockwave(origin, 0.26, 0.022, 0.38)
				_spawn_ground_disc(origin, rad_m * 1.20, Color(1.65, 1.28, 0.38), Color(2.2, 1.95, 1.2), 1.35, 0.4, true)
			if mythic:
				_spawn_vertical_pillar(target_pos, 1.85, 17.5, Color(1.85, 1.45, 0.45), Color(2.6, 2.45, 1.9), 0.60)
				_spawn_shockwave(target_pos, 0.34, 0.032, 0.46)
				_trigger_mythic_spotlight(target_pos, Color(0.09, 0.07, 0.03, 1.0))

		"sun_bloom":
			_spawn_3d_slash(origin, Vector2.RIGHT, rad_m * 1.05, 0.0, Color(2.2, 1.95, 1.2), Color(1.6, 1.1, 0.28), 0.32)
			_spawn_ground_disc(origin, rad_m * 1.05, Color(1.7, 1.32, 0.42), Color(2.3, 2.05, 1.35), 1.45, 0.6, true)
			_spawn_flash_light(origin, Color(1.0, 0.88, 0.45), 3.4 if mythic else 2.2, 9.5, 0.38)
			if awakened:
				_spawn_shockwave(origin, 0.30, 0.024, 0.42)
			if mythic:
				_spawn_vertical_pillar(origin, 1.85, 11.0, Color(1.8, 1.4, 0.4), Color(2.5, 2.3, 1.7), 0.50)
				for k in range(3):
					var off := Vector2.RIGHT.rotated(k * TAU / 3.0 + _time) * 86.0
					_spawn_vertical_pillar(target_pos + off, 0.95, 11.5, Color(1.85, 1.45, 0.5), Color(2.5, 2.35, 1.8), 0.52)
				_spawn_shockwave(target_pos, 0.32, 0.028, 0.45)
				_trigger_mythic_spotlight(origin.lerp(target_pos, 0.5), Color(0.09, 0.07, 0.03, 1.0))

		"dawn_beam":
			_spawn_flash_light(origin + dir * 48.0, Color(1.0, 0.9, 0.5), 2.1, 6.5, 0.22)
			if mythic:
				_spawn_vertical_pillar(target_pos, 1.45, 12.5, Color(1.75, 1.48, 0.55), Color(2.6, 2.5, 2.0), 0.52)
				_spawn_shockwave(target_pos, 0.28, 0.025, 0.40)
				_trigger_mythic_spotlight(target_pos, Color(0.08, 0.07, 0.04, 1.0))

		"cross_slash":
			_spawn_3d_slash(target_pos, dir, maxf(1.65, rad_m * 1.15), 0.52, Color(2.3, 1.5, 1.65), Color(1.85, 0.25, 0.42), 0.26)
			_spawn_3d_slash(target_pos, dir, maxf(1.65, rad_m * 1.15), -0.52, Color(2.3, 1.5, 1.65), Color(1.85, 0.25, 0.42), 0.26)
			_spawn_ground_disc(target_pos, rad_m * 0.95, Color(1.65, 0.25, 0.42), Color(2.2, 1.1, 1.25), 1.15, 0.2, true)
			if mythic:
				_spawn_3d_slash(target_pos, dir.rotated(PI * 0.5), rad_m * 1.65, 0.15, Color(2.6, 1.8, 1.9), Color(2.1, 0.2, 0.45), 0.36)
				_spawn_shockwave(target_pos, 0.30, 0.028, 0.42)
				_trigger_mythic_spotlight(target_pos, Color(0.10, 0.03, 0.05, 1.0))

		"blade_storm":
			_spawn_3d_slash(origin, Vector2.RIGHT, rad_m * 1.1, 0.14, Color(2.2, 1.4, 1.55), Color(1.85, 0.25, 0.45), 0.32)
			_spawn_3d_slash(origin, Vector2.LEFT, rad_m * 1.1, -0.14, Color(2.2, 1.4, 1.55), Color(1.85, 0.25, 0.45), 0.32)
			if mythic:
				_spawn_shockwave(origin, 0.32, 0.026, 0.42)
				_trigger_mythic_spotlight(origin, Color(0.10, 0.03, 0.05, 1.0))

		"phoenix_dart":
			if mythic:
				_spawn_vertical_pillar(target_pos, 1.45, 12.0, Color(1.95, 0.45, 0.25), Color(2.6, 1.95, 1.15), 0.55)
				_spawn_shockwave(target_pos, 0.28, 0.026, 0.42)
				_trigger_mythic_spotlight(target_pos, Color(0.10, 0.04, 0.03, 1.0))

		"shadow_nova", "shadow_creep", "curse_of_agony":
			if pattern == "target_aoe":
				_spawn_ground_disc(target_pos, rad_m * 1.05, Color(1.25, 0.32, 1.85), Color(2.1, 1.25, 2.5), 1.35, -1.2, true)
			if mythic:
				_spawn_vertical_pillar(target_pos, 1.55, 11.5, Color(1.25, 0.35, 1.95), Color(2.2, 1.45, 2.6), 0.56)
				_spawn_shockwave(target_pos, 0.34, 0.030, 0.48)
				_trigger_mythic_spotlight(target_pos, Color(0.06, 0.02, 0.11, 1.0))

		"flash_freeze", "winters_wake", "warbird_lance":
			var c_pos := origin if pattern == "self_aoe" else target_pos
			if pattern != "projectile" or awakened:
				_spawn_ground_disc(c_pos, maxf(1.3, rad_m), Color(0.45, 1.35, 1.95), Color(1.85, 2.35, 2.6), 1.45, 0.3, true)
			if mythic:
				_spawn_ice_spike_cluster(c_pos, dir)
				_spawn_shockwave(c_pos, 0.32, 0.026, 0.44)
				_trigger_mythic_spotlight(c_pos, Color(0.03, 0.06, 0.11, 1.0))

	# Layer 3: 高密度 GPU 立体粒子飞溅
	var burst_pos := target_pos if (pattern == "target_aoe" or pattern == "ground_zone") else (origin + dir * 46.0 if pattern == "melee_arc" else origin)
	_emit_gpu_burst(burst_pos, fcol.lerp(Color.WHITE, 0.32), 1.45 if mythic else (1.18 if awakened else 0.92))


func spawn_fx_3d(fx_id: String, pos: Vector2, scale_val: float, _rotation_val: float, tint: Color, is_micro: bool = false) -> void:
	var pack := SpriteLoader.get_fx_pack(fx_id)
	if pack.is_empty():
		return

	if _active_fx_sprites.size() >= MAX_FX_BILLBOARDS:
		if is_micro:
			return
		var oldest: Dictionary = _active_fx_sprites.pop_front()
		if is_instance_valid(oldest.get("node", null)):
			(oldest["node"] as Node).queue_free()

	var frames: SpriteFrames = pack["frames"]
	var fcount := frames.get_frame_count("play")
	if fcount <= 0:
		return
	var fps := maxf(8.0, frames.get_animation_speed("play"))
	var dur := float(fcount) / fps

	var cell_sz: Vector2 = pack["cell_size"]
	var h_m := clampf((cell_sz.y * scale_val) / 74.0, 0.48, 4.6)
	var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))

	var mi := MeshInstance3D.new()
	mi.mesh = StageCoords.make_standing_quad(w_m, h_m)
	mi.position = StageCoords.to_3d(pos, 0.06 if is_micro else 0.02)
	mi.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	var clamped_tint := Color(
		clampf(tint.r, 0.0, 1.25),
		clampf(tint.g, 0.0, 1.25),
		clampf(tint.b, 0.0, 1.25),
		clampf(tint.a, 0.0, 0.92)
	)
	mat.set_shader_parameter("modulate_color", clamped_tint)
	mat.set_shader_parameter("outline_width", 0.0)
	mat.set_shader_parameter("self_illum", 0.72)
	_set_fx_frame_uv(mat, frames, 0)
	mi.material_override = mat
	_fx_billboards_root.add_child(mi)

	_active_fx_sprites.append({
		"node": mi,
		"mat": mat,
		"frames": frames,
		"fps": fps,
		"count": fcount,
		"elapsed": 0.0,
		"dur": dur,
	})

	if not is_micro and scale_val >= 1.25:
		_spawn_flash_light(pos, tint, clampf(scale_val * 1.1, 1.2, 3.0), 6.8, minf(0.34, dur))
	if fx_id == "pfx_dash_burst":
		_spawn_shockwave(pos, 0.16, 0.014, 0.24)


func spawn_sparks_3d(pos: Vector2, color: Color, count: int, _speed: float) -> void:
	var scale_f := clampf(float(count) / 8.0, 0.45, 1.25)
	var amt_ratio := clampf(float(count) / 14.0, 0.22, 1.0)
	_emit_gpu_burst(pos, color, scale_f, amt_ratio)


# ================= 帧推进与弹道/黑洞同步 =================

func tick(delta: float, player_pos_2d: Vector2, projectiles: Array, black_holes: Array) -> void:
	_time += delta
	if _mythic_director_cd > 0.0:
		_mythic_director_cd = maxf(0.0, _mythic_director_cd - delta)
	if _mythic_dim_timer > 0.0:
		_mythic_dim_timer = maxf(0.0, _mythic_dim_timer - delta)

	if _weather_particles != null:
		_weather_particles.position = StageCoords.to_3d(player_pos_2d, 5.5)

	_tick_slashes(delta)
	_tick_beams(delta)
	_tick_scars(delta)
	_tick_fx_sprites(delta)
	_tick_flash_lights(delta)
	_tick_shockwaves(delta)
	_sync_projectiles_3d(projectiles)
	_sync_black_hole_pillars(delta, black_holes)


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

	# 优先写入场内活跃的暗影黑洞引力透镜扭曲
	for bh in black_holes:
		if centers.size() >= 4:
			break
		var bh_pos: Vector2 = bh["pos"]
		var spos: Vector2 = stage.call("project_2d_to_screen", bh_pos, 0.35)
		var uv := spos / vp_sz
		var life_fade := clampf(float(bh["life"]) / 0.5, 0.0, 1.0)
		centers.append(Vector4(uv.x, uv.y, 0.19, 0.06))
		params.append(Vector4(0.032 * life_fade, 0.0045 * life_fade, 1.0, 1.0))

	# 填入瞬态爆破冲击波
	for sw in _shockwaves:
		if centers.size() >= 4:
			break
		var spos: Vector2 = stage.call("project_2d_to_screen", sw["pos"], 0.3)
		var uv := spos / vp_sz
		var t := 1.0 - clampf(float(sw["life"]) / float(sw["max_life"]), 0.0, 1.0)
		var fade := 1.0 - smoothstep(0.25, 1.0, t)
		var rad := lerpf(0.02, float(sw["max_rad"]), ease(t, 0.45))
		centers.append(Vector4(uv.x, uv.y, rad, 0.045))
		params.append(Vector4(float(sw["strength"]) * fade, 0.0038 * fade, 1.0, 0.0))

	while centers.size() < 4:
		centers.append(Vector4.ZERO)
		params.append(Vector4.ZERO)

	post_mat.set_shader_parameter("wave_centers", centers)
	post_mat.set_shader_parameter("wave_params", params)

	if _mythic_dim_timer > 0.0:
		var ratio := clampf(_mythic_dim_timer / _mythic_dim_max, 0.0, 1.0)
		var spot_spos: Vector2 = stage.call("project_2d_to_screen", _mythic_focus_pos2d, 0.6)
		post_mat.set_shader_parameter("mythic_dim", sin(ratio * PI) * 0.54)
		post_mat.set_shader_parameter("spotlight_uv", spot_spos / vp_sz)
		post_mat.set_shader_parameter("mythic_tint", _mythic_tint)
	else:
		post_mat.set_shader_parameter("mythic_dim", 0.0)


# ================= 内部特效构造与推进 =================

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
		var y_h := 0.58 if p.is_enemy else 0.72
		node.position = StageCoords.to_3d(p.position, y_h)
		if p.velocity.length_squared() > 1.0:
			var d3 := Vector3(p.velocity.x, 0.0, p.velocity.y).normalized()
			node.rotation.y = atan2(d3.x, d3.z)

		if not p.is_enemy and light_idx < _proj_lights.size():
			var lt := _proj_lights[light_idx]
			lt.visible = true
			lt.position = node.position + Vector3(0.0, 0.25, 0.0)
			var fcol := DataDB.get_faction_color(p.faction)
			lt.light_color = fcol.lerp(Color.WHITE, 0.35)
			lt.light_energy = 1.65 if p.is_crit else 1.15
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
		# 敌方弹幕：暗色反差外环 + 高亮穿透内芯 (no_depth_test 永不被华丽特效遮挡)
		var halo := MeshInstance3D.new()
		var hm := SphereMesh.new()
		var r_m := maxf(0.24, StageCoords.len_3d(p.radius * 1.45))
		hm.radius = r_m
		hm.height = r_m * 2.0
		hm.radial_segments = 12
		hm.rings = 6
		halo.mesh = hm
		halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var hmat := StandardMaterial3D.new()
		hmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		hmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hmat.no_depth_test = true
		hmat.render_priority = 24
		hmat.albedo_color = Color(0.03, 0.01, 0.05, 0.78)
		halo.material_override = hmat
		holder.add_child(halo)

		var core := MeshInstance3D.new()
		var cm := SphereMesh.new()
		cm.radius = r_m * 0.68
		cm.height = r_m * 1.36
		cm.radial_segments = 12
		cm.rings = 6
		core.mesh = cm
		core.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var cmat := StandardMaterial3D.new()
		cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		cmat.no_depth_test = true
		cmat.render_priority = 25
		cmat.albedo_color = Color(maxf(1.6, p.color.r * 1.5), p.color.g * 1.2, p.color.b * 1.3, 1.0)
		core.material_override = cmat
		holder.add_child(core)
	else:
		# 玩家法术弹道：前尖后收流线型彗星光枪 (tapered_trail 模式消除矩形色块感)
		var fcol := DataDB.get_faction_color(p.faction)
		var sc := 1.35 if p.tags.has("mythic") else (1.15 if p.tags.has("awakened") else 0.95)

		var wake := MeshInstance3D.new()
		wake.mesh = StageCoords.make_ground_quad(0.62 * sc, 2.35 * sc)
		wake.position = Vector3(0.0, 0.0, -0.55 * sc)
		wake.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var wmat := ShaderMaterial.new()
		wmat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
		wmat.set_shader_parameter("tapered_trail", true)
		wmat.set_shader_parameter("primary_color", fcol * 1.35)
		wmat.set_shader_parameter("core_color", fcol.lerp(Color.WHITE, 0.78) * 1.95)
		wmat.set_shader_parameter("intensity", 1.35)
		wake.material_override = wmat
		holder.add_child(wake)

		# 垂直交叉片让侧面/正面任意角度均呈饱满立体光梭
		var wake_v := MeshInstance3D.new()
		wake_v.mesh = StageCoords.make_ground_quad(0.52 * sc, 2.15 * sc)
		wake_v.position = Vector3(0.0, 0.0, -0.50 * sc)
		wake_v.rotation.z = PI * 0.5
		wake_v.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		wake_v.material_override = wmat
		holder.add_child(wake_v)

	return {"node": holder}


func _sync_black_hole_pillars(delta: float, black_holes: Array) -> void:
	for bh in black_holes:
		if not bh.has("vfx3d_spawned"):
			bh["vfx3d_spawned"] = true
			var bpos: Vector2 = bh["pos"]
			var brad := StageCoords.len_3d(float(bh["radius"]))
			_spawn_ground_disc(bpos, brad * 1.1, Color(0.95, 0.18, 1.65), Color(2.1, 0.95, 2.5), float(bh["life"]), -3.2, false)
			_spawn_vertical_pillar(bpos, 1.15, 7.5, Color(0.85, 0.18, 1.55), Color(1.9, 0.95, 2.4), minf(1.8, float(bh["life"])))
	var _unused := delta


func _spawn_3d_slash(
	pos_2d: Vector2,
	dir_2d: Vector2,
	radius_m: float,
	roll_rad: float,
	core_col: Color,
	edge_col: Color,
	dur: float
) -> void:
	var pivot := Node3D.new()
	pivot.position = StageCoords.to_3d(pos_2d, 0.78)
	pivot.rotation = Vector3(roll_rad, StageCoords.dir_to_yaw(dir_2d), 0.0)
	pivot.scale = Vector3.ONE * radius_m

	var mi := MeshInstance3D.new()
	mi.mesh = _slash_crescent_mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(SLASH_SHADER_PATH)
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("edge_color", edge_col)
	mat.set_shader_parameter("progress", 0.0)
	mi.material_override = mat
	pivot.add_child(mi)
	_slashes_root.add_child(pivot)

	_active_slashes.append({
		"node": pivot,
		"mat": mat,
		"elapsed": 0.0,
		"dur": dur,
	})


func _spawn_vertical_pillar(
	pos_2d: Vector2,
	radius_m: float,
	height_m: float,
	primary_col: Color,
	core_col: Color,
	dur: float
) -> void:
	var cyl := CylinderMesh.new()
	cyl.top_radius = radius_m * 0.72
	cyl.bottom_radius = radius_m
	cyl.height = height_m
	cyl.radial_segments = 20
	cyl.cap_top = false
	cyl.cap_bottom = false

	var mi := MeshInstance3D.new()
	mi.mesh = cyl
	mi.position = StageCoords.to_3d(pos_2d, height_m * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
	mat.set_shader_parameter("radial_disc", false)
	mat.set_shader_parameter("primary_color", primary_col)
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("intensity", 1.85)
	mat.set_shader_parameter("dissolve", 0.0)
	mi.material_override = mat
	_beams_root.add_child(mi)

	_active_beams.append({
		"node": mi,
		"mat": mat,
		"base_r": radius_m,
		"elapsed": 0.0,
		"dur": dur,
	})

	_spawn_ground_disc(pos_2d, radius_m * 1.85, primary_col, core_col, dur * 1.65, 2.2, true)
	_spawn_flash_light(pos_2d, primary_col, 3.6, 10.5, dur * 0.85)


func _spawn_ice_spike_cluster(center_2d: Vector2, dir_2d: Vector2) -> void:
	var ice_mat := StandardMaterial3D.new()
	ice_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	ice_mat.albedo_color = Color(0.58, 0.92, 1.0, 0.88)
	ice_mat.emission_enabled = true
	ice_mat.emission = Color(0.45, 1.25, 1.85)
	ice_mat.roughness = 0.15

	var holder := Node3D.new()
	holder.position = StageCoords.to_3d(center_2d, 0.0)
	_beams_root.add_child(holder)

	for i in range(7):
		var ang := float(i) * (TAU / 7.0) + dir_2d.angle()
		var dist := 0.35 + float(i % 3) * 0.72
		var cone := CylinderMesh.new()
		cone.top_radius = 0.03
		cone.bottom_radius = 0.36
		cone.height = 1.95 + float(i % 2) * 0.65
		cone.radial_segments = 6
		var sp := MeshInstance3D.new()
		sp.mesh = cone
		sp.position = Vector3(cos(ang) * dist, cone.height * 0.45, sin(ang) * dist)
		sp.rotation = Vector3(sin(ang) * 0.24, ang, -cos(ang) * 0.24)
		sp.material_override = ice_mat
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		holder.add_child(sp)

	_active_beams.append({
		"node": holder,
		"mat": null,
		"base_r": 1.0,
		"elapsed": 0.0,
		"dur": 0.68,
	})
	_spawn_flash_light(center_2d, Color(0.55, 0.9, 1.0), 3.0, 9.0, 0.45)


func _spawn_ground_disc(
	pos_2d: Vector2,
	radius_m: float,
	primary_col: Color,
	core_col: Color,
	dur: float,
	spin_speed: float,
	is_scar: bool
) -> void:
	if is_scar and _active_scars.size() >= MAX_GROUND_SCARS:
		var oldest: Dictionary = _active_scars.pop_front()
		if is_instance_valid(oldest.get("node", null)):
			(oldest["node"] as Node).queue_free()

	var mi := MeshInstance3D.new()
	var d_m := maxf(0.8, radius_m * 2.0)
	mi.mesh = StageCoords.make_ground_quad(d_m, d_m)
	mi.position = StageCoords.to_3d(pos_2d, 0.018 if is_scar else 0.032)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
	mat.set_shader_parameter("radial_disc", true)
	mat.set_shader_parameter("primary_color", primary_col)
	mat.set_shader_parameter("core_color", core_col)
	mat.set_shader_parameter("intensity", 0.52 if is_scar else 0.78)
	mat.set_shader_parameter("dissolve", 0.0)
	mi.material_override = mat
	_scars_root.add_child(mi)

	_active_scars.append({
		"node": mi,
		"mat": mat,
		"spin": spin_speed,
		"elapsed": 0.0,
		"dur": dur,
	})


func _trigger_mythic_spotlight(focus_pos_2d: Vector2, tint: Color) -> void:
	if _mythic_director_cd > 0.0:
		return
	_mythic_director_cd = MYTHIC_DIRECTOR_CD
	_mythic_dim_timer = _mythic_dim_max
	_mythic_focus_pos2d = focus_pos_2d
	_mythic_tint = tint
	mythic_camera_punch_requested.emit(-2.4)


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
			lt.light_color = Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0))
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
		pm.color = Color(maxf(1.1, col.r * 1.35), maxf(0.95, col.g * 1.25), maxf(0.95, col.b * 1.35), 0.92)
		pm.initial_velocity_min = 2.8 * scale_mult
		pm.initial_velocity_max = 7.2 * scale_mult
	gp.restart()
	gp.emitting = true


func _tick_slashes(delta: float) -> void:
	for i in range(_active_slashes.size() - 1, -1, -1):
		var s := _active_slashes[i]
		s["elapsed"] = float(s["elapsed"]) + delta
		var t := float(s["elapsed"]) / maxf(0.05, float(s["dur"]))
		var node: Node3D = s["node"]
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_slashes.remove_at(i)
			continue
		(s["mat"] as ShaderMaterial).set_shader_parameter("progress", t)


func _tick_beams(delta: float) -> void:
	for i in range(_active_beams.size() - 1, -1, -1):
		var b := _active_beams[i]
		b["elapsed"] = float(b["elapsed"]) + delta
		var t := float(b["elapsed"]) / maxf(0.05, float(b["dur"]))
		var node: Node3D = b["node"]
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_beams.remove_at(i)
			continue
		if b["mat"] != null:
			(b["mat"] as ShaderMaterial).set_shader_parameter("dissolve", smoothstep(0.35, 1.0, t))
			var w_scale := 1.0 + 0.35 * sin(t * PI)
			node.scale = Vector3(w_scale, 1.0, w_scale)
		else:
			var pop := sin(minf(1.0, t * 3.5) * PI * 0.5) * (1.0 - smoothstep(0.68, 1.0, t))
			node.scale = Vector3(1.0, maxf(0.02, pop), 1.0)


func _tick_scars(delta: float) -> void:
	for i in range(_active_scars.size() - 1, -1, -1):
		var sc := _active_scars[i]
		sc["elapsed"] = float(sc["elapsed"]) + delta
		var t := float(sc["elapsed"]) / maxf(0.05, float(sc["dur"]))
		var node: Node3D = sc["node"]
		if t >= 1.0 or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_scars.remove_at(i)
			continue
		node.rotation.y += float(sc["spin"]) * delta
		(sc["mat"] as ShaderMaterial).set_shader_parameter("dissolve", smoothstep(0.30, 1.0, t))


func _tick_fx_sprites(delta: float) -> void:
	for i in range(_active_fx_sprites.size() - 1, -1, -1):
		var fx := _active_fx_sprites[i]
		fx["elapsed"] = float(fx["elapsed"]) + delta
		var node: Node3D = fx["node"]
		if float(fx["elapsed"]) >= float(fx["dur"]) or not is_instance_valid(node):
			if is_instance_valid(node):
				node.queue_free()
			_active_fx_sprites.remove_at(i)
			continue
		var idx := mini(int(floor(float(fx["elapsed"]) * float(fx["fps"]))), int(fx["count"]) - 1)
		_set_fx_frame_uv(fx["mat"], fx["frames"], idx)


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


func _set_fx_frame_uv(mat: ShaderMaterial, frames: SpriteFrames, idx: int) -> void:
	var ftex := frames.get_frame_texture("play", idx)
	if ftex is AtlasTexture:
		var at: AtlasTexture = ftex
		if at.atlas == null:
			return
		var asz := Vector2(at.atlas.get_size())
		mat.set_shader_parameter("sprite_tex", at.atlas)
		mat.set_shader_parameter("uv_offset", at.region.position / asz)
		mat.set_shader_parameter("uv_scale", at.region.size / asz)
	elif ftex != null:
		mat.set_shader_parameter("sprite_tex", ftex)
		mat.set_shader_parameter("uv_offset", Vector2.ZERO)
		mat.set_shader_parameter("uv_scale", Vector2.ONE)


# ================= 网格与对象池初始化 =================

func _build_crescent_slash_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var span := deg_to_rad(158.0)
	var r_in := 0.38
	var r_out := 1.0
	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := -span * 0.5 + u0 * span
		var a1 := -span * 0.5 + u1 * span

		var p0_in := Vector3(sin(a0) * r_in, 0.0, cos(a0) * r_in)
		var p0_out := Vector3(sin(a0) * r_out, 0.0, cos(a0) * r_out)
		var p1_in := Vector3(sin(a1) * r_in, 0.0, cos(a1) * r_in)
		var p1_out := Vector3(sin(a1) * r_out, 0.0, cos(a1) * r_out)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0_in)
		st.set_uv(Vector2(u0, 1.0))
		st.add_vertex(p0_out)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p1_out)

		st.set_uv(Vector2(u0, 0.0))
		st.add_vertex(p0_in)
		st.set_uv(Vector2(u1, 1.0))
		st.add_vertex(p1_out)
		st.set_uv(Vector2(u1, 0.0))
		st.add_vertex(p1_in)
	return st.commit()


func _make_soft_particle_curve() -> CurveTexture:
	var curve := Curve.new()
	curve.add_point(Vector2(0.0, 0.95))
	curve.add_point(Vector2(0.45, 0.72))
	curve.add_point(Vector2(1.0, 0.0))
	var ctex := CurveTexture.new()
	ctex.curve = curve
	return ctex


func _init_weather_particles() -> void:
	var soft_tex := SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
	var fade_curve := _make_soft_particle_curve()

	_weather_particles = GPUParticles3D.new()
	_weather_particles.amount = 110
	_weather_particles.lifetime = 4.2
	_weather_particles.preprocess = 2.0
	_weather_particles.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(15.0, 4.0, 11.5)
	pm.gravity = Vector3(0.0, -1.2, 0.3)
	pm.scale_min = 0.14
	pm.scale_max = 0.28
	pm.scale_curve = fade_curve
	_weather_particles.process_material = pm

	var qm := QuadMesh.new()
	qm.size = Vector2(0.24, 0.24)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_tex
	qm.material = m
	_weather_particles.draw_pass_1 = qm
	_particles_root.add_child(_weather_particles)


func _init_burst_pool() -> void:
	var soft_tex := SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
	var fade_curve := _make_soft_particle_curve()

	var shared_quad := QuadMesh.new()
	shared_quad.size = Vector2(0.26, 0.26)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.billboard_keep_scale = true
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = soft_tex
	shared_quad.material = m

	for _i in range(MAX_BURST_EMITTERS):
		var gp := GPUParticles3D.new()
		gp.one_shot = true
		gp.explosiveness = 0.92
		gp.amount = 26
		gp.lifetime = 0.38
		gp.emitting = false
		gp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var pm := ParticleProcessMaterial.new()
		pm.direction = Vector3(0.0, 1.0, 0.0)
		pm.spread = 82.0
		pm.initial_velocity_min = 3.0
		pm.initial_velocity_max = 7.4
		pm.gravity = Vector3(0.0, -13.5, 0.0)
		pm.damping_min = 3.5
		pm.damping_max = 6.5
		pm.scale_min = 0.50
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
		plt.omni_range = 4.6
		plt.omni_attenuation = 1.4
		_lights_root.add_child(plt)
		_proj_lights.append(plt)
