class_name HeroPedestalPreview
extends Control

## 主菜单选人卡片内嵌的“HD-2D 阵营石台立绘橱窗”
## 四位主将统一采用原版大师级手绘像素立姿 + 阵营光环石台，支持悬停挥武演出与 ★二阶觉醒外观一键预览。

var _hero_data: Dictionary = {}
var _hero_id: String = ""
var _accent_col: Color = Color.GOLD
var _show_tier2: bool = false
var _hovered: bool = false
var _spin_time: float = 0.0

var _sprite_holder: Control
var _anim_sprite: AnimatedSprite2D
var _tier_btn: Button
var _pedestal_ring: Control


func setup(hero: Dictionary) -> void:
	_hero_data = hero
	_hero_id = str(hero.get("id", "lyonar_general"))
	_accent_col = Color.html(str(hero.get("color", "#f2c94c")))
	_spin_time = randf() * TAU
	clip_contents = true

	_build_backdrop_and_pedestal()
	_build_pixel_hero_actor()
	_build_overlay_badges()

	mouse_entered.connect(_on_hover_enter)
	mouse_exited.connect(_on_hover_exit)


func _build_backdrop_and_pedestal() -> void:
	var bg_portrait := UIWidgets.make_icon_rect(
		SpriteLoader.get_texture(str(_hero_data.get("portrait", ""))),
		Vector2.ZERO,
		false
	)
	bg_portrait.set_anchors_preset(Control.PRESET_FULL_RECT)
	bg_portrait.modulate = Color(0.32, 0.34, 0.44, 0.55)
	bg_portrait.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg_portrait)

	_pedestal_ring = Control.new()
	_pedestal_ring.set_anchors_preset(Control.PRESET_FULL_RECT)
	_pedestal_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_pedestal_ring.draw.connect(_draw_pedestal)
	add_child(_pedestal_ring)


func _build_pixel_hero_actor() -> void:
	_sprite_holder = Control.new()
	_sprite_holder.set_anchors_preset(Control.PRESET_FULL_RECT)
	_sprite_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_sprite_holder)

	_anim_sprite = AnimatedSprite2D.new()
	_anim_sprite.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	var out_col := Color(_accent_col.r * 1.15, _accent_col.g * 1.15, _accent_col.b * 1.15, 0.94)
	_anim_sprite.material = UIHelper.make_pixel_outline_material(out_col, 1.1)
	_sprite_holder.add_child(_anim_sprite)

	_refresh_hero_form()


func _build_overlay_badges() -> void:
	var crest := UIWidgets.make_icon_rect(SpriteLoader.get_texture(str(_hero_data.get("crest", ""))), Vector2.ZERO, false)
	crest.anchor_left = 1.0
	crest.anchor_right = 1.0
	crest.offset_left = -54
	crest.offset_right = -6
	crest.offset_top = 6
	crest.offset_bottom = 54
	crest.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(crest)

	_tier_btn = Button.new()
	_tier_btn.custom_minimum_size = Vector2(118, 30)
	_tier_btn.anchor_left = 0.0
	_tier_btn.anchor_top = 1.0
	_tier_btn.anchor_bottom = 1.0
	_tier_btn.offset_left = 8
	_tier_btn.offset_right = 128
	_tier_btn.offset_top = -38
	_tier_btn.offset_bottom = -8
	_tier_btn.add_theme_font_size_override("font_size", 13)
	_tier_btn.pressed.connect(_on_toggle_tier)
	_update_tier_btn_text()
	add_child(_tier_btn)


func _update_tier_btn_text() -> void:
	if _tier_btn != null:
		_tier_btn.text = "★ 二阶觉醒态" if _show_tier2 else "☆ 预览觉醒态"


func _on_toggle_tier() -> void:
	_show_tier2 = not _show_tier2
	_update_tier_btn_text()
	AudioMgr.play_sfx("ui_select", -5.0)
	_refresh_hero_form()
	if _anim_sprite.sprite_frames and _anim_sprite.sprite_frames.has_animation("attack"):
		_anim_sprite.speed_scale = 1.35
		_anim_sprite.play("attack")


func _refresh_hero_form() -> void:
	var uid := (
		str(_hero_data.get("tier2_unit_id", _hero_data.get("unit_id", "f1_general"))) if _show_tier2
		else str(_hero_data.get("unit_id", "f1_general"))
	)
	var pack := SpriteLoader.get_unit_pack(uid)
	if not pack.is_empty():
		_anim_sprite.sprite_frames = pack["frames"]
		_anim_sprite.offset = pack["offset"]
		var sc := 2.85 if _show_tier2 else 2.68
		_anim_sprite.scale = Vector2(sc, sc)
		_anim_sprite.speed_scale = 1.0
		var idle_anim := "breathing" if _anim_sprite.sprite_frames.has_animation("breathing") else "idle"
		_anim_sprite.play(idle_anim)


func _on_hover_enter() -> void:
	_hovered = true
	if _anim_sprite and _anim_sprite.sprite_frames and _anim_sprite.sprite_frames.has_animation("attack"):
		_anim_sprite.speed_scale = 1.35
		_anim_sprite.play("attack")


func _on_hover_exit() -> void:
	_hovered = false
	if _anim_sprite and _anim_sprite.sprite_frames:
		_anim_sprite.speed_scale = 1.0
		var idle_anim := "breathing" if _anim_sprite.sprite_frames.has_animation("breathing") else "idle"
		_anim_sprite.play(idle_anim)


func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	_spin_time += delta * (1.5 if _hovered else 0.72)
	if _anim_sprite != null:
		_anim_sprite.position = Vector2(size.x * 0.5, size.y * 0.78)
		if not _anim_sprite.is_playing() and _anim_sprite.sprite_frames:
			_anim_sprite.speed_scale = 1.0
			var idle_anim := "breathing" if _anim_sprite.sprite_frames.has_animation("breathing") else "idle"
			_anim_sprite.play(idle_anim)
	if _pedestal_ring:
		_pedestal_ring.queue_redraw()


func _draw_pedestal() -> void:
	var c := Vector2(size.x * 0.5, size.y * 0.79)
	_pedestal_ring.draw_set_transform(c, 0.0, Vector2(1.0, 0.36))
	_pedestal_ring.draw_circle(Vector2.ZERO, 74.0, Color(0.04, 0.05, 0.09, 0.76))
	var glow_mult := 1.45 if (_show_tier2 or _hovered) else 1.05
	var rcol := Color(_accent_col.r * glow_mult, _accent_col.g * glow_mult, _accent_col.b * glow_mult, 0.85)
	_pedestal_ring.draw_arc(Vector2.ZERO, 72.0, 0.0, TAU, 42, rcol, 3.0)
	_pedestal_ring.draw_arc(Vector2.ZERO, 56.0, _spin_time, _spin_time + PI * 1.35, 32, rcol.lightened(0.25), 2.0)
	_pedestal_ring.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
