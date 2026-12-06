<p align="center">
  <img src="./docs/manual_assets/01_cover_banner.png" alt="RIFT SURVIVOR · 裂隙幸存者" width="100%" />
</p>

<h1 align="center">RIFT SURVIVOR · 裂隙幸存者</h1>
<p align="center"><strong>True HD-2D 3D-Stage Pixel Arena Spell-Survivor · Built with Godot 4.7.2 Forward+</strong></p>

<p align="center">
  <code>Godot 4.7.2 Forward+</code> ·
  <code>纯 GDScript + JSON 配表驱动</code> ·
  <code>真·HD-2D 3D 透视舞台</code> ·
  <code>4 大阵营羁绊 × 5★ 神话构筑</code> ·
  <code>MIT License</code>
</p>

<p align="center">
  <strong><a href="./docs/GAME_MANUAL.md">📖 阅读完整《官方产品说明书与全要素典藏图鉴 v2.0》（含 13 张高清图文展板）</a></strong>
</p>

---

## 游戏简介与 v2.0 核心亮点

**《RIFT SURVIVOR · 裂隙幸存者》** 是一款基于 **Godot 4.7.2（Forward+）** 与 **Duelyst CC0** 像素美术打造的 **真·HD-2D 3D 舞台像素竞技场自动施法割草 × Roguelite 构筑游戏**。

- **真·HD-2D 3D 透视神殿舞台**：`58×36`（`3712×2304`）辽阔 3D 透视斗技场，融合程序化动态天幕、轻移轴空气透视、四大阵营独立 3D 生态巨构（云巅大圣堂与 48m 圣剑、血月三重朱红鸟居、锁链裂隙浮空巨碑、极光冻渊冰川肋骨穹拱）以及五层复合 3D 技能特效与屏幕空间热浪震波。
- **4 阵营羁绊 × 6 件跨阵营规则改写神器**：`圣光 / 忍术 / 暗影 / 冰霜` 2/4/6 阶质变羁绊，搭配 18 件可叠加被动神器（含 `暗影行者之戒`、`碎冰尸爆匣`、`猩红暴击面具` 等 6 件跨阵营机制改写神器），构筑化学级联清屏流派。
- **满 6 槽无缝飞升的 1★–5★ 神话养成**：1★→3★ 同阶二合一连锁合成；3★→4★【觉醒】与 4★→5★【神话】支持满槽直接喂同名卡或消耗「升星残页」定向突破，解锁天罚圣裁光锤、聚怪吞噬黑洞、双向冰刺地裂波等全屏演出。
- **动作级手感与双霸主无尽试炼**：2 层独立充能无敌瞬闪（`0.25s` 无敌帧 + `0.15s` 预输入缓冲 + 冲刺穿碎遗物）、10 波紧凑主线与 Boss **1.45s 不中断动态拉镜演出**，通关后可直入第 11 波起无尽双霸主模式并记录本地生涯榜单。
- **零外部场景依赖的模块化架构**：全工程采用 **纯 GDScript 模块化构建 + JSON 配表驱动**，内置自动化无头冒烟回归测试与一键重绘产品手册流水线，极易进行版本 diff、数值平衡与内容扩展。

---

## 实机画面预览（v2.0）

<table>
  <tr>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_01_title_select.png" alt="主将出征界面" /><br />
      <sub><strong>主将出征橱窗</strong>：HD-2D 阵营石台立姿、悬停挥武与一键预览 ★二阶重甲觉醒</sub>
    </td>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_02_battle_action.png" alt="圣光金殿实机战斗" /><br />
      <sub><strong>圣光金殿第 8 波实战</strong>：3D 透视神殿地板、自动施法爆发与战场互动机关</sub>
    </td>
  </tr>
  <tr>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_03_shop_build.png" alt="波间休整商店" /><br />
      <sub><strong>波间休整商店</strong>：智能合成/喂卡充能预览、货架锁定、残页定向突破与羁绊总览</sub>
    </td>
    <td width="50%">
      <img src="./docs/manual_assets/raw/shot_05_boss_juggernaut.png" alt="第 10 波终战 Boss" /><br />
      <sub><strong>极寒冰原第 10 波终战</strong>：冰原巨像 Boss 战、5★ 神话爆发与屏幕空间热浪震波</sub>
    </td>
  </tr>
</table>

<p align="center">
  <img src="./docs/manual_assets/10_arena_biomes_interactables.png" alt="四大 3D 生态神殿与战场机关" width="100%" />
</p>

> 更多全图鉴展板（4 主将、12 法术 60 档数值、18 神器联动网、8 魔物与双 Boss 攻略、黄金流派指南）请查阅 **[docs/GAME_MANUAL.md](./docs/GAME_MANUAL.md)**。

---

## 快速启动与命令行校验

### 1. 编辑器直接运行

1. 安装 [Godot Engine 4.7.2](https://godotengine.org/)（需支持 Vulkan Forward+）。
2. 克隆本仓库并用 Godot 导入根目录下的 [`project.godot`](./project.godot)。
3. 按 **`F5`** 启动主场景 [`scenes/Main.tscn`](./scenes/Main.tscn)。

> **基础操作**：`WASD` / 方向键移动 · `SPACE` / `SHIFT` 双充能无敌冲刺 · `F11` 全屏/窗口切换 · 法术全自动索敌释放。

### 2. 无头校验与自动化回归测试

在仓库根目录执行（请将 `godot` 替换为本机 Godot 4.7.2 控制台版本路径）：

```powershell
# 刷新资源与全局类缓存，校验无头启动无报错
godot --headless --path . --import
godot --headless --path . --quit

# 运行自动化无头冒烟与等价性回归测试（JSON 加载、属性缓存、1★-5★ 合成、商店、双 Boss/无尽战斗）
godot --headless --path . res://tools/SmokeTest.tscn
```

### 3. 一键重绘宣传手册视觉资产（可选）

需要 Python 3.10+ 与 `Pillow`（`pip install pillow`）：

```powershell
# 1. 拉起 Godot 自动重截 10 张高清实机底图（自动备份并还原本地生涯存档）
godot --path . --windowed --resolution 1600x900 res://tools/ManualScreenshotCapture.tscn

# 2. 基于最新 data/*.json 与实机底图重绘 docs/manual_assets/ 下全套 13 张典藏展板
python tools/build_manual_assets.py
```

---

## 项目目录与架构地图

| 目录 / 文件 | 职责说明 |
| :--- | :--- |
| [`data/`](./data/) | 静态数值与生态配表：`heroes.json`、`spells.json`、`synergies.json`、`artifacts.json`、`enemies.json`、`waves.json`、`biomes.json` |
| [`assets/art/`](./assets/art/) | 像素精灵表、二阶觉醒立绘、阵营徽章、图标、PixelFX 特效与 `arena/arch/` 3D 生态建筑贴图 |
| [`assets/audio/`](./assets/audio/) | 战斗/Boss 背景音乐与法术打击音效 |
| [`assets/shaders/`](./assets/shaders/) | 13 个自定义着色器：3D 生态天幕（`env_sky_biome`）、神殿地面/深渊/风动战旗/神光/雾带、HD-2D 立牌（`hd2d_billboard_sprite`）、3D 弧面刀光（`slash_arc_3d`）、神话光柱（`mythic_beam_3d`）、菲涅尔圣盾、后处理震波（`shockwave_post`）、像素描边与暗角 |
| [`scenes/Main.tscn`](./scenes/Main.tscn) | 唯一主入口场景，挂载 [`scripts/Main.gd`](./scripts/Main.gd) |
| [`scripts/autoload/`](./scripts/autoload/) | 5 个全局单例：`EventBus`（事件/请求总线）、`DataDB`（配表库）、`SpriteLoader`（贴图/精灵帧/着色器缓存）、`AudioMgr`（音频池）、`GameState`（运行态门面） |
| [`scripts/core/`](./scripts/core/) | **纯领域逻辑与强类型模型**（零 Node/UI 依赖）：`GameConstants`、`models/`（`SpellSlot`、`ShopOffer`、`ProjectileSpec`、`KillContext`、`BiomeDef`）、`RunSaveStore`、`TempBuffState`、`StatCalculator`、`SpellInventory`、`ShopService` |
| [`scripts/battle/arena/`](./scripts/battle/arena/) | **竞技场 7 大解耦子系统**：`BattleArena`（编排器）、`ArenaBiomeBuilder`、`WaveDirector`、`CombatResolver`、`OrbLootSystem`、`ArenaCameraRig`、`ArenaVfxManager` |
| [`scripts/battle/stage3d/`](./scripts/battle/stage3d/) | **真·HD-2D 3D 舞台管线**：`ArenaStage3D`（镜头/天幕/Boss 拉镜）、`StageBiome3D`、`StageArchKit`、`StageMeshBuilder`、`StageCoords`、`StageEntityBridge`、`StageVfx3D`（五层特效与 MythicDirector），以及 `biomes/` 下四大生态 3D 巨构建造器 |
| [`scripts/battle/actors/`](./scripts/battle/actors/) | `Player`、`Enemy` 与 `behaviors/` 策略目录（`EnemyBehavior`、`BasicEnemyBehaviors`、`BossZendoBehavior`、`BossJuggernautBehavior`） |
| [`scripts/battle/combat/`](./scripts/battle/combat/) | `SpellRunner`、`SpellAwakeningEffects`（4★/5★ 质变注册表）、`SynergyArtifactEngine`（羁绊与神器统一规则引擎）、`CombatProjectile`、`GroundField` |
| [`scripts/battle/props/`](./scripts/battle/props/) | `ArenaInteractable`（宝箱/圣坛/生态符阵）、`ArenaDestructible`（可破坏遗物） |
| [`scripts/ui/`](./scripts/ui/) | 模块化 UI：`common/`（`UIPalette`、`UIHelper`、`UIWidgets`、`ScreenRouter`）、`title/`（`TitleAndSelectUI`、`HeroPedestalPreview`、`RunResultView`）、`hud/`（`BattleHUD`、`HudSynergyBar`、`HudSkillDock`、`HudOffscreenIndicator`）、`shop/`（`ShopPanel`、`ShopOfferCard`、`ShopLoadoutBar`、`ShopSynergySidebar`） |
| [`docs/`](./docs/) | 官方产品说明书 [`GAME_MANUAL.md`](./docs/GAME_MANUAL.md) 与全套 `manual_assets/` 高清图文展板（通过 `.gdignore` 隔离 Godot 导入） |
| [`tools/`](./tools/) | 自动化工具：`SmokeTest.tscn` / `smoke_test.gd`、`ManualScreenshotCapture.tscn` / `capture_manual_screenshots.gd`、`build_manual_assets.py`、`generate_biome_arch_textures.py`、`generate_pixel_arena_tiles.py`、`import_duelyst_assets.py`、`bake_pixelfx.mjs` |

---

## 后期迭代扩展速查

- **新增法术**：在 [`data/spells.json`](./data/spells.json) 追加 1★–5★ 数值条目；若需定制 4★ 觉醒 / 5★ 神话质变效果，在 [`SpellAwakeningEffects.gd`](./scripts/battle/combat/SpellAwakeningEffects.gd) 注册处理器即可。
- **新增被动神器 / 阵营羁绊**：纯属性神器直接配入 [`data/artifacts.json`](./data/artifacts.json) 的 `stats` 字段；带机制触发的 `rule_flag` 或新羁绊效果统一扩展在 [`SynergyArtifactEngine.gd`](./scripts/battle/combat/SynergyArtifactEngine.gd)。
- **新增敌人或 Boss**：在 [`data/enemies.json`](./data/enemies.json) 配置基础属性并指定 `behavior`；新 Boss 新建 `scripts/battle/actors/behaviors/BossXxxBehavior.gd` 继承 `EnemyBehavior`，在 `BasicEnemyBehaviors.create_behavior()` 登记一行。
- **新增 3D 生态神殿**：在 [`data/biomes.json`](./data/biomes.json) 追加生态参数，在 `scripts/battle/stage3d/biomes/` 新增 3D 建筑建造器并接入 [`StageBiome3D.gd`](./scripts/battle/stage3d/StageBiome3D.gd) 与 `DataDB.pick_biome_for_wave()`。
- **新增局内/局外界面（图鉴、天赋树、设置弹窗）**：继承 `Control` 复用 `UIPalette` / `UIWidgets`，通过 [`Main.gd`](./scripts/Main.gd) 的 `router.register_screen()` 或 `router.push_modal()` 接入；局外存档字段扩展至 [`RunSaveStore.gd`](./scripts/core/RunSaveStore.gd)。

---

## 开源协议与致谢

- **本项目源码与文档**：采用 **[MIT License](./LICENSE)** 开源。
- **第三方美术、音频与特效资产**：Duelyst（CC0 1.0 Public Domain）、PixelFX / Sprite Fusion VFX / Hollow Crown（MIT License）、Godot Engine（MIT License），完整授权与致谢清单请查看 **[THIRD_PARTY_NOTICES.md](./THIRD_PARTY_NOTICES.md)**。
