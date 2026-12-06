<p align="center">
  <img src="./docs/manual_assets/01_cover_banner.png" alt="RIFT SURVIVOR · 裂隙幸存者" width="100%" />
</p>

<h1 align="center">RIFT SURVIVOR · 裂隙幸存者</h1>
<p align="center"><strong>True HD-2D 3D-Stage Pixel Arena Spell-Survivor · Built with Godot 4.7.2 Forward+</strong></p>

<p align="center">
  <code>Version 3.0</code> ·
  <code>Godot 4.7.2 Forward+</code> ·
  <code>16 法术 × 5★ 神话</code> ·
  <code>22 件跨阵营/成就神器</code> ·
  <code>4 大轮换霸主 × 危险 D0–D5</code> ·
  <code>MIT License</code>
</p>

<p align="center">
  <strong><a href="./docs/GAME_MANUAL.md">📖 阅读完整《官方产品说明书与全要素典藏图鉴 v3.0》（含 13 张高清图文展板与 80 档精确数值）</a></strong>
</p>

---

## 游戏简介与 v3.0 核心亮点

**《RIFT SURVIVOR · 裂隙幸存者》** 是一款基于 **Godot 4.7.2（Forward+）** 与 **Duelyst CC0** 像素美术打造的 **真·HD-2D 3D 舞台像素竞技场自动施法割草 × Roguelite 构筑游戏**。

- **真·HD-2D 3D 透视神殿舞台**：`58×36`（`3712×2304`）辽阔 3D 透视斗技场，融合程序化动态天幕、**五大 3D 生态神殿巨构**（圣光云巅大圣堂与 48m 圣剑、绯红血月三重鸟居、暗影锁链浮空巨碑、极寒极光冰川肋骨穹拱，以及 **D5 双霸主与无尽双 Boss 专属第 5 终极生态「裂隙穹核 · 时空星盘圣殿」**）、池化地面战斗战痕（`StageGroundScars`）、双层高对比预警、3D 交互机关浮标与充能环、波末 `0.48s` 全场灵珠自动吸纳以及可自由调节的画质档位、己方特效透明度与伤害飘字模式。
- **动作级博弈 × 精准闪避 × 裂隙大招**：双充能无敌瞬闪（`0.25s` 无敌帧 + `0.15s` 输入缓冲），擦弹/擦身触发**「精准闪避」**立刻返还冷却并进入短时必暴反击窗；积满能量按 **`E` / 鼠标右键 / 手柄 RB** 释放四大主将专属**裂隙大招**（`圣裁壁垒` / `血月影舞` / `深渊奇点` / `绝对零度`），原生支持键盘与手柄并配备 `ESC` 暂停与画质音效设置弹窗。
- **星级共振 × 16 法术 9 大原型 × 22 件被动神器**：主将原生提供 `+1` 本阵营羁绊，同名法术仅占 **1 个专属槽位**专注 `1★→5★` 飞升（**`4★` 觉醒额外 `+1`、`5★` 神话额外 `+2`** 羁绊点数）；新增**环绕护盾（圣盾环刃）、连锁影雷（影雷弧链）、追踪召唤（蚀魂魔灵）、穿透射线（极光折射炮）** 4 大原型；波间商店内置**实时英雄面板条**、**每局 2 次永久禁用（Banish）**、同页去重与 **11 件「唯一」规则神器**自动移出池机制，结算页附带 **DPS 伤害来源构成图**。
- **4 大轮换阵营霸主 × 危险 D0–D5 × 零数值局外成就**：第 5 波随机轮换「影刃剑圣 · 禅道 / 耀阳裁决官 · 索尔菲斯特」，第 10 波随机轮换「冰原巨像 · 凛冬霸主 / 虚空母巢主宰 · 暗影领主」（D5 第 10 波直面双终阶霸主，无尽模式 4 组双 Boss 轮换）；新增 4 种机制敌兵（爆虫 / 祭司 / 分裂体 / 狙击手）与精英 4 词缀；坚持**零局外数值膨胀**，通过 **D0–D5 危险阶梯**、**12 项里程碑成就**（解锁 4 件专属史诗神器进入局内池）与内置**「图鉴与成就」**提供长线重玩驱动力。
- **零外部场景依赖的模块化架构**：全工程采用 **纯 GDScript 模块化构建 + JSON 配表驱动**，内置 109 项断言的无头自动化回归测试、战斗平衡遥测压测与一键重绘手册流水线。

---

## 实机画面预览（v3.0）

<table>
  <tr>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_01_title_select.png" alt="主将出征与危险等级选择" /><br />
      <sub><strong>主将出征与危险 D0–D5</strong>：HD-2D 阵营石台橱窗、成就与皇冠徽章、图鉴与设置入口</sub>
    </td>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_02_battle_action.png" alt="圣光金殿第 8 波实机战斗" /><br />
      <sub><strong>圣光金殿第 8 波实战</strong>：裂隙大招就绪 HUD、圣盾环刃爆发、3D 机关浮标与词缀精英</sub>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_03_shop_build.png" alt="波间休整商店" /><br />
      <sub><strong>波间休整商店</strong>：实时英雄面板条、永久禁用（Banish）、成就唯一神器与星级共振总览</sub>
    </td>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_12_boss_voidmother.png" alt="暗影深渊第 10 波终战" /><br />
      <sub><strong>暗影深渊第 10 波终战</strong>：新终阶霸主「虚空母巢主宰」、5★ 蚀魂魔灵与极光折射炮贯通</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="./docs/manual_assets/12_live_boss_showcase.png" alt="四大阵营霸主实机激战实录" width="100%" />
</p>

<p align="center">
  <img src="./docs/manual_assets/10_arena_biomes_interactables.png" alt="四大 3D 生态神殿与战场机关" width="100%" />
</p>

> 更多全图鉴展板（4 主将与大招、16 法术 80 档精确数值、22 神器联动网与成就史诗、12 魔物与 4 霸主攻略、黄金流派指南）请查阅 **[docs/GAME_MANUAL.md](./docs/GAME_MANUAL.md)**。

---

## 快速启动与命令行校验

### 1. 编辑器直接运行

1. 安装 [Godot Engine 4.7.2](https://godotengine.org/)（需支持 Vulkan Forward+）。
2. 克隆本仓库并用 Godot 导入根目录下的 [`project.godot`](./project.godot)。
3. 按 **`F5`** 启动主场景 [`scenes/Main.tscn`](./scenes/Main.tscn)。

> **基础操作**：`WASD` / 方向键 / 手柄左摇杆移动 · `SPACE` / `SHIFT` / 手柄 A 双充能无敌冲刺与精准闪避 · `E` / 鼠标右键 / 手柄 RB 释放主将裂隙大招 · `ESC` / Start 暂停与画质音效设置 · `F11` 全屏 · 商店快捷键 `[1–4]` 购卡 / `[R]` 刷新 / `[Space]` 出征。

### 2. 无头校验与自动化回归测试

在仓库根目录执行（请将 `godot` 替换为本机 Godot 4.7.2 控制台版本路径）：

```powershell
# 刷新资源与全局类缓存，校验无头启动无报错与零对象泄漏
godot --headless --path . --import
godot --headless --path . --quit

# 运行自动化无头冒烟与回归测试（109 项断言覆盖 16 法术、22 神器、4 霸主、大招/闪避/禁卡/危险 D0-D5/无尽）
godot --headless --path . res://tools/SmokeTest.tscn

# 运行无头战斗平衡遥测压测（验证施法节奏、小怪/重甲/精英 TTK 与第 5/10 波 Boss 战耗时）
godot --headless --path . res://tools/BalanceSim.tscn
```

> 另内置两套开发期可视化检视场景（均支持在 Godot 或命令行窗口直接运行）：[`tools/StageShowcase.tscn`](./tools/StageShowcase.tscn)（5 大 3D 生态舞台 / 氛围阶段 / 多镜头与画质检视）与 [`tools/VfxShowcase.tscn`](./tools/VfxShowcase.tscn)（16 法术 × 1★/4★/5★ 双缓冲 PixelFX 3D 特效检视）。

### 3. 一键重绘宣传手册视觉资产（可选）

需要 Python 3.10+ 与 `Pillow`（`pip install pillow`）：

```powershell
# 1. 拉起 Godot 自动重截 12 张高清实机底图（自动备份并还原本地生涯存档与设置）
godot --path . --windowed --resolution 1600x900 res://tools/ManualScreenshotCapture.tscn

# 2. 基于最新 data/*.json 与实机底图重绘 docs/manual_assets/ 下全套 13 张典藏展板
python tools/build_manual_assets.py
```

---

## 项目目录与架构地图

| 目录 / 文件 | 职责说明 |
| :--- | :--- |
| [`data/`](./data/) | 静态数值与生态配表：`heroes.json`、`spells.json`（16 法术）、`synergies.json`、`artifacts.json`（22 神器）、`enemies.json`（13 常规/衍生 + 4 霸主）、`waves.json`、`biomes.json` |
| [`assets/art/`](./assets/art/) | 像素精灵表、二阶觉醒立绘、阵营徽章、图标、PixelFX 特效与 `arena/arch/` 3D 生态建筑贴图 |
| [`assets/audio/`](./assets/audio/) | 战斗/Boss 背景音乐（支持平滑淡入淡出与独立音量控制）与法术打击音效 |
| [`assets/shaders/`](./assets/shaders/) | 17 个自定义着色器：3D 生态天幕（`env_sky_biome`）、神殿地面/深渊/风动战旗/神光/雾带、晶簇菲涅尔（`env_crystal_fresnel`）、地面战痕渐隐（`env_ground_scar`）、HD-2D 立牌（`hd2d_billboard_sprite`）、3D 弧面刀光（`slash_arc_3d`）、神话光柱（`mythic_beam_3d`）、3D 像素特效双着色器（`vfx_pixelfx_*`）、菲涅尔圣盾、后处理震波（`shockwave_post`）、像素描边与暗角 |
| [`scenes/Main.tscn`](./scenes/Main.tscn) | 唯一主入口场景，挂载 [`scripts/Main.gd`](./scripts/Main.gd) |
| [`scripts/autoload/`](./scripts/autoload/) | 5 个全局单例：`EventBus`（事件/请求总线）、`DataDB`（配表库与危险/无尽波次生成）、`SpriteLoader`（贴图/精灵帧/着色器缓存）、`AudioMgr`（音频池与淡入淡出）、`GameState`（运行态门面） |
| [`scripts/core/`](./scripts/core/) | **纯领域逻辑与强类型模型**（零 Node/UI 依赖）：`GameConstants`、`models/`（`SpellSlot`、`ShopOffer`、`ProjectileSpec`、`KillContext`、`BiomeDef`）、`RunSaveStore`（生涯/成就/D0–D5 持久化）、`SettingsStore`（音量/特效透明度/震屏/飘字持久化）、`TempBuffState`、`StatCalculator`、`SpellInventory`（专槽升星与星级共振）、`ShopService`（去重/唯一/禁卡） |
| [`scripts/battle/arena/`](./scripts/battle/arena/) | **竞技场 7 大解耦子系统**：`BattleArena`（编排器与波末吸珠）、`ArenaBiomeBuilder`、`WaveDirector`、`CombatResolver`（含精准闪避擦弹与射线/环绕结算）、`OrbLootSystem`、`ArenaCameraRig`、`ArenaVfxManager` |
| [`scripts/battle/stage3d/`](./scripts/battle/stage3d/) | **真·HD-2D 3D 舞台管线**：`ArenaStage3D`（镜头/天幕/Boss 拉镜）、`StageBiome3D`、`StageArchKit`、`StageMeshBuilder`、`StageCoords`、`StageGroundScars`（池化地面战斗战痕）、`StageEntityBridge`（3D 浮标/充能环/血条/词缀）、`StageVfx3D`（池化双层预警/射线/特效透明度与 MythicDirector），以及 `biomes/` 下五大生态 3D 巨构建造器（含第 5 终极生态 `StageBiomeRiftCore`） |
| [`scripts/battle/actors/`](./scripts/battle/actors/) | `Player`（冲刺/精准闪避/裂隙大招）、`Enemy`（敌方护盾与 4 精英词缀）与 `behaviors/` 策略目录（`EnemyBehavior`、`BasicEnemyBehaviors`、`BossZendoBehavior`、`BossSolarisBehavior`、`BossJuggernautBehavior`、`BossVoidmotherBehavior`） |
| [`scripts/battle/combat/`](./scripts/battle/combat/) | `SpellRunner`（9 大法术原型执行器）、`SpellAwakeningEffects`（4★/5★ 质变注册表）、`SynergyArtifactEngine`（羁绊、22 件神器与 4 大裂隙大招引擎）、`CombatProjectile`（含追踪魔灵与环绕格挡）、`GroundField` |
| [`scripts/battle/props/`](./scripts/battle/props/) | `ArenaInteractable`（宝箱/圣坛/生态符阵）、`ArenaDestructible`（可破坏遗物） |
| [`scripts/ui/`](./scripts/ui/) | 模块化 UI：`common/`（`UIPalette`、`UIHelper`、`UIWidgets`、`ScreenRouter`、`PauseSettingsModal`）、`title/`（`TitleAndSelectUI`、`HeroPedestalPreview`、`CodexModal`、`RunResultView`）、`hud/`（`BattleHUD`、`HudSynergyBar`、`HudSkillDock`、`HudOffscreenIndicator`）、`shop/`（`ShopPanel`、`ShopOfferCard`、`ShopLoadoutBar`、`ShopSynergySidebar`） |
| [`docs/`](./docs/) | 官方产品说明书 [`GAME_MANUAL.md`](./docs/GAME_MANUAL.md) 与全套 `manual_assets/` 高清图文展板（通过 `.gdignore` 隔离 Godot 导入） |
| [`tools/`](./tools/) | 自动化与检视工具：`SmokeTest.tscn` / `smoke_test.gd`（无头回归测试）、`BalanceSim.tscn` / `balance_sim.gd`（无头战斗平衡 TTK 压测）、`StageShowcase.tscn` / `stage_showcase.gd`（5 生态 3D 舞台检视）、`VfxShowcase.tscn` / `vfx_showcase.gd`（16 法术特效检视）、`ManualScreenshotCapture.tscn` / `capture_manual_screenshots.gd`、`build_manual_assets.py`、`generate_biome_arch_textures.py`、`generate_pixel_arena_tiles.py`、`import_duelyst_assets.py`、`asset_manifest.json`、`bake_pixelfx.mjs` |

---

## 后期迭代扩展速查

- **新增法术**：在 [`data/spells.json`](./data/spells.json) 追加 1★–5★ 数值条目并指定 9 种 `pattern` 之一；若需定制 4★ 觉醒 / 5★ 神话质变效果，在 [`SpellAwakeningEffects.gd`](./scripts/battle/combat/SpellAwakeningEffects.gd) 注册处理器即可。
- **新增被动神器 / 成就解锁条目**：纯属性神器直接配入 [`data/artifacts.json`](./data/artifacts.json) 的 `stats` 字段；唯一规则神器加 `"unique": true` 与 `rule_flag` 并在 [`SynergyArtifactEngine.gd`](./scripts/battle/combat/SynergyArtifactEngine.gd) 扩展；如需成就解锁加 `"unlock_achievement"` 并在 [`RunSaveStore.gd`](./scripts/core/RunSaveStore.gd) 登记里程碑。
- **新增敌人或 Boss**：在 [`data/enemies.json`](./data/enemies.json) 配置基础属性并指定 `behavior`；新 Boss 新建 `scripts/battle/actors/behaviors/BossXxxBehavior.gd` 继承 `EnemyBehavior`，在 `BasicEnemyBehaviors.create_behavior()` 登记一行。
- **新增 3D 生态神殿**：在 [`data/biomes.json`](./data/biomes.json) 追加生态参数，在 `scripts/battle/stage3d/biomes/` 新增 3D 建筑建造器并接入 [`StageBiome3D.gd`](./scripts/battle/stage3d/StageBiome3D.gd) 与 `DataDB.pick_biome_for_wave()`。
- **新增局内/局外界面**：继承 `Control` 复用 `UIPalette` / `UIWidgets`，通过 [`Main.gd`](./scripts/Main.gd) 的 `router.register_screen()` 或模态层级接入。

---

## 开源协议与致谢

- **本项目源码与文档**：采用 **[MIT License](./LICENSE)** 开源。
- **第三方美术、音频与特效资产**：Duelyst（CC0 1.0 Public Domain）、PixelFX / Sprite Fusion VFX / Hollow Crown（MIT License）、Godot Engine（MIT License），完整授权与致谢清单请查看 **[THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)**。
