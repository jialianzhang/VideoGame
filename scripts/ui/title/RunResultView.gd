class_name RunResultView
extends Control

## 单局结算视图组件（支持主线通关胜利、无尽入口、无尽止步与战败复盘）

signal continue_endless_requested()
signal retry_requested()
signal return_to_select_requested()

var _result_bg: TextureRect
var _result_title: Label
var _result_stats: Label
var _endless_btn: Button


func _ready() -> void:
	UIHelper.fill_parent(self)
	_build_ui()


func _build_ui() -> void:
	_result_bg = UIWidgets.add_dimmed_backdrop(self, "", Color(0.45, 0.45, 0.56, 1.0), Color(0.04, 0.05, 0.09, 0.70))

	var center := CenterContainer.new()
	UIHelper.fill_parent(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(820, 560)
	panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.075, 0.095, 0.16, 0.95), UIPalette.ACCENT_GOLD, 3, 16, 32, true))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	panel.add_child(v)

	_result_title = UIWidgets.make_label("", 42, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_result_title)

	_result_stats = UIWidgets.make_label("", 21, UIPalette.TEXT_PRIMARY, HORIZONTAL_ALIGNMENT_CENTER, true)
	_result_stats.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_stats.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	v.add_child(_result_stats)

	var btns := HBoxContainer.new()
	btns.alignment = BoxContainer.ALIGNMENT_CENTER
	btns.add_theme_constant_override("separation", 20)
	v.add_child(btns)

	_endless_btn = Button.new()
	_endless_btn.custom_minimum_size = Vector2(280, 56)
	_endless_btn.text = "✦ 进入裂隙无尽（第 11 波）"
	UIWidgets.style_accent_button(_endless_btn, Color("#47175c"), UIPalette.ACCENT_MYTHIC, Color("#6b218a"), UIPalette.ACCENT_GOLD, 10)
	_endless_btn.pressed.connect(func():
		AudioMgr.play_sfx("victory", -2.0)
		continue_endless_requested.emit()
	)
	btns.add_child(_endless_btn)

	var retry_btn := Button.new()
	retry_btn.custom_minimum_size = Vector2(230, 54)
	retry_btn.text = "同主将再来一局"
	retry_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		retry_requested.emit()
	)
	btns.add_child(retry_btn)

	var back_btn := Button.new()
	back_btn.custom_minimum_size = Vector2(230, 54)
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
		_result_title.text = "裂隙征服 · 主线通关胜利！"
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
		else "%d / %d 波" % [GameState.wave, GameState.MAX_WAVES]
	)
	var rec_tag := (
		"\n★ 刷新历史最高波次纪录！（历史最高：第 %d 波）" % GameState.best_wave if GameState.last_run_new_record
		else "\n历史最高波次：第 %d 波" % GameState.best_wave
	)

	_result_stats.text = "到达波次：%s\n总击杀敌人：%d\n总造成伤害：%d\n激活羁绊：%s\n最终法术：%s\n持有被动神器：%d 件%s" % [
		wave_str,
		GameState.kills,
		int(round(GameState.total_damage)),
		" / ".join(syn_parts) if syn_parts.size() > 0 else "无",
		"、".join(spell_names),
		GameState.artifacts.size(),
		rec_tag,
	]
