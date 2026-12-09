# 《双桥镇往事》全项目像素比例与资产规范（参数解耦总纲 · 含方案 A 与 32×32 Chibi 档位）

> 本文档定义《双桥镇往事》2D 像素风全项目的**分辨率、相机缩放、物理比例尺、色板策略与门禁规范**。为避免脚本与测试同具体数字死绑定，所有可执行工具（Python 管线 / 像素编辑器 / GDScript E2E 测试）均统一从 [data/pixel_profiles/active.json](../data/pixel_profiles/active.json) 动态读取当前激活档位参数，不硬编码单一画质方案。

---

## 0. 参数解耦与多档位体系（Profile Architecture）

- **当前实机激活档位**：`scheme_a_64`（定义于 [data/pixel_profiles/active.json](../data/pixel_profiles/active.json)）
- **核心加载器**：Python 侧 [tools/art/pixel_profile.py](../tools/art/pixel_profile.py)，Godot 侧 [src/core/pixel_profile.gd](../src/core/pixel_profile.gd)（支持 `--profile <id>` 覆盖切换）

| 维度 | `scheme_a_64`（现行实机主档位） | `chibi_32`（32×32 Q 版目标档位） |
| :--- | :--- | :--- |
| **Profile & 色板配置** | [scheme_a_64.json](../data/pixel_profiles/scheme_a_64.json) / [palette_master_64.json](../data/palette_master_64.json) | [chibi_32.json](../data/pixel_profiles/chibi_32.json) / [jiangnan_chibi_48.json](../data/palettes/jiangnan_chibi_48.json) |
| **窗口与一屏艺术分辨率** | `1280×720` / `640×360`（`zoom = 1.0`，`1 art px = 2×2` 视口像素） | `1280×720` / `320×180`（`zoom = 4.0`，`1 art px = 4×4` 视口像素） |
| **物理比例尺** | `32 art px ≈ 1m` | `16 art px ≈ 1m` |
| **主角 & NPC 网格 / 导出倍率** | `64×64`（站高 `55`，`foot_y=60`），`4×` PNG（`256×256`）@ `Scale 0.5` | `32×32`（站高 `30`，`foot_y=30`），**`1×` 原寸 PNG** @ `Scale 1.0` |
| **物体 / 道具 / 地砖导出倍率** | `2×` PNG @ `Scale 1.0`（道具 `32×32`、逻辑砖 `32×32`、底图 `64×64`） | **`1×` 原寸 PNG** @ `Scale 1.0`（道具 `16×16`、逻辑砖 `16×16`、底图 `32×32`、头像 `48×48`） |
| **母盘颜色 & 单图上限** | `64` 色母盘（物品 `<=12` / 人物 `<=24` / 动作建筑 `<=32` / 特例 `<=6`） | **`48` 色母盘**（物品 `<=8` / 人物 `<=16` / 动作建筑 `<=24` / 特例 `<=3`） |
| **外轮廓策略** | 统一深黑外框（`luma <= 45`，`#14151B`） | **分层描边**：角色/头像 `luma <= 45`（`#141010`）；道具/建筑 `luma <= 75`（彩色深描边 `auto`） |
| **可走地面对比度** | `<= 6` 色，`2.55 < luma_std <= 15.0`，0 暗点 | `<= 4` 色，`2.5 < luma_std <= 10.0`，0 暗点 |
| **建筑门洞 / 1~3 层高** | 门洞 `64~76`，建筑 `170~210 / 230~270 / 300~350` | 门洞 `32~38`，建筑 `85~105 / 115~135 / 150~175` |
| **人物动画默认规格** | 细化眼白、`Walk/Run` 6f @ 9–10fps、`bob_dy=[1,0,0,1,0,0]` + `crown_sway` | `1×2` 点眼、`Walk` 6f @ 8fps、`bob_dy=[1,0,0,1,0,0]`（关闭左右晃头） |

> 下文第 1～4 节为当前实机激活档位 **`scheme_a_64`** 的详细基准规范与历史改造记录。

---

## 1. 核心铁律（方案 A）

| 维度 | 统一标准 | 说明 |
| :--- | :--- | :--- |
| **游戏视口 (Viewport)** | **`1280 × 720`**（`16:9`，`canvas_items`） | 保持不变；兼顾中文牛皮纸账本 UI 清晰度，且对 `2560×1440`（`2×`）、`3840×2160`（`3×`）均为完美整数倍 |
| **场景相机 (`Camera2D.zoom`)** | **`Vector2(1.0, 1.0)`** | 全游戏玩法场景统一（标题展示页 `title_screen.tscn` 与调试编辑器 `map_debug_editor.tscn` 等特殊全景视图除外）；一屏视野为 **`640 × 360` 艺术像素** |
| **唯一世界像素粒度** | **`1 艺术像素 = 2 × 2 世界像素 = 2 × 2 视口像素`** | 主角、NPC、地砖、作物、道具、建筑在屏幕上的最小马赛克方块必须 100% 等大 |
| **Godot 渲染设置** | `default_texture_filter = 0`（Nearest）<br>`snap_2d_transforms_to_pixel = true`<br>`snap_2d_vertices_to_pixel = true` | 在 [project.godot](../project.godot) 中保持开启；禁止在运行时对世界精灵做非整数缩放（如 `0.38`、`1.39`）或任意角度旋转 |

---

## 2. 物理标尺与资产画布分档规范

### 2.1 唯一物理标尺
- 以主角站立高度 **`55 艺术像素 ≈ 1.75 m`** 为全游戏唯一比例尺，约合 **`32 艺术像素 ≈ 1 米`**（`64 世界像素 ≈ 1 米`）。
- 建筑、树、家具、道具比人物大多少，**必须通过调整原始艺术画布格数体现**，绝不能靠小图在引擎里拉大 `Scale`。

### 2.2 同类强制统一画布表

| 资产类别 | 目录 | 艺术像素画布 | PNG 导出倍率 | 导出 PNG 尺寸 | 游戏内节点 `Scale` | 备注 |
| :--- | :--- | :--- | :--- | :--- | :--- | :--- |
| **主角 & NPC 动画帧** | `assets/sprites_2d/player/`<br>`assets/sprites_2d/npcs/` | 单帧 **`64 × 64`**<br>（站高 `55` 格，足底 `y=60`） | **`4×` Nearest** | 单帧 `256 × 256` | **`Vector2(0.5, 0.5)`** | `4 × 0.5 = 2` 世界像素/艺术像素（主角视口身高 `110 px`）；保持 `pixel_sprite_editor.py` 与 `build_player_scheme_a.py` 的 `256px` 格网不变，改节点 `Scale` 成本最低 |
| **物品图标** | `assets/sprites_2d/items/` | **`32 × 32`** | **`2×` Nearest** | `64 × 64` | 背包 UI 自适应 / 地面或摊位按需对齐 | 全量 48 张已规整为 `64×64` (`2×`) |
| **对话头像** | `assets/sprites_2d/portraits/` | **`64 × 64`** | **`4×` Nearest** | `256 × 256` | UI 层按需展示 | 全量 12 张已规整为 `256×256` (`4×`) |
| **无缝地砖** | `assets/sprites_2d/maps/tiles/`<br>`assets/sprites_2d/town/tiles/` | **`64 × 64`** | **`2×` Nearest** | `128 × 128` | **`uv_scale = 1.0`** | 除 `tile_stone_curb.png` 外其余 11 张已规整 |
| **农田与作物** | `assets/sprites_2d/farm/` | 泥土 `44×42`<br>种子/幼苗 `40×40`<br>成长 `44×44`<br>成熟作物 **`46×46`** | **`2×` Nearest** | `80×80` ~ `92×92` | **`Vector2(1.0, 1.0)`** | 全量 21 张已规整 |

### 2.3 自由尺寸世界物体（建筑、家具、树木、道具、猎物）
- **画布自由，但尺子统一**：按 `32 艺术像素 ≈ 1 米` 决定艺术画布尺寸（例：长椅约 `54×28`、老陈家一层老屋约 `320×236`）。
- **导出死规矩**：统一以 **`2×` Nearest** 导出 PNG，**宽高必须为偶数，且每 `2×2` PNG 像素严格同色**。
- **游戏内死规矩**：进 Godot 一律 **`Scale = Vector2(1.0, 1.0)`**，逐步废除 `target_w / tex.width` 的非 1.0 硬拉伸。

### 2.4 全游戏 64 色总色板 + 少量特例规则（Master Palette 64）
为保证角色、建筑、农田、街景拼在一起不出现色温割裂与脏噪点，全游戏采用 **「64 色江南暖秋总色板 + 少量特例」** 制度：

- **唯一总表数据源**：整合现有的 `PALETTE_24`（[build_player_scheme_a.py](../tools/build_player_scheme_a.py)）与 [pixel_common.py](../tools/art/pixel_common.py) / [m2_palette_and_helpers.py](../tools/art/m2_palette_and_helpers.py) 常用材质色阶，提炼并固化为唯一的一份 **64 色总表**（建议存放于 `data/palette_master_64.json` 或 `tools/art/master_palette_64.py`）。
- **绝对纪律**：所有资产默认**只能从这 64 色总表里挑选子集取色**，严禁私自用“拉亮度 / 加黑加白”凭空造出表外杂色。所有明暗色阶均遵循**色相偏移（Hue Shifting）**。
- **建议 64 色通道分配（共 `64` 色，贴合 1998 江南暖秋小镇）**：
  - 描边与中性暗灰/高光白（`6` 色）：含核心轮廓墨线 `#040406` / `#14151B` 与暖白 `#F2ECE4`
  - 人物肤色与暖棕阴影（`6` 色）：覆盖亮肤到红棕暗部，兼容主角/NPC 肤色阶
  - 江南粉墙黛瓦与石板（`14` 色）：石灰白墙/青石板（`8` 色）+ 黛瓦/柏油路深灰蓝（`6` 色）
  - 红砖、老木头、黄土与竹篱（`12` 色）：砖墙、家具木色、院落土面、竹编色阶
  - 工装藏青与复古蓝（`6` 色）：主角/工友外套与深蓝衣物
  - 运河水与窗玻璃青（`6` 色）：水波、砖缝水缸、玻璃反光
  - 蔬菜嫩绿、桂树秋叶、枫红与稻麦金（`10` 色）：农作物与江南秋景植被
  - 复古招牌红/春联与点缀色（`4` 色）：供销社招牌、灯笼、春联、农具高光
- **单素材子集上限**：
  - 小物件 / 作物 / 图标：**`≤ 12` 色**
  - 主角 / NPC（基础动作）：**`≤ 24` 色**（持农具/道具动作 **`≤ 32` 色**）
  - 大型建筑 / 复杂家具：**`≤ 32` 色**
- **少量特例规则**：遇到极少数特殊题材（如铁壶水花亮青、特殊水果高饱和色、节日灯会发光体）允许申请 **每张资产最多 `≤ 4~6` 个表外特例色**，但必须遵循同样色相偏移原则并在资产清单/脚本中显式登记，严禁无登记泛滥使用。

### 2.5 1px 外轮廓完整性与条件式封口规则（Seal Missing Outline）
角色与带轮廓线的世界物体在转像素后，外围必须形成闭合的 **1px 深色轮廓**（`#14151B` / `#040406`，亮度 `luma ≤ 45`），不允许皮肤、袖口蓝色等中亮色块直接裸露在外部透明像素边上（例如当前 `player_walk_sheet.png` 第 1 帧在右袖 `(41,33..34)`、左袖口/手腕与右耳下沿共有 8 处漏黑边）。

- **严禁全图无脑加描边**：直接全图外扩 1px 会把已有黑边加粗成 `2px` 笨重粗线。
- **条件式 1px 自动封口（`seal_missing_outline`）**：
  1. 接入位置：在 [perfect_pixel.py](../tools/perfect_pixel.py) 的 `purify_outer_fringe` + `snap_to_palette` 之后执行（仅对闭合主体生效，跳过水花飞沫等小粒子/道具透明特效）。
  2. 判定规则：扫描所有紧邻外部透明像素（4 邻域含 `A = 0`）的前景像素；若该像素本身已为深色描边（`luma ≤ 45`），**保持不动**；若为裸露的非深色像素（`luma > 45`），则仅向其相邻的**外部透明 4 邻域像素**（画布边界内，不补 8 邻域斜角以防双线）填入统一轮廓色 `#14151B`。
  3. 源头保护（可选辅助）：在 `perfect_pixelize` 采样最外圈格子时，对包含明显深色轮廓边缘像素的单元格适当放宽覆盖率阈值，减少瘦黑边在格心采样时被吞掉的概率。

### 2.6 地砖标准格、地面低对比降噪与小物体/文字清晰度规范

- **标准逻辑地砖 = `32×32` 艺术像素（`2×` PNG = `64×64`，世界 `64×64` = `1m × 1m`）**：
  - 按经典 2D RPG 角色/地砖比例（角色站高 ≈ `1.75~1.9` 格、肩宽 ≈ `0.75~1.0` 格），结合主角实测占 `24×56` 艺术像素，`32×32` 艺术像素正好满足身高 `1.75` 格、肩宽 `0.75` 格，且与 `32×32` 道具图标及 `32 art px ≈ 1m` 标尺严格对齐。
  - 后续新增逻辑网格、菜畦格点、围栏/门洞对齐或使用 `TileMapLayer` 时，均以 **`32×32` 艺术像素（世界 `64×64`）** 为 1 格基准。
- **大面积无缝底图可保留 `64×64` 艺术像素（`2×` PNG = `128×128`，等效 `2×2` 标准砖拼块）**：
  - 现有草地、泥土、柏油、石板等世界 UV 无缝铺设底图可保留 `64×64` 艺术像素（世界 `128×128`），以避免小图块重复马赛克感；
  - 但石板、红砖、木地板等内部**单个结构单元的纹理尺度必须按 `32 art px = 1m` 绘制**（例如 `64×64` 青石板贴图内应包含 `2×2` 或 `3×3` 块青石，而非整块 2m 宽的巨石）。
- **可走地面“低对比、少色、无黑点”原则**：
  - 对比实测表明，`Pixel Crawler` 纯草地仅 3 色、`luma std = 1.2`，角色一眼从地面跳出；而当前《双桥》`tile_autumn_grass.png` 亮度标准差高达 `29.8`、`tile_organic_meadow.png` 高达 `38.6`，地面暗斑与人物抢焦点。
  - 规定所有常规可走地面（草地 / 泥地 / 木地板 / 青石板 / 红砖 / 柏油）：
    1. 唯一不透明色数压缩至 **`4~6` 色**；
    2. 内部亮度标准差控制在 **`luma std ≤ 12~15`**（明暗极差尽量 `≤ 35~45`）；
    3. **禁止出现接近纯黑的碎点、深黑勾边或高对比杂草斑块**，让高对比（`std = 55~80`）+ `1px` 深色外框的人物与可交互物体自然成为视觉前景。
- **小物品与世界文字规范**：
  - `32×32` 及更小的道具图标不按真实物理尺寸硬缩，优先保留标志性外剪影 + `1px` 深色外框 + `1~2px` 亮高光点；
  - 地图贴图内的招牌、菜单、布告栏**禁止硬塞小号可读中文像素字**（像素不足必然糊成一团），应统一使用 `2px` 高度的“像素假字”点阵/色条暗示有字，真实中文信息交给 Godot 高清 UI 弹窗或对话气泡展示。

### 2.7 建筑与门洞比例硬性标尺（路线 A：保 `56 art px` 主角，重绘偏小建筑）

- **标尺基准**：以主角站高 **`56 art px`**（`32 art px ≈ 1m`，即 `1.75m`）和比例健康的 [yard_chen_cottage.png](../assets/sprites_2d/yard/yard_chen_cottage.png)（有效尺寸 `320×210 art px`、门高 `80 art px`）为全游戏建筑唯一基准。
- **严禁代码硬拉大**：绝对禁止在 Godot 中对现有偏小房子设置 `scale > 1.0`（例如 `1.8×`）强行放大，防止建筑像素颗粒变成主角的 2 倍产生严重 Mix-els；必须按目标艺术画布尺寸重新绘制/生成 `2×` PNG，并保持世界内 `Scale = 1.0`（`target_w == PNG 宽度`）。
- **统一竖向建筑标尺**：
  - **1 层门洞高度**：**`64~76 art px`**（须高出 `56 art px` 主角头顶 `8~20 px`，严禁门洞矮于 `56 art px`）；
  - **单层标准层高**：**`90~105 art px`**（约 `2.8~3.3m`）；
  - **1 层平房/商铺（含屋顶）**：**`170~210 art px`**（`2×` PNG 高 `340~420`）；
  - **2 层建筑（如双桥百货）**：**`230~270 art px`**（`2×` PNG 高 `460~540`）；
  - **3 层建筑（如居民楼/小学/镇政府）**：**`300~350 art px`**（`2×` PNG 高 `600~700`）。
- **建筑重绘优先级与目标尺寸清单**（`有效艺术像素 W×H` / 对应 `2× PNG W×H`）：
  - **P0（严重失调，优先重绘）**：
    - `bldg_apartment_brick.png`（3 层）：现状 `130×130`（门仅 `22px`）→ 目标 **`280×320`**（PNG `560×640`）
    - `bldg_apartment_stucco.png`（3 层）：现状 `98×129` → 目标 **`240×310`**（PNG `480×620`）
    - `bldg_dept_arcade.png`（2 层）：现状 `143×104`（每层仅 `52px`）→ 目标 **`280×240`**（PNG `560×480`）
    - `bldg_courtyard_house.png`（1 层）：现状 `129×87`（门仅 `40px`）→ 目标 **`260×180`**（PNG `520×360`）
  - **P1（临街商铺与公共建筑偏小）**：
    - `bldg_grocery_shop.png`（1 层）：`136×100` → **`230×175`**（PNG `460×350`）
    - `bldg_barber_photo.png`（1 层）：`134×103` → **`230×175`**（PNG `460×350`）
    - `bldg_noodle_shop.png`（1 层）：`138×106` → **`240×180`**（PNG `480×360`）
    - `bldg_supply_coop.png`（1 层高堂）：`156×115` → **`240×185`**（PNG `480×370`）
    - `bldg_post_office.png`（1~2 层）：`145×110` → **`260×200`**（PNG `520×400`）
    - `bldg_clinic.png`（1~2 层）：`161×111` → **`280×205`**（PNG `560×410`）
    - `bldg_bus_station.png`（1 层大厅）：`184×100` → **`300×180`**（PNG `600×360`）
    - `bldg_lottery_kiosk.png`（1 层亭）：`79×86` → **`140×140`**（PNG `280×280`）
    - `bldg_factory_gate.png`（厂门）：`182×138` → **`280×200`**（PNG `560×400`）
    - `yard_tool_shed.png`（矮棚）：`113×84` → **`160×135`**（PNG `320×270`）
  - **P2（基本可用，后续微调）**：
    - `bldg_school.png`（3 层）：`225×256` → **`280×320`**（PNG `560×640`）
    - `bldg_town_gov.png`（3 层）：`187×258` → **`240×310`**（PNG `480×620`）
    - `yard_chen_cottage.png` 保持 `320×210`（PNG `640×420`+）不变。
- **街道布局同步**：替换重绘后的大尺寸建筑时，必须同步更新 [town_layout_data.gd](../src/town_2d/town_layout_data.gd) 中的 `DEFAULT_WEIGHTS` / `WIDTH_WEIGHT_OVERRIDES`（令 `target_w == 新 PNG 宽度`）与街区纵深、左右建筑间距和碰撞盒尺寸，防止新建筑互相重叠或压住人行道。

---

## 3. 实施改造清单（分 3 阶段推进）

### 阶段一：统一相机与角色缩放（代码侧 · 零重绘即可立竿见影）

#### 1.1 角色 `Scale` 从 `Vector2(0.38, 0.38)` 改为 `Vector2(0.5, 0.5)`（共 5 处）
- [scenes/actors/player.tscn](../scenes/actors/player.tscn)（`AnimatedSprite2D.scale`）
- [src/town_2d/inspector_2d.gd](../src/town_2d/inspector_2d.gd)（`sprite.scale`）
- [src/town_2d/crowd_manager.gd](../src/town_2d/crowd_manager.gd)（`anim.scale`）
- [src/maps/family_npc_2d.gd](../src/maps/family_npc_2d.gd)（`sprite.scale`）
- [src/maps/brick_yard_controller.gd](../src/maps/brick_yard_controller.gd)（`_foreman_sprite.scale`）

> **连带核查项**：角色在世界坐标中的站高会从 `83.6` 世界像素变为 `110` 世界像素（在 `zoom=1.0` 下视口身高为 `110px`，与原先 `120px` 体感接近）。需同步复核：
> - `player.tscn` 的 `HeldItemSprite` 挂点位置与缩放（如 `scale` 从 `0.22` 微调或对齐 `2×`）；
> - 脚底阴影 `shadow_scale` 与碰撞圆位置是否协调。

#### 1.2 玩法场景相机 `CAMERA_ZOOM` 统一改为 `Vector2(1.0, 1.0)`（共 5 处）
- [scenes/actors/player.tscn](../scenes/actors/player.tscn)（`Camera2D.zoom`）
- [src/maps/home_yard_layout_data.gd](../src/maps/home_yard_layout_data.gd)
- [src/maps/mountain_layout_data.gd](../src/maps/mountain_layout_data.gd)
- [src/maps/brick_yard_layout_data.gd](../src/maps/brick_yard_layout_data.gd)
- [src/maps/house_layout_data.gd](../src/maps/house_layout_data.gd)

> **边界黑边检查**：`zoom` 从 `1.44` / `1.50` 缩回 `1.0` 后，视口需要覆盖 `1280×720` 世界像素。需逐场景确认 `limit_left/top/right/bottom` 与地图底图尺寸（如 `house` `1600×960`、`home_yard` `2400×1500`、`brick_yard`、`mountain`、`town_market`），确保相机贴边时不会露出黑边。

---

### 阶段二：清理 7 张 `1×` 异常颗粒素材（消灭孤立细颗粒）

以下 7 个 PNG 文件在当前工程中被检测为 `block=1x`（非标准 `2×` 或 `4×` 像素块），需重导出/重制为标准倍率：

| 序号 | 文件路径 | 当前 PNG 尺寸 | 期望规则 | 备注 |
| :---: | :--- | :--- | :--- | :--- |
| 1 | `assets/sprites_2d/npcs/inspector_run_sheet.png` | `1024 × 768` | **`4×` 块**（单帧 `64×64`） | 与 `inspector_sheet.png` 保持同规格 |
| 2 | `assets/sprites_2d/yard/yard_tool_shed.png` | `235 × 200` | **`2×` 块**（偶数宽高） | 配合 `Scale = 1.0` 对齐期望世界宽度 |
| 3 | `assets/sprites_2d/yard/yard_laundry_rack.png` | `175 × 150` | **`2×` 块**（偶数宽高） | 同上 |
| 4 | `assets/sprites_2d/yard/yard_bamboo_fence_h.png` | `185 × 96` | **`2×` 块**（偶数宽高） | 建议 `186×96` 或 `184×96` 无缝对齐 |
| 5 | `assets/sprites_2d/yard/yard_bamboo_fence_v.png` | `64 × 185` | **`2×` 块**（偶数宽高） | 同步核查 `home_yard_layout_data.gd` 竖围栏拼接 |
| 6 | `assets/sprites_2d/town/prop_stall_blanket.png` | `336 × 160` | **`2×` 块** + 取消 `0.5` 缩半 | [blanket_stall_2d.gd](../src/town_2d/blanket_stall_2d.gd#L40) 当前做了 `scale = 0.5`，应直接导出成 `168×80` 的 `2×` PNG 并设 `Scale = 1.0`（或重画对应尺寸） |
| 7 | `assets/sprites_2d/town/tiles/tile_stone_curb.png` | `128 × 30` | **`2×` 块** | 对齐路缘像素粒度 |

---

### 阶段三：消除建筑与道具的 `target_w` 非 1.0 硬拉伸（彻底消灭 Mix-els）

当前 `home_yard_layout_data.gd`、`house_layout_data.gd`、`town_layout_data.gd`、`mountain_layout_data.gd`、`brick_yard_layout_data.gd` 中存在通过 `sc = target_w / tex.get_width()` 动态拉伸贴图的代码，导致不同建筑/道具的像素颗粒大小不一。

1. **优先修复视觉比例落差最大的 2 项**：
   - **`assets/sprites_2d/yard/yard_chen_cottage.png`**：现为 `460×340`（`230×170` 艺术画布），被 `target_w = 640` 强行拉大 `1.39×`。应按 **`320×236` 艺术画布**重新制作/扩充细节导出为 **`640×472`**（`2×` PNG），进游戏 `Scale = 1.0`。
   - **`assets/sprites_2d/town/prop_wooden_bench.png`**：现为 `224×116`（`112×58` 艺术画布），被 `target_w = 108` 强行缩小 `0.48×`。应按 **`54×28` 艺术画布**重制导出为 **`108×56`**（`2×` PNG），进游戏 `Scale = 1.0`。
2. **全量盘点与收敛**：
   - 将上述 5 份布局数据中所有 `target_w != tex.width` 的道具、树木、家具、建筑分批按目标世界宽度（`2×` 艺术画布）重导出后，将生成节点的 `scale` 锁定为 `Vector2(1.0, 1.0)`。
   - **例外提醒**：`home_yard_controller.gd` 中的翻土/浇水 QTE 弹性补间动画（如 `1.08 / 0.88`）属于短时反馈动效，可在动画结束后稳回 `Vector2(1.0, 1.0)`，不影响静态像素规范。
   - UI 层弹窗/桌面摆件小图标（如 `house_controller.gd` 中书桌礼物 `book_sp` / `tape_sp`、`farm_vfx_layer.gd` 粒子、`blanket_stall_2d.gd` 摊位小物品）若需在世界里显示且不混像素，可逐步提供对应的 `16×16`（`2×` = `32×32`）世界小图标替代把 `64×64` 图标硬缩 `0.22×`。

### 阶段四：固化 64 色总色板并接入管线与修复台

1. **提炼唯一 64 色总色板**：盘点 `build_player_scheme_a.py`、`pixel_common.py`、`m2_palette_and_helpers.py` 现有不重复颜色并去重收敛为 64 色，写入统一配置（如 `data/palette_master_64.json` + Python 导出常量），同时登记允许的少量表外特例色清单。
2. **接入生成与量化工具**：让 `perfect_pixel.py` 的 `snap_to_palette()`、各类素材生成脚本与 [pixel_sprite_editor.py](../tools/pixel_sprite_editor.py) 调色板面板默认加载该 64 色总表（支持显示“本资产已用子集 + 64 色总库”）。
3. **接入 1px 条件式外沿封口并修补现有缺口**：在 `perfect_pixel.py` 实现 `seal_missing_outline()`（可按角色/带描边资产启用，水花等小特效除外），并清理现有主角/NPC 表中裸露未闭合的外沿黑边缺口（如 `player_walk_sheet.png` 袖口/手腕 8 处缺口）。
4. **老资产逐步量化对齐**：先对新增资产强制执行；再对现有建筑、地面与道具跑一轮无损 CIE-Lab 最近色对齐预览，确认观感不变脏后再分批替换。
5. **地面低对比降噪重绘**：优先降低 `tile_autumn_grass.png`、`tile_organic_meadow.png`、`tile_yard_earth.png`、`tile_wood_floor.png` 的明暗起伏与暗斑（目标 `4~6` 色、`luma std ≤ 15`），并按 `32 art px = 1m` 校准砖石/木板纹理尺度。
6. **镇区偏小建筑按路线 A 分批重绘**：按 `P0 → P1 → P2` 顺序以 2.7 节目标艺术像素尺寸重制 `2×` PNG（同步落实 2.6 节“像素假字”招牌规则与 64 色总色板），并更新 `town_layout_data.gd` 的建筑间距、街区纵深与 `target_w`。

---

## 4. 验收门禁

1. **像素颗粒、色板与外轮廓自动化体检**：扫描 `assets/sprites_2d/` 下全部世界 PNG：
   - `player/`、`npcs/`（除已废弃表外）严格满足 `exact_4x`（单帧 `256×256`）；
   - `maps/tiles/`、`town/tiles/`、`farm/`、`yard/`、`house/`、`mountain/`、`brick_yard/`、`town/` 全部满足 `exact_2x`（宽高偶数）；
   - **色板合规**：统计每张资产的唯一不透明色数是否满足子集上限（`≤12 / ≤24 / ≤32`），以及表外颜色是否全部在已登记的特例色预算内（`≤ 4~6` 色）；
   - **1px 外轮廓闭合检查**：主角与 NPC 外部轮廓（4 邻域接外部透明像素）不应出现非深色裸露像素（`luma > 45` 缺口数 = 0，工具水花粒子除外）；
   - **可走地面对比度体检**：常规可走地砖色数 `≤ 6` 色、亮度标准差 `luma std ≤ 15`（特殊河堤/路缘除外），无纯黑碎点与高对比杂斑；
   - **建筑门洞比例体检**：所有可出入/临街建筑的 1 层门洞高度 `≥ 64 art px`（高于 `56 art px` 主角），`1 / 2 / 3` 层总高分别落在 `170~210 / 230~270 / 300~350 art px` 区间，且世界内渲染严格 `Scale = 1.0`（无放大 Mix-els）。
2. **Godot 导入与测试**：
   - 执行 `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import`
   - 运行 `./tools/run_tests.sh` 全部通过；
   - 截图检查各场景（老屋、小院、主街、后山、砖厂）在 `zoom = 1.0` 下的边界无黑边，以及人物与门框/建筑/长椅比例协调、无 Mix-els。
