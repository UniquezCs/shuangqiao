# 《双桥镇往事》多对话协作契约与审核门禁（Contracts）

> 本文件是 **1 主控 + 5 并行线** 同步开发时的唯一协作准绳。
> 所有并行对话开工前必读：[GDD.md](./GDD.md) ＋ [phases_roadmap.md](./phases_roadmap.md) ＋ 本文档。

---

## 1. 六对话角色与目录独占所有权

为彻底避免 Godot `.tscn` 场景冲突与 `GameSession` / `EventBus` 改乱，严格执行**目录独占**：**任何一条线不得直接修改其他线独占目录或共享核心文件。**

| 对话名称 | 角色定位 | 独占修改路径（其他线只读） |
|---|---|---|
| `【主控】双桥镇往事 · 架构集成与人工审核` | 架构总控、接线合并、人工审核门禁 | `project.godot`、`scenes/main.tscn`、`src/main.gd`、`src/autoload/*`、`docs/*`、Git 分支合并 |
| `【线A·系统数值】双桥镇往事 · 领域模型与单测` | 纯 GDScript 领域逻辑、数据配置与单测 | `src/domain/*`、`tests/*`、`data/world.json`、`data/items.json`、`data/crops.json`、`data/customers.json`、`data/rumors.json`、`data/bills.json` |
| `【线B·手绘美术】双桥镇往事 · 2D资产与精灵管线` | 2D 手绘贴图、角色帧、图标、道具与打包脚本 | `assets/sprites_2d/*`、`tools/sprites_2d/*` |
| `【线C·场景交互】双桥镇往事 · 地图搭建与世界演出` | 地图场景、碰撞、Y-Sort、人物移动与世界交互 | `scenes/maps/*`、`scenes/actors/*`、`scenes/props/*`、`src/town_2d/*`、`assets/shaders/*` |
| `【线D·UI剧情】双桥镇往事 · 账本界面与剧本任务` | 牛皮纸账本 UI 面板、对白 JSON、任务与传闻文案 | `scenes/ui/*`、`src/ui/*`、`data/dialogues/*`、`data/quests/*` |
| `【线E·音频氛围】双桥镇往事 · 音效配乐与水乡环境音` | 音效 SFX、BGM 与水乡环境白噪音 | `assets/audio/*` |

### 跨线需求处理规范（提单不越界）
- 若**线 C / 线 D**需要新增 `EventBus` 信号或 `GameSession` 字段：先按契约签名用 Mock/本地桩测试完成本线逻辑，同时在回复末尾列出**【给主控的接口请求单】**（信号名、参数、用途），由主控统一写入 `src/autoload/` 并通知相关线联调。
- 严禁在并行线里直接修改 `project.godot` 的主场景或 Autoload 列表。

---

## 2. 主控人工审核门禁制度（红线规则）

凡涉及以下 **四类高主观/高耦合产出**，必须由对应并行线输出可审核预览物，并回到 **主控对话** 由人类负责人人工审核通过后，才允许集成进 `main` 分支：

1. **美术资产门禁（线 B）**：新角色、新建筑/地图底图、重要道具、CG 插画，必须生成 Contact Sheet 拼接预览图与抠图尺寸检查报告，审核画风一致性、描边粗细、脚底基线与色彩和谐度。
2. **核心玩法交互门禁（线 A / 线 C / 线 D）**：如点位切换、砍价气泡、城管躲避手感、吆喝聚客、种田/采集交互流程，必须先给出交互状态流说明与实机截图/录屏验证，审核“好玩、不累手”后再定版。
3. **剧情与文案门禁（线 D）**：主线幕章剧本、人物核心台词、第 5 天双分支对话、多结局文案，必须先输出可读剧本稿审阅口吻与情绪节奏，通过后再进 JSON。
4. **关键氛围音频门禁（线 E）**：关键反馈音（哨声/硬币/算盘）与各幕主题 BGM，必须提供试听清单与音量/循环点说明，审核贴合 90 年代水乡氛围后再接入场景。

---

## 3. Git 仓库与分支协作规范

- **主远程仓库**：`https://github.com/UniquezCs/shuangqiao.git`（默认主分支 `main`，永远保持可运行、无脚本报错）。
- **分支约定**：
  - `feat/a-domain`（线 A）
  - `feat/b-art`（线 B）
  - `feat/c-world`（线 C）
  - `feat/d-ui-narrative`（线 D）
  - `feat/e-audio`（线 E）
- **合并流程**：各线在各自独立分支/worktree 提交并通过本线自检 → 提交主控人工审核 → 主控合并进 `main`、更新 `GameSession` / `EventBus` 接线并跑通 `tools/run_tests.sh` 与场景启动检查。

---

## 4. 共享技术与数据契约（Phase 0 ~ Phase 1 基准）

### 4.1 2D 手绘美术硬规格（对齐 `tools/sprites_2d/build_town_assets.py`）
- **画风红线**：**高清 2D 手绘插画风**（平滑线条描边、温润水彩/赛璐璐叠色，**严禁像素化/马赛克噪点**，Godot 纹理过滤使用默认平滑过滤而非 `NEAREST`）。
- **角色精灵表**：
  - 单帧尺寸：`256 × 256` RGBA 透明 PNG；
  - 脚底基线：`FOOT_BASELINE_Y = 240`（所有人脚底必须落在第 240 像素附近以保证 Y-Sort 遮挡准确）；
  - 动画命名：`idle_down` / `idle_up` / `idle_left` / `idle_right`、`walk_down` / `walk_up` / `walk_left` / `walk_right`，输出 `.tres`（`SpriteFrames`）；
  - 禁止白边/灰底残留，透明通道边缘必须做去溢色（de-fringe）。
- **道具与物品图标**：统一透明 RGBA PNG，建议 `128 × 128` 或 `256 × 256` 正方形居留 10% 安全边距。

### 4.2 音频资产硬规格（线 E）
- 放置目录：
  - `assets/audio/sfx/`：短反馈音效，格式 `.wav`（44.1kHz 16-bit）或 `.ogg`，统一前缀 `sfx_<名>.wav`（如 `sfx_coin.wav`、`sfx_whistle.wav`、`sfx_packup.wav`、`sfx_till.wav`、`sfx_lottery.wav`、`sfx_abacus.wav`）。
  - `assets/audio/bgm/`：循环配乐，格式 `.ogg`（Ogg Vorbis，无缝循环点），统一前缀 `bgm_<时段或季节>.ogg`。
  - `assets/audio/amb/`：环境底噪，格式 `.ogg`，统一前缀 `amb_<环境>.ogg`（如 `amb_canal.ogg`、`amb_market.ogg`、`amb_rain.ogg`）。

### 4.3 共享 ID 契约（Phase 0 已有 + Phase 1 约定）
- **现有 8 种基础农产品 ID（`data/items.json`）**：`apple`、`pear`、`banana`、`grape`、`cabbage`、`tomato`、`cucumber`、`potato`（对应 `assets/sprites_2d/items/<id>.png`）。
- **Phase 1 约定新增物品 ID**：
  - `chestnut`（后山秋板栗）、`study_book`（中学参考书）、`cassette_tape`（90 年代旧磁带）、`breakfast_bun`（豆浆油条，回体力）。
- **地图 ID（Phase 1 连通目标）**：`house`（家中屋里）、`home_yard`（门前小院菜地）、`mountain`（镇外后山）、`town_market`（双桥镇主街集市）。
- **摆摊点位 ID（Phase 1）**：`bridge`（双桥桥头，偏工人/大娘综合人流）、`school`（镇中校门口，偏学生零食/水果高溢价人流）。

### 4.4 现有全局信号（`src/autoload/event_bus.gd`）与 Phase 1 预留信号
- **现有信号**：`cash_changed(new_cash)`、`inventory_changed()`、`hotbar_changed(active_index)`、`farm_changed()`、`stall_changed()`、`clock_changed(time_str, phase_label)`、`scene_change_requested(map_id, spawn_id)`、`toast_requested(message, color)`、`prompt_changed(prompt_text)`、`modal_requested(modal_name)`、`daily_summary_requested(summary)`、`dialogue_requested(speaker_name, portrait_path, text)`、`district_changed(district_name)`、`shout_cooldown_changed(remaining_sec)`、`world_prompt_updated(visible, text, screen_pos)`、`ui_state_changed(active_panel, dialogue_open, blocks_movement)`。
- **Phase 1 预留信号（由主控在 Phase 1 接线时加入 `event_bus.gd`）**：
  - `stamina_changed(current: int, max_val: int)`
  - `rumor_updated(rumor_dict: Dictionary)`
  - `bill_updated(bill_dict: Dictionary)`
  - `haggle_requested(offer_dict: Dictionary)`
