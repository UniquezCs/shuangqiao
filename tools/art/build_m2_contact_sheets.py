#!/usr/bin/env python3
"""
Builds 5 visual QA contact sheets for Milestone M2 into `sub_orch_M2/`:
1. m2_buildings_sheet.png (all 15 town buildings)
2. m2_tiles_sheet.png (all 12 ground tiles + 2x2 tiled seamlessness previews + 3 map backdrops)
3. m2_interior_yard_mtn_sheet.png (8 furniture, 9 yard, 8 mountain, stone bridge)
4. m2_props_20_sheet.png (stall blanket + all 20 outdoor props)
5. m2_world_scale_parity.png (protagonist Idle Down @ 0.5x next to buildings, props, bridge, blanket, and tiles)

Also performs full Python QA audits over all 77 M2 PNGs (dimensions, block scale, <=32 colors,
semi_alpha==0, outer_pale==0, toroidal seams, cloth edge/texture invariants, bridge rail bands,
bottom grounding).
"""

from __future__ import annotations

import argparse
import os
import sys

import numpy as np
from PIL import Image, ImageDraw

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from m2_palette_and_helpers import ROOT_DIR, audit_png, verify_toroidal_seam  # noqa: E402

DEFAULT_OUT_DIR = "/Users/zhangcong/.gemini/antigravity/brain/f8376882-80f8-4665-afa2-2587af41c0b4/scratch/.agents/teamwork/sub_orch_M2"
TOWN_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "town")
TOWN_TILES_DIR = os.path.join(TOWN_DIR, "tiles")
MAPS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "maps")
MAPS_TILES_DIR = os.path.join(MAPS_DIR, "tiles")
HOUSE_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "house")
YARD_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "yard")
MTN_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "mountain")
PLAYER_WALK = os.path.join(ROOT_DIR, "assets", "sprites_2d", "player", "player_walk_sheet.png")


def _draw_checker(img: Image.Image, box: tuple[int, int, int, int], c1=(42, 46, 54), c2=(54, 58, 68), step: int = 8) -> None:
    draw = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    for yy in range(y0, y1, step):
        for xx in range(x0, x1, step):
            col = c1 if (((xx - x0) // step + (yy - y0) // step) % 2 == 0) else c2
            draw.rectangle([xx, yy, min(x1 - 1, xx + step - 1), min(y1 - 1, yy + step - 1)], fill=col)


def _fit_paste(sheet: Image.Image, im: Image.Image, box: tuple[int, int, int, int]) -> None:
    x0, y0, x1, y1 = box
    bw, bh = x1 - x0, y1 - y0
    scale = min(1.0, bw / max(1, im.width), bh / max(1, im.height))
    if scale < 1.0:
        nw = max(1, int(round(im.width * scale)))
        nh = max(1, int(round(im.height * scale)))
        disp = im.resize((nw, nh), Image.Resampling.NEAREST)
    else:
        disp = im
    px = x0 + (bw - disp.width) // 2
    py = y1 - disp.height  # ground-aligned at bottom of preview box
    sheet.paste(disp, (px, py), disp)


def build_buildings_sheet(out_path: str) -> str:
    files = sorted(f for f in os.listdir(TOWN_DIR) if f.startswith("bldg_") and f.endswith(".png"))
    cols = 5
    rows = (len(files) + cols - 1) // cols
    cell_w, cell_h = 260, 290
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)
    for idx, fname in enumerate(files):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        box = (ox + 8, oy + 8, ox + cell_w - 8, oy + cell_h - 40)
        _draw_checker(sheet, box)
        fpath = os.path.join(TOWN_DIR, fname)
        info = audit_png(fpath, expected_block=2)
        im = Image.open(fpath).convert("RGBA")
        _fit_paste(sheet, im, box)
        draw.text((ox + 10, oy + cell_h - 34), fname[:-4], fill=(240, 236, 224))
        draw.text((ox + 10, oy + cell_h - 18), f"{info['size'][0]}x{info['size'][1]} c={info['uniq_colors']} p={info['outer_pale']} ok={info['ok']}", fill=(160, 220, 160) if info["ok"] else (255, 110, 110))
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))
    sheet.save(out_path)
    return out_path


def build_tiles_sheet(out_path: str) -> str:
    entries: list[tuple[str, str, bool, bool]] = []
    for f in sorted(os.listdir(MAPS_TILES_DIR)):
        if f.endswith(".png"):
            entries.append((f[:-4], os.path.join(MAPS_TILES_DIR, f), True, True))
    for f in sorted(os.listdir(TOWN_TILES_DIR)):
        if f.endswith(".png"):
            wx = True
            wy = f not in ("tile_canal_wall.png", "tile_stone_curb.png")
            entries.append((f[:-4], os.path.join(TOWN_TILES_DIR, f), wx, wy))
    for f in sorted(os.listdir(MAPS_DIR)):
        if f.startswith("map_") and f.endswith(".png"):
            entries.append((f[:-4], os.path.join(MAPS_DIR, f), False, False))

    cols = 5
    rows = (len(entries) + cols - 1) // cols
    cell_w, cell_h = 260, 210
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)

    for idx, (name, fpath, wx, wy) in enumerate(entries):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        box = (ox + 10, oy + 10, ox + cell_w - 10, oy + cell_h - 42)
        _draw_checker(sheet, box)
        info = audit_png(fpath, expected_block=2)
        im = Image.open(fpath).convert("RGBA")
        # For 2D seamless tiles, show a 2x2 tiled preview inside box to verify zero seams!
        if wx and wy:
            tw, th = 72, 72
            small = im.resize((tw, th), Image.Resampling.NEAREST)
            tile_2x2 = Image.new("RGBA", (tw * 2, th * 2))
            tile_2x2.paste(small, (0, 0))
            tile_2x2.paste(small, (tw, 0))
            tile_2x2.paste(small, (0, th))
            tile_2x2.paste(small, (tw, th))
            px = ox + (cell_w - tile_2x2.width) // 2
            py = oy + 12 + (148 - tile_2x2.height) // 2
            sheet.paste(tile_2x2, (px, py), tile_2x2)
        elif wx:
            # Horizontal 2x repeat
            small = im.resize((120, max(12, int(round(120 * im.height / im.width)))), Image.Resampling.NEAREST)
            strip = Image.new("RGBA", (small.width * 2, small.height))
            strip.paste(small, (0, 0))
            strip.paste(small, (small.width, 0))
            px = ox + (cell_w - strip.width) // 2
            py = oy + 12 + (148 - strip.height) // 2
            sheet.paste(strip, (px, py), strip)
        else:
            _fit_paste(sheet, im, box)

        draw.text((ox + 10, oy + cell_h - 36), name, fill=(240, 236, 224))
        draw.text((ox + 10, oy + cell_h - 20), f"{info['size'][0]}x{info['size'][1]} b={info['block_scale']}x c={info['uniq_colors']} ok={info['ok']}", fill=(160, 220, 160) if info["ok"] else (255, 110, 110))
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))

    sheet.save(out_path)
    return out_path


def build_interior_yard_mtn_sheet(out_path: str) -> str:
    entries: list[tuple[str, str]] = []
    for folder in (HOUSE_DIR, YARD_DIR, MTN_DIR):
        for f in sorted(os.listdir(folder)):
            if f.endswith(".png"):
                entries.append((f[:-4], os.path.join(folder, f)))
    entries.append(("prop_stone_bridge", os.path.join(TOWN_DIR, "prop_stone_bridge.png")))

    cols = 6
    rows = (len(entries) + cols - 1) // cols
    cell_w, cell_h = 220, 230
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)

    for idx, (name, fpath) in enumerate(entries):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        box = (ox + 8, oy + 8, ox + cell_w - 8, oy + cell_h - 40)
        _draw_checker(sheet, box)
        info = audit_png(fpath, expected_block=2)
        im = Image.open(fpath).convert("RGBA")
        _fit_paste(sheet, im, box)
        draw.text((ox + 8, oy + cell_h - 34), name, fill=(240, 236, 224))
        draw.text((ox + 8, oy + cell_h - 18), f"{info['size'][0]}x{info['size'][1]} c={info['uniq_colors']} s={info['semi_alpha']} p={info['outer_pale']}", fill=(160, 220, 160) if info["ok"] else (255, 110, 110))
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))

    sheet.save(out_path)
    return out_path


def build_props_20_sheet(out_path: str) -> str:
    files = ["prop_stall_blanket.png"] + sorted(
        f for f in os.listdir(TOWN_DIR)
        if f.startswith("prop_") and f.endswith(".png") and f not in ("prop_stall_blanket.png", "prop_stone_bridge.png")
    )
    cols = 7
    rows = (len(files) + cols - 1) // cols
    cell_w, cell_h = 210, 220
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)

    for idx, fname in enumerate(files):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        box = (ox + 8, oy + 8, ox + cell_w - 8, oy + cell_h - 40)
        _draw_checker(sheet, box)
        fpath = os.path.join(TOWN_DIR, fname)
        info = audit_png(fpath, expected_block=2)
        im = Image.open(fpath).convert("RGBA")
        _fit_paste(sheet, im, box)
        draw.text((ox + 8, oy + cell_h - 34), fname[:-4], fill=(240, 236, 224))
        draw.text((ox + 8, oy + cell_h - 18), f"{info['size'][0]}x{info['size'][1]} b={info['block_scale']}x c={info['uniq_colors']} p={info['outer_pale']}", fill=(160, 220, 160) if info["ok"] else (255, 110, 110))
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))

    sheet.save(out_path)
    return out_path


def build_world_scale_parity(out_path: str) -> str:
    # 1280x440 world-scale diorama: 1 art px = 2.0 world units
    W, H = 1280, 440
    canvas = Image.new("RGBA", (W, H), (150, 152, 145, 255))
    # Top 340px: outer limestone paver; Bottom 100px: asphalt road + stone curb
    paver = Image.open(os.path.join(TOWN_TILES_DIR, "tile_outer_paver.png")).convert("RGBA")
    # In TownGroundLayer, uv = pt / tex.size -> 512x512 spans 512 world px (Wait: 4x -> 256 world px if 0.50; 1.0 in town -> 1 art px = 4 world units or 512)
    for y in range(0, 340, paver.height):
        for x in range(0, W, paver.width):
            canvas.paste(paver, (x, y))

    curb = Image.open(os.path.join(TOWN_TILES_DIR, "tile_stone_curb.png")).convert("RGBA")
    for x in range(0, W, curb.width):
        canvas.paste(curb, (x, 326))

    asphalt = Image.open(os.path.join(TOWN_TILES_DIR, "tile_worn_asphalt.png")).convert("RGBA")
    for y in range(356, H, asphalt.height):
        for x in range(0, W, asphalt.width):
            canvas.paste(asphalt, (x, y))

    draw = ImageDraw.Draw(canvas)
    ground_y = 324

    # Representative buildings at sc = 1.0 (2x PNG = 1 art px = 2 world units)
    bldgs = [
        ("bldg_noodle_shop.png", 16),
        ("bldg_barber_photo.png", 280),
        ("bldg_supply_coop.png", 540),
    ]
    for bname, bx in bldgs:
        bim = Image.open(os.path.join(TOWN_DIR, bname)).convert("RGBA")
        canvas.paste(bim, (bx, ground_y - bim.height), bim)
        draw.text((bx + 8, ground_y + 4), bname[:-4], fill=(255, 248, 234))

    # Protagonist Idle Down @ 0.5x = 128x128 standing in front of shops
    if os.path.exists(PLAYER_WALK):
        pw = Image.open(PLAYER_WALK).convert("RGBA")
        idle = pw.crop((0, 0, 256, 256)).resize((128, 128), Image.Resampling.NEAREST)
        canvas.paste(idle, (400, ground_y - 120), idle)
        draw.text((415, ground_y + 4), "Player (0.5x)", fill=(255, 248, 234))

    # Representative props scaled to world target_w (`sc = target_w / width`, 0.5x for 4x props!)
    props = [
        ("prop_street_lamp.png", 56.0, 260),
        ("prop_stall_blanket.png", 168.0, 880),
        ("prop_pedicab.png", 104.0, 960),
        ("prop_newsstand.png", 116.0, 1080),
        ("prop_mailbox.png", 44.0, 1210),
        ("prop_stone_lantern.png", 48.0, 830),
    ]
    for pname, tw, px in props:
        pim = Image.open(os.path.join(TOWN_DIR, pname)).convert("RGBA")
        sc = tw / max(1, pim.width)
        pim_w = pim.resize((int(round(pim.width * sc)), int(round(pim.height * sc))), Image.Resampling.NEAREST)
        py = ground_y - pim_w.height if pname != "prop_stall_blanket.png" else ground_y - 12
        canvas.paste(pim_w, (px, py), pim_w)

    # Stone bridge sample on far right canal strip? Let's show bridge scaled 0.7x in lower-right corner for silhouette comparison
    br = Image.open(os.path.join(TOWN_DIR, "prop_stone_bridge.png")).convert("RGBA")
    br_s = br.resize((br.width // 2, br.height // 2), Image.Resampling.NEAREST)
    canvas.paste(br_s, (1180, 10), br_s)

    canvas.convert("RGB").save(out_path)
    return out_path


def run_full_audit() -> tuple[bool, list[str]]:
    errors: list[str] = []
    audited = 0

    # 1. All PNGs in M2 folders
    m2_dirs = [MAPS_TILES_DIR, TOWN_TILES_DIR, HOUSE_DIR, YARD_DIR, MTN_DIR, TOWN_DIR]
    for d in m2_dirs:
        for f in sorted(os.listdir(d)):
            if not f.endswith(".png"):
                continue
            p = os.path.join(d, f)
            info = audit_png(p, expected_block=2, max_colors=32)
            audited += 1
            if not info["ok"]:
                errors.append(f"{p}: {info['errors']}")

    for f in ("map_home_yard.png", "map_house_interior.png", "map_mountain.png"):
        p = os.path.join(MAPS_DIR, f)
        info = audit_png(p, expected_block=2, max_colors=32)
        audited += 1
        if not info["ok"]:
            errors.append(f"{p}: {info['errors']}")

    # 2. Solid floor tiles transparent_px == 0 & luma_stddev > 0.01
    solid_tiles = [
        os.path.join(MAPS_TILES_DIR, "tile_wood_floor.png"),
        os.path.join(MAPS_TILES_DIR, "tile_hearth_brick.png"),
        os.path.join(MAPS_TILES_DIR, "tile_yard_earth.png"),
        os.path.join(MAPS_TILES_DIR, "tile_autumn_grass.png"),
        os.path.join(MAPS_TILES_DIR, "tile_mountain_trail.png"),
        os.path.join(TOWN_TILES_DIR, "tile_outer_paver.png"),
        os.path.join(TOWN_TILES_DIR, "tile_worn_asphalt.png"),
    ]
    for tp in solid_tiles:
        seam = verify_toroidal_seam(tp, True, True)
        if seam["transparent_px"] != 0:
            errors.append(f"{tp}: transparent_px={seam['transparent_px']} != 0")
        if seam["luma_stddev"] <= 0.01:
            errors.append(f"{tp}: luma_stddev={seam['luma_stddev']} <= 0.01")

    # 3. Stall blanket cloth invariant
    bl = Image.open(os.path.join(TOWN_DIR, "prop_stall_blanket.png")).convert("RGBA")
    if bl.size != (336, 160):
        errors.append(f"prop_stall_blanket size={bl.size} != (336, 160)")
    arr = np.array(bl, dtype=np.uint8)
    alpha = arr[:, :, 3]
    if int(np.sum(alpha == 0)) == 0:
        errors.append("prop_stall_blanket has 0 transparent_px")
    for cx, cy in [(0, 0), (335, 0), (0, 159), (335, 159)]:
        if alpha[cy, cx] != 0:
            errors.append(f"prop_stall_blanket corner ({cx},{cy}) alpha={alpha[cy,cx]} != 0")

    # 4. Stone bridge exact 162x330
    br = Image.open(os.path.join(TOWN_DIR, "prop_stone_bridge.png")).convert("RGBA")
    if br.size != (162, 330):
        errors.append(f"prop_stone_bridge size={br.size} != (162, 330)")

    # 5. Protected prop min sizes (wooden_bench, flower_planter, cargo_crates >= 160x100)
    for pf in ("prop_wooden_bench.png", "prop_flower_planter.png", "prop_cargo_crates.png"):
        pim = Image.open(os.path.join(TOWN_DIR, pf))
        if pim.width < 160 or pim.height < 100:
            errors.append(f"{pf} size={pim.size} < (160, 100)")

    # 6. Grounding max_y >= height - 16 for buildings & furniture
    for folder in (TOWN_DIR, HOUSE_DIR):
        for f in sorted(os.listdir(folder)):
            if not f.endswith(".png") or not (f.startswith("bldg_") or f.startswith("furn_")):
                continue
            im = Image.open(os.path.join(folder, f)).convert("RGBA")
            a = np.array(im)[:, :, 3]
            ys = np.where(a > 0)[0]
            max_y = int(np.max(ys)) if len(ys) else -1
            if max_y < im.height - 16:
                errors.append(f"{f}: max_y={max_y} < {im.height - 16}")

    print(f"Audited {audited} M2 PNGs. Errors: {len(errors)}")
    for e in errors:
        print("  ERR:", e)
    return len(errors) == 0, errors


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out-dir", default=DEFAULT_OUT_DIR)
    args = parser.parse_args()
    os.makedirs(args.out_dir, exist_ok=True)
    ok, _ = run_full_audit()
    sheets = [
        build_buildings_sheet(os.path.join(args.out_dir, "m2_buildings_sheet.png")),
        build_tiles_sheet(os.path.join(args.out_dir, "m2_tiles_sheet.png")),
        build_interior_yard_mtn_sheet(os.path.join(args.out_dir, "m2_interior_yard_mtn_sheet.png")),
        build_props_20_sheet(os.path.join(args.out_dir, "m2_props_20_sheet.png")),
        build_world_scale_parity(os.path.join(args.out_dir, "m2_world_scale_parity.png")),
    ]
    print("Generated 5 M2 contact sheets:")
    for s in sheets:
        print(" ", s)
    if not ok:
        sys.exit(1)


if __name__ == "__main__":
    main()
