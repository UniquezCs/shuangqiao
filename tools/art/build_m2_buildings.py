#!/usr/bin/env python3
"""
Builds all 15 1990s Jiangnan Town Buildings (`assets/sprites_2d/town/bldg_*.png`) at exact
2x integer dimensions matching `TownLayoutData.TEX_ASPECT`, grounded at bottom edge,
outline-locked (`OUT_INK`), and quantized to <= 32 opaque colors.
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
    RAMP_BAMBOO,
    RAMP_BRICK,
    RAMP_ENAMEL_GREEN,
    RAMP_GLASS,
    RAMP_GRANITE,
    RAMP_IRON,
    RAMP_LEAF,
    RAMP_LIMESTONE,
    RAMP_PLASTER,
    RAMP_ROOF_SLATE,
    RAMP_SIGN_BLUE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_STUCCO,
    RAMP_TIN,
    RAMP_WOOD,
    ROOT_DIR,
    SPEC_CREAM,
    ArtCanvas,
    draw_awning,
    draw_brick_wall,
    draw_jiangnan_roof,
    draw_lattice_window,
    draw_matou_gable,
    draw_plaster_wall,
    draw_signboard,
    draw_wooden_door,
)

TOWN_OUT_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "town")
ARCH_BASE_PAL = [OUT_BLACK, OUT_INK, OUT_SLATE] + RAMP_ROOF_SLATE + RAMP_WOOD + RAMP_GLASS


def _ground_step(c: ArtCanvas, x0: int, x1: int, y_bot: int, ramp: list[str] = RAMP_LIMESTONE) -> None:
    c.rect(x0, y_bot - 2, x1, y_bot, fill=ramp[1], outline=OUT_INK)
    c.hline(x0 + 1, x1 - 1, y_bot - 2, ramp[2])


def build_bldg_apartment_brick() -> tuple[ArtCanvas, list[str]]:
    # 150x135 @ 2x = 300x270
    c = ArtCanvas(150, 135)
    # Main 3-story red brick dorm body
    draw_brick_wall(c, 8, 28, 141, 132, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=7, seed=11)
    # Pitched dark clay tile roof
    draw_jiangnan_roof(c, 7, 142, 6, 30, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Left & right concrete drainage pipes
    c.vline(11, 31, 128, RAMP_TIN[1])
    c.vline(12, 31, 128, RAMP_TIN[2])
    c.vline(137, 31, 128, RAMP_TIN[1])
    c.vline(138, 31, 128, RAMP_TIN[0])
    # 3 floors of windows + recessed center balconies
    for fy in (38, 66):
        draw_lattice_window(c, 20, fy, 42, fy + 16, RAMP_WOOD, RAMP_GLASS, 2, 2)
        draw_lattice_window(c, 107, fy, 129, fy + 16, RAMP_WOOD, RAMP_GLASS, 2, 2)
        # Center balcony with concrete railing & hanging laundry
        c.rect(52, fy + 2, 97, fy + 18, fill=OUT_SLATE, outline=OUT_INK)
        draw_lattice_window(c, 56, fy + 2, 74, fy + 14, RAMP_WOOD, RAMP_GLASS, 2, 2)
        draw_wooden_door(c, 78, fy + 1, 93, fy + 17, RAMP_WOOD, double=False)
        # Balcony rail
        c.rect(50, fy + 12, 99, fy + 20, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
        for rx in range(54, 97, 5):
            c.vline(rx, fy + 14, fy + 19, RAMP_LIMESTONE[0])
        # Laundry hanging on 2nd floor
        if fy == 38:
            c.hline(54, 94, fy + 4, RAMP_TIN[2])
            c.rect(58, fy + 5, 65, fy + 11, fill=RAMP_SIGN_BLUE[2], outline=OUT_INK)
            c.rect(82, fy + 5, 88, fy + 10, fill=RAMP_PLASTER[3], outline=OUT_INK)
    # Ground floor entry & flanking windows
    draw_lattice_window(c, 20, 96, 42, 114, RAMP_WOOD, RAMP_GLASS, 2, 2)
    draw_lattice_window(c, 107, 96, 129, 114, RAMP_WOOD, RAMP_GLASS, 2, 2)
    c.rect(58, 92, 91, 131, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    draw_wooden_door(c, 64, 98, 85, 130, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    _ground_step(c, 6, 143, 133, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_BRICK + RAMP_LIMESTONE + RAMP_TIN + [RAMP_SIGN_BLUE[2], RAMP_PLASTER[3], RAMP_SIGN_GOLD[2]]
    return c, pal


def build_bldg_apartment_stucco() -> tuple[ArtCanvas, list[str]]:
    # 150x135 @ 2x = 300x270
    c = ArtCanvas(150, 135)
    draw_plaster_wall(c, 8, 28, 141, 132, ramp=RAMP_PLASTER, plinth_h=8, plinth_ramp=RAMP_GRANITE, seed=17)
    draw_jiangnan_roof(c, 7, 142, 7, 29, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Horizontal floor belt courses
    for by in (60, 90):
        c.hline(8, 141, by, RAMP_LIMESTONE[1])
        c.hline(8, 141, by + 1, RAMP_LIMESTONE[0])
    # 3 floors of green-trimmed windows & balconies
    for fy in (36, 65):
        draw_lattice_window(c, 19, fy, 43, fy + 16, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
        draw_lattice_window(c, 106, fy, 130, fy + 16, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
        # Center twin windows + flowerpots on balcony ledge
        draw_lattice_window(c, 58, fy, 91, fy + 16, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
        c.rect(54, fy + 13, 95, fy + 20, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
        for bx in range(57, 94, 4):
            c.vline(bx, fy + 14, fy + 19, RAMP_ENAMEL_GREEN[0])
        c.rect(61, fy + 10, 66, fy + 13, fill=RAMP_BRICK[2], outline=OUT_INK)
        c.px(63, fy + 9, RAMP_LEAF[2])
        c.px(64, fy + 9, RAMP_LEAF[3])
    # Ground floor entrance + flanking windows
    draw_lattice_window(c, 19, 96, 43, 114, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    draw_lattice_window(c, 106, 96, 130, 114, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    c.rect(59, 94, 90, 100, fill=RAMP_ROOF_SLATE[2], outline=OUT_INK)  # concrete canopy
    draw_wooden_door(c, 64, 101, 85, 130, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    _ground_step(c, 6, 143, 133, RAMP_GRANITE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE[:3] + [RAMP_LIMESTONE[1], RAMP_LIMESTONE[3]] + RAMP_ENAMEL_GREEN[:3] + [RAMP_BRICK[2], RAMP_LEAF[2], RAMP_LEAF[3], RAMP_SIGN_GOLD[2]]
    return c, pal


def build_bldg_barber_photo() -> tuple[ArtCanvas, list[str]]:
    # 120x94 @ 2x = 240x188
    c = ArtCanvas(120, 94)
    draw_plaster_wall(c, 9, 28, 110, 91, ramp=RAMP_PLASTER, plinth_h=6, plinth_ramp=RAMP_LIMESTONE, seed=21)
    draw_matou_gable(c, 7, 16, 91, -1, steps=2, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    draw_matou_gable(c, 112, 16, 91, +1, steps=2, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    draw_jiangnan_roof(c, 8, 111, 8, 28, ramp=RAMP_ROOF_SLATE, overhang=3, eave_teeth=True)
    # Signboard "理发照相"
    draw_signboard(c, 22, 32, 97, 44, RAMP_SIGN_BLUE[1], RAMP_PLASTER[3], RAMP_SIGN_GOLD[3], glyph_count=4, seed=23)
    # Left rotating red/white/blue barber pole!
    c.rect(14, 52, 19, 76, fill=RAMP_PLASTER[3], outline=OUT_INK)
    for py in range(53, 76):
        band = ((py - 53) // 2) % 3
        col = RAMP_SIGN_RED[2] if band == 0 else (RAMP_PLASTER[3] if band == 1 else RAMP_SIGN_BLUE[2])
        c.hline(15, 18, py, col)
    c.rect(14, 49, 19, 52, fill=RAMP_TIN[2], outline=OUT_INK)
    c.rect(14, 76, 19, 79, fill=RAMP_TIN[2], outline=OUT_INK)
    # Glass shopfront photo display window on right + wooden shop door
    draw_wooden_door(c, 26, 52, 48, 89, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    c.rect(54, 51, 102, 79, fill=RAMP_WOOD[1], outline=OUT_INK)
    draw_lattice_window(c, 56, 53, 100, 77, RAMP_WOOD, RAMP_GLASS, 3, 2)
    # Tiny framed portrait photos displayed inside window
    for px in (61, 74, 87):
        c.rect(px, 60, px + 7, 70, fill=RAMP_PLASTER[3], outline=OUT_INK)
        c.rect(px + 2, 62, px + 5, 67, fill=RAMP_STUCCO[1])
    _ground_step(c, 7, 112, 92, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_LIMESTONE + RAMP_SIGN_BLUE + [RAMP_SIGN_RED[2], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], RAMP_TIN[2], RAMP_STUCCO[1]]
    return c, pal


def build_bldg_bus_station() -> tuple[ArtCanvas, list[str]]:
    # 180x137 @ 2x = 360x274
    c = ArtCanvas(180, 137)
    # Brick civic terminal building
    draw_brick_wall(c, 12, 34, 167, 134, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[1], plinth_h=8, seed=29)
    # Concrete flat parapet + pitched slate roof behind
    draw_jiangnan_roof(c, 14, 165, 10, 32, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    c.rect(10, 30, 169, 36, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    # Rooftop signboard "双桥客运站"
    draw_signboard(c, 42, 24, 137, 36, RAMP_SIGN_BLUE[1], RAMP_SIGN_GOLD[2], RAMP_PLASTER[3], glyph_count=5, seed=31)
    # Round station clock centered above canopy
    c.ellipse(90, 48, 8, 8, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.ellipse(90, 48, 6, 6, fill=RAMP_PLASTER[3], outline=RAMP_GRANITE[0])
    c.vline(90, 44, 48, OUT_INK)
    c.hline(90, 94, 48, OUT_INK)
    # Upper waiting hall windows
    draw_lattice_window(c, 22, 42, 66, 64, RAMP_WOOD, RAMP_GLASS, 4, 2)
    draw_lattice_window(c, 113, 42, 157, 64, RAMP_WOOD, RAMP_GLASS, 4, 2)
    # Wide cantilevered bus shelter overhang canopy across front!
    c.rect(6, 70, 173, 79, fill=RAMP_TIN[1], outline=OUT_INK)
    for x in range(8, 172, 4):
        c.vline(x, 71, 78, RAMP_TIN[2])
    c.hline(6, 173, 79, RAMP_TIN[0])
    # Steel support pillars under canopy
    for px in (14, 52, 127, 165):
        c.rect(px, 80, px + 3, 132, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
        c.vline(px + 1, 80, 132, RAMP_ENAMEL_GREEN[2])
    # Ticket counter window left, waiting bench + route map right, central glass double doors
    draw_lattice_window(c, 22, 86, 46, 110, RAMP_ENAMEL_GREEN, RAMP_GLASS, 2, 2)
    c.rect(20, 111, 48, 115, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    draw_wooden_door(c, 72, 88, 107, 132, RAMP_ENAMEL_GREEN, double=True, step_col=RAMP_LIMESTONE[3])
    # Timetable / Route board on right
    c.rect(134, 86, 159, 114, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.hline(136, 157, 90, RAMP_SIGN_BLUE[2])
    c.hline(136, 157, 95, RAMP_GRANITE[1])
    c.hline(136, 155, 100, RAMP_GRANITE[1])
    c.hline(136, 157, 105, RAMP_SIGN_RED[2])
    _ground_step(c, 8, 171, 135, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_BRICK + RAMP_LIMESTONE + RAMP_GRANITE + RAMP_TIN + RAMP_ENAMEL_GREEN + RAMP_SIGN_BLUE + [RAMP_PLASTER[3], RAMP_SIGN_GOLD[2], RAMP_SIGN_RED[2]]
    return c, pal


def build_bldg_clinic() -> tuple[ArtCanvas, list[str]]:
    # 155x127 @ 2x = 310x254
    c = ArtCanvas(155, 127)
    draw_plaster_wall(c, 10, 32, 144, 124, ramp=RAMP_PLASTER, plinth_h=8, plinth_ramp=RAMP_LIMESTONE, seed=37)
    draw_jiangnan_roof(c, 9, 145, 10, 32, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Central pediment gable with iconic Red Cross emblem!
    c.polygon([(56, 32), (77, 12), (98, 32)], RAMP_PLASTER[3])
    c.line(56, 32, 77, 12, OUT_INK)
    c.line(77, 12, 98, 32, OUT_INK)
    # Red Cross
    c.rect(74, 18, 80, 29, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(71, 21, 83, 26, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(75, 19, 79, 28, fill=RAMP_SIGN_RED[2])
    # Signboard "双桥卫生院"
    draw_signboard(c, 45, 35, 109, 45, RAMP_PLASTER[3], RAMP_ENAMEL_GREEN[1], RAMP_SIGN_RED[2], glyph_count=5, seed=41)
    # Second floor pharmacy/ward windows
    for wx in (20, 52, 86, 118):
        draw_lattice_window(c, wx, 50, wx + 16, 68, RAMP_ENAMEL_GREEN, RAMP_GLASS, 2, 2)
    # Ground floor pharmacy pass-through window + central clinic double doors
    draw_lattice_window(c, 20, 82, 48, 105, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    draw_lattice_window(c, 106, 82, 134, 105, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    c.rect(58, 76, 96, 81, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    draw_wooden_door(c, 63, 82, 91, 122, RAMP_ENAMEL_GREEN, double=True, step_col=RAMP_LIMESTONE[3])
    _ground_step(c, 8, 146, 125, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_LIMESTONE + RAMP_ENAMEL_GREEN + [RAMP_SIGN_RED[2], RAMP_SIGN_GOLD[2]]
    return c, pal


def build_bldg_courtyard_house() -> tuple[ArtCanvas, list[str]]:
    # 138x117 @ 2x = 276x234; classic Jiangnan 白墙黛瓦 courtyard home with 马头墙
    c = ArtCanvas(138, 117)
    draw_plaster_wall(c, 12, 34, 125, 114, ramp=RAMP_PLASTER, plinth_h=10, plinth_ramp=RAMP_GRANITE, seed=43)
    draw_matou_gable(c, 8, 18, 114, -1, steps=3, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    draw_matou_gable(c, 129, 18, 114, +1, steps=3, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    draw_jiangnan_roof(c, 12, 125, 10, 34, ramp=RAMP_ROOF_SLATE, overhang=3, eave_teeth=True)
    # Upper wooden gallery windows
    draw_lattice_window(c, 26, 44, 48, 60, RAMP_WOOD, RAMP_GLASS, 3, 2)
    draw_lattice_window(c, 89, 44, 111, 60, RAMP_WOOD, RAMP_GLASS, 3, 2)
    # Decorative octagonal/circular Jiangnan moon window in center upper wall
    c.ellipse(69, 51, 7, 7, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.ellipse(69, 51, 5, 5, fill=RAMP_GLASS[1])
    c.vline(69, 46, 56, RAMP_WOOD[2])
    c.hline(64, 74, 51, RAMP_WOOD[2])
    # Small pitched door-head gatehouse eave (门楼)
    draw_jiangnan_roof(c, 50, 87, 68, 78, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=True)
    draw_wooden_door(c, 55, 79, 82, 112, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    # Flanking ground lattice windows
    draw_lattice_window(c, 26, 76, 44, 94, RAMP_WOOD, RAMP_GLASS, 2, 2)
    draw_lattice_window(c, 93, 76, 111, 94, RAMP_WOOD, RAMP_GLASS, 2, 2)
    # Red New Year couplets (春联) beside front door
    c.rect(50, 81, 52, 104, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(85, 81, 87, 104, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    _ground_step(c, 10, 127, 115, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE + RAMP_LIMESTONE + [RAMP_SIGN_RED[2], RAMP_SIGN_GOLD[2]]
    return c, pal


def build_bldg_dept_arcade() -> tuple[ArtCanvas, list[str]]:
    # 140x115 @ 2x = 280x230; 1990s 百货大楼 with colonnade arcade
    c = ArtCanvas(140, 115)
    # Warm tiled upper facade
    draw_plaster_wall(c, 8, 22, 131, 112, ramp=RAMP_STUCCO, plinth_h=6, plinth_ramp=RAMP_GRANITE, seed=53)
    draw_jiangnan_roof(c, 7, 132, 6, 22, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Bold marquee signboard "双桥百货"
    draw_signboard(c, 22, 26, 117, 40, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=4, seed=59)
    # 2nd floor large display windows
    for wx in (16, 48, 80, 106):
        w_end = wx + 18 if wx != 48 and wx != 80 else wx + 22
        draw_lattice_window(c, wx, 45, w_end, 63, RAMP_SIGN_BLUE, RAMP_GLASS, 2, 2)
    # Ground-floor colonnade pillars + recessed shopfront arcade
    c.rect(12, 70, 127, 110, fill=OUT_SLATE, outline=OUT_INK)
    # Recessed glass doors & showcase windows inside arcade
    draw_lattice_window(c, 22, 78, 52, 104, RAMP_WOOD, RAMP_GLASS, 3, 2)
    draw_wooden_door(c, 58, 78, 82, 110, RAMP_SIGN_BLUE, double=True)
    draw_lattice_window(c, 88, 78, 118, 104, RAMP_WOOD, RAMP_GLASS, 3, 2)
    # Arcade pillars in foreground
    for px in (10, 42, 94, 125):
        c.rect(px, 68, px + 5, 111, fill=RAMP_PLASTER[2], outline=OUT_INK)
        c.vline(px + 1, 69, 110, RAMP_PLASTER[3])
    # Cornice trim over arcade
    c.rect(6, 66, 133, 71, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    _ground_step(c, 6, 133, 113, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_STUCCO + RAMP_GRANITE + RAMP_LIMESTONE + RAMP_SIGN_RED + RAMP_SIGN_GOLD + [RAMP_SIGN_BLUE[1], RAMP_PLASTER[2], RAMP_PLASTER[3]]
    return c, pal


def build_bldg_factory_gate() -> tuple[ArtCanvas, list[str]]:
    # 215x288 @ 2x = 430x576; tall textile factory compound (纺织厂)
    c = ArtCanvas(215, 288)
    # 1. Rear textile workshop hall + iconic brick smokestack!
    # Tall brick chimney on upper right (x=166..182, y=10..96)
    for y in range(12, 98):
        t = (y - 12) / 86.0
        hw = 5 + int(round(4 * t))
        c.hline(174 - hw, 174 + hw, y, RAMP_BRICK[1 if (y % 4 == 0) else 2])
        c.px(174 - hw + 1, y, RAMP_BRICK[3])
        c.px(174 + hw - 1, y, RAMP_BRICK[0])
    c.rect(167, 10, 181, 14, fill=RAMP_GRANITE[1], outline=OUT_INK)
    # Sawtooth industrial workshop roof & rear hall (x=18..196, y=58..178)
    for tooth in range(3):
        tx0 = 20 + tooth * 58
        c.polygon([(tx0, 88), (tx0 + 38, 56), (tx0 + 58, 88)], RAMP_ROOF_SLATE[1])
        c.polygon([(tx0 + 38, 56), (tx0 + 58, 58), (tx0 + 58, 88)], RAMP_GLASS[2])
        c.line(tx0, 88, tx0 + 38, 56, OUT_INK)
        c.line(tx0 + 38, 56, tx0 + 58, 88, OUT_INK)
    draw_brick_wall(c, 18, 88, 196, 178, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=8, seed=61)
    # High factory clerestory windows
    for wx in range(28, 178, 36):
        draw_lattice_window(c, wx, 100, wx + 24, 126, RAMP_IRON, RAMP_GLASS, 3, 3)

    # 2. Courtyard brick perimeter walls (y=168..284)
    draw_brick_wall(c, 8, 178, 206, 284, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=12, seed=67)
    draw_jiangnan_roof(c, 7, 68, 168, 179, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    draw_jiangnan_roof(c, 146, 207, 168, 179, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    # Guard booth window on left wall
    draw_lattice_window(c, 22, 206, 52, 232, RAMP_IRON, RAMP_GLASS, 2, 2)
    # Painted red factory slogan banner on right wall
    draw_signboard(c, 156, 206, 196, 228, RAMP_SIGN_RED[1], RAMP_PLASTER[3], RAMP_SIGN_GOLD[3], glyph_count=4, seed=71)

    # 3. Grand Monumental Gatehouse Pillars & Archway (x=66..148, y=140..285)
    for px in (66, 132):
        c.rect(px, 148, px + 16, 284, fill=RAMP_PLASTER[2], outline=OUT_INK)
        c.rect(px - 2, 144, px + 18, 151, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
        c.rect(px + 3, 154, px + 13, 164, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    # Overhead factory nameplate arch "双桥纺织厂"
    draw_signboard(c, 64, 152, 150, 170, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=5, seed=73)
    # Red star finial centered at top of gatehouse
    c.rect(104, 138, 110, 144, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.px(107, 136, RAMP_SIGN_RED[2])
    c.px(107, 141, RAMP_SIGN_GOLD[3])
    # Open courtyard passage with wrought-iron double gates folded back
    c.rect(83, 172, 131, 284, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    # Inner courtyard stone paving lines
    for cy in range(184, 284, 14):
        c.hline(84, 130, cy, RAMP_LIMESTONE[0])
    # Wrought-iron gate wings on left & right of opening
    for gx in (84, 118):
        c.rect(gx, 202, gx + 12, 282, fill=OUT_SLATE, outline=OUT_INK)
        for bx in range(gx + 2, gx + 11, 3):
            c.vline(bx, 204, 280, RAMP_IRON[2])
        c.hline(gx + 1, gx + 11, 240, RAMP_IRON[1])
    _ground_step(c, 6, 208, 285, RAMP_GRANITE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_BRICK + RAMP_LIMESTONE + RAMP_GRANITE + RAMP_IRON + RAMP_SIGN_RED + RAMP_SIGN_GOLD + [RAMP_PLASTER[2], RAMP_PLASTER[3]]
    return c, pal


def build_bldg_grocery_shop() -> tuple[ArtCanvas, list[str]]:
    # 125x100 @ 2x = 250x200
    c = ArtCanvas(125, 100)
    draw_plaster_wall(c, 8, 28, 116, 97, ramp=RAMP_PLASTER, plinth_h=6, plinth_ramp=RAMP_LIMESTONE, seed=79)
    draw_jiangnan_roof(c, 7, 117, 7, 28, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Signboard "副食百货"
    draw_signboard(c, 26, 31, 98, 42, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_PLASTER[3], glyph_count=4, seed=83)
    # Striped red & cream shop awning
    draw_awning(c, 11, 45, 113, 55, RAMP_SIGN_RED[2], RAMP_PLASTER[3], RAMP_SIGN_RED[0], stripe_w=4)
    # Wide display shelf window left + wooden shop door right
    c.rect(16, 60, 62, 84, fill=RAMP_WOOD[1], outline=OUT_INK)
    draw_lattice_window(c, 18, 62, 60, 82, RAMP_WOOD, RAMP_GLASS, 3, 2)
    # Colorful jars & snacks on counter ledge
    for jx, col in [(22, RAMP_SIGN_RED[2]), (29, RAMP_SIGN_GOLD[2]), (36, RAMP_ENAMEL_GREEN[2]), (45, RAMP_SIGN_GOLD[3])]:
        c.rect(jx, 75, jx + 4, 81, fill=col, outline=OUT_INK)
    draw_wooden_door(c, 72, 60, 104, 95, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    _ground_step(c, 6, 118, 98, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_LIMESTONE + RAMP_SIGN_RED + [RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], RAMP_ENAMEL_GREEN[2]]
    return c, pal


def build_bldg_lottery_kiosk() -> tuple[ArtCanvas, list[str]]:
    # 105x79 @ 2x = 210x158
    c = ArtCanvas(105, 79)
    # Octagonal/hexagonal timber & enamel street kiosk
    c.rect(14, 24, 90, 76, fill=RAMP_WOOD[1], outline=OUT_INK)
    draw_plaster_wall(c, 16, 25, 88, 58, ramp=RAMP_PLASTER, plinth_h=0, seed=89)
    # Lower wood wainscot paneling
    c.rect(14, 58, 90, 76, fill=RAMP_WOOD[2], outline=OUT_INK)
    for vx in range(20, 88, 8):
        c.vline(vx, 60, 74, RAMP_WOOD[0])
    # Upturned Jiangnan pavilion roof
    draw_jiangnan_roof(c, 10, 94, 5, 24, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True, ridge_trim=RAMP_SIGN_GOLD[2])
    # Crimson banner "彩票"
    draw_signboard(c, 28, 25, 76, 35, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=2, seed=97)
    # Service counter window + counter shelf
    draw_lattice_window(c, 26, 37, 78, 56, RAMP_SIGN_RED, RAMP_GLASS, 3, 1)
    c.rect(22, 56, 82, 60, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    # Lucky red pennant hanging on right post
    c.rect(82, 37, 87, 52, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    _ground_step(c, 10, 94, 77, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_LIMESTONE + RAMP_SIGN_RED + RAMP_SIGN_GOLD
    return c, pal


def build_bldg_noodle_shop() -> tuple[ArtCanvas, list[str]]:
    # 125x100 @ 2x = 250x200
    c = ArtCanvas(125, 100)
    draw_plaster_wall(c, 8, 28, 116, 97, ramp=RAMP_PLASTER, plinth_h=6, plinth_ramp=RAMP_GRANITE, seed=101)
    draw_jiangnan_roof(c, 7, 117, 7, 28, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Traditional dark timber plaque "老面馆" with gold lettering
    draw_signboard(c, 32, 30, 92, 41, RAMP_WOOD[0], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=3, seed=103)
    # Warm indigo/cream striped awning
    draw_awning(c, 11, 44, 113, 53, RAMP_SIGN_BLUE[1], RAMP_PLASTER[3], RAMP_SIGN_BLUE[0], stripe_w=4)
    # Twin glowing red paper lanterns hanging under eaves!
    for lx in (17, 107):
        c.vline(lx, 54, 57, OUT_INK)
        c.ellipse(lx, 61, 4, 4, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
        c.px(lx - 1, 60, RAMP_SIGN_GOLD[3])
        c.px(lx, 65, RAMP_SIGN_GOLD[2])
    # Open noodle-boiling counter window on left + folding wooden doors on right
    c.rect(24, 59, 64, 83, fill=OUT_SLATE, outline=OUT_INK)
    c.rect(26, 61, 62, 77, fill=RAMP_GLASS[1])
    # Steaming noodle cauldron & bowls on stove counter
    c.rect(30, 74, 46, 82, fill=RAMP_BRICK[2], outline=OUT_INK)
    c.rect(33, 69, 43, 74, fill=RAMP_TIN[2], outline=OUT_INK)
    for sx, sy in [(36, 65), (39, 63), (41, 66)]:
        c.px(sx, sy, RAMP_PLASTER[3])
    c.rect(22, 82, 66, 86, fill=RAMP_WOOD[2], outline=OUT_INK)
    draw_wooden_door(c, 72, 59, 100, 95, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    _ground_step(c, 6, 118, 98, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE + RAMP_LIMESTONE + RAMP_SIGN_BLUE + [RAMP_SIGN_RED[2], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], RAMP_BRICK[2], RAMP_TIN[2]]
    return c, pal


def build_bldg_post_office() -> tuple[ArtCanvas, list[str]]:
    # 135x105 @ 2x = 270x210; classic 1990s China Post emerald-green & cream
    c = ArtCanvas(135, 105)
    draw_plaster_wall(c, 8, 28, 126, 102, ramp=RAMP_PLASTER, plinth_h=8, plinth_ramp=RAMP_GRANITE, seed=107)
    draw_jiangnan_roof(c, 7, 127, 7, 28, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Iconic emerald-green China Post fascia band + signboard "双桥邮政"
    c.rect(8, 30, 126, 44, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    draw_signboard(c, 36, 32, 98, 42, RAMP_ENAMEL_GREEN[2], RAMP_PLASTER[3], RAMP_PLASTER[3], glyph_count=4, seed=109)
    # Postal envelope emblem on left
    c.rect(14, 34, 24, 40, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.line(15, 35, 19, 38, RAMP_ENAMEL_GREEN[0])
    c.line(23, 35, 19, 38, RAMP_ENAMEL_GREEN[0])
    # Green-trimmed windows + central double postal entrance
    draw_lattice_window(c, 16, 54, 42, 76, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    draw_lattice_window(c, 92, 54, 118, 76, RAMP_ENAMEL_GREEN, RAMP_GLASS, 3, 2)
    c.rect(50, 50, 84, 55, fill=RAMP_ENAMEL_GREEN[2], outline=OUT_INK)
    draw_wooden_door(c, 54, 56, 80, 100, RAMP_ENAMEL_GREEN, double=True, step_col=RAMP_LIMESTONE[3])
    # Built-in wall mail drop slot on right of door
    c.rect(84, 78, 89, 88, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    c.hline(85, 88, 81, OUT_INK)
    _ground_step(c, 6, 128, 103, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE + RAMP_LIMESTONE + RAMP_ENAMEL_GREEN + [RAMP_SIGN_GOLD[2]]
    return c, pal


def build_bldg_school() -> tuple[ArtCanvas, list[str]]:
    # 250x279 @ 2x = 500x558; tall township primary school compound (双桥中心小学)
    c = ArtCanvas(250, 279)
    # 1. Rear 2-story classroom block (x=18..231, y=38..178)
    draw_plaster_wall(c, 18, 42, 231, 178, ramp=RAMP_PLASTER, plinth_h=8, plinth_ramp=RAMP_BRICK, seed=113)
    draw_jiangnan_roof(c, 16, 233, 16, 42, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Central clock pediment & flagpole!
    c.polygon([(102, 42), (125, 10), (148, 42)], RAMP_PLASTER[3])
    c.line(102, 42, 125, 10, OUT_INK)
    c.line(125, 10, 148, 42, OUT_INK)
    c.ellipse(125, 29, 7, 7, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.vline(125, 25, 29, OUT_INK)
    c.hline(125, 129, 29, OUT_INK)
    # Flagpole & red flag on front courtyard left
    c.vline(60, 96, 184, RAMP_TIN[2])
    c.vline(61, 96, 184, RAMP_TIN[1])
    c.rect(62, 97, 78, 108, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.px(65, 100, RAMP_SIGN_GOLD[3])
    # Two rows of bright classroom windows
    for fy in (54, 100):
        for wx in (28, 62, 108, 152, 186):
            draw_lattice_window(c, wx, fy, wx + 28, fy + 26, RAMP_SIGN_BLUE, RAMP_GLASS, 3, 2)

    # 2. Front brick courtyard wall + twin school gate pillars (y=178..276)
    draw_brick_wall(c, 8, 182, 241, 276, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=10, seed=127)
    draw_jiangnan_roof(c, 6, 86, 170, 182, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    draw_jiangnan_roof(c, 163, 243, 170, 182, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    # Red school motto plaques flanking gate
    draw_signboard(c, 22, 198, 72, 222, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=4, seed=131)
    draw_signboard(c, 177, 198, 227, 222, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=4, seed=137)
    # Monumental School Gate Arch & Pillars (x=86..163)
    for px in (86, 149):
        c.rect(px, 148, px + 14, 276, fill=RAMP_PLASTER[2], outline=OUT_INK)
        c.rect(px - 2, 144, px + 16, 150, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
        c.rect(px + 4, 162, px + 10, 232, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    # Overhead banner "双桥中心小学"
    draw_signboard(c, 84, 152, 165, 168, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_PLASTER[3], glyph_count=6, seed=139)
    # Open paved gate entry with iron school gates
    c.rect(101, 169, 148, 276, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    for cy in range(182, 276, 14):
        c.hline(102, 147, cy, RAMP_LIMESTONE[0])
    for gx in (102, 136):
        c.rect(gx, 206, gx + 11, 274, fill=RAMP_SIGN_BLUE[0], outline=OUT_INK)
        for bx in range(gx + 2, gx + 10, 3):
            c.vline(bx, 208, 272, RAMP_TIN[2])
    _ground_step(c, 6, 243, 277, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_BRICK + RAMP_LIMESTONE + RAMP_SIGN_RED + RAMP_SIGN_GOLD + [RAMP_SIGN_BLUE[0], RAMP_SIGN_BLUE[1], RAMP_TIN[1], RAMP_TIN[2]]
    return c, pal


def build_bldg_supply_coop() -> tuple[ArtCanvas, list[str]]:
    # 160x115 @ 2x = 320x230; flagship 双桥镇供销社
    c = ArtCanvas(160, 115)
    draw_plaster_wall(c, 8, 30, 151, 112, ramp=RAMP_PLASTER, plinth_h=8, plinth_ramp=RAMP_GRANITE, seed=149)
    draw_jiangnan_roof(c, 7, 152, 7, 30, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Prominent stepped central pediment + crimson/gold signboard "双桥镇供销社"
    c.rect(42, 20, 117, 38, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.rect(40, 17, 119, 21, fill=RAMP_ROOF_SLATE[2], outline=OUT_INK)
    draw_signboard(c, 45, 23, 114, 36, RAMP_SIGN_RED[1], RAMP_SIGN_GOLD[2], RAMP_SIGN_GOLD[3], glyph_count=6, seed=151)
    # Twin side windows flanking pediment
    draw_lattice_window(c, 16, 36, 36, 52, RAMP_WOOD, RAMP_GLASS, 2, 2)
    draw_lattice_window(c, 123, 36, 143, 52, RAMP_WOOD, RAMP_GLASS, 2, 2)
    # Broad ground-floor shopfront wooden shutter bays + wide entrance
    draw_awning(c, 12, 56, 147, 65, RAMP_ENAMEL_GREEN[2], RAMP_PLASTER[3], RAMP_ENAMEL_GREEN[0], stripe_w=5)
    draw_lattice_window(c, 16, 70, 52, 95, RAMP_WOOD, RAMP_GLASS, 3, 2)
    draw_wooden_door(c, 60, 69, 99, 110, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    draw_lattice_window(c, 107, 70, 143, 95, RAMP_WOOD, RAMP_GLASS, 3, 2)
    _ground_step(c, 6, 153, 113, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE + RAMP_LIMESTONE + RAMP_SIGN_RED + RAMP_SIGN_GOLD + [RAMP_ENAMEL_GREEN[0], RAMP_ENAMEL_GREEN[2]]
    return c, pal


def build_bldg_town_gov() -> tuple[ArtCanvas, list[str]]:
    # 220x280 @ 2x = 440x560; dignified Town Government compound (双桥镇人民政府)
    c = ArtCanvas(220, 280)
    # 1. Rear grand 2-story administrative hall (x=18..201, y=40..180)
    draw_plaster_wall(c, 18, 44, 201, 180, ramp=RAMP_PLASTER, plinth_h=10, plinth_ramp=RAMP_GRANITE, seed=157)
    draw_jiangnan_roof(c, 16, 203, 16, 44, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    # Central classical gable with red star emblem
    c.polygon([(82, 44), (110, 10), (138, 44)], RAMP_PLASTER[3])
    c.line(82, 44, 110, 10, OUT_INK)
    c.line(110, 10, 138, 44, OUT_INK)
    c.ellipse(110, 28, 7, 7, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.px(110, 28, RAMP_SIGN_GOLD[3])
    c.px(109, 28, RAMP_SIGN_GOLD[3])
    c.px(111, 28, RAMP_SIGN_GOLD[3])
    c.px(110, 27, RAMP_SIGN_GOLD[3])
    c.px(110, 29, RAMP_SIGN_GOLD[3])
    # Classical fluted columns & tall windows across rear hall
    for cx in (72, 144):
        c.rect(cx, 46, cx + 6, 172, fill=RAMP_PLASTER[3], outline=OUT_INK)
    for fy in (54, 100):
        for wx in (28, 86, 114, 164):
            w_end = wx + 22 if wx in (86, 114) else wx + 28
            draw_lattice_window(c, wx, fy, w_end, fy + 28, RAMP_WOOD, RAMP_GLASS, 2, 2)

    # 2. Front whitewashed courtyard wall with dark tile coping (y=180..277)
    draw_plaster_wall(c, 8, 184, 211, 277, ramp=RAMP_PLASTER, plinth_h=12, plinth_ramp=RAMP_GRANITE, seed=163)
    draw_jiangnan_roof(c, 6, 76, 174, 185, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    draw_jiangnan_roof(c, 143, 213, 174, 185, ramp=RAMP_ROOF_SLATE, overhang=2, eave_teeth=False)
    # Circular garden lattice cutouts in wall
    for cx in (42, 177):
        c.ellipse(cx, 224, 10, 10, fill=RAMP_ROOF_SLATE[1], outline=OUT_INK)
        c.ellipse(cx, 224, 7, 7, fill=RAMP_GLASS[0])
        c.vline(cx, 217, 231, RAMP_LIMESTONE[2])
        c.hline(cx - 7, cx + 7, 224, RAMP_LIMESTONE[2])

    # 3. Formal Gatehouse Pillars & Plaque "镇人民政府" (x=74..145)
    for px in (74, 131):
        c.rect(px, 152, px + 14, 277, fill=RAMP_GRANITE[2], outline=OUT_INK)
        c.rect(px - 2, 148, px + 16, 154, fill=RAMP_LIMESTONE[3], outline=OUT_INK)
        # Vertical white & gold government plaque on left pillar
        if px == 74:
            c.rect(px + 3, 176, px + 11, 236, fill=RAMP_PLASTER[3], outline=OUT_INK)
            for ty in range(182, 230, 8):
                c.hline(px + 5, px + 9, ty, RAMP_SIGN_RED[2])
    draw_jiangnan_roof(c, 70, 149, 136, 152, ramp=RAMP_ROOF_SLATE, overhang=3, eave_teeth=True)
    # Open ceremonial gateway
    c.rect(89, 154, 130, 277, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    for cy in range(168, 277, 14):
        c.hline(90, 129, cy, RAMP_LIMESTONE[0])
    for gx in (90, 118):
        c.rect(gx, 206, gx + 11, 275, fill=OUT_SLATE, outline=OUT_INK)
        for bx in range(gx + 2, gx + 10, 3):
            c.vline(bx, 208, 273, RAMP_SIGN_GOLD[2])
    _ground_step(c, 6, 213, 278, RAMP_LIMESTONE)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = ARCH_BASE_PAL + RAMP_PLASTER + RAMP_GRANITE + RAMP_LIMESTONE + RAMP_SIGN_RED + RAMP_SIGN_GOLD
    return c, pal


def _used_palette(c: ArtCanvas) -> list[str]:
    fg = c.buf[:, :, 3] > 0
    uniq = c.buf[:, :, :3][fg]
    # Preserve order/determinism via unique rows
    seen: list[str] = []
    seen_set: set[str] = set()
    for r, g, b in uniq.tolist():
        hx = f"#{r:02X}{g:02X}{b:02X}"
        if hx not in seen_set:
            seen_set.add(hx)
            seen.append(hx)
    return seen


def build_all() -> list[dict]:
    specs = [
        ("bldg_apartment_brick.png", build_bldg_apartment_brick),
        ("bldg_apartment_stucco.png", build_bldg_apartment_stucco),
        ("bldg_barber_photo.png", build_bldg_barber_photo),
        ("bldg_bus_station.png", build_bldg_bus_station),
        ("bldg_clinic.png", build_bldg_clinic),
        ("bldg_courtyard_house.png", build_bldg_courtyard_house),
        ("bldg_dept_arcade.png", build_bldg_dept_arcade),
        ("bldg_factory_gate.png", build_bldg_factory_gate),
        ("bldg_grocery_shop.png", build_bldg_grocery_shop),
        ("bldg_lottery_kiosk.png", build_bldg_lottery_kiosk),
        ("bldg_noodle_shop.png", build_bldg_noodle_shop),
        ("bldg_post_office.png", build_bldg_post_office),
        ("bldg_school.png", build_bldg_school),
        ("bldg_supply_coop.png", build_bldg_supply_coop),
        ("bldg_town_gov.png", build_bldg_town_gov),
    ]
    results = []
    for fname, fn in specs:
        canvas, _pal_hint = fn()
        pal = _used_palette(canvas)
        out_path = os.path.join(TOWN_OUT_DIR, fname)
        info = canvas.export(out_path, upscale=2, palette_hex=pal, run_fringe_purify=False)
        results.append(info)
    return results


if __name__ == "__main__":
    res = build_all()
    for r in res:
        print(f"{os.path.basename(r['path']):28s} {r['size']} b={r['block_scale']}x c={r['uniq_colors']:2d} pale={r['outer_pale']} ok={r['ok']}")
    print(f"Total buildings generated: {len(res)}")
