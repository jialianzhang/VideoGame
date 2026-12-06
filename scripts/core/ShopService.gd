class_name ShopService
extends RefCounted

## 休整商店业务服务（负责货架刷新、温和构筑保底、唯一神器去重、同页去重、禁用与锁定）

var offers: Array[ShopOffer] = []
var reroll_cost: int = GameConstants.SHOP_BASE_REROLL_COST


func open_for_wave(
	wave: int,
	inventory: SpellInventory,
	owned_artifacts: Array[String] = [],
	banished_ids: Array[String] = [],
	extra_reroll_cost: int = 0
) -> void:
	reroll_cost = GameConstants.SHOP_BASE_REROLL_COST + wave * GameConstants.SHOP_WAVE_REROLL_STEP + extra_reroll_cost
	roll_offers(true, wave, inventory, owned_artifacts, banished_ids)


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


func roll_offers(
	keep_locked: bool,
	wave: int,
	inventory: SpellInventory,
	owned_artifacts: Array[String] = [],
	banished_ids: Array[String] = []
) -> void:
	var next_offers: Array[ShopOffer] = []
	var used_keys: Dictionary = {}

	# 先预留所有锁定格子的 ID，确保同页其它格子不与锁定商品重复
	for i in range(GameConstants.SHOP_OFFER_COUNT):
		if keep_locked and i < offers.size() and offers[i].locked and not offers[i].sold:
			used_keys["%s:%s" % [offers[i].kind, offers[i].id]] = true

	for i in range(GameConstants.SHOP_OFFER_COUNT):
		if keep_locked and i < offers.size() and offers[i].locked and not offers[i].sold:
			next_offers.append(offers[i])
		else:
			var offer := _generate_single_offer(i, wave, inventory, owned_artifacts, banished_ids, used_keys)
			used_keys["%s:%s" % [offer.kind, offer.id]] = true
			next_offers.append(offer)
	offers = next_offers


func replace_offer_at(
	idx: int,
	wave: int,
	inventory: SpellInventory,
	owned_artifacts: Array[String],
	banished_ids: Array[String]
) -> void:
	if idx < 0 or idx >= offers.size():
		return
	var used_keys: Dictionary = {}
	for i in range(offers.size()):
		if i != idx and not offers[i].sold:
			used_keys["%s:%s" % [offers[i].kind, offers[i].id]] = true
	offers[idx] = _generate_single_offer(idx, wave, inventory, owned_artifacts, banished_ids, used_keys)


func get_next_wave_boss_tag(next_wave: int) -> String:
	if next_wave == 5 or next_wave == 10:
		var preview := DataDB.preview_boss_for_wave(next_wave)
		if not preview.is_empty():
			return "（BOSS：%s！）" % preview
		return "（BOSS 战！）"
	if next_wave > GameConstants.MAX_WAVES and next_wave % 5 == 0:
		return "（无尽双 BOSS 战！）"
	return ""


func _eligible_artifacts(owned_artifacts: Array[String], banished_ids: Array[String], used_keys: Dictionary) -> Array:
	var pool: Array = []
	for art in DataDB.artifacts:
		var aid := str(art.get("id", ""))
		if aid.is_empty() or banished_ids.has(aid):
			continue
		if not GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, aid):
			continue
		if bool(art.get("unique", false)) and owned_artifacts.has(aid):
			continue
		if used_keys.has("%s:%s" % [ShopOffer.KIND_ARTIFACT, aid]):
			continue
		pool.append(art)
	return pool


func _eligible_spells(inventory: SpellInventory, banished_ids: Array[String], used_keys: Dictionary) -> Array:
	var pool: Array = []
	for sp in DataDB.spells:
		var sid := str(sp.get("id", ""))
		if sid.is_empty() or banished_ids.has(sid):
			continue
		if not GameState.is_item_unlocked(ShopOffer.KIND_SPELL, sid):
			continue
		if inventory.is_spell_maxed(sid):
			continue
		if used_keys.has("%s:%s" % [ShopOffer.KIND_SPELL, sid]):
			continue
		pool.append(sp)
	if pool.is_empty():
		for sp in DataDB.spells:
			var sid := str(sp.get("id", ""))
			if not inventory.is_spell_maxed(sid):
				pool.append(sp)
	if pool.is_empty() and DataDB.spells.size() > 0:
		pool.append(DataDB.spells[0])
	return pool


func _generate_single_offer(
	slot_idx: int,
	wave: int,
	inventory: SpellInventory,
	owned_artifacts: Array[String],
	banished_ids: Array[String],
	used_keys: Dictionary
) -> ShopOffer:
	var want_artifact := (slot_idx == 3) or (slot_idx == 2 and randf() < 0.65)
	if want_artifact:
		var art_pool := _eligible_artifacts(owned_artifacts, banished_ids, used_keys)
		if art_pool.size() > 0:
			var art: Dictionary = art_pool[randi() % art_pool.size()]
			return ShopOffer.new(
				ShopOffer.KIND_ARTIFACT,
				str(art["id"]),
				1,
				int(art.get("cost", 25))
			)

	var spell_pool := _eligible_spells(inventory, banished_ids, used_keys)
	var sp: Dictionary = spell_pool[randi() % spell_pool.size()]
	var preferred_tier := 0

	# 克制版构筑保底（优先推送可升星已拥有法术，或同阵营法术）
	if randf() < 0.36 and inventory.slots.size() > 0:
		var upgradeable: Array[SpellSlot] = []
		var owned_factions: Array[String] = []
		for s in inventory.slots:
			var sd := DataDB.get_spell(s.id)
			var fac := str(sd.get("faction", ""))
			if not fac.is_empty() and not owned_factions.has(fac):
				owned_factions.append(fac)
			if s.tier < GameConstants.MAX_SPELL_TIER and not banished_ids.has(s.id) and not used_keys.has("%s:%s" % [ShopOffer.KIND_SPELL, s.id]):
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
			for candidate in spell_pool:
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
