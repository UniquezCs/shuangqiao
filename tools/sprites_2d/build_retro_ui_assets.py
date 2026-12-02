#!/usr/bin/env python3
"""Generate 1990s retro small-town ledger & woven-bamboo UI assets (painterly 9-slice PNGs)."""
from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image, ImageDraw, ImageFilter

OUT_DIR = Path("/Users/zhangcong/Project/shuangqiao-town-stories/assets/sprites_2d/ui")


def _rng(seed: int) -> np.random.Generator:
    return np.random.default_rng(seed)


def _paper_noise(h: int, w: int, base_rgb: tuple[int, int, int], seed: int, amp: float = 5.5) -> np.ndarray:
    g = _rng(seed)
    fine = g.normal(0.0, amp, (h, w, 1)).astype(np.float32)
    # Soft warm mottling at low frequency
    small = g.normal(0.0, amp * 1.4, (max(4, h // 12), max(4, w // 12), 1)).astype(np.float32)
    mottle_img = Image.fromarray(np.clip(small[:, :, 0] + 128.0, 0, 255).astype(np.uint8)).resize(
        (w, h), Image.Resampling.BILINEAR
    )
    mottle = (np.array(mottle_img, dtype=np.float32)[:, :, None] - 128.0) * 0.8
    # Horizontal subtle paper fibers
    fibers = np.sin(np.linspace(0, np.pi * (h / 7.0), h))[:, None, None].astype(np.float32) * 1.6
    arr = np.empty((h, w, 4), dtype=np.float32)
    arr[:, :, 0] = base_rgb[0]
    arr[:, :, 1] = base_rgb[1]
    arr[:, :, 2] = base_rgb[2]
    arr[:, :, :3] += fine + mottle + fibers
    arr[:, :, 3] = 255.0
    return np.clip(arr, 0, 255).astype(np.uint8)


def _wood_frame(img: Image.Image, border: int, radius: int, seed: int) -> Image.Image:
    """Paint a rich walnut wood outer border with grain, inner bevel, and corner brass studs."""
    w, h = img.size
    arr = np.array(img, dtype=np.float32)
    g = _rng(seed)

    yy, xx = np.mgrid[0:h, 0:w]
    # Rounded rectangle SDF mask
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist_outer = np.sqrt(cx * cx + cy * cy) - radius

    in_r = max(2, radius - border // 2)
    icx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - border - in_r), 0.0)
    icy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - border - in_r), 0.0)
    dist_inner = np.sqrt(icx * icx + icy * icy) - in_r

    outside = dist_outer > 0.5
    wood_mask = (~outside) & (dist_inner >= -0.5)

    # Wood grain streaks (vertical on left/right, horizontal on top/bottom)
    horiz_band = (yy < border) | (yy >= h - border)
    grain_h = np.sin(yy * 0.65 + np.sin(xx * 0.08) * 1.4) * 9.0 + g.normal(0.0, 2.5, (h, w))
    grain_v = np.sin(xx * 0.65 + np.sin(yy * 0.08) * 1.4) * 9.0 + g.normal(0.0, 2.5, (h, w))
    grain = np.where(horiz_band, grain_h, grain_v)

    base_wood = np.array([96.0, 61.0, 38.0], dtype=np.float32)
    wood_rgb = base_wood[None, None, :] + grain[:, :, None] * np.array([1.0, 0.72, 0.50])[None, None, :]

    # Top/left light bevel, bottom/right dark bevel
    top_lit = (yy < 4) | (xx < 4)
    bot_dark = (yy >= h - 4) | (xx >= w - 4)
    wood_rgb[top_lit] += 22.0
    wood_rgb[bot_dark] -= 20.0

    # Inner shadow on paper next to wood frame
    paper_shadow = (dist_inner < 0.0) & (dist_inner > -7.0)
    shadow_factor = np.clip(1.0 - (7.0 + dist_inner) * 0.035, 0.78, 1.0)
    arr[paper_shadow, :3] *= shadow_factor[paper_shadow, None]

    # Apply wood pixels
    arr[wood_mask, :3] = np.clip(wood_rgb[wood_mask], 0, 255)
    # Dark outer ink outline (1.5px)
    outline = (dist_outer <= 0.5) & (dist_outer > -1.8)
    arr[outline, :3] = np.array([42.0, 25.0, 16.0])
    # Anti-aliased outer alpha
    alpha = np.clip(0.8 - dist_outer, 0.0, 1.0) * 255.0
    arr[:, :, 3] = np.where(outside, alpha, 255.0)

    out = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(out)

    # Inner dark ink edge separating wood & paper
    draw.rounded_rectangle(
        [border, border, w - 1 - border, h - 1 - border],
        radius=in_r,
        outline=(54, 34, 22, 235),
        width=2,
    )

    # Brass corner studs
    stud_off = border // 2
    for sx, sy in [
        (stud_off, stud_off),
        (w - 1 - stud_off, stud_off),
        (stud_off, h - 1 - stud_off),
        (w - 1 - stud_off, h - 1 - stud_off),
    ]:
        draw.ellipse([sx - 4, sy - 4, sx + 4, sy + 4], fill=(198, 156, 78, 255), outline=(66, 44, 22, 255))
        draw.ellipse([sx - 2, sy - 2, sx, sy], fill=(242, 214, 146, 255))

    return out


def build_panel_retro_wood() -> None:
    w, h = 256, 256
    border = 16
    paper = _paper_noise(h, w, (244, 234, 211), seed=101, amp=4.8)
    img = Image.fromarray(paper, "RGBA")
    draw = ImageDraw.Draw(img)
    # Subtle vintage ledger double border inside the paper
    m1 = border + 7
    m2 = border + 11
    draw.rectangle([m1, m1, w - 1 - m1, h - 1 - m1], outline=(176, 68, 52, 145), width=2)
    draw.rectangle([m2, m2, w - 1 - m2, h - 1 - m2], outline=(176, 68, 52, 85), width=1)
    # Faint ledger horizontal rules
    for ry in range(border + 28, h - border - 16, 22):
        draw.line([(m2 + 6, ry), (w - 1 - m2 - 6, ry)], fill=(140, 152, 166, 38), width=1)
    out = _wood_frame(img, border=border, radius=10, seed=102)
    out.save(OUT_DIR / "panel_retro_wood.png")


def build_hud_wooden_ledger() -> None:
    w, h = 480, 108
    border = 12
    paper = _paper_noise(h, w, (245, 234, 209), seed=201, amp=4.5)
    img = Image.fromarray(paper, "RGBA")
    draw = ImageDraw.Draw(img)
    # Red ledger top header rule + faint horizontal line (9-slice safe horizontally)
    draw.line([(border + 8, 44), (w - 1 - border - 8, 44)], fill=(178, 62, 48, 145), width=2)
    draw.line([(border + 8, 48), (w - 1 - border - 8, 48)], fill=(178, 62, 48, 70), width=1)
    draw.line([(border + 8, 74), (w - 1 - border - 8, 74)], fill=(125, 142, 162, 55), width=1)
    out = _wood_frame(img, border=border, radius=9, seed=202)
    out.save(OUT_DIR / "hud_wooden_ledger.png")


def build_bamboo_slot(hover: bool) -> None:
    w, h = 128, 128
    g = _rng(301 if not hover else 302)
    arr = np.zeros((h, w, 4), dtype=np.float32)

    base = np.array([224.0, 200.0, 154.0]) if not hover else np.array([242.0, 220.0, 168.0])
    arr[:, :, :3] = base[None, None, :]

    # Woven bamboo basket diagonal/cross slats
    yy, xx = np.mgrid[0:h, 0:w]
    cell = 16
    bx = (xx // cell) % 2
    by = (yy // cell) % 2
    horiz_on_top = (bx ^ by) == 0

    local_y = (yy % cell) / float(cell)
    local_x = (xx % cell) / float(cell)
    slat_shade_h = np.sin(local_y * np.pi) * 18.0 - 9.0
    slat_shade_v = np.sin(local_x * np.pi) * 18.0 - 9.0
    weave = np.where(horiz_on_top, slat_shade_h, slat_shade_v)
    noise = g.normal(0.0, 3.2, (h, w))

    arr[:, :, 0] += weave + noise
    arr[:, :, 1] += (weave * 0.92) + noise
    arr[:, :, 2] += (weave * 0.72) + noise

    # Soft vignette inside cell
    dx = np.abs(xx - (w - 1) / 2.0) / (w / 2.0)
    dy = np.abs(yy - (h - 1) / 2.0) / (h / 2.0)
    edge_dist = np.maximum(dx, dy)
    vign = 1.0 - np.clip((edge_dist - 0.65) * 0.55, 0.0, 0.25)
    arr[:, :, :3] *= vign[:, :, None]

    # Rounded corner alpha mask
    radius = 10.0
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist = np.sqrt(cx * cx + cy * cy) - radius
    arr[:, :, 3] = np.clip(0.8 - dist, 0.0, 1.0) * 255.0

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)
    rim_col = (182, 58, 42, 255) if hover else (98, 66, 38, 240)
    rim_w = 5 if hover else 4
    draw.rounded_rectangle([1, 1, w - 2, h - 2], radius=10, outline=rim_col, width=rim_w)
    if hover:
        draw.rounded_rectangle([6, 6, w - 7, h - 7], radius=7, outline=(244, 198, 92, 210), width=2)
    else:
        draw.rounded_rectangle([5, 5, w - 6, h - 6], radius=7, outline=(242, 224, 184, 125), width=2)

    fname = "slot_bamboo_hover.png" if hover else "slot_bamboo_normal.png"
    img.save(OUT_DIR / fname)


def build_button(fname: str, top_rgb: tuple[int, int, int], bot_rgb: tuple[int, int, int], border_rgb: tuple[int, int, int], seed: int) -> None:
    w, h = 160, 48
    g = _rng(seed)
    arr = np.zeros((h, w, 4), dtype=np.float32)
    t = np.linspace(0.0, 1.0, h)[:, None, None]
    grad = np.array(top_rgb)[None, None, :] * (1.0 - t) + np.array(bot_rgb)[None, None, :] * t
    grain = np.sin(np.linspace(0, 14, h))[:, None, None] * 3.5 + g.normal(0.0, 2.2, (h, w, 1))
    arr[:, :, :3] = grad + grain

    yy, xx = np.mgrid[0:h, 0:w]
    radius = 8
    cx = np.maximum(np.abs(xx - (w - 1) / 2.0) - (w / 2.0 - radius), 0.0)
    cy = np.maximum(np.abs(yy - (h - 1) / 2.0) - (h / 2.0 - radius), 0.0)
    dist = np.sqrt(cx * cx + cy * cy) - radius
    arr[:, :, 3] = np.clip(0.8 - dist, 0.0, 1.0) * 255.0

    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([1, 1, w - 2, h - 2], radius=radius, outline=border_rgb + (255,), width=2)
    draw.line([(8, 4), (w - 9, 4)], fill=(255, 246, 224, 110), width=2)
    draw.line([(8, h - 5), (w - 9, h - 5)], fill=(30, 18, 12, 85), width=2)
    img.save(OUT_DIR / fname)


def build_seal_badge() -> None:
    w, h = 64, 64
    arr = _paper_noise(h, w, (176, 48, 36), seed=501, amp=7.5)
    # Subtle stamp distress specks
    g = _rng(502)
    specks = g.random((h, w)) > 0.965
    arr[specks, :3] = np.clip(arr[specks, :3].astype(np.float32) + 46.0, 0, 255).astype(np.uint8)
    img = Image.fromarray(arr, "RGBA")
    draw = ImageDraw.Draw(img)
    draw.rounded_rectangle([2, 2, w - 3, h - 3], radius=6, outline=(122, 26, 18, 255), width=3)
    draw.rounded_rectangle([6, 6, w - 7, h - 7], radius=4, outline=(246, 226, 198, 185), width=2)
    img.save(OUT_DIR / "seal_badge.png")


def build_blanket_grid_cloth() -> None:
    """Flat edge-to-edge 384x256 coarse woven linen cloth matching prop_stall_blanket.png (6x4 grid)."""
    w, h = 384, 256
    g = _rng(601)
    arr = np.zeros((h, w, 4), dtype=np.float32)

    base = np.array([224.0, 206.0, 174.0], dtype=np.float32)
    arr[:, :, :3] = base[None, None, :]

    # Fine linen warp/weft weave + organic subtle folds
    yy, xx = np.mgrid[0:h, 0:w]
    warp = np.sin(xx * 1.57) * 3.8
    weft = np.sin(yy * 1.57) * 3.8
    fold = (
        np.sin(xx * 0.032 + yy * 0.045) * 5.0
        + np.cos(xx * 0.02 - yy * 0.038) * 3.5
    )
    noise = g.normal(0.0, 2.8, (h, w))
    delta = warp + weft + fold + noise
    arr[:, :, 0] += delta
    arr[:, :, 1] += delta * 0.94
    arr[:, :, 2] += delta * 0.85

    # Classic red & slate-blue woven stripes near top and bottom inner hem
    for y_start, col in [
        (7, (176, 94, 78)),
        (12, (112, 128, 144)),
        (h - 16, (112, 128, 144)),
        (h - 11, (176, 94, 78)),
    ]:
        arr[y_start : y_start + 3, 6 : w - 6, 0] = col[0] + noise[y_start : y_start + 3, 6 : w - 6] * 0.5
        arr[y_start : y_start + 3, 6 : w - 6, 1] = col[1] + noise[y_start : y_start + 3, 6 : w - 6] * 0.5
        arr[y_start : y_start + 3, 6 : w - 6, 2] = col[2] + noise[y_start : y_start + 3, 6 : w - 6] * 0.5

    arr[:, :, 3] = 255.0
    img = Image.fromarray(np.clip(arr, 0, 255).astype(np.uint8), "RGBA")
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, w - 1, h - 1], outline=(76, 56, 40, 255), width=2)
    # Dashed hem stitch along inner perimeter
    for x in range(5, w - 6, 8):
        draw.line([(x, 3), (x + 4, 3)], fill=(122, 98, 72, 175), width=1)
        draw.line([(x, h - 4), (x + 4, h - 4)], fill=(122, 98, 72, 175), width=1)
    for y in range(5, h - 6, 8):
        draw.line([(3, y), (3, y + 4)], fill=(122, 98, 72, 175), width=1)
        draw.line([(w - 4, y), (w - 4, y + 4)], fill=(122, 98, 72, 175), width=1)
    img.save(OUT_DIR / "blanket_grid_cloth.png")


def main() -> None:
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    build_panel_retro_wood()
    build_hud_wooden_ledger()
    build_bamboo_slot(False)
    build_bamboo_slot(True)
    build_button("btn_wood_normal.png", (226, 203, 166), (196, 166, 126), (78, 52, 34), seed=401)
    build_button("btn_wood_red.png", (196, 72, 54), (156, 46, 34), (74, 24, 18), seed=402)
    build_button("btn_wood_green.png", (76, 146, 92), (52, 112, 66), (32, 66, 40), seed=403)
    build_seal_badge()
    build_blanket_grid_cloth()
    print("RETRO_UI_ASSETS_GENERATED_OK")


if __name__ == "__main__":
    main()
