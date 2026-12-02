#!/usr/bin/env python3
"""Process 12 new 1990s buildings, 2 road tiles, existing ground sub-tiles, and 2 townsfolk NPCs."""

from __future__ import annotations

import json
from collections import deque
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFont
from scipy.ndimage import binary_dilation, binary_fill_holes, gaussian_filter, label

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ART_OUT = Path("/Users/zhangcong/.gemini/antigravity/brain/5f205643-6899-4754-b338-e9244d0dc13c")
TOWN_DIR = ROOT / "assets/sprites_2d/town"
TILES_DIR = TOWN_DIR / "tiles"
NPCS_DIR = ROOT / "assets/sprites_2d/npcs"
REVIEW_DIR = ART_OUT / "scratch/demo_v5_review"


def _latest_raw(stem: str) -> Path:
    matches = sorted(ART_OUT.glob(f"{stem}_*.jpg"))
    if not matches:
        raise FileNotFoundError(f"Missing generated file for stem {stem} in {ART_OUT}")
    return matches[-1]

CELL = 256
FOOT_Y = 240

BUILDING_SPECS = [
    ("town_gov", "raw_bldg_town_gov", "bldg_town_gov.png", 640),
    ("school", "raw_bldg_school", "bldg_school.png", 680),
    ("bus_station", "raw_bldg_bus_station", "bldg_bus_station.png", 660),
    ("apartment_brick", "raw_bldg_apartment_brick", "bldg_apartment_brick.png", 500),
    ("apartment_stucco", "raw_bldg_apartment_stucco", "bldg_apartment_stucco.png", 500),
    ("courtyard_house", "raw_bldg_courtyard_house", "bldg_courtyard_house.png", 440),
    ("post_office", "raw_bldg_post_office", "bldg_post_office.png", 460),
    ("clinic", "raw_bldg_clinic", "bldg_clinic.png", 500),
    ("noodle_shop", "raw_bldg_noodle_shop", "bldg_noodle_shop.png", 400),
    ("barber_photo", "raw_bldg_barber_photo", "bldg_barber_photo.png", 480),
    ("dept_arcade", "raw_bldg_dept_arcade", "bldg_dept_arcade.png", 560),
    ("factory_gate", "raw_bldg_factory_gate", "bldg_factory_gate.png", 620),
]


def _rgb_to_hsv_hue(rgb: np.ndarray) -> np.ndarray:
    """Compute HSV hue [0..360) and saturation [0..1] for an (H,W,3) float32 0..255 array."""
    r = rgb[..., 0] / 255.0
    g = rgb[..., 1] / 255.0
    b = rgb[..., 2] / 255.0
    mx = np.maximum(np.maximum(r, g), b)
    mn = np.minimum(np.minimum(r, g), b)
    df = mx - mn
    hue = np.zeros_like(mx)
    mask = df > 1e-5
    r_m = mask & (mx == r)
    g_m = mask & (mx == g)
    b_m = mask & (mx == b)
    hue[r_m] = (60.0 * ((g[r_m] - b[r_m]) / df[r_m])) % 360.0
    hue[g_m] = 60.0 * (((b[g_m] - r[g_m]) / df[g_m]) + 2.0)
    hue[b_m] = 60.0 * (((r[b_m] - g[b_m]) / df[b_m]) + 4.0)
    sat = np.where(mx > 1e-5, df / mx, 0.0)
    return hue, sat


def _matte_chroma(img: Image.Image, min_island_ratio: float = 0.002, punch_chroma_holes: bool = False) -> Image.Image:
    """External flood-fill chroma/flat-bg cutout + edge color-spill defringe."""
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
    bg_hsv_h, bg_hsv_s = _rgb_to_hsv_hue(bg.reshape(1, 1, 3))
    bg_hue = float(bg_hsv_h[0, 0])
    bg_sat = float(bg_hsv_s[0, 0])

    dist = np.linalg.norm(arr - bg, axis=2)
    hue, sat = _rgb_to_hsv_hue(arr)
    hue_diff = np.abs(hue - bg_hue)
    hue_diff = np.minimum(hue_diff, 360.0 - hue_diff)

    if bg_sat > 0.18:
        # Saturated chroma key (green #58B872 or magenta #C864B4):
        # Allow slightly wider distance if hue matches backdrop closely and saturation is present
        bg_cand = (dist < 44.0) | ((hue_diff < 22.0) & (sat > 0.24) & (dist < 88.0))
    else:
        chroma = arr.max(axis=2) - arr.min(axis=2)
        bg_cand = (dist < 28.0) & (chroma < 26.0)

    ext_bg = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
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
    if punch_chroma_holes and bg_sat > 0.18:
        inner_chroma = (dist < 46.0) | ((hue_diff < 20.0) & (sat > 0.26) & (dist < 82.0))
        fg = fg & ~inner_chroma
    labeled, n_comp = label(fg)
    min_area = max(64, int(h * w * min_island_ratio))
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

    # Edge color-spill removal for smooth ink border on light & dark worlds
    bleed = rim1 & (dist < 85.0)
    a_est = np.clip((dist - 18.0) / 56.0, 0.25, 1.0)
    for c in range(3):
        unmixed = np.clip((arr[:, :, c] - (1.0 - a_est) * bg[c]) / np.maximum(a_est, 0.25), 0.0, 255.0)
        rgb[:, :, c] = np.where(bleed, unmixed, rgb[:, :, c])
    alpha = np.where(bleed, a_est * 255.0, alpha)

    # Neutralize green/magenta spill in rim2 if chroma key
    if bg_sat > 0.18:
        spill2 = rim2 & (hue_diff < 28.0) & (dist < 95.0)
        # Replace backdrop hue tint toward warm ink gray
        lum = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
        for c in range(3):
            rgb[:, :, c] = np.where(spill2, rgb[:, :, c] * 0.45 + lum * 0.55, rgb[:, :, c])

    rgba = np.dstack([np.clip(rgb, 0, 255), np.clip(alpha, 0, 255)]).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def _trim_and_resize_w(im: Image.Image, target_w: int) -> Image.Image:
    arr = np.array(im)
    ys, xs = np.where(arr[:, :, 3] > 24)
    if len(xs) == 0:
        return im
    cropped = im.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))
    cw, ch = cropped.size
    nh = max(1, int(round(ch * (target_w / float(cw)))))
    return cropped.resize((target_w, nh), Image.Resampling.LANCZOS)


def _make_seamless_tile(img: Image.Image, target_sz: int = 320, blend_px: int = 20) -> Image.Image:
    base = img.convert("RGBA").resize((target_sz, target_sz), Image.Resampling.LANCZOS)
    arr = np.asarray(base, dtype=np.float32)
    h, w, _ = arr.shape
    out = arr.copy()
    for d in range(blend_px):
        t = 0.5 * (1.0 - np.cos(np.pi * float(d) / float(blend_px)))
        w_other = 0.5 * (1.0 - t)
        # Horizontal wrap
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
        # Fallback: equal-width quarter slices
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


def _fit_cell(im: Image.Image, scale: float) -> Image.Image:
    x0, y0, x1, y1 = _tight_bbox(im)
    cropped = im.crop((x0, y0, x1, y1))
    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    cell = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    cell.alpha_composite(resized, ((CELL - nw) // 2, max(4, FOOT_Y - nh)))
    return cell


def _build_npc_assets(key: str, target_h: int, idle_fps: float, walk_fps: float, idle_pick: list[int], walk_pick: list[int]) -> Image.Image:
    idle_frames = _split_npc_strip(_latest_raw(f"raw_{key}_idle"))
    walk_frames = _split_npc_strip(_latest_raw(f"raw_{key}_walk"))

    _, iy0, _, iy1 = _tight_bbox(idle_frames[idle_pick[0]])
    idle_scale = target_h / float(max(1, iy1 - iy0))
    _, wy0, _, wy1 = _tight_bbox(walk_frames[walk_pick[0]])
    walk_scale = (target_h * 0.99) / float(max(1, wy1 - wy0))

    row_idle = [_fit_cell(idle_frames[i], idle_scale) for i in idle_pick]
    row_right = [_fit_cell(walk_frames[i], walk_scale) for i in walk_pick]
    row_left = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in row_right]

    sheet = Image.new("RGBA", (CELL * 4, CELL * 3), (0, 0, 0, 0))
    for r, row in enumerate((row_idle, row_left, row_right)):
        for c, cell in enumerate(row):
            sheet.alpha_composite(cell, (c * CELL, r * CELL))

    sheet_name = f"{key}_sheet.png"
    sheet.save(NPCS_DIR / sheet_name)

    lines = [
        '[gd_resource type="SpriteFrames" load_steps=14 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="res://assets/sprites_2d/npcs/{sheet_name}" id="1_sheet"]',
        "",
    ]
    rows = [("idle_down", 0), ("walk_left", 1), ("walk_right", 2)]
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
    return sheet


def _extract_ground_subtiles() -> list[tuple[str, Image.Image]]:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    ground = Image.open(TOWN_DIR / "town_ground_base.png").convert("RGBA")
    subtiles = {
        "tile_red_brick.png": ground.crop((20, 0, 320, 300)),
        "tile_flagstone.png": ground.crop((40, 328, 360, 648)),
        "tile_stone_curb.png": ground.crop((0, 296, 360, 324)),
        "tile_canal_wall.png": ground.crop((0, 724, 374, 852)),
        "tile_canal_water.png": ground.crop((0, 854, 320, 1054)),
        "tile_grass_yard.png": ground.crop((40, 1092, 360, 1252)),
    }
    out: list[tuple[str, Image.Image]] = []
    for fname, im in subtiles.items():
        im.save(TILES_DIR / fname)
        out.append((fname, im))

    for raw_stem, out_name in (
        ("raw_tile_asphalt", "tile_asphalt_road.png"),
        ("raw_tile_cobble", "tile_cobble_alley.png"),
    ):
        tile = _make_seamless_tile(Image.open(_latest_raw(raw_stem)), target_sz=320, blend_px=20)
        tile.save(TILES_DIR / out_name)
        out.append((out_name, tile))
    return out


def main() -> None:
    TOWN_DIR.mkdir(parents=True, exist_ok=True)
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    NPCS_DIR.mkdir(parents=True, exist_ok=True)
    REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    qa_items: list[tuple[str, Image.Image]] = []
    sizes: dict[str, list[int]] = {}

    for key, raw_stem, out_name, target_w in BUILDING_SPECS:
        raw_path = _latest_raw(raw_stem)
        punch = key in ("school", "factory_gate")
        cut = _trim_and_resize_w(_matte_chroma(Image.open(raw_path), punch_chroma_holes=punch), target_w=target_w)
        out_path = TOWN_DIR / out_name
        cut.save(out_path)
        sizes[key] = list(cut.size)
        qa_items.append((key, cut))

    tiles = _extract_ground_subtiles()
    for tname, tim in tiles[-2:]:
        sizes[tname] = list(tim.size)
        qa_items.append((tname, tim))

    worker_sheet = _build_npc_assets("worker", target_h=202, idle_fps=2.4, walk_fps=4.8, idle_pick=[0, 1, 2, 3], walk_pick=[0, 2, 3, 2])
    youth_sheet = _build_npc_assets("youth", target_h=188, idle_fps=2.8, walk_fps=5.2, idle_pick=[1, 2, 3, 2], walk_pick=[0, 1, 2, 3])
    sizes["worker_sheet"] = list(worker_sheet.size)
    sizes["youth_sheet"] = list(youth_sheet.size)
    qa_items.append(("worker_idle_0", worker_sheet.crop((0, 0, CELL, CELL))))
    qa_items.append(("worker_walk_0", worker_sheet.crop((0, CELL * 2, CELL, CELL * 3))))
    qa_items.append(("youth_idle_0", youth_sheet.crop((0, 0, CELL, CELL))))
    qa_items.append(("youth_walk_0", youth_sheet.crop((0, CELL * 2, CELL, CELL * 3))))

    # Contact sheet on dual cream/slate cards
    cols = 4
    rows = (len(qa_items) + cols - 1) // cols
    cell_w, cell_h, pad = 350, 300, 14
    W = pad + cols * (cell_w + pad)
    H = 42 + pad + rows * (cell_h + pad)
    sheet = Image.new("RGBA", (W, H), (235, 232, 224, 255))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 14)
    except Exception:
        font = ImageFont.load_default()
    draw.text((pad, 12), "V5 Expanded 1990s Town Assets QA (Warm Paper | Dark Slate)", fill=(44, 34, 30, 255), font=font)

    for idx, (label_txt, im) in enumerate(qa_items):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (cell_w + pad)
        y0 = 42 + pad + r * (cell_h + pad)
        draw.rectangle([x0, y0, x0 + cell_w // 2, y0 + cell_h], fill=(245, 239, 230, 255))
        draw.rectangle([x0 + cell_w // 2, y0, x0 + cell_w, y0 + cell_h], fill=(38, 42, 48, 255))
        max_w, max_h = cell_w - 18, cell_h - 36
        sc = min(max_w / max(1, im.width), max_h / max(1, im.height), 1.0)
        nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
        thumb = im.resize((nw, nh), Image.Resampling.LANCZOS)
        sheet.alpha_composite(thumb, (x0 + (cell_w - nw) // 2, y0 + 28 + (max_h - nh) // 2))
        draw.rectangle([x0 + 4, y0 + 4, x0 + 230, y0 + 24], fill=(255, 255, 255, 225))
        draw.text((x0 + 8, y0 + 6), f"{label_txt} ({im.width}x{im.height})", fill=(40, 32, 28, 255), font=font)

    qa_out = REVIEW_DIR / "00_assets_qa_contact_sheet.png"
    sheet.convert("RGB").save(qa_out)
    print(json.dumps(sizes, indent=2))
    print(f"QA_SHEET={qa_out}")


if __name__ == "__main__":
    main()
