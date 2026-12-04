#!/usr/bin/env python3
"""
Builds `town/prop_stall_blanket.png` (336x160 frayed-edge binary-alpha woven cloth)
and all 20 outdoor props (`town/prop_*.png`: 8 existing + 12 new) in crisp <= 32-color
pixel art aligned to Player2D's `1 art px = 2.0 world units` density.
"""

from __future__ import annotations

import os
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from m2_palette_and_helpers import (  # noqa: E402
    OUT_BLACK,
    OUT_INK,
    OUT_SLATE,
    RAMP_AUTUMN_LEAF,
    RAMP_BAMBOO,
    RAMP_BLUE_RETRO,
    RAMP_BRICK,
    RAMP_CERAMIC,
    RAMP_CHESTNUT,
    RAMP_CREAM_FOOD,
    RAMP_ENAMEL_GREEN,
    RAMP_GINKGO,
    RAMP_GLASS,
    RAMP_GRANITE,
    RAMP_IRON,
    RAMP_KRAFT,
    RAMP_LEAF,
    RAMP_LIMESTONE,
    RAMP_LINEN,
    RAMP_MAPLE,
    RAMP_ORANGE,
    RAMP_PEACH,
    RAMP_PLASTER,
    RAMP_ROOF_SLATE,
    RAMP_SIGN_BLUE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_TIN,
    RAMP_WATER,
    RAMP_WILLOW,
    RAMP_WOOD,
    ROOT_DIR,
    SPEC_CREAM,
    ArtCanvas,
    draw_awning,
    draw_canopy_clusters,
    draw_jiangnan_roof,
    draw_tree_trunk,
    hash2d,
)

TOWN_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "town")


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


# ---------------------------------------------------------------------------
# Stall Blanket (`prop_stall_blanket.png`, 84x40 @ 4x = 336x160)
# ---------------------------------------------------------------------------
def build_prop_stall_blanket() -> tuple[ArtCanvas, int]:
    c = ArtCanvas(84, 40)
    # Main cloth body inside (x=2..81, y=2..37) with woven linen warp/weft & folds
    for y in range(2, 38):
        for x in range(2, 82):
            # Woven cross-hatch pattern for strong interior luma contrast (stddev >> 0.015)
            warp = (x % 2 == 0)
            weft = (y % 2 == 0)
            if x <= 4 or x >= 79 or y <= 4 or y >= 35:
                # Indigo & terracotta rustic border band (safe dark colors near edge!)
                col = RAMP_SIGN_BLUE[1] if ((x + y) % 2 == 0) else RAMP_SIGN_BLUE[0]
            elif x in (6, 77) or y in (6, 33):
                col = RAMP_SIGN_RED[1]
            else:
                if warp and weft:
                    col = RAMP_LINEN[3]
                elif warp or weft:
                    col = RAMP_LINEN[2]
                else:
                    col = RAMP_LINEN[1]
                # Diagonal cloth fold creases
                if abs((x - 14) - (y * 2)) <= 1 or abs((x - 56) + (y * 2 - 40)) <= 1:
                    col = RAMP_LINEN[0]
                elif abs((x - 16) - (y * 2)) <= 1:
                    col = RAMP_CREAM_FOOD[3]
            c.px(x, y, col)

    # Dark outline around interior cloth rectangle before adding frayed fringe
    c.rect(2, 2, 81, 37, fill=None, outline=OUT_INK)

    # Frayed cloth notches along outer perimeter & sporadic dark-linen tassels into (x=1/82, y=1/38)
    for x in range(3, 81):
        h_top = hash2d(x, 1, 301) % 7
        h_bot = hash2d(x, 2, 301) % 7
        if h_top == 0:
            c.clear_px(x, 2)
            c.px(x, 3, OUT_INK)
        elif h_top in (1, 2):
            c.px(x, 1, RAMP_LINEN[0])
            if h_top == 1 and x % 3 == 0:
                c.px(x, 0, RAMP_LINEN[0])
        if h_bot == 0:
            c.clear_px(x, 37)
            c.px(x, 36, OUT_INK)
        elif h_bot in (1, 2):
            c.px(x, 38, RAMP_LINEN[0])
            if h_bot == 1 and x % 3 == 0:
                c.px(x, 39, RAMP_LINEN[0])

    for y in range(3, 37):
        h_l = hash2d(1, y, 307) % 6
        h_r = hash2d(2, y, 307) % 6
        if h_l == 0:
            c.clear_px(2, y)
            c.px(3, y, OUT_INK)
        elif h_l in (1, 2):
            c.px(1, y, RAMP_LINEN[0])
            if h_l == 1 and y % 3 == 0:
                c.px(0, y, RAMP_LINEN[0])
        if h_r == 0:
            c.clear_px(81, y)
            c.px(80, y, OUT_INK)
        elif h_r in (1, 2):
            c.px(82, y, RAMP_LINEN[0])
            if h_r == 1 and y % 3 == 0:
                c.px(83, y, RAMP_LINEN[0])

    # Guarantee all 4 corners remain transparent (alpha = 0) and outer edge non-pale
    for cx, cy in [(0, 0), (1, 0), (0, 1), (83, 0), (82, 0), (83, 1), (0, 39), (1, 39), (0, 38), (83, 39), (82, 39), (83, 38)]:
        c.clear_px(cx, cy)
    return c, 4


# ---------------------------------------------------------------------------
# 8 Existing Outdoor Props
# ---------------------------------------------------------------------------
def build_prop_willow_tree() -> tuple[ArtCanvas, int]:
    # 110x124 @ 2x = 220x248
    c = ArtCanvas(110, 124)
    draw_tree_trunk(c, 55, 56, 121, 5, 10, RAMP_CHESTNUT, flare_roots=True)
    c.line(54, 62, 30, 44, RAMP_CHESTNUT[1], thickness=3)
    c.line(56, 62, 80, 44, RAMP_CHESTNUT[1], thickness=3)
    blobs = [
        (32, 42, 22, 16), (78, 42, 22, 16),
        (55, 44, 26, 18), (38, 28, 20, 16),
        (72, 28, 20, 16), (55, 22, 24, 18),
    ]
    draw_canopy_clusters(c, blobs, RAMP_WILLOW, dither=True)
    # Cascading weeping willow fronds hanging gracefully down!
    fronds = [
        (16, 44, 96), (22, 48, 104), (29, 50, 98), (37, 52, 106),
        (45, 54, 96), (65, 54, 96), (73, 52, 106), (81, 50, 98),
        (88, 48, 104), (94, 44, 94),
    ]
    for fx, fy0, fy1 in fronds:
        for y in range(fy0, fy1):
            sway = 1 if ((y // 10) % 2 == 0) else 0
            col = RAMP_WILLOW[3] if y < fy0 + 18 else (RAMP_WILLOW[2] if y < fy1 - 12 else RAMP_WILLOW[1])
            c.px(fx + sway, y, col)
            if y % 3 != 0:
                c.px(fx + sway + 1, y, RAMP_WILLOW[1])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 2


def build_prop_osmanthus_tree() -> tuple[ArtCanvas, int]:
    # 110x145 @ 2x = 220x290
    c = ArtCanvas(110, 145)
    draw_tree_trunk(c, 55, 76, 142, 5, 9, RAMP_CHESTNUT, flare_roots=True)
    c.line(53, 84, 34, 64, RAMP_CHESTNUT[1], thickness=3)
    c.line(57, 84, 76, 64, RAMP_CHESTNUT[1], thickness=3)
    blobs = [
        (30, 62, 22, 18), (80, 62, 22, 18),
        (55, 66, 26, 20), (34, 42, 22, 19),
        (76, 42, 22, 19), (55, 32, 26, 22),
    ]
    draw_canopy_clusters(c, blobs, RAMP_LEAF, dither=True)
    # Golden-amber osmanthus blossom clusters (桂花) scattered across canopy
    for i in range(42):
        bx = 20 + (hash2d(i, 1, 311) % 70)
        by = 18 + (hash2d(i, 2, 311) % 56)
        if c.is_opaque(bx, by):
            c.px(bx, by, RAMP_GINKGO[3])
            c.px(bx + 1, by, RAMP_GINKGO[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 2


def build_prop_flower_planter() -> tuple[ArtCanvas, int]:
    # 45x36 @ 4x = 180x144 (>= 160x100!)
    c = ArtCanvas(45, 36)
    # Carved granite planter box
    c.rect(4, 18, 40, 34, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    c.rect(2, 16, 42, 20, fill=RAMP_LIMESTONE[3], outline=OUT_INK)
    c.rect(8, 22, 36, 30, fill=RAMP_GRANITE[1], outline=RAMP_GRANITE[0])
    # Soil & lush green bush with bright autumn flowers
    c.hline(5, 39, 15, RAMP_CHESTNUT[0])
    draw_canopy_clusters(c, [(13, 12, 7, 5), (23, 10, 8, 6), (32, 12, 7, 5)], RAMP_LEAF, dither=True)
    for fx, fy, col in [(11, 11, RAMP_SIGN_RED[2]), (18, 9, RAMP_GINKGO[3]), (25, 11, RAMP_SIGN_RED[3]), (31, 10, RAMP_GINKGO[3]), (22, 14, RAMP_PEACH[2])]:
        c.px(fx, fy, col)
        c.px(fx + 1, fy, col)
        c.px(fx, fy + 1, RAMP_GINKGO[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_wooden_bench() -> tuple[ArtCanvas, int]:
    # 56x29 @ 4x = 224x116 (>= 160x100!)
    c = ArtCanvas(56, 29)
    # Cast-iron side legs & armrests
    for lx in (5, 48):
        c.rect(lx, 6, lx + 2, 27, fill=OUT_SLATE, outline=OUT_INK)
        c.rect(lx - 1, 13, lx + 3, 16, fill=RAMP_IRON[2], outline=OUT_INK)
    # Horizontal timber backrest slats
    for ry in (6, 10):
        c.rect(4, ry, 51, ry + 2, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.hline(5, 50, ry, RAMP_WOOD[3])
    # Seat slats
    c.rect(3, 16, 52, 21, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(4, 51, 17, RAMP_WOOD[3])
    c.hline(4, 51, 20, RAMP_WOOD[1])
    # Front iron leg feet
    c.rect(5, 22, 8, 27, fill=RAMP_IRON[1], outline=OUT_INK)
    c.rect(47, 22, 50, 27, fill=RAMP_IRON[1], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_cargo_crates() -> tuple[ArtCanvas, int]:
    # 56x30 @ 4x = 224x120 (>= 160x100!)
    c = ArtCanvas(56, 30)
    # Back-left large timber crate
    c.rect(4, 9, 26, 28, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(6, 11, 24, 26, fill=RAMP_WOOD[1], outline=RAMP_WOOD[0])
    c.line(6, 11, 24, 26, RAMP_WOOD[2])
    c.hline(5, 25, 10, RAMP_WOOD[3])
    # Front-right crate + stacked top small crate
    c.rect(24, 14, 44, 28, fill=RAMP_KRAFT[2], outline=OUT_INK)
    c.rect(26, 16, 42, 26, fill=RAMP_KRAFT[1], outline=RAMP_KRAFT[0])
    c.line(26, 26, 42, 16, RAMP_KRAFT[3])
    c.rect(14, 3, 30, 13, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(15, 29, 4, RAMP_WOOD[3])
    # Woven bamboo basket on far right
    c.rect(43, 17, 53, 28, fill=RAMP_BAMBOO[2], outline=OUT_INK)
    c.hline(44, 52, 20, RAMP_BAMBOO[0])
    c.hline(44, 52, 24, RAMP_BAMBOO[0])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_vintage_bicycle() -> tuple[ArtCanvas, int]:
    # 46x28 @ 4x = 184x112; classic 1990s 二八大杠 bicycle
    c = ArtCanvas(46, 28)
    # Front & rear spoked wheels
    for wx in (11, 34):
        c.ellipse(wx, 19, 7, 7, fill=None, outline=OUT_SLATE)
        c.ellipse(wx, 19, 6, 6, fill=None, outline=RAMP_TIN[2])
        c.vline(wx, 14, 24, RAMP_TIN[1])
        c.hline(wx - 5, wx + 5, 19, RAMP_TIN[1])
        c.px(wx, 19, RAMP_TIN[3])
    # Classic diamond frame (dark green/black steel)
    c.line(11, 19, 21, 19, RAMP_ENAMEL_GREEN[1])
    c.line(11, 19, 17, 10, RAMP_ENAMEL_GREEN[1])
    c.line(17, 10, 30, 10, RAMP_ENAMEL_GREEN[1])
    c.line(21, 19, 30, 10, RAMP_ENAMEL_GREEN[1])
    c.line(21, 19, 17, 10, RAMP_ENAMEL_GREEN[1])
    c.line(30, 8, 34, 19, RAMP_ENAMEL_GREEN[2])
    # Rear luggage rack
    c.hline(5, 16, 12, RAMP_IRON[2])
    c.line(6, 12, 11, 19, RAMP_IRON[1])
    # Leather saddle & chrome handlebars + headlight
    c.rect(14, 7, 19, 9, fill=RAMP_CHESTNUT[1], outline=OUT_INK)
    c.line(29, 7, 33, 5, RAMP_TIN[3])
    c.rect(32, 9, 35, 11, fill=RAMP_TIN[2], outline=OUT_INK)
    c.px(35, 10, RAMP_SIGN_GOLD[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_street_lamp() -> tuple[ArtCanvas, int]:
    # 28x98 @ 4x = 112x392; cast-iron post with curved lantern arm RIGHT of center (+14px glow alignment!)
    c = ArtCanvas(28, 98)
    # Fluted cast-iron pedestal base (cx=9)
    c.rect(4, 91, 14, 96, fill=OUT_SLATE, outline=OUT_INK)
    c.rect(6, 82, 12, 91, fill=RAMP_IRON[0], outline=OUT_INK)
    c.rect(7, 20, 11, 82, fill=RAMP_IRON[1], outline=OUT_INK)
    c.vline(8, 21, 81, RAMP_IRON[2])
    # Decorative collars
    c.rect(6, 60, 12, 62, fill=RAMP_IRON[2], outline=OUT_INK)
    c.rect(6, 20, 12, 23, fill=RAMP_IRON[2], outline=OUT_INK)
    # Curved iron bracket sweeping UP & RIGHT to lantern centered around x_art=20, y_art=20 (-p_vh * 0.78!)
    c.line(9, 20, 12, 10, RAMP_IRON[1], thickness=2)
    c.line(12, 10, 20, 10, RAMP_IRON[2], thickness=2)
    c.vline(20, 11, 14, RAMP_IRON[1])
    # Lantern cap & warm glowing glass globe centered at x_art=20, y_art=19
    c.polygon([(16, 15), (20, 12), (24, 15)], RAMP_IRON[0])
    c.rect(17, 16, 23, 24, fill=RAMP_SIGN_GOLD[3], outline=OUT_INK)
    c.rect(18, 17, 22, 22, fill=SPEC_CREAM)
    c.rect(18, 24, 22, 26, fill=RAMP_IRON[0], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_stone_bollard() -> tuple[ArtCanvas, int]:
    # 17x28 @ 4x = 68x112
    c = ArtCanvas(17, 28)
    c.rect(3, 23, 13, 26, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.rect(5, 9, 11, 23, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    c.vline(6, 10, 22, RAMP_LIMESTONE[3])
    c.vline(10, 10, 22, RAMP_GRANITE[1])
    c.hline(5, 11, 12, RAMP_GRANITE[0])
    # Carved lotus-bud finial cap
    c.shaded_ellipse(8, 6, 4, 4, RAMP_LIMESTONE)
    c.px(8, 2, RAMP_LIMESTONE[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


# ---------------------------------------------------------------------------
# 12 New Outdoor Props (`2 * target_w` @ 4x)
# ---------------------------------------------------------------------------
def build_prop_mailbox() -> tuple[ArtCanvas, int]:
    # 22x36 @ 4x = 88x144 (target_w=44)
    c = ArtCanvas(22, 36)
    # Concrete base plinth
    c.rect(5, 31, 16, 34, fill=RAMP_GRANITE[1], outline=OUT_INK)
    # Cylindrical China Post emerald-green pillar body
    c.rect(6, 11, 15, 31, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    c.vline(7, 12, 30, RAMP_ENAMEL_GREEN[2])
    c.vline(8, 12, 30, RAMP_ENAMEL_GREEN[3])
    c.vline(14, 12, 30, RAMP_ENAMEL_GREEN[0])
    # Domed cap
    c.ellipse(10, 9, 6, 4, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.hline(7, 13, 8, RAMP_ENAMEL_GREEN[3])
    # Yellow postal band & letter drop slot hood
    c.hline(6, 15, 18, RAMP_SIGN_GOLD[2])
    c.rect(7, 13, 14, 16, fill=RAMP_ENAMEL_GREEN[0], outline=OUT_INK)
    c.hline(8, 13, 14, OUT_INK)
    c.rect(8, 21, 13, 26, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_trash_bin() -> tuple[ArtCanvas, int]:
    # 22x29 @ 4x = 88x116 (target_w=44)
    c = ArtCanvas(22, 29)
    # Pedestal post
    c.rect(8, 23, 13, 27, fill=RAMP_IRON[2], outline=OUT_INK)
    c.rect(6, 26, 15, 27, fill=RAMP_IRON[1], outline=OUT_INK)
    # Green & cream 1990s street litter bin body
    c.rect(5, 10, 16, 23, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.vline(6, 11, 22, RAMP_ENAMEL_GREEN[3])
    c.rect(6, 15, 15, 19, fill=RAMP_PLASTER[3], outline=OUT_INK)
    # Swing-top curved hood with crisp green rim & recessed toss slot
    c.ellipse(10, 8, 6, 4, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.hline(7, 13, 5, RAMP_ENAMEL_GREEN[3])
    c.rect(7, 8, 14, 10, fill=OUT_SLATE)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_utility_pole() -> tuple[ArtCanvas, int]:
    # 30x102 @ 4x = 120x408 (target_w=60)
    c = ArtCanvas(30, 102)
    # Concrete tapered utility pole (cx=14..15)
    for y in range(6, 100):
        hw = 2 if y < 60 else 3
        c.hline(15 - hw, 14 + hw, y, RAMP_LIMESTONE[1])
        c.px(15 - hw, y, RAMP_LIMESTONE[2])
        c.px(14 + hw, y, RAMP_GRANITE[0])
    # Red/yellow warning stripe band near pedestrian height
    for y in range(74, 83):
        col = RAMP_SIGN_RED[2] if ((y // 2) % 2 == 0) else RAMP_SIGN_GOLD[3]
        c.hline(12, 17, y, col)
    # Iron climbing steps on sides
    for sy in range(28, 68, 10):
        c.hline(10, 12, sy, RAMP_IRON[0])
        c.hline(17, 19, sy + 5, RAMP_IRON[0])
    # Top steel crossarms & porcelain ceramic insulators
    for ay in (10, 20):
        c.rect(4, ay, 25, ay + 2, fill=RAMP_IRON[1], outline=OUT_INK)
        for ix in (6, 11, 18, 23):
            c.rect(ix, ay - 3, ix + 1, ay - 1, fill=RAMP_PLASTER[3], outline=OUT_INK)
    # Pole-mounted grey electrical junction box
    c.rect(12, 26, 20, 36, fill=RAMP_TIN[1], outline=OUT_INK)
    c.hline(13, 19, 27, RAMP_TIN[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_pedicab() -> tuple[ArtCanvas, int]:
    # 52x35 @ 4x = 208x140 (target_w=104); classic 1990s Jiangnan 三轮车
    c = ArtCanvas(52, 35)
    # Rear passenger carriage wheels & front steering wheel
    for wx in (11, 20, 42):
        c.ellipse(wx, 27, 6, 6, fill=None, outline=OUT_SLATE)
        c.ellipse(wx, 27, 5, 5, fill=None, outline=RAMP_TIN[2])
        c.vline(wx, 23, 31, RAMP_TIN[1])
        c.hline(wx - 4, wx + 4, 27, RAMP_TIN[1])
    # Passenger cab chassis + bright red vinyl seat cushion
    c.rect(6, 17, 25, 25, fill=RAMP_SIGN_BLUE[1], outline=OUT_INK)
    c.rect(9, 14, 23, 21, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.hline(10, 22, 15, RAMP_SIGN_RED[3])
    # Folded cream-green canvas sun canopy behind seat
    c.polygon([(5, 17), (8, 7), (22, 7), (22, 11), (10, 12), (9, 17)], RAMP_ENAMEL_GREEN[2])
    c.hline(9, 21, 8, RAMP_ENAMEL_GREEN[3])
    # Driver saddle, handlebar & frame connecting front wheel
    c.line(24, 23, 38, 23, RAMP_ENAMEL_GREEN[1], thickness=2)
    c.line(31, 23, 30, 15, RAMP_ENAMEL_GREEN[1], thickness=2)
    c.rect(27, 13, 32, 15, fill=RAMP_CHESTNUT[1], outline=OUT_INK)
    c.line(38, 12, 42, 27, RAMP_ENAMEL_GREEN[2], thickness=1)
    c.line(36, 12, 40, 10, RAMP_TIN[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_notice_board() -> tuple[ArtCanvas, int]:
    # 54x47 @ 4x = 216x188 (target_w=108); community bulletin board 宣传栏
    c = ArtCanvas(54, 47)
    # Timber support posts
    c.rect(6, 10, 9, 45, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(44, 10, 47, 45, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Display cabinet frame & cream cork backdrop
    c.rect(7, 11, 46, 36, fill=RAMP_SIGN_RED[1], outline=OUT_INK)
    c.rect(10, 14, 43, 33, fill=RAMP_PLASTER[3], outline=OUT_INK)
    # Pinned community notices & red-header newspaper sheet
    c.rect(12, 16, 24, 30, fill=RAMP_CREAM_FOOD[3], outline=RAMP_GRANITE[0])
    c.hline(13, 23, 17, RAMP_SIGN_RED[2])
    c.hline(13, 22, 21, RAMP_GRANITE[1])
    c.hline(13, 21, 24, RAMP_GRANITE[1])
    c.rect(27, 16, 35, 25, fill=RAMP_SIGN_GOLD[3], outline=RAMP_GRANITE[0])
    c.rect(36, 18, 41, 29, fill=RAMP_SIGN_BLUE[3], outline=RAMP_GRANITE[0])
    # Small Jiangnan clay-tile pitched rain hood on top
    draw_jiangnan_roof(c, 5, 48, 3, 11, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=True)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_phone_booth() -> tuple[ArtCanvas, int]:
    # 33x59 @ 4x = 132x236 (target_w=66); retro 1990s IC-card/coin 电话亭
    c = ArtCanvas(33, 59)
    # Base plinth
    c.rect(4, 54, 28, 57, fill=RAMP_GRANITE[1], outline=OUT_INK)
    # Cobalt-blue steel frame & side glass panels
    c.rect(5, 11, 27, 54, fill=RAMP_SIGN_BLUE[1], outline=OUT_INK)
    c.rect(8, 16, 24, 42, fill=RAMP_GLASS[2], outline=OUT_INK)
    c.line(10, 18, 22, 30, RAMP_GLASS[3])
    # Payphone unit inside glass + hanging black handset!
    c.rect(12, 24, 20, 34, fill=RAMP_TIN[2], outline=OUT_INK)
    c.rect(14, 26, 18, 30, fill=OUT_SLATE)
    c.rect(10, 25, 12, 31, fill=OUT_BLACK)  # handset
    # Lower blue wainscot panel
    c.rect(7, 43, 25, 53, fill=RAMP_SIGN_BLUE[2], outline=OUT_INK)
    # Lit top header box "电话"
    c.rect(4, 4, 28, 11, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.rect(6, 6, 26, 9, fill=RAMP_SIGN_BLUE[2])
    c.hline(10, 22, 7, RAMP_PLASTER[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_newsstand() -> tuple[ArtCanvas, int]:
    # 58x51 @ 4x = 232x204 (target_w=116); 报刊亭 street newsstand kiosk
    c = ArtCanvas(58, 51)
    # Base green metal kiosk counter
    c.rect(5, 14, 52, 49, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    c.rect(7, 34, 50, 48, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    # Pitched dark tile roof + cream header sign
    draw_jiangnan_roof(c, 4, 53, 3, 13, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=True)
    # Service window & striped awning
    c.rect(9, 17, 48, 31, fill=OUT_SLATE, outline=OUT_INK)
    c.rect(11, 19, 46, 30, fill=RAMP_PLASTER[2])
    draw_awning(c, 4, 13, 53, 18, RAMP_SIGN_RED[2], RAMP_PLASTER[3], RAMP_SIGN_RED[0], stripe_w=3)
    # Colorful magazines & newspapers displayed along counter & lower rack!
    for mx, col in [(11, RAMP_SIGN_RED[2]), (17, RAMP_SIGN_BLUE[2]), (23, RAMP_SIGN_GOLD[3]), (29, RAMP_PLASTER[3]), (36, RAMP_SIGN_RED[3]), (42, RAMP_SIGN_BLUE[3])]:
        c.rect(mx, 23, mx + 4, 30, fill=col, outline=OUT_INK)
    c.rect(7, 31, 50, 34, fill=RAMP_WOOD[2], outline=OUT_INK)
    # Lower newspaper display rack
    for nx in (11, 21, 31, 41):
        c.rect(nx, 36, nx + 7, 45, fill=RAMP_CREAM_FOOD[3], outline=OUT_INK)
        c.hline(nx + 1, nx + 6, 38, RAMP_SIGN_RED[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_fire_hydrant() -> tuple[ArtCanvas, int]:
    # 19x27 @ 4x = 76x108 (target_w=38)
    c = ArtCanvas(19, 27)
    c.rect(5, 22, 13, 25, fill=RAMP_SIGN_RED[0], outline=OUT_INK)
    c.rect(6, 9, 12, 22, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.vline(7, 10, 21, RAMP_SIGN_RED[3])
    # Side brass hose nozzles
    c.rect(3, 12, 6, 16, fill=RAMP_SIGN_GOLD[2], outline=OUT_INK)
    c.rect(12, 12, 15, 16, fill=RAMP_SIGN_GOLD[2], outline=OUT_INK)
    # Front nozzle & domed cap + top nut
    c.ellipse(9, 14, 2, 2, fill=RAMP_SIGN_GOLD[3], outline=OUT_INK)
    c.ellipse(9, 8, 4, 3, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(8, 3, 10, 5, fill=RAMP_SIGN_GOLD[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_stone_lantern() -> tuple[ArtCanvas, int]:
    # 24x42 @ 4x = 96x168 (target_w=48); glow centered at -p_vh * 0.70 (y_art ~ 13!)
    c = ArtCanvas(24, 42)
    # Stone pedestal base & fluted column
    c.rect(6, 36, 17, 40, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.rect(9, 21, 14, 36, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    c.vline(10, 22, 35, RAMP_LIMESTONE[3])
    # Carved lotus base tray under firebox
    c.rect(6, 18, 17, 21, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    # Warm glowing paper firebox centered at (x=11..12, y=10..17)
    c.rect(7, 10, 16, 18, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.rect(9, 11, 14, 16, fill=RAMP_SIGN_GOLD[3], outline=OUT_INK)
    c.rect(10, 12, 13, 15, fill=SPEC_CREAM)
    # Flared upturned stone pagoda roof & jewel finial
    c.polygon([(4, 10), (11, 4), (12, 4), (19, 10)], RAMP_LIMESTONE[2])
    c.hline(4, 19, 10, RAMP_GRANITE[0])
    c.rect(10, 2, 13, 4, fill=RAMP_LIMESTONE[3], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_water_pump() -> tuple[ArtCanvas, int]:
    # 29x39 @ 4x = 116x156 (target_w=58); classic green cast-iron hand-lever well pump 压水井
    c = ArtCanvas(29, 39)
    # Stone wellhead pad
    c.rect(4, 33, 24, 37, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    c.hline(5, 23, 34, RAMP_LIMESTONE[2])
    # Cast-iron green pump cylinder (left-center)
    c.rect(9, 12, 15, 33, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    c.vline(10, 13, 32, RAMP_ENAMEL_GREEN[2])
    c.rect(8, 10, 16, 13, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    # Curved water spout on right
    c.rect(15, 19, 20, 22, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.rect(19, 21, 21, 24, fill=RAMP_ENAMEL_GREEN[0], outline=OUT_INK)
    # Iron lever arm sweeping up-left
    c.line(12, 10, 5, 4, RAMP_IRON[2], thickness=2)
    c.px(4, 4, RAMP_WOOD[2])
    # Wooden bucket sitting under spout on stone pad!
    c.rect(16, 26, 24, 34, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(17, 23, 28, RAMP_IRON[1])
    c.hline(17, 23, 32, RAMP_IRON[1])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_ceramic_jar() -> tuple[ArtCanvas, int]:
    # 24x28 @ 4x = 96x112 (target_w=48); glazed earthenware pickle/water vat 大水缸
    c = ArtCanvas(24, 28)
    c.shaded_ellipse(12, 17, 9, 9, RAMP_CERAMIC, dither=True)
    c.hline(5, 19, 15, RAMP_CERAMIC[3])
    c.ellipse(12, 9, 7, 3, fill=RAMP_CERAMIC[2], outline=OUT_INK)
    c.ellipse(12, 8, 6, 2, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(10, 5, 13, 7, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_prop_bamboo_drying_rack() -> tuple[ArtCanvas, int]:
    # 51x40 @ 4x = 204x160 (target_w=102); bamboo trestle drying tray 竹晒架
    c = ArtCanvas(51, 40)
    # Crossed bamboo trestle legs underneath
    c.line(8, 22, 6, 38, RAMP_BAMBOO[1], thickness=2)
    c.line(14, 22, 17, 38, RAMP_BAMBOO[0], thickness=2)
    c.line(36, 22, 33, 38, RAMP_BAMBOO[0], thickness=2)
    c.line(42, 22, 44, 38, RAMP_BAMBOO[1], thickness=2)
    # Wide woven round-cornered bamboo winnowing tray (簸箕/竹匾)
    c.ellipse(25, 19, 22, 10, fill=RAMP_BAMBOO[2], outline=OUT_INK)
    c.ellipse(25, 17, 20, 8, fill=RAMP_KRAFT[2], outline=RAMP_BAMBOO[0])
    # Woven bamboo grid inside tray
    for x in range(9, 42, 4):
        c.vline(x, 12, 22, RAMP_KRAFT[1])
    # Golden drying persimmons / chilies & autumn leaves spread on tray!
    for px, py, col in [
        (13, 16, RAMP_ORANGE[2]), (18, 14, RAMP_ORANGE[3]), (22, 18, RAMP_SIGN_RED[2]),
        (26, 15, RAMP_ORANGE[2]), (31, 17, RAMP_SIGN_RED[2]), (35, 15, RAMP_ORANGE[3]),
        (20, 20, RAMP_GINKGO[2]), (29, 20, RAMP_ORANGE[2]), (38, 18, RAMP_SIGN_RED[2]),
    ]:
        c.rect(px, py, px + 2, py + 2, fill=col)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4


def build_all() -> list[dict]:
    specs = [
        ("prop_stall_blanket.png", build_prop_stall_blanket),
        ("prop_willow_tree.png", build_prop_willow_tree),
        ("prop_osmanthus_tree.png", build_prop_osmanthus_tree),
        ("prop_flower_planter.png", build_prop_flower_planter),
        ("prop_wooden_bench.png", build_prop_wooden_bench),
        ("prop_cargo_crates.png", build_prop_cargo_crates),
        ("prop_vintage_bicycle.png", build_prop_vintage_bicycle),
        ("prop_street_lamp.png", build_prop_street_lamp),
        ("prop_stone_bollard.png", build_prop_stone_bollard),
        ("prop_mailbox.png", build_prop_mailbox),
        ("prop_trash_bin.png", build_prop_trash_bin),
        ("prop_utility_pole.png", build_prop_utility_pole),
        ("prop_pedicab.png", build_prop_pedicab),
        ("prop_notice_board.png", build_prop_notice_board),
        ("prop_phone_booth.png", build_prop_phone_booth),
        ("prop_newsstand.png", build_prop_newsstand),
        ("prop_fire_hydrant.png", build_prop_fire_hydrant),
        ("prop_stone_lantern.png", build_prop_stone_lantern),
        ("prop_water_pump.png", build_prop_water_pump),
        ("prop_ceramic_jar.png", build_prop_ceramic_jar),
        ("prop_bamboo_drying_rack.png", build_prop_bamboo_drying_rack),
    ]
    results = []
    for fname, fn in specs:
        canvas, upscale = fn()
        pal = _used_palette(canvas)
        out_path = os.path.join(TOWN_DIR, fname)
        info = canvas.export(out_path, upscale=upscale, palette_hex=pal, run_fringe_purify=False)
        results.append(info)
    return results


if __name__ == "__main__":
    res = build_all()
    for r in res:
        print(f"{os.path.basename(r['path']):28s} {r['size']} b={r['block_scale']}x c={r['uniq_colors']:2d} semi={r['semi_alpha']} pale={r['outer_pale']} ok={r['ok']}")
    print(f"Total props+blanket generated: {len(res)}")
