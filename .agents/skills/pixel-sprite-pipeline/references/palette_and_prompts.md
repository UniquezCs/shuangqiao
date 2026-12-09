# Palette, Landmarks, Prompts & Common Pitfalls

## 1. Global 32-Color Protagonist Palette (`PALETTE_32`)

Defined in `tools/build_player_scheme_a.py` (`snap_to_palette()` CIE-Lab quantization):

### Core Character (`PALETTE_24` — `Idle`, `Walk`, `Run`)
- **Outlines & Hair (`6`)**: `#040406`, `#14151B`, `#202328`, `#32353C`, `#444B56`, `#F2ECE4` (eye white)
- **Skin & Stubble (`7`)**: `#2C1610`, `#5C382C`, `#88513D`, `#B07C63`, `#C68964`, `#DA9F6C`, `#E9AD76`
- **Navy Jacket (`4`)**: `#222A3E`, `#2D3B55`, `#3F5064`, `#54667B`
- **Undershirt / Cuffs / Highlights (`4`)**: `#586675`, `#727F8B`, `#5E5B56`, `#877F6D`
- **Trousers & Boots (`3`)**: `#333338`, `#4B4B4D`, `#62656A`

### Farming Tool / Prop / Water Slots (`PALETTE_TOOLS_8` — added for `Sit`, `Till`, `Water`, `Harvest`)
- **Wood Stool / Hoe & Sickle Handles (`2`)**: `#664024`, `#946036`
- **Iron Hoe / Sickle Blades (`2`)**: `#626C78`, `#949EA8`
- **Galvanized Tin Watering Can (`2`)**: `#7E8C99`, `#B4C0CC`
- **Water Droplets (`2`)**: `#2CA6DC`, `#6BE0FF`

---

## 2. Canonical Grid & Landmark Constants (`256×256` PNG cell = `64×64` art px)

- Scale ratio: `1 art px = 4×4 PNG px` (`UPSCALE = 4`, `NEAREST`).
- Standing height target: `TARGET_ART_H = 55.0` art px (`y = 5..60`), heels at `FOOT_ART_Y = 60` (`G_FOOT_Y = 240.0`).
- Guide proportions:
  - `G_HEAD_TOP_Y = 24.0` (`y = 6`)
  - `G_CHIN_Y = 104.0` (`y = 26`)
  - `G_WAIST_Y = 160.0` (`y = 40`)
  - `G_HEAD_RX = 44.0` (22 art px width), `G_TORSO_FB_W = 68.0`, `G_TORSO_SIDE_W = 48.0`

---

## 3. Prompting Rules for `image-generator`

Every subagent generation call must:
1. Pass **two** reference images (for action strips):
   - Identity reference: `scratch/ref_v3_master_3view.png` (exact approved 3-view turnaround).
   - Pose & layout reference: `scratch/guide_v3_<action>_<dir>.png`.
2. Explicitly specify:
   - Exact layout (`1×3` horizontal row for `Sit`, `1×6` horizontal row for 6f actions) with zero grid lines, boxes, text labels, or drop shadows.
   - Flat `#FFF8EA` light cream background.
   - Crisp pixel-art blocks matching the identity reference (`Chen Ming`: tousled black spiky hair, gentle tired eyes, light stubble, open-collar dark navy work jacket, muted grey tee, dark grey trousers, black boots) without gradients or anti-aliasing.
   - Direction-locked poses (`Down` facing viewer, `Right` strict side profile facing right, `Up` strict back view) and clear prop silhouettes (`wood+iron hoe`, `galvanized tin watering can with cyan water droplets on F3–F4`, `wood-handle curved iron sickle`, `rustic wooden stool` for `Sit`).

---

## 4. Common Pitfalls & Exact Fixes

1. **F4–F6 torso-head separation in Front/Back Walk**: Flipping `y >= 27` blindly around canvas `x = 31.5` shifts an off-center torso by `~2px`. Fix in `_symmetrize_fb_walk` by re-centering the flipped lower body onto `src_tcx`.
2. **Stiff frozen head vs. excessive horizontal wobble in `Walk Down`**: Whole-head `±1px` `sway_dx` can look too strong at 9 fps; keep face/eyes/chin centered on the collar with `1px` stride dip (`bob_dy = [1,0,0,1,0,0]`) and apply `±1px` sway only to the upper hair crown (`crown_sway_dx_seq` above `idle_y_top + 10`).
3. **Overhead-tool period inflation in `Till` / `Harvest`**: Mid-swing frames raise the hoe/sickle high above the head, biasing median raw height upward and shrinking the character. Pass `period_frame_indices=[0, 5]` and `height_percentile=40.0` in `_slice_v3_strip`, and set `anchor_to_collar=True, preserve_tool_pixels=True` in `_lock_head_from_idle`.
4. **Pale outline fringe halos**: Cream/anti-aliased pixels on silhouette edges are caught by `purify_outer_fringe` in `tools/perfect_pixel.py` (using `~near_skin` & `chroma <= 34.0` so eyes/face skin remain untouched), achieving `outer_pale = 0`.
5. **Browser editor stale overwrite**: An open tab on `tools/pixel_sprite_editor.html` (`http://127.0.0.1:8767/`) holds pre-rebuild PNG bytes in memory; always run `--v3-build-*` per batch without touching unrelated sheets and remind the user to press `Cmd+R`.
6. **Abrupt arm/leg pops in generated `Walk` / `Run` strips**: If the mannequin pose guide uses tiny arm angles (`±0.22`) or same-tone blue sleeves without outlines, or lacks swing-phase knee bending (`sin`), the AI cannot separate the arms from the torso and produces choppy limbs. Fix at source in `generate_v3_prep_assets()` with `C_LIMB_OUTLINE` + high-contrast `C_FRONT_ARM`/`C_BACK_ARM` + smooth `cos(2π·k/6)` & `max(0, ±sin(2π·k/6))` gait curves, and preview `m1b_v3_guides_anim.gif` before regenerating sprites.

---

## 5. Decoupled Profile System, Cross-References & Pipeline Evolution Log

- **Declarative Profiles**:
  - Active selector: [data/pixel_profiles/active.json](../../../../data/pixel_profiles/active.json)
  - `scheme_a_64` (`64×64`, `4×`/`2×`, `zoom=1.0`, 64 colors): [scheme_a_64.json](../../../../data/pixel_profiles/scheme_a_64.json) -> [palette_master_64.json](../../../../data/palette_master_64.json)
  - `chibi_32` (`32×32`, `1×` native, `zoom=4.0`, 48 colors, layered outlines): [chibi_32.json](../../../../data/pixel_profiles/chibi_32.json) -> [jiangnan_chibi_48.json](../../../../data/palettes/jiangnan_chibi_48.json)
- **Master Spec**: [docs/pixel_spec.md](../../../../docs/pixel_spec.md)
- **Profile Loaders & Audits**: [pixel_profile.py](../../../../tools/art/pixel_profile.py), [audit_pixel_assets.py](../../../../tools/art/audit_pixel_assets.py), [build_character_pipeline.py](../../../../tools/art/build_character_pipeline.py), [pixel_profile.gd](../../../../src/core/pixel_profile.gd)
- **Non-Character & Tile Processors**: [tools/art/process_ai_npc.py](../../../../tools/art/process_ai_npc.py), [tools/art/process_ai_assets.py](../../../../tools/art/process_ai_assets.py), [tools/art/build_low_contrast_tiles.py](../../../../tools/art/build_low_contrast_tiles.py)
- **Auxiliary Visual QA & Engineering References (`pixelcore`)**: `~/.agents/skills/pixelcore/scripts/look.mjs`, `~/.agents/skills/pixelcore/scripts/refkit.mjs`, and `~/.agents/skills/pixelcore/references/{style,characters,light,sound,checks}.md`

### Pipeline Evolution Log Template
Whenever Stage 6 QA feedback uncovers a systemic defect, append an entry here alongside the tool/spec fix:
- `YYYY-MM-DD | <Asset / Metric Failed> | <Root Cause> | <Pipeline Upgrade Made (Script / Prompt / Profile / Spec)> | <Verified After Metric>`
- `2026-12-08 | Architecture Decoupling | Pipeline constants (64x64, 55px, 64 colors, luma<=45, tile std<=15) were hardcoded across Python/GDScript/docs | Added data/pixel_profiles/ + jiangnan_chibi_48.json + pixel_profile.py/gd + generic build_character_pipeline.py + chibi_32 profile | 201 PNGs pass scheme_a_64 + V3 chibi_32 E2E verified`
- `2026-12-08 | chibi_32 walk_sheet outer_pale=22->28 | remove_bg_clean(hole_tol=26.0) and purify_outer_fringe(preserve_interior=False) trapped_cream stripped opaque interior white tee (#FFFFFF, dist=22.1 from #FFF8EA) leaving chest transparency touching #CDCDD2 | Set hole_tol=8.0 AND preserve_interior=True in tools/art/build_character_pipeline.py so exterior cream fringe strips while interior white garments stay solid | outer_pale=0, semi=0, colors=16/16, AUDIT FAILURES (0)`
- `2026-12-08 | chibi_32 3-view aesthetics + macro_grid + strip face_weight | Round 1 smooth guide misled AI to elongated egg-head (`head_h=16 > head_w=15`) & washed beige; Round 2 hit 2x harmonic aliasing; Round 3 `17.2px` macro-grid (`17x33`) triggered sub-harmonic `8.6px` eye-smearing & `purify_outer_fringe` ate white rubber soles before sealing; `snap_to_master_subset` centered `face_weight` only on strip middle & omitted `#141010` dark protect | Quantized guides (`_pixelate_guide_to_art_grid`), refined `chibi_32.json` rounded Q-chibi landmarks (`head_w=16, chin_y=14.5, target_art_h=29`), used clean `style_ref_probe_3view.png` (90s indigo jacket + white cuffs/tee), fixed strip per-cell `face_weight` + `#141010` dark protect in `tools/perfect_pixel.py`, added intra-cell homogeneity `macro_grid` mode + `skip_fringe -> _prune_outer_1px_spurs -> seal_missing_outline -> _trim_rows_seam` + `_clean_back_collar_white_speck` in `tools/art/build_character_pipeline.py` | V3 chibi_32 3-view (`h=[30,30,30]`, `colors=16/16`, `semi=0`, `outer_pale=0`, `outline_gaps=0`, `isolated=1.87%`, `AUDIT FAILURES (0)`)`
- `2026-12-08 | chibi_32 walk_sheet head-lock + _find_latest_raw | _find_latest_raw prioritized *_1*.jpg over retry *_v3_*.jpg (picking chopped F3 attempt 1); _lock_head_profile's ys_body check left ghost cheek pixels above collar and unclamped neck dx shifted head on arm swing | Unified `_quantize_cells_adaptive` for strips+3view, fixed `_find_latest_raw` to sort by `(timestamp, mtime)` regardless of `_vN_`, clamped neck `dx` & cleanly erased `[:head_y_max+1+dy]` in `_lock_head_profile`, added `outline_gaps` audit + `walk_on_tile_4x.gif` + `walk_frame_on_tile.png` | chibi_32 walk_sheet `224x128` (`h=[29..30]`, `colors=16/16`, `semi=0`, `outer_pale=0`, `outline_gaps=0`, `isolated=1.93%`, `AUDIT FAILURES (0)`)`

