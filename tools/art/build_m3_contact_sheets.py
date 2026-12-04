#!/usr/bin/env python3
"""
Milestone M3 Visual QA Contact Sheets & Strict Python Metrics Gate.
Outputs 3 contact sheets into:
  /Users/zhangcong/.gemini/antigravity/brain/f8376882-80f8-4665-afa2-2587af41c0b4/scratch/.agents/teamwork/sub_orch_M3/
"""

from __future__ import annotations

import os
import sys

import numpy as np
from PIL import Image, ImageDraw

TOOLS_ART_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_ART_DIR not in sys.path:
    sys.path.insert(0, TOOLS_ART_DIR)

from pixel_common import ROOT_DIR, audit_png  # noqa: E402

NPCS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "npcs")
PORTRAITS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "portraits")
PLAYER_WALK = os.path.join(ROOT_DIR, "assets", "sprites_2d", "player", "player_walk_sheet.png")
PLAYER_RUN = os.path.join(ROOT_DIR, "assets", "sprites_2d", "player", "player_run_sheet.png")

CONTACT_DIR = (
    "/Users/zhangcong/.gemini/antigravity/brain/"
    "f8376882-80f8-4665-afa2-2587af41c0b4/scratch/.agents/teamwork/sub_orch_M3"
)

ALL_11_NPCS = [
    "father", "daughter", "worker", "youth", "elder_man",
    "vendor_man", "grandma", "student", "auntie", "office_lady", "inspector",
]


def _cell_metrics(img: Image.Image, c: int, r: int) -> tuple[int, int, bool]:
    """Returns (opaque_px, cell_foot_y, centerline_hit) for a 256x256 cell."""
    crop = img.crop((c * 256, r * 256, (c + 1) * 256, (r + 1) * 256))
    arr = np.array(crop.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 20
    opaque_px = int(np.sum(fg))
    ys, _ = np.where(fg)
    foot_y = int(np.max(ys)) if len(ys) > 0 else -1
    # Check R7-04 centerline x=128 over y=40..235 stepped by 8
    center_hit = any(int(arr[y, 128, 3]) > 25 for y in range(40, 236, 8))
    return opaque_px, foot_y, center_hit


def verify_all_assets() -> dict:
    errors: list[str] = []
    sheet_reports: dict[str, dict] = {}
    portrait_reports: dict[str, dict] = {}

    for legacy in (
        os.path.join(NPCS_DIR, "sister_sheet.png"),
        os.path.join(NPCS_DIR, "sister_sprite_frames.tres"),
        os.path.join(PORTRAITS_DIR, "portrait_sister.png"),
    ):
        if os.path.exists(legacy):
            errors.append(f"Legacy file still present: {legacy}")

    sheets = [(nid, os.path.join(NPCS_DIR, f"{nid}_sheet.png")) for nid in ALL_11_NPCS]
    sheets.append(("inspector_run", os.path.join(NPCS_DIR, "inspector_run_sheet.png")))

    for label, spath in sheets:
        if not os.path.exists(spath):
            errors.append(f"Missing sheet: {spath}")
            continue
        res = audit_png(spath, expected_size=(1024, 768), expected_block=4, max_colors=32)
        if not res["ok"]:
            errors.append(f"{label}: {res['errors']}")
        img = Image.open(spath).convert("RGBA")
        min_foot, max_foot = 999, -1
        for r in range(3):
            for c in range(4):
                cnt, fy, chit = _cell_metrics(img, c, r)
                min_foot = min(min_foot, fy)
                max_foot = max(max_foot, fy)
                if cnt <= 100:
                    errors.append(f"{label} ({c},{r}) opaque_px={cnt} <= 100")
                if not (224 <= fy <= 248):
                    errors.append(f"{label} ({c},{r}) foot_y={fy} outside [224,248]")
                if not chit:
                    errors.append(f"{label} ({c},{r}) centerline x=128 miss (R7-04)")
        res["foot_range"] = (min_foot, max_foot)
        sheet_reports[label] = res

    for nid in ALL_11_NPCS:
        ppath = os.path.join(PORTRAITS_DIR, f"portrait_{nid}.png")
        if not os.path.exists(ppath):
            errors.append(f"Missing portrait: {ppath}")
            continue
        res = audit_png(ppath, expected_size=(256, 256), expected_block=4, max_colors=32)
        if not res["ok"]:
            errors.append(f"portrait_{nid}: {res['errors']}")
        portrait_reports[nid] = res

    if errors:
        raise RuntimeError("M3 Asset Verification Failed:\n  - " + "\n  - ".join(errors))
    return {"sheets": sheet_reports, "portraits": portrait_reports}


def build_overview_sheet(reports: dict) -> str:
    # 12 columns (Protagonist + 11 NPCs) x 4 rows (Down Idle, Down Walk1, Right Walk1, Up Idle)
    cols = 12
    cell_w, cell_h = 160, 176
    pad = 16
    w = pad * 2 + cols * cell_w
    h = pad * 2 + 40 + 4 * cell_h
    canvas = Image.new("RGBA", (w, h), (236, 224, 200, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 10), "M3 11 NPCs vs Protagonist Anchor (Scale / Outline / Eye / Palette Parity)", fill=(30, 24, 18, 255))

    p_img = Image.open(PLAYER_WALK).convert("RGBA")
    # player_walk_sheet is 7x4: r=0 Down, r=2 Right, r=3 Up
    samples = [
        ("PLAYER", p_img, [(0, 0), (1, 0), (1, 2), (0, 3)], None),
    ]
    for nid in ALL_11_NPCS:
        s_img = Image.open(os.path.join(NPCS_DIR, f"{nid}_sheet.png")).convert("RGBA")
        samples.append((nid, s_img, [(0, 0), (1, 0), (1, 1), (0, 2)], reports["sheets"][nid]))

    for idx, (label, img, coords, rep) in enumerate(samples):
        x0 = pad + idx * cell_w
        header = label if rep is None else f"{label}\n{rep['uniq_colors']}c fy={rep['foot_range'][0]}"
        draw.text((x0 + 8, 32), header, fill=(20, 20, 25, 255))
        for r_idx, (cc, rr) in enumerate(coords):
            y0 = 60 + r_idx * cell_h
            draw.rectangle([x0 + 4, y0, x0 + cell_w - 4, y0 + cell_h - 6], fill=(248, 240, 226, 255), outline=(170, 150, 120, 255))
            crop = img.crop((cc * 256, rr * 256, (cc + 1) * 256, (rr + 1) * 256))
            thumb = crop.resize((128, 128), Image.Resampling.NEAREST)
            canvas.paste(thumb, (x0 + 16, y0 + 20), thumb)
            # Draw green foot_y reference line at art_y=60 (120px inside 128px thumb)
            fy_line = y0 + 20 + 120
            draw.line([(x0 + 10, fy_line), (x0 + cell_w - 10, fy_line)], fill=(60, 140, 60, 180), width=1)

    out_path = os.path.join(CONTACT_DIR, "m3_npcs_11_overview.png")
    canvas.save(out_path, format="PNG")
    return out_path


def build_walk_strips_sheet() -> str:
    # Each row shows full 4-frame Down/Right/Up strips for every NPC + inspector_run + player_run
    entries: list[tuple[str, str]] = [("player_run", PLAYER_RUN)]
    for nid in ALL_11_NPCS:
        entries.append((nid, os.path.join(NPCS_DIR, f"{nid}_sheet.png")))
    entries.append(("inspector_run", os.path.join(NPCS_DIR, "inspector_run_sheet.png")))

    thumb_s = 72
    row_h = thumb_s * 3 + 22
    w = 180 + 4 * thumb_s + 24
    # Split into 2 side-by-side columns of 7 rows each
    rows_per_col = 7
    col_w = 150 + 4 * thumb_s + 20
    canvas = Image.new("RGBA", (col_w * 2 + 24, rows_per_col * row_h + 44), (236, 224, 200, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 10), "M3 NPC 4x3 Walk & Inspector Run Strips (Down / Right / Up)", fill=(20, 20, 25, 255))

    for i, (label, path) in enumerate(entries):
        col = i // rows_per_col
        row = i % rows_per_col
        bx = 16 + col * col_w
        by = 38 + row * row_h
        draw.rectangle([bx, by, bx + col_w - 14, by + row_h - 8], fill=(246, 238, 222, 255), outline=(160, 140, 110, 255))
        draw.text((bx + 8, by + 6), label, fill=(25, 20, 18, 255))
        img = Image.open(path).convert("RGBA")
        # For player_run (4x4), take rows (0, 2, 3); for 4x3 NPCs, take rows (0, 1, 2)
        src_rows = (0, 2, 3) if label == "player_run" else (0, 1, 2)
        for dr, sr in enumerate(src_rows):
            for c_idx in range(4):
                crop = img.crop((c_idx * 256, sr * 256, (c_idx + 1) * 256, (sr + 1) * 256))
                th = crop.resize((thumb_s, thumb_s), Image.Resampling.NEAREST)
                canvas.paste(th, (bx + 130 + c_idx * thumb_s, by + 6 + dr * thumb_s), th)

    out_path = os.path.join(CONTACT_DIR, "m3_npc_walk_strips.png")
    canvas.save(out_path, format="PNG")
    return out_path


def build_portraits_sheet(reports: dict) -> str:
    # 4x3 grid of all 11 256x256 portraits with metric badges
    cols, rows = 4, 3
    cell_w, cell_h = 280, 308
    pad = 20
    canvas = Image.new("RGBA", (pad * 2 + cols * cell_w, pad * 2 + 36 + rows * cell_h), (232, 218, 194, 255))
    draw = ImageDraw.Draw(canvas)
    draw.text((pad, 10), "M3 11 Pixel-Art Portraits (256x256, <=32 colors, 4x block scale)", fill=(25, 20, 18, 255))

    for i, nid in enumerate(ALL_11_NPCS):
        c = i % cols
        r = i // cols
        x0 = pad + c * cell_w
        y0 = 42 + r * cell_h
        rep = reports["portraits"][nid]
        p_img = Image.open(os.path.join(PORTRAITS_DIR, f"portrait_{nid}.png")).convert("RGBA")
        canvas.paste(p_img, (x0 + 12, y0 + 6), p_img)
        badge = f"{nid} | cols={rep['uniq_colors']} semi={rep['semi_alpha']} pale={rep['outer_pale']} {rep['block_scale']}x"
        draw.text((x0 + 14, y0 + 268), badge, fill=(25, 20, 18, 255))

    out_path = os.path.join(CONTACT_DIR, "m3_portraits_11_sheet.png")
    canvas.save(out_path, format="PNG")
    return out_path


def main() -> int:
    os.makedirs(CONTACT_DIR, exist_ok=True)
    reports = verify_all_assets()
    p1 = build_overview_sheet(reports)
    p2 = build_walk_strips_sheet()
    p3 = build_portraits_sheet(reports)
    print(f"[OK] Verified 12 NPC sheets + 11 portraits")
    print(f"[OK] Contact sheet 1: {p1}")
    print(f"[OK] Contact sheet 2: {p2}")
    print(f"[OK] Contact sheet 3: {p3}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
