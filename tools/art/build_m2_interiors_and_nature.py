#!/usr/bin/env python3
"""
Builds 8 Indoor Furniture (`house/furn_*.png`), 9 Yard Structures (`yard/yard_*.png`),
8 Mountain Props (`mountain/mtn_*.png`), and `town/prop_stone_bridge.png` (162x330)
at exact 2x integer scale, outline-locked (`OUT_INK`), `<= 32` opaque colors,
`semi_alpha == 0`, and `outer_pale == 0`.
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
    RAMP_FLOOR_WOOD,
    RAMP_GINKGO,
    RAMP_GLASS,
    RAMP_GRANITE,
    RAMP_IRON,
    RAMP_LEAF,
    RAMP_LIMESTONE,
    RAMP_MAPLE,
    RAMP_MEADOW,
    RAMP_PLASTER,
    RAMP_ROOF_SLATE,
    RAMP_SIGN_BLUE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_TIN,
    RAMP_WATER,
    RAMP_WOOD,
    ROOT_DIR,
    SPEC_CREAM,
    ArtCanvas,
    draw_brick_wall,
    draw_canopy_clusters,
    draw_jiangnan_roof,
    draw_lattice_window,
    draw_matou_gable,
    draw_plaster_wall,
    draw_tree_trunk,
    draw_wooden_door,
    hash2d,
)

HOUSE_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "house")
YARD_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "yard")
MTN_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "mountain")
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
# 8 Indoor Furniture (`house/furn_*.png` @ 2x)
# ---------------------------------------------------------------------------
def build_furn_baxian_table() -> ArtCanvas:
    # 79x89 @ 2x = 158x178; square traditional Jiangnan 八仙桌 + 2 stools + teapot
    c = ArtCanvas(79, 89)
    # Left & right square wooden stools peeking beside table
    for sx0 in (4, 65):
        c.rect(sx0, 56, sx0 + 9, 63, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.rect(sx0 + 1, 64, sx0 + 3, 84, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.rect(sx0 + 6, 64, sx0 + 8, 84, fill=RAMP_WOOD[0], outline=OUT_INK)
    # Four sturdy carved table legs (y=46..87)
    for lx in (16, 58):
        c.rect(lx, 46, lx + 4, 87, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.vline(lx + 1, 47, 86, RAMP_WOOD[2])
    # Stretcher crossbars
    c.rect(20, 68, 58, 72, fill=RAMP_WOOD[0], outline=OUT_INK)
    # Table apron with carved auspicious fretwork
    c.rect(14, 42, 64, 52, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.hline(16, 62, 46, RAMP_WOOD[0])
    # Tabletop perspective surface (y=18..43)
    c.rect(12, 18, 66, 42, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(15, 21, 63, 39, fill=RAMP_WOOD[3], outline=RAMP_WOOD[1])
    for x in range(18, 61, 8):
        c.vline(x, 22, 38, RAMP_WOOD[2])
    # Front lip thickness
    c.rect(12, 40, 66, 44, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Blue-and-white porcelain teapot & 2 teacups on top
    c.shaded_ellipse(36, 29, 5, 4, RAMP_PLASTER)
    c.hline(32, 40, 29, RAMP_BLUE_RETRO[2])
    c.rect(34, 24, 38, 26, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.px(42, 29, RAMP_BLUE_RETRO[1])
    for cx in (46, 52):
        c.rect(cx, 31, cx + 3, 34, fill=RAMP_PLASTER[3], outline=OUT_INK)
        c.px(cx + 1, 32, RAMP_BLUE_RETRO[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_brick_hearth() -> ArtCanvas:
    # 123x150 @ 2x = 246x300; traditional Jiangnan brick firewood灶台 with iron wok & chimney
    c = ArtCanvas(123, 150)
    # Tall plastered chimney flue rising behind stove (x=76..106, y=4..68)
    draw_plaster_wall(c, 78, 6, 105, 72, ramp=RAMP_PLASTER, plinth_h=0, seed=13)
    c.rect(75, 4, 108, 10, fill=RAMP_BRICK[1], outline=OUT_INK)
    # Smoke soot band near stove junction
    c.rect(82, 54, 101, 70, fill=RAMP_GRANITE[0])
    # Main brick & plaster stove body (x=12..112, y=64..148)
    draw_brick_wall(c, 12, 72, 112, 148, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=8, seed=19)
    # Whitewashed upper apron rim
    c.rect(10, 64, 114, 74, fill=RAMP_PLASTER[2], outline=OUT_INK)
    c.hline(11, 113, 65, RAMP_PLASTER[3])
    # Cast-iron wok ring & wooden wok lid on left burner + smaller pot on right
    c.ellipse(42, 64, 20, 8, fill=RAMP_IRON[0], outline=OUT_INK)
    c.ellipse(42, 62, 17, 6, fill=RAMP_WOOD[2], outline=OUT_INK)  # wooden wok lid
    c.rect(39, 55, 45, 59, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Rising steam wisps
    for sx, sy in [(34, 48), (48, 46), (52, 42)]:
        c.px(sx, sy, RAMP_PLASTER[3])
    # Right side kettle
    c.shaded_ellipse(84, 62, 7, 5, RAMP_TIN)
    c.rect(80, 55, 88, 57, fill=RAMP_IRON[0], outline=OUT_INK)
    # Firebox arched openings with glowing embers at front!
    for fx in (42, 84):
        c.rect(fx - 12, 104, fx + 12, 134, fill=OUT_INK, outline=RAMP_BRICK[0])
        c.ellipse(fx, 106, 12, 6, fill=OUT_INK)
        # Warm glowing firewood embers inside
        c.rect(fx - 7, 122, fx + 7, 131, fill=RAMP_SIGN_RED[2])
        c.rect(fx - 4, 124, fx + 4, 130, fill=RAMP_SIGN_GOLD[3])
        c.hline(fx - 13, fx + 13, 135, RAMP_LIMESTONE[2])
    # Stacked split firewood logs tucked in lower niche
    for lx in range(18, 30, 4):
        c.ellipse(lx, 140, 2, 2, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_ledger_sideboard() -> ArtCanvas:
    # 76x58 @ 2x = 152x116; wooden shop/home sideboard with abacus & ceramic jar
    c = ArtCanvas(76, 58)
    c.rect(8, 16, 67, 56, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Top surface
    c.rect(6, 12, 69, 19, fill=RAMP_WOOD[3], outline=OUT_INK)
    c.hline(7, 68, 18, RAMP_WOOD[1])
    # Twin upper drawers with brass pulls
    for dx0 in (11, 39):
        c.rect(dx0, 22, dx0 + 25, 30, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.hline(dx0 + 10, dx0 + 15, 26, RAMP_SIGN_GOLD[2])
    # Twin lower cabinet doors
    for dx0 in (11, 39):
        c.rect(dx0, 33, dx0 + 25, 51, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.rect(dx0 + 3, 36, dx0 + 22, 48, fill=RAMP_WOOD[1], outline=RAMP_WOOD[0])
        c.px(dx0 + 22 if dx0 == 11 else dx0 + 3, 42, RAMP_SIGN_GOLD[3])
    # Short carved feet
    c.rect(10, 53, 16, 56, fill=RAMP_WOOD[0], outline=OUT_INK)
    c.rect(59, 53, 65, 56, fill=RAMP_WOOD[0], outline=OUT_INK)
    # Abacus + ledger book + small porcelain vase on top
    c.rect(14, 6, 30, 12, fill=RAMP_WOOD[0], outline=OUT_INK)
    for bx in range(17, 29, 3):
        c.vline(bx, 7, 11, RAMP_WOOD[3])
    c.rect(36, 8, 50, 12, fill=RAMP_BLUE_RETRO[2], outline=OUT_INK)
    c.rect(55, 5, 62, 12, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.px(58, 3, RAMP_LEAF[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_study_desk() -> ArtCanvas:
    # 103x93 @ 2x = 206x186; wooden student desk + stool + desk lamp + stack of books
    c = ArtCanvas(103, 93)
    # Desk body + kneehole + right drawer pedestal
    c.rect(10, 36, 92, 86, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Recessed kneehole shadow on left-center
    c.rect(14, 52, 58, 86, fill=OUT_SLATE, outline=OUT_INK)
    # Legs framing kneehole
    c.rect(10, 44, 15, 89, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(57, 44, 62, 89, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(87, 44, 92, 89, fill=RAMP_WOOD[2], outline=OUT_INK)
    # Right pedestal 3 drawers
    for dy in (48, 60, 72):
        c.rect(62, dy, 87, dy + 10, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.hline(72, 77, dy + 5, RAMP_SIGN_GOLD[2])
    # Center pencil drawer
    c.rect(16, 46, 56, 54, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(34, 38, 50, RAMP_SIGN_GOLD[2])
    # Desktop surface
    c.rect(8, 30, 94, 45, fill=RAMP_WOOD[3], outline=OUT_INK)
    c.rect(8, 41, 94, 45, fill=RAMP_WOOD[2], outline=OUT_INK)
    # Green enamel student desk lamp on left
    c.rect(16, 28, 26, 32, fill=RAMP_ENAMEL_GREEN[1], outline=OUT_INK)
    c.line(21, 28, 24, 15, RAMP_TIN[2])
    c.polygon([(18, 16), (25, 11), (31, 16)], RAMP_ENAMEL_GREEN[2])
    c.hline(20, 29, 17, RAMP_SIGN_GOLD[3])
    # Open notebook & stacked textbooks on right
    c.rect(42, 28, 62, 36, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.vline(52, 29, 35, RAMP_GRANITE[1])
    c.rect(70, 20, 86, 26, fill=RAMP_BLUE_RETRO[2], outline=OUT_INK)
    c.rect(72, 26, 88, 32, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    # Wooden stool tucked in front
    c.rect(28, 68, 48, 74, fill=RAMP_WOOD[3], outline=OUT_INK)
    c.rect(30, 74, 34, 91, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(42, 74, 46, 91, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_wardrobe() -> ArtCanvas:
    # 73x114 @ 2x = 146x228; tall vintage 1990s camphor-wood wardrobe (樟木衣柜)
    c = ArtCanvas(73, 114)
    # Crown cornice
    c.rect(6, 6, 66, 13, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(7, 65, 7, RAMP_WOOD[3])
    # Main cabinet body
    c.rect(8, 13, 64, 108, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Twin tall doors with recessed panels & oval mirror on left door!
    for dx0 in (11, 37):
        c.rect(dx0, 17, dx0 + 23, 86, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.rect(dx0 + 3, 21, dx0 + 20, 82, fill=RAMP_WOOD[1], outline=RAMP_WOOD[0])
    # Oval mirror on left door
    c.ellipse(22, 42, 6, 12, fill=RAMP_GLASS[2], outline=OUT_INK)
    c.line(19, 35, 25, 45, RAMP_PLASTER[3])
    # Brass door handles
    c.vline(32, 48, 56, RAMP_SIGN_GOLD[2])
    c.vline(39, 48, 56, RAMP_SIGN_GOLD[2])
    # Bottom wide blanket drawer
    c.rect(11, 89, 60, 103, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.hline(24, 29, 96, RAMP_SIGN_GOLD[2])
    c.hline(42, 47, 96, RAMP_SIGN_GOLD[2])
    # Short carved corner legs
    c.rect(10, 108, 16, 112, fill=RAMP_WOOD[0], outline=OUT_INK)
    c.rect(56, 108, 62, 112, fill=RAMP_WOOD[0], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_washstand() -> ArtCanvas:
    # 48x59 @ 2x = 96x118; traditional enamel-basin wooden washstand + towel bar
    c = ArtCanvas(48, 59)
    # High back towel rack posts
    c.rect(9, 6, 13, 57, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(34, 6, 38, 57, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Top towel bar & striped cotton towel hanging
    c.rect(9, 9, 38, 12, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(15, 11, 32, 26, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.hline(16, 31, 22, RAMP_SIGN_BLUE[2])
    c.hline(16, 31, 24, RAMP_SIGN_RED[2])
    # Basin ring shelf & lower soap shelf
    c.rect(7, 29, 40, 34, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(11, 46, 36, 50, fill=RAMP_WOOD[1], outline=OUT_INK)
    # Red/white 1990s enamel washbasin sitting on top ring!
    c.ellipse(23, 29, 13, 5, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.ellipse(23, 28, 11, 3, fill=RAMP_WATER[2], outline=RAMP_SIGN_RED[2])
    c.rect(13, 30, 33, 34, fill=RAMP_PLASTER[2], outline=OUT_INK)
    c.hline(15, 31, 32, RAMP_SIGN_RED[2])
    # Brass thermos / mug on lower shelf
    c.rect(18, 37, 24, 46, fill=RAMP_TIN[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_wood_screen() -> ArtCanvas:
    # 88x89 @ 2x = 176x178; 4-panel folding Jiangnan wooden lattice partition screen
    c = ArtCanvas(88, 89)
    panels = [(6, 24), (25, 43), (44, 62), (63, 81)]
    for idx, (x0, x1) in enumerate(panels):
        y_off = 2 if (idx % 2 == 1) else 0
        # Outer frame
        c.rect(x0, 6 + y_off, x1, 83 + y_off, fill=RAMP_WOOD[1], outline=OUT_INK)
        # Feet
        c.rect(x0 + 1, 83 + y_off, x0 + 4, 87, fill=RAMP_WOOD[0], outline=OUT_INK)
        c.rect(x1 - 4, 83 + y_off, x1 - 1, 87, fill=RAMP_WOOD[0], outline=OUT_INK)
        # Upper rice-paper / silk landscape panel
        c.rect(x0 + 3, 10 + y_off, x1 - 3, 56 + y_off, fill=RAMP_CREAM_FOOD[3], outline=OUT_INK)
        # Subtle ink-wash mountain/bamboo motif on silk
        for my in range(38 + y_off, 55 + y_off):
            c.hline(x0 + 4, x1 - 4, my, RAMP_LIMESTONE[2] if my > 46 + y_off else RAMP_LIMESTONE[3])
        c.vline(x0 + 7, 18 + y_off, 50 + y_off, RAMP_LEAF[1])
        c.px(x0 + 9, 24 + y_off, RAMP_LEAF[2])
        # Lower carved wooden wainscot
        c.rect(x0 + 3, 59 + y_off, x1 - 3, 79 + y_off, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.rect(x0 + 5, 62 + y_off, x1 - 5, 76 + y_off, fill=RAMP_WOOD[1], outline=RAMP_WOOD[0])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_furn_wooden_bed() -> ArtCanvas:
    # 125x171 @ 2x = 250x342; cozy Jiangnan wooden poster bed with floral quilt & pillow
    c = ArtCanvas(125, 171)
    # Tall carved headboard (x=12..112, y=12..60)
    c.rect(12, 16, 112, 58, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(10, 10, 18, 168, fill=RAMP_WOOD[2], outline=OUT_INK)  # left post
    c.rect(106, 10, 114, 168, fill=RAMP_WOOD[2], outline=OUT_INK)  # right post
    c.rect(18, 14, 106, 22, fill=RAMP_WOOD[3], outline=OUT_INK)
    for px in range(24, 102, 16):
        c.rect(px, 24, px + 11, 48, fill=RAMP_WOOD[2], outline=OUT_INK)
    # Mattress & crisp cream bedsheet
    c.rect(18, 48, 106, 150, fill=RAMP_PLASTER[3], outline=OUT_INK)
    # Twin embroidered pillows at head
    c.rect(24, 52, 58, 70, fill=RAMP_CREAM_FOOD[3], outline=OUT_INK)
    c.rect(66, 52, 100, 70, fill=RAMP_CREAM_FOOD[3], outline=OUT_INK)
    c.hline(26, 56, 61, RAMP_SIGN_RED[2])
    c.hline(68, 98, 61, RAMP_SIGN_RED[2])
    # Warm 1990s crimson-rose quilted blanket folded across lower 2/3 of bed!
    c.rect(18, 76, 106, 148, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(18, 76, 106, 84, fill=RAMP_PLASTER[3], outline=OUT_INK)  # folded sheet cuff
    # Quilt diamond stitching + floral accents
    for qy in range(92, 144, 12):
        for qx in range(26, 102, 16):
            c.px(qx, qy, RAMP_SIGN_GOLD[3])
            c.px(qx + 1, qy, RAMP_SIGN_RED[3])
            c.px(qx, qy + 1, RAMP_SIGN_RED[3])
    # Footboard & side rails
    c.rect(14, 148, 110, 165, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(18, 151, 106, 162, fill=RAMP_WOOD[1], outline=RAMP_WOOD[0])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


# ---------------------------------------------------------------------------
# 9 Yard Structures & Props (`yard/yard_*.png` @ 2x)
# ---------------------------------------------------------------------------
def build_yard_bamboo_fence_h() -> ArtCanvas:
    # 96x82 @ 2x = 192x164; horizontal woven bamboo yard fence spanning full width
    c = ArtCanvas(96, 82)
    # Horizontal bamboo rails across full width (x=1..94 -> 0..95 after outline)
    for ry in (22, 48, 68):
        c.rect(1, ry, 94, ry + 5, fill=RAMP_BAMBOO[1], outline=OUT_INK)
        c.hline(1, 94, ry + 1, RAMP_BAMBOO[2])
    # Vertical bamboo pickets
    for vx in range(3, 93, 9):
        c.rect(vx, 10, vx + 4, 79, fill=RAMP_BAMBOO[2], outline=OUT_INK)
        c.vline(vx + 1, 12, 78, RAMP_BAMBOO[3])
        # Bamboo node rings
        for ny in (18, 36, 56, 72):
            c.hline(vx, vx + 4, ny, RAMP_BAMBOO[0])
        # Pointed cut top
        c.px(vx + 2, 9, RAMP_BAMBOO[3])
    # Sturdy timber anchor posts at ends & center
    for px in (1, 45, 89):
        c.rect(px, 6, px + 5, 80, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.vline(px + 1, 7, 79, RAMP_WOOD[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_bamboo_fence_v() -> ArtCanvas:
    # 32x358 @ 2x = 64x716; vertical bamboo perimeter fence (`semi_alpha == 0`!)
    c = ArtCanvas(32, 358)
    # Double vertical bamboo rail poles running top to bottom
    for px in (9, 17):
        c.rect(px, 1, px + 5, 356, fill=RAMP_BAMBOO[2], outline=OUT_INK)
        c.vline(px + 1, 1, 356, RAMP_BAMBOO[3])
    # Horizontal bamboo cross-ties and fence posts every 28 art px
    for py in range(8, 352, 28):
        c.rect(7, py, 24, py + 5, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.hline(8, 23, py + 1, RAMP_WOOD[2])
        # Vine / lashing knot
        c.rect(13, py - 2, 18, py + 7, fill=RAMP_BAMBOO[0], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_chen_cottage() -> ArtCanvas:
    # 320x270 @ 2x = 640x540; Chen family's iconic Jiangnan farmhouse
    c = ArtCanvas(320, 270)
    # Whitewashed plaster body (x=20..299, y=88..264)
    draw_plaster_wall(c, 20, 88, 299, 264, ramp=RAMP_PLASTER, plinth_h=16, plinth_ramp=RAMP_LIMESTONE, seed=31)
    # Stepped 马头墙 gables on left & right
    draw_matou_gable(c, 12, 42, 264, -1, steps=3, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    draw_matou_gable(c, 307, 42, 264, +1, steps=3, wall_ramp=RAMP_PLASTER, cap_ramp=RAMP_ROOF_SLATE)
    # Broad pitched dark-slate Jiangnan barrel-tile roof
    draw_jiangnan_roof(c, 18, 301, 20, 92, ramp=RAMP_ROOF_SLATE, overhang=8, eave_teeth=True)
    # Brick chimney rising from left roof slope (matches indoor brick hearth!)
    draw_brick_wall(c, 52, 10, 74, 48, ramp=RAMP_BRICK, mortar_col=RAMP_LIMESTONE[0], plinth_h=0, seed=37)
    c.rect(49, 8, 77, 13, fill=RAMP_ROOF_SLATE[1], outline=OUT_INK)
    # Upper wooden loft shutter windows
    for wx in (66, 224):
        draw_lattice_window(c, wx, 108, wx + 28, 128, RAMP_WOOD, RAMP_GLASS, 3, 2)
    # Main ground-floor veranda overhang + wooden porch posts
    draw_jiangnan_roof(c, 32, 287, 146, 162, ramp=RAMP_ROOF_SLATE, overhang=4, eave_teeth=True)
    for px in (40, 122, 194, 276):
        c.rect(px, 162, px + 5, 262, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.vline(px + 1, 163, 261, RAMP_WOOD[2])
    # Center front doorway opening (x=136..184) matching HomeYardLayoutData x=1145..1255!
    draw_wooden_door(c, 136, 174, 184, 262, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    # Lucky red 福 diamond & Spring Festival couplets beside door
    c.rect(128, 182, 133, 240, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(187, 182, 192, 240, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    # Flanking large wooden lattice windows (kitchen left, bedroom right)
    draw_lattice_window(c, 56, 176, 110, 222, RAMP_WOOD, RAMP_GLASS, 4, 3)
    draw_lattice_window(c, 210, 176, 264, 222, RAMP_WOOD, RAMP_GLASS, 4, 3)
    # Dried corn & red chili strings hanging under eaves!
    for cx in (116, 202):
        for dy in range(164, 192, 5):
            c.rect(cx, dy, cx + 3, dy + 3, fill=RAMP_SIGN_GOLD[2] if cx < 160 else RAMP_SIGN_RED[2], outline=OUT_INK)
    # Wide stone front threshold step
    c.rect(14, 262, 305, 268, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    c.hline(15, 304, 263, RAMP_LIMESTONE[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_firewood_stack() -> ArtCanvas:
    # 75x70 @ 2x = 150x140; lean-to timber firewood shelter stacked with logs
    c = ArtCanvas(75, 70)
    # Wooden lean-to frame & dark tile shed roof
    c.rect(10, 24, 15, 67, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(60, 24, 65, 67, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(12, 24, 62, 65, fill=OUT_SLATE)
    draw_jiangnan_roof(c, 8, 66, 8, 24, ramp=RAMP_ROOF_SLATE, overhang=3, eave_teeth=True)
    # Stacked split round firewood ends filling shed
    for row_i, cy in enumerate(range(30, 64, 8)):
        off = 3 if (row_i & 1) else 0
        for cx in range(18 + off, 58, 9):
            c.shaded_ellipse(cx, cy, 4, 4, RAMP_CREAM_FOOD)
            c.ellipse(cx, cy, 4, 4, outline=RAMP_WOOD[0])
            c.px(cx, cy, RAMP_WOOD[1])
    # Axe resting on chopping block in front-right
    c.rect(58, 56, 68, 67, fill=RAMP_CHESTNUT[2], outline=OUT_INK)
    c.hline(59, 67, 57, RAMP_CREAM_FOOD[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_laundry_rack() -> ArtCanvas:
    # 88x70 @ 2x = 176x140; bamboo A-frame drying rack with hung shirts & quilt
    c = ArtCanvas(88, 70)
    # Twin bamboo A-frame legs left & right
    c.line(12, 16, 6, 67, RAMP_BAMBOO[1], thickness=3)
    c.line(12, 16, 18, 67, RAMP_BAMBOO[2], thickness=3)
    c.line(75, 16, 69, 67, RAMP_BAMBOO[1], thickness=3)
    c.line(75, 16, 81, 67, RAMP_BAMBOO[2], thickness=3)
    # Horizontal bamboo crossbar pole
    c.rect(4, 15, 83, 19, fill=RAMP_BAMBOO[2], outline=OUT_INK)
    # Hung indigo work shirt left, floral towel middle, cream shirt right
    c.polygon([(18, 19), (34, 19), (36, 28), (32, 30), (32, 46), (20, 46), (20, 30), (16, 28)], RAMP_BLUE_RETRO[2])
    c.rect(20, 19, 32, 45, fill=RAMP_BLUE_RETRO[2], outline=OUT_INK)
    c.rect(38, 19, 54, 42, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.hline(40, 52, 28, RAMP_SIGN_GOLD[3])
    c.rect(57, 19, 71, 47, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.hline(58, 70, 26, RAMP_PLASTER[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_stone_mill() -> ArtCanvas:
    # 62x55 @ 2x = 124x110; traditional Jiangnan carved granite grain mill (石磨)
    c = ArtCanvas(62, 55)
    # Stone pedestal base
    c.rect(16, 34, 46, 52, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.ellipse(31, 51, 16, 4, fill=RAMP_GRANITE[0], outline=OUT_INK)
    # Wide lower grooved grinding tray with spout
    c.ellipse(31, 32, 23, 10, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    c.ellipse(31, 30, 20, 8, fill=RAMP_LIMESTONE[3], outline=RAMP_GRANITE[0])
    # Upper turning millstone drum
    c.ellipse(31, 22, 16, 8, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.rect(15, 16, 47, 23, fill=RAMP_GRANITE[2])
    c.ellipse(31, 16, 16, 7, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    # Feed hole & wooden turning lever handle
    c.ellipse(31, 15, 4, 2, fill=OUT_INK)
    c.line(43, 18, 56, 12, RAMP_WOOD[2], thickness=2)
    c.vline(55, 6, 14, RAMP_WOOD[1])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_stone_well() -> ArtCanvas:
    # 76x67 @ 2x = 152x134; Jiangnan octagonal stone well with wooden A-frame & bucket
    c = ArtCanvas(76, 67)
    # Stone paved apron ring
    c.ellipse(38, 56, 30, 9, fill=RAMP_LIMESTONE[1], outline=OUT_INK)
    # Masonry well cylinder
    c.rect(20, 34, 56, 56, fill=RAMP_GRANITE[1], outline=OUT_INK)
    for y in range(38, 54, 5):
        c.hline(21, 55, y, RAMP_GRANITE[0])
    for x in range(26, 54, 9):
        c.vline(x, 35, 55, RAMP_GRANITE[0])
    # Well coping rim + deep water interior
    c.ellipse(38, 34, 20, 8, fill=RAMP_LIMESTONE[2], outline=OUT_INK)
    c.ellipse(38, 34, 14, 5, fill=RAMP_WATER[0], outline=OUT_INK)
    # Timber windlass posts & small tiled well roof
    c.rect(17, 14, 21, 38, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(55, 14, 59, 38, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(18, 20, 58, 23, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.vline(38, 22, 32, RAMP_CREAM_FOOD[1])  # rope
    c.rect(34, 28, 42, 34, fill=RAMP_WOOD[3], outline=OUT_INK)  # wooden bucket
    draw_jiangnan_roof(c, 13, 63, 4, 15, ramp=RAMP_ROOF_SLATE, overhang=3, eave_teeth=True)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_tool_shed() -> ArtCanvas:
    # 118x153 @ 2x = 236x306; timber & whitewashed tool shed
    c = ArtCanvas(118, 153)
    draw_plaster_wall(c, 12, 46, 105, 150, ramp=RAMP_PLASTER, plinth_h=10, plinth_ramp=RAMP_BRICK, seed=47)
    draw_jiangnan_roof(c, 10, 107, 16, 48, ramp=RAMP_ROOF_SLATE, overhang=5, eave_teeth=True)
    # Wooden gable truss & double shed doors
    draw_wooden_door(c, 34, 78, 83, 148, RAMP_WOOD, double=True, step_col=RAMP_LIMESTONE[3])
    # Small shuttered loft window
    draw_lattice_window(c, 48, 52, 69, 68, RAMP_WOOD, RAMP_GLASS, 2, 1)
    # Bamboo broom & iron hoe leaning beside shed door
    c.line(18, 86, 24, 148, RAMP_BAMBOO[2], thickness=2)
    c.polygon([(14, 136), (26, 136), (29, 149), (12, 149)], RAMP_AUTUMN_LEAF[2])
    c.line(94, 88, 92, 148, RAMP_WOOD[2], thickness=2)
    c.rect(88, 84, 98, 89, fill=RAMP_IRON[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_yard_water_vat() -> ArtCanvas:
    # 58x71 @ 2x = 116x142; glazed earthenware rainwater vat (大水缸) with wooden lid
    c = ArtCanvas(58, 71)
    # Stone stand blocks underneath
    c.rect(14, 62, 22, 68, fill=RAMP_GRANITE[1], outline=OUT_INK)
    c.rect(36, 62, 44, 68, fill=RAMP_GRANITE[1], outline=OUT_INK)
    # Bulging brown-glazed ceramic vat belly
    c.shaded_ellipse(29, 44, 21, 20, RAMP_CERAMIC)
    # Glaze sheen highlight + incised dragon-band line
    c.hline(11, 47, 38, RAMP_CERAMIC[1])
    c.hline(12, 46, 39, RAMP_CERAMIC[3])
    # Rolled ceramic rim & clear water + half-open wooden lid
    c.ellipse(29, 25, 20, 7, fill=RAMP_CERAMIC[2], outline=OUT_INK)
    c.ellipse(29, 24, 16, 5, fill=RAMP_WATER[1], outline=OUT_INK)
    c.ellipse(24, 23, 12, 4, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(20, 19, 26, 22, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


# ---------------------------------------------------------------------------
# 8 Mountain Assets (`mountain/mtn_*.png` @ 2x)
# ---------------------------------------------------------------------------
def build_mtn_maple_tree() -> ArtCanvas:
    # 125x122 @ 2x = 250x244; fiery autumn red-orange maple tree
    c = ArtCanvas(125, 122)
    draw_tree_trunk(c, 62, 62, 118, 5, 11, RAMP_CHESTNUT, flare_roots=True)
    # Branch forks
    c.line(60, 70, 38, 48, RAMP_CHESTNUT[1], thickness=3)
    c.line(64, 70, 86, 48, RAMP_CHESTNUT[1], thickness=3)
    blobs = [
        (36, 54, 26, 20), (88, 54, 26, 20),
        (62, 60, 30, 20), (42, 38, 24, 19),
        (82, 38, 24, 19), (62, 30, 28, 22),
    ]
    draw_canopy_clusters(c, blobs, RAMP_MAPLE, dither=True)
    # Fallen red leaves at base
    for lx, ly in [(42, 118), (50, 119), (74, 118), (82, 119)]:
        c.px(lx, ly, RAMP_MAPLE[2])
        c.px(lx + 1, ly, RAMP_MAPLE[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_ginkgo_tree() -> ArtCanvas:
    # 120x187 @ 2x = 240x374; tall golden ginkgo tree
    c = ArtCanvas(120, 187)
    draw_tree_trunk(c, 60, 82, 183, 5, 10, RAMP_CHESTNUT, flare_roots=True)
    blobs = [
        (36, 92, 26, 22), (84, 92, 26, 22),
        (60, 96, 28, 22), (38, 66, 26, 24),
        (82, 66, 26, 24), (60, 56, 30, 26),
        (60, 32, 24, 24),
    ]
    draw_canopy_clusters(c, blobs, RAMP_GINKGO, dither=True)
    for lx, ly in [(44, 182), (52, 184), (72, 183), (78, 182)]:
        c.px(lx, ly, RAMP_GINKGO[2])
        c.px(lx + 1, ly, RAMP_GINKGO[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_bamboo_clump() -> ArtCanvas:
    # 90x106 @ 2x = 180x212; graceful clump of emerald Jiangnan bamboo stalks
    c = ArtCanvas(90, 106)
    stalks = [(28, 16, 103, -4), (38, 10, 104, -1), (48, 8, 104, 1), (58, 14, 103, 3), (66, 24, 102, 5)]
    for bx, yt, yb, lean in stalks:
        for y in range(yt, yb + 1):
            t = 1.0 - (y - yt) / float(max(1, yb - yt))
            cx = int(round(bx + lean * t))
            c.hline(cx - 1, cx + 1, y, RAMP_BAMBOO[2])
            c.px(cx - 1, y, RAMP_BAMBOO[3])
            c.px(cx + 1, y, RAMP_BAMBOO[1])
            if (y - yt) % 12 == 0:
                c.hline(cx - 2, cx + 2, y, RAMP_BAMBOO[0])
    # Leaf sprays around top of stalks
    leaf_clusters = [(24, 24, 13, 8), (38, 16, 14, 9), (52, 14, 15, 9), (66, 26, 14, 8), (44, 34, 16, 9)]
    draw_canopy_clusters(c, leaf_clusters, RAMP_LEAF, dither=True)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_moss_boulder() -> ArtCanvas:
    # 88x79 @ 2x = 176x158; weathered mountain boulder draped in autumn moss
    c = ArtCanvas(88, 79)
    c.shaded_ellipse(44, 48, 36, 26, RAMP_GRANITE, dither=True)
    c.shaded_ellipse(34, 36, 22, 18, RAMP_LIMESTONE, dither=True)
    c.shaded_ellipse(58, 52, 20, 16, RAMP_GRANITE, dither=True)
    # Lush green moss cap draped along top-left shoulder
    c.shaded_ellipse(34, 24, 18, 9, RAMP_MEADOW, dither=True)
    c.shaded_ellipse(50, 28, 14, 7, RAMP_LEAF, dither=True)
    # Rock fracture cracks
    c.line(42, 34, 54, 54, RAMP_GRANITE[0], thickness=1)
    c.line(22, 52, 34, 62, RAMP_GRANITE[0], thickness=1)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_timber_bridge() -> ArtCanvas:
    # 120x61 @ 2x = 240x122; mountain brook log & plank footbridge
    c = ArtCanvas(120, 61)
    # Timber stringer beams underneath
    c.rect(4, 38, 115, 48, fill=RAMP_WOOD[0], outline=OUT_INK)
    # Horizontal bridge deck planks
    for px in range(6, 114, 7):
        c.rect(px, 24, px + 5, 42, fill=RAMP_WOOD[2], outline=OUT_INK)
        c.hline(px + 1, px + 4, 25, RAMP_WOOD[3])
    # Top & bottom wooden handrail posts & rails
    for rx in (10, 42, 76, 108):
        c.rect(rx, 8, rx + 4, 26, fill=RAMP_WOOD[1], outline=OUT_INK)
        c.rect(rx, 38, rx + 4, 56, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(6, 10, 113, 14, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.rect(6, 46, 113, 50, fill=RAMP_WOOD[2], outline=OUT_INK)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_trail_sign() -> ArtCanvas:
    # 46x75 @ 2x = 92x150; mountain wooden trail directional signpost
    c = ArtCanvas(46, 75)
    # Vertical weathered timber post
    c.rect(20, 10, 25, 72, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.vline(21, 11, 71, RAMP_WOOD[2])
    # Arrow signboards pointing left & right
    c.polygon([(8, 22), (34, 22), (39, 27), (34, 32), (8, 32)], RAMP_WOOD[3])
    c.hline(12, 31, 27, RAMP_WOOD[0])
    c.polygon([(12, 36), (38, 36), (38, 46), (12, 46), (7, 41)], RAMP_WOOD[2])
    c.hline(14, 34, 41, RAMP_WOOD[0])
    # Small moss tuft at post base
    c.shaded_ellipse(23, 70, 8, 3, RAMP_MEADOW)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def _draw_chestnut_bush_base(c: ArtCanvas) -> None:
    # 80x64 @ 2x = 160x128; shared bush silhouette for full & empty!
    c.rect(36, 48, 43, 61, fill=RAMP_CHESTNUT[1], outline=OUT_INK)
    blobs = [
        (22, 42, 16, 14), (58, 42, 16, 14),
        (40, 44, 22, 15), (28, 28, 16, 15),
        (52, 28, 16, 15), (40, 22, 18, 16),
    ]
    draw_canopy_clusters(c, blobs, RAMP_LEAF, dither=True)


def build_mtn_chestnut_full() -> ArtCanvas:
    c = ArtCanvas(80, 64)
    _draw_chestnut_bush_base(c)
    # Golden-brown spiky chestnut burrs nestled on canopy
    for bx, by in [(24, 28), (40, 20), (54, 30), (32, 40), (48, 42)]:
        c.shaded_ellipse(bx, by, 4, 4, RAMP_AUTUMN_LEAF)
        c.px(bx - 4, by, RAMP_AUTUMN_LEAF[2])
        c.px(bx + 4, by, RAMP_AUTUMN_LEAF[2])
        c.px(bx, by - 4, RAMP_AUTUMN_LEAF[3])
        c.px(bx + 1, by + 1, RAMP_CHESTNUT[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_mtn_chestnut_empty() -> ArtCanvas:
    c = ArtCanvas(80, 64)
    _draw_chestnut_bush_base(c)
    c.apply_outline(OUT_INK, connectivity=4)
    return c


# ---------------------------------------------------------------------------
# Stone Canal Bridge (`town/prop_stone_bridge.png`, 162x330 = 81x165 @ 2x)
# Left rail: x_art=4..21 (x=8..42); Center open deck: x_art=21..60 (x=42..120); Right rail: x_art=60..77 (x=120..154)
# ---------------------------------------------------------------------------
def build_prop_stone_bridge() -> ArtCanvas:
    c = ArtCanvas(81, 165)
    # 1. Open center stone deck (x=16..64, y=6..158) with stepped ramp slabs
    for y in range(6, 159):
        # Slight arched tonal rise toward bridge center (y=82)
        dist_mid = abs(y - 82) / 76.0
        tone = RAMP_LIMESTONE[3] if dist_mid < 0.35 else (RAMP_LIMESTONE[2] if dist_mid < 0.72 else RAMP_LIMESTONE[1])
        c.hline(16, 64, y, tone)
    # Individual dressed stone deck slabs & joints (leaving x=21..60 totally clear & walkable)
    for sy in range(6, 158, 12):
        c.hline(20, 60, sy, RAMP_GRANITE[0])
        c.hline(20, 60, sy + 1, RAMP_LIMESTONE[3])
        # Staggered vertical stone joints
        jx = 40 if ((sy // 12) % 2 == 0) else 32
        c.vline(jx, sy + 1, min(158, sy + 11), RAMP_GRANITE[0])
        if jx == 32:
            c.vline(50, sy + 1, min(158, sy + 11), RAMP_GRANITE[0])

    # 2. Left & Right Carved Stone Balustrade Rails (`x_art=5..20` & `x_art=60..75`)
    for rx0, rx1 in [(5, 19), (61, 75)]:
        # Stone plinth curb
        c.rect(rx0, 4, rx1, 160, fill=RAMP_GRANITE[1], outline=OUT_INK)
        c.rect(rx0 + 2, 4, rx1 - 2, 160, fill=RAMP_LIMESTONE[2])
        # Baluster rail panels & carved gaps
        for py in range(18, 148, 22):
            c.rect(rx0 + 3, py, rx1 - 3, py + 14, fill=RAMP_GRANITE[0], outline=OUT_INK)
            # Small carved stone balusters inside rail panel
            c.rect(rx0 + 5, py + 2, rx1 - 5, py + 12, fill=RAMP_LIMESTONE[1])
            c.hline(rx0 + 5, rx1 - 5, py + 7, RAMP_GRANITE[0])
        # Carved square stone posts (望柱) along rail + ornamental stone lion caps at ends
        for py in [4, 42, 80, 118, 150]:
            c.rect(rx0 - 1, py, rx1 + 1, py + 10, fill=RAMP_LIMESTONE[3], outline=OUT_INK)
            c.rect(rx0 + 2, py + 2, rx1 - 2, py + 8, fill=RAMP_LIMESTONE[2], outline=RAMP_GRANITE[0])
    # Top & bottom curb thresholds
    c.hline(19, 61, 5, RAMP_GRANITE[0])
    c.hline(19, 61, 159, RAMP_GRANITE[0])
    c.apply_outline(OUT_INK, connectivity=4)
    return c


def build_all() -> list[dict]:
    specs = [
        (os.path.join(HOUSE_DIR, "furn_baxian_table.png"), build_furn_baxian_table),
        (os.path.join(HOUSE_DIR, "furn_brick_hearth.png"), build_furn_brick_hearth),
        (os.path.join(HOUSE_DIR, "furn_ledger_sideboard.png"), build_furn_ledger_sideboard),
        (os.path.join(HOUSE_DIR, "furn_study_desk.png"), build_furn_study_desk),
        (os.path.join(HOUSE_DIR, "furn_wardrobe.png"), build_furn_wardrobe),
        (os.path.join(HOUSE_DIR, "furn_washstand.png"), build_furn_washstand),
        (os.path.join(HOUSE_DIR, "furn_wood_screen.png"), build_furn_wood_screen),
        (os.path.join(HOUSE_DIR, "furn_wooden_bed.png"), build_furn_wooden_bed),
        (os.path.join(YARD_DIR, "yard_bamboo_fence_h.png"), build_yard_bamboo_fence_h),
        (os.path.join(YARD_DIR, "yard_bamboo_fence_v.png"), build_yard_bamboo_fence_v),
        (os.path.join(YARD_DIR, "yard_chen_cottage.png"), build_yard_chen_cottage),
        (os.path.join(YARD_DIR, "yard_firewood_stack.png"), build_yard_firewood_stack),
        (os.path.join(YARD_DIR, "yard_laundry_rack.png"), build_yard_laundry_rack),
        (os.path.join(YARD_DIR, "yard_stone_mill.png"), build_yard_stone_mill),
        (os.path.join(YARD_DIR, "yard_stone_well.png"), build_yard_stone_well),
        (os.path.join(YARD_DIR, "yard_tool_shed.png"), build_yard_tool_shed),
        (os.path.join(YARD_DIR, "yard_water_vat.png"), build_yard_water_vat),
        (os.path.join(MTN_DIR, "mtn_maple_tree.png"), build_mtn_maple_tree),
        (os.path.join(MTN_DIR, "mtn_ginkgo_tree.png"), build_mtn_ginkgo_tree),
        (os.path.join(MTN_DIR, "mtn_bamboo_clump.png"), build_mtn_bamboo_clump),
        (os.path.join(MTN_DIR, "mtn_moss_boulder.png"), build_mtn_moss_boulder),
        (os.path.join(MTN_DIR, "mtn_timber_bridge.png"), build_mtn_timber_bridge),
        (os.path.join(MTN_DIR, "mtn_trail_sign.png"), build_mtn_trail_sign),
        (os.path.join(MTN_DIR, "mtn_chestnut_full.png"), build_mtn_chestnut_full),
        (os.path.join(MTN_DIR, "mtn_chestnut_empty.png"), build_mtn_chestnut_empty),
        (os.path.join(TOWN_DIR, "prop_stone_bridge.png"), build_prop_stone_bridge),
    ]
    results = []
    for out_path, fn in specs:
        canvas = fn()
        pal = _used_palette(canvas)
        info = canvas.export(out_path, upscale=2, palette_hex=pal, run_fringe_purify=False)
        results.append(info)
    return results


if __name__ == "__main__":
    res = build_all()
    for r in res:
        print(f"{os.path.basename(r['path']):28s} {r['size']} b={r['block_scale']}x c={r['uniq_colors']:2d} semi={r['semi_alpha']} pale={r['outer_pale']} ok={r['ok']}")
    print(f"Total interior/yard/mountain/bridge generated: {len(res)}")
