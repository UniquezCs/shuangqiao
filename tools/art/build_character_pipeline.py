#!/usr/bin/env python3
"""
Generic Profile-Driven Character Sprite Pipeline (--profile <id>).

Reads canvas size, export block scale, target standing height, landmarks, head-lock
thresholds, animation cadence, outline rules, and palette budget strictly from
`data/pixel_profiles/<id>.json` (default: `data/pixel_profiles/active.json`).

Usage:
  python3 tools/art/build_character_pipeline.py --profile chibi_32 \\
    --turnaround <1x3_turnaround.png> --raw-dir <dir> --raw-prefix <prefix> \\
    --out-dir <out_dir> [--prep] [--build]
"""

from __future__ import annotations

import argparse
from collections import deque
import glob
import json
import math
import os
import sys
from typing import Any

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)

for _p in (TOOLS_DIR, ART_DIR):
    if _p not in sys.path:
        sys.path.insert(0, _p)

from perfect_pixel import (  # noqa: E402
    _compute_grad_1d,
    _crop_tight_rgba,
    align_frames_onionskin,
    build_refined_grid,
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
from pixel_profile import (  # noqa: E402
    audit_asset_file,
    get_allowed_palette_for_asset,
    get_outline_rule,
    get_subset_limit,
    load_profile,
)

BG_CREAM = (255, 248, 234)
C_LIMB_OUTLINE = (20, 16, 16)
C_SKIN = (240, 178, 134)
C_HAIR = (34, 34, 38)
C_TORSO = (176, 137, 79)
C_TORSO_SIDE = (156, 118, 66)
C_FRONT_ARM = (226, 185, 120)
C_BACK_ARM = (99, 53, 25)
C_FRONT_LEG = (120, 128, 148)
C_BACK_LEG = (41, 42, 52)
C_SHOE = (30, 28, 32)
C_STOOL = (123, 52, 32)
C_STOOL_DARK = (82, 29, 18)
C_WOOD = (148, 96, 54)
C_IRON = (148, 158, 168)
C_TIN = (180, 192, 204)
C_TIN_DARK = (98, 101, 106)
C_WATER = (104, 158, 150)
C_WATER_LIGHT = (162, 216, 200)

ACTION_TOOL_HEXES: tuple[str, ...] = ("#462A16", "#946036", "#949EA8", "#B4C0CC", "#3B424E")
ACTION_WATER_HEXES: tuple[str, ...] = ("#46867E", "#689E96", "#A2D8C8")


def _resolve_action_palette(base_palette_hex: list[str], action: str, max_cap: int) -> list[str]:
    """Extends base 16-color actor palette with profile-compliant tool/water hues for farming actions."""
    out = [str(c).upper() for c in base_palette_hex]
    seen = set(out)
    if action in ("till", "harvest"):
        extras = ACTION_TOOL_HEXES
    elif action == "water":
        extras = ACTION_TOOL_HEXES + ACTION_WATER_HEXES
    else:
        return out[:max_cap]
    for hx in extras:
        hx_u = str(hx).upper()
        if hx_u not in seen and len(out) < max_cap:
            seen.add(hx_u)
            out.append(hx_u)
    return out[:max_cap]


def _get_font(size: int = 18) -> ImageFont.ImageFont | ImageFont.FreeTypeFont:
    for fp in ("/System/Library/Fonts/PingFang.ttc", "/System/Library/Fonts/STHeiti Medium.ttc"):
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


def _binarize_alpha(im: Image.Image) -> Image.Image:
    arr = np.array(im.convert("RGBA"))
    arr[arr[:, :, 3] < 128, 3] = 0
    arr[arr[:, :, 3] >= 128, 3] = 255
    return Image.fromarray(arr)


def _resolve_actor_palette(profile: dict[str, Any], palette_json: str | None) -> list[str]:
    if palette_json:
        with open(palette_json, "r", encoding="utf-8") as f:
            raw = json.load(f)
        if isinstance(raw, dict):
            return [str(c).upper() for c in raw["colors"]]
        return [str(c).upper() for c in raw]
    char_cfg = profile.get("character", {})
    default_hex = char_cfg.get("default_actor_palette_hex")
    if default_hex:
        return [str(c).upper() for c in default_hex]
    return list(get_allowed_palette_for_asset("player/player_walk_sheet.png", profile))


def _extract_idles(turnaround_path: str, out_dir: str, profile: dict[str, Any], palette_hex: list[str]) -> dict[str, Image.Image]:
    os.makedirs(out_dir, exist_ok=True)
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    target_foot_y = int(char_cfg["foot_y"])
    actor_rule = get_outline_rule("player/player_walk_sheet.png", profile)
    actor_limit = min(len(palette_hex), get_subset_limit("player/player_walk_sheet.png", profile))

    im = Image.open(turnaround_path).convert("RGBA")
    arr = np.array(im)
    alpha = arr[:, :, 3] > 128
    col_has = alpha.any(axis=0)
    spans: list[tuple[int, int]] = []
    in_s = False
    x0 = 0
    for x, v in enumerate(col_has):
        if v and not in_s:
            in_s = True
            x0 = x
        elif not v and in_s:
            in_s = False
            if x - x0 >= 4:
                spans.append((x0, x))
    if in_s and len(col_has) - x0 >= 4:
        spans.append((x0, len(col_has)))
    if len(spans) != 3:
        raise RuntimeError(f"Expected 3 views in turnaround {turnaround_path}, got {spans}")

    out: dict[str, Image.Image] = {}
    for name, (a, b) in zip(("down", "right", "up"), spans):
        sub = alpha[:, a:b]
        ys = np.where(sub.any(axis=1))[0]
        crop = _binarize_alpha(im.crop((a, int(ys.min()), b, int(ys.max()) + 1)))
        if crop.height > art_size or crop.width > art_size:
            sc = min(float(char_cfg["target_art_h"]) / max(1, crop.height), float(art_size - 2) / max(1, crop.width))
            crop = crop.resize((max(4, int(round(crop.width * sc))), max(4, int(round(crop.height * sc)))), Image.Resampling.NEAREST)
        cell = Image.new("RGBA", (art_size, art_size), (0, 0, 0, 0))
        px = (art_size - crop.width) // 2
        py = (target_foot_y + 1) - crop.height
        cell.alpha_composite(crop, (px, py))
        snapped = snap_to_palette(cell, palette_hex)
        if actor_rule.get("enabled", True):
            snapped = seal_missing_outline(
                snapped,
                outline_hex=str(actor_rule.get("seal_hex", "auto")),
                luma_thresh=float(actor_rule.get("luma_max", 45.0)),
                max_colors_cap=actor_limit,
            )
        snapped.save(os.path.join(out_dir, f"idle_{name}.png"))
        out[name] = snapped

    left = out["right"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    left.save(os.path.join(out_dir, "idle_left.png"))
    out["left"] = left
    return out


def _build_ref_3view(idles: dict[str, Image.Image], out_dir: str, profile: dict[str, Any]) -> str:
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    slot_px = max(256, int(char_cfg.get("guide_cell_px", 256)) + 64)
    scale = max(1, (slot_px - 32) // art_size)
    ref = Image.new("RGBA", (slot_px * 3, slot_px), BG_CREAM + (255,))
    for idx, key in enumerate(("down", "right", "up")):
        up = idles[key].resize((art_size * scale, art_size * scale), Image.Resampling.NEAREST)
        ox = idx * slot_px + (slot_px - up.width) // 2
        oy = (slot_px - up.height) // 2
        ref.alpha_composite(up, (ox, oy))
    path = os.path.join(out_dir, "ref_3view.png")
    ref.convert("RGB").save(path)
    return path


def _thick_seg(draw: ImageDraw.ImageDraw, p0: tuple[float, float], p1: tuple[float, float], w: int, col: tuple[int, int, int]) -> None:
    draw.line([p0, p1], fill=col, width=w)
    r = max(1, w // 2)
    for px, py in (p0, p1):
        draw.ellipse([px - r, py - r, px + r, py + r], fill=col)


def _draw_side_mannequin(
    draw: ImageDraw.ImageDraw,
    cx: float,
    gscale: float,
    lm: dict[str, float],
    foot_y: float,
    bob_px: float,
    b_hip_a: float,
    b_knee_b: float,
    f_hip_a: float,
    f_knee_b: float,
    b_arm_a: float,
    f_arm_a: float,
    lean: float = 0.0,
    sit_drop_art: float = 0.0,
    tool_cb=None,
) -> None:
    drop_px = sit_drop_art * gscale
    head_rx = (float(lm["head_w"]) * 0.5) * gscale
    head_top = float(lm["head_top_y"]) * gscale + drop_px
    chin_y = float(lm["chin_y"]) * gscale + drop_px
    waist_y = float(lm["waist_y"]) * gscale + drop_px
    head_ry = max(8.0, (chin_y - head_top) * 0.5)
    sh_dx = lean * 2.0 * gscale
    head_cx = cx + lean * 2.5 * gscale
    head_cy = (head_top + chin_y) * 0.5 - bob_px
    sh_y = chin_y + 0.5 * gscale - bob_px
    hip_y = min(foot_y - 2.0 * gscale, waist_y - bob_px)
    torso_h = max(8.0, hip_y - sh_y)
    leg_h = max(6.0, foot_y - hip_y)
    thigh = leg_h * 0.50
    shin = leg_h * 0.50
    torso_w = max(14, int(round(float(lm["torso_side_w"]) * gscale)))
    limb_w = max(8, int(round(2.5 * gscale)))
    out_pad = max(3, int(round(0.65 * gscale)))

    if sit_drop_art > 0.0:
        draw.rounded_rectangle(
            [cx - 5.5 * gscale, hip_y - 0.5 * gscale, cx + 4.0 * gscale, hip_y + 2.0 * gscale],
            radius=max(3, int(gscale)),
            fill=C_STOOL,
            outline=C_LIMB_OUTLINE,
            width=out_pad,
        )
        draw.rectangle([cx - 3.5 * gscale, hip_y + 2.0 * gscale, cx - 1.5 * gscale, foot_y], fill=C_STOOL_DARK, outline=C_LIMB_OUTLINE, width=max(2, out_pad - 1))
        draw.rectangle([cx + 1.0 * gscale, hip_y + 2.0 * gscale, cx + 3.0 * gscale, foot_y], fill=C_STOOL_DARK, outline=C_LIMB_OUTLINE, width=max(2, out_pad - 1))

    def _leg(hpt: tuple[float, float], ha: float, kb: float, col: tuple[int, int, int]) -> None:
        kx = hpt[0] + math.sin(ha) * thigh
        ky = hpt[1] + math.cos(ha) * thigh
        fx = kx + math.sin(ha - kb) * shin
        fy = ky + math.cos(ha - kb) * shin
        _thick_seg(draw, hpt, (kx, ky), limb_w + out_pad * 2, C_LIMB_OUTLINE)
        _thick_seg(draw, (kx, ky), (fx, fy), limb_w + out_pad * 2 - 2, C_LIMB_OUTLINE)
        _thick_seg(draw, hpt, (kx, ky), limb_w, col)
        _thick_seg(draw, (kx, ky), (fx, fy), max(6, limb_w - 2), col)
        draw.ellipse([fx - limb_w * 0.65, fy - limb_w * 0.35, fx + limb_w * 0.9, fy + limb_w * 0.35], fill=C_SHOE)

    def _arm(spt: tuple[float, float], aa: float, col: tuple[int, int, int]) -> tuple[float, float]:
        u_len = torso_h * 0.45
        f_len = torso_h * 0.40
        ux = spt[0] + math.sin(aa) * u_len
        uy = spt[1] + math.cos(aa) * u_len
        hx = ux + math.sin(aa + 0.25) * f_len
        hy = uy + math.cos(aa + 0.25) * f_len
        aw = max(6, int(round(limb_w * 0.88)))
        _thick_seg(draw, spt, (ux, uy), aw + out_pad * 2, C_LIMB_OUTLINE)
        _thick_seg(draw, (ux, uy), (hx, hy), aw + out_pad * 2 - 2, C_LIMB_OUTLINE)
        _thick_seg(draw, spt, (ux, uy), aw, col)
        _thick_seg(draw, (ux, uy), (hx, hy), max(5, aw - 2), col)
        hr = max(4, aw // 2)
        draw.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=C_SKIN)
        return (hx, hy)

    _leg((cx + 0.4 * gscale, hip_y), b_hip_a, b_knee_b, C_BACK_LEG)
    bh = _arm((cx + sh_dx + 0.6 * gscale, sh_y + 0.6 * gscale), b_arm_a, C_BACK_ARM)
    draw.rounded_rectangle(
        [cx + sh_dx * 0.5 - torso_w * 0.5 - out_pad, sh_y - out_pad, cx + sh_dx * 0.5 + torso_w * 0.5 + out_pad, hip_y + out_pad],
        radius=max(6, int(round(1.5 * gscale))),
        fill=C_TORSO_SIDE,
        outline=C_LIMB_OUTLINE,
        width=out_pad,
    )
    _leg((cx - 0.4 * gscale, hip_y), f_hip_a, f_knee_b, C_FRONT_LEG)

    draw.ellipse([head_cx - head_rx - out_pad, head_cy - head_ry - out_pad, head_cx + head_rx + out_pad, head_cy + head_ry + out_pad], fill=C_LIMB_OUTLINE)
    draw.ellipse([head_cx - head_rx, head_cy - head_ry, head_cx + head_rx, head_cy + head_ry], fill=C_SKIN)
    draw.pieslice([head_cx - head_rx - 2, head_cy - head_ry - 2, head_cx + head_rx + 2, head_cy + head_ry * 0.35], start=140, end=15, fill=C_HAIR)
    ex = head_cx + head_rx * 0.56
    ew = max(4, int(round(0.75 * gscale)))
    eh = max(6, int(round(1.4 * gscale)))
    draw.rectangle([ex - ew * 0.5, head_cy + 0.3 * gscale, ex + ew * 0.5, head_cy + 0.3 * gscale + eh], fill=C_LIMB_OUTLINE)
    fh = _arm((cx + sh_dx - 0.4 * gscale, sh_y + 0.6 * gscale), f_arm_a, C_FRONT_ARM)
    if tool_cb is not None:
        tool_cb(draw, gscale, foot_y, bh, fh)


def _draw_fb_mannequin(
    draw: ImageDraw.ImageDraw,
    cx: float,
    gscale: float,
    lm: dict[str, float],
    foot_y: float,
    facing: str,
    bob_px: float,
    l_lift: float,
    r_lift: float,
    l_swing_y: float,
    r_swing_y: float,
    sit_drop_art: float = 0.0,
    tool_cb=None,
) -> None:
    drop_px = sit_drop_art * gscale
    head_rx = (float(lm["head_w"]) * 0.5) * gscale
    head_top = float(lm["head_top_y"]) * gscale + drop_px
    chin_y = float(lm["chin_y"]) * gscale + drop_px
    waist_y = float(lm["waist_y"]) * gscale + drop_px
    head_ry = max(8.0, (chin_y - head_top) * 0.5)
    head_cy = (head_top + chin_y) * 0.5 - bob_px
    sh_y = chin_y + 0.5 * gscale - bob_px
    hip_y = min(foot_y - 2.0 * gscale, waist_y - bob_px)
    torso_h = max(8.0, hip_y - sh_y)
    torso_w = max(16, int(round(float(lm["torso_fb_w"]) * gscale)))
    hip_dx = torso_w * (0.34 if sit_drop_art > 0.0 else 0.28)
    sh_dx = torso_w * 0.60
    limb_w = max(8, int(round(2.5 * gscale)))
    out_pad = max(3, int(round(0.65 * gscale)))

    if sit_drop_art > 0.0:
        draw.rounded_rectangle(
            [cx - 6.0 * gscale, hip_y - 0.5 * gscale, cx + 6.0 * gscale, hip_y + 2.0 * gscale],
            radius=max(3, int(gscale)),
            fill=C_STOOL,
            outline=C_LIMB_OUTLINE,
            width=out_pad,
        )
        draw.rectangle([cx - 4.5 * gscale, hip_y + 2.0 * gscale, cx - 2.5 * gscale, foot_y], fill=C_STOOL_DARK, outline=C_LIMB_OUTLINE, width=max(2, out_pad - 1))
        draw.rectangle([cx + 2.5 * gscale, hip_y + 2.0 * gscale, cx + 4.5 * gscale, foot_y], fill=C_STOOL_DARK, outline=C_LIMB_OUTLINE, width=max(2, out_pad - 1))

    def _leg(lx: float, lift: float, col: tuple[int, int, int]) -> None:
        fy = foot_y - 0.6 * gscale - lift
        ky = 0.5 * (hip_y + fy) - lift * 0.25
        _thick_seg(draw, (lx, hip_y), (lx, ky), limb_w + out_pad * 2, C_LIMB_OUTLINE)
        _thick_seg(draw, (lx, ky), (lx, fy), limb_w + out_pad * 2 - 2, C_LIMB_OUTLINE)
        _thick_seg(draw, (lx, hip_y), (lx, ky), limb_w, col)
        _thick_seg(draw, (lx, ky), (lx, fy), max(6, limb_w - 2), col)
        draw.ellipse([lx - limb_w * 0.55, fy - limb_w * 0.35, lx + limb_w * 0.55, fy + limb_w * 0.35], fill=C_SHOE)

    def _arm(sx: float, swing_y: float, col: tuple[int, int, int]) -> tuple[float, float]:
        hx = sx + (0.55 * gscale if sx > cx else -0.55 * gscale)
        hy = sh_y + torso_h * 0.85 - swing_y
        aw = max(6, int(round(limb_w * 0.88)))
        _thick_seg(draw, (sx, sh_y + 0.6 * gscale), (hx, hy), aw + out_pad * 2, C_LIMB_OUTLINE)
        _thick_seg(draw, (sx, sh_y + 0.6 * gscale), (hx, hy), aw, col)
        hr = max(4, aw // 2)
        draw.ellipse([hx - hr, hy - hr, hx + hr, hy + hr], fill=C_SKIN)
        return (hx, hy)

    l_col = C_BACK_LEG if l_lift > r_lift + 2.0 else C_FRONT_LEG
    r_col = C_BACK_LEG if r_lift > l_lift + 2.0 else C_FRONT_LEG
    _leg(cx - hip_dx, l_lift, l_col)
    _leg(cx + hip_dx, r_lift, r_col)

    draw.rounded_rectangle(
        [cx - torso_w * 0.5 - out_pad, sh_y - out_pad, cx + torso_w * 0.5 + out_pad, hip_y + out_pad],
        radius=max(6, int(round(1.5 * gscale))),
        fill=C_TORSO,
        outline=C_LIMB_OUTLINE,
        width=out_pad,
    )

    lh = _arm(cx - sh_dx, l_swing_y, C_FRONT_ARM)
    rh = _arm(cx + sh_dx, r_swing_y, C_FRONT_ARM if (facing == "down" or r_swing_y == l_swing_y) else C_BACK_ARM)

    draw.ellipse([cx - head_rx - out_pad, head_cy - head_ry - out_pad, cx + head_rx + out_pad, head_cy + head_ry + out_pad], fill=C_LIMB_OUTLINE)
    draw.ellipse([cx - head_rx, head_cy - head_ry, cx + head_rx, head_cy + head_ry], fill=C_SKIN)
    if facing == "up":
        draw.ellipse([cx - head_rx, head_cy - head_ry, cx + head_rx, head_cy + head_ry], fill=C_HAIR)
    else:
        draw.pieslice([cx - head_rx - 2, head_cy - head_ry - 2, cx + head_rx + 2, head_cy + head_ry * 0.22], start=180, end=0, fill=C_HAIR)
        ex = round((head_rx * 0.36) / gscale) * gscale
        ew = max(4, int(round(1.0 * gscale)))
        eh = max(6, int(round(2.0 * gscale)))
        draw.rectangle([cx - ex - ew * 0.5, head_cy + 0.3 * gscale, cx - ex + ew * 0.5, head_cy + 0.3 * gscale + eh], fill=C_LIMB_OUTLINE)
        draw.rectangle([cx + ex - ew * 0.5, head_cy + 0.3 * gscale, cx + ex + ew * 0.5, head_cy + 0.3 * gscale + eh], fill=C_LIMB_OUTLINE)
    if tool_cb is not None:
        tool_cb(draw, gscale, foot_y, lh, rh)


def _draw_guide_tool(draw: ImageDraw.ImageDraw, action: str, direction: str, k: int, gscale: float, foot_y: float, h0: tuple[float, float], h1: tuple[float, float]) -> None:
    """Draws bold high-contrast wooden/iron hoe, tin watering can + cyan water drops, or curved sickle onto a guide cell."""
    out_w = max(4, int(round(0.9 * gscale)))
    shaft_w = max(5, int(round(1.1 * gscale)))
    hx, hy = h1 if direction == "right" else (0.5 * (h0[0] + h1[0]), 0.5 * (h0[1] + h1[1]))
    if direction == "up":
        hy -= 1.0 * gscale
    dir_sign = 1.0 if direction == "right" else 0.35

    if action == "till":
        # Swing arc from behind/above shoulder down to soil impact at k==4
        angles = [-2.2, -2.55, -1.65, -0.55, 0.25, -1.1]
        ang = angles[k % 6]
        tx = hx + math.sin(ang) * (10.5 * gscale) * (1.0 if direction != "left" else -1.0)
        ty = min(foot_y, hy - math.cos(ang) * (10.5 * gscale))
        draw.line([(hx, hy), (tx, ty)], fill=C_LIMB_OUTLINE, width=shaft_w + out_w)
        draw.line([(hx, hy), (tx, ty)], fill=C_WOOD, width=shaft_w)
        bx = tx + dir_sign * (3.0 * gscale)
        by = ty + (2.5 * gscale)
        draw.line([(tx, ty), (bx, by)], fill=C_LIMB_OUTLINE, width=shaft_w + out_w + 2)
        draw.line([(tx, ty), (bx, by)], fill=C_IRON, width=shaft_w + 1)
    elif action == "harvest":
        angles = [-1.4, -2.0, -0.9, 0.15, 0.55, -0.7]
        ang = angles[k % 6]
        tx = hx + math.cos(ang) * (7.5 * gscale) * (1.0 if direction == "right" else 0.7)
        ty = min(foot_y - 1.5 * gscale, hy + math.sin(ang) * (7.5 * gscale))
        draw.line([(hx, hy), (tx, ty)], fill=C_LIMB_OUTLINE, width=shaft_w + out_w)
        draw.line([(hx, hy), (tx, ty)], fill=C_WOOD, width=shaft_w)
        r = 3.2 * gscale
        draw.arc([tx - r, ty - r, tx + r, ty + r], start=220, end=70, fill=C_LIMB_OUTLINE, width=shaft_w + out_w)
        draw.arc([tx - r, ty - r, tx + r, ty + r], start=220, end=70, fill=C_IRON, width=shaft_w)
    elif action == "water":
        can_cx = hx + (2.5 * gscale if direction == "right" else 0.5 * gscale)
        can_cy = hy + 1.0 * gscale
        cw_p, ch_p = 2.6 * gscale, 2.0 * gscale
        draw.rectangle([can_cx - cw_p - out_w * 0.5, can_cy - ch_p - out_w * 0.5, can_cx + cw_p + out_w * 0.5, can_cy + ch_p + out_w * 0.5], fill=C_LIMB_OUTLINE)
        draw.rectangle([can_cx - cw_p, can_cy - ch_p, can_cx + cw_p, can_cy + ch_p], fill=C_TIN)
        tilt = 1.6 * gscale if k in (2, 3, 4) else -0.8 * gscale
        sx, sy = can_cx + (cw_p + 2.8 * gscale) * (1.0 if direction == "right" else 0.4), can_cy - 0.5 * gscale + tilt
        draw.line([(can_cx + cw_p * 0.5, can_cy), (sx, sy)], fill=C_LIMB_OUTLINE, width=shaft_w + 2)
        draw.line([(can_cx + cw_p * 0.5, can_cy), (sx, sy)], fill=C_TIN_DARK, width=max(3, shaft_w - 1))
        if k in (2, 3, 4):
            for di in range(3):
                dx_d = sx + (0.8 + di * 0.9) * gscale
                dy_d = min(foot_y - gscale, sy + (1.5 + di * 1.4) * gscale)
                rr = max(3, int(round(0.65 * gscale)))
                draw.ellipse([dx_d - rr - 1, dy_d - rr - 1, dx_d + rr + 1, dy_d + rr + 1], fill=C_LIMB_OUTLINE)
                draw.ellipse([dx_d - rr, dy_d - rr, dx_d + rr, dy_d + rr], fill=C_WATER_LIGHT if di % 2 == 0 else C_WATER)


def _pixelate_guide_to_art_grid(guide: Image.Image, n_cols: int, art_size: int, cell_px: int) -> Image.Image:
    """Quantizes a high-res mannequin guide onto discrete `art_size` pixel blocks upscaled NEAREST to `cell_px`."""
    tiny = guide.convert("RGB").resize((n_cols * art_size, art_size), Image.Resampling.NEAREST)
    return tiny.resize((n_cols * cell_px, cell_px), Image.Resampling.NEAREST)


def run_prep(
    turnaround_path: str,
    out_dir: str,
    profile: dict[str, Any],
    palette_hex: list[str],
    action: str = "walk",
) -> None:
    os.makedirs(out_dir, exist_ok=True)
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    cell_px = int(char_cfg["guide_cell_px"])
    n_frames = int(char_cfg.get("run_frames", char_cfg["walk_frames"]) if action == "run" else char_cfg["walk_frames"])
    foot_art_y = int(char_cfg["foot_y"])
    gscale = float(cell_px) / float(art_size)
    g_foot_y = (float(foot_art_y) + 1.0) * gscale
    lm = dict(char_cfg["landmarks"])
    lm["foot_art_y"] = float(foot_art_y)

    idles = _extract_idles(turnaround_path, out_dir, profile, palette_hex)
    ref_p = _build_ref_3view(idles, out_dir, profile)

    guide_paths: list[tuple[str, str]] = []
    if action == "sit":
        im_s = Image.new("RGB", (3 * cell_px, cell_px), BG_CREAM)
        ds = ImageDraw.Draw(im_s)
        _draw_fb_mannequin(ds, cell_px * 0.5, gscale, lm, g_foot_y, "down", 0.0, 0.0, 0.0, 0.5 * gscale, 0.5 * gscale, sit_drop_art=3.0)
        _draw_side_mannequin(ds, cell_px * 1.5, gscale, lm, g_foot_y, 0.0, 0.15, 0.25, 0.85, 0.85, 0.25, 0.25, sit_drop_art=3.0)
        _draw_fb_mannequin(ds, cell_px * 2.5, gscale, lm, g_foot_y, "up", 0.0, 0.0, 0.0, 0.5 * gscale, 0.5 * gscale, sit_drop_art=3.0)
        ps = os.path.join(out_dir, "guide_sit_3view.png")
        _pixelate_guide_to_art_grid(im_s, 3, art_size, cell_px).save(ps)
        guide_paths.append((f"Sit 3-View Guide [{profile['id']}]", ps))
    else:
        im_r = Image.new("RGB", (n_frames * cell_px, cell_px), BG_CREAM)
        dr = ImageDraw.Draw(im_r)
        for k in range(n_frames):
            ph = 2.0 * math.pi * k / float(n_frames)
            if action == "run":
                bob = max(0.0, math.cos(2.0 * ph)) * (1.1 * gscale)
                f_hip, b_hip = 0.92 * math.cos(ph), -0.92 * math.cos(ph)
                f_knee, b_knee = max(0.0, -math.sin(ph)) * 0.95, max(0.0, math.sin(ph)) * 0.95
                f_arm, b_arm = -0.95 * math.cos(ph), 0.95 * math.cos(ph)
                lean = 0.22
                cb = None
            elif action in ("till", "water", "harvest"):
                bob = (0.6 if k in (2, 3, 4) else 0.0) * gscale
                f_hip, b_hip = (0.35 if k in (2, 3, 4) else 0.12), (-0.28 if k in (2, 3, 4) else -0.10)
                f_knee, b_knee = 0.25 if k in (2, 3, 4) else 0.05, 0.05
                arm_sw = [-0.65, -1.15, -0.35, 0.35, 0.65, -0.15][k % 6]
                f_arm, b_arm = arm_sw, arm_sw * 0.65
                lean = 0.18 if k in (3, 4) else 0.05
                cb = (lambda d_, gs_, fy_, h0_, h1_, kk=k: _draw_guide_tool(d_, action, "right", kk, gs_, fy_, h0_, h1_))
            else:
                bob = max(0.0, math.cos(2.0 * ph)) * (0.75 * gscale)
                f_hip, b_hip = 0.62 * math.cos(ph), -0.62 * math.cos(ph)
                f_knee, b_knee = max(0.0, -math.sin(ph)) * 0.65, max(0.0, math.sin(ph)) * 0.65
                f_arm, b_arm = -0.65 * math.cos(ph), 0.65 * math.cos(ph)
                lean = 0.0
                cb = None
            _draw_side_mannequin(dr, k * cell_px + cell_px * 0.5, gscale, lm, g_foot_y, bob, b_hip, b_knee, f_hip, f_knee, b_arm, f_arm, lean=lean, tool_cb=cb)
        pr = os.path.join(out_dir, f"guide_{action}_right_{n_frames}f.png")
        _pixelate_guide_to_art_grid(im_r, n_frames, art_size, cell_px).save(pr)
        guide_paths.append((f"{action.title()} Right {n_frames}f Guide [{profile['id']}]", pr))

        for d in ("down", "up"):
            im_fb = Image.new("RGB", (n_frames * cell_px, cell_px), BG_CREAM)
            dfb = ImageDraw.Draw(im_fb)
            for k in range(n_frames):
                ph = 2.0 * math.pi * k / float(n_frames)
                if action == "run":
                    bob = max(0.0, math.cos(2.0 * ph)) * (1.1 * gscale)
                    l_lift = max(0.0, math.sin(ph)) * (3.2 * gscale)
                    r_lift = max(0.0, -math.sin(ph)) * (3.2 * gscale)
                    l_sw, r_sw = -(2.4 * gscale) * math.cos(ph), (2.4 * gscale) * math.cos(ph)
                    cb_fb = None
                elif action in ("till", "water", "harvest"):
                    bob = (0.6 if k in (2, 3, 4) else 0.0) * gscale
                    l_lift, r_lift = (0.8 * gscale if k in (2, 3) else 0.0), 0.0
                    sw_fb = [1.8, 3.2, 1.0, -1.0, -1.8, 0.5][k % 6] * gscale
                    l_sw, r_sw = sw_fb * 0.7, sw_fb
                    cb_fb = (lambda d_, gs_, fy_, h0_, h1_, kk=k, dd=d: _draw_guide_tool(d_, action, dd, kk, gs_, fy_, h0_, h1_))
                else:
                    bob = max(0.0, math.cos(2.0 * ph)) * (0.75 * gscale)
                    l_lift = max(0.0, math.sin(ph)) * (2.5 * gscale)
                    r_lift = max(0.0, -math.sin(ph)) * (2.5 * gscale)
                    l_sw, r_sw = -(1.75 * gscale) * math.cos(ph), (1.75 * gscale) * math.cos(ph)
                    cb_fb = None
                _draw_fb_mannequin(dfb, k * cell_px + cell_px * 0.5, gscale, lm, g_foot_y, d, bob, l_lift, r_lift, l_sw, r_sw, tool_cb=cb_fb)
            pf = os.path.join(out_dir, f"guide_{action}_{d}_{n_frames}f.png")
            _pixelate_guide_to_art_grid(im_fb, n_frames, art_size, cell_px).save(pf)
            guide_paths.append((f"{action.title()} {d.title()} {n_frames}f Guide [{profile['id']}]", pf))

    font = _get_font(18)
    prev = Image.new("RGB", (1024, 340 + len(guide_paths) * (170 + 32)), BG_CREAM)
    pd = ImageDraw.Draw(prev)
    pd.rectangle([0, 0, 1024, 32], fill=(38, 40, 48))
    pd.text((12, 6), f"Profile [{profile['id']}] {action}: {art_size}x{art_size} (target_h={char_cfg['target_art_h']} art px)", fill=(250, 242, 210), font=font)
    prev.paste(Image.open(ref_p).resize((960, 300), Image.Resampling.NEAREST), (32, 36))
    y = 340
    for lbl, gp in guide_paths:
        pd.rectangle([0, y, 1024, y + 28], fill=(38, 40, 48))
        pd.text((12, y + 4), lbl, fill=(250, 242, 210), font=font)
        gw = 510 if action == "sit" else 1024
        prev.paste(Image.open(gp).resize((gw, 170), Image.Resampling.NEAREST), ((1024 - gw) // 2, y + 30))
        y += 202
    pv_name = "guides_preview.png" if action == "walk" else f"guides_{action}_preview.png"
    pv_out = os.path.join(out_dir, pv_name)
    prev.save(pv_out)
    print(f"PREP DONE [{profile['id']}:{action}]: {pv_out}")


def _find_latest_raw(raw_dir: str, prefix: str) -> str:
    import re
    cands: list[str] = []
    for ext in ("jpg", "jpeg", "png"):
        cands.extend(glob.glob(os.path.join(raw_dir, f"{prefix}*.{ext}")))
    if not cands:
        raise FileNotFoundError(f"Missing generated strip matching {prefix} in {raw_dir}")

    def _sort_key(path: str) -> tuple[int, float, str]:
        m = re.search(r"_(\d+)\.[^.]+$", os.path.basename(path))
        return (int(m.group(1)) if m else 0, os.path.getmtime(path), path)

    return max(cands, key=_sort_key)


def _slice_raw_strip(path: str, n_frames: int, keep_detached_near_dist: int = 0) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    arr = np.array(im.convert("RGB"), dtype=np.int16)
    h, w, _ = arr.shape
    bg = np.median(np.vstack([arr[2, :], arr[-3, :]]), axis=0)
    fg = np.sqrt(((arr - bg) ** 2).sum(axis=2)) > 26.0
    row_has = fg.sum(axis=1) > max(4, w * 0.005)
    # Find contiguous horizontal bands so stray secondary doodle rows are ignored
    bands: list[tuple[int, int]] = []
    in_b = False
    by0 = 0
    for y, v in enumerate(row_has):
        if v and not in_b:
            in_b = True
            by0 = y
        elif not v and in_b:
            in_b = False
            if y - by0 >= max(16, int(h * 0.12)):
                bands.append((by0, y - 1))
    if in_b and h - by0 >= max(16, int(h * 0.12)):
        bands.append((by0, h - 1))

    if bands:
        # Score each horizontal band by how cleanly it holds ~n_frames horizontal spans & foreground ink
        def _band_score(b: tuple[int, int]) -> tuple[int, int]:
            sub_col = fg[b[0] : b[1] + 1, :].sum(axis=0) > 2
            cnt = 0
            in_s = False
            sx0 = 0
            for x, val in enumerate(sub_col):
                if val and not in_s:
                    in_s, sx0 = True, x
                elif not val and in_s:
                    in_s = False
                    if x - sx0 >= 12:
                        cnt += 1
            if in_s and w - sx0 >= 12:
                cnt += 1
            return (1 if cnt >= n_frames else 0, int(fg[b[0] : b[1] + 1, :].sum()))

        best_b = max(bands, key=_band_score)
        y0 = max(0, best_b[0] - 14)
        y1 = min(h, best_b[1] + 15)
    else:
        ys = np.where(row_has)[0]
        y0 = max(0, int(ys.min()) - 14)
        y1 = min(h, int(ys.max()) + 15)
    fg_band = fg[y0:y1, :]
    col_has = fg_band.sum(axis=0) > 2

    spans: list[tuple[int, int]] = []
    in_s = False
    cx0 = 0
    for x, v in enumerate(col_has):
        if v and not in_s:
            in_s = True
            cx0 = x
        elif not v and in_s:
            in_s = False
            if x - cx0 >= 12:
                spans.append((cx0, x))
    if in_s and w - cx0 >= 12:
        spans.append((cx0, w))

    if len(spans) > n_frames:
        spans = sorted(sorted(spans, key=lambda s: s[1] - s[0], reverse=True)[:n_frames], key=lambda s: s[0])
    while len(spans) < n_frames and spans:
        wi = max(range(len(spans)), key=lambda i: spans[i][1] - spans[i][0])
        a, b = spans[wi]
        mid0 = a + (b - a) // 3
        mid1 = a + 2 * (b - a) // 3
        proj = fg_band[:, mid0:mid1].sum(axis=0)
        split_x = mid0 + int(np.argmin(proj))
        spans[wi : wi + 1] = [(a, split_x), (split_x + 1, b)]

    cells: list[Image.Image] = []
    for a, b in spans[:n_frames]:
        ca = max(0, a - 12)
        cb = min(w, b + 12)
        crop = im.crop((ca, y0, cb, y1))
        clean = remove_bg_clean(crop, tol=48.0, remove_interior_holes=True, hole_tol=8.0)
        clean = filter_cell_components(clean, keep_largest_cc=True, keep_detached_near_dist=keep_detached_near_dist)
        cells.append(clean)
    return cells


def _fill_enclosed_pinholes(img: Image.Image) -> Image.Image:
    arr = np.array(img.convert("RGBA"))
    a = arr[:, :, 3]
    h, w = a.shape
    trans = a == 0
    ext = np.zeros_like(trans)
    q = deque()
    for x in range(w):
        for y in (0, h - 1):
            if trans[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if trans[y, x] and not ext[y, x]:
                ext[y, x] = True
                q.append((y, x))
    while q:
        cy, cx = q.popleft()
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and trans[ny, nx] and not ext[ny, nx]:
                ext[ny, nx] = True
                q.append((ny, nx))
    holes = trans & (~ext)
    if not holes.any():
        return img
    ys, xs = np.where(holes)
    for cy, cx in zip(ys, xs):
        nbrs = []
        for dy, dx in ((-1, 0), (1, 0), (0, -1), (0, 1)):
            ny, nx = cy + dy, cx + dx
            if 0 <= ny < h and 0 <= nx < w and a[ny, nx] > 128:
                nbrs.append(arr[ny, nx])
        if len(nbrs) >= 3:
            arr[cy, cx] = np.median(nbrs, axis=0).astype(np.uint8)
    return Image.fromarray(arr)


def _snap_foot_to(img: Image.Image, target_foot_y: int) -> Image.Image:
    arr = np.array(img.convert("RGBA"))
    h = arr.shape[0]
    ys = np.where((arr[:, :, 3] > 128).any(axis=1))[0]
    if not len(ys):
        return img
    dy = target_foot_y - int(ys.max())
    if dy == 0:
        return img
    out = np.zeros_like(arr)
    for y in range(h):
        ny = y + dy
        if 0 <= ny < h:
            out[ny] = arr[y]
    return Image.fromarray(out)


def _torso_cx(arr: np.ndarray, y0: int, y1: int, default_cx: float) -> float:
    band = arr[y0 : y1 + 1, :, 3] > 128
    xs = np.where(band)[1]
    return float(xs.mean()) if len(xs) else default_cx


def _quantize_cells_adaptive(
    cells: list[Image.Image],
    names: list[str],
    profile: dict[str, Any],
    tag_prefix: str,
    period_frame_indices: list[int] | None = None,
    allow_tall_tool: bool = False,
) -> list[Image.Image]:
    """Adaptively quantizes sliced cells via native, macro_grid, feature_downsample, or expected_period."""
    char_cfg = profile["character"]
    target_h = float(char_cfg["target_art_h"])
    h_lo, h_hi = [int(v) for v in char_cfg["height_audit_range"]]
    cell_art = int(char_cfg["cell_art"])
    max_native_h = min(float(h_hi + 2), float(cell_art - 1))
    actor_rule = get_outline_rule("player/player_walk_sheet.png", profile)

    period_cells = [cells[i] for i in period_frame_indices] if period_frame_indices else cells
    raw_heights: list[float] = []
    for cell in period_cells:
        ca = np.array(cell.convert("RGBA"))[:, :, 3] > 128
        ys = np.where(ca.any(axis=1))[0]
        if len(ys):
            raw_heights.append(float(ys.max() - ys.min() + 1))
    raw_h = float(np.median(raw_heights)) if raw_heights else target_h

    max_free = max(24.0, raw_h / max(10.0, float(h_lo - 4)))
    sp_free = estimate_sheet_period(period_cells, min_p=4.0, max_p=max_free, expected_art_h=None)
    min_macro = max(4.0, raw_h / max_native_h)
    max_macro = max(min_macro + 1.0, raw_h / float(max(8, h_lo - 2)))
    sp_macro = estimate_sheet_period(period_cells, min_p=min_macro, max_p=max_macro, expected_art_h=None)

    h_free = raw_h / max(1.0, float(sp_free[1]))
    h_macro = raw_h / max(1.0, float(sp_macro[1]))
    target_trim_h = min(h_hi, int(round(target_h)) + 1)

    if h_lo <= h_free <= max_native_h:
        mode = "1:1_native"
        sp_use = sp_free
    elif h_lo <= h_macro <= max_native_h:
        std_free = _measure_intra_cell_std(period_cells, sp_free)
        std_macro = _measure_intra_cell_std(period_cells, sp_macro)
        if std_macro <= 18.0 or (std_macro - std_free) <= 12.0:
            mode = "macro_grid"
            sp_use = sp_macro
        else:
            mode = "feature_downsample" if h_free > max_native_h else "expected_period"
            sp_use = (
                sp_free
                if mode == "feature_downsample"
                else estimate_sheet_period(period_cells, min_p=3.0, max_p=max_free, expected_art_h=target_h)
            )
    elif h_free > max_native_h:
        mode = "feature_downsample"
        sp_use = sp_free
    else:
        mode = "expected_period"
        sp_use = estimate_sheet_period(period_cells, min_p=3.0, max_p=max_free, expected_art_h=target_h)

    q_out: list[Image.Image] = []
    for name, cell in zip(names, cells):
        use_outline_first = mode in ("1:1_native", "macro_grid")
        pix, _info = perfect_pixelize(
            cell,
            forced_period=sp_use,
            min_p=3.0,
            max_p=max_free,
            palette_merge_dist=3.5,
            bg_rgb=BG_CREAM,
            preserve_interior=True,
            skip_fringe=use_outline_first,
        )
        if use_outline_first:
            pix = _prune_outer_1px_spurs(pix)
            if actor_rule.get("enabled", True):
                padded = Image.new("RGBA", (pix.width + 4, pix.height + 4), (0, 0, 0, 0))
                padded.alpha_composite(pix, (2, 2))
                pix = seal_missing_outline(
                    padded,
                    outline_hex=str(actor_rule.get("seal_hex", "auto")),
                    luma_thresh=float(actor_rule.get("luma_max", 45.0)),
                )
            tight_pix = _crop_tight_rgba(pix)
            if tight_pix.height > cell_art - 1:
                pix = _downsample_art_preserve_features(
                    tight_pix,
                    target_h=cell_art - 1,
                    match_x_parity=(name in ("down", "up")),
                )
                pix = purify_outer_fringe(pix, bg_rgb=BG_CREAM, preserve_interior=True)
            elif tight_pix.height > h_hi and not allow_tall_tool:
                pix = _trim_rows_seam(pix, target_trim_h)
            else:
                pix = tight_pix
        else:
            pix = purify_outer_fringe(pix, bg_rgb=BG_CREAM, preserve_interior=True)
            if mode == "feature_downsample":
                c_arr = np.array(cell.convert("RGBA"))[:, :, 3] > 128
                c_ys = np.where(c_arr.any(axis=1))[0]
                c_raw_h = float(c_ys.max() - c_ys.min() + 1) if len(c_ys) else raw_h
                ds_h = min(int(char_cfg["cell_art"]) - 1, max(int(round(target_h)), int(round(target_h * c_raw_h / max(1.0, raw_h))))) if allow_tall_tool else int(round(target_h))
                pix = _downsample_art_preserve_features(
                    pix,
                    target_h=ds_h,
                    match_x_parity=(name in ("down", "up")),
                )
                pix = purify_outer_fringe(pix, bg_rgb=BG_CREAM, preserve_interior=True)
        print(f"  [{tag_prefix}:{name}] mode={mode} (raw_h={raw_h:.0f}, period={sp_use[0]:.2f}) raw={cell.size} -> art={pix.size}")
        q_out.append(pix)
    return q_out


def _quantize_strip(
    raw_path: str,
    tag: str,
    profile: dict[str, Any],
    palette_hex: list[str],
    n_frames_override: int | None = None,
    period_frame_indices: list[int] | None = None,
    keep_detached_near_dist: int = 0,
    allow_tall_tool: bool = False,
) -> list[Image.Image]:
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    foot_y = int(char_cfg["foot_y"])
    n_frames = int(n_frames_override if n_frames_override is not None else char_cfg["walk_frames"])
    head_y_max = int(char_cfg["head_lock_y_max"])
    waist_y = int(round(float(char_cfg["landmarks"]["waist_y"])))

    cells = _slice_raw_strip(raw_path, n_frames, keep_detached_near_dist=keep_detached_near_dist)
    dir_token = "up" if "up" in tag else ("down" if "down" in tag else "right")
    q_frames = _quantize_cells_adaptive(
        cells,
        [f"{dir_token}_f{k}" if dir_token == "right" else dir_token for k in range(n_frames)],
        profile,
        tag,
        period_frame_indices=period_frame_indices,
        allow_tall_tool=allow_tall_tool,
    )

    aligned = align_frames_onionskin(q_frames, canvas_art=art_size, foot_y=foot_y + 1, allow_nearest_resize=False)
    out: list[Image.Image] = []
    for f in aligned:
        f2 = _snap_foot_to(_fill_enclosed_pinholes(f), foot_y)
        f2 = _binarize_alpha(f2)
        if dir_token == "up":
            f2 = _clean_back_collar_white_speck(f2, head_y_max=head_y_max, waist_y=waist_y)
        out.append(snap_to_palette(f2, palette_hex))
    return out


def _symmetrize_fb_walk(frames: list[Image.Image], profile: dict[str, Any]) -> list[Image.Image]:
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    head_y_max = int(char_cfg["head_lock_y_max"])
    waist_y = int(round(float(char_cfg["landmarks"]["waist_y"])))
    n = len(frames)
    if n < 4:
        return frames
    out = [f.copy() for f in frames]
    half = n // 2
    for src_i in range(half):
        dst_i = src_i + half
        sarr = np.array(frames[src_i].convert("RGBA"))
        src_tcx = _torso_cx(sarr, head_y_max + 1, waist_y, art_size * 0.5)
        mir = frames[src_i].transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        marr = np.array(mir.convert("RGBA"))
        mir_tcx = _torso_cx(marr, head_y_max + 1, waist_y, art_size * 0.5)
        shift_x = int(round(src_tcx - mir_tcx))
        res = np.zeros_like(marr)
        for x in range(art_size):
            nx = x + shift_x
            if 0 <= nx < art_size:
                res[:, nx] = marr[:, x]
        out[dst_i] = Image.fromarray(res)
    return out


def _lock_head_profile(
    frames: list[Image.Image],
    idle: Image.Image,
    direction: str,
    profile: dict[str, Any],
    preserve_tool_hexes: tuple[str, ...] = (),
    sit_mode: bool = False,
) -> list[Image.Image]:
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    head_y_max = int(char_cfg["head_lock_y_max"])
    collar_bot = min(art_size - 1, head_y_max + 4)
    max_dx = max(2, art_size // 16)
    bob_seq = [int(v) for v in char_cfg.get("bob_dy_seq", [1, 0, 0, 1, 0, 0])]
    sway_seq = [int(v) for v in char_cfg.get("crown_sway_dx_seq", [0] * len(frames))]
    crown_off = int(char_cfg.get("crown_cut_offset", 0))

    tool_rgbs = {
        (int(hx[1:3], 16), int(hx[3:5], 16), int(hx[5:7], 16))
        for hx in preserve_tool_hexes
    }

    iarr = np.array(idle.convert("RGBA"))
    idle_ys = np.where((iarr[:, :, 3] > 128).any(axis=1))[0]
    idle_y_top = int(idle_ys.min()) if len(idle_ys) else 1
    idle_head_mask = np.zeros((art_size, art_size), dtype=bool)
    idle_head_mask[: head_y_max + 1, :] = iarr[: head_y_max + 1, :, 3] > 128
    idle_neck_cx = _torso_cx(iarr, head_y_max + 1, collar_bot, art_size * 0.5)

    locked: list[Image.Image] = []
    for k, f in enumerate(frames):
        farr = np.array(f.convert("RGBA"))
        f_ys = np.where((farr[:, :, 3] > 128).any(axis=1))[0]
        f_top = int(f_ys.min()) if len(f_ys) else idle_y_top
        if sit_mode:
            dy = max(0, min(6, f_top - idle_y_top))
            body_cx = _torso_cx(farr, min(art_size - 2, head_y_max + 1 + dy), min(art_size - 1, collar_bot + dy), art_size * 0.5)
        else:
            dy = bob_seq[k % len(bob_seq)]
            body_cx = _torso_cx(farr, head_y_max + 1, collar_bot, art_size * 0.5)
        dx = max(-max_dx, min(max_dx, int(round(body_cx - idle_neck_cx))))

        tool_mask = np.zeros((art_size, art_size), dtype=bool)
        if tool_rgbs:
            fg_m = farr[:, :, 3] > 128
            for yy_t, xx_t in zip(*np.where(fg_m)):
                rgb_t = (int(farr[yy_t, xx_t, 0]), int(farr[yy_t, xx_t, 1]), int(farr[yy_t, xx_t, 2]))
                if rgb_t in tool_rgbs:
                    tool_mask[yy_t, xx_t] = True

        clean = farr.copy()
        erase_lim = min(art_size, head_y_max + 1 + dy)
        if tool_rgbs:
            erase_area = np.zeros((art_size, art_size), dtype=bool)
            erase_area[:erase_lim, :] = True
            erase_area &= ~tool_mask
            clean[erase_area] = 0
        else:
            clean[:erase_lim, :] = 0

        crown_dx = sway_seq[k % len(sway_seq)] if (direction == "down" and crown_off > 0 and not sit_mode) else 0
        ys_h, xs_h = np.where(idle_head_mask)
        for hy, hx in zip(ys_h, xs_h):
            extra_dx = crown_dx if (crown_off > 0 and hy < idle_y_top + crown_off) else 0
            ny, nx = hy + dy, hx + dx + extra_dx
            if 0 <= ny < art_size and 0 <= nx < art_size and not tool_mask[ny, nx]:
                clean[ny, nx] = iarr[hy, hx]
        locked.append(Image.fromarray(clean))
    return locked


def _export_action_qa(rows: list[tuple[str, list[Image.Image]]], out_dir: str, action: str, profile: dict[str, Any], fps: float) -> tuple[str, str]:
    art_size = int(profile["character"]["cell_art"])
    n_cols = len(rows[0][1])
    font = _get_font(18)
    z = max(2, 192 // art_size)
    cw, ch = art_size * z, art_size * z
    lw, hdr = 110, 34
    qa = Image.new("RGB", (lw + n_cols * cw, hdr + len(rows) * ch), BG_CREAM)
    qd = ImageDraw.Draw(qa)
    qd.rectangle([0, 0, qa.width, hdr], fill=(34, 36, 44))
    for c in range(n_cols):
        lbl = ("Idle" if c == 0 else f"F{c}") if action == "walk" else (rows[c][0].upper() if action == "sit" else f"F{c + 1}")
        qd.text((lw + c * cw + cw // 3, 7), lbl, fill=(250, 242, 210), font=font)
    for r, (dname, seq) in enumerate(rows):
        y0 = hdr + r * ch
        qd.rectangle([0, y0, lw, y0 + ch], fill=(44, 46, 54))
        qd.text((16, y0 + ch // 2 - 12), dname.upper(), fill=(250, 242, 210), font=font)
        for c, f in enumerate(seq):
            tile = Image.new("RGBA", (cw, ch), BG_CREAM + (255,))
            tile.alpha_composite(f.resize((cw, ch), Image.Resampling.NEAREST))
            qa.paste(tile.convert("RGB"), (lw + c * cw, y0))
    qa_p = os.path.join(out_dir, f"{action}_qa.png")
    qa.save(qa_p)

    gif_p = ""
    if n_cols >= 2 and len(rows) == 4:
        start_c = 1 if action == "walk" else 0
        gif_frames = []
        for k in range(start_c, n_cols):
            gf = Image.new("RGB", (4 * cw, ch + 30), BG_CREAM)
            gd = ImageDraw.Draw(gf)
            gd.rectangle([0, 0, gf.width, 30], fill=(34, 36, 44))
            for r, (dname, seq) in enumerate(rows):
                gd.text((r * cw + cw // 4, 5), dname.upper(), fill=(250, 242, 210), font=font)
                tile = Image.new("RGBA", (cw, ch), BG_CREAM + (255,))
                tile.alpha_composite(seq[k].resize((cw, ch), Image.Resampling.NEAREST))
                gf.paste(tile.convert("RGB"), (r * cw, 30))
            gif_frames.append(gf)
        gif_p = os.path.join(out_dir, f"{action}_4dir.gif")
        gif_frames[0].save(gif_p, save_all=True, append_images=gif_frames[1:], duration=int(round(1000.0 / max(1.0, fps))), loop=0)
    return qa_p, gif_p


def run_build(
    turnaround_path: str,
    raw_dir: str,
    raw_prefix: str,
    out_dir: str,
    profile: dict[str, Any],
    palette_hex: list[str],
    action: str = "walk",
    out_sheet: str | None = None,
) -> None:
    os.makedirs(out_dir, exist_ok=True)
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    export_scale = int(char_cfg["export_scale"])
    n_frames = int(char_cfg.get("run_frames", char_cfg["walk_frames"]) if action == "run" else char_cfg["walk_frames"])
    fps = float(char_cfg.get("run_fps", 9) if action == "run" else char_cfg.get("walk_fps", 8))
    h_lo, h_hi = [int(v) for v in char_cfg["height_audit_range"]]
    audit_rel = "player/player_walk_sheet.png" if action == "walk" else (
        "player/player_run_6f_sheet.png" if action == "run" else f"player/player_{action}_sheet.png"
    )
    actor_rule = get_outline_rule(audit_rel, profile)
    eff_limit = get_subset_limit(audit_rel, profile)
    eff_palette = _resolve_action_palette(palette_hex, action, eff_limit)
    actor_limit = min(len(eff_palette), eff_limit)
    preserve_tools = (ACTION_TOOL_HEXES + ACTION_WATER_HEXES) if action in ("till", "water", "harvest") else ()

    idles = _extract_idles(turnaround_path, out_dir, profile, palette_hex)

    if action == "sit":
        raw_sit = _find_latest_raw(raw_dir, raw_prefix)
        sit_q = _quantize_strip(raw_sit, "sit", profile, eff_palette, n_frames_override=3)
        s_down = _lock_head_profile([sit_q[0]], idles["down"], "down", profile, sit_mode=True)[0]
        s_right = _lock_head_profile([sit_q[1]], idles["right"], "right", profile, sit_mode=True)[0]
        s_up = _lock_head_profile([sit_q[2]], idles["up"], "up", profile, sit_mode=True)[0]
        s_left = s_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        rows = [("down", [s_down, s_left, s_right, s_up])]
        sheet_art = Image.new("RGBA", (4 * art_size, art_size), (0, 0, 0, 0))
        spans: list[int] = []
        for c, f in enumerate(rows[0][1]):
            fr = snap_to_palette(f, eff_palette)
            if actor_rule.get("enabled", True):
                fr = seal_missing_outline(fr, outline_hex=str(actor_rule.get("seal_hex", "auto")), luma_thresh=float(actor_rule.get("luma_max", 45.0)), max_colors_cap=actor_limit)
            arr = np.array(fr.convert("RGBA"))
            ys = np.where((arr[:, :, 3] > 128).any(axis=1))[0]
            spans.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
            sheet_art.alpha_composite(fr, (c * art_size, 0))
        sheet_out = sheet_art.resize((sheet_art.width * export_scale, sheet_art.height * export_scale), Image.Resampling.NEAREST) if export_scale > 1 else sheet_art
        sheet_p = out_sheet or os.path.join(out_dir, "player_sit_sheet.png")
        os.makedirs(os.path.dirname(os.path.abspath(sheet_p)), exist_ok=True)
        sheet_out.save(sheet_p)
        audit_res = audit_asset_file(sheet_p, audit_rel, profile=profile)
        gap_res = count_missing_outline_gaps(sheet_art, luma_thresh=float(actor_rule.get("luma_max", 45.0)), cell_size=(art_size, art_size))
        sit_min = int(profile.get("audit_overrides", {}).get("sit_col0_min_span_art", 24))
        if gap_res["gap_count"] > 0:
            audit_res["failures"].append(f"sit outline_gaps={gap_res['gap_count']}")
        if spans[0] < sit_min:
            audit_res["failures"].append(f"sit col0 span {spans[0]} < {sit_min}")
        print(f"AUDIT [{profile['id']}:sit]: spans={spans} | colors={audit_res['compliance']['unique_colors']}/{actor_limit} | gaps={gap_res['gap_count']} | failures={len(audit_res['failures'])}")
        if audit_res["failures"]:
            raise RuntimeError(f"Sit audit failed: {audit_res['failures']}")
        qa_rows = [("down", [s_down]), ("left", [s_left]), ("right", [s_right]), ("up", [s_up])]
        qa_p, _ = _export_action_qa(qa_rows, out_dir, "sit", profile, fps)
        print("EXPORTED:", sheet_p, qa_p)
        return

    is_tool = action in ("till", "water", "harvest")
    p_idx = [0, n_frames - 1] if is_tool else None
    det_dist = 18 if action == "water" else 0
    down_q = _quantize_strip(_find_latest_raw(raw_dir, f"{raw_prefix}_down_{n_frames}f"), f"{action}_down", profile, eff_palette, period_frame_indices=p_idx, keep_detached_near_dist=det_dist, allow_tall_tool=is_tool)
    if action in ("walk", "run"):
        down_q = _symmetrize_fb_walk(down_q, profile)
    down = _lock_head_profile(down_q, idles["down"], "down", profile, preserve_tool_hexes=preserve_tools)

    right_q = _quantize_strip(_find_latest_raw(raw_dir, f"{raw_prefix}_right_{n_frames}f"), f"{action}_right", profile, eff_palette, period_frame_indices=p_idx, keep_detached_near_dist=det_dist, allow_tall_tool=is_tool)
    right = _lock_head_profile(right_q, idles["right"], "right", profile, preserve_tool_hexes=preserve_tools)

    up_q = _quantize_strip(_find_latest_raw(raw_dir, f"{raw_prefix}_up_{n_frames}f"), f"{action}_up", profile, eff_palette, period_frame_indices=p_idx, keep_detached_near_dist=det_dist, allow_tall_tool=is_tool)
    if action in ("walk", "run"):
        up_q = _symmetrize_fb_walk(up_q, profile)
    up = _lock_head_profile(up_q, idles["up"], "up", profile, preserve_tool_hexes=preserve_tools)
    left = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in right]

    include_idle = action == "walk"
    rows = [
        ("down", ([idles["down"]] + down) if include_idle else down),
        ("left", ([idles["left"]] + left) if include_idle else left),
        ("right", ([idles["right"]] + right) if include_idle else right),
        ("up", ([idles["up"]] + up) if include_idle else up),
    ]

    heights: list[int] = []
    sheet_cols = n_frames + (1 if include_idle else 0)
    sheet_art = Image.new("RGBA", (sheet_cols * art_size, 4 * art_size), (0, 0, 0, 0))
    for r, (_, seq) in enumerate(rows):
        for c, f in enumerate(seq):
            fr = snap_to_palette(f, eff_palette)
            if actor_rule.get("enabled", True):
                fr = seal_missing_outline(
                    fr,
                    outline_hex=str(actor_rule.get("seal_hex", "auto")),
                    luma_thresh=float(actor_rule.get("luma_max", 45.0)),
                    max_colors_cap=actor_limit,
                )
            arr = np.array(fr.convert("RGBA"))
            ys = np.where((arr[:, :, 3] > 128).any(axis=1))[0]
            heights.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
            sheet_art.alpha_composite(fr, (c * art_size, r * art_size))

    sheet_out = (
        sheet_art.resize((sheet_art.width * export_scale, sheet_art.height * export_scale), Image.Resampling.NEAREST)
        if export_scale > 1
        else sheet_art
    )
    default_name = "walk_sheet.png" if action == "walk" else (
        "player_run_6f_sheet.png" if action == "run" else f"player_{action}_sheet.png"
    )
    sheet_p = out_sheet or os.path.join(out_dir, default_name)
    os.makedirs(os.path.dirname(os.path.abspath(sheet_p)), exist_ok=True)
    sheet_out.save(sheet_p)

    audit_res = audit_asset_file(sheet_p, audit_rel, profile=profile)
    comp = audit_res["compliance"]
    gap_res = count_missing_outline_gaps(
        sheet_art,
        luma_thresh=float(actor_rule.get("luma_max", 45.0)),
        cell_size=(art_size, art_size),
    )
    if gap_res["gap_count"] > 0:
        audit_res["failures"].append(f"{action} outline_gaps={gap_res['gap_count']}")
    max_allowed_h = (art_size - 1) if is_tool else h_hi
    if min(heights) < h_lo or max(heights) > max_allowed_h:
        audit_res["failures"].append(f"heights {heights} outside [{h_lo}..{max_allowed_h}]")
    print(
        f"AUDIT [{profile['id']}:{action}]: block={audit_res['block_scale']}x | "
        f"colors={comp['unique_colors']}/{comp['subset_limit']} | "
        f"h=[{min(heights)}..{max(heights)}] | semi={audit_res['semi_alpha']} | "
        f"outer_pale={audit_res['outer_pale']} | outline_gaps={gap_res['gap_count']} | "
        f"failures={len(audit_res['failures'])}"
    )
    if audit_res["failures"]:
        raise RuntimeError(f"Character audit failed: {audit_res['failures']}")

    if action == "run":
        run4_art = Image.new("RGBA", (4 * art_size, 4 * art_size), (0, 0, 0, 0))
        for r in range(4):
            for ci, src_c in enumerate((0, 1, 3, 4)):
                run4_art.alpha_composite(sheet_art.crop((src_c * art_size, r * art_size, (src_c + 1) * art_size, (r + 1) * art_size)), (ci * art_size, r * art_size))
        run4_out = run4_art.resize((run4_art.width * export_scale, run4_art.height * export_scale), Image.Resampling.NEAREST) if export_scale > 1 else run4_art
        run4_p = os.path.join(os.path.dirname(os.path.abspath(sheet_p)), "player_run_sheet.png")
        run4_out.save(run4_p)
        print("EXPORTED 4F RUN:", run4_p)

    qa_p, gif_p = _export_action_qa(rows, out_dir, action, profile, fps)
    font = _get_font(18)

    screen_zoom = int(profile.get("camera", {}).get("screen_px_per_art_px", 4))
    tw, th = art_size * screen_zoom, art_size * screen_zoom
    tile_box = max(tw, art_size * 2 * screen_zoom)
    tile_choices = ["maps/tiles/tile_yard_earth.png", "maps/tiles/tile_autumn_grass.png", "town/tiles/tile_outer_paver.png", "maps/tiles/tile_yard_earth.png"]
    tile_gif_frames = []
    start_k = 1 if include_idle else 0
    for k in range(start_k, sheet_cols):
        tgf = Image.new("RGB", (4 * tile_box, tile_box + 30), (26, 28, 34))
        tgd = ImageDraw.Draw(tgf)
        tgd.rectangle([0, 0, tgf.width, 30], fill=(34, 36, 44))
        for r, ((dname, seq), trel) in enumerate(zip(rows, tile_choices)):
            tgd.text((r * tile_box + tile_box // 3, 5), dname.upper(), fill=(250, 242, 210), font=font)
            tbg = _tiled_ground_backdrop(trel, profile, tile_box, tile_box, screen_zoom)
            tbg.alpha_composite(seq[k].resize((tw, th), Image.Resampling.NEAREST), ((tile_box - tw) // 2, (tile_box - th) // 2))
            tgf.paste(tbg.convert("RGB"), (r * tile_box, 30))
        tile_gif_frames.append(tgf)
    tile_gif_p = os.path.join(out_dir, f"{action}_on_tile_4x.gif")
    tile_gif_frames[0].save(tile_gif_p, save_all=True, append_images=tile_gif_frames[1:], duration=int(round(1000.0 / fps)), loop=0)

    walk_tile_p = os.path.join(out_dir, f"{action}_frame_on_tile.png")
    native_bg = _tiled_ground_backdrop("maps/tiles/tile_yard_earth.png", profile, art_size * 2, art_size * 2, 1)
    native_bg.alpha_composite(rows[0][1][1 if include_idle else 0], (art_size // 2, art_size // 2))
    native_bg.convert("RGB").save(walk_tile_p)
    print("EXPORTED:", sheet_p, qa_p, gif_p, tile_gif_p, walk_tile_p)


def run_prep_3view_guide(out_dir: str, profile: dict[str, Any]) -> str:
    """Draws a neutral standing 1x3 turnaround guide (Front | Side-Right | Back) from profile landmarks."""
    os.makedirs(out_dir, exist_ok=True)
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    cell_px = int(char_cfg["guide_cell_px"])
    foot_art_y = int(char_cfg["foot_y"])
    gscale = float(cell_px) / float(art_size)
    g_foot_y = (float(foot_art_y) + 1.0) * gscale
    lm = dict(char_cfg["landmarks"])
    lm["foot_art_y"] = float(foot_art_y)

    guide = Image.new("RGB", (3 * cell_px, cell_px), BG_CREAM)
    dr = ImageDraw.Draw(guide)
    _draw_fb_mannequin(dr, cell_px * 0.5, gscale, lm, g_foot_y, "down", 0.0, 0.0, 0.0, 0.0, 0.0)
    _draw_side_mannequin(dr, cell_px * 1.5, gscale, lm, g_foot_y, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0, 0.0)
    _draw_fb_mannequin(dr, cell_px * 2.5, gscale, lm, g_foot_y, "up", 0.0, 0.0, 0.0, 0.0, 0.0)

    out_path = os.path.join(out_dir, "guide_3view.png")
    _pixelate_guide_to_art_grid(guide, 3, art_size, cell_px).save(out_path)
    print(f"PREP 3VIEW GUIDE [{profile['id']}]: {out_path} ({guide.size[0]}x{guide.size[1]})")
    return out_path


def _tiled_ground_backdrop(tile_rel: str, profile: dict[str, Any], w_px: int, h_px: int, screen_zoom: int) -> Image.Image:
    """Loads a repo ground tile and normalizes it cleanly onto `profile`'s seamless tile art size at screen_zoom."""
    tile_art = int(profile.get("canvas_sizes", {}).get("seamless_tile_art", [32, 32])[0])
    fp = os.path.join(ROOT_DIR, "assets", "sprites_2d", tile_rel)
    if os.path.isfile(fp):
        with Image.open(fp) as im:
            art = im.convert("RGBA").resize((tile_art, tile_art), Image.Resampling.NEAREST)
        unit = art.resize((tile_art * screen_zoom, tile_art * screen_zoom), Image.Resampling.NEAREST)
    else:
        unit = Image.new("RGBA", (tile_art * screen_zoom, tile_art * screen_zoom), (166, 104, 40, 255))
    bg = Image.new("RGBA", (w_px, h_px), (0, 0, 0, 255))
    uw, uh = unit.size
    for yy in range(0, h_px, uh):
        for xx in range(0, w_px, uw):
            bg.paste(unit, (xx, yy))
    return bg


def _sample_cell_preserve_features(cell: np.ndarray) -> tuple[int, int, int, int]:
    """Center-weighted cluster voting sampler that preserves thin dark pixel strokes and dot eyes."""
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
    if float(np.average(alpha, weights=weight)) < 128.0:
        return (0, 0, 0, 0)

    visible = alpha > 0
    if not np.any(visible):
        return (0, 0, 0, 0)
    rgb = values[visible, :3]
    votes = weight[visible] * alpha[visible].astype(np.float64)

    luma = 0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]
    dark_mask = luma < 52.0
    if float(votes[dark_mask].sum()) >= 0.28 * float(votes.sum()):
        dark_rgb = rgb[dark_mask].astype(np.float64)
        d_center = np.average(dark_rgb, axis=0, weights=votes[dark_mask])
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


def _downsample_art_preserve_features(
    native_img: Image.Image,
    target_h: int,
    match_x_parity: bool = False,
) -> Image.Image:
    """Downsamples a crisp native pixel sprite onto `target_h` while keeping dark outlines and symmetric 1x2 eyes."""
    arr = np.array(native_img.convert("RGBA"), dtype=np.uint8)
    alpha = arr[:, :, 3] > 128
    if not np.any(alpha):
        return native_img
    ys, xs = np.where(alpha)
    sub = arr[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]
    sh, sw = sub.shape[:2]
    scale = float(sh) / float(max(1, target_h))
    tw = max(4, int(round(sw / scale)))
    if match_x_parity and (tw % 2 != sw % 2):
        tw = tw + 1 if (sw / scale) >= tw else max(4, tw - 1)
    out = np.zeros((target_h, tw, 4), dtype=np.uint8)
    for oy in range(target_h):
        y0 = int(round(oy * sh / float(target_h)))
        y1 = max(y0 + 1, int(round((oy + 1) * sh / float(target_h))))
        for ox in range(tw):
            x0 = int(round(ox * sw / float(tw)))
            x1 = max(x0 + 1, int(round((ox + 1) * sw / float(tw))))
            out[oy, ox] = _sample_cell_preserve_features(sub[y0:y1, x0:x1])
    return Image.fromarray(out)


def _clean_back_collar_white_speck(up_img: Image.Image, head_y_max: int, waist_y: int) -> Image.Image:
    """Replaces accidental interior white-tee bleed below the back collar with adjacent jacket colors."""
    arr = np.array(up_img.convert("RGBA"), dtype=np.uint8)
    h, w = arr.shape[:2]
    y_lo = max(1, int(head_y_max))
    y_hi = min(h - 1, max(y_lo + 1, int(round(0.65 * waist_y + 0.35 * head_y_max)) + 2))
    out = arr.copy()
    for _ in range(3):
        changed = False
        cur = out.copy()
        for y in range(y_lo, y_hi):
            for x in range(1, w - 1):
                r, g, b, a = cur[y, x]
                if a < 128 or not (r > 235 and g > 235 and b > 235):
                    continue
                nbr_coords = ((y - 1, x), (y + 1, x), (y, x - 1), (y, x + 1))
                all_opaque = all(cur[ny, nx, 3] >= 128 for ny, nx in nbr_coords)
                if not all_opaque:
                    continue
                non_white = [
                    cur[ny, nx, :3]
                    for ny, nx in nbr_coords
                    if not (cur[ny, nx, 0] > 235 and cur[ny, nx, 1] > 235 and cur[ny, nx, 2] > 235)
                ]
                if len(non_white) >= 2:
                    med = np.median(np.array(non_white, dtype=np.float32), axis=0).astype(np.uint8)
                    out[y, x, :3] = med
                    changed = True
        if not changed:
            break
    return Image.fromarray(out)


def _measure_intra_cell_std(cells: list[Image.Image], sp: tuple[float, float]) -> float:
    """Computes median within-cell RGB std across foreground cells at period `sp`."""
    stds: list[float] = []
    px, py = float(sp[0]), float(sp[1])
    for cell in cells:
        tight = _crop_tight_rgba(cell.convert("RGBA"))
        arr = np.array(tight, dtype=np.uint8)
        rgb = arr[:, :, :3].astype(np.float32)
        fg = arr[:, :, 3] >= 120
        if not np.any(fg):
            continue
        gx, gy = _compute_grad_1d(arr[:, :, :3], fg)
        xs = build_refined_grid(gx, arr.shape[1], px)
        ys = build_refined_grid(gy, arr.shape[0], py)
        for j in range(len(ys) - 1):
            y0, y1 = ys[j] + 1, ys[j + 1] - 1
            if y1 <= y0:
                y0, y1 = ys[j], ys[j + 1]
            for i in range(len(xs) - 1):
                x0, x1 = xs[i] + 1, xs[i + 1] - 1
                if x1 <= x0:
                    x0, x1 = xs[i], xs[i + 1]
                m = fg[y0:y1, x0:x1]
                if m.size > 0 and float(m.mean()) > 0.7:
                    stds.append(float(np.std(rgb[y0:y1, x0:x1][m], axis=0).mean()))
    return float(np.median(stds)) if stds else 999.0


def _prune_outer_1px_spurs(img: Image.Image) -> Image.Image:
    """Removes stray 1px silhouette antenna specks (isolated or single-neighbor dark spurs, excluding sole row)."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 128
    if not np.any(fg):
        return img
    orth = np.zeros(fg.shape, dtype=np.int32)
    orth[1:, :] += fg[:-1, :]
    orth[:-1, :] += fg[1:, :]
    orth[:, 1:] += fg[:, :-1]
    orth[:, :-1] += fg[:, 1:]
    rgb = arr[:, :, :3].astype(np.float32)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    ys_fg = np.where(fg.any(axis=1))[0]
    bottom_y = int(ys_fg.max()) if len(ys_fg) else arr.shape[0] - 1
    spur = fg & ((orth == 0) | ((orth == 1) & (luma <= 55.0)))
    spur[bottom_y, :] = False
    arr[:, :, 3] = np.where(fg & (~spur), 255, 0).astype(np.uint8)
    return Image.fromarray(arr)


def _trim_rows_seam(img: Image.Image, target_h: int) -> Image.Image:
    """Trims lowest-difference adjacent interior rows down to `target_h` while protecting face/eyes and soles."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 128
    if not np.any(fg):
        return img
    ys, xs = np.where(fg)
    sub = arr[int(ys.min()) : int(ys.max()) + 1, int(xs.min()) : int(xs.max()) + 1]
    while sub.shape[0] > max(4, int(target_h)):
        sh = sub.shape[0]
        best_cost = 1e30
        best_y = 1
        for y in range(1, sh - 2):
            r0 = sub[y].astype(np.float32)
            r1 = sub[y + 1].astype(np.float32)
            rgb_d = float(np.mean(np.abs(r0[:, :3] - r1[:, :3])))
            a_d = float(np.mean(np.abs(r0[:, 3] - r1[:, 3]))) * 4.0
            frac = y / float(sh)
            pen = 35.0 if (0.20 <= frac <= 0.38 or frac >= 0.85) else 0.0
            cost = rgb_d + a_d + pen
            if cost < best_cost:
                best_cost = cost
                best_y = y
        sub = np.delete(sub, best_y, axis=0)
    return Image.fromarray(sub)


def run_build_3view(raw_3view_path: str, out_dir: str, profile: dict[str, Any]) -> None:
    """Quantizes a raw 1x3 AI turnaround onto the profile's grid & palette and builds Stage 1 sign-off QA."""
    os.makedirs(out_dir, exist_ok=True)
    char_cfg = profile["character"]
    art_size = int(char_cfg["cell_art"])
    export_scale = int(char_cfg["export_scale"])
    foot_y = int(char_cfg["foot_y"])
    target_h = float(char_cfg["target_art_h"])
    head_y_max = int(char_cfg["head_lock_y_max"])
    waist_y = int(round(float(char_cfg["landmarks"]["waist_y"])))
    h_lo, h_hi = [int(v) for v in char_cfg["height_audit_range"]]
    screen_zoom = int(profile.get("camera", {}).get("screen_px_per_art_px", 4))
    actor_rule = get_outline_rule("player/player_walk_sheet.png", profile)
    actor_limit = get_subset_limit("player/player_walk_sheet.png", profile)
    allowed_pal = get_allowed_palette_for_asset("player/player_walk_sheet.png", profile)

    cells = _slice_raw_strip(raw_3view_path, 3)
    q_views = _quantize_cells_adaptive(cells, ["down", "right", "up"], profile, "3view")

    aligned = align_frames_onionskin(q_views, canvas_art=art_size, foot_y=foot_y + 1, allow_nearest_resize=False)
    prepped: list[Image.Image] = []
    for name, f in zip(("down", "right", "up"), aligned):
        f2 = _snap_foot_to(_fill_enclosed_pinholes(f), foot_y)
        f2 = _binarize_alpha(f2)
        if name == "up":
            f2 = _clean_back_collar_white_speck(f2, head_y_max=head_y_max, waist_y=waist_y)
        prepped.append(f2)

    # Snap all 3 views together onto ONE cohesive <=actor_limit subset of the profile's master palette
    combined = Image.new("RGBA", (art_size * 3, art_size), (0, 0, 0, 0))
    for i, f in enumerate(prepped):
        combined.alpha_composite(f, (i * art_size, 0))
    snapped_strip, used_palette = snap_to_master_subset(
        combined,
        max_colors=actor_limit,
        allowed_palette=allowed_pal,
        protect_outer_pale=True,
        face_weight=True,
    )

    sealed_views: dict[str, Image.Image] = {}
    heights: list[int] = []
    for i, name in enumerate(("down", "right", "up")):
        v = snapped_strip.crop((i * art_size, 0, (i + 1) * art_size, art_size))
        if actor_rule.get("enabled", True):
            v = seal_missing_outline(
                v,
                outline_hex=str(actor_rule.get("seal_hex", "auto")),
                luma_thresh=float(actor_rule.get("luma_max", 45.0)),
                max_colors_cap=actor_limit,
            )
        arr = np.array(v.convert("RGBA"))
        ys = np.where((arr[:, :, 3] > 128).any(axis=1))[0]
        heights.append(int(ys.max() - ys.min() + 1) if len(ys) else 0)
        sealed_views[name] = v
    sealed_views["left"] = sealed_views["right"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    # Save master_3view_art, master_4view_sheet, ref_3view, and used_palette.json
    art_3 = Image.new("RGBA", (art_size * 3, art_size), (0, 0, 0, 0))
    for i, name in enumerate(("down", "right", "up")):
        art_3.alpha_composite(sealed_views[name], (i * art_size, 0))
    out_3 = art_3.resize((art_3.width * export_scale, art_3.height * export_scale), Image.Resampling.NEAREST) if export_scale > 1 else art_3
    p_3view = os.path.join(out_dir, "master_3view_art.png")
    out_3.save(p_3view)

    art_4 = Image.new("RGBA", (art_size * 4, art_size), (0, 0, 0, 0))
    for i, name in enumerate(("down", "left", "right", "up")):
        art_4.alpha_composite(sealed_views[name], (i * art_size, 0))
    out_4 = art_4.resize((art_4.width * export_scale, art_4.height * export_scale), Image.Resampling.NEAREST) if export_scale > 1 else art_4
    p_4view = os.path.join(out_dir, "master_4view_sheet.png")
    out_4.save(p_4view)

    # Extract final used hexes & write used_palette.json
    arr_f = np.array(art_4.convert("RGBA"))
    uniq_rgb = np.unique(arr_f[:, :, :3][arr_f[:, :, 3] == 255], axis=0)
    final_hexes = [f"#{int(c[0]):02X}{int(c[1]):02X}{int(c[2]):02X}" for c in uniq_rgb]
    pal_p = os.path.join(out_dir, "used_palette.json")
    with open(pal_p, "w", encoding="utf-8") as f:
        json.dump({"profile_id": profile["id"], "colors": final_hexes, "seed_palette": used_palette}, f, indent=2)

    p_ref = _build_ref_3view(sealed_views, out_dir, profile)

    audit_res = audit_asset_file(p_3view, "player/player_walk_sheet.png", profile=profile)
    comp = audit_res["compliance"]
    gap_res = count_missing_outline_gaps(
        art_3,
        luma_thresh=float(actor_rule.get("luma_max", 45.0)),
        cell_size=(art_size, art_size),
    )
    if min(heights) < h_lo or max(heights) > h_hi:
        audit_res["failures"].append(f"3-view heights {heights} outside [{h_lo}..{h_hi}]")
    if gap_res["gap_count"] > 0:
        audit_res["failures"].append(f"3-view outline_gaps={gap_res['gap_count']}")

    # Stage 1 Sign-off Preview (Cream 6x + Real Tiles 4x + 1x native + Swatches)
    font = _get_font(16)
    z_cream = max(4, 192 // art_size)
    cw, ch = art_size * z_cream, art_size * z_cream
    pad = 16
    hdr_h = 34
    sec_h = 26
    lbl_h = 22
    tile_box_w = cw
    tile_box_h = ch
    foot_h = 84
    tot_w = max(900, pad * 2 + 4 * cw + 3 * pad)
    tot_h = hdr_h + sec_h + lbl_h + ch + pad + sec_h + tile_box_h + pad + foot_h
    sheet = Image.new("RGB", (tot_w, tot_h), (26, 28, 34))
    sd = ImageDraw.Draw(sheet)
    sd.text(
        (pad, 8),
        f"Stage 1 Sign-Off [{profile['id']}] | {art_size}x{art_size} | h={heights} (range {h_lo}..{h_hi}) | colors={len(final_hexes)}/{actor_limit} | gaps={gap_res['gap_count']} | pale={audit_res['outer_pale']}",
        fill=(250, 242, 210),
        font=font,
    )

    y_row1 = hdr_h
    sd.text((pad, y_row1 + 4), "Row 1: 4-View Master on #FFF8EA Cream (6x Nearest)", fill=(200, 206, 218), font=font)
    y_lbl1 = y_row1 + sec_h
    y_c1 = y_lbl1 + lbl_h
    views_order = [("DOWN", "down"), ("RIGHT", "right"), ("UP", "up"), ("LEFT (Mirror)", "left")]
    for idx, (lbl, k) in enumerate(views_order):
        cx = pad + idx * (cw + pad)
        sd.rectangle([cx, y_lbl1, cx + cw - 1, y_lbl1 + lbl_h - 1], fill=(38, 42, 50))
        sd.text((cx + 8, y_lbl1 + 2), lbl, fill=(242, 236, 228), font=font)
        cell_bg = Image.new("RGBA", (cw, ch), BG_CREAM + (255,))
        cell_bg.alpha_composite(sealed_views[k].resize((cw, ch), Image.Resampling.NEAREST))
        sheet.paste(cell_bg.convert("RGB"), (cx, y_c1))

    y_row2 = y_c1 + ch + pad
    sd.text((pad, y_row2 + 4), f"Row 2: Screen Scale ({screen_zoom}x) over Shuangqiao Ground Tiles (Zero Mix-els Preview)", fill=(200, 206, 218), font=font)
    y_c2 = y_row2 + sec_h
    tile_choices = ["maps/tiles/tile_yard_earth.png", "maps/tiles/tile_autumn_grass.png", "town/tiles/tile_outer_paver.png", "maps/tiles/tile_yard_earth.png"]
    sw, sh = art_size * screen_zoom, art_size * screen_zoom
    for idx, ((_, k), trel) in enumerate(zip(views_order, tile_choices)):
        cx = pad + idx * (tile_box_w + pad)
        tbg = _tiled_ground_backdrop(trel, profile, tile_box_w, tile_box_h, screen_zoom)
        tbg.alpha_composite(sealed_views[k].resize((sw, sh), Image.Resampling.NEAREST), ((tile_box_w - sw) // 2, (tile_box_h - sh) // 2))
        sheet.paste(tbg.convert("RGB"), (cx, y_c2))
        sd.rectangle([cx, y_c2, cx + tile_box_w - 1, y_c2 + tile_box_h - 1], outline=(76, 82, 96))

    # Pure 1x hero-on-tile composite for clean Layer 2 pixelcore look.mjs checks
    p_hero_tile = os.path.join(out_dir, "stage1_hero_on_tile.png")
    native_bg = _tiled_ground_backdrop("maps/tiles/tile_yard_earth.png", profile, art_size * 2, art_size * 2, 1)
    native_bg.alpha_composite(sealed_views["down"], (art_size // 2, art_size // 2))
    native_bg.convert("RGB").save(p_hero_tile)

    y_foot = y_c2 + tile_box_h + pad
    sd.text((pad, y_foot), f"1x Native ({out_4.width}x{out_4.height}) + Locked Palette Swatches ({len(final_hexes)}/{actor_limit}):", fill=(200, 206, 218), font=font)
    nat_bg = Image.new("RGBA", out_4.size, BG_CREAM + (255,))
    nat_bg.alpha_composite(out_4)
    sheet.paste(nat_bg.convert("RGB"), (pad, y_foot + 26))
    sx0 = pad + out_4.width + 24
    for si, hx in enumerate(final_hexes):
        rgb = tuple(int(hx[1 + 2 * j : 3 + 2 * j], 16) for j in range(3))
        bx = sx0 + si * 28
        sd.rectangle([bx, y_foot + 26, bx + 24, y_foot + 52], fill=rgb, outline=(240, 240, 240))

    p_prev = os.path.join(out_dir, "stage1_signoff_preview.png")
    sheet.save(p_prev)

    print(
        f"STAGE1 AUDIT [{profile['id']}]: block={audit_res['block_scale']}x | "
        f"colors={comp['unique_colors']}/{comp['subset_limit']} | h={heights} | "
        f"semi={audit_res['semi_alpha']} | outer_pale={audit_res['outer_pale']} | "
        f"outline_gaps={gap_res['gap_count']} | failures={len(audit_res['failures'])}"
    )
    if audit_res["failures"]:
        raise RuntimeError(f"Stage 1 audit failed: {audit_res['failures']}")
    print("STAGE1 EXPORTED:", p_3view, p_4view, p_ref, pal_p, p_prev)


def main() -> None:
    p = argparse.ArgumentParser(description="Profile-Driven Character Sprite Pipeline")
    p.add_argument("--profile", default=None, help="Profile id in data/pixel_profiles/ (default: active.json)")
    p.add_argument("--turnaround", default=None, help="Approved 1x3 turnaround PNG (Front | Side-Right | Back)")
    p.add_argument("--raw-3view", default=None, help="Raw AI 1x3 turnaround strip for --build-3view")
    p.add_argument("--raw-dir", default=None, help="Directory holding generated walk_{down,right,up}_{N}f strips")
    p.add_argument("--raw-prefix", default="raw_walk", help="Raw strip filename prefix (default: raw_walk)")
    p.add_argument("--action", default="walk", choices=["walk", "run", "sit", "till", "water", "harvest"])
    p.add_argument("--out-sheet", default=None, help="Optional output PNG path for --build")
    p.add_argument("--out-dir", required=True, help="Output directory for guides, sheet, QA, GIF")
    p.add_argument("--palette-json", default=None, help="Optional custom palette JSON (array or {colors: [...]})")
    p.add_argument("--prep-3view-guide", action="store_true")
    p.add_argument("--build-3view", action="store_true")
    p.add_argument("--prep", action="store_true")
    p.add_argument("--build", action="store_true")
    args = p.parse_args()

    if not any([args.prep_3view_guide, args.build_3view, args.prep, args.build]):
        p.error("Pass --prep-3view-guide, --build-3view, --prep, and/or --build")

    prof = load_profile(args.profile)
    if args.prep_3view_guide:
        run_prep_3view_guide(args.out_dir, prof)
    if args.build_3view:
        if not args.raw_3view:
            p.error("--build-3view requires --raw-3view")
        run_build_3view(args.raw_3view, args.out_dir, prof)

    palette_hex = _resolve_actor_palette(prof, args.palette_json)
    if args.prep:
        if not args.turnaround:
            p.error("--prep requires --turnaround")
        run_prep(args.turnaround, args.out_dir, prof, palette_hex, action=args.action)
    if args.build:
        if not args.turnaround or not args.raw_dir:
            p.error("--build requires --turnaround and --raw-dir")
        run_build(
            args.turnaround,
            args.raw_dir,
            args.raw_prefix,
            args.out_dir,
            prof,
            palette_hex,
            action=args.action,
            out_sheet=args.out_sheet,
        )


if __name__ == "__main__":
    main()
