---
name: pixel-sprite-pipeline
description: >-
  Profile-driven, parameter-decoupled 2D pixel-art production & quality-feedback pipeline for
  Shuangqiao / Godot 2D (supporting `scheme_a_64`, `chibi_32`, and custom profiles via
  `data/pixel_profiles/`): single-source profile & palette loading, 3-view turnaround master,
  pose-guide generation, perfect-pixel grid quantization, fringe purification, Option A Master
  Head-Lock, dual-layer audits (`audit_pixel_assets.py` + `pixelcore` `look.mjs` / `refkit.mjs`),
  closed-loop failure feedback with continuous pipeline co-optimization, local pixel-editor QA,
  and Godot re-import verification.
---

# Pixel Sprite Pipeline (Decoupled Profile-Driven 2D Production & QA Loop)

Follow this pipeline whenever creating or rebuilding any 2D pixel asset in `shuangqiao` (`Idle`, `Walk`, `Run`, `Sit`, `Till`, `Water`, `Harvest`, NPCs, portraits, buildings, props, items, crops, seamless ground tiles, or UI sprites).

All concrete dimensions, export block multipliers, target heights, landmarks, outline thresholds, tile contrast bounds, and palette budgets are decoupled from code and read declaratively from `data/pixel_profiles/active.json` (overridable via `--profile <id>`). Detailed reference values and pipeline evolution logs live in [references/palette_and_prompts.md](./references/palette_and_prompts.md).

---

## Stage 0 — Declarative Profile Resolution & Asset Routing Table

1. Resolve active parameters via [tools/art/pixel_profile.py](../../../tools/art/pixel_profile.py) (`load_profile(profile_id)`) in Python and [src/core/pixel_profile.gd](../../../src/core/pixel_profile.gd) (`PixelProfile.load_active()`) in Godot:
   - **`scheme_a_64`** (current live game profile): `64×64` actors @ `4×` PNG (`Scale 0.5`), `2×` world objects/tiles/items (`Scale 1.0`), `Camera2D.zoom = (1, 1)`, `32 art px ≈ 1m`, `data/palette_master_64.json` (64 colors), uniform dark outline (`luma <= 45`).
   - **`chibi_32`** (ready next-gen compact profile): `32×32` actors @ `1×` native PNG (`Scale 1.0`), `16×16` items/logic tiles @ `1×` native, `48×48` portraits @ `1×`, `Camera2D.zoom = (4, 4)` (`320×180` visible art screen), `16 art px ≈ 1m`, `data/palettes/jiangnan_chibi_48.json` (48 colors, tight caps `8 / 16 / 24 / 24`), layered outline (`actors`/`portraits` `luma <= 45`; `items`/`world_objects` `luma <= 75` colored dark outline), calm tiles `<= 4` colors & `luma_std <= 10.0`.
   - Detailed architectural rules remain documented in [docs/pixel_spec.md](../../../docs/pixel_spec.md).

| Asset Class | Target Directory | Sizing & Scale Source | Script & Entry Point | Palette Source |
| :--- | :--- | :--- | :--- | :--- |
| **Characters (Generic / New Profile)** | `player/` or scratch | `profile["character"]` (`cell_art`, `export_scale`, `target_art_h`, `foot_y`, `landmarks`) | `tools/art/build_character_pipeline.py --profile <id>` | `default_actor_palette_hex` / `profile["palette"]` |
| **Protagonist (`scheme_a_64` actions)** | `assets/sprites_2d/player/` | `scheme_a_64` (`64×64` @ `4×` PNG, `Scale 0.5`) | `tools/build_player_scheme_a.py` | `PALETTE_24` / `PALETTE_32` |
| **NPCs & Portraits** | `npcs/`, `portraits/` | `profile["character"]` & `profile["canvas_sizes"]["portrait_art"]` | `tools/art/process_ai_npc.py --profile <id>` | `pixel_profile.get_allowed_palette_for_asset` |
| **Buildings / Props / Items / Crops / UI** | `town/`, `yard/`, `house/`, `mountain/`, `brick_yard/`, `items/`, `farm/`, `ui/` | `profile["export_blocks"]` & `docs/pixel_spec.md §2.3` | `tools/art/process_ai_assets.py --profile <id>` | `pixel_profile.get_subset_limit` |
| **Walkable Ground Tiles** | `maps/tiles/`, `town/tiles/` | `profile["canvas_sizes"]["seamless_tile_art"]` & `profile["walkable_tiles"]` | `tools/art/build_low_contrast_tiles.py --profile <id>` | `walkable_tiles.max_colors`, `luma_std_max` |

- **Unified quantization kernel**: `tools/perfect_pixel.py`. Never use legacy `tools/pixelize_sprites.py`.
- **Default generator**: built-in `image-generator` (sequential `Down`, `Right`, `Up`; mirror `Right -> Left`). PixelLab API is deprecated and disallowed.
- **Auxiliary `pixelcore` (`~/.agents/skills/pixelcore/`)**: strictly read-only QA (`look.mjs`, `refkit.mjs`), engineering references (`style.md`, `characters.md`, `light.md`, `sound.md`, `checks.md`), optional procedural pose prototypes (`assets/pages/character.js`), promotional loops, or Godot `.gdshader` inspiration — never scaffold a WebGL2 game replacement.

---

## Stage 1 — Master 3-View Turnaround & Visual Sign-Off

1. Generate a clean **3-view turnaround sheet** (`Front / Down | Side-Right | Back / Up`) on flat solid `#FFF8EA`, matching the active profile's target standing height (`character.target_art_h`), `foot_y`, and eye style (`eye_style`: e.g. `detailed_sclera` or `1x2_dot`).
2. Extract clean `1:1` art views anchored at `character.foot_y` inside `character.cell_art × character.cell_art` (`--prep` in `build_character_pipeline.py`).
3. **Gate**: Show the 3-view turnaround (and clean quantized preview on real game tiles) to the user and obtain explicit approval before generating action strips. Never change character silhouette, hair style, outfit, or facial design mid-pipeline.

---

## Stage 2 — Profile-Driven Palette Budget

1. Load the active profile's palette JSON (`profile["palette"]["file"]`) and category subset cap (`get_subset_limit(rel_path, profile)`) via `tools/art/pixel_profile.py`.
2. Enforce exact CIE-Lab nearest-color projection (`snap_to_palette()` / `snap_to_master_subset()`) so every sprite respects its category cap and `max_exceptions_per_asset` (`0` unregistered colors).

---

## Stage 3 — Landmark-Scaled Pose Guides & Reference-Locked Generation

1. Render crisp `guide_cell_px × guide_cell_px` pose guide strips sized strictly from `profile["character"]["landmarks"]` and `walk_frames` (`build_character_pipeline.py --prep`, `build_player_scheme_a.py`, or `process_ai_npc.py --prep-guides`). For complex custom actions, optionally prototype silhouette poses via `~/.agents/skills/pixelcore/assets/pages/character.js`.
   - **Smooth Gait Curves & Contrast**: Drive Walk/Run keyframes with `cos(2π·k/N)` and `max(0, ±sin(2π·k/N))` curves, crisp outlines (`C_LIMB_OUTLINE`), and high-contrast front/back limb colors; preview `guides_preview.png` before image generation.
2. Generate **ONLY `Down`, `Right`, and `Up`** strips via `image-generator` (passing both `ref_3view.png` and the matching guide image), in ONE single horizontal row on flat `#FFF8EA`.
3. **Never generate `Left` separately**: always mirror `Right -> Left` in code.

---

## Stage 4 — Perfect-Pixel Grid Quantization, Fringe Purification & Profile Outline Sealing

Run every sliced strip or world sprite through `tools/perfect_pixel.py` using active profile settings:

1. `remove_bg_clean(..., tol=48.0, remove_interior_holes=True, hole_tol=26.0)`
2. `filter_cell_components(..., keep_largest_cc=True, keep_detached_near_dist=...)` (`0` for locomotion, `>= 24–44` for detached tools/particles)
3. `estimate_sheet_period(..., expected_art_h=character["target_art_h"])` (`period_frame_indices=[0, -1]` for overhead tool swings)
4. `perfect_pixelize(...)` + `purify_outer_fringe(..., bg_rgb=(255, 248, 234))` (enforcing `outer_pale == 0`)
5. Conditional 1px outline sealing (`seal_missing_outline`) using `pixel_profile.get_outline_rule(rel_path, profile)`:
   - Apply `luma_max` and `seal_hex` from `outline.rules_by_category` (so `scheme_a_64` enforces `#14151B` / `luma <= 45` everywhere, while `chibi_32` enforces dark `#141010` on actors/portraits and colored dark outline `auto` / `luma <= 75` on items/props/buildings).
6. `align_frames_onionskin(..., canvas_art=cell_art, foot_y=foot_y + 1, allow_nearest_resize=False)`, `_fill_enclosed_pinholes`, and `snap_to_palette`.

---

## Stage 5 — Option A Master Head-Lock & Natural Motion

Lock every moving frame's head to the approved `Idle` head using profile landmarks:

1. **Front/Back walk symmetry (`_symmetrize_fb_walk`)**: Mirror `F0..F(N/2-1)` lower body centered on `src_tcx` (`y > head_lock_y_max`).
2. **Collar-centered head compositing**:
   - Extract `Idle` head (`y <= head_lock_y_max`) and anchor to each frame's collar center (`dx` from neck center, `dy >= bob_dy`).
   - Apply `character.bob_dy_seq`, and apply `character.crown_sway_dx_seq` ONLY when `crown_cut_offset > 0` (e.g. enabled on `scheme_a_64`, disabled `0` on compact `chibi_32`).
   - Reuse/mirror smoothly across directions and preserve overhead tool pixels (`PALETTE_TOOLS_8`) when applicable.

---

## Stage 6 — Dual-Layer Automated Audits & Closed-Loop Re-Optimization

### 6.1 Layer 1 — Profile Asset Hard Gate (Mandatory)
- Run `python3 tools/art/audit_pixel_assets.py --audit [--profile <id>]` (or `--audit-file <png> --rel-path <rel>` for scratch validation) -> MUST report **`AUDIT FAILURES (0)`**.
- Verify character height bounds (`height_audit_range`), block parity (`export_blocks`), `semi_alpha == 0`, `outer_pale == 0`, subset/exception limits, category outline gaps, and walkable tile color/variance bounds — **all parameterized by the target profile**.
- Inspect generated QA contact sheets & animated GIFs via `read_file` to catch limb pops, head drift, or stray pixels.

### 6.2 Layer 2 — Scene & Screenshot Visual QA (`pixelcore`)
Run on map PNGs or Godot in-game screenshots (`tools/capture_*_screenshots.gd` or `godot-ai` `editor_screenshot`):
```sh
node ~/.agents/skills/pixelcore/scripts/refkit.mjs info <img.png>
node ~/.agents/skills/pixelcore/scripts/look.mjs <img.png> [--ref <approved_shuangqiao_ref.png>]
```
Check orphan 1px speckle (`isolated <= 2.5%`), un-textured large blocks (`largestFlat` / `flat` / `dead8`), value planes (`planeDark`/`Mid`/`Light`), local contrast, and figure-vs-ground separation.

### 6.3 Closed-Loop Failure Feedback & Continuous Pipeline Evolution
If **either Layer 1 (6.1) or Layer 2 (6.2) fails**, do NOT ship the asset. Route feedback back to the responsible upstream stage, fix **both** the asset and the pipeline itself, and re-run 6.1 + 6.2 + Stage 7 until clean:

| QA Diagnostic Failure | Upstream Stage | Asset Fix | Pipeline Co-Optimization (Required) |
| :--- | :--- | :--- | :--- |
| `isolated > 2.5%` (excess 1px noise speckles) | Stage 4 / Stage 3 | Re-quantize with tighter despeckle / `palette_merge_dist` or cleaner noise-free prompt | Improve speckle filtering or thresholds in `tools/perfect_pixel.py` / `build_low_contrast_tiles.py` and prompt templates |
| `largestFlat` / `flat` / `dead8` fail (un-textured flat slab) | Stage 3 / Stage 4 | Break oversized solid region with subtle multi-tone texture within profile's `walkable_tiles.target_luma_std_range` | Upgrade procedural texture/tile builders (`build_low_contrast_tiles.py` / `process_ai_assets.py`) |
| `outer_pale > 0`, `semi_alpha > 0`, or outline gaps | Stage 4 / Stage 7 | Re-run `purify_outer_fringe` + `seal_missing_outline` per profile's outline rule, touch up 1:1 specks if needed | Harden fringe/outline sealing edge guards in `tools/perfect_pixel.py` |
| Palette violations (`unregistered > 0` or `colors > cap`) | Stage 2 / Stage 4 | Re-snap to active profile palette subset (or justify & register within `max_exceptions_per_asset`) | Fix palette resolution or subset cap enforcement in `pixel_profile.py` / processor scripts |
| Height/proportion drift, choppy gait, or wrong facing | Stage 3 / Stage 5 | Adjust guide stride/landmarks (or prototype via `pixelcore/character.js`), regenerate failing strip, re-run head-lock | Improve landmark math in `build_character_pipeline.py` / `process_ai_npc.py` and log pitfall |
| Poor figure-ground contrast, value imbalance, or shader break | Stage 0 / Godot Shader | Adjust profile tile `luma_std_max` / value separation or tune Godot `.gdshader` referencing `pixelcore` `style.md` & `light.md` | Codify updated value/shader defaults in `data/pixel_profiles/<id>.json`, `docs/pixel_spec.md`, & `assets/shaders/` |

- **Iterate Until Clean**: Loop back through 6.1 + 6.2 + Stage 7 after every fix until all gates pass.
- **Dual-Fix Discipline**: Every systemic fix MUST improve the pipeline (`perfect_pixel.py`, `pixel_profile.py`, `build_character_pipeline.py`, prompts, or profile JSON) and be logged in `references/palette_and_prompts.md §5`.
- **Subject-Aware Band Calibration & Escalation Cap**: Pass `--ref <approved_shuangqiao_screenshot.png>` to `look.mjs` for scene evaluation; pause and ask the user if the same defect persists after **3 consecutive optimization rounds** or requires changing `active.json` / profile palette / `docs/pixel_spec.md`.

---

## Stage 7 — Local Pixel Editor QA & Godot Test Gate

1. Launch/use `tools/pixel_sprite_editor.py [--profile <id>]` (`tools/pixel_sprite_editor.html`) on `http://127.0.0.1:8767/` for 1:1 pixel touch-up, white-fringe cleaning, and interactive frame editing.
   - **Cache warning**: Always press `Cmd+R` after script rebuilds so an open browser tab does not overwrite updated PNGs with stale canvas state.
2. Re-import in Godot and run the full profile-aware test suite (`EA-07`～`EA-10` read `PixelProfile.load_active()`):
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import
   ./tools/run_tests.sh
   ```
   Verify `ALL <N> TEST SUITE(S) PASSED` (zero runtime/script errors or `ObjectDB instances leaked`).
