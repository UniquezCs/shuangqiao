#!/usr/bin/env python3
"""Generate 8 hand-drawn 1990s Jiangnan watercolor + charcoal ink environmental town props."""

from __future__ import annotations

import math
import os
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parents[2]
TOWN_DIR = ROOT / "assets/sprites_2d/town"
REVIEW_DIR = Path(os.environ.get("SHUANGQIAO_REVIEW_DIR", str(ROOT / ".tmp_review")))

INK = (44, 36, 31, 255)
INK_SOFT = (56, 46, 40, 210)
INK_FAINT = (68, 56, 48, 130)


def _add_watercolor_texture(img: Image.Image, seed: int, amp: float = 9.0) -> Image.Image:
    """Apply subtle painterly pigment variation strictly inside opaque pixels."""
    arr = np.asarray(img, dtype=np.float32).copy()
    h, w, _ = arr.shape
    rng = np.random.default_rng(seed)
    coarse = rng.normal(0.0, 1.0, (max(8, h // 10), max(8, w // 10))).astype(np.float32)
    noise_im = Image.fromarray(((coarse * 0.25 + 0.5).clip(0.0, 1.0) * 255.0).astype(np.uint8)).resize(
        (w, h), Image.Resampling.BICUBIC
    )
    n = (np.asarray(noise_im, dtype=np.float32) / 255.0 - 0.5) * (2.0 * amp)
    mask = (arr[:, :, 3] > 32).astype(np.float32)
    arr[:, :, 0] = np.clip(arr[:, :, 0] + n * mask, 0, 255)
    arr[:, :, 1] = np.clip(arr[:, :, 1] + n * mask * 0.95, 0, 255)
    arr[:, :, 2] = np.clip(arr[:, :, 2] + n * mask * 0.85, 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def _defringe_and_downsample(canvas_2x: Image.Image, target_w: int, target_h: int) -> Image.Image:
    """Downsample 2x supersampled RGBA cleanly without dark/light edge fringing."""
    out = canvas_2x.resize((target_w, target_h), Image.Resampling.LANCZOS)
    arr = np.asarray(out, dtype=np.uint8).copy()
    arr[arr[:, :, 3] < 8, 3] = 0
    return Image.fromarray(arr, "RGBA")


def _draw_ink_poly(draw: ImageDraw.ImageDraw, pts: list[tuple[float, float]], fill: tuple[int, int, int, int], outline_w: int = 4, outline=INK) -> None:
    draw.polygon(pts, fill=fill)
    if outline_w > 0:
        draw.line(pts + [pts[0]], fill=outline, width=outline_w, joint="curve")


def _draw_ink_ellipse(draw: ImageDraw.ImageDraw, box: list[float], fill: tuple[int, int, int, int], outline_w: int = 4, outline=INK) -> None:
    draw.ellipse(box, fill=fill, outline=outline if outline_w > 0 else None, width=outline_w)


def _draw_ink_rrect(draw: ImageDraw.ImageDraw, box: list[float], radius: float, fill: tuple[int, int, int, int], outline_w: int = 4, outline=INK) -> None:
    draw.rounded_rectangle(box, radius=radius, fill=fill, outline=outline if outline_w > 0 else None, width=outline_w)


def build_willow_tree(w: int = 260, h: int = 300) -> Image.Image:
    """Jiangnan canal-side weeping willow (垂柳), bottom-center anchored."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = W * 0.5
    foot_y = H - 24

    # Tree pit stone ring subtle ground collar
    _draw_ink_ellipse(d, [cx - 46, foot_y - 16, cx + 46, foot_y + 10], (148, 141, 128, 255), outline_w=4)
    _draw_ink_ellipse(d, [cx - 34, foot_y - 12, cx + 34, foot_y + 6], (94, 82, 68, 255), outline_w=2, outline=INK_SOFT)

    # Gnarled warm brown trunk & main boughs
    trunk_pts = [
        (cx - 20, foot_y - 2),
        (cx - 15, foot_y - 80),
        (cx - 26, foot_y - 175),
        (cx - 56, foot_y - 245),
        (cx - 34, foot_y - 252),
        (cx - 4, foot_y - 195),
        (cx + 16, foot_y - 245),
        (cx + 38, foot_y - 238),
        (cx + 18, foot_y - 165),
        (cx + 18, foot_y - 75),
        (cx + 24, foot_y - 2),
    ]
    _draw_ink_poly(d, trunk_pts, (124, 92, 66, 255), outline_w=5)
    d.line([(cx - 8, foot_y - 12), (cx - 6, foot_y - 150), (cx - 30, foot_y - 230)], fill=(154, 120, 88, 180), width=7)
    d.line([(cx + 6, foot_y - 20), (cx + 8, foot_y - 135)], fill=(86, 62, 44, 185), width=4)
    d.line([(cx - 4, foot_y - 55), (cx - 10, foot_y - 120)], fill=INK_SOFT, width=3)

    # Back deep-sage foliage crown (unified silhouette)
    back_blobs = [
        (cx - 94, 134, 94, 82, (78, 114, 62, 255)),
        (cx + 92, 138, 94, 82, (76, 110, 60, 255)),
        (cx, 102, 134, 92, (86, 126, 68, 255)),
    ]
    for bx, by, rx, ry, col in back_blobs:
        _draw_ink_ellipse(d, [bx - rx, by - ry, bx + rx, by + ry], col, outline_w=5)
    # Soft interior blend over crown seams
    for bx, by, rx, ry, col in [
        (cx - 64, 118, 78, 60, (98, 138, 76, 255)),
        (cx + 64, 122, 78, 60, (94, 134, 74, 255)),
        (cx, 96, 98, 66, (112, 154, 86, 255)),
    ]:
        _draw_ink_ellipse(d, [bx - rx, by - ry, bx + rx, by + ry], col, outline_w=0)

    # Drooping willow curtain strands (back layer -> mid -> sunlit front)
    rng = np.random.default_rng(3101)
    for layer_idx, (col, w_strand, count, y_min, y_max) in enumerate([
        ((84, 124, 68, 245), 11, 20, 125, 325),
        ((108, 150, 82, 245), 9, 24, 105, 310),
        ((136, 176, 98, 235), 7, 18, 90, 275),
    ]):
        for i in range(count):
            t = (i + 0.5) / float(count)
            x_top = cx + (t - 0.5) * 372.0 + float(rng.uniform(-10, 10))
            y_top = 112.0 - 46.0 * math.sin(t * math.pi) + float(rng.uniform(-8, 14))
            len_y = float(rng.uniform(y_min, y_max)) * (0.72 + 0.34 * math.sin(t * math.pi))
            sway = (t - 0.5) * 40.0 + float(rng.uniform(-12, 12))
            pts = []
            steps = 8
            for s in range(steps + 1):
                u = s / float(steps)
                px = x_top + sway * (u ** 1.4) + 5.0 * math.sin(u * 4.5 + i)
                py = y_top + len_y * u
                pts.append((px, py))
            d.line(pts, fill=(52, 68, 42, 155), width=w_strand + 4, joint="curve")
            d.line(pts, fill=col, width=w_strand, joint="curve")
            if layer_idx >= 1:
                for p_idx in range(2, len(pts), 2):
                    lx, ly = pts[p_idx]
                    d.ellipse([lx - 5, ly - 8, lx + 5, ly + 8], fill=col, outline=(56, 74, 44, 115), width=2)

    # Crown sunlit leaf clusters on top with soft ink arcs instead of hard closed rings
    crown_clusters = [
        (cx - 96, 146, 56, 42, (108, 148, 82, 240)),
        (cx + 96, 148, 56, 42, (104, 144, 78, 240)),
        (cx - 46, 104, 68, 48, (124, 166, 92, 245)),
        (cx + 46, 106, 66, 48, (118, 160, 88, 245)),
        (cx, 80, 74, 48, (138, 180, 102, 250)),
    ]
    for bx, by, rx, ry, col in crown_clusters:
        _draw_ink_ellipse(d, [bx - rx, by - ry, bx + rx, by + ry], col, outline_w=2, outline=(58, 74, 46, 150))
        d.arc([bx - rx + 10, by - ry + 8, bx + rx - 10, by + ry - 10], 200, 340, fill=(176, 208, 132, 155), width=5)

    im = _add_watercolor_texture(im, seed=3102, amp=7.0)
    return _defringe_and_downsample(im, w, h)


def build_osmanthus_tree(w: int = 220, h: int = 250) -> Image.Image:
    """Jiangnan sweet osmanthus tree (桂花树) with dark green canopy & warm gold blossom specks."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = W * 0.5
    foot_y = H - 22

    # Square stone tree grate base
    _draw_ink_rrect(d, [cx - 42, foot_y - 18, cx + 42, foot_y + 8], 8, (144, 138, 128, 255), outline_w=4)
    _draw_ink_rrect(d, [cx - 30, foot_y - 12, cx + 30, foot_y + 2], 5, (92, 78, 64, 255), outline_w=2, outline=INK_SOFT)

    # Trunk & fork extending smoothly UP into canopy (y=260..280)
    trunk_pts = [
        (cx - 17, foot_y - 2),
        (cx - 13, foot_y - 110),
        (cx - 40, foot_y - 208),
        (cx - 20, foot_y - 216),
        (cx + 2, foot_y - 150),
        (cx + 28, foot_y - 210),
        (cx + 46, foot_y - 200),
        (cx + 15, foot_y - 108),
        (cx + 19, foot_y - 2),
    ]
    _draw_ink_poly(d, trunk_pts, (112, 84, 64, 255), outline_w=5)
    d.line([(cx - 6, foot_y - 14), (cx - 5, foot_y - 128)], fill=(144, 112, 86, 175), width=6)
    d.line([(cx + 6, foot_y - 24), (cx + 7, foot_y - 118)], fill=(80, 58, 42, 175), width=4)

    # Dense scalloped foliage canopy overlapping cleanly over the upper trunk fork
    lobes = [
        (cx - 76, 256, 72, 60, (66, 102, 58, 255)),
        (cx + 76, 254, 72, 60, (64, 98, 56, 255)),
        (cx, 268, 92, 62, (72, 110, 62, 255)),
        (cx - 96, 194, 68, 62, (78, 120, 66, 255)),
        (cx + 96, 192, 68, 62, (76, 116, 64, 255)),
        (cx - 48, 152, 80, 68, (90, 134, 74, 255)),
        (cx + 50, 154, 78, 66, (88, 130, 72, 255)),
        (cx, 184, 90, 72, (96, 142, 78, 255)),
        (cx - 32, 102, 66, 52, (110, 156, 86, 255)),
        (cx + 36, 106, 62, 50, (108, 152, 84, 255)),
        (cx, 92, 72, 50, (124, 170, 94, 255)),
    ]
    for idx, (bx, by, rx, ry, col) in enumerate(lobes):
        ow = 5 if idx < 5 else 3
        ocol = INK if idx < 5 else (48, 66, 40, 185)
        _draw_ink_ellipse(d, [bx - rx, by - ry, bx + rx, by + ry], col, outline_w=ow, outline=ocol)

    # Inner scalloped leaf arcs & warm golden osmanthus blossoms
    rng = np.random.default_rng(3204)
    for bx, by, rx, ry, _ in lobes[3:]:
        d.arc([bx - rx + 14, by - ry + 12, bx + rx - 14, by + ry - 12], 195, 330, fill=(158, 196, 116, 135), width=4)
    for _ in range(48):
        ang = float(rng.uniform(0, 2 * math.pi))
        rad = float(rng.uniform(12, 122))
        px = cx + math.cos(ang) * rad * 1.1
        py = 182 + math.sin(ang) * rad * 0.78
        if py > 304 or py < 56:
            continue
        for dx, dy in ((0, 0), (5, 3), (-4, 4)):
            d.ellipse([px + dx - 3.5, py + dy - 3.5, px + dx + 3.5, py + dy + 3.5], fill=(238, 206, 98, 235))

    im = _add_watercolor_texture(im, seed=3205, amp=7.0)
    return _defringe_and_downsample(im, w, h)


def build_flower_planter(w: int = 120, h: int = 84) -> Image.Image:
    """Weathered stone & terracotta street flower planter box (街边石砌花坛)."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Stone planter box (perspective front + top rim)
    _draw_ink_rrect(d, [22, 88, W - 22, H - 14], 6, (152, 144, 132, 255), outline_w=5)
    # Stone mortar block divisions on front face
    _draw_ink_rrect(d, [16, 76, W - 16, 96], 5, (172, 164, 150, 255), outline_w=5)
    for vx in (74, 120, 166):
        d.line([(vx, 96), (vx, H - 16)], fill=INK_SOFT, width=3)
    d.rectangle([26, 98, W - 26, 108], fill=(104, 96, 86, 95))
    # Soil bed
    _draw_ink_rrect(d, [28, 70, W - 28, 86], 4, (92, 72, 56, 255), outline_w=3, outline=INK_SOFT)

    # Lush foliage & warm blooms
    foliage = [
        (56, 66, 28, 24, (74, 118, 62, 255)),
        (184, 66, 28, 24, (74, 118, 62, 255)),
        (96, 58, 34, 28, (88, 136, 70, 255)),
        (144, 58, 34, 28, (88, 136, 70, 255)),
        (120, 48, 38, 28, (106, 156, 82, 255)),
    ]
    for bx, by, rx, ry, col in foliage:
        _draw_ink_ellipse(d, [bx - rx, by - ry, bx + rx, by + ry], col, outline_w=4)

    flowers = [
        (58, 56, (214, 88, 76, 255)),
        (88, 44, (232, 186, 78, 255)),
        (120, 38, (220, 92, 80, 255)),
        (152, 46, (236, 192, 84, 255)),
        (182, 56, (212, 86, 76, 255)),
        (106, 62, (228, 124, 96, 255)),
        (138, 60, (228, 124, 96, 255)),
    ]
    for fx, fy, fcol in flowers:
        _draw_ink_ellipse(d, [fx - 9, fy - 9, fx + 9, fy + 9], fcol, outline_w=3, outline=INK_SOFT)
        d.ellipse([fx - 3, fy - 3, fx + 3, fy + 3], fill=(248, 224, 122, 255))

    im = _add_watercolor_texture(im, seed=3307, amp=6.0)
    return _defringe_and_downsample(im, w, h)


def build_wooden_bench(w: int = 136, h: int = 76) -> Image.Image:
    """1990s Jiangnan park wooden slat bench with cast-iron legs (长条木椅)."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Cast-iron legs (left & right)
    for lx in (42, W - 56):
        _draw_ink_rrect(d, [lx, 46, lx + 14, H - 12], 4, (64, 68, 70, 255), outline_w=4)
        _draw_ink_rrect(d, [lx - 4, H - 20, lx + 18, H - 10], 3, (56, 60, 62, 255), outline_w=4)

    # Backrest slats
    for sy in (26, 46, 66):
        _draw_ink_rrect(d, [22, sy, W - 22, sy + 14], 4, (164, 114, 72, 255), outline_w=4)
        d.line([(28, sy + 4), (W - 28, sy + 4)], fill=(192, 142, 96, 175), width=3)

    # Seat slats (slightly deeper forward perspective)
    for sy in (86, 102):
        _draw_ink_rrect(d, [18, sy, W - 18, sy + 14], 4, (176, 124, 78, 255), outline_w=4)
        d.line([(24, sy + 4), (W - 24, sy + 4)], fill=(204, 152, 104, 180), width=3)

    # Armrests / front cast-iron brackets
    for lx in (32, W - 46):
        _draw_ink_rrect(d, [lx, 74, lx + 14, H - 12], 5, (72, 76, 78, 255), outline_w=4)
        _draw_ink_rrect(d, [lx - 4, 68, lx + 18, 82], 5, (146, 98, 60, 255), outline_w=4)

    im = _add_watercolor_texture(im, seed=3409, amp=5.5)
    return _defringe_and_downsample(im, w, h)


def build_cargo_crates(w: int = 112, h: int = 92) -> Image.Image:
    """Stacked wooden market cargo crates & woven bamboo basket (木货箱与竹篓)."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    # Bottom large wooden crate (left-center)
    _draw_ink_rrect(d, [20, 82, 134, H - 12], 5, (166, 124, 78, 255), outline_w=5)
    # Top lid face
    _draw_ink_poly(d, [(20, 82), (38, 64), (150, 64), (134, 82)], (188, 146, 98, 255), outline_w=4)
    # Right side depth
    _draw_ink_poly(d, [(134, 82), (150, 64), (150, H - 26), (134, H - 12)], (134, 96, 58, 255), outline_w=4)
    # Slats & diagonal brace
    for py in (108, 136):
        d.line([(24, py), (130, py)], fill=INK_SOFT, width=3)
    d.line([(28, 88), (126, H - 18)], fill=(138, 98, 58, 210), width=8)
    d.line([(28, 88), (126, H - 18)], fill=INK_SOFT, width=3)

    # Top smaller crate tilted slightly
    _draw_ink_rrect(d, [44, 24, 118, 70], 4, (176, 134, 86, 255), outline_w=4)
    d.line([(48, 44), (114, 44)], fill=INK_SOFT, width=3)
    d.line([(80, 26), (80, 68)], fill=INK_SOFT, width=3)

    # Woven bamboo basket beside crates (right)
    _draw_ink_poly(d, [(138, 108), (198, 108), (190, H - 12), (146, H - 12)], (184, 152, 94, 255), outline_w=4)
    _draw_ink_ellipse(d, [136, 98, 200, 118], (164, 132, 76, 255), outline_w=4)
    _draw_ink_ellipse(d, [144, 102, 192, 114], (108, 82, 48, 255), outline_w=2, outline=INK_SOFT)
    # Produce peeking out of basket
    _draw_ink_ellipse(d, [152, 92, 174, 110], (198, 76, 62, 255), outline_w=3, outline=INK_SOFT)
    _draw_ink_ellipse(d, [168, 94, 190, 111], (118, 164, 78, 255), outline_w=3, outline=INK_SOFT)
    # Woven ribs
    for ry in (128, 148):
        d.line([(142, ry), (194, ry)], fill=INK_FAINT, width=3)

    im = _add_watercolor_texture(im, seed=3511, amp=6.0)
    return _defringe_and_downsample(im, w, h)


def build_vintage_bicycle(w: int = 124, h: int = 88) -> Image.Image:
    """1990s Chinese 28-inch steel bicycle '二八大杠' parked sideways."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)

    wheel_y = H - 46
    r_wheel = 34
    wx_l, wx_r = 58, W - 58

    # Wheels (tires + silver rims + spokes)
    for wx in (wx_l, wx_r):
        for ang_deg in range(0, 180, 22):
            rad = math.radians(ang_deg)
            dx = math.cos(rad) * (r_wheel - 3)
            dy = math.sin(rad) * (r_wheel - 3)
            d.line([(wx - dx, wheel_y - dy), (wx + dx, wheel_y + dy)], fill=(156, 154, 148, 180), width=2)
        d.ellipse([wx - r_wheel, wheel_y - r_wheel, wx + r_wheel, wheel_y + r_wheel], outline=INK, width=9)
        d.ellipse([wx - r_wheel + 2, wheel_y - r_wheel + 2, wx + r_wheel - 2, wheel_y + r_wheel - 2], outline=(92, 92, 90, 255), width=4)
        d.ellipse([wx - r_wheel + 5, wheel_y - r_wheel + 5, wx + r_wheel - 5, wheel_y + r_wheel - 5], outline=(196, 194, 186, 220), width=2)
        d.ellipse([wx - 6, wheel_y - 6, wx + 6, wheel_y + 6], fill=(168, 166, 158, 255), outline=INK, width=3)

    # Fenders
    d.arc([wx_l - r_wheel - 5, wheel_y - r_wheel - 5, wx_l + r_wheel + 5, wheel_y + r_wheel + 5], 190, 345, fill=(46, 74, 58, 255), width=6)
    d.arc([wx_r - r_wheel - 5, wheel_y - r_wheel - 5, wx_r + r_wheel + 5, wheel_y + r_wheel + 5], 195, 350, fill=(46, 74, 58, 255), width=6)

    # Rear cargo rack & kickstand
    d.line([(wx_l - 22, wheel_y - 38), (wx_l + 24, wheel_y - 38)], fill=INK, width=6)
    d.line([(wx_l - 18, wheel_y - 38), (wx_l, wheel_y)], fill=INK, width=4)
    d.line([(wx_l + 18, wheel_y - 38), (wx_l + 30, H - 10)], fill=INK, width=4)  # Kickstand

    # Classic double-bar dark green frame ("二八大杠")
    bb = (114, wheel_y + 2)
    seat_top = (94, wheel_y - 52)
    head_top = (164, wheel_y - 54)
    head_bot = (172, wheel_y - 36)
    frame_col = (44, 82, 62, 255)
    for a, b in [
        ((wx_l, wheel_y), bb),
        ((wx_l, wheel_y), seat_top),
        (bb, seat_top),
        (bb, head_bot),
        (seat_top, head_top),
        ((96, wheel_y - 44), (166, wheel_y - 44)),  # iconic double crossbar!
        (head_top, (wx_r, wheel_y)),
    ]:
        d.line([a, b], fill=INK, width=9)
        d.line([a, b], fill=frame_col, width=5)

    # Handlebar & front wire basket
    d.line([head_top, (160, wheel_y - 72), (144, wheel_y - 74)], fill=INK, width=6)
    d.line([(160, wheel_y - 72), (176, wheel_y - 72)], fill=(198, 194, 186, 255), width=4)
    _draw_ink_poly(d, [(172, wheel_y - 68), (206, wheel_y - 66), (200, wheel_y - 38), (174, wheel_y - 38)], (134, 128, 118, 175), outline_w=3)

    # Brown leather saddle & chain guard
    _draw_ink_ellipse(d, [76, wheel_y - 64, 108, wheel_y - 48], (124, 78, 48, 255), outline_w=4)
    _draw_ink_ellipse(d, [bb[0] - 12, bb[1] - 12, bb[0] + 12, bb[1] + 12], (176, 172, 162, 255), outline_w=3)

    return _defringe_and_downsample(im, w, h)


def build_street_lamp(w: int = 84, h: int = 230) -> Image.Image:
    """1990s cast-iron town lamppost with warm frosted lantern shade (铸铁路灯)."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = W * 0.5
    foot_y = H - 14

    # Fluted base pedestal
    _draw_ink_rrect(d, [cx - 22, foot_y - 16, cx + 22, foot_y], 4, (64, 68, 70, 255), outline_w=5)
    _draw_ink_poly(d, [(cx - 16, foot_y - 16), (cx - 11, foot_y - 68), (cx + 11, foot_y - 68), (cx + 16, foot_y - 16)], (74, 78, 80, 255), outline_w=5)
    _draw_ink_rrect(d, [cx - 14, foot_y - 76, cx + 14, foot_y - 64], 4, (86, 90, 92, 255), outline_w=4)

    # Tapered cast-iron pole
    _draw_ink_poly(d, [(cx - 8, foot_y - 76), (cx - 5, 86), (cx + 5, 86), (cx + 8, foot_y - 76)], (68, 72, 74, 255), outline_w=4)
    d.line([(cx - 2, foot_y - 80), (cx - 1, 90)], fill=(112, 116, 118, 175), width=3)

    # Decorative gooseneck arm curving right-and-up to lamp head
    arm_pts = [
        (cx, 90),
        (cx + 8, 52),
        (cx + 28, 34),
        (cx + 46, 44),
        (cx + 48, 60),
    ]
    d.line(arm_pts, fill=INK, width=10, joint="curve")
    d.line(arm_pts, fill=(76, 80, 82, 255), width=5, joint="curve")

    # Warm lantern hood & frosted glass bulb
    hx = cx + 48
    _draw_ink_poly(d, [(hx - 24, 76), (hx - 8, 56), (hx + 8, 56), (hx + 24, 76)], (56, 60, 62, 255), outline_w=4)
    _draw_ink_poly(d, [(hx - 18, 76), (hx + 18, 76), (hx + 13, 102), (hx - 13, 102)], (248, 232, 176, 255), outline_w=4)
    d.ellipse([hx - 7, 80, hx + 7, 94], fill=(255, 248, 212, 255))

    return _defringe_and_downsample(im, w, h)


def build_stone_bollard(w: int = 56, h: int = 72) -> Image.Image:
    """Chamfered weathered granite alley/bridge bollard (青石路桩)."""
    ss = 2
    W, H = w * ss, h * ss
    im = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    d = ImageDraw.Draw(im)
    cx = W * 0.5
    foot_y = H - 10

    # Stone base collar
    _draw_ink_rrect(d, [cx - 26, foot_y - 16, cx + 26, foot_y], 5, (132, 124, 110, 255), outline_w=4)
    # Chamfered cylindrical stone pillar
    _draw_ink_poly(
        d,
        [
            (cx - 18, foot_y - 14),
            (cx - 18, 32),
            (cx - 11, 20),
            (cx + 11, 20),
            (cx + 18, 32),
            (cx + 18, foot_y - 14),
        ],
        (164, 156, 140, 255),
        outline_w=5,
    )
    # Faceted shading & carved horizontal groove
    d.polygon([(cx + 4, 22), (cx + 16, 32), (cx + 16, foot_y - 16), (cx + 4, foot_y - 16)], fill=(134, 126, 112, 200))
    d.line([(cx - 12, 32), (cx - 12, foot_y - 20)], fill=(192, 184, 168, 175), width=4)
    d.line([(cx - 16, 46), (cx + 16, 46)], fill=INK_SOFT, width=3)
    d.line([(cx - 16, 54), (cx + 16, 54)], fill=INK_SOFT, width=3)

    im = _add_watercolor_texture(im, seed=3613, amp=5.0)
    return _defringe_and_downsample(im, w, h)


def make_prop_sheet(props: list[tuple[str, Image.Image]], out_path: Path) -> None:
    cols = 4
    rows = (len(props) + cols - 1) // cols
    cw, ch, pad = 280, 310, 14
    W = pad + cols * (cw + pad)
    H = 44 + pad + rows * (ch + pad)
    canvas = Image.new("RGBA", (W, H), (236, 232, 224, 255))
    d = ImageDraw.Draw(canvas)
    try:
        font = ImageFont.truetype("/System/Library/Fonts/Helvetica.ttc", 13)
    except Exception:
        font = ImageFont.load_default()
    d.text((pad, 12), "M3 Town Environmental Props QA (Warm Paper | Dark Slate)", fill=(44, 34, 30, 255), font=font)

    for idx, (label, im) in enumerate(props):
        r, c = idx // cols, idx % cols
        x0 = pad + c * (cw + pad)
        y0 = 44 + pad + r * (ch + pad)
        d.rectangle([x0, y0, x0 + cw // 2, y0 + ch], fill=(244, 238, 228, 255))
        d.rectangle([x0 + cw // 2, y0, x0 + cw, y0 + ch], fill=(38, 42, 48, 255))
        mw, mh = cw - 20, ch - 36
        sc = min(mw / max(1, im.width), mh / max(1, im.height), 1.0)
        nw, nh = max(1, int(round(im.width * sc))), max(1, int(round(im.height * sc)))
        thumb = im.resize((nw, nh), Image.Resampling.LANCZOS)
        canvas.alpha_composite(thumb, (x0 + (cw - nw) // 2, y0 + 28 + (mh - nh) // 2))
        d.rectangle([x0 + 4, y0 + 4, x0 + 220, y0 + 22], fill=(255, 255, 255, 225))
        d.text((x0 + 8, y0 + 6), f"{label} ({im.width}x{im.height})", fill=(40, 32, 28, 255), font=font)

    canvas.convert("RGB").save(out_path)


def main() -> None:
    TOWN_DIR.mkdir(parents=True, exist_ok=True)
    REVIEW_DIR.mkdir(parents=True, exist_ok=True)

    builders = [
        ("prop_willow_tree.png", build_willow_tree(260, 300)),
        ("prop_osmanthus_tree.png", build_osmanthus_tree(220, 250)),
        ("prop_flower_planter.png", build_flower_planter(120, 84)),
        ("prop_wooden_bench.png", build_wooden_bench(136, 76)),
        ("prop_cargo_crates.png", build_cargo_crates(112, 92)),
        ("prop_vintage_bicycle.png", build_vintage_bicycle(124, 88)),
        ("prop_street_lamp.png", build_street_lamp(84, 230)),
        ("prop_stone_bollard.png", build_stone_bollard(56, 72)),
    ]

    for fname, im in builders:
        out_p = TOWN_DIR / fname
        im.save(out_p)
        print(f"SAVED {fname}: size={im.size}")

    qa_path = REVIEW_DIR / "00_town_props_qa.png"
    make_prop_sheet(builders, qa_path)
    print(f"TOWN_PROPS_BUILT QA={qa_path}")


if __name__ == "__main__":
    main()
