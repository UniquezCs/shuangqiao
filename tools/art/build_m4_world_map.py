#!/usr/bin/env python3
"""
Builds all Milestone M4 WorldMapModal pixel-art textures under `assets/sprites_2d/ui/`:
- world_map_canvas.png (916x504, 458x252 @ 2x)
- world_map_pin_player.png (48x48, 12x12 @ 4x)
- world_map_hotspot_ring.png (64x64, 16x16 @ 4x)
- world_map_icon_shop.png (32x32, 8x8 @ 4x)
- world_map_icon_civic.png (32x32, 8x8 @ 4x)
- world_map_icon_home.png (32x32, 8x8 @ 4x)

All outputs pass <= 32 opaque colors, semi_alpha == 0, outer_pale == 0,
and crisp OUT_INK (#14151B) outlines matching the protagonist's pixel style.
"""

from __future__ import annotations

import os
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from m2_palette_and_helpers import (  # noqa: E402
    OUT_INK,
    RAMP_ASPHALT,
    RAMP_BRICK,
    RAMP_CHESTNUT,
    RAMP_ENAMEL_GREEN,
    RAMP_GINKGO,
    RAMP_KRAFT,
    RAMP_LIMESTONE,
    RAMP_MAPLE,
    RAMP_PLASTER,
    RAMP_RED,
    RAMP_ROOF_SLATE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_WATER,
    RAMP_WOOD,
    ROOT_DIR,
    ArtCanvas,
)

UI_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "ui")

# Curated 30-color palette for the overview map canvas (<= 32 strictly)
MAP_PAPER = "#F4E9D2"
MAP_PAPER_DARK = "#E4D3B2"
MAP_TOWN_BG = "#D8D0BE"
MAP_SOUTH_GREEN = "#B8C698"
MAP_INK_BROWN = "#4C3524"
MAP_DIRT = "#A67C52"
MAP_DIRT_DARK = "#7B5634"
MAP_TRAIL_GREEN = "#367844"
MAP_CANAL_EDGE = "#6C726E"
MAP_BRIDGE_STONE = "#C4BEB0"
MAP_CREAM = "#FFF7E6"

MAP_PALETTE = [
    OUT_INK,
    MAP_INK_BROWN,
    MAP_PAPER,
    MAP_PAPER_DARK,
    MAP_TOWN_BG,
    MAP_SOUTH_GREEN,
    MAP_DIRT,
    MAP_DIRT_DARK,
    MAP_TRAIL_GREEN,
    MAP_CANAL_EDGE,
    MAP_BRIDGE_STONE,
    MAP_CREAM,
    RAMP_WATER[0],
    RAMP_WATER[1],
    RAMP_WATER[2],
    RAMP_WATER[3],
    RAMP_ASPHALT[0],
    RAMP_ASPHALT[1],
    RAMP_ASPHALT[2],
    RAMP_BRICK[1],
    RAMP_BRICK[2],
    RAMP_ENAMEL_GREEN[1],
    RAMP_ENAMEL_GREEN[2],
    RAMP_ROOF_SLATE[1],
    RAMP_ROOF_SLATE[2],
    RAMP_PLASTER[2],
    RAMP_MAPLE[2],
    RAMP_GINKGO[2],
    RAMP_SIGN_RED[1],
    RAMP_SIGN_GOLD[2],
]

# TownLayoutData geometry replica for pixel-accurate pre-baked buildings & roads
LIM_X, LIM_Y, LIM_W, LIM_H = 340.0, 20.0, 6320.0, 4055.0

ASPHALT_ROADS = [
    (340.0, 755.0, 3470.0, 120.0),
    (3680.0, 725.0, 2980.0, 120.0),
    (340.0, 1315.0, 1980.0, 120.0),
    (2190.0, 1355.0, 2390.0, 120.0),
    (4460.0, 1295.0, 2200.0, 120.0),
    (340.0, 1870.0, 2570.0, 120.0),
    (2790.0, 1850.0, 1790.0, 120.0),
    (4460.0, 1885.0, 2200.0, 120.0),
    (340.0, 2420.0, 1490.0, 125.0),
    (1690.0, 2475.0, 3760.0, 150.0),
    (5310.0, 2415.0, 1350.0, 125.0),
    (520.0, 3485.0, 3080.0, 110.0),
    (3460.0, 3505.0, 2820.0, 110.0),
    (520.0, 3975.0, 5760.0, 100.0),
    (340.0, 755.0, 130.0, 1790.0),
    (1310.0, 755.0, 115.0, 680.0),
    (1690.0, 1870.0, 140.0, 1725.0),
    (2190.0, 755.0, 130.0, 1235.0),
    (2790.0, 1355.0, 120.0, 1270.0),
    (3680.0, 725.0, 130.0, 750.0),
    (3460.0, 1850.0, 140.0, 2225.0),
    (4460.0, 725.0, 120.0, 1280.0),
    (5310.0, 1295.0, 140.0, 2320.0),
    (6530.0, 725.0, 130.0, 1815.0),
    (520.0, 3485.0, 125.0, 590.0),
    (6155.0, 3505.0, 125.0, 570.0),
]

BRIDGES = [
    (1708.0, 2642.0, 104.0, 492.0),
    (3476.0, 2642.0, 108.0, 492.0),
    (5328.0, 2642.0, 104.0, 492.0),
]

DEFAULT_WEIGHTS = {
    "coop": 320.0, "grocery": 250.0, "dept_arcade": 280.0, "noodle_shop": 250.0,
    "barber_photo": 240.0, "lottery": 210.0, "clinic": 310.0, "post_office": 270.0,
    "school": 500.0, "town_gov": 440.0, "bus_station": 360.0, "factory_gate": 430.0,
    "courtyard_house": 275.0, "apartment_stucco": 300.0, "apartment_brick": 300.0,
}

WIDTH_WEIGHT_OVERRIDES = {
    "b_coop": 310.0, "b_grocery": 265.0, "b_noodle": 265.0, "b_r4_c_barber": 240.0,
    "b_r4_c_dept": 295.0, "b_lottery": 210.0, "b_town_gov": 450.0, "b_school": 500.0,
    "b_bus_station": 390.0, "b_factory_gate": 430.0, "b_clinic": 320.0, "b_post": 280.0,
}

TEX_ASPECT = {
    "coop": 0.72, "grocery": 0.80, "dept_arcade": 0.82, "noodle_shop": 0.80,
    "barber_photo": 0.78, "lottery": 0.75, "clinic": 0.82, "post_office": 0.78,
    "school": 1.115, "town_gov": 1.274, "bus_station": 0.76, "factory_gate": 1.340,
    "courtyard_house": 0.85, "apartment_stucco": 0.90, "apartment_brick": 0.90,
}

PAIRED_SHOP_SEAMS = {
    "b_r1_barber|b_r1_noodle_w": 3.0,
    "b_r3_grocery_w|b_r3_noodle_w": 3.0,
    "b_r4_noodle_w|b_r4_barber_w": 3.0,
    "b_r4_b2_barber|b_coop": 3.0,
    "b_grocery|b_noodle": 3.0,
    "b_r4_c_barber|b_r4_c_dept": 3.0,
    "b_r4_e_grocery|b_r4_e_noodle": 3.0,
}


def _det_hash(s: str) -> int:
    h = 2166136261
    for ch in s:
        h = ((h ^ ord(ch)) * 16777619) & 0x7FFFFFFF
    return h


def _pack_row(x_start: float, x_end: float, base_y: float, specs: list[tuple[str, str, str]]) -> list[dict]:
    n = len(specs)
    end_pad_l = 16.0 if n == 1 else 14.0
    end_pad_r = 16.0 if n == 1 else 14.0
    if n == 1 and specs[0][0] in ("b_school", "b_factory_gate"):
        end_pad_l = 24.0
        end_pad_r = 24.0

    gaps: list[float] = []
    is_paired: list[bool] = []
    sum_gaps = 0.0
    non_paired_count = 0
    for i in range(n - 1):
        pair_key = f"{specs[i][0]}|{specs[i + 1][0]}"
        if pair_key in PAIRED_SHOP_SEAMS:
            g = -float(PAIRED_SHOP_SEAMS[pair_key])
            paired = True
        else:
            g = 20.0 + float(_det_hash(pair_key) % 24)
            paired = False
            non_paired_count += 1
        gaps.append(g)
        is_paired.append(paired)
        sum_gaps += g

    inner_span = (x_end - end_pad_r) - (x_start + end_pad_l)
    avail_w = max(float(n) * 115.0, inner_span - sum_gaps)
    raw_sum = sum(WIDTH_WEIGHT_OVERRIDES.get(s[0], DEFAULT_WEIGHTS.get(s[1], 280.0)) for s in specs)
    ratio = min(avail_w / max(1.0, raw_sum), 1.06)

    widths = [WIDTH_WEIGHT_OVERRIDES.get(s[0], DEFAULT_WEIGHTS.get(s[1], 280.0)) * ratio for s in specs]
    sum_w = sum(widths)
    slack = max(0.0, inner_span - (sum_w + sum_gaps))
    cursor_x = x_start + end_pad_l
    if slack > 1.0:
        if non_paired_count > 0:
            end_share = slack * 0.25
            cursor_x += end_share * 0.5
            gap_bonus = (slack - end_share) / float(non_paired_count)
            for i in range(n - 1):
                if not is_paired[i]:
                    gaps[i] += gap_bonus
        else:
            cursor_x += slack * 0.5

    out = []
    for i, (bid, tex_key, cat) in enumerate(specs):
        w = widths[i]
        cx = cursor_x + w * 0.5
        out.append({"id": bid, "tex_key": tex_key, "category": cat, "pos": (cx, base_y), "w": w})
        if i < n - 1:
            cursor_x += w + gaps[i]
    return out


def _all_buildings() -> list[dict]:
    rows = [
        (505.0, 1275.0, 651.0, [("b_factory_gate", "factory_gate", "factory")]),
        (1460.0, 2155.0, 651.0, [("b_r1_house_a", "courtyard_house", "home"), ("b_r1_apt_b", "apartment_brick", "home")]),
        (2355.0, 3640.0, 651.0, [
            ("b_town_gov", "town_gov", "gov"), ("b_r1_barber", "barber_photo", "shop"),
            ("b_r1_noodle_w", "noodle_shop", "shop"), ("b_r1_dept", "dept_arcade", "shop"),
        ]),
        (3845.0, 4425.0, 621.0, [("b_school", "school", "school")]),
        (4615.0, 6490.0, 621.0, [
            ("b_r1_house_c1", "courtyard_house", "home"), ("b_r1_noodle_e", "noodle_shop", "shop"),
            ("b_bus_station", "bus_station", "station"), ("b_r1_grocery", "grocery", "shop"),
            ("b_r1_apt_e", "apartment_stucco", "home"), ("b_r1_flank_e", "courtyard_house", "home"),
        ]),
        (505.0, 1275.0, 1211.0, [
            ("b_r1_apt_w", "apartment_stucco", "home"), ("b_clinic", "clinic", "clinic"), ("b_post", "post_office", "post"),
        ]),
        (1460.0, 2155.0, 1211.0, [
            ("b_r2_flank_w", "courtyard_house", "home"), ("b_r2_worker_apt", "apartment_brick", "home"),
            ("b_r2_noodle_a", "noodle_shop", "shop"), ("b_r2_house_c2", "courtyard_house", "home"),
        ]),
        (2355.0, 2755.0, 1251.0, [("b_r2_clinic_w", "clinic", "clinic")]),
        (2945.0, 3645.0, 1251.0, [("b_r2_house_b1", "courtyard_house", "home"), ("b_r2_apt_b1", "apartment_stucco", "home")]),
        (3845.0, 4425.0, 1251.0, [("b_r2_apt_b2", "apartment_brick", "home"), ("b_r2_barber_b", "barber_photo", "shop")]),
        (4615.0, 5275.0, 1191.0, [
            ("b_r2_clinic_c", "clinic", "clinic"), ("b_r2_noodle_c", "noodle_shop", "shop"), ("b_r2_apt_c2", "apartment_stucco", "home"),
        ]),
        (5485.0, 6490.0, 1191.0, [
            ("b_r2_apt_e1", "apartment_brick", "home"), ("b_r2_house_e", "courtyard_house", "home"),
            ("b_r2_apt_e2", "apartment_stucco", "home"), ("b_r2_post_e", "post_office", "post"),
        ]),
        (505.0, 1655.0, 1766.0, [
            ("b_r3_flank_w", "courtyard_house", "home"), ("b_r3_apt_w", "apartment_brick", "home"),
            ("b_r3_house_w", "courtyard_house", "home"), ("b_r3_grocery_w", "grocery", "shop"),
        ]),
        (1865.0, 2155.0, 1766.0, [("b_r3_noodle_w", "noodle_shop", "shop")]),
        (2355.0, 2755.0, 1766.0, [("b_r3_b1_house", "courtyard_house", "home")]),
        (2945.0, 3425.0, 1746.0, [("b_r3_b1_apt", "apartment_stucco", "home"), ("b_r3_b2_house", "courtyard_house", "home")]),
        (3635.0, 4425.0, 1746.0, [("b_r3_b2_barber", "barber_photo", "shop"), ("b_r3_c_dept", "dept_arcade", "shop")]),
        (4615.0, 5275.0, 1781.0, [
            ("b_r3_c_apt1", "apartment_stucco", "home"), ("b_r3_c_house", "courtyard_house", "home"), ("b_r3_c_apt2", "apartment_brick", "home"),
        ]),
        (5485.0, 6490.0, 1781.0, [
            ("b_r3_e_house1", "courtyard_house", "home"), ("b_r3_e_clinic", "clinic", "clinic"),
            ("b_r3_e_apt", "apartment_stucco", "home"), ("b_r3_e_noodle", "noodle_shop", "shop"),
        ]),
        (505.0, 1655.0, 2316.0, [
            ("b_r4_house_w", "courtyard_house", "home"), ("b_r4_noodle_w", "noodle_shop", "shop"),
            ("b_r4_barber_w", "barber_photo", "shop"), ("b_r4_grocery_w", "grocery", "shop"),
        ]),
        (1865.0, 2755.0, 2340.0, [("b_r4_b1_house", "courtyard_house", "home"), ("b_lottery", "lottery", "lottery")]),
        (2945.0, 3425.0, 2340.0, [("b_r4_b2_barber", "barber_photo", "shop"), ("b_coop", "coop", "shop")]),
        (3635.0, 5275.0, 2340.0, [
            ("b_grocery", "grocery", "shop"), ("b_noodle", "noodle_shop", "shop"),
            ("b_r4_c_barber", "barber_photo", "shop"), ("b_r4_c_dept", "dept_arcade", "shop"),
            ("b_r4_e_house1", "courtyard_house", "home"), ("b_r4_e_grocery", "grocery", "shop"),
        ]),
        (5485.0, 6490.0, 2311.0, [
            ("b_r4_e_noodle", "noodle_shop", "shop"), ("b_r4_e_house2", "courtyard_house", "home"), ("b_r4_flank_e", "apartment_brick", "home"),
        ]),
        (680.0, 1655.0, 3381.0, [
            ("b_r1_flank_w", "courtyard_house", "home"), ("b_r5_w1", "courtyard_house", "home"), ("b_r5_w_tea", "noodle_shop", "shop"),
        ]),
        (1865.0, 3425.0, 3381.0, [
            ("b_r5_w2", "courtyard_house", "home"), ("b_r5_w_apt", "apartment_stucco", "home"),
            ("b_r5_e1", "courtyard_house", "home"), ("b_r3_flank_e", "apartment_stucco", "home"),
        ]),
        (3635.0, 5275.0, 3401.0, [
            ("b_r5_e_apt", "apartment_brick", "home"), ("b_r5_e2", "courtyard_house", "home"), ("b_r5_e_groc", "grocery", "shop"),
        ]),
        (5485.0, 6120.0, 3401.0, [("b_r5_e_tea", "noodle_shop", "shop"), ("b_r2_flank_e", "courtyard_house", "home")]),
        (820.0, 3260.0, 3871.0, [
            ("b_r4_flank_w", "courtyard_house", "home"), ("b_r6_w1", "courtyard_house", "home"),
            ("b_r6_w2", "grocery", "shop"), ("b_r6_w3", "courtyard_house", "home"),
        ]),
        (3780.0, 5940.0, 3871.0, [
            ("b_r6_e1", "courtyard_house", "home"), ("b_r6_e2", "barber_photo", "shop"), ("b_r6_e3", "courtyard_house", "home"),
        ]),
    ]
    out: list[dict] = []
    for xs, xe, by, specs in rows:
        out.extend(_pack_row(xs, xe, by, specs))
    return out


def build_world_map_canvas() -> tuple[ArtCanvas, int, list[str]]:
    # 458x252 @ 2x = 916x504
    w, h = 458, 252
    c = ArtCanvas(w, h)
    c.rect(0, 0, w - 1, h - 1, fill=MAP_PAPER, outline=OUT_INK)
    c.rect(1, 1, w - 2, h - 2, fill=None, outline=MAP_INK_BROWN)

    # Town area in 1x art coords (matches WorldMapModal town_rect = (14, 96, 888, 396))
    tx0, ty0, tw, th = 7, 48, 444, 198
    tx1, ty1 = tx0 + tw - 1, ty0 + th - 1
    sx = tw / LIM_W
    sy = th / LIM_H

    def to_town(wx: float, wy: float) -> tuple[int, int]:
        return (int(round(tx0 + (wx - LIM_X) * sx)), int(round(ty0 + (wy - LIM_Y) * sy)))

    # Town stone backdrop
    c.rect(tx0, ty0, tx1, ty1, fill=MAP_TOWN_BG, outline=MAP_INK_BROWN)

    # Subtle green bank south of canal (y >= 3064)
    _, south_y = to_town(LIM_X, 3064.0)
    c.rect(tx0 + 1, south_y, tx1 - 1, ty1 - 1, fill=MAP_SOUTH_GREEN)

    # Rural 3-zone strip at top: house (13..88, 5..36), home_yard (113..197, 5..36), mountain (222..315, 5..36)
    # Dirt footpath connectors
    c.rect(88, 19, 113, 21, fill=MAP_DIRT, outline=MAP_DIRT_DARK)
    c.rect(197, 19, 222, 21, fill=MAP_DIRT, outline=MAP_DIRT_DARK)

    # Green dashed trail from HomeYard down to Town West Gate (382, 815)
    gx, gy = to_town(382.0, 815.0)
    c.line(155, 36, 155, ty0, MAP_TRAIL_GREEN, thickness=2)
    c.line(155, ty0, gx, gy, MAP_TRAIL_GREEN, thickness=2)
    # Dashes along trail
    for y in range(37, ty0, 4):
        c.px(155, y, MAP_PAPER)

    # House vignette box
    c.rect(13, 5, 88, 36, fill=MAP_PAPER, outline=MAP_INK_BROWN)
    c.rect(15, 17, 86, 34, fill=MAP_PAPER_DARK)
    c.rect(17, 19, 44, 32, fill=MAP_DIRT)        # bedroom/living wood floor
    c.rect(20, 22, 30, 29, fill=RAMP_BRICK[1])    # warm rug
    c.rect(64, 19, 83, 31, fill=RAMP_ROOF_SLATE[2])  # kitchen stone floor
    c.rect(72, 20, 81, 25, fill=RAMP_BRICK[2])    # brick hearth
    c.vline(45, 21, 29, MAP_INK_BROWN)            # wood screen
    c.vline(63, 21, 29, MAP_INK_BROWN)

    # HomeYard vignette box
    c.rect(113, 5, 197, 36, fill=MAP_PAPER, outline=MAP_INK_BROWN)
    c.rect(115, 17, 195, 34, fill=MAP_SOUTH_GREEN)
    c.rect(144, 18, 166, 23, fill=RAMP_ROOF_SLATE[1], outline=OUT_INK)  # Chen cottage roof
    c.rect(152, 23, 158, 34, fill=MAP_DIRT)       # central path
    # Dual 4x3 crop beds
    c.rect(128, 25, 146, 33, fill=MAP_DIRT_DARK, outline=MAP_INK_BROWN)
    c.rect(164, 25, 182, 33, fill=MAP_DIRT_DARK, outline=MAP_INK_BROWN)
    for px in (131, 136, 141, 167, 172, 177):
        c.px(px, 28, RAMP_ENAMEL_GREEN[2])
        c.px(px, 31, RAMP_ENAMEL_GREEN[2])

    # Mountain vignette box
    c.rect(222, 5, 315, 36, fill=MAP_PAPER, outline=MAP_INK_BROWN)
    c.rect(224, 17, 313, 34, fill=MAP_SOUTH_GREEN)
    # Autumn maple & ginkgo canopies
    for cx, cy, col in [
        (234, 22, RAMP_MAPLE[2]), (246, 28, RAMP_GINKGO[2]), (256, 20, RAMP_MAPLE[2]),
        (286, 22, RAMP_GINKGO[2]), (298, 28, RAMP_MAPLE[2]), (306, 20, RAMP_GINKGO[2]),
    ]:
        c.disc(cx, cy, 3.2, col)
    # Mountain brook & timber bridge
    c.rect(267, 17, 272, 34, fill=RAMP_WATER[2])
    c.rect(265, 25, 274, 28, fill=MAP_DIRT, outline=MAP_INK_BROWN)

    # Top-right decorative compass rose & 1998 Jiangnan map cartouche
    c.rect(325, 6, 448, 37, fill=MAP_PAPER_DARK, outline=MAP_INK_BROWN)
    c.rect(327, 8, 446, 35, fill=MAP_PAPER)
    # Compass rose at (345, 21)
    c.disc(345, 21, 9, MAP_PAPER_DARK)
    c.line(345, 12, 345, 30, MAP_INK_BROWN)
    c.line(336, 21, 354, 21, MAP_INK_BROWN)
    c.polygon([(345, 12), (343, 20), (347, 20)], RAMP_SIGN_RED[1])
    c.polygon([(345, 30), (343, 22), (347, 22)], MAP_INK_BROWN)
    # Mini seal stamp & legend swatches
    c.rect(364, 14, 376, 28, fill=RAMP_SIGN_RED[1], outline=OUT_INK)
    c.rect(367, 17, 373, 25, fill=RAMP_SIGN_RED[1], outline=MAP_CREAM)
    # Tiny decorative map legend stripes
    c.rect(384, 15, 392, 20, fill=RAMP_BRICK[2], outline=OUT_INK)
    c.rect(384, 23, 392, 28, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    c.hline(396, 438, 17, MAP_INK_BROWN)
    c.hline(396, 430, 19, MAP_DIRT)
    c.hline(396, 438, 25, MAP_INK_BROWN)
    c.hline(396, 426, 27, MAP_DIRT)

    # Shuangqiao Canal inside town_rect
    _, cy0 = to_town(LIM_X, 2848.0)
    _, cy1 = to_town(LIM_X, 3044.0)
    c.rect(tx0 + 1, cy0 - 1, tx1 - 1, cy1 + 1, fill=MAP_CANAL_EDGE)
    c.rect(tx0 + 1, cy0, tx1 - 1, cy1, fill=RAMP_WATER[1])
    c.hline(tx0 + 2, tx1 - 2, cy0 + 2, RAMP_WATER[2])
    c.hline(tx0 + 2, tx1 - 2, cy1 - 2, RAMP_WATER[0])
    for rx in range(tx0 + 8, tx1 - 8, 18):
        c.hline(rx, rx + 5, (cy0 + cy1) // 2, RAMP_WATER[3])

    # 26 Asphalt roads
    for rx, ry, rw, rh in ASPHALT_ROADS:
        x0, y0 = to_town(rx, ry)
        x1, y1 = to_town(rx + rw, ry + rh)
        x0 = max(tx0 + 1, x0)
        y0 = max(ty0 + 1, y0)
        x1 = min(tx1 - 1, max(x0 + 2, x1))
        y1 = min(ty1 - 1, max(y0 + 2, y1))
        c.rect(x0, y0, x1, y1, fill=RAMP_ASPHALT[1])
        # Subtle road edge curb lines
        c.hline(x0, x1, y0, RAMP_ASPHALT[0])
        c.hline(x0, x1, y1, RAMP_ASPHALT[0])
    # Re-fill interior road surface so intersections merge cleanly
    for rx, ry, rw, rh in ASPHALT_ROADS:
        x0, y0 = to_town(rx, ry)
        x1, y1 = to_town(rx + rw, ry + rh)
        x0 = max(tx0 + 1, x0)
        y0 = max(ty0 + 1, y0)
        x1 = min(tx1 - 1, max(x0 + 2, x1))
        y1 = min(ty1 - 1, max(y0 + 2, y1))
        if x1 - x0 >= 2 and y1 - y0 >= 2:
            c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill=RAMP_ASPHALT[1])

    # 3 Arched stone canal bridges
    for bx, by, bw, bh in BRIDGES:
        x0, y0 = to_town(bx, by)
        x1, y1 = to_town(bx + bw, by + bh)
        c.rect(x0 - 1, y0, x1 + 1, y1, fill=MAP_BRIDGE_STONE, outline=OUT_INK)
        c.vline(x0, y0 + 1, y1 - 1, RAMP_PLASTER[2])
        c.vline(x1, y0 + 1, y1 - 1, MAP_CANAL_EDGE)

    # All 86 Buildings with crisp dark outlines and roof ridges
    for bld in _all_buildings():
        bpx, bpy = bld["pos"]
        bw = bld["w"]
        bh = bw * TEX_ASPECT.get(bld["tex_key"], 0.85) * 0.65
        x0, y0 = to_town(bpx - bw * 0.5, bpy - bh)
        x1, y1 = to_town(bpx + bw * 0.5, bpy)
        x0 = max(tx0 + 2, x0)
        y0 = max(ty0 + 2, y0)
        x1 = min(tx1 - 2, max(x0 + 3, x1))
        y1 = min(ty1 - 2, max(y0 + 3, y1))
        cat = bld["category"]
        if cat == "shop":
            fill, hi = RAMP_BRICK[1], RAMP_BRICK[2]
        elif cat in ("school", "factory", "gov", "station", "clinic", "post"):
            fill, hi = RAMP_ENAMEL_GREEN[1], RAMP_ENAMEL_GREEN[2]
        elif cat == "lottery":
            fill, hi = RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2]
        else:
            fill, hi = RAMP_ROOF_SLATE[1], RAMP_ROOF_SLATE[2]
        c.rect(x0, y0, x1, y1, fill=fill, outline=OUT_INK)
        if x1 - x0 >= 3 and y1 - y0 >= 3:
            c.hline(x0 + 1, x1 - 1, y0 + 1, hi)

    return c, 2, MAP_PALETTE


def build_pin_player() -> tuple[ArtCanvas, int, list[str]]:
    # 12x12 @ 4x = 48x48
    c = ArtCanvas(12, 12)
    pts = [
        (5, 1), (6, 1),
        (3, 2), (4, 2), (5, 2), (6, 2), (7, 2), (8, 2),
        (2, 3), (3, 3), (8, 3), (9, 3),
        (2, 4), (9, 4),
        (2, 5), (9, 5),
        (3, 6), (8, 6),
        (4, 7), (7, 7),
        (4, 8), (5, 8), (6, 8), (7, 8),
        (5, 9), (6, 9),
        (5, 10), (6, 10),
    ]
    c.disc(5.5, 4.2, 3.2, RAMP_SIGN_RED[1])
    c.polygon([(3.0, 6.0), (8.0, 6.0), (5.5, 10.2)], RAMP_SIGN_RED[0])
    # Cream center highlight dot (strictly interior -> zero outer pale!)
    c.rect(5, 3, 6, 4, fill=MAP_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    pal = [OUT_INK, RAMP_SIGN_RED[0], RAMP_SIGN_RED[1], RAMP_RED[2], MAP_CREAM]
    return c, 4, pal


def build_hotspot_ring() -> tuple[ArtCanvas, int, list[str]]:
    # 16x16 @ 4x = 64x64 — dark brown/ink outlined amber ring (zero outer pale!)
    c = ArtCanvas(16, 16)
    cx, cy = 7.5, 7.5
    for y in range(16):
        for x in range(16):
            d = ((x - cx) ** 2 + (y - cy) ** 2) ** 0.5
            if 4.2 <= d <= 6.2:
                # Subtle dashed notch every 45 deg
                if abs(x - cx) < 0.8 or abs(y - cy) < 0.8:
                    c.px(x, y, RAMP_CHESTNUT[1])
                else:
                    c.px(x, y, RAMP_SIGN_GOLD[2])
    c.apply_outline(OUT_INK, connectivity=4)
    pal = [OUT_INK, RAMP_CHESTNUT[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3]]
    return c, 4, pal


def build_icon_shop() -> tuple[ArtCanvas, int, list[str]]:
    # 8x8 @ 4x = 32x32
    c = ArtCanvas(8, 8)
    c.rect(1, 2, 6, 6, fill=RAMP_BRICK[2])
    c.hline(1, 6, 2, RAMP_SIGN_RED[1])
    c.px(2, 3, MAP_CREAM)
    c.px(4, 3, MAP_CREAM)
    c.rect(3, 5, 4, 6, fill=RAMP_WOOD[1])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4, [OUT_INK, RAMP_BRICK[2], RAMP_SIGN_RED[1], MAP_CREAM, RAMP_WOOD[1]]


def build_icon_civic() -> tuple[ArtCanvas, int, list[str]]:
    # 8x8 @ 4x = 32x32
    c = ArtCanvas(8, 8)
    c.rect(1, 2, 6, 6, fill=RAMP_ENAMEL_GREEN[2])
    c.hline(1, 6, 2, RAMP_ENAMEL_GREEN[3])
    c.rect(3, 4, 4, 6, fill=RAMP_SIGN_GOLD[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4, [OUT_INK, RAMP_ENAMEL_GREEN[2], RAMP_ENAMEL_GREEN[3], RAMP_SIGN_GOLD[2]]


def build_icon_home() -> tuple[ArtCanvas, int, list[str]]:
    # 8x8 @ 4x = 32x32
    c = ArtCanvas(8, 8)
    c.polygon([(3.5, 1.0), (1.0, 3.8), (6.0, 3.8)], RAMP_ROOF_SLATE[2])
    c.rect(2, 4, 5, 6, fill=RAMP_KRAFT[3])
    c.rect(3, 5, 4, 6, fill=RAMP_WOOD[1])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, 4, [OUT_INK, RAMP_ROOF_SLATE[2], RAMP_KRAFT[3], RAMP_WOOD[1]]


def main() -> int:
    os.makedirs(UI_DIR, exist_ok=True)
    jobs = [
        ("world_map_canvas.png", build_world_map_canvas),
        ("world_map_pin_player.png", build_pin_player),
        ("world_map_hotspot_ring.png", build_hotspot_ring),
        ("world_map_icon_shop.png", build_icon_shop),
        ("world_map_icon_civic.png", build_icon_civic),
        ("world_map_icon_home.png", build_icon_home),
    ]
    for fname, fn in jobs:
        canvas, scale, pal = fn()
        out_path = os.path.join(UI_DIR, fname)
        res = canvas.export(out_path, upscale=scale, palette_hex=pal, run_fringe_purify=False)
        print(
            f"[M4-MAP] {fname}: size={res['size']} block={res['block_scale']}x "
            f"colors={res['uniq_colors']} semi={res['semi_alpha']} pale={res['outer_pale']}"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
