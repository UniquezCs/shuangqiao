#!/usr/bin/env python3
"""
Walkable Ground Tiles Builder (docs/pixel_spec.md §2.6 & Phase 4 #5):
- Standard structural unit scale: 32 art px = 1m inside seamless 64x64 art (128x128 @ 2x) tiles
- Low-contrast calm surfaces: 4~6 colors, 4.0 <= luma_std_255 <= 14.5, 0 dark specks (luma < 45)
- 100% compliant with data/palette_master_64.json + registered calm tile exceptions
"""

from __future__ import annotations

import argparse
import os
import shutil
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)
SPRITES_ROOT = os.path.join(ROOT_DIR, "assets", "sprites_2d")

for p in (TOOLS_DIR, ART_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from master_palette_64 import audit_palette_compliance, WALKABLE_GROUND_TILES  # noqa: E402
from pixel_profile import get_expected_block_scale, load_profile  # noqa: E402
from m2_palette_and_helpers import TiledArtCanvas, hash2d, verify_toroidal_seam  # noqa: E402
from pixel_common import detect_exact_block_scale, hex_to_rgba  # noqa: E402

DEFAULT_SCRATCH_DIR = (
    "/Users/zhangcong/.gemini/antigravity/brain/"
    "cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch"
)
PREVIEW_PATH = os.path.join(DEFAULT_SCRATCH_DIR, "tiles_v26_preview.png")
BACKUP_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "backup_pre_tiles_v26")


def _smooth_toroidal_field(w: int, h: int, period: int, seed: int) -> np.ndarray:
    """Deterministic smooth periodic 2D field in [0, 1] for calm organic ground variation."""
    gx = max(2, w // period)
    gy = max(2, h // period)
    grid = np.zeros((gy, gx), dtype=np.float32)
    for j in range(gy):
        for i in range(gx):
            grid[j, i] = (hash2d(i, j, seed) & 0xFFFF) / 65535.0
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    fx = (xx / w) * gx
    fy = (yy / h) * gy
    x0 = np.floor(fx).astype(int) % gx
    y0 = np.floor(fy).astype(int) % gy
    x1 = (x0 + 1) % gx
    y1 = (y0 + 1) % gy
    tx = fx - np.floor(fx)
    ty = fy - np.floor(fy)
    ux = tx * tx * (3.0 - 2.0 * tx)
    uy = ty * ty * (3.0 - 2.0 * ty)
    v00 = grid[y0, x0]
    v10 = grid[y0, x1]
    v01 = grid[y1, x0]
    v11 = grid[y1, x1]
    return (v00 * (1.0 - ux) + v10 * ux) * (1.0 - uy) + (v01 * (1.0 - ux) + v11 * ux) * uy


def _build_autumn_grass() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    # 5 calm autumn grass colors: gentle multi-frequency field + tiny grass blades, zero dark spots
    field = 0.50 * _smooth_toroidal_field(w, h, 32, 101) + 0.35 * _smooth_toroidal_field(w, h, 16, 203) + 0.15 * _smooth_toroidal_field(w, h, 8, 311)
    for y in range(h):
        for x in range(w):
            v = float(field[y, x])
            if v < 0.36:
                col = "#776920"
            elif v < 0.68:
                col = "#86761E"
            else:
                col = "#99882C"
            c.px(x, y, col)
    for y in range(0, h, 4):
        for x in range(0, w, 4):
            hv = hash2d(x, y, 307) & 31
            ox = x + (hv & 3)
            oy = y + ((hv >> 2) & 3)
            if hv < 3:
                c.px(ox, oy, "#6F9250")
                c.px(ox + 1, oy - 1, "#99882C")
            elif hv == 12:
                c.px(ox, oy, "#A66828")
    return c


def _build_organic_meadow() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    field = 0.50 * _smooth_toroidal_field(w, h, 32, 401) + 0.35 * _smooth_toroidal_field(w, h, 16, 503) + 0.15 * _smooth_toroidal_field(w, h, 8, 613)
    for y in range(h):
        for x in range(w):
            v = float(field[y, x])
            if v < 0.35:
                col = "#5C7C42"
            elif v < 0.68:
                col = "#6F9250"
            else:
                col = "#84A45E"
            c.px(x, y, col)
    for y in range(0, h, 4):
        for x in range(0, w, 4):
            hv = hash2d(x, y, 607) & 31
            ox = x + (hv & 3)
            oy = y + ((hv >> 2) & 3)
            if hv < 3:
                c.px(ox, oy, "#56A648")
                c.px(ox + 1, oy - 1, "#84A45E")
    return c


def _build_yard_earth() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    field = 0.40 * _smooth_toroidal_field(w, h, 32, 701) + 0.35 * _smooth_toroidal_field(w, h, 16, 809) + 0.25 * _smooth_toroidal_field(w, h, 8, 907)
    for y in range(h):
        for x in range(w):
            v = float(field[y, x])
            if v < 0.42:
                col = "#C4A886"
            elif v < 0.78:
                col = "#C98C46"
            else:
                col = "#E0B262"
            c.px(x, y, col)
    for y in range(0, h, 4):
        for x in range(0, w, 4):
            hv = hash2d(x // 4, y // 4, 911) & 15
            ox = x + (hv & 3)
            oy = y + ((hv >> 2) & 3)
            if hv == 2:
                c.px(ox, oy, "#A66828")
                c.px(ox + 1, oy, "#A66828")
            elif hv == 9:
                c.px(ox, oy, "#E0B262")
    return c


def _build_mountain_trail() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    field = 0.45 * _smooth_toroidal_field(w, h, 32, 1009) + 0.35 * _smooth_toroidal_field(w, h, 16, 1103) + 0.20 * _smooth_toroidal_field(w, h, 8, 1201)
    for y in range(h):
        for x in range(w):
            v = float(field[y, x])
            if v < 0.32:
                col = "#946036"
            elif v < 0.72:
                col = "#A66828"
            else:
                col = "#B07C63"
            c.px(x, y, col)
    for y in range(0, h, 4):
        for x in range(0, w, 4):
            hv = hash2d(x, y, 1217) & 31
            ox = x + (hv & 3)
            oy = y + ((hv >> 2) & 3)
            if hv in (3, 14):
                c.px(ox, oy, "#C98C46")
                c.px(ox + 1, oy, "#C98C46")
            elif hv == 22:
                c.px(ox, oy, "#946036")
    return c


def _build_wood_floor() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    plank_w = 32  # 1m plank length (2 planks per 64px tile)
    plank_h = 8   # 0.25m plank width (8 rows per 64px tile)
    tones = ["#C57535", "#C57535", "#C57535", "#D48B3E"]
    for row in range(h // plank_h):
        y0 = row * plank_h
        off_x = 16 if (row % 2 == 1) else 0
        for p_idx in range(w // plank_w):
            x0 = (p_idx * plank_w + off_x) % w
            base = tones[(hash2d(p_idx, row, 1301)) % len(tones)]
            alt = "#D48B3E" if base == "#C57535" else "#C98C46"
            for dy in range(plank_h):
                for dx in range(plank_w):
                    if dy == 0 or dx == 0:
                        col = "#A85923"
                    else:
                        hv = hash2d((x0 + dx) // 4, y0 + dy, 1399) & 15
                        col = alt if hv == 0 else base
                    c.px(x0 + dx, y0 + dy, col)
    return c


def _build_hearth_brick() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    bw, bh = 16, 8  # 0.5m x 0.25m bricks (4x8 grid in 64x64)
    fills = ["#8B3A2C", "#9E4836", "#B8543E"]
    for row in range(h // bh):
        y0 = row * bh
        off_x = 8 if (row % 2 == 1) else 0
        for gx in range(w // bw):
            x0 = (gx * bw + off_x) % w
            hval = hash2d(gx, row, 1511)
            fill = fills[1] if (hval % 3) != 2 else fills[2]
            for dy in range(bh):
                for dx in range(bw):
                    if dx == 0 or dy == 0:
                        col = "#7A3528"
                    elif dy == bh - 1 or dx == bw - 1:
                        col = "#8B3A2C"
                    else:
                        sp = hash2d((x0 + dx) % w, (y0 + dy) % h, 1597) & 31
                        col = "#8B3A2C" if sp == 0 else (fills[2] if sp == 1 else fill)
                    c.px(x0 + dx, y0 + dy, col)
    return c


def _build_outer_paver() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    sw, sh = 32, 16  # 1m x 0.5m Jiangnan limestone flagstones (2x4 grid in 64x64)
    for row in range(h // sh):
        y0 = row * sh
        off_x = 16 if (row % 2 == 1) else 0
        for gx in range(w // sw):
            x0 = (gx * sw + off_x) % w
            hval = hash2d(gx, row, 1709) % 3
            body = "#BDB7A5" if hval != 2 else "#D2CBB6"
            for dy in range(sh):
                for dx in range(sw):
                    if dx == 0 or dy == 0:
                        col = "#A29E90"
                    elif dy == 1 and dx < sw - 1 and (hash2d(gx + dx, row, 1741) & 1) == 0:
                        col = "#D2CBB6"
                    else:
                        sp = hash2d((x0 + dx) // 2, (y0 + dy) // 2, 1789) & 15
                        col = "#A29E90" if sp == 0 else ("#877F6D" if (sp == 9 and (dx & 1)) else body)
                    c.px(x0 + dx, y0 + dy, col)
    return c


def _build_redbrick_paver() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    bw, bh = 16, 8  # 0.5m x 0.25m redbrick sidewalk pavers
    fills = ["#B8543E", "#B8543E", "#946036"]
    for row in range(h // bh):
        y0 = row * bh
        off_x = 8 if (row % 2 == 1) else 0
        for gx in range(w // bw):
            x0 = (gx * bw + off_x) % w
            fill = fills[hash2d(gx, row, 1901) % len(fills)]
            for dy in range(bh):
                for dx in range(bw):
                    if dx == 0 or dy == 0:
                        col = "#8B3A2C"
                    elif dy == 1 and (hash2d(gx + dx, row, 1933) & 3) == 0:
                        col = "#D47B58"
                    else:
                        sp = hash2d((x0 + dx) % w, (y0 + dy) % h, 1993) & 31
                        col = "#946036" if sp == 0 else fill
                    c.px(x0 + dx, y0 + dy, col)
    return c


def _build_worn_asphalt() -> TiledArtCanvas:
    w, h = 64, 64
    c = TiledArtCanvas(w, h, wrap_x=True, wrap_y=True)
    # 4 calm asphalt slate tones, min luma = 53 (> 45)
    field = 0.40 * _smooth_toroidal_field(w, h, 32, 2111) + 0.35 * _smooth_toroidal_field(w, h, 16, 2203) + 0.25 * _smooth_toroidal_field(w, h, 8, 2297)
    for y in range(h):
        for x in range(w):
            v = float(field[y, x])
            if v < 0.44:
                col = "#32353C"
            elif v < 0.56:
                col = "#3B424E"
            else:
                col = "#4B4B4D"
            c.px(x, y, col)
    for y in range(0, h, 2):
        for x in range(0, w, 2):
            hv = hash2d(x // 2, y // 2, 2311) & 31
            ox = x + (hv & 1)
            oy = y + ((hv >> 1) & 1)
            if hv < 2:
                c.px(ox, oy, "#62656A")
            elif hv in (14, 15):
                c.px(ox, oy, "#32353C")
    return c


BUILDERS = {
    "maps/tiles/tile_autumn_grass.png": _build_autumn_grass,
    "town/tiles/tile_organic_meadow.png": _build_organic_meadow,
    "maps/tiles/tile_yard_earth.png": _build_yard_earth,
    "maps/tiles/tile_mountain_trail.png": _build_mountain_trail,
    "maps/tiles/tile_wood_floor.png": _build_wood_floor,
    "maps/tiles/tile_hearth_brick.png": _build_hearth_brick,
    "town/tiles/tile_outer_paver.png": _build_outer_paver,
    "town/tiles/tile_redbrick_paver.png": _build_redbrick_paver,
    "town/tiles/tile_worn_asphalt.png": _build_worn_asphalt,
}


def _tile_metrics(img: Image.Image, rel_path: str, profile: dict | None = None) -> dict:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    alpha = arr[:, :, 3]
    fg = alpha == 255
    rgb = arr[:, :, :3][fg].astype(np.float32)
    luma = 0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]
    uniq = int(len(np.unique(arr[:, :, :3][fg], axis=0)))
    comp = audit_palette_compliance(img, rel_path=rel_path, profile_id=profile["id"] if profile else None)
    wt_cfg = (profile or {}).get("walkable_tiles", {})
    dark_floor = float(wt_cfg.get("dark_luma_floor", 45.0))
    return {
        "colors": uniq,
        "std255": float(np.std(luma)),
        "std01": float(np.std(luma)) / 255.0,
        "luma_min": float(np.min(luma)),
        "luma_max": float(np.max(luma)),
        "dark_lt45": int(np.sum(luma < dark_floor)),
        "blk": detect_exact_block_scale(img),
        "transparent": int(np.sum(alpha < 255)),
        "palette_ok": bool(comp["compliant"]),
    }


from perfect_pixel import snap_to_master_subset  # noqa: E402


def _render_canvas_profile(c: TiledArtCanvas, rel: str, profile: dict) -> Image.Image:
    art = Image.fromarray(c.buf).convert("RGBA")
    tgt_tile_art = int(profile.get("canvas_sizes", {}).get("seamless_tile_art", [c.w, c.h])[0])
    if art.width != tgt_tile_art:
        art = art.resize((tgt_tile_art, tgt_tile_art), Image.Resampling.NEAREST)

    if profile["id"] != "scheme_a_64":
        wt_cfg = profile.get("walkable_tiles", {})
        max_cols = int(wt_cfg.get("max_colors", 4))
        std_min = float(wt_cfg.get("luma_std_min", 2.5))
        std_max = float(wt_cfg.get("luma_std_max", 10.0))
        dark_floor = float(wt_cfg.get("dark_luma_floor", 45.0))
        # Keep only non-dark master palette colors so dark_lt45 == 0
        allowed = []
        for hx in profile["palette_cfg"]["colors"]:
            h = hx.lstrip("#")
            r, g, b = int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)
            if (0.299 * r + 0.587 * g + 0.114 * b) >= dark_floor + 5.0:
                allowed.append(hx)
        art, _ = snap_to_master_subset(art, max_colors=max_cols, allowed_palette=allowed, protect_outer_pale=False)
        arr = np.array(art, dtype=np.uint8)
        rgb = arr[:, :, :3].astype(np.float32)
        luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
        cur_std = float(np.std(luma))
        if cur_std > std_max or cur_std <= std_min:
            # Find dominant color and softly rebalance outlier speckles onto dominant color to keep calm variance
            vals, cnts = np.unique(arr[:, :, :3].reshape(-1, 3), axis=0, return_counts=True)
            order = np.argsort(-cnts)
            dom = vals[order[0]]
            dom_l = 0.299 * dom[0] + 0.587 * dom[1] + 0.114 * dom[2]
            if cur_std > std_max:
                dist_l = np.abs(luma - dom_l)
                # Sort pixels by luma deviation descending and soften checkerboard spots until within std_max
                ys, xs = np.where(dist_l > 0.1)
                idx_sort = np.argsort(-dist_l[ys, xs])
                for idx in idx_sort:
                    if float(np.std(luma)) <= std_max - 0.3:
                        break
                    py, px = int(ys[idx]), int(xs[idx])
                    arr[py, px, :3] = dom
                    luma[py, px] = dom_l
            elif cur_std <= std_min:
                # Sprinkle deterministic organic clusters from a calm neighbor color until std255 cleanly clears std_min
                cands = []
                for hx in allowed:
                    h = hx.lstrip("#")
                    rgb_c = np.array([int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16)], dtype=np.uint8)
                    cl = 0.299 * rgb_c[0] + 0.587 * rgb_c[1] + 0.114 * rgb_c[2]
                    dl = abs(cl - dom_l)
                    if 8.0 <= dl <= 48.0:
                        cands.append((abs(dl - 18.0), cl, rgb_c))
                if cands:
                    cands.sort(key=lambda x: x[0])
                    _, sec_l, sec = cands[0]
                    pts = [(py, px, hash2d(px, py, 911)) for py in range(arr.shape[0]) for px in range(arr.shape[1])]
                    pts.sort(key=lambda item: item[2])
                    for py, px, _ in pts:
                        if float(np.std(luma)) >= min(std_max - 0.5, std_min + 1.5):
                            break
                        arr[py, px, :3] = sec
                        luma[py, px] = sec_l
            art = Image.fromarray(arr)

    blk = get_expected_block_scale(rel, profile) or 2
    return art.resize((art.width * blk, art.height * blk), Image.Resampling.NEAREST) if blk > 1 else art


def cmd_preview(profile_id: str | None = None) -> None:
    prof = load_profile(profile_id)
    wt_cfg = prof.get("walkable_tiles", {})
    max_cols = int(wt_cfg.get("max_colors", 6))
    std_min = float(wt_cfg.get("luma_std_min", 2.55))
    std_max = float(wt_cfg.get("luma_std_max", 15.0))
    tiles = tuple(str(t) for t in prof["palette_cfg"].get("walkable_ground_tiles", WALKABLE_GROUND_TILES))
    os.makedirs(DEFAULT_SCRATCH_DIR, exist_ok=True)
    rows = []
    print(f"=== Walkable Ground Tiles [{prof['id']}] Preview ({len(tiles)} tiles) ===")
    errs = []
    for rel in tiles:
        abs_p = os.path.join(SPRITES_ROOT, rel)
        orig = Image.open(abs_p).convert("RGBA")
        old_m = _tile_metrics(orig, rel, prof)
        new_im = _render_canvas_profile(BUILDERS[rel](), rel, prof)
        new_m = _tile_metrics(new_im, rel, prof)
        exp_blk = get_expected_block_scale(rel, prof) or 1

        print(
            f"  {rel:34s} | c {old_m['colors']:2d}->{new_m['colors']:2d} "
            f"| std255 {old_m['std255']:5.2f}->{new_m['std255']:5.2f} "
            f"| luma=[{new_m['luma_min']:4.1f}..{new_m['luma_max']:5.1f}] "
            f"| dark_fail={new_m['dark_lt45']} | pal_ok={new_m['palette_ok']} blk={new_m['blk']}x"
        )
        if not (2 <= new_m["colors"] <= max_cols):
            errs.append(f"{rel} color count {new_m['colors']} outside [2..{max_cols}]")
        if not (std_min < new_m["std255"] <= std_max):
            errs.append(f"{rel} std255 {new_m['std255']:.2f} outside ({std_min}..{std_max}]")
        if new_m["dark_lt45"] != 0 or not new_m["palette_ok"] or new_m["blk"] < exp_blk or new_m["transparent"] != 0:
            errs.append(f"{rel} metric gate failed: {new_m}")
        rows.append((rel, orig, new_im, old_m, new_m))
    if errs:
        print("ERRORS:", errs)

    tile_box = 256  # 2x2 tiled
    cols = 2
    n_rows = (len(rows) + cols - 1) // cols
    pair_w = tile_box * 2 + 12
    cell_w = pair_w + 36
    cell_h = tile_box + 42
    pad = 16
    head_h = 36
    sheet = Image.new("RGB", (pad * 2 + cols * cell_w, head_h + pad + n_rows * cell_h), (20, 22, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((pad, 10), f"Walkable Ground Tiles [{prof['id']}] 2x2 Preview (<= {max_cols}c, std <= {std_max})", fill=(242, 236, 228), font=font)

    def _tile_2x2(im: Image.Image) -> Image.Image:
        t = Image.new("RGB", (256, 256))
        rgb = im.convert("RGB").resize((128, 128), Image.Resampling.NEAREST)
        for ry in range(2):
            for rx in range(2):
                t.paste(rgb, (rx * 128, ry * 128))
        return t

    for idx, (rel, orig, new_im, om, nm) in enumerate(rows):
        cx = pad + (idx % cols) * cell_w
        cy = head_h + pad + (idx // cols) * cell_h
        sheet.paste(_tile_2x2(orig), (cx, cy))
        sheet.paste(_tile_2x2(new_im), (cx + tile_box + 12, cy))
        draw.rectangle([cx, cy, cx + tile_box - 1, cy + tile_box - 1], outline=(76, 82, 96))
        draw.rectangle([cx + tile_box + 12, cy, cx + tile_box * 2 + 11, cy + tile_box - 1], outline=(98, 178, 128))
        lbl = f"{os.path.basename(rel)} | c {om['colors']}->{nm['colors']} | std {om['std255']:.1f}->{nm['std255']:.1f} | dark:{nm['dark_lt45']}"
        draw.text((cx, cy + tile_box + 8), lbl, fill=(215, 220, 230), font=font)

    sheet.save(PREVIEW_PATH)
    print(f"Wrote tiles preview: {PREVIEW_PATH}")


def cmd_apply(profile_id: str | None = None, out_root: str | None = None) -> None:
    prof = load_profile(profile_id)
    wt_cfg = prof.get("walkable_tiles", {})
    max_cols = int(wt_cfg.get("max_colors", 6))
    std_min = float(wt_cfg.get("luma_std_min", 2.55))
    std_max = float(wt_cfg.get("luma_std_max", 15.0))
    tiles = tuple(str(t) for t in prof["palette_cfg"].get("walkable_ground_tiles", WALKABLE_GROUND_TILES))
    target_root = out_root or SPRITES_ROOT
    if out_root is None:
        os.makedirs(BACKUP_DIR, exist_ok=True)
    for rel in tiles:
        abs_p = os.path.join(target_root, rel)
        os.makedirs(os.path.dirname(abs_p), exist_ok=True)
        if out_root is None:
            bk_p = os.path.join(BACKUP_DIR, rel)
            if not os.path.isfile(bk_p) and os.path.isfile(abs_p):
                shutil.copy2(abs_p, bk_p)
        new_im = _render_canvas_profile(BUILDERS[rel](), rel, prof)
        m = _tile_metrics(new_im, rel, prof)
        exp_blk = get_expected_block_scale(rel, prof) or 1
        if not (2 <= m["colors"] <= max_cols and std_min < m["std255"] <= std_max and m["dark_lt45"] == 0 and m["palette_ok"] and m["blk"] >= exp_blk and m["transparent"] == 0):
            raise RuntimeError(f"Tile gate failed on {rel}: {m}")
        tmp = abs_p + ".tmp.png"
        new_im.save(tmp)
        os.replace(tmp, abs_p)
        seam = verify_toroidal_seam(abs_p, wrap_x=True, wrap_y=True)
        print(f"  [applied ({prof['id']})] {rel:34s} | c={m['colors']} std255={m['std255']:.2f} seam=({seam['seam_x_diff']:.1f},{seam['seam_y_diff']:.1f})")
    print(f"Applied {len(tiles)} low-contrast walkable tiles cleanly into {target_root}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Build low-contrast walkable ground tiles from active pixel profile")
    parser.add_argument("--profile", default=None, help="Pixel profile id (default: data/pixel_profiles/active.json)")
    parser.add_argument("--out-root", default=None, help="Optional alternate sprites root (e.g. scratch mirror)")
    g = parser.add_mutually_exclusive_group(required=True)
    g.add_argument("--preview", action="store_true")
    g.add_argument("--apply", action="store_true")
    args = parser.parse_args()
    if args.preview:
        cmd_preview(args.profile)
    elif args.apply:
        cmd_apply(args.profile, out_root=args.out_root)


if __name__ == "__main__":
    main()
