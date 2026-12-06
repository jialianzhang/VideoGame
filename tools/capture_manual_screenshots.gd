extends Node

## 手册与宣传图自动化截图脚本（v3.0：覆盖危险 D0-D5 选人页、裂隙大招 HUD、禁卡商店、4 大 Boss 与 4 生态 3D 宏景）

const OUT_DIR := "res://docs/manual_assets/raw"


func _ready() -> void:
	AudioMgr.muted = true
	DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_WINDOWED)
	DisplayServer.window_set_size(GameConstants.WINDOWED_SIZE)
	var scr := DisplayServer.screen_get_size()
	DisplayServer.window_set_position((scr - GameConstants.WINDOWED_SIZE) / 2)

	# 备份本地生涯存档与偏好设置，防止布景过程污染玩家真实纪录
	var had_records := FileAccess.file_exists(GameState.RECORDS_PATH)
	var saved_records_raw := FileAccess.get_file_as_string(GameState.RECORDS_PATH) if had_records else ""
	var had_settings := FileAccess.file_exists(SettingsStore.SETTINGS_PATH)
	var saved_settings_raw := FileAccess.get_file_as_string(SettingsStore.SETTINGS_PATH) if had_settings else ""

	var abs_out := ProjectSettings.globalize_path(OUT_DIR)
	DirAccess.make_dir_recursive_absolute(abs_out)

	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	var main := main_scene.instantiate()
	add_child(main)

	await _wait_frames(6)
	main.sync_ui_bounds()

	# 为主标题布景注入真实风格的生涯成就与 D0-D5 危险等级展示
	GameState.save_store.best_wave = 16
	GameState.save_store.best_kills = 486
	GameState.save_store.clears = 6
	GameState.save_store.unlocked_danger = 5
	GameState.save_store.hero_best_danger = {
		"lyonar_general": 5,
		"songhai_general": 4,
		"abyssian_general": 3,
		"vanar_general": 2,
	}
	GameState.save_store.achievements = [
		"first_clear", "perfect_dodger", "ult_master", "mythic_forger",
		"synergy_6", "endless_15", "clear_lyonar", "clear_songhai",
		"clear_abyssian", "clear_vanar", "danger_3_clear", "danger_5_clear",
	]
	GameState.save_store.seen_bosses = [
		"boss_shinkagezendo", "boss_solaris", "boss_borealjuggernaut", "boss_voidmother"
	]
	GameState.danger_level = 3
	main.title_ui.show_hero_select()
	await _wait_frames(6)

	# 1. 标题与主将选择页（展示危险 D0-D5 栏、主将皇冠徽章、图鉴与设置入口）
	await _snap("shot_01_title_select.png")

	# 后续战斗布景统一使用标准 D0 数值以便单 Boss 镜头展示
	GameState.danger_level = 0

	# 2. 战斗实况（第 8 波 · 圣光金殿 · 裂隙大招就绪 + 环绕/连锁新原型法术 + 新机制敌人与 3D 圣坛）
	main.start_run("lyonar_general")
	GameState.set_debug_loadout(
		_make_slots([
			["holy_slash", 4, 3],
			["aegis_orbit", 4, 1],
			["sun_bloom", 3, 2],
			["dawn_beam", 3, 1],
			["shadow_chain", 3, 0],
			["cross_slash", 2, 0],
		]),
		["sun_crit_prism", "frost_aegis_plate", "cyclone_mask", "greed_banner"],
		148, 186, 2, 1
	)
	GameState.ultimate_energy = GameState.ULTIMATE_MAX_ENERGY
	EventBus.ultimate_energy_changed.emit(GameState.ultimate_energy, GameState.ULTIMATE_MAX_ENERGY)
	main.arena.start_wave(8)
	await _wait_frames(3)
	_populate_combat_scene(main.arena, [
		["sentinel", Vector2(-260, -110), false],
		["bomber", Vector2(-190, 120), false],
		["phantom", Vector2(210, -135), true],
		["shielder", Vector2(280, 95), false],
		["sniper", Vector2(-360, 45), false],
		["splitter", Vector2(360, -40), false],
		["rhyno", Vector2(165, 170), false],
		["abomination", Vector2(-210, -195), true],
		["azurite_lion", Vector2(310, -190), false],
		["amu", Vector2(-145, 200), false],
	], true)
	await _simulate_action(main.arena, 1.35)
	await _snap("shot_02_battle_action.png")

	# 3. 波次休整商店（展示面板条、禁用 Banish、成就唯一史诗神器、新原型法术与星级共振羁绊）
	main.enter_shop()
	GameState.gold = 165
	GameState.ascension_shards = 3
	GameState.free_reroll_tickets = 2
	GameState.banishes_left = 2
	await _wait_frames(6)
	var deterministic_offers: Array[ShopOffer] = [
		ShopOffer.new(ShopOffer.KIND_SPELL, "holy_slash", 2, 34, false, false),
		ShopOffer.new(ShopOffer.KIND_SPELL, "aurora_beam", 2, 38, true, false),
		ShopOffer.new(ShopOffer.KIND_ARTIFACT, "star_crown", 1, 44, false, false),
		ShopOffer.new(ShopOffer.KIND_ARTIFACT, "shadow_step_ring", 1, 38, false, false),
	]
	main.shop_panel.apply_custom_offers(deterministic_offers)
	await _wait_frames(6)
	await _snap("shot_03_shop_build.png")

	# 4. 第 5 波轮换 Boss A · 绯红忍庭 · 影刃剑圣 · 禅道
	main.start_run("songhai_general")
	GameState.run_mid_boss = "boss_shinkagezendo"
	GameState.set_debug_loadout(
		_make_slots([
			["cross_slash", 4, 2],
			["shadow_chain", 3, 1],
			["phoenix_dart", 3, 1],
			["blade_storm", 3, 0],
			["warbird_lance", 2, 0],
		]),
		["shadow_step_ring", "frost_blade_dance", "gorehorn_mark"],
		92, 114, 1
	)
	main.arena.start_wave(5)
	await _wait_frames(3)
	main.arena.debug_ensure_boss_spawned()
	await _wait_frames(2)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(215, -18)
		main.arena.active_boss.hp = main.arena.active_boss.max_hp * 0.72
	_populate_combat_scene(main.arena, [
		["phantom", Vector2(-240, -120), false],
		["archer", Vector2(-340, 110), false],
		["bomber", Vector2(280, 175), false],
		["phantom", Vector2(360, -145), false],
	], true)
	await _simulate_action(main.arena, 0.90, 0.70)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(210, -12)
	await _wait_frames(2)
	await _snap("shot_04_boss_zendo.png")

	# 5. 第 10 波轮换终战 A · 极寒冰原 · 冰原巨像 · 凛冬霸主（5★神话 + 极光射线）
	main.start_run("vanar_general")
	GameState.run_final_boss = "boss_borealjuggernaut"
	GameState.set_debug_loadout(
		_make_slots([
			["flash_freeze", 5, 0],
			["aurora_beam", 4, 3],
			["warbird_lance", 4, 2],
			["winters_wake", 3, 2],
			["shadow_nova", 3, 1],
			["shadow_creep", 2, 0],
		]),
		["frost_corpse_box", "frost_blade_dance", "soul_furnace", "overload_grimoire", "snow_piercer"],
		260, 342, 4
	)
	main.arena.start_wave(10)
	await _wait_frames(3)
	main.arena.debug_ensure_boss_spawned()
	await _wait_frames(2)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(235, -18)
		main.arena.active_boss.hp = main.arena.active_boss.max_hp * 0.64
	_populate_combat_scene(main.arena, [
		["rhyno", Vector2(-265, -90), true],
		["sniper", Vector2(-360, 130), false],
		["abomination", Vector2(180, 195), false],
		["shielder", Vector2(380, 120), false],
		["bomber", Vector2(-210, -210), false],
	], true)
	await _simulate_action(main.arena, 0.90, 0.62)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(225, -12)
	await _wait_frames(2)
	await _snap("shot_05_boss_juggernaut.png")

	# 6. 第 6 波 · 暗影深渊 · 莉莉丝（蚀魂魔灵召唤流 + 分裂体/爆虫）
	main.start_run("abyssian_general")
	GameState.set_debug_loadout(
		_make_slots([
			["wraith_swarm", 4, 2],
			["shadow_creep", 4, 1],
			["shadow_nova", 3, 2],
			["curse_of_agony", 3, 1],
			["cross_slash", 2, 0],
		]),
		["crimson_crit_mask", "soul_furnace", "ghost_azalea"],
		112, 138
	)
	main.arena.start_wave(6)
	await _wait_frames(3)
	_populate_combat_scene(main.arena, [
		["sentinel", Vector2(-220, -100), false],
		["abomination", Vector2(240, -120), true],
		["splitter", Vector2(210, 130), false],
		["shielder", Vector2(-310, 95), false],
		["bomber", Vector2(-140, 180), false],
		["azurite_lion", Vector2(330, 10), false],
	], true)
	await _simulate_action(main.arena, 1.35)
	await _snap("shot_06_biome_abyssian.png")

	# 7-10. 四大 3D 生态巨构宏大全景（用于手册生态章节与 GitHub 门面画廊）
	main.start_run("lyonar_general")
	GameState.set_debug_loadout(
		_make_slots([
			["holy_slash", 4, 0],
			["aegis_orbit", 4, 0],
			["dawn_beam", 3, 0],
			["aurora_beam", 3, 0],
		]),
		["sun_crit_prism"],
		128, 48, 2, 1
	)

	# 7. 圣光金殿 · 北侧哥特大圣堂、玫瑰彩窗、云海与 48m 圣剑巨构
	await _setup_vista_shot(main, 8, "lyonar", Vector2(1856.0, 420.0))
	main.arena.debug_spawn_enemy("azurite_lion", Vector2(1420.0, 520.0), 2.0, false)
	main.arena.debug_spawn_enemy("shielder", Vector2(2280.0, 540.0), 2.0, true)
	main.arena.debug_spawn_interactable("chest", Vector2(1516.0, 516.0))
	main.arena.debug_spawn_interactable("biome_rune", Vector2(2196.0, 536.0))
	await _wait_frames(10)
	await _snap("shot_07_vista_lyonar.png")

	# 8. 绯红忍庭 · 三重递进朱红大鸟居、血月、飞檐楼阁、绯红巨樱与灵瀑
	await _setup_vista_shot(main, 3, "songhai", Vector2(1856.0, 460.0))
	main.arena.debug_spawn_enemy("phantom", Vector2(1480.0, 560.0), 2.0, false)
	main.arena.debug_spawn_enemy("bomber", Vector2(2240.0, 580.0), 2.0, false)
	main.arena.debug_spawn_interactable("biome_rune", Vector2(1856.0, 656.0))
	await _wait_frames(10)
	await _snap("shot_08_vista_songhai.png")

	# 9. 暗影深渊 · 裂隙黑曜巨门、悬链浮空巨碑、紫晶簇与紫焰暗河
	await _setup_vista_shot(main, 6, "abyssian", Vector2(1180.0, 480.0))
	main.arena.debug_spawn_enemy("splitter", Vector2(920.0, 620.0), 2.0, false)
	main.arena.debug_spawn_enemy("abomination", Vector2(1540.0, 590.0), 2.0, true)
	main.arena.debug_spawn_interactable("chest", Vector2(1120.0, 640.0))
	await _wait_frames(10)
	await _snap("shot_09_vista_abyssian.png")

	# 10. 极寒冰原 · 三重无缝冰川肋骨穹拱、动态极光苍穹与冻渊古堡
	await _setup_vista_shot(main, 7, "vanar", Vector2(1856.0, 480.0))
	main.arena.debug_spawn_enemy("rhyno", Vector2(1440.0, 610.0), 2.0, false)
	main.arena.debug_spawn_enemy("sniper", Vector2(2260.0, 620.0), 2.0, false)
	main.arena.debug_spawn_interactable("heal_shrine", Vector2(1856.0, 740.0))
	await _wait_frames(10)
	await _snap("shot_10_vista_vanar.png")

	# 11. 第 5 波轮换 Boss B · 圣光金殿 · 耀阳裁决官 · 索尔菲斯特
	main.start_run("lyonar_general")
	GameState.run_mid_boss = "boss_solaris"
	GameState.set_debug_loadout(
		_make_slots([
			["aegis_orbit", 4, 2],
			["holy_slash", 4, 1],
			["dawn_beam", 3, 1],
			["sun_bloom", 3, 0],
			["shadow_chain", 2, 0],
		]),
		["sun_crit_prism", "frost_aegis_plate", "star_crown"],
		118, 126, 2
	)
	main.arena.start_wave(5)
	await _wait_frames(3)
	main.arena.debug_ensure_boss_spawned()
	await _wait_frames(2)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(220, -16)
		main.arena.active_boss.hp = main.arena.active_boss.max_hp * 0.68
		main.arena.active_boss.add_enemy_shield(main.arena.active_boss.max_hp * 0.14)
	_populate_combat_scene(main.arena, [
		["azurite_lion", Vector2(-240, -110), false],
		["shielder", Vector2(-330, 120), false],
		["archer", Vector2(310, 165), false],
		["sentinel", Vector2(360, -135), false],
	], true)
	await _simulate_action(main.arena, 0.95, 0.65)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(215, -14)
	await _wait_frames(2)
	await _snap("shot_11_boss_solaris.png")

	# 12. 第 10 波轮换终战 B · 暗影深渊 · 虚空母巢主宰 · 暗影领主
	main.start_run("abyssian_general")
	GameState.run_final_boss = "boss_voidmother"
	GameState.set_debug_loadout(
		_make_slots([
			["wraith_swarm", 5, 0],
			["shadow_creep", 4, 3],
			["shadow_nova", 4, 2],
			["curse_of_agony", 3, 2],
			["aurora_beam", 3, 1],
			["blade_storm", 2, 0],
		]),
		["crimson_crit_mask", "soul_furnace", "frost_corpse_box", "rift_catalyst", "apex_emblem"],
		285, 368, 4
	)
	main.arena.start_wave(10)
	await _wait_frames(3)
	main.arena.debug_ensure_boss_spawned()
	await _wait_frames(2)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(235, -16)
		main.arena.active_boss.hp = main.arena.active_boss.max_hp * 0.62
	_populate_combat_scene(main.arena, [
		["splitter", Vector2(-255, -95), true],
		["bomber", Vector2(-345, 130), false],
		["abomination", Vector2(185, 190), false],
		["sniper", Vector2(380, 125), false],
		["splitling", Vector2(-190, -195), false],
	], true)
	await _simulate_action(main.arena, 0.95, 0.60)
	main.battle_hud.dismiss_boss_intro()
	if is_instance_valid(main.arena.active_boss):
		main.arena.active_boss.position = main.arena.player.position + Vector2(225, -12)
	await _wait_frames(2)
	await _snap("shot_12_boss_voidmother.png")

	# 还原本地生涯纪录与偏好设置
	if had_records:
		var rf := FileAccess.open(GameState.RECORDS_PATH, FileAccess.WRITE)
		if rf:
			rf.store_string(saved_records_raw)
			rf.close()
	elif FileAccess.file_exists(GameState.RECORDS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.RECORDS_PATH))

	if had_settings:
		var sf := FileAccess.open(SettingsStore.SETTINGS_PATH, FileAccess.WRITE)
		if sf:
			sf.store_string(saved_settings_raw)
			sf.close()
	elif FileAccess.file_exists(SettingsStore.SETTINGS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SettingsStore.SETTINGS_PATH))

	print("ALL_MANUAL_SCREENSHOTS_CAPTURED")
	get_tree().quit(0)


func _setup_vista_shot(main: Node, wave_num: int, biome_id: String, hero_pos: Vector2) -> void:
	main.arena.start_wave(wave_num)
	main.arena._apply_biome(biome_id)
	if main.battle_hud != null and main.battle_hud._biome_label != null:
		main.battle_hud._biome_label.text = "· %s" % main.arena.current_biome_name
	await _wait_frames(3)
	main.arena.wave_director._spawn_timer = 99.0
	main.arena.wave_director._spawn_portals.clear()
	for idx in range(main.arena.spell_runner._cooldowns.size()):
		main.arena.spell_runner._cooldowns[idx] = 99.0
	for e in main.arena.enemies.duplicate():
		if is_instance_valid(e):
			e.queue_free()
	main.arena.enemies.clear()
	main.arena.wave_director.active_bosses.clear()
	main.arena.wave_director.active_boss = null

	var pl: PlayerActor = main.arena.player
	pl.position = hero_pos
	pl._move_vec = Vector2.ZERO
	pl.facing_dir_2d = Vector2(0.0, 1.0)
	pl.visual_yaw = 0.0
	main.arena.stage_3d.snap_camera_to(hero_pos)
	main.battle_hud.dismiss_boss_intro()


func _make_slots(raw_list: Array) -> Array[SpellSlot]:
	var result: Array[SpellSlot] = []
	for item in raw_list:
		result.append(SpellSlot.new(str(item[0]), int(item[1]), int(item[2])))
	return result


func _populate_combat_scene(arena: BattleArena, spawns: Array, add_interactables: bool) -> void:
	var center := arena.player.position
	for entry in spawns:
		arena.debug_spawn_enemy(str(entry[0]), center + entry[1], 1.6, bool(entry[2]))
	if add_interactables:
		arena.debug_spawn_interactable("chest", center + Vector2(-270, -175))
		arena.debug_spawn_interactable("biome_rune", center + Vector2(285, 165))


func _simulate_action(arena: BattleArena, seconds: float, boss_hp_floor_ratio: float = 0.0) -> void:
	if arena.player:
		arena.player.invuln_timer = 5.0
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().process_frame
		elapsed += get_process_delta_time()
		if arena.player:
			arena.player.invuln_timer = 5.0
			arena.camera_rig.follow(arena.player.position)
		if boss_hp_floor_ratio > 0.0 and is_instance_valid(arena.active_boss):
			var floor_hp := arena.active_boss.max_hp * boss_hp_floor_ratio
			if arena.active_boss.hp < floor_hp:
				arena.active_boss.hp = floor_hp
	await _wait_frames(2)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String) -> void:
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	var full_path := ProjectSettings.globalize_path(OUT_DIR + "/" + filename)
	var err := img.save_png(full_path)
	print("Saved ", full_path, " err=", err, " size=", img.get_size())
