class_name CodexModal
extends Control

## 游戏内典藏图鉴与零数值里程碑成就弹窗（法术 / 神器 / 魔物与霸主 / 成就）

var _tabs: HBoxContainer
var _content_box: VBoxContainer
var _active_tab: String = "spells"


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIHelper.fill_parent(self)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.82)
	UIHelper.fill_parent(dim)
	add_child(dim)

	var center := CenterContainer.new()
	UIHelper.fill_parent(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(1060, 700)
	panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.07, 0.09, 0.15, 0.97), UIPalette.ACCENT_GOLD, 2, 14, 22, true))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 14)
	v.add_child(hdr)

	hdr.add_child(UIWidgets.make_label("裂隙典藏图鉴与里程碑成就", 28, UIPalette.ACCENT_GOLD))
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(sp)

	var close_btn := Button.new()
	close_btn.custom_minimum_size = Vector2(110, 40)
	close_btn.text = "关闭"
	close_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", -3.0)
		visible = false
	)
	hdr.add_child(close_btn)

	_tabs = HBoxContainer.new()
	_tabs.add_theme_constant_override("separation", 10)
	v.add_child(_tabs)

	var tab_defs := [
		["spells", "法术图鉴 (%d)" % DataDB.spells.size()],
		["artifacts", "神器图鉴 (%d)" % DataDB.artifacts.size()],
		["enemies", "魔物与霸主 (%d)" % DataDB.enemies.size()],
		["achievements", "里程碑成就 (%d)" % RunSaveStore.ACHIEVEMENTS.size()],
	]
	for td in tab_defs:
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(190, 40)
		btn.text = str(td[1])
		btn.set_meta("tab_id", str(td[0]))
		btn.pressed.connect(_on_select_tab.bind(str(td[0])))
		_tabs.add_child(btn)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(scroll)

	_content_box = VBoxContainer.new()
	_content_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_content_box.add_theme_constant_override("separation", 8)
	scroll.add_child(_content_box)


func open_codex() -> void:
	visible = true
	_on_select_tab(_active_tab)


func _on_select_tab(tab_id: String) -> void:
	_active_tab = tab_id
	for child in _tabs.get_children():
		if child is Button:
			var is_sel := str(child.get_meta("tab_id", "")) == tab_id
			child.add_theme_stylebox_override(
				"normal",
				UIHelper.make_box(Color("#2a2244") if is_sel else Color("#121828"), UIPalette.ACCENT_GOLD if is_sel else Color("#304064"), 2 if is_sel else 1, 8, 6)
			)

	for c in _content_box.get_children():
		c.queue_free()

	match tab_id:
		"spells":
			_populate_spells()
		"artifacts":
			_populate_artifacts()
		"enemies":
			_populate_enemies()
		"achievements":
			_populate_achievements()


func _populate_spells() -> void:
	for sp in DataDB.spells:
		var fac := str(sp.get("faction", "lyonar"))
		var col := DataDB.get_faction_color(fac)
		var t1 := DataDB.get_spell_tier(str(sp["id"]), 1)
		var t5 := DataDB.get_spell_tier(str(sp["id"]), 5)
		var txt := "%s  [%s · %s]   1★:%d伤/%.2fs → 5★:%d伤/%.2fs\n%s  %s" % [
			sp.get("name", ""),
			DataDB.get_faction_name(fac),
			sp.get("pattern", ""),
			int(t1.get("damage", 0)), float(t1.get("cooldown", 1.0)),
			int(t5.get("damage", 0)), float(t5.get("cooldown", 1.0)),
			sp.get("desc", ""),
			sp.get("mythic_desc", ""),
		]
		_add_entry_card(SpriteLoader.get_texture(str(sp.get("icon", ""))), txt, col, true)


func _populate_artifacts() -> void:
	for art in DataDB.artifacts:
		var aid := str(art.get("id", ""))
		var unlocked := GameState.is_item_unlocked(ShopOffer.KIND_ARTIFACT, aid)
		var col := UIPalette.rarity_color(str(art.get("rarity", "common")))
		var tag := "唯一" if bool(art.get("unique", false)) else "可叠"
		var status := "" if unlocked else "  【未解锁】"
		var txt := "%s  (%s · %d 灵珠)%s\n%s" % [
			art.get("name", aid), tag, int(art.get("cost", 25)), status, art.get("desc", "")
		]
		_add_entry_card(SpriteLoader.get_texture(str(art.get("icon", ""))), txt, col, unlocked)


func _populate_enemies() -> void:
	var keys := DataDB.enemies.keys()
	keys.sort_custom(func(a, b):
		var ba := bool(DataDB.enemies[a].get("is_boss", false))
		var bb := bool(DataDB.enemies[b].get("is_boss", false))
		if ba != bb:
			return ba
		return str(a) < str(b)
	)
	for eid in keys:
		var ed: Dictionary = DataDB.enemies[eid]
		var is_b := bool(ed.get("is_boss", false))
		var col := UIPalette.ACCENT_BOSS if is_b else Color("#8da4d0")
		var txt := "%s%s   生命 %d | 移速 %d | 伤害 %d | AI: %s" % [
			"【霸主】" if is_b else "",
			ed.get("name", eid),
			int(ed.get("hp", 30)),
			int(ed.get("speed", 120)),
			int(ed.get("damage", 10)),
			ed.get("behavior", "chaser"),
		]
		var icon_tex: Texture2D = SpriteLoader.get_texture(str(ed.get("portrait", ""))) if is_b else null
		_add_entry_card(icon_tex, txt, col, true)


func _populate_achievements() -> void:
	for ach in RunSaveStore.ACHIEVEMENTS:
		var done := GameState.save_store.has_achievement(str(ach["id"]))
		var mark := "★ 已达成" if done else "○ 未达成"
		var col := UIPalette.ACCENT_GOLD if done else Color("#5e6a85")
		var txt := "%s  ·  %s\n条件：%s   |   奖励：%s" % [ach["title"], mark, ach["desc"], ach["reward_text"]]
		_add_entry_card(null, txt, col, done)


func _add_entry_card(tex: Texture2D, text: String, border_col: Color, active: bool) -> void:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override(
		"panel",
		UIHelper.make_box(Color("#121829") if active else Color("#0c101b"), border_col if active else Color("#283044"), 1, 8, 10)
	)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	p.add_child(h)
	if tex != null:
		var ic := UIWidgets.make_icon_rect(tex, Vector2(46, 46))
		ic.modulate = Color.WHITE if active else Color(0.45, 0.48, 0.56, 0.65)
		h.add_child(ic)
	var lbl := UIWidgets.make_label(text, 14, UIPalette.TEXT_BODY if active else UIPalette.TEXT_MUTED, HORIZONTAL_ALIGNMENT_LEFT, true)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(lbl)
	_content_box.add_child(p)
