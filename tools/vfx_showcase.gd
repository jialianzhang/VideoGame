extends Node

## 开发期双缓冲 PixelFX 3D 特效检视器 (tools/VfxShowcase.tscn)
## 快捷键：
##   ← / → 或 A / D : 切换 16 个法术
##   1 / 4 / 5      : 切换 1★ / 4★觉醒 / 5★神话
##   SPACE / ENTER  : 立即释放当前法术
##   B              : 切换四大生态舞台 (圣光/忍术/暗影/冰霜)
##   K              : 演示全套属性击杀特效（碎冰/灼烧/暗魂/Boss 蘑菇云+冲击帧）
##   I              : 手动触发像素冲击帧测试
##   TAB            : 开关自动轮播演示

const BIOMES := ["lyonar", "songhai", "abyssian", "vanar"]

var _arena: BattleArena
var _hud_layer: CanvasLayer
var _info_label: Label
var _spell_ids: Array[String] = []
var _spell_idx: int = 0
var _tier: int = 5
var _biome_idx: int = 0
var _auto_play: bool = false
var _auto_timer: float = 0.0
var _dummies: Array[EnemyActor] = []


func _ready() -> void:
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(GameConstants.WINDOWED_SIZE)

	for s_raw in DataDB.spells:
		if s_raw is Dictionary:
			_spell_ids.append(str(s_raw.get("id", "")))

	GameState.start_new_run("lyonar_general")
	_arena = BattleArena.new()
	add_child(_arena)
	_arena.start_wave(1)
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()

	_setup_hud()
	_spawn_training_dummies()
	_apply_current_loadout()
	_refresh_hud()

	var cap_dir := _get_capture_dir_arg()
	if not cap_dir.is_empty():
		call_deferred("_run_verification_capture", cap_dir)


func _get_capture_dir_arg() -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--capture-dir="):
			return a.substr("--capture-dir=".length())
	return ""


func _run_verification_capture(out_dir: String) -> void:
	DirAccess.make_dir_recursive_absolute(out_dir)
	AudioMgr.muted = true
	_hud_layer.visible = false
	var empty_slots: Array[SpellSlot] = []
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.spell_runner.reset_cooldowns()
	await _wait_phys(8)

	# 1. Lyonar 5★: Smite + Golden Bolts + Orbit Discs + Gold Gems + Heal Shrine + Braziers
	_arena._apply_biome("lyonar")
	_spawn_training_dummies()
	var c := _arena.player.global_position
	_arena.orb_system.spawn_orb_burst(c + Vector2(-120, 105), 8, 32, 60.0, 140.0)
	_arena.debug_spawn_interactable("heal_shrine", c + Vector2(-290, -100))
	EventBus.request_spawn_fx.emit("pfx_mythic_smite", c + Vector2(210, -25), 1.75, 0.0, Color(1.38, 1.32, 1.05))
	EventBus.request_spawn_fx.emit("pfx_holy_slash", c + Vector2(50, -10), 1.35, -0.1, Color(1.22, 1.18, 1.05))
	EventBus.request_spawn_fx.emit("pfx_holy_heal_aoe", c, 1.35, 0.0, Color(1.25, 1.18, 0.92))
	EventBus.request_spawn_orbit_blades.emit({
		"count": 5, "radius": 135.0, "damage": 20.0, "duration": 4.0, "speed": 3.5,
		"faction": "lyonar", "tags": ["spell", "orbit"], "bonus_crit": 0.0, "awakened": true, "mythic": true,
	})
	for k in range(3):
		var sp := ProjectileSpec.make_player(
			c + Vector2(30, 0), Vector2.RIGHT.rotated((k - 1) * 0.24), 520.0, 40.0, true,
			"lyonar", ["spell", "mythic"], 5, "pfx_proj_holy", 1.35, 24.0, Color(1.32, 1.24, 1.0)
		)
		EventBus.request_spawn_projectile.emit(sp)
	await _wait_phys(28) # ~0.46s: right as Smite hammer slams!
	_arena.stage_3d.vfx_3d.trigger_mythic_beat(c + Vector2(210, -25), "lyonar", false)
	await _wait_phys(3)
	await _save_shot(out_dir.path_join("01_lyonar_smite_orbs.png"))

	# 2. Songhai 5★: Meteor + Cross Slash + Fireballs + Chain Lightning + Burn Status
	_arena.clear_arena()
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.start_wave(5)
	_arena._apply_biome("songhai")
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()
	_spawn_training_dummies()
	c = _arena.player.global_position
	for d in _dummies:
		if is_instance_valid(d):
			d.burn_timer = 5.0
	EventBus.request_spawn_fx.emit("pfx_mythic_meteor", c + Vector2(210, -25), 1.62, 0.0, Color(1.35, 1.18, 1.02))
	EventBus.request_spawn_fx.emit("pfx_cross_slash", c + Vector2(-190, 95), 1.45, 0.0, Color(1.30, 1.05, 1.10))
	EventBus.request_spawn_fx.emit("pfx_blade_storm", c, 1.45, 0.0, Color(1.25, 1.05, 1.08))
	EventBus.request_spawn_beam_fx.emit(c, c + Vector2(-220, -40), 40.0, Color(1.95, 0.42, 0.58), 0.75)
	EventBus.request_spawn_fx.emit("pfx_zap_hit", c + Vector2(-220, -40), 1.25, 0.0, Color(1.85, 0.45, 0.58))
	for k in range(5):
		var sp := ProjectileSpec.make_player(
			c + Vector2(20, 0), Vector2.RIGHT.rotated((k - 2) * 0.20), 460.0, 40.0, false,
			"songhai", ["spell", "mythic"], 3, "pfx_proj_fireball", 1.22, 24.0, Color(1.25, 1.12, 1.05)
		)
		EventBus.request_spawn_projectile.emit(sp)
	await _wait_phys(34) # ~0.56s: Meteor impact & huge blast!
	await _save_shot(out_dir.path_join("02_songhai_meteor_fireballs.png"))

	# 3. Abyssian 5★: True 3D Black Hole + Dark Explosion + Creep Flames + Wraiths + Curse
	_arena.clear_arena()
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.start_wave(7)
	_arena._apply_biome("abyssian")
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()
	_spawn_training_dummies()
	c = _arena.player.global_position
	for d in _dummies:
		if is_instance_valid(d):
			d.cursed = true
	EventBus.request_spawn_black_hole.emit(c + Vector2(180, -35), 240.0, 20.0, 4.0)
	EventBus.request_spawn_creep.emit(c + Vector2(-180, 90), 105.0, 10.0, 8.0)
	EventBus.request_spawn_creep.emit(c + Vector2(40, 160), 105.0, 10.0, 8.0)
	EventBus.request_spawn_fx.emit("pfx_creep_hands", c + Vector2(-180, 90), 1.35, 0.0, Color(1.22, 1.05, 1.35))
	EventBus.request_spawn_fx.emit("pfx_shadow_nova", c + Vector2(-210, -50), 1.45, 0.0, Color(1.28, 1.05, 1.38))
	EventBus.request_spawn_fx.emit("pfx_shadow_curse", c + Vector2(270, 80), 1.25, 0.0, Color(1.25, 1.05, 1.38))
	for k in range(3):
		var sp := ProjectileSpec.make_player(
			c + Vector2(0, -30), Vector2.RIGHT.rotated(k * 1.1 - 0.5), 280.0, 30.0, false,
			"abyssian", ["spell"], 1, "pfx_proj_wraith", 1.25, 24.0, Color(1.22, 1.05, 1.35)
		)
		EventBus.request_spawn_projectile.emit(sp)
	await _wait_phys(22)
	await _save_shot(out_dir.path_join("03_abyssian_blackhole_nova.png"))

	# 4. Vanar 5★: Frost Nova + Ice Spikes + Ice Lance + Aurora Beam + Frozen Crystal Status
	_arena.clear_arena()
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.start_wave(10)
	_arena._apply_biome("vanar")
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()
	_spawn_training_dummies()
	c = _arena.player.global_position
	for d in _dummies:
		if is_instance_valid(d):
			d.frozen_timer = 5.0
	EventBus.request_spawn_fx.emit("pfx_frost_nova", c, 1.45, 0.0, Color(1.18, 1.28, 1.38))
	EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", c + Vector2(20, 0), 1.65, 0.0, Color(1.18, 1.28, 1.40))
	EventBus.request_spawn_fx.emit("pfx_mythic_ice_spikes", c + Vector2(-20, 0), 1.65, PI, Color(1.18, 1.28, 1.40))
	EventBus.request_spawn_beam_fx.emit(c, c + Vector2(380, -140), 74.0, Color(0.55, 1.65, 2.25), 0.85)
	for k in range(4):
		var sp := ProjectileSpec.make_player(
			c, Vector2.RIGHT.rotated(-0.4 + k * 0.25), 420.0, 35.0, false,
			"vanar", ["spell", "frost"], 4, "pfx_proj_ice_lance", 1.25, 24.0, Color(1.18, 1.28, 1.40)
		)
		EventBus.request_spawn_projectile.emit(sp)
	await _wait_phys(22)
	await _save_shot(out_dir.path_join("04_vanar_frost_spikes_beam.png"))

	# 5. Kills, Portals, Boss Death Mushroom & Crit Hit
	_arena.clear_arena()
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.start_wave(5)
	_arena._apply_biome("songhai")
	_arena.wave_director.wave_time_left = 9999.0
	_spawn_training_dummies()
	c = _arena.player.global_position
	_arena.wave_director._spawn_portals = [
		{"pos": c + Vector2(-260, -120), "timer": 0.35, "max_timer": 0.72, "is_elite": true},
		{"pos": c + Vector2(280, -130), "timer": 0.30, "max_timer": 0.72, "is_elite": false},
	]
	EventBus.request_spawn_fx.emit("pfx_boss_death", c + Vector2(180, 10), 1.50, 0.0, Color(1.35, 1.22, 1.05))
	EventBus.request_spawn_fx.emit("pfx_ice_shatter", c + Vector2(-190, 50), 1.35, 0.0, Color(1.15, 1.32, 1.48))
	EventBus.request_spawn_fx.emit("pfx_crit_hit", c + Vector2(-60, -120), 1.35, 0.0, Color(1.35, 1.25, 1.0))
	EventBus.request_spawn_fx.emit("pfx_dash_burst", c, 1.25, 0.0, Color(1.1, 1.25, 1.4))
	await _wait_phys(18)
	await _save_shot(out_dir.path_join("05_kills_portals_boss_blast.png"))

	# 6. Lightning Strike + Impact Frame
	_arena.clear_arena()
	GameState.set_debug_loadout(empty_slots, [], 999, 0, 0, 0)
	_arena.start_wave(8)
	_arena._apply_biome("lyonar")
	_arena.wave_director.wave_time_left = 9999.0
	_arena.wave_director._spawn_portals.clear()
	_spawn_training_dummies()
	c = _arena.player.global_position
	EventBus.request_spawn_fx.emit("pfx_mythic_lightning_holy", c + Vector2(180, -20), 1.65, 0.0, Color(1.38, 1.30, 1.02))
	await _wait_phys(28) # ~0.46s strike moment!
	_arena.stage_3d.vfx_3d.trigger_impact_frame(c + Vector2(180, -20), Color(1.0, 0.88, 0.42), true)
	await _wait_phys(2)
	await _save_shot(out_dir.path_join("06_lightning_impact_frame.png"))

	print("VFX_VERIFY_CAPTURED dir=" + out_dir)
	get_tree().quit(0)


func _wait_phys(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame


func _save_shot(abs_path: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png(abs_path)


func _setup_hud() -> void:
	_hud_layer = CanvasLayer.new()
	_hud_layer.layer = 12
	add_child(_hud_layer)

	var panel := PanelContainer.new()
	panel.position = Vector2(20, 20)
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.05, 0.06, 0.11, 0.86)
	sb.border_color = Color(0.95, 0.78, 0.34, 0.90)
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 14
	sb.content_margin_right = 14
	sb.content_margin_top = 10
	sb.content_margin_bottom = 10
	panel.add_theme_stylebox_override("panel", sb)
	_hud_layer.add_child(panel)

	_info_label = Label.new()
	_info_label.add_theme_font_override("font", UIPalette.get_cjk_font())
	_info_label.add_theme_font_size_override("font_size", 18)
	_info_label.add_theme_color_override("font_color", Color(0.96, 0.95, 0.98))
	panel.add_child(_info_label)


func _spawn_training_dummies() -> void:
	for d in _dummies:
		if is_instance_valid(d):
			d.queue_free()
	_dummies.clear()
	if _arena == null or _arena.player == null:
		return
	var center := _arena.player.global_position
	var offsets := [
		Vector2(210, -25),
		Vector2(270, 80),
		Vector2(180, 125),
		Vector2(-220, -40),
		Vector2(-195, 110),
		Vector2(40, -175),
		Vector2(-65, 180),
		Vector2(310, -120),
	]
	for i in range(offsets.size()):
		var eid := "sentinel" if i % 2 == 0 else "phantom"
		var e := _arena.debug_spawn_enemy(eid, center + offsets[i], 180.0, i == 0)
		if e != null:
			e.move_speed = 0.0
			e.contact_damage = 0.0
			_dummies.append(e)


func _apply_current_loadout() -> void:
	if _spell_ids.is_empty():
		return
	var sid := _spell_ids[_spell_idx]
	var slot := SpellSlot.new(sid, _tier, 0)
	var slots: Array[SpellSlot] = [slot]
	GameState.set_debug_loadout(slots, [], 999, 0, 0, 0)
	_arena.spell_runner.reset_cooldowns()


func _fire_current_spell() -> void:
	if _spell_ids.is_empty() or _arena == null or _arena.player == null:
		return
	if _dummies.size() < 4:
		_spawn_training_dummies()
	var sid := _spell_ids[_spell_idx]
	var spell := DataDB.get_spell(sid)
	var tier_data := DataDB.get_spell_tier(sid, _tier)
	if spell.is_empty() or tier_data.is_empty():
		return
	_arena.spell_runner._try_cast_spell(spell, tier_data, _tier, _arena.player, _arena.enemies)


func _trigger_kill_showcase() -> void:
	if _arena == null or _arena.player == null:
		return
	var c := _arena.player.global_position
	EventBus.request_spawn_fx.emit("pfx_ice_shatter", c + Vector2(-200, -50), 1.35, 0.0, Color(1.15, 1.32, 1.48))
	EventBus.request_spawn_fx.emit("pfx_kill_burn", c + Vector2(200, -50), 1.15, 0.0, Color(1.28, 1.12, 1.0))
	EventBus.request_spawn_fx.emit("pfx_kill_soul", c + Vector2(-140, 120), 1.25, 0.0, Color(1.22, 1.05, 1.38))
	EventBus.request_spawn_fx.emit("pfx_boss_death", c + Vector2(180, 90), 1.45, 0.0, Color(1.35, 1.22, 1.05))


func _process(delta: float) -> void:
	if _arena != null and _arena.wave_director != null:
		_arena.wave_director.wave_time_left = 9999.0
		_arena.wave_director._spawn_portals.clear()
	for d in _dummies:
		if is_instance_valid(d) and not d.is_dead:
			d.hp = d.max_hp
			d.move_speed = 0.0
	if _auto_play:
		_auto_timer -= delta
		if _auto_timer <= 0.0:
			_auto_timer = 1.65
			_fire_current_spell()
			_spell_idx = (_spell_idx + 1) % maxi(1, _spell_ids.size())
			_apply_current_loadout()
			_refresh_hud()


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey) or not event.pressed or event.echo:
		return
	var ke: InputEventKey = event
	match ke.keycode:
		KEY_RIGHT, KEY_D:
			_spell_idx = (_spell_idx + 1) % maxi(1, _spell_ids.size())
			_apply_current_loadout()
			_fire_current_spell()
			_refresh_hud()
		KEY_LEFT, KEY_A:
			_spell_idx = (_spell_idx - 1 + maxi(1, _spell_ids.size())) % maxi(1, _spell_ids.size())
			_apply_current_loadout()
			_fire_current_spell()
			_refresh_hud()
		KEY_1:
			_tier = 1
			_apply_current_loadout()
			_fire_current_spell()
			_refresh_hud()
		KEY_4:
			_tier = 4
			_apply_current_loadout()
			_fire_current_spell()
			_refresh_hud()
		KEY_5:
			_tier = 5
			_apply_current_loadout()
			_fire_current_spell()
			_refresh_hud()
		KEY_SPACE, KEY_ENTER:
			_fire_current_spell()
		KEY_B:
			_biome_idx = (_biome_idx + 1) % BIOMES.size()
			_arena._apply_biome(BIOMES[_biome_idx])
			_refresh_hud()
		KEY_K:
			_trigger_kill_showcase()
		KEY_I:
			if _arena != null and _arena.stage_3d != null and _arena.player != null:
				_arena.stage_3d.vfx_3d.trigger_impact_frame(_arena.player.global_position, Color(1.0, 0.9, 0.45), true)
		KEY_TAB:
			_auto_play = not _auto_play
			_auto_timer = 0.2
			_refresh_hud()
		KEY_ESCAPE:
			get_tree().quit()


func _refresh_hud() -> void:
	if _info_label == null or _spell_ids.is_empty():
		return
	var sid := _spell_ids[_spell_idx]
	var sp := DataDB.get_spell(sid)
	var sname := str(sp.get("name", sid))
	var fac := str(sp.get("faction", ""))
	var fx_id := str(sp.get("fx_id", ""))
	var tier_lbl := "★★★★★ 神话" if _tier >= 5 else ("★★★★ 觉醒" if _tier >= 4 else "★ 基础")
	_info_label.text = (
		"【双缓冲 PixelFX 3D 特效检视器】  [%d/%d] %s (%s)  |  %s  |  生态: %s  |  自动轮播: %s\n"
		+ "当前主特效: %s   ·   [←/→]切换法术  [1/4/5]星级  [SPACE]释放  [B]换生态  [K]击杀秀  [I]冲击帧  [TAB]轮播"
	) % [
		_spell_idx + 1, _spell_ids.size(), sname, fac, tier_lbl, BIOMES[_biome_idx],
		"开" if _auto_play else "关", fx_id
	]
