class_name SpellSlot
extends RefCounted

## 玩家已装备的单个法术槽位（1★–5★ 与升星充能进度）

var id: String = ""
var tier: int = 1
var xp: int = 0


func _init(p_id: String = "", p_tier: int = 1, p_xp: int = 0) -> void:
	id = p_id
	tier = p_tier
	xp = p_xp


static func from_dict(d: Dictionary) -> SpellSlot:
	return SpellSlot.new(
		str(d.get("id", "")),
		int(d.get("tier", 1)),
		int(d.get("xp", 0))
	)


func to_dict() -> Dictionary:
	return {"id": id, "tier": tier, "xp": xp}


func signature() -> String:
	return "%s:%d:%d" % [id, tier, xp]
