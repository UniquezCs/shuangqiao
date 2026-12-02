#!/usr/bin/env python3
"""Process 3 new ground tiles + 4 NPC walk_down / walk_up strips into 4x5 SpriteFrames sheets."""

from __future__ import annotations

import json
import os
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import gaussian_filter, label

ROOT = Path(__file__).resolve().parents[2]
ART_OUT = Path(os.environ.get("SHUANGQIAO_ART_OUT", str(ROOT / ".tmp_art")))
TILES_DIR = ROOT / "assets/sprites_2d/town/tiles"
NPCS_DIR = ROOT / "assets/sprites_2d/npcs"
REVIEW_DIR = Path(os.environ.get("SHUANGQIAO_REVIEW_DIR", str(ROOT / ".tmp_review")))

CELL = 256
FOOT_Y = 240

NPC_CFG = {
    "grandma": {"target_h": 195, "idle_fps": 2.4, "walk_fps": 4.6},
    "student": {"target_h": 182, "idle_fps": 2.8, "walk_fps": 5.2},
    "worker": {"target_h": 202, "idle_fps": 2.4, "walk_fps": 4.8},
    "youth": {"target_h": 188, "idle_fps": 2.8, "walk_fps": 5.2},
}


def _latest_raw(stem: str) -> Path:
    matches = sorted(ART_OUT.glob(f"{stem}_*.jpg"))
    if not matches:
        raise FileNotFoundError(f"Missing generated file matching {stem}_*.jpg in {ART_OUT}")
    return matches[-1]


def _make_seamless_tile(img: Image.Image, target_sz: int, blend_px: int) -> Image.Image:
    base = img.convert("RGBA").resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)
    h, w, _ = arr.shape
    out = arr.copy()
    for d in range(blend_px):
        t = 0.5 * (1.0 - np.cos(np.pi * float(d) / float(blend_px)))
        w_other = 0.5 * (1.0 - t)
        out[:, d, :] = arr[:, d, :] * (1.0 - w_other) + arr[:, (w - blend_px + d) % w, :] * w_other
        out[:, w - 1 - d, :] = arr[:, w - 1 - d, :] * (1.0 - w_other) + arr[:, (blend_px - 1 - d) % w, :] * w_other
    arr2 = out.copy()
    for d in range(blend_px):
        t = 0.5 * (1.0 - np.cos(np.pi * float(d) / float(blend_px)))
        w_other = 0.5 * (1.0 - t)
        out[d, :, :] = arr2[d, :, :] * (1.0 - w_other) + arr2[(h - blend_px + d) % h, :, :] * w_other
        out[h - 1 - d, :, :] = arr2[h - 1 - d, :, :] * (1.0 - w_other) + arr2[(blend_px - 1 - d) % h, :, :] * w_other
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def _split_npc_strip(path: Path) -> list[Image.Image]:
    img = Image.open(path).convert("RGB")
    rgb = np.asarray(img, dtype=np.int16)
    h, w, _ = rgb.shape
    bg_samples = np.concatenate(
        [
            rgb[0:8, 0:8].reshape(-1, 3),
            rgb[0:8, w - 8 : w].reshape(-1, 3),
            rgb[h - 8 : h, 0:8].reshape(-1, 3),
            rgb[h - 8 : h, w - 8 : w].reshape(-1, 3),
        ],
        axis=0,
    )
    bg_med = np.median(bg_samples, axis=0)
    diff = np.linalg.norm(rgb.astype(np.float32) - bg_med[None, None, :], axis=2)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg = (diff < 34.0) & (chroma < 26)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if is_bg[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if is_bg[y, x] and not visited[y, x]:
                visited[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    alpha = np.where(visited, 0.0, 255.0).astype(np.float32)
    soft = gaussian_filter(alpha, sigma=0.6)
    alpha = np.where(visited, np.minimum(alpha, soft * 0.4), np.where(soft < 250.0, soft, 255.0))
    arr = np.dstack([rgb.clip(0, 255).astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)])

    col_has_fg = (arr[:, :, 3] > 28).any(axis=0)
    raw_spans: list[tuple[int, int]] = []
    in_span = False
    sx = 0
    for x in range(w):
        if col_has_fg[x] and not in_span:
            in_span = True
            sx = x
        elif not col_has_fg[x] and in_span:
            in_span = False
            raw_spans.append((sx, x))
    if in_span:
        raw_spans.append((sx, w))

    merged: list[tuple[int, int]] = []
    for sp in raw_spans:
        if merged and sp[0] - merged[-1][1] <= 4:
            merged[-1] = (merged[-1][0], sp[1])
        else:
            merged.append(sp)

    scored: list[tuple[int, int, int]] = []
    for x0, x1 in merged:
        if x1 - x0 < 20:
            continue
        mass = int((arr[:, x0:x1, 3] > 28).sum())
        if mass >= 1200:
            scored.append((mass, x0, x1))
    scored.sort(key=lambda t: t[0], reverse=True)
    top4 = sorted(scored[:4], key=lambda t: t[1])
    if len(top4) != 4:
        step = w // 4
        top4 = [(1, i * step, (i + 1) * step) for i in range(4)]

    frames: list[Image.Image] = []
    for _, x0, x1 in top4:
        sub = arr[:, x0:x1, :].copy()
        lbl, n_comp = label(sub[:, :, 3] > 28)
        if n_comp > 1:
            counts = np.bincount(lbl.ravel())
            keep = counts >= 140
            keep[0] = False
            sub[~keep[lbl], 3] = 0
        frames.append(Image.fromarray(sub, "RGBA"))
    return frames


def _tight_bbox(im: Image.Image) -> tuple[int, int, int, int]:
    arr = np.asarray(im)
    ys, xs = np.where(arr[:, :, 3] > 28)
    if len(xs) == 0:
        return (0, 0, im.width, im.height)
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def _fit_cell(im: Image.Image, target_h: float) -> Image.Image:
    x0, y0, x1, y1 = _tight_bbox(im)
    cropped = im.crop((x0, y0, x1, y1))
    sc = target_h / float(max(1, y1 - y0))
    nw = max(1, int(round(cropped.width * sc)))
    nh = max(1, int(round(cropped.height * sc)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    cell = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    cell.alpha_composite(resized, ((CELL - nw) // 2, max(4, FOOT_Y - nh)))
    return cell


def _write_5row_tres(key: str, idle_fps: float, walk_fps: float) -> None:
    sheet_rel = f"res://assets/sprites_2d/npcs/{key}_sheet.png"
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=22 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_rel}" id="1_sheet"]',
        "",
    ]
    rows = [("idle_down", 0), ("walk_left", 1), ("walk_right", 2), ("walk_down", 3), ("walk_up", 4)]
    for anim_name, r in rows:
        for c in range(4):
            aid = f"Atlas_{anim_name}_{c}"
            lines += [
                f'[sub_resource type="AtlasTexture" id="{aid}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2({c * CELL}, {r * CELL}, {CELL}, {CELL})",
                "",
            ]
    lines.append("[resource]")
    blocks = []
    for anim_name, _ in rows:
        fps = idle_fps if anim_name == "idle_down" else walk_fps
        frames_txt = ", ".join(
            '{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % f"Atlas_{anim_name}_{c}"
            for c in range(4)
        )
        blocks.append(f'{{\n"frames": [{frames_txt}],\n"loop": true,\n"name": &"{anim_name}",\n"speed": {fps:.1f}\n}}')
    lines.append("animations = [" + ", ".join(blocks) + "]")
    (NPCS_DIR / f"{key}_sprite_frames.tres").write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    qa_tiles: list[tuple[str, Image.Image]] = []
    for stem, out_name, sz, bp in (
        ("raw_v6_tile_asphalt", "tile_worn_asphalt.png", 384, 24),
        ("raw_v6_tile_redbrick_paver", "tile_redbrick_paver.png", 320, 18),
        ("raw_v6_tile_meadow_grass", "tile_organic_meadow.png", 512, 36),
    ):
        tile = _make_seamless_tile(Image.open(_latest_raw(stem)), target_sz=sz, blend_px=bp)
        tile.save(TILES_DIR / out_name)
        qa_tiles.append((out_name, tile))

    qa_npcs: list[tuple[str, Image.Image]] = []
    for key, cfg in NPC_CFG.items():
        existing = Image.open(NPCS_DIR / f"{key}_sheet.png").convert("RGBA")
        # Copy first 3 rows (idle_down, walk_left, walk_right) cleanly
        top3 = existing.crop((0, 0, CELL * 4, CELL * 3))
        sheet5 = Image.new("RGBA", (CELL * 4, CELL * 5), (0, 0, 0, 0))
        sheet5.alpha_composite(top3, (0, 0))

        down_frames = _split_npc_strip(_latest_raw(f"raw_v6_{key}_walk_down"))
        up_frames = _split_npc_strip(_latest_raw(f"raw_v6_{key}_walk_up"))
        th = float(cfg["target_h"])

        for c in range(4):
            sheet5.alpha_composite(_fit_cell(down_frames[c], th), (c * CELL, CELL * 3))
            sheet5.alpha_composite(_fit_cell(up_frames[c], th), (c * CELL, CELL * 4))

        sheet5.save(NPCS_DIR / f"{key}_sheet.png")
        _write_5row_tres(key, cfg["idle_fps"], cfg["walk_fps"])
        qa_npcs.append((f"{key}_down_0", sheet5.crop((0, CELL * 3, CELL, CELL * 4))))
        qa_npcs.append((f"{key}_down_2", sheet5.crop((CELL * 2, CELL * 3, CELL * 3, CELL * 4))))
        qa_npcs.append((f"{key}_up_0", sheet5.crop((0, CELL * 4, CELL, CELL * 5))))
        qa_npcs.append((f"{key}_up_2", sheet5.crop((CELL * 2, CELL * 4, CELL * 3, CELL * 5))))

    # Render QA contact sheet
    items = qa_tiles + qa_npcs
    cols = 4
    rows = (len(items) + cols - 1) // cols
    cw, ch, pad = 310, 270, 12
    W = pad + cols * (cw + pad)
    H = 40 + pad + rows * (ch + pad)
    canvas = Image.new("RGBA", (W, H), (235, 232, 224, 255))
    draw = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 13)
    except Exception:
        font = ImageFont.load_default()
    draw.text((pad, 12), "V6 Ground Tiles + 4-Dir NPCs QA (Paper | Dark Slate)", fill=(44, 34, 30, 255), font=font)

    for idx, (label_txt, im) in enumerate(items):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (cw + pad)
        y0 = 40 + pad + r * (ch + pad)
        draw.rectangle([x0, y0, x0 + cw // 2, y0 + ch], fill=(245, 239, 230, 255))
        draw.rectangle([x0 + cw // 2, y0, x0 + cw, y0 + ch], fill=(38, 42, 48, 255))
        mw, mh = cw - 16, ch - 32
        sc = min(mw / max(1, im.width), mh / max(1, im.height), 1.0)
        nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
        thumb = im.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas.alpha_composite(thumb, (x0 + (cw - nw) // 2, y0 + 26 + (mh - nh) // 2))
        draw.rectangle([x0 + 4, y0 + 4, x0 + 215, y0 + 22], fill=(255, 255, 255, 225))
        draw.text((x0 + 8, y0 + 6), label_txt, fill=(40, 32, 28, 255), font=font)

    qa_out = REVIEW_DIR / "00_v6_assets_qa.png"
    canvas.convert("RGB").save(qa_out)
    print(f"V6_ASSETS_PACKED QA={qa_out}")


if __name__ == "__main__":
    main()
