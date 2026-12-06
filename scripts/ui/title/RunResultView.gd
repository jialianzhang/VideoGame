class_name RunResultView
extends Control

## 单局结算视图组件（支持主线胜利/无尽入口/战败复盘与分法术伤害占比/DPS 可视化条）

signal continue_endless_requested()
signal retry_requested()
signal return_to_select_requested()

var _result_bg: TextureRect
var _result_title: Label
var _result_stats: Label
var _dps_box: VBoxContainer
var _endless_btn: Button


func _ready() -> void:
	UIHelper.fill_parent(self)
	_build_ui()


func _build_ui() -> void:
	_result_bg = UIWidgets.add_dimmed_backdrop(self, "", Color(0.45, 0.45, 0.56, 1.0), Color(0.04, 0.05, 0.09, 0.72))

	var center := CenterContainer.new()
	UIHelper.fill_parent(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(920, 620)
	panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.075, 0.095, 0.16, 0.95), UIPalette.ACCENT_GOLD, 3, 16, 28, true))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 16)
	panel.add_child(v)

	_result_title = UIWidgets.make_label("", 38, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_result_title)

	var body_h := HBoxContainer.new()
	body_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_h.add_theme_constant_override("separation", 22)
	v.add_child(body_h)

	var left_p := PanelContainer.new()
	left_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_p.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.072, 0.125, 0.90), Color("#2d3c5e"), 1, 10, 14))
	body_h.add_child(left_p)

	_result_stats = UIWidgets.make_label("", 17, UIPalette.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_LEFT, true)
	_result_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	left_p.add_child(_result_stats)

	var right_p := PanelContainer.new()
	right_p.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_p.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.072, 0.125, 0.90), Color("#2d3c5e"), 1, 10, 14))
	body_h.add_child(right_p)

	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 8)
	right_p.add_child(rv)
	rv.add_child(UIWidgets.make_label("伤害来源构成与平均 DPS 复盘", 18, UIPalette.ACCENT_GOLD))

	_dps_box = VBoxContainer.new()
	_dps_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_dps_box.add_theme_constant_override("separation", 8)
	rv.add_child(_dps_box)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 18)
	v.add_child(btns)

	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(280, 52)
	_endless_btn.text = "✦ 进入裂隙无尽（第 11 波）"
	UIWidgets.style_accent_button(_endless_btn, Color("#47175c"), UIPalette.ACCENT_MYTHIC, Color("#6b218a"), UIPalette.ACCENT_GOLD, 10)
	_endless_btn.pressed.connect(func():
		AudioMgr.play_sfx("victory", -2.0)
		continue_endless_requested.emit()
	)
	btns.add_child(_endless_btn)

	var retry_btn := Button.new()
	retry_btn.custom_minimum_size = Vector2(220, 50)
	retry_btn.text = "同主将再来一局"
	retry_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		retry_requested.emit()
	)
	btns.add_child(retry_btn)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(220, 50)
	back_btn.text = "返回更换主将"
	back_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		return_to_select_requested.emit()
	)
	btns.add_child(back_btn)


func display_result(is_victory: bool) -> void:
	if _endless_btn:
		_endless_btn.visible = is_victory and not GameState.endless_mode

	_result_bg.texture = SpriteLoader.get_texture(
		"res://assets/art/backgrounds/victory_bg.png" if is_victory else "res://assets/art/backgrounds/defeat_bg.png"
	)

	if is_victory:
		_result_title.text = "裂隙征服 · 危险 %d 主线通关胜利！" % GameState.danger_level
	elif GameState.endless_mode:
		_result_title.text = "裂隙无尽征途 · 止步第 %d 波" % GameState.wave
	else:
		_result_title.text = "主将陨落 · 挑战终止"

	var title_col := UIPalette.ACCENT_GOLD if is_victory else (Color("#ff7bff") if GameState.endless_mode else UIPalette.ACCENT_DANGER)
	_result_title.add_theme_color_override("font_color", title_col)

	var spell_names: PackedStringArray = []
	for s in GameState.spell_slots:
		var sp := DataDB.get_spell(s.id)
		spell_names.append("%s(T%d)" % [sp.get("name", s.id), s.tier])

	var syn_parts: PackedStringArray = []
	for fac in GameConstants.FACTIONS:
		var t := GameState.get_synergy_tier(fac)
		if t > 0:
			syn_parts.append("%s%d" % [DataDB.get_faction_name(fac), t])

	var wave_str := (
		"无尽第 %d 波" % GameState.wave if GameState.wave > GameState.MAX_WAVES
		else "%d / %d 波（危险 %d）" % [GameState.wave, GameState.MAX_WAVES, GameState.danger_level]
	)
	var secs := maxf(1.0, GameState.run_battle_seconds)
	var avg_dps := int(round(GameState.total_damage / secs))
	var rec_tag := (
		"\n★ 刷新历史最高波次纪录！（历史最高：第 %d 波）" % GameState.best_wave if GameState.last_run_new_record
		else "\n历史最高波次：第 %d 波" % GameState.best_wave
	)

	var unlock_lines: PackedStringArray = []
	for ach_id in GameState.save_store.newly_unlocked_this_run:
		unlock_lines.append("✦ 解锁里程碑：%s" % GameState.save_store.get_achievement_title(ach_id))
	var unlock_block := ("\n" + "\n".join(unlock_lines)) if not unlock_lines.is_empty() else ""

	_result_stats.text = "到达波次：%s\n总击杀敌人：%d  |  战斗时长：%ds\n总造成伤害：%d（场均 %d DPS）\n精准闪避：%d 次  |  裂隙大招：%d 次\n激活羁绊：%s\n最终法术：%s\n持有被动神器：%d 件%s%s" % [
		wave_str,
		GameState.kills,
		int(round(secs)),
		int(round(GameState.total_damage)),
		avg_dps,
		GameState.perfect_dodges,
		GameState.ultimates_used,
		" / ".join(syn_parts) if syn_parts.size() > 0 else "无",
		"、".join(spell_names),
		GameState.artifacts.size(),
		rec_tag,
		unlock_block,
	]
	_rebuild_dps_breakdown(secs)


func _rebuild_dps_breakdown(secs: float) -> void:
	for c in _dps_box.get_children():
		c.queue_free()

	var entries: Array[Dictionary] = []
	var total := maxf(1.0, GameState.total_damage)
	for src_id in GameState.damage_by_source.keys():
		var val := float(GameState.damage_by_source[src_id])
		if val <= 0.0:
			continue
		entries.append({"id": str(src_id), "val": val})

	entries.sort_custom(func(a, b): return float(a["val"]) > float(b["val"]))

	if entries.is_empty():
		_dps_box.add_child(UIWidgets.make_label("暂无伤害记录", 15, UIPalette.TEXT_MUTED))
		return

	var top_val := float(entries[0]["val"])
	var shown := mini(entries.size(), 7)
	for i in range(shown):
		var ent := entries[i]
		var sid: String = str(ent["id"])
		var dmg_val: float = float(ent["val"])
		var share := (dmg_val / total) * 100.0
		var dps := int(round(dmg_val / secs))
		var meta := _resolve_source_meta(sid)

		var row_v := VBoxContainer.new()
		row_v.add_theme_constant_override("separation", 3)
		_dps_box.add_child(row_v)

		var top_h := HBoxContainer.new()
		row_v.add_child(top_h)
		var name_l := UIWidgets.make_label(str(meta["name"]), 14, meta["color"])
		name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		top_h.add_child(name_l)
		top_h.add_child(UIWidgets.make_label("%d (%.1f%% · %d/s)" % [int(round(dmg_val)), share, dps], 13, Color("#dce6ff")))

		var bar := UIWidgets.make_progress_bar(Vector2(0, 12), Color("#0d1220"), Color("#23304d"), meta["color"], Color.WHITE, 4)
		bar.max_value = maxf(1.0, top_val)
		bar.value = dmg_val
		row_v.add_child(bar)


func _resolve_source_meta(src_id: String) -> Dictionary:
	var sp := DataDB.get_spell(src_id)
	if not sp.is_empty():
		return {
			"name": str(sp.get("name", src_id)),
			"color": DataDB.get_faction_color(str(sp.get("faction", "lyonar"))),
		}
	match src_id:
		"ultimate":
			return {"name": "★ 裂隙大招", "color": UIPalette.ACCENT_MYTHIC}
		"perfect_dodge":
			return {"name": "✦ 精准闪避反击", "color": UIPalette.ACCENT_DASH}
		"artifact":
			return {"name": "被动神器联动", "color": Color("#f59f00")}
		_:
			if src_id.begins_with("synergy_"):
				var fac := src_id.substr(8)
				return {"name": "%s阵营羁绊" % DataDB.get_faction_name(fac), "color": DataDB.get_faction_color(fac)}
			return {"name": "战场机关/其它", "color": Color("#94a6cc")}
