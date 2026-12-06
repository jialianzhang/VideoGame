class_name TitleAndSelectUI
extends Control

## 标题与 4 阵营主将选择界面（组合 RunResultView 承担结算切换）

signal start_run_requested(hero_id: String)
signal continue_endless_requested()
signal return_to_select_requested()
signal fullscreen_toggle_requested()

var _select_root: Control
var _record_label: Label
var _result_view: RunResultView
var _selected_hero_id: String = GameConstants.DEFAULT_HERO_ID


func _ready() -> void:
	UIHelper.fill_parent(self)
	_build_hero_select()
	_build_result_view()
	show_hero_select()


func _build_hero_select() -> void:
	_select_root = Control.new()
	UIHelper.fill_parent(_select_root)
	add_child(_select_root)

	UIWidgets.add_dimmed_backdrop(
		_select_root,
		"res://assets/art/backgrounds/title_bg.png",
		Color(0.42, 0.44, 0.56, 1.0),
		Color(0.04, 0.05, 0.10, 0.64)
	)

	var margin := UIWidgets.make_margin_container(56, 56, 36, 36)
	_select_root.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 22)
	margin.add_child(v)

	v.add_child(_build_header_bar())

	var cards_h := HBoxContainer.new()
	cards_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_h.add_theme_constant_override("separation", 22)
	v.add_child(cards_h)

	for hero in DataDB.heroes:
		cards_h.add_child(_build_hero_card(hero))

	var foot := UIWidgets.make_label(
		"操作：WASD / 方向键移动  ·  SPACE / SHIFT 双层充能无敌冲刺  ·  F11 切换全屏/窗口  ·  全自动索敌施法",
		16,
		UIPalette.TEXT_MUTED,
		HORIZONTAL_ALIGNMENT_CENTER
	)
	v.add_child(foot)


func _build_header_bar() -> HBoxContainer:
	var top_h := HBoxContainer.new()

	var dummy := Control.new()
	dummy.custom_minimum_size = Vector2(140, 0)
	top_h.add_child(dummy)

	var title_v := VBoxContainer.new()
	title_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_v.add_theme_constant_override("separation", 6)
	top_h.add_child(title_v)

	var title := UIWidgets.make_label("RIFT SURVIVOR · 裂隙幸存者", 52, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	title.add_theme_color_override("font_outline_color", Color(0.08, 0.06, 0.14))
	title.add_theme_constant_override("outline_size", 6)
	title_v.add_child(title)

	title_v.add_child(UIWidgets.make_label(
		"HD-2D 像素竞技场法术割草  ·  4 大阵营羁绊 × 5★ 神话构筑  ·  10 波主线 + 裂隙无尽模式",
		19,
		Color("#d6e0fa"),
		HORIZONTAL_ALIGNMENT_CENTER
	))

	_record_label = UIWidgets.make_label("", 15, Color("#ff99ff"), HORIZONTAL_ALIGNMENT_CENTER)
	title_v.add_child(_record_label)

	var fs_btn := Button.new()
	fs_btn.custom_minimum_size = Vector2(140, 44)
	fs_btn.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	fs_btn.text = "F11 全屏/窗口"
	fs_btn.pressed.connect(func(): fullscreen_toggle_requested.emit())
	top_h.add_child(fs_btn)
	return top_h


func _build_hero_card(hero: Dictionary) -> PanelContainer:
	var col := Color.html(hero.get("color", "#f2c94c"))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.075, 0.095, 0.16, 0.92), col, 2, 14, 18, true))

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)

	var preview := HeroPedestalPreview.new()
	preview.custom_minimum_size = Vector2(0, 320)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.setup(hero)
	cv.add_child(preview)

	cv.add_child(UIWidgets.make_label(str(hero.get("name", "")), 24, col, HORIZONTAL_ALIGNMENT_CENTER))

	var sp := DataDB.get_spell(str(hero.get("start_spell", "")))
	var stats_text := "生命 %d  |  移速 %d  |  暴击 %d%%\n冲刺 %.2fs ×2 充能  |  初始法术：%s" % [
		int(hero.get("max_hp", 100)),
		int(hero.get("move_speed", 295)),
		int(round(float(hero.get("crit_chance", 0.08)) * 100.0)),
		float(hero.get("dash_cooldown", 1.2)),
		sp.get("name", ""),
	]
	cv.add_child(UIWidgets.make_label(stats_text, 15, Color("#edf2ff"), HORIZONTAL_ALIGNMENT_CENTER))
	cv.add_child(UIWidgets.make_label(str(hero.get("passive_desc", "")), 15, Color("#b4c0de"), HORIZONTAL_ALIGNMENT_CENTER, true))

	var start_btn := Button.new()
	start_btn.custom_minimum_size = Vector2(0, 52)
	start_btn.text = "选择此主将出战"
	UIWidgets.style_accent_button(
		start_btn,
		Color(col.r * 0.28, col.g * 0.28, col.b * 0.28, 0.95),
		col,
		Color(col.r * 0.42, col.g * 0.42, col.b * 0.42, 0.98),
		Color.WHITE
	)
	start_btn.pressed.connect(_on_hero_chosen.bind(str(hero["id"])))
	cv.add_child(start_btn)
	return card


func _build_result_view() -> void:
	_result_view = RunResultView.new()
	_result_view.visible = false
	_result_view.continue_endless_requested.connect(func(): continue_endless_requested.emit())
	_result_view.retry_requested.connect(func(): start_run_requested.emit(_selected_hero_id))
	_result_view.return_to_select_requested.connect(func(): return_to_select_requested.emit())
	add_child(_result_view)


func _on_hero_chosen(hero_id: String) -> void:
	_selected_hero_id = hero_id
	AudioMgr.play_sfx("ui_select", 0.0)
	start_run_requested.emit(hero_id)


func show_hero_select() -> void:
	visible = true
	_select_root.visible = true
	_result_view.visible = false
	if _record_label:
		if GameState.best_wave > 0:
			_record_label.text = "历史最高纪录：第 %d 波  ·  单局最高击杀：%d  ·  主线通关：%d 次" % [
				GameState.best_wave, GameState.best_kills, GameState.clears
			]
			_record_label.visible = true
		else:
			_record_label.visible = false
	AudioMgr.play_music("menu")


func show_result(is_victory: bool) -> void:
	visible = true
	_select_root.visible = false
	_result_view.visible = true
	_result_view.display_result(is_victory)
