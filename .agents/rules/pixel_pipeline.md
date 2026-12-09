---
trigger: always_on
---

# Shuangqiao 2D Pixel Pipeline Routing Rules

## 1. Declarative Profile Source of Truth
- All 2D pixel resolutions, scale multipliers, camera zoom, palette files, subset caps, outline thresholds, and ground-tile contrast limits in `shuangqiao` MUST be resolved declaratively from `data/pixel_profiles/active.json` (and overridden via `--profile <id>` during prototyping, e.g. `scheme_a_64` or `chibi_32`) alongside [docs/pixel_spec.md](../../docs/pixel_spec.md).
- Never hardcode canvas sizes, block scales, outline thresholds, or palette totals in pipeline scripts, audits, or scene tests — always load via `tools/art/pixel_profile.py` (Python) or `PixelProfile` (`src/core/pixel_profile.gd`).
- Always enforce exact integer nearest-neighbor scaling per the active profile (`semi_alpha == 0`, `outer_pale == 0`).

## 2. Skill Routing & Strict Boundaries
- **In-game Godot 2D assets** (protagonist, NPCs, portraits, buildings, props, items, crops, tiles, maps, UI sprites): ALWAYS follow `.agents/skills/pixel-sprite-pipeline/SKILL.md`, generate source strips/concepts with built-in `image-generator`, and quantize exclusively through `tools/perfect_pixel.py`.
- **Global skill `pixelcore` (`~/.agents/skills/pixelcore/`)** is strictly auxiliary inside `shuangqiao`, permitted ONLY for:
  1. Post-build visual/screenshot QA (`scripts/look.mjs`, `scripts/refkit.mjs`) on Godot captures (`capture_*_screenshots.gd` / `godot-ai` `editor_screenshot`) or map PNGs;
  2. Engineering & style reference lookups (`references/style.md`, `characters.md`, `light.md`, `sound.md`, `checks.md`);
  3. Optional procedural pose-guide prototypes (`assets/pages/character.js`), promotional GIF/MP4 loops, or Godot `.gdshader` lighting/palette-snap inspiration.
- **Forbidden**: NEVER let `pixelcore` scaffold a standalone HTML5/WebGL2 game replacement for `shuangqiao`, and NEVER bypass Godot Sprite Sheets or the active profile's palette & rules.

## 3. Deprecated / Disallowed Tools
- **Do NOT** call PixelLab API or re-add `tools/art/pixellab_client.py`.
- **Do NOT** use or re-add legacy `tools/pixelize_sprites.py` (always use `tools/perfect_pixel.py`).

## 4. Mandatory Verification Gate
- Every edit under `assets/sprites_2d/` or `data/pixel_profiles/` MUST pass:
  1. `python3 tools/art/audit_pixel_assets.py --audit` (`AUDIT FAILURES (0)`)
  2. `/Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import`
  3. `./tools/run_tests.sh` (all test suites passing with zero errors or leaks)

## 5. Closed-Loop QA Feedback & Continuous Pipeline Evolution
- **Fail-Back Loop**: If either Layer 1 (`audit_pixel_assets.py --audit` / proportion checks) or Layer 2 (`pixelcore` `look.mjs` / `refkit.mjs` on maps or Godot screenshots) fails, do NOT ship the asset — diagnose root cause, route back to the responsible upstream stage (profile/spec, pose guide/prompt, `perfect_pixel.py` quantization, head-lock/symmetry, or Godot shader), rebuild, and re-run all gates until clean.
- **Dual-Fix Discipline**: Every systemic failure resolved during optimization MUST also upgrade the pipeline itself (`tools/perfect_pixel.py`, `tools/art/pixel_profile.py`, `build_character_pipeline.py`, `process_ai_*.py`, `.agents/skills/pixel-sprite-pipeline/references/palette_and_prompts.md`, or `data/pixel_profiles/<id>.json`) rather than only hand-patching individual PNGs.
- **Calibration & Escalation**: Prefer `--ref <approved_shuangqiao_screenshot.png>` with `look.mjs` when evaluating scene aesthetics; if the same defect fails after 3 consecutive rounds or requires switching `active.json` or modifying a profile's palette/spec, pause and report before/after comparisons and metrics to the user.
