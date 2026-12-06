class_name HudSynergyBar
extends HBoxContainer

## 战斗 HUD 右上角 4 阵营羁绊徽章栏（原地增量刷新，避免拾取灵珠时频繁销毁重建节点）

var _badges: Dictionary = {}  # faction_id -> Dictionary of child node refs


func _ready() -> void:
	alignment = BoxContainer.ALIGNMENT_CENTER
	add_theme_constant_override("separation", 10)
	_build_badges()


func _build_badges() -> void:
	for fac in GameConstants.FACTIONS:
		var badge := PanelContainer.new()
		badge.custom_minimum_size = Vector2(108, 76)
		var style := UIHelper.make_box(Color("#101522"), Color("#28324a"), 1, 8, 6)
		badge.add_theme_stylebox_override("panel", style)

		var bv := VBoxContainer.new()
		bv.alignment = BoxContainer.ALIGNMENT_CENTER
		bv.add_theme_constant_override("separation", 2)
		badge.add_child(bv)

		var bh := HBoxContainer.new()
		bh.alignment = BoxContainer.ALIGNMENT_CENTER
		bh.add_theme_constant_override("separation", 4)
		bv.add_child(bh)

		var crest := UIWidgets.make_icon_rect(
			SpriteLoader.get_texture("res://assets/art/crests/%s.png" % fac),
			Vector2(26, 26),
			false
		)
		bh.add_child(crest)

		var num := UIWidgets.make_label("0", 18, Color("#5c6680"))
		bh.add_child(num)

		var sub := UIWidgets.make_label(DataDB.get_faction_name(fac), 12, Color("#78839e"), HORIZONTAL_ALIGNMENT_CENTER)
		bv.add_child(sub)

		add_child(badge)
		_badges[fac] = {
			"style": style,
			"crest": crest,
			"num": num,
			"sub": sub,
		}


func refresh() -> void:
	for fac in GameConstants.FACTIONS:
		var entry: Dictionary = _badges.get(fac, {})
		if entry.is_empty():
			continue
		var cnt := int(GameState.synergy_counts.get(fac, 0))
		var tier := GameState.get_synergy_tier(fac)
		var col := DataDB.get_faction_color(fac)

		var style: StyleBoxFlat = entry["style"]
		style.bg_color = Color(col.r * 0.22, col.g * 0.22, col.b * 0.22, 0.94) if tier > 0 else Color("#101522")
		style.border_color = col if tier > 0 else Color("#28324a")
		style.set_border_width_all(2 if tier > 0 else 1)

		var crest: TextureRect = entry["crest"]
		crest.modulate = Color.WHITE if cnt > 0 else Color(0.45, 0.48, 0.58, 0.65)

		var num: Label = entry["num"]
		num.text = "%d" % cnt
		num.add_theme_color_override("font_color", col if cnt > 0 else Color("#5c6680"))

		var sub: Label = entry["sub"]
		sub.text = "%s%s" % [DataDB.get_faction_name(fac), (" ★%d" % tier) if tier > 0 else ""]
		sub.add_theme_color_override("font_color", col if tier > 0 else Color("#78839e"))
