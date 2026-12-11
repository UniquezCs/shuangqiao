#!/usr/bin/env python3
"""Generate an explicit 2x4 layer-occlusion biomechanical pose guide for right-facing walk sheets."""
from __future__ import annotations

import argparse
import math
from pathlib import Path

from PIL import Image, ImageDraw

REPO_ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT = (
    REPO_ROOT
    / "assets"
    / "sprites_handdrawn"
    / "player"
    / "source"
    / "walk_side_right_v3_pose_guide.png"
)

CELL = 512

OUTLINE = (32, 27, 22)
NEAR_LEG = (110, 99, 86)
FAR_LEG = (59, 52, 45)
NEAR_SHOE = (78, 70, 62)
FAR_SHOE = (42, 38, 34)
NEAR_ARM = (91, 122, 150)
FAR_ARM = (58, 80, 102)
NEAR_HAND = (232, 184, 146)
FAR_HAND = (197, 147, 111)
TORSO = (84, 112, 138)
HEAD = (232, 186, 148)
HAIR = (72, 56, 42)


def _pt_from_angle(origin: tuple[float, float], length: float, deg_from_down: float) -> tuple[float, float]:
    rad = math.radians(deg_from_down)
    return (origin[0] + length * math.sin(rad), origin[1] + length * math.cos(rad))


def _capsule(
    d: ImageDraw.ImageDraw,
    p0: tuple[float, float],
    p1: tuple[float, float],
    radius: int,
    fill: tuple[int, int, int],
    outline: tuple[int, int, int] = OUTLINE,
    ow: int = 3,
) -> None:
    x0, y0 = p0
    x1, y1 = p1
    dx, dy = x1 - x0, y1 - y0
    dist = math.hypot(dx, dy)
    if dist < 1e-3:
        d.ellipse([x0 - radius, y0 - radius, x0 + radius, y0 + radius], fill=fill, outline=outline, width=ow)
        return
    nx, ny = -dy / dist, dx / dist
    poly_out = [
        (x0 + nx * (radius + ow), y0 + ny * (radius + ow)),
        (x1 + nx * (radius + ow), y1 + ny * (radius + ow)),
        (x1 - nx * (radius + ow), y1 - ny * (radius + ow)),
        (x0 - nx * (radius + ow), y0 - ny * (radius + ow)),
    ]
    d.ellipse([x0 - radius - ow, y0 - radius - ow, x0 + radius + ow, y0 + radius + ow], fill=outline)
    d.ellipse([x1 - radius - ow, y1 - radius - ow, x1 + radius + ow, y1 + radius + ow], fill=outline)
    d.polygon(poly_out, fill=outline)
    poly_in = [
        (x0 + nx * radius, y0 + ny * radius),
        (x1 + nx * radius, y1 + ny * radius),
        (x1 - nx * radius, y1 - ny * radius),
        (x0 - nx * radius, y0 - ny * radius),
    ]
    d.ellipse([x0 - radius, y0 - radius, x0 + radius, y0 + radius], fill=fill)
    d.ellipse([x1 - radius, y1 - radius, x1 + radius, y1 + radius], fill=fill)
    d.polygon(poly_in, fill=fill)


def _draw_shoe(
    d: ImageDraw.ImageDraw,
    ankle: tuple[float, float],
    toe_lift_deg: float,
    fill_shoe: tuple[int, int, int],
) -> None:
    ax, ay = ankle
    rad = math.radians(toe_lift_deg)
    ca, sa = math.cos(rad), math.sin(rad)
    pts = [(-10, -4), (24, 0), (26, 11), (-11, 11)]
    rpts = [(ax + x * ca - y * sa, ay + x * sa + y * ca) for (x, y) in pts]
    d.polygon(rpts, fill=fill_shoe, outline=OUTLINE, width=3)


def _draw_arm(
    d: ImageDraw.ImageDraw,
    shoulder: tuple[float, float],
    sh_deg: float,
    el_deg: float,
    fill_arm: tuple[int, int, int],
    fill_hand: tuple[int, int, int],
) -> None:
    elbow = _pt_from_angle(shoulder, 44, sh_deg)
    wrist = _pt_from_angle(elbow, 38, sh_deg + el_deg)
    _capsule(d, shoulder, elbow, 12, fill_arm)
    _capsule(d, elbow, wrist, 11, fill_arm)
    d.ellipse([wrist[0] - 9, wrist[1] - 6, wrist[0] + 9, wrist[1] + 12], fill=fill_hand, outline=OUTLINE, width=3)


def _draw_leg(
    d: ImageDraw.ImageDraw,
    hip: tuple[float, float],
    thigh_deg: float,
    shin_deg: float,
    shoe_deg: float,
    fill_leg: tuple[int, int, int],
    fill_shoe: tuple[int, int, int],
) -> None:
    knee = _pt_from_angle(hip, 52, thigh_deg)
    ankle = _pt_from_angle(knee, 52, shin_deg)
    _capsule(d, hip, knee, 15, fill_leg)
    _capsule(d, knee, ankle, 13, fill_leg)
    _draw_shoe(d, ankle, shoe_deg, fill_shoe)


def generate_pose_guide(out_path: Path) -> None:
    """Render 2x4 right-facing pose guide with strict FAR->NEAR occlusion and opposite arm-leg swing."""
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas = Image.new("RGB", (4 * CELL, 2 * CELL), (240, 240, 240))
    draw = ImageDraw.Draw(canvas)

    # (label, bob_y, far_arm(sh, el), far_leg(th, shin, shoe), near_leg(th, shin, shoe), near_arm(sh, el))
    poses = [
        ("1: IDLE", 0, (4, 4), (4, 2, 0), (-3, -1, 0), (-2, 4)),
        ("2: F1 ContactA (NEAR fwd, NEAR arm back)", 2, (16, 12), (-14, -18, 12), (14, 10, 0), (-17, 6)),
        ("3: F2 DownA (NEAR planted, FAR trails)", 5, (5, 8), (-12, -16, 8), (0, 0, 0), (-3, 6)),
        ("4: F3 PassingA (NEAR flat, FAR lifts fwd)", -2, (-5, 8), (15, -22, 6), (0, 0, 0), (5, 8)),
        ("5: IDLE", 0, (4, 4), (4, 2, 0), (-3, -1, 0), (-2, 4)),
        ("6: F4 ContactB (FAR fwd, NEAR back+arm fwd)", 2, (-16, 6), (14, 10, 0), (-14, -18, 12), (17, 10)),
        ("7: F5 DownB (FAR planted, NEAR trails)", 5, (-4, 6), (0, 0, 0), (-12, -16, 8), (4, 8)),
        ("8: F6 PassingB (FAR flat, NEAR lifts fwd)", -2, (4, 8), (0, 0, 0), (16, -22, 6), (-5, 8)),
    ]

    for idx, (label, bob_y, fa, fl, nl, na) in enumerate(poses):
        r, c = divmod(idx, 4)
        ox, oy = c * CELL, r * CELL
        draw.rectangle([ox + 1, oy + 1, ox + CELL - 2, oy + CELL - 2], outline=(200, 200, 200), width=2)
        draw.rectangle([ox, oy, ox + CELL - 1, oy + 28], fill=(45, 48, 56))
        draw.text((ox + 12, oy + 8), label, fill=(245, 245, 245))
        draw.line([ox + 80, oy + 441, ox + CELL - 80, oy + 441], fill=(210, 175, 175), width=2)

        cx = ox + 256
        head_cy = oy + 145 + bob_y
        torso_top = oy + 216 + bob_y
        torso_bot = oy + 328 + bob_y
        hip_near = (cx - 2, torso_bot - 4)
        hip_far = (cx + 8, torso_bot - 6)
        sh_near = (cx - 6, torso_top + 16)
        sh_far = (cx + 12, torso_top + 16)

        _draw_arm(draw, sh_far, fa[0], fa[1], FAR_ARM, FAR_HAND)
        _draw_leg(draw, hip_far, fl[0], fl[1], fl[2], FAR_LEG, FAR_SHOE)
        draw.rounded_rectangle([cx - 34, torso_top, cx + 34, torso_bot], radius=16, fill=TORSO, outline=OUTLINE, width=3)
        draw.ellipse([cx - 56, head_cy - 68, cx + 58, head_cy + 68], fill=HEAD, outline=OUTLINE, width=3)
        draw.arc([cx - 58, head_cy - 70, cx + 58, head_cy + 45], start=150, end=355, fill=HAIR, width=22)
        draw.ellipse([cx + 22, head_cy - 12, cx + 34, head_cy + 4], fill=(28, 22, 18))
        _draw_leg(draw, hip_near, nl[0], nl[1], nl[2], NEAR_LEG, NEAR_SHOE)
        _draw_arm(draw, sh_near, na[0], na[1], NEAR_ARM, NEAR_HAND)

    canvas.save(out_path)
    print(f"WROTE POSE GUIDE: {out_path} ({canvas.size})")


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    generate_pose_guide(args.out)


if __name__ == "__main__":
    main()
