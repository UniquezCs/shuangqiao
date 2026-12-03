---
name: pixel-sprite-pipeline
description: >-
  End-to-end 2D pixel-art character sprite sheet production workflow for Shuangqiao / Godot 2D:
  clean 3-view turnaround master, fixed 24/32-color palette locking, pose-guide generation,
  perfect-pixel grid quantization, fringe purification, Option A Master Head-Lock, automated
  proportion audits, local pixel-editor QA, and Godot re-import verification.
---

# Pixel Sprite Pipeline (2D Character Sheets from Scratch)

Follow this 7-stage pipeline whenever creating a new pixel-art character or rebuilding animation sheets (`Idle`, `Walk`, `Run`, `Sit`, `Till`, `Water`, `Harvest`, etc.) in `shuangqiao`.

Detailed hex tables, landmark constants, prompt templates, and pitfalls live in [references/palette_and_prompts.md](./references/palette_and_prompts.md).

---

## Stage 1 — Master 3-View Turnaround & Visual Sign-Off

1. Generate a clean **3-view turnaround sheet** (`Front / Down | Side-Right | Back / Up`) on a flat solid cream background `#FFF8EA`, strictly using `1 art pixel = 4×4 PNG pixels` (`256×256` cell slots mapping to a `64×64` art grid).
2. Lock target standing height to `TARGET_ART_H = 55.0` art pixels with heels anchored at `foot_y = 60` (`y = 5..60`).
3. **Gate**: Show the 3-view turnaround (and clean quantized preview on real game tiles) to the user and get explicit approval before generating any action strips. Never change character silhouette, hair style, outfit, or facial expression mid-pipeline.

---

## Stage 2 — Deterministic Palette Budget

1. Lock every character sheet to a strict fixed palette using CIE-Lab perceptual nearest-color projection (`snap_to_palette()` in `tools/perfect_pixel.py`):
   - **Core character (`PALETTE_24`)**: `24` colors covering outlines/hair, skin/stubble, navy work jacket, grey undershirt/trousers, and boots. Used for `Idle`, `Walk`, `Run`.
   - **Prop / tool / water slots (`PALETTE_TOOLS_8`)**: `8` extra colors (warm wood handles, iron blades, tin watering can, cyan water droplets) added on top (`PALETTE_32 = PALETTE_24 + PALETTE_TOOLS_8`) for `Sit`, `Till`, `Water`, `Harvest`.
2. Ensure all locomotion frames stay `<= 24` unique opaque colors and action frames stay `<= 32`.

---

## Stage 3 — Lean-Sturdy Mannequin Pose Guides & Reference-Locked Generation

1. Render crisp `256×256`-per-cell pose guide strips via `tools/build_player_scheme_a.py` (`--v3-prep` / `--v3-prep-actions`) together with the exact quantized reference image `scratch/ref_v3_master_3view.png` (`5×` nearest-neighbor composite of the 3 approved `Idle` views on `#FFF8EA`).
2. Generate **ONLY `Down`, `Right`, and `Up`** strips via `image-generator` (passing both `ref_v3_master_3view.png` and the corresponding `guide_v3_*.png`), arranged in a single horizontal row on flat `#FFF8EA`.
3. **Never generate `Left` separately**: always produce `Left` by horizontal mirroring `Right -> Left` in code so silhouette, scale, and palette match identically.

---

## Stage 4 — Perfect-Pixel Grid Quantization & Fringe Purification

Run every sliced strip through the deterministic pipeline in `tools/perfect_pixel.py` and `tools/build_player_scheme_a.py`:

1. `remove_bg_clean(..., tol=48.0, remove_interior_holes=True, hole_tol=26.0)` — strips cream backdrop without eroding enclosed white sclera.
2. `filter_cell_components(..., keep_largest_cc=True, keep_detached_near_dist=...)` — use `0` for locomotion, `44` for farming tools/water droplets.
3. `estimate_sheet_period(..., min_p=3.0, max_p=12.0, expected_art_h=...)`:
   - Uses a tight `±1.5%` height-prior window (`[0.985 * prior_p, 1.015 * prior_p]`).
   - Pass `period_frame_indices=[0, 5]` (resting/follow-through frames) for overhead-tool swings (`Till`, `Harvest`) so raised blades do not shrink scale.
   - Pass `expected_art_h=51.0` for seated poses (`Sit`).
4. `perfect_pixelize(..., forced_period=sp, palette_merge_dist=10.0)` + `purify_outer_fringe` (enforcing `outer_pale = 0`).
5. `align_frames_onionskin(..., canvas_art=64, foot_y=60, allow_nearest_resize=False)` — never rescale individual frames.
6. `_fill_enclosed_pinholes` followed by `snap_to_palette(..., palette)`.

---

## Stage 5 — Option A Master Head-Lock & Natural Motion

Avoid frame-to-frame facial drift and abrupt limb pops by locking both the head and swing kinematics deterministically (`tools/build_player_scheme_a.py`):

1. **Front/Back half-cycle symmetry (`_symmetrize_fb_walk`)**: For both `Walk` (`Down/Up`) and `Run` (`Down/Up`), select the cleanest half-cycle (`source_half=0` for `[F0..F2]`, `source_half=1` for `[F3..F5]`), compute the original torso center `src_tcx` (`y = 30..43`), and paste the flipped lower body with `shift_x = round(src_tcx - flipped_tcx)` so all 6 frames stay balanced and centered.
2. **Smooth sinusoidal side-arm synthesis (`_synthesize_smooth_side_arms` + cosine guides)**:
   - Drive side pose-guide angles with uniform cosine phase `cos(2π * k / N)`.
   - On `Walk Right` and `Run Right`, protect downward-connected trouser legs via BFS from `y >= 47`, strip leftover AI arm stubs/cuffs, restore clean navy jacket shading, and render 16-bit back-arm + torso + front-arm layers in painter's order synchronized against the leg stride before mirroring `Right -> Left`.
3. **Collar-centered head compositing (`_lock_head_from_idle`)**:
   - Compute `base_dx` from each frame's collar center (`frame_neck_cx - idle_neck_cx`) rather than hardcoding `dx = 0`.
   - Clamp `dy >= frame_collar_y - idle_collar_y` so the chin never floats above the collar.
   - For **`Walk Down`**, apply subtle `bob_dy_seq = [1, 0, 0, 1, 0, 0]` (`1px` stride dip on F1/F4) and `crown_sway_dx_seq = [-1, 0, 0, 1, 0, 0]` (`crown_cut_offset=10`, tilting only the upper hair crown while keeping eyes/mouth/chin centered on the collar).
   - For **tool actions (`Till`, `Water`, `Harvest`)**, pass `palette=PALETTE_32`, `anchor_to_collar=True`, and `preserve_tool_pixels=True` so overhead tool blades (`PALETTE_TOOLS_8`) are never erased or overwritten.

---

## Stage 6 — Automated Audits & Visual Contact Sheet QA

Before accepting any build, check all gates:

- `audit_strip_proportions`: locomotion heights in `[53, 57]`, median head width matches `master_hw ± 2px`, `outer_pale == 0`, and side locomotion strips print adjacent-frame arm-span delta `max_dspan` for arm-continuity verification.
- Color counts: `<= 24` (`Idle`/`Walk`/`Run`), `<= 32` (`Sit`/`Till`/`Water`/`Harvest`).
- Sheet geometry invariants:
  - `player_run_sheet.png` must be `1024×1024` (4 frames derived from cols `[0, 1, 3, 4]` of `player_run_6f_sheet.png`).
  - `player_sit_sheet.png` col 0 PNG height span `>= 190` px (`test_tier1_features` requirement).
- **Mandatory visual check**: inspect generated contact sheets (`m1b_v3_locomotion_contact.png`, `m1b_v3_actions_contact.png`, `m1b_v2_all_directions_audit.png`) directly via `read_file` to catch seam artifacts, tool clipping, or stray pixels.

---

## Stage 7 — Local Pixel Editor QA & Godot Test Gate

1. Launch/use `tools/pixel_sprite_editor.py` (`tools/pixel_sprite_editor.html`) on `http://127.0.0.1:8767/` for 1:1 pixel touch-up, white-fringe cleaning, and interactive frame swapping/reordering/copying.
   - **Cache warning**: Always instruct the user to press `Cmd+R` after script rebuilds so an open browser tab does not overwrite updated PNGs with stale canvas state.
   - **Partial-batch safety**: `--v3-build-locomotion` must never overwrite farming/sit sheets, and `--v3-build-actions` must never overwrite `player_walk_sheet.png` or `player_run*_sheet.png`.
2. Re-import in Godot and run the full test suite:
   ```bash
   /Applications/Godot.app/Contents/MacOS/Godot --headless --path /Users/zhangcong/project/shuangqiao --import
   ./tools/run_tests.sh
   ```
   Verify `ALL 9 TEST SUITE(S) PASSED` before committing updated sheets and build scripts.
