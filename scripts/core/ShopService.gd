class_name ShopService
extends RefCounted

## 休整商店业务服务（负责货架刷新、温和构筑保底、锁定保留与刷新定价）
## 将商店概率与经济规则从 ShopPanel UI 中完全剥离，方便调参和无头单元测试。

var offers: Array[ShopOffer] = []
var reroll_cost: int = GameConstants.SHOP_BASE_REROLL_COST


func open_for_wave(wave: int, inventory: SpellInventory) -> void:
	reroll_cost = GameConstants.SHOP_BASE_REROLL_COST + wave * GameConstants.SHOP_WAVE_REROLL_STEP
	roll_offers(true, wave, inventory)


func reset() -> void:
	offers.clear()
	reroll_cost = GameConstants.SHOP_BASE_REROLL_COST


func set_custom_offers(custom_offers: Array[ShopOffer]) -> void:
	offers = custom_offers


func toggle_lock(idx: int) -> void:
	if idx < 0 or idx >= offers.size():
		return
	offers[idx].locked = not offers[idx].locked


func increment_reroll_cost() -> void:
	reroll_cost += GameConstants.SHOP_REROLL_INCREMENT


func roll_offers(keep_locked: bool, wave: int, inventory: SpellInventory) -> void:
	var next_offers: Array[ShopOffer] = []
	for i in range(GameConstants.SHOP_OFFER_COUNT):
		if keep_locked and i < offers.size() and offers[i].locked and not offers[i].sold:
			next_offers.append(offers[i])
		else:
			next_offers.append(_generate_single_offer(i, wave, inventory))
	offers = next_offers


func get_next_wave_boss_tag(next_wave: int) -> String:
	if next_wave == 5 or next_wave == 10:
		return "（BOSS 战！）"
	if next_wave > GameConstants.MAX_WAVES and next_wave % 5 == 0:
		return "（无尽双 BOSS 战！）"
	return ""


func _generate_single_offer(slot_idx: int, wave: int, inventory: SpellInventory) -> ShopOffer:
	var want_artifact := (slot_idx == 3) or (slot_idx == 2 and randf() < 0.65)
	if want_artifact and DataDB.artifacts.size() > 0:
		var art: Dictionary = DataDB.artifacts[randi() % DataDB.artifacts.size()]
		return ShopOffer.new(
			ShopOffer.KIND_ARTIFACT,
			str(art["id"]),
			1,
			int(art.get("cost", 25))
		)

	# 克制版构筑保底（约 22% 概率定向推未满 5★ 已拥有法术）；商店绝不直接出售 3★ 及以上
	var sp: Dictionary = DataDB.spells[randi() % DataDB.spells.size()]
	var preferred_tier := 0
	if randf() < 0.34 and inventory.slots.size() > 0:
		var upgradeable: Array[SpellSlot] = []
		var owned_factions: Array[String] = []
		for s in inventory.slots:
			var sd := DataDB.get_spell(s.id)
			var fac := str(sd.get("faction", ""))
			if not fac.is_empty() and not owned_factions.has(fac):
				owned_factions.append(fac)
			if s.tier < GameConstants.MAX_SPELL_TIER:
				upgradeable.append(s)

		if upgradeable.size() > 0 and randf() < 0.65:
			var pick := upgradeable[randi() % upgradeable.size()]
			sp = DataDB.get_spell(pick.id)
			if pick.tier == 1:
				preferred_tier = 1
			elif pick.tier == 2 and wave >= 5 and randf() < 0.45:
				preferred_tier = 2
			elif pick.tier >= 3 and wave >= 6 and randf() < 0.32:
				preferred_tier = 2
			else:
				preferred_tier = 1
		elif owned_factions.size() > 0:
			var fac_pool: Array = []
			for candidate in DataDB.spells:
				if owned_factions.has(str(candidate.get("faction", ""))):
					fac_pool.append(candidate)
			if fac_pool.size() > 0:
				sp = fac_pool[randi() % fac_pool.size()]

	var tier := preferred_tier
	if tier <= 0:
		tier = 1
		var r := randf()
		if wave >= 9 and r < 0.38:
			tier = 2
		elif wave >= 5 and r < 0.25:
			tier = 2

	var td := DataDB.get_spell_tier(str(sp["id"]), tier)
	return ShopOffer.new(
		ShopOffer.KIND_SPELL,
		str(sp["id"]),
		tier,
		int(td.get("cost", 18))
	)
