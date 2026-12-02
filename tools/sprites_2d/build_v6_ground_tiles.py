#!/usr/bin/env python3
"""Generate 3 toroidally seamless painterly 1990s town ground tiles & 2x2 QA preview."""

from __future__ import annotations

import os
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
TILES_DIR = ROOT / "assets/sprites_2d/town/tiles"
REVIEW_DIR = Path(os.environ.get("SHUANGQIAO_REVIEW_DIR", str(ROOT / ".tmp_review")))


def _periodic_noise(h: int, w: int, grid_y: int, grid_x: int, seed: int) -> np.ndarray:
    """Smooth bilinearly interpolated periodic value noise (0..1)."""
    rng = np.random.default_rng(seed)
    coarse = rng.random((grid_y, grid_x), dtype=np.float32)
    # Periodic coordinates
    ys = np.linspace(0.0, float(grid_y), h, endpoint=False)
    xs = np.linspace(0.0, float(grid_x), w, endpoint=False)
    y0 = np.floor(ys).astype(int) % grid_y
    x0 = np.floor(xs).astype(int) % grid_x
    y1 = (y0 + 1) % grid_y
    x1 = (x0 + 1) % grid_x
    fy = (ys - np.floor(ys))
    fx = (xs - np.floor(xs))
    # Smoothstep
    fy = (fy * fy * (3.0 - 2.0 * fy))[:, None]
    fx = (fx * fx * (3.0 - 2.0 * fx))[None, :]

    c00 = coarse[np.ix_(y0, x0)]
    c10 = coarse[np.ix_(y1, x0)]
    c01 = coarse[np.ix_(y0, x1)]
    c11 = coarse[np.ix_(y1, x1)]
    top = c00 * (1.0 - fx) + c01 * fx
    bot = c10 * (1.0 - fx) + c11 * fx
    return top * (1.0 - fy) + bot * fy


def _periodic_fbm(h: int, w: int, seed: int, octaves: list[tuple[int, float]]) -> np.ndarray:
    acc = np.zeros((h, w), dtype=np.float32)
    w_sum = 0.0
    for idx, (freq, amp) in enumerate(octaves):
        acc += _periodic_noise(h, w, freq, freq, seed + idx * 97) * amp
        w_sum += amp
    return acc / max(1e-5, w_sum)


def _draw_wrapped_crack(draw: ImageDraw.ImageDraw, size: int, pts: list[tuple[float, float]], col: tuple[int, int, int, int], width: int) -> None:
    for ox in (-size, 0, size):
        for oy in (-size, 0, size):
            shifted = [(x + ox, y + oy) for (x, y) in pts]
            draw.line(shifted, fill=col, width=width)


def build_worn_asphalt(size: int = 384) -> Image.Image:
    """1990s weathered Chinese town worn asphalt/tarmac (破旧沥青马路)."""
    macro = _periodic_fbm(size, size, 101, [(3, 1.0), (7, 0.55), (14, 0.25)])
    mid = _periodic_fbm(size, size, 202, [(16, 1.0), (32, 0.6)])
    grit = _periodic_fbm(size, size, 303, [(64, 1.0), (128, 0.65)])

    # Warm charcoal-slate weathered tarmac base
    base_r = np.full((size, size), 124.0, dtype=np.float32)
    base_g = np.full((size, size), 124.0, dtype=np.float32)
    base_b = np.full((size, size), 120.0, dtype=np.float32)

    # Macro wear patches (subtle lighter sunlit wear / darker damp tar patches)
    delta_macro = (macro - 0.5) * 24.0
    delta_mid = (mid - 0.5) * 14.0
    delta_grit = (grit - 0.5) * 16.0

    # Subtle dusty warm ochre wear pockets
    dust_mask = np.clip((macro - 0.58) * 1.8, 0.0, 0.55)
    r = base_r + delta_macro + delta_mid + delta_grit + dust_mask * 9.0
    g = base_g + delta_macro + delta_mid + delta_grit + dust_mask * 6.0
    b = base_b + delta_macro * 0.92 + delta_mid + delta_grit

    arr = np.dstack([np.clip(r, 60, 200), np.clip(g, 60, 200), np.clip(b, 60, 195), np.full((size, size), 255.0)]).astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")
    overlay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)

    # Subtle hand-drawn hairline tarmac cracks wrapped across tile boundaries
    rng = np.random.default_rng(404)
    for _ in range(5):
        x = float(rng.uniform(0, size))
        y = float(rng.uniform(0, size))
        ang = float(rng.uniform(0, np.pi * 2.0))
        pts = [(x, y)]
        segs = int(rng.integers(4, 8))
        for _s in range(segs):
            ang += float(rng.uniform(-0.48, 0.48))
            step = float(rng.uniform(10.0, 20.0))
            x += np.cos(ang) * step
            y += np.sin(ang) * step
            pts.append((x, y))
        _draw_wrapped_crack(odraw, size, pts, (62, 58, 54, 92), width=1)

    # Small scattered aggregate pebbles / dark tar flecks
    for _ in range(180):
        px = float(rng.uniform(0, size))
        py = float(rng.uniform(0, size))
        rad = float(rng.uniform(1.0, 2.2))
        light = bool(rng.random() < 0.45)
        col = (146, 142, 134, 75) if light else (72, 70, 68, 82)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                if -6 <= px + ox <= size + 6 and -6 <= py + oy <= size + 6:
                    odraw.ellipse([px + ox - rad, py + oy - rad, px + ox + rad, py + oy + rad], fill=col)

    out = Image.alpha_composite(img, overlay)
    return out


def build_redbrick_paver(size: int = 640) -> Image.Image:
    """1990s storefront sidewalk flat staggered red-clay pavers (店前红砖地砖), toroidally seamless."""
    cols = 16 if size >= 640 else 8
    rows = 32 if size >= 640 else 16
    bw = size / float(cols)   # 40px wide
    bh = size / float(rows)   # 20px tall -> classic flat 2:1 pedestrian clay brick seen straight down!

    ss = 2
    pad = 32
    full_1x = size + 2 * pad
    full_ss = full_1x * ss

    # Warm dusty sandy-gray mortar bed (strictly periodic before padding)
    mortar_noise = _periodic_fbm(size, size, 512, [(8, 1.0), (24, 0.7), (48, 0.4)])
    idx_1x = np.arange(-pad, size + pad) % size
    mn_pad = mortar_noise[np.ix_(idx_1x, idx_1x)]
    mr = 136.0 + (mn_pad - 0.5) * 24.0
    mg = 126.0 + (mn_pad - 0.5) * 20.0
    mb = 112.0 + (mn_pad - 0.5) * 16.0
    mortar_1x = Image.fromarray(
        np.dstack([np.clip(mr, 0, 255), np.clip(mg, 0, 255), np.clip(mb, 0, 255), np.full((full_1x, full_1x), 255.0)]).astype(np.uint8),
        "RGBA",
    )
    canvas = mortar_1x.resize((full_ss, full_ss), Image.Resampling.BILINEAR)
    draw = ImageDraw.Draw(canvas, "RGBA")
    rng = np.random.default_rng(618)

    # Pre-assign calm, natural terracotta clay shades across wrapped grid
    shade_grid = {}
    for rr in range(rows):
        for cc in range(cols):
            shade_grid[(rr, cc)] = (
                int(np.clip(164 + rng.normal(0, 7), 144, 182)),
                int(np.clip(99 + rng.normal(0, 5), 86, 114)),
                int(np.clip(78 + rng.normal(0, 5), 66, 92)),
            )

    gap = 3.0
    for rr in range(-2, rows + 3):
        stagger = (bw * 0.5) if (rr % 2 == 1) else 0.0
        for cc in range(-2, cols + 3):
            base_col = shade_grid[(rr % rows, cc % cols)]
            x0 = (cc * bw + stagger + gap * 0.5 + pad) * ss
            y0 = (rr * bh + gap * 0.5 + pad) * ss
            x1 = (cc * bw + stagger + bw - gap * 0.5 + pad) * ss - 1.0
            y1 = (rr * bh + bh - gap * 0.5 + pad) * ss - 1.0
            if x1 < 0 or x0 >= full_ss or y1 < 0 or y0 >= full_ss:
                continue
            draw.rounded_rectangle([x0, y0, x1, y1], radius=4, fill=base_col + (255,), outline=(78, 54, 46, 155), width=2)
            hi = (min(255, base_col[0] + 12), min(255, base_col[1] + 10), min(255, base_col[2] + 8), 120)
            lo = (max(0, base_col[0] - 14), max(0, base_col[1] - 11), max(0, base_col[2] - 10), 110)
            draw.line([(x0 + 4, y0 + 2), (x1 - 4, y0 + 2)], fill=hi, width=2)
            draw.line([(x0 + 4, y1 - 2), (x1 - 4, y1 - 2)], fill=lo, width=2)

    down = canvas.resize((full_1x, full_1x), Image.Resampling.LANCZOS)
    img = down.crop((pad, pad, pad + size, pad + size))

    # Subtle periodic clay texture grain & broad warmth wash
    out_arr = np.array(img, dtype=np.float32)
    broad_warm = _periodic_fbm(size, size, 771, [(4, 1.0), (8, 0.55)])
    clay_grain = _periodic_fbm(size, size, 777, [(16, 1.0), (40, 0.7), (80, 0.5)])
    out_arr[:, :, :3] += ((clay_grain - 0.5) * 12.0 + (broad_warm - 0.5) * 8.0)[:, :, None]
    out_arr[:, :, 3] = 255.0
    return Image.fromarray(np.clip(out_arr, 0, 255).astype(np.uint8), "RGBA")


def build_outer_paver(size: int = 512) -> Image.Image:
    """Unified Jiangnan weathered limestone/bluestone flagstone paving (江南青石板铺装), toroidally seamless."""
    ss = 2
    pad = 40
    full_1x = size + 2 * pad
    full_ss = full_1x * ss

    # Warm dusty stone mortar bed (periodic)
    mortar_noise = _periodic_fbm(size, size, 1201, [(6, 1.0), (18, 0.65), (42, 0.35)])
    idx_1x = np.arange(-pad, size + pad) % size
    mn_pad = mortar_noise[np.ix_(idx_1x, idx_1x)]
    mr = 117.0 + (mn_pad - 0.5) * 18.0
    mg = 111.0 + (mn_pad - 0.5) * 16.0
    mb = 101.0 + (mn_pad - 0.5) * 14.0
    mortar_1x = Image.fromarray(
        np.dstack([np.clip(mr, 0, 255), np.clip(mg, 0, 255), np.clip(mb, 0, 255), np.full((full_1x, full_1x), 255.0)]).astype(np.uint8),
        "RGBA",
    )
    canvas = mortar_1x.resize((full_ss, full_ss), Image.Resampling.BILINEAR)
    draw = ImageDraw.Draw(canvas, "RGBA")

    # 8 staggered ashlar courses of 64px height; each row's widths sum to 512
    row_layouts = [
        (0.0, [128.0, 96.0, 160.0, 128.0]),
        (48.0, [96.0, 128.0, 96.0, 128.0, 64.0]),
        (16.0, [160.0, 96.0, 128.0, 128.0]),
        (80.0, [64.0, 128.0, 160.0, 96.0, 64.0]),
        (32.0, [128.0, 128.0, 96.0, 160.0]),
        (64.0, [96.0, 160.0, 128.0, 64.0, 64.0]),
        (24.0, [128.0, 96.0, 128.0, 160.0]),
        (56.0, [160.0, 64.0, 128.0, 96.0, 64.0]),
    ]
    rows = len(row_layouts)
    row_h = size / float(rows)  # 64px

    rng = np.random.default_rng(1319)
    # Pre-assign deterministic calm limestone/bluestone shades and subtle corner jitter per stone
    stone_meta: dict[tuple[int, int], tuple[tuple[int, int, int], list[tuple[float, float]]]] = {}
    for rr in range(rows):
        widths = row_layouts[rr][1]
        for cc in range(len(widths)):
            dr = int(rng.normal(0.0, 4.0))
            col = (
                int(np.clip(155 + dr + rng.normal(0, 1.8), 144, 168)),
                int(np.clip(149 + dr + rng.normal(0, 1.8), 138, 162)),
                int(np.clip(137 + dr * 0.9 + rng.normal(0, 1.8), 126, 149)),
            )
            # 12 deterministic edge wobble offsets (3 per edge)
            wobbles = [(float(rng.uniform(-0.75, 0.75)), float(rng.uniform(-0.75, 0.75))) for _ in range(12)]
            stone_meta[(rr, cc)] = (col, wobbles)

    gap = 3.6
    for rr in range(-1, rows + 2):
        r_idx = rr % rows
        x_off, widths = row_layouts[r_idx]
        n_cols = len(widths)
        # Compute cumulative x start within tile
        xs_cum = [0.0]
        for w_val in widths:
            xs_cum.append(xs_cum[-1] + w_val)

        for rep in (-1, 0, 1):
            for cc in range(n_cols):
                col, wobbles = stone_meta[(r_idx, cc)]
                sx0 = rep * size + x_off + xs_cum[cc] + gap * 0.5
                sx1 = rep * size + x_off + xs_cum[cc + 1] - gap * 0.5
                sy0 = rr * row_h + gap * 0.5
                sy1 = (rr + 1) * row_h - gap * 0.5
                if sx1 < -pad or sx0 > size + pad or sy1 < -pad or sy0 > size + pad:
                    continue

                # Build organic hand-drawn polygon with subtle edge wobble
                pts_1x = [
                    (sx0 + 1.5, sy0 + 1.5),
                    (sx0 + (sx1 - sx0) * 0.33 + wobbles[0][0], sy0 + wobbles[0][1]),
                    (sx0 + (sx1 - sx0) * 0.67 + wobbles[1][0], sy0 + wobbles[1][1]),
                    (sx1 - 1.5, sy0 + 1.5),
                    (sx1 + wobbles[3][0], sy0 + (sy1 - sy0) * 0.35 + wobbles[3][1]),
                    (sx1 + wobbles[4][0], sy0 + (sy1 - sy0) * 0.68 + wobbles[4][1]),
                    (sx1 - 1.5, sy1 - 1.5),
                    (sx0 + (sx1 - sx0) * 0.67 + wobbles[6][0], sy1 + wobbles[6][1]),
                    (sx0 + (sx1 - sx0) * 0.33 + wobbles[7][0], sy1 + wobbles[7][1]),
                    (sx0 + 1.5, sy1 - 1.5),
                    (sx0 + wobbles[9][0], sy0 + (sy1 - sy0) * 0.68 + wobbles[9][1]),
                    (sx0 + wobbles[10][0], sy0 + (sy1 - sy0) * 0.35 + wobbles[10][1]),
                ]
                pts_ss = [((px + pad) * ss, (py + pad) * ss) for (px, py) in pts_1x]
                draw.polygon(pts_ss, fill=col + (255,))
                draw.line(pts_ss + [pts_ss[0]], fill=(92, 86, 77, 132), width=2, joint="curve")

                # Follow wobbled top & bottom edge contours for natural hand-drawn bevels
                hi = (min(255, col[0] + 8), min(255, col[1] + 8), min(255, col[2] + 7), 72)
                lo = (max(0, col[0] - 10), max(0, col[1] - 10), max(0, col[2] - 9), 84)
                top_bev = [((px + pad) * ss, (py + 1.8 + pad) * ss) for (px, py) in pts_1x[0:4]]
                bot_bev = [((px + pad) * ss, (py - 1.8 + pad) * ss) for (px, py) in pts_1x[6:10]]
                draw.line(top_bev, fill=hi, width=2, joint="curve")
                draw.line(bot_bev, fill=lo, width=2, joint="curve")

    down = canvas.resize((full_1x, full_1x), Image.Resampling.LANCZOS)
    img = down.crop((pad, pad, pad + size, pad + size))

    # Multi-octave watercolor pigment wash + subtle stone weathering (strictly periodic)
    wash = _periodic_fbm(size, size, 1409, [(3, 1.0), (8, 0.55), (20, 0.30)])
    grit = _periodic_fbm(size, size, 1423, [(36, 1.0), (72, 0.5)])
    arr = np.array(img, dtype=np.float32)
    arr[:, :, :3] += ((wash - 0.5) * 14.0 + (grit - 0.5) * 7.0)[:, :, None]
    arr[:, :, 3] = 255.0
    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")

    # Delicate wrapped hairline stone cracks & faint mossy mortar specks
    overlay = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    odraw = ImageDraw.Draw(overlay)
    for _ in range(7):
        cx = float(rng.uniform(0, size))
        cy = float(rng.uniform(0, size))
        ang = float(rng.uniform(0, np.pi * 2.0))
        pts = [(cx, cy)]
        for _s in range(int(rng.integers(3, 6))):
            ang += float(rng.uniform(-0.55, 0.55))
            step = float(rng.uniform(8.0, 16.0))
            cx += np.cos(ang) * step
            cy += np.sin(ang) * step
            pts.append((cx, cy))
        _draw_wrapped_crack(odraw, size, pts, (88, 82, 74, 46), width=1)

    for _ in range(36):
        px = float(rng.uniform(0, size))
        py = float(rng.uniform(0, size))
        rad = float(rng.uniform(2.5, 6.0))
        col = (126, 132, 108, 24)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                if -10 <= px + ox <= size + 10 and -10 <= py + oy <= size + 10:
                    odraw.ellipse([px + ox - rad, py + oy - rad, px + ox + rad, py + oy + rad], fill=col)

    return Image.alpha_composite(out, overlay)


def build_organic_meadow(size: int = 512) -> Image.Image:
    """Soft Jiangnan watercolor meadow grass with low contrast and zero repeating flower spots."""
    broad = _periodic_fbm(size, size, 901, [(3, 1.0), (6, 0.55), (12, 0.30)])
    mid = _periodic_fbm(size, size, 902, [(18, 1.0), (36, 0.55)])
    fine = _periodic_fbm(size, size, 903, [(64, 1.0)])

    # Muted warm olive-sage Jiangnan watercolor palette
    r = 116.0 + (broad - 0.5) * 24.0 + (mid - 0.5) * 12.0 + (fine - 0.5) * 8.0
    g = 144.0 + (broad - 0.5) * 26.0 + (mid - 0.5) * 14.0 + (fine - 0.5) * 9.0
    b = 84.0 + (broad - 0.5) * 16.0 + (mid - 0.5) * 9.0 + (fine - 0.5) * 6.0

    arr = np.dstack([np.clip(r, 60, 200), np.clip(g, 70, 215), np.clip(b, 45, 165), np.full((size, size), 255.0)]).astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")
    strokes = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(strokes)

    # Delicate fine watercolor grass wisps wrapped toroidally
    rng = np.random.default_rng(955)
    for _ in range(420):
        px = float(rng.uniform(0, size))
        py = float(rng.uniform(0, size))
        dx = float(rng.uniform(-3.0, 3.0))
        dy = float(rng.uniform(5.0, 10.0))
        col = (94, 122, 66, 64) if rng.random() < 0.55 else (142, 168, 102, 58)
        for ox in (-size, 0, size):
            for oy in (-size, 0, size):
                if -14 <= px + ox <= size + 14 and -14 <= py + oy <= size + 14:
                    sdraw.line([(px + ox, py + oy), (px + ox + dx, py + oy - dy)], fill=col, width=2)

    strokes = strokes.filter(ImageFilter.GaussianBlur(radius=0.5))
    return Image.alpha_composite(img, strokes)


def make_2x2_check(tiles: list[tuple[str, Image.Image]], out_path: Path) -> None:
    cell = 340
    pad = 14
    W = pad + len(tiles) * (cell + pad)
    H = 44 + cell + pad
    sheet = Image.new("RGB", (W, H), (242, 236, 224))
    draw = ImageDraw.Draw(sheet)
    draw.text((pad, 12), "V6 Seamless 2x2 Tile Verification (Worn Asphalt | Red-Brick Sidewalk | Outer Stone Paver)", fill=(44, 34, 30))

    for i, (title, im) in enumerate(tiles):
        x0 = pad + i * (cell + pad)
        y0 = 40
        tiled = Image.new("RGBA", (im.width * 2, im.height * 2))
        for ty in range(2):
            for tx in range(2):
                tiled.paste(im, (tx * im.width, ty * im.height))
        thumb = tiled.resize((cell, cell), Image.Resampling.LANCZOS).convert("RGB")
        sheet.paste(thumb, (x0, y0))
        draw.rectangle([x0, y0, x0 + cell, y0 + cell], outline=(44, 34, 30), width=2)
        draw.rectangle([x0 + 4, y0 + 4, x0 + 235, y0 + 24], fill=(255, 255, 255))
        draw.text((x0 + 8, y0 + 8), title, fill=(40, 32, 28))
    sheet.save(out_path)


def _toroidal_edge_diff(im: Image.Image) -> tuple[float, float]:
    arr = np.asarray(im.convert("RGB"), dtype=np.float32)
    diff_lr = float(np.mean(np.abs(arr[:, 0, :] - arr[:, -1, :])))
    diff_tb = float(np.mean(np.abs(arr[0, :, :] - arr[-1, :, :])))
    return diff_lr, diff_tb


def main() -> None:
    TILES_DIR.mkdir(parents=True, exist_ok=True)
    REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    asphalt = build_worn_asphalt(384)
    redbrick = build_redbrick_paver(640)
    outer_paver = build_outer_paver(512)
    meadow = build_organic_meadow(512)

    asphalt.save(TILES_DIR / "tile_worn_asphalt.png")
    redbrick.save(TILES_DIR / "tile_redbrick_paver.png")
    outer_paver.save(TILES_DIR / "tile_outer_paver.png")
    meadow.save(TILES_DIR / "tile_organic_meadow.png")

    for name, im in (("tile_worn_asphalt", asphalt), ("tile_redbrick_paver", redbrick), ("tile_outer_paver", outer_paver)):
        dlr, dtb = _toroidal_edge_diff(im)
        mrgb = np.asarray(im.convert("RGB"), dtype=np.float32).mean(axis=(0, 1))
        print(f"{name}: size={im.size} mean_rgb={np.round(mrgb, 1).tolist()} diff_LR={dlr:.3f} diff_TB={dtb:.3f}")

    qa_path = REVIEW_DIR / "00_ground_tiles_qa.png"
    make_2x2_check(
        [
            ("tile_worn_asphalt (384)", asphalt),
            ("tile_redbrick_paver (640)", redbrick),
            ("tile_outer_paver (512)", outer_paver),
        ],
        qa_path,
    )
    print(f"V6_TILES_BUILT QA={qa_path}")


if __name__ == "__main__":
    main()
