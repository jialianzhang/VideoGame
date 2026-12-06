class_name PauseSettingsModal
extends Control

## 战斗暂停与全局设置弹窗（PROCESS_MODE_ALWAYS，兼容局内 ESC 暂停与标题页设置）

signal resume_requested()
signal restart_requested()
signal return_to_select_requested()
signal fullscreen_toggle_requested()

var _title_lbl: Label
var _master_slider: HSlider
var _master_val: Label
var _music_slider: HSlider
var _music_val: Label
var _sfx_slider: HSlider
var _sfx_val: Label
var _vfx_slider: HSlider
var _vfx_val: Label
var _shake_btn: CheckButton
var _dmg_mode_btn: Button
var _quality_btn: Button

var _battle_actions_box: HBoxContainer
var _resume_btn: Button
var _is_in_battle: bool = false
var _syncing: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	UIHelper.fill_parent(self)
	visible = false
	_build_ui()


func _build_ui() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.78)
	UIHelper.fill_parent(dim)
	add_child(dim)

	var center := CenterContainer.new()
	UIHelper.fill_parent(center)
	add_child(center)

	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(640, 520)
	panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.075, 0.095, 0.16, 0.97), UIPalette.ACCENT_GOLD, 2, 14, 24, true))
	center.add_child(panel)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 14)
	panel.add_child(v)

	_title_lbl = UIWidgets.make_label("战斗已暂停 · 设置", 30, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_CENTER)
	v.add_child(_title_lbl)

	var sliders_v := VBoxContainer.new()
	sliders_v.add_theme_constant_override("separation", 10)
	v.add_child(sliders_v)

	var m_row := _make_slider_row("主音量", 0.0, 1.0, 0.05)
	_master_slider = m_row["slider"]
	_master_val = m_row["val"]
	_master_slider.value_changed.connect(_on_setting_changed)
	sliders_v.add_child(m_row["row"])

	var b_row := _make_slider_row("背景音乐 (BGM)", 0.0, 1.0, 0.05)
	_music_slider = b_row["slider"]
	_music_val = b_row["val"]
	_music_slider.value_changed.connect(_on_setting_changed)
	sliders_v.add_child(b_row["row"])

	var s_row := _make_slider_row("战斗音效 (SFX)", 0.0, 1.0, 0.05)
	_sfx_slider = s_row["slider"]
	_sfx_val = s_row["val"]
	_sfx_slider.value_changed.connect(_on_setting_changed)
	sliders_v.add_child(s_row["row"])

	var vfx_row := _make_slider_row("己方特效透明度", 0.30, 1.0, 0.05)
	_vfx_slider = vfx_row["slider"]
	_vfx_val = vfx_row["val"]
	_vfx_slider.value_changed.connect(_on_setting_changed)
	sliders_v.add_child(vfx_row["row"])

	var opt_h := HBoxContainer.new()
	opt_h.add_theme_constant_override("separation", 16)
	v.add_child(opt_h)

	_shake_btn = CheckButton.new()
	_shake_btn.text = "屏幕震动"
	_shake_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shake_btn.toggled.connect(func(_v): _on_setting_changed(0.0))
	opt_h.add_child(_shake_btn)

	_dmg_mode_btn = Button.new()
	_dmg_mode_btn.custom_minimum_size = Vector2(210, 40)
	_dmg_mode_btn.pressed.connect(_on_cycle_dmg_mode)
	opt_h.add_child(_dmg_mode_btn)

	var fs_btn := Button.new()
	fs_btn.custom_minimum_size = Vector2(130, 40)
	fs_btn.text = "切换全屏"
	fs_btn.pressed.connect(func(): fullscreen_toggle_requested.emit())
	opt_h.add_child(fs_btn)

	var gfx_h := HBoxContainer.new()
	gfx_h.add_theme_constant_override("separation", 12)
	v.add_child(gfx_h)

	var gfx_lbl := UIWidgets.make_label("3D 舞台画面品质", 16, UIPalette.TEXT_PRIMARY)
	gfx_lbl.custom_minimum_size = Vector2(160, 0)
	gfx_h.add_child(gfx_lbl)

	_quality_btn = Button.new()
	_quality_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_quality_btn.custom_minimum_size = Vector2(0, 42)
	_quality_btn.pressed.connect(_on_cycle_quality)
	gfx_h.add_child(_quality_btn)

	var sep := Control.new()
	sep.size_flags_vertical = Control.SIZE_EXPAND_FILL
	v.add_child(sep)

	_battle_actions_box = HBoxContainer.new()
	_battle_actions_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_battle_actions_box.add_theme_constant_override("separation", 14)
	v.add_child(_battle_actions_box)

	var restart_btn := Button.new()
	restart_btn.custom_minimum_size = Vector2(180, 46)
	restart_btn.text = "同主将重开"
	restart_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		restart_requested.emit()
	)
	_battle_actions_box.add_child(restart_btn)

	var quit_btn := Button.new()
	quit_btn.custom_minimum_size = Vector2(200, 46)
	quit_btn.text = "放弃并返回主将页"
	UIWidgets.style_accent_button(quit_btn, Color("#521b26"), UIPalette.ACCENT_DANGER, Color("#732535"), Color.WHITE)
	quit_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		return_to_select_requested.emit()
	)
	_battle_actions_box.add_child(quit_btn)

	_resume_btn = Button.new()
	_resume_btn.custom_minimum_size = Vector2(0, 50)
	_resume_btn.text = "继续战斗 [ESC]"
	UIWidgets.style_accent_button(_resume_btn, Color("#1f5e3b"), Color("#48c774"), Color("#28784b"), Color("#7bf2a2"))
	_resume_btn.pressed.connect(func():
		AudioMgr.play_sfx("ui_select", 0.0)
		resume_requested.emit()
	)
	v.add_child(_resume_btn)


func _make_slider_row(label_text: String, min_v: float, max_v: float, step_v: float) -> Dictionary:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)

	var lbl := UIWidgets.make_label(label_text, 16, UIPalette.TEXT_PRIMARY)
	lbl.custom_minimum_size = Vector2(160, 0)
	row.add_child(lbl)

	var sl := HSlider.new()
	sl.min_value = min_v
	sl.max_value = max_v
	sl.step = step_v
	sl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(sl)

	var val := UIWidgets.make_label("100%", 15, UIPalette.ACCENT_GOLD, HORIZONTAL_ALIGNMENT_RIGHT)
	val.custom_minimum_size = Vector2(56, 0)
	row.add_child(val)
	return {"row": row, "slider": sl, "val": val}


func open_modal(in_battle: bool) -> void:
	_is_in_battle = in_battle
	_title_lbl.text = "战斗已暂停 · 设置" if in_battle else "游戏设置"
	_battle_actions_box.visible = in_battle
	_resume_btn.text = "继续战斗 [ESC]" if in_battle else "保存并关闭 [ESC]"
	_sync_from_settings()
	visible = true


func _sync_from_settings() -> void:
	_syncing = true
	var st := GameState.settings
	_master_slider.value = st.master_volume
	_music_slider.value = st.music_volume
	_sfx_slider.value = st.sfx_volume
	_vfx_slider.value = st.vfx_opacity
	_shake_btn.button_pressed = st.screen_shake_enabled
	_refresh_value_labels()
	_syncing = false


func _refresh_value_labels() -> void:
	var st := GameState.settings
	_master_val.text = "%d%%" % int(round(st.master_volume * 100.0))
	_music_val.text = "%d%%" % int(round(st.music_volume * 100.0))
	_sfx_val.text = "%d%%" % int(round(st.sfx_volume * 100.0))
	_vfx_val.text = "%d%%" % int(round(st.vfx_opacity * 100.0))
	var mode_names := ["伤害飘字：全部聚合", "伤害飘字：仅暴击", "伤害飘字：关闭"]
	_dmg_mode_btn.text = mode_names[clampi(st.damage_numbers_mode, 0, 2)]
	if _quality_btn != null:
		var q_descs := [
			"画面品质：流畅（零重后处理 · 无尽极致帧率）",
			"画面品质：平衡（接触阴影 + 云影 + 轻景深）",
			"画面品质：电影（体积光雾 + 高精 SSAO + 全特效）",
		]
		_quality_btn.text = q_descs[clampi(st.graphics_quality, 0, 2)]


func _on_setting_changed(_val: float) -> void:
	if _syncing:
		return
	var st := GameState.settings
	st.master_volume = _master_slider.value
	st.music_volume = _music_slider.value
	st.sfx_volume = _sfx_slider.value
	st.vfx_opacity = _vfx_slider.value
	st.screen_shake_enabled = _shake_btn.button_pressed
	st.save_settings()
	_refresh_value_labels()


func _on_cycle_dmg_mode() -> void:
	var st := GameState.settings
	st.damage_numbers_mode = (st.damage_numbers_mode + 1) % 3
	st.save_settings()
	AudioMgr.play_sfx("ui_select", -4.0)
	_refresh_value_labels()


func _on_cycle_quality() -> void:
	var st := GameState.settings
	st.graphics_quality = (st.graphics_quality + 1) % 3
	st.save_settings()
	AudioMgr.play_sfx("ui_select", -4.0)
	_refresh_value_labels()
