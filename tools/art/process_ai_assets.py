#!/usr/bin/env python3
"""
Universal AI-to-Pixel Post-Processor for Shuangqiao non-character assets (Phases 2–4):
- Items, seeds, soils, crops (36 items + 21 farm)
- Buildings, town props, furniture, yard/mountain structures, ground tiles, maps, UI & minimap

Strictly post-processes real `image-generator` outputs via `tools/perfect_pixel.py`:
  1. `slice-grid`     Valley-slices a C x R AI sprite sheet, removes #FFF8EA backdrop, quantizes each cell
                      onto a crisp 1:1 pixel grid, locks <= 32 opaque colors (`semi_alpha=0, outer_pale=0`),
                      and scales cleanly (`NEAREST`) to exact target `W x H`.
  2. `single-sprite`  Quantizes a single AI building/prop/blanket/UI sprite onto its native pixel grid,
                      locks <= 32 opaque colors (`semi_alpha=0, outer_pale=0`), preserves frayed blanket edges
                      when `--frayed` is specified, and outputs exact `W x H`.
  3. `seamless-tile`  Quantizes a top-down AI ground tile (`<= 32` opaque colors, `alpha=255` throughout),
                      smooths toroidal wrap seams across tile edges, and outputs exact `W x H`.
"""

from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)

for p in (TOOLS_DIR, ART_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from perfect_pixel import (  # noqa: E402
    estimate_sheet_period,
    filter_cell_components,
    perfect_pixelize,
    remove_bg_clean,
    snap_to_palette,
)
from process_ai_npc import (  # noqa: E402
    BG_CREAM,
    _audit_rgba_metrics,
    _clean_outer_pale_edge,
    _extract_tailored_palette,
    _fill_enclosed_pinholes,
)


def _split_grid_valleys(img: Image.Image, cols: int, rows: int, bg_tol: float = 42.0) -> list[list[Image.Image]]:
    """
    Splits a C x R AI sprite sheet using horizontal and vertical background-projection valleys
    around nominal cell boundaries so off-center sprites never clip across neighbors.
    """
    rgb_img = img.convert("RGB")
    w, h = rgb_img.size
    arr = np.array(rgb_img, dtype=np.float32)
    border_pts = np.concatenate([arr[2, :], arr[h - 3, :], arr[:, 2], arr[:, w - 3]], axis=0)
    bg_col = np.median(border_pts, axis=0)
    fg = np.linalg.norm(arr - bg_col[None, None, :], axis=2) > bg_tol

    def _find_cuts(profile: np.ndarray, total: int, parts: int) -> list[int]:
        cuts = [0]
        nom_step = total / float(parts)
        rad = max(12, int(nom_step * 0.22))
        for k in range(1, parts):
            nom = int(round(k * nom_step))
            lo = max(cuts[-1] + 24, nom - rad)
            hi = min(total - 24 * (parts - k), nom + rad)
            if lo >= hi:
                cuts.append(nom)
                continue
            win = profile[lo:hi + 1]
            mval = int(win.min())
            cands = np.where(win == mval)[0] + lo
            cuts.append(int(cands[np.argmin(np.abs(cands - nom))]))
        cuts.append(total)
        return cuts

    y_cuts = _find_cuts(np.sum(fg, axis=1), h, rows)
    pad_rgb = tuple(int(round(v)) for v in bg_col.tolist())

    grid: list[list[Image.Image]] = []
    for r in range(rows):
        row_fg = fg[y_cuts[r]:y_cuts[r + 1], :]
        x_cuts = _find_cuts(np.sum(row_fg, axis=0), w, cols)
        row_cells: list[Image.Image] = []
        for c in range(cols):
            crop = rgb_img.crop((x_cuts[c], y_cuts[r], x_cuts[c + 1], y_cuts[r + 1]))
            side = max(crop.width, crop.height) + 24
            can = Image.new("RGB", (side, side), pad_rgb)
            can.paste(crop, ((side - crop.width) // 2, (side - crop.height) // 2))
            row_cells.append(can)
        grid.append(row_cells)
    return grid


def _quantize_object_rgba(
    raw_cell: Image.Image,
    target_w: int,
    target_h: int,
    bottom_align: bool = False,
    frayed: bool = False,
    keep_detached_near_dist: int = 24,
    max_colors: int = 30,
    pad_ratio: float = 0.06,
    art_scale_override: int | None = None,
) -> Image.Image:
    """Quantizes a single foreground sprite onto a clean integer pixel grid and scales NEAREST to W x H."""
    clean = remove_bg_clean(raw_cell, tol=44.0, remove_interior_holes=False)
    clean = filter_cell_components(
        clean,
        keep_largest_cc=True,
        keep_detached_near_dist=keep_detached_near_dist,
        min_detached_area=12,
    )
    arr_c = np.array(clean, dtype=np.uint8)
    fg_c = arr_c[:, :, 3] > 0
    if not np.any(fg_c):
        raise RuntimeError("Empty foreground after background removal")
    ys, xs = np.where(fg_c)
    crop = clean.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))

    # Choose target art resolution (~1/2 or ~1/4 of PNG output) preserving pixel block clarity
    art_scale = int(art_scale_override) if art_scale_override is not None else (4 if max(target_w, target_h) <= 160 else 2)
    dest_aw = max(8, target_w // art_scale)
    dest_ah = max(8, target_h // art_scale)
    usable_aw = max(6, int(round(dest_aw * (1.0 - 2.0 * pad_ratio))))
    usable_ah = max(6, int(round(dest_ah * (1.0 - 2.0 * pad_ratio))))

    # Estimate native pixel period against expected cropped aspect
    fit_ratio = min(usable_aw / max(1.0, float(crop.width)), usable_ah / max(1.0, float(crop.height)))
    exp_h = max(8.0, crop.height * fit_ratio)
    sp = estimate_sheet_period([crop], min_p=2.0, max_p=28.0, expected_art_h=exp_h)

    art, _ = perfect_pixelize(
        crop,
        forced_period=sp,
        palette_merge_dist=6.0,
        preserve_interior=True,
        skip_fringe=True,
    )
    if not frayed:
        art = _clean_outer_pale_edge(art)
    art = _fill_enclosed_pinholes(art)

    # Fit cleanly inside dest_aw x dest_ah
    if art.width > usable_aw or art.height > usable_ah or max(art.width / dest_aw, art.height / dest_ah) < 0.72:
        sc = min(usable_aw / max(1, art.width), usable_ah / max(1, art.height))
        nw = max(4, int(round(art.width * sc)))
        nh = max(4, int(round(art.height * sc)))
        art = art.resize((nw, nh), Image.Resampling.NEAREST)

    can = Image.new("RGBA", (dest_aw, dest_ah), (0, 0, 0, 0))
    dx = max(0, (dest_aw - art.width) // 2)
    if frayed:
        dy = max(0, (dest_ah - art.height) // 2)
    elif bottom_align:
        dy = max(0, dest_ah - art.height)
    else:
        dy = max(0, (dest_ah - art.height) // 2)
    can.paste(art, (dx, dy), art)

    palette = _extract_tailored_palette([can], max_colors=max_colors)
    can = snap_to_palette(can, palette)
    if not frayed:
        can = _clean_outer_pale_edge(can)
        can = snap_to_palette(can, palette)

    # Convert any outer 1px magenta/plum JPEG halo along non-purple sprites cleanly to #14151B dark ink
    arr_m = np.array(can.convert("RGBA"), dtype=np.uint8)
    fg_m = arr_m[:, :, 3] > 0
    if np.any(fg_m):
        pad_m = np.pad(fg_m, 1, constant_values=False)
        edge_m = fg_m & (
            (~pad_m[:-2, 1:-1]) | (~pad_m[2:, 1:-1]) | (~pad_m[1:-1, :-2]) | (~pad_m[1:-1, 2:])
        )
        rgb_m = arr_m[:, :, :3].astype(np.int32)
        luma_m = 0.299 * rgb_m[:, :, 0] + 0.587 * rgb_m[:, :, 1] + 0.114 * rgb_m[:, :, 2]
        mag_tint = edge_m & (rgb_m[:, :, 0] > rgb_m[:, :, 1] + 18) & (rgb_m[:, :, 2] > rgb_m[:, :, 1] + 18)
        arr_m[mag_tint & (luma_m < 125.0)] = [20, 21, 27, 255]
        if not frayed:
            arr_m[mag_tint & (luma_m >= 125.0)] = [0, 0, 0, 0]
        can = Image.fromarray(arr_m)

    out = can.resize((target_w, target_h), Image.Resampling.NEAREST)
    metrics = _audit_rgba_metrics(out)
    if frayed and metrics["outer_pale"] > 0:
        out = _clean_outer_pale_edge(out)
        metrics = _audit_rgba_metrics(out)
    if metrics["colors"] > 32 or metrics["semi_alpha"] > 0 or metrics["outer_pale"] > 0:
        raise RuntimeError(f"Asset audit failed ({target_w}x{target_h}): {metrics}")
    return out


def cmd_slice_grid(raw_img_path: str, cols: int, rows: int, spec_path: str) -> None:
    with open(spec_path, "r", encoding="utf-8") as f:
        specs: list[dict] = json.load(f)
    raw = Image.open(raw_img_path).convert("RGB")
    grid = _split_grid_valleys(raw, cols=cols, rows=rows)

    for entry in specs:
        r = int(entry["row"])
        c = int(entry["col"])
        out_path = entry["out"]
        if not os.path.isabs(out_path):
            out_path = os.path.join(ROOT_DIR, out_path)
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        w = int(entry["w"])
        h = int(entry["h"])
        bottom_align = bool(entry.get("bottom_align", False))
        frayed = bool(entry.get("frayed", False))
        pad_ratio = float(entry.get("pad_ratio", 0.06))
        detached = int(entry.get("detached_dist", 24))
        art_scale_ov = int(entry["art_scale"]) if "art_scale" in entry and entry["art_scale"] is not None else None
        img_out = _quantize_object_rgba(
            grid[r][c],
            target_w=w,
            target_h=h,
            bottom_align=bottom_align,
            frayed=frayed,
            keep_detached_near_dist=detached,
            pad_ratio=pad_ratio,
            art_scale_override=art_scale_ov,
        )
        img_out.save(out_path)
        m = _audit_rgba_metrics(img_out)
        print(f"  [slice-grid r{r}c{c}] -> {os.path.relpath(out_path, ROOT_DIR)} ({w}x{h}) {m}")


def cmd_single_sprite(
    raw_img_path: str,
    out_path: str,
    w: int,
    h: int,
    bottom_align: bool = False,
    frayed: bool = False,
    detached_dist: int = 24,
    pad_ratio: float = 0.04,
    art_scale_override: int | None = None,
) -> None:
    if not os.path.isabs(out_path):
        out_path = os.path.join(ROOT_DIR, out_path)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    raw = Image.open(raw_img_path).convert("RGB")
    img_out = _quantize_object_rgba(
        raw,
        target_w=w,
        target_h=h,
        bottom_align=bottom_align,
        frayed=frayed,
        keep_detached_near_dist=detached_dist,
        pad_ratio=pad_ratio,
        art_scale_override=art_scale_override,
    )
    img_out.save(out_path)
    m = _audit_rgba_metrics(img_out)
    print(f"[single-sprite] -> {os.path.relpath(out_path, ROOT_DIR)} ({w}x{h}) {m}")


def cmd_seamless_tile(
    raw_img_path: str,
    out_path: str,
    w: int,
    h: int,
    art_div: int = 4,
    max_colors: int = 28,
    wrap_blend: bool = True,
) -> None:
    """
    Quantizes an opaque ground/water/wall texture into <= 32 perceptual pixel-art colors,
    cross-blends wrap seams across toroidal borders on the art grid when `wrap_blend=True`,
    and upscales NEAREST to W x H.
    """
    if not os.path.isabs(out_path):
        out_path = os.path.join(ROOT_DIR, out_path)
    os.makedirs(os.path.dirname(out_path), exist_ok=True)

    raw = Image.open(raw_img_path).convert("RGB")
    # Center-crop to match target aspect ratio cleanly
    tgt_aspect = w / float(h)
    rw, rh = raw.size
    if rw / float(rh) > tgt_aspect:
        nw = int(round(rh * tgt_aspect))
        x0 = (rw - nw) // 2
        raw = raw.crop((x0, 0, x0 + nw, rh))
    else:
        nh = int(round(rw / tgt_aspect))
        y0 = (rh - nh) // 2
        raw = raw.crop((0, y0, rw, y0 + nh))

    aw = max(16, w // art_div)
    ah = max(16, h // art_div)
    art = raw.resize((aw, ah), Image.Resampling.BILINEAR)
    arr = np.array(art, dtype=np.float32)

    # Toroidal offset seam smoothing (4px wrap band on art grid) so edges tile without hard seams
    band = min(4, aw // 8, ah // 8) if wrap_blend else 0
    if band >= 1:
        blend_arr = arr.copy()
        for k in range(band):
            t = 0.5 * (1.0 - (k / float(band)))
            left_c = arr[:, k, :]
            right_c = arr[:, aw - 1 - k, :]
            blend_arr[:, k, :] = left_c * (1.0 - t) + right_c * t
            blend_arr[:, aw - 1 - k, :] = right_c * (1.0 - t) + left_c * t
        arr_v = blend_arr.copy()
        for k in range(band):
            t = 0.5 * (1.0 - (k / float(band)))
            top_c = arr_v[k, :, :]
            bot_c = arr_v[ah - 1 - k, :, :]
            blend_arr[k, :, :] = top_c * (1.0 - t) + bot_c * t
            blend_arr[ah - 1 - k, :, :] = bot_c * (1.0 - t) + top_c * t
        arr = blend_arr

    q_rgb = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8)).quantize(
        colors=max_colors,
        method=Image.Quantize.FASTOCTREE,
        dither=Image.Dither.NONE,
    ).convert("RGBA")
    out = q_rgb.resize((w, h), Image.Resampling.NEAREST)
    out.save(out_path)
    m = _audit_rgba_metrics(out)
    print(f"[seamless-tile] -> {os.path.relpath(out_path, ROOT_DIR)} ({w}x{h}) {m}")
    if m["colors"] > 32 or m["semi_alpha"] > 0:
        raise RuntimeError(f"Tile audit failed for {out_path}: {m}")


def main() -> None:
    parser = argparse.ArgumentParser(description="Universal AI-to-Pixel Post-Processor (Phases 2-4)")
    sub = parser.add_subparsers(dest="cmd", required=True)

    ps = sub.add_parser("slice-grid", help="Slice and quantize C x R sheet into target PNGs")
    ps.add_argument("raw_img")
    ps.add_argument("--cols", type=int, required=True)
    ps.add_argument("--rows", type=int, required=True)
    ps.add_argument("--spec", required=True)

    po = sub.add_parser("single-sprite", help="Quantize a single AI sprite/building/UI image")
    po.add_argument("raw_img")
    po.add_argument("--out", required=True)
    po.add_argument("--w", type=int, required=True)
    po.add_argument("--h", type=int, required=True)
    po.add_argument("--bottom-align", action="store_true")
    po.add_argument("--frayed", action="store_true")
    po.add_argument("--detached-dist", type=int, default=24)
    po.add_argument("--pad-ratio", type=float, default=0.04)
    po.add_argument("--art-scale", type=int, default=None)

    pt = sub.add_parser("seamless-tile", help="Quantize an opaque ground/water/wall tile")
    pt.add_argument("raw_img")
    pt.add_argument("--out", required=True)
    pt.add_argument("--w", type=int, required=True)
    pt.add_argument("--h", type=int, required=True)
    pt.add_argument("--art-div", type=int, default=4)
    pt.add_argument("--max-colors", type=int, default=28)
    pt.add_argument("--no-wrap", action="store_true")

    args = parser.parse_args()
    if args.cmd == "slice-grid":
        cmd_slice_grid(args.raw_img, args.cols, args.rows, args.spec)
    elif args.cmd == "single-sprite":
        cmd_single_sprite(
            args.raw_img,
            args.out,
            args.w,
            args.h,
            bottom_align=args.bottom_align,
            frayed=args.frayed,
            detached_dist=args.detached_dist,
            pad_ratio=args.pad_ratio,
            art_scale_override=args.art_scale,
        )
    elif args.cmd == "seamless-tile":
        cmd_seamless_tile(
            args.raw_img,
            args.out,
            args.w,
            args.h,
            art_div=args.art_div,
            max_colors=args.max_colors,
            wrap_blend=not args.no_wrap,
        )


if __name__ == "__main__":
    main()
