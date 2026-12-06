class_name ArenaDestructible
extends Node2D

## 战场生态可破坏遗物（冲刺或技能命中击碎，掉落灵珠/升星残页/刷新券/治疗或疾风增益）
## 视觉与音效配置统一由 DataDB.get_biome() 驱动。

var biome_id: String = GameConstants.DEFAULT_BIOME_ID
var radius: float = 30.0
var is_broken: bool = false

var _sprite: Sprite2D
var _light: PointLight2D
var _biome_def: BiomeDef
var _time: float = 0.0
var _phase: float = 0.0


func setup(biome: String, pos: Vector2) -> void:
	_biome_def = DataDB.get_biome(biome)
	biome_id = _biome_def.id
	position = pos
	is_broken = false
	_phase = randf() * TAU

	var col := _biome_def.prop_color
	_sprite = Sprite2D.new()
	_sprite.texture = SpriteLoader.get_texture(_biome_def.prop_tex)
	_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_sprite.scale = Vector2(2.0, 2.0)
	_sprite.offset = Vector2(0.0, -10.0)
	_sprite.material = UIHelper.make_pixel_outline_material(Color(col.r * 0.85, col.g * 0.85, col.b * 0.85, 0.72), 1.0)
	add_child(_sprite)

	_light = PointLight2D.new()
	_light.texture = SpriteLoader.get_texture(GameConstants.POINT_LIGHT_TEX)
	_light.texture_scale = 1.15
	_light.energy = 0.65
	_light.color = col
	_light.position = Vector2(0.0, -12.0)
	add_child(_light)


func _physics_process(delta: float) -> void:
	if is_broken:
		return
	_time += delta
	if _light:
		_light.energy = 0.58 + 0.18 * sin(_time * 3.8 + _phase)
	if _sprite:
		_sprite.position.y = sin(_time * 2.6 + _phase) * 1.4


func shatter(player: PlayerActor) -> Dictionary:
	if is_broken:
		return {}
	is_broken = true

	var col := _biome_def.prop_color
	var fx_tint := _biome_def.prop_fx_tint
	EventBus.request_spawn_fx.emit(_biome_def.prop_break_fx, global_position, _biome_def.prop_break_scale, 0.0, fx_tint)
	EventBus.request_spawn_fx.emit("pfx_collect_burst", global_position + Vector2(0, -10), 1.1, 0.0, fx_tint)
	AudioMgr.play_sfx(_biome_def.prop_sfx, -3.0, 0.14)

	var orb_count := 1
	var orb_val := 4 + GameState.wave
	var roll := randf()
	if roll < 0.12:
		GameState.ascension_shards += 1
		EventBus.stats_changed.emit()
		EventBus.request_floating_text.emit(global_position + Vector2(0, -52), "★ 升星残页 +1！", Color("#ff7bff"), 1.24)
	elif roll < 0.32:
		GameState.free_reroll_tickets += 1
		EventBus.stats_changed.emit()
		EventBus.request_floating_text.emit(global_position + Vector2(0, -52), "✦ 免费刷新券 +1！", Color("#7de8ff"), 1.20)
	elif roll < 0.54 and is_instance_valid(player) and not player.is_dead:
		var heal_amt := maxf(6.0, round(GameState.max_hp * 0.08))
		GameState.heal_player(heal_amt)
		EventBus.request_floating_text.emit(global_position + Vector2(0, -48), "+%d 生命" % int(heal_amt), Color("#5ef2a5"), 1.12)
	elif roll < 0.76 and is_instance_valid(player) and not player.is_dead:
		GameState.apply_buff(TempBuffState.SWIFTNESS, 3.5)
		EventBus.request_floating_text.emit(global_position + Vector2(0, -48), "疾风火花！移速+18%", Color("#7de8ff"), 1.1)
	else:
		orb_count = 2
		orb_val = 6 + GameState.wave
		EventBus.request_floating_text.emit(global_position + Vector2(0, -48), "%s 碎裂！" % _biome_def.prop_name, col, 1.05)

	EventBus.destructible_broken.emit(global_position, biome_id)
	queue_free()
	return {"orb_count": orb_count, "orb_value": orb_val}
