#!/usr/bin/env python3
"""
AI-to-Pixel NPC & Portrait post-processor for Shuangqiao (`<= 32` opaque colors, `outer_pale == 0`).

Strictly follows `.agents/skills/pixel-sprite-pipeline/SKILL.md`:
  --prep-guides   Slices 6-frame v3 walk/run guides into 4-frame NPC guides (adult + child) and
                  renders 3-view turnaround guides anchored to `ref_v3_master_3view.png`.
  --build-3view   Quantizes an AI 1x3 turnaround (`Down | Right | Up`) onto 64x64 art pixels,
                  locks <= 28-color palette with protagonist outlines, saves master 3-view & comparison.
  --build-walk    Quantizes AI 1x4 directional walk/run strips (`Down`, `Right`, `Up`), applies
                  Option A Master Head-Lock from the approved 3-view, and writes 1024x768 sheet + GIF.
  --build-portrait Quantizes an AI bust portrait onto 64x64 art pixels (<= 32 colors, outer_pale=0)
                  and upscales 4x NEAREST to 256x256.
"""

from __future__ import annotations

import argparse
from collections import deque
import json
import math
import os
import sys
from typing import Iterable

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)

for p in (TOOLS_DIR, ART_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from build_character_pipeline import (  # noqa: E402
    _binarize_alpha,
    _clean_back_collar_white_speck,
    _draw_fb_mannequin,
    _draw_side_mannequin,
    _get_font,
    _pixelate_guide_to_art_grid,
    _prune_outer_1px_spurs,
    _quantize_cells_adaptive,
    _slice_raw_strip,
    _snap_foot_to,
)
from master_palette_64 import (  # noqa: E402
    MAX_EXCEPTIONS_PER_ASSET,
    get_allowed_palette_for_asset,
)
from pixel_profile import (  # noqa: E402
    get_outline_rule,
    get_subset_limit,
    load_profile,
)
from perfect_pixel import (  # noqa: E402
    align_frames_onionskin,
    count_missing_outline_gaps,
    estimate_sheet_period,
    filter_cell_components,
    perfect_pixelize,
    purify_outer_fringe,
    remove_bg_clean,
    seal_missing_outline,
    snap_to_master_subset,
    snap_to_palette,
)

DEFAULT_SCRATCH_DIR = (
    "/Users/zhangcong/.gemini/antigravity/brain/"
    "cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch"
)
PLAYER_WALK_PATH = os.path.join(ROOT_DIR, "assets", "sprites_2d", "player", "player_walk_sheet.png")
NPCS_OUT_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "npcs")
PORTRAITS_OUT_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "portraits")
FLOOR_TILE_PATH = os.path.join(ROOT_DIR, "assets", "sprites_2d", "maps", "tiles", "tile_wood_floor.png")

BG_CREAM = (255, 248, 234)
_ACTIVE_PROFILE_ID: str | None = None
_PROFILE = load_profile()
CANVAS_ART = int(_PROFILE["character"]["cell_art"])
UPSCALE = int(_PROFILE["character"]["export_scale"])
FOOT_ART_Y = int(_PROFILE["character"]["foot_y"])
TARGET_ART_H = float(_PROFILE["character"]["target_art_h"])
HEAD_LOCK_Y_MAX = int(_PROFILE["character"]["head_lock_y_max"])
PORTRAIT_ART = int(_PROFILE.get("canvas_sizes", {}).get("portrait_art", [CANVAS_ART, CANVAS_ART])[0])
PORTRAIT_UPSCALE = int(_PROFILE.get("export_blocks", {}).get("portraits", UPSCALE))
ANCHOR_PALETTE_HEX = list(_PROFILE["palette_cfg"]["colors"][:6])


def _apply_profile(profile_id: str | None) -> dict:
    global _ACTIVE_PROFILE_ID, _PROFILE, CANVAS_ART, UPSCALE, FOOT_ART_Y, TARGET_ART_H
    global HEAD_LOCK_Y_MAX, PORTRAIT_ART, PORTRAIT_UPSCALE, ANCHOR_PALETTE_HEX
    _ACTIVE_PROFILE_ID = profile_id
    _PROFILE = load_profile(profile_id)
    CANVAS_ART = int(_PROFILE["character"]["cell_art"])
    UPSCALE = int(_PROFILE["character"]["export_scale"])
    FOOT_ART_Y = int(_PROFILE["character"]["foot_y"])
    TARGET_ART_H = float(_PROFILE["character"]["target_art_h"])
    HEAD_LOCK_Y_MAX = int(_PROFILE["character"]["head_lock_y_max"])
    PORTRAIT_ART = int(_PROFILE.get("canvas_sizes", {}).get("portrait_art", [CANVAS_ART, CANVAS_ART])[0])
    PORTRAIT_UPSCALE = int(_PROFILE.get("export_blocks", {}).get("portraits", UPSCALE))
    ANCHOR_PALETTE_HEX = list(_PROFILE["palette_cfg"]["colors"][:6])
    return _PROFILE


def _hex_to_rgb(hx: str) -> tuple[int, int, int]:
    h = hx.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _rgb_to_hex(rgb: tuple[int, int, int]) -> str:
    return f"#{int(rgb[0]):02X}{int(rgb[1]):02X}{int(rgb[2]):02X}"


def _fill_enclosed_pinholes(img: Image.Image) -> Image.Image:
    """Fills any 1x1 interior alpha pinhole whose 4 cardinal neighbors are opaque using neighbor median RGB."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    holes = (~fg) & np.roll(fg, 1, 0) & np.roll(fg, -1, 0) & np.roll(fg, 1, 1) & np.roll(fg, -1, 1)
    holes[0, :] = False
    holes[-1, :] = False
    holes[:, 0] = False
    holes[:, -1] = False
    ys, xs = np.where(holes)
    for y, x in zip(ys.tolist(), xs.tolist()):
        nbrs = np.array(
            [arr[y - 1, x, :3], arr[y + 1, x, :3], arr[y, x - 1, :3], arr[y, x + 1, :3]],
            dtype=np.float32,
        )
        med = np.median(nbrs, axis=0)
        arr[y, x, 0] = int(round(med[0]))
        arr[y, x, 1] = int(round(med[1]))
        arr[y, x, 2] = int(round(med[2]))
        arr[y, x, 3] = 255
    return Image.fromarray(arr)


def _scale_cell_uniform_to_foot(
    cell_rgba: Image.Image,
    scale_factor: float,
    foot_y: int = 240,
    bg_rgba: tuple[int, int, int, int] = (255, 248, 234, 255),
) -> Image.Image:
    """Uniformly scales a 256x256 guide cell around bottom-center and anchors feet at `foot_y`."""
    w, h = cell_rgba.size
    arr = np.array(cell_rgba.convert("RGBA"), dtype=np.uint8)
    bg_rgb = np.array(bg_rgba[:3], dtype=np.float32)
    dist = np.linalg.norm(arr[:, :, :3].astype(np.float32) - bg_rgb, axis=2)
    fg = (arr[:, :, 3] > 128) & (dist > 14.0)
    if not np.any(fg):
        return cell_rgba
    ys, xs = np.where(fg)
    x0, x1 = int(xs.min()), int(xs.max()) + 1
    y0, y1 = int(ys.min()), int(ys.max()) + 1

    # Extract tight crop over transparent background for clean nearest scaling of flat-color guides
    tight = np.array(cell_rgba.convert("RGBA"), dtype=np.uint8)[y0:y1, x0:x1].copy()
    tight_fg = fg[y0:y1, x0:x1]
    tight[~tight_fg, 3] = 0
    crop_img = Image.fromarray(tight)

    nw = max(4, int(round((x1 - x0) * scale_factor)))
    nh = max(4, int(round((y1 - y0) * scale_factor)))
    scaled = crop_img.resize((nw, nh), Image.Resampling.NEAREST)

    out = Image.new("RGBA", (w, h), bg_rgba)
    cx = int(round((x0 + x1) * 0.5))
    dst_x = max(0, min(w - nw, cx - nw // 2))
    dst_y = max(0, min(h - nh, foot_y - nh))
    out.paste(scaled, (dst_x, dst_y), scaled)
    return out


def _draw_silhouette_3view_guide(scale_factor: float = 1.0) -> Image.Image:
    """
    Draws a clean 768x256 1x3 neutral mannequin guide (Front | Side-Right | Back)
    matching `ref_v3_master_3view.png` landmark proportions, scaled uniformly around foot_y=240.
    """
    c_bg = (255, 248, 234, 255)
    c_out = (20, 21, 27, 255)
    c_skin = (218, 159, 108, 255)
    c_hair = (32, 35, 40, 255)
    c_torso = (63, 80, 100, 255)
    c_arm = (84, 102, 123, 255)
    c_arm_back = (34, 42, 62, 255)
    c_pants = (75, 75, 77, 255)
    c_shoes = (20, 21, 27, 255)

    strip = Image.new("RGBA", (768, 256), c_bg)

    def _draw_cell(view: str) -> Image.Image:
        cell = Image.new("RGBA", (256, 256), c_bg)
        d = ImageDraw.Draw(cell)
        cx = 128
        # Canonical adult landmarks (256px grid = 4 * 64 art px):
        # head_top=24, chin=104, waist=156, ankle=224, foot=240
        if view in ("front", "back"):
            # Boots
            d.rounded_rectangle([cx - 32, 222, cx - 8, 240], radius=4, fill=c_shoes, outline=c_out, width=3)
            d.rounded_rectangle([cx + 8, 222, cx + 32, 240], radius=4, fill=c_shoes, outline=c_out, width=3)
            # Legs
            d.rectangle([cx - 28, 156, cx - 6, 226], fill=c_pants, outline=c_out, width=3)
            d.rectangle([cx + 6, 156, cx + 28, 226], fill=c_pants, outline=c_out, width=3)
            # Back arms & hands
            d.rounded_rectangle([cx - 46, 108, cx - 28, 174], radius=6, fill=c_arm, outline=c_out, width=3)
            d.rounded_rectangle([cx + 28, 108, cx + 46, 174], radius=6, fill=c_arm, outline=c_out, width=3)
            d.ellipse([cx - 46, 166, cx - 30, 184], fill=c_skin, outline=c_out, width=3)
            d.ellipse([cx + 30, 166, cx + 46, 184], fill=c_skin, outline=c_out, width=3)
            # Torso
            d.rounded_rectangle([cx - 32, 104, cx + 32, 162], radius=10, fill=c_torso, outline=c_out, width=3)
            # Neck
            d.rectangle([cx - 10, 94, cx + 10, 110], fill=c_skin, outline=c_out, width=2)
            # Head
            d.ellipse([cx - 42, 24, cx + 42, 104], fill=c_skin, outline=c_out, width=3)
            if view == "front":
                d.pieslice([cx - 43, 20, cx + 43, 84], start=180, end=360, fill=c_hair, outline=c_out, width=3)
                d.ellipse([cx - 20, 62, cx - 12, 70], fill=c_out)
                d.ellipse([cx + 12, 62, cx + 20, 70], fill=c_out)
                d.line([cx - 8, 86, cx + 8, 86], fill=(136, 81, 61, 255), width=3)
            else:
                d.ellipse([cx - 42, 22, cx + 42, 92], fill=c_hair, outline=c_out, width=3)
        else:
            # Side-Right view
            d.rounded_rectangle([cx - 16, 222, cx + 24, 240], radius=4, fill=c_shoes, outline=c_out, width=3)
            d.rectangle([cx - 14, 156, cx + 14, 226], fill=c_pants, outline=c_out, width=3)
            # Far arm peek
            d.rounded_rectangle([cx + 6, 116, cx + 24, 174], radius=5, fill=c_arm_back, outline=c_out, width=2)
            # Torso
            d.rounded_rectangle([cx - 24, 104, cx + 22, 162], radius=8, fill=c_torso, outline=c_out, width=3)
            # Near arm & hand
            d.rounded_rectangle([cx - 10, 110, cx + 12, 172], radius=6, fill=c_arm, outline=c_out, width=3)
            d.ellipse([cx - 6, 166, cx + 12, 184], fill=c_skin, outline=c_out, width=3)
            # Head
            d.ellipse([cx - 36, 24, cx + 40, 104], fill=c_skin, outline=c_out, width=3)
            d.pieslice([cx - 40, 20, cx + 42, 86], start=145, end=355, fill=c_hair, outline=c_out, width=3)
            d.ellipse([cx + 16, 62, cx + 24, 70], fill=c_out)
        if abs(scale_factor - 1.0) > 1e-3:
            return _scale_cell_uniform_to_foot(cell, scale_factor, foot_y=240, bg_rgba=c_bg)
        return cell

    for idx, view in enumerate(("front", "right", "back")):
        strip.paste(_draw_cell(view), (idx * 256, 0))
    return strip


def cmd_prep_guides(scratch_dir: str) -> None:
    os.makedirs(scratch_dir, exist_ok=True)
    if _PROFILE["id"] != "scheme_a_64":
        char_cfg = _PROFILE["character"]
        art_size = int(char_cfg["cell_art"])
        cell_px = int(char_cfg["guide_cell_px"])
        foot_art_y = int(char_cfg["foot_y"])
        gscale = float(cell_px) / float(art_size)
        g_foot_y = (float(foot_art_y) + 1.0) * gscale
        lm = dict(char_cfg["landmarks"])
        lm["foot_art_y"] = float(foot_art_y)
        phases = [0.0, math.pi * 0.5, math.pi, math.pi * 1.5]
        for kind in ("walk", "run"):
            amp_hip = 0.90 if kind == "run" else 0.62
            amp_knee = 0.92 if kind == "run" else 0.65
            amp_arm = 0.92 if kind == "run" else 0.65
            amp_lift = (3.2 if kind == "run" else 2.5) * gscale
            amp_sw = (2.4 if kind == "run" else 1.75) * gscale
            amp_bob = (1.1 if kind == "run" else 0.75) * gscale
            lean = 0.22 if kind == "run" else 0.0

            im_r = Image.new("RGB", (4 * cell_px, cell_px), BG_CREAM)
            dr = ImageDraw.Draw(im_r)
            for k, ph in enumerate(phases):
                bob = max(0.0, math.cos(2.0 * ph)) * amp_bob
                _draw_side_mannequin(
                    dr, k * cell_px + cell_px * 0.5, gscale, lm, g_foot_y, bob,
                    -amp_hip * math.cos(ph), max(0.0, math.sin(ph)) * amp_knee,
                    amp_hip * math.cos(ph), max(0.0, -math.sin(ph)) * amp_knee,
                    amp_arm * math.cos(ph), -amp_arm * math.cos(ph), lean=lean,
                )
            _pixelate_guide_to_art_grid(im_r, 4, art_size, cell_px).save(os.path.join(scratch_dir, f"guide_npc_{kind}_right_4f.png"))

            for d in ("down", "up"):
                im_fb = Image.new("RGB", (4 * cell_px, cell_px), BG_CREAM)
                dfb = ImageDraw.Draw(im_fb)
                for k, ph in enumerate(phases):
                    bob = max(0.0, math.cos(2.0 * ph)) * amp_bob
                    _draw_fb_mannequin(
                        dfb, k * cell_px + cell_px * 0.5, gscale, lm, g_foot_y, d, bob,
                        max(0.0, math.sin(ph)) * amp_lift, max(0.0, -math.sin(ph)) * amp_lift,
                        -amp_sw * math.cos(ph), amp_sw * math.cos(ph),
                    )
                _pixelate_guide_to_art_grid(im_fb, 4, art_size, cell_px).save(os.path.join(scratch_dir, f"guide_npc_{kind}_{d}_4f.png"))
        print(f"[prep-guides ({_PROFILE['id']})] Wrote 4f blocky walk/run guides into {scratch_dir}")
        return

    # 1. 3-view guides (adult 1.0x ~55 art px, child 0.87x ~48 art px)
    g3_adult = _draw_silhouette_3view_guide(1.0).convert("RGB")
    g3_child = _draw_silhouette_3view_guide(48.0 / 55.0).convert("RGB")
    g3_adult.save(os.path.join(scratch_dir, "guide_npc_3view_adult.png"))
    g3_child.save(os.path.join(scratch_dir, "guide_npc_3view_child.png"))

    # 2. Slice 4-frame strips (cols [0, 1, 3, 4]) from smooth v3 6-frame guides
    cols_4f = [0, 1, 3, 4]
    for kind in ("walk", "run"):
        for direction in ("down", "right", "up"):
            src_path = os.path.join(scratch_dir, f"guide_v3_{kind}_{direction}_6f.png")
            if not os.path.isfile(src_path):
                raise FileNotFoundError(f"Missing required v3 guide: {src_path}")
            src = Image.open(src_path).convert("RGBA")
            cell_w = src.width // 6
            cell_h = src.height
            out_adult = Image.new("RGBA", (cell_w * 4, cell_h), BG_CREAM + (255,))
            out_child = Image.new("RGBA", (cell_w * 4, cell_h), BG_CREAM + (255,))
            for dst_i, col_i in enumerate(cols_4f):
                c = src.crop((col_i * cell_w, 0, (col_i + 1) * cell_w, cell_h))
                out_adult.paste(c, (dst_i * cell_w, 0))
                if kind == "walk":
                    c_child = _scale_cell_uniform_to_foot(c, 48.0 / 55.0, foot_y=240)
                    out_child.paste(c_child, (dst_i * cell_w, 0))
            out_adult.convert("RGB").save(os.path.join(scratch_dir, f"guide_npc_{kind}_{direction}_4f.png"))
            if kind == "walk":
                out_child.convert("RGB").save(os.path.join(scratch_dir, f"guide_npc_walk_child_{direction}_4f.png"))

    print(f"[prep-guides] Wrote NPC 3-view and 4f walk/run guides into {scratch_dir}")


def _split_horizontal_strip_smart(img: Image.Image, n_cells: int, bg_tol: float = 42.0) -> list[Image.Image]:
    """
    Splits a 1xN horizontal strip using background projection valleys near nominal splits
    so slightly off-center AI characters are never clipped across cell boundaries.
    """
    rgb_img = img.convert("RGB")
    w, h = rgb_img.size
    arr = np.array(rgb_img, dtype=np.float32)
    border_pts = np.concatenate([arr[2, :], arr[h - 3, :], arr[:, 2], arr[:, w - 3]], axis=0)
    bg_col = np.median(border_pts, axis=0)
    dist = np.linalg.norm(arr - bg_col[None, None, :], axis=2)
    fg = dist > bg_tol
    col_sum = np.sum(fg, axis=0)

    cuts = [0]
    nom_w = w / float(n_cells)
    search_rad = max(12, int(nom_w * 0.22))
    for k in range(1, n_cells):
        nom_x = int(round(k * nom_w))
        lo = max(cuts[-1] + 24, nom_x - search_rad)
        hi = min(w - 24 * (n_cells - k), nom_x + search_rad)
        if lo >= hi:
            cuts.append(nom_x)
            continue
        window = col_sum[lo:hi + 1]
        min_val = int(window.min())
        cand = np.where(window == min_val)[0] + lo
        # Prefer split closest to nominal x among zero/min-ink columns
        best_x = int(cand[np.argmin(np.abs(cand - nom_x))])
        cuts.append(best_x)
    cuts.append(w)

    # Pad each extracted cell squarely with border color so period estimation & onion-skin work cleanly
    pad_rgb = tuple(int(round(v)) for v in bg_col.tolist())
    cells: list[Image.Image] = []
    target_w = max(int(round(nom_w)), h)
    for i in range(n_cells):
        crop = rgb_img.crop((cuts[i], 0, cuts[i + 1], h))
        cw, ch = crop.size
        cell = Image.new("RGB", (max(cw + 24, target_w), ch), pad_rgb)
        cell.paste(crop, ((cell.width - cw) // 2, 0))
        cells.append(cell)
    return cells


def _clean_outer_pale_edge(img: Image.Image) -> Image.Image:
    """
    Cleans pale low-chroma pixels on the outer foreground contour without eroding into white/cream clothes:
    - Stray outer fringe specks (<= 1 cardinal fg neighbor) are removed (`alpha = 0`).
    - Exposed pale garment boundaries (>= 2 cardinal fg neighbors where AI left an outline break)
      are sealed with crisp protagonist ink outline `#14151B`.
    """
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return Image.fromarray(arr)
    h, w = fg.shape
    padded = np.pad(fg, 1, constant_values=False)
    adj_ext = (
        (~padded[:-2, 1:-1])
        | (~padded[2:, 1:-1])
        | (~padded[1:-1, :-2])
        | (~padded[1:-1, 2:])
    )
    nbr_cnt = (
        padded[:-2, 1:-1].astype(np.int32)
        + padded[2:, 1:-1].astype(np.int32)
        + padded[1:-1, :-2].astype(np.int32)
        + padded[1:-1, 2:].astype(np.int32)
    )
    rgb = arr[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    chroma = np.max(rgb, axis=2) - np.min(rgb, axis=2)
    pale_edge = fg & adj_ext & (luma >= 200.0) & (chroma <= 45.0)
    specks = pale_edge & (nbr_cnt <= 1)
    breaks = pale_edge & (nbr_cnt >= 2)
    arr[specks] = [0, 0, 0, 0]
    arr[breaks] = [20, 21, 27, 255]
    return Image.fromarray(arr)


def _quantize_cell_to_art(
    cell: Image.Image,
    forced_period: tuple[float, float],
    keep_detached_near_dist: int = 0,
) -> Image.Image:
    clean = remove_bg_clean(cell, tol=44.0, remove_interior_holes=False)
    clean = filter_cell_components(
        clean,
        keep_largest_cc=True,
        keep_detached_near_dist=keep_detached_near_dist,
    )
    art, _ = perfect_pixelize(
        clean,
        forced_period=forced_period,
        palette_merge_dist=6.0,
        preserve_interior=True,
        skip_fringe=True,
    )
    return _clean_outer_pale_edge(art)


def _process_strip_cells(
    raw_img: Image.Image,
    n_cells: int,
    expected_art_h: float,
    period_frame_indices: list[int] | None = None,
    remove_interior_holes: bool = False,
    hole_tol: float = 8.0,
) -> tuple[list[Image.Image], tuple[float, float]]:
    raw_cells = _split_horizontal_strip_smart(raw_img, n_cells=n_cells)
    clean_cells = [
        filter_cell_components(
            remove_bg_clean(
                c,
                tol=44.0,
                remove_interior_holes=remove_interior_holes,
                hole_tol=hole_tol,
            ),
            keep_largest_cc=True,
        )
        for c in raw_cells
    ]
    period_frames = [clean_cells[i] for i in period_frame_indices] if period_frame_indices else clean_cells
    sp = estimate_sheet_period(
        period_frames,
        min_p=2.5,
        max_p=24.0,
        expected_art_h=expected_art_h,
    )
    art_frames: list[Image.Image] = []
    for c in clean_cells:
        art, _ = perfect_pixelize(
            c,
            forced_period=sp,
            palette_merge_dist=6.0,
            preserve_interior=True,
            skip_fringe=True,
        )
        art = _clean_outer_pale_edge(art)
        art_frames.append(art)
    aligned = align_frames_onionskin(
        art_frames,
        canvas_art=CANVAS_ART,
        foot_y=FOOT_ART_Y,
        allow_nearest_resize=False,
    )
    aligned = [_fill_enclosed_pinholes(_clean_outer_pale_edge(f)) for f in aligned]
    return aligned, sp


def _extract_tailored_palette(images: list[Image.Image], max_colors: int = 28) -> list[str]:
    """
    Extracts up to `max_colors` representative opaque colors from quantized 64x64 art frames,
    always including protagonist-locked dark outlines and crisp white eye highlight.
    """
    samples: list[np.ndarray] = []
    for im in images:
        arr = np.array(im.convert("RGBA"), dtype=np.uint8)
        fg = arr[:, :, 3] > 0
        if np.any(fg):
            samples.append(arr[:, :, :3][fg])
            # Up-weight upper-center face pixels (eyes, mouth, cheeks) so small facial details
            # are never dropped by pixel-count frequency in FASTOCTREE quantization.
            fh, fw = fg.shape
            face_roi = np.zeros_like(fg)
            face_roi[0:min(fh, 34), max(0, fw // 2 - 12):min(fw, fw // 2 + 12)] = True
            face_px = arr[:, :, :3][fg & face_roi]
            if len(face_px):
                samples.extend([face_px] * 5)
    if not samples:
        return list(ANCHOR_PALETTE_HEX)
    all_rgb = np.concatenate(samples, axis=0)
    # Build a flat strip image of opaque pixels so FASTOCTREE preserves exact perceptual clusters
    n_px = len(all_rgb)
    side = max(8, int(np.ceil(np.sqrt(n_px))))
    buf = np.zeros((side * side, 3), dtype=np.uint8)
    buf[:n_px] = all_rgb
    if n_px < side * side:
        buf[n_px:] = all_rgb[np.arange(side * side - n_px) % n_px]
    strip = Image.fromarray(buf.reshape(side, side, 3))

    # Reserve slots for protagonist anchor colors (#040406, #14151B, #202328, #F2ECE4)
    q_slots = max(8, max_colors - len(ANCHOR_PALETTE_HEX))
    q_img = strip.quantize(colors=q_slots, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).convert("RGB")
    q_arr = np.array(q_img, dtype=np.uint8).reshape(-1, 3)
    uniq = np.unique(q_arr, axis=0)

    pal_list: list[str] = list(ANCHOR_PALETTE_HEX)
    seen = {tuple(_hex_to_rgb(h)) for h in pal_list}
    for r, g, b in uniq.tolist():
        key = (int(r), int(g), int(b))
        if key not in seen:
            # Skip near-duplicate noise very close to existing anchors
            too_close = False
            for sr, sg, sb in seen:
                if abs(r - sr) + abs(g - sg) + abs(b - sb) <= 6:
                    too_close = True
                    break
            if not too_close:
                seen.add(key)
                pal_list.append(_rgb_to_hex(key))
        if len(pal_list) >= max_colors:
            break
    return pal_list[:max_colors]


def _audit_rgba_metrics(img: Image.Image) -> dict[str, int]:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    alpha = arr[:, :, 3]
    semi_alpha = int(np.sum((alpha > 0) & (alpha < 255)))
    fg = alpha == 255
    uniq = int(len(np.unique(arr[:, :, :3][fg], axis=0))) if np.any(fg) else 0
    # Check outer_pale: edge opaque pixels that are bright + low chroma (pale cream halo)
    padded = np.pad(fg, 1, constant_values=False)
    edge = fg & (
        (~padded[:-2, 1:-1])
        | (~padded[2:, 1:-1])
        | (~padded[1:-1, :-2])
        | (~padded[1:-1, 2:])
    )
    rgb_e = arr[:, :, :3][edge].astype(np.int32)
    if len(rgb_e):
        luma = 0.299 * rgb_e[:, 0] + 0.587 * rgb_e[:, 1] + 0.114 * rgb_e[:, 2]
        chroma = rgb_e.max(axis=1) - rgb_e.min(axis=1)
        outer_pale = int(np.sum((luma >= 205) & (chroma <= 42)))
    else:
        outer_pale = 0
    return {"colors": uniq, "semi_alpha": semi_alpha, "outer_pale": outer_pale}


def _find_universal_collar_row(arr: np.ndarray) -> int:
    """
    Finds the chin/collar transition row on an arbitrary quantized 64x64 character.
    Uses narrowest silhouette span (or minimum inner row width) around the neck region
    so it works regardless of outfit color.
    """
    fg = arr[:, :, 3] > 0
    ys = np.where(fg)[0]
    if not len(ys):
        return HEAD_LOCK_Y_MAX
    y_top = int(ys.min())
    y_bot = int(ys.max())
    h = max(12, y_bot - y_top + 1)
    # Neck sits ~34%..46% down from hair crown
    r0 = max(1, y_top + int(round(h * 0.33)))
    r1 = min(CANVAS_ART - 6, y_top + int(round(h * 0.46)))
    best_y = y_top + int(round(h * 0.39))
    best_cnt = 999
    cx0 = max(0, int(round(CANVAS_ART * 0.31)))
    cx1 = min(CANVAS_ART, int(round(CANVAS_ART * 0.69)))
    for y in range(r0, r1 + 1):
        # Count central core opaque pixels so side pigtails/braids don't distort neck width
        cnt = int(np.sum(fg[y, cx0:cx1]))
        if 2 <= cnt < best_cnt:
            best_cnt = cnt
            best_y = y
    return best_y


def _lock_npc_head_from_idle(
    frames: list[Image.Image],
    idle_img: Image.Image,
    direction: str,
    bob_dy_seq: list[int] | None = None,
    max_dx: int = 2,
    dy_range: tuple[int, int] = (-2, 2),
) -> list[Image.Image]:
    """
    Universal Option A Master Head-Lock for any NPC:
    Extracts the canonical head above `idle_collar_y` from `idle_img` and stamps it cleanly
    onto every walk/run frame aligned to each frame's collar center without clipping chest pixels.
    """
    idle_arr = np.array(idle_img.convert("RGBA"), dtype=np.uint8)
    idle_fg = idle_arr[:, :, 3] > 0
    idle_ys = np.where(idle_fg)[0]
    idle_y_top = int(idle_ys.min()) if len(idle_ys) else 6
    idle_collar_y = _find_universal_collar_row(idle_arr)
    yy, xx = np.indices((CANVAS_ART, CANVAS_ART))

    # Extract head mask cleanly above idle_collar_y (and exclude distant low hanging braids only if below shoulders)
    head_mask = idle_fg & (yy < idle_collar_y)
    src_ys, src_xs = np.where(head_mask)
    _, idle_nxs = np.where(idle_fg[idle_collar_y:min(CANVAS_ART, idle_collar_y + 4), :])
    idle_neck_cx = float(idle_nxs.mean()) if len(idle_nxs) else (CANVAS_ART * 0.5)

    locked: list[Image.Image] = []
    for fi, fr in enumerate(frames):
        fr_arr = np.array(fr.convert("RGBA"), dtype=np.uint8)
        fr_fg = fr_arr[:, :, 3] > 0
        fr_ys = np.where(fr_fg)[0]
        frame_y_top = int(fr_ys.min()) if len(fr_ys) else idle_y_top
        frame_collar_y = _find_universal_collar_row(fr_arr)

        collar_band = fr_fg[frame_collar_y:min(CANVAS_ART, frame_collar_y + 4), :]
        _, fr_nxs = np.where(collar_band)
        frame_neck_cx = float(fr_nxs.mean()) if len(fr_nxs) else idle_neck_cx

        dx = max(-max_dx, min(max_dx, int(round(frame_neck_cx - idle_neck_cx))))
        if bob_dy_seq is not None and fi < len(bob_dy_seq):
            dy = bob_dy_seq[fi]
        else:
            dy = max(dy_range[0], min(dy_range[1], frame_y_top - idle_y_top))
        dy = max(dy, frame_collar_y - idle_collar_y)

        # Erase old walk frame head strictly above collar line so shoulders/collar stay intact
        erase_y = max(frame_collar_y, HEAD_LOCK_Y_MAX + 1 + dy) if _PROFILE["id"] != "scheme_a_64" else frame_collar_y
        erase = yy < min(CANVAS_ART, erase_y)
        if direction == "right" and _PROFILE["id"] == "scheme_a_64":
            # In side profile, clean chin tip area only slightly at collar line
            erase |= (yy == frame_collar_y) & (xx >= int(round(frame_neck_cx)))
        fr_arr[erase] = 0

        dst_ys = src_ys + dy
        dst_xs = src_xs + dx
        ok = (dst_ys >= 0) & (dst_ys < CANVAS_ART) & (dst_xs >= 0) & (dst_xs < CANVAS_ART)
        fr_arr[dst_ys[ok], dst_xs[ok]] = idle_arr[src_ys[ok], src_xs[ok]]

        # Seal any 1-2px horizontal neck/collar transparent crack left between pasted head and torso
        if np.any(ok):
            hy_max = int(dst_ys[ok].max())
            hx_min = int(dst_xs[ok].min()) + 2
            hx_max = int(dst_xs[ok].max()) - 2
            for y_gap in range(max(1, hy_max - 1), min(CANVAS_ART - 2, hy_max + 3)):
                for x_gap in range(max(1, hx_min), min(CANVAS_ART - 1, hx_max + 1)):
                    if fr_arr[y_gap, x_gap, 3] == 0:
                        above = fr_arr[y_gap - 1, x_gap, 3] > 0
                        below1 = fr_arr[y_gap + 1, x_gap, 3] > 0
                        below2 = fr_arr[y_gap + 2, x_gap, 3] > 0
                        if above and (below1 or below2):
                            src_p = fr_arr[y_gap + 1, x_gap] if below1 else fr_arr[y_gap + 2, x_gap]
                            fr_arr[y_gap, x_gap] = src_p

        res = _fill_enclosed_pinholes(_clean_outer_pale_edge(Image.fromarray(fr_arr)))
        locked.append(res)
    return locked


def _render_vs_player_preview(
    npc_id: str,
    npc_views: list[Image.Image],
    out_path: str,
    palette_count: int,
    player_walk_path: str | None = None,
) -> None:
    """Renders Protagonist (Down/Right/Up) vs NPC (Down/Right/Up) at 4x on checker & wood floor."""
    p_path = player_walk_path if (player_walk_path and os.path.isfile(player_walk_path)) else PLAYER_WALK_PATH
    p_sheet = Image.open(p_path).convert("RGBA")
    p_cell = max(16, p_sheet.height // 4)
    p_down = p_sheet.crop((0, 0, p_cell, p_cell)).resize((256, 256), Image.Resampling.NEAREST)
    p_right = p_sheet.crop((0, p_cell * 2, p_cell, p_cell * 3)).resize((256, 256), Image.Resampling.NEAREST)
    p_up = p_sheet.crop((0, p_cell * 3, p_cell, p_cell * 4)).resize((256, 256), Image.Resampling.NEAREST)
    p_views = [p_down, p_right, p_up]

    floor_tile = None
    if os.path.isfile(FLOOR_TILE_PATH):
        floor_tile = Image.open(FLOOR_TILE_PATH).convert("RGBA").resize((128, 128), Image.Resampling.NEAREST)

    pw, ph = 256, 256
    canvas = Image.new("RGBA", (pw * 6 + 48, ph * 2 + 80), (34, 36, 44, 255))
    draw = ImageDraw.Draw(canvas)

    # Top half = checker, Bottom half = wood floor
    for row_idx, mode in enumerate(("checker", "floor")):
        oy = 44 + row_idx * (ph + 20)
        for col_idx, im in enumerate(p_views + [v.resize((256, 256), Image.Resampling.NEAREST) for v in npc_views]):
            ox = 16 + col_idx * pw + (16 if col_idx >= 3 else 0)
            if mode == "checker":
                for yy in range(oy, oy + ph, 16):
                    for xx in range(ox, ox + pw, 16):
                        col = (52, 56, 64, 255) if ((xx // 16 + yy // 16) % 2 == 0) else (62, 66, 74, 255)
                        draw.rectangle([xx, yy, min(ox + pw - 1, xx + 15), min(oy + ph - 1, yy + 15)], fill=col)
            else:
                if floor_tile is not None:
                    for ty in (0, 128):
                        for tx in (0, 128):
                            canvas.paste(floor_tile, (ox + tx, oy + ty))
                else:
                    draw.rectangle([ox, oy, ox + pw - 1, oy + ph - 1], fill=(120, 88, 56, 255))
            canvas.paste(im, (ox, oy), im)
            draw.rectangle([ox, oy, ox + pw - 1, oy + ph - 1], outline=(84, 90, 102, 255))

    # Height stats
    heights = []
    outer_pales = []
    for v in npc_views:
        arr = np.array(v, dtype=np.uint8)
        ys = np.where(arr[:, :, 3] > 0)[0]
        heights.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
        outer_pales.append(_audit_rgba_metrics(v)["outer_pale"])

    font = ImageFont.load_default()
    draw.text(
        (16, 12),
        f"Style Anchor: Player (left 3) vs {npc_id} (right 3) | art_h={heights} | colors={palette_count} | outer_pale={outer_pales}",
        fill=(242, 236, 228, 255),
        font=font,
    )
    canvas.convert("RGB").save(out_path)


def _parse_exception_colors(raw: str | None) -> list[str] | None:
    if not raw:
        return None
    cols = [c.strip().upper() for c in str(raw).split(",") if c.strip()]
    if len(cols) > MAX_EXCEPTIONS_PER_ASSET:
        raise ValueError(f"At most {MAX_EXCEPTIONS_PER_ASSET} exception colors allowed, got {len(cols)}")
    return cols


def cmd_build_3view(
    npc_id: str,
    raw_img_path: str,
    target_h: float,
    scratch_dir: str,
    use_master_palette: bool = True,
    exception_colors: list[str] | None = None,
    player_walk_path: str | None = None,
) -> None:
    os.makedirs(scratch_dir, exist_ok=True)
    if _PROFILE["id"] != "scheme_a_64":
        cells = _slice_raw_strip(raw_img_path, 3)
        q_views = _quantize_cells_adaptive(cells, ["down", "right", "up"], _PROFILE, f"npc3v:{npc_id}")
        aligned = align_frames_onionskin(q_views, canvas_art=CANVAS_ART, foot_y=FOOT_ART_Y + 1, allow_nearest_resize=False)
        head_y_max = int(_PROFILE["character"]["head_lock_y_max"])
        waist_y = int(round(float(_PROFILE["character"]["landmarks"]["waist_y"])))
        views_art = []
        for nm, f in zip(("down", "right", "up"), aligned):
            f2 = _binarize_alpha(_snap_foot_to(_fill_enclosed_pinholes(f), FOOT_ART_Y))
            if nm == "up":
                f2 = _clean_back_collar_white_speck(f2, head_y_max=head_y_max, waist_y=waist_y)
            views_art.append(f2)
        period = (0.0, 0.0)
    else:
        raw = Image.open(raw_img_path).convert("RGB")
        views_art, period = _process_strip_cells(raw, n_cells=3, expected_art_h=target_h)
    if use_master_palette:
        rel_npc = f"npcs/{npc_id}_sheet.png"
        raw_strip = Image.new("RGBA", (CANVAS_ART * 3, CANVAS_ART), (0, 0, 0, 0))
        for i, v in enumerate(views_art):
            raw_strip.paste(v, (i * CANVAS_ART, 0), v)
        allowed = get_allowed_palette_for_asset(rel_npc, exception_colors, profile=_PROFILE)
        max_npc_c = get_subset_limit(rel_npc, _PROFILE)
        _, palette = snap_to_master_subset(
            raw_strip,
            max_colors=max_npc_c,
            allowed_palette=allowed,
            protect_outer_pale=True,
            face_weight=True,
        )
    else:
        palette = _extract_tailored_palette(views_art, max_colors=24)
    views_locked = [
        _fill_enclosed_pinholes(_clean_outer_pale_edge(snap_to_palette(v, palette)))
        for v in views_art
    ]
    actor_rule = get_outline_rule("npcs/sheet.png", _PROFILE)
    views_locked = [
        seal_missing_outline(
            _clean_outer_pale_edge(snap_to_palette(v, palette)),
            outline_hex=str(actor_rule.get("seal_hex", "auto")),
            luma_thresh=float(actor_rule.get("luma_max", 45.0)),
        )
        for v in views_locked
    ]

    # Save 1:1 art px master 3-view
    art_strip = Image.new("RGBA", (CANVAS_ART * 3, CANVAS_ART), (0, 0, 0, 0))
    for i, v in enumerate(views_locked):
        art_strip.paste(v, (i * CANVAS_ART, 0), v)
    art_out = os.path.join(scratch_dir, f"npc_{npc_id}_3view_art.png")
    art_strip.save(art_out)

    # Save reference strip on #FFF8EA for downstream walk/portrait generation
    ref_scale = max(5, 256 // CANVAS_ART)
    margin = 20
    ref_img = Image.new(
        "RGB",
        (CANVAS_ART * 3 * ref_scale + margin * 2, CANVAS_ART * ref_scale + margin * 2),
        BG_CREAM,
    )
    ref_up = art_strip.resize((CANVAS_ART * 3 * ref_scale, CANVAS_ART * ref_scale), Image.Resampling.NEAREST)
    ref_img.paste(ref_up, (margin, margin), ref_up)
    ref_out = os.path.join(scratch_dir, f"ref_npc_{npc_id}_3view.png")
    ref_img.save(ref_out)

    # Also save isolated single-direction 256px references so directional strips never turn sideways
    single_dim = max(256, CANVAS_ART * max(4, 256 // CANVAS_ART))
    art_sq = CANVAS_ART * max(4, 224 // CANVAS_ART)
    pad_sq = (single_dim - art_sq) // 2
    for dname, view_im in zip(("down", "right", "up"), views_locked):
        s_img = Image.new("RGBA", (single_dim, single_dim), BG_CREAM + (255,))
        s_img.alpha_composite(view_im.resize((art_sq, art_sq), Image.Resampling.NEAREST), (pad_sq, pad_sq))
        s_img.convert("RGB").save(os.path.join(scratch_dir, f"ref_npc_{npc_id}_{dname}.png"))

    pal_out = os.path.join(scratch_dir, f"pal_npc_{npc_id}.json")
    with open(pal_out, "w", encoding="utf-8") as f:
        json.dump(palette, f, indent=2)

    prev_out = os.path.join(scratch_dir, f"preview_{npc_id}_vs_player.png")
    _render_vs_player_preview(npc_id, views_locked, prev_out, len(palette), player_walk_path=player_walk_path)

    metrics = _audit_rgba_metrics(art_strip)
    gap_res = count_missing_outline_gaps(art_strip, luma_thresh=float(actor_rule.get("luma_max", 45.0)), cell_size=(CANVAS_ART, CANVAS_ART))
    heights = []
    for v in views_locked:
        ys = np.where(np.array(v)[:, :, 3] > 0)[0]
        heights.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
    print(
        f"[build-3view ({_PROFILE['id']})] {npc_id}: period=({period[0]:.2f},{period[1]:.2f}), heights={heights}, "
        f"colors={metrics['colors']}, semi_alpha={metrics['semi_alpha']}, outer_pale={metrics['outer_pale']}, gaps={gap_res['gap_count']}"
    )
    max_npc_c = get_subset_limit(f"npcs/{npc_id}_sheet.png", _PROFILE)
    if metrics["colors"] > max_npc_c or metrics["semi_alpha"] > 0 or metrics["outer_pale"] > 0 or gap_res["gap_count"] > 0:
        raise RuntimeError(f"3-view audit failed for {npc_id}: {metrics}, gaps={gap_res['gap_count']}")


def _save_walk_gif(rows_art: list[list[Image.Image]], out_gif: str, fps: float = 6.0) -> None:
    scale = 4
    n_dirs = len(rows_art)
    n_frames = len(rows_art[0])
    frames_pil: list[Image.Image] = []
    for fi in range(n_frames):
        can = Image.new("RGBA", (CANVAS_ART * scale * n_dirs, CANVAS_ART * scale), (242, 236, 228, 255))
        for di in range(n_dirs):
            fr = rows_art[di][fi].resize((CANVAS_ART * scale, CANVAS_ART * scale), Image.Resampling.NEAREST)
            can.paste(fr, (di * CANVAS_ART * scale, 0), fr)
        frames_pil.append(can.convert("RGB"))
    frames_pil[0].save(
        out_gif,
        save_all=True,
        append_images=frames_pil[1:],
        duration=int(round(1000.0 / fps)),
        loop=0,
    )


def _save_walk_qa(rows_art: list[list[Image.Image]], out_qa: str, npc_id: str) -> None:
    z = max(2, 192 // CANVAS_ART)
    cw, ch = CANVAS_ART * z, CANVAS_ART * z
    lw, hdr = 110, 34
    n_cols = len(rows_art[0])
    qa = Image.new("RGB", (lw + n_cols * cw, hdr + len(rows_art) * ch), BG_CREAM)
    qd = ImageDraw.Draw(qa)
    font = _get_font(16)
    qd.rectangle([0, 0, qa.width, hdr], fill=(34, 36, 44))
    for c in range(n_cols):
        qd.text((lw + c * cw + cw // 3, 7), f"F{c}", fill=(250, 242, 210), font=font)
    for r, (dname, seq) in enumerate(zip(("DOWN", "RIGHT", "UP"), rows_art)):
        y0 = hdr + r * ch
        qd.rectangle([0, y0, lw, y0 + ch], fill=(44, 46, 54))
        qd.text((16, y0 + ch // 2 - 10), f"{npc_id[:8]} {dname}", fill=(250, 242, 210), font=font)
        for c, f in enumerate(seq):
            tile = Image.new("RGBA", (cw, ch), BG_CREAM + (255,))
            tile.alpha_composite(f.resize((cw, ch), Image.Resampling.NEAREST))
            qa.paste(tile.convert("RGB"), (lw + c * cw, y0))
    qa.save(out_qa)


def cmd_build_walk(
    npc_id: str,
    raw_down: str,
    raw_right: str,
    raw_up: str,
    target_h: float,
    scratch_dir: str,
    out_sheet: str | None = None,
    use_master_col0: bool = True,
) -> None:
    os.makedirs(NPCS_OUT_DIR, exist_ok=True)
    art_3view_path = os.path.join(scratch_dir, f"npc_{npc_id}_3view_art.png")
    pal_path = os.path.join(scratch_dir, f"pal_npc_{npc_id}.json")
    if not os.path.isfile(art_3view_path) or not os.path.isfile(pal_path):
        raise FileNotFoundError(f"Run --build-3view for {npc_id} before --build-walk")

    art_3view = Image.open(art_3view_path).convert("RGBA")
    with open(pal_path, "r", encoding="utf-8") as f:
        palette: list[str] = json.load(f)

    idle_views = {
        "down": art_3view.crop((0, 0, CANVAS_ART, CANVAS_ART)),
        "right": art_3view.crop((CANVAS_ART, 0, CANVAS_ART * 2, CANVAS_ART)),
        "up": art_3view.crop((CANVAS_ART * 2, 0, CANVAS_ART * 3, CANVAS_ART)),
    }

    dir_inputs = [("down", raw_down), ("right", raw_right), ("up", raw_up)]
    rows_art: list[list[Image.Image]] = []
    head_y_max = int(_PROFILE["character"]["head_lock_y_max"])
    waist_y = int(round(float(_PROFILE["character"]["landmarks"]["waist_y"])))

    for direction, path in dir_inputs:
        if _PROFILE["id"] != "scheme_a_64":
            cells = _slice_raw_strip(path, 4)
            q_frames = _quantize_cells_adaptive(cells, [direction] * 4, _PROFILE, f"npc_{npc_id}:{direction}")
            aligned = align_frames_onionskin(q_frames, canvas_art=CANVAS_ART, foot_y=FOOT_ART_Y + 1, allow_nearest_resize=False)
            gen_cells = []
            for f in aligned:
                f2 = _binarize_alpha(_snap_foot_to(_fill_enclosed_pinholes(f), FOOT_ART_Y))
                if direction == "up":
                    f2 = _clean_back_collar_white_speck(f2, head_y_max=head_y_max, waist_y=waist_y)
                gen_cells.append(snap_to_palette(f2, palette))
            period = (0.0, 0.0)
        else:
            raw = Image.open(path).convert("RGB")
            gen_cells, period = _process_strip_cells(
                raw,
                n_cells=4,
                expected_art_h=target_h,
                remove_interior_holes=True,
                hole_tol=8.0,
            )
            gen_cells = [snap_to_palette(c, palette) for c in gen_cells]
        if use_master_col0:
            if _PROFILE["id"] != "scheme_a_64" and direction in ("down", "up"):
                seq = [
                    idle_views[direction].copy(),
                    gen_cells[1],
                    gen_cells[2],
                    gen_cells[3],
                ]
            else:
                seq = [
                    idle_views[direction].copy(),
                    gen_cells[0],
                    gen_cells[1],
                    gen_cells[2],
                ]
            locked_moving = _lock_npc_head_from_idle(
                seq[1:],
                idle_views[direction],
                direction=direction,
                bob_dy_seq=[1, 0, 1],
            )
            seq = [seq[0]] + [snap_to_palette(f, palette) for f in locked_moving]
        else:
            locked = _lock_npc_head_from_idle(
                gen_cells,
                idle_views[direction],
                direction=direction,
                bob_dy_seq=[1, 0, 1, 0],
            )
            seq = [snap_to_palette(f, palette) for f in locked]

        rows_art.append(seq)
        hs = []
        for f in seq:
            ys = np.where(np.array(f)[:, :, 3] > 0)[0]
            hs.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
        print(f"  [{npc_id} {direction}] period=({period[0]:.2f},{period[1]:.2f}), frame_heights={hs}")

    actor_rule = get_outline_rule(f"npcs/{npc_id}_sheet.png", _PROFILE)
    sheet_art = Image.new("RGBA", (CANVAS_ART * 4, CANVAS_ART * 3), (0, 0, 0, 0))
    for r, row_frames in enumerate(rows_art):
        for c, fr in enumerate(row_frames):
            sealed = seal_missing_outline(
                fr,
                outline_hex=str(actor_rule.get("seal_hex", "auto")),
                luma_thresh=float(actor_rule.get("luma_max", 45.0)),
            )
            sheet_art.paste(sealed, (c * CANVAS_ART, r * CANVAS_ART), sealed)

    sheet_out = (
        sheet_art.resize((CANVAS_ART * 4 * UPSCALE, CANVAS_ART * 3 * UPSCALE), Image.Resampling.NEAREST)
        if UPSCALE > 1
        else sheet_art
    )
    dest_path = out_sheet or os.path.join(NPCS_OUT_DIR, f"{npc_id}_sheet.png")
    os.makedirs(os.path.dirname(os.path.abspath(dest_path)), exist_ok=True)
    sheet_out.save(dest_path)

    metrics = _audit_rgba_metrics(sheet_out)
    gap_res = count_missing_outline_gaps(sheet_art, luma_thresh=float(actor_rule.get("luma_max", 45.0)), cell_size=(CANVAS_ART, CANVAS_ART))
    max_npc_c = get_subset_limit(f"npcs/{npc_id}_sheet.png", _PROFILE)
    print(
        f"[build-walk ({_PROFILE['id']})] Wrote {dest_path} ({sheet_out.size[0]}x{sheet_out.size[1]}) | "
        f"colors={metrics['colors']}/{max_npc_c} | semi_alpha={metrics['semi_alpha']} | outer_pale={metrics['outer_pale']} | gaps={gap_res['gap_count']}"
    )
    if metrics["colors"] > max_npc_c or metrics["semi_alpha"] > 0 or metrics["outer_pale"] > 0 or gap_res["gap_count"] > 0:
        raise RuntimeError(f"Walk sheet audit failed for {dest_path}: {metrics}, gaps={gap_res['gap_count']}")

    tag = "run" if not use_master_col0 else "walk"
    _save_walk_gif(rows_art, os.path.join(scratch_dir, f"anim_{npc_id}_{tag}.gif"), fps=6.0)
    _save_walk_qa(rows_art, os.path.join(scratch_dir, f"qa_{npc_id}_{tag}.png"), npc_id)


def cmd_build_portrait(
    npc_id: str,
    raw_portrait: str,
    scratch_dir: str,
    use_master_palette: bool = True,
    exception_colors: list[str] | None = None,
    out_file: str | None = None,
) -> None:
    os.makedirs(PORTRAITS_OUT_DIR, exist_ok=True)
    raw = Image.open(raw_portrait).convert("RGB")
    clean = remove_bg_clean(raw, tol=44.0, remove_interior_holes=False)
    clean = filter_cell_components(clean, keep_largest_cc=True)

    arr = np.array(clean, dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        raise RuntimeError(f"Portrait {raw_portrait} has empty foreground after background removal")
    ys, xs = np.where(fg)
    crop = clean.crop((int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1))

    exp_ph = max(24.0, float(PORTRAIT_ART) - 4.0)
    sp = estimate_sheet_period([crop], min_p=2.5, max_p=max(24.0, crop.height / max(16.0, exp_ph * 0.7)), expected_art_h=exp_ph)
    art, _ = perfect_pixelize(
        crop,
        forced_period=sp,
        palette_merge_dist=4.5,
        preserve_interior=True,
        skip_fringe=True,
    )
    if _PROFILE["id"] != "scheme_a_64":
        art = _prune_outer_1px_spurs(art)
    art = _clean_outer_pale_edge(art)

    max_pw = max(8, PORTRAIT_ART - 2)
    max_ph = max(8, PORTRAIT_ART - 4)
    aw, ah = art.size
    if aw > max_pw or ah > max_ph:
        scale = min(float(max_pw) / aw, float(max_ph) / ah)
        art = art.resize((max(8, int(round(aw * scale))), max(8, int(round(ah * scale)))), Image.Resampling.NEAREST)
    can = Image.new("RGBA", (PORTRAIT_ART, PORTRAIT_ART), (0, 0, 0, 0))
    dx = (PORTRAIT_ART - art.width) // 2
    dy = PORTRAIT_ART - art.height
    can.paste(art, (dx, dy), art)
    can = _fill_enclosed_pinholes(_clean_outer_pale_edge(can))

    rel_port = f"portraits/portrait_{npc_id}.png"
    max_port_c = get_subset_limit(rel_port, _PROFILE)
    if use_master_palette:
        allowed = get_allowed_palette_for_asset(rel_port, exception_colors, profile=_PROFILE)
        can, _palette = snap_to_master_subset(
            can,
            max_colors=max_port_c,
            allowed_palette=allowed,
            protect_outer_pale=True,
            face_weight=True,
        )
    else:
        palette = _extract_tailored_palette([can], max_colors=min(30, max_port_c))
        can = snap_to_palette(can, palette)
        can = _clean_outer_pale_edge(can)
        can = snap_to_palette(can, palette)
    port_rule = get_outline_rule(rel_port, _PROFILE)
    can = seal_missing_outline(
        can,
        outline_hex=str(port_rule.get("seal_hex", "auto")),
        luma_thresh=float(port_rule.get("luma_max", 45.0)),
    )

    out_dim = PORTRAIT_ART * PORTRAIT_UPSCALE
    out_256 = can.resize((out_dim, out_dim), Image.Resampling.NEAREST) if PORTRAIT_UPSCALE > 1 else can
    dest_path = out_file or os.path.join(PORTRAITS_OUT_DIR, f"portrait_{npc_id}.png")
    os.makedirs(os.path.dirname(os.path.abspath(dest_path)), exist_ok=True)
    out_256.save(dest_path)

    metrics = _audit_rgba_metrics(out_256)
    gap_res = count_missing_outline_gaps(can, luma_thresh=float(port_rule.get("luma_max", 45.0)), cell_size=(PORTRAIT_ART, PORTRAIT_ART))
    print(
        f"[build-portrait ({_PROFILE['id']})] Wrote {dest_path} ({out_dim}x{out_dim}, period=({sp[0]:.2f},{sp[1]:.2f})) | "
        f"colors={metrics['colors']}/{max_port_c} | semi_alpha={metrics['semi_alpha']} | outer_pale={metrics['outer_pale']} | gaps={gap_res['gap_count']}"
    )
    if metrics["colors"] > max_port_c or metrics["semi_alpha"] > 0 or metrics["outer_pale"] > 0 or gap_res["gap_count"] > 0:
        raise RuntimeError(f"Portrait audit failed for {dest_path}: {metrics}, gaps={gap_res['gap_count']}")


def main() -> None:
    parser = argparse.ArgumentParser(description="AI-to-Pixel NPC & Portrait Processor")
    parser.add_argument("--scratch-dir", default=DEFAULT_SCRATCH_DIR)
    parser.add_argument("--profile", default=None, help="Pixel profile id (default: data/pixel_profiles/active.json)")
    sub = parser.add_subparsers(dest="cmd", required=True)

    sub.add_parser("prep-guides", help="Prepare adult/child 3-view and 4f walk/run guides")

    p3 = sub.add_parser("build-3view", help="Process AI 1x3 turnaround into master 3-view & palette")
    p3.add_argument("npc_id")
    p3.add_argument("raw_img")
    p3.add_argument("--target-h", type=float, default=None)
    p3.add_argument("--player-walk", default=None)
    p3.add_argument("--exception-colors", default=None, help="Comma-separated #RRGGBB exceptions")
    p3.add_argument("--legacy-free-palette", action="store_true")

    pw = sub.add_parser("build-walk", help="Process AI 1x4 walk/run strips into sheet")
    pw.add_argument("npc_id")
    pw.add_argument("raw_down")
    pw.add_argument("raw_right")
    pw.add_argument("raw_up")
    pw.add_argument("--target-h", type=float, default=None)
    pw.add_argument("--out-sheet", default=None)
    pw.add_argument("--no-master-col0", action="store_true")

    pp = sub.add_parser("build-portrait", help="Process AI bust portrait into portrait PNG")
    pp.add_argument("npc_id")
    pp.add_argument("raw_portrait")
    pp.add_argument("--out-file", default=None)
    pp.add_argument("--exception-colors", default=None, help="Comma-separated #RRGGBB exceptions")
    pp.add_argument("--legacy-free-palette", action="store_true")

    args_in = list(sys.argv[1:])
    if args_in and args_in[0] in ("--prep-guides", "--build-3view", "--build-walk", "--build-portrait"):
        args_in[0] = args_in[0][2:]
    args = parser.parse_args(args_in)
    _apply_profile(args.profile)
    eff_target_h = float(args.target_h) if getattr(args, "target_h", None) is not None else TARGET_ART_H
    if args.cmd == "prep-guides":
        cmd_prep_guides(args.scratch_dir)
    elif args.cmd == "build-3view":
        cmd_build_3view(
            args.npc_id,
            args.raw_img,
            eff_target_h,
            args.scratch_dir,
            use_master_palette=not args.legacy_free_palette,
            exception_colors=_parse_exception_colors(args.exception_colors),
            player_walk_path=args.player_walk,
        )
    elif args.cmd == "build-walk":
        cmd_build_walk(
            args.npc_id,
            args.raw_down,
            args.raw_right,
            args.raw_up,
            eff_target_h,
            args.scratch_dir,
            out_sheet=args.out_sheet,
            use_master_col0=not args.no_master_col0,
        )
    elif args.cmd == "build-portrait":
        cmd_build_portrait(
            args.npc_id,
            args.raw_portrait,
            args.scratch_dir,
            use_master_palette=not args.legacy_free_palette,
            exception_colors=_parse_exception_colors(args.exception_colors),
            out_file=args.out_file,
        )


if __name__ == "__main__":
    main()
