# 手绘风 2D 游戏角色生成与步态质检管线（Built-in ImageGen + Codex `$generate2dsprite`）

本文档沉淀《双桥》项目中「90 年代乡村青年」手绘风主角精灵动画的完整可复现生产方法、踩坑修复经验、自动化脚本与质量门禁。

> 隔离边界：手绘管线全部产物与参考图仅存于 `assets/sprites_handdrawn/` 与对应 `docs/`、`tools/art/`，严禁修改 `assets/sprites_2d/` 与 `data/pixel_profiles/active.json`（像素管线保持独立）。

---

## 一、 管线总览（5 阶段闭环）

```text
[1] Built-in image-generator 16:9 三视图 (turnaround_3view.png)
          │
          ▼
[2] Python 生物力学景深姿势参考图 (tools/art/generate_side_walk_pose_guide.py)
          │  (仅侧面 walk 需要，解决 F3->F4 换脚错位与 F4 顺拐)
          ▼
[3] Codex CLI ($generate2dsprite) 同批次 2x4 精灵表生成与透明抠图
          │  • 正面 walk_front_v2_bundle/   (引用 ref_front + turnaround_3view)
          │  • 背面 walk_back_v2_bundle/    (引用 ref_back + turnaround_3view)
          │  • 右侧 walk_side_right_v3_bundle/ (引用 walk-1 + ref_side_right + v3_pose_guide)
          ▼
[4] 合成、Head-Lock 与生物力学自动门禁 (tools/art/build_handdrawn_sprite_sheet.py)
          │  • 洋红溢色去除 (despill_magenta)
          │  • 单向归一化 (TARGET_IDLE_H = 208px, foot_y = 244, torso_cx = 128)
          │  • 动态颈缝 Soft-Blended Master Head-Lock (head_r = 1.00x)
          │  • 步幅上限 & 反顺拐 / 换脚顺序双断言 + QA 拼图输出
          ▼
[5] Godot SpriteFrames 绑定、E2E 自动化检验与实机验证
             • player_handdrawn_walk_sheet.png (1792x1024, 7列x4行, 256x256/cell)
             • test_handdrawn_player_anim.gd (HD-01/02/03) + handdrawn_player_test.tscn (F8 实时对比)
```

---

## 二、 关键问题复盘与核心设计约束

开发与实机试玩中解决的三类高频 AI 精灵表通病：

1. **站立与行走形象不一致（头大变小、肤色/裤色漂移）**
   - **成因**：早期将内置生图产生的 Idle 直接与 Codex 单独生成的 Walk 拼在一起，导致 Walk 头部缩水至 `0.85..0.89×`、切换动画明显闪烁。
   - **解法**：
     - Codex 单次生成改用 **`2×4` 同批次布局**（`Row1: [IDLE, F1, F2, F3]`, `Row2: [IDLE, F4, F5, F6]`），使 Idle 与 Walk 共享同一次推理的笔触与比例。
     - 在 [build_handdrawn_sprite_sheet.py](../tools/art/build_handdrawn_sprite_sheet.py) 中实现 `find_neck_y` + `lock_head_from_idle`：沿身体 `33%..43%` 高度自动寻找最窄颈缝，以 4px 软羽化把第 0 列 Idle 头部精确移植到 `F1..F6` 行走帧上（保留垂直重心微起伏），实现 **`head_w` 比值全帧 `1.00×`**。

2. **侧面走路摆腿幅度过大（高抬腿 / 跨步劈叉 `2.21×`）**
   - **解法**：Prompt 强制约束日常缓步小步幅（摆角 `<= 20°`、抬脚离地 `2~4px`），脚本层断言侧面下身 33% 宽度比 **`leg_w / idle_leg_w <= 1.65`**（实测 `1.476×`）、总宽比 **`<= 1.28`**，正面/背面保持 **`0.78..1.18`**（实测 `0.938..0.988×`）。

3. **侧面换脚顺序错乱与 `F4` 同侧顺拐（`F3→F4` 跳脚）**
   - **成因**：无叠层引导时，扩散模型倾向把最清晰的前腿画成亮色并反复让亮腿在前（`F3` 迈远侧左脚，`F4` 却切回近侧右脚在前且同侧右手前摆）。
   - **解法（双保险）**：
     - 使用 [generate_side_walk_pose_guide.py](../tools/art/generate_side_walk_pose_guide.py) 绘制显式按 **`FAR arm -> FAR leg -> Torso/Head -> NEAR leg -> NEAR arm`** 分层着色的 `2×4` 参考图，把远侧腿/臂压暗约 18%。
     - 在 Codex 执行流与 `build_handdrawn_sprite_sheet.py`（`verify_side_walk_biomechanics`）及 Godot E2E 测试（[test_handdrawn_player_anim.gd](../tests/e2e/test_handdrawn_player_anim.gd)）同时落地面向右侧时的裤腿亮度差 `dL = 前侧亮度 - 后侧亮度` 与近侧手部质心 `hx` 校验：
       - `F1`：`dL > +2.0`（实测 `+34.98`），近侧亮腿在前，近侧手向后（`hx=114.0`）
       - `F3`：`dL < -2.0`（实测 `-39.67`），远侧暗腿迈前
       - `F4`：`dL < -2.0`（实测 `-34.16`），远侧暗腿接续踩前、近侧亮腿后摆，近侧手向前（`hx=145.71`，`F4 - F1 >= +6.0px` 实测 `+31.74px`），**严格消除顺拐**
       - `F6`：`dL > +2.0`（实测 `+41.63`），近侧亮腿从外侧迈前，无缝接回 `F1`
     - `LEFT` 行直接对 `RIGHT` 逐帧水平镜像，天然继承全部步态秩序与反顺拐约束。

---

## 三、 可复现操作指令

### 1. 从仓库已归档源素材一键重编精灵表与质检图
归档源素材位于 `assets/sprites_handdrawn/player/source/`（内含 `.gdignore`，不污染 Godot 导入队列）：

```bash
# 重新生成侧面 2x4 生物力学参考图
python3 tools/art/generate_side_walk_pose_guide.py

# 合成 1792x1024 精灵表、Godot SpriteFrames 与全部 QA 拼图/预览 GIF
python3 tools/art/build_handdrawn_sprite_sheet.py
```

### 2. 如需通过 Codex CLI 重新生成任意方向 `2x4` 素材
```bash
/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex exec \
  -C /Users/zhangcong/project/shuangqiao --ephemeral \
  -i assets/sprites_handdrawn/player/source/walk_side_right_v3_bundle/walk-1.png \
  -i assets/sprites_handdrawn/player/source/view_side_right.png \
  -i assets/sprites_handdrawn/player/source/walk_side_right_v3_pose_guide.png \
  "使用 \$generate2dsprite 生成同批次 2x4 #FF00FF 绿幕图并用 generate2dsprite.py process --target asset --mode walk --rows 2 --cols 4 --align feet --shared-scale --component-mode largest --duration 130 --cell-size 512 --fit-scale 0.72 --trim-border 0 --reject-edge-touch 裁切导出，要求通过 F1/F3/F4/F6 裤腿明暗与 F4-F1 手部质心反顺拐断言。"
```

### 3. 全链路验证与试玩
```bash
# Godot 重导入（无头模式）
/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import

# 像素规范审计（确认手绘素材未污染像素目录）
python3 tools/art/audit_pixel_assets.py --audit

# 全量测试套件（含 test_handdrawn_player_anim HD-01~03）
./tools/run_tests.sh

# 启动独立试玩对比场景（WASD 移动 / Shift 跑 / M 切地图 / F8 切换像素与手绘）
/Applications/Godot.app/Contents/MacOS/Godot --path /Users/zhangcong/project/shuangqiao res://scenes/dev/handdrawn_player_test.tscn
```

---

## 四、 关键产物索引

| 文件路径 | 用途 |
|---|---|
| [assets/sprites_handdrawn/player/player_handdrawn_walk_sheet.png](../assets/sprites_handdrawn/player/player_handdrawn_walk_sheet.png) | Godot 运行时 `1792×1024`（`7×4`）四向待机+行走精灵表 |
| [assets/sprites_handdrawn/player/player_handdrawn_sprite_frames.tres](../assets/sprites_handdrawn/player/player_handdrawn_sprite_frames.tres) | 四向 `idle_*` / `walk_*` / `run_*` 动画资源 |
| [assets/sprites_handdrawn/player/source/](../assets/sprites_handdrawn/player/source/) | 归档源资产（三视图、姿势引导图、`v2/v3` 帧包、GIF 与 QA 拼图，含 `.gdignore`） |
| [tools/art/generate_side_walk_pose_guide.py](../tools/art/generate_side_walk_pose_guide.py) | 侧面 `2×4` 层级遮挡生物力学参考图生成脚本 |
| [tools/art/build_handdrawn_sprite_sheet.py](../tools/art/build_handdrawn_sprite_sheet.py) | 归一化、动态颈缝 Head-Lock、生物力学反顺拐校验与 `.tres` 编译脚本 |
| [tests/e2e/test_handdrawn_player_anim.gd](../tests/e2e/test_handdrawn_player_anim.gd) | 精灵表边界、头宽一致度、步幅上限、反顺拐及实机移动 E2E 自动化测试 |
| [scenes/dev/handdrawn_player_test.tscn](../scenes/dev/handdrawn_player_test.tscn) | 院落/集镇实机试玩与 `F8` 皮肤对比场景 |
| [src/town_2d/player_2d.gd](../src/town_2d/player_2d.gd) | 主角控制器对 `use_handdrawn_skin` 与 `F8` 切换支持 |
