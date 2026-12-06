class_name SpellInventory
extends RefCounted

## 法术槽位背包、阵营羁绊统计与 1★–5★ 升星/觉醒/神话合成规则引擎

var slots: Array[SpellSlot] = []
var synergy_counts: Dictionary = {}


func _init() -> void:
	clear()


func clear() -> void:
	slots.clear()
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
	for slot in slots:
		var sp := DataDB.get_spell(slot.id)
		var fac: String = str(sp.get("faction", ""))
		if synergy_counts.has(fac):
			synergy_counts[fac] = int(synergy_counts[fac]) + 1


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
	if tier == 3:
		return GameConstants.ASCEND_XP_T3
	if tier == 4:
		return GameConstants.ASCEND_XP_T4
	return 0


func find_feed_target_idx(spell_id: String) -> int:
	var best_idx := -1
	var best_score := -1
	for i in range(slots.size()):
		var s := slots[i]
		if s.id == spell_id and s.tier >= 3 and s.tier < GameConstants.MAX_SPELL_TIER:
			var score := s.tier * 100 + s.xp
			if score > best_score:
				best_score = score
				best_idx = i
	return best_idx


func preview_purchase(spell_id: String, bought_tier: int) -> Dictionary:
	# 优先级 1：已有 3★/4★ 同名法术时，直接喂入 1★(+1充能) / 2★(+2充能)
	var feed_idx := find_feed_target_idx(spell_id)
	if feed_idx != -1 and bought_tier <= 2:
		var slot := slots[feed_idx]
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
		var action := "mythic" if t1 >= 5 else ("ascend" if t1 > t0 else "feed")
		return {
			"action": action,
			"slot_idx": feed_idx,
			"old_tier": t0,
			"new_tier": t1,
			"old_xp": x0,
			"new_xp": x1,
			"req_xp": get_xp_needed(t0),
			"xp_gain": xp_gain,
		}

	# 优先级 2：1★→2★ 与 2★→3★ 同阶自动二合一
	if bought_tier < 3:
		for i in range(slots.size()):
			var s := slots[i]
			if s.id == spell_id and s.tier == bought_tier:
				return {
					"action": "merge",
					"slot_idx": i,
					"old_tier": bought_tier,
					"new_tier": bought_tier + 1,
				}

	return {"action": "add", "slot_idx": -1, "old_tier": 0, "new_tier": bought_tier}


func can_accept_purchase(spell_id: String, bought_tier: int) -> bool:
	if slots.size() < GameConstants.MAX_SPELL_SLOTS:
		return true
	var prev := preview_purchase(spell_id, bought_tier)
	return str(prev.get("action", "add")) != "add"


func apply_purchase(spell_id: String, bought_tier: int) -> String:
	var prev := preview_purchase(spell_id, bought_tier)
	var action := str(prev.get("action", "add"))

	if action in ["feed", "ascend", "mythic"]:
		var idx := int(prev["slot_idx"])
		var xp_gain := int(prev.get("xp_gain", 1))
		var res := apply_xp_to_slot(idx, xp_gain)
		recompute_synergies()
		return res

	if action == "merge":
		var idx := int(prev["slot_idx"])
		slots[idx].tier += 1
		slots[idx].xp = 0
		_cascade_merge(spell_id)
		recompute_synergies()
		return "merged"

	slots.append(SpellSlot.new(spell_id, bought_tier, 0))
	recompute_synergies()
	return "added"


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
	if tier > old_tier:
		return "ascended"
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


func _cascade_merge(spell_id: String) -> void:
	var changed := true
	while changed:
		changed = false
		for t in range(1, 3):
			var indices: Array[int] = []
			for i in range(slots.size()):
				if slots[i].id == spell_id and slots[i].tier == t:
					indices.append(i)
			if indices.size() >= 2:
				slots[indices[0]].tier = t + 1
				slots[indices[0]].xp = 0
				slots.remove_at(indices[1])
				changed = true
				break
