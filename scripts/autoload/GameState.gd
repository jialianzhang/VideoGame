extends Node

## 全局单局状态门面（Autoload）
## 内部组合 5 个职责独立的领域模块，外部代码通过清晰的接口读写运行态、属性与商店业务：
## - save_store: 本地生涯纪录持久化
## - buffs:      局内临时增益（统一计时，消除双份状态）
## - inventory:  法术槽、羁绊统计与 1★–5★ 合成/喂卡/售出
## - stats:      带脏标记缓存的数值聚合计算器
## - shop:       商店货架生成、锁定与刷新定价

const MAX_SPELL_SLOTS := GameConstants.MAX_SPELL_SLOTS
const MAX_WAVES := GameConstants.MAX_WAVES
const MAX_SPELL_TIER := GameConstants.MAX_SPELL_TIER
const RECORDS_PATH := GameConstants.RECORDS_PATH

# ================= 组合领域子模块 =================
var save_store := RunSaveStore.new()
var buffs := TempBuffState.new()
var inventory := SpellInventory.new()
var stats := StatCalculator.new()
var shop := ShopService.new()

# ================= 当前单局运行状态 =================
var hero_id: String = GameConstants.DEFAULT_HERO_ID
var wave: int = 1
var gold: int = 0
var kills: int = 0
var total_damage: float = 0.0

var hp: float = 100.0
var max_hp: float = 100.0
var shield: float = 0.0

var artifacts: Array[String] = []
var active_creep_count: int = 0
var free_rerolls_left: int = 0

var ascension_shards: int = 0
var free_reroll_tickets: int = 0
var endless_mode: bool = false

# 便捷只读属性（转发到对应子模块，保持调用侧清晰）
var spell_slots: Array[SpellSlot]:
	get:
		return inventory.slots
var synergy_counts: Dictionary:
	get:
		return inventory.synergy_counts
var best_wave: int:
	get:
		return save_store.best_wave
var best_kills: int:
	get:
		return save_store.best_kills
var clears: int:
	get:
		return save_store.clears
var last_run_new_record: bool:
	get:
		return save_store.last_run_new_record


func _ready() -> void:
	save_store.load_records()


# ================= 生涯纪录与局内生命周期 =================

func record_run_progress(is_wave10_clear: bool = false) -> void:
	save_store.record_run_progress(wave, kills, is_wave10_clear)


func start_new_run(selected_hero_id: String) -> void:
	hero_id = selected_hero_id
	var hero := DataDB.get_hero(hero_id)
	wave = 1
	gold = GameConstants.START_GOLD
	kills = 0
	total_damage = 0.0
	ascension_shards = 0
	free_reroll_tickets = 0
	endless_mode = false
	artifacts.clear()
	active_creep_count = 0
	free_rerolls_left = 0

	save_store.reset_run_flags()
	buffs.reset()
	inventory.clear()
	shop.reset()
	stats.mark_dirty()

	var start_spell: String = str(hero.get("start_spell", "holy_slash"))
	inventory.add_initial_spell(start_spell)

	max_hp = get_computed_max_hp()
	hp = max_hp
	shield = get_wave_start_shield()
	EventBus.stats_changed.emit()


func prepare_wave(wave_num: int) -> void:
	wave = wave_num
	if wave > MAX_WAVES:
		endless_mode = true
	active_creep_count = 0
	buffs.reset()
	inventory.recompute_synergies()
	stats.mark_dirty()

	max_hp = get_computed_max_hp()
	# 波次间隙回复 35% 最大生命，保证节奏流畅
	if wave > 1:
		hp = minf(max_hp, hp + max_hp * GameConstants.WAVE_HEAL_RATIO)
	else:
		hp = max_hp
	shield = get_wave_start_shield()
	EventBus.stats_changed.emit()


func prepare_shop() -> void:
	free_rerolls_left = get_free_rerolls()
	shop.open_for_wave(wave, inventory)


## 供自动化截图脚本与无头回归测试使用的公开构筑注入接口
func set_debug_loadout(
	p_spells: Array[SpellSlot],
	p_artifacts: Array[String],
	p_gold: int = -1,
	p_kills: int = -1,
	p_shards: int = -1,
	p_tickets: int = -1
) -> void:
	inventory.set_slots(p_spells)
	artifacts = p_artifacts.duplicate()
	if p_gold >= 0:
		gold = p_gold
	if p_kills >= 0:
		kills = p_kills
	if p_shards >= 0:
		ascension_shards = p_shards
	if p_tickets >= 0:
		free_reroll_tickets = p_tickets
	stats.mark_dirty()
	max_hp = get_computed_max_hp()
	hp = minf(hp, max_hp)
	EventBus.stats_changed.emit()


# ================= 临时增益与羁绊/规则查询 =================

func apply_buff(buff_id: String, duration: float) -> void:
	buffs.apply(buff_id, duration)


func tick_temp_buffs(delta: float) -> void:
	buffs.tick(delta)


func get_synergy_tier(faction: String) -> int:
	return inventory.get_synergy_tier(faction)


func has_rule(flag: String) -> bool:
	return stats.has_rule(artifacts, flag)


func count_rule(flag: String) -> int:
	return stats.count_rule(artifacts, flag)


# ================= 聚合属性查询（委托给缓存计算器） =================

func get_computed_max_hp() -> float:
	return stats.get_computed_max_hp(hero_id, artifacts)


func get_wave_start_shield() -> float:
	return stats.get_wave_start_shield(hero_id, artifacts, get_synergy_tier("lyonar"))


func get_damage_mult() -> float:
	return stats.get_damage_mult(artifacts, active_creep_count)


func get_haste() -> float:
	return stats.get_haste(artifacts)


func get_effective_haste() -> float:
	return get_haste() * (1.45 if buffs.is_active(TempBuffState.FRENZY) else 1.0)


func get_crit_chance() -> float:
	return stats.get_crit_chance(hero_id, artifacts, get_synergy_tier("songhai"), buffs)


func get_crit_dmg() -> float:
	return stats.get_crit_dmg(artifacts, buffs)


func get_move_speed(standing_on_creep: bool = false) -> float:
	return stats.get_move_speed(hero_id, artifacts, get_synergy_tier("abyssian"), buffs, standing_on_creep)


func get_dash_cooldown() -> float:
	return stats.get_dash_cooldown(hero_id, artifacts, get_synergy_tier("songhai"))


func get_area_mult() -> float:
	return stats.get_area_mult(artifacts)


func get_creep_radius_mult() -> float:
	return stats.get_creep_radius_mult(hero_id, artifacts)


func get_creep_duration_bonus() -> float:
	return stats.get_creep_duration_bonus(artifacts)


func get_freeze_duration() -> float:
	return stats.get_freeze_duration(hero_id)


func get_chilled_bonus_mult() -> float:
	return stats.get_chilled_bonus_mult(hero_id)


func get_armor() -> float:
	return stats.get_armor(artifacts)


func get_bonus_pierce() -> int:
	return stats.get_bonus_pierce(artifacts)


func get_pickup_radius() -> float:
	return stats.get_pickup_radius(artifacts)


func get_gold_mult() -> float:
	return stats.get_gold_mult(artifacts)


func get_free_rerolls() -> int:
	return stats.get_free_rerolls(artifacts)


func get_bonus_orb_chance() -> float:
	return stats.get_bonus_orb_chance(hero_id)


# ================= 商店与 1★–5★ 构筑操作 =================

func get_xp_needed(tier: int) -> int:
	return SpellInventory.get_xp_needed(tier)


func preview_spell_purchase(spell_id: String, bought_tier: int) -> Dictionary:
	return inventory.preview_purchase(spell_id, bought_tier)


func can_buy_spell(spell_id: String, bought_tier: int, price: int) -> bool:
	if gold < price:
		return false
	return inventory.can_accept_purchase(spell_id, bought_tier)


func buy_spell(spell_id: String, bought_tier: int, price: int) -> String:
	if not can_buy_spell(spell_id, bought_tier, price):
		return ""
	gold -= price
	var res := inventory.apply_purchase(spell_id, bought_tier)
	EventBus.stats_changed.emit()
	return res


func use_ascension_shard(slot_idx: int) -> String:
	if ascension_shards <= 0 or not inventory.can_use_shard_on(slot_idx):
		return ""
	ascension_shards -= 1
	var res := inventory.apply_xp_to_slot(slot_idx, 1)
	inventory.recompute_synergies()
	EventBus.stats_changed.emit()
	return res


func sell_spell(slot_idx: int) -> int:
	var refund := inventory.sell_slot(slot_idx)
	if refund <= 0:
		return 0
	gold += refund
	EventBus.stats_changed.emit()
	return refund


func buy_artifact(artifact_id: String, price: int) -> bool:
	if gold < price:
		return false
	gold -= price
	artifacts.append(artifact_id)
	stats.mark_dirty()
	var old_max := max_hp
	max_hp = get_computed_max_hp()
	if max_hp > old_max:
		hp = minf(max_hp, hp + (max_hp - old_max))
	else:
		hp = minf(hp, max_hp)
	EventBus.stats_changed.emit()
	return true


func get_total_free_rerolls() -> int:
	return free_rerolls_left + free_reroll_tickets


func reroll_shop() -> bool:
	if free_rerolls_left > 0:
		free_rerolls_left -= 1
	elif free_reroll_tickets > 0:
		free_reroll_tickets -= 1
		EventBus.stats_changed.emit()
	else:
		if gold < shop.reroll_cost:
			return false
		gold -= shop.reroll_cost
		shop.increment_reroll_cost()
	shop.roll_offers(true, wave, inventory)
	return true


# ================= 生命与护盾变更 =================

func add_shield(amount: float) -> void:
	if amount <= 0.0:
		return
	var cap := max_hp * GameConstants.SHIELD_CAP_RATIO
	shield = minf(cap, shield + amount)
	EventBus.stats_changed.emit()


func heal_player(amount: float) -> void:
	if amount <= 0.0:
		return
	var missing := maxf(0.0, max_hp - hp)
	var actual := minf(missing, amount)
	var overflow := maxf(0.0, amount - actual)
	hp += actual
	if overflow > 0.0 and get_synergy_tier("lyonar") >= 6:
		add_shield(overflow)
	EventBus.player_healed.emit(actual, overflow)
	EventBus.stats_changed.emit()
