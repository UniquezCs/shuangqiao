#!/usr/bin/env python3
"""
Reusable 1:1 Pixel-Art Generation, Outline, Palette Quantization & Audit Pipeline for Shuangqiao.

Anchors every asset to the protagonist's (`assets/sprites_2d/player/*.png`) visual standard:
- Crisp dark outlines (`#040406`, `#14151B`, `#202328`)
- Tailored <= 32-color palettes per asset snapped in CIE-Lab via `tools/perfect_pixel.py:snap_to_palette`
- Zero anti-aliased fringe (`purify_outer_fringe`), binary alpha (0 or 255), zero outer pale pixels
- Exact integer NEAREST upscaling (4x for 32x32 UI/item icons -> 128x128; 2x for world sprites)
"""

from __future__ import annotations

import os
import sys
from typing import Callable, Iterable

import numpy as np
from PIL import Image

TOOLS_DIR = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ROOT_DIR = os.path.dirname(TOOLS_DIR)
if TOOLS_DIR not in sys.path:
    sys.path.insert(0, TOOLS_DIR)

from perfect_pixel import purify_outer_fringe, snap_to_palette  # noqa: E402
from master_palette_64 import (  # noqa: E402
    PALETTE_MASTER_64,
    PALETTE_MASTER_64_SET,
    audit_palette_compliance,
    get_subset_limit,
)

# ---------------------------------------------------------------------------
# Protagonist-Anchored Canonical Outlines & Shared Material Color Ramps
# ---------------------------------------------------------------------------
OUT_BLACK = "#040406"
OUT_INK = "#14151B"
OUT_SLATE = "#202328"
OUT_CHARCOAL = "#32353C"
SPEC_CREAM = "#F2ECE4"

BG_CREAM = (255, 248, 234)

# Shared material 4-tone / 5-tone ramps (deep shadow -> mid -> lit -> highlight)
RAMP_WOOD = ["#462A16", "#664024", "#946036", "#C48F5A"]
RAMP_KRAFT = ["#5E3D22", "#8E633D", "#B88A5A", "#D8B486", "#EBDCB8"]
RAMP_IRON = ["#32353C", "#545E6A", "#7B8694", "#AEB8C4"]
RAMP_TIN = ["#444B56", "#7E8C99", "#B4C0CC", "#DCE3EA"]
RAMP_ENAMEL_GREEN = ["#1B3822", "#2D5D34", "#46894A", "#74B86E"]
RAMP_LEAF = ["#1B3B1E", "#2C632B", "#4B943D", "#82C85B"]
RAMP_AUTUMN_LEAF = ["#4B3618", "#7B5720", "#B4832E", "#DFB34B"]

# Produce / Item color ramps
RAMP_RED = ["#6A1418", "#AC2224", "#DE3E35", "#F77E68"]          # apple, tomato, watermelon flesh
RAMP_PEACH = ["#8E2D3C", "#CC5662", "#F19088", "#FAD0BE"]        # peach blush
RAMP_ORANGE = ["#7A280C", "#C44A16", "#F07A22", "#FFB24C"]       # orange, persimmon
RAMP_YELLOW_GOLD = ["#7C4A12", "#B87A20", "#E4AF36", "#F8DA6C"]  # banana, pear, loquat, seeds
RAMP_PLUM_GREEN = ["#204524", "#3B7738", "#65AA54", "#A4DC7E"]   # plum (青梅 jade green)
RAMP_GRAPE = ["#2E1842", "#552D78", "#814AA8", "#B684DA"]        # grape
RAMP_CABBAGE = ["#224E2A", "#3D8044", "#6AB666", "#B0E498"]      # cabbage, cucumber
RAMP_CHESTNUT = ["#3B1D12", "#6A3620", "#9A5834", "#CA8854"]     # chestnut, potato, bark/trunk
RAMP_CREAM_FOOD = ["#6B543E", "#A68968", "#DAC4A0", "#F5EAD2"]   # soy milk, bun, label, pages
RAMP_BLUE_RETRO = ["#1B2A48", "#2E4A7A", "#4D76B4", "#82B0E2"]   # study book, cassette, fertilizer
RAMP_WATERMELON_RIND = ["#14331A", "#23572A", "#3D8641", "#6DBD64"]

# Soil ramps (10 colors each, crisp top-down tilled ridges)
SOIL_DRY_PALETTE = [
    OUT_SLATE, "#382214", "#50311E", "#6B442A", "#885937",
    "#A67248", "#BF8C5D", "#D19E6E", "#5E4634", "#7C5E46",
]
SOIL_WET_PALETTE = [
    OUT_INK, "#1F1410", "#2F1E18", "#412A22", "#55382C",
    "#6B4839", "#7F5846", "#3E322C", "#5D4B43", "#786258",
]


def hex_to_rgba(hx: str, alpha: int = 255) -> tuple[int, int, int, int]:
    h = hx.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16), alpha)


def dedup_palette(colors: Iterable[str], max_colors: int = 32) -> list[str]:
    seen: list[str] = []
    for c in colors:
        cu = c.upper()
        if not cu.startswith("#"):
            cu = "#" + cu
        if cu not in seen:
            seen.append(cu)
    if len(seen) > max_colors:
        raise ValueError(f"Palette exceeds {max_colors} colors: {len(seen)} -> {seen}")
    return seen


def count_outer_pale_pixels(img: Image.Image) -> int:
    """Matches `tools/build_player_scheme_a.py:_count_outer_pale_pixels`."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return 0
    trans = ~fg
    adj = np.zeros_like(fg)
    adj[1:, :] |= trans[:-1, :]
    adj[:-1, :] |= trans[1:, :]
    adj[:, 1:] |= trans[:, :-1]
    adj[:, :-1] |= trans[:, 1:]
    rgb = arr[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    chroma = np.max(rgb, axis=2) - np.min(rgb, axis=2)
    dist = np.linalg.norm(rgb - np.array(BG_CREAM, dtype=np.float32)[None, None, :], axis=2)
    pale = fg & adj & (
        ((luma >= 182.0) & (chroma <= 34.0) & (dist <= 80.0))
        | ((luma >= 205.0) & (chroma <= 34.0))
    )
    return int(np.sum(pale))


def detect_exact_block_scale(img: Image.Image) -> int:
    """Returns largest exact integer grid scale (4, 2, 1) dividing image cleanly into uniform blocks."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    h, w, _ = arr.shape
    for s in (4, 2):
        if w % s == 0 and h % s == 0:
            blocks = arr.reshape(h // s, s, w // s, s, 4)
            if np.all(blocks == blocks[:, :1, :, :1, :]):
                return s
    return 1


def audit_png(
    path: str,
    expected_size: tuple[int, int] | None = None,
    expected_block: int | None = None,
    max_colors: int = 32,
    check_master_palette: bool = False,
    rel_path: str | None = None,
) -> dict:
    img = Image.open(path).convert("RGBA")
    arr = np.array(img, dtype=np.uint8)
    alpha = arr[:, :, 3]
    semi_alpha = int(np.sum((alpha > 0) & (alpha < 255)))
    fg = alpha == 255
    if np.any(fg):
        uniq_colors = int(len(np.unique(arr[:, :, :3][fg], axis=0)))
    else:
        uniq_colors = 0
    outer_pale = count_outer_pale_pixels(img)
    block_scale = detect_exact_block_scale(img)

    errors: list[str] = []
    if expected_size is not None and img.size != expected_size:
        errors.append(f"size={img.size} != {expected_size}")
    if expected_block is not None and block_scale < expected_block:
        errors.append(f"block_scale={block_scale}x < {expected_block}x")
    if uniq_colors > max_colors:
        errors.append(f"uniq_colors={uniq_colors} > {max_colors}")
    if semi_alpha != 0:
        errors.append(f"semi_alpha={semi_alpha} != 0")
    if outer_pale != 0:
        errors.append(f"outer_pale={outer_pale} != 0")

    res = {
        "path": path,
        "size": img.size,
        "uniq_colors": uniq_colors,
        "semi_alpha": semi_alpha,
        "outer_pale": outer_pale,
        "block_scale": block_scale,
        "ok": len(errors) == 0,
        "errors": errors,
    }
    if check_master_palette:
        comp = audit_palette_compliance(img, rel_path=rel_path or path)
        res["palette_compliance"] = comp
        if not comp["subset_ok"]:
            errors.append(f"subset={comp['unique_colors']} > {comp['subset_limit']}")
        if not comp["exception_budget_ok"]:
            if comp["unregistered_colors"]:
                errors.append(f"unregistered_colors={comp['unregistered_colors']}")
            else:
                errors.append(f"exceptions={comp['out_of_master_count']} > {comp['max_exceptions']}")
        res["ok"] = len(errors) == 0
    return res


class ArtCanvas:
    """1:1 art-pixel drawing surface with crisp integer primitives, outline pass, and palette locking."""

    def __init__(self, width: int, height: int) -> None:
        self.w = int(width)
        self.h = int(height)
        self.buf = np.zeros((self.h, self.w, 4), dtype=np.uint8)

    def in_bounds(self, x: int, y: int) -> bool:
        return 0 <= x < self.w and 0 <= y < self.h

    def is_opaque(self, x: int, y: int) -> bool:
        return self.in_bounds(x, y) and self.buf[y, x, 3] > 0

    def get(self, x: int, y: int) -> tuple[int, int, int, int]:
        if not self.in_bounds(x, y):
            return (0, 0, 0, 0)
        p = self.buf[y, x]
        return (int(p[0]), int(p[1]), int(p[2]), int(p[3]))

    def px(self, x: int, y: int, col: str | tuple[int, int, int, int]) -> None:
        ix, iy = int(round(x)), int(round(y))
        if not self.in_bounds(ix, iy):
            return
        rgba = hex_to_rgba(col) if isinstance(col, str) else col
        self.buf[iy, ix] = rgba

    def clear_px(self, x: int, y: int) -> None:
        ix, iy = int(round(x)), int(round(y))
        if self.in_bounds(ix, iy):
            self.buf[iy, ix] = (0, 0, 0, 0)

    def hline(self, x0: int, x1: int, y: int, col: str | tuple[int, int, int, int]) -> None:
        a, b = min(int(x0), int(x1)), max(int(x0), int(x1))
        for x in range(a, b + 1):
            self.px(x, y, col)

    def vline(self, x: int, y0: int, y1: int, col: str | tuple[int, int, int, int]) -> None:
        a, b = min(int(y0), int(y1)), max(int(y0), int(y1))
        for y in range(a, b + 1):
            self.px(x, y, col)

    def rect(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        fill: str | tuple[int, int, int, int] | None = None,
        outline: str | tuple[int, int, int, int] | None = None,
    ) -> None:
        ax, bx = min(int(x0), int(x1)), max(int(x0), int(x1))
        ay, by = min(int(y0), int(y1)), max(int(y0), int(y1))
        if fill is not None:
            for y in range(ay, by + 1):
                for x in range(ax, bx + 1):
                    self.px(x, y, fill)
        if outline is not None:
            self.hline(ax, bx, ay, outline)
            self.hline(ax, bx, by, outline)
            self.vline(ax, ay, by, outline)
            self.vline(bx, ay, by, outline)

    def line(
        self,
        x0: int,
        y0: int,
        x1: int,
        y1: int,
        col: str | tuple[int, int, int, int],
        thickness: int = 1,
    ) -> None:
        ix0, iy0 = int(round(x0)), int(round(y0))
        ix1, iy1 = int(round(x1)), int(round(y1))
        dx = abs(ix1 - ix0)
        dy = -abs(iy1 - iy0)
        sx = 1 if ix0 < ix1 else -1
        sy = 1 if iy0 < iy1 else -1
        err = dx + dy
        r = max(0, (thickness - 1) // 2)
        while True:
            if thickness <= 1:
                self.px(ix0, iy0, col)
            else:
                for oy in range(-r, r + 1):
                    for ox in range(-r, r + 1):
                        if ox * ox + oy * oy <= r * r + 1:
                            self.px(ix0 + ox, iy0 + oy, col)
            if ix0 == ix1 and iy0 == iy1:
                break
            e2 = 2 * err
            if e2 >= dy:
                err += dy
                ix0 += sx
            if e2 <= dx:
                err += dx
                iy0 += sy

    def disc(
        self,
        cx: float,
        cy: float,
        r: float,
        col: str | tuple[int, int, int, int],
    ) -> None:
        self.ellipse(cx, cy, r, r, fill=col)

    def ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        fill: str | tuple[int, int, int, int] | None = None,
        outline: str | tuple[int, int, int, int] | None = None,
    ) -> None:
        if rx <= 0 or ry <= 0:
            return
        x0 = max(0, int(np.floor(cx - rx - 1)))
        x1 = min(self.w - 1, int(np.ceil(cx + rx + 1)))
        y0 = max(0, int(np.floor(cy - ry - 1)))
        y1 = min(self.h - 1, int(np.ceil(cy + ry + 1)))
        inside = np.zeros((self.h, self.w), dtype=bool)
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                nx = (x - cx) / rx
                ny = (y - cy) / ry
                if nx * nx + ny * ny <= 1.0:
                    inside[y, x] = True
                    if fill is not None:
                        self.px(x, y, fill)
        if outline is not None:
            for y in range(y0, y1 + 1):
                for x in range(x0, x1 + 1):
                    if not inside[y, x]:
                        continue
                    is_edge = (
                        x == 0 or x == self.w - 1 or y == 0 or y == self.h - 1
                        or not inside[y - 1, x] or not inside[y + 1, x]
                        or not inside[y, x - 1] or not inside[y, x + 1]
                    )
                    if is_edge:
                        self.px(x, y, outline)

    def shaded_ellipse(
        self,
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp4: list[str],
        light_offset: tuple[float, float] = (-0.32, -0.35),
        dither: bool = True,
    ) -> None:
        """Draws a crisp 4-tone top-left-lit shaded pixel ellipse."""
        if rx <= 0 or ry <= 0:
            return
        x0 = max(0, int(np.floor(cx - rx - 1)))
        x1 = min(self.w - 1, int(np.ceil(cx + rx + 1)))
        y0 = max(0, int(np.floor(cy - ry - 1)))
        y1 = min(self.h - 1, int(np.ceil(cy + ry + 1)))
        lx, ly = light_offset
        for y in range(y0, y1 + 1):
            for x in range(x0, x1 + 1):
                nx = (x - cx) / rx
                ny = (y - cy) / ry
                if nx * nx + ny * ny > 1.0:
                    continue
                # Distance from highlight center (top-left)
                ld = ((nx - lx) ** 2 + (ny - ly) ** 2) ** 0.5
                # Add subtle Bayer 2x2 dither
                bayer = 0.06 if (dither and ((x + y) & 1) == 0) else (-0.06 if dither else 0.0)
                v = ld + bayer
                if v < 0.34:
                    col = ramp4[3]
                elif v < 0.72:
                    col = ramp4[2]
                elif v < 1.12:
                    col = ramp4[1]
                else:
                    col = ramp4[0]
                self.px(x, y, col)

    def polygon(self, pts: list[tuple[float, float]], col: str | tuple[int, int, int, int]) -> None:
        if len(pts) < 3:
            return
        ys = [p[1] for p in pts]
        min_y = max(0, int(np.floor(min(ys))))
        max_y = min(self.h - 1, int(np.ceil(max(ys))))
        n = len(pts)
        for y in range(min_y, max_y + 1):
            py = y + 0.5
            xs: list[float] = []
            for i in range(n):
                x1, y1 = pts[i]
                x2, y2 = pts[(i + 1) % n]
                if (y1 <= py < y2) or (y2 <= py < y1):
                    x_int = x1 + (py - y1) * (x2 - x1) / (y2 - y1)
                    xs.append(x_int)
            xs.sort()
            for k in range(0, len(xs) - 1, 2):
                a = max(0, int(np.floor(xs[k])))
                b = min(self.w - 1, int(np.ceil(xs[k + 1])))
                for x in range(a, b + 1):
                    self.px(x, y, col)

    def shade_mask(
        self,
        mask_fn: Callable[[int, int], bool],
        cx: float,
        cy: float,
        rx: float,
        ry: float,
        ramp4: list[str],
        light_offset: tuple[float, float] = (-0.32, -0.35),
        dither: bool = True,
    ) -> None:
        lx, ly = light_offset
        for y in range(self.h):
            for x in range(self.w):
                if not mask_fn(x, y):
                    continue
                nx = (x - cx) / max(1.0, rx)
                ny = (y - cy) / max(1.0, ry)
                ld = ((nx - lx) ** 2 + (ny - ly) ** 2) ** 0.5
                bayer = 0.06 if (dither and ((x + y) & 1) == 0) else (-0.06 if dither else 0.0)
                v = ld + bayer
                if v < 0.34:
                    col = ramp4[3]
                elif v < 0.72:
                    col = ramp4[2]
                elif v < 1.12:
                    col = ramp4[1]
                else:
                    col = ramp4[0]
                self.px(x, y, col)

    def apply_outline(
        self,
        outline_hex: str = OUT_INK,
        connectivity: int = 4,
        preserve_existing: bool = True,
    ) -> None:
        """Draws a crisp 1-art-px dark outline on transparent neighbors of current opaque pixels."""
        fg = self.buf[:, :, 3] > 0
        if not np.any(fg):
            return
        dil = np.zeros_like(fg)
        dil[1:, :] |= fg[:-1, :]
        dil[:-1, :] |= fg[1:, :]
        dil[:, 1:] |= fg[:, :-1]
        dil[:, :-1] |= fg[:, 1:]
        if connectivity == 8:
            dil[1:, 1:] |= fg[:-1, :-1]
            dil[1:, :-1] |= fg[:-1, 1:]
            dil[:-1, 1:] |= fg[1:, :-1]
            dil[:-1, :-1] |= fg[1:, 1:]
        outline_mask = dil & (~fg) if preserve_existing else (dil & (~fg))
        rgba = hex_to_rgba(outline_hex)
        ys, xs = np.where(outline_mask)
        for y, x in zip(ys.tolist(), xs.tolist()):
            self.buf[y, x] = rgba

    def to_image_1x(self) -> Image.Image:
        return Image.fromarray(self.buf.copy(), mode="RGBA")

    def finalize(
        self,
        upscale: int,
        palette_hex: list[str],
        run_fringe_purify: bool = False,
    ) -> Image.Image:
        pal = dedup_palette(palette_hex, max_colors=32)
        img_1x = self.to_image_1x()
        if run_fringe_purify:
            img_1x = purify_outer_fringe(img_1x, bg_rgb=BG_CREAM, max_passes=2)
        img_1x = snap_to_palette(img_1x, pal)
        if upscale > 1:
            return img_1x.resize((self.w * upscale, self.h * upscale), Image.Resampling.NEAREST)
        return img_1x

    def export(
        self,
        out_path: str,
        upscale: int,
        palette_hex: list[str],
        run_fringe_purify: bool = False,
    ) -> dict:
        os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
        final_img = self.finalize(upscale=upscale, palette_hex=palette_hex, run_fringe_purify=run_fringe_purify)
        final_img.save(out_path, format="PNG")
        res = audit_png(
            out_path,
            expected_size=(self.w * upscale, self.h * upscale),
            expected_block=upscale,
            max_colors=32,
        )
        if not res["ok"]:
            raise RuntimeError(f"Asset QA gate failed for {out_path}: {res['errors']}")
        return res
