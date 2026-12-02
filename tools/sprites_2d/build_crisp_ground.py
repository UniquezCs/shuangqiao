#!/usr/bin/env python3
"""Composite a crisp native-resolution 2240x1260 2D town ground map from seamless tiles."""
from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ART = Path("/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf")
OUT_GROUND = ROOT / "assets/sprites_2d/town/town_ground_base.png"
OUT_CHECK = ART / "sprites_2d_review/ground_crispness_check.png"

TILE_BRICK = ART / "red_brick_pavement_tile_v3_1796201045077.jpg"
TILE_FLAGSTONE = ART / "tile_flagstone_street_v2_1796201052822.jpg"
TILE_GRASS = ART / "grass_wildflower_cobble_tile_v2_1796201010083.jpg"
STRIP_EMBANKMENT = ART / "jiangnan_canal_embankment_seamless_1796201018899.jpg"

W, H = 2240, 1260


def make_toroidal_seamless(tile: Image.Image, blend_px: int = 8) -> Image.Image:
    """Softly blend only a very thin border band against its toroidal wrap to keep ink crisp."""
    arr = np.asarray(tile.convert("RGBA"), dtype=np.float32)
    h, w, _ = arr.shape
    if blend_px <= 0:
        return tile.convert("RGBA")

    # Horizontal seam blend over +/- blend_px at x=0 boundary
    out = arr.copy()
    for dx in range(blend_px):
        alpha = 0.5 * (1.0 - np.cos(np.pi * dx / float(blend_px)))  # 0 at seam -> 1 interior
        # Wait: blend left edge (dx) with wrapped right edge (w - 1 - dx)? No, shift by w//2 would blur whole edge.
        # Pair pixels across x=0: right-most blend_px and left-most blend_px smoothly average at x=0
        t = 0.5 * (1.0 - float(dx) / float(blend_px))
        left_col = arr[:, dx, :]
        right_col = arr[:, w - blend_px + dx, :]
        # Smooth cross-mix only near boundary
        out[:, dx, :] = left_col * (1.0 - t) + arr[:, (w - blend_px + dx) % w, :] * t * 0.35 + left_col * (t * 0.65)
        out[:, w - 1 - dx, :] = arr[:, w - 1 - dx, :] * (1.0 - t * 0.35) + arr[:, (blend_px - 1 - dx) % w, :] * (t * 0.35)
    return Image.fromarray(np.clip(out, 0, 255).astype(np.uint8), "RGBA")


def tile_region(tile_img: Image.Image, width: int, height: int, phase_x: int = 0, phase_y: int = 0, alternate_mirror_x: bool = False) -> Image.Image:
    tw, th = tile_img.size
    canvas = Image.new("RGBA", (width, height), (0, 0, 0, 255))
    flipped = tile_img.transpose(Image.FLIP_LEFT_RIGHT) if alternate_mirror_x else tile_img
    start_tx = -1
    end_tx = (width + tw - 1) // tw + 1
    start_ty = -1
    end_ty = (height + th - 1) // th + 1
    for ty in range(start_ty, end_ty):
        for tx in range(start_tx, end_tx):
            src = flipped if (alternate_mirror_x and (tx % 2 != 0)) else tile_img
            px = tx * tw - phase_x
            py = ty * th - phase_y
            canvas.paste(src, (px, py))
    return canvas


def main() -> None:
    OUT_CHECK.parent.mkdir(parents=True, exist_ok=True)
    canvas = Image.new("RGBA", (W, H), (210, 200, 185, 255))
    shade = Image.new("RGBA", (W, H), (0, 0, 0, 0))
    sdraw = ImageDraw.Draw(shade)

    # Load and downsample tiles to native crisp game scale (~300-384px repeat -> ~3x shrink from 1024px)
    brick_raw = Image.open(TILE_BRICK).convert("RGBA")
    brick_tile = brick_raw.resize((300, 300), Image.Resampling.LANCZOS)

    flag_raw = Image.open(TILE_FLAGSTONE).convert("RGBA")
    flag_tile = flag_raw.resize((320, 320), Image.Resampling.LANCZOS)

    grass_raw = Image.open(TILE_GRASS).convert("RGBA")
    grass_tile = grass_raw.resize((384, 384), Image.Resampling.LANCZOS)

    emb_raw = Image.open(STRIP_EMBANKMENT).convert("RGBA")
    ew, eh = emb_raw.size  # 1376x768

    # 1. North Brick Terrace (y = 0 .. 304)
    terrace = tile_region(brick_tile, W, 304, phase_x=20, phase_y=12)
    canvas.paste(terrace, (0, 0))

    # 2. Sunlit Flagstone Market Street (y = 320 .. 648)
    street = tile_region(flag_tile, W, 328, phase_x=40, phase_y=0)
    canvas.paste(street, (0, 320))

    # 3. Riverside Red-Brick Promenade (y = 648 .. 728)
    promenade = tile_region(brick_tile, W, 82, phase_x=90, phase_y=40)
    canvas.paste(promenade, (0, 648))

    # 4. Terrace Stone Curb (y = 296 .. 324) carved cleanly from embankment coping slabs
    coping_crop = emb_raw.crop((0, int(eh * 0.085), ew, int(eh * 0.245)))
    coping_tile = coping_crop.resize((360, 28), Image.Resampling.LANCZOS)
    curb_north = tile_region(coping_tile, W, 28, alternate_mirror_x=True)
    canvas.paste(curb_north, (0, 296))

    # Crisp dark ink separation + subtle alpha-composited drop shadow under terrace curb & promenade seam
    sdraw.line([(0, 296), (W, 296)], fill=(44, 34, 30, 220), width=2)
    sdraw.line([(0, 324), (W, 324)], fill=(44, 34, 30, 230), width=2)
    sdraw.rectangle([0, 325, W, 332], fill=(64, 52, 42, 48))

    sdraw.line([(0, 648), (W, 648)], fill=(44, 34, 30, 200), width=2)
    sdraw.rectangle([0, 644, W, 648], fill=(64, 52, 42, 34))

    # 5. Clear Jade-Teal Canal Water Body first (y = 835 .. 1060), painted BEHIND embankment lip
    water_src = emb_raw.crop((int(ew * 0.30), int(eh * 0.77), int(ew * 0.70), int(eh * 0.98)))
    water_tile = water_src.resize((320, 226), Image.Resampling.LANCZOS)
    water_band = tile_region(water_tile, W, 226, alternate_mirror_x=True)
    canvas.paste(water_band, (0, 835))

    # 6. North Stone Canal Embankment Wall + Crisp Waterline (y = 724 .. 852)
    # Crop coping + ashlar stone blocks right to bottom of dark waterline edge (y/eh = 0.680)
    wall_crop = emb_raw.crop((0, int(eh * 0.08), ew, int(eh * 0.682)))
    wall_tile = wall_crop.resize((374, 128), Image.Resampling.LANCZOS)
    wall_band = tile_region(wall_tile, W, 128, alternate_mirror_x=True)
    canvas.paste(wall_band, (0, 724))
    sdraw.line([(0, 724), (W, 724)], fill=(44, 34, 30, 220), width=2)
    sdraw.line([(0, 851), (W, 851)], fill=(44, 34, 30, 210), width=2)

    # Subtle ambient shading along top of canal under embankment wall + south curb reflection
    for dy in range(18):
        a = int(58 * (1.0 - dy / 18.0))
        sdraw.line([(0, 852 + dy), (W, 852 + dy)], fill=(22, 46, 50, a), width=1)
    for dy in range(12):
        a = int(42 * (dy / 12.0))
        sdraw.line([(0, 1044 + dy), (W, 1044 + dy)], fill=(24, 48, 52, a), width=1)

    # 7. South Stone Coping Curb separating water from south grassy bank (y = 1054 .. 1084)
    south_curb_tile = coping_crop.resize((360, 30), Image.Resampling.LANCZOS)
    south_curb = tile_region(south_curb_tile, W, 30, phase_x=110, alternate_mirror_x=True)
    canvas.paste(south_curb, (0, 1054))
    sdraw.line([(0, 1054), (W, 1054)], fill=(44, 34, 30, 215), width=2)
    sdraw.line([(0, 1084), (W, 1084)], fill=(44, 34, 30, 215), width=2)

    # 8. Crisp Grass, Wildflowers & River Cobbles (y = 1085 .. 1260)
    grass_band = tile_region(grass_tile, W, H - 1085, phase_x=45, phase_y=28)
    canvas.paste(grass_band, (0, 1085))
    sdraw.rectangle([0, 1085, W, 1091], fill=(55, 75, 36, 48))

    canvas = Image.alpha_composite(canvas, shade)
    canvas.save(OUT_GROUND)
    print(f"Saved crisp ground: {OUT_GROUND} ({canvas.size})")

    # Build 1:1 visual inspection sheet (full miniature + 100% crispness crops of brick/flagstone/wall/grass)
    chk = Image.new("RGBA", (1400, 920), (242, 236, 224, 255))
    mini = canvas.resize((1120, 630), Image.Resampling.LANCZOS)
    chk.paste(mini, (140, 20))
    crops = [
        ("Brick Terrace 1:1", canvas.crop((320, 120, 620, 360))),
        ("Flagstone Street 1:1", canvas.crop((960, 360, 1260, 600))),
        ("Canal Wall 1:1", canvas.crop((540, 715, 840, 955))),
        ("Grass & Flowers 1:1", canvas.crop((860, 1045, 1160, 1260))),
    ]
    cdraw = ImageDraw.Draw(chk)
    for i, (title, cr) in enumerate(crops):
        x0 = 56 + i * 332
        y0 = 670
        chk.paste(cr.resize((300, 220), Image.Resampling.LANCZOS), (x0, y0))
        cdraw.rectangle([x0 - 1, y0 - 1, x0 + 301, y0 + 221], outline=(44, 34, 30, 255), width=2)
    chk.save(OUT_CHECK)
    print(f"Saved check sheet: {OUT_CHECK}")


if __name__ == "__main__":
    main()
