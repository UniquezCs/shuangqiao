#!/usr/bin/env python3
"""
Scheme A+ v2 Protagonist (Chen Ming) Unified-Scale Animation Pipeline:
- `--v2-prep`: Draws clean 256px-cell pose guides (locked TARGET_ART_H=54.0, foot_y=240, waist_y=160,
  chin_y=104, head_top_y=24, head_w=88 across Front/Back/Side) into artifacts scratch/.
- `--v2-check-master`: Slices raw_v2_master_idle_sit, enforces strict Master height/head/area
  parity across Down/Right/Up + Sit span >= 196px, builds scratch/ref_v2_master_3view.png &
  scratch/v2_master_check.png.
- `--v2-check-locomotion`: Slices Master + Walk/Run (Down/Right/Up -> mirrors Left) at unified
  TARGET_ART_H=54.0, enforces strip proportion audit, exports 4-dir alignment & Walk/Run GIFs.
- `--v2-build`: Slices all 16 strips (Master + Walk + Run + Till + Water + Harvest) at unified
  TARGET_ART_H=54.0, audits every strip, exports all 7 PNG sheets to assets/sprites_2d/player/
  and all QA comparison sheets/GIFs to artifacts dir.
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

TARGET_ART_H = 55.0
CELL_PX = 256
CANVAS_ART = 64
FOOT_ART_Y = 60

# Locked canonical landmarks inside a 256x256 guide cell (4x of 64x64 art px)
G_HEAD_TOP_Y = 24.0   # 6 art px
G_CHIN_Y = 104.0      # 26 art px (head_h = 80px = 20 art px)
G_WAIST_Y = 160.0     # 40 art px (torso_h = 56px = 14 art px)
G_FOOT_Y = 240.0      # 60 art px (legs_h = 80px = 20 art px)
G_HEAD_RX = 44.0      # head_w = 88px = 22 art px across Down / Right / Up
G_HEAD_RY = 40.0
G_TORSO_FB_W = 68.0   # trim open-collar work jacket (~23px with arms)
G_TORSO_SIDE_W = 48.0 # lean-sturdy side torso matching approved v3 turnaround (~15px)

V3_MASTER_SHEET = os.path.join(ART_DIR, "ref_chenming_palette12_v3_1796299514385.jpg")

# Global 32-Color Protagonist Palette: 24 Core Character + 8 Farming Tool/Prop/Water slots
PALETTE_24: list[str] = [
    "#040406", "#14151B", "#202328", "#32353C", "#444B56", "#F2ECE4",
    "#2C1610", "#5C382C", "#88513D", "#B07C63", "#C68964", "#DA9F6C",
    "#E9AD76", "#222A3E", "#2D3B55", "#3F5064", "#54667B", "#586675",
    "#727F8B", "#5E5B56", "#877F6D", "#333338", "#4B4B4D", "#62656A",
]
PALETTE_TOOLS_8: list[str] = [
    "#664024", "#946036", "#626C78", "#949EA8",
    "#7E8C99", "#B4C0CC", "#2CA6DC", "#6BE0FF",
]
PALETTE_32: list[str] = PALETTE_24 + PALETTE_TOOLS_8

BG_CREAM = (255, 248, 234)
C_BACK_LEG = (46, 52, 64)
C_FRONT_LEG = (124, 132, 146)
C_SHOE = (24, 26, 30)
C_BACK_ARM = (28, 42, 72)
C_FRONT_ARM = (108, 152, 214)
C_TORSO = (54, 86, 140)
C_LIMB_OUTLINE = (20, 24, 34)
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
    seal_missing_outline,
    snap_to_palette,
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


def _draw_v2_mannequin_side(
    draw: ImageDraw.ImageDraw,
    cx: float,
    foot_y: float,
    bob_px: float,
    lean: float,
    back_hip_ang: float,
    back_knee_bend: float,
    front_hip_ang: float,
    front_knee_bend: float,
    back_arm_ang: float,
    front_arm_ang: float,
    head_tilt: float = 0.0,
    torso_dip_px: float = 0.0,
    elbow_bend: float = 0.22,
) -> tuple[tuple[float, float], tuple[float, float]]:
    """
    Unified 256px-cell right-facing mannequin strictly locked to:
    head_top=foot_y-216 (6 art px), chin=foot_y-136 (26), waist=foot_y-80 (40), foot=foot_y (60),
    head_w=88px (22 art px), torso_w=64px (16 art px).
    """
    hip = (cx - 2.0 + lean * 8.0, foot_y - 80.0 - bob_px + torso_dip_px)
    shoulder = (hip[0] + 4.0 + lean * 18.0, hip[1] - 48.0 + torso_dip_px * 0.25)
    head_c = (shoulder[0] + 4.0 + head_tilt * 6.0, shoulder[1] - 48.0)
    thigh, shin = 36.0, 36.0

    def _leg(hip_pt: tuple[float, float], hip_a: float, knee_b: float, col: tuple[int, int, int]) -> None:
        kx = hip_pt[0] + np.sin(hip_a) * thigh
        ky = hip_pt[1] + np.cos(hip_a) * thigh
        fx = kx + np.sin(hip_a - knee_b) * shin
        fy = ky + np.cos(hip_a - knee_b) * shin
        _draw_thick_seg(draw, hip_pt, (kx, ky), 28, C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (kx, ky), (fx, fy), 24, C_LIMB_OUTLINE)
        draw.ellipse([fx - 15, fy - 8, fx + 22, fy + 10], fill=C_LIMB_OUTLINE)
        _draw_thick_seg(draw, hip_pt, (kx, ky), 24, col)
        _draw_thick_seg(draw, (kx, ky), (fx, fy), 20, col)
        draw.ellipse([fx - 13, fy - 6, fx + 20, fy + 8], fill=C_SHOE)

    def _arm(sh_pt: tuple[float, float], arm_a: float, col: tuple[int, int, int]) -> tuple[float, float]:
        eff_bend = elbow_bend + 0.14 * max(0.0, arm_a)
        ux = sh_pt[0] + np.sin(arm_a) * 28.0
        uy = sh_pt[1] + np.cos(arm_a) * 28.0
        hx = ux + np.sin(arm_a + eff_bend) * 24.0
        hy = uy + np.cos(arm_a + eff_bend) * 24.0
        _draw_thick_seg(draw, sh_pt, (ux, uy), 22, C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (ux, uy), (hx, hy), 19, C_LIMB_OUTLINE)
        draw.ellipse([hx - 10, hy - 10, hx + 10, hy + 10], fill=C_LIMB_OUTLINE)
        _draw_thick_seg(draw, sh_pt, (ux, uy), 18, col)
        _draw_thick_seg(draw, (ux, uy), (hx, hy), 15, col)
        draw.ellipse([hx - 8, hy - 8, hx + 8, hy + 8], fill=C_SKIN)
        return (hx, hy)

    _leg((hip[0] + 4.0, hip[1]), back_hip_ang, back_knee_bend, C_BACK_LEG)
    bh = _arm((shoulder[0] + 6.0, shoulder[1] + 8.0), back_arm_ang, C_BACK_ARM)
    _draw_thick_seg(draw, hip, shoulder, int(G_TORSO_SIDE_W), C_TORSO)
    _leg((hip[0] - 4.0, hip[1]), front_hip_ang, front_knee_bend, C_FRONT_LEG)

    # Sturdy rounded-blocky side head (exact same 88x80 bounds as front/back!)
    draw.ellipse(
        [head_c[0] - G_HEAD_RX, head_c[1] - G_HEAD_RY, head_c[0] + G_HEAD_RX, head_c[1] + G_HEAD_RY],
        fill=C_SKIN,
    )
    draw.pieslice(
        [head_c[0] - G_HEAD_RX - 2, head_c[1] - G_HEAD_RY - 2, head_c[0] + G_HEAD_RX + 2, head_c[1] + 22],
        start=150,
        end=20,
        fill=C_HAIR,
    )
    # Single subtle eye cue on front side of face
    draw.ellipse([head_c[0] + 18, head_c[1] - 4, head_c[0] + 26, head_c[1] + 4], fill=C_HAIR)
    fh = _arm((shoulder[0] - 4.0, shoulder[1] + 8.0), front_arm_ang, C_FRONT_ARM)
    return bh, fh


def _draw_v2_mannequin_fb(
    draw: ImageDraw.ImageDraw,
    cx: float,
    foot_y: float,
    facing: str,  # "down" or "up"
    bob_px: float,
    l_leg_lift_px: float,
    r_leg_lift_px: float,
    l_arm_swing_px: float,
    r_arm_swing_px: float,
    torso_dip_px: float = 0.0,
    l_arm_spread_px: float = 0.0,
    r_arm_spread_px: float = 0.0,
    before_body_cb=None,
) -> tuple[tuple[float, float], tuple[float, float]]:
    """Unified 256px-cell front/back mannequin with exact same vertical bands & 88px head width."""
    hip_y = foot_y - 80.0 - bob_px + torso_dip_px
    sh_y = hip_y - 48.0 + torso_dip_px * 0.25
    head_c_y = sh_y - 48.0

    sh_dx = 34.0
    hip_dx = 18.0

    pre_lh = (cx - sh_dx + (-6.0 - l_arm_spread_px), sh_y + 54.0 - l_arm_swing_px)
    pre_rh = (cx + sh_dx + (6.0 + r_arm_spread_px), sh_y + 54.0 - r_arm_swing_px)
    if before_body_cb is not None:
        before_body_cb(pre_lh, pre_rh)

    def _fb_leg(lx: float, lift: float, col: tuple[int, int, int]) -> None:
        fy = foot_y - 8.0 - lift
        knee_y = 0.5 * (hip_y + fy) - lift * 0.25
        kx = lx + (-1.0 if lx < cx else 1.0) * min(5.0, lift * 0.25)
        _draw_thick_seg(draw, (lx, hip_y), (kx, knee_y), 26, C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (kx, knee_y), (lx, fy), 23, C_LIMB_OUTLINE)
        draw.ellipse([lx - 13, fy - 8, lx + 13, fy + 10], fill=C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (lx, hip_y), (kx, knee_y), 22, col)
        _draw_thick_seg(draw, (kx, knee_y), (lx, fy), 19, col)
        draw.ellipse([lx - 11, fy - 6, lx + 11, fy + 8], fill=C_SHOE)

    def _fb_arm(sx: float, swing_y: float, spread_x: float, col: tuple[int, int, int]) -> tuple[float, float]:
        hx = sx + spread_x
        hy = sh_y + 54.0 - swing_y
        ex = 0.5 * (sx + hx) + (4.0 if sx > cx else -4.0)
        ey = 0.5 * (sh_y + hy)
        _draw_thick_seg(draw, (sx, sh_y + 6.0), (ex, ey), 21, C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (ex, ey), (hx, hy), 19, C_LIMB_OUTLINE)
        draw.ellipse([hx - 10, hy - 10, hx + 10, hy + 10], fill=C_LIMB_OUTLINE)
        _draw_thick_seg(draw, (sx, sh_y + 6.0), (ex, ey), 17, col)
        _draw_thick_seg(draw, (ex, ey), (hx, hy), 15, col)
        draw.ellipse([hx - 8, hy - 8, hx + 8, hy + 8], fill=C_SKIN)
        return (hx, hy)

    l_col = C_BACK_LEG if l_leg_lift_px > r_leg_lift_px + 2.0 else C_FRONT_LEG
    r_col = C_BACK_LEG if r_leg_lift_px > l_leg_lift_px + 2.0 else C_FRONT_LEG
    _fb_leg(cx - hip_dx, l_leg_lift_px, l_col)
    _fb_leg(cx + hip_dx, r_leg_lift_px, r_col)

    _draw_thick_seg(draw, (cx - 14.0, sh_y + 2.0), (cx + 14.0, sh_y + 2.0), 34, C_TORSO)
    _draw_thick_seg(draw, (cx, sh_y + 4.0), (cx, hip_y), int(G_TORSO_FB_W), C_TORSO)

    lh = _fb_arm(cx - sh_dx, l_arm_swing_px, -6.0 - l_arm_spread_px, C_FRONT_ARM)
    rh = _fb_arm(cx + sh_dx, r_arm_swing_px, 6.0 + r_arm_spread_px, C_FRONT_ARM if facing == "down" else C_BACK_ARM)

    draw.ellipse(
        [cx - G_HEAD_RX, head_c_y - G_HEAD_RY, cx + G_HEAD_RX, head_c_y + G_HEAD_RY],
        fill=C_SKIN,
    )
    if facing == "up":
        draw.ellipse(
            [cx - G_HEAD_RX - 2, head_c_y - G_HEAD_RY - 2, cx + G_HEAD_RX + 2, head_c_y + G_HEAD_RY - 4],
            fill=C_HAIR,
        )
        draw.rectangle([cx - 12, head_c_y + G_HEAD_RY - 8, cx + 12, head_c_y + G_HEAD_RY + 6], fill=C_SKIN)
    else:
        draw.pieslice(
            [cx - G_HEAD_RX - 2, head_c_y - G_HEAD_RY - 2, cx + G_HEAD_RX + 2, head_c_y + 18],
            start=175,
            end=5,
            fill=C_HAIR,
        )
        draw.ellipse([cx - 18, head_c_y + 2, cx - 10, head_c_y + 10], fill=C_HAIR)
        draw.ellipse([cx + 10, head_c_y + 2, cx + 18, head_c_y + 10], fill=C_HAIR)
    return lh, rh


def _draw_hoe(draw: ImageDraw.ImageDraw, hand_a: tuple[float, float], hand_b: tuple[float, float], vx: float, vy: float) -> None:
    mid = (0.5 * (hand_a[0] + hand_b[0]), 0.5 * (hand_a[1] + hand_b[1]))
    tail = (mid[0] - vx * 0.20, mid[1] - vy * 0.20)
    tip = (mid[0] + vx, mid[1] + vy)
    draw.line([tail, tip], fill=C_WOOD, width=8)
    ang = np.arctan2(vy, vx) + np.pi * 0.5
    bx = tip[0] + np.cos(ang) * 20.0
    by = tip[1] + np.sin(ang) * 20.0
    draw.line([tip, (bx, by)], fill=C_IRON, width=10)


def _draw_watering_can(draw: ImageDraw.ImageDraw, hand_pt: tuple[float, float], dir_x: float, tilt: float, pouring: bool) -> None:
    cx = hand_pt[0] + dir_x * 16.0
    cy = hand_pt[1] + 8.0
    draw.rectangle([cx - 14, cy - 12, cx + 14, cy + 12], fill=C_TIN, outline=C_TIN_DARK, width=3)
    draw.arc([cx - 12, cy - 24, cx + 10, cy - 2], start=180, end=360, fill=C_TIN_DARK, width=4)
    sx0 = cx + (14.0 if dir_x >= 0 else 4.0)
    sy0 = cy + tilt * 6.0
    sx1 = sx0 + (24.0 if dir_x >= 0 else 8.0)
    sy1 = sy0 - 10.0 + tilt * 18.0
    draw.line([(sx0, sy0), (sx1, sy1)], fill=C_TIN_DARK, width=6)
    draw.ellipse([sx1 - 5, sy1 - 5, sx1 + 5, sy1 + 5], fill=C_TIN)
    if pouring:
        for k in range(4):
            wx = sx1 + (4 + k * 5) * (1.0 if dir_x >= 0 else 0.3)
            wy = sy1 + 6 + k * 9
            draw.ellipse([wx - 3, wy - 3, wx + 3, wy + 5], fill=C_WATER)


def _draw_sickle(draw: ImageDraw.ImageDraw, hand_pt: tuple[float, float], angle_deg: float, radius: float = 26.0) -> None:
    ang = np.deg2rad(angle_deg)
    hx = hand_pt[0] + np.cos(ang) * 16.0
    hy = hand_pt[1] + np.sin(ang) * 16.0
    draw.line([hand_pt, (hx, hy)], fill=C_WOOD, width=7)
    pts = []
    for t in np.linspace(-0.2, 1.8, 8):
        a = ang + t
        pts.append((hx + np.cos(a) * radius * 0.65, hy + np.sin(a) * radius * 0.65))
    draw.line(pts, fill=C_IRON, width=8)


def _new_cell_strip(cols: int = 6, rows: int = 1) -> tuple[Image.Image, ImageDraw.ImageDraw]:
    im = Image.new("RGB", (cols * CELL_PX, rows * CELL_PX), BG_CREAM)
    return im, ImageDraw.Draw(im)


def generate_v2_prep_assets() -> None:
    os.makedirs(SCRATCH_DIR, exist_ok=True)

    # 1. Master Idle + Sit guide (768x512 = 3x2 grid of 256x256 cells)
    m_img, m_draw = _new_cell_strip(cols=3, rows=2)
    # Row 0: Standing Idle (foot_y=240, head_top=24 -> 216px = 54 art px across ALL 3 views!)
    _draw_v2_mannequin_fb(m_draw, 0 * CELL_PX + 128.0, G_FOOT_Y, "down", 0.0, 0.0, 0.0, 0.0, 0.0)
    _draw_v2_mannequin_side(m_draw, 1 * CELL_PX + 128.0, G_FOOT_Y, 0.0, 0.05, -0.04, 0.04, 0.05, 0.04, -0.06, 0.06)
    _draw_v2_mannequin_fb(m_draw, 2 * CELL_PX + 128.0, G_FOOT_Y, "up", 0.0, 0.0, 0.0, 0.0, 0.0)

    # Row 1: Sit on rural wooden stool (y_offset=256, foot_y=496, torso_dip=14px -> ~202px = 50.5 art px -> >= 200 PNG px >= 190!)
    row1_foot = CELL_PX + G_FOOT_Y
    stool_top = CELL_PX + 178.0
    for ci, fdir in enumerate(["down", "right", "up"]):
        sx = ci * CELL_PX + 128.0
        if fdir == "right":
            m_draw.rectangle([sx - 30, stool_top, sx + 18, stool_top + 12], fill=C_STOOL, outline=C_STOOL_DARK, width=2)
            m_draw.rectangle([sx - 26, stool_top + 12, sx - 16, row1_foot - 4], fill=C_STOOL_DARK)
            m_draw.rectangle([sx + 6, stool_top + 12, sx + 16, row1_foot - 4], fill=C_STOOL_DARK)
            _draw_v2_mannequin_side(
                m_draw, sx + 2.0, row1_foot, 0.0, 0.08, 0.88, 0.90, 0.96, 0.96, 0.28, 0.36, torso_dip_px=14.0
            )
        else:
            m_draw.rectangle([sx - 30, stool_top, sx + 30, stool_top + 12], fill=C_STOOL, outline=C_STOOL_DARK, width=2)
            m_draw.rectangle([sx - 26, stool_top + 12, sx - 16, row1_foot - 4], fill=C_STOOL_DARK)
            m_draw.rectangle([sx + 16, stool_top + 12, sx + 26, row1_foot - 4], fill=C_STOOL_DARK)
            _draw_v2_mannequin_fb(
                m_draw, sx, row1_foot, fdir, 0.0, 6.0, 6.0, 2.0, 2.0, torso_dip_px=14.0
            )
    m_img.save(os.path.join(SCRATCH_DIR, "guide_v2_master_idle_sit.png"))

    # 2. WALK (6f horizontal strips, 1536x256)
    walk_side_poses = [
        (0.0, 0.06, -0.32, 0.10, 0.36, 0.08, 0.26, -0.24),
        (-2.0, 0.07, -0.12, 0.24, 0.14, 0.18, 0.10, -0.08),
        (3.0, 0.06, 0.14, 0.34, -0.18, 0.06, -0.14, 0.16),
        (0.0, 0.06, 0.36, 0.08, -0.32, 0.10, -0.24, 0.26),
        (-2.0, 0.07, 0.14, 0.18, -0.12, 0.24, -0.08, 0.10),
        (3.0, 0.06, -0.18, 0.06, 0.14, 0.34, 0.16, -0.14),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, p in enumerate(walk_side_poses):
        _draw_v2_mannequin_side(d, i * CELL_PX + 128.0, G_FOOT_Y, *p)
    im.save(os.path.join(SCRATCH_DIR, "guide_v2_walk_right_6f.png"))

    walk_fb_poses = [
        (0.0, 14.0, 0.0, -8.0, 8.0),
        (-2.0, 6.0, 0.0, -3.0, 3.0),
        (3.0, 0.0, 0.0, 0.0, 0.0),
        (0.0, 0.0, 14.0, 8.0, -8.0),
        (-2.0, 0.0, 6.0, 3.0, -3.0),
        (3.0, 0.0, 0.0, 0.0, 0.0),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, p in enumerate(walk_fb_poses):
            _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *p)
        im.save(os.path.join(SCRATCH_DIR, f"guide_v2_walk_{fdir}_6f.png"))

    # 3. RUN (6f horizontal strips, 1536x256)
    run_side_poses = [
        (0.0, 0.18, -0.56, 0.32, 0.68, 0.22, 0.56, -0.52),
        (-4.0, 0.20, -0.22, 0.70, 0.26, 0.48, 0.22, -0.20),
        (6.0, 0.18, 0.34, 0.80, -0.44, 0.20, -0.34, 0.38),
        (0.0, 0.18, 0.68, 0.22, -0.56, 0.32, -0.52, 0.56),
        (-4.0, 0.20, 0.26, 0.48, -0.22, 0.70, -0.20, 0.22),
        (6.0, 0.18, -0.44, 0.20, 0.34, 0.80, 0.38, -0.34),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, p in enumerate(run_side_poses):
        _draw_v2_mannequin_side(d, i * CELL_PX + 128.0, G_FOOT_Y, *p)
    im.save(os.path.join(SCRATCH_DIR, "guide_v2_run_right_6f.png"))

    run_fb_poses = [
        (0.0, 24.0, 0.0, -14.0, 16.0),
        (-4.0, 12.0, 4.0, -6.0, 7.0),
        (6.0, 4.0, 14.0, 7.0, -6.0),
        (0.0, 0.0, 24.0, 16.0, -14.0),
        (-4.0, 4.0, 12.0, 7.0, -6.0),
        (6.0, 14.0, 4.0, -6.0, 7.0),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, p in enumerate(run_fb_poses):
            _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *p, l_arm_spread_px=5.0, r_arm_spread_px=5.0)
        im.save(os.path.join(SCRATCH_DIR, f"guide_v2_run_{fdir}_6f.png"))

    # 4. TILL (6f horizontal strips, 1536x256, windup controlled so hoe stays cleanly inside cell y>=12)
    till_side = [
        (0.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.48, 0.34, 0.0, 0.0, (44.0, 24.0)),
        (2.0, -0.02, -0.16, 0.14, 0.20, 0.18, 2.00, 1.84, -0.15, 0.0, (-22.0, -24.0)),
        (0.0, 0.22, -0.22, 0.18, 0.28, 0.24, 1.32, 1.22, 0.18, 6.0, (58.0, -6.0)),
        (-2.0, 0.36, -0.26, 0.22, 0.32, 0.34, 0.60, 0.48, 0.30, 14.0, (48.0, 52.0)),
        (0.0, 0.26, -0.22, 0.18, 0.26, 0.26, 0.32, 0.22, 0.20, 8.0, (34.0, 46.0)),
        (0.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.46, 0.34, 0.04, 0.0, (40.0, 28.0)),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, tp in enumerate(till_side):
        bh, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *tp[:10])
        _draw_hoe(d, bh, fh, tp[10][0], tp[10][1])
    im.save(os.path.join(SCRATCH_DIR, "guide_v2_till_right_6f.png"))

    till_fb = [
        (0.0, 0.0, 0.0, 8.0, 6.0, 0.0, (34.0, 26.0)),
        (2.0, 2.0, 2.0, 24.0, 22.0, 0.0, (12.0, -24.0)),
        (0.0, 4.0, 0.0, 12.0, 10.0, 6.0, (40.0, 12.0)),
        (-2.0, 4.0, 2.0, -4.0, -4.0, 14.0, (26.0, 52.0)),
        (0.0, 2.0, 2.0, 4.0, 4.0, 8.0, (20.0, 44.0)),
        (0.0, 0.0, 0.0, 8.0, 6.0, 0.0, (30.0, 28.0)),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, tp in enumerate(till_fb):
            lh, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *tp[:6])
            _draw_hoe(d, lh, rh, tp[6][0], tp[6][1])
        im.save(os.path.join(SCRATCH_DIR, f"guide_v2_till_{fdir}_6f.png"))

    # 5. WATER (6f horizontal strips, 1536x256)
    water_side = [
        (0.0, 0.06, -0.12, 0.10, 0.16, 0.12, 0.45, 0.35, 0.0, 0.0, -0.2, False),
        (1.0, 0.12, -0.14, 0.12, 0.18, 0.14, 0.65, 0.55, 0.10, 2.0, 0.1, False),
        (0.0, 0.22, -0.16, 0.14, 0.20, 0.18, 0.85, 0.72, 0.20, 6.0, 0.65, True),
        (0.0, 0.24, -0.16, 0.14, 0.20, 0.18, 0.82, 0.70, 0.20, 6.0, 0.75, True),
        (1.0, 0.16, -0.14, 0.12, 0.18, 0.14, 0.62, 0.52, 0.10, 2.0, 0.30, False),
        (0.0, 0.06, -0.12, 0.10, 0.16, 0.12, 0.45, 0.35, 0.0, 0.0, -0.15, False),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, wp in enumerate(water_side):
        _, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *wp[:10])
        _draw_watering_can(d, fh, 1.0, wp[10], wp[11])
    im.save(os.path.join(SCRATCH_DIR, "guide_v2_water_right_6f.png"))

    water_fb = [
        (0.0, 0.0, 0.0, 4.0, 6.0, 0.0, -0.1, False),
        (1.0, 0.0, 0.0, 6.0, 10.0, 2.0, 0.2, False),
        (0.0, 2.0, 2.0, 8.0, 14.0, 6.0, 0.65, True),
        (0.0, 2.0, 2.0, 8.0, 14.0, 6.0, 0.75, True),
        (1.0, 0.0, 0.0, 6.0, 10.0, 2.0, 0.25, False),
        (0.0, 0.0, 0.0, 4.0, 6.0, 0.0, -0.1, False),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, wp in enumerate(water_fb):
            _, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *wp[:6])
            _draw_watering_can(d, rh, 1.0 if fdir == "down" else 0.7, wp[6], wp[7])
        im.save(os.path.join(SCRATCH_DIR, f"guide_v2_water_{fdir}_6f.png"))

    # 6. HARVEST (6f horizontal strips, 1536x256)
    harv_side = [
        (0.0, 0.22, -0.20, 0.20, 0.26, 0.26, 0.30, 0.20, 0.20, 2.0, -120.0),
        (1.0, 0.20, -0.22, 0.20, 0.28, 0.28, 0.15, -0.55, 0.15, 4.0, -145.0),
        (-1.0, 0.34, -0.26, 0.24, 0.32, 0.34, 0.40, 0.65, 0.30, 10.0, -25.0),
        (-2.0, 0.36, -0.28, 0.26, 0.34, 0.36, 0.45, 1.05, 0.32, 12.0, 28.0),
        (0.0, 0.22, -0.20, 0.18, 0.26, 0.24, 0.35, 0.55, 0.20, 6.0, 0.0),
        (0.0, 0.10, -0.14, 0.12, 0.18, 0.14, 0.40, 0.30, 0.05, 0.0, -45.0),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, hp in enumerate(harv_side):
        _, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *hp[:10])
        _draw_sickle(d, fh, hp[10])
    im.save(os.path.join(SCRATCH_DIR, "guide_v2_harvest_right_6f.png"))

    harv_fb = [
        (0.0, 2.0, 2.0, 6.0, 2.0, 4.0, -110.0),
        (1.0, 2.0, 2.0, 8.0, 14.0, 6.0, -155.0),
        (-1.0, 4.0, 4.0, 6.0, 6.0, 10.0, -25.0),
        (-2.0, 4.0, 4.0, 2.0, -6.0, 12.0, 40.0),
        (0.0, 2.0, 2.0, 6.0, 2.0, 6.0, 15.0),
        (0.0, 0.0, 0.0, 4.0, 4.0, 0.0, -50.0),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, hp in enumerate(harv_fb):
            _, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *hp[:6], r_arm_spread_px=5.0)
            _draw_sickle(d, rh, hp[6])
        im.save(os.path.join(SCRATCH_DIR, f"guide_v2_harvest_{fdir}_6f.png"))

    print(f"Prepared 16 unified v2 pose guides (TARGET_ART_H={TARGET_ART_H}, 256px cells) in: {SCRATCH_DIR}")


def _find_latest_artifact(prefix: str) -> str:
    cands = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_1*.jpg")))
    if not cands:
        cands = sorted(glob.glob(os.path.join(ART_DIR, f"{prefix}_1*.png")))
    if not cands:
        raise FileNotFoundError(f"Missing generated asset matching {prefix}_1*.jpg/png in {ART_DIR}")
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


def _slice_v2_strip(
    path: str,
    expected_rows: int = 1,
    expected_cols: int = 6,
    height_percentile: float = 50.0,
    period_frame_indices: list[int] | None = None,
    keep_detached_near_dist: int = 0,
    tag: str = "",
) -> list[Image.Image]:
    cells = _slice_raw_cells(
        path,
        expected_rows=expected_rows,
        expected_cols=expected_cols,
        keep_detached_near_dist=keep_detached_near_dist,
    )
    est_cells = [cells[i] for i in period_frame_indices] if period_frame_indices else cells
    sp = estimate_sheet_period(
        est_cells,
        min_p=3.0,
        max_p=12.0,
        expected_art_h=TARGET_ART_H,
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
        canvas_art=CANVAS_ART,
        foot_y=FOOT_ART_Y,
        allow_nearest_resize=False,
    )
    return [_fill_enclosed_pinholes(f) for f in aligned]


def _mirror_lr(frames: list[Image.Image]) -> list[Image.Image]:
    return [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in frames]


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
    pale = fg & adj & (((luma >= 182.0) & (chroma <= 34.0) & (dist <= 80.0)) | ((luma >= 205.0) & (chroma <= 34.0)))
    return int(np.sum(pale))


def _measure_frame_metrics(img: Image.Image) -> dict:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return {"h": 0, "y_top": -1, "y_bot": -1, "body_area": 0, "head_w": 0, "outer_pale": 0}
    ys, xs = np.where(fg)
    y_top, y_bot = int(ys.min()), int(ys.max())
    h = y_bot - y_top + 1
    head_y_end = min(CANVAS_ART, y_top + 19)
    _, hxs = np.where(fg[y_top:head_y_end, :])
    if len(hxs):
        hcx = float(np.median(hxs))
        x_lo = max(0, int(round(hcx)) - 13)
        x_hi = min(CANVAS_ART, int(round(hcx)) + 14)
        _, bxs = np.where(fg[y_top:head_y_end, x_lo:x_hi])
        head_w = int(bxs.max() - bxs.min() + 1) if len(bxs) else 0
    else:
        head_w = 0
    return {
        "h": h,
        "y_top": y_top,
        "y_bot": y_bot,
        "body_area": int(np.sum(fg)),
        "head_w": head_w,
        "outer_pale": _count_outer_pale_pixels(img),
    }


def audit_strip_proportions(
    strip_name: str,
    frames: list[Image.Image],
    master_head_w: int,
    mode: str = "locomotion",  # "locomotion" or "farming"
    strict: bool = True,
) -> list[str]:
    metrics = [_measure_frame_metrics(f) for f in frames]
    hs = [m["h"] for m in metrics]
    hws = [m["head_w"] for m in metrics]
    pales = [m["outer_pale"] for m in metrics]
    errors: list[str] = []

    if any(m["body_area"] == 0 for m in metrics):
        errors.append(f"{strip_name}: empty frame detected")

    med_h = float(np.median(hs))
    med_hw = float(np.median(hws))
    summary = " ".join(f"f{i}:h{m['h']}/hw{m['head_w']}/p{m['outer_pale']}" for i, m in enumerate(metrics))
    print(f"  [AUDIT {strip_name:14s}] med_h={med_h:.1f} med_hw={med_hw:.1f} (master_hw={master_head_w}) | {summary}")

    if mode == "locomotion":
        if not (53.5 <= med_h <= 56.0):
            errors.append(f"{strip_name}: median h={med_h:.1f} outside [53.5, 56]")
        for i, m in enumerate(metrics):
            if not (52 <= m["h"] <= 57):
                errors.append(f"{strip_name} f{i}: h={m['h']} outside [52, 57]")
        if max(hs) - min(hs) > 3:
            errors.append(f"{strip_name}: intra-strip h spread {min(hs)}..{max(hs)} > 3")
        if abs(med_hw - master_head_w) > 2.0:
            errors.append(f"{strip_name}: med head_w={med_hw:.1f} deviates > 2 from master {master_head_w}")
    elif mode == "farming":
        standing_idxs = [0, len(metrics) - 1]
        for i in standing_idxs:
            m = metrics[i]
            if not (52 <= m["h"] <= 57):
                errors.append(f"{strip_name} standing f{i}: h={m['h']} outside [52, 57]")
            if abs(m["head_w"] - master_head_w) > 2:
                errors.append(f"{strip_name} standing f{i}: head_w={m['head_w']} deviates > 2 from master {master_head_w}")

    for i, m in enumerate(metrics):
        if m["outer_pale"] > 4:
            errors.append(f"{strip_name} f{i}: outer_pale={m['outer_pale']} > 4")

    if strict and errors:
        raise RuntimeError("Proportion audit failed:\n  - " + "\n  - ".join(errors))
    return errors


def _load_master_v2(strict: bool = True) -> tuple[dict[str, Image.Image], dict[str, Image.Image], dict[str, int]]:
    master_path = _find_latest_artifact("raw_v2_master_idle_sit")
    print("Loading v2 Master Idle+Sit:", master_path)
    frames = _slice_v2_strip(
        master_path,
        expected_rows=2,
        expected_cols=3,
        height_percentile=50.0,
        period_frame_indices=[0, 1, 2],
        tag="v2_master",
    )
    if len(frames) != 6:
        raise RuntimeError(f"Expected 6 frames (3x2) from raw_v2_master_idle_sit, got {len(frames)}")

    idle = {
        "down": frames[0],
        "right": frames[1],
        "up": frames[2],
        "left": frames[1].transpose(Image.Transpose.FLIP_LEFT_RIGHT),
    }
    sit = {
        "down": frames[3],
        "right": frames[4],
        "up": frames[5],
        "left": frames[4].transpose(Image.Transpose.FLIP_LEFT_RIGHT),
    }

    idle_metrics = {d: _measure_frame_metrics(idle[d]) for d in ("down", "right", "up", "left")}
    for d in ("down", "right", "up"):
        m = idle_metrics[d]
        print(f"  [MASTER idle_{d:5s}] h={m['h']} (y={m['y_top']}..{m['y_bot']}), head_w={m['head_w']}, area={m['body_area']}, outer_pale={m['outer_pale']}")

    errors: list[str] = []
    hs3 = [idle_metrics[d]["h"] for d in ("down", "right", "up")]
    hws3 = [idle_metrics[d]["head_w"] for d in ("down", "right", "up")]
    for d in ("down", "right", "up"):
        m = idle_metrics[d]
        if not (52 <= m["h"] <= 56):
            errors.append(f"idle_{d}: h={m['h']} outside [52, 56]")
        if m["outer_pale"] > 4:
            errors.append(f"idle_{d}: outer_pale={m['outer_pale']} > 4")
    if max(hs3) - min(hs3) > 2:
        errors.append(f"idle Down/Right/Up h spread {min(hs3)}..{max(hs3)} > 2")
    if max(hws3) - min(hws3) > 3:
        errors.append(f"idle Down/Right/Up head_w spread {min(hws3)}..{max(hws3)} > 3")
    area_ratio = idle_metrics["right"]["body_area"] / max(1.0, float(idle_metrics["down"]["body_area"]))
    print(f"  [MASTER ratio] idle_right / idle_down area = {area_ratio:.2f} (required >= 0.72)")
    if area_ratio < 0.72:
        errors.append(f"idle_right/idle_down area ratio {area_ratio:.2f} < 0.72 (skinny profile)")

    sit0_up = sit["down"].resize((CELL_PX, CELL_PX), Image.Resampling.NEAREST)
    sy_pts = np.where(np.array(sit0_up)[:, :, 3] > 20)[0]
    sit_span = int(sy_pts.max() - sy_pts.min() + 1) if len(sy_pts) else 0
    print(f"  [MASTER sit_down] PNG height span = {sit_span} px (master gate >= 196, test gate >= 190)")
    if sit_span < 196:
        errors.append(f"sit_down PNG height span {sit_span} < 196")

    if strict and errors:
        raise RuntimeError("Master audit failed:\n  - " + "\n  - ".join(errors))

    master_hws = {d: idle_metrics[d]["head_w"] for d in ("down", "left", "right", "up")}
    return idle, sit, master_hws


def _earth_tile(cw: int) -> Image.Image:
    earth = Image.open(os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")).convert("RGBA").crop((0, 0, 256, 256))
    return earth.resize((cw, cw), Image.Resampling.NEAREST).convert("RGB")


def _draw_anatomical_rulers(draw: ImageDraw.ImageDraw, x0: int, x1: int, y_off: int, zoom: int) -> None:
    for ry_art in (6, 26, 40, 60):
        draw.line([(x0, y_off + ry_art * zoom), (x1, y_off + ry_art * zoom)], fill=(70, 230, 220))


def check_v2_master() -> None:
    idle, sit, _ = _load_master_v2(strict=True)
    zoom = 5
    cw = CANVAS_ART * zoom

    # ref_v2_master_3view.png: ONLY Idle Down | Idle Right | Idle Up on flat #FFF8EA cream
    ref3 = Image.new("RGB", (cw * 3, cw), BG_CREAM)
    for ci, d in enumerate(("down", "right", "up")):
        fz = idle[d].resize((cw, cw), Image.Resampling.NEAREST)
        ref3.paste(fz, (ci * cw, 0), fz)
    ref3_path = os.path.join(SCRATCH_DIR, "ref_v2_master_3view.png")
    ref3.save(ref3_path)

    # scratch/v2_master_check.png over tile_yard_earth with cyan anatomical rulers
    tile = _earth_tile(cw)
    labels = ["Idle Down", "Idle Right", "Idle Up", "Sit Down", "Sit Right", "Sit Up"]
    sprites = [idle["down"], idle["right"], idle["up"], sit["down"], sit["right"], sit["up"]]
    chk = Image.new("RGB", (cw * 3, (cw + 36) * 2), (34, 38, 44))
    cdraw = ImageDraw.Draw(chk)
    for idx, (lbl, sp) in enumerate(zip(labels, sprites)):
        r, c = idx // 3, idx % 3
        ox, oy = c * cw, r * (cw + 36)
        chk.paste(tile, (ox, oy + 32))
        sp_z = sp.resize((cw, cw), Image.Resampling.NEAREST)
        chk.paste(sp_z, (ox, oy + 32), sp_z)
        cdraw.rectangle([ox, oy, ox + cw - 1, oy + cw + 35], outline=(80, 86, 98))
        cdraw.text((ox + 14, oy + 8), lbl, fill=(248, 224, 150))
        _draw_anatomical_rulers(cdraw, ox, ox + cw - 1, oy + 32, zoom)
    chk_path = os.path.join(SCRATCH_DIR, "v2_master_check.png")
    chk.save(chk_path)
    print("Master v2 Gate PASSED! Wrote:", ref3_path, chk_path)


def _save_gif(frames_list: list[Image.Image], out_path: str, fps: int) -> None:
    gif_frames = [f.convert("P", palette=Image.Palette.ADAPTIVE, colors=256) for f in frames_list]
    gif_frames[0].save(
        out_path,
        save_all=True,
        append_images=gif_frames[1:],
        duration=int(round(1000.0 / fps)),
        loop=0,
        disposal=2,
    )


def _export_locomotion_visuals(
    idle: dict[str, Image.Image],
    walk: dict[str, list[Image.Image]],
    run: dict[str, list[Image.Image]],
) -> None:
    # 1. m1b_4dir_master_alignment.png (3x4 grid)
    zm = 5
    czm = CANVAS_ART * zm
    tile_m = _earth_tile(czm)
    grid_rows = [
        ("IDLE", [idle["down"], idle["left"], idle["right"], idle["up"]]),
        ("WALK (F1)", [walk["down"][0], walk["left"][0], walk["right"][0], walk["up"][0]]),
        ("RUN (F1)", [run["down"][0], run["left"][0], run["right"][0], run["up"][0]]),
    ]
    lw_m = 132
    mgrid = Image.new("RGB", (lw_m + czm * 4, 34 + czm * 3), (30, 34, 40))
    mdraw = ImageDraw.Draw(mgrid)
    for ci, cname in enumerate(("DOWN", "LEFT", "RIGHT", "UP")):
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
        _draw_anatomical_rulers(mdraw, lw_m, lw_m + czm * 4 - 1, oy, zm)
    mgrid.save(os.path.join(ART_DIR, "m1b_4dir_master_alignment.png"))

    # 2. m1b_idle_vs_walk_lr_check.png
    zv = 6
    czv = CANVAS_ART * zv
    tile_v = _earth_tile(czv)
    lr_cols = [
        ("Idle Left", idle["left"]),
        ("Walk Left F1", walk["left"][0]),
        ("Walk Left F4", walk["left"][3]),
        ("Idle Right", idle["right"]),
        ("Walk Right F1", walk["right"][0]),
        ("Walk Right F4", walk["right"][3]),
        ("Run Right F1", run["right"][0]),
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
    _draw_anatomical_rulers(chklr_d, 0, czv * len(lr_cols) - 1, 36, zv)
    chk_lr.save(os.path.join(ART_DIR, "m1b_idle_vs_walk_lr_check.png"))

    # 3. Animated Walk & Run GIFs
    for anim_name, seq_map, fps in (
        ("m1b_anim_walk_4dir.gif", walk, 9),
        ("m1b_anim_run_4dir.gif", run, 11),
    ):
        gframes: list[Image.Image] = []
        for fi in range(6):
            can = Image.new("RGB", (czm * 2, czm * 2), (34, 38, 44))
            dr = ImageDraw.Draw(can)
            quads = [("DOWN", seq_map["down"][fi], 0, 0), ("RIGHT", seq_map["right"][fi], 1, 0), ("LEFT", seq_map["left"][fi], 0, 1), ("UP", seq_map["up"][fi], 1, 1)]
            for q_lbl, fr, qc, qr in quads:
                ox, oy = qc * czm, qr * czm
                can.paste(tile_m, (ox, oy))
                fz = fr.resize((czm, czm), Image.Resampling.NEAREST)
                can.paste(fz, (ox, oy), fz)
                dr.rectangle([ox, oy, ox + czm - 1, oy + czm - 1], outline=(76, 82, 94))
                dr.text((ox + 10, oy + 8), q_lbl, fill=(252, 236, 178))
            gframes.append(can)
        _save_gif(gframes, os.path.join(ART_DIR, anim_name), fps=fps)


def _symmetrize_fb_walk(frames: list[Image.Image]) -> list[Image.Image]:
    """Builds [f3, f4, f5] from [f0, f1, f2] by flipping y>=27 body and re-centering onto torso axis."""
    out = [frames[0], frames[1], frames[2]]
    for src in (frames[0], frames[1], frames[2]):
        arr = np.array(src.convert("RGBA"), dtype=np.uint8)
        tx = np.where(arr[30:44, :, 3] > 0)[1]
        src_tcx = float(tx.mean()) if len(tx) else 31.5
        flipped_tcx = (CANVAS_ART - 1) - src_tcx
        shift_x = int(round(src_tcx - flipped_tcx))

        head = src.crop((0, 0, CANVAS_ART, 27))
        body = src.crop((0, 27, CANVAS_ART, CANVAS_ART)).transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        comb = Image.new("RGBA", (CANVAS_ART, CANVAS_ART), (0, 0, 0, 0))
        comb.paste(head, (0, 0))
        comb.paste(body, (shift_x, 27))
        out.append(comb)
    return out


def _load_locomotion_v2(master_hws: dict[str, int], strict: bool = True) -> tuple[dict[str, list[Image.Image]], dict[str, list[Image.Image]]]:
    walk = {
        "down": _symmetrize_fb_walk(_slice_v2_strip(_find_latest_artifact("raw_v2_walk_down_6f"), tag="walk_down")),
        "right": _slice_v2_strip(_find_latest_artifact("raw_v2_walk_right_6f"), tag="walk_right"),
        "up": _symmetrize_fb_walk(_slice_v2_strip(_find_latest_artifact("raw_v2_walk_up_6f"), tag="walk_up")),
    }
    walk["left"] = _mirror_lr(walk["right"])

    run = {
        "down": _slice_v2_strip(_find_latest_artifact("raw_v2_run_down_6f"), tag="run_down"),
        "right": _slice_v2_strip(_find_latest_artifact("raw_v2_run_right_6f"), tag="run_right"),
        "up": _slice_v2_strip(_find_latest_artifact("raw_v2_run_up_6f"), tag="run_up"),
    }
    run["left"] = _mirror_lr(run["right"])

    errors: list[str] = []
    for d in ("down", "left", "right", "up"):
        errors.extend(audit_strip_proportions(f"walk_{d}", walk[d], master_hws[d], mode="locomotion", strict=False))
        errors.extend(audit_strip_proportions(f"run_{d}", run[d], master_hws[d], mode="locomotion", strict=False))
    if strict and errors:
        raise RuntimeError("Locomotion audit failed:\n  - " + "\n  - ".join(errors))
    return walk, run


def check_v2_locomotion() -> None:
    idle, _, master_hws = _load_master_v2(strict=True)
    walk, run = _load_locomotion_v2(master_hws, strict=True)
    _export_locomotion_visuals(idle, walk, run)
    print("Locomotion v2 Gate PASSED! Wrote 4-dir alignment, LR check, and Walk/Run GIFs.")


def _pack_sheet(rows_of_frames: list[list[Image.Image]], cell_px: int = CELL_PX) -> Image.Image:
    n_rows = len(rows_of_frames)
    n_cols = len(rows_of_frames[0])
    sheet = Image.new("RGBA", (n_cols * cell_px, n_rows * cell_px), (0, 0, 0, 0))
    for r, row in enumerate(rows_of_frames):
        for c, fr in enumerate(row):
            up = fr.resize((cell_px, cell_px), Image.Resampling.NEAREST)
            sheet.paste(up, (c * cell_px, r * cell_px), up)
    return sheet


def build_v2_all() -> None:
    os.makedirs(PLAYER_OUT_DIR, exist_ok=True)
    os.makedirs(SCRATCH_DIR, exist_ok=True)

    idle, sit, master_hws = _load_master_v2(strict=True)
    walk, run = _load_locomotion_v2(master_hws, strict=True)

    till = {
        "down": _slice_v2_strip(_find_latest_artifact("raw_v2_till_down_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="till_down"),
        "right": _slice_v2_strip(_find_latest_artifact("raw_v2_till_right_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="till_right"),
        "up": _slice_v2_strip(_find_latest_artifact("raw_v2_till_up_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="till_up"),
    }
    till["left"] = _mirror_lr(till["right"])

    water = {
        "down": _slice_v2_strip(_find_latest_artifact("raw_v2_water_down_6f"), height_percentile=50.0, keep_detached_near_dist=44, tag="water_down"),
        "right": _slice_v2_strip(_find_latest_artifact("raw_v2_water_right_6f"), height_percentile=50.0, keep_detached_near_dist=44, tag="water_right"),
        "up": _slice_v2_strip(_find_latest_artifact("raw_v2_water_up_6f"), height_percentile=50.0, keep_detached_near_dist=44, tag="water_up"),
    }
    water["left"] = _mirror_lr(water["right"])

    harvest = {
        "down": _slice_v2_strip(_find_latest_artifact("raw_v2_harvest_down_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="harvest_down"),
        "right": _slice_v2_strip(_find_latest_artifact("raw_v2_harvest_right_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="harvest_right"),
        "up": _slice_v2_strip(_find_latest_artifact("raw_v2_harvest_up_6f"), height_percentile=40.0, period_frame_indices=[0, 5], keep_detached_near_dist=44, tag="harvest_up"),
    }
    harvest["left"] = _mirror_lr(harvest["right"])

    farm_errors: list[str] = []
    for act_name, act_map in (("till", till), ("water", water), ("harvest", harvest)):
        for d in ("down", "left", "right", "up"):
            farm_errors.extend(audit_strip_proportions(f"{act_name}_{d}", act_map[d], master_hws[d], mode="farming", strict=False))
    if farm_errors:
        raise RuntimeError("Farming audit failed:\n  - " + "\n  - ".join(farm_errors))

    # Export all 7 player sheets into assets/sprites_2d/player/
    walk_sheet = _pack_sheet([
        [idle["down"]] + walk["down"],
        [idle["left"]] + walk["left"],
        [idle["right"]] + walk["right"],
        [idle["up"]] + walk["up"],
    ])
    walk_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_walk_sheet.png"))

    run_6f_sheet = _pack_sheet([run["down"], run["left"], run["right"], run["up"]])
    run_6f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_6f_sheet.png"))

    run_4f_sheet = _pack_sheet([
        [run["down"][0], run["down"][1], run["down"][3], run["down"][4]],
        [run["left"][0], run["left"][1], run["left"][3], run["left"][4]],
        [run["right"][0], run["right"][1], run["right"][3], run["right"][4]],
        [run["up"][0], run["up"][1], run["up"][3], run["up"][4]],
    ])
    assert run_4f_sheet.size == (1024, 1024)
    run_4f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_sheet.png"))

    sit_sheet = _pack_sheet([[sit["down"], sit["left"], sit["right"], sit["up"]]])
    sit_arr = np.array(sit_sheet.crop((0, 0, 256, 256)))
    sy_pts = np.where(sit_arr[:, :, 3] > 20)[0]
    sit_span = int(sy_pts.max() - sy_pts.min() + 1)
    print(f"player_sit_sheet col 0 PNG height span: {sit_span} px (test requires >= 190)")
    if sit_span < 190:
        raise RuntimeError(f"player_sit_sheet col 0 height {sit_span} < 190!")
    sit_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_sit_sheet.png"))

    _pack_sheet([till["down"], till["left"], till["right"], till["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_till_sheet.png"))
    _pack_sheet([water["down"], water["left"], water["right"], water["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_water_sheet.png"))
    _pack_sheet([harvest["down"], harvest["left"], harvest["right"], harvest["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_harvest_sheet.png"))

    # Visual QA artifacts
    _export_locomotion_visuals(idle, walk, run)

    # m1b_ab_idle_vs_run_fixed.png
    zoom_ab = 6
    cw_ab = CANVAS_ART * zoom_ab
    tile_ab = _earth_tile(cw_ab)
    pilot_ab_path = os.path.join(ART_DIR, "pilot_ab_clarity_comparison.png")
    has_old = os.path.isfile(pilot_ab_path)
    m1_old_idle = Image.open(pilot_ab_path).crop((0, 44, 432, 476)).resize((cw_ab, cw_ab), Image.Resampling.NEAREST) if has_old else idle["down"]
    ab = Image.new("RGB", (cw_ab * 3, cw_ab + 44), (34, 38, 44))
    ad = ImageDraw.Draw(ab)
    ab_cols = [
        ("1. Old M1 Idle (BILINEAR)", m1_old_idle, not has_old),
        ("2. v2 Master Idle Right", idle["right"], True),
        ("3. v2 Run Right F1", run["right"][0], True),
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

    # m1b_anim_farming_right.gif
    z_g = 5
    cz = CANVAS_ART * z_g
    soil_dry = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/soil_tilled.png")).convert("RGBA")
    crop_tom = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/crop_mature_tomato.png")).convert("RGBA")
    earth = Image.open(os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")).convert("RGBA").crop((0, 0, 256, 256))
    tile_farm = earth.resize((cz + 72, cz + 44), Image.Resampling.NEAREST).convert("RGB")
    soil_z = soil_dry.resize((44 * z_g, 42 * z_g), Image.Resampling.NEAREST)
    crop_z = crop_tom.resize((38 * z_g, 38 * z_g), Image.Resampling.NEAREST)
    farm_gif: list[Image.Image] = []
    for fi in range(6):
        can = Image.new("RGB", ((cz + 72) * 3, cz + 44), (34, 38, 44))
        dr = ImageDraw.Draw(can)
        for ci, (lbl, seq, has_crop) in enumerate((("TILL (Hoe)", till["right"], False), ("WATER (Can)", water["right"], False), ("HARVEST (Sickle)", harvest["right"], True))):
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

    # m1b_contact_all_actions.png (6 rows x 6 cols)
    zc = 4
    czc = CANVAS_ART * zc
    tile_c = _earth_tile(czc)
    rows_contact = [
        ("Idle / Sit", [idle["down"], idle["right"], idle["up"], sit["down"], sit["right"], sit["up"]]),
        ("Walk (R 6f)", walk["right"]),
        ("Run (R 6f)", run["right"]),
        ("Till (R 6f)", till["right"]),
        ("Water (R 6f)", water["right"]),
        ("Harvest (R 6f)", harvest["right"]),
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

    # m1b_v2_all_directions_audit.png (ALL 7 actions x DOWN/RIGHT/UP with cyan rulers y=6,26,40,60)
    audit_rows = [
        ("IDLE", [idle["down"], idle["right"], idle["up"]]),
        ("SIT", [sit["down"], sit["right"], sit["up"]]),
        ("WALK (F1)", [walk["down"][0], walk["right"][0], walk["up"][0]]),
        ("RUN (F1)", [run["down"][0], run["right"][0], run["up"][0]]),
        ("TILL (F1)", [till["down"][0], till["right"][0], till["up"][0]]),
        ("WATER (F3)", [water["down"][2], water["right"][2], water["up"][2]]),
        ("HARVEST (F1)", [harvest["down"][0], harvest["right"][0], harvest["up"][0]]),
    ]
    za = 4
    cza = CANVAS_ART * za
    tile_a = _earth_tile(cza)
    lwa = 152
    ag = Image.new("RGB", (lwa + cza * 3, 34 + cza * len(audit_rows)), (30, 34, 40))
    agd = ImageDraw.Draw(ag)
    for ci, cname in enumerate(("DOWN", "RIGHT", "UP")):
        ox = lwa + ci * cza
        agd.rectangle([ox, 0, ox + cza - 1, 33], fill=(34, 38, 46), outline=(72, 78, 90))
        agd.text((ox + cza // 2 - 20, 10), cname, fill=(248, 224, 150))
    for ri, (rlbl, seq3) in enumerate(audit_rows):
        oy = 34 + ri * cza
        agd.rectangle([0, oy, lwa - 1, oy + cza - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        agd.text((16, oy + cza // 2 - 8), rlbl, fill=(248, 224, 150))
        for ci, sp in enumerate(seq3):
            ox = lwa + ci * cza
            ag.paste(tile_a, (ox, oy))
            sz = sp.resize((cza, cza), Image.Resampling.NEAREST)
            ag.paste(sz, (ox, oy), sz)
            agd.rectangle([ox, oy, ox + cza - 1, oy + cza - 1], outline=(72, 78, 90))
        _draw_anatomical_rulers(agd, lwa, lwa + cza * 3 - 1, oy, za)
    ag.save(os.path.join(ART_DIR, "m1b_v2_all_directions_audit.png"))

    # Onion-skin diagnostics
    render_onionskin_strip(walk["right"], foot_y=FOOT_ART_Y, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_walk_right.png"))
    render_onionskin_strip(till["right"], foot_y=FOOT_ART_Y, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_till_right.png"))
    render_onionskin_strip(water["right"], foot_y=FOOT_ART_Y, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_water_right.png"))
    render_onionskin_strip(harvest["right"], foot_y=FOOT_ART_Y, zoom=4).save(os.path.join(SCRATCH_DIR, "onion_harvest_right.png"))
    print("Exported all 7 player sheets & v2 QA showcase visuals cleanly!")


def _count_unique_colors(img: Image.Image) -> int:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return 0
    return int(len(np.unique(arr[:, :, :3][fg], axis=0)))


def _load_v3_idle() -> tuple[dict[str, Image.Image], dict[str, int]]:
    """Extracts clean Front | Side-Right | Back Idle sprites from approved V3_MASTER_SHEET and snaps to PALETTE_24."""
    im = Image.open(V3_MASTER_SHEET).convert("RGBA")
    w, h = im.size
    fg_full = remove_bg_clean(im, tol=48.0, remove_interior_holes=True, hole_tol=26.0, keep_largest_cc=False)
    arr_f = np.array(fg_full, dtype=np.uint8)
    col_fg = np.sum(arr_f[:, :, 3] > 0, axis=0) >= 60

    in_b = False
    b0 = 0
    empty = 0
    blocks: list[tuple[int, int]] = []
    for x in range(w):
        if col_fg[x]:
            if not in_b:
                b0 = x
                in_b = True
            empty = 0
        elif in_b:
            empty += 1
            if empty >= 18:
                if x - empty - b0 >= 40:
                    blocks.append((b0, x - empty))
                in_b = False
    if in_b and w - b0 >= 40:
        blocks.append((b0, w))

    if len(blocks) < 4:
        raise RuntimeError(f"Expected frame + 3 views in {V3_MASTER_SHEET}, got {len(blocks)}: {blocks}")
    view_blocks = blocks[-3:]
    cuts = [max(0, view_blocks[0][0] - 24)]
    for i in range(len(view_blocks) - 1):
        cuts.append((view_blocks[i][1] + view_blocks[i + 1][0]) // 2)
    cuts.append(w)

    cells = [filter_cell_components(fg_full.crop((cuts[i], 0, cuts[i + 1], h)), keep_largest_cc=True) for i in range(3)]
    sp = estimate_sheet_period(cells, min_p=3.0, max_p=12.0, expected_art_h=TARGET_ART_H, height_percentile=50.0)
    pp = []
    for k, c in enumerate(cells):
        px, info = perfect_pixelize(c, forced_period=sp, palette_merge_dist=10.0)
        print(f"  [v3_idle view {k}] period={info['detected_period']} raw={info['raw_size']} art={info['art_size']}")
        pp.append(px)
    aligned = align_frames_onionskin(pp, canvas_art=CANVAS_ART, foot_y=FOOT_ART_Y, allow_nearest_resize=False)
    snapped = [seal_missing_outline(snap_to_palette(_fill_enclosed_pinholes(f), PALETTE_24)) for f in aligned]

    idle = {
        "down": snapped[0],
        "right": snapped[1],
        "up": snapped[2],
        "left": snapped[1].transpose(Image.Transpose.FLIP_LEFT_RIGHT),
    }
    master_hws = {}
    for d in ("down", "right", "up", "left"):
        m = _measure_frame_metrics(idle[d])
        nc = _count_unique_colors(idle[d])
        assert nc <= 24, f"idle_{d} unique colors {nc} > 24"
        assert 53 <= m["h"] <= 57, f"idle_{d} h={m['h']} out of [53, 57]"
        master_hws[d] = m["head_w"]
        if d != "left":
            print(f"  [v3 MASTER idle_{d:5s}] h={m['h']} (y={m['y_top']}..{m['y_bot']}), head_w={m['head_w']}, colors={nc}, outer_pale={m['outer_pale']}")
    return idle, master_hws


def _slice_v3_strip(
    path: str,
    palette: list[str] = PALETTE_24,
    expected_rows: int = 1,
    expected_cols: int = 6,
    expected_art_h: float = TARGET_ART_H,
    max_p: float = 12.0,
    height_percentile: float = 50.0,
    period_frame_indices: list[int] | None = None,
    keep_detached_near_dist: int = 0,
    tag: str = "",
) -> list[Image.Image]:
    cells = _slice_raw_cells(
        path,
        expected_rows=expected_rows,
        expected_cols=expected_cols,
        keep_detached_near_dist=keep_detached_near_dist,
    )
    est_cells = [cells[i] for i in period_frame_indices] if period_frame_indices else cells
    sp = estimate_sheet_period(
        est_cells,
        min_p=3.0,
        max_p=max_p,
        expected_art_h=expected_art_h,
        height_percentile=height_percentile,
    )
    pp_frames: list[Image.Image] = []
    for k, c in enumerate(cells):
        px_art, info = perfect_pixelize(c, forced_period=sp, palette_merge_dist=10.0)
        if tag:
            print(f"  [{tag} f{k}] period={info['detected_period']} raw={info['raw_size']} art={info['art_size']}")
        pp_frames.append(px_art)
    aligned = align_frames_onionskin(pp_frames, canvas_art=CANVAS_ART, foot_y=FOOT_ART_Y, allow_nearest_resize=False)
    return [seal_missing_outline(snap_to_palette(_fill_enclosed_pinholes(f), palette)) for f in aligned]


def _ensure_v3_master_ref(idle: dict[str, Image.Image]) -> str:
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    zoom = 5
    cw = CANVAS_ART * zoom
    ref3 = Image.new("RGB", (cw * 3, cw), BG_CREAM)
    for ci, d in enumerate(("down", "right", "up")):
        fz = idle[d].resize((cw, cw), Image.Resampling.NEAREST)
        ref3.paste(fz, (ci * cw, 0), fz)
    ref3_path = os.path.join(SCRATCH_DIR, "ref_v3_master_3view.png")
    ref3.save(ref3_path)
    return ref3_path


def _write_sit_guide(out_path: str) -> None:
    s_img, s_draw = _new_cell_strip(cols=3, rows=1)
    stool_top = 178.0
    for ci, fdir in enumerate(["down", "right", "up"]):
        sx = ci * CELL_PX + 128.0
        if fdir == "right":
            s_draw.rectangle([sx - 30, stool_top, sx + 18, stool_top + 12], fill=C_STOOL, outline=C_STOOL_DARK, width=2)
            s_draw.rectangle([sx - 26, stool_top + 12, sx - 16, G_FOOT_Y - 4], fill=C_STOOL_DARK)
            s_draw.rectangle([sx + 6, stool_top + 12, sx + 16, G_FOOT_Y - 4], fill=C_STOOL_DARK)
            _draw_v2_mannequin_side(
                s_draw, sx + 2.0, G_FOOT_Y, 0.0, 0.08, 0.88, 0.90, 0.96, 0.96, 0.28, 0.36, torso_dip_px=14.0
            )
        else:
            s_draw.rectangle([sx - 30, stool_top, sx + 30, stool_top + 12], fill=C_STOOL, outline=C_STOOL_DARK, width=2)
            s_draw.rectangle([sx - 26, stool_top + 12, sx - 16, G_FOOT_Y - 4], fill=C_STOOL_DARK)
            s_draw.rectangle([sx + 16, stool_top + 12, sx + 26, G_FOOT_Y - 4], fill=C_STOOL_DARK)
            _draw_v2_mannequin_fb(
                s_draw, sx, G_FOOT_Y, fdir, 0.0, 6.0, 6.0, 2.0, 2.0, torso_dip_px=14.0
            )
    s_img.save(out_path)


def _write_farming_guides(prefix: str) -> None:
    till_side = [
        (0.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.48, 0.34, 0.0, 0.0, (44.0, 24.0)),
        (2.0, -0.02, -0.16, 0.14, 0.20, 0.18, 2.00, 1.84, -0.15, 0.0, (-22.0, -24.0)),
        (0.0, 0.22, -0.22, 0.18, 0.28, 0.24, 1.32, 1.22, 0.18, 6.0, (58.0, -6.0)),
        (-2.0, 0.36, -0.26, 0.22, 0.32, 0.34, 0.60, 0.48, 0.30, 14.0, (48.0, 52.0)),
        (0.0, 0.26, -0.22, 0.18, 0.26, 0.26, 0.32, 0.22, 0.20, 8.0, (34.0, 46.0)),
        (0.0, 0.08, -0.14, 0.12, 0.18, 0.14, 0.46, 0.34, 0.04, 0.0, (40.0, 28.0)),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, tp in enumerate(till_side):
        bh, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *tp[:10])
        _draw_hoe(d, bh, fh, tp[10][0], tp[10][1])
    im.save(os.path.join(SCRATCH_DIR, f"{prefix}_till_right_6f.png"))

    till_fb = [
        (0.0, 0.0, 0.0, 8.0, 6.0, 0.0, (34.0, 26.0)),
        (2.0, 2.0, 2.0, 24.0, 22.0, 0.0, (12.0, -24.0)),
        (0.0, 4.0, 0.0, 12.0, 10.0, 6.0, (40.0, 12.0)),
        (-2.0, 4.0, 2.0, -4.0, -4.0, 14.0, (26.0, 52.0)),
        (0.0, 2.0, 2.0, 4.0, 4.0, 8.0, (20.0, 44.0)),
        (0.0, 0.0, 0.0, 8.0, 6.0, 0.0, (30.0, 28.0)),
    ]
    till_up = [
        (0.0, 0.0, 0.0, 8.0, 10.0, 0.0, (48.0, -26.0)),
        (2.0, 2.0, 2.0, 34.0, 38.0, 0.0, (46.0, -84.0)),
        (0.0, 4.0, 0.0, 22.0, 24.0, 6.0, (62.0, -46.0)),
        (-2.0, 4.0, 2.0, 6.0, 8.0, 14.0, (54.0, -10.0)),
        (0.0, 2.0, 2.0, 12.0, 14.0, 8.0, (52.0, -22.0)),
        (0.0, 0.0, 0.0, 8.0, 10.0, 0.0, (48.0, -26.0)),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        poses = till_fb if fdir == "down" else till_up
        for i, tp in enumerate(poses):
            if fdir == "down":
                lh, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *tp[:6])
                _draw_hoe(d, lh, rh, tp[6][0], tp[6][1])
            else:
                _draw_v2_mannequin_fb(
                    d,
                    i * CELL_PX + 128.0,
                    G_FOOT_Y,
                    fdir,
                    *tp[:6],
                    before_body_cb=lambda lh, rh, d_ref=d, v=tp[6]: _draw_hoe(d_ref, lh, rh, v[0], v[1]),
                )
        im.save(os.path.join(SCRATCH_DIR, f"{prefix}_till_{fdir}_6f.png"))

    water_side = [
        (0.0, 0.06, -0.12, 0.10, 0.16, 0.12, 0.45, 0.35, 0.0, 0.0, -0.2, False),
        (1.0, 0.12, -0.14, 0.12, 0.18, 0.14, 0.65, 0.55, 0.10, 2.0, 0.1, False),
        (0.0, 0.22, -0.16, 0.14, 0.20, 0.18, 0.85, 0.72, 0.20, 6.0, 0.65, True),
        (0.0, 0.24, -0.16, 0.14, 0.20, 0.18, 0.82, 0.70, 0.20, 6.0, 0.75, True),
        (1.0, 0.16, -0.14, 0.12, 0.18, 0.14, 0.62, 0.52, 0.10, 2.0, 0.30, False),
        (0.0, 0.06, -0.12, 0.10, 0.16, 0.12, 0.45, 0.35, 0.0, 0.0, -0.15, False),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, wp in enumerate(water_side):
        _, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *wp[:10])
        _draw_watering_can(d, fh, 1.0, wp[10], wp[11])
    im.save(os.path.join(SCRATCH_DIR, f"{prefix}_water_right_6f.png"))

    water_fb = [
        (0.0, 0.0, 0.0, 4.0, 6.0, 0.0, -0.1, False),
        (1.0, 0.0, 0.0, 6.0, 10.0, 2.0, 0.2, False),
        (0.0, 2.0, 2.0, 8.0, 14.0, 6.0, 0.65, True),
        (0.0, 2.0, 2.0, 8.0, 14.0, 6.0, 0.75, True),
        (1.0, 0.0, 0.0, 6.0, 10.0, 2.0, 0.25, False),
        (0.0, 0.0, 0.0, 4.0, 6.0, 0.0, -0.1, False),
    ]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, wp in enumerate(water_fb):
            if fdir == "down":
                _, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *wp[:6])
                _draw_watering_can(d, rh, 1.0, wp[6], wp[7])
            else:
                _draw_v2_mannequin_fb(
                    d,
                    i * CELL_PX + 128.0,
                    G_FOOT_Y,
                    fdir,
                    *wp[:6],
                    before_body_cb=lambda _lh, rh, d_ref=d, t=wp[6], p=wp[7]: _draw_watering_can(d_ref, rh, 0.55, t, p),
                )
        im.save(os.path.join(SCRATCH_DIR, f"{prefix}_water_{fdir}_6f.png"))

    harv_side = [
        (0.0, 0.22, -0.20, 0.20, 0.26, 0.26, 0.30, 0.20, 0.20, 2.0, -120.0),
        (1.0, 0.20, -0.22, 0.20, 0.28, 0.28, 0.15, -0.55, 0.15, 4.0, -145.0),
        (-1.0, 0.34, -0.26, 0.24, 0.32, 0.34, 0.40, 0.65, 0.30, 10.0, -25.0),
        (-2.0, 0.36, -0.28, 0.26, 0.34, 0.36, 0.45, 1.05, 0.32, 12.0, 28.0),
        (0.0, 0.22, -0.20, 0.18, 0.26, 0.24, 0.35, 0.55, 0.20, 6.0, 0.0),
        (0.0, 0.10, -0.14, 0.12, 0.18, 0.14, 0.40, 0.30, 0.05, 0.0, -45.0),
    ]
    im, d = _new_cell_strip(6, 1)
    for i, hp in enumerate(harv_side):
        _, fh = _draw_v2_mannequin_side(d, i * CELL_PX + 114.0, G_FOOT_Y, *hp[:10])
        _draw_sickle(d, fh, hp[10])
    im.save(os.path.join(SCRATCH_DIR, f"{prefix}_harvest_right_6f.png"))

    harv_fb = [
        (0.0, 2.0, 2.0, 6.0, 2.0, 4.0, -110.0),
        (1.0, 2.0, 2.0, 8.0, 14.0, 6.0, -155.0),
        (-1.0, 4.0, 4.0, 6.0, 6.0, 10.0, -25.0),
        (-2.0, 4.0, 4.0, 2.0, -6.0, 12.0, 40.0),
        (0.0, 2.0, 2.0, 6.0, 2.0, 6.0, 15.0),
        (0.0, 0.0, 0.0, 4.0, 4.0, 0.0, -50.0),
    ]
    harv_up_angles = [-100.0, -135.0, -35.0, 25.0, -10.0, -60.0]
    for fdir in ("down", "up"):
        im, d = _new_cell_strip(6, 1)
        for i, hp in enumerate(harv_fb):
            if fdir == "down":
                _, rh = _draw_v2_mannequin_fb(d, i * CELL_PX + 128.0, G_FOOT_Y, fdir, *hp[:6], r_arm_spread_px=5.0)
                _draw_sickle(d, rh, hp[6])
            else:
                _draw_v2_mannequin_fb(
                    d,
                    i * CELL_PX + 128.0,
                    G_FOOT_Y,
                    fdir,
                    *hp[:6],
                    r_arm_spread_px=5.0,
                    before_body_cb=lambda _lh, rh, d_ref=d, ang=harv_up_angles[i]: _draw_sickle(d_ref, rh, ang),
                )
        im.save(os.path.join(SCRATCH_DIR, f"{prefix}_harvest_{fdir}_6f.png"))


def generate_v3_action_guides() -> None:
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    idle, _ = _load_v3_idle()
    ref3_path = _ensure_v3_master_ref(idle)
    _write_sit_guide(os.path.join(SCRATCH_DIR, "guide_v3_sit_3view.png"))
    _write_farming_guides("guide_v3")
    print(f"Prepared v3 action guides (Sit 3-view + Till/Water/Harvest 9 strips) with {ref3_path} in: {SCRATCH_DIR}")


def generate_v3_prep_assets() -> None:
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    idle, _ = _load_v3_idle()
    _ensure_v3_master_ref(idle)

    # 2. Lean-sturdy v3 locomotion guides with smooth cosine/sine arm+leg gait progression across all 6 frames
    thetas = [2.0 * np.pi * k / 6.0 for k in range(6)]
    walk_side_poses = [
        (
            1.5 * (1.0 - ph * ph),
            0.06,
            -0.36 * ph,
            0.10 + 0.48 * max(0.0, +sw) + 0.08 * max(0.0, ph),
            +0.36 * ph,
            0.10 + 0.48 * max(0.0, -sw) + 0.08 * max(0.0, -ph),
            +0.52 * ph,
            -0.52 * ph,
        )
        for ph, sw in ((float(np.cos(th)), float(np.sin(th))) for th in thetas)
    ]
    walk_fb_poses = [
        (
            2.0 * (1.0 - abs(ph)),
            max(0.0, 14.0 * ph),
            max(0.0, -14.0 * ph),
            -10.0 * ph,
            +10.0 * ph,
        )
        for ph in (float(np.cos(th)) for th in thetas)
    ]
    run_side_poses = [
        (
            5.0 * (1.0 - ph * ph),
            0.16,
            -0.64 * ph,
            0.18 + 0.92 * max(0.0, +sw) + 0.18 * max(0.0, ph),
            +0.64 * ph,
            0.18 + 0.92 * max(0.0, -sw) + 0.18 * max(0.0, -ph),
            +0.76 * ph,
            -0.76 * ph,
        )
        for ph, sw in ((float(np.cos(th)), float(np.sin(th))) for th in thetas)
    ]
    run_fb_poses = [
        (
            4.0 * (1.0 - abs(ph)),
            max(0.0, 24.0 * ph),
            max(0.0, -24.0 * ph),
            -18.0 * ph,
            +18.0 * ph,
        )
        for ph in (float(np.cos(th)) for th in thetas)
    ]

    guide_rows: list[tuple[str, Image.Image]] = []
    for act_name, side_poses, fb_poses, spread, elbow_b in (
        ("walk", walk_side_poses, walk_fb_poses, 0.0, 0.22),
        ("run", run_side_poses, run_fb_poses, 5.0, 0.92),
    ):
        im_down, d_down = _new_cell_strip(6, 1)
        for i, p in enumerate(fb_poses):
            _draw_v2_mannequin_fb(d_down, i * CELL_PX + 128.0, G_FOOT_Y, "down", *p, l_arm_spread_px=spread, r_arm_spread_px=spread)
        im_down.save(os.path.join(SCRATCH_DIR, f"guide_v3_{act_name}_down_6f.png"))
        guide_rows.append((f"{act_name.upper()} DOWN", im_down))

        im_r, d_r = _new_cell_strip(6, 1)
        for i, p in enumerate(side_poses):
            _draw_v2_mannequin_side(d_r, i * CELL_PX + 128.0, G_FOOT_Y, *p, elbow_bend=elbow_b)
        im_r.save(os.path.join(SCRATCH_DIR, f"guide_v3_{act_name}_right_6f.png"))
        guide_rows.append((f"{act_name.upper()} RIGHT", im_r))

        im_up, d_up = _new_cell_strip(6, 1)
        for i, p in enumerate(fb_poses):
            _draw_v2_mannequin_fb(d_up, i * CELL_PX + 128.0, G_FOOT_Y, "up", *p, l_arm_spread_px=spread, r_arm_spread_px=spread)
        im_up.save(os.path.join(SCRATCH_DIR, f"guide_v3_{act_name}_up_6f.png"))
        guide_rows.append((f"{act_name.upper()} UP", im_up))

    # Stacked preview sheet with crisp labels and F1..F6 headers
    lw = 148
    hh = 32
    pv = Image.new("RGB", (lw + 6 * CELL_PX, hh + len(guide_rows) * CELL_PX), (30, 34, 40))
    pd = ImageDraw.Draw(pv)
    for ci in range(6):
        ox = lw + ci * CELL_PX
        pd.rectangle([ox, 0, ox + CELL_PX - 1, hh - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        pd.text((ox + CELL_PX // 2 - 8, 9), f"F{ci + 1}", fill=(248, 224, 150))
    for ri, (rlbl, rim) in enumerate(guide_rows):
        oy = hh + ri * CELL_PX
        pd.rectangle([0, oy, lw - 1, oy + CELL_PX - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        pd.text((16, oy + CELL_PX // 2 - 8), rlbl, fill=(248, 224, 150))
        pv.paste(rim, (lw, oy))
        for ci in range(6):
            ox = lw + ci * CELL_PX
            pd.rectangle([ox, oy, ox + CELL_PX - 1, oy + CELL_PX - 1], outline=(180, 172, 156))
    pv.save(os.path.join(ART_DIR, "m1b_v3_guides_preview.png"))

    # Playable 2x3 animated GIF (row 0 = Walk Down/Right/Up, row 1 = Run Down/Right/Up)
    anim_frames: list[Image.Image] = []
    for k in range(6):
        gf = Image.new("RGB", (3 * CELL_PX, 2 * CELL_PX), (30, 34, 40))
        gdr = ImageDraw.Draw(gf)
        for ri, (lbl, rim) in enumerate(guide_rows):
            gc = ri % 3
            gr = ri // 3
            ox, oy = gc * CELL_PX, gr * CELL_PX
            gf.paste(rim.crop((k * CELL_PX, 0, (k + 1) * CELL_PX, CELL_PX)), (ox, oy))
            gdr.rectangle([ox, oy, ox + CELL_PX - 1, oy + CELL_PX - 1], outline=(80, 86, 98))
            gdr.text((ox + 10, oy + 8), f"{lbl} F{k + 1}", fill=(40, 44, 52))
        anim_frames.append(gf)
    _save_gif(anim_frames, os.path.join(ART_DIR, "m1b_v3_guides_anim.gif"), fps=8)

    print("Prepared v3 master reference, 6 smooth gait guides, m1b_v3_guides_preview.png, and m1b_v3_guides_anim.gif in:", ART_DIR)


def _export_v3_locomotion_contact(idle: dict[str, Image.Image], walk: dict[str, list[Image.Image]], run: dict[str, list[Image.Image]]) -> None:
    zc = 4
    czc = CANVAS_ART * zc
    tile_c = _earth_tile(czc)
    rows_contact = [
        ("Idle (3-view)", [idle["down"], idle["left"], idle["right"], idle["up"], idle["down"], idle["right"]]),
        ("Walk Down 6f", walk["down"]),
        ("Walk Right 6f", walk["right"]),
        ("Walk Up 6f", walk["up"]),
        ("Run Down 6f", run["down"]),
        ("Run Right 6f", run["right"]),
        ("Run Up 6f", run["up"]),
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
    cs.save(os.path.join(ART_DIR, "m1b_v3_locomotion_contact.png"))


def _is_navy_jacket(arr: np.ndarray) -> np.ndarray:
    fg = arr[:, :, 3] > 0
    r = arr[:, :, 0].astype(np.int32)
    g = arr[:, :, 1].astype(np.int32)
    b = arr[:, :, 2].astype(np.int32)
    return fg & ((b - r) > 10) & (b >= 45) & (g >= 30)


def _find_collar_top(arr: np.ndarray) -> int:
    navy = _is_navy_jacket(arr)
    for y in range(24, 42):
        if int(np.sum(navy[y])) >= 2:
            return y
    # Fallback to narrowest neck row in 24..36
    fg = arr[:, :, 3] > 0
    best_y, best_w = 29, 999
    for y in range(24, 37):
        xs = np.where(fg[y])[0]
        if len(xs):
            w = int(xs.max() - xs.min() + 1)
            if w < best_w:
                best_w, best_y = w, y
    return best_y


def _is_tool_pixel(arr: np.ndarray) -> np.ndarray:
    """Matches opaque pixels whose RGB equals any prop/tool/water color in PALETTE_TOOLS_8."""
    fg = arr[:, :, 3] > 0
    tool_mask = np.zeros(arr.shape[:2], dtype=bool)
    for hx in PALETTE_TOOLS_8:
        r = int(hx[1:3], 16)
        g = int(hx[3:5], 16)
        b = int(hx[5:7], 16)
        tool_mask |= fg & (arr[:, :, 0] == r) & (arr[:, :, 1] == g) & (arr[:, :, 2] == b)
    return tool_mask


def _extract_idle_head_mask(idle_img: Image.Image, direction: str) -> tuple[np.ndarray, int, float]:
    """Extracts exact canonical head pixels from Master Idle down/right/up cleanly above the collar line."""
    arr = np.array(idle_img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    idle_collar_y = _find_collar_top(arr)
    navy = _is_navy_jacket(arr)
    yy, xx = np.indices((CANVAS_ART, CANVAS_ART))
    if direction == "right":
        head_mask = fg & ((yy < idle_collar_y) | ((yy <= idle_collar_y + 1) & (~navy) & (xx >= 30)))
    else:
        head_mask = fg & (yy < idle_collar_y)
    _, hxs = np.where(head_mask)
    idle_hcx = float(np.median(hxs)) if len(hxs) else 32.0
    return head_mask, idle_collar_y, idle_hcx


def _lock_head_from_idle(
    frames: list[Image.Image],
    idle_img: Image.Image,
    direction: str,
    sway_dx_seq: list[int] | None = None,
    bob_dy_seq: list[int] | None = None,
    crown_sway_dx_seq: list[int] | None = None,
    crown_cut_offset: int = 10,
    max_dx: int = 2,
    dy_range: tuple[int, int] = (-2, 2),
    preserve_tool_pixels: bool = False,
    anchor_to_collar: bool = False,
    palette: list[str] = PALETTE_24,
    keep_front_tool_over_head: bool = False,
) -> list[Image.Image]:
    """
    Replaces every moving frame's head pixel-for-pixel with the canonical Master Idle head anchored
    horizontally to the frame's collar center and vertically with subtle walk bob/bounce or collar
    tracking, keeping consistent expression while preserving tool pixels when enabled.
    """
    idle_arr = np.array(idle_img.convert("RGBA"), dtype=np.uint8)
    idle_ys = np.where(idle_arr[:, :, 3] > 0)[0]
    idle_y_top = int(idle_ys.min()) if len(idle_ys) else 6
    head_mask, idle_collar_y, idle_hcx = _extract_idle_head_mask(idle_img, direction)
    src_ys, src_xs = np.where(head_mask)
    _, idle_nxs = np.where(idle_arr[idle_collar_y:min(CANVAS_ART, idle_collar_y + 5), :, 3] > 0)
    idle_neck_cx = float(idle_nxs.mean()) if len(idle_nxs) else 32.0
    yy, xx = np.indices((CANVAS_ART, CANVAS_ART))

    locked: list[Image.Image] = []
    for fi, fr in enumerate(frames):
        fr_arr = np.array(fr.convert("RGBA"), dtype=np.uint8)
        frame_collar_y = _find_collar_top(fr_arr)
        fr_navy = _is_navy_jacket(fr_arr)
        sway = sway_dx_seq[fi] if sway_dx_seq else 0

        if not preserve_tool_pixels:
            fr_ys = np.where(fr_arr[:, :, 3] > 0)[0]
            frame_y_top = int(fr_ys.min()) if len(fr_ys) else idle_y_top
            collar_band = fr_arr[frame_collar_y:min(CANVAS_ART, frame_collar_y + 5), :, :]
            _, fr_nxs = np.where(collar_band[:, :, 3] > 0)
            frame_neck_cx = float(fr_nxs.mean()) if len(fr_nxs) else idle_neck_cx

            if direction == "right":
                r_lim = max(1, max_dx)
                base_dx = max(-r_lim, min(r_lim, int(round(frame_neck_cx - idle_neck_cx))))
            else:
                base_dx = max(-max_dx, min(max_dx, int(round(frame_neck_cx - idle_neck_cx))))

            dx = max(-max_dx, min(max_dx, base_dx + sway))
            if bob_dy_seq is not None:
                dy = bob_dy_seq[fi]
            elif anchor_to_collar:
                dy = max(dy_range[0], min(dy_range[1], frame_collar_y - idle_collar_y))
            else:
                dy = max(dy_range[0], min(dy_range[1], frame_y_top - idle_y_top))
            dy = max(dy, frame_collar_y - idle_collar_y)

            erase = (yy < frame_collar_y) | ((yy < idle_collar_y + dy) & (~fr_navy))
            if direction == "right":
                erase |= (yy >= frame_collar_y) & (yy <= idle_collar_y + dy + 1) & (~fr_navy) & (xx >= 30 + dx)
            fr_arr[erase] = 0

            dst_ys = src_ys + dy
            crown_sway = crown_sway_dx_seq[fi] if crown_sway_dx_seq else 0
            if crown_sway != 0:
                pix_dx = np.where(src_ys < idle_y_top + crown_cut_offset, dx + crown_sway, dx)
                dst_xs = src_xs + pix_dx
            else:
                dst_xs = src_xs + dx
            ok = (dst_ys >= 0) & (dst_ys < CANVAS_ART) & (dst_xs >= 0) & (dst_xs < CANVAS_ART)
            fr_arr[dst_ys[ok], dst_xs[ok]] = idle_arr[src_ys[ok], src_xs[ok]]
        else:
            from collections import deque

            def _dilate8(mask: np.ndarray) -> np.ndarray:
                out = np.zeros_like(mask)
                hc, wc = mask.shape
                for oy, ox in ((-1, 0), (1, 0), (0, -1), (0, 1), (-1, -1), (-1, 1), (1, -1), (1, 1)):
                    y0s, y1s = max(0, -oy), min(hc, hc - oy)
                    x0s, x1s = max(0, -ox), min(wc, wc - ox)
                    y0d, y1d = max(0, oy), min(hc, hc + oy)
                    x0d, x1d = max(0, ox), min(wc, wc + ox)
                    out[y0d:y1d, x0d:x1d] |= mask[y0s:y1s, x0s:x1s]
                return out

            fr_tool = _is_tool_pixel(fr_arr)
            dark_fg = (fr_arr[:, :, 3] > 0) & (fr_arr[:, :, 0] < 55) & (fr_arr[:, :, 1] < 55) & (fr_arr[:, :, 2] < 55)
            fr_tool_full = fr_tool | (_dilate8(fr_tool) & dark_fg)

            collar_y1 = min(CANVAS_ART, frame_collar_y + 5)
            _, fr_navy_nxs = np.where(fr_navy[frame_collar_y:collar_y1, :])
            if len(fr_navy_nxs):
                frame_neck_cx = float(fr_navy_nxs.mean())
            else:
                collar_fg = (fr_arr[frame_collar_y:collar_y1, :, 3] > 0) & (~fr_tool_full[frame_collar_y:collar_y1, :])
                _, fr_nxs = np.where(collar_fg)
                frame_neck_cx = float(fr_nxs.mean()) if len(fr_nxs) else idle_neck_cx

            crown_band = (fr_arr[:, :, 3] > 0) & (~fr_tool_full) & (np.abs(xx - frame_neck_cx) <= 12)
            c_ys = np.where(crown_band)[0]
            c_top = int(c_ys.min()) if len(c_ys) else idle_y_top
            crown_xs = np.where(crown_band & (yy >= c_top) & (yy <= c_top + 7))[1]
            raw_crown_cx = float(np.median(crown_xs)) if len(crown_xs) else frame_neck_cx

            if direction in ("down", "up"):
                dx = max(-3, min(3, int(round(raw_crown_cx - idle_hcx)) + sway))
            else:
                temp_fg = (
                    (fr_arr[:, :, 3] > 0)
                    & (~fr_tool_full)
                    & (xx >= frame_neck_cx - 10)
                    & (xx <= frame_neck_cx + 16)
                )
                t_ys = np.where(temp_fg)[0]
                t_top = int(t_ys.min()) if len(t_ys) else idle_y_top
                raw_head_xs = np.where(temp_fg & (yy >= t_top) & (yy <= t_top + 12))[1]
                raw_head_cx = float(np.median(raw_head_xs)) if len(raw_head_xs) else frame_neck_cx
                dx = max(-max_dx, min(max_dx, int(round(raw_head_cx - idle_hcx)) + sway))

            head_top_fg = (fr_arr[:, :, 3] > 0) & (~fr_tool_full) & (np.abs(xx - (idle_neck_cx + dx)) <= 10)
            h_ys = np.where(head_top_fg)[0]
            frame_y_top = int(h_ys.min()) if len(h_ys) else idle_y_top
            if bob_dy_seq is not None:
                dy = bob_dy_seq[fi]
            else:
                dy = max(dy_range[0], min(dy_range[1], frame_y_top - idle_y_top))

            dst_ys = src_ys + dy
            crown_sway = crown_sway_dx_seq[fi] if crown_sway_dx_seq else 0
            if crown_sway != 0:
                pix_dx = np.where(src_ys < idle_y_top + crown_cut_offset, dx + crown_sway, dx)
                dst_xs = src_xs + pix_dx
            else:
                dst_xs = src_xs + dx
            ok = (dst_ys >= 0) & (dst_ys < CANVAS_ART) & (dst_xs >= 0) & (dst_xs < CANVAS_ART)

            dst_head_mask = np.zeros((CANVAS_ART, CANVAS_ART), dtype=bool)
            dst_head_mask[dst_ys[ok], dst_xs[ok]] = True
            erase = dst_head_mask.copy()
            if np.any(dst_head_mask):
                dys, dxs = np.where(dst_head_mask)
                dst_ymin, dst_ymax = int(dys.min()), int(dys.max())
                dst_xmin, dst_xmax = int(dxs.min()), int(dxs.max())
                collar_limit = idle_collar_y + dy + 2
                outside_head = (fr_arr[:, :, 3] > 0) & (~dst_head_mask) & (~fr_navy) & (yy <= collar_limit)
                vis_oh = np.zeros_like(outside_head)
                ohy, ohx = np.where(outside_head)
                for sy, sx in zip(ohy.tolist(), ohx.tolist()):
                    if vis_oh[sy, sx]:
                        continue
                    q = deque([(sy, sx)])
                    vis_oh[sy, sx] = True
                    comp: list[tuple[int, int]] = []
                    cy_min = cy_max = sy
                    cx_min = cx_max = sx
                    tool_cnt = 0
                    while q:
                        cy, cx = q.popleft()
                        comp.append((cy, cx))
                        if cy < cy_min:
                            cy_min = cy
                        if cy > cy_max:
                            cy_max = cy
                        if cx < cx_min:
                            cx_min = cx
                        if cx > cx_max:
                            cx_max = cx
                        if fr_tool[cy, cx]:
                            tool_cnt += 1
                        for ny in range(max(0, cy - 1), min(CANVAS_ART, cy + 2)):
                            for nx in range(max(0, cx - 1), min(CANVAS_ART, cx + 2)):
                                if not vis_oh[ny, nx] and outside_head[ny, nx]:
                                    vis_oh[ny, nx] = True
                                    q.append((ny, nx))
                    if (
                        cy_max < collar_limit
                        and tool_cnt < 4
                        and cx_min >= dst_xmin - 3
                        and cx_max <= dst_xmax + 3
                        and cy_min >= dst_ymin - 3
                    ):
                        for cy, cx in comp:
                            erase[cy, cx] = True
                if direction == "down":
                    is_skin = (fr_arr[:, :, 3] > 0) & (fr_arr[:, :, 0] > 160) & (fr_arr[:, :, 1] > 95) & (fr_arr[:, :, 2] < 140)
                    touches_head = _dilate8(dst_head_mask)
                    erase |= (
                        (yy >= idle_y_top + dy + 8)
                        & (yy <= idle_collar_y + dy - 1)
                        & (xx >= dst_xmin - 1)
                        & (xx <= dst_xmax + 1)
                        & (~fr_navy)
                        & (~fr_tool)
                        & (is_skin | (dark_fg & touches_head))
                    )
                    vis_sk = np.zeros_like(is_skin)
                    sky, skx = np.where(
                        is_skin
                        & (yy >= idle_collar_y + dy)
                        & (yy <= idle_collar_y + dy + 1)
                        & (xx >= dst_xmin + 1)
                        & (xx <= dst_xmax - 1)
                    )
                    for sy, sx in zip(sky.tolist(), skx.tolist()):
                        if vis_sk[sy, sx]:
                            continue
                        q = deque([(sy, sx)])
                        vis_sk[sy, sx] = True
                        scomp: list[tuple[int, int]] = []
                        max_sy = sy
                        while q:
                            cy, cx = q.popleft()
                            scomp.append((cy, cx))
                            if cy > max_sy:
                                max_sy = cy
                            for ny in range(max(0, cy - 1), min(CANVAS_ART, cy + 2)):
                                for nx in range(max(0, cx - 1), min(CANVAS_ART, cx + 2)):
                                    if not vis_sk[ny, nx] and is_skin[ny, nx]:
                                        vis_sk[ny, nx] = True
                                        q.append((ny, nx))
                        if max_sy <= idle_collar_y + dy + 2:
                            for cy, cx in scomp:
                                erase[cy, cx] = True
            raw_orig = fr_arr.copy() if keep_front_tool_over_head else None
            fr_arr[erase] = 0
            fr_arr[dst_ys[ok], dst_xs[ok]] = idle_arr[src_ys[ok], src_xs[ok]]

            if keep_front_tool_over_head and raw_orig is not None:
                fr_tool_large = np.zeros_like(fr_tool)
                vis = np.zeros_like(fr_tool)
                ty, tx = np.where(fr_tool)
                for sy, sx in zip(ty.tolist(), tx.tolist()):
                    if vis[sy, sx]:
                        continue
                    q = deque([(sy, sx)])
                    vis[sy, sx] = True
                    comp: list[tuple[int, int]] = []
                    while q:
                        cy, cx = q.popleft()
                        comp.append((cy, cx))
                        for ny in range(max(0, cy - 1), min(CANVAS_ART, cy + 2)):
                            for nx in range(max(0, cx - 1), min(CANVAS_ART, cx + 2)):
                                if not vis[ny, nx] and fr_tool[ny, nx]:
                                    vis[ny, nx] = True
                                    q.append((ny, nx))
                    if len(comp) >= 6:
                        for cy, cx in comp:
                            fr_tool_large[cy, cx] = True
                fr_tool_large_full = fr_tool_large | (_dilate8(fr_tool_large) & dark_fg)
                tool_overlay = fr_tool_large_full & (raw_orig[:, :, 3] > 0)
                fr_arr[tool_overlay] = raw_orig[tool_overlay]

            if np.any(dst_head_mask):
                for y in range(max(1, idle_collar_y + dy - 1), min(CANVAS_ART - 1, idle_collar_y + dy + 2)):
                    for x in range(max(0, dst_xmin + 1), min(CANVAS_ART, dst_xmax)):
                        if (
                            fr_arr[y, x, 3] == 0
                            and np.any(fr_arr[max(0, y - 2):y, x, 3] > 0)
                            and np.any(fr_arr[y + 1:min(CANVAS_ART, y + 3), x, 3] > 0)
                        ):
                            sy_s, sx_s = y - dy, x - dx
                            if 0 <= sy_s < CANVAS_ART and 0 <= sx_s < CANVAS_ART and idle_arr[sy_s, sx_s, 3] > 0:
                                fr_arr[y, x] = idle_arr[sy_s, sx_s]
                            elif fr_arr[y + 1, x, 3] > 0:
                                fr_arr[y, x] = fr_arr[y + 1, x]
                            elif y + 2 < CANVAS_ART and fr_arr[y + 2, x, 3] > 0:
                                fr_arr[y, x] = fr_arr[y + 2, x]

        clean = _fill_enclosed_pinholes(Image.fromarray(fr_arr))
        snapped = snap_to_palette(clean, palette)
        if preserve_tool_pixels:
            sa = np.array(snapped.convert("RGBA"), dtype=np.uint8)
            sfg = sa[:, :, 3] > 0
            padded_bg = np.pad(~sfg, 1, constant_values=True)
            outer_bnd = sfg & (
                padded_bg[:-2, 1:-1] | padded_bg[2:, 1:-1] | padded_bg[1:-1, :-2] | padded_bg[1:-1, 2:]
            )
            is_white = (sa[:, :, 0] == 242) & (sa[:, :, 1] == 236) & (sa[:, :, 2] == 228)
            halo = outer_bnd & (~dst_head_mask) & is_white
            if np.any(halo):
                sa[halo] = [180, 192, 204, 255]
                snapped = Image.fromarray(sa)
        snapped = seal_missing_outline(snapped)
        locked.append(snapped)
    return locked


def build_v3_locomotion() -> None:
    os.makedirs(PLAYER_OUT_DIR, exist_ok=True)
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    idle, master_hws = _load_v3_idle()

    walk_bob = [1, 0, 0, 1, 0, 0]
    walk_sway = [-1, 0, 0, 1, 0, 0]

    walk = {
        "down": _lock_head_from_idle(
            _symmetrize_fb_walk(_slice_v3_strip(_find_latest_artifact("raw_v3_walk_down_6f"), PALETTE_24, tag="v3_walk_down")),
            idle["down"],
            "down",
            sway_dx_seq=None,
            bob_dy_seq=walk_bob,
            crown_sway_dx_seq=walk_sway,
        ),
        "right": _lock_head_from_idle(
            _slice_v3_strip(_find_latest_artifact("raw_v3_walk_right_6f"), PALETTE_24, tag="v3_walk_right"),
            idle["right"],
            "right",
        ),
        "up": _lock_head_from_idle(
            _symmetrize_fb_walk(_slice_v3_strip(_find_latest_artifact("raw_v3_walk_up_6f"), PALETTE_24, tag="v3_walk_up")),
            idle["up"],
            "up",
            sway_dx_seq=walk_sway,
            bob_dy_seq=walk_bob,
        ),
    }
    walk["left"] = _mirror_lr(walk["right"])

    run = {
        "down": _lock_head_from_idle(
            _symmetrize_fb_walk(_slice_v3_strip(_find_latest_artifact("raw_v3_run_down_6f"), PALETTE_24, tag="v3_run_down")),
            idle["down"],
            "down",
        ),
        "right": _lock_head_from_idle(
            _slice_v3_strip(_find_latest_artifact("raw_v3_run_right_6f"), PALETTE_24, tag="v3_run_right"),
            idle["right"],
            "right",
        ),
        "up": _lock_head_from_idle(
            _symmetrize_fb_walk(_slice_v3_strip(_find_latest_artifact("raw_v3_run_up_6f"), PALETTE_24, tag="v3_run_up")),
            idle["up"],
            "up",
        ),
    }
    run["left"] = _mirror_lr(run["right"])

    errors: list[str] = []
    for d in ("down", "left", "right", "up"):
        errors.extend(audit_strip_proportions(f"walk_{d}", walk[d], master_hws[d], mode="locomotion", strict=False))
        errors.extend(audit_strip_proportions(f"run_{d}", run[d], master_hws[d], mode="locomotion", strict=False))
        for seq_lbl, seq in (("walk", walk[d]), ("run", run[d])):
            for fi, fr in enumerate(seq):
                nc = _count_unique_colors(fr)
                if nc > 24:
                    errors.append(f"{seq_lbl}_{d} f{fi}: unique_colors={nc} > 24")
    if errors:
        raise RuntimeError("v3 Locomotion audit failed:\n  - " + "\n  - ".join(errors))

    # Export ONLY the 3 locomotion PNG sheets (preserve existing Sit/Till/Water/Harvest sheets until user approves Phase A)
    walk_sheet = _pack_sheet([
        [idle["down"]] + walk["down"],
        [idle["left"]] + walk["left"],
        [idle["right"]] + walk["right"],
        [idle["up"]] + walk["up"],
    ])
    walk_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_walk_sheet.png"))

    run_6f_sheet = _pack_sheet([run["down"], run["left"], run["right"], run["up"]])
    run_6f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_6f_sheet.png"))

    run_4f_sheet = _pack_sheet([
        [run["down"][0], run["down"][1], run["down"][3], run["down"][4]],
        [run["left"][0], run["left"][1], run["left"][3], run["left"][4]],
        [run["right"][0], run["right"][1], run["right"][3], run["right"][4]],
        [run["up"][0], run["up"][1], run["up"][3], run["up"][4]],
    ])
    assert run_4f_sheet.size == (1024, 1024)
    run_4f_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_run_sheet.png"))

    _export_locomotion_visuals(idle, walk, run)
    _export_v3_locomotion_contact(idle, walk, run)
    print("Exported v3 Idle+Walk+Run sheets (locked <=24 colors) & QA showcase visuals cleanly!")


def _unpack_sheet_rows(path: str) -> list[list[Image.Image]]:
    im = Image.open(path).convert("RGBA")
    cols = im.size[0] // CELL_PX
    rows = im.size[1] // CELL_PX
    out: list[list[Image.Image]] = []
    for r in range(rows):
        row_imgs: list[Image.Image] = []
        for c in range(cols):
            cell = im.crop((c * CELL_PX, r * CELL_PX, (c + 1) * CELL_PX, (r + 1) * CELL_PX))
            row_imgs.append(cell.resize((CANVAS_ART, CANVAS_ART), Image.Resampling.NEAREST))
        out.append(row_imgs)
    return out


def _export_v3_actions_visuals(
    idle: dict[str, Image.Image],
    sit: dict[str, Image.Image],
    till: dict[str, list[Image.Image]],
    water: dict[str, list[Image.Image]],
    harvest: dict[str, list[Image.Image]],
) -> None:
    # 1. m1b_v3_actions_contact.png (10 rows x 6 cols)
    zc = 4
    czc = CANVAS_ART * zc
    tile_c = _earth_tile(czc)
    rows_contact = [
        ("Sit (4-dir)", [sit["down"], sit["left"], sit["right"], sit["up"], sit["down"], sit["right"]]),
        ("Till Down 6f", till["down"]),
        ("Till Right 6f", till["right"]),
        ("Till Up 6f", till["up"]),
        ("Water Down 6f", water["down"]),
        ("Water Right 6f", water["right"]),
        ("Water Up 6f", water["up"]),
        ("Harvest Down 6f", harvest["down"]),
        ("Harvest Right 6f", harvest["right"]),
        ("Harvest Up 6f", harvest["up"]),
    ]
    lw = 186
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
    cs.save(os.path.join(ART_DIR, "m1b_v3_actions_contact.png"))

    # 2. m1b_anim_farming_right.gif
    z_g = 5
    cz = CANVAS_ART * z_g
    soil_dry = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/soil_tilled.png")).convert("RGBA")
    crop_tom = Image.open(os.path.join(ROOT, "assets/sprites_2d/farm/crop_mature_tomato.png")).convert("RGBA")
    earth = Image.open(os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")).convert("RGBA").crop((0, 0, 256, 256))
    tile_farm = earth.resize((cz + 72, cz + 44), Image.Resampling.NEAREST).convert("RGB")
    soil_z = soil_dry.resize((44 * z_g, 42 * z_g), Image.Resampling.NEAREST)
    crop_z = crop_tom.resize((38 * z_g, 38 * z_g), Image.Resampling.NEAREST)
    farm_gif: list[Image.Image] = []
    for fi in range(6):
        can = Image.new("RGB", ((cz + 72) * 3, cz + 44), (34, 38, 44))
        dr = ImageDraw.Draw(can)
        for ci, (lbl, seq, has_crop) in enumerate((("TILL (Hoe)", till["right"], False), ("WATER (Can)", water["right"], False), ("HARVEST (Sickle)", harvest["right"], True))):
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

    # 3. m1b_v2_all_directions_audit.png (reading on-disk walk/run so manual edits stay intact!)
    disk_walk = _unpack_sheet_rows(os.path.join(PLAYER_OUT_DIR, "player_walk_sheet.png"))
    disk_run = _unpack_sheet_rows(os.path.join(PLAYER_OUT_DIR, "player_run_6f_sheet.png"))
    audit_rows = [
        ("IDLE", [idle["down"], idle["right"], idle["up"]]),
        ("SIT", [sit["down"], sit["right"], sit["up"]]),
        ("WALK (F1)", [disk_walk[0][1], disk_walk[2][1], disk_walk[3][1]]),
        ("RUN (F1)", [disk_run[0][0], disk_run[2][0], disk_run[3][0]]),
        ("TILL (F1)", [till["down"][0], till["right"][0], till["up"][0]]),
        ("WATER (F3)", [water["down"][2], water["right"][2], water["up"][2]]),
        ("HARVEST (F1)", [harvest["down"][0], harvest["right"][0], harvest["up"][0]]),
    ]
    za = 4
    cza = CANVAS_ART * za
    tile_a = _earth_tile(cza)
    lwa = 152
    ag = Image.new("RGB", (lwa + cza * 3, 34 + cza * len(audit_rows)), (30, 34, 40))
    agd = ImageDraw.Draw(ag)
    for ci, cname in enumerate(("DOWN", "RIGHT", "UP")):
        ox = lwa + ci * cza
        agd.rectangle([ox, 0, ox + cza - 1, 33], fill=(34, 38, 46), outline=(72, 78, 90))
        agd.text((ox + cza // 2 - 20, 10), cname, fill=(248, 224, 150))
    for ri, (rlbl, seq3) in enumerate(audit_rows):
        oy = 34 + ri * cza
        agd.rectangle([0, oy, lwa - 1, oy + cza - 1], fill=(34, 38, 46), outline=(72, 78, 90))
        agd.text((16, oy + cza // 2 - 8), rlbl, fill=(248, 224, 150))
        for ci, sp in enumerate(seq3):
            ox = lwa + ci * cza
            ag.paste(tile_a, (ox, oy))
            sz = sp.resize((cza, cza), Image.Resampling.NEAREST)
            ag.paste(sz, (ox, oy), sz)
            agd.rectangle([ox, oy, ox + cza - 1, oy + cza - 1], outline=(72, 78, 90))
        _draw_anatomical_rulers(agd, lwa, lwa + cza * 3 - 1, oy, za)
    ag.save(os.path.join(ART_DIR, "m1b_v2_all_directions_audit.png"))


def _build_v3_sit_dict(idle: dict[str, Image.Image]) -> tuple[dict[str, Image.Image], Image.Image]:
    sit_cells = _slice_v3_strip(
        _find_latest_artifact("raw_v3_sit_3view"),
        PALETTE_32,
        expected_rows=1,
        expected_cols=3,
        expected_art_h=51.0,
        max_p=16.0,
        height_percentile=50.0,
        keep_detached_near_dist=16,
        tag="v3_sit",
    )
    if len(sit_cells) != 3:
        raise RuntimeError(f"Expected 3 views from raw_v3_sit_3view, got {len(sit_cells)}")
    sit = {
        "down": _lock_head_from_idle(
            [sit_cells[0]], idle["down"], "down", max_dx=3, dy_range=(-2, 8), preserve_tool_pixels=True, anchor_to_collar=True, palette=PALETTE_32
        )[0],
        "right": _lock_head_from_idle(
            [sit_cells[1]], idle["right"], "right", max_dx=3, dy_range=(-2, 8), preserve_tool_pixels=True, anchor_to_collar=True, palette=PALETTE_32
        )[0],
        "up": _lock_head_from_idle(
            [sit_cells[2]], idle["up"], "up", max_dx=3, dy_range=(-2, 8), preserve_tool_pixels=True, anchor_to_collar=True, palette=PALETTE_32
        )[0],
    }
    sit["left"] = sit["right"].transpose(Image.Transpose.FLIP_LEFT_RIGHT)

    errors: list[str] = []
    for d in ("down", "left", "right", "up"):
        sm = _measure_frame_metrics(sit[d])
        snc = _count_unique_colors(sit[d])
        print(f"  [AUDIT sit_{d:10s}] h={sm['h']} (y={sm['y_top']}..{sm['y_bot']}) hw={sm['head_w']} colors={snc} pale={sm['outer_pale']}")
        if sm["outer_pale"] > 4:
            errors.append(f"sit_{d}: outer_pale={sm['outer_pale']} > 4")
        if snc > 32:
            errors.append(f"sit_{d}: unique_colors={snc} > 32")
    if errors:
        raise RuntimeError("v3 Sit audit failed:\n  - " + "\n  - ".join(errors))

    sit_sheet = _pack_sheet([[sit["down"], sit["left"], sit["right"], sit["up"]]])
    sit_arr = np.array(sit_sheet.crop((0, 0, 256, 256)))
    sy_pts = np.where(sit_arr[:, :, 3] > 20)[0]
    sit_span = int(sy_pts.max() - sy_pts.min() + 1)
    print(f"player_sit_sheet col 0 PNG height span: {sit_span} px (test requires >= 190)")
    if sit_span < 190:
        raise RuntimeError(f"player_sit_sheet col 0 height {sit_span} < 190!")
    return sit, sit_sheet


def build_v3_sit() -> None:
    os.makedirs(PLAYER_OUT_DIR, exist_ok=True)
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    idle, _ = _load_v3_idle()
    sit, sit_sheet = _build_v3_sit_dict(idle)
    sit_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_sit_sheet.png"))

    zoom = 5
    cw = CANVAS_ART * zoom
    tile = _earth_tile(cw)
    prev = Image.new("RGB", (cw * 4, cw + 36), (34, 38, 44))
    pdraw = ImageDraw.Draw(prev)
    for ci, d in enumerate(("down", "left", "right", "up")):
        ox = ci * cw
        prev.paste(tile, (ox, 36))
        sp_z = sit[d].resize((cw, cw), Image.Resampling.NEAREST)
        prev.paste(sp_z, (ox, 36), sp_z)
        pdraw.rectangle([ox, 0, ox + cw - 1, cw + 35], outline=(80, 86, 98))
        pdraw.text((ox + 14, 10), f"Sit {d.title()}", fill=(248, 224, 150))
    _draw_anatomical_rulers(pdraw, 0, cw * 4 - 1, 36, zoom)
    prev.save(os.path.join(ART_DIR, "m1b_v3_sit_preview.png"))
    print("Exported v3 player_sit_sheet.png (locked <=32 colors) & m1b_v3_sit_preview.png cleanly!")


def build_v3_actions() -> None:
    os.makedirs(PLAYER_OUT_DIR, exist_ok=True)
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    idle, master_hws = _load_v3_idle()
    sit, sit_sheet = _build_v3_sit_dict(idle)

    till = {}
    for d in ("down", "right", "up"):
        raw = _slice_v3_strip(
            _find_latest_artifact(f"raw_v3_till_{d}_6f"),
            PALETTE_32,
            height_percentile=40.0,
            period_frame_indices=[0, 5],
            keep_detached_near_dist=44,
            tag=f"v3_till_{d}",
        )
        till[d] = _lock_head_from_idle(
            raw,
            idle[d],
            d,
            max_dx=6,
            dy_range=(-3, 12),
            preserve_tool_pixels=True,
            anchor_to_collar=True,
            palette=PALETTE_32,
            keep_front_tool_over_head=(d == "right"),
        )
    till["left"] = _mirror_lr(till["right"])

    water = {}
    for d in ("down", "right", "up"):
        raw = _slice_v3_strip(
            _find_latest_artifact(f"raw_v3_water_{d}_6f"),
            PALETTE_32,
            height_percentile=50.0,
            keep_detached_near_dist=28 if d == "right" else 44,
            tag=f"v3_water_{d}",
        )
        locked_w = _lock_head_from_idle(
            raw, idle[d], d, max_dx=6, dy_range=(-3, 12), preserve_tool_pixels=True, anchor_to_collar=True, palette=PALETTE_32
        )
        if d == "right":
            yy_w, xx_w = np.indices((CANVAS_ART, CANVAS_ART))
            cleaned_w: list[Image.Image] = []
            for wf in locked_w:
                wa = np.array(wf.convert("RGBA"), dtype=np.uint8)
                is_cyan = (wa[:, :, 3] > 0) & (wa[:, :, 2].astype(np.int32) - wa[:, :, 0].astype(np.int32) > 40) & (wa[:, :, 2] > 180)
                wa[(xx_w < 26) & (yy_w > 44) & is_cyan] = 0
                cleaned_w.append(Image.fromarray(wa))
            cleaned_w[5] = cleaned_w[0].copy()
            water[d] = cleaned_w
        else:
            water[d] = locked_w
    water["left"] = _mirror_lr(water["right"])

    harvest = {}
    for d in ("down", "right", "up"):
        raw = _slice_v3_strip(
            _find_latest_artifact(f"raw_v3_harvest_{d}_6f"),
            PALETTE_32,
            height_percentile=40.0,
            period_frame_indices=[0, 5],
            keep_detached_near_dist=44,
            tag=f"v3_harvest_{d}",
        )
        harvest[d] = _lock_head_from_idle(
            raw, idle[d], d, max_dx=6, dy_range=(-3, 12), preserve_tool_pixels=True, anchor_to_collar=True, palette=PALETTE_32
        )
    harvest["left"] = _mirror_lr(harvest["right"])

    errors: list[str] = []
    for act_name, act_map in (("till", till), ("water", water), ("harvest", harvest)):
        for d in ("down", "left", "right", "up"):
            errors.extend(audit_strip_proportions(f"{act_name}_{d}", act_map[d], master_hws[d], mode="farming", strict=False))
            for fi, fr in enumerate(act_map[d]):
                nc = _count_unique_colors(fr)
                if nc > 32:
                    errors.append(f"{act_name}_{d} f{fi}: unique_colors={nc} > 32")
    if errors:
        raise RuntimeError("v3 Actions audit failed:\n  - " + "\n  - ".join(errors))

    # Export ONLY the 4 action sheets (never overwrite player_walk_sheet.png or player_run*_sheet.png!)
    sit_sheet.save(os.path.join(PLAYER_OUT_DIR, "player_sit_sheet.png"))
    _pack_sheet([till["down"], till["left"], till["right"], till["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_till_sheet.png"))
    _pack_sheet([water["down"], water["left"], water["right"], water["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_water_sheet.png"))
    _pack_sheet([harvest["down"], harvest["left"], harvest["right"], harvest["up"]]).save(os.path.join(PLAYER_OUT_DIR, "player_harvest_sheet.png"))

    _export_v3_actions_visuals(idle, sit, till, water, harvest)
    print("Exported v3 Sit+Till+Water+Harvest sheets (locked <=32 colors) & QA showcase visuals cleanly!")


def main() -> None:
    parser = argparse.ArgumentParser()
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--v2-prep", action="store_true")
    group.add_argument("--v2-check-master", action="store_true")
    group.add_argument("--v2-check-locomotion", action="store_true")
    group.add_argument("--v2-build", action="store_true")
    group.add_argument("--v3-prep", action="store_true")
    group.add_argument("--v3-prep-actions", action="store_true")
    group.add_argument("--v3-build-locomotion", action="store_true")
    group.add_argument("--v3-build-sit", action="store_true")
    group.add_argument("--v3-build-actions", action="store_true")
    args = parser.parse_args()
    if args.v2_prep:
        generate_v2_prep_assets()
    elif args.v2_check_master:
        check_v2_master()
    elif args.v2_check_locomotion:
        check_v2_locomotion()
    elif args.v2_build:
        build_v2_all()
    elif args.v3_prep:
        generate_v3_prep_assets()
    elif args.v3_prep_actions:
        generate_v3_action_guides()
    elif args.v3_build_locomotion:
        build_v3_locomotion()
    elif args.v3_build_sit:
        build_v3_sit()
    else:
        build_v3_actions()


if __name__ == "__main__":
    main()
