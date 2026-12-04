#!/usr/bin/env python3
"""
Builds visual QA contact sheets for Milestone M1:
1. m1_items_contact_sheet.png (all 36 items at 128x128 + 32x32 UI preview on split light/dark bg)
2. m1_farm_contact_sheet.png (all 21 farm PNGs: composited on soil with HomeYardController offsets + isolated alpha)
3. m1_scale_parity_check.png (protagonist Idle Down @ 0.5x beside soil, mature crops, chestnut_bush, tools on tile_yard_earth)
"""

from __future__ import annotations

import argparse
import os
import sys

from PIL import Image, ImageDraw

ART_DIR = os.path.dirname(os.path.abspath(__file__))
if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from pixel_common import ROOT_DIR, audit_png  # noqa: E402

DEFAULT_OUT_DIR = "/Users/zhangcong/.gemini/antigravity/brain/f8376882-80f8-4665-afa2-2587af41c0b4/scratch/.agents/teamwork/sub_orch_M1"
ITEMS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "items")
FARM_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "farm")
PLAYER_WALK = os.path.join(ROOT_DIR, "assets", "sprites_2d", "player", "player_walk_sheet.png")
YARD_TILE = os.path.join(ROOT_DIR, "assets", "sprites_2d", "maps", "tiles", "tile_yard_earth.png")


def _draw_checker(img: Image.Image, box: tuple[int, int, int, int], c1=(40, 44, 52), c2=(52, 56, 66), step: int = 8) -> None:
    draw = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    for yy in range(y0, y1, step):
        for xx in range(x0, x1, step):
            col = c1 if (((xx - x0) // step + (yy - y0) // step) % 2 == 0) else c2
            draw.rectangle([xx, yy, min(x1 - 1, xx + step - 1), min(y1 - 1, yy + step - 1)], fill=col)


def build_items_contact_sheet(out_path: str) -> str:
    files = sorted(f for f in os.listdir(ITEMS_DIR) if f.endswith(".png"))
    cols = 6
    rows = (len(files) + cols - 1) // cols
    cell_w, cell_h = 200, 176
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)

    for idx, fname in enumerate(files):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        # Split light parchment left vs dark checker right inside icon slot
        draw.rectangle([ox + 8, oy + 8, ox + 72, oy + 136], fill=(234, 222, 194))
        _draw_checker(sheet, (ox + 72, oy + 8, ox + 136, oy + 136))
        # Also 32x32 UI inset box on right
        draw.rectangle([ox + 144, oy + 18, ox + 190, oy + 64], fill=(234, 222, 194), outline=(90, 96, 110))
        draw.rectangle([ox + 144, oy + 76, ox + 190, oy + 122], fill=(42, 46, 54), outline=(90, 96, 110))

        fpath = os.path.join(ITEMS_DIR, fname)
        info = audit_png(fpath, expected_size=(128, 128), expected_block=4)
        im = Image.open(fpath).convert("RGBA")
        sheet.paste(im, (ox + 8, oy + 8), im)

        im32 = im.resize((32, 32), Image.Resampling.NEAREST)
        sheet.paste(im32, (ox + 151, oy + 25), im32)
        sheet.paste(im32, (ox + 151, oy + 83), im32)

        item_id = fname[:-4]
        status = "OK" if info["ok"] else "ERR"
        draw.text((ox + 10, oy + 142), f"{item_id}", fill=(240, 236, 224))
        draw.text(
            (ox + 10, oy + 156),
            f"c={info['uniq_colors']} pale={info['outer_pale']} b={info['block_scale']}x [{status}]",
            fill=(160, 220, 160) if info["ok"] else (255, 110, 110),
        )
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    sheet.save(out_path)
    return out_path


def build_farm_contact_sheet(out_path: str) -> str:
    files = sorted(f for f in os.listdir(FARM_DIR) if f.endswith(".png"))
    soil_dry = Image.open(os.path.join(FARM_DIR, "soil_tilled.png")).convert("RGBA")
    soil_wet = Image.open(os.path.join(FARM_DIR, "soil_wet.png")).convert("RGBA")

    cols = 7
    rows = (len(files) + cols - 1) // cols
    cell_w, cell_h = 248, 194
    sheet = Image.new("RGB", (cols * cell_w, rows * cell_h), (26, 28, 34))
    draw = ImageDraw.Draw(sheet)

    for idx, fname in enumerate(files):
        r, c = divmod(idx, cols)
        ox, oy = c * cell_w, r * cell_h
        fpath = os.path.join(FARM_DIR, fname)
        info = audit_png(fpath, expected_block=2)
        im = Image.open(fpath).convert("RGBA")
        name = fname[:-4]

        # Left half: composited onto soil using HomeYardController exact offsets
        left_box = (ox + 6, oy + 6, ox + 122, oy + 152)
        draw.rectangle(left_box, fill=(118, 92, 64))
        if name.startswith("soil_"):
            sx = ox + 6 + (116 - im.width) // 2
            sy = oy + 6 + (146 - im.height) // 2
            sheet.paste(im, (sx, sy), im)
        elif name == "chestnut_bush":
            sx = ox + 6 + (116 - im.width) // 2
            sy = oy + 6 + (146 - im.height) // 2
            sheet.paste(im, (sx, sy), im)
        else:
            # Soil centered near (ox+64, oy+100)
            soil = soil_wet if name != "crop_seeds" else soil_dry
            soil_cx, soil_cy = ox + 64, oy + 100
            sheet.paste(soil, (soil_cx - soil.width // 2, soil_cy - soil.height // 2), soil)
            # HomeYardController: crop_holder = pos + (0, 14), centered=true, offset.y
            if name == "crop_seeds":
                off_y = -16.0
            elif name == "crop_sprout":
                off_y = -26.0
            elif name == "crop_growing":
                off_y = -34.0
            else:
                off_y = -float(im.height) * 0.44
            crop_cx = soil_cx
            crop_cy = int(round(soil_cy + 14.0 + off_y))
            sheet.paste(im, (crop_cx - im.width // 2, crop_cy - im.height // 2), im)

        # Right half: isolated alpha sprite on dark checker
        right_box = (ox + 126, oy + 6, ox + 242, oy + 152)
        _draw_checker(sheet, right_box)
        rx = ox + 126 + (116 - min(112, im.width)) // 2
        ry = oy + 6 + (146 - min(140, im.height)) // 2
        disp = im if im.width <= 112 else im.resize((112, 112), Image.Resampling.NEAREST)
        sheet.paste(disp, (rx, ry), disp)

        status = "OK" if info["ok"] else "ERR"
        draw.text((ox + 8, oy + 158), f"{name}", fill=(240, 236, 224))
        draw.text(
            (ox + 8, oy + 174),
            f"{info['size'][0]}x{info['size'][1]} c={info['uniq_colors']} p={info['outer_pale']} [{status}]",
            fill=(160, 220, 160) if info["ok"] else (255, 110, 110),
        )
        draw.rectangle([ox, oy, ox + cell_w - 1, oy + cell_h - 1], outline=(62, 68, 80))

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    sheet.save(out_path)
    return out_path


def build_scale_parity_check(out_path: str) -> str:
    # Render a 720x280 yard diorama at exact world scale (1 art px = 2 world units)
    canvas = Image.new("RGBA", (720, 280), (140, 108, 74, 255))
    if os.path.exists(YARD_TILE):
        yt = Image.open(YARD_TILE).convert("RGBA")
        yt_world = yt.resize((yt.width // 2, yt.height // 2), Image.Resampling.NEAREST)
        for y in range(0, 280, yt_world.height):
            for x in range(0, 720, yt_world.width):
                canvas.paste(yt_world, (x, y))

    draw = ImageDraw.Draw(canvas)
    # Draw protagonist Idle Down (col 0, row 0 of 7x4 sheet = 256x256 -> 0.5x = 128x128)
    if os.path.exists(PLAYER_WALK):
        pw = Image.open(PLAYER_WALK).convert("RGBA")
        idle_down = pw.crop((0, 0, 256, 256)).resize((128, 128), Image.Resampling.NEAREST)
        canvas.paste(idle_down, (26, 62), idle_down)
        draw.text((34, 198), "ChenMing (0.5x)", fill=(255, 248, 234))

    # Place 5 plots across x=180..540 showing tilled, sprout, mature crops
    soil_dry = Image.open(os.path.join(FARM_DIR, "soil_tilled.png")).convert("RGBA")
    soil_wet = Image.open(os.path.join(FARM_DIR, "soil_wet.png")).convert("RGBA")
    demos = [
        ("soil_tilled", None, 185, 145),
        ("crop_mature_cabbage", -92 * 0.44, 290, 145),
        ("crop_mature_apple", -92 * 0.44, 395, 145),
        ("crop_mature_watermelon", -92 * 0.44, 500, 145),
    ]
    for name, off_y, cx, cy in demos:
        soil = soil_dry if name == "soil_tilled" else soil_wet
        canvas.paste(soil, (cx - soil.width // 2, cy - soil.height // 2), soil)
        if off_y is not None:
            cr = Image.open(os.path.join(FARM_DIR, f"{name}.png")).convert("RGBA")
            canvas.paste(cr, (cx - cr.width // 2, int(round(cy + 14 + off_y)) - cr.height // 2), cr)
        draw.text((cx - 40, cy + 54), name.replace("crop_mature_", ""), fill=(255, 248, 234))

    # Chestnut bush on right
    bush = Image.open(os.path.join(FARM_DIR, "chestnut_bush.png")).convert("RGBA")
    canvas.paste(bush, (574, 62), bush)
    draw.text((596, 198), "chestnut_bush", fill=(255, 248, 234))

    # Sample tools & fruits at 0.5x (64x64 world / UI comparison) at bottom strip
    sample_items = ["hoe", "watering_can", "sickle", "apple", "plum", "loquat", "persimmon", "watermelon", "peach_seed"]
    for idx, iid in enumerate(sample_items):
        im = Image.open(os.path.join(ITEMS_DIR, f"{iid}.png")).convert("RGBA").resize((48, 48), Image.Resampling.NEAREST)
        tx = 30 + idx * 74
        canvas.paste(im, (tx, 218), im)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    canvas.convert("RGB").save(out_path)
    return out_path


def main() -> None:
    parser = argparse.ArgumentParser()
    parser.add_argument("--out-dir", default=DEFAULT_OUT_DIR)
    args = parser.parse_args()
    os.makedirs(args.out_dir, exist_ok=True)
    p1 = build_items_contact_sheet(os.path.join(args.out_dir, "m1_items_contact_sheet.png"))
    p2 = build_farm_contact_sheet(os.path.join(args.out_dir, "m1_farm_contact_sheet.png"))
    p3 = build_scale_parity_check(os.path.join(args.out_dir, "m1_scale_parity_check.png"))
    print("Generated contact sheets:")
    for p in (p1, p2, p3):
        print(" ", p)


if __name__ == "__main__":
    main()
