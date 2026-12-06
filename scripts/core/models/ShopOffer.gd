class_name ShopOffer
extends RefCounted

## 商店单格货品数据结构（法术或被动神器）

const KIND_SPELL := "spell"
const KIND_ARTIFACT := "artifact"

var kind: String = KIND_SPELL
var id: String = ""
var tier: int = 1
var price: int = 0
var locked: bool = false
var sold: bool = false


func _init(
	p_kind: String = KIND_SPELL,
	p_id: String = "",
	p_tier: int = 1,
	p_price: int = 0,
	p_locked: bool = false,
	p_sold: bool = false
) -> void:
	kind = p_kind
	id = p_id
	tier = p_tier
	price = p_price
	locked = p_locked
	sold = p_sold


static func from_dict(d: Dictionary) -> ShopOffer:
	return ShopOffer.new(
		str(d.get("kind", KIND_SPELL)),
		str(d.get("id", "")),
		int(d.get("tier", 1)),
		int(d.get("price", 0)),
		bool(d.get("locked", false)),
		bool(d.get("sold", false))
	)


func is_spell() -> bool:
	return kind == KIND_SPELL
