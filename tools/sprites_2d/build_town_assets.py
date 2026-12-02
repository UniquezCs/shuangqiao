#!/usr/bin/env python3
"""Process generated 2D town ground, buildings, bridge, willow, props & NPC strips into crisp transparent Godot assets."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import binary_dilation, binary_fill_holes, label

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ART_DIR = Path("/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf")
TOWN_DIR = ROOT / "assets/sprites_2d/town"
NPCS_DIR = ROOT / "assets/sprites_2d/npcs"
ART_REVIEW_DIR = ART_DIR / "sprites_2d_review"

TARGET_FRAME = 256
FOOT_BASELINE_Y = 240
NPC_IDLE_FPS = 4.5


def _matte(img: Image.Image, punch_gray_holes: bool = False, min_island_ratio: float = 0.002) -> Image.Image:
    """Clean 4-connected flood-fill alpha matting + anti-halo de-fringing."""
    arr = np.array(img.convert("RGB"), dtype=np.float32)
    h, w, _ = arr.shape

    corners = np.concatenate(
        [
            arr[:20, :20].reshape(-1, 3),
            arr[:20, -20:].reshape(-1, 3),
            arr[-20:, :20].reshape(-1, 3),
            arr[-20:, -20:].reshape(-1, 3),
        ],
        axis=0,
    )
    bg = np.median(corners, axis=0)
    dist = np.linalg.norm(arr - bg, axis=2)
    chroma = arr.max(axis=2) - arr.min(axis=2)
    bg_cand = (dist < 16.0) & (chroma < 18.0)

    ext_bg = np.zeros((h, w), dtype=bool)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bg_cand[y, x] and not ext_bg[y, x]:
                ext_bg[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if bg_cand[y, x] and not ext_bg[y, x]:
                ext_bg[y, x] = True
                q.append((y, x))

    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and not ext_bg[ny, nx] and bg_cand[ny, nx]:
                ext_bg[ny, nx] = True
                q.append((ny, nx))

    fg = binary_fill_holes(~ext_bg)
    if punch_gray_holes:
        # Punch enclosed neutral-gray background holes (e.g. bicycle wheels/frame, crate slats, willow leaf gaps)
        inner_gray = (dist < 14.0) & (chroma < 14.0)
        fg = fg & ~inner_gray

    labeled, n_comp = label(fg)
    min_area = max(32, int(h * w * min_island_ratio))
    keep = np.zeros_like(fg)
    for idx in range(1, n_comp + 1):
        comp = labeled == idx
        if comp.sum() >= min_area:
            keep |= comp
    fg = keep

    rim1 = fg & binary_dilation(~fg, structure=np.ones((3, 3), dtype=bool))
    rim2 = fg & binary_dilation(rim1, structure=np.ones((3, 3), dtype=bool))

    alpha = np.where(fg, 255.0, 0.0)
    rgb = arr.copy()

    bleed = rim1 & (dist < 60.0)
    a_est = np.clip((dist - 10.0) / 50.0, 0.18, 1.0)
    for c in range(3):
        unmixed = np.clip((arr[:, :, c] - (1.0 - a_est) * bg[c]) / np.maximum(a_est, 0.20), 0.0, 255.0)
        rgb[:, :, c] = np.where(bleed, unmixed, rgb[:, :, c])
    alpha = np.where(bleed, a_est * 255.0, alpha)

    bleed2 = rim2 & ~rim1 & (dist < 28.0) & (chroma < 14.0)
    alpha = np.where(bleed2, np.clip((dist - 8.0) / 22.0, 0.55, 1.0) * 255.0, alpha)

    rgba = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def _trim_and_resize(im: Image.Image, target_w: int | None = None, target_h: int | None = None) -> Image.Image:
    arr = np.array(im)
    ys, xs = np.where(arr[:, :, 3] > 20)
    cropped = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = cropped.size
    if target_w is not None:
        nw = target_w
        nh = max(1, int(round(ch * (target_w / cw))))
    elif target_h is not None:
        nh = target_h
        nw = max(1, int(round(cw * (target_h / ch))))
    else:
        return cropped
    return cropped.resize((nw, nh), Image.Resampling.LANCZOS)


def _split_4_by_valleys(rgba: Image.Image) -> list[Image.Image]:
    arr = np.array(rgba)
    fg = arr[:, :, 3] > 24
    h, w = fg.shape
    col_sum = fg.sum(axis=0)

    splits = [0]
    for slot in (1, 2, 3):
        lo = int(w * (slot / 4.0 - 0.10))
        hi = int(w * (slot / 4.0 + 0.10))
        sub = col_sum[lo:hi]
        min_val = int(sub.min())
        cands = np.where(sub == min_val)[0] + lo
        splits.append(int(np.median(cands)))
    splits.append(w)

    crops: list[Image.Image] = []
    for i in range(4):
        x0, x1 = splits[i], splits[i + 1]
        sub_fg = fg[:, x0:x1]
        ys, xs = np.where(sub_fg)
        assert len(ys) > 0, f"Empty horizontal slot {i}"
        crops.append(rgba.crop((x0 + int(xs.min()), int(ys.min()), x0 + int(xs.max()) + 1, int(ys.max()) + 1)))
    return crops


def _process_npc_strip(raw_path: Path, stand_h: int, out_sheet: Path, out_tres: Path, sheet_res_path: str) -> list[Image.Image]:
    stripped = _matte(Image.open(raw_path), punch_gray_holes=False, min_island_ratio=0.004)
    crops = _split_4_by_valleys(stripped)
    med_h = float(np.median([c.height for c in crops]))
    scale = stand_h / med_h

    sheet = Image.new("RGBA", (TARGET_FRAME * 4, TARGET_FRAME), (0, 0, 0, 0))
    frames: list[Image.Image] = []
    for idx, crop in enumerate(crops):
        nw = max(1, int(round(crop.width * scale)))
        nh = max(1, int(round(crop.height * scale)))
        resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)
        arr = np.array(resized)
        a_mask = arr[:, :, 3] > 40
        _, bxs = np.where(a_mask[int(nh * 0.35) : int(nh * 0.92), :])
        cx_local = float(np.mean(bxs)) if len(bxs) else nw * 0.5
        ys_all, _ = np.where(a_mask)
        y_foot_local = float(np.percentile(ys_all, 99.5)) if len(ys_all) else float(nh)

        dx = int(round(TARGET_FRAME * 0.5 - cx_local))
        dy = int(round(FOOT_BASELINE_Y - y_foot_local))

        canvas = Image.new("RGBA", (TARGET_FRAME, TARGET_FRAME), (0, 0, 0, 0))
        canvas.alpha_composite(resized, (dx, dy))
        sheet.alpha_composite(canvas, (idx * TARGET_FRAME, 0))
        frames.append(canvas)

    sheet.save(out_sheet)

    lines = [
        '[gd_resource type="SpriteFrames" load_steps=6 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_res_path}" id="1_sheet"]',
        "",
    ]
    sub_ids = []
    for c in range(4):
        sid = f"Atlas_idle_{c}"
        sub_ids.append(sid)
        lines += [
            f'[sub_resource type="AtlasTexture" id="{sid}"]',
            'atlas = ExtResource("1_sheet")',
            f"region = Rect2({c * TARGET_FRAME}, 0, {TARGET_FRAME}, {TARGET_FRAME})",
            "",
        ]
    frame_blocks = ", ".join(
        f'{{\n"duration": 1.0,\n"texture": SubResource("{sid}")\n}}' for sid in sub_ids
    )
    lines += [
        "[resource]",
        "animations = [{\n"
        f'"frames": [{frame_blocks}],\n'
        '"loop": true,\n'
        '"name": &"idle_down",\n'
        f'"speed": {NPC_IDLE_FPS:.1f}\n'
        "}]",
        "",
    ]
    out_tres.write_text("\n".join(lines), encoding="utf-8")
    return frames


def _build_qa_contact_sheet(items: list[tuple[str, Image.Image]], out_path: Path) -> None:
    cols = 4
    rows = (len(items) + cols - 1) // cols
    cell_w, cell_h, pad = 340, 290, 14
    W = pad + cols * (cell_w + pad)
    H = 38 + pad + rows * (cell_h + pad)
    sheet = Image.new("RGBA", (W, H), (235, 232, 224, 255))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 15)
    except Exception:
        font = ImageFont.load_default()
    draw.text((pad, 10), "2D Town Props, Buildings, Bridge, Willow & NPCs Cutout QA (Warm Paper | Dark Slate)", fill=(44, 34, 30, 255), font=font)

    for idx, (label_txt, im) in enumerate(items):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = 38 + pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w // 2, y0 + cell_h], fill=(245, 239, 230, 255))
        draw.rectangle([x0 + cell_w // 2, y0, x0 + cell_w, y0 + cell_h], fill=(38, 42, 48, 255))

        max_w, max_h = cell_w - 20, cell_h - 36
        scale = min(max_w / im.width, max_h / im.height, 1.0)
        nw, nh = max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale)))
        thumb = im.resize((nw, nh), Image.Resampling.LANCZOS)
        sheet.alpha_composite(thumb, (x0 + (cell_w - nw) // 2, y0 + 28 + (max_h - nh) // 2))
        draw.rectangle([x0 + 4, y0 + 4, x0 + 215, y0 + 24], fill=(255, 255, 255, 220))
        draw.text((x0 + 8, y0 + 6), f"{label_txt} ({im.width}x{im.height})", fill=(40, 32, 28, 255), font=font)

    sheet.convert("RGB").save(out_path)


def main() -> None:
    TOWN_DIR.mkdir(parents=True, exist_ok=True)
    NPCS_DIR.mkdir(parents=True, exist_ok=True)
    ART_REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    # 1. Ground & canal base resized to 2240x1260
    ground = Image.open(ART_DIR / "town_ground_canal_base_map_v3_1796196131195.jpg").convert("RGBA")
    ground_2k = ground.resize((2240, 1260), Image.Resampling.LANCZOS)
    ground_2k.save(TOWN_DIR / "town_ground_base.png")

    # 2. Buildings & bridge & willow
    coop = _trim_and_resize(_matte(Image.open(ART_DIR / "supply_coop_shuangqiao_1796196090989.jpg")), target_w=520)
    coop.save(TOWN_DIR / "bldg_supply_coop.png")

    grocery = _trim_and_resize(_matte(Image.open(ART_DIR / "grocery_shop_2d_rpg_v2_1796196104103.jpg")), target_w=470)
    grocery.save(TOWN_DIR / "bldg_grocery_shop.png")

    lottery = _trim_and_resize(_matte(Image.open(ART_DIR / "lottery_kiosk_2d_rpg_front_1796196126510.jpg")), target_w=410)
    lottery.save(TOWN_DIR / "bldg_lottery_kiosk.png")

    bridge = _trim_and_resize(_matte(Image.open(ART_DIR / "stone_arch_bridge_vertical_isolated_1796196086507.jpg")), target_h=330)
    bridge.save(TOWN_DIR / "prop_stone_bridge.png")

    willow = _trim_and_resize(_matte(Image.open(ART_DIR / "weeping_willow_isolated_v2_1796196389505.jpg"), punch_gray_holes=True), target_h=340)
    willow.save(TOWN_DIR / "prop_willow_tree.png")

    # 3. 4-item street props strip split cleanly by vertical valleys
    # Split first by matte flood-fill, then apply punch_gray_holes selectively to bicycle & crate+basket
    props_raw = Image.open(ART_DIR / "shuangqiao_street_props_row_v3_1796196344306.jpg").convert("RGB")
    props_base_matte = _matte(props_raw, punch_gray_holes=False)
    arr_m = np.array(props_base_matte)
    fg = arr_m[:, :, 3] > 24
    col_sum = fg.sum(axis=0)
    w = fg.shape[1]
    splits = [0]
    for frac in (0.28, 0.56, 0.77):
        lo, hi = int(w * (frac - 0.08)), int(w * (frac + 0.08))
        sub = col_sum[lo:hi]
        cands = np.where(sub == int(sub.min()))[0] + lo
        splits.append(int(np.median(cands)))
    splits.append(w)

    cart_im = _trim_and_resize(_matte(props_raw.crop((splits[0], 0, splits[1], props_raw.height)), punch_gray_holes=False), target_w=175)
    cart_im.save(TOWN_DIR / "prop_fruit_pushcart.png")

    bike_im = _trim_and_resize(_matte(props_raw.crop((splits[1], 0, splits[2], props_raw.height)), punch_gray_holes=True), target_w=135)
    bike_im.save(TOWN_DIR / "prop_vintage_bicycle.png")

    lamp_im = _trim_and_resize(_matte(props_raw.crop((splits[2], 0, splits[3], props_raw.height)), punch_gray_holes=False), target_h=225)
    lamp_im.save(TOWN_DIR / "prop_streetlamp.png")

    crate_im = _trim_and_resize(_matte(props_raw.crop((splits[3], 0, splits[4], props_raw.height)), punch_gray_holes=True), target_w=125)
    crate_im.save(TOWN_DIR / "prop_crate_basket.png")

    # 4. NPCs normalized proportionally to protagonist (208px)
    grandma_frames = _process_npc_strip(
        ART_DIR / "grandma_idle_sheet_v2_1796196293791.jpg",
        stand_h=195,
        out_sheet=NPCS_DIR / "grandma_idle_sheet.png",
        out_tres=NPCS_DIR / "grandma_sprite_frames.tres",
        sheet_res_path="res://assets/sprites_2d/npcs/grandma_idle_sheet.png",
    )
    student_frames = _process_npc_strip(
        ART_DIR / "student_idle_front_sheet_v2_1796196309160.jpg",
        stand_h=182,
        out_sheet=NPCS_DIR / "student_idle_sheet.png",
        out_tres=NPCS_DIR / "student_sprite_frames.tres",
        sheet_res_path="res://assets/sprites_2d/npcs/student_idle_sheet.png",
    )

    # 5. QA contact sheet
    qa_items = [
        ("bldg_supply_coop", coop),
        ("bldg_grocery_shop", grocery),
        ("bldg_lottery_kiosk", lottery),
        ("prop_stone_bridge", bridge),
        ("prop_willow_tree", willow),
        ("prop_fruit_pushcart", cart_im),
        ("prop_vintage_bicycle", bike_im),
        ("prop_streetlamp", lamp_im),
        ("prop_crate_basket", crate_im),
        ("grandma_idle_0", grandma_frames[0]),
        ("grandma_idle_1", grandma_frames[1]),
        ("student_idle_0", student_frames[0]),
        ("student_idle_1", student_frames[1]),
        ("town_ground_base", ground_2k),
    ]
    _build_qa_contact_sheet(qa_items, ART_REVIEW_DIR / "town_assets_contact_sheet.png")
    print(json.dumps({k: list(v.size) for k, v in qa_items}, indent=2))


if __name__ == "__main__":
    main()
