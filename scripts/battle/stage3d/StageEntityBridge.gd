class_name StageEntityBridge
extends Node3D

## 3D 舞台实体桥接渲染器
## 职责：将 PlayerActor（实时像素 3渲2 + 360°朝向 + 倾斜星轨印记 + Fresnel 圣盾 + 3D 残影）、
## EnemyActor/Boss（立牌投影 + 血条 + 置顶红圈预警）、暗影地砖、圣坛宝箱、可破坏遗物与灵珠 MultiMesh 实时同步到 3D 空间。

const BILLBOARD_SHADER_PATH := "res://assets/shaders/hd2d_billboard_sprite.gdshader"
const SHIELD_SHADER_PATH := "res://assets/shaders/fresnel_aegis_shield.gdshader"
const BEAM_SHADER_PATH := "res://assets/shaders/mythic_beam_3d.gdshader"
const MAX_ORB_INSTANCES := 256

var _player_root: Node3D
var _hero_quad: MeshInstance3D
var _hero_mat: ShaderMaterial
var _hero_light: OmniLight3D
var _hero_foot_ring: MeshInstance3D
var _shield_sphere: MeshInstance3D
var _shield_mat: ShaderMaterial
var _orbit_pivot: Node3D
var _orbit_nodes: Array[MeshInstance3D] = []
var _dash_pip_fills: Array[MeshInstance3D] = []

var _bound_player: PlayerActor = null
var _paper_flip_x: float = 1.0
var _step_phase: float = 0.0
var _last_orbit_sig: String = ""
var _shield_pulse: float = 0.0
var _time: float = 0.0

var _enemies_root: Node3D
var _props_root: Node3D
var _fields_root: Node3D
var _telegraphs_root: Node3D

var _enemy_views: Dictionary = {}
var _prop_views: Dictionary = {}
var _field_views: Dictionary = {}

var _orb_multimesh: MultiMeshInstance3D
var _telegraph_pool: Array[MeshInstance3D] = []


func _ready() -> void:
	_build_containers()
	_build_player_assembly()
	_build_orb_multimesh()
	EventBus.shield_absorbed_hit.connect(_on_shield_hit)


func _build_containers() -> void:
	_fields_root = Node3D.new()
	add_child(_fields_root)
	_telegraphs_root = Node3D.new()
	add_child(_telegraphs_root)
	_props_root = Node3D.new()
	add_child(_props_root)
	_enemies_root = Node3D.new()
	add_child(_enemies_root)
	_player_root = Node3D.new()
	add_child(_player_root)


func _build_player_assembly() -> void:
	_hero_quad = MeshInstance3D.new()
	_hero_quad.mesh = StageCoords.make_standing_quad(1.72, 1.72)
	_hero_quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	_hero_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	_hero_mat = ShaderMaterial.new()
	_hero_mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	_hero_mat.set_shader_parameter("outline_width", 1.05)
	_hero_mat.set_shader_parameter("self_illum", 0.42)
	_hero_quad.material_override = _hero_mat
	_player_root.add_child(_hero_quad)

	_hero_light = OmniLight3D.new()
	_hero_light.position = Vector3(0.0, 1.15, 0.45)
	_hero_light.omni_range = 5.8
	_hero_light.light_energy = 0.88
	_hero_light.shadow_enabled = false
	_player_root.add_child(_hero_light)

	# 脚底极简 360° 指向罗盘圈（带锐利剑芒指针，内部完全通透零遮挡）
	_hero_foot_ring = MeshInstance3D.new()
	_hero_foot_ring.mesh = StageCoords.make_ground_quad(1.38, 1.38)
	_hero_foot_ring.position = Vector3(0.0, 0.026, 0.0)
	_hero_foot_ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var ring_mat := ShaderMaterial.new()
	ring_mat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
	ring_mat.set_shader_parameter("compass_ring", true)
	ring_mat.set_shader_parameter("intensity", 1.05)
	_hero_foot_ring.material_override = ring_mat
	_player_root.add_child(_hero_foot_ring)

	# 瞬态受击挡伤圣盾波纹（平时完全隐藏不罩住小人，仅格挡瞬间闪现 0.26s）
	_shield_sphere = MeshInstance3D.new()
	var sph := SphereMesh.new()
	sph.radius = 0.68
	sph.height = 1.36
	sph.radial_segments = 24
	sph.rings = 14
	_shield_sphere.mesh = sph
	_shield_sphere.position = Vector3(0.0, 0.68, 0.08)
	_shield_sphere.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_shield_mat = ShaderMaterial.new()
	_shield_mat.shader = SpriteLoader.get_shader(SHIELD_SHADER_PATH)
	_shield_mat.set_shader_parameter("shield_color", Color(1.0, 0.84, 0.36, 0.55))
	_shield_sphere.material_override = _shield_mat
	_shield_sphere.visible = false
	_player_root.add_child(_shield_sphere)

	# 外扩压低的星轨环绕法术印记（贴近地面外围旋转，绝不遮挡角色面部与披风）
	_orbit_pivot = Node3D.new()
	_orbit_pivot.position = Vector3(0.0, 0.22, 0.0)
	_orbit_pivot.rotation_degrees = Vector3(10.0, 0.0, -6.0)
	_player_root.add_child(_orbit_pivot)

	# 脚前双格精巧冲刺充能条
	for i in range(2):
		var x_off := -0.17 + float(i) * 0.34
		var bg_box := MeshInstance3D.new()
		var bmesh := BoxMesh.new()
		bmesh.size = Vector3(0.28, 0.016, 0.07)
		bg_box.mesh = bmesh
		bg_box.position = Vector3(x_off, 0.035, 0.54)
		bg_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bmat := StandardMaterial3D.new()
		bmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		bmat.albedo_color = Color(0.05, 0.08, 0.14, 0.9)
		bg_box.material_override = bmat
		_player_root.add_child(bg_box)

		var fill_box := MeshInstance3D.new()
		var fmesh := BoxMesh.new()
		fmesh.size = Vector3(0.25, 0.024, 0.05)
		fill_box.mesh = fmesh
		fill_box.position = Vector3(x_off, 0.045, 0.54)
		fill_box.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var fmat := StandardMaterial3D.new()
		fmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fmat.albedo_color = Color(0.55, 1.45, 1.95, 1.0)
		fill_box.material_override = fmat
		_player_root.add_child(fill_box)
		_dash_pip_fills.append(fill_box)

	_player_root.visible = false


func _build_orb_multimesh() -> void:
	_orb_multimesh = MultiMeshInstance3D.new()
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = MAX_ORB_INSTANCES
	mm.visible_instance_count = 0

	var prism := SphereMesh.new()
	prism.radius = 0.17
	prism.height = 0.38
	prism.radial_segments = 8
	prism.rings = 4
	mm.mesh = prism

	var omat := StandardMaterial3D.new()
	omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	omat.albedo_color = Color(1.85, 1.48, 0.45, 1.0)
	_orb_multimesh.multimesh = mm
	_orb_multimesh.material_override = omat
	_orb_multimesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_orb_multimesh)


func clear_all() -> void:
	_bound_player = null
	_paper_flip_x = 1.0
	_step_phase = 0.0
	_last_orbit_sig = ""
	_shield_pulse = 0.0
	_player_root.visible = false

	for d in [_enemy_views, _prop_views, _field_views]:
		for k in d.keys():
			var node: Node = d[k].get("node", null)
			if is_instance_valid(node):
				node.queue_free()
		d.clear()

	for tm in _telegraph_pool:
		if is_instance_valid(tm):
			tm.visible = false

	if _orb_multimesh and _orb_multimesh.multimesh:
		_orb_multimesh.multimesh.visible_instance_count = 0


func _on_shield_hit(_absorbed: float, _pos: Vector2) -> void:
	_shield_pulse = 1.0


func sync_frame(
	delta: float,
	player: PlayerActor,
	enemies: Array,
	ground_fields: Array,
	interactables: Array,
	destructibles: Array,
	orbs: Array
) -> void:
	_time += delta
	if _shield_pulse > 0.0:
		_shield_pulse = maxf(0.0, _shield_pulse - delta * 3.8)

	_sync_player(delta, player)
	_sync_enemies_and_telegraphs(enemies)
	_sync_ground_fields(ground_fields)
	_sync_props(interactables, destructibles)
	_sync_orbs(orbs)


func _sync_player(delta: float, player: PlayerActor) -> void:
	if player == null or not is_instance_valid(player):
		_player_root.visible = false
		return

	_player_root.visible = true
	if _bound_player != player:
		_bound_player = player
		_paper_flip_x = -1.0 if player.facing_left else 1.0

	var fcol := Color.html(str(player.hero_data.get("color", "#f2c94c")))
	_player_root.position = StageCoords.to_3d(player.global_position, 0.0)

	# 脚底 360° 指向罗盘圈实时指向当前移动/索敌朝向 (visual_yaw)
	_hero_foot_ring.rotation.y = player.visual_yaw
	var ring_mat := _hero_foot_ring.material_override as ShaderMaterial
	if ring_mat:
		ring_mat.set_shader_parameter("primary_color", fcol * (1.35 if player.is_evolved else 1.05))
		ring_mat.set_shader_parameter("core_color", fcol.lerp(Color.WHITE, 0.65))

	_hero_light.light_color = fcol.lerp(Color.WHITE, 0.35)
	_hero_light.light_energy = 1.15 if player.is_evolved else 0.85

	var out_col := Color(fcol.r * 1.35, fcol.g * 1.35, fcol.b * 1.35, 0.96) if player.is_evolved else Color(fcol.r * 0.95, fcol.g * 0.95, fcol.b * 0.95, 0.90)
	_hero_mat.set_shader_parameter("outline_color", out_col)
	_hero_mat.set_shader_parameter("self_illum", 0.42)
	_hero_mat.set_shader_parameter("hit_flash", 1.0 if player.hit_flash_timer > 0.0 else 0.0)

	var mod_col := Color.WHITE
	if player.is_dashing:
		mod_col = Color(1.18, 1.22, 1.35, 1.0)
	elif player.invuln_timer > 0.0:
		var blink := 0.55 if int(Time.get_ticks_msec() / 60) % 2 == 0 else 1.0
		mod_col = Color(1.0, 1.0, 1.0, blink)
	_hero_mat.set_shader_parameter("modulate_color", mod_col)

	# Paper-3D 灵动立牌动态：0.09s 干脆立体翻折 + 8 向移动微倾 + 步伐弹性 + 精确靴底贴地补偿
	var target_flip := -1.0 if player.facing_left else 1.0
	_paper_flip_x = move_toward(_paper_flip_x, target_flip, delta * 22.0)
	var flip_hop := (1.0 - absf(_paper_flip_x)) * 0.14

	var moving := player._move_vec.length_squared() > 0.02
	if moving and not player.is_dashing:
		_step_phase += delta * 14.0
	else:
		_step_phase = move_toward(_step_phase, 0.0, delta * 10.0)

	var base_sc := 1.08 if player.is_evolved else 1.0
	var aspect := _apply_sprite2d_frame_to_mat(_hero_mat, player.sprite, false)
	var squash_y := 1.0
	var stretch_x := 1.0
	if player.is_dashing:
		squash_y = 0.86
		stretch_x = 1.14
	elif moving:
		var b := sin(_step_phase) * 0.042
		squash_y = 1.0 + b
		stretch_x = 1.0 - b * 0.5

	var flip_abs := maxf(0.12, absf(_paper_flip_x))
	var signed_x := (-1.0 if _paper_flip_x < 0.0 else 1.0) * flip_abs * base_sc * aspect * stretch_x
	var final_h := base_sc * squash_y
	_hero_quad.scale = Vector3(signed_x, final_h, base_sc)

	# 补偿 Duelyst 画格底部约 15% 透明留白，使像素靴底严丝合缝踩在地面圆心 y=0
	var foot_pad_ratio := 0.15
	_hero_quad.position = Vector3(0.0, -1.72 * final_h * foot_pad_ratio + flip_hop, 0.0)

	var bank_z := clampf(-player._move_vec.x * 0.095, -0.11, 0.11)
	var depth_tilt_x := clampf(player._move_vec.y * 0.09, -0.10, 0.10)
	if player.is_dashing:
		bank_z = clampf(-player.dash_dir.x * 0.18, -0.20, 0.20)
		depth_tilt_x = clampf(player.dash_dir.y * 0.15, -0.16, 0.16)
	_hero_quad.rotation = Vector3(StageCoords.BILLBOARD_TILT_RAD + depth_tilt_x, 0.0, bank_z)

	# 圣盾球仅在受击格挡瞬间 (_shield_pulse > 0.02) 闪现一次波纹，平时完全隐藏不罩住小人
	_shield_sphere.visible = _shield_pulse > 0.02 and not player.is_dead
	if _shield_sphere.visible:
		_shield_sphere.rotation.y = _time * 1.4
		_shield_mat.set_shader_parameter("pulse_boost", _shield_pulse * 0.85)

	# 外扩压低的环绕法术印记
	_sync_orbit_runes_3d(player)

	# 脚前双格冲刺充能条
	for i in range(_dash_pip_fills.size()):
		var fb := _dash_pip_fills[i]
		if i < player.dash_charges:
			fb.visible = true
			fb.scale.x = 1.0
		elif i == player.dash_charges:
			var ratio := player.get_dash_recharge_ratio()
			fb.visible = ratio > 0.02
			fb.scale.x = maxf(0.05, ratio)
		else:
			fb.visible = false


func _sync_orbit_runes_3d(player: PlayerActor) -> void:
	var sig := GameState.inventory.build_signature()
	if sig != _last_orbit_sig:
		_last_orbit_sig = sig
		for n in _orbit_nodes:
			if is_instance_valid(n):
				n.queue_free()
		_orbit_nodes.clear()

		for slot in GameState.spell_slots:
			var sp := DataDB.get_spell(slot.id)
			var tex := SpriteLoader.get_texture(str(sp.get("icon", "")))
			var fcol := DataDB.get_faction_color(str(sp.get("faction", "lyonar")))
			var mi := MeshInstance3D.new()
			var sz := 0.22 + float(slot.tier - 1) * 0.03
			var qm := QuadMesh.new()
			qm.size = Vector2(sz, sz)
			mi.mesh = qm
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			var mat := StandardMaterial3D.new()
			mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
			mat.billboard_keep_scale = true
			mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
			mat.albedo_texture = tex
			var glow := 1.35 if slot.tier >= 5 else (1.18 if slot.tier >= 4 else 1.0)
			mat.albedo_color = Color(glow, glow, glow, 0.78)
			mi.material_override = mat
			mi.set_meta("fcol", fcol)
			_orbit_pivot.add_child(mi)
			_orbit_nodes.append(mi)

	var count := _orbit_nodes.size()
	if count == 0:
		return
	var r_orbit := 1.06
	for i in range(count):
		var node := _orbit_nodes[i]
		if not is_instance_valid(node):
			continue
		var ang := player._orbit_time + float(i) * (TAU / float(count))
		node.position = Vector3(cos(ang) * r_orbit, sin(ang * 2.0) * 0.04, sin(ang) * r_orbit)


func _sync_enemies_and_telegraphs(enemies: Array) -> void:
	var seen: Dictionary = {}
	var tele_idx := 0

	for e_raw in enemies:
		if not is_instance_valid(e_raw):
			continue
		var e: EnemyActor = e_raw
		var iid := e.get_instance_id()
		seen[iid] = true

		if not _enemy_views.has(iid):
			_enemy_views[iid] = _create_enemy_view(e)
		var v: Dictionary = _enemy_views[iid]
		var holder: Node3D = v["node"]
		holder.position = StageCoords.to_3d(e.global_position, 0.0)

		var mat: ShaderMaterial = v["mat"]
		var quad_mi: MeshInstance3D = v["quad"]
		var flip := e.sprite.flip_h if e.sprite != null else false
		var aspect := _apply_sprite2d_frame_to_mat(mat, e.sprite, flip)
		quad_mi.scale = Vector3(aspect, 1.0, 1.0)

		var mod := Color.WHITE
		if e.frozen_timer > 0.0:
			mod = Color(0.62, 1.32, 1.95, 1.0)
		elif e.chill_stacks > 0:
			mod = Color(0.75, 0.98, 1.32, 1.0)
		if e.is_dead:
			mod.a = clampf(e._death_timer / 0.42, 0.0, 1.0)
		mat.set_shader_parameter("modulate_color", mod)
		mat.set_shader_parameter("hit_flash", 1.0 if e.hit_flash_timer > 0.0 else 0.0)

		var hp_bg: MeshInstance3D = v["hp_bg"]
		var hp_fill: MeshInstance3D = v["hp_fill"]
		var show_hp := (not e.is_dead) and (e.hp < e.max_hp or e.is_elite) and not e.is_boss
		hp_bg.visible = show_hp
		hp_fill.visible = show_hp
		if show_hp:
			var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
			hp_fill.scale.x = maxf(0.02, ratio)

		if not e.is_dead and e._behavior_impl != null:
			var specs := e._behavior_impl.get_telegraph_specs(e)
			for ts in specs:
				_render_telegraph_3d(tele_idx, ts)
				tele_idx += 1

	for iid in _enemy_views.keys():
		if not seen.has(iid):
			var old_n: Node = _enemy_views[iid].get("node", null)
			if is_instance_valid(old_n):
				old_n.queue_free()
			_enemy_views.erase(iid)

	for k in range(tele_idx, _telegraph_pool.size()):
		if is_instance_valid(_telegraph_pool[k]):
			_telegraph_pool[k].visible = false


func _create_enemy_view(e: EnemyActor) -> Dictionary:
	var holder := Node3D.new()
	_enemies_root.add_child(holder)

	var base_h := 2.55 if e.is_boss else (1.76 if e.is_elite else 1.34)
	var quad := MeshInstance3D.new()
	quad.mesh = StageCoords.make_standing_quad(base_h, base_h)
	quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	var out_col := (
		Color(1.65, 0.28, 0.42, 0.98) if e.is_boss
		else (Color(1.65, 0.65, 1.95, 0.98) if e.is_elite else Color(0.05, 0.04, 0.10, 0.92))
	)
	mat.set_shader_parameter("outline_color", out_col)
	mat.set_shader_parameter("outline_width", 1.35 if (e.is_boss or e.is_elite) else 1.0)
	mat.set_shader_parameter("self_illum", 0.52 if e.is_boss else 0.36)
	quad.material_override = mat
	holder.add_child(quad)

	if e.is_boss or e.is_elite:
		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, 1.4, 0.35)
		lt.light_color = Color("#ff4d6d") if e.behavior == "boss_zendo" else (Color("#56ccf2") if e.is_boss else Color("#e07aff"))
		lt.light_energy = 2.2 if e.is_boss else 1.2
		lt.omni_range = 7.0 if e.is_boss else 4.5
		lt.shadow_enabled = false
		holder.add_child(lt)

	# 精英光环底座
	if e.is_elite or e.is_boss:
		var er := MeshInstance3D.new()
		var rsz := StageCoords.len_3d(e.radius * 2.5)
		er.mesh = StageCoords.make_ground_quad(rsz, rsz)
		er.position = Vector3(0.0, 0.022, 0.0)
		er.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var emat := ShaderMaterial.new()
		emat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
		emat.set_shader_parameter("radial_disc", true)
		emat.set_shader_parameter("primary_color", out_col)
		emat.set_shader_parameter("core_color", Color.WHITE)
		emat.set_shader_parameter("intensity", 0.95)
		er.material_override = emat
		holder.add_child(er)

	# 3D 悬浮血条
	var bw := 1.05 if e.is_elite else 0.78
	var y_bar := base_h + 0.16
	var hp_bg := MeshInstance3D.new()
	var bg_m := QuadMesh.new()
	bg_m.size = Vector2(bw + 0.06, 0.11)
	hp_bg.mesh = bg_m
	hp_bg.position = Vector3(0.0, y_bar, 0.0)
	hp_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	bg_mat.albedo_color = Color(0.05, 0.05, 0.09, 0.92)
	hp_bg.material_override = bg_mat
	holder.add_child(hp_bg)

	var hp_fill := MeshInstance3D.new()
	var fl_m := QuadMesh.new()
	fl_m.size = Vector2(bw, 0.075)
	hp_fill.mesh = fl_m
	hp_fill.position = Vector3(0.0, y_bar, 0.02)
	hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fl_mat := StandardMaterial3D.new()
	fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl_mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	fl_mat.billboard_keep_scale = true
	fl_mat.albedo_color = Color("#e07aff") if e.is_elite else Color("#ff4757")
	hp_fill.material_override = fl_mat
	holder.add_child(hp_fill)

	return {"node": holder, "quad": quad, "mat": mat, "hp_bg": hp_bg, "hp_fill": hp_fill}


func _render_telegraph_3d(idx: int, spec: Dictionary) -> void:
	while _telegraph_pool.size() <= idx + 1:
		var tm := MeshInstance3D.new()
		tm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var tmat := StandardMaterial3D.new()
		tmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		tmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		tmat.no_depth_test = true
		tmat.render_priority = 22
		tm.material_override = tmat
		_telegraphs_root.add_child(tm)
		_telegraph_pool.append(tm)

	var kind := str(spec.get("kind", "circle"))
	var col: Color = spec.get("color", Color(2.0, 0.3, 0.35, 0.92))
	var mesh_node := _telegraph_pool[idx]
	mesh_node.visible = true
	var mat := mesh_node.material_override as StandardMaterial3D

	if kind == "dash_line":
		var p_from := StageCoords.to_3d(spec["from"], 0.05)
		var p_to := StageCoords.to_3d(spec["to"], 0.05)
		var diff := p_to - p_from
		var dist := maxf(0.1, diff.length())
		mesh_node.mesh = StageCoords.make_ground_quad(0.42, dist)
		mesh_node.position = (p_from + p_to) * 0.5
		mesh_node.rotation = Vector3(0.0, atan2(diff.x, diff.z), 0.0)
		mat.albedo_color = Color(col.r, col.g, col.b, 0.72)
	else:
		var rad_m := StageCoords.len_3d(float(spec.get("radius", 96.0)))
		var cyl := CylinderMesh.new()
		cyl.top_radius = rad_m
		cyl.bottom_radius = rad_m
		cyl.height = 0.03
		cyl.radial_segments = 28
		mesh_node.mesh = cyl
		mesh_node.position = StageCoords.to_3d(spec["pos"], 0.045)
		mesh_node.rotation = Vector3.ZERO
		var prog := float(spec.get("progress", 0.5))
		mat.albedo_color = Color(col.r, col.g, col.b, 0.28 + 0.42 * prog)


func _sync_ground_fields(ground_fields: Array) -> void:
	var seen: Dictionary = {}
	for f_raw in ground_fields:
		if not is_instance_valid(f_raw):
			continue
		var gf: GroundField = f_raw
		var iid := gf.get_instance_id()
		seen[iid] = true
		if not _field_views.has(iid):
			var mi := MeshInstance3D.new()
			var d_m := StageCoords.len_3d(gf.radius * 2.15)
			mi.mesh = StageCoords.make_ground_quad(d_m, d_m)
			mi.position = StageCoords.to_3d(gf.global_position, 0.024)
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var fmat := ShaderMaterial.new()
			fmat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
			fmat.set_shader_parameter("radial_disc", true)
			fmat.set_shader_parameter("primary_color", Color(1.15, 0.32, 1.75, 1.0))
			fmat.set_shader_parameter("core_color", Color(1.85, 0.85, 2.35, 1.0))
			fmat.set_shader_parameter("intensity", 1.25)
			mi.material_override = fmat
			_fields_root.add_child(mi)
			_field_views[iid] = {"node": mi, "mat": fmat}

		var entry: Dictionary = _field_views[iid]
		var n3: MeshInstance3D = entry["node"]
		n3.rotation.y = _time * 0.75
		var fade := clampf(gf.duration / GroundField.FADE_DURATION, 0.0, 1.0)
		(entry["mat"] as ShaderMaterial).set_shader_parameter("dissolve", 1.0 - fade)

	for iid in _field_views.keys():
		if not seen.has(iid):
			var old_n: Node = _field_views[iid].get("node", null)
			if is_instance_valid(old_n):
				old_n.queue_free()
			_field_views.erase(iid)


func _sync_props(interactables: Array, destructibles: Array) -> void:
	var seen: Dictionary = {}

	for it_raw in interactables:
		if not is_instance_valid(it_raw):
			continue
		var it: ArenaInteractable = it_raw
		if it.is_used:
			continue
		var iid := it.get_instance_id()
		seen[iid] = true
		if not _prop_views.has(iid):
			_prop_views[iid] = _create_interactable_view(it)
		var entry: Dictionary = _prop_views[iid]
		(entry["node"] as Node3D).position = StageCoords.to_3d(it.global_position, 0.0)
		var aspect := _apply_sprite2d_frame_to_mat(entry["mat"], it._sprite, false)
		if entry.has("quad"):
			(entry["quad"] as MeshInstance3D).scale = Vector3(aspect, 1.0, 1.0)
		if entry.has("ring"):
			(entry["ring"] as Node3D).rotation.y = _time * (2.6 if it.charge > 0.0 else 0.8)

	for d_raw in destructibles:
		if not is_instance_valid(d_raw):
			continue
		var d: ArenaDestructible = d_raw
		if d.is_broken:
			continue
		var iid := d.get_instance_id()
		seen[iid] = true
		if not _prop_views.has(iid):
			_prop_views[iid] = _create_destructible_view(d)
		var entry: Dictionary = _prop_views[iid]
		(entry["node"] as Node3D).position = StageCoords.to_3d(d.global_position, 0.0)

	for iid in _prop_views.keys():
		if not seen.has(iid):
			var old_n: Node = _prop_views[iid].get("node", null)
			if is_instance_valid(old_n):
				old_n.queue_free()
			_prop_views.erase(iid)


func _create_interactable_view(it: ArenaInteractable) -> Dictionary:
	var holder := Node3D.new()
	_props_root.add_child(holder)

	var meta := it.get_indicator_meta()
	var col: Color = meta.get("color", Color("#ffd166"))

	var ring := MeshInstance3D.new()
	var d_m := StageCoords.len_3d(it.radius * 2.1)
	ring.mesh = StageCoords.make_ground_quad(d_m, d_m)
	ring.position = Vector3(0.0, 0.03, 0.0)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rmat := ShaderMaterial.new()
	rmat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
	rmat.set_shader_parameter("radial_disc", true)
	rmat.set_shader_parameter("primary_color", col)
	rmat.set_shader_parameter("core_color", col.lerp(Color.WHITE, 0.5))
	rmat.set_shader_parameter("intensity", 1.25)
	ring.material_override = rmat
	holder.add_child(ring)

	var quad := MeshInstance3D.new()
	quad.mesh = StageCoords.make_standing_quad(1.12, 1.12)
	quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	mat.set_shader_parameter("outline_color", col)
	mat.set_shader_parameter("outline_width", 1.1)
	mat.set_shader_parameter("self_illum", 0.65)
	quad.material_override = mat
	holder.add_child(quad)

	var lt := OmniLight3D.new()
	lt.position = Vector3(0.0, 1.15, 0.2)
	lt.light_color = Color(clampf(col.r, 0.0, 1.0), clampf(col.g, 0.0, 1.0), clampf(col.b, 0.0, 1.0))
	lt.light_energy = 1.65
	lt.omni_range = 5.5
	lt.shadow_enabled = false
	holder.add_child(lt)

	return {"node": holder, "quad": quad, "mat": mat, "ring": ring}


func _create_destructible_view(d: ArenaDestructible) -> Dictionary:
	var holder := Node3D.new()
	_props_root.add_child(holder)

	var quad := MeshInstance3D.new()
	quad.mesh = StageCoords.make_standing_quad(0.92, 0.92)
	quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	if d._sprite != null and d._sprite.texture != null:
		mat.set_shader_parameter("sprite_tex", d._sprite.texture)
	mat.set_shader_parameter("uv_offset", Vector2.ZERO)
	mat.set_shader_parameter("uv_scale", Vector2.ONE)
	mat.set_shader_parameter("outline_color", d._biome_def.prop_color * 0.85)
	mat.set_shader_parameter("outline_width", 1.0)
	mat.set_shader_parameter("self_illum", 0.45)
	quad.material_override = mat
	holder.add_child(quad)
	return {"node": holder, "mat": mat}


func _sync_orbs(orbs: Array) -> void:
	if _orb_multimesh == null or _orb_multimesh.multimesh == null:
		return
	var mm := _orb_multimesh.multimesh
	var cnt := mini(orbs.size(), MAX_ORB_INSTANCES)
	mm.visible_instance_count = cnt
	for i in range(cnt):
		var o: Dictionary = orbs[i]
		var p2: Vector2 = o["pos"]
		var phase := float(o.get("phase", 0.0))
		var bob := 0.28 + 0.08 * sin(_time * 5.2 + phase)
		var xform := Transform3D(Basis.from_euler(Vector3(0.0, _time * 3.0 + phase, 0.35)), StageCoords.to_3d(p2, bob))
		mm.set_instance_transform(i, xform)


func _apply_sprite2d_frame_to_mat(mat: ShaderMaterial, anim_spr: AnimatedSprite2D, flip: bool) -> float:
	if mat == null or anim_spr == null or anim_spr.sprite_frames == null:
		return 1.0
	var anim_name := anim_spr.animation
	if not anim_spr.sprite_frames.has_animation(anim_name):
		return 1.0
	var ftex := anim_spr.sprite_frames.get_frame_texture(anim_name, anim_spr.frame)
	if ftex is AtlasTexture:
		var at: AtlasTexture = ftex
		if at.atlas == null:
			return 1.0
		var asz := Vector2(at.atlas.get_size())
		mat.set_shader_parameter("sprite_tex", at.atlas)
		mat.set_shader_parameter("uv_offset", at.region.position / asz)
		mat.set_shader_parameter("uv_scale", at.region.size / asz)
		mat.set_shader_parameter("flip_h", flip)
		return clampf(at.region.size.x / maxf(1.0, at.region.size.y), 0.45, 2.2)
	elif ftex != null:
		mat.set_shader_parameter("sprite_tex", ftex)
		mat.set_shader_parameter("uv_offset", Vector2.ZERO)
		mat.set_shader_parameter("uv_scale", Vector2.ONE)
		mat.set_shader_parameter("flip_h", flip)
		var tsz := ftex.get_size()
		return clampf(tsz.x / maxf(1.0, tsz.y), 0.45, 2.2)
	return 1.0
