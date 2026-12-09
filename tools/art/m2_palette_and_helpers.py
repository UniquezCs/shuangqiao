#!/usr/bin/env python3
"""
Shared palettes, toroidal tile canvas, and 1990s Jiangnan architectural / foliage / cloth
drawing primitives for Milestone M2 (`M2_buildings_tiles_and_20_props`).

Every asset generated via this module inherits `pixel_common.py`'s protagonist-anchored
`OUT_INK` (`#14151B`) / `OUT_SLATE` (`#202328`) outlines, `<= 32` opaque color palettes,
binary alpha (`semi_alpha == 0`), `outer_pale == 0`, and exact integer block upscaling.
"""

from __future__ import annotations

import os
import sys
from typing import Callable

import numpy as np
from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from pixel_common import (  # noqa: E402
    PALETTE_MASTER_64,
    PALETTE_MASTER_64_SET,
    ArtCanvas,
    OUT_BLACK,
    OUT_CHARCOAL,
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
    audit_png,
    dedup_palette,
    hex_to_rgba,
)

# ---------------------------------------------------------------------------
# Curated M2 1990s Jiangnan Material Ramps (4 tones: shadow -> mid -> lit -> hi)
# ---------------------------------------------------------------------------
BASE_OUTLINES = [OUT_BLACK, OUT_INK, OUT_SLATE, OUT_CHARCOAL]

# Whitewashed Jiangnan lime plaster (warm ivory/stone)
RAMP_PLASTER = ["#7A746B", "#AEA89D", "#DCD6CA", "#EFEAE0"]
# Dark clay barrel roof tiles (黛瓦)
RAMP_ROOF_SLATE = ["#23262E", "#373C48", "#505766", "#6D7586"]
# Aged terracotta / red brick
RAMP_BRICK = ["#59241E", "#83362C", "#AA4C3E", "#CC6D58"]
# Warm ochre / stucco
RAMP_STUCCO = ["#6D5844", "#9A7E62", "#C4A886", "#DFC8A6"]
# Jiangnan grey limestone & granite
RAMP_LIMESTONE = ["#585A58", "#7B7D78", "#9D9F98", "#BCBEB6"]
RAMP_GRANITE = ["#42454A", "#64686E", "#878B92", "#ABB0B6"]
# Asphalt road
RAMP_ASPHALT = ["#2D3038", "#3D414A", "#4F545E", "#646974"]
# Window glass (teal-slate)
RAMP_GLASS = ["#1E3240", "#325264", "#568094", "#96C2CE"]
# Aged bamboo
RAMP_BAMBOO = ["#3F4820", "#6B7634", "#9BA64E", "#C8D07A"]
# Canal & brook water
RAMP_WATER = ["#1A3E4E", "#28586C", "#3A748A", "#5A9AB0"]
# Jiangnan moss / willow / autumn foliage
RAMP_WILLOW = ["#1C3E22", "#306432", "#4E8E46", "#80BA66"]
RAMP_MAPLE = ["#6A1A14", "#A42E1E", "#D4522A", "#F08242"]
RAMP_GINKGO = ["#6E4A10", "#A67618", "#D6A828", "#F4D454"]
# Hearth & floor timber
RAMP_FLOOR_WOOD = ["#4C2E1A", "#6F4428", "#955E38", "#B87E50"]
RAMP_EARTH = ["#4B3220", "#6A482E", "#8A6240", "#A87E58"]
RAMP_MEADOW = ["#2B4820", "#436A2E", "#5E8C3E", "#82AF54"]
# Woven linen / cloth
RAMP_LINEN = ["#5A4330", "#82644A", "#AB8A6A", "#CFB392"]
# Ceramic glaze (brown / dark stoneware)
RAMP_CERAMIC = ["#3A1E14", "#5B3220", "#804B32", "#A86C4A"]
# Signboard accents (cobalt, crimson, gold)
RAMP_SIGN_RED = ["#6A1418", "#AC2224", "#DE3E35", "#F26E5A"]
RAMP_SIGN_BLUE = ["#1B2A48", "#2E4A7A", "#4D76B4", "#82B0E2"]
RAMP_SIGN_GOLD = ["#7C4A12", "#B87A20", "#E4AF36", "#F8DA6C"]


# ---------------------------------------------------------------------------
# Toroidal Seamless Tile Canvas & Seam Verification
# ---------------------------------------------------------------------------
class TiledArtCanvas(ArtCanvas):
    """ArtCanvas whose `px()` wraps modularly on X and/or Y for seamless tiling."""

    def __init__(self, width: int, height: int, wrap_x: bool = True, wrap_y: bool = True) -> None:
        super().__init__(width, height)
        self.wrap_x = wrap_x
        self.wrap_y = wrap_y

    def px(self, x: int, y: int, col: str | tuple[int, int, int, int]) -> None:
        ix, iy = int(round(x)), int(round(y))
        if self.wrap_x:
            ix %= self.w
        elif not (0 <= ix < self.w):
            return
        if self.wrap_y:
            iy %= self.h
        elif not (0 <= iy < self.h):
            return
        rgba = hex_to_rgba(col) if isinstance(col, str) else col
        self.buf[iy, ix] = rgba


def verify_toroidal_seam(path: str, wrap_x: bool = True, wrap_y: bool = True) -> dict:
    """Checks edge continuity across wrapped tile borders (1-px step gradient check)."""
    img = Image.open(path).convert("RGBA")
    arr = np.array(img, dtype=np.int16)
    h, w, _ = arr.shape
    # Check interior typical step vs wrap border step
    res = {"path": path, "transparent_px": int(np.sum(arr[:, :, 3] == 0))}
    if wrap_x:
        seam_x = np.mean(np.abs(arr[:, 0, :3] - arr[:, w - 1, :3]))
        res["seam_x_diff"] = float(seam_x)
    if wrap_y:
        seam_y = np.mean(np.abs(arr[0, :, :3] - arr[h - 1, :, :3]))
        res["seam_y_diff"] = float(seam_y)
    # Also compute luma stddev like GDScript test
    rgb = arr[:, :, :3].astype(np.float32) / 255.0
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    res["luma_stddev"] = float(np.std(luma))
    return res


def hash2d(x: int, y: int, seed: int = 0) -> int:
    """Deterministic integer hash for weathering & texture speckles."""
    n = (x * 374761393 + y * 668265263 + seed * 1442695041) & 0xFFFFFFFF
    n = ((n ^ (n >> 13)) * 1274126177) & 0xFFFFFFFF
    return n ^ (n >> 16)


# ---------------------------------------------------------------------------
# Architectural Drawing Helpers (1990s Jiangnan Style)
# ---------------------------------------------------------------------------
def draw_plaster_wall(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    ramp: list[str] = RAMP_PLASTER,
    plinth_h: int = 6,
    plinth_ramp: list[str] = RAMP_LIMESTONE,
    seed: int = 1,
) -> None:
    """Whitewashed plaster wall with eave shadow at top, subtle weathering, and stone plinth."""
    c.rect(x0, y0, x1, y1, fill=ramp[2])
    # Top-left sun highlight band & right-side shade
    c.vline(x0 + 1, y0 + 1, y1 - plinth_h, ramp[3])
    c.vline(x1 - 1, y0 + 1, y1 - plinth_h, ramp[1])
    # Eave cast shadow along top 3 rows
    c.hline(x0, x1, y0, ramp[0])
    c.hline(x0, x1, y0 + 1, ramp[1])
    # Subtle plaster cracks / damp patches near base
    for y in range(y0 + 3, max(y0 + 4, y1 - plinth_h)):
        for x in range(x0 + 2, x1 - 1):
            h = hash2d(x, y, seed)
            if (h & 63) == 0:
                c.px(x, y, ramp[1])
            elif (h & 127) == 1 and y < y0 + (y1 - y0) // 2:
                c.px(x, y, ramp[3])
    # Stone damp-proof plinth at bottom
    if plinth_h > 0 and y1 - plinth_h > y0:
        py0 = y1 - plinth_h + 1
        c.rect(x0, py0, x1, y1, fill=plinth_ramp[1])
        c.hline(x0, x1, py0, plinth_ramp[2])
        for x in range(x0 + 4, x1, 9):
            c.vline(x, py0 + 1, y1, plinth_ramp[0])
        c.hline(x0, x1, y1, plinth_ramp[0])


def draw_brick_wall(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    ramp: list[str] = RAMP_BRICK,
    mortar_col: str = "#7A746B",
    plinth_h: int = 5,
    plinth_ramp: list[str] = RAMP_GRANITE,
    seed: int = 7,
) -> None:
    """Running-bond red brick masonry with subtle brick tone variation & stone plinth."""
    c.rect(x0, y0, x1, y1, fill=mortar_col)
    wall_bot = y1 - plinth_h
    brick_h = 3
    brick_w = 6
    row = 0
    for y in range(y0 + 1, wall_bot, brick_h):
        off = (brick_w // 2) if (row & 1) else 0
        for bx in range(x0 - off, x1 + 1, brick_w):
            h = hash2d(bx, y, seed) % 10
            col = ramp[2] if h < 5 else (ramp[1] if h < 8 else ramp[3])
            if y <= y0 + 2:
                col = ramp[0]
            bx0 = max(x0, bx + 1)
            bx1 = min(x1, bx + brick_w - 1)
            by1 = min(wall_bot - 1, y + brick_h - 2)
            if bx0 <= bx1 and y <= by1:
                c.rect(bx0, y, bx1, by1, fill=col)
        row += 1
    if plinth_h > 0:
        py0 = y1 - plinth_h + 1
        c.rect(x0, py0, x1, y1, fill=plinth_ramp[1])
        c.hline(x0, x1, py0, plinth_ramp[2])
        c.hline(x0, x1, y1, plinth_ramp[0])


def draw_jiangnan_roof(
    c: ArtCanvas,
    x0: int,
    x1: int,
    y_top: int,
    y_bot: int,
    ramp: list[str] = RAMP_ROOF_SLATE,
    overhang: int = 3,
    eave_teeth: bool = True,
    ridge_trim: str | None = None,
) -> None:
    """Draws a pitched Jiangnan barrel-tile roof with ridge spine, tile ribs, and 瓦当 eaves."""
    h = max(4, y_bot - y_top)
    # Sloped trapezoid silhouette
    for dy in range(h + 1):
        y = y_top + dy
        t = dy / float(max(1, h))
        flare = int(round(overhang * t))
        lx = x0 - flare
        rx = x1 + flare
        # Vertical tonal gradient (lit near upper slope, dark near eave)
        if dy <= 1:
            base_col = ridge_trim if ridge_trim else ramp[3]
        elif t < 0.38:
            base_col = ramp[2]
        elif t < 0.80:
            base_col = ramp[1]
        else:
            base_col = ramp[0]
        c.hline(lx, rx, y, base_col)
        # Barrel tile vertical ribs every 3 art px
        if dy >= 2:
            for tx in range(lx + 2, rx - 1, 3):
                c.px(tx, y, ramp[0] if t > 0.35 else ramp[1])
                if tx + 1 <= rx - 1 and dy < h - 1:
                    c.px(tx + 1, y, ramp[3] if t < 0.45 else ramp[2])
    # Ridge cap line
    c.hline(x0 + 1, x1 - 1, y_top, ridge_trim if ridge_trim else ramp[3])
    c.hline(x0, x1, y_top + 1, ramp[1])
    # Eave underside & 瓦当 round tile end caps
    lx_bot = x0 - overhang
    rx_bot = x1 + overhang
    c.hline(lx_bot, rx_bot, y_bot, OUT_INK)
    if eave_teeth:
        for tx in range(lx_bot + 1, rx_bot, 3):
            c.px(tx, y_bot - 1, ramp[3])
            c.px(tx + 1, y_bot, ramp[1])


def draw_matou_gable(
    c: ArtCanvas,
    x_side: int,
    y_top: int,
    y_bot: int,
    direction: int,
    steps: int = 3,
    wall_ramp: list[str] = RAMP_PLASTER,
    cap_ramp: list[str] = RAMP_ROOF_SLATE,
) -> None:
    """Draws a classic Jiangnan stepped horse-head gable (马头墙) on left (-1) or right (+1)."""
    step_h = max(4, (y_bot - y_top) // max(1, steps))
    for s in range(steps):
        sx0 = x_side if direction < 0 else x_side - (steps - 1 - s) * 4
        sx1 = x_side + (steps - 1 - s) * 4 if direction < 0 else x_side
        sy0 = y_top + s * step_h
        c.rect(min(sx0, sx1), sy0, max(sx0, sx1), y_bot, fill=wall_ramp[2], outline=OUT_INK)
        # Dark clay tile coping cap on each step
        c.hline(min(sx0, sx1) - 1, max(sx0, sx1) + 1, sy0, cap_ramp[1])
        c.hline(min(sx0, sx1) - 1, max(sx0, sx1) + 1, sy0 - 1, cap_ramp[2])


def draw_lattice_window(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    frame_ramp: list[str] = RAMP_WOOD,
    glass_ramp: list[str] = RAMP_GLASS,
    cols: int = 2,
    rows: int = 2,
) -> None:
    """Wooden-framed window with teal glass glint and crisp lattice mullions."""
    c.rect(x0, y0, x1, y1, fill=frame_ramp[1], outline=OUT_INK)
    gx0, gy0, gx1, gy1 = x0 + 2, y0 + 2, x1 - 2, y1 - 2
    if gx1 < gx0 or gy1 < gy0:
        return
    c.rect(gx0, gy0, gx1, gy1, fill=glass_ramp[1])
    # Top-left diagonal sky reflection
    for y in range(gy0, gy1 + 1):
        for x in range(gx0, gx1 + 1):
            if (x - gx0) + (y - gy0) <= 3:
                c.px(x, y, glass_ramp[3])
            elif (x - gx0) + (y - gy0) <= 6:
                c.px(x, y, glass_ramp[2])
    # Lattice bars
    for i in range(1, cols):
        mx = gx0 + (gx1 - gx0) * i // cols
        c.vline(mx, gy0, gy1, frame_ramp[2])
    for j in range(1, rows):
        my = gy0 + (gy1 - gy0) * j // rows
        c.hline(gx0, gx1, my, frame_ramp[2])
    # Window sill highlight
    c.hline(x0 - 1, x1 + 1, y1 + 1, frame_ramp[2])
    c.hline(x0 - 1, x1 + 1, y1 + 2, frame_ramp[0])


def draw_wooden_door(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    wood_ramp: list[str] = RAMP_WOOD,
    double: bool = True,
    step_col: str | None = None,
) -> None:
    """Traditional paneled wooden doorway with stone threshold."""
    c.rect(x0, y0, x1, y1, fill=wood_ramp[1], outline=OUT_INK)
    # Recessed door planks
    for x in range(x0 + 2, x1 - 1, 3):
        c.vline(x, y0 + 2, y1 - 2, wood_ramp[0])
    # Raised inner border panels
    c.rect(x0 + 2, y0 + 2, x1 - 2, y1 - 2, fill=None, outline=wood_ramp[2])
    if double and (x1 - x0) >= 8:
        mid = (x0 + x1) // 2
        c.vline(mid, y0 + 1, y1 - 1, OUT_INK)
        c.px(mid - 1, (y0 + y1) // 2, RAMP_SIGN_GOLD[2])
        c.px(mid + 1, (y0 + y1) // 2, RAMP_SIGN_GOLD[2])
    else:
        c.px(x1 - 3, (y0 + y1) // 2, RAMP_SIGN_GOLD[2])
    if step_col is not None:
        c.hline(x0 - 2, x1 + 2, y1 + 1, step_col)


def draw_awning(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    col_a: str,
    col_b: str,
    shade_a: str,
    stripe_w: int = 3,
) -> None:
    """Striped canvas shop awning with scalloped hem and cast shadow."""
    for y in range(y0, y1 + 1):
        for x in range(x0, x1 + 1):
            stripe = ((x - x0) // stripe_w) % 2 == 0
            if y == y0:
                col = OUT_INK
            elif y >= y1 - 1:
                col = shade_a if stripe else col_a
            else:
                col = col_a if stripe else col_b
            c.px(x, y, col)
    # Scalloped bottom teeth
    for x in range(x0, x1 + 1):
        if (x - x0) % stripe_w != stripe_w - 1:
            c.px(x, y1 + 1, OUT_INK)
        else:
            c.px(x, y1, OUT_INK)
    # Cast shadow right below awning
    c.hline(x0 + 1, x1 - 1, y1 + 2, RAMP_PLASTER[0])


def draw_signboard(
    c: ArtCanvas,
    x0: int,
    y0: int,
    x1: int,
    y1: int,
    bg_col: str,
    border_col: str,
    text_col: str,
    glyph_count: int = 4,
    seed: int = 3,
) -> None:
    """1990s painted signboard with crisp pixel-block character strokes."""
    c.rect(x0, y0, x1, y1, fill=bg_col, outline=OUT_INK)
    if (x1 - x0) >= 6 and (y1 - y0) >= 5:
        c.rect(x0 + 1, y0 + 1, x1 - 1, y1 - 1, fill=None, outline=border_col)
    inner_w = (x1 - x0) - 4
    inner_h = (y1 - y0) - 4
    if inner_w < 4 or inner_h < 3 or glyph_count <= 0:
        return
    step = max(3, inner_w // glyph_count)
    cy = (y0 + y1) // 2
    for i in range(glyph_count):
        gx = x0 + 3 + i * step
        if gx + 2 > x1 - 2:
            break
        # Simple 3x3 pixel-glyph strokes mimicking Chinese characters
        h = hash2d(i, glyph_count, seed) % 4
        c.hline(gx, gx + 2, cy - 1, text_col)
        c.vline(gx + 1, cy - 1, cy + 1, text_col)
        if h == 0:
            c.hline(gx, gx + 2, cy + 1, text_col)
        elif h == 1:
            c.px(gx, cy + 1, text_col)
            c.px(gx + 2, cy + 1, text_col)
        elif h == 2:
            c.vline(gx, cy - 1, cy + 1, text_col)
            c.px(gx + 2, cy, text_col)
        else:
            c.hline(gx, gx + 2, cy, text_col)
            c.px(gx + 2, cy + 1, text_col)


def draw_canopy_clusters(
    c: ArtCanvas,
    blobs: list[tuple[float, float, float, float]],
    ramp4: list[str],
    dither: bool = True,
) -> None:
    """Draws layered back-to-front shaded foliage clusters."""
    for cx, cy, rx, ry in blobs:
        c.shaded_ellipse(cx, cy, rx, ry, ramp4, dither=dither)


def draw_tree_trunk(
    c: ArtCanvas,
    cx: float,
    y_top: int,
    y_bot: int,
    w_top: float,
    w_bot: float,
    ramp4: list[str] = RAMP_CHESTNUT,
    flare_roots: bool = True,
) -> None:
    """Draws a gnarled tapered tree trunk with optional root flare."""
    span = max(1, y_bot - y_top)
    for y in range(y_top, y_bot + 1):
        t = (y - y_top) / float(span)
        hw = w_top + (w_bot - w_top) * (t ** 1.3)
        if flare_roots and t > 0.85:
            hw += (t - 0.85) * 14.0
        lx = int(round(cx - hw))
        rx = int(round(cx + hw))
        for x in range(lx, rx + 1):
            u = (x - lx) / float(max(1, rx - lx))
            if u < 0.24:
                col = ramp4[2]
            elif u < 0.45:
                col = ramp4[3] if ((x + y) % 3 == 0) else ramp4[2]
            elif u < 0.78:
                col = ramp4[1]
            else:
                col = ramp4[0]
            c.px(x, y, col)
