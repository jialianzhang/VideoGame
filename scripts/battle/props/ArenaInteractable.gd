class_name ArenaInteractable
extends Node2D

## 战场可交互机关（宝箱 / 圣愈圣坛 / 狂暴圣坛 / 生态专属符阵）
## 生态符阵外观与音效统一从 DataDB.get_biome() 读取，消除多处硬编码配置。

signal activated(kind: String, pos: Vector2)

var kind: String = "chest"  # "chest" | "heal_shrine" | "frenzy_shrine" | "biome_rune"
var biome_id: String = GameConstants.DEFAULT_BIOME_ID
var radius: float = 64.0
var charge: float = 0.0
var charge_needed: float = 0.85
var is_used: bool = false

var _time: float = 0.0
var _sprite: AnimatedSprite2D
var _rune_fx: AnimatedSprite2D
var _light: PointLight2D
var _color: Color = Color("#ffd166")
var _label: String = "宝箱"
var _biome_def: BiomeDef


func setup(item_kind: String, pos: Vector2, biome: String = GameConstants.DEFAULT_BIOME_ID) -> void:
	kind = item_kind
	_biome_def = DataDB.get_biome(biome)
	biome_id = _biome_def.id
	position = pos
	charge = 0.0
	is_used = false

	_light = PointLight2D.new()
	_light.texture = SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
	_light.texture_scale = 2.2
	_light.energy = 1.05
	add_child(_light)

	match kind:
		"chest":
			_setup_chest()
		"heal_shrine":
			_setup_shrine(76.0, 0.75, Color("#48e59b"), "圣愈", "pfx_rune_lyonar", 1.55, Color(0.42, 1.65, 1.05, 0.9))
		"frenzy_shrine":
			_setup_shrine(76.0, 0.75, Color("#ff8838"), "狂暴", "pfx_rune_songhai", 1.55, Color(1.6, 0.95, 0.45, 0.9))
		"biome_rune":
			_light.texture_scale = 2.6
			_setup_shrine(
				80.0, 0.60, _biome_def.rune_color, _biome_def.rune_title,
				_biome_def.rune_fx, 1.7, Color(1.2, 1.2, 1.2, 0.95)
			)


func _setup_chest() -> void:
	radius = 58.0
	charge_needed = 0.01
	_color = Color("#ffd166")
	_label = "宝箱"
	_light.color = _color

	_rune_fx = SpriteLoader.make_fx_sprite("pfx_rune_lyonar", 0.95, Color(1.25, 1.1, 0.55, 0.65), true)
	if _rune_fx:
		_rune_fx.play("play")
		add_child(_rune_fx)

	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var pack := SpriteLoader.get_unit_pack("item_treasurechest")
	if not pack.is_empty():
		_sprite.sprite_frames = pack["frames"]
		_sprite.offset = pack["offset"]
		_sprite.scale = Vector2(1.85, 1.85)
		_sprite.play("idle")
	_sprite.material = UIHelper.make_pixel_outline_material(Color(1.4, 1.1, 0.35, 0.95), 1.0)
	add_child(_sprite)


func _setup_shrine(
	p_radius: float,
	p_charge: float,
	p_color: Color,
	p_label: String,
	fx_id: String,
	fx_scale: float,
	fx_tint: Color
) -> void:
	radius = p_radius
	charge_needed = p_charge
	_color = p_color
	_label = p_label
	_light.color = _color

	_rune_fx = SpriteLoader.make_fx_sprite(fx_id, fx_scale, fx_tint, true)
	if _rune_fx:
		_rune_fx.play("play")
		add_child(_rune_fx)
	_attach_mana_crystal(_color)


func _attach_mana_crystal(tint: Color) -> void:
	var pack := SpriteLoader.get_unit_pack("tile_mana")
	if pack.is_empty():
		return
	_sprite = AnimatedSprite2D.new()
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.sprite_frames = pack["frames"]
	_sprite.offset = pack["offset"]
	_sprite.scale = Vector2(1.75, 1.75)
	_sprite.position = Vector2(0.0, -8.0)
	_sprite.modulate = tint.lerp(Color.WHITE, 0.45)
	_sprite.material = UIHelper.make_pixel_outline_material(Color(tint.r * 1.1, tint.g * 1.1, tint.b * 1.1, 0.9), 1.0)
	_sprite.play("idle")
	add_child(_sprite)


func get_indicator_meta() -> Dictionary:
	return {
		"kind": kind,
		"label": _label,
		"color": _color,
		"priority": 2 if kind == "chest" else 1,
	}


func tick(delta: float, player: PlayerActor) -> void:
	if is_used:
		return
	_time += delta
	if _light:
		_light.energy = 0.92 + 0.26 * sin(_time * 4.5)
	if _sprite and kind != "chest":
		_sprite.position.y = -10.0 + sin(_time * 3.4) * 5.0

	if is_instance_valid(player) and not player.is_dead:
		var dist := global_position.distance_to(player.global_position)
		if dist <= radius:
			if kind == "chest":
				_trigger()
			else:
				charge = minf(charge_needed, charge + delta)
				if charge >= charge_needed:
					_trigger()
		elif charge > 0.0:
			charge = maxf(0.0, charge - delta * 0.65)
	if is_visible_in_tree():
		queue_redraw()


func _trigger() -> void:
	is_used = true
	match kind:
		"chest":
			var gold_bonus := 16 + GameState.wave * 3
			GameState.gold += gold_bonus
			GameState.add_shield(12.0)
			GameState.ascension_shards += 1
			var got_ticket := randf() < 0.50
			if got_ticket:
				GameState.free_reroll_tickets += 1
			EventBus.request_spawn_fx.emit("pfx_collect_burst", global_position + Vector2(0, -16), 2.1, 0.0, Color(1.5, 1.35, 0.7))
			EventBus.request_spawn_fx.emit("pfx_shrine_holy", global_position, 1.15, 0.0, Color(1.4, 1.25, 0.65))
			var extra := " +1刷新券" if got_ticket else ""
			EventBus.request_floating_text.emit(global_position + Vector2(0, -68), "裂隙宝箱！+%d灵珠 +1残页%s" % [gold_bonus, extra], Color("#ffd166"), 1.35)
			AudioMgr.play_sfx("gold", 1.0)
			EventBus.stats_changed.emit()

		"heal_shrine":
			var heal_amt := roundf(GameState.max_hp * 0.30)
			GameState.heal_player(heal_amt)
			GameState.add_shield(25.0)
			EventBus.request_spawn_fx.emit("pfx_shrine_heal", global_position, 1.8, 0.0, Color(0.85, 1.45, 1.1))
			EventBus.request_floating_text.emit(global_position + Vector2(0, -68), "圣愈圣坛！+%d 生命 +25盾" % int(heal_amt), Color("#5ef2a5"), 1.35)
			AudioMgr.play_sfx("holy", 1.0)

		"frenzy_shrine":
			GameState.apply_buff(TempBuffState.FRENZY, 8.5)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -88), "狂暴圣坛！攻速+45%", Color("#ff9f43"), 1.3)
			EventBus.request_spawn_fx.emit("pfx_shrine_frenzy", global_position, 1.75, 0.0, Color(1.45, 1.15, 0.85))
			AudioMgr.play_sfx("explosion", -3.0)

		"biome_rune":
			_trigger_biome_rune()

	activated.emit(kind, global_position)
	queue_free()


func _trigger_biome_rune() -> void:
	var dmg_mult := GameState.get_damage_mult()
	var area_mult := GameState.get_area_mult()
	match biome_id:
		"lyonar":
			GameState.add_shield(28.0)
			EventBus.request_aoe_damage.emit(global_position, 280.0 * area_mult, (36.0 + GameState.wave * 8.0) * dmg_mult, "lyonar", ["rune", "holy"], 280.0, 0, 0.15)
			EventBus.request_spawn_fx.emit(_biome_def.rune_trigger_fx, global_position, 1.6, 0.0, Color(1.5, 1.38, 0.8))
			EventBus.request_screen_shake.emit(7.0, 0.18)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -72), "圣盾符阵！+28盾 圣光震退", Color("#ffd166"), 1.38)
		"songhai":
			GameState.apply_buff(TempBuffState.SHADOW_BLADE, 8.0)
			EventBus.request_spawn_fx.emit(_biome_def.rune_trigger_fx, global_position, 1.7, 0.0, Color(1.55, 0.72, 0.72))
			EventBus.request_screen_shake.emit(6.0, 0.16)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -72), "影刃符阵！暴击+25% 暴伤+35%", Color("#ff7b78"), 1.38)
		"abyssian":
			GameState.apply_buff(TempBuffState.SOUL_SIPHON, 8.0)
			var c_rad := 92.0 * GameState.get_creep_radius_mult()
			var c_dmg := 14.0 + GameState.wave * 3.0
			for i in range(4):
				var ang := i * (PI * 0.5) + PI * 0.25
				EventBus.request_spawn_creep.emit(global_position + Vector2.RIGHT.rotated(ang) * 90.0, c_rad, c_dmg, 7.5 + GameState.get_creep_duration_bonus())
			EventBus.request_spawn_fx.emit(_biome_def.rune_trigger_fx, global_position, 1.65, 0.0, Color(1.45, 0.85, 1.75))
			EventBus.request_screen_shake.emit(7.0, 0.18)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -72), "噬影符阵！暗影领域 + 击杀吸血", Color("#d691ff"), 1.38)
		"vanar":
			EventBus.request_aoe_damage.emit(global_position, 360.0 * area_mult, (32.0 + GameState.wave * 7.5) * dmg_mult, "vanar", ["rune", "frost"], 160.0, 3, 0.1)
			EventBus.request_spawn_fx.emit(_biome_def.rune_trigger_fx, global_position, 2.2, 0.0, Color(0.95, 1.45, 1.75))
			EventBus.request_screen_shake.emit(8.0, 0.2)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -72), "凛冬符阵！极寒新星瞬冻敌群", Color("#7de8ff"), 1.38)
		"rift_core":
			GameState.add_shield(24.0)
			GameState.apply_buff(TempBuffState.ASTRAL_RESONANCE, 6.0)
			EventBus.request_aoe_damage.emit(global_position, 340.0 * area_mult, (42.0 + GameState.wave * 9.0) * dmg_mult, "lyonar", ["rune", "astral"], 240.0, 2, 0.20)
			EventBus.request_spawn_fx.emit(_biome_def.rune_trigger_fx, global_position, 1.85, 0.0, Color(0.85, 1.35, 1.75))
			EventBus.request_spawn_ground_scar.emit(global_position, "holy", 210.0, Color(0.75, 0.95, 1.0, 0.72))
			EventBus.request_screen_shake.emit(9.0, 0.22)
			EventBus.request_floating_text.emit(global_position + Vector2(0, -72), "星穹共鸣！全属性爆发 +24盾", Color("#8ff4ff"), 1.42)
	AudioMgr.play_sfx(_biome_def.rune_sfx, 0.5)


func _draw() -> void:
	if is_used or kind == "chest":
		return
	draw_set_transform(Vector2.ZERO, 0.0, Vector2(1.0, 0.62))
	if charge > 0.0:
		var ratio := clampf(charge / charge_needed, 0.0, 1.0)
		draw_arc(Vector2.ZERO, radius + 4.0, 0.0, TAU, 36, Color(_color.r, _color.g, _color.b, 0.35), 3.0)
		draw_arc(Vector2.ZERO, radius + 4.0, -PI * 0.5, -PI * 0.5 + TAU * ratio, 40, Color(1.85, 1.85, 1.85, 0.98), 5.0)
	else:
		draw_arc(Vector2.ZERO, radius, 0.0, TAU, 36, Color(_color.r, _color.g, _color.b, 0.36), 2.0)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
