class_name UIHelper
extends RefCounted

## UI 主题构建、StyleBoxFlat 工厂、着色器材质缓存与锚点布局辅助

const VIGNETTE_SHADER_PATH := "res://assets/shaders/vignette.gdshader"
const OUTLINE_SHADER_PATH := "res://assets/shaders/pixel_outline.gdshader"


static func build_cjk_theme() -> Theme:
	var theme := Theme.new()
	theme.default_font = UIPalette.get_cjk_font()
	theme.default_font_size = 18

	var btn_normal := make_box(Color("#1a2133"), Color("#43547d"), 2, 8, 10, true)
	var btn_hover := make_box(Color("#25314d"), Color("#7da0e8"), 2, 8, 10, true)
	var btn_pressed := make_box(Color("#121724"), Color("#f2c94c"), 2, 8, 10, true)
	var btn_disabled := make_box(Color("#11141e"), Color("#242a3a"), 1, 8, 10, false)

	theme.set_stylebox("normal", "Button", btn_normal)
	theme.set_stylebox("hover", "Button", btn_hover)
	theme.set_stylebox("pressed", "Button", btn_pressed)
	theme.set_stylebox("disabled", "Button", btn_disabled)
	theme.set_color("font_color", "Button", UIPalette.TEXT_PRIMARY)
	theme.set_color("font_disabled_color", "Button", UIPalette.TEXT_DISABLED)

	var panel_sb := make_box(UIPalette.PANEL_BG, UIPalette.PANEL_BORDER, 2, 10, 12, true)
	theme.set_stylebox("panel", "PanelContainer", panel_sb)
	return theme


static func make_box(
	bg: Color,
	border: Color,
	border_w: int = 2,
	radius: int = 8,
	pad: int = 10,
	with_shadow: bool = false
) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_corner_radius_all(radius)
	sb.set_content_margin_all(pad)
	if with_shadow:
		sb.shadow_color = Color(0.0, 0.0, 0.0, 0.42)
		sb.shadow_size = 6
		sb.shadow_offset = Vector2(0, 3)
	return sb


static func make_vignette_material() -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_vignette_shader()
	return mat


static func make_pixel_outline_material(outline_color: Color, width_px: float = 1.0) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = SpriteLoader.get_pixel_outline_shader()
	mat.set_shader_parameter("outline_color", outline_color)
	mat.set_shader_parameter("width", width_px)
	mat.set_shader_parameter("flash", 0.0)
	return mat


static func fill_parent(c: Control) -> void:
	c.anchor_left = 0.0
	c.anchor_top = 0.0
	c.anchor_right = 1.0
	c.anchor_bottom = 1.0
	c.offset_left = 0.0
	c.offset_top = 0.0
	c.offset_right = 0.0
	c.offset_bottom = 0.0


static func star_text(tier: int) -> String:
	return UIPalette.star_text(tier)


static func rarity_color(rarity: String) -> Color:
	return UIPalette.rarity_color(rarity)


static func tier_color(tier: int) -> Color:
	return UIPalette.tier_color(tier)
