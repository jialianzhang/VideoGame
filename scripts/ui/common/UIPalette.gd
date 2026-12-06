class_name UIPalette
extends RefCounted

## UI 全局视觉令牌（色板、字号、星级/稀有度样式）与共享中文字体单例

const FONT_FAMILIES: PackedStringArray = [
	"Microsoft YaHei UI",
	"Microsoft YaHei",
	"SimHei",
	"PingFang SC",
	"Noto Sans CJK SC",
]

# 基础面板与边框色板
const PANEL_BG := Color(0.065, 0.08, 0.13, 0.92)
const PANEL_HUD_BG := Color(0.055, 0.07, 0.12, 0.88)
const PANEL_BORDER := Color("#344163")
const PANEL_HUD_BORDER := Color("#38486e")

# 文字与语义高亮色
const TEXT_PRIMARY := Color("#f2f6ff")
const TEXT_BODY := Color("#dce5fa")
const TEXT_MUTED := Color("#93a0c2")
const TEXT_DISABLED := Color("#5e6880")

const ACCENT_GOLD := Color("#ffd166")
const ACCENT_CYAN := Color("#8be9fd")
const ACCENT_DASH := Color("#7de8ff")
const ACCENT_MYTHIC := Color("#ff5ef7")
const ACCENT_AWAKENED := Color("#ff9f43")
const ACCENT_DANGER := Color("#ff5a5f")
const ACCENT_BOSS := Color("#ff4d6d")
const ACCENT_HEAL := Color("#5ef2a5")

static func get_cjk_font() -> Font:
	return SpriteLoader.get_cjk_font()


static func star_text(tier: int) -> String:
	match tier:
		5:
			return "★★★★★ 神话"
		4:
			return "★★★★ 觉醒"
		3:
			return "★★★"
		2:
			return "★★"
		_:
			return "★"


static func rarity_color(rarity: String) -> Color:
	match rarity:
		"epic":
			return Color("#d48aff")
		"rare":
			return Color("#56ccf2")
		_:
			return Color("#9aa6c4")


static func tier_color(tier: int) -> Color:
	match tier:
		5:
			return ACCENT_MYTHIC
		4:
			return ACCENT_AWAKENED
		3:
			return Color("#c77dff")
		2:
			return Color("#56ccf2")
		_:
			return Color("#c4cee6")
