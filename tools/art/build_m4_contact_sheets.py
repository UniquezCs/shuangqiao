#!/usr/bin/env python3
"""
Builds M4 UI & WorldMap contact sheet (`m4_ui_contact_sheet.png`) for visual inspection.
"""

from __future__ import annotations

import os
import sys

from PIL import Image, ImageDraw

ART_DIR = os.path.dirname(os.path.abspath(__file__))
ROOT_DIR = os.path.dirname(os.path.dirname(ART_DIR))
UI_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "ui")
DEFAULT_OUT_DIR = "/Users/zhangcong/.gemini/antigravity/brain/b7c7f2b3-c894-4cb0-a8ad-bd750088c357/scratch/.agents/teamwork/sub_orch_M4"


def main() -> int:
    out_dir = sys.argv[1] if len(sys.argv) > 1 else DEFAULT_OUT_DIR
    os.makedirs(out_dir, exist_ok=True)
    out_path = os.path.join(out_dir, "m4_ui_contact_sheet.png")

    files = sorted(f for f in os.listdir(UI_DIR) if f.endswith(".png"))
    sheet = Image.new("RGBA", (1400, 1280), (42, 34, 28, 255))
    draw = ImageDraw.Draw(sheet)

    x, y = 20, 20
    row_h = 0
    for fn in files:
        im = Image.open(os.path.join(UI_DIR, fn)).convert("RGBA")
        # Scale down only world_map_canvas slightly for contact sheet display if needed
        disp = im
        if im.width > 640:
            disp = im.resize((im.width // 2, im.height // 2), Image.Resampling.NEAREST)
        box_w = max(disp.width + 20, 180)
        box_h = disp.height + 34
        if x + box_w > 1380:
            x = 20
            y += row_h + 16
            row_h = 0
        # Checkerboard behind transparent regions
        draw.rectangle([x, y, x + disp.width + 8, y + disp.height + 8], fill=(82, 74, 66, 255), outline=(180, 160, 130, 255))
        sheet.paste(disp, (x + 4, y + 4), disp)
        draw.text((x + 2, y + disp.height + 12), f"{fn} ({im.width}x{im.height})", fill=(245, 234, 210, 255))
        x += box_w + 14
        row_h = max(row_h, box_h)

    sheet.save(out_path, format="PNG")
    print(f"[M4-SHEET] Saved {out_path} ({sheet.size})")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
