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
