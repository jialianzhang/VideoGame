class_name KillContext
extends RefCounted

## 敌人阵亡事件载荷（驱动掉落、残页奖励与羁绊/神器击杀联动）

var enemy_id: String = ""
var is_boss: bool = false
var is_elite: bool = false
var orb_value: int = 4
var was_frozen: bool = false
var on_creep: bool = false
var cursed: bool = false


func _init(
	p_enemy_id: String = "",
	p_is_boss: bool = false,
	p_is_elite: bool = false,
	p_orb_value: int = 4,
	p_was_frozen: bool = false,
	p_on_creep: bool = false,
	p_cursed: bool = false
) -> void:
	enemy_id = p_enemy_id
	is_boss = p_is_boss
	is_elite = p_is_elite
	orb_value = p_orb_value
	was_frozen = p_was_frozen
	on_creep = p_on_creep
	cursed = p_cursed
