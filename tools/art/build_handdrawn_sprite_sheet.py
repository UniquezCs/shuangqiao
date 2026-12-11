#!/usr/bin/env python3
"""Kinematic normalizer & Godot SpriteFrames builder for hand-drawn 2D character sheets."""

from __future__ import annotations

import argparse
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw


CELL_SIZE = 256
COLS = 7  # col 0 = idle, cols 1..6 = 6-frame walk cycle
ROWS = 4  # 0=down, 1=left, 2=right, 3=up
TARGET_IDLE_H = 208.0
TARGET_FOOT_Y = 244
TARGET_TORSO_CX = 128.0


def despill_magenta(im: Image.Image) -> Image.Image:
    """Removes faint magenta edge spill while preserving inked contours and clean alpha."""
    arr = np.array(im.convert("RGBA"), dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    spill = np.maximum(0.0, np.minimum(r, b) - g)
    mask = (spill > 6.0) & (a > 0)
    if np.any(mask):
        arr[:, :, 0] = np.where(mask, np.minimum(r - spill, g), r)
        arr[:, :, 2] = np.where(mask, np.minimum(b - spill, g), b)
        a = np.where((spill > 18.0) & (a < 96.0), 0.0, a)
        arr[:, :, 3] = a
    out = np.rint(arr).astype(np.uint8)
    out[out[:, :, 3] == 0] = 0
    return Image.fromarray(out)


def count_magenta_pixels(im: Image.Image) -> int:
    arr = np.array(im.convert("RGBA"), dtype=np.int32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    return int(np.sum((a >= 16) & ((np.minimum(r, b) - g) > 20)))


def measure_torso_cx(crop: Image.Image) -> float:
    arr = np.array(crop.convert("RGBA"))
    alpha = arr[:, :, 3] > 32
    ys, xs = np.where(alpha)
    if len(ys) == 0:
        return crop.width / 2.0
    y0, y1 = int(ys.min()), int(ys.max())
    h = max(1, y1 - y0 + 1)
    band = alpha.copy()
    band[: y0 + int(0.35 * h), :] = False
    band[y0 + int(0.65 * h) :, :] = False
    by, bx = np.where(band)
    if len(bx) == 0:
        return float(xs.mean())
    return float(bx.mean())


def place_normalized_cell(
    im: Image.Image,
    scale: float,
    cell_size: int = CELL_SIZE,
    foot_y: int = TARGET_FOOT_Y,
    torso_cx_target: float = TARGET_TORSO_CX,
) -> tuple[Image.Image, tuple[int, int, int, int], float]:
    clean = despill_magenta(im)
    bb = clean.getbbox()
    if bb is None:
        raise ValueError("Empty frame image after despill")
    crop = clean.crop(bb)
    nw = max(1, int(round(crop.width * scale)))
    nh = max(1, int(round(crop.height * scale)))
    resized = crop.resize((nw, nh), Image.Resampling.LANCZOS)

    cx = measure_torso_cx(resized)
    dx = int(round(torso_cx_target - cx))
    dy = foot_y - nh
    # Clamp inside cell safely so limbs/hair never clip edges
    dx = max(2, min(cell_size - nw - 2, dx))
    dy = max(2, min(cell_size - nh - 2, dy))

    cell = Image.new("RGBA", (cell_size, cell_size), (0, 0, 0, 0))
    cell.alpha_composite(despill_magenta(resized), (dx, dy))
    final_bb = cell.getbbox()
    assert final_bb is not None
    final_cx = measure_torso_cx(cell)
    return cell, final_bb, final_cx


def write_sprite_frames_tres(out_tres: Path, tex_res_path: str) -> None:
    lines: list[str] = [
        '[gd_resource type="SpriteFrames" format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{tex_res_path}" id="1_sheet"]',
        "",
    ]

    directions = ["down", "left", "right", "up"]
    # Define AtlasTextures for all 7x4 cells
    for r, d in enumerate(directions):
        lines.extend(
            [
                f'[sub_resource type="AtlasTexture" id="Atlas_idle_{d}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2(0, {r * CELL_SIZE}, {CELL_SIZE}, {CELL_SIZE})",
                "",
            ]
        )
        for c in range(1, COLS):
            idx = c - 1
            lines.extend(
                [
                    f'[sub_resource type="AtlasTexture" id="Atlas_walk_{d}_{idx}"]',
                    'atlas = ExtResource("1_sheet")',
                    f"region = Rect2({c * CELL_SIZE}, {r * CELL_SIZE}, {CELL_SIZE}, {CELL_SIZE})",
                    "",
                ]
            )

    lines.append("[resource]")
    anims: list[str] = []

    for d in directions:
        anims.append(
            "{\n"
            '"frames": [{\n'
            '"duration": 1.0,\n'
            f'"texture": SubResource("Atlas_idle_{d}")\n'
            "}],\n"
            '"loop": true,\n'
            f'"name": &"{("idle_" + d)}",\n'
            '"speed": 4.0\n'
            "}"
        )
        walk_frames_str = ", ".join(
            '{\n"duration": 1.0,\n' f'"texture": SubResource("Atlas_walk_{d}_{i}")\n}}' for i in range(6)
        )
        anims.append(
            "{\n"
            f'"frames": [{walk_frames_str}],\n'
            '"loop": true,\n'
            f'"name": &"{("walk_" + d)}",\n'
            '"speed": 8.0\n'
            "}"
        )
        anims.append(
            "{\n"
            f'"frames": [{walk_frames_str}],\n'
            '"loop": true,\n'
            f'"name": &"{("run_" + d)}",\n'
            '"speed": 11.5\n'
            "}"
        )

    lines.append("animations = [" + ", ".join(anims) + "]")
    out_tres.write_text("\n".join(lines) + "\n", encoding="utf-8")


def save_4dir_preview_gif(
    rows_cells: dict[str, list[Image.Image]],
    out_gif: Path,
    duration_ms: int = 125,
) -> None:
    dirs = ["down", "left", "right", "up"]
    pw, ph = CELL_SIZE * 4, CELL_SIZE + 32
    frames_out: list[Image.Image] = []
    for f_idx in range(1, COLS):
        canvas = Image.new("RGBA", (pw, ph), (245, 241, 230, 255))
        draw = ImageDraw.Draw(canvas)
        draw.rectangle([0, 0, pw, 28], fill=(38, 42, 48, 255))
        for i, d in enumerate(dirs):
            x0 = i * CELL_SIZE
            draw.text((x0 + 88, 7), f"WALK {d.upper()} F{f_idx}", fill=(240, 240, 240, 255))
            canvas.alpha_composite(rows_cells[d][f_idx], (x0, 30))
        frames_out.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=256))
    frames_out[0].save(
        out_gif,
        format="GIF",
        save_all=True,
        append_images=frames_out[1:],
        duration=duration_ms,
        loop=0,
    )


def render_qa_sheet(rows_cells: dict[str, list[Image.Image]], out_qa: Path) -> None:
    dirs = ["down", "left", "right", "up"]
    header_h = 26
    cw, ch = CELL_SIZE, CELL_SIZE + header_h
    canvas = Image.new("RGBA", (COLS * cw, ROWS * ch), (245, 243, 236, 255))
    draw = ImageDraw.Draw(canvas)
    for r, d in enumerate(dirs):
        for c in range(COLS):
            x0, y0 = c * cw, r * ch
            for yy in range(y0 + header_h, y0 + ch, 16):
                for xx in range(x0, x0 + cw, 16):
                    bg_c = (242, 240, 234, 255) if ((xx // 16 + yy // 16) % 2 == 0) else (228, 226, 220, 255)
                    draw.rectangle([xx, yy, min(x0 + cw - 1, xx + 15), min(y0 + ch - 1, yy + 15)], fill=bg_c)
            draw.rectangle([x0, y0, x0 + cw - 1, y0 + header_h], fill=(36, 40, 48, 255))
            label = f"{d.upper()} IDLE" if c == 0 else f"{d.upper()} F{c}"
            draw.text((x0 + 8, y0 + 6), label, fill=(240, 240, 240, 255))
            # Center X guide & foot baseline guide
            draw.line([x0 + CELL_SIZE // 2, y0 + header_h, x0 + CELL_SIZE // 2, y0 + ch - 1], fill=(210, 215, 225, 255))
            draw.line([x0, y0 + header_h + TARGET_FOOT_Y, x0 + cw - 1, y0 + header_h + TARGET_FOOT_Y], fill=(210, 175, 175, 255))
            canvas.alpha_composite(rows_cells[d][c], (x0, y0 + header_h))
            draw.rectangle([x0, y0, x0 + cw - 1, y0 + ch - 1], outline=(180, 180, 180, 255))
    canvas.save(out_qa)


def _head_center_and_bounds(cell: Image.Image) -> tuple[int, int, int, float]:
    bb = cell.getbbox()
    assert bb is not None, "Empty cell encountered!"
    y0, y1 = bb[1], bb[3]
    h = y1 - y0
    arr = np.asarray(cell)[:, :, 3]
    head_band = arr[y0 : min(CELL_SIZE, y0 + int(round(0.36 * h))), :] > 40
    xs = np.where(head_band)[1]
    cx = float(xs.mean()) if len(xs) else float(CELL_SIZE / 2.0)
    return y0, y1, h, cx


def find_neck_y(cell: Image.Image) -> int:
    """Locate the narrowest neck row between 33% and 43% of sprite height."""
    y0, _y1, h, _cx = _head_center_and_bounds(cell)
    arr = np.asarray(cell)[:, :, 3] > 50
    best_y = y0 + int(round(0.38 * h))
    best_w = 10**9
    start_y = max(y0 + 1, y0 + int(round(0.33 * h)))
    end_y = min(CELL_SIZE - 1, y0 + int(round(0.43 * h)))
    for yy in range(start_y, end_y + 1):
        xs = np.where(arr[yy])[0]
        if len(xs) == 0:
            continue
        span = int(xs.max() - xs.min() + 1)
        if span < best_w:
            best_w = span
            best_y = yy
    return best_y


def lock_head_from_idle(walk_cell: Image.Image, idle_cell: Image.Image, feather_px: int = 4) -> Image.Image:
    """Transplant idle head cleanly onto walk body down to the neck seam with soft alpha feathering."""
    i_y0, _iy1, _ih, i_cx = _head_center_and_bounds(idle_cell)
    w_y0, _wy1, _wh, w_cx = _head_center_and_bounds(walk_cell)

    dx = int(round(w_cx - i_cx))
    dy = int(w_y0 - i_y0)
    i_neck = find_neck_y(idle_cell)
    seam_y = max(feather_px + 1, min(CELL_SIZE - 2, i_neck + dy))

    w_arr = np.array(walk_cell, dtype=np.float32)
    # Fade/clear existing walk head pixels down to seam_y
    w_arr[: max(0, seam_y - feather_px), :, 3] = 0.0
    for off in range(feather_px + 1):
        yy = seam_y - feather_px + off
        if 0 <= yy < CELL_SIZE:
            keep_ratio = float(off) / float(feather_px + 1)
            w_arr[yy, :, 3] *= keep_ratio
    walk_body = Image.fromarray(np.clip(w_arr, 0, 255).astype(np.uint8))

    # Shift idle canvas by (dx, dy) and mask exclusively to head region above seam_y
    shifted_idle = Image.new("RGBA", (CELL_SIZE, CELL_SIZE), (0, 0, 0, 0))
    shifted_idle.paste(idle_cell, (dx, dy))
    h_arr = np.array(shifted_idle, dtype=np.float32)
    h_arr[seam_y + 1 :, :, 3] = 0.0
    for off in range(feather_px + 1):
        yy = seam_y - feather_px + off
        if 0 <= yy < CELL_SIZE:
            head_ratio = 1.0 - float(off) / float(feather_px + 1)
            h_arr[yy, :, 3] *= head_ratio
    idle_head = Image.fromarray(np.clip(h_arr, 0, 255).astype(np.uint8))

    return Image.alpha_composite(walk_body, idle_head)


def measure_trouser_luma_delta(cell: Image.Image) -> float:
    """Compute front-minus-rear trouser luminance delta for a right-facing 256x256 cell."""
    bb = cell.getbbox()
    assert bb is not None
    y0, h = bb[1], bb[3] - bb[1]
    arr = np.asarray(cell, dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    yy, xx = np.indices(a.shape)
    span = np.maximum.reduce([r, g, b]) - np.minimum.reduce([r, g, b])
    skin = (r > g + 12.0) & (r > b + 30.0)
    y_lo = y0 + int(round(0.63 * h))
    y_hi = y0 + int(round(0.84 * h))
    pants = (a >= 128.0) & (yy >= y_lo) & (yy <= y_hi) & ~skin & (r >= b) & (span < 55.0)
    xs = xx[pants]
    assert len(xs) > 0, "Trouser mask empty!"
    leg_cx = float(xs.mean())
    lum = 0.2126 * r + 0.7152 * g + 0.0722 * b
    front_m = pants & (xx > leg_cx + 1.0)
    rear_m = pants & (xx < leg_cx - 1.0)
    assert front_m.any() and rear_m.any(), "Trouser split empty!"
    return float(lum[front_m].mean() - lum[rear_m].mean())


def measure_arm_skin_cx(cell: Image.Image) -> float:
    """Compute mean horizontal position of arm/hand skin pixels in torso band."""
    bb = cell.getbbox()
    assert bb is not None
    y0, h = bb[1], bb[3] - bb[1]
    arr = np.asarray(cell, dtype=np.float32)
    r, g, b, a = arr[:, :, 0], arr[:, :, 1], arr[:, :, 2], arr[:, :, 3]
    yy, xx = np.indices(a.shape)
    y_lo = y0 + int(round(0.48 * h))
    y_hi = y0 + int(round(0.72 * h))
    hand = (a >= 128.0) & (yy >= y_lo) & (yy <= y_hi) & (r > g + 12.0) & (r > b + 30.0)
    xs = xx[hand]
    assert len(xs) > 0, "Arm skin mask empty!"
    return float(xs.mean())


def verify_side_walk_biomechanics(right_cells: list[Image.Image]) -> dict[str, object]:
    """Enforce foot-order continuity (F3->F4, F6->F1) and opposite arm-leg swing (zero 顺拐)."""
    deltas = [round(measure_trouser_luma_delta(c), 2) for c in right_cells]
    hands = [round(measure_arm_skin_cx(c), 2) for c in right_cells]

    f1_d, f3_d, f4_d, f6_d = deltas[1], deltas[3], deltas[4], deltas[6]
    assert f1_d > 2.0, f"Side F1 expected NEAR bright leg forward (delta={f1_d:+.2f})"
    assert f3_d < -2.0, f"Side F3 expected FAR dark leg swinging forward (delta={f3_d:+.2f})"
    assert f4_d < -2.0, f"Side F4 expected FAR dark leg forward / zero shungai (delta={f4_d:+.2f})"
    assert f6_d > 2.0, f"Side F6 expected NEAR bright leg swinging forward (delta={f6_d:+.2f})"

    hand_shift = round(hands[4] - hands[1], 2)
    assert hand_shift >= 6.0, f"Side F1->F4 hand swing failed anti-shungai check (shift={hand_shift:+.2f}px)"

    print(
        f"  [BIOMECH RIGHT] luma_deltas(IDLE,F1..F6)={deltas} | "
        f"hand_cx(IDLE,F1..F6)={hands} | F4-F1_hand_shift={hand_shift:+.2f}px"
    )
    return {"deltas": deltas, "hands": hands, "hand_shift": hand_shift}


def render_side_gait_zoom_qa(
    right_cells: list[Image.Image], out_path: Path, bio: dict[str, object]
) -> None:
    """Save a 2x zoomed torso-arms-legs strip of RIGHT IDLE + F1..F6 with luma/hand readouts."""
    crop_x0, crop_y0, cw, ch = 56, 108, 144, 144
    zw, zh = cw * 2, ch * 2
    header_h = 34
    canvas = Image.new("RGBA", (COLS * zw, zh + header_h), (242, 240, 234, 255))
    draw = ImageDraw.Draw(canvas)
    deltas = bio["deltas"]
    hands = bio["hands"]
    for c in range(COLS):
        x0 = c * zw
        lbl = "IDLE" if c == 0 else f"F{c}"
        sub = f"{lbl} | dL={deltas[c]:+.1f} | hx={hands[c]:.1f}"
        draw.rectangle([x0, 0, x0 + zw - 1, header_h], fill=(32, 36, 44, 255))
        draw.text((x0 + 8, 9), sub, fill=(240, 242, 245, 255))
        crop = right_cells[c].crop((crop_x0, crop_y0, crop_x0 + cw, crop_y0 + ch))
        zoomed = crop.resize((zw, zh), Image.Resampling.NEAREST)
        canvas.alpha_composite(zoomed, (x0, header_h))
        draw.rectangle([x0, 0, x0 + zw - 1, zh + header_h - 1], outline=(160, 165, 175, 255))
    canvas.save(out_path)


def measure_head_and_leg_widths(cell: Image.Image) -> tuple[int, int, int]:
    bb = cell.getbbox()
    assert bb is not None
    y0, y1 = bb[1], bb[3]
    h = y1 - y0
    alpha = np.asarray(cell)[:, :, 3] > 40
    hx = np.where(alpha[y0 : min(CELL_SIZE, y0 + int(round(0.36 * h))), :])[1]
    lx = np.where(alpha[min(CELL_SIZE - 1, y0 + int(round(0.67 * h))) : y1, :])[1]
    head_w = int(hx.max() - hx.min() + 1) if len(hx) else 0
    leg_w = int(lx.max() - lx.min() + 1) if len(lx) else 0
    total_w = int(bb[2] - bb[0])
    return head_w, leg_w, total_w


def save_idle_vs_walk_preview_gif(
    rows_cells: dict[str, list[Image.Image]], out_gif: Path, duration_ms: int = 125
) -> None:
    dirs = ["down", "left", "right", "up"]
    gap = 16
    w = len(dirs) * CELL_SIZE + (len(dirs) + 1) * gap
    h = CELL_SIZE + 2 * gap + 24
    seq = [0, 0, 0, 1, 2, 3, 4, 5, 6, 1, 2, 3, 4, 5, 6]
    gif_frames: list[Image.Image] = []
    for f_idx in seq:
        canvas = Image.new("RGBA", (w, h), (236, 232, 222, 255))
        draw = ImageDraw.Draw(canvas)
        for i, d in enumerate(dirs):
            x = gap + i * (CELL_SIZE + gap)
            label = f"{d.upper()} IDLE" if f_idx == 0 else f"{d.upper()} WALK"
            draw.text((x + 6, 4), label, fill=(40, 40, 48, 255))
            canvas.alpha_composite(rows_cells[d][f_idx], (x, gap + 18))
        gif_frames.append(canvas.convert("P", palette=Image.Palette.ADAPTIVE, colors=256))
    gif_frames[0].save(
        out_gif,
        save_all=True,
        append_images=gif_frames[1:],
        duration=duration_ms,
        loop=0,
        disposal=2,
    )


REPO_ROOT = Path(__file__).resolve().parents[2]


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--work-dir",
        type=Path,
        default=REPO_ROOT / "assets" / "sprites_handdrawn" / "player" / "source",
    )
    parser.add_argument(
        "--out-dir",
        type=Path,
        default=REPO_ROOT / "assets" / "sprites_handdrawn" / "player",
    )
    args = parser.parse_args()

    work_dir: Path = args.work_dir
    out_dir: Path = args.out_dir
    out_dir.mkdir(parents=True, exist_ok=True)

    # Same-pass 2x4 bundles: walk-1=idle, walk-{2,3,4,6,7,8}=6-frame gentle walk cycle
    walk_indices = (1, 2, 3, 4, 6, 7, 8)
    raw_down = [despill_magenta(Image.open(work_dir / "walk_front_v2_bundle" / f"walk-{i}.png").convert("RGBA")) for i in walk_indices]
    raw_right = [despill_magenta(Image.open(work_dir / "walk_side_right_v3_bundle" / f"walk-{i}.png").convert("RGBA")) for i in walk_indices]
    raw_left = [im.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for im in raw_right]
    raw_up = [despill_magenta(Image.open(work_dir / "walk_back_v2_bundle" / f"walk-{i}.png").convert("RGBA")) for i in walk_indices]

    raw_rows: dict[str, list[Image.Image]] = {
        "down": raw_down,
        "left": raw_left,
        "right": raw_right,
        "up": raw_up,
    }

    norm_rows: dict[str, list[Image.Image]] = {}
    sheet = Image.new("RGBA", (COLS * CELL_SIZE, ROWS * CELL_SIZE), (0, 0, 0, 0))
    dirs = ["down", "left", "right", "up"]
    total_pink = 0

    for r, d in enumerate(dirs):
        idle_raw = raw_rows[d][0]
        idle_h = idle_raw.getbbox()[3] - idle_raw.getbbox()[1]
        dir_scale = TARGET_IDLE_H / float(idle_h)

        # Normalize col 0 (idle) and cols 1..6 (walk) under identical per-direction scale
        dir_cells: list[Image.Image] = []
        for c, fr in enumerate(raw_rows[d]):
            cell, _bb, _cx = place_normalized_cell(fr, dir_scale)
            dir_cells.append(cell)

        # Master Head-Lock: transplant exact col 0 idle head onto cols 1..6 walk frames
        idle_cell = dir_cells[0]
        for c in range(1, COLS):
            dir_cells[c] = lock_head_from_idle(dir_cells[c], idle_cell)

        norm_rows[d] = []
        heights, baselines, cxs, head_ratios, leg_ratios = [], [], [], [], []
        idle_hw, idle_lw, idle_tw = measure_head_and_leg_widths(idle_cell)

        for c, cell in enumerate(dir_cells):
            pink = count_magenta_pixels(cell)
            total_pink += pink
            assert pink == 0, f"{d} col {c} still has {pink} magenta pixels!"
            bb = cell.getbbox()
            assert bb is not None and bb[0] >= 2 and bb[1] >= 2 and bb[2] <= CELL_SIZE - 2 and bb[3] <= CELL_SIZE - 2, (
                f"{d} col {c} touches cell edge: {bb}"
            )
            crop_alpha = cell.crop(bb)
            cx = measure_torso_cx(crop_alpha) + bb[0]

            hw, lw, tw = measure_head_and_leg_widths(cell)
            hw_ratio = hw / float(idle_hw)
            lw_ratio = lw / float(idle_lw)
            tw_ratio = tw / float(idle_tw)
            head_ratios.append(round(hw_ratio, 3))
            leg_ratios.append(round(lw_ratio, 3))

            assert 0.95 <= hw_ratio <= 1.05, f"{d} col {c} head width drift {hw_ratio:.3f} (walk={hw}, idle={idle_hw})"
            if d in ("left", "right"):
                assert lw_ratio <= 1.65, f"{d} col {c} side leg stride too wide: {lw_ratio:.3f} ({lw}/{idle_lw})"
                assert tw_ratio <= 1.28, f"{d} col {c} total width ratio too wide: {tw_ratio:.3f} ({tw}/{idle_tw})"
            else:
                assert 0.78 <= lw_ratio <= 1.18, f"{d} col {c} front/back leg width drift: {lw_ratio:.3f} ({lw}/{idle_lw})"

            norm_rows[d].append(cell)
            sheet.alpha_composite(cell, (c * CELL_SIZE, r * CELL_SIZE))
            heights.append(bb[3] - bb[1])
            baselines.append(bb[3])
            cxs.append(round(cx, 1))

        # Check adjacent walk-frame L1 pixel diffs so every step is genuinely distinct
        walk_diffs = []
        for c in range(1, COLS):
            nxt = c + 1 if c < COLS - 1 else 1
            a1 = np.array(norm_rows[d][c], dtype=np.float32)
            a2 = np.array(norm_rows[d][nxt], dtype=np.float32)
            diff = float(np.mean(np.abs(a1 - a2)))
            walk_diffs.append(round(diff, 2))
            assert diff > 0.5, f"{d} walk frames {c}->{nxt} look duplicated (L1={diff})"

        print(
            f"  [{d:5s}] heights={heights} | head_r={head_ratios} | leg_r={leg_ratios} | torso_cx={cxs} | walk_L1={walk_diffs}"
        )

    bio = verify_side_walk_biomechanics(norm_rows["right"])

    sheet_path = out_dir / "player_handdrawn_walk_sheet.png"
    sheet.save(sheet_path)
    tres_path = out_dir / "player_handdrawn_sprite_frames.tres"
    write_sprite_frames_tres(tres_path, "res://assets/sprites_handdrawn/player/player_handdrawn_walk_sheet.png")

    qa_path = work_dir / "sprite_sheet_qa.png"
    render_qa_sheet(norm_rows, qa_path)
    side_zoom_path = work_dir / "side_gait_zoom_qa.png"
    render_side_gait_zoom_qa(norm_rows["right"], side_zoom_path, bio)
    preview_gif_path = work_dir / "preview_4dir_walk.gif"
    save_4dir_preview_gif(norm_rows, preview_gif_path)
    idle_walk_gif_path = work_dir / "preview_idle_vs_walk.gif"
    save_idle_vs_walk_preview_gif(norm_rows, idle_walk_gif_path)

    print(f"TOTAL MAGENTA PIXELS: {total_pink}")
    print(f"WROTE SHEET: {sheet_path} ({sheet.size})")
    print(f"WROTE TRES:  {tres_path}")
    print(f"WROTE QA:    {qa_path}")
    print(f"WROTE ZOOM:  {side_zoom_path}")
    print(f"WROTE GIF:   {preview_gif_path}")
    print(f"WROTE COMP:  {idle_walk_gif_path}")


if __name__ == "__main__":
    main()
