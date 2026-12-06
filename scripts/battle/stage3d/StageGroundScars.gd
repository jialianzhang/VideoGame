class_name StageGroundScars
extends Node3D

## 克制型对象池地面战斗印记管理器（上限 32 槽，受画面品质档位缩放：电影 32 / 平衡 24 / 流畅 12）
## 仅响应高权重爆发（4★/5★ 觉醒神话、Boss 技能爆破、碎冰/尸爆连锁），4–6s 像素噪点渐隐，
## 渲染层级严格位于地板之上、角色脚环与敌方红色预警圈之下，确保 100% 战斗可读性。

const SCAR_SHADER_PATH := "res://assets/shaders/env_ground_scar.gdshader"
const ARCH_TEX_ROOT := "res://assets/art/arena/arch/"
const MAX_SCAR_SLOTS := 32

var _slots: Array[Dictionary] = []
var _active_cap: int = MAX_SCAR_SLOTS
var _cursor: int = 0
var _unit_plane: PlaneMesh
var _scar_textures: Dictionary = {}


func _ready() -> void:
	_unit_plane = StageCoords.make_ground_quad(1.0, 1.0)
	_scar_textures = {
		"scorch": SpriteLoader.get_texture(ARCH_TEX_ROOT + "scar_scorch.png"),
		"frost": SpriteLoader.get_texture(ARCH_TEX_ROOT + "scar_frost.png"),
		"holy": SpriteLoader.get_texture(ARCH_TEX_ROOT + "scar_holy.png"),
		"void": SpriteLoader.get_texture(ARCH_TEX_ROOT + "scar_void.png"),
	}
	var sh := SpriteLoader.get_shader(SCAR_SHADER_PATH)
	for i in range(MAX_SCAR_SLOTS):
		var mi := MeshInstance3D.new()
		mi.mesh = _unit_plane
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.extra_cull_margin = 4.0
		mi.visible = false
		var mat := ShaderMaterial.new()
		if sh != null:
			mat.shader = sh
		mat.render_priority = 1
		mi.material_override = mat
		add_child(mi)
		_slots.append({
			"mesh": mi,
			"mat": mat,
			"active": false,
			"age": 0.0,
			"dur": 5.0,
		})


func apply_graphics_quality(tier: int) -> void:
	_active_cap = MAX_SCAR_SLOTS if tier >= 2 else (24 if tier == 1 else 12)
	for i in range(_active_cap, _slots.size()):
		if bool(_slots[i]["active"]):
			_slots[i]["active"] = false
			(_slots[i]["mesh"] as MeshInstance3D).visible = false


func clear_all() -> void:
	for s in _slots:
		s["active"] = false
		s["age"] = 0.0
		(s["mesh"] as MeshInstance3D).visible = false
	_cursor = 0


func spawn_scar(pos_2d: Vector2, kind: String = "scorch", radius_px: float = 150.0, tint: Color = Color.WHITE) -> void:
	if _slots.is_empty() or _active_cap <= 0:
		return
	var tex: Texture2D = _scar_textures.get(kind, _scar_textures.get("scorch", null))
	if tex == null:
		return

	# 优先挑选空闲槽，否则循环覆写最旧槽
	var slot_idx := -1
	for i in range(_active_cap):
		if not bool(_slots[i]["active"]):
			slot_idx = i
			break
	if slot_idx < 0:
		slot_idx = _cursor % _active_cap
		_cursor = (_cursor + 1) % _active_cap

	var s := _slots[slot_idx]
	var mi: MeshInstance3D = s["mesh"]
	var mat: ShaderMaterial = s["mat"]

	var diam_m := clampf(StageCoords.len_3d(radius_px * 1.9), 1.6, 6.2)
	var y_h := 0.015 + float(slot_idx % 8) * 0.0012
	mi.position = StageCoords.to_3d(pos_2d, y_h)
	mi.rotation = Vector3(0.0, randf() * TAU, 0.0)
	mi.scale = Vector3(diam_m, 1.0, diam_m)
	mi.visible = true

	var eff_tint := tint
	eff_tint.a = clampf(tint.a if tint.a > 0.05 else 0.72, 0.25, 0.75)
	mat.set_shader_parameter("scar_tex", tex)
	mat.set_shader_parameter("scar_tint", eff_tint)
	mat.set_shader_parameter("fade_progress", 0.0)
	mat.set_shader_parameter("dissolve_seed", randf() * 17.0)
	mat.set_shader_parameter("glow_amount", 0.35 if kind in ["holy", "frost"] else 0.26)

	s["active"] = true
	s["age"] = 0.0
	s["dur"] = randf_range(4.4, 5.8)


func tick(delta: float) -> void:
	for s in _slots:
		if not bool(s["active"]):
			continue
		var age := float(s["age"]) + delta
		var dur := maxf(0.5, float(s["dur"]))
		if age >= dur:
			s["active"] = false
			(s["mesh"] as MeshInstance3D).visible = false
		else:
			s["age"] = age
			(s["mat"] as ShaderMaterial).set_shader_parameter("fade_progress", age / dur)
