class_name ShopSynergySidebar
extends VBoxContainer

## 商店右下角 4 阵营羁绊总览侧边栏


func _ready() -> void:
	size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_theme_constant_override("separation", 8)


func refresh() -> void:
	for c in get_children():
		c.queue_free()

	for fac in GameConstants.FACTIONS:
		var syn: Dictionary = DataDB.synergies.get(fac, {})
		var cnt := int(GameState.synergy_counts.get(fac, 0))
		var active_t := GameState.get_synergy_tier(fac)
		var col := DataDB.get_faction_color(fac)

		var row := PanelContainer.new()
		row.size_flags_vertical = Control.SIZE_EXPAND_FILL
		var bg := Color(col.r * 0.16, col.g * 0.16, col.b * 0.16, 0.92) if active_t > 0 else Color("#101420")
		row.add_theme_stylebox_override("panel", UIHelper.make_box(bg, col if active_t > 0 else Color("#252d42"), 1, 8, 8))
		add_child(row)

		var rh := HBoxContainer.new()
		rh.add_theme_constant_override("separation", 10)
		row.add_child(rh)

		var crest := UIWidgets.make_icon_rect(
			SpriteLoader.get_texture("res://assets/art/crests/%s.png" % fac),
			Vector2(44, 44),
			false
		)
		crest.modulate = Color.WHITE if cnt > 0 else Color(0.45, 0.5, 0.6, 0.6)
		rh.add_child(crest)

		var v := VBoxContainer.new()
		v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		v.add_theme_constant_override("separation", 3)
		rh.add_child(v)

		var native_tag := " · 主将+1" if GameState.inventory.hero_faction == fac else ""
		var head_txt := "%s 阵营  (%d / 6)%s%s" % [
			syn.get("name", fac),
			cnt,
			native_tag,
			("  [已激活 %d 阶]" % active_t) if active_t > 0 else "",
		]
		v.add_child(UIWidgets.make_label(head_txt, 15, col if cnt > 0 else Color("#6e7994")))

		var lines: PackedStringArray = []
		for t in syn.get("tiers", []):
			var req := int(t["count"])
			var mark := "●" if cnt >= req else "○"
			lines.append("%s [%d] %s" % [mark, req, t["desc"]])
		v.add_child(UIWidgets.make_label("\n".join(lines), 13, Color("#dce4f8") if active_t > 0 else Color("#717b96"), HORIZONTAL_ALIGNMENT_LEFT, true))
