#!/usr/bin/env python3
"""
Milestone M3 (F6): Generate all 11 speaking-character dialogue portraits
at 256x256 (64x64 art px upscaled 4x NEAREST) with <= 32 colors,
semi_alpha == 0, outer_pale == 0, matching each NPC's sprite palette and features.
"""

from __future__ import annotations

import os
import sys

TOOLS_ART_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_ART_DIR not in sys.path:
    sys.path.insert(0, TOOLS_ART_DIR)

from build_m3_npcs import CharacterSpec, NPC_SPECS  # noqa: E402
from pixel_common import (  # noqa: E402
    ArtCanvas,
    OUT_BLACK,
    OUT_CHARCOAL,
    OUT_INK,
    OUT_SLATE,
    ROOT_DIR,
    SPEC_CREAM,
    dedup_palette,
)

PORTRAITS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "portraits")

FRAME_DARK = "#382214"
FRAME_MID = "#664024"
FRAME_LIT = "#946036"
PARCH_HI = "#ECDAB8"
PARCH_MID = "#DFCCA8"
PARCH_LO = "#CFB890"


def build_portrait_palette(spec: CharacterSpec) -> list[str]:
    cols: list[str] = [
        OUT_BLACK, OUT_INK, OUT_SLATE, OUT_CHARCOAL, SPEC_CREAM,
        FRAME_DARK, FRAME_MID, FRAME_LIT,
        PARCH_HI, PARCH_MID, PARCH_LO,
    ]
    cols.extend(spec.skin)
    cols.extend(spec.hair)
    cols.extend(spec.primary)
    cols.extend(spec.secondary[:3])
    cols.extend(spec.accent[:3])
    # Trim if needed while keeping all essential colors <= 32
    uniq: list[str] = []
    for c in cols:
        cu = c.upper()
        if cu not in uniq:
            uniq.append(cu)
    return dedup_palette(uniq[:32], max_colors=32)


def _draw_portrait_eye(c: ArtCanvas, x: int, y: int, iris: str, smile: bool = False) -> None:
    if smile:
        c.hline(x, x + 3, y, OUT_INK)
        c.px(x + 1, y - 1, OUT_INK)
        c.px(x + 2, y - 1, OUT_INK)
        return
    # Expressive 3px tall, 4px wide portrait eye
    c.hline(x - 1, x + 4, y - 2, OUT_INK)  # brow
    c.rect(x, y, x + 3, y + 2, fill=SPEC_CREAM)
    c.rect(x + 1, y, x + 2, y + 2, fill=OUT_BLACK)
    c.px(x + 1, y, SPEC_CREAM)  # crisp catchlight
    c.px(x + 2, y + 2, iris)


def _draw_portrait(spec: CharacterSpec) -> ArtCanvas:
    c = ArtCanvas(64, 64)

    # 1. Warm 1998 Jiangnan parchment backdrop (fully opaque)
    c.rect(0, 0, 63, 63, fill=PARCH_MID)
    for y in range(4, 60):
        for x in range(4, 60):
            dx = (x - 24) / 36.0
            dy = (y - 22) / 36.0
            d2 = dx * dx + dy * dy
            if d2 < 0.35:
                c.px(x, y, PARCH_HI)
            elif d2 > 0.85:
                c.px(x, y, PARCH_LO)

    # Subtle vertical woodgrain/plaster texture lines in background
    for bx in (12, 51):
        c.vline(bx, 6, 57, PARCH_LO)

    # 2. Bust layer (on separate ArtCanvas so we can outline character cleanly before frame)
    bust = ArtCanvas(64, 64)
    sk0, sk1, sk2, sk3 = spec.skin
    hr = spec.hair
    hr0 = hr[0]
    hr1 = hr[min(1, len(hr) - 1)]
    hr2 = hr[min(2, len(hr) - 1)]
    hr3 = hr[-1]
    p0, p1, p2, p3 = spec.primary
    s0 = spec.secondary[0]
    s1 = spec.secondary[min(1, len(spec.secondary) - 1)]
    s2 = spec.secondary[-1]

    cx = 32
    head_cy = 27
    # Shoulders & Torso (y = 43..60)
    bust.polygon([
        (cx - 20, 61),
        (cx - 17, 46),
        (cx - 8, 43),
        (cx + 8, 43),
        (cx + 17, 46),
        (cx + 20, 61),
    ], p2)
    # Shoulder shading
    bust.polygon([(cx - 19, 61), (cx - 17, 46), (cx - 10, 44), (cx - 12, 61)], p3)
    bust.polygon([(cx + 10, 44), (cx + 17, 46), (cx + 19, 61), (cx + 12, 61)], p1)
    bust.hline(cx - 16, cx + 16, 60, p0)

    # Outfit-specific chest / collar / prop details
    os_name = spec.outfit_style
    if os_name == "vest_shirt":
        bust.polygon([(cx - 7, 43), (cx + 7, 43), (cx, 54)], s2)
        bust.polygon([(cx - 4, 44), (cx + 4, 44), (cx, 52)], s1)
        bust.vline(cx, 52, 60, p0)
    elif os_name == "cardigan_skirt":
        bust.rect(cx - 8, 43, cx + 8, 47, fill=s2)
        bust.vline(cx, 47, 60, p0)
        bust.px(cx - 1, 51, s2)
        bust.px(cx - 1, 56, s2)
    elif os_name == "work_jacket":
        bust.rect(cx - 4, 43, cx + 4, 60, fill=s2)
        bust.rect(cx - 14, 49, cx - 7, 55, fill=p1)
        bust.rect(cx + 7, 49, cx + 14, 55, fill=p1)
    elif os_name == "baseball_jacket":
        bust.rect(cx - 4, 43, cx + 4, 60, fill=s2)
        bust.hline(cx - 15, cx - 6, 47, s1)
        bust.hline(cx + 6, cx + 15, 47, s1)
    elif os_name == "zhongshan_cane":
        bust.rect(cx - 6, 43, cx + 6, 46, fill=s1)
        bust.vline(cx, 46, 60, p0)
        for by in (49, 54, 58):
            bust.px(cx + 1, by, p3)
    elif os_name in ("vest_apron", "quilted_apron"):
        bust.rect(cx - 8, 43, cx + 8, 47, fill=p1)
        bust.rect(cx - 10, 52, cx + 10, 60, fill=s2)
        bust.hline(cx - 10, cx + 10, 52, s0)
    elif os_name == "tracksuit_bag":
        bust.rect(cx - 4, 43, cx + 4, 48, fill=spec.accent[1])  # red scarf
        bust.hline(cx - 15, cx + 15, 51, s2)
        bust.line(cx - 12, 44, cx + 14, 60, spec.accent[2], thickness=2)  # bag strap
    elif os_name == "blouse_basket":
        bust.rect(cx - 6, 43, cx + 6, 46, fill=p3)
        bust.rect(cx - 10, 53, cx + 10, 60, fill=s1)
    elif os_name == "blazer_skirt":
        bust.polygon([(cx - 6, 43), (cx + 6, 43), (cx, 56)], s2)
        bust.vline(cx, 56, 60, p0)
    elif os_name == "uniform_armband":
        bust.rect(cx - 4, 43, cx + 4, 48, fill=s2)
        bust.vline(cx, 45, 54, OUT_INK)
        for by in (50, 56):
            bust.px(cx + 1, by, spec.accent[2])
        # Bright red patrol armband on right sleeve
        bust.rect(cx + 12, 49, cx + 18, 55, fill=spec.accent[1])
        bust.hline(cx + 12, cx + 18, 49, spec.accent[0])

    # Neck & chin shadow
    bust.rect(cx - 5, 38, cx + 5, 45, fill=sk1)
    bust.hline(cx - 4, cx + 4, 39, sk0)

    # Ears
    bust.rect(cx - 15, 25, cx - 13, 31, fill=sk1)
    bust.rect(cx + 13, 25, cx + 15, 31, fill=sk2)

    # Head / Face
    bust.ellipse(cx, head_cy, 13.2, 13.5, fill=sk2)
    bust.ellipse(cx - 3, head_cy - 2, 8.5, 9.0, fill=sk3)
    bust.hline(cx - 8, cx + 8, 38, sk1)
    bust.hline(cx - 5, cx + 5, 39, sk1)
    bust.vline(cx + 11, 22, 35, sk1)

    # Blush
    if spec.npc_id in ("grandma", "daughter", "student"):
        blush = spec.accent[0] if spec.npc_id == "grandma" else sk1
        bust.rect(cx - 10, 30, cx - 8, 31, fill=blush)
        bust.rect(cx + 8, 30, cx + 10, 31, fill=blush)

    # Eyes (y = 26)
    _draw_portrait_eye(bust, cx - 8, 26, OUT_CHARCOAL, smile=spec.smile_eyes)
    _draw_portrait_eye(bust, cx + 5, 26, OUT_CHARCOAL, smile=spec.smile_eyes)

    if spec.glasses:
        gl = spec.accent[-1]
        bust.rect(cx - 10, 24, cx - 3, 30, outline=gl)
        bust.rect(cx + 3, 24, cx + 10, 30, outline=gl)
        bust.hline(cx - 2, cx + 2, 27, gl)

    # Nose & Mouth / Expression
    bust.px(cx, 31, sk1)
    bust.px(cx + 1, 32, sk0)
    if spec.mustache:
        bust.rect(cx - 5, 34, cx + 5, 35, fill=hr3)
        bust.hline(cx - 4, cx + 4, 36, hr2)
    elif spec.npc_id == "inspector":
        # Stern straight mouth
        bust.hline(cx - 3, cx + 3, 35, sk0)
    else:
        # Warm gentle smile
        bust.hline(cx - 3, cx + 3, 35, sk0)
        bust.px(cx - 4, 34, sk0)
        bust.px(cx + 4, 34, sk0)

    # Hair & Headwear (Portrait scale)
    hs = spec.hair_style
    bust.ellipse(cx, 15, 14.5, 6.8, fill=hr1)
    bust.ellipse(cx - 3, 13, 9.5, 4.2, fill=hr2)
    bust.hline(cx - 7, cx + 2, 10, hr3)
    bust.rect(cx - 14, 15, cx - 12, 28, fill=hr1)
    bust.rect(cx + 12, 15, cx + 14, 28, fill=hr0)

    if hs == "parted_salt":
        bust.rect(cx - 11, 16, cx + 11, 20, fill=hr1)
        bust.px(cx - 12, 21, hr3)
        bust.px(cx + 12, 21, hr3)
        bust.vline(cx - 2, 14, 20, hr0)
        bust.rect(cx - 8, 8, cx - 5, 9, fill=hr2)
        bust.rect(cx + 3, 8, cx + 6, 9, fill=hr1)
    elif hs == "twin_braids":
        bust.rect(cx - 11, 16, cx + 11, 21, fill=hr1)
        bust.hline(cx - 8, cx + 6, 17, hr2)
        for side in (-1, 1):
            bx = cx + side * 15
            bust.rect(bx - 2, 29, bx + 2, 31, fill=spec.accent[1])
            for k in range(32, 50, 3):
                bust.rect(bx - 2, k, bx + 2, k + 2, fill=hr1 if (k % 2 == 0) else hr2)
    elif hs == "cap_worker":
        bust.ellipse(cx, 14, 14.8, 6.2, fill=p2)
        bust.ellipse(cx - 2, 12, 9.0, 3.2, fill=p3)
        bust.rect(cx - 12, 18, cx + 12, 21, fill=p1)
        bust.hline(cx - 12, cx + 12, 18, p0)
    elif hs == "center_part":
        bust.ellipse(cx, 14, 14.8, 6.5, fill=hr1)
        bust.rect(cx - 13, 15, cx - 3, 22, fill=hr2)
        bust.rect(cx + 3, 15, cx + 13, 22, fill=hr1)
        bust.vline(cx, 12, 21, hr0)
        bust.rect(cx - 9, 7, cx - 6, 8, fill=hr2)
        bust.rect(cx + 5, 7, cx + 8, 8, fill=hr1)
    elif hs == "elder_recede":
        bust.ellipse(cx, 13, 11.5, 4.2, fill=hr2)
        bust.rect(cx - 9, 16, cx + 9, 21, fill=sk2)
        bust.hline(cx - 7, cx + 5, 17, sk3)
        bust.rect(cx - 14, 16, cx - 12, 28, fill=hr2)
        bust.rect(cx + 12, 16, cx + 14, 28, fill=hr1)
    elif hs == "straw_hat":
        st0, st1, st2 = spec.accent[0], spec.accent[1], spec.accent[-1]
        bust.ellipse(cx, 12, 13.0, 5.5, fill=st1)
        bust.hline(cx - 12, cx + 12, 16, st0)
        bust.rect(cx - 20, 17, cx + 20, 20, fill=st2)
        bust.hline(cx - 19, cx + 19, 19, st1)
        bust.hline(cx - 16, cx + 16, 20, st0)
    elif hs == "bun_grandma":
        bust.ellipse(cx, 14, 14.0, 6.0, fill=hr2)
        bust.hline(cx - 8, cx + 6, 10, hr3)
        bust.rect(cx - 11, 16, cx + 11, 19, fill=hr2)
        bust.px(cx, 15, hr0)
        # Side-peeking low back bun
        bust.disc(cx - 15, 22, 3.2, hr2)
        bust.disc(cx - 15, 21, 1.8, hr3)
    elif hs == "bob_hairpin":
        bust.rect(cx - 14, 16, cx - 12, 39, fill=hr1)
        bust.rect(cx + 12, 16, cx + 14, 39, fill=hr0)
        bust.rect(cx - 11, 16, cx + 11, 21, fill=hr1)
        bust.hline(cx + 5, cx + 10, 19, spec.accent[1])
    elif hs == "perm_curly":
        for ox, oy in ((-10, 12), (-4, 10), (3, 10), (10, 12), (-13, 18), (13, 18)):
            bust.disc(cx + ox, oy, 4.6, hr1)
        bust.disc(cx - 4, 11, 3.0, hr2)
    elif hs == "sleek_bob":
        bust.rect(cx - 15, 16, cx - 12, 38, fill=hr1)
        bust.rect(cx + 12, 16, cx + 15, 38, fill=hr0)
        bust.rect(cx - 11, 16, cx + 6, 21, fill=hr1)
    elif hs == "inspector_cap":
        bust.rect(cx - 15, 9, cx + 15, 16, fill=p2)
        bust.hline(cx - 14, cx + 14, 8, p3)
        bust.hline(cx - 15, cx + 15, 16, OUT_INK)
        bust.rect(cx - 13, 17, cx + 13, 20, fill=OUT_INK)
        bust.hline(cx - 10, cx + 6, 18, OUT_CHARCOAL)
        bust.rect(cx - 2, 11, cx + 2, 14, fill=spec.accent[2])

    bust.apply_outline(OUT_BLACK, connectivity=4)

    # Composite bust onto parchment backdrop
    for y in range(4, 60):
        for x in range(4, 60):
            if bust.is_opaque(x, y):
                c.px(x, y, bust.get(x, y))

    # 3. Crisp 2-art-px carved wooden frame border around edges
    c.rect(0, 0, 63, 63, outline=OUT_INK)
    c.rect(1, 1, 62, 62, outline=FRAME_MID)
    c.hline(1, 62, 1, FRAME_LIT)
    c.vline(1, 1, 62, FRAME_LIT)
    c.rect(2, 2, 61, 61, outline=FRAME_DARK)
    c.rect(3, 3, 60, 60, outline=OUT_INK)
    # Corner brass/wood studs
    for sx, sy in ((2, 2), (61, 2), (2, 61), (61, 61)):
        c.px(sx, sy, FRAME_LIT)

    return c


def main() -> int:
    print("=== Building M3 11 Pixel-Art Portraits (256x256, <=32 colors) ===")
    os.makedirs(PORTRAITS_DIR, exist_ok=True)
    for spec in NPC_SPECS:
        pal = build_portrait_palette(spec)
        canvas = _draw_portrait(spec)
        out_path = os.path.join(PORTRAITS_DIR, f"portrait_{spec.npc_id}.png")
        res = canvas.export(out_path, upscale=4, palette_hex=pal, run_fringe_purify=False)
        print(
            f"[OK] {os.path.basename(out_path):26s} size={res['size']} "
            f"cols={res['uniq_colors']:2d} semi={res['semi_alpha']} pale={res['outer_pale']} "
            f"block={res['block_scale']}x"
        )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
