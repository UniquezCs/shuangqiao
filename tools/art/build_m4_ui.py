#!/usr/bin/env python3
"""
Builds all Milestone M4 UI & Hotbar pixel-art textures under `assets/sprites_2d/ui/`:
- panel_retro_wood.png (256x256, 64x64 @ 4x)
- hud_wooden_ledger.png (480x108, 120x27 @ 4x)
- btn_wood_normal.png (160x48, 40x12 @ 4x)
- btn_wood_green.png (160x48, 40x12 @ 4x)
- btn_wood_red.png (160x48, 40x12 @ 4x)
- seal_badge.png (64x64, 16x16 @ 4x)
- blanket_grid_cloth.png (432x288, 108x72 @ 4x, frayed binary-alpha woven linen)
- hotbar_bar.png (384x64, 96x16 @ 4x)
- hotbar_slot_normal.png (64x64, 16x16 @ 4x)
- hotbar_slot_active.png (64x64, 16x16 @ 4x)

Every output enforces <= 32 opaque colors, semi_alpha == 0, outer_pale == 0,
and protagonist-anchored OUT_INK (#14151B) crisp outlines.
"""

from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from m2_palette_and_helpers import (  # noqa: E402
    OUT_INK,
    OUT_SLATE,
    RAMP_CREAM_FOOD,
    RAMP_ENAMEL_GREEN,
    RAMP_KRAFT,
    RAMP_LINEN,
    RAMP_RED,
    RAMP_SIGN_BLUE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_WOOD,
    ROOT_DIR,
    ArtCanvas,
    audit_png,
    hash2d,
)

UI_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "ui")
PAPER_CREAM = "#F5EAD2"
PAPER_BRIGHT = "#FFF8EA"
PAPER_SHADE = "#EBDCB8"
PAPER_EDGE = "#D8C298"


def _used_palette(c: ArtCanvas) -> list[str]:
    fg = c.buf[:, :, 3] > 0
    uniq = c.buf[:, :, :3][fg]
    seen: list[str] = []
    seen_set: set[str] = set()
    for r, g, b in uniq.tolist():
        hx = f"#{r:02X}{g:02X}{b:02X}"
        if hx not in seen_set:
            seen_set.add(hx)
            seen.append(hx)
    return seen


def _cut_outer_corners(c: ArtCanvas) -> None:
    w, h = c.w, c.h
    for x, y in [(0, 0), (w - 1, 0), (0, h - 1), (w - 1, h - 1)]:
        c.clear_px(x, y)
    for x, y in [(1, 1), (w - 2, 1), (1, h - 2), (w - 2, h - 2)]:
        c.px(x, y, OUT_INK)


def build_panel_retro_wood() -> tuple[ArtCanvas, int]:
    # 64x64 @ 4x = 256x256 (4 art px = 16 PNG px frame)
    c = ArtCanvas(64, 64)
    w, h = 64, 64
    c.rect(0, 0, w - 1, h - 1, fill=PAPER_CREAM, outline=OUT_INK)
    # Carved walnut wooden frame (thickness 4 art px -> 16 PNG px)
    c.rect(1, 1, w - 2, h - 2, fill=None, outline=RAMP_WOOD[1])
    c.rect(2, 2, w - 3, h - 3, fill=None, outline=RAMP_WOOD[2])
    c.rect(3, 3, w - 4, h - 4, fill=None, outline=OUT_INK)
    # Inner parchment bevel shadow
    c.hline(4, w - 5, 4, PAPER_SHADE)
    c.vline(4, 4, h - 5, PAPER_SHADE)
    c.hline(4, w - 5, h - 5, PAPER_EDGE)
    c.vline(w - 5, 4, h - 5, PAPER_EDGE)
    # Subtle wood grain ticks along outer timber border
    for x in range(8, w - 8, 5):
        c.px(x, 1, RAMP_WOOD[0])
        c.px(x + 2, 2, RAMP_WOOD[3])
        c.px(x, h - 2, RAMP_WOOD[0])
        c.px(x + 1, h - 3, RAMP_WOOD[1])
    for y in range(8, h - 8, 5):
        c.px(1, y, RAMP_WOOD[0])
        c.px(2, y + 2, RAMP_WOOD[3])
        c.px(w - 2, y, RAMP_WOOD[0])
        c.px(w - 3, y + 1, RAMP_WOOD[1])
    # Brass corner brackets + rivets
    for bx, by in [(1, 1), (w - 5, 1), (1, h - 5), (w - 5, h - 5)]:
        c.rect(bx, by, bx + 3, by + 3, fill=RAMP_SIGN_GOLD[1], outline=RAMP_WOOD[0])
        c.px(bx + 1, by + 1, RAMP_SIGN_GOLD[3])
    _cut_outer_corners(c)
    return c, 4


def build_hud_wooden_ledger() -> tuple[ArtCanvas, int]:
    # 120x27 @ 4x = 480x108 (3 art px = 12 PNG px frame)
    c = ArtCanvas(120, 27)
    w, h = 120, 27
    c.rect(0, 0, w - 1, h - 1, fill=PAPER_CREAM, outline=OUT_INK)
    c.rect(1, 1, w - 2, h - 2, fill=None, outline=RAMP_WOOD[1])
    c.rect(2, 2, w - 3, h - 3, fill=None, outline=OUT_INK)
    # Inner cream paper subtle border
    c.hline(3, w - 4, 3, PAPER_BRIGHT)
    c.vline(3, 3, h - 4, PAPER_SHADE)
    c.hline(3, w - 4, h - 4, PAPER_SHADE)
    c.vline(w - 4, 3, h - 4, PAPER_SHADE)
    # Ledger binding brass corners
    for bx, by in [(1, 1), (w - 4, 1), (1, h - 4), (w - 4, h - 4)]:
        c.rect(bx, by, bx + 2, by + 2, fill=RAMP_SIGN_GOLD[1], outline=RAMP_WOOD[0])
        c.px(bx + 1, by + 1, RAMP_SIGN_GOLD[3])
    c.hline(58, 61, 1, RAMP_SIGN_GOLD[2])
    c.hline(58, 61, h - 2, RAMP_SIGN_GOLD[1])
    _cut_outer_corners(c)
    return c, 4


def _build_button_plaque(
    w: int,
    h: int,
    top_hi: str,
    fill_mid: str,
    bot_sh: str,
    rim_dark: str,
    rivet: str,
) -> ArtCanvas:
    c = ArtCanvas(w, h)
    c.rect(0, 0, w - 1, h - 1, fill=fill_mid, outline=OUT_INK)
    c.hline(1, w - 2, 1, top_hi)
    c.vline(1, 1, h - 2, top_hi)
    c.hline(1, w - 2, h - 2, bot_sh)
    c.vline(w - 2, 1, h - 2, bot_sh)
    for rx, ry in [(2, 2), (w - 3, 2), (2, h - 3), (w - 3, h - 3)]:
        c.px(rx, ry, rivet)
    _cut_outer_corners(c)
    return c


def build_btn_wood_normal() -> tuple[ArtCanvas, int]:
    return _build_button_plaque(
        40, 12,
        top_hi=PAPER_BRIGHT,
        fill_mid=PAPER_CREAM,
        bot_sh=RAMP_KRAFT[3],
        rim_dark=RAMP_KRAFT[1],
        rivet=RAMP_KRAFT[2],
    ), 4


def build_btn_wood_green() -> tuple[ArtCanvas, int]:
    return _build_button_plaque(
        40, 12,
        top_hi=RAMP_ENAMEL_GREEN[3],
        fill_mid=RAMP_ENAMEL_GREEN[2],
        bot_sh=RAMP_ENAMEL_GREEN[1],
        rim_dark=RAMP_ENAMEL_GREEN[0],
        rivet=RAMP_SIGN_GOLD[2],
    ), 4


def build_btn_wood_red() -> tuple[ArtCanvas, int]:
    return _build_button_plaque(
        40, 12,
        top_hi=RAMP_RED[3],
        fill_mid=RAMP_SIGN_RED[1],
        bot_sh=RAMP_SIGN_RED[0],
        rim_dark=RAMP_RED[0],
        rivet=RAMP_SIGN_GOLD[2],
    ), 4


def build_seal_badge() -> tuple[ArtCanvas, int]:
    # 16x16 @ 4x = 64x64
    c = ArtCanvas(16, 16)
    c.rect(0, 0, 15, 15, fill=RAMP_SIGN_RED[1], outline=OUT_INK)
    c.rect(1, 1, 14, 14, fill=RAMP_SIGN_RED[1], outline=RAMP_RED[0])
    c.hline(2, 13, 2, RAMP_RED[3])
    c.vline(2, 2, 13, RAMP_RED[3])
    c.hline(2, 13, 13, RAMP_SIGN_RED[0])
    c.vline(13, 2, 13, RAMP_SIGN_RED[0])
    # Inner carved stone stamp line
    c.rect(3, 3, 12, 12, fill=RAMP_SIGN_RED[1], outline=RAMP_SIGN_RED[2])
    _cut_outer_corners(c)
    return c, 4


def build_blanket_grid_cloth() -> tuple[ArtCanvas, int]:
    # 108x72 @ 4x = 432x288 — matching build_m2_props.py:build_prop_stall_blanket()
    w, h = 108, 72
    c = ArtCanvas(w, h)
    # Main cloth body inside (x=2..105, y=2..69)
    for y in range(2, h - 2):
        for x in range(2, w - 2):
            warp = (x % 2 == 0)
            weft = (y % 2 == 0)
            if x <= 4 or x >= w - 5 or y <= 4 or y >= h - 5:
                col = RAMP_SIGN_BLUE[1] if ((x + y) % 2 == 0) else RAMP_SIGN_BLUE[0]
            elif x in (6, w - 7) or y in (6, h - 7):
                col = RAMP_SIGN_RED[1]
            else:
                if warp and weft:
                    col = RAMP_LINEN[3]
                elif warp or weft:
                    col = RAMP_LINEN[2]
                else:
                    col = RAMP_LINEN[1]
                # Diagonal cloth folds for authentic woven texture & luma variance
                if abs((x - 18) - (y * 2)) <= 1 or abs((x - 86) + (y * 2 - 64)) <= 1:
                    col = RAMP_LINEN[0]
                elif abs((x - 20) - (y * 2)) <= 1:
                    col = RAMP_CREAM_FOOD[3]
            c.px(x, y, col)

    c.rect(2, 2, w - 3, h - 3, fill=None, outline=OUT_INK)

    # Deterministic frayed edge notches & dark-linen tassels into outer 4px PNG band
    for x in range(3, w - 3):
        h_top = hash2d(x, 1, 401) % 7
        h_bot = hash2d(x, 2, 401) % 7
        if h_top == 0:
            c.clear_px(x, 2)
            c.px(x, 3, OUT_INK)
        elif h_top in (1, 2):
            c.px(x, 1, RAMP_LINEN[0])
            if h_top == 1 and x % 3 == 0:
                c.px(x, 0, RAMP_LINEN[0])
        if h_bot == 0:
            c.clear_px(x, h - 3)
            c.px(x, h - 4, OUT_INK)
        elif h_bot in (1, 2):
            c.px(x, h - 2, RAMP_LINEN[0])
            if h_bot == 1 and x % 3 == 0:
                c.px(x, h - 1, RAMP_LINEN[0])

    for y in range(3, h - 3):
        h_l = hash2d(1, y, 409) % 6
        h_r = hash2d(2, y, 409) % 6
        if h_l == 0:
            c.clear_px(2, y)
            c.px(3, y, OUT_INK)
        elif h_l in (1, 2):
            c.px(1, y, RAMP_LINEN[0])
            if h_l == 1 and y % 3 == 0:
                c.px(0, y, RAMP_LINEN[0])
        if h_r == 0:
            c.clear_px(w - 3, y)
            c.px(w - 4, y, OUT_INK)
        elif h_r in (1, 2):
            c.px(w - 2, y, RAMP_LINEN[0])
            if h_r == 1 and y % 3 == 0:
                c.px(w - 1, y, RAMP_LINEN[0])

    # Clear all 4 outer corners cleanly
    for cx, cy in [
        (0, 0), (1, 0), (0, 1),
        (w - 1, 0), (w - 2, 0), (w - 1, 1),
        (0, h - 1), (1, h - 1), (0, h - 2),
        (w - 1, h - 1), (w - 2, h - 1), (w - 1, h - 2),
    ]:
        c.clear_px(cx, cy)
    return c, 4


def build_hotbar_bar() -> tuple[ArtCanvas, int]:
    # 96x16 @ 4x = 384x64
    w, h = 96, 16
    c = ArtCanvas(w, h)
    c.rect(0, 0, w - 1, h - 1, fill=RAMP_KRAFT[0], outline=OUT_INK)
    c.rect(1, 1, w - 2, h - 2, fill=None, outline=RAMP_WOOD[1])
    c.rect(2, 2, w - 3, h - 3, fill=RAMP_KRAFT[0], outline=RAMP_WOOD[2])
    c.hline(3, w - 4, 3, RAMP_WOOD[0])
    c.hline(3, w - 4, h - 4, RAMP_KRAFT[1])
    # Brass corner caps
    for bx, by in [(1, 1), (w - 3, 1), (1, h - 3), (w - 3, h - 3)]:
        c.rect(bx, by, bx + 1, by + 1, fill=RAMP_SIGN_GOLD[2])
        c.px(bx, by, RAMP_SIGN_GOLD[3])
    _cut_outer_corners(c)
    return c, 4


def build_hotbar_slot_normal() -> tuple[ArtCanvas, int]:
    # 16x16 @ 4x = 64x64
    c = ArtCanvas(16, 16)
    c.rect(0, 0, 15, 15, fill=PAPER_CREAM, outline=OUT_INK)
    c.rect(1, 1, 14, 14, fill=PAPER_CREAM, outline=RAMP_KRAFT[1])
    c.hline(2, 13, 2, PAPER_BRIGHT)
    c.vline(2, 2, 13, PAPER_SHADE)
    c.hline(2, 13, 13, PAPER_SHADE)
    c.vline(13, 2, 13, PAPER_SHADE)
    _cut_outer_corners(c)
    return c, 4


def build_hotbar_slot_active() -> tuple[ArtCanvas, int]:
    # 16x16 @ 4x = 64x64
    c = ArtCanvas(16, 16)
    c.rect(0, 0, 15, 15, fill=PAPER_BRIGHT, outline=OUT_INK)
    c.rect(1, 1, 14, 14, fill=PAPER_BRIGHT, outline=RAMP_SIGN_RED[1])
    c.rect(2, 2, 13, 13, fill=PAPER_BRIGHT, outline=RAMP_SIGN_GOLD[2])
    c.px(2, 2, RAMP_SIGN_GOLD[3])
    c.px(13, 2, RAMP_SIGN_GOLD[3])
    c.px(2, 13, RAMP_SIGN_GOLD[3])
    c.px(13, 13, RAMP_SIGN_GOLD[3])
    _cut_outer_corners(c)
    return c, 4


def analyze_cloth_py(path: str) -> dict:
    img = Image.open(path).convert("RGBA")
    arr = np.array(img, dtype=np.float32) / 255.0
    h, w, _ = arr.shape
    alpha = arr[:, :, 3]
    transparent_px = int(np.sum(alpha < 0.05))
    semi_transparent_px = int(np.sum((alpha >= 0.05) & (alpha < 0.98)))
    yy, xx = np.mgrid[0:h, 0:w]
    edge_mask = (xx < 4) | (xx >= w - 4) | (yy < 4) | (yy >= h - 4)
    edge_non_opaque_px = int(np.sum(edge_mask & (alpha < 0.98)))
    interior = (alpha > 0.85) & (xx >= 10) & (xx < w - 10) & (yy >= 10) & (yy < h - 10) & (xx % 3 == 0) & (yy % 3 == 0)
    luma = 0.299 * arr[:, :, 0] + 0.587 * arr[:, :, 1] + 0.114 * arr[:, :, 2]
    vals = luma[interior]
    luma_stddev = float(np.std(vals)) if len(vals) > 0 else 0.0
    corners = [float(alpha[0, 0]), float(alpha[0, w - 1]), float(alpha[h - 1, 0]), float(alpha[h - 1, w - 1])]
    return {
        "width": w,
        "height": h,
        "aspect": max(w, h) / max(1, min(w, h)),
        "transparent_px": transparent_px,
        "semi_transparent_px": semi_transparent_px,
        "edge_non_opaque_px": edge_non_opaque_px,
        "luma_stddev": luma_stddev,
        "corners": corners,
    }


def main() -> int:
    os.makedirs(UI_DIR, exist_ok=True)
    builders = [
        ("panel_retro_wood.png", build_panel_retro_wood),
        ("hud_wooden_ledger.png", build_hud_wooden_ledger),
        ("btn_wood_normal.png", build_btn_wood_normal),
        ("btn_wood_green.png", build_btn_wood_green),
        ("btn_wood_red.png", build_btn_wood_red),
        ("seal_badge.png", build_seal_badge),
        ("blanket_grid_cloth.png", build_blanket_grid_cloth),
        ("hotbar_bar.png", build_hotbar_bar),
        ("hotbar_slot_normal.png", build_hotbar_slot_normal),
        ("hotbar_slot_active.png", build_hotbar_slot_active),
    ]
    for fname, fn in builders:
        canvas, scale = fn()
        pal = _used_palette(canvas)
        out_path = os.path.join(UI_DIR, fname)
        res = canvas.export(out_path, upscale=scale, palette_hex=pal, run_fringe_purify=False)
        print(
            f"[M4-UI] {fname}: size={res['size']} block={res['block_scale']}x "
            f"colors={res['uniq_colors']} semi={res['semi_alpha']} pale={res['outer_pale']}"
        )

    cloth_stats = analyze_cloth_py(os.path.join(UI_DIR, "blanket_grid_cloth.png"))
    print(f"[M4-UI] cloth audit: {cloth_stats}")
    assert cloth_stats["width"] == 432 and cloth_stats["height"] == 288
    assert cloth_stats["edge_non_opaque_px"] > 40
    assert cloth_stats["semi_transparent_px"] == 0
    assert cloth_stats["luma_stddev"] > 0.015
    assert all(a < 0.05 for a in cloth_stats["corners"])
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
