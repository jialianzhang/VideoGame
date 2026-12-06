class_name OrbLootSystem
extends RefCounted

## 灵珠掉落、磁力吸附收集、精英/Boss 升星残页奖励与批量灵珠渲染系统

var orbs: Array[Dictionary] = []

var _orb_layer: Node2D
var _vfx: ArenaVfxManager
var _orb_frames: SpriteFrames
var _orb_collect_fx_cd: float = 0.0
var _env_time: float = 0.0


func setup(orb_layer: Node2D, vfx: ArenaVfxManager) -> void:
	_orb_layer = orb_layer
	_vfx = vfx
	_orb_frames = SpriteLoader.get_fx_frames("pfx_orb_gold")
	_orb_layer.draw.connect(_draw_orbs)


func clear() -> void:
	orbs.clear()
	_orb_collect_fx_cd = 0.0
	if _orb_layer:
		_orb_layer.queue_redraw()


func tick_visuals(delta: float) -> void:
	_env_time += delta
	if _orb_collect_fx_cd > 0.0:
		_orb_collect_fx_cd = maxf(0.0, _orb_collect_fx_cd - delta)
	if _orb_layer and _orb_layer.is_visible_in_tree():
		_orb_layer.queue_redraw()


func magnetize_all() -> void:
	for o in orbs:
		o["magnet"] = true


func spawn_orb_burst(pos: Vector2, orb_count: int, total_value: int, speed_min: float = 75.0, speed_max: float = 175.0) -> void:
	var per_orb := maxi(1, int(round(float(total_value) / float(maxi(1, orb_count)))))
	for _i in range(orb_count):
		var vel := Vector2.RIGHT.rotated(randf() * TAU) * randf_range(speed_min, speed_max)
		orbs.append({
			"pos": pos,
			"vel": vel,
			"value": per_orb,
			"magnet": false,
			"phase": randf() * 24.0,
		})


func on_enemy_killed(pos: Vector2, ctx: KillContext) -> void:
	if GameState.buffs.is_active(TempBuffState.SOUL_SIPHON):
		GameState.heal_player(3.0)

	var base_orb_count := 6 if ctx.is_boss else (3 if ctx.is_elite else 1)
	spawn_orb_burst(pos, base_orb_count, ctx.orb_value, 75.0, 175.0)
	if not ctx.is_boss and randf() < GameState.get_bonus_orb_chance():
		var bonus_val := maxi(2, ctx.orb_value)
		spawn_orb_burst(pos, 1, bonus_val, 115.0, 215.0)
		EventBus.request_spawn_micro_fx.emit("pfx_collect_burst", pos, 0.85, 0.0, Color(1.45, 0.72, 1.95, 0.9))

	var elite_shard_chance := 1.0 if GameState.has_rule("apex_slayer") else 0.65
	if ctx.is_elite and randf() < elite_shard_chance:
		GameState.ascension_shards += 1
		EventBus.request_spawn_fx.emit("pfx_collect_burst", pos + Vector2(0, -18), 1.45, 0.0, Color(1.6, 0.85, 1.85))
		EventBus.request_floating_text.emit(pos + Vector2(0, -68), "★ 精英掉落 升星残页 +1！", Color("#ff7bff"), 1.28)
		EventBus.stats_changed.emit()

	if ctx.is_boss:
		GameState.ascension_shards += 2
		EventBus.request_floating_text.emit(pos + Vector2(0, -82), "★ 霸主掉落 升星残页 +2！", Color("#ff7bff"), 1.42)
		EventBus.stats_changed.emit()


func tick_pickup(delta: float, player: PlayerActor) -> void:
	var pickup_r := GameState.get_pickup_radius()
	var p_pos := player.global_position
	var gold_mult := GameState.get_gold_mult()

	for i in range(orbs.size() - 1, -1, -1):
		var o := orbs[i]
		var opos: Vector2 = o["pos"]
		var ovel: Vector2 = o["vel"]
		if opos.distance_to(p_pos) < pickup_r:
			o["magnet"] = true
		if bool(o["magnet"]):
			opos += (p_pos - opos).normalized() * 720.0 * delta
		elif ovel.length_squared() > 4.0:
			opos += ovel * delta
			ovel = ovel.move_toward(Vector2.ZERO, 320.0 * delta)
		o["pos"] = opos
		o["vel"] = ovel

		if opos.distance_to(p_pos) < 32.0:
			var val := maxi(1, int(round(float(o["value"]) * gold_mult)))
			GameState.gold += val
			AudioMgr.play_sfx("orb", -8.0, 0.16)
			if _orb_collect_fx_cd <= 0.0:
				_orb_collect_fx_cd = 0.09
				EventBus.request_spawn_micro_fx.emit("pfx_collect_burst", p_pos, 0.72, 0.0, Color(1.3, 1.2, 0.7, 0.85))
			EventBus.orb_collected.emit(val)
			EventBus.stats_changed.emit()
			orbs.remove_at(i)


## 波次结束时自动吸取场上残留的所有灵珠，并折算返回总灵珠数
func vacuum_remaining_gold() -> int:
	var total := 0
	var gold_mult := GameState.get_gold_mult()
	for o in orbs:
		total += maxi(1, int(round(float(o["value"]) * gold_mult)))
	orbs.clear()
	return total


func _draw_orbs() -> void:
	if _orb_frames != null and _orb_frames.has_animation("play"):
		var fcount := _orb_frames.get_frame_count("play")
		if fcount > 0:
			var base_f := int(_env_time * 12.0)
			for o in orbs:
				var p: Vector2 = o["pos"]
				var fi := (base_f + int(o.get("phase", 0.0))) % fcount
				var tex := _orb_frames.get_frame_texture("play", fi)
				if tex != null:
					var sz := tex.get_size() * 1.15
					_orb_layer.draw_texture_rect(tex, Rect2(p - Vector2(sz.x * 0.5, sz.y * 0.75), sz), false, Color(1.22, 1.18, 1.05, 0.98))
			return

	for o in orbs:
		_orb_layer.draw_circle(o["pos"], 7.0, Color(1.65, 1.35, 0.42))
