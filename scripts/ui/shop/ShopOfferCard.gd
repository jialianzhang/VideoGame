class_name ShopOfferCard
extends PanelContainer

## 商店单格商品卡组件（展示法术/神器信息、合并/喂卡/突破预览、购买与锁定按钮）

signal buy_requested(offer_idx: int)
signal lock_toggled(offer_idx: int)
signal banish_requested(offer_idx: int)


func setup(offer: ShopOffer, offer_idx: int) -> void:
	size_flags_horizontal = Control.SIZE_EXPAND_FILL

	var border_col := Color("#2a3248")
	if not offer.sold:
		if offer.is_spell():
			var sp := DataDB.get_spell(offer.id)
			border_col = DataDB.get_faction_color(str(sp.get("faction", "lyonar")))
		else:
			var art := DataDB.get_artifact(offer.id)
			border_col = UIPalette.rarity_color(str(art.get("rarity", "common")))

	add_theme_stylebox_override(
		"panel",
		UIHelper.make_box(Color(0.068, 0.092, 0.155, 0.84) if not offer.sold else Color(0.045, 0.056, 0.095, 0.72), border_col, 2, 12, 16, not offer.sold)
	)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	add_child(v)

	if offer.sold:
		var sl := UIWidgets.make_label("已购入", 22, Color("#4e5975"), HORIZONTAL_ALIGNMENT_CENTER)
		sl.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		v.add_child(sl)
		return

	# 顶部图标与标题
	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 14)
	v.add_child(top_h)

	var icon_frame := PanelContainer.new()
	icon_frame.custom_minimum_size = Vector2(76, 76)
	icon_frame.add_theme_stylebox_override("panel", UIHelper.make_box(Color("#0c101b"), border_col, 2, 8, 6))
	top_h.add_child(icon_frame)

	var icon_rect := UIWidgets.make_icon_rect(null)
	icon_frame.add_child(icon_rect)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.alignment = BoxContainer.ALIGNMENT_CENTER
	top_h.add_child(title_v)

	var name_lbl := UIWidgets.make_label("", 22)
	title_v.add_child(name_lbl)
	var tag_lbl := UIWidgets.make_label("", 15, border_col)
	title_v.add_child(tag_lbl)

	var desc_lbl := UIWidgets.make_label("", 16, UIPalette.TEXT_BODY, HORIZONTAL_ALIGNMENT_LEFT, true)
	desc_lbl.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(desc_lbl)

	var can_buy := false
	var buy_btn_text := "购买 (%d 灵珠)" % offer.price
	var merge_hint := ""
	var merge_col := UIPalette.ACCENT_GOLD

	if offer.is_spell():
		var sp := DataDB.get_spell(offer.id)
		var td := DataDB.get_spell_tier(offer.id, offer.tier)
		icon_rect.texture = SpriteLoader.get_texture(str(sp.get("icon", "")))
		name_lbl.text = "%s  %s" % [sp.get("name", ""), UIPalette.star_text(offer.tier)]
		name_lbl.add_theme_color_override("font_color", UIPalette.tier_color(offer.tier))
		tag_lbl.text = "自动法术 · %s阵营 [%d]" % [DataDB.get_faction_name(str(sp.get("faction", ""))), offer_idx + 1]
		desc_lbl.text = "%s\n伤害：%d  |  冷却：%.2fs\n%s\n%s" % [
			sp.get("desc", ""),
			int(td.get("damage", 0)),
			float(td.get("cooldown", 1.0)),
			str(sp.get("awakening_desc", "")),
			str(sp.get("mythic_desc", "")),
		]
		var prev := GameState.preview_spell_purchase(offer.id, offer.tier)
		var act := str(prev.get("action", "add"))
		can_buy = GameState.can_buy_spell(offer.id, offer.tier, offer.price)
		if act == "maxed":
			buy_btn_text = "已满阶 5★"
		elif not GameState.inventory.can_accept_purchase(offer.id, offer.tier):
			buy_btn_text = "槽位已满（需先售出）"
		elif GameState.gold < offer.price:
			buy_btn_text = "灵珠不足 (%d)" % offer.price
		var hint_info := _build_spell_upgrade_hint(offer, td)
		merge_hint = str(hint_info["text"])
		merge_col = hint_info["color"]
	else:
		var art := DataDB.get_artifact(offer.id)
		icon_rect.texture = SpriteLoader.get_texture(str(art.get("icon", "")))
		name_lbl.text = str(art.get("name", ""))
		name_lbl.add_theme_color_override("font_color", border_col)
		var rar := str(art.get("rarity", "common"))
		var uniq_tag := " · 唯一" if bool(art.get("unique", false)) else " · 可叠加"
		tag_lbl.text = "被动神器 · %s%s [%d]" % ["史诗联动" if rar == "epic" else ("稀有" if rar == "rare" else "普通"), uniq_tag, offer_idx + 1]
		desc_lbl.text = str(art.get("desc", ""))
		var already_unique := bool(art.get("unique", false)) and GameState.artifacts.has(offer.id)
		can_buy = (GameState.gold >= offer.price) and not already_unique
		if already_unique:
			buy_btn_text = "已持有唯一神器"
		elif GameState.gold < offer.price:
			buy_btn_text = "灵珠不足 (%d)" % offer.price

	if not merge_hint.is_empty():
		v.add_child(UIWidgets.make_label(merge_hint, 14, merge_col))

	var btn_h := HBoxContainer.new()
	btn_h.add_theme_constant_override("separation", 8)
	v.add_child(btn_h)

	var buy_btn := Button.new()
	buy_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	buy_btn.custom_minimum_size = Vector2(0, 44)
	buy_btn.text = buy_btn_text
	buy_btn.disabled = not can_buy
	buy_btn.pressed.connect(func(): buy_requested.emit(offer_idx))
	btn_h.add_child(buy_btn)

	var lock_btn := Button.new()
	lock_btn.custom_minimum_size = Vector2(68, 44)
	lock_btn.text = "已锁" if offer.locked else "锁定"
	if offer.locked:
		lock_btn.add_theme_stylebox_override("normal", UIHelper.make_box(Color("#3a2e14"), Color("#f2c94c"), 2, 8, 6))
	lock_btn.pressed.connect(func(): lock_toggled.emit(offer_idx))
	btn_h.add_child(lock_btn)

	var banish_btn := Button.new()
	banish_btn.custom_minimum_size = Vector2(68, 44)
	banish_btn.text = "禁用"
	banish_btn.tooltip_text = "消耗 1 次禁用，本局永久移除此条目并立即补刷"
	banish_btn.disabled = GameState.banishes_left <= 0
	banish_btn.pressed.connect(func(): banish_requested.emit(offer_idx))
	btn_h.add_child(banish_btn)


func _build_spell_upgrade_hint(offer: ShopOffer, td: Dictionary) -> Dictionary:
	var prev := GameState.preview_spell_purchase(offer.id, offer.tier)
	match str(prev.get("action", "add")):
		"merge":
			var nt := int(prev["new_tier"])
			var next_td := DataDB.get_spell_tier(offer.id, nt)
			return {
				"text": "★ 二合一升阶 %s！伤害 %d→%d | 冷却 %.2f→%.2fs" % [
					UIPalette.star_text(nt),
					int(td.get("damage", 0)),
					int(next_td.get("damage", 0)),
					float(td.get("cooldown", 1.0)),
					float(next_td.get("cooldown", 1.0)),
				],
				"color": UIPalette.ACCENT_GOLD,
			}
		"feed":
			return {
				"text": "⚡ 喂卡充能 +%d (%d/%d → %d/%d)" % [
					int(prev["xp_gain"]),
					int(prev["old_xp"]),
					int(prev["req_xp"]),
					int(prev["new_xp"]),
					int(prev["req_xp"]),
				],
				"color": UIPalette.ACCENT_DASH,
			}
		"ascend":
			return {
				"text": "★ 充能满额！立刻突破 %s！" % UIPalette.star_text(int(prev["new_tier"])),
				"color": UIPalette.ACCENT_AWAKENED,
			}
		"mythic":
			return {
				"text": "✦ 终极突破 ★★★★★ 神话形态！",
				"color": UIPalette.ACCENT_MYTHIC,
			}
		_:
			return {"text": "", "color": UIPalette.ACCENT_GOLD}
