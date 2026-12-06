extends Node

## 无头自动化回归与等价性冒烟测试
## 运行命令：
## godot --headless --path . res://tools/SmokeTest.tscn

var _failures: Array[String] = []
var _checks: int = 0


func _ready() -> void:
	AudioMgr.muted = true

	# 备份玩家本地纪录，测试结束后完整还原
	var had_records := FileAccess.file_exists(GameState.RECORDS_PATH)
	var saved_records := FileAccess.get_file_as_string(GameState.RECORDS_PATH) if had_records else ""

	_test_data_db()
	_test_stats_and_buffs()
	_test_spell_inventory_and_ascension()
	_test_shop_service()
	await _test_main_and_battle_flow()

	# 还原存档
	if had_records:
		var f := FileAccess.open(GameState.RECORDS_PATH, FileAccess.WRITE)
		if f:
			f.store_string(saved_records)
			f.close()
	elif FileAccess.file_exists(GameState.RECORDS_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.RECORDS_PATH))

	if _failures.is_empty():
		print("SMOKE_TEST_PASSED checks=%d" % _checks)
		get_tree().quit(0)
	else:
		push_error("SMOKE_TEST_FAILED failures=%d/%d" % [_failures.size(), _checks])
		for msg in _failures:
			print("FAIL: ", msg)
		get_tree().quit(1)


func _expect(cond: bool, msg: String) -> void:
	_checks += 1
	if not cond:
		_failures.append(msg)


func _expect_near(actual: float, expected: float, eps: float, msg: String) -> void:
	_expect(absf(actual - expected) <= eps, "%s (actual=%.4f, expected=%.4f)" % [msg, actual, expected])


func _test_data_db() -> void:
	_expect(DataDB.heroes.size() == 4, "应加载 4 位主将")
	_expect(DataDB.spells.size() == 12, "应加载 12 个法术")
	_expect(DataDB.artifacts.size() == 18, "应加载 18 件神器")
	_expect(DataDB.waves.size() == 10, "应加载 10 波主线配置")
	_expect(DataDB.biomes.size() == 4, "应从 biomes.json 加载 4 套生态")

	var lyonar_bm := DataDB.get_biome("lyonar")
	_expect(lyonar_bm.display_name == "圣光金殿", "lyonar 生态名称正确")
	_expect(lyonar_bm.trim_color.r > 1.4, "biomes.json 保留了 HDR >1.0 泛光色值")
	_expect(lyonar_bm.prop_name == "圣光金瓮", "lyonar 可破坏物配置已并入 BiomeDef")
	_expect(lyonar_bm.rune_title == "圣盾符阵", "lyonar 符阵配置已并入 BiomeDef")

	var w15 := DataDB.get_wave(15)
	_expect(bool(w15.get("is_endless", false)), "第 15 波应进入无尽模式")
	_expect((w15.get("bosses", []) as Array).size() == 2, "第 15 波应配置双 Boss")


func _test_stats_and_buffs() -> void:
	GameState.start_new_run("lyonar_general")
	_expect_near(GameState.max_hp, 125.0, 0.01, "圣光统帅初始最大生命应为 125")
	_expect_near(GameState.shield, 20.0, 0.01, "圣光统帅 1 圣光法术开局圣盾应为 20")

	# 买过载魔典（haste +0.32, max_hp_mult -0.18）与灵魂熔炉（creep_scales_damage）
	GameState.gold = 500
	_expect(GameState.buy_artifact("overload_grimoire", 38), "应能购买过载魔典")
	_expect_near(GameState.get_haste(), 1.32, 0.001, "购买过载魔典后 haste 缓存应立即更新为 1.32")
	_expect_near(GameState.max_hp, round(125.0 * 0.82), 0.01, "购买过载魔典后最大生命按 -18% 重算")

	_expect(GameState.buy_artifact("soul_furnace", 35), "应能购买灵魂熔炉")
	GameState.active_creep_count = 6
	_expect_near(GameState.get_damage_mult(), 1.30, 0.001, "6 块地砖 + 灵魂熔炉应提供 +30% 伤害")

	# 验证统一 TempBuffState（包含 frenzy）
	GameState.apply_buff(TempBuffState.FRENZY, 5.0)
	GameState.apply_buff(TempBuffState.SHADOW_BLADE, 4.0)
	_expect_near(GameState.get_effective_haste(), 1.32 * 1.45, 0.001, "狂暴应正确叠乘施法急速")
	_expect_near(GameState.get_crit_chance(), 0.08 + 0.25, 0.001, "影刃符阵应提供 +25% 暴击率")
	GameState.tick_temp_buffs(5.5)
	_expect(not GameState.buffs.is_active(TempBuffState.FRENZY), "TempBuffState.tick 应正确倒计时清除 frenzy")
	_expect(not GameState.buffs.is_active(TempBuffState.SHADOW_BLADE), "TempBuffState.tick 应清除 shadow_blade")


func _test_spell_inventory_and_ascension() -> void:
	GameState.start_new_run("lyonar_general")
	GameState.gold = 9999
	# 初始已有 1★ holy_slash，再买 1★ 自动合并为 2★
	_expect(GameState.buy_spell("holy_slash", 1, 16) == "merged", "双 1★ 应自动二合一为 2★")
	_expect(GameState.spell_slots.size() == 1 and GameState.spell_slots[0].tier == 2, "合并后应为 2★")

	# 再买 2★ 合并为 3★
	_expect(GameState.buy_spell("holy_slash", 2, 34) == "merged", "双 2★ 应自动二合一为 3★")
	_expect(GameState.spell_slots[0].tier == 3, "合并后应为 3★")

	# 填满其余 5 槽，验证满 6 槽依然可向 3★ 喂卡升星
	for sid in ["dawn_beam", "sun_bloom", "cross_slash", "phoenix_dart", "blade_storm"]:
		_expect(GameState.buy_spell(sid, 1, 18) == "added", "应能装入法术 " + sid)
	_expect(GameState.spell_slots.size() == 6, "法术槽应已满 6 格")
	_expect(GameState.get_synergy_tier("lyonar") == 2, "3 个圣光法术应激活圣光 2 阶")
	_expect(GameState.get_synergy_tier("songhai") == 2, "3 个忍术法术应激活忍术 2 阶")

	# 3★ -> 4★ 需 4 充能：喂 2★ (+2) -> fed，再喂 2★ (+2) -> ascended (4★)
	_expect(GameState.can_buy_spell("holy_slash", 2, 34), "满 6 槽仍应允许购买同名卡喂给 3★")
	_expect(GameState.buy_spell("holy_slash", 2, 34) == "fed", "第 1 张 2★ 喂入应返回 fed")
	_expect(GameState.spell_slots[0].xp == 2, "3★ 充能应为 2/4")
	_expect(GameState.buy_spell("holy_slash", 2, 34) == "ascended", "第 2 张 2★ 喂入应突破 4★")
	_expect(GameState.spell_slots[0].tier == 4 and GameState.spell_slots[0].xp == 0, "突破后应为 4★ 0/6")

	# 4★ -> 5★ 需 6 充能：用 6 枚残页突破 5★ 神话
	GameState.ascension_shards = 6
	for _i in range(5):
		_expect(GameState.use_ascension_shard(0) == "fed", "前 5 枚残页应推进充能")
	_expect(GameState.use_ascension_shard(0) == "mythic", "第 6 枚残页应突破 5★ 神话")
	_expect(GameState.spell_slots[0].tier == 5, "最终星级应为 5★")

	# 售出退款校验
	var gold_before := GameState.gold
	var refund := GameState.sell_spell(5)
	_expect(refund >= 8 and GameState.gold == gold_before + refund, "售出法术应正确返还灵珠")
	_expect(GameState.spell_slots.size() == 5, "售出后剩余 5 槽")


func _test_shop_service() -> void:
	GameState.start_new_run("songhai_general")
	GameState.gold = 100
	GameState.free_reroll_tickets = 1
	GameState.prepare_shop()
	_expect(GameState.shop.offers.size() == 4, "商店应生成 4 格商品")
	GameState.shop.toggle_lock(0)
	var locked_id := GameState.shop.offers[0].id
	_expect(GameState.reroll_shop(), "应优先消耗免费刷新券刷新")
	_expect(GameState.free_reroll_tickets == 0, "刷新券应扣除 1 张")
	_expect(GameState.shop.offers[0].id == locked_id and GameState.shop.offers[0].locked, "锁定商品刷新后应保留")


func _test_main_and_battle_flow() -> void:
	var cap_script: Variant = load("res://tools/capture_manual_screenshots.gd")
	_expect(cap_script != null, "capture_manual_screenshots.gd 应无语法错误可加载")

	var main_scene: PackedScene = load("res://scenes/Main.tscn")
	_expect(main_scene != null, "Main.tscn 应成功加载")
	var main := main_scene.instantiate()
	add_child(main)
	await _wait_frames(3)
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_TITLE, "初始应在标题选择页")

	# 启动正常第 1 波战斗并模拟施法、击杀、灵珠、机关、可破坏物
	main.start_run("abyssian_general")
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_BATTLE, "开局应切到战斗页")
	_expect(main.arena.wave_active and main.arena.player != null, "第 1 波竞技场与主将应就绪")
	main.arena.player.invuln_timer = 10.0

	var target: EnemyActor = main.arena.debug_spawn_enemy("amu", main.arena.player.position + Vector2(120, 0), 0.5, false)
	_expect(target != null, "公开布景接口应成功生成敌人")
	main.arena.debug_spawn_interactable("chest", main.arena.player.position + Vector2(10, 0))
	await _wait_frames(20)
	_expect(GameState.ascension_shards >= 1, "触发裂隙宝箱后应获得升星残页")

	# 测试全 4 阵营 5★ 神话法术 + 跨阵营神器 + 周期光环 + 生态可破坏物全链路执行无报错
	main.start_run("vanar_general")
	var mythic_slots_a: Array[SpellSlot] = [
		SpellSlot.new("holy_slash", 5, 0),
		SpellSlot.new("sun_bloom", 5, 0),
		SpellSlot.new("dawn_beam", 5, 0),
		SpellSlot.new("cross_slash", 5, 0),
		SpellSlot.new("phoenix_dart", 5, 0),
		SpellSlot.new("blade_storm", 5, 0),
	]
	GameState.set_debug_loadout(
		mythic_slots_a,
		["shadow_step_ring", "frost_corpse_box", "crimson_crit_mask", "frost_aegis_plate", "sun_crit_prism", "frost_blade_dance", "soul_furnace"],
		500, 0, 2, 1
	)
	main.arena.start_wave(8)  # 圣光金殿
	main.arena.player.invuln_timer = 10.0
	for off in [Vector2(90, 0), Vector2(-110, 40), Vector2(0, -100), Vector2(140, 80)]:
		main.arena.debug_spawn_enemy("rhyno", main.arena.player.position + off, 1.0, false)
	await _wait_frames(30)

	var mythic_slots_b: Array[SpellSlot] = [
		SpellSlot.new("shadow_creep", 5, 0),
		SpellSlot.new("shadow_nova", 5, 0),
		SpellSlot.new("curse_of_agony", 5, 0),
		SpellSlot.new("flash_freeze", 5, 0),
		SpellSlot.new("warbird_lance", 5, 0),
		SpellSlot.new("winters_wake", 5, 0),
	]
	GameState.set_debug_loadout(
		mythic_slots_b,
		["shadow_step_ring", "frost_corpse_box", "crimson_crit_mask", "frost_aegis_plate", "sun_crit_prism", "frost_blade_dance", "soul_furnace"],
		500, 0, 2, 1
	)
	main.arena.start_wave(10)  # 极寒冰原 + 冰原巨像
	main.arena.player.invuln_timer = 10.0
	main.arena.debug_ensure_boss_spawned()
	for off in [Vector2(100, 0), Vector2(-120, -40), Vector2(60, 110)]:
		main.arena.debug_spawn_enemy("sentinel", main.arena.player.position + off, 0.8, true)
	await _wait_frames(35)
	_expect(GameState.total_damage > 0.0, "全 5★ 神话法术实战模拟应正常造成伤害")

	# 测试第 5 波 Boss（禅道）与第 15 波无尽双 Boss
	main.arena.start_wave(5)
	main.arena.debug_ensure_boss_spawned()
	_expect(main.arena.active_bosses.size() == 1, "第 5 波应生成 1 名 Boss")
	await _wait_frames(8)

	main.arena.start_wave(15)
	main.arena.debug_ensure_boss_spawned()
	_expect(main.arena.active_bosses.size() == 2, "第 15 波无尽应生成双 Boss")
	await _wait_frames(8)

	# 切回商店页并清理
	main.enter_shop()
	_expect(main.router.get_active_screen_id() == ScreenRouter.SCREEN_SHOP, "enter_shop 应切到商店页")
	await _wait_frames(3)
	main.queue_free()
	await _wait_frames(2)


func _wait_frames(n: int) -> void:
	for _i in range(n):
		await get_tree().physics_frame
