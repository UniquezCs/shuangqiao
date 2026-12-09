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
import subprocess
import sys
import tempfile

import numpy as np
from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)

for p in (TOOLS_DIR, ART_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from master_palette_64 import (  # noqa: E402
    MAX_EXCEPTIONS_PER_ASSET,
    OUTLINE_EXEMPT_PATHS,
    get_allowed_palette_for_asset,
    get_subset_limit,
    normalize_rel_path,
)
from pixel_profile import (  # noqa: E402
    get_expected_block_scale,
    get_outline_rule,
    load_profile,
)
from perfect_pixel import (  # noqa: E402
    estimate_sheet_period,
    filter_cell_components,
    perfect_pixelize,
    remove_bg_clean,
    seal_missing_outline,
    snap_to_master_subset,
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


def _true_pixel_sample_cell(cell: np.ndarray) -> tuple[int, int, int, int]:
    """
    Center-weighted 16-bin color-cluster voting sampler adapted from YiTongHu-SC/true-pixel (MIT License).
    Picks the real source RGB closest to the dominant cluster's weighted centroid, eliminating muddy color blending,
    while preserving thin dark pixel-art outlines along edge strokes.
    """
    ch, cw = cell.shape[:2]
    if ch == 0 or cw == 0:
        return (0, 0, 0, 0)
    if np.all(cell == cell[0, 0]):
        r, g, b, a = cell[0, 0]
        return (int(r), int(g), int(b), 255 if a >= 128 else 0)

    def _tri_weights(n: int) -> np.ndarray:
        return 1.0 - np.abs((np.arange(n) + 0.5) * 2.0 / n - 1.0) + 1e-4

    weight = np.outer(_tri_weights(ch), _tri_weights(cw)).ravel()
    values = cell.reshape(-1, 4)
    alpha = values[:, 3]
    coverage = float(np.average(alpha, weights=weight))
    if coverage < 128.0:
        return (0, 0, 0, 0)

    visible = alpha > 0
    if not np.any(visible):
        return (0, 0, 0, 0)
    rgb = values[visible, :3]
    votes = weight[visible] * alpha[visible].astype(np.float64)

    # Preserve crisp dark pixel-art outlines (#14151B) if a distinct outline stroke crosses the cell
    luma = 0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]
    dark_mask = luma < 52.0
    if float(votes[dark_mask].sum()) >= 0.28 * float(votes.sum()):
        dark_rgb = rgb[dark_mask].astype(np.float64)
        dark_w = votes[dark_mask]
        d_center = np.average(dark_rgb, axis=0, weights=dark_w)
        sel = dark_rgb[np.square(dark_rgb - d_center).sum(axis=1).argmin()]
        return (int(sel[0]), int(sel[1]), int(sel[2]), 255)

    bins = rgb.astype(np.int32) // 16
    keys = bins[:, 0] * 256 + bins[:, 1] * 16 + bins[:, 2]
    labels, inv = np.unique(keys, return_inverse=True)
    winner = labels[np.bincount(inv, weights=votes).argmax()]
    group = keys == winner
    colors = rgb[group].astype(np.float64)
    center = np.average(colors, axis=0, weights=votes[group])
    selected = colors[np.square(colors - center).sum(axis=1).argmin()]
    return (int(selected[0]), int(selected[1]), int(selected[2]), 255)


def _direct_grid_sample(crop: Image.Image, nw: int, nh: int) -> Image.Image:
    """
    Samples a high-res transparent-cropped AI image directly onto exact (nw x nh) art pixels
    in a single pass using true-pixel center-weighted color-cluster voting, eliminating double resize blur.
    """
    arr = np.array(crop.convert("RGBA"), dtype=np.uint8)
    ch, cw = arr.shape[:2]
    out = np.zeros((nh, nw, 4), dtype=np.uint8)
    y_edges = np.rint(np.linspace(0, ch, nh + 1)).astype(int)
    x_edges = np.rint(np.linspace(0, cw, nw + 1)).astype(int)

    for gy in range(nh):
        y0 = int(y_edges[gy])
        y1 = max(y0 + 1, int(y_edges[gy + 1]))
        for gx in range(nw):
            x0 = int(x_edges[gx])
            x1 = max(x0 + 1, int(x_edges[gx + 1]))
            out[gy, gx] = _true_pixel_sample_cell(arr[y0:y1, x0:x1])
    return Image.fromarray(out)


def _run_xprite_recover(img: Image.Image, max_colors: int = 30) -> tuple[Image.Image, dict] | None:
    """Invokes @xprite/pixelate RecoverGrid via the local Node runner; returns None if grid detection fails."""
    runner = "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch/xprite_ab/run_xprite.mjs"
    if not os.path.isfile(runner):
        return None
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    with tempfile.TemporaryDirectory() as tmp:
        in_bin = os.path.join(tmp, "in.rgba")
        out_bin = os.path.join(tmp, "out.rgba")
        with open(in_bin, "wb") as f:
            f.write(rgba.tobytes())
        cmd = [
            "node",
            runner,
            "--in", in_bin,
            "--width", str(img.width),
            "--height", str(img.height),
            "--out", out_bin,
            "--mode", "recover",
            "--picker", "two-stage",
            "--colors", str(max_colors),
            "--clean-orphans",
        ]
        try:
            res = subprocess.run(cmd, check=True, capture_output=True, text=True)
            meta = json.loads(res.stdout.strip().splitlines()[-1])
            out_bytes = open(out_bin, "rb").read()
            out_arr = np.frombuffer(out_bytes, dtype=np.uint8).reshape((meta["outH"], meta["outW"], 4)).copy()
            return Image.fromarray(out_arr), meta
        except Exception:
            return None


def _parse_exception_colors(raw: str | None) -> list[str] | None:
    if not raw:
        return None
    cols = [c.strip().upper() for c in str(raw).split(",") if c.strip()]
    if len(cols) > MAX_EXCEPTIONS_PER_ASSET:
        raise ValueError(f"At most {MAX_EXCEPTIONS_PER_ASSET} exception colors allowed, got {len(cols)}")
    return cols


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
    direct_grid: bool = False,
    hollow_bg: bool = False,
    sprite_height_art: int | None = None,
    engine: str = "xprite-recover",
    out_rel_path: str | None = None,
    exception_colors: list[str] | None = None,
    use_master_palette: bool = True,
    seal_outline: bool = True,
) -> Image.Image:
    """Quantizes a single foreground sprite onto a clean integer pixel grid and scales NEAREST to W x H."""
    clean = remove_bg_clean(raw_cell, tol=44.0, remove_interior_holes=bool(hollow_bg))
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

    # Uniform sharp art-pixel density derived from active pixel profile
    prof = load_profile(_ACTIVE_PROFILE_ID)
    default_blk = get_expected_block_scale(out_rel_path or "town/prop.png", prof) or 2
    art_scale = int(art_scale_override) if art_scale_override is not None else default_blk
    dest_aw = max(8, target_w // art_scale)
    dest_ah = max(8, target_h // art_scale)
    usable_aw = max(6, int(round(dest_aw * (1.0 - 2.0 * pad_ratio))))
    usable_ah = max(6, int(round(dest_ah * (1.0 - 2.0 * pad_ratio))))

    xprite_res = _run_xprite_recover(crop, max_colors=max_colors) if (engine == "xprite-recover" and not frayed) else None
    if xprite_res is not None:
        nat, _ = xprite_res
        arr_n = np.array(nat.convert("RGBA"), dtype=np.uint8)
        arr_n[:, :, 3] = np.where(arr_n[:, :, 3] >= 128, 255, 0)
        arr_n[arr_n[:, :, 3] == 0] = [0, 0, 0, 0]
        fg_n = arr_n[:, :, 3] > 0
        if not np.any(fg_n):
            raise RuntimeError("Empty foreground after xprite RecoverGrid")
        ny, nx = np.where(fg_n)
        art = Image.fromarray(arr_n).crop((int(nx.min()), int(ny.min()), int(nx.max()) + 1, int(ny.max()) + 1))
        art = _clean_outer_pale_edge(art)
        art = _fill_enclosed_pinholes(art)
        if sprite_height_art is not None:
            nh = max(6, min(usable_ah, int(sprite_height_art)))
            nw = max(6, min(usable_aw, int(round(art.width * (nh / max(1, art.height))))))
            if (art.width, art.height) != (nw, nh):
                art = art.resize((nw, nh), Image.Resampling.NEAREST)
        elif art.width > usable_aw or art.height > usable_ah or max(art.width / dest_aw, art.height / dest_ah) < 0.72:
            sc = min(usable_aw / max(1, art.width), usable_ah / max(1, art.height))
            nw = max(4, int(round(art.width * sc)))
            nh = max(4, int(round(art.height * sc)))
            art = art.resize((nw, nh), Image.Resampling.NEAREST)
    elif direct_grid:
        if sprite_height_art is not None:
            nh = max(6, min(usable_ah, int(sprite_height_art)))
            nw = max(6, min(usable_aw, int(round(crop.width * (nh / max(1.0, float(crop.height)))))))
        else:
            sc = min(usable_aw / max(1.0, float(crop.width)), usable_ah / max(1.0, float(crop.height)))
            nw = max(6, int(round(crop.width * sc)))
            nh = max(6, int(round(crop.height * sc)))
        art = _direct_grid_sample(crop, nw, nh)
        if not frayed:
            art = _clean_outer_pale_edge(art)
        art = _fill_enclosed_pinholes(art)
    else:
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

    if use_master_palette:
        norm_rel = normalize_rel_path(out_rel_path) if out_rel_path else ""
        eff_max = min(max_colors, get_subset_limit(norm_rel, profile_id=_ACTIVE_PROFILE_ID)) if norm_rel else max_colors
        allowed = get_allowed_palette_for_asset(norm_rel, exception_colors, profile_id=_ACTIVE_PROFILE_ID)
        if not frayed:
            can = _clean_outer_pale_edge(can)
        can, palette = snap_to_master_subset(
            can,
            max_colors=eff_max,
            allowed_palette=allowed,
            protect_outer_pale=True,
        )
    else:
        palette = _extract_tailored_palette([can], max_colors=max_colors)
        can = snap_to_palette(can, palette)
        if not frayed:
            can = _clean_outer_pale_edge(can)
            can = snap_to_palette(can, palette)
        if frayed and _audit_rgba_metrics(can)["outer_pale"] > 0:
            can = _clean_outer_pale_edge(can)
            can = snap_to_palette(can, palette)

    prof = load_profile(_ACTIVE_PROFILE_ID)
    norm_rel_chk = normalize_rel_path(out_rel_path) if out_rel_path else ""
    eff_cap_chk = min(max_colors, get_subset_limit(norm_rel_chk, profile=prof)) if norm_rel_chk else max_colors
    exempt_paths = set(str(p) for p in prof["palette_cfg"].get("outline_exempt_paths", OUTLINE_EXEMPT_PATHS))
    out_rule = get_outline_rule(norm_rel_chk or "town/prop.png", prof)
    if seal_outline and out_rule.get("enabled", True) and (not frayed) and (norm_rel_chk not in exempt_paths):
        can = seal_missing_outline(
            can,
            outline_hex=str(out_rule.get("seal_hex", "auto")),
            luma_thresh=float(out_rule.get("luma_max", 45.0)),
            max_colors_cap=eff_cap_chk,
        )

    out = can.resize((target_w, target_h), Image.Resampling.NEAREST)
    metrics = _audit_rgba_metrics(out)
    max_cap = max(32, eff_cap_chk)
    if metrics["colors"] > max_cap or metrics["semi_alpha"] > 0 or metrics["outer_pale"] > 0:
        raise RuntimeError(f"Asset audit failed ({target_w}x{target_h}): {metrics}")
    return out


def cmd_slice_grid(
    raw_img_path: str,
    cols: int,
    rows: int,
    spec_path: str,
    default_engine: str = "xprite-recover",
    exception_colors: list[str] | None = None,
    use_master_palette: bool = True,
    seal_outline: bool = True,
) -> None:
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
        direct_grid = bool(entry.get("direct_grid", True))
        hollow_bg = bool(entry.get("hollow_bg", False))
        engine = str(entry.get("engine", default_engine))
        entry_ex = entry.get("exception_colors", exception_colors)
        entry_seal = bool(entry.get("seal_outline", seal_outline))
        img_out = _quantize_object_rgba(
            grid[r][c],
            target_w=w,
            target_h=h,
            bottom_align=bottom_align,
            frayed=frayed,
            keep_detached_near_dist=detached,
            pad_ratio=pad_ratio,
            art_scale_override=art_scale_ov,
            direct_grid=direct_grid,
            hollow_bg=hollow_bg,
            engine=engine,
            out_rel_path=normalize_rel_path(out_path),
            exception_colors=entry_ex,
            use_master_palette=use_master_palette,
            seal_outline=entry_seal,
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
    direct_grid: bool = True,
    hollow_bg: bool = False,
    sprite_height_art: int | None = None,
    engine: str = "xprite-recover",
    exception_colors: list[str] | None = None,
    use_master_palette: bool = True,
    seal_outline: bool = True,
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
        direct_grid=direct_grid,
        hollow_bg=hollow_bg,
        sprite_height_art=sprite_height_art,
        engine=engine,
        out_rel_path=normalize_rel_path(out_path),
        exception_colors=exception_colors,
        use_master_palette=use_master_palette,
        seal_outline=seal_outline,
    )
    img_out.save(out_path)
    m = _audit_rgba_metrics(img_out)
    print(f"[single-sprite] -> {os.path.relpath(out_path, ROOT_DIR)} ({w}x{h}) {m}")


def cmd_scale_guide(out_path: str, target_w: int, target_h: int, label: str, markers: list[str]) -> None:
    """Renders a 2x visual proportion guide sheet showing Protagonist Hua (Plan A 0.38x -> 97x97, body ~74px) beside target silhouette box."""
    from PIL import ImageDraw

    player_sheet = Image.open(os.path.join(ROOT_DIR, "assets/sprites_2d/player/player_walk_sheet.png")).convert("RGBA")
    hua_cell = player_sheet.crop((0, 0, 256, 256)).resize((97, 97), Image.Resampling.NEAREST)

    scale = 2
    pad = 24
    pw, ph = 97 * scale, 97 * scale
    bw, bh = int(round(target_w * scale)), int(round(target_h * scale))
    cw = pad + pw + 36 + bw + pad
    ch = max(ph, bh) + 84
    can = Image.new("RGB", (cw, ch), (24, 28, 36))
    draw = ImageDraw.Draw(can)
    base_y = ch - 30
    draw.line([(12, base_y), (cw - 12, base_y)], fill=(229, 184, 92), width=2)
    draw.text((16, 10), f"SCALE GUIDE: {label} (World {target_w}x{target_h} vs Hua 97x97 @ 0.38x, body ~74px)", fill=(235, 225, 200))

    can.paste(hua_cell.resize((pw, ph), Image.Resampling.NEAREST), (pad, base_y - ph), hua_cell.resize((pw, ph), Image.Resampling.NEAREST))
    draw.text((pad, base_y + 6), "Hua (~74px tall)", fill=(229, 184, 92))

    bx = pad + pw + 36
    by = base_y - bh
    draw.rectangle([bx, by, bx + bw, base_y], outline=(88, 184, 217), width=3)
    draw.text((bx, base_y + 6), f"Target {target_w}x{target_h}", fill=(88, 184, 217))

    for mk in markers:
        if "=" in mk:
            m_lbl, m_px = mk.split("=", 1)
            my = base_y - int(round(float(m_px) * scale))
            draw.line([(bx - 18, my), (bx + bw, my)], fill=(255, 130, 145), width=2)
            draw.text((bx + 6, max(by + 4, my - 14)), f"{m_lbl} ({m_px}px)", fill=(255, 190, 200))

    os.makedirs(os.path.dirname(os.path.abspath(out_path)), exist_ok=True)
    can.save(out_path)
    print(f"[scale-guide] -> {out_path} ({cw}x{ch})")


def cmd_seamless_tile(
    raw_img_path: str,
    out_path: str,
    w: int,
    h: int,
    art_div: int = 2,
    max_colors: int = 28,
    wrap_blend: bool = True,
    engine: str = "xprite-recover",
    exception_colors: list[str] | None = None,
    use_master_palette: bool = True,
) -> None:
    """
    Quantizes an opaque ground/water/wall texture into <= 32 crisp pixel-art colors
    aligned onto a sharp (w // art_div) x (h // art_div) grid using xprite RecoverGrid (ZERO BILINEAR blur),
    harmonizes toroidal wrap seams on the pixel grid when `wrap_blend=True`, and upscales NEAREST to W x H.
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

    prof = load_profile(_ACTIVE_PROFILE_ID)
    eff_art_div = int(art_div) if art_div is not None else (get_expected_block_scale(normalize_rel_path(out_path), prof) or 2)
    aw = max(16, w // eff_art_div)
    ah = max(16, h // eff_art_div)

    if engine == "xprite-recover":
        xr = _run_xprite_recover(raw.convert("RGBA"), max_colors=max_colors)
        if xr is not None:
            nat, _ = xr
            art = nat.convert("RGB").resize((aw, ah), Image.Resampling.NEAREST)
        else:
            art = _direct_grid_sample(raw.convert("RGBA"), aw, ah).convert("RGB")
    elif engine == "true-pixel":
        art = _direct_grid_sample(raw.convert("RGBA"), aw, ah).convert("RGB")
    else:
        art = raw.resize((aw, ah), Image.Resampling.NEAREST)

    arr = np.array(art, dtype=np.uint8)
    # Crisp toroidal seam stitch on outer 1px seam (copies opposite edge without blurring interior pixels)
    if wrap_blend and aw >= 16 and ah >= 16:
        arr[:, aw - 1, :] = arr[:, 0, :]
        arr[ah - 1, :, :] = arr[0, :, :]

    if use_master_palette:
        norm_rel = normalize_rel_path(out_path)
        allowed = get_allowed_palette_for_asset(norm_rel, exception_colors, profile_id=_ACTIVE_PROFILE_ID)
        q_rgb, _ = snap_to_master_subset(
            Image.fromarray(arr).convert("RGBA"),
            max_colors=min(max_colors, get_subset_limit(norm_rel, profile_id=_ACTIVE_PROFILE_ID)),
            allowed_palette=allowed,
            protect_outer_pale=False,
        )
    else:
        q_rgb = Image.fromarray(arr).quantize(
            colors=max_colors,
            method=Image.Quantize.FASTOCTREE,
            dither=Image.Dither.NONE,
        ).convert("RGBA")
    out = q_rgb.resize((w, h), Image.Resampling.NEAREST)
    out.save(out_path)
    m = _audit_rgba_metrics(out)
    print(f"[seamless-tile ({engine} {aw}x{ah}->{w}x{h})] -> {os.path.relpath(out_path, ROOT_DIR)} {m}")
    if m["colors"] > 32 or m["semi_alpha"] > 0:
        raise RuntimeError(f"Tile audit failed for {out_path}: {m}")


_ACTIVE_PROFILE_ID: str | None = None


def main() -> None:
    global _ACTIVE_PROFILE_ID
    parser = argparse.ArgumentParser(description="Universal AI-to-Pixel Post-Processor (Phases 2-4)")
    parser.add_argument("--profile", default=None, help="Pixel profile id (default: data/pixel_profiles/active.json)")
    sub = parser.add_subparsers(dest="cmd", required=True)

    ps = sub.add_parser("slice-grid", help="Slice and quantize C x R sheet into target PNGs")
    ps.add_argument("raw_img")
    ps.add_argument("--cols", type=int, required=True)
    ps.add_argument("--rows", type=int, required=True)
    ps.add_argument("--spec", required=True)
    ps.add_argument("--engine", default="xprite-recover", choices=["xprite-recover", "true-pixel"])
    ps.add_argument("--exception-colors", default=None, help="Comma-separated #RRGGBB exceptions (<= 6)")
    ps.add_argument("--legacy-free-palette", action="store_true")
    ps.add_argument("--seal-outline", action="store_true", help="(Default on) Seal missing 1px dark outer outlines")
    ps.add_argument("--no-seal-outline", action="store_true", help="Disable automatic 1px outline sealing")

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
    po.add_argument("--no-direct-grid", action="store_true")
    po.add_argument("--hollow-bg", action="store_true")
    po.add_argument("--sprite-height", type=int, default=None, help="Optional target art height (before art_scale)")
    po.add_argument("--engine", default="xprite-recover", choices=["xprite-recover", "true-pixel"])
    po.add_argument("--exception-colors", default=None, help="Comma-separated #RRGGBB exceptions (<= 6)")
    po.add_argument("--legacy-free-palette", action="store_true")
    po.add_argument("--seal-outline", action="store_true", help="(Default on) Seal missing 1px dark outer outlines")
    po.add_argument("--no-seal-outline", action="store_true", help="Disable automatic 1px outline sealing")

    pg = sub.add_parser("scale-guide", help="Render Plan A 0.38x Hua vs target proportion guide image")
    pg.add_argument("--out", required=True)
    pg.add_argument("--w", type=int, required=True)
    pg.add_argument("--h", type=int, required=True)
    pg.add_argument("--label", required=True)
    pg.add_argument("--marker", action="append", default=[])

    pt = sub.add_parser("seamless-tile", help="Quantize an opaque ground/water/wall tile")
    pt.add_argument("raw_img")
    pt.add_argument("--out", required=True)
    pt.add_argument("--w", type=int, required=True)
    pt.add_argument("--h", type=int, required=True)
    pt.add_argument("--art-div", type=int, default=None)
    pt.add_argument("--max-colors", type=int, default=28)
    pt.add_argument("--no-wrap", action="store_true")
    pt.add_argument("--engine", default="xprite-recover", choices=["xprite-recover", "true-pixel"])
    pt.add_argument("--exception-colors", default=None, help="Comma-separated #RRGGBB exceptions (<= 6)")
    pt.add_argument("--legacy-free-palette", action="store_true")

    args = parser.parse_args()
    _ACTIVE_PROFILE_ID = args.profile
    ex_cols = _parse_exception_colors(getattr(args, "exception_colors", None))
    use_master = not bool(getattr(args, "legacy_free_palette", False))
    do_seal = not bool(getattr(args, "no_seal_outline", False))
    if args.cmd == "slice-grid":
        cmd_slice_grid(
            args.raw_img,
            args.cols,
            args.rows,
            args.spec,
            default_engine=args.engine,
            exception_colors=ex_cols,
            use_master_palette=use_master,
            seal_outline=do_seal,
        )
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
            direct_grid=not args.no_direct_grid,
            hollow_bg=args.hollow_bg,
            sprite_height_art=args.sprite_height,
            engine=args.engine,
            exception_colors=ex_cols,
            use_master_palette=use_master,
            seal_outline=do_seal,
        )
    elif args.cmd == "scale-guide":
        cmd_scale_guide(args.out, args.w, args.h, args.label, args.marker)
    elif args.cmd == "seamless-tile":
        cmd_seamless_tile(
            args.raw_img,
            args.out,
            args.w,
            args.h,
            art_div=args.art_div,
            max_colors=args.max_colors,
            wrap_blend=not args.no_wrap,
            engine=args.engine,
            exception_colors=ex_cols,
            use_master_palette=use_master,
        )


if __name__ == "__main__":
    main()
