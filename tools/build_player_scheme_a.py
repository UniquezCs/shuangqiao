#!/usr/bin/env python3
"""
Scheme A+ Protagonist (Chen Ming) Animation Pipeline:
- `--prep`: Extracts approved pilot Run anchor + draws Master Idle+Sit guide + 14 procedural
  6-frame directional mannequin pose guides into artifacts scratch/.
- `--check-master`: Slices `raw_a_master_idle_sit`, creates `ref_chenming_master_3view.png`
  (with approved pilot Run F0 right beside Idle Down/Right/Up), and renders
  `master_vs_run_check.png` verifying outfit, height, and zero white outer dots.
- `--build`: Slices all 14+1 strips via upgraded `perfect_pixel.py` (no secondary NEAREST resize),
  mirrors `right` -> `left`, exports all 7 player sheets into assets/sprites_2d/player/,
  verifies test dimension invariants, and builds A/B comparisons, contact sheets, and animated GIFs.
"""

from __future__ import annotations

import argparse
import glob
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ROOT = "/Users/zhangcong/project/shuangqiao"
ART_DIR = "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30"
SCRATCH_DIR = os.path.join(ART_DIR, "scratch")
PLAYER_OUT_DIR = os.path.join(ROOT, "assets/sprites_2d/player")

PILOT_RUN_RIGHT_JPG = os.path.join(ART_DIR, "pilot_run_right_6f_1796288118195.jpg")

BG_CREAM = (255, 248, 234)
C_BACK_LEG = (46, 52, 64)
C_FRONT_LEG = (124, 132, 146)
C_SHOE = (24, 26, 30)
C_BACK_ARM = (36, 56, 94)
C_FRONT_ARM = (78, 114, 174)
C_TORSO = (54, 86, 140)
C_CUFF = (146, 162, 184)
C_SKIN = (224, 174, 128)
C_HAIR = (24, 26, 32)
C_STOOL = (138, 92, 52)
C_STOOL_DARK = (96, 62, 34)
C_WOOD = (134, 86, 46)
C_IRON = (70, 76, 84)
C_TIN = (156, 168, 180)
C_TIN_DARK = (104, 116, 128)
C_WATER = (88, 198, 242)

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from perfect_pixel import (  # noqa: E402
    align_frames_onionskin,
    estimate_sheet_period,
    filter_cell_components,
    perfect_pixelize,
    remove_bg_clean,
    render_onionskin_strip,
)


def _draw_thick_seg(
    draw: ImageDraw.ImageDraw,
    p0: tuple[float, float],
    p1: tuple[float, float],
    w: int,
    col: tuple[int, int, int],
) -> None:
    draw.line([p0, p1], fill=col, width=w)
    r = w // 2
    for px, py in (p0, p1):
        draw.ellipse([px - r, py - r, px + r, py + r], fill=col)


def _draw_mannequin_right(
    draw: ImageDraw.ImageDraw,
    cx: float,
    foot_y: float,
    bob: float,
    lean: float,
    back_hip_ang: float,
    back_knee_bend: float,
    front_hip_ang: float,
    front_knee_bend: float,
    back_arm_ang: float,
    front_arm_ang: float,
    head_tilt: float = 0.0,
    scale: float = 1.85,
    chunky: bool = False,
) -> tuple[tuple[float, float], tuple[float, float]]:
    S = scale
    if chunky:
        # 2.2-head chunky Q-chibi proportions matching pilot_run_right_6f (~40% head, compact torso, sturdy legs)
        hip = (cx + lean * 6.0, foot_y - 41.0 * S - bob * S)
        shoulder = (hip[0] + lean * 14.0 * S + 5.0, hip[1] - 33.0 * S)
        head_c = (shoulder[0] + 9.0 + head_tilt * 8.0, shoulder[1] - 28.0 * S)
        thigh, shin = 21.0 * S, 20.0 * S
        torso_w = int(round(32.5 * S))
        hr = int(round(29.0 * S))
    else:
        hip = (cx + lean * 7.0, foot_y - 52.0 * S - bob * S)
        shoulder = (hip[0] + lean * 18.0 * S + 7.0, hip[1] - 42.0 * S)
        head_c = (shoulder[0] + 10.0 + head_tilt * 9.0, shoulder[1] - 28.0 * S)
        thigh, shin = 26.0 * S, 25.0 * S
        torso_w = int(round(27.0 * S))
        hr = int(round(24.0 * S))

    def _leg(hip_pt: tuple[float, float], hip_a: float, knee_b: float, col: tuple[int, int, int]) -> None:
        kx = hip_pt[0] + np.sin(hip_a) * thigh
        ky = hip_pt[1] + np.cos(hip_a) * thigh
        fx = kx + np.sin(hip_a - knee_b) * shin
        fy = ky + np.cos(hip_a - knee_b) * shin
        _draw_thick_seg(draw, hip_pt, (kx, ky), int(round(14.5 * S if chunky else 13.5 * S)), col)
        _draw_thick_seg(draw, (kx, ky), (fx, fy), int(round(12.2 * S if chunky else 11.3 * S)), col)
        draw.ellipse([fx - 13, fy - 7, fx + 20, fy + 10], fill=C_SHOE)

    def _arm(sh_pt: tuple[float, float], arm_a: float, col: tuple[int, int, int]) -> tuple[float, float]:
        ux = sh_pt[0] + np.sin(arm_a) * (17.0 if chunky else 20.0) * S
        uy = sh_pt[1] + np.cos(arm_a) * (17.0 if chunky else 20.0) * S
        hx = ux + np.sin(arm_a + 0.45) * (15.0 if chunky else 18.0) * S
        hy = uy + np.cos(arm_a + 0.45) * (15.0 if chunky else 18.0) * S
        _draw_thick_seg(draw, sh_pt, (ux, uy), int(round(10.8 * S if chunky else 10.2 * S)), col)
        _draw_thick_seg(draw, (ux, uy), (hx, hy), int(round(9.0 * S if chunky else 8.6 * S)), col)
        draw.ellipse([hx - 9, hy - 9, hx + 9, hy + 9], fill=C_SKIN)
        return (hx, hy)

    _leg((hip[0] + 4.0, hip[1]), back_hip_ang, back_knee_bend, C_BACK_LEG)
    bh = _arm((shoulder[0] + 5.0, shoulder[1] + 4.0), back_arm_ang, C_BACK_ARM)
    _draw_thick_seg(draw, hip, shoulder, torso_w, C_TORSO)
    _leg((hip[0] - 4.0, hip[1]), front_hip_ang, front_knee_bend, C_FRONT_LEG)

    draw.ellipse([head_c[0] - hr - (4 if chunky else 0), head_c[1] - hr, head_c[0] + hr + (2 if chunky else 0), head_c[1] + hr], fill=C_SKIN)
    draw.pieslice(
        [head_c[0] - hr - (8 if chunky else 3), head_c[1] - hr - 6, head_c[0] + hr + (5 if chunky else 1), head_c[1] + int(16 * S)],
        start=150,
        end=20,
        fill=C_HAIR,
    )
    fh = _arm((shoulder[0] - 4.0, shoulder[1] + 5.0), front_arm_ang, C_FRONT_ARM)
    return bh, fh


def _draw_mannequin_right_benchmark(
    draw: ImageDraw.ImageDraw,
    cx: float,
    foot_y: float,
    bob: float,
    lean: float,
    back_hip_ang: float,
    back_knee_bend: float,
    front_hip_ang: float,
    front_knee_bend: float,
    back_arm_ang: float,
    front_arm_ang: float,
    head_tilt: float = 0.0,
    scale: float = 1.85,
) -> tuple[tuple[float, float], tuple[float, float]]:
    """
    Side-profile mannequin strictly matching the Up/Down benchmark ratios:
    h=54-56 art px (~275px), head=22x19-20 (36% of height), shirt=14-15 (26%), legs=20-21 (38%).
    """
    S = scale
    hip = (cx + lean * 7.0, foot_y - 50.0 * S - bob * S)
    shoulder = (hip[0] + lean * 16.0 * S + 5.0, hip[1] - 41.0 * S)
    head_c = (shoulder[0] + 8.0 + head_tilt * 8.0, shoulder[1] - 28.0 * S)
    thigh, shin = 25.5 * S, 24.5 * S
    torso_w = int(round(30.0 * S))
    rx, ry = int(round(28.5 * S)), int(round(25.0 * S))

    def _leg(hip_pt: tuple[float, float], hip_a: float, knee_b: float, col: tuple[int, int, int]) -> None:
        kx = hip_pt[0] + np.sin(hip_a) * thigh
        ky = hip_pt[1] + np.cos(hip_a) * thigh
        fx = kx + np.sin(hip_a - knee_b) * shin
        fy = ky + np.cos(hip_a - knee_b) * shin
        _draw_thick_seg(draw, hip_pt, (kx, ky), int(round(13.8 * S)), col)
        _draw_thick_seg(draw, (kx, ky), (fx, fy), int(round(11.5 * S)), col)
        draw.ellipse([fx - 12, fy - 7, fx + 19, fy + 9], fill=C_SHOE)

    def _arm(sh_pt: tuple[float, float], arm_a: float, col: tuple[int, int, int]) -> tuple[float, float]:
        ux = sh_pt[0] + np.sin(arm_a) * 19.0 * S
        uy = sh_pt[1] + np.cos(arm_a) * 19.0 * S
        hx = ux + np.sin(arm_a + 0.45) * 17.0 * S
        hy = uy + np.cos(arm_a + 0.45) * 17.0 * S
        _draw_thick_seg(draw, sh_pt, (ux, uy), int(round(10.2 * S)), col)
        _draw_thick_seg(draw, (ux, uy), (hx, hy), int(round(8.6 * S)), col)
        draw.ellipse([hx - 9, hy - 9, hx + 9, hy + 9], fill=C_SKIN)
        return (hx, hy)

    _leg((hip[0] + 4.0, hip[1]), back_hip_ang, back_knee_bend, C_BACK_LEG)
    bh = _arm((shoulder[0] + 5.0, shoulder[1] + 4.0), back_arm_ang, C_BACK_ARM)
    _draw_thick_seg(draw, hip, shoulder, torso_w, C_TORSO)
    _leg((hip[0] - 4.0, hip[1]), front_hip_ang, front_knee_bend, C_FRONT_LEG)

    draw.ellipse([head_c[0] - rx, head_c[1] - ry, head_c[0] + rx, head_c[1] + ry], fill=C_SKIN)
    draw.pieslice(
        [head_c[0] - rx - 4, head_c[1] - ry - 5, head_c[0] + rx + 4, head_c[1] + int(15 * S)],
        start=150,
        end=20,
        fill=C_HAIR,
    )
    fh = _arm((shoulder[0] - 4.0, shoulder[1] + 5.0), front_arm_ang, C_FRONT_ARM)
    return bh, fh


def _draw_mannequin_front_back(
    draw: ImageDraw.ImageDraw,
    cx: float,
    foot_y: float,
    facing: str,  # "down" or "up"
    bob: float,
    l_leg_lift: float,
    r_leg_lift: float,
    l_arm_swing: float,
    r_arm_swing: float,
    torso_dip: float = 0.0,
    l_arm_spread: float = 0.0,
    r_arm_spread: float = 0.0,
    scale: float = 1.85,
) -> tuple[tuple[float, float], tuple[float, float]]:
    """
    Draws a front (`down`) or back (`up`) 2.3-head Q-chibi mannequin with independent leg lift/stride
    and arm swing offsets so generators render crisp asymmetrical walk/run/tool arcs.
    """
    S = scale
    hip_y = foot_y - 50.0 * S - bob * S + torso_dip * S
    sh_y = hip_y - 41.0 * S + torso_dip * 0.4 * S
    head_y = sh_y - 28.0 * S

    # Shoulders & hips width
    sh_dx = 19.0 * S
    hip_dx = 11.0 * S

    def _fb_leg(lx: float, lift: float, col: tuple[int, int, int]) -> None:
        fy = foot_y - lift * S - 4.0
        knee_y = 0.5 * (hip_y + fy) - lift * 0.25 * S
        kx = lx + (-4.0 if lx < cx else 4.0)
        _draw_thick_seg(draw, (lx, hip_y), (kx, knee_y), int(round(12.0 * S)), col)
        _draw_thick_seg(draw, (kx, knee_y), (lx, fy), int(round(10.5 * S)), col)
        draw.ellipse([lx - 11, fy - 7, lx + 11, fy + 8], fill=C_SHOE)

    def _fb_arm(sx: float, swing_y: float, spread_x: float, col: tuple[int, int, int]) -> tuple[float, float]:
        hx = sx + spread_x * S
        hy = sh_y + 34.0 * S - swing_y * S
        ex = 0.5 * (sx + hx) + (4.0 if sx > cx else -4.0)
        ey = 0.5 * (sh_y + hy)
        _draw_thick_seg(draw, (sx, sh_y + 4.0), (ex, ey), int(round(9.5 * S)), col)
        _draw_thick_seg(draw, (ex, ey), (hx, hy), int(round(8.2 * S)), col)
        draw.ellipse([hx - 9, hy - 9, hx + 9, hy + 9], fill=C_SKIN)
        return (hx, hy)

    # Legs (if leg is lifted, slightly behind/smaller tone for depth cues)
    l_col = C_BACK_LEG if l_leg_lift > r_leg_lift + 1.0 else C_FRONT_LEG
    r_col = C_BACK_LEG if r_leg_lift > l_leg_lift + 1.0 else C_FRONT_LEG
    _fb_leg(cx - hip_dx, l_leg_lift, l_col)
    _fb_leg(cx + hip_dx, r_leg_lift, r_col)

    # Torso jacket block (soft rounded chest)
    _draw_thick_seg(draw, (cx - 10.0 * S, sh_y), (cx + 10.0 * S, sh_y), int(round(20.0 * S)), C_TORSO)
    _draw_thick_seg(draw, (cx, sh_y + 4.0), (cx, hip_y), int(round(30.0 * S)), C_TORSO)

    # Arms
    lh = _fb_arm(cx - sh_dx, l_arm_swing, -4.0 - l_arm_spread, C_FRONT_ARM)
    rh = _fb_arm(cx + sh_dx, r_arm_swing, 4.0 + r_arm_spread, C_FRONT_ARM if facing == "down" else C_BACK_ARM)

    # Head
    hr = int(round(24.5 * S))
    draw.ellipse([cx - hr, head_y - hr, cx + hr, head_y + hr], fill=C_SKIN)
    if facing == "up":
        # Back of head covered almost completely by thick tousled charcoal hair
        draw.ellipse([cx - hr - 3, head_y - hr - 4, cx + hr + 3, head_y + hr - 2], fill=C_HAIR)
        draw.rectangle([cx - 8 * S, head_y + hr - 6, cx + 8 * S, head_y + hr + 6], fill=C_SKIN)
    else:
        draw.pieslice([cx - hr - 3, head_y - hr - 5, cx + hr + 3, head_y + int(12 * S)], start=175, end=5, fill=C_HAIR)
        # Eye level dots for gentle front orientation cue
        draw.ellipse([cx - 12, head_y + 2, cx - 6, head_y + 8], fill=C_HAIR)
        draw.ellipse([cx + 6, head_y + 2, cx + 12, head_y + 8], fill=C_HAIR)
    return lh, rh


def _draw_hoe(draw: ImageDraw.ImageDraw, hand_a: tuple[float, float], hand_b: tuple[float, float], bvx: float, bvy: float, blade_scale: float = 1.0) -> None:
    mid = (0.5 * (hand_a[0] + hand_b[0]), 0.5 * (hand_a[1] + hand_b[1]))
    tail = (mid[0] - bvx * 0.22, mid[1] - bvy * 0.22)
    tip = (mid[0] + bvx, mid[1] + bvy)
    draw.line([tail, tip], fill=C_WOOD, width=10)
    ang = np.arctan2(bvy, bvx) + np.pi * 0.5
    bx = tip[0] + np.cos(ang) * 24.0 * blade_scale
    by = tip[1] + np.sin(ang) * 24.0 * blade_scale
    draw.line([tip, (bx, by)], fill=C_IRON, width=13)


def _draw_watering_can(draw: ImageDraw.ImageDraw, hand_pt: tuple[float, float], dir_x: float, tilt: float, pouring: bool) -> None:
    cx = hand_pt[0] + dir_x * 16.0
    cy = hand_pt[1] + 10.0
    # Can body
    draw.rectangle([cx - 18, cy - 16, cx + 18, cy + 16], fill=C_TIN, outline=C_TIN_DARK, width=3)
    # Top handle
    draw.arc([cx - 16, cy - 30, cx + 12, cy - 4], start=180, end=360, fill=C_TIN_DARK, width=5)
    # Spout pointing right or down-ish
    sx0 = cx + (16.0 if dir_x >= 0 else 4.0)
    sy0 = cy + tilt * 8.0
    sx1 = sx0 + (28.0 if dir_x >= 0 else 8.0)
    sy1 = sy0 - 12.0 + tilt * 24.0
    draw.line([(sx0, sy0), (sx1, sy1)], fill=C_TIN_DARK, width=8)
    draw.ellipse([sx1 - 6, sy1 - 6, sx1 + 6, sy1 + 6], fill=C_TIN)
    if pouring:
        for k in range(4):
            wx = sx1 + (4 + k * 6) * (1.0 if dir_x >= 0 else 0.3)
            wy = sy1 + 6 + k * 11
            draw.ellipse([wx - 4, wy - 4, wx + 4, wy + 6], fill=C_WATER)


def _draw_sickle(draw: ImageDraw.ImageDraw, hand_pt: tuple[float, float], angle_deg: float, radius: float = 34.0) -> None:
    ang = np.deg2rad(angle_deg)
    hx = hand_pt[0] + np.cos(ang) * 20.0
    hy = hand_pt[1] + np.sin(ang) * 20.0
    draw.line([hand_pt, (hx, hy)], fill=C_WOOD, width=9)
    pts = []
    for t in np.linspace(-0.2, 1.8, 8):
        a = ang + t
        pts.append((hx + np.cos(a) * radius * 0.65, hy + np.sin(a) * radius * 0.65))
    draw.line(pts, fill=C_IRON, width=10)


def _save_blank_guide(w: int = 1376, h: int = 768) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGB", (w, h), BG_CREAM)
    return im, ImageDraw.Draw(im)


def generate_prep_assets() -> None:
    os.makedirs(SCRATCH_DIR, exist_ok=True)

    # 1. Extract approved Chen Ming Run F0 & F1 cleanly onto #FFF8EA anchor strip
    pilot_im = Image.open(PILOT_RUN_RIGHT_JPG).convert("RGBA")
    cells = _slice_raw_cells(PILOT_RUN_RIGHT_JPG, expected_rows=1)
    anchor_w, anchor_h = 560, 380
    anchor = Image.new("RGB", (anchor_w, anchor_h), BG_CREAM)
    for i in range(min(2, len(cells))):
        tight = cells[i].crop(cells[i].getbbox())
        ox = 50 + i * 255 + (200 - tight.width) // 2
        oy = anchor_h - 32 - tight.height
        anchor.paste(tight, (ox, oy), tight)
    anchor_path = os.path.join(SCRATCH_DIR, "ref_chenming_approved_run.png")
    anchor.save(anchor_path)

    # 2. Master Idle + Sit guide (3 cols x 2 rows: Down, Right, Up; y_foot row0=348, row1=715, ~285px tall)
    m_img, m_draw = _save_blank_guide(1376, 768)
    col_xs = [230.0, 688.0, 1146.0]
    # Row 0: Standing Idle (subtle shoulder stoop on Right)
    _draw_mannequin_front_back(m_draw, col_xs[0], 348.0, "down", 0.0, 0.0, 0.0, 0.0, 0.0)
    _draw_mannequin_right(m_draw, col_xs[1], 348.0, 0.0, 0.08, -0.05, 0.04, 0.06, 0.05, -0.08, 0.08)
    _draw_mannequin_front_back(m_draw, col_xs[2], 348.0, "up", 0.0, 0.0, 0.0, 0.0, 0.0)

    # Row 1: Sit on compact low wooden stool (total height ~280px = 49 art px -> >= 190 PNG px!)
    # Draw stool first, then seated Chen Ming with knees bent so feet rest cleanly near floor
    for ci, fdir in enumerate(["down", "right", "up"]):
        sx = col_xs[ci]
        sy_top = 602.0
        if fdir == "right":
            m_draw.rectangle([sx - 36, sy_top, sx + 22, sy_top + 16], fill=C_STOOL, outline=C_STOOL_DARK, width=3)
            m_draw.rectangle([sx - 30, sy_top + 16, sx - 18, 708], fill=C_STOOL_DARK)
            m_draw.rectangle([sx + 8, sy_top + 16, sx + 20, 708], fill=C_STOOL_DARK)
            _draw_mannequin_right(m_draw, sx + 2, 708.0, 2.0, 0.14, 0.96, 0.98, 1.08, 1.08, 0.35, 0.45, scale=1.82)
        else:
            m_draw.rectangle([sx - 38, sy_top, sx + 38, sy_top + 16], fill=C_STOOL, outline=C_STOOL_DARK, width=3)
            m_draw.rectangle([sx - 32, sy_top + 16, sx - 20, 708], fill=C_STOOL_DARK)
            m_draw.rectangle([sx + 20, sy_top + 16, sx + 32, 708], fill=C_STOOL_DARK)
            _draw_mannequin_front_back(m_draw, sx, 708.0, fdir, 2.0, 4.0, 4.0, 2.0, 2.0, torso_dip=2.0, scale=1.82)
    m_path = os.path.join(SCRATCH_DIR, "guide_master_idle_sit.png")
    m_img.save(m_path)

    # 3. Helper for 1-row 6-frame guides (1376x768)
    step_x = 1376.0 / 6.0

    # WALK Right (chunky ~2.2-head Q-chibi matching pilot_run_right_6f, calm stride)
    w_right_poses = [
        (1.0, 0.08, -0.30, 0.10, 0.34, 0.08, 0.25, -0.24),
        (0.0, 0.09, -0.12, 0.24, 0.14, 0.18, 0.10, -0.08),
        (3.0, 0.08, 0.12, 0.34, -0.16, 0.06, -0.12, 0.15),
        (1.0, 0.08, 0.34, 0.08, -0.30, 0.10, -0.24, 0.25),
        (0.0, 0.09, 0.14, 0.18, -0.12, 0.24, -0.08, 0.10),
        (3.0, 0.08, -0.16, 0.06, 0.12, 0.34, 0.15, -0.12),
    ]
    im, d = _save_blank_guide()
    for i, p in enumerate(w_right_poses):
        _draw_mannequin_right(d, step_x * (i + 0.5), 528.0, *p, scale=1.92, chunky=True)
    im.save(os.path.join(SCRATCH_DIR, "guide_walk_right_6f.png"))

    # Build ref_chenming_walk_chunky.png (walk_down F0 + pilot_run F0 + pilot_run F1 at exact same pixel scale)
    wd_f0 = None
    wd_cands = sorted(glob.glob(os.path.join(ART_DIR, "raw_a_walk_down_6f_1*.jpg")))
    if wd_cands:
        wd_f0 = _slice_strip(wd_cands[-1], expected_rows=1, expected_cols=6, expected_art_h=52.0)[0]
    rr_frames = _slice_strip(PILOT_RUN_RIGHT_JPG, expected_rows=1, expected_cols=6, expected_art_h=50.5)
    z_ref = 5
    cz_r = 64 * z_ref
    panels_ref = [fr for fr in ([wd_f0] if wd_f0 is not None else [])] + [rr_frames[0], rr_frames[1]]
    ref_chunky = Image.new("RGB", (cz_r * len(panels_ref), cz_r), BG_CREAM)
    for ci, fr in enumerate(panels_ref):
        fz = fr.resize((cz_r, cz_r), Image.Resampling.NEAREST)
        ref_chunky.paste(fz, (ci * cz_r, 0), fz)
    ref_chunky.save(os.path.join(SCRATCH_DIR, "ref_chenming_walk_chunky.png"))

    # Build ref_idle_right_from_walk.png (chunky walk_right F0, F2, F3 + pilot_run F0 at exact same pixel scale)
    wr_cands = sorted(glob.glob(os.path.join(ART_DIR, "raw_a_walk_right_6f_1*.jpg")))
    if wr_cands:
        wr_frames = _slice_strip(wr_cands[-1], expected_rows=1, expected_cols=6, expected_art_h=51.0)
        panels_ir = [wr_frames[0], wr_frames[2], wr_frames[3], rr_frames[0]]
        ref_ir = Image.new("RGB", (cz_r * len(panels_ir), cz_r), BG_CREAM)
        for ci, fr in enumerate(panels_ir):
            fz = fr.resize((cz_r, cz_r), Image.Resampling.NEAREST)
            ref_ir.paste(fz, (ci * cz_r, 0), fz)
        ref_ir.save(os.path.join(SCRATCH_DIR, "ref_idle_right_from_walk.png"))

    # Guide for chunky standing Idle Right (3 candidates in 1 horizontal row matching guide_walk_right_6f)
    ir_img, ir_draw = _save_blank_guide(1376, 768)
    step3_x = 1376.0 / 3.0
    for i in range(3):
        _draw_mannequin_right(
            ir_draw,
            step3_x * (i + 0.5),
            528.0,
            0.0,
            0.08,
            -0.04,
            0.04,
            0.05,
            0.04,
            -0.05,
            0.05,
            scale=1.92,
            chunky=True,
        )
    ir_img.save(os.path.join(SCRATCH_DIR, "guide_idle_right_chunky.png"))

    # Benchmark reference & guides matching Up/Down idle/walk (~54-56 art px, 36% head, 26% shirt, 38% legs)
    master_cands = sorted(glob.glob(os.path.join(ART_DIR, "raw_a_master_idle_sit_1*.jpg")))
    if master_cands:
        bm_master = _slice_strip(master_cands[-1], expected_rows=2, expected_cols=3, expected_art_h=54.5)
        bm_panels = [bm_master[0], bm_master[1]]
        if wd_f0 is not None:
            bm_panels.append(wd_f0)
        bm_panels.append(bm_master[2])
        ref_bm = Image.new("RGB", (cz_r * len(bm_panels), cz_r), BG_CREAM)
        for ci, fr in enumerate(bm_panels):
            fz = fr.resize((cz_r, cz_r), Image.Resampling.NEAREST)
            ref_bm.paste(fz, (ci * cz_r, 0), fz)
        ref_bm.save(os.path.join(SCRATCH_DIR, "ref_updown_benchmark_for_right.png"))

    w_bm_poses = [
        (1.0, 0.08, -0.32, 0.10, 0.36, 0.08, 0.26, -0.24),
        (0.0, 0.09, -0.12, 0.26, 0.14, 0.20, 0.10, -0.08),
        (3.5, 0.08, 0.14, 0.36, -0.18, 0.06, -0.14, 0.16),
        (1.0, 0.08, 0.36, 0.08, -0.32, 0.10, -0.24, 0.26),
        (0.0, 0.09, 0.14, 0.20, -0.12, 0.26, -0.08, 0.10),
        (3.5, 0.08, -0.18, 0.06, 0.14, 0.36, 0.16, -0.14),
    ]
    im_wb, d_wb = _save_blank_guide()
    for i, p in enumerate(w_bm_poses):
        _draw_mannequin_right_benchmark(d_wb, step_x * (i + 0.5), 530.0, *p, scale=1.85)
    im_wb.save(os.path.join(SCRATCH_DIR, "guide_walk_right_benchmark_6f.png"))

    r_bm_poses = [
        (1.0, 0.22, -0.56, 0.32, 0.68, 0.22, 0.56, -0.52),
        (-1.0, 0.26, -0.22, 0.70, 0.26, 0.48, 0.22, -0.20),
        (7.5, 0.24, 0.34, 0.82, -0.44, 0.20, -0.34, 0.38),
        (1.0, 0.22, 0.68, 0.22, -0.56, 0.32, -0.52, 0.56),
        (-1.0, 0.26, 0.26, 0.48, -0.22, 0.70, -0.20, 0.22),
        (7.5, 0.24, -0.44, 0.20, 0.34, 0.82, 0.38, -0.34),
    ]
    im_rb, d_rb = _save_blank_guide()
    for i, p in enumerate(r_bm_poses):
        _draw_mannequin_right_benchmark(d_rb, step_x * (i + 0.5), 530.0, *p, scale=1.85)
    im_rb.save(os.path.join(SCRATCH_DIR, "guide_run_right_benchmark_6f.png"))

    fb_walk_poses = [
        (0.0, 10.0, 0.0, -5.0, 5.0),
        (3.0, 4.0, 0.0, -2.0, 2.0),
        (0.0, 0.0, 0.0, 0.0, 0.0),
        (0.0, 0.0, 10.0, 5.0, -5.0),
        (3.0, 0.0, 4.0, 2.0, -2.0),
        (0.0, 0.0, 0.0, 0.0, 0.0),
    ]
    for fdir in ("down", "up"):
        im, d = _save_blank_guide()
        for i, p in enumerate(fb_walk_poses):
            _draw_mannequin_front_back(d, step_x * (i + 0.5), 530.0, fdir, *p)
        im.save(os.path.join(SCRATCH_DIR, f"guide_walk_{fdir}_6f.png"))

    # RUN Down/Up (energetic pumping elbows & clear knee lifts)
    fb_run_poses = [
        (2.0, 18.0, 0.0, -10.0, 12.0),
        (0.0, 8.0, 2.0, -4.0, 5.0),
        (8.0, 2.0, 10.0, 5.0, -4.0),
        (2.0, 0.0, 18.0, 12.0, -10.0),
        (0.0, 2.0, 8.0, 5.0, -4.0),
        (8.0, 10.0, 2.0, -4.0, 5.0),
    ]
    for fdir in ("down", "up"):
        im, d = _save_blank_guide()
        for i, p in enumerate(fb_run_poses):
            _draw_mannequin_front_back(d, step_x * (i + 0.5), 530.0, fdir, *p, l_arm_spread=3.0, r_arm_spread=3.0)
        im.save(os.path.join(SCRATCH_DIR, f"guide_run_{fdir}_6f.png"))

    # TILL Right/Down/Up (cap F2 overhead windup <= 55px above head so total height stays <= 60 art px inside 64x64)
    till_right_poses = [
        (1.0, 0.10, -0.16, 0.14, 0.22, 0.16, 0.50, 0.36, 0.0, (40.0, 22.0)),     # F1 Ready
        (5.0, -0.05, -0.20, 0.18, 0.24, 0.22, 2.15, 1.98, -0.3, (-22.0, -34.0)), # F2 Windup (controlled height)
        (2.0, 0.28, -0.28, 0.20, 0.32, 0.28, 1.38, 1.28, 0.25, (58.0, -10.0)),   # F3 Downswing
        (-2.0, 0.50, -0.32, 0.26, 0.38, 0.42, 0.62, 0.50, 0.50, (46.0, 54.0)),   # F4 Impact soil
        (0.0, 0.38, -0.26, 0.20, 0.30, 0.32, 0.30, 0.20, 0.35, (30.0, 48.0)),    # F5 Pull dirt
        (1.0, 0.14, -0.18, 0.14, 0.22, 0.18, 0.46, 0.34, 0.10, (36.0, 28.0)),    # F6 Recover
    ]
    im, d = _save_blank_guide()
    for i, tp in enumerate(till_right_poses):
        cx = step_x * (i + 0.5) - 16.0
        bh, fh = _draw_mannequin_right(d, cx, 555.0, *tp[:9])
        _draw_hoe(d, bh, fh, tp[9][0], tp[9][1])
    im.save(os.path.join(SCRATCH_DIR, "guide_till_right_6f.png"))

    for fdir in ("down", "up"):
        im, d = _save_blank_guide()
        till_fb = [
            (0.0, 0.0, 0.0, 6.0, 4.0, 0.0, (32.0, 24.0)),
            (4.0, 2.0, 2.0, 22.0, 20.0, -3.0, (12.0, -34.0)),
            (1.0, 4.0, 0.0, 10.0, 8.0, 4.0, (38.0, 12.0)),
            (-2.0, 4.0, 2.0, -4.0, -4.0, 10.0, (24.0, 52.0)),
            (0.0, 2.0, 2.0, 2.0, 2.0, 6.0, (18.0, 42.0)),
            (0.0, 0.0, 0.0, 6.0, 4.0, 1.0, (28.0, 28.0)),
        ]
        for i, tp in enumerate(till_fb):
            cx = step_x * (i + 0.5)
            lh, rh = _draw_mannequin_front_back(d, cx, 555.0, fdir, *tp[:6])
            _draw_hoe(d, lh, rh, tp[6][0], tp[6][1])
        im.save(os.path.join(SCRATCH_DIR, f"guide_till_{fdir}_6f.png"))

    # WATER Right/Down/Up (watering can tilt & water stream)
    water_r = [
        (1.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.45, 0.35, 0.0, -0.2, False),
        (2.0, 0.16, -0.16, 0.14, 0.20, 0.16, 0.65, 0.55, 0.15, 0.1, False),
        (1.0, 0.28, -0.18, 0.16, 0.24, 0.22, 0.85, 0.72, 0.30, 0.65, True),
        (0.0, 0.30, -0.18, 0.16, 0.24, 0.22, 0.82, 0.70, 0.30, 0.75, True),
        (1.0, 0.20, -0.16, 0.14, 0.20, 0.18, 0.62, 0.52, 0.15, 0.30, False),
        (1.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.45, 0.35, 0.0, -0.15, False),
    ]
    im, d = _save_blank_guide()
    for i, wp in enumerate(water_r):
        cx = step_x * (i + 0.5) - 14.0
        _, fh = _draw_mannequin_right(d, cx, 550.0, *wp[:9])
        _draw_watering_can(d, fh, 1.0, wp[9], wp[10])
    im.save(os.path.join(SCRATCH_DIR, "guide_water_right_6f.png"))

    for fdir in ("down", "up"):
        im, d = _save_blank_guide()
        w_fb = [
            (0.0, 0.0, 0.0, 2.0, 4.0, 0.0, -0.1, False),
            (1.0, 0.0, 0.0, 4.0, 8.0, 2.0, 0.2, False),
            (0.0, 2.0, 2.0, 6.0, 12.0, 5.0, 0.65, True),
            (0.0, 2.0, 2.0, 6.0, 12.0, 5.0, 0.75, True),
            (1.0, 0.0, 0.0, 4.0, 8.0, 2.0, 0.25, False),
            (0.0, 0.0, 0.0, 2.0, 4.0, 0.0, -0.1, False),
        ]
        for i, wp in enumerate(w_fb):
            cx = step_x * (i + 0.5)
            _, rh = _draw_mannequin_front_back(d, cx, 550.0, fdir, *wp[:6])
            _draw_watering_can(d, rh, 1.0 if fdir == "down" else 0.7, wp[6], wp[7])
        im.save(os.path.join(SCRATCH_DIR, f"guide_water_{fdir}_6f.png"))

    # HARVEST Right/Down/Up (low crouch sickle slash)
    harv_r = [
        (0.0, 0.35, -0.25, 0.24, 0.32, 0.34, 0.30, 0.20, 0.35, -120.0),
        (1.0, 0.28, -0.28, 0.26, 0.35, 0.38, 0.15, -0.55, 0.25, -145.0),
        (-1.0, 0.45, -0.32, 0.28, 0.38, 0.42, 0.40, 0.65, 0.45, -25.0),
        (-2.0, 0.48, -0.34, 0.30, 0.40, 0.44, 0.45, 1.05, 0.48, 28.0),
        (0.0, 0.30, -0.26, 0.22, 0.32, 0.32, 0.35, 0.55, 0.30, 0.0),
        (1.0, 0.14, -0.18, 0.14, 0.22, 0.18, 0.40, 0.30, 0.10, -45.0),
    ]
    im, d = _save_blank_guide()
    for i, hp in enumerate(harv_r):
        cx = step_x * (i + 0.5) - 14.0
        _, fh = _draw_mannequin_right(d, cx, 550.0, *hp[:9])
        _draw_sickle(d, fh, hp[9])
    im.save(os.path.join(SCRATCH_DIR, "guide_harvest_right_6f.png"))

    for fdir in ("down", "up"):
        im, d = _save_blank_guide()
        h_fb = [
            (0.0, 2.0, 2.0, 4.0, 0.0, 5.0, -110.0),
            (1.0, 2.0, 2.0, 6.0, 12.0, 6.0, -155.0),
            (-1.0, 4.0, 4.0, 4.0, 4.0, 9.0, -25.0),
            (-2.0, 4.0, 4.0, 2.0, -6.0, 10.0, 40.0),
            (0.0, 2.0, 2.0, 4.0, 0.0, 6.0, 15.0),
            (0.0, 0.0, 0.0, 2.0, 2.0, 2.0, -50.0),
        ]
        for i, hp in enumerate(h_fb):
            cx = step_x * (i + 0.5)
            _, rh = _draw_mannequin_front_back(d, cx, 550.0, fdir, *hp[:6], r_arm_spread=4.0)
            _draw_sickle(d, rh, hp[6])
        im.save(os.path.join(SCRATCH_DIR, f"guide_harvest_{fdir}_6f.png"))

    print("Prepared anchor & 15 pose guides in:", SCRATCH_DIR)


def _find_latest_artifact(prefix: str) -> str:
    cands = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_1*.jpg")))
    if not cands:
        # Fallback if png was produced
        cands = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_1*.png")))
    if not cands:
        raise FileNotFoundError(f"Missing generated asset matching {prefix}_1*.jpg in {ART_DIR}")
    return cands[-1]


def _slice_raw_cells(
    path: str,
    expected_rows: int = 1,
    expected_cols: int | None = None,
    keep_detached_near_dist: int = 0,
) -> list[Image.Image]:
    im = Image.open(path).convert("RGBA")
    fg = remove_bg_clean(im, tol=48.0, remove_interior_holes=True, hole_tol=26.0, keep_largest_cc=False, min_cc_ratio=0.0)
    f_arr = np.array(fg, dtype=np.uint8)
    w, h = im.size

    row_ranges: list[tuple[int, int]] = []
    if expected_rows <= 1:
        row_ranges.append((0, h))
    else:
        row_has = np.sum(f_arr[:, :, 3] > 0, axis=1)
        mid_lo, mid_hi = int(h * 0.40), int(h * 0.60)
        ysplit = mid_lo + int(np.argmin(row_has[mid_lo:mid_hi]))
        row_ranges = [(0, ysplit), (ysplit, h)]

    raw_cells: list[Image.Image] = []
    for ry0, ry1 in row_ranges:
        band = f_arr[ry0:ry1, :, 3] > 0
        col_torso = np.sum(band, axis=0) >= 88
        in_blk = False
        b0 = 0
        empty_run = 0
        torsos: list[tuple[int, int]] = []
        for x in range(w):
            if col_torso[x]:
                if not in_blk:
                    b0 = x
                    in_blk = True
                empty_run = 0
            elif in_blk:
                empty_run += 1
                if empty_run >= 18:
                    if x - empty_run - b0 >= 38:
                        torsos.append((b0, x - empty_run))
                    in_blk = False
        if in_blk and w - b0 >= 38:
            torsos.append((b0, w))

        if expected_cols is not None and len(torsos) != expected_cols:
            # Uniform grid fallback if two arms touched horizontally
            step = w / float(expected_cols)
            for ci in range(expected_cols):
                cx0 = max(0, int(round(ci * step)) - 12)
                cx1 = min(w, int(round((ci + 1) * step)) + 12)
                cell = fg.crop((cx0, ry0, cx1, ry1))
                clean = filter_cell_components(cell, keep_largest_cc=True, keep_detached_near_dist=keep_detached_near_dist)
                raw_cells.append(clean)
            continue

        cuts = [0]
        for i in range(len(torsos) - 1):
            cuts.append((torsos[i][1] + torsos[i + 1][0]) // 2)
        cuts.append(w)

        for i in range(len(torsos)):
            cx0 = 0 if i == 0 else max(torsos[i - 1][1] + 4, cuts[i] - 48)
            cx1 = w if i == len(torsos) - 1 else min(torsos[i + 1][0] - 4, cuts[i + 1] + 48)
            cell = fg.crop((cx0, ry0, cx1, ry1))
            clean = filter_cell_components(cell, keep_largest_cc=True, keep_detached_near_dist=keep_detached_near_dist)
            raw_cells.append(clean)

    return raw_cells


def _slice_strip(
    path: str,
    expected_rows: int = 1,
    expected_cols: int | None = 6,
    expected_art_h: float = 50.0,
    height_percentile: float = 50.0,
    keep_detached_near_dist: int = 0,
    canvas_art: int = 64,
    foot_y: int = 60,
    tag: str = "",
) -> list[Image.Image]:
    cells = _slice_raw_cells(
        path,
        expected_rows=expected_rows,
        expected_cols=expected_cols,
        keep_detached_near_dist=keep_detached_near_dist,
    )
    sp = estimate_sheet_period(
        cells,
        min_p=3.0,
        max_p=9.0,
        expected_art_h=expected_art_h,
        height_percentile=height_percentile,
    )
    pp_frames: list[Image.Image] = []
    for k, c in enumerate(cells):
        px_art, info = perfect_pixelize(c, forced_period=sp, palette_merge_dist=14.0)
        if tag:
            print(f"  [{tag} f{k}] period={info['detected_period']} raw={info['raw_size']} art={info['art_size']}")
        pp_frames.append(px_art)
    aligned = align_frames_onionskin(
        pp_frames,
        canvas_art=canvas_art,
        foot_y=foot_y,
        allow_nearest_resize=False,
    )
    return aligned


def _count_outer_pale_pixels(img: Image.Image) -> int:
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
    pale = fg & adj & (((luma >= 165.0) & (dist <= 78.0)) | ((luma >= 195.0) & (chroma <= 38.0)))
    return int(np.sum(pale))


def check_master() -> None:
    master_path = _find_latest_artifact("raw_a_master_idle_sit")
    print("Checking Master Idle+Sit:", master_path)
    frames = _slice_strip(
        master_path,
        expected_rows=2,
        expected_cols=3,
        expected_art_h=50.0,
        height_percentile=50.0,
        canvas_art=64,
        foot_y=60,
        tag="master",
    )
    if len(frames) != 6:
        raise RuntimeError(f"Expected 6 frames (3x2) from raw_a_master_idle_sit, got {len(frames)}")

    run_frames = _slice_strip(
        PILOT_RUN_RIGHT_JPG,
        expected_rows=1,
        expected_cols=6,
        expected_art_h=50.0,
        height_percentile=50.0,
        canvas_art=64,
        foot_y=60,
        tag="pilot_run",
    )

    for idx, name in enumerate(["idle_down", "idle_right", "idle_up", "sit_down", "sit_right", "sit_up"]):
        arr = np.array(frames[idx])
        ys, _ = np.where(arr[:, :, 3] > 0)
        h_art = int(ys.max() - ys.min() + 1) if len(ys) else 0
        pale = _count_outer_pale_pixels(frames[idx])
        print(f"  {name}: art_h={h_art} (PNG={h_art*4}px), outer_pale={pale}")

    # Build ref_chenming_master_3view.png (Idle Down, Idle Right, Idle Up, + Pilot Run Right F0 side-by-side at 5x)
    zoom = 5
    cw = 64 * zoom
    ref3 = Image.new("RGB", (cw * 4, cw), BG_CREAM)
    for ci, fr in enumerate([frames[0], frames[1], frames[2], run_frames[0]]):
        fz = fr.resize((cw, cw), Image.Resampling.NEAREST)
        ref3.paste(fz, (ci * cw, 0), fz)
    ref3_path = os.path.join(SCRATCH_DIR, "ref_chenming_master_3view.png")
    ref3.save(ref3_path)

    # Build diagnostic master_vs_run_check.png over tile_yard_earth
    earth = Image.open(os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")).convert("RGBA").crop((0, 0, 256, 256))
    tile = earth.resize((cw, cw), Image.Resampling.NEAREST).convert("RGB")
    labels = ["Idle Down", "Idle Right", "Idle Up", "Pilot Run F0", "Sit Down", "Sit Right", "Sit Up"]
    sprites = [frames[0], frames[1], frames[2], run_frames[0], frames[3], frames[4], frames[5]]
    chk = Image.new("RGB", (cw * 4, (cw + 36) * 2), (34, 38, 44))
    cdraw = ImageDraw.Draw(chk)
    for idx, (lbl, sp) in enumerate(zip(labels, sprites)):
        r = idx // 4
        c = idx % 4
        ox = c * cw
        oy = r * (cw + 36)
        chk.paste(tile, (ox, oy + 32))
        sp_z = sp.resize((cw, cw), Image.Resampling.NEAREST)
        chk.paste(sp_z, (ox, oy + 32), sp_z)
        cdraw.rectangle([ox, oy, ox + cw - 1, oy + cw + 35], outline=(80, 86, 98))
        cdraw.text((ox + 14, oy + 8), lbl, fill=(248, 224, 150))
    chk_path = os.path.join(SCRATCH_DIR, "master_vs_run_check.png")
    chk.save(chk_path)
    print("Wrote:", ref3_path, chk_path)


def _mirror_lr(frames: list[Image.Image]) -> list[Image.Image]:
    return [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in frames]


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
        nbrs = np.array([arr[y - 1, x, :3], arr[y + 1, x, :3], arr[y, x - 1, :3], arr[y, x + 1, :3]], dtype=np.float32)
        med = np.median(nbrs, axis=0)
        arr[y, x, 0] = int(round(med[0]))
        arr[y, x, 1] = int(round(med[1]))
        arr[y, x, 2] = int(round(med[2]))
        arr[y, x, 3] = 255
    return Image.fromarray(arr)


def _pack_sheet(rows_of_frames: list[list[Image.Image]], cell_px: int = 256) -> Image.Image:
    n_rows = len(rows_of_frames)
    n_cols = len(rows_of_frames[0])
    sheet = Image.new("RGBA", (n_cols * cell_px, n_rows * cell_px), (0, 0, 0, 0))
    for r, row in enumerate(rows_of_frames):
        for c, fr in enumerate(row):
            up = fr.resize((cell_px, cell_px), Image.Resampling.NEAREST)
            sheet.paste(up, (c * cell_px, r * cell_px), up)
    return sheet


def _save_gif(frames_list: list[Image.Image], out_path: str, fps: int, zoom: int = 5) -> None:
    gif_frames = [f.convert("P", palette=Image.Palette.ADAPTIVE, colors=256) for f in frames_list]
    gif_frames[0].save(
        out_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=int(round(1000.0 / fps)),
        loop=0,
        disposal=2,
    )


def build_all() -> None:
    os.makedirs(PLAYER_OUT_DIR, exist_ok=True)
    os.makedirs(SCRATCH_DIR, exist_ok=True)

    # 1. Master Idle + Sit (ALL 3 directions from unified benchmark raw_a_master_idle_sit -> h=54-55!)
    master_path = _find_latest_artifact("raw_a_master_idle_sit")
    m_frames = _slice_strip(master_path, expected_rows=2, expected_cols=3, expected_art_h=54.5, tag="master")
    m_frames = [_fill_enclosed_pinholes(f) for f in m_frames]
    idle_down, idle_right, idle_up = m_frames[0], m_frames[1], m_frames[2]
    idle_left = idle_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    sit_down, sit_right, sit_up = m_frames[3], m_frames[4], m_frames[5]
    sit_left = sit_right.transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    # 2. Walk 6f (Benchmark-matched ~54-56px height across ALL 4 directions!)
    walk_down = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_walk_down_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, tag="walk_down")]
    walk_right = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_walk_right_bm_6f"), expected_rows=1, expected_cols=6, expected_art_h=57.5, tag="walk_right_bm")]
    walk_left = _mirror_lr(walk_right)
    walk_up = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_walk_up_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, tag="walk_up")]

    # 3. Run 6f (Benchmark-matched ~54-56px height across ALL 4 directions!)
    run_down = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_run_down_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, tag="run_down")]
    run_right = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_run_right_bm_6f"), expected_rows=1, expected_cols=6, expected_art_h=56.5, tag="run_right_bm")]
    run_left = _mirror_lr(run_right)
    run_up = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_run_up_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, tag="run_up")]

    # 4. Till 6f (height_percentile=35.0 so overhead hoe windup doesn't skew native period; keep detached blade CCs within 44px)
    till_down = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_till_down_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, height_percentile=35.0, keep_detached_near_dist=44, tag="till_down")]
    till_right = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_till_right_6f"), expected_rows=1, expected_cols=6, expected_art_h=54.0, height_percentile=35.0, keep_detached_near_dist=44, tag="till_right")]
    till_left = _mirror_lr(till_right)
    till_up = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_till_up_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, height_percentile=35.0, keep_detached_near_dist=44, tag="till_up")]

    # 5. Water 6f (keep_detached_near_dist=44 to retain water droplets)
    water_down = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_water_down_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, keep_detached_near_dist=44, tag="water_down")]
    water_right = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_water_right_6f"), expected_rows=1, expected_cols=6, expected_art_h=54.0, keep_detached_near_dist=44, tag="water_right")]
    water_left = _mirror_lr(water_right)
    water_up = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_water_up_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, keep_detached_near_dist=44, tag="water_up")]

    # 6. Harvest 6f (keep_detached_near_dist=44 so curved sickle blades always stay attached!)
    harvest_down = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_harvest_down_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, keep_detached_near_dist=44, tag="harvest_down")]
    harvest_right = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_harvest_right_6f"), expected_rows=1, expected_cols=6, expected_art_h=53.0, keep_detached_near_dist=44, tag="harvest_right")]
    harvest_left = _mirror_lr(harvest_right)
    harvest_up = [_fill_enclosed_pinholes(f) for f in _slice_strip(_find_latest_artifact("raw_a_harvest_up_6f"), expected_rows=1, expected_cols=6, expected_art_h=52.0, keep_detached_near_dist=44, tag="harvest_up")]

    # Hard check zero empty frames and sit col 0 height >= 190
    all_groups = {
        "idle": [idle_down, idle_left, idle_right, idle_up],
        "sit": [sit_down, sit_left, sit_right, sit_up],
        "walk": walk_down + walk_left + walk_right + walk_up,
        "run": run_down + run_left + run_right + run_up,
        "till": till_down + till_left + till_right + till_up,
        "water": water_down + water_left + water_right + water_up,
        "harvest": harvest_down + harvest_left + harvest_right + harvest_up,
    }
    max_pale = 0
    for gname, glist in all_groups.items():
        for i, fr in enumerate(glist):
            if fr.getbbox() is None:
                raise RuntimeError(f"Empty frame in {gname}[{i}]")
            max_pale = max(max_pale, _count_outer_pale_pixels(fr))
    print(f"Max outer pale fringe pixels across all {sum(len(v) for v in all_groups.values())} frames: {max_pale}")

    # Export all 7 sheets into assets/sprites_2d/player/
    walk_sheet = _pack_sheet([
        [idle_down] + walk_down,
        [idle_left] + walk_left,
        [idle_right] + walk_right,
        [idle_up] + walk_up,
    ])
    walk_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_walk_sheet.png"))

    run_6f_sheet = _pack_sheet([run_down, run_left, run_right, run_up])
    run_6f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_6f_sheet.png"))

    run_4f_sheet = _pack_sheet([
        [run_down[0], run_down[1], run_down[3], run_down[4]],
        [run_left[0], run_left[1], run_left[3], run_left[4]],
        [run_right[0], run_right[1], run_right[3], run_right[4]],
        [run_up[0], run_up[1], run_up[3], run_up[4]],
    ])
    assert run_4f_sheet.size == (1024, 1024)
    run_4f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_sheet.png"))

    sit_sheet = _pack_sheet([[sit_down, sit_left, sit_right, sit_up]])
    sit_arr = np.array(sit_sheet.crop((0, 0, 256, 256)))
    sy_pts = np.where(sit_arr[:, :, 3] > 20)[0]
    sit_span = int(sy_pts.max() - sy_pts.min())
    print(f"player_sit_sheet col 0 PNG height span: {sit_span} px (test requires >= 190)")
    if sit_span < 190:
        raise RuntimeError(f"player_sit_sheet col 0 height {sit_span} < 190!")
    sit_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_sit_sheet.png"))

    _pack_sheet([till_down, till_left, till_right, till_up]).save(os.path.join(PLAYER_OUT_DIR, "player_till_sheet.png"))
    _pack_sheet([water_down, water_left, water_right, water_up]).save(os.path.join(PLAYER_OUT_DIR, "player_water_sheet.png"))
    _pack_sheet([harvest_down, harvest_left, harvest_right, harvest_up]).save(os.path.join(PLAYER_OUT_DIR, "player_harvest_sheet.png"))

    # Visual QA artifacts
    earth = Image.open(os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")).convert("RGBA").crop((0, 0, 256, 256))
    soil_dry = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/soil_tilled.png")).convert("RGBA")
    crop_tom = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/crop_mature_tomato.png")).convert("RGBA")

    # 1. m1b_ab_idle_vs_run_fixed.png
    zoom_ab = 6
    cw_ab = 64 * zoom_ab
    m1_old_idle = Image.open(os.path.join(ART_DIR, "pilot_ab_clarity_comparison.png")).crop((0, 44, 432, 476)).resize((cw_ab, cw_ab), Image.Resampling.NEAREST)
    tile_ab = earth.resize((cw_ab, cw_ab), Image.Resampling.NEAREST).convert("RGB")
    ab = Image.new("RGB", (cw_ab * 3, cw_ab + 44), (34, 38, 44))
    ad = ImageDraw.Draw(ab)
    ab_cols = [
        ("1. Old M1 Idle (BILINEAR)", m1_old_idle, False),
        ("2. New Scheme A+ Idle Right", idle_right, True),
        ("3. Approved Scheme A+ Run F0", run_right[0], True),
    ]
    for ci, (lbl, sp, comp) in enumerate(ab_cols):
        ox = ci * cw_ab
        if comp:
            ab.paste(tile_ab, (ox, 40))
            sz = sp.resize((cw_ab, cw_ab), Image.Resampling.NEAREST)
            ab.paste(sz, (ox, 40), sz)
        else:
            ab.paste(sp, (ox, 40))
        ad.rectangle([ox, 0, ox + cw_ab - 1, cw_ab + 43], outline=(80, 86, 98))
        ad.text((ox + 16, 12), lbl, fill=(248, 224, 150))
    ab.save(os.path.join(ART_DIR, "m1b_ab_idle_vs_run_fixed.png"))

    # 2. Animated 4-dir Walk & Run GIFs (2x2 grid at 5x zoom)
    z_g = 5
    cz = 64 * z_g
    tile_g = earth.resize((cz, cz), Image.Resampling.NEAREST).convert("RGB")
    for anim_name, d_seq, r_seq, l_seq, u_seq, fps in [
        ("m1b_anim_walk_4dir.gif", walk_down, walk_right, walk_left, walk_up, 8.5),
        ("m1b_anim_run_4dir.gif", run_down, run_right, run_left, run_up, 11.0),
    ]:
        gframes: list[Image.Image] = []
        for fi in range(6):
            can = Image.new("RGB", (cz * 2, cz * 2), (34, 38, 44))
            dr = ImageDraw.Draw(can)
            quads = [("DOWN", d_seq[fi], 0, 0), ("RIGHT", r_seq[fi], 1, 0), ("LEFT", l_seq[fi], 0, 1), ("UP", u_seq[fi], 1, 1)]
            for q_lbl, fr, qc, qr in quads:
                ox, oy = qc * cz, qr * cz
                can.paste(tile_g, (ox, oy))
                fz = fr.resize((cz, cz), Image.Resampling.NEAREST)
                can.paste(fz, (ox, oy), fz)
                dr.rectangle([ox, oy, ox + cz - 1, oy + cz - 1], outline=(76, 82, 94))
                dr.text((ox + 10, oy + 8), q_lbl, fill=(252, 236, 178))
            gframes.append(can)
        _save_gif(gframes, os.path.join(ART_DIR, anim_name), fps=int(round(fps)))

    # 3. Animated Farming 3-action GIF (Till / Water / Harvest side-by-side over tilled soil)
    bg_farm_cell = Image.new("RGB", (cz + 72, cz + 44), (34, 38, 44))
    tile_farm = earth.resize((cz + 72, cz + 44), Image.Resampling.NEAREST).convert("RGB")
    soil_z = soil_dry.resize((44 * z_g, 42 * z_g), Image.Resampling.NEAREST)
    crop_z = crop_tom.resize((38 * z_g, 38 * z_g), Image.Resampling.NEAREST)
    farm_gif: list[Image.Image] = []
    for fi in range(6):
        can = Image.new("RGB", ((cz + 72) * 3, cz + 44), (34, 38, 44))
        dr = ImageDraw.Draw(can)
        for ci, (lbl, seq, has_crop) in enumerate([("TILL (Hoe)", till_right, False), ("WATER (Can)", water_right, False), ("HARVEST (Sickle)", harvest_right, True)]):
            ox = ci * (cz + 72)
            can.paste(tile_farm, (ox, 0))
            sx = ox + (cz + 72) // 2 + 10 * z_g - soil_z.width // 2
            sy = (cz + 44) - 10 * z_g - soil_z.height
            can.paste(soil_z, (sx, sy), soil_z)
            if has_crop:
                can.paste(crop_z, (sx + 10, sy - 42), crop_z)
            fz = seq[fi].resize((cz, cz), Image.Resampling.NEAREST)
            can.paste(fz, (ox + 10, 26), fz)
            dr.rectangle([ox, 0, ox + cz + 71, cz + 43], outline=(76, 82, 94))
            dr.text((ox + 14, 10), lbl, fill=(252, 236, 178))
        farm_gif.append(can)
    _save_gif(farm_gif, os.path.join(ART_DIR, "m1b_anim_farming_right.gif"), fps=8)

    # 4. Compact Contact Sheet of All Actions (4x zoom)
    zc = 4
    czc = 64 * zc
    tile_c = earth.resize((czc, czc), Image.Resampling.NEAREST).convert("RGB")
    rows_contact = [
        ("Idle / Sit", [idle_down, idle_right, idle_up, sit_down, sit_right, sit_up]),
        ("Walk (R 6f)", walk_right),
        ("Run (R 6f)", run_right),
        ("Till (R 6f)", till_right),
        ("Water (R 6f)", water_right),
        ("Harvest (R 6f)", harvest_right),
    ]
    lw = 176
    cs = Image.new("RGB", (lw + czc * 6, czc * len(rows_contact)), (30, 34, 40))
    csd = ImageDraw.Draw(cs)
    for ri, (r_lbl, r_frames) in enumerate(rows_contact):
        oy = ri * czc
        csd.rectangle([0, oy, lw - 1, oy + czc - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        csd.text((16, oy + czc // 2 - 8), r_lbl, fill=(248, 224, 150))
        for ci, fr in enumerate(r_frames):
            ox = lw + ci * czc
            cs.paste(tile_c, (ox, oy))
            fz = fr.resize((czc, czc), Image.Resampling.NEAREST)
            cs.paste(fz, (ox, oy), fz)
            csd.rectangle([ox, oy, ox + czc - 1, oy + czc - 1], outline=(72, 78, 90))
    cs.save(os.path.join(ART_DIR, "m1b_contact_all_actions.png"))

    # Onion-skin diagnostics for key strips
    render_onionskin_strip(walk_right, foot_y=60, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_walk_right.png"))
    render_onionskin_strip(till_right, foot_y=60, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_till_right.png"))
    render_onionskin_strip(water_right, foot_y=60, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_water_right.png"))
    render_onionskin_strip(harvest_right, foot_y=60, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_harvest_right.png"))

    # 4-dir walk vs approved run F0 proportion check collage (6x zoom)
    zv = 6
    czv = 64 * zv
    tile_v = earth.resize((czv, czv), Image.Resampling.NEAREST).convert("RGB")
    v_cols = [
        ("Walk Down F0", walk_down[0]),
        ("Walk Right F0", walk_right[0]),
        ("Walk Left F0", walk_left[0]),
        ("Walk Up F0", walk_up[0]),
        ("Approved Run R F0", run_right[0]),
    ]
    chk_w = Image.new("RGB", (czv * len(v_cols), czv + 40), (34, 38, 44))
    chkd = ImageDraw.Draw(chk_w)
    for ci, (lbl, sp) in enumerate(v_cols):
        ox = ci * czv
        chk_w.paste(tile_v, (ox, 36))
        sz = sp.resize((czv, czv), Image.Resampling.NEAREST)
        chk_w.paste(sz, (ox, 36), sz)
        chkd.rectangle([ox, 0, ox + czv - 1, czv + 39], outline=(80, 86, 98))
        chkd.text((ox + 14, 10), lbl, fill=(248, 224, 150))
    chk_w.save(os.path.join(SCRATCH_DIR, "walk_4dir_vs_run_check.png"))

    # Left/Right Idle vs Walk vs Run head/foot height alignment collage
    lr_cols = [
        ("Idle Left", idle_left),
        ("Walk Left F1", walk_left[0]),
        ("Walk Left F4", walk_left[3]),
        ("Idle Right", idle_right),
        ("Walk Right F1", walk_right[0]),
        ("Walk Right F4", walk_right[3]),
        ("Run Right F0", run_right[0]),
    ]
    chk_lr = Image.new("RGB", (czv * len(lr_cols), czv + 40), (34, 38, 44))
    chklr_d = ImageDraw.Draw(chk_lr)
    for ci, (lbl, sp) in enumerate(lr_cols):
        ox = ci * czv
        chk_lr.paste(tile_v, (ox, 36))
        sz = sp.resize((czv, czv), Image.Resampling.NEAREST)
        chk_lr.paste(sz, (ox, 36), sz)
        chklr_d.rectangle([ox, 0, ox + czv - 1, czv + 39], outline=(80, 86, 98))
        chklr_d.text((ox + 12, 10), lbl, fill=(248, 224, 150))
    chklr_d.line([(0, 36 + 6 * zv), (czv * len(lr_cols), 36 + 6 * zv)], fill=(70, 230, 220))
    chklr_d.line([(0, 36 + 60 * zv), (czv * len(lr_cols), 36 + 60 * zv)], fill=(70, 230, 220))
    chk_lr.save(os.path.join(ART_DIR, "m1b_idle_vs_walk_lr_check.png"))

    # 3x4 Master 4-Direction Proportion Alignment Grid (Down | Left | Right | Up x Idle | Walk F1 | Run F1)
    zm = 5
    czm = 64 * zm
    tile_m = earth.resize((czm, czm), Image.Resampling.NEAREST).convert("RGB")
    grid_rows = [
        ("IDLE", [idle_down, idle_left, idle_right, idle_up]),
        ("WALK (F1)", [walk_down[0], walk_left[0], walk_right[0], walk_up[0]]),
        ("RUN (F1)", [run_down[0], run_left[0], run_right[0], run_up[0]]),
    ]
    col_names_4 = ["DOWN", "LEFT", "RIGHT", "UP"]
    lw_m = 132
    mgrid = Image.new("RGB", (lw_m + czm * 4, 34 + czm * 3), (30, 34, 40))
    mdraw = ImageDraw.Draw(mgrid)
    for ci, cname in enumerate(col_names_4):
        ox = lw_m + ci * czm
        mdraw.rectangle([ox, 0, ox + czm - 1, 33], fill=(34, 38, 46), outline=(72, 78, 90))
        mdraw.text((ox + czm // 2 - 20, 10), cname, fill=(248, 224, 150))
    for ri, (rlbl, seq4) in enumerate(grid_rows):
        oy = 34 + ri * czm
        mdraw.rectangle([0, oy, lw_m - 1, oy + czm - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        mdraw.text((16, oy + czm // 2 - 8), rlbl, fill=(248, 224, 150))
        for ci, sp in enumerate(seq4):
            ox = lw_m + ci * czm
            mgrid.paste(tile_m, (ox, oy))
            sz = sp.resize((czm, czm), Image.Resampling.NEAREST)
            mgrid.paste(sz, (ox, oy), sz)
            mdraw.rectangle([ox, oy, ox + czm - 1, oy + czm - 1], outline=(72, 78, 90))
        for ry_art in (6, 26, 40, 60):
            mdraw.line([(lw_m, oy + ry_art * zm), (lw_m + czm * 4 - 1, oy + ry_art * zm)], fill=(70, 230, 220))
    mgrid.save(os.path.join(ART_DIR, "m1b_4dir_master_alignment.png"))

    # Landmark gate summary across all 4 directions
    print("\n=== 4-Direction Benchmark Landmark Check ===")
    for nm, fr in [
        ("idle_down", idle_down), ("idle_left", idle_left), ("idle_right", idle_right), ("idle_up", idle_up),
        ("walk_down_f0", walk_down[0]), ("walk_left_f0", walk_left[0]), ("walk_right_f0", walk_right[0]), ("walk_up_f0", walk_up[0]),
        ("walk_right_f1", walk_right[1]), ("run_down_f0", run_down[0]), ("run_left_f0", run_left[0]), ("run_right_f0", run_right[0]),
        ("run_right_f1", run_right[1]), ("run_up_f0", run_up[0]),
    ]:
        ys, xs = np.where(np.array(fr)[:, :, 3] > 0)
        h_val = int(ys.max() - ys.min() + 1)
        assert 52 <= h_val <= 58, f"{nm} height {h_val} out of benchmark range [52, 58]"
        print(f"  {nm:14s}: h={h_val:2d} (y={int(ys.min()):2d}..{int(ys.max()):2d})")
    print("Exported all 7 player sheets & QA showcase visuals cleanly!")


def main() -> None:
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--prep", action="store_true")
    group.add_argument("--check-master", action="store_true")
    group.add_argument("--build", action="store_true")
    args = parser.parse_args()
    if args.prep:
        generate_prep_assets()
    elif args.check_master:
        check_master()
    else:
        build_all()


if __name__ == "__main__":
    main()
