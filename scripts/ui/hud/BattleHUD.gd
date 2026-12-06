class_name BattleHUD
extends Control

## 战斗界面 HUD 顶层编排器
## 组合 HudOffscreenIndicator、HudSynergyBar、HudSkillDock，实现增量刷新无节点抖动。

signal fullscreen_toggle_requested()
signal pause_requested()

var arena: BattleArena

var _indicator_overlay: HudOffscreenIndicator
var _synergy_bar: HudSynergyBar
var _skill_dock: HudSkillDock

var _hero_avatar: TextureRect
var _hp_bar: ProgressBar
var _hp_label: Label
var _shield_bar: ProgressBar
var _shield_label: Label
var _gold_label: Label
var _dash_bars: Array[ProgressBar] = []
var _dash_status_label: Label
var _ult_bar: ProgressBar
var _ult_status_label: Label

var _wave_label: Label
var _biome_label: Label
var _timer_label: Label
var _boss_box: VBoxContainer
var _boss_name_label: Label
var _boss_bar: ProgressBar
var _buff_label: Label

var _artifact_label: Label
var _mute_btn: Button
var _fs_btn: Button

var _boss_intro_panel: PanelContainer
var _boss_intro_portrait: TextureRect
var _boss_intro_title: Label
var _boss_intro_timer: float = 0.0


func _ready() -> void:
	UIHelper.fill_parent(self)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_build_ui()
	EventBus.stats_changed.connect(_refresh_stats)
	EventBus.wave_started.connect(_on_wave_started)
	EventBus.boss_spawned.connect(_on_boss_spawned)
	EventBus.ultimate_energy_changed.connect(_on_ultimate_energy_changed)


func dismiss_boss_intro() -> void:
	_boss_intro_timer = 0.0
	if _boss_intro_panel:
		_boss_intro_panel.visible = false


func _build_ui() -> void:
	_indicator_overlay = HudOffscreenIndicator.new()
	_indicator_overlay.arena = arena
	add_child(_indicator_overlay)

	var margin := UIWidgets.make_margin_container(20, 20, 10, 16, true)
	add_child(margin)

	var main_v := VBoxContainer.new()
	main_v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	margin.add_child(main_v)

	main_v.add_child(_build_top_row())

	var mid_spacer := Control.new()
	mid_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mid_spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	main_v.add_child(mid_spacer)

	main_v.add_child(_build_bottom_row())
	_build_boss_intro_banner()


func _build_top_row() -> HBoxContainer:
	var top_h := HBoxContainer.new()
	top_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_h.add_theme_constant_override("separation", 18)

	top_h.add_child(_build_hero_status_panel())
	top_h.add_child(_build_wave_center_panel())

	var syn_panel := PanelContainer.new()
	syn_panel.custom_minimum_size = Vector2(468, 92)
	syn_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	syn_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.07, 0.12, 0.78), UIPalette.PANEL_HUD_BORDER, 2, 10, 8, true))
	_synergy_bar = HudSynergyBar.new()
	syn_panel.add_child(_synergy_bar)
	top_h.add_child(syn_panel)
	return top_h


func _build_hero_status_panel() -> PanelContainer:
	var hero_panel := PanelContainer.new()
	hero_panel.custom_minimum_size = Vector2(510, 114)
	hero_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	hero_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.07, 0.12, 0.78), UIPalette.PANEL_HUD_BORDER, 2, 10, 10, true))

	var hero_h := HBoxContainer.new()
	hero_h.add_theme_constant_override("separation", 14)
	hero_panel.add_child(hero_h)

	_hero_avatar = UIWidgets.make_icon_rect(null, Vector2(78, 78), false)
	hero_h.add_child(_hero_avatar)

	var bars_v := VBoxContainer.new()
	bars_v.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bars_v.alignment = BoxContainer.ALIGNMENT_CENTER
	bars_v.add_theme_constant_override("separation", 6)
	hero_h.add_child(bars_v)

	# 生命条
	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 10)
	bars_v.add_child(hp_row)
	_hp_bar = UIWidgets.make_progress_bar(Vector2(240, 22), Color("#1c1118"), Color("#4d2230"), Color("#e63946"), Color("#ff758f"), 5)
	hp_row.add_child(_hp_bar)
	_hp_label = UIWidgets.make_label("", 15)
	hp_row.add_child(_hp_label)

	# 圣盾与灵珠
	var sh_row := HBoxContainer.new()
	sh_row.add_theme_constant_override("separation", 10)
	bars_v.add_child(sh_row)
	_shield_bar = UIWidgets.make_progress_bar(Vector2(165, 16), Color("#121a28"), Color("#2c4166"), Color("#f2c94c"), Color("#fff0a8"), 4)
	sh_row.add_child(_shield_bar)
	_shield_label = UIWidgets.make_label("", 14, Color("#f2c94c"))
	sh_row.add_child(_shield_label)
	_gold_label = UIWidgets.make_label("", 15, UIPalette.ACCENT_GOLD)
	sh_row.add_child(_gold_label)

	# 双层充能冲刺条
	var dash_row := HBoxContainer.new()
	dash_row.add_theme_constant_override("separation", 8)
	bars_v.add_child(dash_row)
	dash_row.add_child(UIWidgets.make_label("冲刺 [SPACE]", 13, UIPalette.ACCENT_DASH))

	_dash_bars.clear()
	for _i in range(2):
		var db := UIWidgets.make_progress_bar(Vector2(82, 13), Color("#101a26"), Color("#284660"), Color("#4cc9f0"), Color("#a8f0ff"), 4)
		db.max_value = 1.0
		db.value = 1.0
		dash_row.add_child(db)
		_dash_bars.append(db)

	_dash_status_label = UIWidgets.make_label("", 13, Color("#a8f0ff"))
	dash_row.add_child(_dash_status_label)

	# 裂隙大招能量条
	var ult_row := HBoxContainer.new()
	ult_row.add_theme_constant_override("separation", 8)
	bars_v.add_child(ult_row)
	ult_row.add_child(UIWidgets.make_label("大招 [E/右键]", 13, UIPalette.ACCENT_MYTHIC))
	_ult_bar = UIWidgets.make_progress_bar(Vector2(174, 14), Color("#181024"), Color("#4b2868"), Color("#c77dff"), Color("#ffd166"), 4)
	_ult_bar.max_value = GameState.ULTIMATE_MAX_ENERGY
	_ult_bar.value = 0.0
	ult_row.add_child(_ult_bar)
	_ult_status_label = UIWidgets.make_label("0%", 13, Color("#e7b8ff"))
	ult_row.add_child(_ult_status_label)
	return hero_panel


func _build_wave_center_panel() -> Control:
	# 顶部中央紧凑半透明浮条：释放屏幕正上方黄金画框，完整呈现北侧大圣堂/大鸟居/血月/极光天际线
	var center_wrap := CenterContainer.new()
	center_wrap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_wrap.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	center_wrap.mouse_filter = Control.MOUSE_FILTER_IGNORE

	var mid_panel := PanelContainer.new()
	mid_panel.custom_minimum_size = Vector2(420, 52)
	mid_panel.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	mid_panel.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	mid_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.045, 0.06, 0.11, 0.62), Color(0.32, 0.42, 0.65, 0.76), 2, 10, 7, true))
	center_wrap.add_child(mid_panel)

	var mid_v := VBoxContainer.new()
	mid_v.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_v.add_theme_constant_override("separation", 3)
	mid_panel.add_child(mid_v)

	var wt_h := HBoxContainer.new()
	wt_h.alignment = BoxContainer.ALIGNMENT_CENTER
	wt_h.add_theme_constant_override("separation", 14)
	mid_v.add_child(wt_h)

	_wave_label = UIWidgets.make_label("", 20, UIPalette.TEXT_PRIMARY)
	wt_h.add_child(_wave_label)
	_biome_label = UIWidgets.make_label("", 15, Color("#a7bde8"))
	wt_h.add_child(_biome_label)
	_timer_label = UIWidgets.make_label("", 22, UIPalette.ACCENT_GOLD)
	wt_h.add_child(_timer_label)

	_boss_box = VBoxContainer.new()
	_boss_box.visible = false
	_boss_box.alignment = BoxContainer.ALIGNMENT_CENTER
	mid_v.add_child(_boss_box)

	_boss_name_label = UIWidgets.make_label("", 14, Color("#ff85a1"), HORIZONTAL_ALIGNMENT_CENTER)
	_boss_box.add_child(_boss_name_label)
	_boss_bar = UIWidgets.make_progress_bar(Vector2(410, 15), Color("#1f0e16"), Color("#6e1f38"), Color("#ff3355"), Color("#ff8fa3"), 4, 2)
	_boss_bar.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	_boss_box.add_child(_boss_bar)

	_buff_label = UIWidgets.make_label("", 13, Color("#ffe066"), HORIZONTAL_ALIGNMENT_CENTER)
	_buff_label.visible = false
	mid_v.add_child(_buff_label)
	return center_wrap


func _build_bottom_row() -> HBoxContainer:
	var bot_h := HBoxContainer.new()
	bot_h.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_h.add_theme_constant_override("separation", 16)

	var stat_panel := PanelContainer.new()
	stat_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	stat_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.07, 0.12, 0.86), Color("#303d5e"), 2, 10, 10, true))
	_artifact_label = UIWidgets.make_label("", 15, Color("#c9d4ee"))
	stat_panel.add_child(_artifact_label)
	bot_h.add_child(stat_panel)

	var left_sp := Control.new()
	left_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_h.add_child(left_sp)

	var dock_panel := PanelContainer.new()
	dock_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.07, 0.12, 0.90), Color("#3e4f78"), 2, 12, 10, true))
	_skill_dock = HudSkillDock.new()
	dock_panel.add_child(_skill_dock)
	bot_h.add_child(dock_panel)

	var right_sp := Control.new()
	right_sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bot_h.add_child(right_sp)

	var ctrl_panel := PanelContainer.new()
	ctrl_panel.size_flags_vertical = Control.SIZE_SHRINK_END
	ctrl_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.055, 0.07, 0.12, 0.86), Color("#303d5e"), 2, 10, 8, true))
	bot_h.add_child(ctrl_panel)

	var ctrl_h := HBoxContainer.new()
	ctrl_h.add_theme_constant_override("separation", 8)
	ctrl_panel.add_child(ctrl_h)

	var pause_btn := Button.new()
	pause_btn.text = "ESC 暂停"
	pause_btn.custom_minimum_size = Vector2(96, 36)
	pause_btn.pressed.connect(func(): pause_requested.emit())
	ctrl_h.add_child(pause_btn)

	_fs_btn = Button.new()
	_fs_btn.text = "F11 全屏"
	_fs_btn.custom_minimum_size = Vector2(96, 36)
	_fs_btn.pressed.connect(func(): fullscreen_toggle_requested.emit())
	ctrl_h.add_child(_fs_btn)

	_mute_btn = Button.new()
	_mute_btn.text = "音效:开"
	_mute_btn.custom_minimum_size = Vector2(92, 36)
	_mute_btn.pressed.connect(_on_toggle_mute)
	ctrl_h.add_child(_mute_btn)
	return bot_h


func _build_boss_intro_banner() -> void:
	var center_anchor := CenterContainer.new()
	UIHelper.fill_parent(center_anchor)
	center_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(center_anchor)

	_boss_intro_panel = PanelContainer.new()
	_boss_intro_panel.visible = false
	_boss_intro_panel.custom_minimum_size = Vector2(760, 210)
	_boss_intro_panel.add_theme_stylebox_override("panel", UIHelper.make_box(Color(0.11, 0.045, 0.09, 0.95), UIPalette.ACCENT_BOSS, 3, 14, 18, true))
	center_anchor.add_child(_boss_intro_panel)

	var bh := HBoxContainer.new()
	bh.add_theme_constant_override("separation", 22)
	_boss_intro_panel.add_child(bh)

	_boss_intro_portrait = UIWidgets.make_icon_rect(null, Vector2(180, 174), false)
	bh.add_child(_boss_intro_portrait)

	_boss_intro_title = UIWidgets.make_label("", 28, Color("#ff99aa"))
	_boss_intro_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_boss_intro_title.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	bh.add_child(_boss_intro_title)


func _on_toggle_mute() -> void:
	var is_muted := AudioMgr.toggle_mute()
	_mute_btn.text = "音效:关" if is_muted else "音效:开"


func _on_wave_started(wave_num: int, wave_data: Dictionary) -> void:
	if _indicator_overlay:
		_indicator_overlay.arena = arena
	if wave_num > GameState.MAX_WAVES:
		_wave_label.text = "无尽第 %d 波" % wave_num
		_wave_label.add_theme_color_override("font_color", Color("#ff7bff"))
	else:
		_wave_label.text = "第 %d / %d 波" % [wave_num, GameState.MAX_WAVES]
		_wave_label.add_theme_color_override("font_color", UIPalette.TEXT_PRIMARY)

	if arena != null:
		_biome_label.text = "· %s" % arena.current_biome_name

	_boss_box.visible = not str(wave_data.get("boss", "")).is_empty()
	dismiss_boss_intro()
	var hero := DataDB.get_hero(GameState.hero_id)
	_hero_avatar.texture = SpriteLoader.get_texture(str(hero.get("hex_portrait", hero.get("portrait", ""))))
	_refresh_stats()
	_on_ultimate_energy_changed(GameState.ultimate_energy, GameState.ULTIMATE_MAX_ENERGY)


func _on_ultimate_energy_changed(energy: float, max_energy: float) -> void:
	if _ult_bar == null:
		return
	_ult_bar.max_value = max_energy
	_ult_bar.value = energy
	if energy >= max_energy - 0.01:
		var hero := DataDB.get_hero(GameState.hero_id)
		_ult_status_label.text = "✦ %s 就绪!" % str(hero.get("ult_name", "大招"))
		_ult_status_label.add_theme_color_override("font_color", UIPalette.ACCENT_GOLD)
		_ult_bar.modulate = Color(1.3, 1.18, 0.95, 1.0)
	else:
		_ult_status_label.text = "%d%%" % int(floor((energy / maxf(1.0, max_energy)) * 100.0))
		_ult_status_label.add_theme_color_override("font_color", Color("#e7b8ff"))
		_ult_bar.modulate = Color.WHITE


func _on_boss_spawned(_boss: Node, boss_data: Dictionary) -> void:
	_boss_box.visible = true
	_boss_name_label.text = "BOSS · %s" % str(boss_data.get("name", "强敌"))
	_boss_intro_title.text = "警告！裂隙霸主降临\n%s\n击败 Boss 完成本波挑战" % str(boss_data.get("name", "BOSS"))
	_boss_intro_portrait.texture = SpriteLoader.get_texture(str(boss_data.get("portrait", "")))
	_boss_intro_panel.visible = true
	_boss_intro_timer = 2.6


func _process(delta: float) -> void:
	if not visible:
		return
	if _boss_intro_timer > 0.0:
		_boss_intro_timer -= delta
		if _boss_intro_timer <= 0.0:
			_boss_intro_panel.visible = false

	if arena == null or not arena.wave_active:
		if _indicator_overlay:
			_indicator_overlay.queue_redraw()
		if _buff_label:
			_buff_label.visible = false
		return

	var buff_parts := GameState.buffs.get_active_hud_labels()
	_buff_label.visible = not buff_parts.is_empty()
	if _buff_label.visible:
		_buff_label.text = "  |  ".join(buff_parts)

	_indicator_overlay.tick(delta)
	_update_wave_timer_and_boss_bar()
	_update_dash_meter()
	_skill_dock.update_cooldowns(arena.spell_runner)


func _update_wave_timer_and_boss_bar() -> void:
	var total_hp := 0.0
	var total_max := 0.0
	var alive_bosses := 0
	for b_raw in arena.active_bosses:
		if not is_instance_valid(b_raw):
			continue
		var b: EnemyActor = b_raw
		if not b.is_dead:
			total_hp += maxf(0.0, b.hp)
			total_max += maxf(1.0, b.max_hp)
			alive_bosses += 1

	if alive_bosses > 0:
		_timer_label.text = "击败双 BOSS" if alive_bosses > 1 else "击败 BOSS"
		_boss_bar.max_value = total_max
		_boss_bar.value = total_hp
	else:
		_timer_label.text = "%02ds" % int(ceil(maxf(0.0, arena.wave_time_left)))


func _update_dash_meter() -> void:
	if not is_instance_valid(arena.player):
		return
	var p := arena.player
	for i in range(_dash_bars.size()):
		if i < p.dash_charges:
			_dash_bars[i].value = 1.0
			_dash_bars[i].modulate = Color(1.0, 1.0, 1.0, 1.0)
		elif i == p.dash_charges:
			_dash_bars[i].value = p.get_dash_recharge_ratio()
			_dash_bars[i].modulate = Color(0.72, 0.85, 0.95, 0.85)
		else:
			_dash_bars[i].value = 0.0
			_dash_bars[i].modulate = Color(0.5, 0.55, 0.65, 0.6)

	if p.dash_charges >= p.max_dash_charges:
		_dash_status_label.text = "2/2 就绪"
	else:
		var rem := maxf(0.0, GameState.get_dash_cooldown() - p.dash_recharge_timer)
		_dash_status_label.text = "%d/2 (%.1fs)" % [p.dash_charges, rem]


func _refresh_stats() -> void:
	if _hp_bar == null:
		return
	_hp_bar.max_value = GameState.max_hp
	_hp_bar.value = GameState.hp
	_hp_label.text = "%d / %d" % [int(ceil(GameState.hp)), int(GameState.max_hp)]

	_shield_bar.max_value = maxf(20.0, GameState.max_hp)
	_shield_bar.value = GameState.shield
	_shield_label.text = "盾 %d" % int(round(GameState.shield))
	_gold_label.text = "灵珠 %d" % GameState.gold

	_synergy_bar.refresh()
	_skill_dock.refresh()
	_artifact_label.text = "神器:%d | 残页:%d | 刷新券:%d | 击杀:%d" % [
		GameState.artifacts.size(),
		GameState.ascension_shards,
		GameState.free_reroll_tickets,
		GameState.kills,
	]
