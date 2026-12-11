---
name: handdrawn-sprite-pipeline
description: >-
  Reproducible hand-drawn 2D character sprite production pipeline for Shuangqiao / Godot 2D:
  3-view turnaround anchoring, 2x4 layer-occlusion pose-guide generation
  (`generate_side_walk_pose_guide.py`), same-pass Codex CLI `$generate2dsprite` generation,
  magenta despill, per-direction height normalization, dynamic neck-seam Soft-Blended Master
  Head-Lock, automated anti-shungai & stride-amplitude gates (`build_handdrawn_sprite_sheet.py`),
  and E2E SpriteFrames verification.
---

# Hand-Drawn Character Sprite Pipeline (Built-in ImageGen + Codex `$generate2dsprite`)

Use this skill when generating, updating, or troubleshooting **hand-drawn 2D character sheets** under `assets/sprites_handdrawn/` in `shuangqiao` (`Idle`, `Walk`, `Run`), following the full specification in [docs/handdrawn_sprite_pipeline.md](../../../docs/handdrawn_sprite_pipeline.md).

## Strict Isolation Boundary
- Keep all hand-drawn sprites, intermediate bundles, and `SpriteFrames` isolated under `assets/sprites_handdrawn/`.
- **NEVER** modify `assets/sprites_2d/` or `data/pixel_profiles/active.json` (`scheme_a_64`). Pixel-art assets remain governed by `.agents/skills/pixel-sprite-pipeline/SKILL.md`.
- Always keep an empty `.gdignore` inside `assets/sprites_handdrawn/<char>/source/` so reference bundles and QA renders never generate `.import` metadata files.

## Standard 5-Stage Procedure

1. **Master 3-View Turnaround**: Generate a clean 3-view sheet (`front`, `side_right`, `back`) with built-in `image-generator`, slice & normalize into `refs/` and `turnaround_3view.png`.
2. **Side Biomechanical Pose Guide**: Run `python3 tools/art/generate_side_walk_pose_guide.py` to produce the `2×4` layer-ordered guide (`FAR arm -> FAR leg -> torso/head -> NEAR leg -> NEAR arm`, ~18% darker far limbs) preventing `F3->F4` foot-order flips and `F4` same-side pacing (顺拐).
3. **Same-Pass `2×4` Codex Generation**: Invoke `/Applications/ChatGPT.app/Contents/Resources/codex-cli/bin/codex exec` with `$generate2dsprite` (`Row1: [IDLE, F1..F3]`, `Row2: [IDLE, F4..F6]`) using `--rows 2 --cols 4 --align feet --shared-scale --component-mode largest --duration 130 --cell-size 512 --fit-scale 0.72 --trim-border 0 --reject-edge-touch`.
   - Always generate `IDLE` inside the same pass (`walk-1.png` == `walk-5.png`) so proportion & palette never drift between stationary and walk states.
   - Left direction reuses horizontally mirrored Right frames (`Image.Transpose.FLIP_LEFT_RIGHT`).
4. **Head-Lock Assembly & Quantitative QA Gates**: Run `python3 tools/art/build_handdrawn_sprite_sheet.py` which enforces:
   - `pink == 0` after `despill_magenta`
   - `0.95 <= head_w(walk) / head_w(idle) <= 1.05` via dynamic neck-seam (`find_neck_y`) soft-blended `lock_head_from_idle`
   - Compact stroll widths (`left/right leg_w <= 1.65× idle`, `total_w <= 1.28× idle`; `down/up leg_w 0.78..1.18×`)
   - Side biomechanics (`F1 dL > +2.0`, `F3 dL < -2.0`, `F4 dL < -2.0`, `F6 dL > +2.0`, and `hand_cx(F4) - hand_cx(F1) >= 6.0`)
   - Visually inspect both `sprite_sheet_qa.png` and `side_gait_zoom_qa.png`.
5. **Mandatory Verification Gates**:
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import
   python3 tools/art/audit_pixel_assets.py --audit
   ./tools/run_tests.sh
   ```
   Verify `AUDIT FAILURES (0)` and `ALL 16 TEST SUITE(S) PASSED` (including `test_handdrawn_player_anim` `HD-01..HD-03`).
