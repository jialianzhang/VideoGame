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
var _shield_quad: MeshInstance3D
var _shield_cmat: ShaderMaterial
var _shield_lmat: ShaderMaterial
var _shield_pack: Dictionary = {}
var _orbit_pivot: Node3D
var _orbit_nodes: Array[MeshInstance3D] = []
var _dash_pip_fills: Array[MeshInstance3D] = []

var _biome_id: String = GameConstants.DEFAULT_BIOME_ID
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
var _portals_root: Node3D

var _enemy_views: Dictionary = {}
var _prop_views: Dictionary = {}
var _field_views: Dictionary = {}

var _orb_multimesh: MultiMeshInstance3D
var _orb_cmat: ShaderMaterial
var _orb_lmat: ShaderMaterial
var _orb_pack: Dictionary = {}
var _orb_last_frame: int = -1
var _telegraph_pool: Array[Dictionary] = []
var _portal_pool: Array[Dictionary] = []
var _portal_pack: Dictionary = {}

# 共享单位网格（彻底消除每帧新建 PlaneMesh / CylinderMesh / QuadMesh）
var _unit_ground_plane: PlaneMesh
var _unit_disc_mesh: CylinderMesh
var _unit_standing_quad: QuadMesh
var _unit_centered_quad: QuadMesh
var _unit_hp_quad: QuadMesh


func set_biome(biome_id: String) -> void:
	_biome_id = biome_id
	var bdef := DataDB.get_biome(_biome_id)
	var pfx_id := bdef.portal_fx if not bdef.portal_fx.is_empty() else "pfx_portal_abyssian"
	_portal_pack = SpriteLoader.get_fx_pack(pfx_id)
	if _portal_pack.is_empty():
		_portal_pack = SpriteLoader.get_fx_pack("pfx_portal_abyssian")
	for entry in _portal_pool:
		entry["bound_biome"] = ""


func _ready() -> void:
	_init_shared_meshes()
	_build_containers()
	_build_player_assembly()
	_build_orb_multimesh()
	EventBus.shield_absorbed_hit.connect(_on_shield_hit)


func _init_shared_meshes() -> void:
	_unit_ground_plane = StageCoords.make_ground_quad(1.0, 1.0)
	_unit_standing_quad = StageCoords.make_standing_quad(1.0, 1.0)
	_unit_centered_quad = QuadMesh.new()
	_unit_centered_quad.size = Vector2(1.0, 1.0)
	_unit_hp_quad = QuadMesh.new()
	_unit_hp_quad.size = Vector2(1.0, 1.0)
	_unit_disc_mesh = CylinderMesh.new()
	_unit_disc_mesh.top_radius = 1.0
	_unit_disc_mesh.bottom_radius = 1.0
	_unit_disc_mesh.height = 0.03
	_unit_disc_mesh.radial_segments = 28
	_portal_pack = SpriteLoader.get_fx_pack(DataDB.get_biome(_biome_id).portal_fx)


func _build_containers() -> void:
	_fields_root = Node3D.new()
	add_child(_fields_root)
	_portals_root = Node3D.new()
	add_child(_portals_root)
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

	# 瞬态受击挡伤圣盾：升级为双缓冲 PixelFX 圣盾球 (holy/divine-shield)
	_shield_quad = MeshInstance3D.new()
	_shield_quad.mesh = _unit_centered_quad
	_shield_quad.scale = Vector3(1.85, 1.85, 1.0)
	_shield_quad.position = Vector3(0.0, 0.78, 0.14)
	_shield_quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	_shield_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var sh_mats := StageVfx3D.create_dual_material_pair(12)
	_shield_cmat = sh_mats["color_mat"]
	_shield_lmat = sh_mats["light_mat"]
	_shield_pack = SpriteLoader.get_fx_pack("pfx_divine_shield")
	if not _shield_pack.is_empty():
		StageVfx3D.bind_pack_to_dual_materials(_shield_cmat, _shield_lmat, _shield_pack, Color(1.32, 1.24, 0.92, 0.95), 1.0, false, 1.25)
	_shield_quad.material_override = _shield_cmat
	_shield_quad.visible = false
	_player_root.add_child(_shield_quad)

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

	_orb_pack = SpriteLoader.get_fx_pack("pfx_orb_gold")
	var cell_sz: Vector2 = _orb_pack.get("cell_size", Vector2(39.0, 47.0))
	var h_m := 0.78
	var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))
	var qm := QuadMesh.new()
	qm.size = Vector2(w_m, h_m)
	mm.mesh = qm

	var mats := StageVfx3D.create_dual_material_pair(6)
	_orb_cmat = mats["color_mat"]
	_orb_lmat = mats["light_mat"]
	if not _orb_pack.is_empty():
		StageVfx3D.bind_pack_to_dual_materials(_orb_cmat, _orb_lmat, _orb_pack, Color(1.28, 1.22, 0.96, 1.0), 1.0, false, 1.35)
		StageVfx3D.set_dual_frame_index(_orb_cmat, _orb_lmat, _orb_pack, 0)
	_orb_multimesh.multimesh = mm
	_orb_multimesh.material_override = _orb_cmat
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
		var rn: Node3D = tm.get("root", null)
		if is_instance_valid(rn):
			rn.visible = false

	for pm in _portal_pool:
		var pn: Node3D = pm.get("node", null)
		if is_instance_valid(pn):
			pn.visible = false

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
	orbs: Array,
	spawn_portals: Array = []
) -> void:
	_time += delta
	if _shield_pulse > 0.0:
		_shield_pulse = maxf(0.0, _shield_pulse - delta * 3.8)

	_sync_player(delta, player)
	_sync_spawn_portals(spawn_portals)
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

	# 圣盾球仅在受击格挡瞬间 (_shield_pulse > 0.02) 闪现双缓冲 PixelFX 圣盾波纹，平时不遮挡小人
	_shield_quad.visible = _shield_pulse > 0.02 and not player.is_dead and not _shield_pack.is_empty()
	if _shield_quad.visible:
		var sh_cnt := maxi(1, int(_shield_pack.get("count", 1)))
		var sh_fps := maxf(10.0, float(_shield_pack.get("fps", 18.0)))
		var sh_fi := int(floor(_time * sh_fps)) % sh_cnt
		StageVfx3D.set_dual_frame_index(_shield_cmat, _shield_lmat, _shield_pack, sh_fi)
		var sh_op := clampf(_shield_pulse * 1.15, 0.0, 1.0) * GameState.settings.vfx_opacity
		_shield_cmat.set_shader_parameter("opacity", sh_op)
		_shield_lmat.set_shader_parameter("opacity", sh_op)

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
		var base_h: float = float(v["base_h"])
		var flip := e.sprite.flip_h if e.sprite != null else false
		var aspect := _apply_sprite2d_frame_to_mat(mat, e.sprite, flip)
		quad_mi.scale = Vector3(base_h * aspect, base_h, 1.0)

		var mod := Color.WHITE
		if e.frozen_timer > 0.0:
			mod = Color(0.62, 1.32, 1.95, 1.0)
		elif e.chill_stacks > 0:
			mod = Color(0.75, 0.98, 1.32, 1.0)
		if e.is_dead:
			mod.a = clampf(e._death_timer / 0.42, 0.0, 1.0)
		mat.set_shader_parameter("modulate_color", mod)
		mat.set_shader_parameter("hit_flash", 1.0 if e.hit_flash_timer > 0.0 else 0.0)
		_sync_enemy_status_overlay(v, e)

		var hp_bg: MeshInstance3D = v["hp_bg"]
		var hp_fill: MeshInstance3D = v["hp_fill"]
		var show_hp := (not e.is_dead) and (e.hp < e.max_hp or e.is_elite) and not e.is_boss
		hp_bg.visible = show_hp
		hp_fill.visible = show_hp
		if show_hp:
			var bw: float = float(v["bw"])
			var ratio := clampf(e.hp / maxf(1.0, e.max_hp), 0.0, 1.0)
			hp_fill.scale = Vector3(maxf(0.02, bw * ratio), 0.085, 1.0)
			hp_fill.position.x = -bw * 0.5 * (1.0 - ratio)
			var fm := hp_fill.material_override as StandardMaterial3D
			if fm:
				fm.albedo_color = Color("#ffd166") if e.enemy_shield > 0.0 else (Color("#e07aff") if e.is_elite else Color("#ff4757"))

		if not e.is_dead:
			var specs := e.get_all_telegraph_specs()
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
		var rn: Node3D = _telegraph_pool[k].get("root", null)
		if is_instance_valid(rn):
			rn.visible = false


func _sync_spawn_portals(spawn_portals: Array) -> void:
	var count := mini(spawn_portals.size(), 24)
	if _portal_pack.is_empty():
		_portal_pack = SpriteLoader.get_fx_pack(DataDB.get_biome(_biome_id).portal_fx)
	var has_pack := not _portal_pack.is_empty()
	var p_cnt := maxi(1, int(_portal_pack.get("count", 1))) if has_pack else 1
	var cell_sz: Vector2 = _portal_pack.get("cell_size", Vector2(180.0, 132.0)) if has_pack else Vector2(180.0, 132.0)

	while _portal_pool.size() < count:
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_centered_quad
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var mats := StageVfx3D.create_dual_material_pair(3)
		var cmat: ShaderMaterial = mats["color_mat"]
		var lmat: ShaderMaterial = mats["light_mat"]
		mi.material_override = cmat
		mi.visible = false
		_portals_root.add_child(mi)
		_portal_pool.append({
			"node": mi,
			"cmat": cmat,
			"lmat": lmat,
			"bound_biome": "",
			"last_frame": -1,
		})

	var g_basis := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
	var vfx_op := GameState.settings.vfx_opacity
	for i in range(count):
		var sp: Dictionary = spawn_portals[i]
		var entry := _portal_pool[i]
		var mi: MeshInstance3D = entry["node"]
		var cmat: ShaderMaterial = entry["cmat"]
		var lmat: ShaderMaterial = entry["lmat"]
		if not has_pack:
			mi.visible = false
			continue
		var is_elite := bool(sp.get("is_elite", false))
		var max_t := maxf(0.05, float(sp.get("max_timer", 0.72)))
		var prog := 1.0 - clampf(float(sp.get("timer", 0.0)) / max_t, 0.0, 1.0)
		var bind_key := "%s_%d" % [_biome_id, 1 if is_elite else 0]
		if str(entry["bound_biome"]) != bind_key:
			entry["bound_biome"] = bind_key
			var ptint := Color(1.38, 0.92, 1.55, 1.0) if is_elite else Color(1.22, 1.15, 1.15, 1.0)
			StageVfx3D.bind_pack_to_dual_materials(cmat, lmat, _portal_pack, ptint, vfx_op, false, 1.25 if is_elite else 1.05)

		var w_m := (3.65 if is_elite else 2.55) * (0.82 + 0.28 * sin(prog * PI))
		var d_z := maxf(w_m * (cell_sz.y / maxf(1.0, cell_sz.x)), w_m * 0.88)
		mi.visible = true
		mi.transform = Transform3D(
			g_basis.scaled_local(Vector3(w_m, d_z, 1.0)),
			StageCoords.to_3d(sp["pos"], 0.044 + float(i % 5) * 0.003)
		)
		var fi := clampi(int(floor(prog * float(p_cnt))), 0, p_cnt - 1)
		if fi != int(entry["last_frame"]):
			entry["last_frame"] = fi
			StageVfx3D.set_dual_frame_index(cmat, lmat, _portal_pack, fi)

	for k in range(count, _portal_pool.size()):
		(_portal_pool[k]["node"] as Node3D).visible = false


func _create_enemy_view(e: EnemyActor) -> Dictionary:
	var holder := Node3D.new()
	_enemies_root.add_child(holder)

	var base_h := 2.75 if e.is_boss else (1.92 if e.is_elite else 1.52)
	var quad := MeshInstance3D.new()
	quad.mesh = _unit_standing_quad
	quad.scale = Vector3(base_h, base_h, 1.0)
	quad.position = Vector3(0.0, -base_h * 0.14, 0.0)
	quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON

	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_shader(BILLBOARD_SHADER_PATH)
	var out_col := (
		Color(1.85, 0.25, 0.38, 0.98) if e.is_boss
		else (Color(1.75, 0.68, 2.05, 0.98) if e.is_elite else Color(0.03, 0.02, 0.06, 0.96))
	)
	mat.set_shader_parameter("outline_color", out_col)
	mat.set_shader_parameter("outline_width", 1.55 if (e.is_boss or e.is_elite) else 1.25)
	mat.set_shader_parameter("self_illum", 0.58 if e.is_boss else (0.50 if e.is_elite else 0.46))
	quad.material_override = mat
	holder.add_child(quad)

	if e.is_boss or e.is_elite:
		var lt := OmniLight3D.new()
		lt.position = Vector3(0.0, 1.4, 0.35)
		lt.light_color = Color("#ff4d6d") if e.behavior == "boss_zendo" else (Color("#ffd166") if e.behavior == "boss_solaris" else (Color("#c77dff") if e.behavior == "boss_voidmother" else (Color("#56ccf2") if e.is_boss else Color("#e07aff"))))
		lt.light_energy = 2.2 if e.is_boss else 1.2
		lt.omni_range = 7.0 if e.is_boss else 4.5
		lt.shadow_enabled = false
		holder.add_child(lt)

	# 精英/Boss 光环底座（复用单位平面）
	if e.is_elite or e.is_boss:
		var er := MeshInstance3D.new()
		var rsz := StageCoords.len_3d(e.radius * 2.5)
		er.mesh = _unit_ground_plane
		er.scale = Vector3(rsz, 1.0, rsz)
		er.position = Vector3(0.0, 0.022, 0.0)
		er.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var emat := ShaderMaterial.new()
		emat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
		emat.set_shader_parameter("radial_disc", true)
		emat.set_shader_parameter("primary_color", out_col)
		emat.set_shader_parameter("core_color", Color.WHITE)
		emat.set_shader_parameter("intensity", 0.92)
		er.material_override = emat
		holder.add_child(er)

	# 3D 悬浮左对齐血条（复用单位平面）
	var bw := 1.12 if e.is_elite else 0.84
	var y_bar := base_h * 0.92 + 0.14
	var hp_bg := MeshInstance3D.new()
	hp_bg.mesh = _unit_hp_quad
	hp_bg.scale = Vector3(bw + 0.08, 0.13, 1.0)
	hp_bg.position = Vector3(0.0, y_bar, 0.0)
	hp_bg.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	hp_bg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var bg_mat := StandardMaterial3D.new()
	bg_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bg_mat.no_depth_test = true
	bg_mat.render_priority = 18
	bg_mat.albedo_color = Color(0.04, 0.04, 0.08, 0.94)
	hp_bg.material_override = bg_mat
	holder.add_child(hp_bg)

	var hp_fill := MeshInstance3D.new()
	hp_fill.mesh = _unit_hp_quad
	hp_fill.scale = Vector3(bw, 0.085, 1.0)
	hp_fill.position = Vector3(0.0, y_bar, 0.02)
	hp_fill.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	hp_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var fl_mat := StandardMaterial3D.new()
	fl_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	fl_mat.no_depth_test = true
	fl_mat.render_priority = 19
	fl_mat.albedo_color = Color("#e07aff") if e.is_elite else Color("#ff4757")
	hp_fill.material_override = fl_mat
	holder.add_child(hp_fill)

	# 敌人 3D 双缓冲 PixelFX 异常状态挂件（冰晶 / 诅咒暗焰 / 灼烧烈焰，按需显隐）
	var status_quad := MeshInstance3D.new()
	status_quad.mesh = _unit_centered_quad
	status_quad.position = Vector3(0.0, base_h * 0.46, 0.16)
	status_quad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
	status_quad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var st_mats := StageVfx3D.create_dual_material_pair(11)
	status_quad.material_override = st_mats["color_mat"]
	status_quad.visible = false
	holder.add_child(status_quad)

	return {
		"node": holder,
		"quad": quad,
		"mat": mat,
		"hp_bg": hp_bg,
		"hp_fill": hp_fill,
		"base_h": base_h,
		"bw": bw,
		"status_quad": status_quad,
		"status_cmat": st_mats["color_mat"],
		"status_lmat": st_mats["light_mat"],
		"status_fx_id": "",
		"status_pack": {},
		"status_last_frame": -1,
		"status_phase": randf() * 3.0,
	}


func _sync_enemy_status_overlay(v: Dictionary, e: EnemyActor) -> void:
	var sq: MeshInstance3D = v["status_quad"]
	if e.is_dead:
		sq.visible = false
		return
	var target_fx := ""
	if e.frozen_timer > 0.0:
		target_fx = "pfx_ice_crystal"
	elif e.cursed:
		target_fx = "pfx_status_cursed"
	elif e.burn_timer > 0.0:
		target_fx = "pfx_status_burn"

	if target_fx.is_empty():
		sq.visible = false
		return

	if str(v["status_fx_id"]) != target_fx:
		v["status_fx_id"] = target_fx
		var pack := SpriteLoader.get_fx_pack(target_fx)
		v["status_pack"] = pack
		v["status_last_frame"] = -1
		if not pack.is_empty():
			var cell_sz: Vector2 = pack["cell_size"]
			var base_h := float(v["base_h"])
			var h_m := base_h * (0.98 if target_fx == "pfx_ice_crystal" else 0.86)
			var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))
			sq.scale = Vector3(w_m, h_m, 1.0)
			sq.position = Vector3(0.0, h_m * 0.44, 0.16)
			StageVfx3D.bind_pack_to_dual_materials(
				v["status_cmat"], v["status_lmat"], pack,
				Color(1.18, 1.18, 1.18, 0.92), GameState.settings.vfx_opacity, false, 1.1
			)

	var spack: Dictionary = v["status_pack"]
	if spack.is_empty():
		sq.visible = false
		return
	sq.visible = true
	var cnt := maxi(1, int(spack.get("count", 1)))
	var fps := maxf(8.0, float(spack.get("fps", 16.0)))
	var fi := int(floor((_time + float(v["status_phase"])) * fps)) % cnt
	if fi != int(v["status_last_frame"]):
		v["status_last_frame"] = fi
		StageVfx3D.set_dual_frame_index(v["status_cmat"], v["status_lmat"], spack, fi)


func _render_telegraph_3d(idx: int, spec: Dictionary) -> void:
	while _telegraph_pool.size() <= idx:
		var root := Node3D.new()
		root.visible = false
		_telegraphs_root.add_child(root)

		var outer := MeshInstance3D.new()
		outer.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var omat := StandardMaterial3D.new()
		omat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		omat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		omat.no_depth_test = true
		omat.render_priority = 21
		omat.albedo_color = Color(0.03, 0.01, 0.04, 0.62)
		outer.material_override = omat
		root.add_child(outer)

		var inner := MeshInstance3D.new()
		inner.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var imat := StandardMaterial3D.new()
		imat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		imat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		imat.no_depth_test = true
		imat.render_priority = 22
		inner.material_override = imat
		root.add_child(inner)

		_telegraph_pool.append({
			"root": root,
			"outer": outer,
			"inner": inner,
			"outer_mat": omat,
			"inner_mat": imat,
		})

	var slot := _telegraph_pool[idx]
	var root: Node3D = slot["root"]
	var outer: MeshInstance3D = slot["outer"]
	var inner: MeshInstance3D = slot["inner"]
	var omat: StandardMaterial3D = slot["outer_mat"]
	var imat: StandardMaterial3D = slot["inner_mat"]

	var kind := str(spec.get("kind", "circle"))
	var col: Color = spec.get("color", Color(2.2, 0.34, 0.18, 0.95))
	var prog := clampf(float(spec.get("progress", 0.5)), 0.0, 1.0)
	root.visible = true

	if kind == "dash_line":
		var p_from := StageCoords.to_3d(spec["from"], 0.05)
		var p_to := StageCoords.to_3d(spec["to"], 0.05)
		var diff := p_to - p_from
		var dist := maxf(0.1, diff.length())
		var width_m := maxf(0.36, StageCoords.len_3d(float(spec.get("width", 28.0))))
		root.position = (p_from + p_to) * 0.5
		root.rotation = Vector3(0.0, atan2(diff.x, diff.z), 0.0)
		outer.mesh = _unit_ground_plane
		outer.position = Vector3(0.0, 0.0, 0.0)
		outer.scale = Vector3(width_m + 0.18, 1.0, dist + 0.12)
		omat.albedo_color = Color(0.02, 0.01, 0.04, 0.68)

		inner.mesh = _unit_ground_plane
		inner.position = Vector3(0.0, 0.008, 0.0)
		inner.scale = Vector3(width_m * lerpf(0.28, 1.0, prog), 1.0, dist)
		imat.albedo_color = Color(col.r, col.g, col.b, 0.45 + 0.45 * prog)
	else:
		var rad_m := StageCoords.len_3d(float(spec.get("radius", 96.0)))
		root.position = StageCoords.to_3d(spec["pos"], 0.045)
		root.rotation = Vector3.ZERO

		# 暗墨底圈 + 亮色收缩进度实心圈，确保 4 套生态地形下清晰锐利
		outer.mesh = _unit_disc_mesh
		outer.position = Vector3.ZERO
		outer.scale = Vector3(rad_m, 1.0, rad_m)
		omat.albedo_color = Color(0.03, 0.01, 0.05, 0.50)

		inner.mesh = _unit_disc_mesh
		inner.position = Vector3(0.0, 0.012, 0.0)
		var inner_r := rad_m * lerpf(0.16, 1.0, prog)
		inner.scale = Vector3(inner_r, 1.0, inner_r)
		imat.albedo_color = Color(col.r, col.g, col.b, 0.34 + 0.46 * prog)


func _sync_ground_fields(ground_fields: Array) -> void:
	var seen: Dictionary = {}
	var flame_pack := SpriteLoader.get_fx_pack("pfx_creep_flames")
	var has_pack := not flame_pack.is_empty()
	var f_cnt := maxi(1, int(flame_pack.get("count", 1))) if has_pack else 1
	var f_fps := maxf(8.0, float(flame_pack.get("fps", 16.0))) if has_pack else 16.0
	var cell_sz: Vector2 = flame_pack.get("cell_size", Vector2(82.0, 98.0)) if has_pack else Vector2(82.0, 98.0)

	for f_raw in ground_fields:
		if not is_instance_valid(f_raw):
			continue
		var gf: GroundField = f_raw
		var iid := gf.get_instance_id()
		seen[iid] = true
		if not _field_views.has(iid):
			var holder := Node3D.new()
			holder.position = StageCoords.to_3d(gf.global_position, 0.0)
			_fields_root.add_child(holder)

			# 暗紫焦痕底池（清晰标示暗影蔓延判定范围）
			var base_disc := MeshInstance3D.new()
			var r_m := StageCoords.len_3d(gf.radius)
			base_disc.mesh = _unit_disc_mesh
			base_disc.scale = Vector3(r_m, 1.0, r_m)
			base_disc.position = Vector3(0.0, 0.016, 0.0)
			base_disc.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			var dmat := StandardMaterial3D.new()
			dmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			dmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			dmat.albedo_color = Color(0.10, 0.03, 0.22, 0.52 * GameState.settings.vfx_opacity)
			base_disc.material_override = dmat
			holder.add_child(base_disc)

			# 双缓冲 PixelFX 暗影地焰 (shadow/shadow-flames)
			var cmat: ShaderMaterial = null
			var lmat: ShaderMaterial = null
			if has_pack:
				var mats := StageVfx3D.create_dual_material_pair(4)
				cmat = mats["color_mat"]
				lmat = mats["light_mat"]
				StageVfx3D.bind_pack_to_dual_materials(cmat, lmat, flame_pack, Color(1.18, 1.05, 1.32, 1.0), GameState.settings.vfx_opacity, false, 1.15)
				var h_m := clampf(r_m * 1.48, 1.4, 3.1)
				var w_m := h_m * (cell_sz.x / maxf(1.0, cell_sz.y))
				var fquad := MeshInstance3D.new()
				fquad.mesh = StageCoords.make_standing_quad(w_m, h_m)
				fquad.position = Vector3(0.0, 0.02, 0.0)
				fquad.rotation.x = StageCoords.BILLBOARD_TILT_RAD
				fquad.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
				fquad.material_override = cmat
				holder.add_child(fquad)

			_field_views[iid] = {
				"node": holder,
				"dmat": dmat,
				"cmat": cmat,
				"lmat": lmat,
				"phase": randf() * 4.0,
				"last_frame": -1,
			}

		var entry: Dictionary = _field_views[iid]
		var fade := clampf(gf.duration / GroundField.FADE_DURATION, 0.0, 1.0)
		var eff_op := fade * GameState.settings.vfx_opacity
		(entry["dmat"] as StandardMaterial3D).albedo_color.a = 0.52 * eff_op
		if entry["cmat"] != null:
			var fi := int(floor((_time + float(entry["phase"])) * f_fps)) % f_cnt
			if fi != int(entry["last_frame"]):
				entry["last_frame"] = fi
				StageVfx3D.set_dual_frame_index(entry["cmat"], entry["lmat"], flame_pack, fi)
			(entry["cmat"] as ShaderMaterial).set_shader_parameter("opacity", eff_op)
			(entry["lmat"] as ShaderMaterial).set_shader_parameter("opacity", eff_op)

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
		var has_spr := it._sprite != null and it._sprite.sprite_frames != null
		if entry.has("quad"):
			var qn: MeshInstance3D = entry["quad"]
			qn.visible = has_spr
			if has_spr:
				var aspect := _apply_sprite2d_frame_to_mat(entry["mat"], it._sprite, false)
				qn.scale = Vector3(aspect, 1.0, 1.0)
		if entry.has("rune_pack"):
			var rpack: Dictionary = entry["rune_pack"]
			if not rpack.is_empty():
				var rcnt := maxi(1, int(rpack.get("count", 1)))
				var rfps := maxf(8.0, float(rpack.get("fps", 14.0))) * (1.8 if it.charge > 0.0 else 1.0)
				var rfi := int(floor(_time * rfps)) % rcnt
				StageVfx3D.set_dual_frame_index(entry["rune_cmat"], entry["rune_lmat"], rpack, rfi)
		elif entry.has("ring"):
			(entry["ring"] as Node3D).rotation.y = _time * (2.6 if it.charge > 0.0 else 0.8)
		if entry.has("charge_fill"):
			var cf: MeshInstance3D = entry["charge_fill"]
			var ratio := clampf(it.charge / maxf(0.01, it.charge_needed), 0.0, 1.0)
			cf.visible = it.kind != "chest" and ratio > 0.01
			if cf.visible:
				var max_r := StageCoords.len_3d(it.radius)
				var r_now := max_r * ratio
				cf.scale = Vector3(r_now, 1.0, r_now)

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

	var rune_id := "pfx_rune_%s" % _biome_id
	if it.kind == "heal_shrine":
		rune_id = "pfx_rune_lyonar"
	elif it.kind == "frenzy_shrine":
		rune_id = "pfx_rune_songhai"
	var rune_pack := SpriteLoader.get_fx_pack(rune_id)
	var ring := MeshInstance3D.new()
	var d_m := StageCoords.len_3d(it.radius * 2.35)
	ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var rune_cmat: ShaderMaterial = null
	var rune_lmat: ShaderMaterial = null
	if not rune_pack.is_empty():
		ring.mesh = _unit_centered_quad
		var g_basis := Basis(Vector3(1.0, 0.0, 0.0), Vector3(0.0, 0.0, -1.0), Vector3(0.0, 1.0, 0.0))
		ring.transform = Transform3D(g_basis.scaled_local(Vector3(d_m, d_m * 0.90, 1.0)), Vector3(0.0, 0.032, 0.0))
		var rmats := StageVfx3D.create_dual_material_pair(3)
		rune_cmat = rmats["color_mat"]
		rune_lmat = rmats["light_mat"]
		StageVfx3D.bind_pack_to_dual_materials(rune_cmat, rune_lmat, rune_pack, col.lerp(Color.WHITE, 0.35), 0.95, false, 1.2)
		StageVfx3D.set_dual_frame_index(rune_cmat, rune_lmat, rune_pack, 0)
		ring.material_override = rune_cmat
	else:
		ring.mesh = _unit_ground_plane
		ring.scale = Vector3(d_m, 1.0, d_m)
		ring.position = Vector3(0.0, 0.03, 0.0)
		var rmat := ShaderMaterial.new()
		rmat.shader = SpriteLoader.get_shader(BEAM_SHADER_PATH)
		rmat.set_shader_parameter("radial_disc", true)
		rmat.set_shader_parameter("primary_color", col)
		rmat.set_shader_parameter("core_color", col.lerp(Color.WHITE, 0.5))
		rmat.set_shader_parameter("intensity", 1.25)
		ring.material_override = rmat
	holder.add_child(ring)

	var charge_fill := MeshInstance3D.new()
	charge_fill.mesh = _unit_disc_mesh
	charge_fill.position = Vector3(0.0, 0.036, 0.0)
	charge_fill.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	charge_fill.visible = false
	var cmat := StandardMaterial3D.new()
	cmat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cmat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	cmat.albedo_color = Color(col.r, col.g, col.b, 0.42)
	charge_fill.material_override = cmat
	holder.add_child(charge_fill)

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

	return {
		"node": holder,
		"quad": quad,
		"mat": mat,
		"ring": ring,
		"charge_fill": charge_fill,
		"rune_pack": rune_pack,
		"rune_cmat": rune_cmat,
		"rune_lmat": rune_lmat,
	}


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
	if cnt <= 0:
		return
	if not _orb_pack.is_empty():
		var fcnt := maxi(1, int(_orb_pack.get("count", 1)))
		var fps := maxf(10.0, float(_orb_pack.get("fps", 16.0)))
		var fi := int(floor(_time * fps)) % fcnt
		if fi != _orb_last_frame:
			_orb_last_frame = fi
			StageVfx3D.set_dual_frame_index(_orb_cmat, _orb_lmat, _orb_pack, fi)
	var orb_basis := Basis.from_euler(Vector3(StageCoords.BILLBOARD_TILT_RAD, 0.0, 0.0))
	for i in range(cnt):
		var o: Dictionary = orbs[i]
		var p2: Vector2 = o["pos"]
		var phase := float(o.get("phase", 0.0))
		var bob := 0.42 + 0.09 * sin(_time * 5.2 + phase)
		var xform := Transform3D(orb_basis, StageCoords.to_3d(p2, bob))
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
