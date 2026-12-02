#!/usr/bin/env python3
"""Generate 1990s retro small-town ledger & woven-bamboo UI assets (painterly 9-slice PNGs)."""
from __future__ import annotations

import argparse
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
OUT_DIR = ROOT / "assets/sprites_2d/ui"
TOWN_OUT_DIR = ROOT / "assets/sprites_2d/town"


def _rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def _paper_noise(h: int, w: int, base_rgb: tuple[int, int, int], seed: int, amp: float = 5.5) -> np.ndarray:
    g = _rng(seed)
    fine = g.normal(0.0, amp, (h, w, 1)).astype(np.float32)
    # Soft warm mottling at low frequency
    small = g.normal(0.0, amp * 1.4, (max(4, h // 12), max(4, w // 12), 1)).astype(np.float32)
    mottle_img = Image.fromarray(np.clip(small[:, :, 0] + 128.0, 0, 255).astype(np.uint8)).resize(
        (w, h), Image.Resampling.BILINEAR
    )
    mottle = (np.array(mottle_img, dtype=np.float32)[:, :, None] - 128.0) * 0.8
    # Horizontal subtle paper fibers
    fibers = np.sin(np.linspace(0, np.pi * (h / 7.0), h))[:, None, None].astype(np.float32) * 1.6
    arr = np.empty((h, w, 4), dtype=np.float32)
    arr[:, :, 0] = base_rgb[0]
    arr[:, :, 1] = base_rgb[1]
    arr[:, :, 2] = base_rgb[2]
    arr[:, :, :3] += fine + mottle + fibers
    arr[:, :, 3] = 255.0
    return np.clip(arr, 0, 255).astype(np.uint8)


def _wood_frame(img: Image.Image, border: int, radius: int, seed: int) -> Image.Image:
    """Paint a rich walnut wood outer border with grain, inner bevel, and corner brass studs."""
    w, h = img.size
    arr = np.array(img, dtype=np.float32)
    g = _rng(seed)

    yy, xx = np.mgrid[0:h, 0:w]
    # Rounded rectangle SDF mask
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist_outer = np.sqrt(cx * cx + cy * cy) - radius

    in_r = max(2, radius - border // 2)
    icx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - border - in_r), 0.0)
    icy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - border - in_r), 0.0)
    dist_inner = np.sqrt(icx * icx + icy * icy) - in_r

    outside = dist_outer > 0.5
    wood_mask = (~outside) & (dist_inner >= -0.5)

    # Wood grain streaks (vertical on left/right, horizontal on top/bottom)
    horiz_band = (yy < border) | (yy >= h - border)
    grain_h = np.sin(yy * 0.65 + np.sin(xx * 0.08) * 1.4) * 9.0 + g.normal(0.0, 2.5, (h, w))
    grain_v = np.sin(xx * 0.65 + np.sin(yy * 0.08) * 1.4) * 9.0 + g.normal(0.0, 2.5, (h, w))
    grain = np.where(horiz_band, grain_h, grain_v)

    base_wood = np.array([96.0, 61.0, 38.0], dtype=np.float32)
    wood_rgb = base_wood[None, None, :] + grain[:, :, None] * np.array([1.0, 0.72, 0.50])[None, None, :]

    # Top/left light bevel, bottom/right dark bevel
    top_lit = (yy < 4) | (xx < 4)
    bot_dark = (yy >= h - 4) | (xx >= w - 4)
    wood_rgb[top_lit] += 22.0
    wood_rgb[bot_dark] -= 20.0

    # Inner shadow on paper next to wood frame
    paper_shadow = (dist_inner < 0.0) & (dist_inner > -7.0)
    shadow_factor = np.clip(1.0 - (7.0 + dist_inner) * 0.035, 0.78, 1.0)
    arr[paper_shadow, :3] *= shadow_factor[paper_shadow, None]

    # Apply wood pixels
    arr[wood_mask, :3] = np.clip(wood_rgb[wood_mask], 0, 255)
    # Dark outer ink outline (1.5px)
    outline = (dist_outer <= 0.5) & (dist_outer > -1.8)
    arr[outline, :3] = np.array([42.0, 25.0, 16.0])
    # Anti-aliased outer alpha
    alpha = np.clip(0.8 - dist_outer, 0.0, 1.0) * 255.0
    arr[:, :, 3] = np.where(outside, alpha, 255.0)

    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(out)

    # Inner dark ink edge separating wood & paper
    draw.rounded_rectangle(
        [border, border, w - 1 - border, h - 1 - border],
        radius=in_r,
        outline=(54, 34, 22, 235),
        width=2,
    )

    # Brass corner studs
    stud_off = border // 2
    for sx, sy in [
        (stud_off, stud_off),
        (w - 1 - stud_off, stud_off),
        (stud_off, h - 1 - stud_off),
        (w - 1 - stud_off, h - 1 - stud_off),
    ]:
        draw.ellipse([sx - 4, sy - 4, sx + 4, sy + 4], fill=(198, 156, 78, 255), outline=(66, 44, 22, 255))
        draw.ellipse([sx - 2, sy - 2, sx, sy], fill=(242, 214, 146, 255))

    return out


def build_panel_retro_wood() -> None:
    w, h = 256, 256
    border = 16
    paper = _paper_noise(h, w, (244, 234, 211), seed=101, amp=4.8)
    img = Image.fromarray(paper, "RGBA")
    draw = ImageDraw.Draw(img)
    # Subtle vintage ledger double border inside the paper
    m1 = border + 7
    m2 = border + 11
    draw.rectangle([m1, m1, w - 1 - m1, h - 1 - m1], outline=(176, 68, 52, 145), width=2)
    draw.rectangle([m2, m2, w - 1 - m2, h - 1 - m2], outline=(176, 68, 52, 85), width=1)
    # Faint ledger horizontal rules
    for ry in range(border + 28, h - border - 16, 22):
        draw.line([(m2 + 6, ry), (w - 1 - m2 - 6, ry)], fill=(140, 152, 166, 38), width=1)
    out = _wood_frame(img, border=border, radius=10, seed=102)
    out.save(OUT_DIR / "panel_retro_wood.png")


def build_hud_wooden_ledger() -> None:
    w, h = 480, 108
    border = 12
    paper = _paper_noise(h, w, (245, 234, 209), seed=201, amp=4.5)
    img = Image.fromarray(paper, "RGBA")
    draw = ImageDraw.Draw(img)
    # Red ledger top header rule + faint horizontal line (9-slice safe horizontally)
    draw.line([(border + 8, 44), (w - 1 - border - 8, 44)], fill=(178, 62, 48, 145), width=2)
    draw.line([(border + 8, 48), (w - 1 - border - 8, 48)], fill=(178, 62, 48, 70), width=1)
    draw.line([(border + 8, 74), (w - 1 - border - 8, 74)], fill=(125, 142, 162, 55), width=1)
    out = _wood_frame(img, border=border, radius=9, seed=202)
    out.save(OUT_DIR / "hud_wooden_ledger.png")


def build_bamboo_slot(hover: bool) -> None:
    w, h = 128, 128
    g = _rng(301 if not hover else 302)
    arr = np.zeros((h, w, 4), dtype=np.float32)

    base = np.array([224.0, 200.0, 154.0]) if not hover else np.array([242.0, 220.0, 168.0])
    arr[:, :, :3] = base[None, None, :]

    # Woven bamboo basket diagonal/cross slats
    yy, xx = np.mgrid[0:h, 0:w]
    cell = 16
    bx = (xx // cell) % 2
    by = (yy // cell) % 2
    horiz_on_top = (bx ^ by) == 0

    local_y = (yy % cell) / float(cell)
    local_x = (xx % cell) / float(cell)
    slat_shade_h = np.sin(local_y * np.pi) * 18.0 - 9.0
    slat_shade_v = np.sin(local_x * np.pi) * 18.0 - 9.0
    weave = np.where(horiz_on_top, slat_shade_h, slat_shade_v)
    noise = g.normal(0.0, 3.2, (h, w))

    arr[:, :, 0] += weave + noise
    arr[:, :, 1] += (weave * 0.92) + noise
    arr[:, :, 2] += (weave * 0.72) + noise

    # Soft vignette inside cell
    dx = np.abs(xx - (w - 1) / 2.0) / (w / 2.0)
    dy = np.abs(yy - (h - 1) / 2.0) / (h / 2.0)
    edge_dist = np.maximum(dx, dy)
    vign = 1.0 - np.clip((edge_dist - 0.65) * 0.55, 0.0, 0.25)
    arr[:, :, :3] *= vign[:, :, None]

    # Rounded corner alpha mask
    radius = 10.0
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist = np.sqrt(cx * cx + cy * cy) - radius
    arr[:, :, 3] = np.clip(0.8 - dist, 0.0, 1.0) * 255.0

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)
    rim_col = (182, 58, 42, 255) if hover else (98, 66, 38, 240)
    rim_w = 5 if hover else 4
    draw.rounded_rectangle([1, 1, w - 2, h - 2], radius=10, outline=rim_col, width=rim_w)
    if hover:
        draw.rounded_rectangle([6, 6, w - 7, h - 7], radius=7, outline=(244, 198, 92, 210), width=2)
    else:
        draw.rounded_rectangle([5, 5, w - 6, h - 6], radius=7, outline=(242, 224, 184, 125), width=2)

    fname = "slot_bamboo_hover.png" if hover else "slot_bamboo_normal.png"
    img.save(OUT_DIR / fname)


def build_button(fname: str, top_rgb: tuple[int, int, int], bot_rgb: tuple[int, int, int], border_rgb: tuple[int, int, int], seed: int) -> None:
    w, h = 160, 48
    g = _rng(seed)
    arr = np.zeros((h, w, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, h)[:, None, None]
    grad = np.array(top_rgb)[None, None, :] * (1.0 - t) + np.array(bot_rgb)[None, None, :] * t
    grain = np.sin(np.linspace(0, 14, h))[:, None, None] * 3.5 + g.normal(0.0, 2.2, (h, w, 1))
    arr[:, :, :3] = grad + grain

    yy, xx = np.mgrid[0:h, 0:w]
    radius = 8
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist = np.sqrt(cx * cx + cy * cy) - radius
    arr[:, :, 3] = np.clip(0.8 - dist, 0.0, 1.0) * 255.0

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([1, 1, w - 2, h - 2], radius=radius, outline=border_rgb + (255,), width=2)
    draw.line([(8, 4), (w - 9, 4)], fill=(255, 246, 224, 110), width=2)
    draw.line([(8, h - 5), (w - 9, h - 5)], fill=(30, 18, 12, 85), width=2)
    img.save(OUT_DIR / fname)


def build_seal_badge() -> None:
    w, h = 64, 64
    arr = _paper_noise(h, w, (176, 48, 36), seed=501, amp=7.5)
    # Subtle stamp distress specks
    g = _rng(502)
    specks = g.random((h, w)) > 0.965
    arr[specks, :3] = np.clip(arr[specks, :3].astype(np.float32) + 46.0, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([2, 2, w - 3, h - 3], radius=6, outline=(122, 26, 18, 255), width=3)
    draw.rounded_rectangle([6, 6, w - 7, h - 7], radius=4, outline=(246, 226, 198, 185), width=2)
    img.save(OUT_DIR / "seal_badge.png")


def _smooth_fbm(h: int, w: int, seed: int, grids: tuple[tuple[int, int, float], ...] = ((4, 6, 0.55), (8, 12, 0.30), (16, 24, 0.15))) -> np.ndarray:
    """Smooth bicubic multi-octave field in [-1, 1] with zero pixelation/mosaic."""
    g = _rng(seed)
    acc = np.zeros((h, w), dtype=np.float32)
    weight_sum = 0.0
    for gh, gw, wt in grids:
        coarse = g.normal(0.0, 1.0, (max(3, gh), max(3, gw))).astype(np.float32)
        up = Image.fromarray(coarse).resize((w, h), Image.Resampling.BICUBIC)
        acc += np.array(up, dtype=np.float32) * wt
        weight_sum += wt
    acc /= max(1e-5, weight_sum)
    mx = float(np.max(np.abs(acc)))
    if mx > 1e-5:
        acc /= mx
    return acc


def _seg_dist(xx: np.ndarray, yy: np.ndarray, x1: float, y1: float, x2: float, y2: float) -> np.ndarray:
    vx = x2 - x1
    vy = y2 - y1
    len2 = vx * vx + vy * vy
    if len2 < 1e-6:
        return np.hypot(xx - x1, yy - y1)
    t = np.clip(((xx - x1) * vx + (yy - y1) * vy) / len2, 0.0, 1.0)
    px = x1 + t * vx
    py = y1 + t * vy
    return np.hypot(xx - px, yy - py), t


def _build_worn_blanket_image(
    w: int,
    h: int,
    margin_x: float,
    margin_y: float,
    safe_pad_x: float | None,
    safe_pad_y: float | None,
    seed: int,
    notches: list[tuple[float, float, float, float, float, float]],
    folds: list[tuple[float, float, float, float, float, float]],
    stains: list[tuple[float, float, float, float, float]],
    patches: list[tuple[float, float, float, float, float]],
    stripe_offsets: list[tuple[float, float, tuple[int, int, int]]],
    thread_freq: float,
) -> Image.Image:
    """Generate a smooth 2D hand-drawn rectangular worn/tattered linen blanket (de-fringed RGBA)."""
    g = _rng(seed)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)

    fbm_large = _smooth_fbm(h, w, seed + 1, ((4, 6, 0.6), (8, 12, 0.4)))
    fbm_med = _smooth_fbm(h, w, seed + 2, ((10, 16, 0.55), (20, 32, 0.45)))

    # 1. Full-canvas linen RGB (computed everywhere before alpha masking to prevent halo/fringing)
    rgb = np.empty((h, w, 3), dtype=np.float32)
    rgb[:, :, 0] = 218.0
    rgb[:, :, 1] = 198.0
    rgb[:, :, 2] = 164.0

    # Organic aged tone variation + smooth hand-woven warp/weft
    rgb[:, :, 0] += fbm_large * 7.5 + fbm_med * 3.5
    rgb[:, :, 1] += fbm_large * 6.8 + fbm_med * 3.0
    rgb[:, :, 2] += fbm_large * 5.8 + fbm_med * 2.5

    warp = np.sin(xx * thread_freq + fbm_large * 1.4) * 2.1
    weft = np.sin(yy * thread_freq + fbm_med * 1.4) * 1.9
    weave = warp + weft
    rgb[:, :, 0] += weave
    rgb[:, :, 1] += weave * 0.94
    rgb[:, :, 2] += weave * 0.85

    # Soft diagonal / corner fold creases
    for fx0, fy0, fdx, fdy, fwidth, fstr in folds:
        flen = max(1e-5, float(np.hypot(fdx, fdy)))
        ux, uy = fdx / flen, fdy / flen
        # Signed perpendicular distance & along-fold coordinate
        perp = (xx - fx0) * (-uy) + (yy - fy0) * ux
        along = (xx - fx0) * ux + (yy - fy0) * uy
        along_fade = np.exp(-((along / (max(w, h) * 0.42)) ** 2))
        shadow_band = np.exp(-(((perp - fwidth * 0.35) / fwidth) ** 2)) * along_fade
        light_band = np.exp(-(((perp + fwidth * 0.55) / (fwidth * 0.85)) ** 2)) * along_fade
        shift = (-shadow_band * fstr) + (light_band * fstr * 0.48)
        rgb[:, :, 0] += shift
        rgb[:, :, 1] += shift * 0.92
        rgb[:, :, 2] += shift * 0.80

    # Faint tea/earth patina washes
    patina_col = np.array([182.0, 152.0, 114.0], dtype=np.float32)
    for sx, sy, srx, sry, sint in stains:
        r2 = ((xx - sx) / srx) ** 2 + ((yy - sy) / sry) ** 2
        wash = np.exp(-r2 * 1.35) * np.clip(0.65 + 0.35 * fbm_med, 0.25, 1.0) * sint
        rgb = rgb * (1.0 - wash[:, :, None]) + patina_col[None, None, :] * wash[:, :, None]

    # 2. Tattered rectangular SDF
    cx_mid = (w - 1) * 0.5
    cy_mid = (h - 1) * 0.5
    hx = w * 0.5 - margin_x
    hy = h * 0.5 - margin_y
    corner_r = 5.5

    # Gentle organic hand-laid waviness along perimeter
    wave_x = np.sin(yy * 0.095 + 0.4) * 1.2 + np.cos(yy * 0.21) * 0.7
    wave_y = np.sin(xx * 0.075 + 1.1) * 1.2 + np.cos(xx * 0.17) * 0.7
    dx = np.abs(xx - cx_mid) + wave_x - (hx - corner_r)
    dy = np.abs(yy - cy_mid) + wave_y - (hy - corner_r)
    dist = np.hypot(np.maximum(dx, 0.0), np.maximum(dy, 0.0)) + np.minimum(np.maximum(dx, dy), 0.0) - corner_r

    # Carve localized ragged/scalloped edge tears & notches
    tear_field = np.full((h, w), -99.0, dtype=np.float32)
    for nx, ny, depth, half_w, ix, iy in notches:
        ilen = max(1e-5, float(np.hypot(ix, iy)))
        ux, uy = ix / ilen, iy / ilen
        # Projection inward from edge anchor (nx, ny) and tangent offset
        proj_in = (xx - nx) * ux + (yy - ny) * uy
        tang = (xx - nx) * (-uy) + (yy - ny) * ux
        # Asymmetric ragged multi-tooth tear profile
        asym = 1.0 + 0.24 * np.sin(tang * 0.42 + nx * 0.17) + 0.12 * np.cos(tang * 0.95)
        u_tang = np.abs(tang) / np.maximum(1.0, half_w * asym)
        scallop = np.maximum(0.0, 1.0 - u_tang ** 1.15)
        sub_tooth = 0.22 * np.sin(tang * 0.72 + ny * 0.13) * np.maximum(0.0, 1.0 - u_tang)
        eff_depth = depth * np.maximum(0.0, scallop + sub_tooth)
        # Carve from outside (-8 px) up to eff_depth inside
        notch_sdf = np.minimum(proj_in + 8.0, eff_depth - proj_in)
        tear_field = np.maximum(tear_field, notch_sdf)

    dist = np.maximum(dist, tear_field)

    # Guarantee central grid safety zone remains 100% solid for UI cloth
    if safe_pad_x is not None and safe_pad_y is not None:
        in_safe = (xx >= safe_pad_x) & (xx < w - safe_pad_x) & (yy >= safe_pad_y) & (yy < h - safe_pad_y)
        dist = np.where(in_safe, np.minimum(dist, -2.5), dist)

    # Soft grime / weathering along cloth rim (within 14px of tattered edge)
    rim_wear = np.clip((dist + 14.0) / 14.0, 0.0, 1.0) * (dist < 1.5)
    rgb[:, :, 0] -= rim_wear * 11.0
    rgb[:, :, 1] -= rim_wear * 12.0
    rgb[:, :, 2] -= rim_wear * 13.0

    # Faded, interrupted woven stripes near top & bottom hems
    for sy0, sthick, scol in stripe_offsets:
        sy_wave = sy0 + np.sin(xx * 0.055 + sy0) * 0.85
        stripe_mask = np.clip(1.0 - np.abs(yy - sy_wave) / max(0.8, sthick * 0.55), 0.0, 1.0)
        # Keep inside horizontal cloth bounds & fade at worn/torn spots
        in_x = np.clip((np.abs(xx - cx_mid) - (hx - 5.0)) * -0.35, 0.0, 1.0)
        wear_fade = np.clip(0.76 + 0.28 * fbm_med - 0.18 * np.maximum(0.0, fbm_large), 0.28, 0.90)
        tear_fade = np.clip((-tear_field - 1.5) * 0.35, 0.0, 1.0)
        smask = stripe_mask * in_x * wear_fade * tear_fade
        scol_arr = np.array(scol, dtype=np.float32)
        rgb = rgb * (1.0 - smask[:, :, None]) + scol_arr[None, None, :] * smask[:, :, None]

    # Subtle low-contrast stitched mend patches (organic hand-cut patch)
    for px0, py0, px1, py1, pr in patches:
        pcx, pcy = (px0 + px1) * 0.5, (py0 + py1) * 0.5
        phx, phy = (px1 - px0) * 0.5, (py1 - py0) * 0.5
        # Slight hand-cut tilt & edge irregularity
        ang = 0.06 if px0 < w * 0.5 else -0.05
        rx = (xx - pcx) * np.cos(ang) + (yy - pcy) * np.sin(ang)
        ry = -(xx - pcx) * np.sin(ang) + (yy - pcy) * np.cos(ang)
        pw_jit = 0.8 * np.sin(rx * 0.35 + ry * 0.25)
        pdx = np.abs(rx) + pw_jit - (phx - pr)
        pdy = np.abs(ry) + pw_jit - (phy - pr)
        pdist = np.hypot(np.maximum(pdx, 0.0), np.maximum(pdy, 0.0)) + np.minimum(np.maximum(pdx, pdy), 0.0) - pr
        pmask = np.clip(0.65 - pdist, 0.0, 1.0)
        pshadow = np.exp(-(((pdist - 1.0) / 1.2) ** 2)) * (pdist > 0.0) * 0.12
        patch_rgb = np.array([208.0, 187.0, 152.0], dtype=np.float32) + weave[:, :, None] * 0.85
        rgb = rgb * (1.0 - pshadow[:, :, None])
        rgb = rgb * (1.0 - pmask[:, :, None]) + patch_rgb * pmask[:, :, None]
        # Subtle hand-stitched edge thread ticks
        stitch_col = np.array([104.0, 78.0, 54.0], dtype=np.float32)
        p_edge = np.exp(-(((pdist + 1.4) / 0.65) ** 2))
        p_dash = (np.sin((rx * 1.15 - ry * 1.15)) > 0.38).astype(np.float32)
        p_st = p_edge * p_dash * 0.45
        rgb = rgb * (1.0 - p_st[:, :, None]) + stitch_col[None, None, :] * p_st[:, :, None]

    # 3. Anti-aliased tattered alpha + wispy frayed edge threads
    alpha = np.clip(0.75 - dist, 0.0, 1.0)

    # Broken warm-ink contour along intact edges (breaks naturally at tear notches)
    near_tear = np.clip((tear_field + 4.5) * 0.28, 0.0, 1.0)
    contour = np.clip(1.0 - np.abs(dist + 0.55) / 0.90, 0.0, 1.0) * (1.0 - near_tear * 0.90)
    ink_col = np.array([68.0, 48.0, 34.0], dtype=np.float32)
    rgb = rgb * (1.0 - contour[:, :, None] * 0.82) + ink_col[None, None, :] * (contour[:, :, None] * 0.82)

    # Broken hem stitches ~3.5px inside perimeter
    stitch_band = np.exp(-(((dist + 3.8) / 0.72) ** 2))
    dash_pattern = (np.sin((xx + yy) * 0.78) > 0.18).astype(np.float32)
    stitch_gaps = (fbm_med > -0.40).astype(np.float32)
    hem_stitch = stitch_band * dash_pattern * stitch_gaps * (1.0 - near_tear) * 0.52
    hem_col = np.array([106.0, 82.0, 58.0], dtype=np.float32)
    rgb = rgb * (1.0 - hem_stitch[:, :, None]) + hem_col[None, None, :] * hem_stitch[:, :, None]

    # Subtle natural frayed edge fibers around notches & corners
    thread_alpha = np.zeros((h, w), dtype=np.float32)
    for nx, ny, depth, half_w, ix, iy in notches:
        ilen = max(1e-5, float(np.hypot(ix, iy)))
        ux, uy = ix / ilen, iy / ilen
        tx, ty = -uy, ux
        n_threads = int(g.integers(4, 6))
        for _ in range(n_threads):
            off_t = float(g.uniform(-half_w * 0.75, half_w * 0.75))
            start_in = depth * max(0.0, 1.0 - abs(off_t) / max(1.0, half_w)) * float(g.uniform(0.55, 0.90))
            x0 = nx + ux * start_in + tx * off_t
            y0 = ny + uy * start_in + ty * off_t
            t_len = float(g.uniform(3.5, 6.8))
            ang_jit = float(g.uniform(-0.85, 0.85))
            ox_dir = -ux * np.cos(ang_jit) - tx * np.sin(ang_jit)
            oy_dir = -uy * np.cos(ang_jit) - ty * np.sin(ang_jit)
            x1 = x0 + ox_dir * t_len
            y1 = y0 + oy_dir * t_len
            sd, t_prog = _seg_dist(xx, yy, x0, y0, x1, y1)
            th_a = np.clip(0.85 - sd * 1.35, 0.0, 1.0) * (1.0 - t_prog * 0.72) * 0.65
            thread_alpha = np.maximum(thread_alpha, th_a)

    # Extra tiny corner fray wisps
    corners = [
        (margin_x + 3.0, margin_y + 3.0, -1.0, -0.4),
        (w - margin_x - 3.0, margin_y + 3.0, 1.0, -0.4),
        (margin_x + 3.0, h - margin_y - 3.0, -1.0, 0.4),
        (w - margin_x - 3.0, h - margin_y - 3.0, 1.0, 0.4),
    ]
    for cx0, cy0, dx_out, dy_out in corners:
        for _ in range(2):
            x0 = cx0 + float(g.uniform(-2.5, 2.5))
            y0 = cy0 + float(g.uniform(-2.0, 2.0))
            t_len = float(g.uniform(3.0, 5.5))
            x1 = x0 + dx_out * t_len + float(g.uniform(-1.5, 1.5))
            y1 = y0 + dy_out * t_len + float(g.uniform(-1.5, 1.5))
            sd, t_prog = _seg_dist(xx, yy, x0, y0, x1, y1)
            th_a = np.clip(0.82 - sd * 1.4, 0.0, 1.0) * (1.0 - t_prog * 0.75) * 0.58
            thread_alpha = np.maximum(thread_alpha, th_a)

    # Blend frayed thread RGB cleanly with warm linen thread color (de-fringed)
    thread_only = np.clip(thread_alpha - alpha, 0.0, 1.0)
    thread_rgb = np.array([208.0, 188.0, 152.0], dtype=np.float32)
    rgb = rgb * (1.0 - thread_only[:, :, None]) + thread_rgb[None, None, :] * thread_only[:, :, None]

    final_alpha = np.maximum(alpha, thread_alpha) * 255.0
    out_arr = np.empty((h, w, 4), dtype=np.uint8)
    out_arr[:, :, :3] = np.clip(rgb, 0.0, 255.0).astype(np.uint8)
    out_arr[:, :, 3] = np.clip(final_alpha, 0.0, 255.0).astype(np.uint8)
    return Image.fromarray(out_arr)


def build_prop_stall_blanket() -> None:
    """In-world 336x160 (2.10:1 rectangular) worn/tattered coarse linen stall blanket."""
    TOWN_OUT_DIR.mkdir(parents=True, exist_ok=True)
    w, h = 336, 160
    notches = [
        # Top edge notches
        (82.0, 8.0, 9.0, 11.0, 0.0, 1.0),
        (238.0, 8.0, 10.5, 13.0, 0.0, 1.0),
        # Bottom edge notches
        (134.0, h - 8.0, 10.0, 12.0, 0.0, -1.0),
        (276.0, h - 8.0, 8.5, 10.0, 0.0, -1.0),
        # Left & right edge notches
        (10.0, 56.0, 10.5, 11.0, 1.0, 0.0),
        (w - 10.0, 102.0, 10.0, 11.0, -1.0, 0.0),
    ]
    folds = [
        (68.0, 42.0, 1.0, 0.42, 11.0, 12.0),
        (252.0, 112.0, 1.0, -0.36, 12.0, 10.5),
    ]
    stains = [
        (46.0, 126.0, 34.0, 20.0, 0.36),
        (292.0, 34.0, 30.0, 18.0, 0.30),
        (184.0, 134.0, 26.0, 16.0, 0.22),
    ]
    patches = [
        (274.0, 112.0, 302.0, 134.0, 2.5),
    ]
    stripes = [
        (13.5, 3.2, (172, 88, 72)),
        (18.5, 3.0, (108, 124, 140)),
        (h - 19.0, 3.0, (108, 124, 140)),
        (h - 14.0, 3.2, (172, 88, 72)),
    ]
    img = _build_worn_blanket_image(
        w=w,
        h=h,
        margin_x=10.0,
        margin_y=8.0,
        safe_pad_x=None,
        safe_pad_y=None,
        seed=611,
        notches=notches,
        folds=folds,
        stains=stains,
        patches=patches,
        stripe_offsets=stripes,
        thread_freq=1.25,
    )
    img.save(TOWN_OUT_DIR / "prop_stall_blanket.png")


def build_blanket_grid_cloth() -> None:
    """Stall-modal 432x288 (1.50:1 rectangular) worn/tattered linen cloth with PAD_X=24, PAD_Y=16."""
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    w, h = 432, 288
    # Keep top/bottom edge notches <= 10px from y=4 / y=284 so central [24..408, 16..272] stays intact
    notches = [
        # Top rim notches
        (118.0, 4.0, 9.5, 13.0, 0.0, 1.0),
        (316.0, 4.0, 10.0, 14.0, 0.0, 1.0),
        # Bottom rim notches
        (96.0, h - 4.0, 10.0, 14.0, 0.0, -1.0),
        (274.0, h - 4.0, 9.0, 12.0, 0.0, -1.0),
        # Left & right rim notches (up to 14px deep within PAD_X=24)
        (6.0, 86.0, 13.0, 14.0, 1.0, 0.0),
        (6.0, 212.0, 11.0, 12.0, 1.0, 0.0),
        (w - 6.0, 136.0, 12.5, 14.0, -1.0, 0.0),
        (w - 6.0, 48.0, 10.5, 11.0, -1.0, 0.0),
    ]
    folds = [
        (92.0, 68.0, 1.0, 0.48, 14.0, 11.5),
        (330.0, 214.0, 1.0, -0.40, 15.0, 10.0),
    ]
    stains = [
        (52.0, 242.0, 46.0, 28.0, 0.34),
        (380.0, 44.0, 44.0, 26.0, 0.30),
        (220.0, 258.0, 38.0, 20.0, 0.22),
    ]
    patches = [
        (376.0, 244.0, 404.0, 268.0, 2.5),
    ]
    stripes = [
        (8.5, 3.0, (172, 88, 72)),
        (13.0, 2.8, (108, 124, 140)),
        (h - 13.5, 2.8, (108, 124, 140)),
        (h - 9.0, 3.0, (172, 88, 72)),
    ]
    img = _build_worn_blanket_image(
        w=w,
        h=h,
        margin_x=6.0,
        margin_y=4.0,
        safe_pad_x=24.0,
        safe_pad_y=16.0,
        seed=601,
        notches=notches,
        folds=folds,
        stains=stains,
        patches=patches,
        stripe_offsets=stripes,
        thread_freq=1.35,
    )
    img.save(OUT_DIR / "blanket_grid_cloth.png")


def main() -> None:
    parser = argparse.ArgumentParser(description="Generate retro UI & blanket cloth assets.")
    parser.add_argument(
        "--only-blankets",
        action="store_true",
        help="Only regenerate prop_stall_blanket.png and blanket_grid_cloth.png.",
    )
    args = parser.parse_args()

    if args.only_blankets:
        build_prop_stall_blanket()
        build_blanket_grid_cloth()
        print("BLANKET_ASSETS_GENERATED_OK")
        return

    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_panel_retro_wood()
    build_hud_wooden_ledger()
    build_bamboo_slot(False)
    build_bamboo_slot(True)
    build_button("btn_wood_normal.png", (226, 203, 166), (196, 166, 126), (78, 52, 34), seed=401)
    build_button("btn_wood_red.png", (196, 72, 54), (156, 46, 34), (74, 24, 18), seed=402)
    build_button("btn_wood_green.png", (76, 146, 92), (52, 112, 66), (32, 66, 40), seed=403)
    build_seal_badge()
    build_prop_stall_blanket()
    build_blanket_grid_cloth()
    print("RETRO_UI_ASSETS_GENERATED_OK")


if __name__ == "__main__":
    main()
