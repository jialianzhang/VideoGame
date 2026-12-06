extends Node

## 无头自动化回归与等价性冒烟测试（覆盖 M1–M4 全部核心玩法、3D 管线、新 Boss、新法术与成就解锁）
## 运行命令：
## godot --headless --path . res://tools/SmokeTest.tscn

var _failures: Array[String] = []
var _checks: int = 0


func _ready() -> void:
	AudioMgr.muted = true

	# 备份玩家本地纪录与设置，测试结束后完整还原
	var had_records := FileAccess.file_exists(GameState.RECORDS_PATH)
	var saved_records := FileAccess.get_file_as_string(GameState.RECORDS_PATH) if had_records else ""
	var had_settings := FileAccess.file_exists(SettingsStore.SETTINGS_PATH)
	var saved_settings := FileAccess.get_file_as_string(SettingsStore.SETTINGS_PATH) if had_settings else ""

	_test_data_db()
	_test_stats_buffs_and_settings()
	_test_spell_inventory_and_synergy_resonance()
	_test_shop_unique_dedup_and_banish()
	_test_meta_achievements_and_danger()
	await _test_main_and_battle_flow()

	# 还原存档与设置
	_restore_or_remove(GameState.RECORDS_PATH, had_records, saved_records)
	_restore_or_remove(SettingsStore.SETTINGS_PATH, had_settings, saved_settings)

	if _failures.is_empty():
		print("SMOKE_TEST_PASSED checks=%d" % _checks)
		get_tree().quit(0)
	else:
		push_error("SMOKE_TEST_FAILED failures=%d/%d" % [_failures.size(), _checks])
		for msg in _failures:
			print("FAIL: ", msg)
		get_tree().quit(1)


func _restore_or_remove(path: String, had_file: bool, saved: String) -> void:
	if had_file:
		var f := FileAccess.open(path, FileAccess.WRITE)
		if f:
			f.store_string(saved)
			f.close()
	elif FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _expect(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _expect_near(actual: float, expected: float, eps: float, msg: String) -> void:
	_expect(absf(actual - expected) <= eps, "%s (actual=%.4f, expected=%.4f)" % [msg, actual, expected])


func _test_data_db() -> void:
	_expect(DataDB.heroes.size() == 4, "应加载 4 位主将")
	_expect(DataDB.spells.size() == 16, "应加载 16 个法术（含 4 个新形态）")
	_expect(DataDB.artifacts.size() == 22, "应加载 22 件神器（含 4 件成就解锁神器）")
	_expect(DataDB.waves.size() == 10, "应加载 10 波主线配置")
	_expect(DataDB.biomes.size() == 5, "应从 biomes.json 加载 5 套生态（含第 5 生态裂隙穹核）")
	for bid in ["boss_shinkagezendo", "boss_solaris", "boss_borealjuggernaut", "boss_voidmother"]:
		_expect(not DataDB.get_enemy(bid).is_empty(), "应包含 Boss 配置: " + bid)
	for mid in ["bomber", "shielder", "splitter", "splitling", "sniper"]:
		_expect(not DataDB.get_enemy(mid).is_empty(), "应包含新机制小怪配置: " + mid)

	GameState.danger_level = 0
	var w15 := DataDB.get_wave(15)
	_expect(bool(w15.get("is_endless", false)), "第 15 波应进入无尽模式")
	_expect((w15.get("bosses", []) as Array).size() == 2, "第 15 波应配置双 Boss")
	_expect(float(w15.get("damage_scale", 1.0)) > 1.3, "无尽模式怪物伤害应同步成长")

	var w20 := DataDB.get_wave(20)
	_expect((w20.get("bosses", []) as Array).has("boss_solaris"), "第 20 波无尽应轮换至新双霸主组合")

	GameState.danger_level = 5
	var w10_d5 := DataDB.get_wave(10)
	_expect((w10_d5.get("bosses", []) as Array).size() == 2, "D5 第 10 波终战应触发双终阶霸主")
	GameState.danger_level = 0


func _test_stats_buffs_and_settings() -> void:
	GameState.start_new_run("lyonar_general")
	_expect_near(GameState.max_hp, 125.0, 0.01, "圣光统帅初始最大生命应为 125")
	# 英雄原生 +1 圣光 + 初始圣辉斩 +1 = 圣光 2 阶（开局额外 20% 生命圣盾 = 25，共 20+25=45）
	_expect(GameState.get_synergy_tier("lyonar") == 2, "圣光统帅开局应因原生+1与初始法术激活圣光 2 阶")
	_expect_near(GameState.shield, 45.0, 0.01, "圣光统帅开局圣盾应为 20 + 25 = 45")

	GameState.gold = 500
	_expect(GameState.buy_artifact("overload_grimoire", 38), "应能购买过载魔典")
	_expect_near(GameState.get_haste(), 1.32, 0.001, "购买过载魔典后 haste 缓存应立即更新为 1.32")
	_expect_near(GameState.max_hp, round(125.0 * 0.82), 0.01, "购买过载魔典后最大生命按 -18% 重算")

	_expect(GameState.buy_artifact("soul_furnace", 35), "应能购买灵魂熔炉")
	_expect(not GameState.buy_artifact("soul_furnace", 35), "唯一规则神器灵魂熔炉不可重复购买")
	GameState.active_creep_count = 6
	_expect_near(GameState.get_damage_mult(), 1.30, 0.001, "6 块地砖 + 灵魂熔炉应提供 +30% 伤害")

	# 音频静音与独立音量
	AudioMgr.set_volumes(0.8, 0.7, 0.6)
	_expect_near(AudioMgr.music_volume, 0.7, 0.001, "AudioMgr 应保存独立 BGM 音量")
	AudioMgr.muted = false
	AudioMgr.play_music("menu")
	_expect(AudioMgr._last_music_track == "menu", "AudioMgr 应记录最近播放的曲目")
	AudioMgr.toggle_mute()
	_expect(AudioMgr.muted, "toggle_mute 应切换静音")
	AudioMgr.toggle_mute()
	_expect(not AudioMgr.muted, "再次 toggle_mute 应恢复非静音")
	AudioMgr.muted = true

	# 临时增益
	GameState.apply_buff(TempBuffState.FRENZY, 5.0)
	GameState.apply_buff(TempBuffState.SHADOW_BLADE, 4.0)
	_expect_near(GameState.get_effective_haste(), 1.32 * 1.45, 0.001, "狂暴应正确叠乘施法急速")
	GameState.tick_temp_buffs(5.5)
	_expect(not GameState.buffs.is_active(TempBuffState.FRENZY), "TempBuffState.tick 应清除 frenzy")


func _test_spell_inventory_and_synergy_resonance() -> void:
	GameState.start_new_run("lyonar_general")
	GameState.gold = 9999
	# 1★ + 1★ -> 2★
	_expect(GameState.buy_spell("holy_slash", 1, 16) == "merged", "双 1★ 应合并为 2★")
	_expect(GameState.spell_slots.size() == 1 and GameState.spell_slots[0].tier == 2, "合并后应为 2★")
	# 2★ + 1★ -> 2★ (1/2)，再买 1★ -> 3★（消除重复槽！）
	_expect(GameState.buy_spell("holy_slash", 1, 16) == "fed", "2★ 喂入 1★ 应推进 1/2 充能而非占新槽")
	_expect(GameState.spell_slots.size() == 1 and GameState.spell_slots[0].xp == 1, "喂入 1★ 后仍保持 1 槽")
	_expect(GameState.buy_spell("holy_slash", 1, 16) == "merged", "2★ 满 2/2 充能应升至 3★")
	_expect(GameState.spell_slots[0].tier == 3, "升阶后应为 3★")

	# 再装 2 个不同圣光法术 + 3 个忍术法术，满 6 槽
	for sid in ["dawn_beam", "sun_bloom", "cross_slash", "phoenix_dart", "blade_storm"]:
		_expect(GameState.buy_spell(sid, 1, 18) == "added", "应能装入法术 " + sid)
	_expect(GameState.spell_slots.size() == 6, "法术槽应已满 6 格")
	# 圣光：主将+1 + 3法术 = 4 点（激活 4 阶！）
	_expect(GameState.get_synergy_tier("lyonar") == 4, "主将+1 与 3 圣光法术应激活圣光 4 阶")
	_expect(GameState.get_synergy_tier("songhai") == 2, "3 忍术法术应激活忍术 2 阶")

	# 圣辉斩升 4★（+1 羁绊 -> 5 点）再升 5★（+2 羁绊 -> 6 点，无需重复卡直接开 6 阶！）
	_expect(GameState.buy_spell("holy_slash", 2, 34) == "fed", "3★ 喂 2★ 应返回 fed")
	_expect(GameState.buy_spell("holy_slash", 2, 34) == "ascended", "3★ 满 4/4 应突破 4★ 觉醒")
	_expect(int(GameState.synergy_counts["lyonar"]) == 5, "4★ 法术应额外贡献 +1 羁绊点至 5")

	GameState.ascension_shards = 6
	for _i in range(5):
		_expect(GameState.use_ascension_shard(0) == "fed", "前 5 枚残页应推进 4★→5★ 充能")
	_expect(GameState.use_ascension_shard(0) == "mythic", "第 6 枚残页应突破 5★ 神话")
	_expect(GameState.get_synergy_tier("lyonar") == 6, "5★ 神话法术应共振激活圣光 6 阶羁绊")
	_expect(not GameState.can_buy_spell("holy_slash", 1, 16), "已满 5★ 法术不应允许继续重复购买")


func _test_shop_unique_dedup_and_banish() -> void:
	GameState.start_new_run("songhai_general")
	GameState.gold = 500
	GameState.free_reroll_tickets = 1
	GameState.buy_artifact("crimson_crit_mask", 40)
	GameState.prepare_shop()
	_expect(GameState.shop.offers.size() == 4, "商店应生成 4 格商品")

	# 验证同页 4 格无重复、且不包含已持有的唯一神器 crimson_crit_mask
	var seen_keys: Dictionary = {}
	for of in GameState.shop.offers:
		var k := "%s:%s" % [of.kind, of.id]
		_expect(not seen_keys.has(k), "商店同页不应出现重复商品: " + k)
		seen_keys[k] = true
		_expect(of.id != "crimson_crit_mask", "商店不应再次刷出已持有的唯一神器")

	# 禁用功能测试
	var before_id := GameState.shop.offers[0].id
	var ban_before := GameState.banishes_left
	_expect(GameState.banish_shop_offer(0), "应能成功禁用商店第 0 格商品")
	_expect(GameState.banishes_left == ban_before - 1, "禁用次数应扣减 1")
	_expect(GameState.banished_ids.has(before_id), "被禁用 ID 应写入 banished_ids")
	_expect(GameState.shop.offers[0].id != before_id, "禁用后该格应立刻补刷为新商品")


func _test_meta_achievements_and_danger() -> void:
	GameState.save_store.achievements.clear()
	GameState.save_store.unlocked_danger = 0
	_expect(not GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, "apex_emblem"), "通关前霸主征印应为锁定状态")
	GameState.save_store.record_run_progress(10, 320, true, "lyonar_general", 0, 6, 4, true, true)
	_expect(GameState.save_store.unlocked_danger >= 1, "通关 D0 应自动解锁危险 D1")
	_expect(GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, "apex_emblem"), "通关后应解锁史诗神器霸主征印")
	_expect(GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, "dodge_mirror"), "5 次精准闪避应解锁镜影残羽")
	_expect(GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, "rift_catalyst"), "3 次大招应解锁裂隙催化剂")
	_expect(GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, "star_crown"), "合成 5★ 神话应解锁星冕冠环")


func _test_main_and_battle_flow() -> void:
	var cap_script: Variant = load("res://tools/capture_manual_screenshots.gd")
	_expect(cap_script != null, "capture_manual_screenshots.gd 应无语法错误可加载")

	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	_expect(main_scene != null, "Main.tscn 应成功加载")
	var main := main_scene.instantiate()
	add_child(main)
	await _wait_frames(3)
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_TITLE, "初始应在标题选择页")

	# 校验莉莉丝额外爆珠真实增收 + 精准闪避 + 裂隙大招 + 暂停菜单
	main.start_run("abyssian_general")
	main.arena.player.invuln_timer = 10.0
	var test_ctx := KillContext.new("sentinel", false, false, 4, false, false, false)
	# 模拟多次击杀确认存在单次产出超过基础 4 灵珠的额外爆珠
	var max_drop := 0
	for _k in range(25):
		main.arena.orb_system.orbs.clear()
		main.arena.orb_system.on_enemy_killed(main.arena.player.position, test_ctx)
		var sum_v := 0
		for o in main.arena.orb_system.orbs:
			sum_v += int(o["value"])
		max_drop = maxi(max_drop, sum_v)
	_expect(max_drop > 4, "莉莉丝额外爆珠被动应真实提高总灵珠收益（max_drop=%d）" % max_drop)

	# 精准闪避 + 裂隙大招
	main.arena.player.dash_iframe_timer = 0.25
	_expect(main.arena.player.try_trigger_perfect_dodge(main.arena.player.position + Vector2(20, 0)), "无敌帧内应成功触发精准闪避")
	_expect(GameState.perfect_dodges >= 1, "精准闪避计数应增加")
	GameState.add_ultimate_energy(100.0)
	_expect(main.arena.player.trigger_ultimate(), "满能量应成功释放主将裂隙大招")
	_expect(GameState.ultimates_used >= 1, "裂隙大招计数应增加")

	# 暂停弹窗切换
	main.open_settings_modal(true)
	_expect(get_tree().paused and main.pause_modal.visible, "暂停弹窗打开时应暂停游戏树")
	main.close_pause_modal()
	_expect(not get_tree().paused and not main.pause_modal.visible, "关闭暂停弹窗应恢复游戏树")

	# 全 4 个新形态 5★ 法术（orbit / chain / summon / beam）+ 新小怪 + 精英词缀实战演练
	main.start_run("vanar_general")
	var new_archetypes: Array[SpellSlot] = [
		SpellSlot.new("aegis_orbit", 5, 0),
		SpellSlot.new("shadow_chain", 5, 0),
		SpellSlot.new("wraith_swarm", 5, 0),
		SpellSlot.new("aurora_beam", 5, 0),
		SpellSlot.new("flash_freeze", 4, 0),
		SpellSlot.new("holy_slash", 4, 0),
	]
	GameState.set_debug_loadout(new_archetypes, ["star_crown", "apex_emblem", "dodge_mirror", "rift_catalyst"], 500, 0, 2, 1)
	main.arena.start_wave(7)
	main.arena.player.invuln_timer = 10.0
	for pair in [["bomber", Vector2(110, 0)], ["shielder", Vector2(-130, 50)], ["splitter", Vector2(40, -110)], ["sniper", Vector2(190, 90)]]:
		main.arena.debug_spawn_enemy(str(pair[0]), main.arena.player.position + pair[1], 1.0, str(pair[0]) == "splitter")
	await _wait_frames(35)
	_expect(GameState.total_damage > 0.0 and not GameState.damage_by_source.is_empty(), "4 种新形态法术与新机制小怪实战应记录分来源伤害")

	# 验证极寒无 2 羁绊时也能冻结（用非冰霜英雄单带冰枪叠 3 层）
	main.start_run("lyonar_general")
	main.arena.start_wave(1)
	var dummy_e: EnemyActor = main.arena.debug_spawn_enemy("rhyno", main.arena.player.position + Vector2(300, 0), 2.0, false)
	dummy_e.take_damage(10.0, false, "vanar", ["spell"], Vector2.ZERO, 0.0, 3)
	_expect(dummy_e.frozen_timer > 0.0, "任意法术叠满 3 层霜寒应能直接触发基础冻结")

	# 验证 2 位新 Boss（耀阳裁决官 + 虚空母巢主宰）与禅道精确 135px 预警
	GameState.run_mid_boss = "boss_solaris"
	main.arena.start_wave(5)
	main.arena.debug_ensure_boss_spawned()
	_expect(main.arena.active_bosses.size() == 1 and main.arena.active_boss.enemy_id == "boss_solaris", "第 5 波轮换应生成圣光新 Boss 耀阳裁决官")
	await _wait_frames(12)

	GameState.run_final_boss = "boss_voidmother"
	main.arena.start_wave(10)
	main.arena.debug_ensure_boss_spawned()
	_expect(main.arena.active_bosses.size() == 1 and main.arena.active_boss.enemy_id == "boss_voidmother", "第 10 波轮换应生成暗影新 Boss 虚空母巢主宰")
	await _wait_frames(12)

	# 验证禅道预警半径 = 实际命中半径 135px
	var zendo_beh := BossZendoBehavior.new()
	_expect_near(BossZendoBehavior.BLINK_SLASH_RADIUS, 135.0, 0.01, "禅道预警与命中半径应统一为 135px")
	var _unused_zb := zendo_beh

	# 验证无尽第 20 波新双霸主与第 5 生态「裂隙穹核」独占规则
	_expect(DataDB.biomes.has("rift_core"), "DataDB 应加载第 5 终极生态 rift_core")
	GameState.danger_level = 5
	_expect(DataDB.pick_biome_for_wave(10, "lyonar_general") == "rift_core", "D5 第 10 波双霸主应固定切入裂隙穹核")
	GameState.danger_level = 0
	_expect(DataDB.pick_biome_for_wave(10, "lyonar_general") != "rift_core", "D0 第 10 波不应触发裂隙穹核")
	_expect(DataDB.pick_biome_for_wave(15, "lyonar_general") == "rift_core", "无尽第 15 波双 Boss 应切入裂隙穹核")
	_expect(DataDB.pick_biome_for_wave(12, "lyonar_general") != "rift_core", "无尽普通波应保持四阵营轮换")

	# 验证 5 套生态 + Boss 二阶段异变 + 32 槽战痕池 + 3 档画质 + 标题/商店 3D 实景模式零报错
	var showcase_script: Variant = load("res://tools/stage_showcase.gd")
	_expect(showcase_script != null, "stage_showcase.gd 应无语法错误可加载")
	for bid in ["lyonar", "songhai", "abyssian", "vanar", "rift_core"]:
		main.arena._apply_biome(bid)
		main.arena.stage_3d.debug_set_boss_drama_peak(true, true)
		EventBus.request_spawn_ground_scar.emit(GameConstants.ARENA_RECT.get_center(), "holy", 180.0, Color.WHITE)
		await _wait_frames(2)
	for qt in [SettingsStore.QUALITY_PERFORMANCE, SettingsStore.QUALITY_BALANCED, SettingsStore.QUALITY_CINEMATIC]:
		GameState.settings.graphics_quality = qt
		GameState.settings.apply_runtime()
	_expect(GameState.settings.graphics_quality == SettingsStore.QUALITY_CINEMATIC, "画质档位应支持切换并最终保持电影档")

	# 验证星穹共鸣临时 Buff 正常加成伤害与暴击
	var dmg_before := GameState.get_damage_mult()
	var crit_before := GameState.get_crit_chance()
	GameState.apply_buff(TempBuffState.ASTRAL_RESONANCE, 6.0)
	_expect(GameState.get_damage_mult() > dmg_before * 1.20, "星穹共鸣应提供 +25% 伤害加成")
	_expect(GameState.get_crit_chance() >= crit_before + 0.14 or crit_before >= 0.94, "星穹共鸣应提供 +15% 暴击率")

	main.arena.start_wave(20)
	main.arena.debug_ensure_boss_spawned()
	_expect(main.arena.current_biome == "rift_core", "无尽第 20 波应自动加载裂隙穹核生态")
	_expect(main.arena.active_bosses.size() == 2, "无尽第 20 波应生成新双霸主")
	await _wait_frames(8)

	main.enter_shop()
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_SHOP, "enter_shop 应切到商店页")
	_expect(main.arena.stage_3d.visible and main.arena.stage_3d.stage_mode == ArenaStage3D.MODE_SHOP_PREVIEW, "商店页应保持 3D 舞台处于 SHOP_PREVIEW 模式")
	main._on_run_victory()
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_TITLE, "通关应展示结算界面")
	_expect(main.arena.stage_3d.visible and main.arena.stage_3d.stage_mode == ArenaStage3D.MODE_TITLE_ORBIT, "标题/结算页应保持 3D 舞台处于 TITLE_ORBIT 模式")
	main.title_ui._codex_modal.open_codex()
	_expect(main.title_ui._codex_modal.visible, "游戏内典藏图鉴弹窗应正常打开")
	await _wait_frames(3)
	main.queue_free()
	await _wait_frames(2)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame
