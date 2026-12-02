#!/usr/bin/env python3
"""Process hand-painted 2D protagonist sprites into a 5x4 sheet (Col 0=Flat Idle, Cols 1-4=Walk @ 5.2 FPS), GIF & Godot SpriteFrames."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFont, ImageOps
from scipy.ndimage import binary_dilation, binary_fill_holes, binary_opening, label

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ORTHO_REF = ROOT / "assets/concept_3d/orthographic/09_char_player_ortho.jpg"
SPRITE_DIR = ROOT / "assets/sprites_2d/player"
RAW_DIR = SPRITE_DIR / "raw"
FRAMES_DIR = SPRITE_DIR / "frames"
ART_REVIEW_DIR = Path(
    "/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf/sprites_2d_review"
)

TARGET_FRAME = 256
TARGET_STAND_H = 208
FOOT_BASELINE_Y = 240
WALK_FPS = 5.2


def _clean_matting(img: Image.Image, strip_guides: bool = False) -> Image.Image:
    """4-connected border flood-fill alpha matting + optional guide-line sandwich removal + edge de-fringing."""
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

    if strip_guides:
        raw_bg = dist < 16.0
        bg_above = np.zeros_like(raw_bg)
        bg_below = np.zeros_like(raw_bg)
        for d in (1, 2, 3, 4):
            bg_above[d:, :] |= raw_bg[:-d, :]
            bg_below[:-d, :] |= raw_bg[d:, :]
        non_bg = dist >= 16.0
        guide_h = non_bg & bg_above & bg_below
        bg_cand = (~non_bg) | guide_h
    else:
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
    if strip_guides:
        core = binary_opening(fg, structure=np.ones((5, 1), dtype=bool))
        fg = (fg & binary_dilation(core, structure=np.ones((5, 3), dtype=bool))) | core

    labeled, n_comp = label(fg)
    min_area = int(h * w * 0.004)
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

    bleed = rim1 & (dist < 62.0)
    a_est = np.clip((dist - 10.0) / 52.0, 0.18, 1.0)
    for c in range(3):
        unmixed = np.clip((arr[:, :, c] - (1.0 - a_est) * bg[c]) / np.maximum(a_est, 0.20), 0.0, 255.0)
        rgb[:, :, c] = np.where(bleed, unmixed, rgb[:, :, c])
    alpha = np.where(bleed, a_est * 255.0, alpha)

    bleed2 = rim2 & ~rim1 & (dist < 28.0) & (chroma < 14.0)
    alpha = np.where(bleed2, np.clip((dist - 8.0) / 22.0, 0.55, 1.0) * 255.0, alpha)

    rgba = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def _extract_side_idle_from_ortho() -> Image.Image:
    """Extract pure flat-footed left-facing standing pose from middle SIDE panel of 09_char_player_ortho.jpg."""
    im = Image.open(ORTHO_REF).convert("RGB")
    w, h = im.size
    # Middle panel sits around 36%..64% horizontally, top 0%..90% (above text label)
    panel = im.crop((int(w * 0.36), 0, int(w * 0.64), int(h * 0.90)))
    matted = _clean_matting(panel, strip_guides=True)
    arr = np.array(matted)
    ys, xs = np.where(arr[:, :, 3] > 24)
    return matted.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))


def _split_4_frames(strip_rgba: Image.Image) -> list[Image.Image]:
    arr = np.array(strip_rgba)
    fg = arr[:, :, 3] > 24
    _, w = fg.shape
    col_sum = fg.sum(axis=0)

    splits = [0]
    for slot in (1, 2, 3):
        lo = int(w * (slot / 4.0 - 0.08))
        hi = int(w * (slot / 4.0 + 0.08))
        sub = col_sum[lo:hi]
        cands = np.where(sub == int(sub.min()))[0] + lo
        splits.append(int(np.median(cands)))
    splits.append(w)

    crops: list[Image.Image] = []
    for i in range(4):
        x0, x1 = splits[i], splits[i + 1]
        ys, xs = np.where(fg[:, x0:x1])
        assert len(ys) > 0, f"Empty frame slot {i}"
        crops.append(strip_rgba.crop((x0 + int(xs.min()), int(ys.min()), x0 + int(xs.max()) + 1, int(ys.max()) + 1)))
    return crops


def _align_crop(crop: Image.Image, scale: float) -> Image.Image:
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)

    arr = np.array(resized)
    a_mask = arr[:, :, 3] > 40
    body_band = a_mask[int(nh * 0.35) : int(nh * 0.92), :]
    _, bxs = np.where(body_band)
    cx_local = float(np.mean(bxs)) if len(bxs) else nw * 0.5
    ys_all, _ = np.where(a_mask)
    y_foot_local = float(np.percentile(ys_all, 99.5)) if len(ys_all) else float(nh)

    dx = int(round(TARGET_FRAME * 0.5 - cx_local))
    dy = int(round(FOOT_BASELINE_Y - y_foot_local))

    canvas = Image.new("RGBA", (TARGET_FRAME, TARGET_FRAME), (0, 0, 0, 0))
    canvas.alpha_composite(resized, (dx, dy))
    return canvas


def _make_contact_sheet(rows_5x4: dict[str, list[Image.Image]], out_path: Path) -> None:
    """Render 5 columns (Col 0=idle, Cols 1-4=walk_0..3) x 4 directions on split Warm Paper | Dark Slate cards."""
    cell_w, cell_h, pad = 256, 272, 12
    dirs = ["down", "left", "right", "up"]
    W = pad + 5 * (cell_w + pad)
    H = 34 + pad + 4 * (cell_h + pad)
    sheet = Image.new("RGBA", (W, H), (235, 232, 224, 255))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 15)
    except Exception:
        font = ImageFont.load_default()

    draw.text(
        (pad, 8),
        f"Protagonist 5x4 Sheet QA (Col 0: Flat Idle | Cols 1-4: Walk @ {WALK_FPS:.1f} FPS | Red: Anchor Baseline)",
        fill=(44, 34, 30, 255),
        font=font,
    )

    col_names = ["idle", "walk_0", "walk_1", "walk_2", "walk_3"]
    for r, dname in enumerate(dirs):
        for c in range(5):
            x0 = pad + c * (cell_w + pad)
            y0 = 34 + pad + r * (cell_h + pad)
            draw.rectangle([x0, y0, x0 + cell_w // 2, y0 + cell_h], fill=(245, 239, 230, 255))
            draw.rectangle([x0 + cell_w // 2, y0, x0 + cell_w, y0 + cell_h], fill=(38, 42, 48, 255))

            fr = rows_5x4[dname][c]
            sheet.alpha_composite(fr, (x0, y0 + 16))

            by = y0 + 16 + FOOT_BASELINE_Y
            cx = x0 + TARGET_FRAME // 2
            draw.line([(x0 + 24, by), (x0 + cell_w - 24, by)], fill=(220, 60, 60, 180), width=1)
            draw.line([(cx, by - 10), (cx, by + 10)], fill=(220, 60, 60, 180), width=1)
            draw.rectangle([x0 + 4, y0 + 2, x0 + 128, y0 + 20], fill=(255, 255, 255, 215))
            draw.text((x0 + 8, y0 + 3), f"{dname}_{col_names[c]}", fill=(40, 32, 28, 255), font=font)

    sheet.convert("RGB").save(out_path)


def _make_preview_gif(walk_by_dir: dict[str, list[Image.Image]], out_paths: list[Path]) -> None:
    tile = 272
    W, H = tile * 2, tile * 2 + 28
    dirs = [("down", "DOWN (Front)"), ("up", "UP (Back)"), ("left", "LEFT"), ("right", "RIGHT")]
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 16)
    except Exception:
        font = ImageFont.load_default()

    gif_frames: list[Image.Image] = []
    for f_idx in range(4):
        canvas = Image.new("RGBA", (W, H), (236, 228, 214, 255))
        draw = ImageDraw.Draw(canvas)
        draw.text((14, 6), f"1998 Shuangqiao Protagonist - Refined 2D Stroll ({WALK_FPS:.1f} FPS Loop)", fill=(44, 34, 30, 255), font=font)

        for idx, (dname, label_txt) in enumerate(dirs):
            col = idx % 2
            row = idx // 2
            ox = col * tile
            oy = 28 + row * tile
            draw.rectangle([ox + 8, oy + 8, ox + tile - 8, oy + tile - 8], fill=(219, 210, 194, 255), outline=(170, 158, 140, 255), width=2)
            draw.line([(ox + 16, oy + 236), (ox + tile - 16, oy + 236)], fill=(195, 185, 168, 255), width=2)
            sh_cx = ox + (tile - TARGET_FRAME) // 2 + TARGET_FRAME // 2
            sh_cy = oy + 8 + FOOT_BASELINE_Y - 4
            draw.ellipse([sh_cx - 40, sh_cy - 10, sh_cx + 40, sh_cy + 10], fill=(120, 108, 92, 95))

            fr = walk_by_dir[dname][f_idx]
            canvas.alpha_composite(fr, (ox + (tile - TARGET_FRAME) // 2, oy + 8))
            draw.text((ox + 16, oy + 14), label_txt, fill=(60, 48, 40, 255), font=font)

        gif_frames.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=256))

    duration_ms = int(round(1000.0 / WALK_FPS))
    for p in out_paths:
        p.parent.mkdir(parents=True, exist_ok=True)
        gif_frames[0].save(p, save_all=True, append_images=gif_frames[1:], duration=duration_ms, loop=0, disposal=2)


def _write_godot_sprite_frames(out_path: Path) -> None:
    """Write Godot 4 SpriteFrames .tres for the 5x4 sheet (Col 0 = flat idle, Cols 1..4 = walk)."""
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=22 format=3]',
        "",
        '[ext_resource type="Texture2D" path="res://assets/sprites_2d/player/player_walk_sheet.png" id="1_sheet"]',
        "",
    ]
    rows = [("down", 0), ("left", 1), ("right", 2), ("up", 3)]
    sub_ids: dict[tuple[str, int], str] = {}
    for dname, r in rows:
        for c in range(5):
            sid = f"Atlas_{dname}_{c}"
            sub_ids[(dname, c)] = sid
            lines += [
                f'[sub_resource type="AtlasTexture" id="{sid}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2({c * TARGET_FRAME}, {r * TARGET_FRAME}, {TARGET_FRAME}, {TARGET_FRAME})",
                "",
            ]

    anims = []
    for dname, _ in rows:
        anims.append(
            "{\n"
            f'"frames": [{{\n"duration": 1.0,\n"texture": SubResource("{sub_ids[(dname, 0)]}")\n}}],\n'
            '"loop": true,\n'
            f'"name": &"idle_{dname}",\n'
            '"speed": 1.0\n'
            "}"
        )
        frame_blocks = ", ".join(
            f'{{\n"duration": 1.0,\n"texture": SubResource("{sub_ids[(dname, c)]}")\n}}'
            for c in range(1, 5)
        )
        anims.append(
            "{\n"
            f'"frames": [{frame_blocks}],\n'
            '"loop": true,\n'
            f'"name": &"walk_{dname}",\n'
            f'"speed": {WALK_FPS:.1f}\n'
            "}"
        )

    lines += ["[resource]", "animations = [" + ", ".join(anims) + "]", ""]
    out_path.write_text("\n".join(lines), encoding="utf-8")


def main() -> None:
    FRAMES_DIR.mkdir(parents=True, exist_ok=True)
    ART_REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    raw_down = _split_4_frames(_clean_matting(Image.open(RAW_DIR / "walk_down_raw.png")))
    raw_up = _split_4_frames(_clean_matting(Image.open(RAW_DIR / "walk_up_raw.png")))
    raw_right = _split_4_frames(_clean_matting(Image.open(RAW_DIR / "walk_right_raw.png")))

    # Reorder down to [2, 1, 0, 3] for left-step first; replace raw_right[3] with raw_right[1]
    # so side walks rhythm cleanly (Contact_A -> Pass -> Contact_B -> Pass) with zero duplicate stride stutter.
    right_cycle = [raw_right[0], raw_right[1], raw_right[2], raw_right[1]]
    walk_crops = {
        "down": [raw_down[2], raw_down[1], raw_down[0], raw_down[3]],
        "up": raw_up,
        "right": right_cycle,
        "left": [ImageOps.mirror(fr) for fr in right_cycle],
    }

    # Dedicated flat-footed standing idle frames:
    # - left/right extracted directly from ortho SIDE panel (both feet 100% flat on floor)
    # - down/up from their calm upright flat-footed passing pose (frame 1)
    side_idle_crop = _extract_side_idle_from_ortho()
    idle_crops = {
        "down": walk_crops["down"][1],
        "up": walk_crops["up"][1],
        "left": side_idle_crop,
        "right": ImageOps.mirror(side_idle_crop),
    }

    rows_5x4: dict[str, list[Image.Image]] = {}
    walk_by_dir: dict[str, list[Image.Image]] = {}

    for dname in ["down", "left", "right", "up"]:
        med_walk_h = float(np.median([c.height for c in walk_crops[dname]]))
        walk_scale = TARGET_STAND_H / med_walk_h
        aligned_walk = [_align_crop(c, walk_scale) for c in walk_crops[dname]]

        idle_crop = idle_crops[dname]
        idle_scale = TARGET_STAND_H / float(idle_crop.height)
        aligned_idle = _align_crop(idle_crop, idle_scale)

        rows_5x4[dname] = [aligned_idle] + aligned_walk
        walk_by_dir[dname] = aligned_walk

        aligned_idle.save(FRAMES_DIR / f"idle_{dname}.png")
        for idx, fr in enumerate(aligned_walk):
            fr.save(FRAMES_DIR / f"walk_{dname}_{idx}.png")

    # Assemble 1280x1024 (5x4) master sheet: Col 0 = flat idle, Cols 1-4 = walk
    sheet = Image.new("RGBA", (TARGET_FRAME * 5, TARGET_FRAME * 4), (0, 0, 0, 0))
    for r, dname in enumerate(["down", "left", "right", "up"]):
        for c in range(5):
            sheet.alpha_composite(rows_5x4[dname][c], (c * TARGET_FRAME, r * TARGET_FRAME))
    sheet_path = SPRITE_DIR / "player_walk_sheet.png"
    sheet.save(sheet_path)

    contact_ws = SPRITE_DIR / "player_walk_contact_sheet.png"
    contact_art = ART_REVIEW_DIR / "player_walk_contact_sheet.png"
    _make_contact_sheet(rows_5x4, contact_ws)
    _make_contact_sheet(rows_5x4, contact_art)

    gif_ws = SPRITE_DIR / "player_walk_preview.gif"
    gif_art = ART_REVIEW_DIR / "player_walk_preview.gif"
    _make_preview_gif(walk_by_dir, [gif_ws, gif_art])

    tres_path = SPRITE_DIR / "player_sprite_frames.tres"
    _write_godot_sprite_frames(tres_path)

    print(
        json.dumps(
            {
                "frame_size": [TARGET_FRAME, TARGET_FRAME],
                "sheet_size": [TARGET_FRAME * 5, TARGET_FRAME * 4],
                "walk_fps": WALK_FPS,
                "cols": ["idle", "walk_0", "walk_1", "walk_2", "walk_3"],
                "rows": ["down", "left", "right", "up"],
            },
            indent=2,
        )
    )


if __name__ == "__main__":
    main()
