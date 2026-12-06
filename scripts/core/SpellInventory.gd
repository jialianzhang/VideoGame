class_name SpellInventory
extends RefCounted

## 法术槽位背包、星级共振羁绊统计与 1★–5★ 专槽升星/觉醒/神话合成规则引擎
## 规则：
## - 主将出身阵营原生提供 +1 羁绊点
## - 每种法术仅占 1 槽专注升星（不塞重复卡），基础 +1 羁绊；4★ 觉醒额外 +1（共 2 点）、5★ 神话额外 +2（共 3 点）
## - 1★+1★ 二合一升 2★；2★→3★ 需 2 充能（2★直合或 2 张 1★）；3★→4★ 需 4 充能；4★→5★ 需 6 充能

var slots: Array[SpellSlot] = []
var synergy_counts: Dictionary = {}
var hero_faction: String = ""


func _init() -> void:
	clear()


func clear() -> void:
	slots.clear()
	recompute_synergies()


func set_hero_faction(faction: String) -> void:
	hero_faction = faction
	recompute_synergies()


func set_slots(new_slots: Array[SpellSlot]) -> void:
	slots = new_slots
	recompute_synergies()


func add_initial_spell(spell_id: String) -> void:
	slots.append(SpellSlot.new(spell_id, 1, 0))
	recompute_synergies()


func recompute_synergies() -> void:
	synergy_counts.clear()
	for fac in GameConstants.FACTIONS:
		synergy_counts[fac] = 0
	if not hero_faction.is_empty() and synergy_counts.has(hero_faction):
		synergy_counts[hero_faction] = int(synergy_counts[hero_faction]) + 1
	for slot in slots:
		var sp := DataDB.get_spell(slot.id)
		var fac: String = str(sp.get("faction", ""))
		if synergy_counts.has(fac):
			var contrib := 3 if slot.tier >= 5 else (2 if slot.tier == 4 else 1)
			synergy_counts[fac] = int(synergy_counts[fac]) + contrib


func get_synergy_tier(faction: String) -> int:
	var c: int = int(synergy_counts.get(faction, 0))
	if c >= 6:
		return 6
	if c >= 4:
		return 4
	if c >= 2:
		return 2
	return 0


func build_signature() -> String:
	var parts: PackedStringArray = []
	for slot in slots:
		parts.append(slot.signature())
	return "|".join(parts)


static func get_xp_needed(tier: int) -> int:
	if tier == 2:
		return GameConstants.ASCEND_XP_T2
	if tier == 3:
		return GameConstants.ASCEND_XP_T3
	if tier == 4:
		return GameConstants.ASCEND_XP_T4
	return 0


func find_slot_by_id(spell_id: String) -> int:
	for i in range(slots.size()):
		if slots[i].id == spell_id:
			return i
	return -1


func is_spell_maxed(spell_id: String) -> bool:
	var idx := find_slot_by_id(spell_id)
	return idx != -1 and slots[idx].tier >= GameConstants.MAX_SPELL_TIER


func preview_purchase(spell_id: String, bought_tier: int) -> Dictionary:
	var idx := find_slot_by_id(spell_id)
	if idx != -1:
		var slot := slots[idx]
		if slot.tier >= GameConstants.MAX_SPELL_TIER:
			return {"action": "maxed", "slot_idx": idx, "old_tier": slot.tier, "new_tier": slot.tier}

		# 1★ 买 1★：同阶直接二合一升 2★
		if slot.tier == 1 and bought_tier == 1:
			return {
				"action": "merge",
				"slot_idx": idx,
				"old_tier": 1,
				"new_tier": 2,
				"old_xp": 0,
				"new_xp": 0,
				"req_xp": 0,
				"xp_gain": 1,
			}

		# 1★ 买 2★：直接跃升至 2★ 并携带 1/2 充能迈向 3★
		if slot.tier == 1 and bought_tier >= 2:
			return {
				"action": "merge",
				"slot_idx": idx,
				"old_tier": 1,
				"new_tier": 2,
				"old_xp": 0,
				"new_xp": 1,
				"req_xp": GameConstants.ASCEND_XP_T2,
				"xp_gain": 2,
			}

		# 2★/3★/4★：统一喂卡充能（1★=+1 充能，2★=+2 充能）
		var t0 := slot.tier
		var x0 := slot.xp
		var xp_gain := 2 if bought_tier >= 2 else 1
		var t1 := t0
		var x1 := x0 + xp_gain
		while t1 < GameConstants.MAX_SPELL_TIER:
			var req := get_xp_needed(t1)
			if req > 0 and x1 >= req:
				x1 -= req
				t1 += 1
			else:
				break
		if t1 >= GameConstants.MAX_SPELL_TIER:
			x1 = 0
		var action := "mythic" if t1 >= 5 else ("ascend" if (t1 >= 4 and t1 > t0) else ("merge" if t1 > t0 else "feed"))
		return {
			"action": action,
			"slot_idx": idx,
			"old_tier": t0,
			"new_tier": t1,
			"old_xp": x0,
			"new_xp": x1,
			"req_xp": get_xp_needed(t0),
			"xp_gain": xp_gain,
		}

	return {"action": "add", "slot_idx": -1, "old_tier": 0, "new_tier": bought_tier}


func can_accept_purchase(spell_id: String, bought_tier: int) -> bool:
	var prev := preview_purchase(spell_id, bought_tier)
	var action := str(prev.get("action", "add"))
	if action == "maxed":
		return false
	if action != "add":
		return true
	return slots.size() < GameConstants.MAX_SPELL_SLOTS


func apply_purchase(spell_id: String, bought_tier: int) -> String:
	var prev := preview_purchase(spell_id, bought_tier)
	var action := str(prev.get("action", "add"))
	if action == "maxed":
		return ""

	if action == "add":
		slots.append(SpellSlot.new(spell_id, bought_tier, 0))
		recompute_synergies()
		return "added"

	var idx := int(prev["slot_idx"])
	var slot := slots[idx]
	if slot.tier == 1:
		slot.tier = int(prev["new_tier"])
		slot.xp = int(prev.get("new_xp", 0))
		recompute_synergies()
		return "merged"

	var xp_gain := int(prev.get("xp_gain", 1))
	var res := apply_xp_to_slot(idx, xp_gain)
	recompute_synergies()
	return res


func apply_xp_to_slot(slot_idx: int, xp_gain: int) -> String:
	if slot_idx < 0 or slot_idx >= slots.size():
		return ""
	var slot := slots[slot_idx]
	var old_tier := slot.tier
	var tier := old_tier
	var xp := slot.xp + xp_gain
	while tier < GameConstants.MAX_SPELL_TIER:
		var req := get_xp_needed(tier)
		if req > 0 and xp >= req:
			xp -= req
			tier += 1
		else:
			break
	if tier >= GameConstants.MAX_SPELL_TIER:
		xp = 0
	slot.tier = tier
	slot.xp = xp
	if tier >= 5 and old_tier < 5:
		return "mythic"
	if tier >= 4 and tier > old_tier:
		return "ascended"
	if tier > old_tier:
		return "merged"
	return "fed"


func can_use_shard_on(slot_idx: int) -> bool:
	if slot_idx < 0 or slot_idx >= slots.size():
		return false
	var tier := slots[slot_idx].tier
	return tier >= 3 and tier < GameConstants.MAX_SPELL_TIER


func sell_slot(slot_idx: int) -> int:
	if slot_idx < 0 or slot_idx >= slots.size() or slots.size() <= 1:
		return 0
	var slot := slots[slot_idx]
	var tier_data := DataDB.get_spell_tier(slot.id, slot.tier)
	var t1_data := DataDB.get_spell_tier(slot.id, 1)
	var xp_invested := float(slot.xp) * float(t1_data.get("cost", 16))
	var base_val := float(tier_data.get("cost", 16)) + xp_invested
	var refund := maxi(GameConstants.SELL_MIN_REFUND, int(round(base_val * GameConstants.SELL_REFUND_RATIO)))
	slots.remove_at(slot_idx)
	recompute_synergies()
	return refund
