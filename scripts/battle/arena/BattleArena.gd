class_name BattleArena
extends Node2D

## 战斗竞技场顶层编排器（约 250 行）
## 职责：搭建 Z-Index 图层栈、串联 6 个战斗子系统、响应 EventBus 请求与管理单波生命周期。
## 各子系统职责已彻底拆分至 arena/ 目录下的独立模块。

const ARENA_RECT := GameConstants.ARENA_RECT

# 核心战斗节点与子系统
var player: PlayerActor
var spell_runner: SpellRunner
var synergy_engine: SynergyArtifactEngine
var stage_3d: ArenaStage3D

var biome_builder := ArenaBiomeBuilder.new()
var camera_rig := ArenaCameraRig.new()
var vfx_manager := ArenaVfxManager.new()
var orb_system := OrbLootSystem.new()
var combat_resolver := CombatResolver.new()
var wave_director := WaveDirector.new()

# 2D 确定性模拟层根容器（默认隐藏，纯渲染职责移交 ArenaStage3D）
var _sim_root: Node2D

# 场景 Z-Index 图层栈（BattleArena 自身不执行任何 draw 调用）
var _void_layer: Node2D
var _tile_floor_layer: TileMapLayer
var _tile_wall_layer: TileMapLayer
var _floor_decal_layer: Node2D
var _orb_layer: Node2D
var _portal_layer: Node2D
var _pillar_layer: Node2D
var _field_layer: Node2D
var _interact_layer: Node2D
var _entity_layer: Node2D
var _proj_layer: Node2D
var _micro_fx_layer: Node2D
var _fx_layer: Node2D
var _vfx_top_layer: Node2D
var _text_layer: Node2D

var wave_active: bool = false
var _wave_ending: bool = false
var _wave_end_timer: float = 0.0
var current_biome: String = GameConstants.DEFAULT_BIOME_ID
var current_biome_name: String = "暗影深渊"

# 便捷只读透传属性（供 HUD / 截图脚本 / 测试安全读取）
var camera: Camera2D:
	get:
		return camera_rig.camera
var enemies: Array:
	get:
		return wave_director.enemies
var interactables: Array:
	get:
		return wave_director.interactables
var destructibles: Array:
	get:
		return wave_director.destructibles
var active_boss: EnemyActor:
	get:
		return wave_director.active_boss
var active_bosses: Array:
	get:
		return wave_director.active_bosses
var wave_time_left: float:
	get:
		return wave_director.wave_time_left


func _ready() -> void:
	camera_rig.setup(self, false)
	_build_layer_stack()

	stage_3d = ArenaStage3D.new()
	add_child(stage_3d)
	stage_3d.set_stage_active(false)

	spell_runner = SpellRunner.new()
	spell_runner.arena = self
	add_child(spell_runner)

	synergy_engine = SynergyArtifactEngine.new()
	synergy_engine.arena = self
	add_child(synergy_engine)

	biome_builder.attach_layers(_void_layer, _tile_floor_layer, _tile_wall_layer, _floor_decal_layer, _pillar_layer)
	vfx_manager.setup(_micro_fx_layer, _fx_layer, _vfx_top_layer, _text_layer)
	orb_system.setup(_orb_layer, vfx_manager)
	combat_resolver.setup(_field_layer, _proj_layer, orb_system)
	wave_director.setup(_portal_layer, _entity_layer, _interact_layer)

	_apply_biome(GameConstants.DEFAULT_BIOME_ID)
	_connect_bus()


func _build_layer_stack() -> void:
	_sim_root = Node2D.new()
	_sim_root.visible = false
	add_child(_sim_root)

	_void_layer = _add_layer(Node2D.new(), GameConstants.Z_VOID)

	_tile_floor_layer = TileMapLayer.new()
	_tile_floor_layer.scale = Vector2(GameConstants.TILE_SCALE, GameConstants.TILE_SCALE)
	_tile_floor_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_layer(_tile_floor_layer, GameConstants.Z_TILE_FLOOR)

	_tile_wall_layer = TileMapLayer.new()
	_tile_wall_layer.scale = Vector2(GameConstants.TILE_SCALE, GameConstants.TILE_SCALE)
	_tile_wall_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_add_layer(_tile_wall_layer, GameConstants.Z_TILE_WALL)

	_floor_decal_layer = _add_layer(Node2D.new(), GameConstants.Z_FLOOR_DECAL)
	_floor_decal_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_orb_layer = _add_layer(Node2D.new(), GameConstants.Z_FLOOR_DECAL)
	_orb_layer.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST

	_portal_layer = _add_layer(Node2D.new(), GameConstants.Z_PORTAL)
	_pillar_layer = _add_layer(Node2D.new(), GameConstants.Z_PILLAR)
	_field_layer = _add_layer(Node2D.new(), GameConstants.Z_FIELD)
	_interact_layer = _add_layer(Node2D.new(), GameConstants.Z_INTERACT)
	_entity_layer = _add_layer(Node2D.new(), GameConstants.Z_ENTITY)
	_proj_layer = _add_layer(Node2D.new(), GameConstants.Z_PROJECTILE)
	_micro_fx_layer = _add_layer(Node2D.new(), GameConstants.Z_MICRO_FX)
	_fx_layer = _add_layer(Node2D.new(), GameConstants.Z_FX)
	_vfx_top_layer = _add_layer(Node2D.new(), GameConstants.Z_VFX_TOP)
	_text_layer = _add_layer(Node2D.new(), GameConstants.Z_FLOATING_TEXT)


func _add_layer(node: Node2D, z_val: int) -> Node2D:
	node.z_index = z_val
	_sim_root.add_child(node)
	return node


func _apply_biome(biome_id: String) -> void:
	var def := biome_builder.apply_biome(biome_id)
	current_biome = def.id
	current_biome_name = def.display_name
	vfx_manager.apply_biome(def)
	if stage_3d != null:
		stage_3d.apply_biome(biome_id)


func project_world_to_screen(pos_2d: Vector2, y_height: float = 0.8) -> Vector2:
	if stage_3d != null and stage_3d.visible:
		return stage_3d.project_2d_to_screen(pos_2d, y_height)
	return get_viewport().get_canvas_transform() * pos_2d


func _connect_bus() -> void:
	EventBus.request_spawn_creep.connect(_on_spawn_creep)
	EventBus.request_spawn_black_hole.connect(_on_spawn_black_hole)
	EventBus.request_spawn_fx.connect(_on_spawn_fx)
	EventBus.request_spawn_micro_fx.connect(_on_spawn_micro_fx)
	EventBus.request_aoe_damage.connect(_on_aoe_damage)
	EventBus.request_spawn_projectile.connect(_on_spawn_projectile)
	EventBus.request_screen_shake.connect(camera_rig.trigger_shake)
	EventBus.request_hit_stop.connect(camera_rig.trigger_hit_stop)
	EventBus.request_spawn_sparks.connect(_on_spawn_sparks)
	EventBus.request_floating_text.connect(_on_floating_text)
	EventBus.request_spawn_minion.connect(_on_spawn_minion)
	EventBus.request_spawn_beam_fx.connect(_on_spawn_beam_fx)
	EventBus.request_spawn_orbit_blades.connect(_on_spawn_orbit_blades)
	EventBus.request_shield_allies.connect(_on_shield_allies)
	EventBus.request_delayed_impact.connect(_on_delayed_impact)
	EventBus.request_mythic_beat.connect(_on_mythic_beat)
	EventBus.spell_cast.connect(_on_spell_cast_vfx)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.enemy_killed.connect(_on_enemy_killed)
	EventBus.player_died.connect(_on_player_died)


# ================= 波次生命周期 =================

func start_wave(wave_num: int) -> void:
	clear_arena()
	GameState.prepare_wave(wave_num)
	var biome_id := DataDB.pick_biome_for_wave(wave_num, GameState.hero_id)
	_apply_biome(biome_id)

	var wave_cfg := DataDB.get_wave(wave_num)
	wave_active = true
	_wave_ending = false
	_wave_end_timer = 0.0
	if stage_3d != null:
		stage_3d.set_stage_mode(ArenaStage3D.MODE_GAMEPLAY, biome_id, false)

	player = PlayerActor.new()
	_entity_layer.add_child(player)
	player.setup(GameState.hero_id, ARENA_RECT)
	camera_rig.snap_to(player.position)
	if stage_3d != null:
		stage_3d.snap_camera_to(player.position)

	spell_runner.reset_cooldowns()
	synergy_engine.reset_wave_timers()
	if stage_3d != null and stage_3d.biome_3d != null:
		wave_director.set_landmark_anchors(stage_3d.biome_3d.get_landmark_anchors_2d())
	wave_director.begin_wave(wave_cfg, biome_builder.current_biome_def, player)

	var is_boss_wave := not str(wave_cfg.get("boss", "")).is_empty()
	AudioMgr.play_music("boss" if is_boss_wave else "battle")
	EventBus.wave_started.emit(wave_num, wave_cfg)


func clear_arena() -> void:
	wave_active = false
	_wave_ending = false
	_wave_end_timer = 0.0
	wave_director.clear()
	combat_resolver.clear()
	orb_system.clear()
	vfx_manager.clear_transient_vfx()
	camera_rig.reset()
	if stage_3d != null:
		stage_3d.clear_transient()
		stage_3d.set_stage_active(false)

	for layer in [_portal_layer, _field_layer, _interact_layer, _entity_layer, _proj_layer]:
		if layer:
			for c in layer.get_children():
				c.queue_free()
	player = null


func _is_wave_running() -> bool:
	return wave_active and player != null


func _physics_process(delta: float) -> void:
	if _sim_root != null and _sim_root.visible:
		biome_builder.tick_environment(delta)
		vfx_manager.tick(delta)
	orb_system.tick_visuals(delta)

	if camera_rig.tick_and_check_hit_stop(delta):
		return

	if _wave_ending:
		_tick_wave_ending(delta)
		return

	if not _is_wave_running():
		return

	GameState.run_battle_seconds += delta
	camera_rig.follow(player.position)
	wave_director.prune_invalid()
	combat_resolver.prune_invalid()

	combat_resolver.update_black_holes(delta, enemies, destructibles, player, _is_wave_running)
	if not _is_wave_running():
		return

	combat_resolver.update_pending_impacts(delta, enemies, destructibles, player, _is_wave_running)
	if not _is_wave_running():
		return

	combat_resolver.update_orbit_blades(delta, player, enemies, _is_wave_running)
	if not _is_wave_running():
		return

	if wave_director.tick(delta, player, _is_wave_running):
		_finish_wave()
		return
	if not _is_wave_running():
		return

	# 冲刺穿行直接撞碎可破坏遗物
	if is_instance_valid(player) and player.is_dashing:
		for d_raw in destructibles.duplicate():
			if is_instance_valid(d_raw):
				var d: ArenaDestructible = d_raw
				if not d.is_broken and player.global_position.distance_to(d.global_position) <= d.radius + 38.0:
					combat_resolver.break_destructible(d, player)
		wave_director.prune_invalid()

	synergy_engine.tick_player_auras(delta, player)
	combat_resolver.update_creep_occupancy(player, enemies)
	combat_resolver.separate_enemies(delta, enemies)
	spell_runner.tick(delta, player, enemies)
	if not _is_wave_running():
		return

	combat_resolver.resolve_projectiles(player, enemies, destructibles, _is_wave_running)
	if not _is_wave_running():
		return

	orb_system.tick_pickup(delta, player)

	if stage_3d != null and stage_3d.visible:
		var is_boss_w := not active_bosses.is_empty()
		var wt := 0.0 if is_boss_w else clampf((10.0 - wave_time_left) / 10.0, 0.0, 1.0)
		stage_3d.set_wave_tension(wt)
		stage_3d.tick_stage(
			delta,
			player,
			camera_rig.camera.offset if camera_rig.camera else Vector2.ZERO,
			enemies,
			combat_resolver.projectiles,
			combat_resolver.ground_fields,
			combat_resolver.black_holes,
			interactables,
			destructibles,
			orb_system.orbs,
			wave_director._spawn_portals,
			combat_resolver.orbit_rings
		)


# ================= 公开调试与自动化布景接口 =================

func set_backdrop_mode(mode: int, biome_id: String, with_crossfade: bool = true) -> void:
	if stage_3d != null:
		stage_3d.set_stage_mode(mode, biome_id, with_crossfade)


func debug_spawn_enemy(eid: String, pos: Vector2, hp_scale: float = 1.6, is_elite: bool = false) -> EnemyActor:
	if player == null:
		return null
	return wave_director.spawn_enemy_direct(eid, pos, hp_scale, player, is_elite)


func debug_spawn_interactable(kind: String, pos: Vector2) -> ArenaInteractable:
	return wave_director.spawn_interactable_direct(kind, pos)


func debug_ensure_boss_spawned() -> void:
	if player != null:
		wave_director.spawn_wave_bosses(player)


# ================= EventBus 回调 =================

func _on_spawn_creep(pos: Vector2, rad: float, dmg: float, dur: float) -> void:
	if wave_active:
		combat_resolver.spawn_creep(pos, rad, dmg, dur)


func _on_spawn_black_hole(pos: Vector2, rad: float, dmg: float, dur: float) -> void:
	if wave_active:
		combat_resolver.spawn_black_hole(pos, rad, dmg, dur)


func _on_spawn_projectile(spec: ProjectileSpec) -> void:
	if wave_active:
		combat_resolver.spawn_projectile(spec)


func _on_spawn_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.spawn_fx_3d(fx_id, pos, scale_val, rotation_val, tint, false)


func _on_spawn_micro_fx(fx_id: String, pos: Vector2, scale_val: float, rotation_val: float, tint: Color) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.spawn_fx_3d(fx_id, pos, scale_val, rotation_val, tint, true)


func _on_spawn_sparks(pos: Vector2, color: Color, count: int, speed: float) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.spawn_sparks_3d(pos, color, count, speed)


func _on_floating_text(pos: Vector2, text: String, color: Color, scale_val: float) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.spawn_floating_text(pos, text, color, scale_val)


func _on_spawn_minion(eid: String, pos: Vector2, hp_scale: float) -> void:
	if wave_active and is_instance_valid(player) and enemies.size() < 96:
		var rect := GameConstants.ARENA_RECT
		var clamped := pos.clamp(rect.position + Vector2(60, 60), rect.end - Vector2(60, 60))
		wave_director.spawn_enemy_direct(eid, clamped, hp_scale, player, false)


func _on_spawn_beam_fx(from_pos: Vector2, to_pos: Vector2, width_px: float, color: Color, dur: float) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.spawn_beam_3d(from_pos, to_pos, width_px, color, dur)


func _on_spawn_orbit_blades(cfg: Dictionary) -> void:
	if wave_active:
		combat_resolver.spawn_orbit_blades(cfg)


func _on_shield_allies(pos: Vector2, rad: float, amount: float) -> void:
	if wave_active:
		combat_resolver.shield_nearby_allies(pos, rad, amount, enemies)


func _on_delayed_impact(cfg: Dictionary) -> void:
	if wave_active:
		combat_resolver.schedule_delayed_impact(cfg)


func _on_mythic_beat(pos: Vector2, faction: String, with_impact_frame: bool) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.trigger_mythic_beat(pos, faction, with_impact_frame)


func _on_spell_cast_vfx(spell: Dictionary, tier: Dictionary, origin: Vector2, target_pos: Vector2) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.vfx_3d.on_spell_cast(spell, tier, origin, target_pos)


func _on_boss_spawned(_boss: Node, _info: Dictionary) -> void:
	if stage_3d != null and stage_3d.visible:
		stage_3d.trigger_boss_entrance_drama()


func _on_aoe_damage(
	pos: Vector2,
	rad: float,
	damage: float,
	faction: String,
	tags: Array,
	knockback: float,
	frost_stacks: int,
	bonus_crit: float
) -> void:
	if wave_active:
		combat_resolver.apply_aoe_damage(
			pos, rad, damage, faction, tags, knockback, frost_stacks, bonus_crit,
			enemies, destructibles, player, _is_wave_running
		)


func _on_enemy_killed(enemy: Node, pos: Vector2, ctx: KillContext) -> void:
	if not wave_active:
		return
	orb_system.on_enemy_killed(pos, ctx)
	if wave_director.on_enemy_killed(enemy, ctx):
		_finish_wave()


func _on_player_died() -> void:
	wave_active = false
	GameState.record_run_progress(false)
	AudioMgr.stop_music()


func _finish_wave() -> void:
	if _wave_ending:
		return
	wave_active = false
	_wave_ending = true
	_wave_end_timer = 0.48
	orb_system.magnetize_all()
	# 清空尚未刷出的传送门，冻结敌方威胁，让满地灵珠爽快飞向主将
	wave_director._spawn_portals.clear()
	for e_raw in enemies:
		if is_instance_valid(e_raw) and not e_raw.is_dead:
			e_raw.queue_free()
	enemies.clear()
	for p_raw in combat_resolver.projectiles:
		if is_instance_valid(p_raw):
			p_raw.queue_free()
	combat_resolver.projectiles.clear()
	AudioMgr.play_sfx("gold", -2.0)


func _tick_wave_ending(delta: float) -> void:
	if is_instance_valid(player):
		orb_system.tick_pickup(delta, player)
	if stage_3d != null and stage_3d.visible:
		var is_boss_w := not active_bosses.is_empty()
		var wt := 0.0 if is_boss_w else clampf((10.0 - wave_time_left) / 10.0, 0.0, 1.0)
		stage_3d.set_wave_tension(wt)
		stage_3d.tick_stage(
			delta,
			player,
			Vector2.ZERO,
			[],
			[],
			combat_resolver.ground_fields,
			[],
			interactables,
			destructibles,
			orb_system.orbs,
			[]
		)
	_wave_end_timer -= delta
	if _wave_end_timer <= 0.0 or orb_system.orbs.is_empty():
		_finalize_wave_transition()


func _finalize_wave_transition() -> void:
	_wave_ending = false
	var total_bonus := orb_system.vacuum_remaining_gold() + (10 + GameState.wave * 3)
	GameState.gold += total_bonus
	wave_director.clear()

	var is_main_victory := (GameState.wave == GameState.MAX_WAVES and not GameState.endless_mode)
	GameState.record_run_progress(is_main_victory)
	EventBus.stats_changed.emit()

	if is_main_victory:
		EventBus.run_victory.emit()
	else:
		EventBus.wave_completed.emit(GameState.wave)
