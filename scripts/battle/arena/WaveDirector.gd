class_name WaveDirector
extends RefCounted

## 波次导演子系统
## 负责波次计时、传送门批量刷怪、单/双 Boss 召唤、交互机关与可破坏物刷新以及波次终结判定。

var wave_data: Dictionary = {}
var wave_time_left: float = 30.0
var enemies: Array = []
var interactables: Array = []
var destructibles: Array = []
var active_boss: EnemyActor = null
var active_bosses: Array = []

var _portal_layer: Node2D
var _entity_layer: Node2D
var _interact_layer: Node2D
var _biome_def: BiomeDef = BiomeDef.new()
var _landmark_anchors: Array[Vector2] = []

var _spawn_portals: Array[Dictionary] = []
var _spawn_timer: float = 0.8
var _interact_spawn_timer: float = 4.5
var _interact_spawned_count: int = 0
var _destruct_respawn_timer: float = 14.0
var _destruct_total_spawned: int = 0
var _boss_spawned: bool = false


func setup(portal_layer: Node2D, entity_layer: Node2D, interact_layer: Node2D) -> void:
	_portal_layer = portal_layer
	_entity_layer = entity_layer
	_interact_layer = interact_layer


func set_landmark_anchors(anchors: Array[Vector2]) -> void:
	_landmark_anchors = anchors.duplicate()


func clear() -> void:
	active_boss = null
	active_bosses.clear()
	enemies.clear()
	interactables.clear()
	destructibles.clear()
	_spawn_portals.clear()
	_boss_spawned = false


func begin_wave(p_wave_data: Dictionary, biome_def: BiomeDef, player: PlayerActor) -> void:
	wave_data = p_wave_data
	_biome_def = biome_def
	wave_time_left = float(wave_data.get("duration", 30.0))
	_spawn_timer = 0.55
	_interact_spawn_timer = 4.2
	_interact_spawned_count = 0
	_destruct_respawn_timer = 12.0
	_destruct_total_spawned = 0
	_boss_spawned = false
	active_boss = null
	active_bosses.clear()

	for _i in range(5):
		spawn_single_destructible(player)


func prune_invalid() -> void:
	enemies = enemies.filter(func(e): return is_instance_valid(e))
	interactables = interactables.filter(func(it): return is_instance_valid(it) and not it.is_used)
	destructibles = destructibles.filter(func(d): return is_instance_valid(d) and not d.is_broken)
	active_bosses = active_bosses.filter(func(b): return is_instance_valid(b) and not b.is_dead)
	active_boss = active_bosses[0] if not active_bosses.is_empty() else null


## 推进刷怪门、交互机关、可破坏物、Boss 召唤与波次倒计时；返回 true 表示普通波次倒计时归零结束
func tick(delta: float, player: PlayerActor, is_active_fn: Callable) -> bool:
	_update_spawn_portals(delta, player)

	# 每波最多生成 3 个交互点：生态符阵 -> 裂隙宝箱 -> 圣愈/狂暴圣坛
	if _interact_spawned_count < 3:
		_interact_spawn_timer -= delta
		if _interact_spawn_timer <= 0.0:
			_interact_spawn_timer = 9.5
			_spawn_wave_interactable(player)

	# 每波最多补刷至 7 个可破坏物（场内少于 4 个时定时补充）
	if _destruct_total_spawned < 7 and destructibles.size() < 4:
		_destruct_respawn_timer -= delta
		if _destruct_respawn_timer <= 0.0:
			_destruct_respawn_timer = 11.0
			spawn_single_destructible(player)

	for it_raw in interactables.duplicate():
		if not is_instance_valid(it_raw):
			continue
		var it: ArenaInteractable = it_raw
		if not it.is_used:
			it.tick(delta, player)
			if not is_active_fn.call():
				return false
	interactables = interactables.filter(func(it): return is_instance_valid(it) and not it.is_used)

	var boss_id := str(wave_data.get("boss", ""))
	if not boss_id.is_empty() and not _boss_spawned:
		spawn_wave_bosses(player)

	if boss_id.is_empty():
		wave_time_left -= delta
		if wave_time_left <= 0.0:
			return true
	else:
		wave_time_left = maxf(0.0, wave_time_left - delta)

	_spawn_timer -= delta
	if _spawn_timer <= 0.0:
		_spawn_timer = float(wave_data.get("spawn_interval", 1.05))
		_queue_wave_batch(player)
	return false


## 处理 Boss 阵亡；返回 true 表示本波所有 Boss 均已被击败
func on_enemy_killed(enemy: Node, ctx: KillContext) -> bool:
	if not (ctx.is_boss or active_bosses.has(enemy)):
		return false
	active_bosses.erase(enemy)
	active_bosses = active_bosses.filter(func(b): return is_instance_valid(b) and not b.is_dead)
	active_boss = active_bosses[0] if not active_bosses.is_empty() else null
	EventBus.request_screen_shake.emit(16.0, 0.42)
	if active_bosses.is_empty():
		AudioMgr.play_sfx("victory", 0.0)
		return true
	return false


func spawn_wave_bosses(player: PlayerActor) -> void:
	if _boss_spawned:
		return
	_boss_spawned = true

	var boss_list: Array = wave_data.get("bosses", [])
	if boss_list.is_empty():
		var single := str(wave_data.get("boss", ""))
		if not single.is_empty():
			boss_list = [single]
	if boss_list.is_empty():
		return

	var b_scale := float(wave_data.get("boss_hp_scale", 1.0))
	var first_boss: EnemyActor = null
	var rect := GameConstants.ARENA_RECT
	for idx in range(boss_list.size()):
		var bid := str(boss_list[idx])
		var side := 1.0 if idx % 2 == 0 else -1.0
		var dir := (Vector2.RIGHT if player.position.x < rect.get_center().x else Vector2.LEFT) * side
		var spawn_pos := player.position + dir * 520.0 + Vector2(0.0, (-120.0 if idx == 0 else 120.0) if boss_list.size() > 1 else 0.0)
		spawn_pos.x = clampf(spawn_pos.x, rect.position.x + 180.0, rect.end.x - 180.0)
		spawn_pos.y = clampf(spawn_pos.y, rect.position.y + 180.0, rect.end.y - 180.0)

		var boss := spawn_enemy_direct(bid, spawn_pos, b_scale, player, false)
		active_bosses.append(boss)
		GameState.save_store.mark_boss_seen(bid)
		if first_boss == null:
			first_boss = boss
		EventBus.request_spawn_fx.emit("pfx_boss_spawn", spawn_pos, 1.85, 0.0, Color(1.35, 1.15, 1.25))

	active_boss = first_boss
	EventBus.request_screen_shake.emit(12.0, 0.34)
	AudioMgr.play_sfx("explosion", 0.0)
	if first_boss != null:
		var info := DataDB.get_enemy(str(boss_list[0])).duplicate(true)
		if boss_list.size() > 1:
			var n0 := str(DataDB.get_enemy(str(boss_list[0])).get("name", "霸主")).split("·")[0].strip_edges()
			var n1 := str(DataDB.get_enemy(str(boss_list[1])).get("name", "霸主")).split("·")[0].strip_edges()
			info["name"] = "裂隙双霸主 · %s & %s" % [n0, n1]
		EventBus.boss_spawned.emit(first_boss, info)


func spawn_enemy_direct(
	eid: String,
	pos: Vector2,
	hp_scale: float,
	player: PlayerActor,
	make_elite: bool = false
) -> EnemyActor:
	var enemy := EnemyActor.new()
	_entity_layer.add_child(enemy)
	var dmg_sc := float(wave_data.get("damage_scale", 1.0))
	var spd_sc := float(wave_data.get("speed_scale", 1.0))
	var proj_sc := float(wave_data.get("proj_speed_scale", 1.0))
	enemy.setup(eid, pos, hp_scale, player, GameConstants.ARENA_RECT, make_elite, dmg_sc, spd_sc, proj_sc)
	enemies.append(enemy)
	return enemy


func spawn_interactable_direct(kind: String, pos: Vector2) -> ArenaInteractable:
	var item := ArenaInteractable.new()
	_interact_layer.add_child(item)
	item.setup(kind, pos, _biome_def.id)
	interactables.append(item)
	return item


func spawn_single_destructible(player: PlayerActor) -> void:
	var rect := GameConstants.ARENA_RECT
	var center := rect.get_center()
	var pos := Vector2.ZERO
	var found := false
	for _attempt in range(16):
		var cand := Vector2(
			randf_range(rect.position.x + 220.0, rect.end.x - 220.0),
			randf_range(rect.position.y + 200.0, rect.end.y - 200.0)
		)
		if cand.distance_to(center) < 320.0:
			continue
		if is_instance_valid(player) and cand.distance_to(player.position) < 280.0:
			continue
		var too_close := false
		for d in destructibles:
			if is_instance_valid(d) and cand.distance_to(d.position) < 280.0:
				too_close = true
				break
		if not too_close:
			pos = cand
			found = true
			break
	if not found:
		pos = Vector2(randf_range(260.0, rect.size.x - 260.0), randf_range(220.0, rect.size.y - 220.0))

	var prop := ArenaDestructible.new()
	_interact_layer.add_child(prop)
	prop.setup(_biome_def.id, pos)
	destructibles.append(prop)
	_destruct_total_spawned += 1


func _spawn_wave_interactable(player: PlayerActor) -> void:
	_interact_spawned_count += 1
	var kind := "biome_rune"
	if _interact_spawned_count == 1:
		kind = "biome_rune"
	elif _interact_spawned_count == 2:
		kind = "chest"
	else:
		kind = "heal_shrine" if GameState.hp < GameState.max_hp * 0.75 else "frenzy_shrine"

	var rect := GameConstants.ARENA_RECT
	var pos := _pick_landmark_interactable_pos(player, rect)
	spawn_interactable_direct(kind, pos)
	EventBus.request_spawn_fx.emit("pfx_collect_burst", pos, 1.35, 0.0, _biome_def.trim_color)


## 优先锚定至建筑仪式地标槽位（北圣门迎宾台、东西耳台、四庭院圣坛），强化大场景空间记忆与仪式感
func _pick_landmark_interactable_pos(player: PlayerActor, rect: Rect2) -> Vector2:
	if not _landmark_anchors.is_empty():
		var candidates: Array[Vector2] = []
		for anchor in _landmark_anchors:
			if is_instance_valid(player) and anchor.distance_to(player.position) < 340.0:
				continue
			var occupied := false
			for it_raw in interactables:
				if is_instance_valid(it_raw) and not it_raw.is_used and anchor.distance_to(it_raw.global_position) < 260.0:
					occupied = true
					break
			if not occupied:
				candidates.append(anchor)
		if not candidates.is_empty():
			var chosen: Vector2 = candidates[randi() % candidates.size()]
			var jitter := Vector2(randf_range(-42.0, 42.0), randf_range(-34.0, 34.0))
			return (chosen + jitter).clamp(rect.position + Vector2(220.0, 200.0), rect.end - Vector2(220.0, 200.0))

	var pos := Vector2(
		randf_range(rect.position.x + 280.0, rect.end.x - 280.0),
		randf_range(rect.position.y + 240.0, rect.end.y - 240.0)
	)
	if is_instance_valid(player) and pos.distance_to(player.position) < 300.0:
		var offset_dir := Vector2.RIGHT.rotated(randf() * TAU)
		pos = (player.position + offset_dir * 460.0).clamp(
			rect.position + Vector2(260.0, 220.0),
			rect.end - Vector2(260.0, 220.0)
		)
	return pos


func _queue_wave_batch(player: PlayerActor) -> void:
	var alive_count := _spawn_portals.size()
	for e in enemies:
		if is_instance_valid(e) and not e.is_dead:
			alive_count += 1
	var max_alive := int(wave_data.get("max_alive", 26))
	if alive_count >= max_alive:
		return

	var batch := mini(int(wave_data.get("batch", 2)), max_alive - alive_count)
	var pool: Array = wave_data.get("pool", [["sentinel", 1]])
	var hp_scale := float(wave_data.get("hp_scale", 1.0))
	var elite_chance := float(wave_data.get("elite_chance", 0.0))

	for _i in range(batch):
		var eid := _pick_weighted(pool)
		var pos := _tactical_spawn_pos(player)
		var make_elite := elite_chance > 0.0 and randf() < elite_chance
		if _portal_layer != null and _portal_layer.is_visible_in_tree():
			var pspr := SpriteLoader.make_fx_sprite(
				_biome_def.portal_fx,
				1.38 if make_elite else 1.15,
				Color(1.45, 0.9, 1.6, 0.98) if make_elite else Color(1.15, 1.15, 1.15, 0.96),
				false
			)
			if pspr:
				pspr.position = pos
				_portal_layer.add_child(pspr)
				pspr.play("play")
				pspr.animation_finished.connect(pspr.queue_free)
		_spawn_portals.append({
			"pos": pos,
			"eid": eid,
			"hp_scale": hp_scale,
			"is_elite": make_elite,
			"timer": 0.72,
			"max_timer": 0.72,
		})


func _update_spawn_portals(delta: float, player: PlayerActor) -> void:
	for i in range(_spawn_portals.size() - 1, -1, -1):
		var sp := _spawn_portals[i]
		sp["timer"] = float(sp["timer"]) - delta
		if float(sp["timer"]) <= 0.0:
			_spawn_portals.remove_at(i)
			spawn_enemy_direct(str(sp["eid"]), sp["pos"], float(sp["hp_scale"]), player, bool(sp.get("is_elite", false)))


func _pick_weighted(pool: Array) -> String:
	var total := 0.0
	for pair in pool:
		total += float(pair[1])
	var r := randf() * total
	for pair in pool:
		r -= float(pair[1])
		if r <= 0.0:
			return str(pair[0])
	return str(pool[0][0])


func _tactical_spawn_pos(player: PlayerActor) -> Vector2:
	var rect := GameConstants.ARENA_RECT
	var ang := randf() * TAU
	var dist := randf_range(440.0, 860.0)
	var p := player.position + Vector2.RIGHT.rotated(ang) * dist
	var m := 96.0
	p.x = clampf(p.x, rect.position.x + m, rect.end.x - m)
	p.y = clampf(p.y, rect.position.y + m, rect.end.y - m)
	if p.distance_to(player.position) < 300.0:
		p = rect.get_center() + Vector2.RIGHT.rotated(ang) * 520.0
		p.x = clampf(p.x, rect.position.x + m, rect.end.x - m)
		p.y = clampf(p.y, rect.position.y + m, rect.end.y - m)
	return p
