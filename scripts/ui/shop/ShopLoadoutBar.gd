class_name ShopLoadoutBar
extends VBoxContainer

## 商店左下角已装备构筑区（6 槽位法术充能/残页/售出 + 已持有被动神器流式网格）

signal shard_use_requested(slot_idx: int)
signal sell_requested(slot_idx: int)

var _equipped_box: HBoxContainer
var _artifacts_grid: HFlowContainer
var _pending_sell_idx: int = -1


func _ready() -> void:
	add_theme_constant_override("separation", 12)

	add_child(UIWidgets.make_label("已装备法术槽（同名专槽升星 · 4★+1 羁绊 · 5★+2 羁绊）", 16, Color("#d2dcf5")))

	_equipped_box = HBoxContainer.new()
	_equipped_box.add_theme_constant_override("separation", 10)
	add_child(_equipped_box)

	add_child(UIWidgets.make_label("已持有被动神器（悬停查看跨阵营联动说明）", 17, Color("#d2dcf5")))

	var art_scroll := ScrollContainer.new()
	art_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	add_child(art_scroll)

	_artifacts_grid = HFlowContainer.new()
	_artifacts_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_artifacts_grid.add_theme_constant_override("h_separation", 8)
	_artifacts_grid.add_theme_constant_override("v_separation", 8)
	art_scroll.add_child(_artifacts_grid)


func refresh() -> void:
	_pending_sell_idx = -1
	_rebuild_equipped_slots()
	_rebuild_artifacts_grid()


func _rebuild_equipped_slots() -> void:
	for c in _equipped_box.get_children():
		c.queue_free()

	for i in range(GameState.MAX_SPELL_SLOTS):
		if i < GameState.spell_slots.size():
			_equipped_box.add_child(_build_spell_slot_card(GameState.spell_slots[i], i))
		else:
			_equipped_box.add_child(_build_empty_slot_card())


func _build_spell_slot_card(slot: SpellSlot, idx: int) -> PanelContainer:
	var sp := DataDB.get_spell(slot.id)
	var req_xp := GameState.get_xp_needed(slot.tier)
	var col := DataDB.get_faction_color(str(sp.get("faction", "lyonar")))
	var border_c := UIPalette.ACCENT_MYTHIC if slot.tier >= 5 else (UIPalette.ACCENT_AWAKENED if slot.tier == 4 else col)

	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.custom_minimum_size = Vector2(142, 128)
	card.add_theme_stylebox_override(
		"panel",
		UIHelper.make_box(Color("#1f1130") if slot.tier >= 5 else Color("#151c2e"), border_c, 3 if slot.tier >= 5 else 2, 8, 8)
	)

	var sv := VBoxContainer.new()
	sv.add_theme_constant_override("separation", 5)
	card.add_child(sv)

	var top_h := HBoxContainer.new()
	top_h.add_theme_constant_override("separation", 6)
	sv.add_child(top_h)

	top_h.add_child(UIWidgets.make_icon_rect(SpriteLoader.get_texture(str(sp.get("icon", ""))), Vector2(36, 36)))

	var nv := VBoxContainer.new()
	nv.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_h.add_child(nv)
	nv.add_child(UIWidgets.make_label(str(sp.get("name", "")), 14))
	nv.add_child(UIWidgets.make_label(UIPalette.star_text(slot.tier), 12, UIPalette.tier_color(slot.tier)))

	if req_xp > 0:
		var pb := UIWidgets.make_progress_bar(
			Vector2(0, 14),
			Color("#0e1320"),
			Color("#303d5e"),
			UIPalette.ACCENT_MYTHIC if slot.tier == 4 else UIPalette.ACCENT_AWAKENED,
			Color.WHITE,
			3
		)
		pb.max_value = float(req_xp)
		pb.value = float(slot.xp)
		sv.add_child(pb)

		var xp_txt := "充能 %d/%d (%s)" % [slot.xp, req_xp, "冲5★神话" if slot.tier == 4 else ("冲4★觉醒" if slot.tier == 3 else "冲3★")]
		sv.add_child(UIWidgets.make_label(xp_txt, 11, Color("#ff99ff") if slot.tier == 4 else UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER))
	elif slot.tier >= 5:
		sv.add_child(UIWidgets.make_label("✦ 满阶神话大招已解锁", 11, Color("#ff85ff"), HORIZONTAL_ALIGNMENT_CENTER))
	else:
		var pad := Control.new()
		pad.size_flags_vertical = Control.SIZE_EXPAND_FILL
		sv.add_child(pad)

	var act_h := HBoxContainer.new()
	act_h.add_theme_constant_override("separation", 6)
	sv.add_child(act_h)

	var can_shard := GameState.inventory.can_use_shard_on(idx)
	if can_shard:
		var shard_btn := Button.new()
		shard_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		shard_btn.custom_minimum_size = Vector2(0, 28)
		shard_btn.text = "残页+1"
		shard_btn.add_theme_font_size_override("font_size", 12)
		shard_btn.disabled = GameState.ascension_shards <= 0
		if GameState.ascension_shards > 0:
			shard_btn.add_theme_stylebox_override("normal", UIHelper.make_box(Color("#471a5c"), UIPalette.ACCENT_MYTHIC, 1, 5, 4))
			shard_btn.add_theme_stylebox_override("hover", UIHelper.make_box(Color("#69268a"), UIPalette.ACCENT_GOLD, 1, 5, 4))
		shard_btn.pressed.connect(func(): shard_use_requested.emit(idx))
		act_h.add_child(shard_btn)

	var sell_btn := Button.new()
	sell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL if not can_shard else Control.SIZE_SHRINK_END
	sell_btn.custom_minimum_size = Vector2(58, 28)
	sell_btn.text = "售出"
	sell_btn.add_theme_font_size_override("font_size", 12)
	sell_btn.tooltip_text = "售出返还 60% 灵珠（3★以上需二次点击确认）"
	sell_btn.disabled = GameState.spell_slots.size() <= 1
	sell_btn.pressed.connect(func():
		if slot.tier >= 3 and _pending_sell_idx != idx:
			_pending_sell_idx = idx
			sell_btn.text = "确认?"
			sell_btn.add_theme_stylebox_override("normal", UIHelper.make_box(Color("#661a24"), UIPalette.ACCENT_DANGER, 1, 5, 4))
			AudioMgr.play_sfx("ui_hover", -2.0)
			return
		_pending_sell_idx = -1
		sell_requested.emit(idx)
	)
	act_h.add_child(sell_btn)
	return card


func _build_empty_slot_card() -> PanelContainer:
	var p := PanelContainer.new()
	p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	p.custom_minimum_size = Vector2(142, 128)
	p.add_theme_stylebox_override("panel", UIHelper.make_box(Color("#0f131f"), Color("#252d45"), 1, 8, 8))
	var l := UIWidgets.make_label("空法术槽", 16, Color("#46516e"), HORIZONTAL_ALIGNMENT_CENTER)
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	p.add_child(l)
	return p


func _rebuild_artifacts_grid() -> void:
	for c in _artifacts_grid.get_children():
		c.queue_free()
	if GameState.artifacts.is_empty():
		_artifacts_grid.add_child(UIWidgets.make_label("尚未购买被动神器", 16, Color("#596480")))
		return

	# 同名可叠加神器合并计数展示（×2 / ×3）
	var counts: Dictionary = {}
	var order: Array[String] = []
	for aid in GameState.artifacts:
		if not counts.has(aid):
			counts[aid] = 0
			order.append(aid)
		counts[aid] = int(counts[aid]) + 1

	for aid in order:
		var art := DataDB.get_artifact(aid)
		var stack_n := int(counts[aid])
		var p := PanelContainer.new()
		p.add_theme_stylebox_override("panel", UIHelper.make_box(Color("#171e30"), UIPalette.rarity_color(str(art.get("rarity", "common"))), 1, 8, 6))
		p.tooltip_text = "%s%s\n%s" % [art.get("name", ""), (" ×%d" % stack_n) if stack_n > 1 else "", art.get("desc", "")]

		var h := HBoxContainer.new()
		h.add_theme_constant_override("separation", 6)
		p.add_child(h)
		h.add_child(UIWidgets.make_icon_rect(SpriteLoader.get_texture(str(art.get("icon", ""))), Vector2(30, 30)))
		var lbl_txt := "%s ×%d" % [art.get("name", ""), stack_n] if stack_n > 1 else str(art.get("name", ""))
		h.add_child(UIWidgets.make_label(lbl_txt, 14))
		_artifacts_grid.add_child(p)
