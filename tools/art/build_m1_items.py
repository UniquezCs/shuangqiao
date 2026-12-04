#!/usr/bin/env python3
"""
Builds all 36 item, tool, supply, gift, produce, and seed packet icons in `assets/sprites_2d/items/`.

Every icon is authored on a 32x32 art-pixel grid, outline-locked (`#14151B` / `#040406`),
purified via `purify_outer_fringe`, palette-locked (`<= 32` opaque colors via `snap_to_palette`),
and upscaled 4x via NEAREST to 128x128 PNGs.
"""

from __future__ import annotations

import os
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from pixel_common import (  # noqa: E402
    ArtCanvas,
    OUT_BLACK,
    OUT_INK,
    OUT_SLATE,
    RAMP_AUTUMN_LEAF,
    RAMP_BLUE_RETRO,
    RAMP_CABBAGE,
    RAMP_CHESTNUT,
    RAMP_CREAM_FOOD,
    RAMP_ENAMEL_GREEN,
    RAMP_GRAPE,
    RAMP_IRON,
    RAMP_KRAFT,
    RAMP_LEAF,
    RAMP_ORANGE,
    RAMP_PEACH,
    RAMP_PLUM_GREEN,
    RAMP_RED,
    RAMP_TIN,
    RAMP_WATERMELON_RIND,
    RAMP_WOOD,
    RAMP_YELLOW_GOLD,
    ROOT_DIR,
    SPEC_CREAM,
)

ITEMS_OUT_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "items")
BASE_OUTLINES = [OUT_BLACK, OUT_INK, OUT_SLATE, SPEC_CREAM]


def _draw_leaf_cluster(c: ArtCanvas, points: list[tuple[int, int, int]]) -> None:
    """points: list of (x, y, tone_idx 0..3)."""
    for x, y, t in points:
        c.px(x, y, RAMP_LEAF[t])


# ---------------------------------------------------------------------------
# Tools (3)
# ---------------------------------------------------------------------------
def draw_hoe() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Diagonal wooden handle from bottom-left (6,26) to top-right (24,8)
    for t in range(19):
        x = 6 + t
        y = 26 - t
        c.px(x, y, RAMP_WOOD[1])
        c.px(x + 1, y, RAMP_WOOD[2])
        c.px(x, y - 1, RAMP_WOOD[2])
        if t % 4 == 1:
            c.px(x, y - 1, RAMP_WOOD[3])
    # Grip cap at bottom-left
    c.px(5, 26, RAMP_WOOD[0])
    c.px(6, 27, RAMP_WOOD[0])
    c.px(7, 26, RAMP_WOOD[1])

    # Iron socket collar near top of handle
    for dx in (-1, 0, 1, 2):
        for dy in (-1, 0, 1):
            if abs(dx) + abs(dy) <= 2:
                c.px(21 + dx, 11 + dy, RAMP_IRON[1])
    c.px(21, 10, RAMP_IRON[2])
    c.px(22, 10, RAMP_IRON[3])

    # Heavy forged hoe blade curving down-left from socket (13..22, 5..17)
    blade_pts = [
        (19, 8), (22, 8), (23, 10), (19, 12),
        (15, 13), (12, 15), (9, 17), (7, 15),
        (10, 12), (14, 10), (17, 9),
    ]
    c.polygon(blade_pts, RAMP_IRON[1])
    # Sharpened outer beveled edge + bright top highlight
    for x, y in [(14, 10), (15, 10), (16, 9), (17, 9), (18, 9), (19, 9), (20, 9)]:
        c.px(x, y, RAMP_IRON[2])
    for x, y in [(8, 15), (9, 16), (10, 15), (11, 14), (12, 14), (13, 13), (10, 13), (11, 12)]:
        c.px(x, y, RAMP_IRON[3])
    c.px(8, 16, SPEC_CREAM)
    c.px(9, 15, SPEC_CREAM)
    c.px(23, 9, RAMP_WOOD[0])
    c.px(24, 8, RAMP_WOOD[1])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_WOOD + RAMP_IRON
    return c, pal


def draw_watering_can() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Loop handle on left/top
    for y in range(11, 23):
        c.px(4, y, RAMP_ENAMEL_GREEN[0])
        c.px(5, y, RAMP_ENAMEL_GREEN[2])
    for x in range(5, 11):
        c.px(x, 10, RAMP_ENAMEL_GREEN[1])
        c.px(x, 11, RAMP_ENAMEL_GREEN[2])
    c.px(5, 22, RAMP_ENAMEL_GREEN[0])
    c.px(6, 22, RAMP_ENAMEL_GREEN[1])
    c.px(7, 22, RAMP_ENAMEL_GREEN[1])
    c.px(8, 22, RAMP_ENAMEL_GREEN[0])

    # Top carry handle arch
    for x in range(10, 18):
        y = 5 if 12 <= x <= 15 else 6
        c.px(x, y, RAMP_ENAMEL_GREEN[1])
        c.px(x, y + 1, RAMP_ENAMEL_GREEN[2])
    c.px(10, 7, RAMP_ENAMEL_GREEN[0])
    c.px(10, 8, RAMP_ENAMEL_GREEN[1])
    c.px(17, 7, RAMP_ENAMEL_GREEN[0])
    c.px(17, 8, RAMP_ENAMEL_GREEN[1])

    # Enamel green body (x=8..19, y=10..24)
    c.rect(8, 10, 19, 24, fill=RAMP_ENAMEL_GREEN[1])
    # Top rim / filler cap (galvanized tin trim)
    c.hline(9, 18, 9, RAMP_TIN[1])
    c.hline(10, 17, 8, RAMP_TIN[2])
    c.hline(11, 15, 8, RAMP_TIN[3])
    # Cylindrical shading on body (lit left-center, shadow right)
    for y in range(10, 24):
        c.px(8, y, RAMP_ENAMEL_GREEN[2])
        c.px(9, y, RAMP_ENAMEL_GREEN[2])
        c.px(10, y, RAMP_ENAMEL_GREEN[3])
        c.px(11, y, RAMP_ENAMEL_GREEN[3])
        c.px(12, y, RAMP_ENAMEL_GREEN[2])
        c.px(17, y, RAMP_ENAMEL_GREEN[0])
        c.px(18, y, RAMP_ENAMEL_GREEN[0])
        c.px(19, y, RAMP_ENAMEL_GREEN[0])
    # Horizontal rib bands + base rim
    c.hline(8, 19, 14, RAMP_ENAMEL_GREEN[0])
    c.hline(9, 16, 15, RAMP_ENAMEL_GREEN[3])
    c.hline(8, 19, 24, RAMP_ENAMEL_GREEN[0])
    c.hline(9, 18, 25, RAMP_TIN[0])

    # Galvanized tin spout going from (19,19) up-right to rose at (26,11)
    for t in range(8):
        sx = 19 + t
        sy = 20 - t
        c.px(sx, sy, RAMP_TIN[1])
        c.px(sx, sy - 1, RAMP_TIN[2])
        if t < 4:
            c.px(sx, sy + 1, RAMP_TIN[0])
    # Spout rose (sprinkler head)
    c.rect(25, 9, 27, 13, fill=RAMP_TIN[2])
    c.px(26, 8, RAMP_TIN[3])
    c.px(28, 10, RAMP_TIN[3])
    c.px(28, 11, RAMP_TIN[1])
    c.px(28, 12, RAMP_TIN[0])
    c.px(27, 13, RAMP_TIN[0])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_ENAMEL_GREEN + RAMP_TIN
    return c, pal


def draw_sickle() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Turned wooden handle bottom-left (6,26) to ferrule (13,19)
    for t in range(8):
        x = 6 + t
        y = 26 - t
        c.px(x, y, RAMP_WOOD[1])
        c.px(x - 1, y, RAMP_WOOD[2])
        c.px(x, y + 1, RAMP_WOOD[0])
    c.px(5, 27, RAMP_WOOD[0])
    # Brass/tin ferrule
    c.rect(12, 18, 14, 20, fill=RAMP_TIN[2])
    c.px(12, 18, RAMP_TIN[3])
    c.px(14, 20, RAMP_TIN[0])

    # Crescent moon blade sweeping up-left then curving right to tip (25, 11)
    for y in range(6, 19):
        for x in range(11, 27):
            # Outer arc vs inner arc centered near (20, 14)
            dx = x - 20.5
            dy = y - 14.5
            r_out = (dx * 0.95) ** 2 + (dy * 1.1) ** 2
            # Shift inner cutout right-down so left & top blade is thicker
            dx2 = x - 22.0
            dy2 = y - 15.8
            r_in = (dx2 * 0.95) ** 2 + (dy2 * 1.1) ** 2
            if r_out <= 88.0 and r_in >= 44.0 and (y <= 17 or x <= 16) and (x <= 25 or y <= 12):
                if r_in <= 54.0:
                    c.px(x, y, RAMP_IRON[3])  # keen inner cutting edge
                elif r_out >= 72.0:
                    c.px(x, y, RAMP_IRON[0])  # dark spine
                else:
                    c.px(x, y, RAMP_IRON[2] if (x + y) < 30 else RAMP_IRON[1])
    # Taper tip
    c.px(25, 10, RAMP_IRON[2])
    c.px(26, 11, RAMP_IRON[3])
    c.px(16, 11, SPEC_CREAM)
    c.px(17, 10, SPEC_CREAM)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_WOOD + RAMP_TIN + RAMP_IRON
    return c, pal


# ---------------------------------------------------------------------------
# Supplies / Food / Gifts (4)
# ---------------------------------------------------------------------------
def draw_fertilizer() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Woven sack body (x=7..24, y=9..26) with crimped top ears (y=5..8)
    for x in range(9, 23):
        for y in range(5, 9):
            if y == 5 and x in (10, 11, 20, 21):
                c.px(x, y, RAMP_CREAM_FOOD[2])
            elif y >= 6:
                c.px(x, y, RAMP_CREAM_FOOD[2] if x < 17 else RAMP_CREAM_FOOD[1])
    # Neck tie band
    c.hline(10, 21, 8, RAMP_KRAFT[1])
    c.hline(10, 21, 9, RAMP_KRAFT[0])
    # Bulging sack body
    for y in range(10, 27):
        inset = 0 if 13 <= y <= 23 else (1 if y in (11, 12, 24, 25) else 2)
        for x in range(6 + inset, 26 - inset):
            if x <= 9:
                col = RAMP_CREAM_FOOD[3]
            elif x <= 18:
                col = RAMP_CREAM_FOOD[2]
            else:
                col = RAMP_CREAM_FOOD[1]
            if y >= 24:
                col = RAMP_CREAM_FOOD[0]
            c.px(x, y, col)
    # Retro blue header band + green sprout emblem on bag front
    c.hline(7, 24, 13, RAMP_BLUE_RETRO[2])
    c.hline(7, 24, 14, RAMP_BLUE_RETRO[1])
    # Sprout emblem in center
    c.vline(15, 17, 22, RAMP_LEAF[1])
    c.vline(16, 17, 22, RAMP_LEAF[2])
    c.polygon([(15, 18), (11, 16), (11, 19), (14, 20)], RAMP_LEAF[3])
    c.polygon([(16, 18), (20, 16), (20, 19), (17, 20)], RAMP_LEAF[2])
    c.px(11, 17, RAMP_LEAF[2])
    c.px(20, 18, RAMP_LEAF[1])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CREAM_FOOD + RAMP_KRAFT + RAMP_BLUE_RETRO + RAMP_LEAF
    return c, pal


def draw_breakfast_bun() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Ceramic bowl of hot soy milk on left-back (cx=12, cy=19)
    c.shaded_ellipse(12, 21, 7.5, 5.0, RAMP_BLUE_RETRO)
    c.rect(5, 17, 19, 21, fill=RAMP_BLUE_RETRO[2])
    for y in range(17, 22):
        c.px(17, y, RAMP_BLUE_RETRO[1])
        c.px(18, y, RAMP_BLUE_RETRO[0])
        c.px(19, y, RAMP_BLUE_RETRO[0])
    # Bowl rim + creamy soy milk inside
    c.ellipse(12, 16.5, 7.5, 3.0, fill=SPEC_CREAM)
    c.ellipse(12, 16.5, 6.2, 2.2, fill=RAMP_CREAM_FOOD[3])
    c.px(10, 16, SPEC_CREAM)
    c.px(11, 16, SPEC_CREAM)
    # Cute little rising steam wisps
    for sx, sy in [(9, 11), (10, 9), (9, 7), (14, 10), (15, 8), (14, 6)]:
        c.px(sx, sy, RAMP_CREAM_FOOD[3])

    # Two crispy golden youtiao (油条) on front-right (x=15..27, y=13..26)
    for off_x, off_y in [(0, 0), (3, 3)]:
        for t in range(10):
            x = 16 + t + off_x
            y = 22 - int(round(t * 0.7)) + off_y
            if x >= 30 or y >= 30:
                continue
            c.px(x, y, RAMP_YELLOW_GOLD[2])
            c.px(x, y + 1, RAMP_YELLOW_GOLD[1])
            c.px(x + 1, y, RAMP_YELLOW_GOLD[3] if t % 2 == 0 else RAMP_YELLOW_GOLD[2])
            c.px(x + 1, y + 1, RAMP_YELLOW_GOLD[0])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_BLUE_RETRO + RAMP_CREAM_FOOD + RAMP_YELLOW_GOLD
    return c, pal


def draw_study_book() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # 3/4 isometric tilted blue textbook
    # Bottom back cover + white page block
    page_pts = [(7, 22), (14, 27), (26, 20), (26, 17), (14, 24), (7, 19)]
    c.polygon(page_pts, RAMP_CREAM_FOOD[3])
    c.line(8, 20, 14, 25, RAMP_CREAM_FOOD[2])
    c.line(14, 25, 25, 19, RAMP_CREAM_FOOD[1])
    # Bottom blue cover edge
    c.line(7, 22, 14, 27, RAMP_BLUE_RETRO[0])
    c.line(14, 27, 26, 20, RAMP_BLUE_RETRO[0])

    # Spine on left
    spine_pts = [(6, 12), (7, 22), (9, 23), (8, 13)]
    c.polygon(spine_pts, RAMP_BLUE_RETRO[0])

    # Top blue cover
    cover_pts = [(6, 12), (18, 5), (26, 14), (14, 23)]
    c.polygon(cover_pts, RAMP_BLUE_RETRO[2])
    # Lighter highlight edge along top-left cover
    c.line(7, 12, 18, 6, RAMP_BLUE_RETRO[3])
    c.line(8, 13, 18, 7, RAMP_BLUE_RETRO[3])
    # Cream title plaque on cover
    plaque = [(12, 12), (18, 9), (21, 13), (15, 16)]
    c.polygon(plaque, RAMP_CREAM_FOOD[3])
    c.px(16, 12, RAMP_BLUE_RETRO[1])
    c.px(17, 12, RAMP_BLUE_RETRO[1])
    c.px(15, 13, RAMP_RED[2])
    # Red ribbon bookmark poking out bottom
    c.vline(19, 22, 26, RAMP_RED[2])
    c.vline(20, 22, 25, RAMP_RED[1])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_BLUE_RETRO + RAMP_CREAM_FOOD + RAMP_RED
    return c, pal


def draw_cassette_tape() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Main dark plastic cassette housing (x=4..27, y=8..23)
    c.rect(4, 8, 27, 23, fill=OUT_SLATE)
    c.hline(5, 26, 8, RAMP_IRON[1])
    c.hline(5, 26, 23, OUT_BLACK)
    # Retro cream + blue paper sticker label (x=6..25, y=10..19)
    c.rect(6, 10, 25, 19, fill=RAMP_CREAM_FOOD[3])
    c.hline(6, 25, 10, RAMP_BLUE_RETRO[2])
    c.hline(6, 25, 11, RAMP_BLUE_RETRO[2])
    c.hline(6, 25, 12, RAMP_RED[2])
    # Center tape window + twin white spools
    c.rect(9, 13, 22, 17, fill=OUT_INK)
    # Left & right white spools
    for sx in (11, 20):
        c.rect(sx - 1, 14, sx + 1, 16, fill=SPEC_CREAM)
        c.px(sx, 15, RAMP_IRON[0])
    # Magnetic tape ribbon inside middle window
    c.rect(14, 14, 17, 16, fill=RAMP_CHESTNUT[1])
    c.px(15, 15, RAMP_CHESTNUT[2])
    # Bottom trapezoidal head shield with holes
    c.rect(9, 20, 22, 23, fill=RAMP_IRON[0])
    c.hline(10, 21, 20, RAMP_IRON[1])
    c.px(11, 22, OUT_BLACK)
    c.px(20, 22, OUT_BLACK)
    c.px(15, 21, OUT_BLACK)
    c.px(16, 21, OUT_BLACK)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_IRON + RAMP_CREAM_FOOD + RAMP_BLUE_RETRO + RAMP_RED + RAMP_CHESTNUT
    return c, pal


# ---------------------------------------------------------------------------
# Forage (1)
# ---------------------------------------------------------------------------
def draw_chestnut() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Spiky autumn burr in back-left
    c.shaded_ellipse(11, 15, 6.5, 6.0, RAMP_AUTUMN_LEAF)
    for sx, sy in [(6, 10), (11, 8), (16, 10), (4, 14), (4, 18), (7, 21), (17, 14)]:
        c.px(sx, sy, RAMP_AUTUMN_LEAF[2])
    # Open burr inner cup
    c.ellipse(12, 16, 4.0, 3.5, fill=RAMP_CREAM_FOOD[2])

    # Main glossy chestnut front-right (cx=19, cy=19)
    c.shaded_ellipse(19, 19, 6.5, 6.0, RAMP_CHESTNUT)
    # Pointed chestnut tip at top
    c.px(19, 12, RAMP_CHESTNUT[2])
    c.px(18, 13, RAMP_CHESTNUT[2])
    c.px(20, 13, RAMP_CHESTNUT[1])
    # Pale flat hilum scar at bottom
    c.ellipse(19, 23, 4.5, 1.8, fill=RAMP_CREAM_FOOD[2])
    c.hline(16, 21, 23, RAMP_CREAM_FOOD[1])
    # Glossy highlight
    c.px(16, 16, SPEC_CREAM)
    c.px(17, 16, RAMP_CHESTNUT[3])
    c.px(16, 17, RAMP_CHESTNUT[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_AUTUMN_LEAF + RAMP_CHESTNUT + RAMP_CREAM_FOOD
    return c, pal


# ---------------------------------------------------------------------------
# 4 Vegetables
# ---------------------------------------------------------------------------
def draw_cabbage() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Upright plump Napa cabbage (大白菜)
    # Green ruffled outer leafy crown
    c.shaded_ellipse(16, 14, 8.5, 8.5, RAMP_CABBAGE)
    # Ruffled top lobes
    c.shaded_ellipse(11, 10, 4.0, 3.5, RAMP_CABBAGE)
    c.shaded_ellipse(21, 10, 4.0, 3.5, RAMP_CABBAGE)
    c.shaded_ellipse(16, 8, 4.5, 3.5, RAMP_CABBAGE)
    # Crisp ivory-cream stalks at lower half
    c.shaded_ellipse(16, 21, 6.8, 5.2, RAMP_CREAM_FOOD)
    # Leaf midrib veins extending upward from cream base
    for vx, top_y in [(12, 13), (16, 11), (20, 13)]:
        c.vline(vx, top_y, 23, RAMP_CREAM_FOOD[3])
        c.vline(vx + 1, top_y + 2, 23, RAMP_CREAM_FOOD[2])
    c.hline(12, 20, 25, RAMP_CREAM_FOOD[1])
    # Leaf highlight flecks
    c.px(10, 9, RAMP_CABBAGE[3])
    c.px(15, 7, RAMP_CABBAGE[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CABBAGE + RAMP_CREAM_FOOD
    return c, pal


def draw_tomato() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Plump rounded-shoulder red tomato
    c.shaded_ellipse(16, 17, 9.0, 8.2, RAMP_RED)
    # Slight lobe crease shading
    c.vline(16, 11, 24, RAMP_RED[1])
    c.px(16, 17, RAMP_RED[2])
    # Bright specular gleam top-left
    c.px(11, 13, SPEC_CREAM)
    c.px(12, 13, RAMP_RED[3])
    c.px(11, 14, RAMP_RED[3])
    # 5-point green calyx & short stem
    for sx, sy in [(15, 7), (16, 7), (16, 8), (15, 9), (16, 9), (17, 9)]:
        c.px(sx, sy, RAMP_LEAF[2])
    for lx, ly in [(12, 10), (13, 10), (14, 10), (18, 10), (19, 10), (20, 10),
                   (13, 11), (16, 11), (19, 11), (15, 12), (17, 12)]:
        c.px(lx, ly, RAMP_LEAF[3] if lx < 16 else RAMP_LEAF[1])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_RED + RAMP_LEAF
    return c, pal


def draw_cucumber() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Curved diagonal cucumber from bottom-left (7,24) to top-right (24,8)
    for t in range(18):
        u = t / 17.0
        cx = 7.0 + u * 17.0
        cy = 24.0 - u * 16.0 - 2.2 * (1.0 - (2.0 * u - 1.0) ** 2)
        c.shaded_ellipse(cx, cy, 3.3, 3.3, RAMP_CABBAGE)
    # Subtle lengthwise ridges & spiky warts
    for wx, wy in [(10, 21), (14, 16), (18, 14), (21, 10), (13, 20), (17, 17)]:
        c.px(wx, wy, RAMP_CABBAGE[3])
        c.px(wx + 1, wy + 1, RAMP_CABBAGE[0])
    # Tiny stem at top-right + yellow blossom speck at bottom-left
    c.px(25, 7, RAMP_LEAF[1])
    c.px(26, 6, RAMP_LEAF[2])
    c.px(6, 25, RAMP_YELLOW_GOLD[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CABBAGE + RAMP_LEAF + RAMP_YELLOW_GOLD
    return c, pal


def draw_potato() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Back-right smaller potato
    c.shaded_ellipse(20, 14, 6.2, 5.0, RAMP_CHESTNUT)
    c.px(19, 12, RAMP_YELLOW_GOLD[2])
    c.px(22, 15, RAMP_CHESTNUT[0])
    # Front-left plump potato
    c.shaded_ellipse(13, 19, 7.8, 5.8, RAMP_CHESTNUT)
    # Warm golden-ochre highlights & potato "eyes"
    for hx, hy in [(10, 16), (11, 16), (12, 16), (10, 17), (11, 17)]:
        c.px(hx, hy, RAMP_YELLOW_GOLD[2])
    for ex, ey in [(9, 20), (15, 18), (16, 22), (21, 13)]:
        c.px(ex, ey, RAMP_CHESTNUT[0])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CHESTNUT + RAMP_YELLOW_GOLD
    return c, pal


# ---------------------------------------------------------------------------
# 4 Existing Fruits
# ---------------------------------------------------------------------------
def draw_apple() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Twin overlapping lobes for authentic apple top dimple & tapered bottom
    c.shaded_ellipse(13, 17, 6.2, 7.5, RAMP_RED)
    c.shaded_ellipse(19, 17, 6.2, 7.5, RAMP_RED)
    c.shaded_ellipse(16, 18, 6.5, 7.0, RAMP_RED)
    # Top stem hollow shadow
    c.px(15, 11, RAMP_RED[0])
    c.px(16, 11, RAMP_RED[0])
    c.px(17, 11, RAMP_RED[0])
    # Bright glossy specular
    c.px(11, 14, SPEC_CREAM)
    c.px(11, 15, RAMP_RED[3])
    c.px(12, 14, RAMP_RED[3])
    # Stem & crisp tilted green leaf
    c.vline(16, 7, 10, RAMP_WOOD[1])
    c.px(17, 6, RAMP_WOOD[2])
    c.polygon([(17, 8), (22, 6), (23, 8), (19, 10)], RAMP_LEAF[2])
    c.px(19, 8, RAMP_LEAF[3])
    c.px(20, 7, RAMP_LEAF[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_RED + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_pear() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Classic pear silhouette: narrow upper neck + round lower belly
    c.shaded_ellipse(16, 13, 4.2, 5.0, RAMP_YELLOW_GOLD)
    c.shaded_ellipse(16, 20, 7.5, 6.5, RAMP_YELLOW_GOLD)
    # Smooth waist blend
    c.shaded_ellipse(16, 16, 5.8, 4.5, RAMP_YELLOW_GOLD)
    # Specular gleam + warm golden freckles
    c.px(12, 18, SPEC_CREAM)
    c.px(13, 18, RAMP_YELLOW_GOLD[3])
    c.px(13, 19, RAMP_YELLOW_GOLD[3])
    c.px(19, 21, RAMP_YELLOW_GOLD[1])
    c.px(17, 23, RAMP_YELLOW_GOLD[1])
    # Woody stem + small leaf
    c.vline(16, 6, 8, RAMP_WOOD[1])
    c.px(17, 5, RAMP_WOOD[2])
    c.polygon([(17, 7), (21, 6), (22, 8), (18, 9)], RAMP_LEAF[2])
    c.px(19, 7, RAMP_LEAF[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_YELLOW_GOLD + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_banana() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # 3 clearly separated curved crescent bananas fanning from woody crown stem (9, 7)
    bananas = [
        # (x_start, y_start, x_end, y_end, bend, base_tone_idx)
        (10.0, 8.0, 25.0, 17.0, 4.5, 2),   # upper banana
        (9.0, 9.0, 23.0, 22.0, 5.5, 2),    # middle hero banana
        (8.0, 10.0, 19.0, 25.0, 5.2, 1),   # lower banana
    ]
    for idx, (x0, y0, x1, y1, bend, b_tone) in enumerate(bananas):
        # Dark crease divider between overlapping bananas
        if idx > 0:
            for t in range(20):
                u = t / 19.0
                cx = x0 + (x1 - x0) * u - bend * 0.5 * (4.0 * u * (1.0 - u))
                cy = y0 + (y1 - y0) * u + bend * (4.0 * u * (1.0 - u))
                c.px(int(round(cx)), int(round(cy - 1.5)), RAMP_WOOD[1])
        for t in range(22):
            u = t / 21.0
            bx = x0 + (x1 - x0) * u - bend * 0.5 * (4.0 * u * (1.0 - u))
            by = y0 + (y1 - y0) * u + bend * (4.0 * u * (1.0 - u))
            r = 2.0 if 0.14 <= u <= 0.84 else 1.2
            for dy in range(-2, 3):
                for dx in range(-2, 3):
                    if dx * dx + dy * dy <= r * r:
                        px, py = int(round(bx + dx)), int(round(by + dy))
                        if dy < 0 and dx <= 0:
                            col = RAMP_YELLOW_GOLD[3 if b_tone == 2 else 2]
                        elif dy <= 0:
                            col = RAMP_YELLOW_GOLD[b_tone]
                        else:
                            col = RAMP_YELLOW_GOLD[max(0, b_tone - 1)]
                        c.px(px, py, col)
        # Dark blossom tip at bottom-right end
        c.px(int(round(x1)), int(round(y1)), RAMP_WOOD[0])
    # Woody crown stem connecting all 3 at top-left
    c.rect(7, 6, 11, 9, fill=RAMP_AUTUMN_LEAF[1])
    c.px(8, 5, RAMP_WOOD[1])
    c.px(9, 6, RAMP_AUTUMN_LEAF[2])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_YELLOW_GOLD + RAMP_WOOD + RAMP_AUTUMN_LEAF
    return c, pal


def draw_grape() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Woody stem + broad vine leaf at top
    c.vline(16, 5, 10, RAMP_WOOD[1])
    c.polygon([(11, 7), (16, 6), (17, 10), (10, 10)], RAMP_LEAF[2])
    c.polygon([(16, 6), (22, 8), (21, 11), (16, 10)], RAMP_LEAF[1])
    c.px(12, 8, RAMP_LEAF[3])

    # Cluster of plump overlapping berries (back-to-front so front berries pop!)
    berries = [
        (11, 13), (15, 12), (20, 13),
        (13, 16), (18, 16), (10, 17), (21, 17),
        (15, 19), (12, 20), (19, 20),
        (16, 23), (14, 24), (17, 25),
    ]
    for bx, by in berries:
        c.shaded_ellipse(bx, by, 2.8, 2.8, RAMP_GRAPE)
        c.px(bx - 1, by - 1, RAMP_GRAPE[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_GRAPE + RAMP_WOOD + RAMP_LEAF
    return c, pal


# ---------------------------------------------------------------------------
# 6 New Fruits
# ---------------------------------------------------------------------------
def draw_peach() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Heart-shaped plump peach (narrower rounded tip at bottom)
    c.shaded_ellipse(13, 15, 6.2, 6.2, RAMP_PEACH)
    c.shaded_ellipse(19, 15, 6.2, 6.2, RAMP_PEACH)
    c.shaded_ellipse(16, 19, 6.8, 6.4, RAMP_PEACH)
    # Pointed bottom tip
    c.triangle_pts = [(12, 23), (20, 23), (16, 26)]
    c.polygon(c.triangle_pts, RAMP_PEACH[1])
    c.px(16, 25, RAMP_PEACH[2])
    # Signature vertical peach cleft crease
    for y in range(11, 21):
        c.px(16, y, RAMP_PEACH[0] if y < 16 else RAMP_PEACH[1])
    # Rosy cheek blush + creamy highlight
    c.px(11, 14, SPEC_CREAM)
    c.px(12, 13, RAMP_PEACH[3])
    c.px(12, 14, RAMP_PEACH[3])
    # Short twig + twin slender peach leaves
    c.vline(16, 7, 10, RAMP_WOOD[1])
    c.polygon([(16, 8), (22, 6), (25, 8), (19, 10)], RAMP_LEAF[2])
    c.polygon([(16, 8), (10, 7), (8, 9), (14, 10)], RAMP_LEAF[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_PEACH + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_persimmon() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Squat 4-lobed fiery orange-red persimmon (柿子)
    c.shaded_ellipse(13, 18, 6.5, 6.0, RAMP_ORANGE)
    c.shaded_ellipse(19, 18, 6.5, 6.0, RAMP_ORANGE)
    c.shaded_ellipse(16, 18, 8.8, 6.2, RAMP_ORANGE)
    # Deep crease line showing plump segments
    c.vline(16, 14, 23, RAMP_ORANGE[1])
    # Specular gleam
    c.px(10, 15, SPEC_CREAM)
    c.px(11, 15, RAMP_ORANGE[3])
    c.px(11, 16, RAMP_ORANGE[3])
    # Prominent 4-pointed woody olive calyx (classic persimmon hallmark!)
    c.polygon([(10, 12), (16, 10), (22, 12), (16, 14)], RAMP_AUTUMN_LEAF[1])
    for cx, cy in [(9, 13), (10, 12), (22, 12), (23, 13), (14, 14), (18, 14)]:
        c.px(cx, cy, RAMP_AUTUMN_LEAF[2])
    c.vline(16, 8, 11, RAMP_WOOD[1])
    c.px(15, 8, RAMP_WOOD[2])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_ORANGE + RAMP_AUTUMN_LEAF + RAMP_WOOD
    return c, pal


def draw_orange() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Whole plump mandarin orange (蜜橘) in back-left
    c.shaded_ellipse(14, 16, 7.6, 6.8, RAMP_ORANGE)
    # Dimpled citrus skin speckles
    for dx, dy in [(11, 18), (15, 19), (17, 14), (12, 13)]:
        c.px(dx, dy, RAMP_ORANGE[1])
    c.px(10, 13, SPEC_CREAM)
    c.px(11, 13, RAMP_ORANGE[3])
    # Glossy green citrus leaf + twig at top
    c.vline(14, 7, 9, RAMP_WOOD[1])
    c.polygon([(14, 8), (20, 6), (22, 8), (16, 10)], RAMP_LEAF[2])
    c.px(17, 7, RAMP_LEAF[3])
    c.px(18, 7, RAMP_LEAF[3])

    # Crisp half-moon tangerine wedge in front-right (unmistakable mandarin citrus!)
    for x in range(15, 28):
        for y in range(20, 27):
            dx = (x - 21.0) / 6.2
            dy = (y - 20.0) / 6.0
            r2 = dx * dx + dy * dy
            if r2 <= 1.0:
                if r2 >= 0.72:
                    c.px(x, y, RAMP_ORANGE[2])
                elif r2 >= 0.50:
                    c.px(x, y, RAMP_CREAM_FOOD[3])
                else:
                    c.px(x, y, RAMP_ORANGE[3] if (x + y) % 2 == 0 else RAMP_YELLOW_GOLD[2])
    # Clean radial white segment lines on wedge
    c.hline(16, 26, 20, RAMP_CREAM_FOOD[3])
    c.vline(21, 20, 24, RAMP_CREAM_FOOD[3])
    c.px(19, 22, RAMP_CREAM_FOOD[3])
    c.px(23, 22, RAMP_CREAM_FOOD[3])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_ORANGE + RAMP_YELLOW_GOLD + RAMP_CREAM_FOOD + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_plum() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Fresh jade-celadon green plum (青梅) — two crisp plums on a twig
    # Back smaller plum
    c.shaded_ellipse(20, 15, 5.0, 5.4, RAMP_PLUM_GREEN)
    c.px(18, 12, RAMP_PLUM_GREEN[3])
    # Main front plum
    c.shaded_ellipse(13, 19, 6.2, 6.8, RAMP_PLUM_GREEN)
    # Plum suture line + glossy dewdrop highlight
    c.vline(14, 15, 24, RAMP_PLUM_GREEN[1])
    c.px(10, 16, SPEC_CREAM)
    c.px(10, 17, RAMP_PLUM_GREEN[3])
    c.px(11, 16, RAMP_PLUM_GREEN[3])
    # Twig + two crisp serrated plum leaves
    c.line(13, 12, 18, 7, RAMP_WOOD[1])
    c.line(18, 7, 21, 10, RAMP_WOOD[1])
    c.polygon([(14, 10), (9, 7), (7, 9), (12, 12)], RAMP_LEAF[2])
    c.px(10, 8, RAMP_LEAF[3])
    c.polygon([(18, 7), (24, 5), (25, 8), (20, 9)], RAMP_LEAF[1])
    c.px(21, 6, RAMP_LEAF[2])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_PLUM_GREEN + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_loquat() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Woody stem + long narrow loquat leaf (枇杷叶) sweeping top-right
    c.line(11, 7, 17, 13, RAMP_WOOD[1])
    c.polygon([(14, 8), (24, 5), (26, 8), (16, 12)], RAMP_LEAF[1])
    c.line(16, 9, 24, 7, RAMP_LEAF[3])  # prominent center leaf vein

    # Cluster of 3 golden-amber pear-drop loquats hanging down
    for lx, ly in [(11, 17), (19, 18), (15, 22)]:
        c.shaded_ellipse(lx, ly, 4.0, 4.8, RAMP_YELLOW_GOLD)
        # Warm apricot-orange cheek tint
        c.px(lx + 1, ly + 1, RAMP_ORANGE[2])
        c.px(lx - 1, ly - 2, SPEC_CREAM if lx == 15 else RAMP_YELLOW_GOLD[3])
        # Tiny dark calyx dot at bottom tip
        c.px(lx, ly + 4, RAMP_WOOD[0])

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_YELLOW_GOLD + RAMP_ORANGE + RAMP_WOOD + RAMP_LEAF
    return c, pal


def draw_watermelon() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Whole round dark-green striped watermelon in back-left
    c.shaded_ellipse(13, 15, 8.2, 7.6, RAMP_WATERMELON_RIND)
    # Jagged dark-green stripes curving across rind
    for sx in (9, 13, 17):
        for y in range(9, 22):
            off = 1 if (y % 3 == 0) else 0
            c.px(sx + off, y, RAMP_WATERMELON_RIND[0])
            if sx == 9:
                c.px(sx + off - 1, y, RAMP_WATERMELON_RIND[1])
    c.px(10, 11, RAMP_WATERMELON_RIND[3])
    # Curled vine tendril at top
    c.px(13, 6, RAMP_LEAF[1])
    c.px(14, 5, RAMP_LEAF[2])
    c.px(15, 6, RAMP_LEAF[2])

    # Crisp triangular wedge slice in front-right showing red flesh + seeds!
    c.polygon([(12, 23), (26, 16), (25, 25)], RAMP_WATERMELON_RIND[1])  # outer green rind arc
    c.polygon([(13, 22), (25, 16), (24, 24)], RAMP_CABBAGE[3])           # pale pith band
    c.polygon([(14, 21), (24, 17), (22, 23)], RAMP_RED[2])               # juicy red flesh
    c.px(18, 20, RAMP_RED[3])
    c.px(20, 19, RAMP_RED[3])
    # Crisp black seeds in flesh
    c.px(17, 21, OUT_INK)
    c.px(20, 21, OUT_INK)
    c.px(22, 19, OUT_INK)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_WATERMELON_RIND + RAMP_CABBAGE + RAMP_RED + RAMP_LEAF
    return c, pal


# ---------------------------------------------------------------------------
# 14 Seed Packets (`<id>_seed.png`)
# ---------------------------------------------------------------------------
def _draw_seed_packet_base(header_col: str, emblem_fn, extra_colors: list[str]) -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(32, 32)
    # Kraft-paper envelope body (x=6..25, y=4..27) with zigzag serrated top
    for x in range(6, 26):
        top_y = 4 if (x % 2 == 0) else 5
        for y in range(top_y, 28):
            if y <= 7:
                col = RAMP_KRAFT[3] if y == 6 else RAMP_KRAFT[2]
            elif x <= 8:
                col = RAMP_KRAFT[3]
            elif x >= 23 or y >= 26:
                col = RAMP_KRAFT[1]
            else:
                col = RAMP_KRAFT[2]
            c.px(x, y, col)
    # Top crimp fold shadow
    c.hline(7, 24, 7, RAMP_KRAFT[0])
    # Cream printed label window (x=9..22, y=10..24)
    c.rect(9, 10, 22, 24, fill=RAMP_KRAFT[4], outline=RAMP_KRAFT[0])
    # Colored crop header bar inside label
    c.hline(10, 21, 11, header_col)
    c.hline(10, 21, 12, header_col)
    # Draw distinct 10x10 crop emblem inside (10..21, 13..23)
    emblem_fn(c)
    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_KRAFT + [header_col] + extra_colors
    return c, pal


def _emblem_apple(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.5, 3.5, RAMP_RED)
    c.px(15, 17, SPEC_CREAM)
    c.px(16, 15, RAMP_WOOD[1])
    c.px(17, 15, RAMP_LEAF[2])
    c.px(18, 15, RAMP_LEAF[3])


def _emblem_pear(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 17, 2.2, 2.5, RAMP_YELLOW_GOLD)
    c.shaded_ellipse(16, 20, 3.4, 2.8, RAMP_YELLOW_GOLD)
    c.px(16, 14, RAMP_WOOD[1])
    c.px(17, 14, RAMP_LEAF[2])


def _emblem_banana(c: ArtCanvas) -> None:
    for t in range(8):
        x = 12 + t
        y = 15 + int(round((t / 7.0) ** 1.4 * 6))
        c.px(x, y, RAMP_YELLOW_GOLD[2])
        c.px(x, y + 1, RAMP_YELLOW_GOLD[1])
        c.px(x + 1, y, RAMP_YELLOW_GOLD[3])
    c.px(12, 15, RAMP_WOOD[1])
    c.px(20, 22, RAMP_WOOD[0])


def _emblem_grape(c: ArtCanvas) -> None:
    c.px(16, 14, RAMP_WOOD[1])
    c.px(17, 14, RAMP_LEAF[2])
    for gx, gy in [(14, 16), (17, 16), (15, 18), (18, 18), (16, 20), (16, 22)]:
        c.disc(gx, gy, 1.4, RAMP_GRAPE[2])
        c.px(gx, gy - 1, RAMP_GRAPE[3])


def _emblem_cabbage(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 18, 3.8, 3.8, RAMP_CABBAGE)
    c.rect(14, 19, 17, 22, fill=RAMP_CREAM_FOOD[3])
    c.vline(15, 16, 21, RAMP_CREAM_FOOD[2])


def _emblem_tomato(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.8, 3.3, RAMP_RED)
    c.px(14, 17, SPEC_CREAM)
    c.hline(14, 17, 15, RAMP_LEAF[2])
    c.px(16, 14, RAMP_LEAF[1])


def _emblem_cucumber(c: ArtCanvas) -> None:
    for t in range(7):
        x = 12 + t
        y = 21 - t
        c.disc(x, y, 1.3, RAMP_CABBAGE[2])
        c.px(x, y - 1, RAMP_CABBAGE[3])
    c.px(19, 14, RAMP_LEAF[1])


def _emblem_potato(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 4.0, 2.8, RAMP_CHESTNUT)
    c.px(14, 18, RAMP_YELLOW_GOLD[2])
    c.px(18, 20, RAMP_CHESTNUT[0])


def _emblem_peach(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.5, 3.4, RAMP_PEACH)
    c.px(16, 22, RAMP_PEACH[2])
    c.vline(16, 16, 20, RAMP_PEACH[1])
    c.px(17, 15, RAMP_LEAF[2])


def _emblem_persimmon(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.9, 3.0, RAMP_ORANGE)
    c.hline(13, 18, 16, RAMP_AUTUMN_LEAF[1])
    c.px(16, 15, RAMP_WOOD[1])


def _emblem_orange(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.6, 3.4, RAMP_ORANGE)
    c.px(14, 17, SPEC_CREAM)
    c.px(16, 15, RAMP_LEAF[2])
    c.px(17, 15, RAMP_LEAF[3])


def _emblem_plum(c: ArtCanvas) -> None:
    c.shaded_ellipse(16, 19, 3.3, 3.6, RAMP_PLUM_GREEN)
    c.px(14, 17, SPEC_CREAM)
    c.px(16, 15, RAMP_WOOD[1])
    c.px(17, 15, RAMP_LEAF[2])


def _emblem_loquat(c: ArtCanvas) -> None:
    # Two clear separated golden loquats + green leaf
    c.shaded_ellipse(14, 20, 2.1, 2.5, RAMP_YELLOW_GOLD)
    c.shaded_ellipse(18, 20, 2.1, 2.5, RAMP_YELLOW_GOLD)
    c.px(14, 19, SPEC_CREAM)
    c.px(18, 19, SPEC_CREAM)
    c.hline(14, 18, 15, RAMP_LEAF[2])
    c.px(16, 16, RAMP_WOOD[1])


def _emblem_watermelon(c: ArtCanvas) -> None:
    c.shaded_ellipse(15, 19, 3.4, 3.2, RAMP_WATERMELON_RIND)
    c.vline(14, 16, 22, RAMP_WATERMELON_RIND[0])
    c.vline(16, 16, 22, RAMP_WATERMELON_RIND[0])
    # Tiny bright red wedge slice in bottom-right
    c.polygon([(15, 22), (20, 19), (20, 22)], RAMP_RED[2])
    c.hline(16, 20, 22, RAMP_WATERMELON_RIND[1])


SEED_SPECS = [
    ("apple_seed", RAMP_RED[2], _emblem_apple, RAMP_RED + RAMP_WOOD + RAMP_LEAF),
    ("pear_seed", RAMP_YELLOW_GOLD[2], _emblem_pear, RAMP_YELLOW_GOLD + RAMP_WOOD + RAMP_LEAF),
    ("banana_seed", RAMP_YELLOW_GOLD[2], _emblem_banana, RAMP_YELLOW_GOLD + RAMP_WOOD),
    ("grape_seed", RAMP_GRAPE[2], _emblem_grape, RAMP_GRAPE + RAMP_WOOD + RAMP_LEAF),
    ("cabbage_seed", RAMP_CABBAGE[2], _emblem_cabbage, RAMP_CABBAGE + RAMP_CREAM_FOOD),
    ("tomato_seed", RAMP_RED[2], _emblem_tomato, RAMP_RED + RAMP_LEAF),
    ("cucumber_seed", RAMP_CABBAGE[2], _emblem_cucumber, RAMP_CABBAGE + RAMP_LEAF),
    ("potato_seed", RAMP_CHESTNUT[2], _emblem_potato, RAMP_CHESTNUT + RAMP_YELLOW_GOLD),
    ("peach_seed", RAMP_PEACH[2], _emblem_peach, RAMP_PEACH + RAMP_LEAF),
    ("persimmon_seed", RAMP_ORANGE[2], _emblem_persimmon, RAMP_ORANGE + RAMP_AUTUMN_LEAF + RAMP_WOOD),
    ("orange_seed", RAMP_ORANGE[2], _emblem_orange, RAMP_ORANGE + RAMP_LEAF),
    ("plum_seed", RAMP_PLUM_GREEN[2], _emblem_plum, RAMP_PLUM_GREEN + RAMP_WOOD + RAMP_LEAF),
    ("loquat_seed", RAMP_YELLOW_GOLD[2], _emblem_loquat, RAMP_YELLOW_GOLD + RAMP_LEAF + RAMP_WOOD),
    ("watermelon_seed", RAMP_WATERMELON_RIND[2], _emblem_watermelon, RAMP_WATERMELON_RIND + RAMP_RED),
]

ITEM_BUILDERS = {
    "hoe": draw_hoe,
    "watering_can": draw_watering_can,
    "sickle": draw_sickle,
    "fertilizer": draw_fertilizer,
    "breakfast_bun": draw_breakfast_bun,
    "study_book": draw_study_book,
    "cassette_tape": draw_cassette_tape,
    "chestnut": draw_chestnut,
    "cabbage": draw_cabbage,
    "tomato": draw_tomato,
    "cucumber": draw_cucumber,
    "potato": draw_potato,
    "apple": draw_apple,
    "pear": draw_pear,
    "banana": draw_banana,
    "grape": draw_grape,
    "peach": draw_peach,
    "persimmon": draw_persimmon,
    "orange": draw_orange,
    "plum": draw_plum,
    "loquat": draw_loquat,
    "watermelon": draw_watermelon,
}


def build_all_items(out_dir: str = ITEMS_OUT_DIR) -> list[dict]:
    os.makedirs(out_dir, exist_ok=True)
    results: list[dict] = []
    for item_id, fn in ITEM_BUILDERS.items():
        canvas, pal = fn()
        res = canvas.export(os.path.join(out_dir, f"{item_id}.png"), upscale=4, palette_hex=pal)
        results.append({"id": item_id, **res})
    for seed_id, hcol, efn, extra in SEED_SPECS:
        canvas, pal = _draw_seed_packet_base(hcol, efn, extra)
        res = canvas.export(os.path.join(out_dir, f"{seed_id}.png"), upscale=4, palette_hex=pal)
        results.append({"id": seed_id, **res})
    return results


if __name__ == "__main__":
    reports = build_all_items()
    print(f"Built {len(reports)} item icons in {ITEMS_OUT_DIR}:")
    for r in reports:
        print(
            f"  {r['id']:16s} size={r['size']} block={r['block_scale']}x "
            f"colors={r['uniq_colors']:2d} semi_a={r['semi_alpha']} pale={r['outer_pale']}"
        )
