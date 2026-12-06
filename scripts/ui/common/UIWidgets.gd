class_name UIWidgets
extends RefCounted

## 通用纯代码 UI 控件工厂（消除标题页、HUD 与商店中大量重复的样式组装样板代码）


static func make_label(
	text: String = "",
	font_size: int = 16,
	color: Color = UIPalette.TEXT_PRIMARY,
	align: HorizontalAlignment = HORIZONTAL_ALIGNMENT_LEFT,
	autowrap: bool = false
) -> Label:
	var lbl := Label.new()
	lbl.text = text
	lbl.horizontal_alignment = align
	lbl.add_theme_font_size_override("font_size", font_size)
	lbl.add_theme_color_override("font_color", color)
	if autowrap:
		lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return lbl


static func make_progress_bar(
	min_size: Vector2,
	bg_col: Color,
	bg_border: Color,
	fill_col: Color,
	fill_border: Color,
	radius: int = 5,
	border_w: int = 1
) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.custom_minimum_size = min_size
	bar.show_percentage = false
	bar.add_theme_stylebox_override("background", UIHelper.make_box(bg_col, bg_border, border_w, radius, 0))
	bar.add_theme_stylebox_override("fill", UIHelper.make_box(fill_col, fill_border, 0, radius, 0))
	return bar


static func make_icon_rect(
	tex: Texture2D,
	min_size: Vector2 = Vector2.ZERO,
	nearest: bool = true
) -> TextureRect:
	var tr := TextureRect.new()
	if min_size != Vector2.ZERO:
		tr.custom_minimum_size = min_size
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	if nearest:
		tr.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	tr.texture = tex
	return tr


static func add_dimmed_backdrop(parent: Control, bg_tex_path: String, bg_modulate: Color, dim_color: Color) -> TextureRect:
	var bg := TextureRect.new()
	UIHelper.fill_parent(bg)
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	if not bg_tex_path.is_empty():
		bg.texture = SpriteLoader.get_texture(bg_tex_path)
	bg.modulate = bg_modulate
	parent.add_child(bg)

	var dim := ColorRect.new()
	UIHelper.fill_parent(dim)
	dim.color = dim_color
	parent.add_child(dim)
	return bg


static func make_margin_container(left: int, right: int, top: int, bottom: int, ignore_mouse: bool = false) -> MarginContainer:
	var m := MarginContainer.new()
	UIHelper.fill_parent(m)
	if ignore_mouse:
		m.mouse_filter = Control.MOUSE_FILTER_IGNORE
	m.add_theme_constant_override("margin_left", left)
	m.add_theme_constant_override("margin_right", right)
	m.add_theme_constant_override("margin_top", top)
	m.add_theme_constant_override("margin_bottom", bottom)
	return m


static func style_accent_button(btn: Button, normal_bg: Color, normal_bd: Color, hover_bg: Color, hover_bd: Color, radius: int = 8) -> void:
	btn.add_theme_stylebox_override("normal", UIHelper.make_box(normal_bg, normal_bd, 2, radius, 10, true))
	btn.add_theme_stylebox_override("hover", UIHelper.make_box(hover_bg, hover_bd, 2, radius, 10, true))
