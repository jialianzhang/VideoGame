class_name BiomeDef
extends RefCounted

## 生态场景强类型定义（从 data/biomes.json 加载，统一竞技场、符阵与可破坏物配置）

var id: String = "abyssian"
var display_name: String = "暗影深渊"
var tileset_path: String = ""
var sigil_path: String = ""
var crest_path: String = ""
var pillar_unit: String = "f3_plague_totem"
var brazier_fx: String = "pfx_brazier_abyssian"
var portal_fx: String = "pfx_portal_abyssian"
var void_bg: Color = Color("#06040b")
var trim_color: Color = Color(1.22, 0.58, 1.72, 0.88)
var light_color: Color = Color("#ca82ff")
var mote_color: Color = Color(1.25, 0.65, 1.75, 0.52)
var mote_kind: String = "wisp"
var portal_color: Color = Color(1.45, 0.52, 1.9, 1.0)

# 生态符阵（ArenaInteractable）配置
var rune_title: String = "噬影符阵"
var rune_color: Color = Color("#c77dff")
var rune_fx: String = "pfx_rune_abyssian"
var rune_trigger_fx: String = "pfx_shrine_shadow"
var rune_sfx: String = "shadow"

# 生态可破坏物（ArenaDestructible）配置
var prop_name: String = "裂隙暗晶"
var prop_tex: String = ""
var prop_color: Color = Color("#c77dff")
var prop_fx_tint: Color = Color(1.45, 0.72, 1.75, 1.0)
var prop_sfx: String = "shadow"
var prop_break_fx: String = "pfx_destruct_break"
var prop_break_scale: float = 1.25


static func from_dict(biome_id: String, raw: Dictionary) -> BiomeDef:
	var def := BiomeDef.new()
	def.id = biome_id
	def.display_name = str(raw.get("name", biome_id))
	def.tileset_path = str(raw.get("tileset", ""))
	def.sigil_path = str(raw.get("sigil", ""))
	def.crest_path = str(raw.get("crest", ""))
	def.pillar_unit = str(raw.get("pillar_unit", "f3_plague_totem"))
	def.brazier_fx = str(raw.get("brazier_fx", "pfx_brazier_abyssian"))
	def.portal_fx = str(raw.get("portal_fx", "pfx_portal_abyssian"))
	def.void_bg = _parse_color(raw.get("void_bg"), Color("#06040b"))
	def.trim_color = _parse_color(raw.get("trim"), Color(1.22, 0.58, 1.72, 0.88))
	def.light_color = _parse_color(raw.get("light"), Color("#ca82ff"))
	def.mote_color = _parse_color(raw.get("mote"), Color(1.25, 0.65, 1.75, 0.52))
	def.mote_kind = str(raw.get("mote_kind", "wisp"))
	def.portal_color = _parse_color(raw.get("portal"), Color(1.45, 0.52, 1.9, 1.0))

	var rune: Dictionary = raw.get("rune", {})
	def.rune_title = str(rune.get("title", "符阵"))
	def.rune_color = _parse_color(rune.get("color"), Color("#c77dff"))
	def.rune_fx = str(rune.get("rune_fx", "pfx_rune_abyssian"))
	def.rune_trigger_fx = str(rune.get("trigger_fx", "pfx_shrine_shadow"))
	def.rune_sfx = str(rune.get("sfx", "shadow"))

	var prop: Dictionary = raw.get("destructible", {})
	def.prop_name = str(prop.get("name", "遗物"))
	def.prop_tex = str(prop.get("tex", ""))
	def.prop_color = _parse_color(prop.get("color"), Color.GOLD)
	def.prop_fx_tint = _parse_color(prop.get("fx_tint"), Color(1.4, 1.3, 0.8, 1.0))
	def.prop_sfx = str(prop.get("sfx", "gold"))
	def.prop_break_fx = str(prop.get("break_fx", "pfx_destruct_break"))
	def.prop_break_scale = float(prop.get("break_scale", 1.25))
	return def


## 同时支持 HTML Hex 字符串与保留 HDR (>1.0) 的 [r, g, b, a] 浮点数组
static func _parse_color(val: Variant, fallback: Color) -> Color:
	if val is String and not val.is_empty():
		return Color.html(val)
	if val is Array and val.size() >= 3:
		var a := float(val[3]) if val.size() >= 4 else 1.0
		return Color(float(val[0]), float(val[1]), float(val[2]), a)
	return fallback
