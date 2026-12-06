class_name ArenaVfxManager
extends RefCounted

## 竞技场视觉特效、天气微粒、击打火花与战斗飘字管理器
## 严格限制普通特效与微型击打特效节点数量，保证后期高密度波次不掉帧、不过曝。

var _micro_fx_layer: Node2D
var _fx_layer: Node2D
var _vfx_top_layer: Node2D
var _text_layer: Node2D

var _biome_def: BiomeDef = BiomeDef.new()
var _ambient_motes: Array[Dictionary] = []
var _sparks: Array[Dictionary] = []
var _floating_texts: Array[Dictionary] = []
var _env_time: float = 0.0
var _font: Font


func setup(micro_fx_layer: Node2D, fx_layer: Node2D, vfx_top_layer: Node2D, text_layer: Node2D) -> void:
	_micro_fx_layer = micro_fx_layer
	_fx_layer = fx_layer
	_vfx_top_layer = vfx_top_layer
	_text_layer = text_layer
	_font = UIPalette.get_cjk_font()

	_vfx_top_layer.draw.connect(_draw_top_vfx)
	_text_layer.draw.connect(_draw_floating_texts)
	_init_ambient_motes()


func _init_ambient_motes() -> void:
	_ambient_motes.clear()
	for _i in range(96):
		_ambient_motes.append({
			"pos": Vector2(randf_range(0.0, GameConstants.ARENA_RECT.size.x), randf_range(0.0, GameConstants.ARENA_RECT.size.y)),
			"vel": Vector2(randf_range(-20.0, 20.0), randf_range(-24.0, 18.0)),
			"size": randf_range(2.5, 5.0),
			"phase": randf() * TAU,
		})


func apply_biome(def: BiomeDef) -> void:
	_biome_def = def
	for m in _ambient_motes:
		match def.mote_kind:
			"snow":
				m["vel"] = Vector2(randf_range(-42.0, -14.0), randf_range(28.0, 56.0))
			"petal":
				m["vel"] = Vector2(randf_range(16.0, 38.0), randf_range(12.0, 30.0))
			"wisp":
				m["vel"] = Vector2(randf_range(-14.0, 14.0), randf_range(-34.0, -14.0))
			_:
				m["vel"] = Vector2(randf_range(-12.0, 12.0), randf_range(-22.0, -8.0))


func clear_transient_vfx() -> void:
	_sparks.clear()
	_floating_texts.clear()
	for layer in [_micro_fx_layer, _fx_layer]:
		if layer:
			for c in layer.get_children():
				c.queue_free()


func tick(delta: float) -> void:
	_env_time += delta
	_update_ambient_motes(delta)
	_update_sparks(delta)
	_update_floating_texts(delta)
	if _vfx_top_layer:
		_vfx_top_layer.queue_redraw()
	if _text_layer:
		_text_layer.queue_redraw()


func spawn_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color) -> void:
	if _fx_layer.get_child_count() >= GameConstants.MAX_FX_NODES:
		var oldest := _fx_layer.get_child(0)
		if is_instance_valid(oldest):
			oldest.queue_free()
	var spr := SpriteLoader.make_fx_sprite(fx_id, scale_val, tint, false)
	if spr == null:
		return
	spr.position = pos
	spr.rotation = rotation_val
	_fx_layer.add_child(spr)
	spr.play("play")
	spr.animation_finished.connect(spr.queue_free)


func spawn_micro_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color) -> void:
	if _micro_fx_layer.get_child_count() >= GameConstants.MAX_MICRO_FX:
		return
	var spr := SpriteLoader.make_fx_sprite(fx_id, scale_val, tint, false)
	if spr == null:
		return
	spr.position = pos
	spr.rotation = rotation_val
	_micro_fx_layer.add_child(spr)
	spr.play("play")
	spr.animation_finished.connect(spr.queue_free)


func spawn_sparks(pos: Vector2, color: Color, count: int, speed: float) -> void:
	for _i in range(mini(count, 10)):
		if _sparks.size() >= GameConstants.MAX_SPARKS:
			_sparks.pop_front()
		var ang := randf() * TAU
		var spd := randf_range(speed * 0.35, speed)
		_sparks.append({
			"pos": pos,
			"vel": Vector2.RIGHT.rotated(ang) * spd,
			"color": color,
			"life": randf_range(0.16, 0.36),
			"max_life": 0.36,
			"size": randf_range(2.5, 4.5),
		})


func spawn_floating_text(pos: Vector2, text: String, color: Color, scale_val: float) -> void:
	if _floating_texts.size() > GameConstants.MAX_FLOATING_TEXTS:
		_floating_texts.pop_front()
	_floating_texts.append({
		"pos": pos,
		"text": text,
		"color": color,
		"life": 0.72,
		"max_life": 0.72,
		"scale": scale_val,
	})


func _update_ambient_motes(delta: float) -> void:
	var arena_size := GameConstants.ARENA_RECT.size
	for m in _ambient_motes:
		var pos: Vector2 = m["pos"]
		var vel: Vector2 = m["vel"]
		pos += vel * delta
		pos.x += sin(_env_time * 1.4 + float(m["phase"])) * 12.0 * delta
		if pos.y < -24.0:
			pos.y = arena_size.y + 24.0
			pos.x = randf_range(0.0, arena_size.x)
		elif pos.y > arena_size.y + 24.0:
			pos.y = -24.0
			pos.x = randf_range(0.0, arena_size.x)
		if pos.x < -24.0:
			pos.x = arena_size.x + 24.0
		elif pos.x > arena_size.x + 24.0:
			pos.x = -24.0
		m["pos"] = pos


func _update_sparks(delta: float) -> void:
	for i in range(_sparks.size() - 1, -1, -1):
		var s := _sparks[i]
		s["life"] = float(s["life"]) - delta
		if float(s["life"]) <= 0.0:
			_sparks.remove_at(i)
			continue
		var pos: Vector2 = s["pos"]
		var vel: Vector2 = s["vel"]
		pos += vel * delta
		vel = vel.move_toward(Vector2.ZERO, 420.0 * delta)
		s["pos"] = pos
		s["vel"] = vel


func _update_floating_texts(delta: float) -> void:
	for i in range(_floating_texts.size() - 1, -1, -1):
		var ft := _floating_texts[i]
		ft["life"] = float(ft["life"]) - delta
		var p: Vector2 = ft["pos"]
		p.y -= 48.0 * delta
		ft["pos"] = p
		if float(ft["life"]) <= 0.0:
			_floating_texts.remove_at(i)


func _draw_top_vfx() -> void:
	var mcol := _biome_def.mote_color
	var kind := _biome_def.mote_kind
	for m in _ambient_motes:
		var pos: Vector2 = m["pos"]
		var phase := float(m["phase"])
		var pulse := 0.50 + 0.50 * sin(_env_time * 2.4 + phase)
		var col := Color(mcol.r, mcol.g, mcol.b, mcol.a * pulse)
		var sz := float(m["size"])
		match kind:
			"snow":
				_vfx_top_layer.draw_rect(Rect2(pos.x - sz * 0.5, pos.y - 1.0, sz, 2.0), col)
				_vfx_top_layer.draw_rect(Rect2(pos.x - 1.0, pos.y - sz * 0.5, 2.0, sz), col)
			"petal":
				var tilt := sin(_env_time * 3.0 + phase) * 2.0
				_vfx_top_layer.draw_rect(Rect2(pos.x - sz * 0.6, pos.y - 1.5, sz * 1.2, 3.0), col)
				_vfx_top_layer.draw_rect(Rect2(pos.x - 1.0 + tilt, pos.y - 3.0, 2.5, 2.5), Color(col.r * 1.15, col.g * 1.25, col.b * 1.25, col.a * 0.85))
			"wisp":
				_vfx_top_layer.draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), col)
				_vfx_top_layer.draw_rect(Rect2(pos.x - 1.0, pos.y - 1.0, 2.0, 2.0), Color(1.6, 1.35, 1.8, col.a))
			_:
				_vfx_top_layer.draw_rect(Rect2(pos.x - sz * 0.45, pos.y - sz * 0.45, sz * 0.9, sz * 0.9), col)

	for s in _sparks:
		var alpha := clampf(float(s["life"]) / float(s["max_life"]), 0.0, 1.0)
		var col: Color = s["color"]
		col.a = alpha
		var sz := float(s["size"]) * (0.45 + 0.55 * alpha)
		var pos: Vector2 = s["pos"]
		_vfx_top_layer.draw_rect(Rect2(pos.x - sz * 0.5, pos.y - sz * 0.5, sz, sz), col)


func _draw_floating_texts() -> void:
	if _font == null:
		return
	for ft in _floating_texts:
		var alpha := clampf(float(ft["life"]) / float(ft["max_life"]), 0.0, 1.0)
		var col: Color = ft["color"]
		col.a = alpha
		var sz := int(round(20.0 * float(ft["scale"])))
		var pos: Vector2 = ft["pos"]
		_text_layer.draw_string(_font, pos + Vector2(2, 2), ft["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, sz, Color(0, 0, 0, alpha * 0.9))
		_text_layer.draw_string(_font, pos, ft["text"], HORIZONTAL_ALIGNMENT_CENTER, -1, sz, col)
