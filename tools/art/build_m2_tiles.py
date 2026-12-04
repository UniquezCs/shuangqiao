#!/usr/bin/env python3
"""
Builds all 12 seamless Ground Tiles (`maps/tiles/*`, `town/tiles/*`) and 3 Legacy Map Backdrops
(`maps/map_*.png`) in crisp <= 32-color pixel art with zero-seam toroidal wrapping.
"""

from __future__ import annotations

import os
import sys

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from m2_palette_and_helpers import (  # noqa: E402
    OUT_INK,
    OUT_SLATE,
    RAMP_ASPHALT,
    RAMP_AUTUMN_LEAF,
    RAMP_BAMBOO,
    RAMP_BRICK,
    RAMP_CHESTNUT,
    RAMP_EARTH,
    RAMP_FLOOR_WOOD,
    RAMP_GINKGO,
    RAMP_GLASS,
    RAMP_GRANITE,
    RAMP_LEAF,
    RAMP_LIMESTONE,
    RAMP_MAPLE,
    RAMP_MEADOW,
    RAMP_PLASTER,
    RAMP_ROOF_SLATE,
    RAMP_SIGN_BLUE,
    RAMP_SIGN_GOLD,
    RAMP_SIGN_RED,
    RAMP_WATER,
    RAMP_WOOD,
    ROOT_DIR,
    TiledArtCanvas,
    ArtCanvas,
    hash2d,
    verify_toroidal_seam,
)

MAPS_TILES_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "maps", "tiles")
TOWN_TILES_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "town", "tiles")
MAPS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "maps")


def build_tile_wood_floor() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; warm Jiangnan indoor timber planks
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    plank_h = 16  # 8 rows per tile
    plank_w = 64  # 2 planks per row
    for row in range(8):
        y0 = row * plank_h
        offset_x = (row % 2) * 32 + ((row // 2) % 2) * 16
        for p_idx in range(2):
            x0 = (p_idx * plank_w + offset_x) % 128
            tone_shift = (hash2d(p_idx, row, 11) % 3)
            base = RAMP_FLOOR_WOOD[1] if tone_shift == 0 else (RAMP_FLOOR_WOOD[2] if tone_shift == 1 else RAMP_WOOD[1])
            for dy in range(plank_h):
                for dx in range(plank_w):
                    px_x, px_y = x0 + dx, y0 + dy
                    col = base
                    if dy == 0 or dx == 0:
                        col = RAMP_FLOOR_WOOD[0]
                    elif dy == 1:
                        col = RAMP_FLOOR_WOOD[3] if tone_shift != 0 else RAMP_FLOOR_WOOD[2]
                    elif dy == plank_h - 1:
                        col = RAMP_WOOD[0]
                    else:
                        # Subtle wood grain streaks & knots
                        g = hash2d(dx // 3, dy + row * 13, 19) & 15
                        if g == 0:
                            col = RAMP_FLOOR_WOOD[0]
                        elif g == 1:
                            col = RAMP_FLOOR_WOOD[3]
                    c.px(px_x, px_y, col)
            # Twin iron nail dots near plank joints
            c.px(x0 + 3, y0 + 4, OUT_SLATE)
            c.px(x0 + 3, y0 + plank_h - 5, OUT_SLATE)
            c.px(x0 + plank_w - 4, y0 + 4, OUT_SLATE)
            c.px(x0 + plank_w - 4, y0 + plank_h - 5, OUT_SLATE)
    pal = [OUT_SLATE] + RAMP_FLOOR_WOOD + RAMP_WOOD
    return c, pal, 4, True, True


def build_tile_hearth_brick() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; square clay terracotta kitchen flagstones
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    mortar = "#42342C"
    cell = 32  # 4x4 grid
    for gy in range(4):
        for gx in range(4):
            x0 = gx * cell + (16 if (gy & 1) else 0)
            y0 = gy * cell
            h = hash2d(gx, gy, 23) % 4
            fill = RAMP_BRICK[1] if h == 0 else (RAMP_BRICK[2] if h < 3 else RAMP_BRICK[3])
            for dy in range(cell):
                for dx in range(cell):
                    if dx == 0 or dy == 0:
                        col = mortar
                    elif dx == 1 or dy == 1:
                        col = RAMP_BRICK[3] if h != 3 else RAMP_BRICK[2]
                    elif dx == cell - 1 or dy == cell - 1:
                        col = RAMP_BRICK[0]
                    else:
                        sp = hash2d((x0 + dx) % 128, (y0 + dy) % 128, 31) & 31
                        col = RAMP_BRICK[0] if sp == 0 else (RAMP_BRICK[3] if sp == 1 else fill)
                    c.px(x0 + dx, y0 + dy, col)
    pal = [mortar] + RAMP_BRICK + [RAMP_EARTH[0]]
    return c, pal, 4, True, True


def build_tile_yard_earth() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; packed Jiangnan courtyard dirt with subtle pebbles
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    for y in range(128):
        for x in range(128):
            h = hash2d(x, y, 41) & 31
            # Soft mottled patches using periodic coordinates
            b = hash2d(x // 4, y // 4, 43) & 7
            col = RAMP_EARTH[2] if b >= 3 else RAMP_EARTH[1]
            if h == 0:
                col = RAMP_EARTH[0]
            elif h == 1:
                col = RAMP_EARTH[3]
            c.px(x, y, col)
    # Scattered small pebbles & straw flecks (toroidal)
    for i in range(48):
        px = hash2d(i, 1, 47) % 128
        py = hash2d(i, 2, 47) % 128
        c.px(px, py, RAMP_LIMESTONE[2])
        c.px(px + 1, py, RAMP_LIMESTONE[1])
        c.px(px, py + 1, RAMP_EARTH[0])
        if i % 4 == 0:
            c.px(px + 2, py, RAMP_LIMESTONE[3])
    for i in range(20):
        tx = hash2d(i, 3, 53) % 128
        ty = hash2d(i, 4, 53) % 128
        c.px(tx, ty, RAMP_MEADOW[1])
        c.px(tx + 1, ty, RAMP_MEADOW[2])
    pal = RAMP_EARTH + RAMP_LIMESTONE + RAMP_MEADOW
    return c, pal, 4, True, True


def build_tile_autumn_grass() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; muted autumn meadow grass with tiny fallen leaves
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    for y in range(128):
        for x in range(128):
            patch = hash2d(x // 4, y // 4, 61) & 7
            col = RAMP_MEADOW[1] if patch < 4 else (RAMP_MEADOW[2] if patch < 7 else RAMP_MEADOW[0])
            sp = hash2d(x, y, 67) & 15
            if sp == 0:
                col = RAMP_MEADOW[0]
            elif sp == 1:
                col = RAMP_MEADOW[3]
            c.px(x, y, col)
    # Crisp 2-3px grass tufts
    for i in range(60):
        gx = hash2d(i, 5, 71) % 128
        gy = hash2d(i, 6, 71) % 128
        c.px(gx, gy, RAMP_MEADOW[0])
        c.px(gx, gy - 1, RAMP_MEADOW[3])
        c.px(gx - 1, gy - 1, RAMP_MEADOW[2])
        c.px(gx + 1, gy - 1, RAMP_MEADOW[2])
    # Sparse fallen autumn gold & russet leaves
    for i in range(18):
        lx = hash2d(i, 7, 73) % 128
        ly = hash2d(i, 8, 73) % 128
        col = RAMP_AUTUMN_LEAF[2] if (i % 3 != 0) else RAMP_MAPLE[2]
        c.px(lx, ly, col)
        c.px(lx + 1, ly, RAMP_AUTUMN_LEAF[3] if (i % 3 != 0) else RAMP_MAPLE[1])
    pal = RAMP_MEADOW + RAMP_AUTUMN_LEAF + [RAMP_MAPLE[1], RAMP_MAPLE[2]]
    return c, pal, 4, True, True


def build_tile_mountain_trail() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; warm mountain dirt path with embedded stepping stones
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    for y in range(128):
        for x in range(128):
            p = hash2d(x // 4, y // 4, 83) & 7
            col = RAMP_CHESTNUT[2] if p >= 3 else RAMP_EARTH[2]
            if (hash2d(x, y, 89) & 15) == 0:
                col = RAMP_EARTH[0]
            elif (hash2d(x, y, 89) & 31) == 1:
                col = RAMP_EARTH[3]
            c.px(x, y, col)
    # Flat stepping stones embedded into mountain trail
    stones = [(20, 24, 9, 6), (68, 18, 11, 7), (104, 58, 8, 6), (44, 78, 12, 7), (86, 102, 10, 6), (14, 106, 9, 5)]
    for sx, sy, rx, ry in stones:
        for dy in range(-ry, ry + 1):
            for dx in range(-rx, rx + 1):
                if (dx / float(rx)) ** 2 + (dy / float(ry)) ** 2 <= 1.0:
                    if dy == ry or dx == rx:
                        col = RAMP_GRANITE[0]
                    elif dy <= -ry + 2:
                        col = RAMP_LIMESTONE[3]
                    else:
                        col = RAMP_LIMESTONE[2]
                    c.px(sx + dx, sy + dy, col)
    # Pine needles / autumn leaf flecks
    for i in range(24):
        fx = hash2d(i, 9, 97) % 128
        fy = hash2d(i, 10, 97) % 128
        c.px(fx, fy, RAMP_AUTUMN_LEAF[1])
        c.px(fx + 1, fy + 1, RAMP_AUTUMN_LEAF[2])
    pal = RAMP_EARTH + [RAMP_CHESTNUT[2]] + RAMP_LIMESTONE + [RAMP_GRANITE[0]] + RAMP_AUTUMN_LEAF
    return c, pal, 4, True, True


def build_tile_outer_paver() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; unified Jiangnan grey limestone sidewalk slabs (muted low-contrast, 8x4 slabs)
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    rows = 8
    slab_h = 16
    for r in range(rows):
        y0 = r * slab_h
        w_list = [32, 32, 32, 32] if (r % 2 == 0) else [24, 32, 24, 24, 24]
        off = 0 if (r % 2 == 0) else 16
        x_cur = off
        for idx, sw in enumerate(w_list):
            h = hash2d(idx, r, 101) % 3
            fill = RAMP_LIMESTONE[2] if h != 0 else RAMP_LIMESTONE[1]
            for dy in range(slab_h):
                for dx in range(sw):
                    if dx == 0 or dy == 0:
                        col = RAMP_LIMESTONE[0]
                    elif dy == 1:
                        col = RAMP_LIMESTONE[3] if ((x_cur + dx) % 3 != 0) else fill
                    else:
                        sp = hash2d((x_cur + dx) % 128, (y0 + dy) % 128, 107) & 63
                        col = RAMP_LIMESTONE[1] if sp == 0 else (RAMP_LIMESTONE[3] if sp == 1 else fill)
                    c.px(x_cur + dx, y0 + dy, col)
            x_cur += sw
    # Subtle moss flecks strictly inside joints
    for i in range(14):
        mx = (hash2d(i, 1, 109) % 128)
        my = (i % 8) * slab_h
        c.px(mx, my, RAMP_MEADOW[0])
        c.px(mx + 1, my, RAMP_MEADOW[1])
    pal = RAMP_LIMESTONE + [RAMP_MEADOW[0], RAMP_MEADOW[1]]
    return c, pal, 4, True, True


def build_tile_organic_meadow() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 128x128 @ 4x = 512x512; lush green grass meadow (pixel-audited)
    c = TiledArtCanvas(128, 128, wrap_x=True, wrap_y=True)
    for y in range(128):
        for x in range(128):
            p = hash2d(x // 4, y // 4, 113) & 7
            col = RAMP_LEAF[1] if p < 4 else RAMP_LEAF[2]
            if (hash2d(x, y, 127) & 15) == 0:
                col = RAMP_LEAF[0]
            c.px(x, y, col)
    for i in range(56):
        gx = hash2d(i, 2, 131) % 128
        gy = hash2d(i, 3, 131) % 128
        c.px(gx, gy, RAMP_LEAF[0])
        c.px(gx, gy - 1, RAMP_LEAF[3])
        c.px(gx + 1, gy - 1, RAMP_LEAF[2])
    for i in range(10):
        fx = hash2d(i, 4, 137) % 128
        fy = hash2d(i, 5, 137) % 128
        c.px(fx, fy, RAMP_SIGN_GOLD[3])
        c.px(fx + 1, fy, RAMP_PLASTER[3])
    pal = RAMP_LEAF + [RAMP_SIGN_GOLD[3], RAMP_PLASTER[3]]
    return c, pal, 4, True, True


def build_tile_redbrick_paver() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 160x160 @ 4x = 640x640; herringbone / running red brick plaza paver (pixel-audited)
    c = TiledArtCanvas(160, 160, wrap_x=True, wrap_y=True)
    mortar = RAMP_LIMESTONE[0]
    bw, bh = 20, 10
    for row in range(16):
        y0 = row * bh
        off = 10 if (row & 1) else 0
        for col_i in range(8):
            x0 = col_i * bw + off
            h = hash2d(col_i, row, 139) % 3
            fill = RAMP_BRICK[2] if h != 0 else RAMP_BRICK[1]
            for dy in range(bh):
                for dx in range(bw):
                    if dx == 0 or dy == 0:
                        col = mortar
                    elif dy == 1 or dx == 1:
                        col = RAMP_BRICK[3]
                    elif dy == bh - 1 or dx == bw - 1:
                        col = RAMP_BRICK[0]
                    else:
                        col = fill
                    c.px(x0 + dx, y0 + dy, col)
    pal = [mortar] + RAMP_BRICK
    return c, pal, 4, True, True


def build_tile_worn_asphalt() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 192x192 @ 2x = 384x384; 1990s worn town asphalt road
    c = TiledArtCanvas(192, 192, wrap_x=True, wrap_y=True)
    for y in range(192):
        for x in range(192):
            p = hash2d(x // 4, y // 4, 149) & 7
            col = RAMP_ASPHALT[1] if p < 5 else RAMP_ASPHALT[2]
            sp = hash2d(x, y, 151) & 15
            if sp == 0:
                col = RAMP_ASPHALT[0]
            elif sp == 1:
                col = RAMP_ASPHALT[3]
            elif sp == 2 and (hash2d(x, y, 157) & 3) == 0:
                col = RAMP_GRANITE[1]
            c.px(x, y, col)
    # Subtle hairline asphalt cracks (toroidal)
    for i in range(6):
        cx = hash2d(i, 1, 163) % 192
        cy = hash2d(i, 2, 163) % 192
        for step in range(18):
            cx += 1 if (step % 2 == 0) else 0
            cy += 1 if (hash2d(i, step, 167) & 1) else -1
            c.px(cx, cy, OUT_SLATE)
            c.px(cx, cy + 1, RAMP_ASPHALT[0])
    pal = [OUT_SLATE] + RAMP_ASPHALT + [RAMP_GRANITE[1], RAMP_GRANITE[2]]
    return c, pal, 2, True, True


def build_tile_canal_water() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 160x100 @ 2x = 320x200; rippling Jiangnan canal water
    c = TiledArtCanvas(160, 100, wrap_x=True, wrap_y=True)
    for y in range(100):
        for x in range(160):
            # Continuous diagonal wave band: period (80, 20) divides (160, 100) cleanly mod 4
            band = ((4 * y + x) // 20) & 3
            col = RAMP_WATER[1] if band != 0 else RAMP_WATER[2]
            if (hash2d(x // 2, y // 2, 173) & 7) == 0:
                col = RAMP_WATER[0]
            c.px(x, y, col)
    # Crisp horizontal pixel water shimmer ripples
    for i in range(28):
        rx = hash2d(i, 1, 179) % 160
        ry = hash2d(i, 2, 179) % 100
        rw = 5 + (i % 7)
        for dx in range(rw):
            c.px(rx + dx, ry, RAMP_WATER[3] if (1 <= dx < rw - 1) else RAMP_WATER[2])
            c.px(rx + dx, ry + 1, RAMP_WATER[0])
    pal = RAMP_WATER + [RAMP_PLASTER[2]]
    return c, pal, 2, True, True


def build_tile_canal_wall() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 188x66 @ 2x = 376x132; horizontal strip (wrap_x=True, wrap_y=False)
    c = TiledArtCanvas(188, 66, wrap_x=True, wrap_y=False)
    # Top granite coping rim (y=0..10)
    for y in range(0, 11):
        for x in range(188):
            if y == 0:
                col = OUT_INK
            elif y <= 2:
                col = RAMP_LIMESTONE[3]
            elif y <= 7:
                col = RAMP_LIMESTONE[2]
            elif y == 8:
                col = RAMP_LIMESTONE[0]
            else:
                col = OUT_INK
            c.px(x, y, col)
    for jx in range(0, 188, 47):
        c.vline(jx, 1, 9, RAMP_GRANITE[0])
        c.vline(jx + 1, 1, 8, RAMP_LIMESTONE[3])

    # Masonry embankment courses (y=11..65)
    courses = [(11, 13, 47), (24, 14, 47), (38, 14, 47), (52, 14, 47)]
    for idx_c, (cy, ch, cw) in enumerate(courses):
        off = 23 if (idx_c & 1) else 0
        for bx_i in range(4):
            x0 = bx_i * cw + off
            tone = hash2d(bx_i, idx_c, 181) % 3
            base = RAMP_GRANITE[1] if tone == 0 else RAMP_GRANITE[2]
            for dy in range(ch):
                y = cy + dy
                if y >= 66:
                    continue
                for dx in range(cw):
                    if dx == 0 or dy == 0:
                        col = OUT_SLATE
                    elif dy == 1:
                        col = RAMP_LIMESTONE[2] if idx_c < 2 else RAMP_GRANITE[2]
                    elif dy == ch - 1:
                        col = RAMP_GRANITE[0]
                    else:
                        col = base
                    # Moss & damp waterline darkening near bottom (y >= 50)
                    if y >= 50:
                        if (hash2d((x0 + dx) % 188, y, 191) & 3) == 0:
                            col = RAMP_MEADOW[0]
                        elif y >= 58:
                            col = RAMP_WATER[0] if (dx + y) % 2 == 0 else RAMP_MEADOW[0]
                    c.px(x0 + dx, y, col)
    # Waterline dark edge at bottom
    c.hline(0, 187, 65, OUT_INK)
    pal = [OUT_INK, OUT_SLATE] + RAMP_LIMESTONE + RAMP_GRANITE + [RAMP_MEADOW[0], RAMP_WATER[0]]
    return c, pal, 2, True, False


def build_tile_stone_curb() -> tuple[TiledArtCanvas, list[str], int, bool, bool]:
    # 180x15 @ 2x = 360x30; horizontal curb strip (wrap_x=True, wrap_y=False)
    c = TiledArtCanvas(180, 15, wrap_x=True, wrap_y=False)
    block_w = 30
    for b in range(6):
        x0 = b * block_w
        for y in range(15):
            for dx in range(block_w):
                if y == 0 or y == 14:
                    col = OUT_INK
                elif dx == 0:
                    col = RAMP_GRANITE[0]
                elif y <= 2:
                    col = RAMP_LIMESTONE[3]
                elif y <= 8:
                    col = RAMP_LIMESTONE[2]
                elif y <= 11:
                    col = RAMP_GRANITE[2]
                else:
                    col = RAMP_GRANITE[0]
                c.px(x0 + dx, y, col)
    pal = [OUT_INK] + RAMP_LIMESTONE + RAMP_GRANITE
    return c, pal, 2, True, False


# ---------------------------------------------------------------------------
# 3 Legacy Map Backdrops (`maps/map_*.png`, clean <=32-color miniature overviews)
# ---------------------------------------------------------------------------
def build_map_home_yard() -> tuple[ArtCanvas, list[str], int]:
    # 180x120 @ 2x = 360x240
    c = ArtCanvas(180, 120)
    # Autumn grass outer frame + packed earth courtyard center
    c.rect(0, 0, 179, 119, fill=RAMP_MEADOW[1])
    for y in range(120):
        for x in range(180):
            if (hash2d(x, y, 211) & 15) == 0:
                c.px(x, y, RAMP_MEADOW[2])
    # Courtyard packed earth
    c.rect(24, 34, 155, 104, fill=RAMP_EARTH[2], outline=RAMP_BAMBOO[1])
    # Stone walkway & mountain path
    c.rect(82, 46, 98, 119, fill=RAMP_LIMESTONE[2])
    c.rect(120, 40, 179, 54, fill=RAMP_CHESTNUT[2])
    # Cottage (top center)
    c.rect(68, 12, 112, 36, fill=RAMP_PLASTER[2], outline=OUT_INK)
    c.rect(65, 8, 115, 22, fill=RAMP_ROOF_SLATE[1], outline=OUT_INK)
    c.rect(86, 25, 94, 36, fill=RAMP_WOOD[1], outline=OUT_INK)
    # West & East Farm Beds (8x3 miniature tilled plots)
    for bed_x in (42, 108):
        c.rect(bed_x, 58, bed_x + 30, 84, fill=RAMP_CHESTNUT[1], outline=OUT_INK)
        for ry in range(62, 82, 8):
            c.hline(bed_x + 3, bed_x + 27, ry, RAMP_LEAF[2])
    # Well & osmanthus tree corners
    c.ellipse(35, 48, 5, 4, fill=RAMP_GRANITE[2], outline=OUT_INK)
    for tx, ty in [(18, 22), (160, 24), (20, 102), (160, 102)]:
        c.shaded_ellipse(tx, ty, 9, 8, RAMP_AUTUMN_LEAF)
    c.rect(0, 0, 179, 119, fill=None, outline=OUT_INK)
    pal = [OUT_INK] + RAMP_MEADOW + RAMP_EARTH + RAMP_LIMESTONE + RAMP_CHESTNUT + RAMP_PLASTER + RAMP_ROOF_SLATE + RAMP_WOOD + RAMP_BAMBOO + RAMP_LEAF + RAMP_GRANITE + RAMP_AUTUMN_LEAF
    # Keep <= 32 colors
    pal = pal[:32]
    return c, pal, 2


def build_map_house_interior() -> tuple[ArtCanvas, list[str], int]:
    # 172x96 @ 2x = 344x192
    c = ArtCanvas(172, 96)
    c.rect(0, 0, 171, 95, fill=OUT_SLATE)
    # Back plaster wall
    c.rect(8, 8, 163, 28, fill=RAMP_PLASTER[2], outline=OUT_INK)
    # Left kitchen hearth brick floor + right wood floor
    c.rect(8, 29, 64, 87, fill=RAMP_BRICK[1], outline=OUT_INK)
    c.rect(65, 29, 163, 87, fill=RAMP_FLOOR_WOOD[2], outline=OUT_INK)
    # Hearth stove, baxian table, wooden bed, study desk
    c.rect(14, 34, 36, 54, fill=RAMP_BRICK[2], outline=OUT_INK)
    c.rect(76, 46, 98, 66, fill=RAMP_WOOD[1], outline=OUT_INK)
    c.rect(128, 34, 156, 62, fill=RAMP_SIGN_RED[2], outline=OUT_INK)
    c.rect(128, 34, 142, 46, fill=RAMP_PLASTER[3], outline=OUT_INK)
    c.rect(82, 16, 104, 28, fill=RAMP_GLASS[2], outline=OUT_INK)
    c.rect(0, 0, 171, 95, fill=None, outline=OUT_INK)
    pal = [OUT_INK, OUT_SLATE] + RAMP_PLASTER + RAMP_BRICK + RAMP_FLOOR_WOOD + RAMP_WOOD + [RAMP_SIGN_RED[2], RAMP_GLASS[2]]
    return c, pal, 2


def build_map_mountain() -> tuple[ArtCanvas, list[str], int]:
    # 180x120 @ 2x = 360x240
    c = ArtCanvas(180, 120)
    c.rect(0, 0, 179, 119, fill=RAMP_MEADOW[1])
    for y in range(120):
        for x in range(180):
            if (hash2d(x, y, 223) & 7) == 0:
                c.px(x, y, RAMP_MEADOW[2])
    # Mountain brook down center
    for y in range(120):
        bx = 88 + ((y // 12) % 2)
        c.hline(bx - 5, bx + 5, y, RAMP_WATER[1])
        c.px(bx - 2, y, RAMP_WATER[2])
        c.px(bx + 2, y, RAMP_WATER[3])
    # Winding dirt trail + timber bridge
    c.polygon([(0, 94), (44, 86), (88, 76), (140, 82), (170, 74), (170, 84), (140, 92), (88, 86), (44, 96), (0, 104)], RAMP_EARTH[2])
    c.rect(80, 74, 98, 86, fill=RAMP_WOOD[2], outline=OUT_INK)
    # Autumn maple & ginkgo clusters
    for mx, my in [(24, 34), (56, 48), (144, 30), (156, 98)]:
        c.shaded_ellipse(mx, my, 12, 10, RAMP_MAPLE)
    for gx, gy in [(32, 62), (72, 26), (124, 52), (128, 102)]:
        c.shaded_ellipse(gx, gy, 11, 10, RAMP_GINKGO)
    c.rect(0, 0, 179, 119, fill=None, outline=OUT_INK)
    pal = [OUT_INK] + RAMP_MEADOW + RAMP_WATER + RAMP_EARTH + RAMP_WOOD + RAMP_MAPLE + RAMP_GINKGO
    return c, pal, 2


def build_all() -> list[dict]:
    results = []
    tile_specs = [
        (os.path.join(MAPS_TILES_DIR, "tile_wood_floor.png"), build_tile_wood_floor),
        (os.path.join(MAPS_TILES_DIR, "tile_hearth_brick.png"), build_tile_hearth_brick),
        (os.path.join(MAPS_TILES_DIR, "tile_yard_earth.png"), build_tile_yard_earth),
        (os.path.join(MAPS_TILES_DIR, "tile_autumn_grass.png"), build_tile_autumn_grass),
        (os.path.join(MAPS_TILES_DIR, "tile_mountain_trail.png"), build_tile_mountain_trail),
        (os.path.join(TOWN_TILES_DIR, "tile_outer_paver.png"), build_tile_outer_paver),
        (os.path.join(TOWN_TILES_DIR, "tile_organic_meadow.png"), build_tile_organic_meadow),
        (os.path.join(TOWN_TILES_DIR, "tile_redbrick_paver.png"), build_tile_redbrick_paver),
        (os.path.join(TOWN_TILES_DIR, "tile_worn_asphalt.png"), build_tile_worn_asphalt),
        (os.path.join(TOWN_TILES_DIR, "tile_canal_water.png"), build_tile_canal_water),
        (os.path.join(TOWN_TILES_DIR, "tile_canal_wall.png"), build_tile_canal_wall),
        (os.path.join(TOWN_TILES_DIR, "tile_stone_curb.png"), build_tile_stone_curb),
    ]
    for path, fn in tile_specs:
        canvas, pal, upscale, wx, wy = fn()
        info = canvas.export(path, upscale=upscale, palette_hex=pal, run_fringe_purify=False)
        seam = verify_toroidal_seam(path, wrap_x=wx, wrap_y=wy)
        info.update(seam)
        results.append(info)

    map_specs = [
        (os.path.join(MAPS_DIR, "map_home_yard.png"), build_map_home_yard),
        (os.path.join(MAPS_DIR, "map_house_interior.png"), build_map_house_interior),
        (os.path.join(MAPS_DIR, "map_mountain.png"), build_map_mountain),
    ]
    for path, fn in map_specs:
        canvas, pal, upscale = fn()
        info = canvas.export(path, upscale=upscale, palette_hex=pal, run_fringe_purify=False)
        results.append(info)
    return results


if __name__ == "__main__":
    res = build_all()
    for r in res:
        print(f"{os.path.basename(r['path']):26s} {r['size']} b={r['block_scale']}x c={r['uniq_colors']:2d} luma_std={r.get('luma_stddev', 0):.4f} ok={r['ok']}")
    print(f"Total M2 tiles+maps generated: {len(res)}")
