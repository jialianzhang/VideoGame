class_name GameConstants
extends RefCounted

## 全局游戏常量、阵营列表、层级规范与核心平衡参数（单一事实源）

# ================= 阵营与生态 =================
const FACTIONS: PackedStringArray = ["lyonar", "songhai", "abyssian", "vanar"]
const DEFAULT_HERO_ID := "lyonar_general"
const DEFAULT_BIOME_ID := "abyssian"

# ================= 局内基础上限与规则 =================
const MAX_SPELL_SLOTS := 6
const MAX_WAVES := 10
const MAX_SPELL_TIER := 5
const START_GOLD := 18
const WAVE_HEAL_RATIO := 0.35
const SHIELD_CAP_RATIO := 1.25
const SELL_REFUND_RATIO := 0.60
const SELL_MIN_REFUND := 8

# 升星充能需求（2★→3★ 需 2 点，3★→4★ 需 4 点，4★→5★ 需 6 点）
const ASCEND_XP_T2 := 2
const ASCEND_XP_T3 := 4
const ASCEND_XP_T4 := 6
const START_BANISHES := 2

# ================= 商店与刷新参数 =================
const SHOP_OFFER_COUNT := 4
const SHOP_BASE_REROLL_COST := 6
const SHOP_WAVE_REROLL_STEP := 2
const SHOP_REROLL_INCREMENT := 3

# ================= 竞技场尺寸与瓦片规格 (V2 扩建 58×36 辽阔神殿) =================
const TILE_SIZE := 32
const TILE_SCALE := 2.0
const WORLD_TILE := 64.0
const GRID_COLS := 58
const GRID_ROWS := 36
const ARENA_RECT := Rect2(0.0, 0.0, 3712.0, 2304.0)

# ================= 渲染与场景层级 (Z-Index) =================
const Z_VOID := -30
const Z_TILE_FLOOR := -24
const Z_TILE_WALL := -20
const Z_FLOOR_DECAL := -16
const Z_PORTAL := -15
const Z_PILLAR := -14
const Z_FIELD := -10
const Z_INTERACT := -6
const Z_ENTITY := 0
const Z_PROJECTILE := 2200
const Z_MICRO_FX := 2350
const Z_FX := 2400
const Z_VFX_TOP := 2600
const Z_FLOATING_TEXT := 2900

# ================= 特效与场内实体数量上限 =================
const MAX_GROUND_FIELDS := 30
const MAX_BLACK_HOLES := 2
const MAX_FX_NODES := 84
const MAX_MICRO_FX := 28
const MAX_SPARKS := 72
const MAX_FLOATING_TEXTS := 55

# ================= 通用资源路径 =================
const POINT_LIGHT_TEX := "res://assets/art/arena/point_light_soft.png"
const RECORDS_PATH := "user://rift_survivor_records.json"

# ================= 窗口尺寸 =================
const WINDOWED_SIZE := Vector2i(1600, 900)
