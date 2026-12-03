#!/usr/bin/env python3
"""
M1 Eastward-style pixel-art slicing, quantization, and integer nearest-neighbor
exporter for Shuangqiao 1998.

Enforces a unified texel density of 1 logical art pixel = 2 world units across
characters, portraits, furniture, yard props, farm plots/crops, tools, and tiles.
"""

from __future__ import annotations

import os
from collections import deque
from typing import Iterable

import numpy as np
from PIL import Image, ImageDraw

ROOT = "/Users/zhangcong/project/shuangqiao"
ART_DIR = "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30"
OUT_BASE = os.path.join(ROOT, "assets", "sprites_2d")
SCRATCH_DIR = os.path.join(ART_DIR, "scratch")


def src_path(name: str) -> str:
    return os.path.join(ART_DIR, name)


def dst_path(*parts: str) -> str:
    p = os.path.join(OUT_BASE, *parts)
    os.makedirs(os.path.dirname(p), exist_ok=True)
    return p


def _sample_corner_bg(rgb: np.ndarray) -> np.ndarray:
    h, w, _ = rgb.shape
    pts = [
        rgb[2, 2],
        rgb[2, w - 3],
        rgb[h - 3, 2],
        rgb[h - 3, w - 3],
    ]
    return np.median(np.array(pts, dtype=np.float32), axis=0)


def remove_bg_flood(
    img: Image.Image,
    tol: float = 38.0,
    remove_interior_holes: bool = False,
    hole_tol: float = 18.0,
    hole_luma: float = 200.0,
    keep_largest_cc: bool = False,
    min_cc_ratio: float = 0.02,
    anchor_pt: tuple[int, int] | None = None,
    bg_override: tuple[int, int, int] | None = None,
) -> Image.Image:
    """Removes uniform light backdrop via border flood-fill, optionally pruning small specks."""
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    rgb = rgba[:, :, :3].astype(np.float32)
    h, w = rgb.shape[:2]
    bg_col = np.array(bg_override, dtype=np.float32) if bg_override is not None else _sample_corner_bg(rgb)

    dist = np.linalg.norm(rgb - bg_col[None, None, :], axis=2)
    # Also guard against dark outlines ever being considered bg
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    is_bg_cand = (dist <= tol) & (luma >= 175.0)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_bg_cand[h - 1, x]:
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

    if remove_interior_holes:
        holes = (~visited) & (dist <= hole_tol) & (luma >= hole_luma)
        visited |= holes

    fg = ~visited

    # Prune 1px warm anti-aliased fringe halos touching transparent pixels
    dilated_bg = visited.copy()
    dilated_bg[1:, :] |= visited[:-1, :]
    dilated_bg[:-1, :] |= visited[1:, :]
    dilated_bg[:, 1:] |= visited[:, :-1]
    dilated_bg[:, :-1] |= visited[:, 1:]
    fringe = fg & dilated_bg & (dist <= tol * 1.18) & (luma >= 188.0)
    fg[fringe] = False

    if keep_largest_cc or min_cc_ratio > 0.0:
        comp_id = np.zeros((h, w), dtype=np.int32)
        comps: list[tuple[int, int, int, int, int]] = []  # (cid, area, minx, miny, hits_anchor)
        cid = 0
        for y in range(h):
            for x in range(w):
                if fg[y, x] and comp_id[y, x] == 0:
                    cid += 1
                    cq: deque[tuple[int, int]] = deque([(y, x)])
                    comp_id[y, x] = cid
                    pts: list[tuple[int, int]] = []
                    hits = 0
                    while cq:
                        py, px = cq.popleft()
                        pts.append((py, px))
                        if anchor_pt is not None and abs(px - anchor_pt[0]) <= 12 and abs(py - anchor_pt[1]) <= 12:
                            hits = 1
                        for ny in range(max(0, py - 1), min(h, py + 2)):
                            for nx in range(max(0, px - 1), min(w, px + 2)):
                                if fg[ny, nx] and comp_id[ny, nx] == 0:
                                    comp_id[ny, nx] = cid
                                    cq.append((ny, nx))
                    comps.append((cid, len(pts), x, y, hits))
        if comps:
            max_area = max(c[1] for c in comps)
            keep_ids = set()
            if keep_largest_cc:
                if anchor_pt is not None and any(c[4] == 1 for c in comps):
                    best = max((c for c in comps if c[4] == 1), key=lambda c: c[1])
                else:
                    best = max(comps, key=lambda c: c[1])
                keep_ids.add(best[0])
            else:
                thresh = max(12, int(max_area * min_cc_ratio))
                for c in comps:
                    if c[1] >= thresh:
                        keep_ids.add(c[0])
            fg = np.isin(comp_id, list(keep_ids))

    rgba[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    return Image.fromarray(rgba, mode="RGBA")


def crop_tight(img: Image.Image, pad: int = 2) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        return img
    x0 = max(0, bbox[0] - pad)
    y0 = max(0, bbox[1] - pad)
    x1 = min(img.width, bbox[2] + pad)
    y1 = min(img.height, bbox[3] + pad)
    return img.crop((x0, y0, x1, y1))


def pixel_quantize(
    img: Image.Image,
    art_w: int,
    art_h: int,
    colors: int = 44,
    out_scale: int = 2,
) -> Image.Image:
    """Downsamples RGBA cleanly onto an exact (art_w x art_h) pixel grid with binary alpha and palette lock."""
    # Split RGB & alpha so transparent black never bleeds into dark outlines
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    alpha_img = Image.fromarray(rgba[:, :, 3], mode="L")
    # Fill transparent regions with nearest foreground color before BOX downscale
    rgb_arr = rgba[:, :, :3].copy()
    mask = rgba[:, :, 3] > 0
    if np.any(mask) and not np.all(mask):
        # Iterative 2-pass dilation fills edge neighbors cleanly without darkening outlines
        fg_rgb = rgb_arr.copy()
        filled = mask.copy()
        for _ in range(4):
            for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
                sy = slice(max(0, dy), h_end(fg_rgb.shape[0], dy))
                ty = slice(max(0, -dy), h_end(fg_rgb.shape[0], -dy))
                sx = slice(max(0, dx), h_end(fg_rgb.shape[1], dx))
                tx = slice(max(0, -dx), h_end(fg_rgb.shape[1], -dx))
                upd = (~filled[ty, tx]) & filled[sy, sx]
                fg_rgb[ty, tx][upd] = fg_rgb[sy, sx][upd]
                filled[ty, tx] |= upd
        rgb_img = Image.fromarray(fg_rgb, mode="RGB")
    else:
        rgb_img = Image.fromarray(rgb_arr, mode="RGB")

    # Sharp downsampling: HAMMING/NEAREST keeps pixel grid crisp while BOX averages cleanly without halo
    small_rgb = rgb_img.resize((art_w, art_h), Image.Resampling.BILINEAR if art_w * 2 < img.width else Image.Resampling.NEAREST)
    small_a = alpha_img.resize((art_w, art_h), Image.Resampling.BILINEAR if art_w * 2 < img.width else Image.Resampling.NEAREST)

    if colors > 0:
        # Quantize only opaque pixels so transparent color doesn't waste palette slots
        q_rgb = small_rgb.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    else:
        q_rgb = small_rgb

    q_arr = np.array(q_rgb, dtype=np.uint8)
    a_arr = np.where(np.array(small_a, dtype=np.uint8) >= 120, 255, 0).astype(np.uint8)
    out_small = np.dstack([q_arr, a_arr])
    out_img = Image.fromarray(out_small, mode="RGBA")
    if out_scale > 1:
        out_img = out_img.resize((art_w * out_scale, art_h * out_scale), Image.Resampling.NEAREST)
    return out_img


def h_end(size: int, d: int) -> int:
    return size + d if d < 0 else size


def fit_sprite_to_frame(
    sprite_rgba: Image.Image,
    frame_art_size: int = 64,
    target_art_h: int = 50,
    foot_art_y: int = 60,
    max_art_w: int = 58,
    colors: int = 44,
    out_scale: int = 4,
) -> Image.Image:
    """Places an isolated sprite into a (64x64) art pixel frame anchored at foot_art_y."""
    tight = crop_tight(sprite_rgba, pad=0)
    if tight.getbbox() is None:
        return Image.new("RGBA", (frame_art_size * out_scale, frame_art_size * out_scale), (0, 0, 0, 0))
    scale = target_art_h / max(1, tight.height)
    new_w = max(8, int(round(tight.width * scale)))
    new_h = max(8, target_art_h)
    if new_w > max_art_w:
        scale2 = max_art_w / new_w
        new_w = max_art_w
        new_h = max(8, int(round(new_h * scale2)))
    q_sprite = pixel_quantize(tight, new_w, new_h, colors=colors, out_scale=1)
    canvas = Image.new("RGBA", (frame_art_size, frame_art_size), (0, 0, 0, 0))
    px = (frame_art_size - new_w) // 2
    py = max(0, min(frame_art_size - new_h, foot_art_y - new_h))
    canvas.paste(q_sprite, (px, py), q_sprite)
    return canvas.resize((frame_art_size * out_scale, frame_art_size * out_scale), Image.Resampling.NEAREST)


def slice_character_grid(
    img: Image.Image,
    cols: int,
    rows: int,
    flip_cells: set[tuple[int, int]] | None = None,
    target_art_h: int = 50,
    foot_art_y: int = 60,
) -> Image.Image:
    """Slices a clean cols x rows character sheet into exact (256*cols x 256*rows) sheet."""
    w, h = img.size
    cell_w = w / cols
    cell_h = h / rows
    out = Image.new("RGBA", (cols * 256, rows * 256), (0, 0, 0, 0))
    # First normalize all non-empty cells and determine a consistent reference height scale per sheet
    cleaned_cells: list[tuple[int, int, Image.Image]] = []
    heights: list[int] = []
    for r in range(rows):
        for c in range(cols):
            x0 = int(round(c * cell_w))
            y0 = int(round(r * cell_h))
            x1 = int(round((c + 1) * cell_w))
            y1 = int(round((r + 1) * cell_h))
            cell = img.crop((x0, y0, x1, y1))
            fg = remove_bg_flood(cell, tol=38.0, remove_interior_holes=False, keep_largest_cc=True)
            if flip_cells and (r, c) in flip_cells:
                fg = fg.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
            tight = crop_tight(fg, pad=0)
            cleaned_cells.append((r, c, tight))
            if tight.height > 20:
                heights.append(tight.height)

    median_h = float(np.median(heights)) if heights else 160.0
    for r, c, tight in cleaned_cells:
        # Preserve small relative vertical height differences (e.g. stride vs idle, or raised hoe tool)
        rel_h = int(round(target_art_h * (tight.height / max(1.0, median_h))))
        rel_h = max(24, min(54, rel_h))
        frame = fit_sprite_to_frame(
            tight,
            frame_art_size=64,
            target_art_h=rel_h,
            foot_art_y=foot_art_y,
            max_art_w=58,
            colors=42,
            out_scale=4,
        )
        out.paste(frame, (c * 256, r * 256), frame)
    return out


def make_seamless_wood_floor(patch: Image.Image, art_size: int = 128, colors: int = 32, out_scale: int = 4) -> Image.Image:
    """
    Produces a zero-vertical-seam periodic horizontal plank tile by wrapping planks along X
    independently of Y, avoiding cross-plank vertical mottled stripes.
    """
    pw, ph = patch.size
    mx, my = int(pw * 0.06), int(ph * 0.06)
    inner = patch.crop((mx, my, pw - mx, ph - my)).convert("RGB").resize((art_size, art_size), Image.Resampling.BILINEAR)
    q = inner.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    arr = np.array(q, dtype=np.uint8)
    # Periodic horizontal wrap only along X (rolled by 64 px) + smooth top/bottom row wrap along Y
    half = art_size // 2
    shift_x = np.roll(arr, half, axis=1)
    rng = np.random.default_rng(1998)
    xx = np.arange(art_size)[None, :]
    edge_dx = np.minimum(xx, art_size - 1 - xx)
    prob_x = np.clip(1.0 - edge_dx / 10.0, 0.0, 1.0) ** 1.4
    coarse = rng.random((art_size, art_size // 2))
    noise_x = np.repeat(coarse, 2, axis=1)
    arr = np.where((noise_x < prob_x)[:, :, None], shift_x, arr)
    # Wrap top/bottom plank boundary over 4 art pixels
    shift_y = np.roll(arr, half, axis=0)
    yy = np.arange(art_size)[:, None]
    edge_dy = np.minimum(yy, art_size - 1 - yy)
    prob_y = np.clip(1.0 - edge_dy / 5.0, 0.0, 1.0) ** 1.5
    noise_y = rng.random((art_size, art_size))
    arr = np.where((noise_y < prob_y)[:, :, None], shift_y, arr)
    out_rgba = np.dstack([arr, np.full((art_size, art_size), 255, dtype=np.uint8)])
    return Image.fromarray(out_rgba, mode="RGBA").resize((art_size * out_scale, art_size * out_scale), Image.Resampling.NEAREST)


def make_seamless_pixel_tile(
    patch: Image.Image,
    art_size: int = 128,
    colors: int = 36,
    out_scale: int = 4,
    seed: int = 1998,
) -> Image.Image:
    """
    Quantizes a ground swatch to (art_size x art_size) logical pixels and applies a crisp
    pixel-level staggered cellular wrap blend along boundaries (zero blur, zero grid seams).
    """
    # Crop safe inner 86% to dodge any neighbor edge bleed
    pw, ph = patch.size
    mx = int(pw * 0.07)
    my = int(ph * 0.07)
    inner = patch.crop((mx, my, pw - mx, ph - my)).convert("RGB")
    base = inner.resize((art_size, art_size), Image.Resampling.BILINEAR)
    q = base.quantize(colors=colors, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE).convert("RGB")
    arr = np.array(q, dtype=np.uint8)

    # Periodic offset by half-tile
    half = art_size // 2
    shifted = np.roll(np.roll(arr, half, axis=0), half, axis=1)

    # Pixel-accurate cellular/Bayer-style stochastic mask near center seam of shifted seams
    # Wait: edges of `arr` wrap to each other. In `shifted`, the edge pixels sit inside center lines!
    # So we blend along a 14-art-px margin near edges using `shifted` (whose middle is clean!) with discrete binary probability!
    rng = np.random.default_rng(seed)
    yy, xx = np.mgrid[0:art_size, 0:art_size]
    dx = np.minimum(xx, art_size - 1 - xx)
    dy = np.minimum(yy, art_size - 1 - yy)
    edge_d = np.minimum(dx, dy)
    band = 14.0
    # Smoothly increasing chance of pulling from `shifted` right at the outer border
    prob = np.clip(1.0 - edge_d / band, 0.0, 1.0) ** 1.35
    # 2x2 pixel clump noise so clusters feel chunky like natural pixel tiles rather than 1px salt-pepper
    coarse = rng.random((art_size // 2, art_size // 2))
    noise = np.repeat(np.repeat(coarse, 2, axis=0), 2, axis=1)
    choose_shifted = noise < prob
    blended = np.where(choose_shifted[:, :, None], shifted, arr)

    out_rgba = np.dstack([blended, np.full((art_size, art_size), 255, dtype=np.uint8)])
    img_small = Image.fromarray(out_rgba, mode="RGBA")
    return img_small.resize((art_size * out_scale, art_size * out_scale), Image.Resampling.NEAREST)


def export_prop_by_target_w(
    raw_crop: Image.Image,
    target_w: int,
    out_scale: int = 2,
    tol: float = 36.0,
    remove_interior_holes: bool = False,
    hole_tol: float = 18.0,
    hole_luma: float = 200.0,
    keep_largest_cc: bool = False,
    min_cc_ratio: float = 0.02,
    colors: int = 48,
    anchor_pt: tuple[int, int] | None = None,
    bg_override: tuple[int, int, int] | None = None,
) -> Image.Image:
    fg = remove_bg_flood(
        raw_crop,
        tol=tol,
        remove_interior_holes=remove_interior_holes,
        hole_tol=hole_tol,
        hole_luma=hole_luma,
        keep_largest_cc=keep_largest_cc,
        min_cc_ratio=min_cc_ratio,
        anchor_pt=anchor_pt,
        bg_override=bg_override,
    )
    tight = crop_tight(fg, pad=0)
    art_w = max(8, int(round(target_w / out_scale)))
    art_h = max(8, int(round(art_w * tight.height / max(1, tight.width))))
    return pixel_quantize(tight, art_w, art_h, colors=colors, out_scale=out_scale)


def build_bamboo_fence_v(h_fence: Image.Image) -> Image.Image:
    """Synthesizes crisp vertical bamboo fence (64x716) matching horizontal fence's palette."""
    # Target: 32x358 art pixels upscaled 2x -> 64x716 PNG
    # Sample palette colors from h_fence
    h_arr = np.array(h_fence, dtype=np.uint8)
    opaque = h_arr[h_arr[:, :, 3] > 0][:, :3]
    dark_out = (44, 30, 22, 255)
    # Extract sorted lightness tones from opaque bamboo pixels
    luma = 0.299 * opaque[:, 0] + 0.587 * opaque[:, 1] + 0.114 * opaque[:, 2]
    b_dark = tuple(int(v) for v in np.median(opaque[(luma > 60) & (luma < 115)], axis=0)) + (255,) if np.any((luma > 60) & (luma < 115)) else (112, 86, 52, 255)
    b_mid = tuple(int(v) for v in np.median(opaque[(luma >= 115) & (luma < 165)], axis=0)) + (255,) if np.any((luma >= 115) & (luma < 165)) else (164, 134, 78, 255)
    b_light = tuple(int(v) for v in np.median(opaque[luma >= 165], axis=0)) + (255,) if np.any(luma >= 165) else (206, 178, 108, 255)
    tie_col = (78, 56, 36, 255)

    aw, ah = 32, 358
    can = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    px = can.load()

    # Two thin vertical bamboo slats slightly staggered for ortho thickness + sturdy posts every 36 art px
    # Main vertical rail at x=12..19 (8px wide with 3D cylinder shading)
    for y in range(2, ah - 2):
        px[12, y] = dark_out
        px[13, y] = b_light
        px[14, y] = b_light
        px[15, y] = b_mid
        px[16, y] = b_mid
        px[17, y] = b_dark
        px[18, y] = dark_out
        # Thin side rail shadow/slat
        px[9, y] = dark_out
        px[10, y] = b_dark
        px[11, y] = dark_out
        if y % 18 == 0:
            for kx in range(12, 19):
                px[kx, y] = tie_col

    # Sturdy bamboo fence posts every 44 art px
    post_ys = list(range(6, ah - 18, 44)) + [ah - 18]
    for py in post_ys:
        # Ground drop shadow on left/right base
        for sy in range(py + 10, min(ah, py + 15)):
            for sx in range(6, 24):
                if px[sx, sy][3] == 0:
                    px[sx, sy] = (44, 32, 22, 110)
        # Vertical post body (x=10..20, h=14)
        for dy in range(14):
            y = py + dy
            for x in range(10, 21):
                if dy == 0 or dy == 13 or x == 10 or x == 20:
                    px[x, y] = dark_out
                elif dy == 1 or dy == 2:
                    px[x, y] = b_light
                elif x <= 14:
                    px[x, y] = b_light if dy < 5 else b_mid
                elif x <= 17:
                    px[x, y] = b_mid
                else:
                    px[x, y] = b_dark
        # Cross lashings
        for x in range(11, 20):
            px[x, py + 4] = tie_col
            px[x, py + 9] = tie_col

    return can.resize((aw * 2, ah * 2), Image.Resampling.NEAREST)


def synthesize_seed_sprite() -> Image.Image:
    """Draws crisp pixel scattered seeds on transparent backdrop (40x40 art px * 2 = 80x80)."""
    aw, ah = 40, 40
    can = Image.new("RGBA", (aw, ah), (0, 0, 0, 0))
    px = can.load()
    out = (58, 38, 24, 255)
    seed_hi = (242, 214, 134, 255)
    seed_mid = (212, 174, 88, 255)
    coords = [
        (10, 12), (17, 10), (26, 13), (31, 18),
        (12, 21), (20, 19), (24, 25), (14, 29),
        (29, 28), (19, 28), (8, 26), (22, 13),
    ]
    for cx, cy in coords:
        for dx, dy in ((-1, 0), (2, 0), (0, -1), (1, -1), (0, 1), (1, 1)):
            px[cx + dx, cy + dy] = out
        px[cx, cy] = seed_hi
        px[cx + 1, cy] = seed_mid
    return can.resize((aw * 2, ah * 2), Image.Resampling.NEAREST)


def build_clean_soil_swatch(box_crop: Image.Image, seed: int) -> Image.Image:
    """Extracts the rich inner furrowed soil inside a wooden raised bed box (44x42 art px * 2 = 88x84)."""
    # Inner soil sits inside approx x=20%..80%, y=20%..80% of the wooden box crop
    w, h = box_crop.size
    inner = box_crop.crop((int(w * 0.18), int(h * 0.18), int(w * 0.82), int(h * 0.80)))
    # Border with crisp dark-brown furrowed edge frame so each tilled cell sits cleanly inside the raised bed
    q = pixel_quantize(inner.convert("RGBA"), 42, 40, colors=32, out_scale=1)
    can = Image.new("RGBA", (44, 42), (0, 0, 0, 0))
    can.paste(q, (1, 1), q)
    # 1px dark earth pixel rim on bottom/sides for tactile plot relief
    draw = ImageDraw.Draw(can)
    draw.rectangle([0, 0, 43, 41], outline=(56, 36, 22, 255))
    return can.resize((88, 84), Image.Resampling.NEAREST)


def extract_plant_above_soil(bed_crop: Image.Image, tol: float = 36.0) -> Image.Image:
    """Extracts the green sprout / mid-growth plant from top of dark soil bed (boxes 5 & 6 of crops sheet)."""
    rgba = np.array(bed_crop.convert("RGBA"), dtype=np.uint8)
    rgb = rgba[:, :, :3].astype(np.float32)
    h, w = rgb.shape[:2]
    x0, y0, x1, y1 = int(w * 0.18), int(h * 0.08), int(w * 0.82), int(h * 0.80)
    sub = rgba[y0:y1, x0:x1].copy()
    sr = sub[:, :, :3].astype(np.float32)
    r, g, b = sr[:, :, 0], sr[:, :, 1], sr[:, :, 2]
    is_green = (g > r + 10.0) & (g > b + 12.0) & (g > 68.0)
    outline = np.zeros_like(is_green)
    for dy in range(-2, 3):
        for dx in range(-2, 3):
            if dx * dx + dy * dy <= 5:
                shifted = np.roll(np.roll(is_green, dy, axis=0), dx, axis=1)
                outline |= shifted
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    keep = is_green | (outline & (luma < 80.0))

    # Connected-component filter directly on boolean `keep` mask (preserve 4 sprouts, drop stray specks)
    sh, sw = keep.shape
    comp_id = np.zeros((sh, sw), dtype=np.int32)
    comps: list[tuple[int, int]] = []
    cid = 0
    for yy in range(sh):
        for xx in range(sw):
            if keep[yy, xx] and comp_id[yy, xx] == 0:
                cid += 1
                cq: deque[tuple[int, int]] = deque([(yy, xx)])
                comp_id[yy, xx] = cid
                area = 0
                while cq:
                    py, px = cq.popleft()
                    area += 1
                    for ny in range(max(0, py - 1), min(sh, py + 2)):
                        for nx in range(max(0, px - 1), min(sw, px + 2)):
                            if keep[ny, nx] and comp_id[ny, nx] == 0:
                                comp_id[ny, nx] = cid
                                cq.append((ny, nx))
                comps.append((cid, area))
    if comps:
        max_area = max(c[1] for c in comps)
        keep_ids = [c[0] for c in comps if c[1] >= max(10, int(max_area * 0.08))]
        keep = np.isin(comp_id, keep_ids)

    sub[:, :, 3] = np.where(keep, 255, 0).astype(np.uint8)
    return crop_tight(Image.fromarray(sub, mode="RGBA"), pad=1)


def generate_contact_sheet(paths: list[tuple[str, str]]) -> None:
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    cols = 6
    cell_w, cell_h = 220, 220
    rows = (len(paths) + cols - 1) // cols
    sheet = Image.new("RGBA", (cols * cell_w, rows * cell_h), (42, 46, 52, 255))
    draw = ImageDraw.Draw(sheet)
    # Checkerboard backdrop inside each preview cell to verify alpha edges cleanly
    for idx, (label, rel_p) in enumerate(paths):
        r = idx // cols
        c = idx % cols
        ox, oy = c * cell_w, r * cell_h
        # Subtle checker
        for cy in range(oy + 10, oy + cell_h - 28, 16):
            for cx in range(ox + 10, ox + cell_w - 10, 16):
                col = (58, 62, 70, 255) if ((cx // 16 + cy // 16) % 2 == 0) else (68, 72, 82, 255)
                draw.rectangle([cx, cy, cx + 15, cy + 15], fill=col)
        im = Image.open(os.path.join(OUT_BASE, rel_p)).convert("RGBA")
        # Crop first frame for sprite sheets so preview is readable
        if im.width >= 1024 and im.height in (256, 768, 1024):
            im = im.crop((0, 0, 256, 256))
        scale = min((cell_w - 24) / max(1, im.width), (cell_h - 42) / max(1, im.height))
        pw = max(1, int(round(im.width * scale)))
        ph = max(1, int(round(im.height * scale)))
        prev = im.resize((pw, ph), Image.Resampling.NEAREST)
        sheet.paste(prev, (ox + (cell_w - pw) // 2, oy + 12 + (cell_h - 42 - ph) // 2), prev)
        draw.text((ox + 8, oy + cell_h - 20), label[:26], fill=(245, 240, 220, 255))
    sheet.convert("RGB").save(os.path.join(SCRATCH_DIR, "m1_contact_sheet.png"))

    # Also build full character frame inspection sheet (all walk/run/sit/farm/father/sister frames)
    char_sheets = [
        ("player_walk", "player/player_walk_sheet.png", 5, 4),
        ("player_run", "player/player_run_sheet.png", 4, 4),
        ("player_sit", "player/player_sit_sheet.png", 4, 1),
        ("player_farm", "player/player_farm_sheet.png", 4, 3),
        ("father", "npcs/father_sheet.png", 4, 3),
        ("sister", "npcs/sister_sheet.png", 4, 3),
    ]
    total_rows = sum(r for _, _, _, r in char_sheets) + 6
    cs_img = Image.new("RGB", (5 * 96, total_rows * 96), (48, 52, 60))
    cdraw = ImageDraw.Draw(cs_img)
    cy = 0
    for title, rel, cols, rows in char_sheets:
        cdraw.rectangle([0, cy, cs_img.width, cy + 28], fill=(32, 34, 40))
        cdraw.text((10, cy + 8), title, fill=(255, 224, 140))
        cy += 32
        sim = Image.open(os.path.join(OUT_BASE, rel)).convert("RGBA")
        for r in range(rows):
            for c in range(cols):
                fr = sim.crop((c * 256, r * 256, (c + 1) * 256, (r + 1) * 256)).resize((92, 92), Image.Resampling.NEAREST)
                cs_img.paste(fr, (c * 96 + 2, cy + 2), fr)
            cy += 96
    cs_img.crop((0, 0, cs_img.width, cy)).save(os.path.join(SCRATCH_DIR, "m1_chars_contact_sheet.png"))


def main() -> None:
    report_items: list[tuple[str, str]] = []

    # 1. Player Sprite Sheets (Chen Ming v3, 50 art px tall at foot_y=60 -> ~200px per 256px cell)
    walk_src = Image.open(src_path("raw_m1_player_walk_v2_1796283719094.jpg"))
    slice_character_grid(walk_src, 5, 4, target_art_h=50, foot_art_y=60).save(dst_path("player", "player_walk_sheet.png"))
    report_items.append(("player_walk", "player/player_walk_sheet.png"))

    run_src = Image.open(src_path("raw_m1_player_run_v2_1796283829181.jpg"))
    slice_character_grid(run_src, 4, 4, target_art_h=50, foot_art_y=60).save(dst_path("player", "player_run_sheet.png"))
    report_items.append(("player_run", "player/player_run_sheet.png"))

    sit_farm_src = Image.open(src_path("raw_m1_player_sit_farm_1796283899524.jpg"))
    sf_w, sf_h = sit_farm_src.size
    slice_character_grid(sit_farm_src.crop((0, 0, sf_w, sf_h // 4)), 4, 1, target_art_h=50, foot_art_y=60).save(dst_path("player", "player_sit_sheet.png"))
    slice_character_grid(sit_farm_src.crop((0, sf_h // 4, sf_w, sf_h)), 4, 3, target_art_h=50, foot_art_y=60).save(dst_path("player", "player_farm_sheet.png"))
    report_items.append(("player_sit", "player/player_sit_sheet.png"))
    report_items.append(("player_farm", "player/player_farm_sheet.png"))

    # 2. Father & Sister Sheets
    father_src = Image.open(src_path("raw_m1_father_sheet_v2_1796283984151.jpg"))
    # Copy Row 3 (Right-facing) horizontally flipped into Row 2 (Left-facing) so all 4 Left frames face left cleanly!
    fw, fh = father_src.size
    rh = fh // 3
    father_fixed = father_src.copy()
    row3_crop = father_src.crop((0, 2 * rh, fw, fh))
    cw_f = fw // 4
    for c in range(4):
        mir = row3_crop.crop((c * cw_f, 0, (c + 1) * cw_f, row3_crop.height)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        father_fixed.paste(mir, (c * cw_f, rh))
    slice_character_grid(father_fixed, 4, 3, target_art_h=50, foot_art_y=60).save(dst_path("npcs", "father_sheet.png"))
    report_items.append(("father_sheet", "npcs/father_sheet.png"))

    sister_src = Image.open(src_path("raw_m1_sister_sheet_v3_1796284226625.jpg"))
    # Flip Row 2 cols 2,3 (face right -> left) and Row 3 col 1 (face left -> right)
    slice_character_grid(sister_src, 4, 3, flip_cells={(1, 2), (1, 3), (2, 1)}, target_art_h=46, foot_art_y=60).save(dst_path("npcs", "sister_sheet.png"))
    report_items.append(("sister_sheet", "npcs/sister_sheet.png"))

    # 3. 4 Pixel Dialogue Portraits from approved sq_pixel_five_npcs_1796281123722.jpg
    npcs_src = Image.open(src_path("sq_pixel_five_npcs_1796281123722.jpg"))
    # Top row inner portraits (inside wooden frames) across 5 columns of 1376px:
    # Each column center: col_w = 1376/5 = 275.2; let's inspect exact inner frame coordinates by finding wood frame!
    npcs_arr = np.array(npcs_src.convert("RGB"), dtype=np.uint8)
    col_specs = [
        ("portrait_father.png", 0),
        ("portrait_sister.png", 1),
        ("portrait_grandma.png", 2),
        ("portrait_inspector.png", 3),
    ]
    for pname, col_i in col_specs:
        cx = int((col_i + 0.5) * (npcs_src.width / 5.0))
        # Scan top region (y=20..240) to locate inner cream box bounds inside brown frame
        patch = npcs_src.crop((cx - 88, 34, cx + 88, 206))
        # Find tight inner portrait area excluding brown outer wooden border (~12px inside)
        p_arr = np.array(patch, dtype=np.float32)
        bg_ref = p_arr[30, 12]
        # Crop safely inside the frame bezel
        inner = patch.crop((20, 18, patch.width - 20, patch.height - 14))
        q_port = pixel_quantize(inner.convert("RGBA"), 64, 64, colors=48, out_scale=4)
        q_port.save(dst_path("portraits", pname))
        report_items.append((pname, f"portraits/{pname}"))

    # 4. House Furniture (8 PNGs) from raw_m1_house_furn_1 & raw_m1_house_furn_2
    hf1 = Image.open(src_path("raw_m1_house_furn_1_1796284303772.jpg"))
    hw1, hh1 = hf1.size
    furn1_defs = [
        ("furn_wooden_bed.png", (0, 0, hw1 // 2, hh1 // 2), 250, False),
        ("furn_brick_hearth.png", (hw1 // 2, 0, hw1, hh1 // 2), 246, False),
        ("furn_study_desk.png", (0, hh1 // 2, hw1 // 2, hh1), 206, False),
        ("furn_baxian_table.png", (hw1 // 2, hh1 // 2, hw1, hh1), 158, True),
    ]
    for fname, box, tw, holes in furn1_defs:
        export_prop_by_target_w(
            hf1.crop(box), tw, out_scale=2, tol=36.0, remove_interior_holes=holes, hole_tol=18.0, keep_largest_cc=True
        ).save(dst_path("house", fname))
        report_items.append((fname, f"house/{fname}"))

    hf2 = Image.open(src_path("raw_m1_house_furn_2_1796284405068.jpg"))
    hw2, hh2 = hf2.size
    furn2_defs = [
        ("furn_wardrobe.png", (0, 0, hw2 // 2, hh2 // 2), 146, False, 18.0),
        ("furn_ledger_sideboard.png", (hw2 // 2, 0, hw2, hh2 // 2), 152, False, 18.0),
        ("furn_wood_screen.png", (0, hh2 // 2, hw2 // 2, hh2), 176, True, 30.0),
        ("furn_washstand.png", (hw2 // 2, hh2 // 2, hw2, hh2), 96, True, 14.0),
    ]
    for fname, box, tw, holes, htol in furn2_defs:
        export_prop_by_target_w(
            hf2.crop(box), tw, out_scale=2, tol=36.0, remove_interior_holes=holes, hole_tol=htol, keep_largest_cc=True
        ).save(dst_path("house", fname))
        report_items.append((fname, f"house/{fname}"))

    # 5. Yard Structures & Props (9 PNGs)
    # Chen Cottage from sq_pixel_town_buildings_v2_1796281688353.jpg (bottom-right of 3x2 grid)
    bldgs = Image.open(src_path("sq_pixel_town_buildings_v2_1796281688353.jpg"))
    bw, bh = bldgs.size
    cottage_crop = bldgs.crop((int(bw * 0.675), bh // 2 + 12, bw - 8, bh - 8))
    export_prop_by_target_w(
        cottage_crop,
        640,
        out_scale=2,
        tol=34.0,
        remove_interior_holes=False,
        keep_largest_cc=True,
        colors=56,
        anchor_pt=(cottage_crop.width // 2, cottage_crop.height // 2),
    ).save(dst_path("yard", "yard_chen_cottage.png"))
    report_items.append(("yard_chen_cottage", "yard/yard_chen_cottage.png"))

    # Extra yard props (tool shed, firewood stack, laundry rack, stone mill) from raw_m1_yard_props_extra
    yp = Image.open(src_path("raw_m1_yard_props_extra_1796284495891.jpg"))
    yw, yh = yp.size
    yp_defs = [
        ("yard_tool_shed.png", (0, 0, yw // 2, yh // 2), 236, False, 16.0),
        ("yard_firewood_stack.png", (yw // 2, 0, yw, yh // 2), 150, True, 26.0),
        ("yard_laundry_rack.png", (0, yh // 2, yw // 2, yh), 176, True, 20.0),
        ("yard_stone_mill.png", (yw // 2, yh // 2, yw, yh), 124, False, 16.0),
    ]
    for fname, box, tw, holes, htol in yp_defs:
        export_prop_by_target_w(
            yp.crop(box), tw, out_scale=2, tol=36.0, remove_interior_holes=holes, hole_tol=htol, keep_largest_cc=True
        ).save(dst_path("yard", fname))
        report_items.append((fname, f"yard/{fname}"))

    # Slice from approved sq_pixel_roads_lamps_props_v2_1796281777205.jpg (1376x768) bottom box (inside borders)
    rlp = Image.open(src_path("sq_pixel_roads_lamps_props_v2_1796281777205.jpg"))
    yard_rlp_defs = [
        ("yard", "yard_stone_well.png", (1125, 482, 1254, 620), 152, 2, False, 18.0, 200.0, 0.05, None),
        ("yard", "yard_water_vat.png", (1254, 492, 1344, 622), 116, 2, False, 18.0, 200.0, 0.05, None),
        ("yard", "yard_bamboo_fence_h.png", (1120, 624, 1244, 734), 192, 2, True, 24.0, 200.0, 0.05, None),
        ("town", "prop_wooden_bench.png", (74, 636, 276, 730), 224, 4, True, 28.0, 200.0, 0.04, (253, 245, 224)),
        ("town", "prop_cargo_crates.png", (305, 614, 512, 734), 224, 4, False, 18.0, 200.0, 0.04, None),
        ("town", "prop_vintage_bicycle.png", (555, 482, 756, 632), 184, 4, True, 46.0, 175.0, 0.05, (253, 245, 224)),
        ("town", "prop_osmanthus_tree.png", (748, 476, 956, 732), 220, 2, True, 28.0, 200.0, 0.04, None),
    ]
    for folder, fname, box, tw, sc, holes, htol, hluma, mcc, bg_ovr in yard_rlp_defs:
        keep_lcc = fname in ("prop_osmanthus_tree.png", "prop_wooden_bench.png", "prop_vintage_bicycle.png", "yard_stone_well.png", "yard_water_vat.png", "yard_bamboo_fence_h.png")
        out_im = export_prop_by_target_w(
            rlp.crop(box), tw, out_scale=sc, tol=36.0, remove_interior_holes=holes, hole_tol=htol, hole_luma=hluma, keep_largest_cc=keep_lcc, min_cc_ratio=mcc, bg_override=bg_ovr
        )
        if fname in ("prop_wooden_bench.png", "prop_cargo_crates.png") and out_im.height < 116:
            padded = Image.new("RGBA", (out_im.width, 120), (0, 0, 0, 0))
            padded.paste(out_im, (0, 120 - out_im.height), out_im)
            out_im = padded
        out_im.save(dst_path(folder, fname))
        report_items.append((fname, f"{folder}/{fname}"))

    h_fence = Image.open(dst_path("yard", "yard_bamboo_fence_h.png"))
    build_bamboo_fence_v(h_fence).save(dst_path("yard", "yard_bamboo_fence_v.png"))
    report_items.append(("yard_bamboo_fence_v", "yard/yard_bamboo_fence_v.png"))

    # 6. Farm & Crop Assets (from sq_pixel_crops_farming_1796281323007.jpg, 1376x768)
    cs = Image.open(src_path("sq_pixel_crops_farming_1796281323007.jpg"))
    # Top row has 6 boxes cleanly across y=45..238:
    top_boxes = [
        (36, 48, 232, 232),     # 0 empty frame
        (254, 48, 452, 232),    # 1 dry tilled
        (476, 48, 672, 232),    # 2 wet watered
        (696, 48, 892, 232),    # 3 seeded
        (916, 48, 1114, 232),   # 4 sprout
        (1138, 48, 1340, 232),  # 5 growing
    ]
    build_clean_soil_swatch(cs.crop(top_boxes[1]), 101).save(dst_path("farm", "soil_tilled.png"))
    build_clean_soil_swatch(cs.crop(top_boxes[2]), 102).save(dst_path("farm", "soil_wet.png"))
    report_items.append(("soil_tilled", "farm/soil_tilled.png"))
    report_items.append(("soil_wet", "farm/soil_wet.png"))

    synthesize_seed_sprite().save(dst_path("farm", "crop_seeds.png"))
    report_items.append(("crop_seeds", "farm/crop_seeds.png"))

    spr_raw = extract_plant_above_soil(cs.crop(top_boxes[4]))
    spr_can = Image.new("RGBA", (80, 80), (0, 0, 0, 0))
    spr_q = pixel_quantize(spr_raw, 34, max(16, int(round(34 * spr_raw.height / max(1, spr_raw.width)))), colors=24, out_scale=2)
    spr_can.paste(spr_q, ((80 - spr_q.width) // 2, max(0, 74 - spr_q.height)), spr_q)
    spr_can.save(dst_path("farm", "crop_sprout.png"))
    report_items.append(("crop_sprout", "farm/crop_sprout.png"))

    gro_raw = extract_plant_above_soil(cs.crop(top_boxes[5]))
    gro_can = Image.new("RGBA", (88, 88), (0, 0, 0, 0))
    gro_q = pixel_quantize(gro_raw, 38, max(20, int(round(38 * gro_raw.height / max(1, gro_raw.width)))), colors=28, out_scale=2)
    gro_can.paste(gro_q, ((88 - gro_q.width) // 2, max(0, 82 - gro_q.height)), gro_q)
    gro_can.save(dst_path("farm", "crop_growing.png"))
    report_items.append(("crop_growing", "farm/crop_growing.png"))

    # Middle row mature crops (y=295..495) — 9 items left-to-right!
    mid_boxes = [
        ("crop_mature_apple.png", (30, 300, 178, 495)),
        ("crop_mature_pear.png", (180, 300, 336, 495)),
        ("crop_mature_banana.png", (336, 295, 502, 495)),
        ("crop_mature_grape.png", (504, 295, 668, 495)),
        ("crop_mature_cabbage.png", (668, 325, 795, 490)),
        ("crop_mature_tomato.png", (795, 295, 922, 495)),
        ("crop_mature_cucumber.png", (920, 295, 1052, 495)),
        ("crop_mature_potato.png", (1052, 315, 1198, 495)),
        ("chestnut_bush.png", (1198, 310, 1360, 495)),
    ]
    for fname, box in mid_boxes:
        fg = remove_bg_flood(cs.crop(box), tol=36.0, remove_interior_holes=True, hole_tol=20.0, keep_largest_cc=True)
        tight = crop_tight(fg, pad=0)
        can_art = 46
        scale = min(40 / max(1, tight.width), 42 / max(1, tight.height))
        nw = max(12, int(round(tight.width * scale)))
        nh = max(12, int(round(tight.height * scale)))
        q = pixel_quantize(tight, nw, nh, colors=40, out_scale=2)
        can = Image.new("RGBA", (can_art * 2, can_art * 2), (0, 0, 0, 0))
        can.paste(q, ((92 - q.width) // 2, max(0, 88 - q.height)), q)
        if fname == "chestnut_bush.png":
            can = can.resize((128, 128), Image.Resampling.NEAREST)
        can.save(dst_path("farm", fname))
        report_items.append((fname, f"farm/{fname}"))
        if fname == "crop_mature_cabbage.png":
            can.save(dst_path("farm", "crop_mature_veg.png"))

    # Bottom-left 3 farming tools (y=545..735): hoe, watering_can, sickle -> 32x32 art px * 4 = 128x128
    tool_boxes = [
        ("hoe.png", (28, 550, 178, 725)),
        ("watering_can.png", (175, 550, 315, 725)),
        ("sickle.png", (308, 550, 420, 725)),
    ]
    for fname, box in tool_boxes:
        fg = remove_bg_flood(cs.crop(box), tol=36.0, remove_interior_holes=True, hole_tol=18.0, keep_largest_cc=True)
        tight = crop_tight(fg, pad=0)
        scale = min(28 / max(1, tight.width), 28 / max(1, tight.height))
        nw = max(8, int(round(tight.width * scale)))
        nh = max(8, int(round(tight.height * scale)))
        q = pixel_quantize(tight, nw, nh, colors=32, out_scale=4)
        can = Image.new("RGBA", (128, 128), (0, 0, 0, 0))
        can.paste(q, ((128 - q.width) // 2, (128 - q.height) // 2), q)
        can.save(dst_path("items", fname))
        report_items.append((fname, f"items/{fname}"))

    # 7. Seamless Pixel Ground Tiles (512x512 = 128x128 art px * 4)
    thp = Image.open(src_path("raw_m1_tiles_house_paver_1796284598840.jpg"))
    tw, th = thp.size
    make_seamless_wood_floor(thp.crop((0, 0, tw // 2, th // 2)), 128, 32, 4).save(
        dst_path("maps", "tiles", "tile_wood_floor.png")
    )
    make_seamless_pixel_tile(thp.crop((tw // 2, 0, tw, th // 2)), 128, 36, 4, 102).save(
        dst_path("maps", "tiles", "tile_hearth_brick.png")
    )
    make_seamless_pixel_tile(thp.crop((0, th // 2, tw // 2, th)), 128, 36, 4, 103).save(
        dst_path("town", "tiles", "tile_outer_paver.png")
    )
    make_seamless_pixel_tile(thp.crop((tw // 2, th // 2, tw, th)), 128, 36, 4, 104).save(
        dst_path("maps", "tiles", "tile_yard_earth.png")
    )

    tgt = Image.open(src_path("raw_m1_tiles_grass_trail_1796284689813.jpg"))
    gw, gh = tgt.size
    make_seamless_pixel_tile(tgt.crop((0, 0, gw // 2, gh)), 128, 36, 4, 105).save(
        dst_path("maps", "tiles", "tile_autumn_grass.png")
    )
    make_seamless_pixel_tile(tgt.crop((gw // 2, 0, gw, gh)), 128, 36, 4, 106).save(
        dst_path("maps", "tiles", "tile_mountain_trail.png")
    )
    for tname, trel in [
        ("tile_wood_floor", "maps/tiles/tile_wood_floor.png"),
        ("tile_hearth_brick", "maps/tiles/tile_hearth_brick.png"),
        ("tile_yard_earth", "maps/tiles/tile_yard_earth.png"),
        ("tile_outer_paver", "town/tiles/tile_outer_paver.png"),
        ("tile_autumn_grass", "maps/tiles/tile_autumn_grass.png"),
        ("tile_mountain_trail", "maps/tiles/tile_mountain_trail.png"),
    ]:
        report_items.append((tname, trel))

    generate_contact_sheet(report_items)
    print(f"Generated {len(report_items)} M1 pixelized assets cleanly. Contact sheet: {os.path.join(SCRATCH_DIR, 'm1_contact_sheet.png')}")


if __name__ == "__main__":
    main()
