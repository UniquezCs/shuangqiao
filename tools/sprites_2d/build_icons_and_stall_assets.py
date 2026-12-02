#!/usr/bin/env python3
"""Build crisp 2D produce icons, coarse-cloth ground blanket, and protagonist sitting sheet."""
from __future__ import annotations

import json
from collections import deque
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ART = Path("/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf")

SRC_ICONS = ART / "produce_icons_sheet_1796204194214.jpg"
SRC_BLANKET = ART / "street_stall_blanket_4x3_1796204199508.jpg"
SRC_SIT = ART / "player_sit_sheet_v2_1796204276295.jpg"

OUT_ITEMS = ROOT / "assets/sprites_2d/items"
OUT_BLANKET = ROOT / "assets/sprites_2d/town/prop_stall_blanket.png"
OUT_SIT_SHEET = ROOT / "assets/sprites_2d/player/player_sit_sheet.png"
OUT_PLAYER_TRES = ROOT / "assets/sprites_2d/player/player_sprite_frames.tres"
ITEMS_JSON = ROOT / "data/items.json"
OUT_REVIEW = ART / "sprites_2d_review/blanket_icons_sit_sheet.png"

PRODUCE_ORDER = [
    ["apple", "pear", "banana", "grape"],
    ["cabbage", "tomato", "cucumber", "potato"],
]

CELL = 256
FOOT_Y = 240
SIT_TARGET_H = 168


def flood_remove_bg(img: Image.Image, clear_lower_stool_pockets: bool = False) -> Image.Image:
    """Flood-fill remove flat #DCE0E3 background across the whole image + optional lower stool holes."""
    rgb = np.asarray(img.convert("RGB"), dtype=np.int16)
    h, w, _ = rgb.shape
    corners = np.concatenate([
        rgb[0:8, 0:8].reshape(-1, 3),
        rgb[0:8, w - 8:w].reshape(-1, 3),
        rgb[h - 8:h, 0:8].reshape(-1, 3),
        rgb[h - 8:h, w - 8:w].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(corners, axis=0)

    diff = np.linalg.norm(rgb.astype(np.float32) - bg_med[None, None, :], axis=2)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg_cand = (diff < 32.0) & (chroma < 24)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if is_bg_cand[0, x] and not visited[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_bg_cand[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    if clear_lower_stool_pockets:
        # Also punch out enclosed neutral-grey pockets between folding-stool X legs (lower half only)
        ys = np.arange(h)[:, None]
        lower_mask = ys > int(h * 0.56)
        pockets = lower_mask & (diff < 25.0) & (chroma < 20)
        visited |= pockets

    alpha = np.where(visited, 0.0, 255.0).astype(np.float32)
    soft = gaussian_filter(alpha, sigma=0.55)
    alpha = np.where(visited, np.minimum(alpha, soft * 0.35), np.where(soft < 250.0, soft, 255.0))
    out = np.dstack([rgb.clip(0, 255).astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def find_spans_1d(mask: np.ndarray, min_len: int = 12, merge_gap: int = 6) -> list[tuple[int, int]]:
    spans: list[tuple[int, int]] = []
    in_sp = False
    start = 0
    for i, val in enumerate(mask):
        if val and not in_sp:
            in_sp = True
            start = i
        elif not val and in_sp:
            in_sp = False
            spans.append((start, i))
    if in_sp:
        spans.append((start, len(mask)))
    merged: list[tuple[int, int]] = []
    for sp in spans:
        if merged and sp[0] - merged[-1][1] <= merge_gap:
            merged[-1] = (merged[-1][0], sp[1])
        else:
            merged.append(sp)
    return [sp for sp in merged if sp[1] - sp[0] >= min_len]


def clean_specks(rgba: Image.Image, min_pixels: int = 120) -> Image.Image:
    arr = np.asarray(rgba).copy()
    lbl, n = label(arr[:, :, 3] > 28)
    if n > 1:
        counts = np.bincount(lbl.ravel())
        keep = counts >= min_pixels
        keep[0] = False
        arr[~keep[lbl], 3] = 0
    return Image.fromarray(arr, "RGBA")


def tight_bbox(im: Image.Image) -> tuple[int, int, int, int]:
    arr = np.asarray(im)
    ys, xs = np.where(arr[:, :, 3] > 28)
    if len(xs) == 0:
        return (0, 0, im.width, im.height)
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def process_icons() -> dict[str, Image.Image]:
    OUT_ITEMS.mkdir(parents=True, exist_ok=True)
    rgba = flood_remove_bg(Image.open(SRC_ICONS))
    arr = np.asarray(rgba)
    alpha = arr[:, :, 3]

    row_spans = find_spans_1d((alpha > 28).any(axis=1), min_len=40, merge_gap=10)
    # Pick 2 largest row bands sorted top-to-bottom
    row_spans.sort(key=lambda sp: int((alpha[sp[0]:sp[1], :] > 28).sum()), reverse=True)
    row_spans = sorted(row_spans[:2], key=lambda sp: sp[0])
    if len(row_spans) != 2:
        raise RuntimeError(f"Expected 2 produce rows, got {row_spans}")

    saved: dict[str, Image.Image] = {}
    for r_idx, (y0, y1) in enumerate(row_spans):
        row_alpha = alpha[y0:y1, :]
        col_spans = find_spans_1d((row_alpha > 28).any(axis=0), min_len=30, merge_gap=8)
        col_spans.sort(key=lambda sp: int((row_alpha[:, sp[0]:sp[1]] > 28).sum()), reverse=True)
        col_spans = sorted(col_spans[:4], key=lambda sp: sp[0])
        if len(col_spans) != 4:
            raise RuntimeError(f"Expected 4 produce icons in row {r_idx}, got {col_spans}")

        for c_idx, (x0, x1) in enumerate(col_spans):
            item_id = PRODUCE_ORDER[r_idx][c_idx]
            crop = clean_specks(rgba.crop((x0, y0, x1, y1)), min_pixels=120)
            bx0, by0, bx1, by1 = tight_bbox(crop)
            tight = crop.crop((bx0, by0, bx1, by1))
            max_side = max(tight.width, tight.height)
            scale = 108.0 / float(max(1, max_side))
            nw = max(1, int(round(tight.width * scale)))
            nh = max(1, int(round(tight.height * scale)))
            resized = tight.resize((nw, nh), Image.Resampling.LANCZOS)
            icon = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
            icon.alpha_composite(resized, ((128 - nw) // 2, (128 - nh) // 2))
            out_path = OUT_ITEMS / f"{item_id}.png"
            icon.save(out_path)
            saved[item_id] = icon
            print(f"Saved icon {item_id}: {out_path}")

    # Wire new icons into data/items.json cleanly
    data = json.loads(ITEMS_JSON.read_text(encoding="utf-8"))
    for entry in data.get("items", []):
        iid = str(entry.get("id", ""))
        if iid in saved:
            entry["icon"] = f"res://assets/sprites_2d/items/{iid}.png"
    ITEMS_JSON.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print(f"Updated {ITEMS_JSON} with crisp produce icon paths")
    return saved


def process_blanket() -> Image.Image:
    rgba = clean_specks(flood_remove_bg(Image.open(SRC_BLANKET)), min_pixels=400)
    bx0, by0, bx1, by1 = tight_bbox(rgba)
    tight = rgba.crop((bx0, by0, bx1, by1))
    blanket = tight.resize((220, 142), Image.Resampling.LANCZOS)
    OUT_BLANKET.parent.mkdir(parents=True, exist_ok=True)
    blanket.save(OUT_BLANKET)
    print(f"Saved blanket prop: {OUT_BLANKET} ({blanket.size})")
    return blanket


def process_sit_sheet() -> list[Image.Image]:
    rgba = flood_remove_bg(Image.open(SRC_SIT), clear_lower_stool_pockets=True)
    arr = np.asarray(rgba)
    alpha = arr[:, :, 3]
    col_spans = find_spans_1d((alpha > 28).any(axis=0), min_len=40, merge_gap=8)
    scored = [(int((alpha[:, x0:x1] > 28).sum()), x0, x1) for x0, x1 in col_spans]
    scored.sort(key=lambda t: t[0], reverse=True)
    top3 = sorted(scored[:3], key=lambda t: t[1])
    if len(top3) != 3:
        raise RuntimeError(f"Expected 3 sitting poses, got {top3}")

    poses_raw = [clean_specks(rgba.crop((x0, 0, x1, rgba.height)), min_pixels=120) for _, x0, x1 in top3]
    # Use down pose height as uniform scale reference for all 3 poses
    dx0, dy0, dx1, dy1 = tight_bbox(poses_raw[0])
    scale = float(SIT_TARGET_H) / float(max(1, dy1 - dy0))

    def to_cell(im: Image.Image) -> Image.Image:
        tx0, ty0, tx1, ty1 = tight_bbox(im)
        tight = im.crop((tx0, ty0, tx1, ty1))
        nw = max(1, int(round(tight.width * scale)))
        nh = max(1, int(round(tight.height * scale)))
        res = tight.resize((nw, nh), Image.Resampling.LANCZOS)
        c = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
        c.alpha_composite(res, ((CELL - nw) // 2, max(4, FOOT_Y - nh)))
        return c

    sit_down = to_cell(poses_raw[0])
    sit_left = to_cell(poses_raw[1])
    sit_right = sit_left.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    sit_up = to_cell(poses_raw[2])

    sheet = Image.new("RGBA", (CELL * 4, CELL), (0, 0, 0, 0))
    cells = [sit_down, sit_left, sit_right, sit_up]
    for i, c in enumerate(cells):
        sheet.alpha_composite(c, (i * CELL, 0))
    sheet.save(OUT_SIT_SHEET)
    print(f"Saved sit sheet: {OUT_SIT_SHEET} ({sheet.size})")
    return cells


def update_player_sprite_frames() -> None:
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=27 format=3]',
        "",
        '[ext_resource type="Texture2D" path="res://assets/sprites_2d/player/player_walk_sheet.png" id="1_sheet"]',
        '[ext_resource type="Texture2D" path="res://assets/sprites_2d/player/player_sit_sheet.png" id="2_sit"]',
        "",
    ]
    for r, dname in enumerate(("down", "left", "right", "up")):
        for c in range(5):
            lines += [
                f'[sub_resource type="AtlasTexture" id="Atlas_{dname}_{c}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2({c * CELL}, {r * CELL}, {CELL}, {CELL})",
                "",
            ]
    for c, dname in enumerate(("down", "left", "right", "up")):
        lines += [
            f'[sub_resource type="AtlasTexture" id="Atlas_sit_{dname}"]',
            'atlas = ExtResource("2_sit")',
            f"region = Rect2({c * CELL}, 0, {CELL}, {CELL})",
            "",
        ]

    lines.append("[resource]")
    anims: list[str] = []
    for dname in ("down", "left", "right", "up"):
        anims.append(
            '{\n"frames": [{\n"duration": 1.0,\n"texture": SubResource("Atlas_%s_0")\n}],\n"loop": true,\n"name": &"idle_%s",\n"speed": 1.0\n}'
            % (dname, dname)
        )
        walk_frames = ", ".join(
            '{\n"duration": 1.0,\n"texture": SubResource("Atlas_%s_%d")\n}' % (dname, c)
            for c in range(1, 5)
        )
        anims.append(
            '{\n"frames": [%s],\n"loop": true,\n"name": &"walk_%s",\n"speed": 5.2\n}'
            % (walk_frames, dname)
        )
    for dname in ("down", "left", "right", "up"):
        anims.append(
            '{\n"frames": [{\n"duration": 1.0,\n"texture": SubResource("Atlas_sit_%s")\n}],\n"loop": true,\n"name": &"sit_%s",\n"speed": 1.0\n}'
            % (dname, dname)
        )

    lines.append("animations = [" + ", ".join(anims) + "]")
    OUT_PLAYER_TRES.write_text("\n".join(lines) + "\n", encoding="utf-8")
    print(f"Updated SpriteFrames: {OUT_PLAYER_TRES}")


def build_review_sheet(icons: dict[str, Image.Image], blanket: Image.Image, sit_cells: list[Image.Image]) -> None:
    OUT_REVIEW.parent.mkdir(parents=True, exist_ok=True)
    sheet = Image.new("RGBA", (1160, 740), (244, 238, 228, 255))
    draw = ImageDraw.Draw(sheet)

    # Row 1: 8 icons (top on cream cards, bottom preview on dark wood card)
    all_ids = PRODUCE_ORDER[0] + PRODUCE_ORDER[1]
    for i, iid in enumerate(all_ids):
        x0 = 40 + i * 136
        y0 = 32
        bg = (232, 224, 208, 255) if i < 4 else (64, 52, 44, 255)
        draw.rectangle([x0, y0, x0 + 124, y0 + 124], fill=bg, outline=(44, 34, 30, 255), width=2)
        sheet.alpha_composite(icons[iid].resize((112, 112), Image.Resampling.LANCZOS), (x0 + 6, y0 + 6))

    # Row 2 left: blanket prop on flagstone-like tone card
    bx, by = 40, 200
    draw.rectangle([bx, by, bx + 280, by + 200], fill=(176, 170, 158, 255), outline=(44, 34, 30, 255), width=2)
    sheet.alpha_composite(blanket, (bx + 30, by + 29))

    # Row 2 right: 4 sitting poses aligned to FOOT_Y
    sx, sy = 348, 200
    draw.rectangle([sx, sy, sx + 772, sy + 276], fill=(235, 228, 214, 255), outline=(44, 34, 30, 255), width=2)
    for i, cell in enumerate(sit_cells):
        cx = sx + 12 + i * 190
        sheet.alpha_composite(cell.resize((184, 184), Image.Resampling.LANCZOS), (cx, sy + 42))
    base_y = sy + 42 + int(round(FOOT_Y * (184.0 / 256.0)))
    draw.line([(sx + 8, base_y), (sx + 764, base_y)], fill=(184, 59, 42, 180), width=2)

    # Row 3: preview of blanket + multiple apples/pears sitting on top (220x142 scaled x2)
    px, py = 40, 496
    draw.rectangle([px, py, px + 460, py + 220], fill=(176, 170, 158, 255), outline=(44, 34, 30, 255), width=2)
    sheet.alpha_composite(blanket.resize((330, 213), Image.Resampling.LANCZOS), (px + 65, py + 4))
    for ox, oy in ((130, 42), (168, 42), (149, 64), (187, 64)):
        sheet.alpha_composite(icons["apple"].resize((42, 42), Image.Resampling.LANCZOS), (px + ox, py + oy))
    for ox, oy in ((265, 42), (303, 42), (284, 64)):
        sheet.alpha_composite(icons["pear"].resize((42, 42), Image.Resampling.LANCZOS), (px + ox, py + oy))

    sheet.save(OUT_REVIEW)
    print(f"Saved review sheet: {OUT_REVIEW}")


def main() -> None:
    icons = process_icons()
    blanket = process_blanket()
    sit_cells = process_sit_sheet()
    update_player_sprite_frames()
    build_review_sheet(icons, blanket, sit_cells)


if __name__ == "__main__":
    main()
