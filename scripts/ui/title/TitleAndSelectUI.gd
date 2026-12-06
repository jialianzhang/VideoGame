class_name TitleAndSelectUI
extends Control

## 标题与 4 阵营主将选择界面（组合 RunResultView 承担结算切换）

signal start_run_requested(hero_id: String)
signal continue_endless_requested()
signal return_to_select_requested()
signal fullscreen_toggle_requested()
signal settings_requested()
signal preview_biome_requested(biome_id: String)

var _select_root: Control
var _record_label: Label
var _stage_preview_label: Label
var _danger_btns: Array[Button] = []
var _danger_desc_label: Label
var _hero_badge_labels: Dictionary = {}
var _codex_modal: CodexModal
var _result_view: RunResultView
var _selected_hero_id: String = GameConstants.DEFAULT_HERO_ID
var _last_preview_biome: String = "lyonar"


func _ready() -> void:
	UIHelper.fill_parent(self)
	_build_hero_select()
	_build_result_view()
	_codex_modal = CodexModal.new()
	add_child(_codex_modal)
	show_hero_select()


func _build_hero_select() -> void:
	_select_root = Control.new()
	UIHelper.fill_parent(_select_root)
	add_child(_select_root)

	# 轻柔暗幕叠加在活生生的实景 3D HD-2D 舞台之上，保证立体全景穿透同时文字清晰可读
	var scrim := ColorRect.new()
	scrim.color = Color(0.025, 0.032, 0.068, 0.34)
	scrim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	UIHelper.fill_parent(scrim)
	_select_root.add_child(scrim)

	var margin := UIWidgets.make_margin_container(56, 56, 30, 28)
	_select_root.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 18)
	margin.add_child(v)

	v.add_child(_build_header_bar())
	v.add_child(_build_danger_bar())

	var cards_h := HBoxContainer.new()
	cards_h.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cards_h.add_theme_constant_override("separation", 22)
	v.add_child(cards_h)

	for hero in DataDB.heroes:
		cards_h.add_child(_build_hero_card(hero))

	var foot_h := HBoxContainer.new()
	foot_h.add_theme_constant_override("separation", 16)
	v.add_child(foot_h)

	var foot := UIWidgets.make_label(
		"操作：WASD / 方向键 / 手柄摇杆移动  ·  SPACE / SHIFT 精准冲刺  ·  E / 右键 裂隙大招  ·  ESC 暂停设置  ·  F11 全屏",
		14,
		Color("#cfd8f2"),
		HORIZONTAL_ALIGNMENT_LEFT
	)
	foot.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.07))
	foot.add_theme_constant_override("outline_size", 3)
	foot_h.add_child(foot)

	_stage_preview_label = UIWidgets.make_label("✦ 实景舞台：圣光金殿", 14, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	_stage_preview_label.add_theme_color_override("font_outline_color", Color(0.03, 0.03, 0.07))
	_stage_preview_label.add_theme_constant_override("outline_size", 3)
	foot_h.add_child(_stage_preview_label)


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

	var right_btns := HBoxContainer.new()
	right_btns.add_theme_constant_override("separation", 8)
	right_btns.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	top_h.add_child(right_btns)

	var codex_btn := Button.new()
	codex_btn.custom_minimum_size = Vector2(118, 44)
	codex_btn.text = "图鉴与成就"
	codex_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", -3.0)
		if _codex_modal:
			_codex_modal.open_codex()
	)
	right_btns.add_child(codex_btn)

	var set_btn := Button.new()
	set_btn.custom_minimum_size = Vector2(90, 44)
	set_btn.text = "设置"
	set_btn.pressed.connect(func(): settings_requested.emit())
	right_btns.add_child(set_btn)

	var fs_btn := Button.new()
	fs_btn.custom_minimum_size = Vector2(130, 44)
	fs_btn.text = "F11 全屏/窗口"
	fs_btn.pressed.connect(func(): fullscreen_toggle_requested.emit())
	right_btns.add_child(fs_btn)
	return top_h


func _build_danger_bar() -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.05, 0.068, 0.125, 0.76), Color("#364c78"), 1, 10, 10))
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	p.add_child(v)

	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 8)
	v.add_child(row)

	row.add_child(UIWidgets.make_label("裂隙危险等级（零局外数值 · 公平构筑）：", 15, UIPalette.ACCENT_GOLD))
	_danger_btns.clear()
	for d_def in RunSaveStore.DANGER_DEFS:
		var lv := int(d_def["level"])
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(126, 34)
		btn.text = str(d_def["name"])
		btn.pressed.connect(_on_select_danger.bind(lv))
		row.add_child(btn)
		_danger_btns.append(btn)

	_danger_desc_label = UIWidgets.make_label("", 14, Color("#c7d6f5"), HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_danger_desc_label)
	return p


func _on_select_danger(lv: int) -> void:
	if lv > GameState.save_store.unlocked_danger:
		return
	GameState.danger_level = lv
	AudioMgr.play_sfx("ui_select", -4.0)
	_refresh_danger_bar()
	if lv >= 5:
		_request_stage_preview("rift_core")


func _request_stage_preview(biome_id: String) -> void:
	if biome_id.is_empty():
		return
	if _stage_preview_label != null:
		var bdef := DataDB.get_biome(biome_id)
		_stage_preview_label.text = "✦ 实景舞台：%s" % bdef.display_name
	if biome_id == _last_preview_biome:
		return
	_last_preview_biome = biome_id
	preview_biome_requested.emit(biome_id)


func _refresh_danger_bar() -> void:
	var max_d := GameState.save_store.unlocked_danger
	GameState.danger_level = clampi(GameState.danger_level, 0, max_d)
	for i in range(_danger_btns.size()):
		var btn := _danger_btns[i]
		var locked := i > max_d
		var selected := i == GameState.danger_level
		btn.disabled = locked
		btn.text = ("🔒 D%d" % i) if locked else str(RunSaveStore.DANGER_DEFS[i]["name"])
		btn.tooltip_text = ("通关危险 D%d 解锁" % (i - 1)) if locked else str(RunSaveStore.DANGER_DEFS[i]["desc"])
		if selected:
			btn.add_theme_stylebox_override("normal", UIHelper.make_box(Color("#47205c"), UIPalette.ACCENT_GOLD, 2, 7, 4))
		else:
			btn.add_theme_stylebox_override("normal", UIHelper.make_box(Color("#121829"), Color("#2c3a5c"), 1, 7, 4))
	if _danger_desc_label:
		_danger_desc_label.text = str(RunSaveStore.DANGER_DEFS[GameState.danger_level]["desc"])


func _build_hero_card(hero: Dictionary) -> PanelContainer:
	var col := Color.html(hero.get("color", "#f2c94c"))
	var fac := str(hero.get("faction", "lyonar"))
	var card := PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.058, 0.075, 0.132, 0.78), col, 2, 14, 18, true))
	card.mouse_entered.connect(func(): _request_stage_preview(fac))

	var cv := VBoxContainer.new()
	cv.add_theme_constant_override("separation", 12)
	card.add_child(cv)

	var preview := HeroPedestalPreview.new()
	preview.custom_minimum_size = Vector2(0, 320)
	preview.size_flags_vertical = Control.SIZE_EXPAND_FILL
	preview.setup(hero)
	cv.add_child(preview)

	cv.add_child(UIWidgets.make_label(str(hero.get("name", "")), 24, col, HORIZONTAL_ALIGNMENT_CENTER))
	var badge := UIWidgets.make_label("", 13, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	cv.add_child(badge)
	_hero_badge_labels[str(hero["id"])] = badge

	var sp := DataDB.get_spell(str(hero.get("start_spell", "")))
	var ult_name := str(hero.get("ult_name", "裂隙大招"))
	var stats_text := "生命 %d  |  移速 %d  |  暴击 %d%%\n冲刺 %.2fs ×2  |  初始：%s  |  大招：%s" % [
		int(hero.get("max_hp", 100)),
		int(hero.get("move_speed", 295)),
		int(round(float(hero.get("crit_chance", 0.08)) * 100.0)),
		float(hero.get("dash_cooldown", 1.2)),
		sp.get("name", ""),
		ult_name,
	]
	cv.add_child(UIWidgets.make_label(stats_text, 14, Color("#edf2ff"), HORIZONTAL_ALIGNMENT_CENTER))
	var desc_txt := "%s\n【大招·%s】%s" % [str(hero.get("passive_desc", "")), ult_name, str(hero.get("ult_desc", ""))]
	cv.add_child(UIWidgets.make_label(desc_txt, 14, Color("#b4c0de"), HORIZONTAL_ALIGNMENT_CENTER, true))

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
			_record_label.text = "历史最高：第 %d 波  ·  单局最高击杀：%d  ·  主线通关：%d 次  ·  里程碑成就：%d/%d" % [
				GameState.best_wave, GameState.best_kills, GameState.clears,
				GameState.save_store.achievements.size(), RunSaveStore.ACHIEVEMENTS.size(),
			]
			_record_label.visible = true
		else:
			_record_label.visible = false
	_refresh_danger_bar()
	_last_preview_biome = "rift_core" if GameState.danger_level >= 5 else str(DataDB.get_hero(_selected_hero_id).get("faction", "lyonar"))
	if _stage_preview_label != null:
		_stage_preview_label.text = "✦ 实景舞台：%s" % DataDB.get_biome(_last_preview_biome).display_name
	for hid in _hero_badge_labels.keys():
		var bd := GameState.save_store.get_hero_best_danger(str(hid))
		var lbl: Label = _hero_badge_labels[hid]
		if bd >= 5:
			lbl.text = "♛ 终焉裂隙 D5 征服者"
			lbl.visible = true
		elif bd >= 0:
			lbl.text = "★ 最高通关：危险 D%d" % bd
			lbl.visible = true
		else:
			lbl.text = "尚未通关"
			lbl.visible = true
	AudioMgr.play_music("menu")


func show_result(is_victory: bool) -> void:
	visible = true
	_select_root.visible = false
	_result_view.visible = true
	_result_view.display_result(is_victory)
