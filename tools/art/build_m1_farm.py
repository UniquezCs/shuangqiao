#!/usr/bin/env python3
"""
Builds all 21 farm/crop/soil/forage PNGs in `assets/sprites_2d/farm/` at exact 2x NEAREST scale.

- soil_tilled.png, soil_wet.png: 88x84 (44x42 art px) — clean tilled ridges, zero wooden plank lip
- crop_seeds.png, crop_sprout.png: 80x80 (40x40 art px)
- crop_growing.png: 88x88 (44x44 art px) — unclipped outer leaves
- crop_mature_veg.png + 14 crop_mature_<id>.png: 92x92 (46x46 art px) — zero blue puddle shadow
- chestnut_bush.png: 128x128 (64x64 art px) — autumn chestnut shrub, zero blue puddle shadow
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
    RAMP_CABBAGE,
    RAMP_CHESTNUT,
    RAMP_CREAM_FOOD,
    RAMP_ENAMEL_GREEN,
    RAMP_GRAPE,
    RAMP_LEAF,
    RAMP_ORANGE,
    RAMP_PEACH,
    RAMP_PLUM_GREEN,
    RAMP_RED,
    RAMP_WATERMELON_RIND,
    RAMP_WOOD,
    RAMP_YELLOW_GOLD,
    ROOT_DIR,
    SOIL_DRY_PALETTE,
    SOIL_WET_PALETTE,
    SPEC_CREAM,
)

FARM_OUT_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "farm")
BASE_OUTLINES = [OUT_BLACK, OUT_INK, OUT_SLATE, SPEC_CREAM]


def _draw_soil_bed(is_wet: bool) -> tuple[ArtCanvas, list[str]]:
    pal = SOIL_WET_PALETTE if is_wet else SOIL_DRY_PALETTE
    # pal indices: 0=outline, 1=deepest furrow, 2=dark, 3=mid-dark, 4=mid, 5=lit, 6=bright ridge, 7=highlight, 8=pebble dark, 9=pebble light
    c = ArtCanvas(44, 42)
    # Outer crisp dark soil rim (no wooden plank lip!)
    c.rect(0, 0, 43, 41, fill=pal[2], outline=pal[0])
    # Inner beveled soil margin
    c.rect(1, 1, 42, 40, fill=pal[3])
    c.hline(1, 42, 1, pal[4])
    c.hline(1, 42, 40, pal[1])

    # 5 vertical tilled ridges across x=2..41 (each ridge ~7px wide + 1px deep trough)
    ridge_ranges = [(2, 8), (10, 16), (18, 25), (27, 33), (35, 41)]
    trough_xs = [9, 17, 26, 34]
    for tx in trough_xs:
        c.vline(tx, 2, 39, pal[1])

    for r_idx, (x0, x1) in enumerate(ridge_ranges):
        mid = 0.5 * (x0 + x1)
        half = max(1.5, 0.5 * (x1 - x0))
        for y in range(2, 40):
            # Rounded top/bottom ridge caps
            end_dim = 0
            if y in (2, 39):
                end_dim = 2
            elif y in (3, 38):
                end_dim = 1
            for x in range(x0, x1 + 1):
                dist = abs(x - mid) / half
                # Top-left lit ridge shading + subtle organic hash
                h_val = ((x * 37 + y * 17 + r_idx * 13) % 11)
                if dist > 0.85:
                    tone = 2
                elif dist > 0.50:
                    tone = 4 if x < mid else 3
                else:
                    tone = 6 if x <= mid else 5
                if h_val == 0 and tone < 6:
                    tone += 1
                elif h_val == 1 and tone > 2:
                    tone -= 1
                tone = max(1, min(7 if not is_wet else 6, tone - end_dim))
                c.px(x, y, pal[tone])

    # Subtle soil clods & small pebbles (deterministic)
    pebbles = [(5, 9), (14, 24), (21, 14), (30, 31), (38, 18), (12, 34), (24, 29)]
    for px, py in pebbles:
        c.px(px, py, pal[8])
        c.px(px + 1, py, pal[9] if is_wet else pal[7])
    if is_wet:
        # Subtle damp puddle glints inside furrow troughs
        for gx, gy in [(9, 11), (17, 22), (26, 15), (34, 28), (20, 10), (30, 20)]:
            c.px(gx, gy, pal[9])

    return c, pal


def draw_crop_seeds() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(40, 40)
    # Scattered plump seeds nestled in tiny soil mounds around center (y=20..30)
    seed_spots = [(13, 21), (20, 19), (26, 22), (16, 27), (23, 28), (19, 24)]
    for idx, (sx, sy) in enumerate(seed_spots):
        # Tiny dark earth dimple beneath seed
        c.hline(sx - 1, sx + 1, sy + 1, RAMP_CHESTNUT[1])
        # Plump golden seed kernel
        c.px(sx, sy, RAMP_YELLOW_GOLD[2])
        c.px(sx + (1 if idx % 2 == 0 else -1), sy, RAMP_YELLOW_GOLD[1])
        c.px(sx, sy - 1, RAMP_YELLOW_GOLD[3])
    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CHESTNUT + RAMP_YELLOW_GOLD
    return c, pal


def draw_crop_sprout() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(40, 40)
    # 4 cute twin-leaf sprouts rooted cleanly at y=31..35
    sprouts = [(11, 32, 6), (18, 34, 8), (24, 31, 7), (29, 34, 5)]
    for sx, base_y, h in sprouts:
        # Tiny soil mound base
        c.hline(sx - 2, sx + 2, base_y, RAMP_CHESTNUT[1])
        c.hline(sx - 1, sx + 1, base_y - 1, RAMP_CHESTNUT[2])
        # Tender green stem
        top_y = base_y - h
        c.vline(sx, top_y, base_y - 1, RAMP_LEAF[1])
        # Left & right cotyledon leaves
        c.polygon([(sx, top_y + 1), (sx - 4, top_y - 1), (sx - 4, top_y + 1), (sx - 1, top_y + 2)], RAMP_LEAF[3])
        c.polygon([(sx, top_y + 1), (sx + 4, top_y - 1), (sx + 4, top_y + 1), (sx + 1, top_y + 2)], RAMP_LEAF[2])
        c.px(sx - 3, top_y, RAMP_LEAF[3])
        c.px(sx + 3, top_y + 1, RAMP_LEAF[1])
    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF
    return c, pal


def draw_crop_growing() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(44, 44)
    # Full lush leafy stems anchored at y=37..39 with unclipped outer leaves (margin >= 4px)
    # Base earth mound
    c.ellipse(22, 38, 10, 2.5, fill=RAMP_CHESTNUT[1])
    c.hline(15, 29, 37, RAMP_CHESTNUT[2])

    # Three branching leafy stems
    stems = [(15, 37, 13, 21), (22, 37, 22, 14), (29, 37, 31, 21)]
    for x0, y0, x1, y1 in stems:
        c.line(x0, y0, x1, y1, RAMP_LEAF[0], thickness=2)
        c.line(x0, y0, x1, y1, RAMP_LEAF[1], thickness=1)

    # Lush overlapping leaf clusters (kept safely inside x=5..38, y=7..36)
    leaves = [
        (11, 23, 5.2, 3.4),
        (33, 23, 5.2, 3.4),
        (16, 17, 5.5, 3.8),
        (28, 17, 5.5, 3.8),
        (22, 13, 6.2, 4.4),
        (17, 27, 5.0, 3.2),
        (27, 27, 5.0, 3.2),
        (22, 23, 5.8, 4.0),
    ]
    for lx, ly, rx, ry in leaves:
        c.shaded_ellipse(lx, ly, rx, ry, RAMP_LEAF)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF
    return c, pal


# ---------------------------------------------------------------------------
# Mature Crop Sprites (92x92 = 46x46 art px, stems grounded cleanly at y=40..43)
# ---------------------------------------------------------------------------
def _soil_collar(c: ArtCanvas, cx: int = 23, y: int = 42, rx: float = 8.0) -> None:
    """Small earthy root mound (NO blue-grey shadow!)."""
    c.ellipse(cx, y, rx, 1.8, fill=RAMP_CHESTNUT[0])
    c.hline(int(cx - rx + 2), int(cx + rx - 2), y - 1, RAMP_CHESTNUT[1])


def _draw_sapling_base(
    c: ArtCanvas,
    canopy_ramp: list[str] = RAMP_LEAF,
    trunk_top_y: int = 26,
    base_y: int = 42,
    canopy_blobs: list[tuple[float, float, float, float]] | None = None,
) -> None:
    _soil_collar(c, 23, base_y, 7.0)
    # Sturdy gnarled sapling trunk
    c.rect(21, trunk_top_y, 24, base_y - 1, fill=RAMP_CHESTNUT[1])
    c.vline(21, trunk_top_y, base_y - 1, RAMP_CHESTNUT[2])
    c.vline(22, trunk_top_y, base_y - 1, RAMP_CHESTNUT[3])
    c.vline(24, trunk_top_y, base_y - 1, RAMP_CHESTNUT[0])
    # Exposed roots flare
    c.px(20, base_y - 1, RAMP_CHESTNUT[1])
    c.px(25, base_y - 1, RAMP_CHESTNUT[0])
    # Branch forks
    c.line(22, trunk_top_y + 3, 15, trunk_top_y - 3, RAMP_CHESTNUT[1], thickness=2)
    c.line(23, trunk_top_y + 3, 31, trunk_top_y - 3, RAMP_CHESTNUT[1], thickness=2)

    blobs = canopy_blobs or [
        (14, 19, 8.2, 6.8),
        (32, 19, 8.2, 6.8),
        (23, 13, 9.5, 7.5),
        (18, 23, 7.5, 5.5),
        (28, 23, 7.5, 5.5),
        (23, 20, 8.5, 6.5),
    ]
    for bx, by, rx, ry in blobs:
        c.shaded_ellipse(bx, by, rx, ry, canopy_ramp)


def draw_mature_veg() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 10.0)
    for lx, ly, rx, ry in [(13, 33, 6.5, 5.2), (33, 33, 6.5, 5.2), (23, 27, 8.5, 7.0), (17, 29, 6.0, 5.0), (29, 29, 6.0, 5.0)]:
        c.shaded_ellipse(lx, ly, rx, ry, RAMP_CABBAGE)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_CABBAGE


def _draw_cabbage_rosette(c: ArtCanvas, cx: int, cy: int, scale: float = 1.0) -> None:
    """Draws one lush leafy cabbage rosette with scalloped outer leaves and layered inner petals."""
    # Broad scalloped outer wrapper leaves radiating outward
    wrapper_leaves = [
        (cx - 7 * scale, cy + 2 * scale, 4.8 * scale, 3.4 * scale, 1),
        (cx + 7 * scale, cy + 2 * scale, 4.8 * scale, 3.4 * scale, 1),
        (cx - 5 * scale, cy - 3 * scale, 4.5 * scale, 3.6 * scale, 2),
        (cx + 5 * scale, cy - 3 * scale, 4.5 * scale, 3.6 * scale, 2),
        (cx, cy - 5 * scale, 5.2 * scale, 3.4 * scale, 2),
        (cx, cy + 4 * scale, 5.8 * scale, 3.2 * scale, 1),
    ]
    for lx, ly, rx, ry, _ in wrapper_leaves:
        c.ellipse(lx, ly, rx + 0.5, ry + 0.5, fill=RAMP_LEAF[0])
        c.shaded_ellipse(lx, ly, rx, ry, RAMP_LEAF)
        # Ruffled bright leaf edge flecks
        c.px(int(round(lx - rx * 0.45)), int(round(ly - ry * 0.45)), RAMP_LEAF[3])
        c.px(int(round(lx + rx * 0.35)), int(round(ly - ry * 0.35)), RAMP_LEAF[3])

    # Soft dark-green leaf fold shadow (never a black bullseye ring!)
    c.ellipse(cx, cy + 0.5, 5.6 * scale, 4.8 * scale, fill=RAMP_CABBAGE[0])
    # Plump layered jade-green cabbage heart
    c.shaded_ellipse(cx, cy, 5.0 * scale, 4.3 * scale, RAMP_CABBAGE)

    # Overlapping diagonal folded cabbage petals wrapping around the crown
    c.shaded_ellipse(cx - 2.0 * scale, cy - 0.5 * scale, 3.0 * scale, 2.8 * scale, RAMP_CABBAGE)
    c.shaded_ellipse(cx + 2.0 * scale, cy + 0.2 * scale, 2.8 * scale, 2.6 * scale, RAMP_CABBAGE)
    c.shaded_ellipse(cx, cy - 1.2 * scale, 3.0 * scale, 2.4 * scale, RAMP_CABBAGE)

    # Crisp diagonal leaf-edge fold highlights & gentle shadow creases (asymmetric, organic)
    for dx, dy in [(-2, -2), (-1, -1), (0, 0), (1, 1)]:
        c.px(int(round(cx + dx * scale)), int(round(cy + dy * scale)), RAMP_CABBAGE[0])
    for dx, dy in [(-2, -3), (-1, -2), (1, -2), (2, -1)]:
        c.px(int(round(cx + dx * scale)), int(round(cy + dy * scale)), RAMP_CABBAGE[3])
    # Subtle pale-jade heart highlight on top-left crown
    c.px(int(round(cx - 1 * scale)), int(round(cy - 2 * scale)), RAMP_CREAM_FOOD[3])
    c.px(int(round(cx + 1 * scale)), int(round(cy + 2 * scale)), RAMP_CABBAGE[1])


def draw_mature_cabbage() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 14.0)
    # Lush low ground wrapper leaves spreading across the plot
    for lx, ly, rx, ry in [(9, 36, 6.4, 3.6), (37, 36, 6.4, 3.6), (23, 37, 10.5, 3.8)]:
        c.ellipse(lx, ly, rx + 0.5, ry + 0.5, fill=RAMP_LEAF[0])
        c.shaded_ellipse(lx, ly, rx, ry, RAMP_LEAF)
    # Three staggered lush leafy cabbage rosettes (2 back-side + 1 larger front hero)
    _draw_cabbage_rosette(c, 14, 29, scale=0.88)
    _draw_cabbage_rosette(c, 32, 29, scale=0.88)
    _draw_cabbage_rosette(c, 23, 32, scale=1.02)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_CABBAGE + RAMP_CREAM_FOOD


def draw_mature_tomato() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 9.5)
    # Central bamboo stake
    c.rect(22, 6, 23, 41, fill=RAMP_WOOD[2])
    c.vline(23, 6, 41, RAMP_WOOD[1])
    # Bushy tomato vine foliage
    for bx, by, rx, ry in [(15, 29, 7.2, 6.0), (31, 28, 7.2, 6.0), (19, 19, 7.5, 6.2), (28, 19, 7.0, 5.8), (23, 12, 6.0, 5.0)]:
        c.shaded_ellipse(bx, by, rx, ry, RAMP_LEAF)
    # 5 ripe red tomatoes hanging on vine
    for tx, ty in [(14, 25), (30, 23), (18, 34), (27, 33), (22, 16)]:
        c.shaded_ellipse(tx, ty, 3.2, 3.0, RAMP_RED)
        c.px(tx - 1, ty - 1, SPEC_CREAM)
        c.px(tx, ty - 3, RAMP_LEAF[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_WOOD + RAMP_LEAF + RAMP_RED


def _draw_cucumber_leaf(c: ArtCanvas, cx: int, cy: int, flip: int = 1) -> None:
    """Draws a crisp angular/lobed cucumber vine leaf (not a round sphere)."""
    pts = [
        (cx, cy - 3),
        (cx + 4 * flip, cy - 2),
        (cx + 5 * flip, cy + 1),
        (cx + 2 * flip, cy + 3),
        (cx - 2 * flip, cy + 2),
        (cx - 4 * flip, cy),
    ]
    c.polygon(pts, RAMP_LEAF[2])
    c.line(cx - 2 * flip, cy + 1, cx + 3 * flip, cy - 1, RAMP_LEAF[3], thickness=1)
    c.px(cx + 3 * flip, cy + 2, RAMP_LEAF[1])
    c.px(cx, cy + 2, RAMP_LEAF[0])


def _draw_hanging_cucumber(c: ArtCanvas, x_top: int, y_top: int, length: int, curve_dx: int) -> None:
    """Draws a crisp elongated ribbed hanging cucumber with dark outline, warts, and blossom."""
    # Short woody-green stem attaching to trellis vine
    c.vline(x_top, y_top - 2, y_top - 1, RAMP_LEAF[1])
    # First pass: dark outline silhouette so cucumber pops clearly over bamboo/leaves
    for dy in range(length):
        t = dy / max(1, length - 1)
        ox = x_top + int(round(curve_dx * (t * t)))
        half_w = 1 if (dy == 0 or dy >= length - 2) else 2
        c.hline(ox - half_w - 1, ox + half_w + 1, y_top + dy, OUT_INK)
    c.hline(x_top - 1, x_top + 1, y_top - 1, OUT_INK)
    end_x = x_top + curve_dx
    c.hline(end_x - 1, end_x + 1, y_top + length, OUT_INK)

    # Second pass: ribbed cucumber body (bright left ridge, mid body, dark right rib)
    for dy in range(length):
        t = dy / max(1, length - 1)
        ox = x_top + int(round(curve_dx * (t * t)))
        half_w = 1 if (dy == 0 or dy >= length - 2) else 2
        c.hline(ox - half_w, ox + half_w, y_top + dy, RAMP_CABBAGE[2])
        c.px(ox - half_w, y_top + dy, RAMP_CABBAGE[3])
        c.px(ox + half_w, y_top + dy, RAMP_CABBAGE[1])
        # Lengthwise rib groove & subtle cucumber wart bumps
        if half_w >= 2:
            c.px(ox + 1, y_top + dy, RAMP_CABBAGE[1] if dy % 2 == 0 else RAMP_CABBAGE[0])
            if dy in (3, 6, 9):
                c.px(ox - 1, y_top + dy, RAMP_CABBAGE[3])
                c.px(ox, y_top + dy, RAMP_CABBAGE[0])
    # Tiny golden yellow cucumber blossom at the bottom tip
    c.px(end_x, y_top + length, RAMP_YELLOW_GOLD[3])
    c.px(end_x - 1, y_top + length + 1, RAMP_YELLOW_GOLD[2])
    c.px(end_x + 1, y_top + length + 1, RAMP_YELLOW_GOLD[2])


def draw_mature_cucumber() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 12.0)

    # Bamboo A-frame trellis (crisp slanted poles + horizontal crossbars + bamboo nodes)
    c.line(10, 41, 21, 6, RAMP_WOOD[1], thickness=2)
    c.line(9, 41, 20, 6, RAMP_WOOD[2], thickness=1)
    c.line(36, 41, 25, 6, RAMP_WOOD[1], thickness=2)
    c.line(35, 41, 24, 6, RAMP_WOOD[2], thickness=1)
    # Apex lashings
    c.rect(20, 5, 26, 7, fill=RAMP_WOOD[2])
    c.hline(20, 26, 7, RAMP_CHESTNUT[0])
    # Horizontal bamboo crossbars
    c.rect(14, 16, 32, 17, fill=RAMP_WOOD[2])
    c.hline(14, 32, 17, RAMP_WOOD[0])
    c.rect(11, 29, 35, 30, fill=RAMP_WOOD[2])
    c.hline(11, 35, 30, RAMP_WOOD[0])
    # Bamboo joint nodes
    for nx, ny in [(13, 33), (16, 23), (19, 12), (33, 33), (30, 23), (27, 12)]:
        c.hline(nx - 1, nx + 1, ny, RAMP_CHESTNUT[0])

    # Winding vine stems climbing up both poles and across upper crossbar
    c.line(12, 40, 15, 17, RAMP_LEAF[0], thickness=1)
    c.line(34, 40, 31, 17, RAMP_LEAF[0], thickness=1)
    c.line(15, 16, 23, 9, RAMP_LEAF[1], thickness=1)
    c.line(31, 16, 23, 9, RAMP_LEAF[1], thickness=1)
    c.hline(16, 30, 15, RAMP_LEAF[1])

    # Lobed vine leaves clustered on upper frame & sides (keeping middle A-frame open)
    for lx, ly, flp in [(13, 14, -1), (20, 9, -1), (26, 9, 1), (33, 14, 1), (11, 27, -1), (35, 27, 1), (23, 12, 1)]:
        _draw_cucumber_leaf(c, lx, ly, flp)

    # 3 prominent hanging elongated ribbed cucumbers dangling inside the A-frame
    _draw_hanging_cucumber(c, 16, 19, length=11, curve_dx=-1)
    _draw_hanging_cucumber(c, 23, 15, length=12, curve_dx=0)
    _draw_hanging_cucumber(c, 30, 19, length=11, curve_dx=1)

    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_WOOD + RAMP_LEAF + RAMP_CABBAGE + RAMP_YELLOW_GOLD


def draw_mature_potato() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 13.0)
    # Leafy potato bush haulm
    for bx, by, rx, ry in [(14, 27, 7.2, 5.5), (32, 27, 7.2, 5.5), (23, 21, 8.8, 6.2), (19, 28, 6.5, 5.0), (27, 28, 6.5, 5.0)]:
        c.shaded_ellipse(bx, by, rx, ry, RAMP_LEAF)
    # Tiny cream potato blossoms on top
    for fx, fy in [(18, 17), (26, 16), (22, 20)]:
        c.px(fx, fy, SPEC_CREAM)
        c.px(fx + 1, fy, RAMP_YELLOW_GOLD[3])
    # 3 plump russet potatoes peeking out of the soil mound at base
    for px, py, rx, ry in [(14, 38, 4.2, 3.0), (24, 39, 4.6, 3.2), (32, 37, 3.8, 2.8)]:
        c.shaded_ellipse(px, py, rx, ry, RAMP_CHESTNUT)
        c.px(px - 1, py - 1, RAMP_YELLOW_GOLD[2])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_YELLOW_GOLD


def draw_mature_apple() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _draw_sapling_base(c, RAMP_LEAF, trunk_top_y=26, base_y=42)
    for fx, fy in [(13, 18), (22, 11), (31, 17), (17, 24), (27, 23)]:
        c.shaded_ellipse(fx, fy, 2.8, 2.8, RAMP_RED)
        c.px(fx - 1, fy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_RED


def draw_mature_pear() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    blobs = [(15, 20, 7.8, 6.5), (31, 20, 7.8, 6.5), (23, 12, 8.2, 7.2), (23, 21, 8.5, 6.2)]
    _draw_sapling_base(c, RAMP_LEAF, trunk_top_y=27, base_y=42, canopy_blobs=blobs)
    for fx, fy in [(14, 21), (23, 13), (31, 20), (20, 25), (27, 25)]:
        c.shaded_ellipse(fx, fy - 1, 1.8, 1.8, RAMP_YELLOW_GOLD)
        c.shaded_ellipse(fx, fy + 1, 2.5, 2.3, RAMP_YELLOW_GOLD)
        c.px(fx - 1, fy, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_YELLOW_GOLD


def draw_mature_banana() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 8.0)
    # Thick tropical green-brown pseudostem
    c.rect(20, 21, 25, 41, fill=RAMP_LEAF[1])
    c.vline(21, 21, 41, RAMP_LEAF[2])
    c.vline(25, 21, 41, RAMP_CHESTNUT[1])
    # Gracefully arching tropical banana fronds
    c.polygon([(22, 21), (12, 12), (5, 16), (11, 18), (20, 23)], RAMP_LEAF[2])
    c.polygon([(24, 21), (34, 12), (41, 16), (35, 18), (26, 23)], RAMP_LEAF[1])
    c.polygon([(22, 19), (14, 7), (9, 10), (16, 12), (22, 20)], RAMP_LEAF[3])
    c.polygon([(24, 19), (32, 7), (37, 10), (30, 12), (24, 20)], RAMP_LEAF[2])
    c.polygon([(21, 23), (10, 23), (7, 27), (14, 26), (21, 25)], RAMP_LEAF[1])
    c.polygon([(25, 23), (36, 23), (39, 27), (32, 26), (25, 25)], RAMP_LEAF[0])
    # Hanging golden banana hand on front-right of stem
    for by_off in (0, 3, 6):
        c.line(25, 23 + by_off, 31, 26 + by_off, RAMP_YELLOW_GOLD[2], thickness=2)
        c.px(27, 24 + by_off, RAMP_YELLOW_GOLD[3])
        c.px(28, 24 + by_off, RAMP_YELLOW_GOLD[3])
    c.px(25, 33, RAMP_RED[1])  # banana flower bud
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_YELLOW_GOLD + RAMP_RED


def draw_mature_grape() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 11.0)
    # Sturdy wooden T-trellis posts
    c.rect(12, 10, 14, 41, fill=RAMP_WOOD[1])
    c.vline(12, 10, 41, RAMP_WOOD[2])
    c.rect(32, 10, 34, 41, fill=RAMP_WOOD[1])
    c.vline(32, 10, 41, RAMP_WOOD[2])
    c.rect(7, 9, 38, 12, fill=RAMP_WOOD[2])
    c.hline(7, 38, 12, RAMP_WOOD[0])
    # Leafy canopy draped along top bar
    for bx, by, rx, ry in [(11, 13, 6.5, 4.8), (20, 11, 7.5, 5.2), (28, 12, 7.5, 5.0), (36, 14, 6.2, 4.5)]:
        c.shaded_ellipse(bx, by, rx, ry, RAMP_LEAF)
    # 4 hanging clusters of purple grapes
    for gx, gy in [(14, 20), (21, 19), (28, 20), (34, 21)]:
        for dx, dy in [(-1, 0), (1, 0), (0, 2), (-1, 3), (1, 3), (0, 5)]:
            c.disc(gx + dx, gy + dy, 1.4, RAMP_GRAPE[2])
            c.px(gx + dx, gy + dy - 1, RAMP_GRAPE[3])
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_WOOD + RAMP_LEAF + RAMP_GRAPE


def draw_mature_peach() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _draw_sapling_base(c, RAMP_LEAF, trunk_top_y=26, base_y=42)
    for fx, fy in [(14, 18), (24, 12), (32, 19), (18, 24), (28, 24)]:
        c.shaded_ellipse(fx, fy, 2.8, 2.7, RAMP_PEACH)
        c.px(fx - 1, fy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_LEAF + RAMP_PEACH


def draw_mature_persimmon() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    # Autumn-golden persimmon sapling with fiery orange persimmons
    _draw_sapling_base(c, RAMP_AUTUMN_LEAF, trunk_top_y=26, base_y=42)
    for fx, fy in [(13, 19), (22, 12), (32, 18), (17, 25), (27, 24)]:
        c.shaded_ellipse(fx, fy, 3.0, 2.5, RAMP_ORANGE)
        c.hline(fx - 1, fx + 1, fy - 2, RAMP_LEAF[1])
        c.px(fx - 1, fy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_AUTUMN_LEAF + RAMP_ORANGE + RAMP_LEAF


def draw_mature_orange() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _draw_sapling_base(c, RAMP_ENAMEL_GREEN, trunk_top_y=26, base_y=42)
    for fx, fy in [(14, 17), (23, 12), (31, 18), (18, 23), (27, 24), (23, 20)]:
        c.shaded_ellipse(fx, fy, 2.7, 2.6, RAMP_ORANGE)
        c.px(fx - 1, fy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_ENAMEL_GREEN + RAMP_ORANGE


def draw_mature_plum() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    # Deep blue-forest foliage so fresh jade-celadon plums pop crisply!
    plum_canopy = ["#12261E", "#1E3E30", "#2F5C46", "#457A5E"]
    _draw_sapling_base(c, plum_canopy, trunk_top_y=26, base_y=42)
    for fx, fy in [(13, 18), (21, 12), (29, 14), (33, 20), (17, 24), (27, 24)]:
        c.disc(fx, fy, 3.2, OUT_INK)
        c.shaded_ellipse(fx, fy, 2.5, 2.7, RAMP_PLUM_GREEN)
        c.px(fx - 1, fy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + plum_canopy + RAMP_PLUM_GREEN


def draw_mature_loquat() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _draw_sapling_base(c, RAMP_ENAMEL_GREEN, trunk_top_y=26, base_y=42)
    # Hanging clusters of 2-3 golden loquats
    for cx, cy in [(14, 20), (23, 14), (31, 21), (20, 26)]:
        for dx, dy in [(-1, 0), (2, 0), (0, 2)]:
            c.shaded_ellipse(cx + dx, cy + dy, 1.8, 2.1, RAMP_YELLOW_GOLD)
            c.px(cx + dx, cy + dy - 1, SPEC_CREAM)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_ENAMEL_GREEN + RAMP_YELLOW_GOLD


def _draw_lobed_vine_leaf(c: ArtCanvas, cx: int, cy: int, flip: int = 1) -> None:
    """Draws a crisp flat lobed palmate watermelon vine leaf (not a round ball)."""
    pts = [
        (cx, cy - 4),
        (cx + 2 * flip, cy - 2),
        (cx + 5 * flip, cy - 2),
        (cx + 4 * flip, cy + 1),
        (cx + 5 * flip, cy + 3),
        (cx + 1 * flip, cy + 2),
        (cx - 2 * flip, cy + 3),
        (cx - 4 * flip, cy + 1),
        (cx - 3 * flip, cy - 2),
    ]
    # Dark outer leaf contour
    c.polygon(pts, RAMP_LEAF[1])
    # Diagonal organic palmate veins & bright upper-left blade highlight
    c.line(cx - 2 * flip, cy + 1, cx + 3 * flip, cy - 1, RAMP_LEAF[2], thickness=1)
    c.line(cx - 1 * flip, cy + 1, cx, cy - 3, RAMP_LEAF[2], thickness=1)
    c.px(cx - 2 * flip, cy - 1, RAMP_LEAF[3])
    c.px(cx - 1 * flip, cy - 2, RAMP_LEAF[3])
    c.px(cx + 3 * flip, cy + 2, RAMP_LEAF[0])


def _draw_striped_watermelon(c: ArtCanvas, mx: int, my: int, rx: float, ry: float) -> None:
    """Draws a plump oval dark-green striped watermelon with crisp outline and curved stripes."""
    # Dark separation outline around melon so it stands cleanly in front of ground vines
    c.ellipse(mx, my, rx + 0.9, ry + 0.9, fill=OUT_INK)
    c.shaded_ellipse(mx, my, rx, ry, RAMP_WATERMELON_RIND)
    # Curved longitudinal dark-green jagged stripes following melon surface
    y_min = int(my - ry) + 1
    y_max = int(my + ry) - 1
    for y in range(y_min, y_max + 1):
        ny = (y - my) / ry
        # Bow stripes outward near equator and converge near top/bottom poles
        bow = max(0.25, (1.0 - ny * ny) ** 0.5)
        for s_frac in (-0.58, -0.18, 0.22, 0.60):
            sx = int(round(mx + s_frac * rx * bow))
            # Subtle organic stripe tooth every 2px
            jag = 1 if (y & 1) == 0 else 0
            for dx in (0, jag):
                px = sx + dx
                nx = (px - mx) / rx
                if nx * nx + ny * ny <= 0.92:
                    c.px(px, y, RAMP_WATERMELON_RIND[0])
    # Top-left glossy rind highlight
    c.px(mx - int(rx * 0.42), my - int(ry * 0.42), RAMP_WATERMELON_RIND[3])
    c.px(mx - int(rx * 0.42) + 1, my - int(ry * 0.42), RAMP_WATERMELON_RIND[3])
    c.px(mx - int(rx * 0.42), my - int(ry * 0.42) + 1, RAMP_WATERMELON_RIND[3])
    # Short woody stem nub at top
    c.px(mx, int(my - ry) - 1, RAMP_WOOD[1])
    c.px(mx + 1, int(my - ry) - 1, RAMP_LEAF[1])


def draw_mature_watermelon() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(46, 46)
    _soil_collar(c, 23, 42, 15.0)
    # Sprawling ground vine stems & curling tendrils creeping across soil
    c.line(7, 34, 39, 34, RAMP_LEAF[1], thickness=1)
    c.line(11, 33, 21, 26, RAMP_LEAF[0], thickness=1)
    c.line(21, 26, 34, 31, RAMP_LEAF[1], thickness=1)
    # Curly vine tendrils at left and right tips
    for tx, ty in [(6, 32), (5, 33), (6, 35), (40, 32), (41, 33), (40, 35)]:
        c.px(tx, ty, RAMP_LEAF[2])
    # Crisp lobed vine leaves tucked behind & between the melons (no round spheres or yellow top blob!)
    for lx, ly, flp in [(10, 29, -1), (20, 25, -1), (29, 26, 1), (37, 30, 1), (24, 32, 1)]:
        _draw_lobed_vine_leaf(c, lx, ly, flp)
    # Two plump oval striped watermelons resting on the soil
    _draw_striped_watermelon(c, 31, 35, 6.4, 4.6)
    _draw_striped_watermelon(c, 16, 36, 7.6, 5.2)
    c.apply_outline(OUT_INK, connectivity=4)
    return c, BASE_OUTLINES + RAMP_CHESTNUT + RAMP_WOOD + RAMP_LEAF + RAMP_WATERMELON_RIND


def draw_chestnut_bush() -> tuple[ArtCanvas, list[str]]:
    c = ArtCanvas(64, 64)
    # Woody lower shrub branches anchored at y=55..59 (NO baked-in blue puddle shadow!)
    c.ellipse(32, 57, 12.0, 2.5, fill=RAMP_CHESTNUT[0])
    for x0, y0, x1, y1 in [(32, 57, 22, 42), (32, 57, 32, 39), (32, 57, 42, 42)]:
        c.line(x0, y0, x1, y1, RAMP_WOOD[1], thickness=3)
        c.line(x0 - 1, y0, x1 - 1, y1, RAMP_WOOD[2], thickness=1)

    # Lush autumn chestnut shrub canopy (olive green + autumn amber clusters)
    green_blobs = [
        (17, 38, 10.5, 8.5), (47, 38, 10.5, 8.5),
        (23, 27, 11.5, 9.0), (41, 27, 11.5, 9.0),
        (32, 20, 12.5, 9.5), (32, 34, 13.0, 9.5),
    ]
    for bx, by, rx, ry in green_blobs:
        c.shaded_ellipse(bx, by, rx, ry, RAMP_LEAF)
    autumn_blobs = [
        (19, 32, 7.5, 6.0), (44, 31, 7.5, 6.0), (32, 24, 8.5, 6.5),
    ]
    for bx, by, rx, ry in autumn_blobs:
        c.shaded_ellipse(bx, by, rx, ry, RAMP_AUTUMN_LEAF)

    # 5 spiky burrs & glossy chestnuts nestled in foliage
    burr_spots = [(18, 34), (30, 23), (43, 30), (26, 40), (38, 41)]
    for bx, by in burr_spots:
        c.shaded_ellipse(bx, by, 3.6, 3.2, RAMP_AUTUMN_LEAF)
        c.px(bx - 3, by - 2, RAMP_AUTUMN_LEAF[2])
        c.px(bx + 3, by - 2, RAMP_AUTUMN_LEAF[2])
        c.px(bx, by - 4, RAMP_AUTUMN_LEAF[3])
        # Glossy mahogany chestnut peeking out
        c.shaded_ellipse(bx + 1, by + 1, 2.2, 2.0, RAMP_CHESTNUT)
        c.px(bx, by, SPEC_CREAM)

    c.apply_outline(OUT_INK, connectivity=4)
    pal = BASE_OUTLINES + RAMP_WOOD + RAMP_LEAF + RAMP_AUTUMN_LEAF + RAMP_CHESTNUT
    return c, pal


FARM_BUILDERS = [
    ("soil_tilled", lambda: _draw_soil_bed(False)),
    ("soil_wet", lambda: _draw_soil_bed(True)),
    ("crop_seeds", draw_crop_seeds),
    ("crop_sprout", draw_crop_sprout),
    ("crop_growing", draw_crop_growing),
    ("crop_mature_veg", draw_mature_veg),
    ("crop_mature_cabbage", draw_mature_cabbage),
    ("crop_mature_tomato", draw_mature_tomato),
    ("crop_mature_cucumber", draw_mature_cucumber),
    ("crop_mature_potato", draw_mature_potato),
    ("crop_mature_apple", draw_mature_apple),
    ("crop_mature_pear", draw_mature_pear),
    ("crop_mature_banana", draw_mature_banana),
    ("crop_mature_grape", draw_mature_grape),
    ("crop_mature_peach", draw_mature_peach),
    ("crop_mature_persimmon", draw_mature_persimmon),
    ("crop_mature_orange", draw_mature_orange),
    ("crop_mature_plum", draw_mature_plum),
    ("crop_mature_loquat", draw_mature_loquat),
    ("crop_mature_watermelon", draw_mature_watermelon),
    ("chestnut_bush", draw_chestnut_bush),
]


def build_all_farm(out_dir: str = FARM_OUT_DIR) -> list[dict]:
    os.makedirs(out_dir, exist_ok=True)
    results: list[dict] = []
    for name, fn in FARM_BUILDERS:
        canvas, pal = fn()
        # Procedural ArtCanvas sprites are drawn on pure transparency with exact palette colors
        res = canvas.export(
            os.path.join(out_dir, f"{name}.png"),
            upscale=2,
            palette_hex=pal,
        )
        results.append({"id": name, **res})
    return results


if __name__ == "__main__":
    reports = build_all_farm()
    print(f"Built {len(reports)} farm sprites in {FARM_OUT_DIR}:")
    for r in reports:
        print(
            f"  {r['id']:23s} size={r['size']} block={r['block_scale']}x "
            f"colors={r['uniq_colors']:2d} semi_a={r['semi_alpha']} pale={r['outer_pale']}"
        )
