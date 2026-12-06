class_name HudSkillDock
extends HBoxContainer

## 战斗 HUD 底部 6 槽位自动法术栏（按槽位签名按需重建，帧级更新冷却遮罩与施法边框闪光）

var _last_signature: String = "__uninitialized__"
var _slot_cd_overlays: Array[ColorRect] = []
var _slot_flash_borders: Array[PanelContainer] = []
var _slot_base_colors: Array[Color] = []


func _ready() -> void:
	add_theme_constant_override("separation", 10)


func refresh(force: bool = false) -> void:
	var sig := GameState.inventory.build_signature()
	if not force and sig == _last_signature:
		return
	_last_signature = sig

	for c in get_children():
		c.queue_free()
	_slot_cd_overlays.clear()
	_slot_flash_borders.clear()
	_slot_base_colors.clear()

	for i in range(GameState.MAX_SPELL_SLOTS):
		var slot_p := PanelContainer.new()
		slot_p.custom_minimum_size = Vector2(78, 78)
		if i < GameState.spell_slots.size():
			_populate_filled_slot(slot_p, GameState.spell_slots[i])
		else:
			_populate_empty_slot(slot_p)
		add_child(slot_p)


func _populate_filled_slot(slot_p: PanelContainer, slot: SpellSlot) -> void:
	var sp := DataDB.get_spell(slot.id)
	var fac_col := DataDB.get_faction_color(str(sp.get("faction", "lyonar")))
	var slot_bd := UIPalette.ACCENT_MYTHIC if slot.tier >= 5 else (UIPalette.ACCENT_AWAKENED if slot.tier == 4 else fac_col)
	var bg_col := Color("#1f1130") if slot.tier >= 5 else Color("#141a2b")
	slot_p.add_theme_stylebox_override("panel", UIHelper.make_box(bg_col, slot_bd, 3 if slot.tier >= 5 else 2, 8, 5))

	var holder := Control.new()
	holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	slot_p.add_child(holder)

	var ic := UIWidgets.make_icon_rect(SpriteLoader.get_texture(str(sp.get("icon", ""))))
	ic.set_anchors_preset(Control.PRESET_FULL_RECT)
	holder.add_child(ic)

	var cd_ov := ColorRect.new()
	cd_ov.anchor_left = 0.0
	cd_ov.anchor_right = 1.0
	cd_ov.anchor_top = 1.0
	cd_ov.anchor_bottom = 1.0
	cd_ov.color = Color(0.03, 0.04, 0.08, 0.68)
	cd_ov.visible = false
	holder.add_child(cd_ov)

	_slot_cd_overlays.append(cd_ov)
	_slot_flash_borders.append(slot_p)
	_slot_base_colors.append(slot_bd)

	var star_str := "★5" if slot.tier >= 5 else ("★4" if slot.tier == 4 else "★".repeat(slot.tier))
	var tl := UIWidgets.make_label(star_str, 14, UIPalette.tier_color(slot.tier), HORIZONTAL_ALIGNMENT_RIGHT)
	tl.anchor_left = 0.0
	tl.anchor_right = 1.0
	tl.anchor_top = 0.66
	tl.anchor_bottom = 1.0
	tl.add_theme_color_override("font_outline_color", Color.BLACK)
	tl.add_theme_constant_override("outline_size", 3)
	holder.add_child(tl)


func _populate_empty_slot(slot_p: PanelContainer) -> void:
	slot_p.add_theme_stylebox_override("panel", UIHelper.make_box(Color("#0e121d"), Color("#232c44"), 1, 8, 5))
	var empty_l := UIWidgets.make_label("空槽", 14, Color("#3d4763"), HORIZONTAL_ALIGNMENT_CENTER)
	empty_l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	slot_p.add_child(empty_l)


func update_cooldowns(spell_runner: SpellRunner) -> void:
	if spell_runner == null:
		return
	for i in range(_slot_cd_overlays.size()):
		var cd_ratio := spell_runner.get_slot_cd_ratio(i)
		var ov := _slot_cd_overlays[i]
		ov.anchor_top = 1.0 - cd_ratio
		ov.anchor_bottom = 1.0
		ov.visible = cd_ratio > 0.02

		var flash := spell_runner.get_slot_flash(i)
		if i < _slot_flash_borders.size():
			var base_c := _slot_base_colors[i]
			var sb := _slot_flash_borders[i].get_theme_stylebox("panel") as StyleBoxFlat
			if sb != null:
				sb.border_color = base_c.lerp(Color.WHITE, flash * 0.85)
