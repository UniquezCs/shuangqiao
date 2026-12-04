#!/usr/bin/env python3
"""
Milestone M3 (F5): Generate all 11 NPC 4x3 sprite sheets (1024x768, 4x of 64x64 art px),
inspector_run_sheet.png (1024x768), and all 11 <id>_sprite_frames.tres resources.

Strictly anchored to the protagonist's visual standard (`assets/sprites_2d/player/*.png`):
- 64x64 art px per cell -> 4x NEAREST -> 256x256 cell, foot_y = 60 (PNG y = 240..243)
- Row 0 = Down, Row 1 = Right, Row 2 = Up (Left mirrored via flip_h in runtime; .tres aliases *_left)
- <= 32 unique opaque colors per sheet, semi_alpha == 0, outer_pale == 0, crisp dark outlines
"""

from __future__ import annotations

import os
import sys
from dataclasses import dataclass
from typing import Callable

from PIL import Image

TOOLS_ART_DIR = os.path.dirname(os.path.abspath(__file__))
if TOOLS_ART_DIR not in sys.path:
    sys.path.insert(0, TOOLS_ART_DIR)

from pixel_common import (  # noqa: E402
    ArtCanvas,
    OUT_BLACK,
    OUT_CHARCOAL,
    OUT_INK,
    OUT_SLATE,
    ROOT_DIR,
    SPEC_CREAM,
    audit_png,
    dedup_palette,
)

NPCS_DIR = os.path.join(ROOT_DIR, "assets", "sprites_2d", "npcs")

# Shared 4-tone skin ramps (shadow_deep, shadow, mid, highlight)
SKIN_WARM = ["#6A3C2C", "#9A6248", "#CC8F66", "#E8AD7A"]
SKIN_FAIR = ["#744438", "#A86C58", "#DC9C7E", "#F2BE9C"]
SKIN_TAN = ["#562E20", "#86523A", "#B87C56", "#D6986E"]
SKIN_ELDER = ["#6E4434", "#9E6E56", "#CCA082", "#E4BA98"]


@dataclass(frozen=True)
class CharacterSpec:
    npc_id: str
    head_top: int            # art-px top of head/crown (6..11)
    shoulder_w: int          # half-width of shoulders in Down/Up (6..8 -> total 13..17 inside outline)
    waist_y: int             # art-px waist line (42..45)
    hair_style: str          # parted_salt | twin_braids | cap_worker | center_part | elder_recede | straw_hat | bun_grandma | bob_hairpin | perm_curly | sleek_bob | inspector_cap
    outfit_style: str        # vest_shirt | cardigan_skirt | work_jacket | baseball_jacket | zhongshan_cane | vest_apron | quilted_apron | tracksuit_bag | blouse_basket | blazer_skirt | uniform_armband
    skin: list[str]
    hair: list[str]          # 3-4 tones (dark -> light)
    primary: list[str]       # 4 tones (main top garment)
    secondary: list[str]     # 3-4 tones (undershirt / apron / stripe / trim)
    bottom: list[str]        # 3 tones (trousers / skirt)
    shoes: list[str]         # 2-3 tones
    accent: list[str]        # 2-3 tones (hat / tie / armband / badge / glasses / basket / bag)
    fps: float = 6.5
    smile_eyes: bool = False
    glasses: bool = False
    mustache: bool = False


NPC_SPECS: list[CharacterSpec] = [
    CharacterSpec(
        npc_id="father",
        head_top=7,
        shoulder_w=7,
        waist_y=43,
        hair_style="parted_salt",
        outfit_style="vest_shirt",
        skin=SKIN_ELDER,
        hair=["#2E323A", "#565C66", "#8A929E", "#C4CAD2"],
        primary=["#243844", "#3B5766", "#547788", "#7498A8"],     # slate-teal knit vest
        secondary=["#7E6C54", "#AC987A", "#D4C2A2", "#EBE0C8"],   # warm beige cotton shirt
        bottom=["#20242C", "#343A44", "#4E5664"],                 # charcoal trousers
        shoes=["#181A20", "#383C46"],
        accent=["#664024", "#946036"],                            # leather belt / buttons
        fps=6.0,
    ),
    CharacterSpec(
        npc_id="daughter",
        head_top=10,
        shoulder_w=6,
        waist_y=45,
        hair_style="twin_braids",
        outfit_style="cardigan_skirt",
        skin=SKIN_FAIR,
        hair=["#14151B", "#262A36", "#424858"],                   # dark raven braids
        primary=["#7A4614", "#B26E22", "#DE983A", "#F2BF64"],     # mustard-ochre knit cardigan
        secondary=["#9EA4B0", "#D0D4DC", "#F2ECE4"],              # Peter-Pan white blouse & socks
        bottom=["#1B243A", "#2C3B5E", "#445A88"],                 # pleated navy skirt
        shoes=["#3A1C1C", "#6E3030"],                             # dark Mary-Jane shoes
        accent=["#9E1E1E", "#E0443C"],                            # bright red hair-ties
        fps=6.8,
    ),
    CharacterSpec(
        npc_id="worker",
        head_top=7,
        shoulder_w=8,
        waist_y=43,
        hair_style="cap_worker",
        outfit_style="work_jacket",
        skin=SKIN_TAN,
        hair=["#14151B", "#282C34", "#444B56"],
        primary=["#1C3256", "#2A4C80", "#4270B0", "#6898D4"],     # factory blue jacket & cap
        secondary=["#989EA6", "#CDD2DA", "#F2ECE4"],              # white undershirt & towel
        bottom=["#1E2634", "#2E3A4E", "#485872"],                 # dark indigo work pants
        shoes=["#1E1814", "#44362C"],
        accent=["#5E6874", "#98A4B2", "#B87E36"],                 # metal wrench / brass buckle
        fps=6.5,
    ),
    CharacterSpec(
        npc_id="youth",
        head_top=6,
        shoulder_w=7,
        waist_y=43,
        hair_style="center_part",
        outfit_style="baseball_jacket",
        skin=SKIN_WARM,
        hair=["#14151B", "#262A34", "#444B58"],                   # 90s center-part hair
        primary=["#6C1618", "#A22424", "#D43E38", "#F07062"],     # retro crimson jacket
        secondary=["#9E927E", "#D6C8B0", "#F2ECE4"],              # cream sleeve stripe & tee
        bottom=["#203452", "#32507A", "#5078AC"],                 # relaxed 90s denim jeans
        shoes=["#2E323C", "#D6D8DC"],                             # white-soled sneakers
        accent=["#C89030", "#F0C858"],                            # jacket snap trim
        fps=7.2,
    ),
    CharacterSpec(
        npc_id="elder_man",
        head_top=7,
        shoulder_w=7,
        waist_y=44,
        hair_style="elder_recede",
        outfit_style="zhongshan_cane",
        skin=SKIN_ELDER,
        hair=["#565C64", "#8C929A", "#C4C8CE", "#EAECEF"],        # silver-white hair & mustache
        primary=["#46301E", "#6C4C30", "#926A46", "#B68C64"],     # warm brown Zhongshan jacket
        secondary=["#8C8272", "#C4B8A4"],                         # collar shirt peek
        bottom=["#22242A", "#383C44", "#525864"],                 # dark loose trousers
        shoes=["#18181C", "#3A383C"],
        accent=["#664024", "#946036", "#8EA0AE"],                 # wooden cane & wire glasses
        fps=5.8,
        glasses=True,
        mustache=True,
    ),
    CharacterSpec(
        npc_id="vendor_man",
        head_top=6,
        shoulder_w=8,
        waist_y=43,
        hair_style="straw_hat",
        outfit_style="vest_apron",
        skin=SKIN_TAN,
        hair=["#1C1E24", "#363A44"],
        primary=["#324022", "#4E6236", "#6E864C", "#92AC6A"],     # olive-khaki shirt
        secondary=["#785E3E", "#A8885C", "#D2B484", "#EAD6AC"],   # canvas apron & money pouch
        bottom=["#242830", "#3A404C", "#545C6C"],                 # dark trousers
        shoes=["#1C241E", "#38483C"],                             # rubber market boots
        accent=["#8C6624", "#C4963C", "#E8C666"],                 # woven straw sun-hat
        fps=6.5,
    ),
    CharacterSpec(
        npc_id="grandma",
        head_top=8,
        shoulder_w=7,
        waist_y=44,
        hair_style="bun_grandma",
        outfit_style="quilted_apron",
        skin=SKIN_ELDER,
        hair=["#4A4E56", "#787E88", "#AEB4BC", "#DCE0E6"],        # silver-grey bun
        primary=["#4E1820", "#7E2834", "#AE404E", "#D26470"],     # maroon quilted floral jacket
        secondary=["#8C8476", "#BEB6A6", "#E2DAC8"],              # off-white market apron
        bottom=["#20222A", "#363A46", "#505664"],
        shoes=["#1C181A", "#3E3438"],
        accent=["#D87668", "#A85438"],                            # rosy cheek blush & jade pin
        fps=5.8,
        smile_eyes=True,
    ),
    CharacterSpec(
        npc_id="student",
        head_top=10,
        shoulder_w=6,
        waist_y=45,
        hair_style="bob_hairpin",
        outfit_style="tracksuit_bag",
        skin=SKIN_FAIR,
        hair=["#14151B", "#262C38", "#444E62"],                   # neat school bob
        primary=["#1C3A68", "#2B5898", "#4680CC", "#78ACEA"],     # 90s blue school tracksuit
        secondary=["#A8B0BC", "#D8DCE2", "#F2ECE4"],              # white tracksuit stripes
        bottom=["#1A325A", "#284B82", "#3E6CAE"],                 # matching tracksuit pants
        shoes=["#2E323C", "#DCDCE0"],                             # white canvas shoes
        accent=["#A41E1E", "#DC3C36", "#987448"],                 # red neck scarf & canvas bag
        fps=7.2,
    ),
    CharacterSpec(
        npc_id="auntie",
        head_top=7,
        shoulder_w=7,
        waist_y=44,
        hair_style="perm_curly",
        outfit_style="blouse_basket",
        skin=SKIN_WARM,
        hair=["#221412", "#3E241E", "#623C32"],                   # 90s short curly perm
        primary=["#1F462E", "#346C48", "#509666", "#7AC08C"],     # sage-green patterned blouse
        secondary=["#946422", "#CA9034", "#ECC062"],              # mustard market apron
        bottom=["#222630", "#3A404E", "#565E70"],
        shoes=["#261E1A", "#4A3C34"],
        accent=["#7C5222", "#B6803C", "#DDA85A"],                 # woven bamboo market basket
        fps=6.4,
    ),
    CharacterSpec(
        npc_id="office_lady",
        head_top=8,
        shoulder_w=6,
        waist_y=44,
        hair_style="sleek_bob",
        outfit_style="blazer_skirt",
        skin=SKIN_FAIR,
        hair=["#201412", "#3A2420", "#5C3A34"],                   # sleek dark chestnut bob
        primary=["#3C182E", "#62284A", "#8C426C", "#B46892"],     # tailored plum 90s blazer
        secondary=["#AEA092", "#DFD2C2", "#F2ECE4"],              # cream collared blouse
        bottom=["#1E222A", "#323846", "#4E5668"],                 # knee-length charcoal skirt
        shoes=["#1C1414", "#482828"],                             # low-heel leather shoes
        accent=["#58321A", "#8C522C", "#C4844A"],                 # brown leather handbag
        fps=6.6,
    ),
    CharacterSpec(
        npc_id="inspector",
        head_top=6,
        shoulder_w=8,
        waist_y=43,
        hair_style="inspector_cap",
        outfit_style="uniform_armband",
        skin=SKIN_TAN,
        hair=["#14151B", "#2A2E38"],
        primary=["#1E2A3C", "#30425C", "#4A6284", "#6B86AA"],     # 90s navy-slate enforcement uniform
        secondary=["#9EA6B2", "#D4DAE2", "#F2ECE4"],              # crisp inner shirt & cuffs
        bottom=["#1A2230", "#2A364A", "#40526C"],                 # uniform trousers
        shoes=["#0E1014", "#282C34"],                             # polished dark patrol boots
        accent=["#8E1818", "#D8342E", "#D6A434"],                 # red armband + gold cap badge
        fps=7.0,
    ),
]


def build_palette(spec: CharacterSpec) -> list[str]:
    cols: list[str] = [OUT_BLACK, OUT_INK, OUT_SLATE, OUT_CHARCOAL, SPEC_CREAM]
    for grp in (spec.skin, spec.hair, spec.primary, spec.secondary, spec.bottom, spec.shoes, spec.accent):
        cols.extend(grp)
    # Remove duplicates preserving order; keep <= 32
    return dedup_palette(cols, max_colors=32)


def _draw_eye_2px(c: ArtCanvas, x: int, y: int, iris_col: str, direction: str, smile: bool = False) -> None:
    """Draws expressive 2px-tall protagonist-style eyes with sclera + iris/pupil."""
    if smile:
        # Warm curved smiling eye
        c.px(x, y, OUT_INK)
        c.px(x + 1, y - 1, OUT_INK)
        c.px(x + 2, y, OUT_INK)
        return
    if direction == "down":
        # Brow above eye
        c.hline(x, x + 2, y - 2, OUT_INK)
        # 2px tall eye: sclera outer, dark iris inner
        c.px(x, y, SPEC_CREAM)
        c.px(x, y + 1, SPEC_CREAM)
        c.px(x + 1, y, OUT_BLACK)
        c.px(x + 1, y + 1, iris_col)
    elif direction == "down_right_eye":
        c.hline(x, x + 2, y - 2, OUT_INK)
        c.px(x + 1, y, SPEC_CREAM)
        c.px(x + 1, y + 1, SPEC_CREAM)
        c.px(x, y, OUT_BLACK)
        c.px(x, y + 1, iris_col)
    elif direction == "right":
        c.hline(x - 1, x + 1, y - 2, OUT_INK)
        c.px(x, y, SPEC_CREAM)
        c.px(x, y + 1, SPEC_CREAM)
        c.px(x + 1, y, OUT_BLACK)
        c.px(x + 1, y + 1, iris_col)


def _draw_head(c: ArtCanvas, spec: CharacterSpec, direction: str, cx: int, top_y: int) -> None:
    """Draws head, face, hair, and headwear on ArtCanvas."""
    sk0, sk1, sk2, sk3 = spec.skin
    hr = spec.hair
    hr0 = hr[0]
    hr1 = hr[min(1, len(hr) - 1)]
    hr2 = hr[min(2, len(hr) - 1)]
    hr3 = hr[-1]

    chin_y = top_y + 19
    eye_y = top_y + 11

    if direction == "down":
        # Ears
        c.rect(cx - 10, eye_y - 1, cx - 9, eye_y + 2, fill=sk1)
        c.rect(cx + 9, eye_y - 1, cx + 10, eye_y + 2, fill=sk2)
        c.px(cx - 9, eye_y + 1, sk0)
        c.px(cx + 9, eye_y + 1, sk1)

        # Face base ellipse
        c.ellipse(cx, top_y + 11, 8.6, 8.2, fill=sk2)
        # Jaw taper & cheek lighting
        c.hline(cx - 6, cx + 6, chin_y - 2, sk2)
        c.hline(cx - 4, cx + 4, chin_y - 1, sk1)
        c.hline(cx - 2, cx + 2, chin_y, sk1)
        # Forehead / cheek highlights (top-left light)
        c.rect(cx - 6, top_y + 7, cx - 1, top_y + 9, fill=sk3)
        c.rect(cx - 6, eye_y + 3, cx - 4, eye_y + 4, fill=sk3)
        c.rect(cx + 3, eye_y + 3, cx + 5, eye_y + 4, fill=sk2)
        # Right cheek shadow
        c.vline(cx + 7, top_y + 9, chin_y - 4, sk1)
        c.hline(cx - 5, cx + 5, top_y + 6, sk1)  # hair brow shadow

        # Rosy cheeks for grandma/daughter/student
        if spec.npc_id in ("grandma", "daughter", "student"):
            blush = spec.accent[0] if spec.npc_id == "grandma" else sk1
            c.px(cx - 6, eye_y + 3, blush)
            c.px(cx + 6, eye_y + 3, blush)

        # Eyes (symmetric around cx)
        _draw_eye_2px(c, cx - 5, eye_y, OUT_CHARCOAL, "down", smile=spec.smile_eyes)
        _draw_eye_2px(c, cx + 4, eye_y, OUT_CHARCOAL, "down_right_eye", smile=spec.smile_eyes)

        if spec.glasses:
            gl = spec.accent[-1]
            c.rect(cx - 6, eye_y - 1, cx - 2, eye_y + 2, outline=gl)
            c.rect(cx + 2, eye_y - 1, cx + 6, eye_y + 2, outline=gl)
            c.hline(cx - 1, cx + 1, eye_y, gl)

        # Nose & mouth
        c.px(cx, eye_y + 3, sk1)
        if spec.mustache:
            c.hline(cx - 3, cx + 3, eye_y + 5, hr3)
            c.hline(cx - 2, cx + 2, eye_y + 6, hr2)
        else:
            c.hline(cx - 1, cx + 1, eye_y + 5, sk0)

        # Hair & headwear (Down)
        _draw_hair_down(c, spec, cx, top_y, eye_y, hr0, hr1, hr2, hr3)

    elif direction == "right":
        # Side-profile head facing right
        c.ellipse(cx, top_y + 11, 7.8, 8.2, fill=sk2)
        # Protruding nose & chin on right
        c.rect(cx + 5, eye_y + 1, cx + 8, eye_y + 3, fill=sk2)
        c.px(cx + 8, eye_y + 2, sk3)
        c.rect(cx + 2, chin_y - 3, cx + 6, chin_y - 1, fill=sk2)
        c.hline(cx - 2, cx + 4, chin_y, sk1)
        # Left ear visible on side
        c.rect(cx - 4, eye_y, cx - 2, eye_y + 3, fill=sk1)
        c.px(cx - 3, eye_y + 1, sk0)
        # Highlight forehead/cheek
        c.rect(cx + 1, top_y + 7, cx + 5, top_y + 9, fill=sk3)
        c.px(cx + 4, eye_y + 3, sk3)
        # Mouth & mustache
        if spec.mustache:
            c.hline(cx + 4, cx + 7, eye_y + 5, hr3)
        else:
            c.hline(cx + 4, cx + 6, eye_y + 5, sk0)
        # Single expressive eye facing right
        _draw_eye_2px(c, cx + 4, eye_y, OUT_CHARCOAL, "right", smile=spec.smile_eyes)
        if spec.glasses:
            gl = spec.accent[-1]
            c.rect(cx + 2, eye_y - 1, cx + 6, eye_y + 2, outline=gl)
            c.hline(cx - 2, cx + 1, eye_y, gl)

        _draw_hair_right(c, spec, cx, top_y, eye_y, chin_y, hr0, hr1, hr2, hr3)

    elif direction == "up":
        # Back of head + nape
        c.rect(cx - 3, chin_y - 2, cx + 3, chin_y, fill=sk1)  # nape
        c.px(cx - 9, eye_y + 1, sk1)
        c.px(cx + 9, eye_y + 1, sk2)
        _draw_hair_up(c, spec, cx, top_y, eye_y, chin_y, hr0, hr1, hr2, hr3)


def _draw_hair_down(
    c: ArtCanvas, spec: CharacterSpec, cx: int, top_y: int, eye_y: int,
    hr0: str, hr1: str, hr2: str, hr3: str
) -> None:
    hs = spec.hair_style
    # Crown hair base
    c.ellipse(cx, top_y + 4, 9.6, 5.0, fill=hr1)
    c.ellipse(cx - 2, top_y + 3, 6.2, 3.2, fill=hr2)
    c.hline(cx - 5, cx + 1, top_y + 1, hr3)
    # Side temples framing face
    c.rect(cx - 9, top_y + 4, cx - 7, eye_y + 1, fill=hr1)
    c.rect(cx + 7, top_y + 4, cx + 9, eye_y + 1, fill=hr0)

    if hs == "parted_salt":
        # Parted middle-aged hair with grey temple streaks & soft crown tufts
        c.hline(cx - 7, cx + 7, top_y + 5, hr1)
        c.rect(cx - 6, top_y + 5, cx - 2, top_y + 7, fill=hr2)
        c.rect(cx + 1, top_y + 5, cx + 6, top_y + 7, fill=hr2)
        c.px(cx - 8, top_y + 7, hr3)
        c.px(cx + 8, top_y + 7, hr3)
        c.px(cx - 1, top_y + 5, hr0)
        c.px(cx - 4, top_y - 1, hr2)
        c.px(cx + 2, top_y - 1, hr1)
    elif hs == "twin_braids":
        # Soft bangs + twin braided pigtails with red ties
        c.rect(cx - 7, top_y + 5, cx + 7, top_y + 7, fill=hr1)
        c.hline(cx - 5, cx + 4, top_y + 5, hr2)
        c.px(cx - 3, top_y + 8, hr1)
        c.px(cx + 2, top_y + 8, hr1)
        # Left & right braids hanging past chin
        for side in (-1, 1):
            bx = cx + side * 10
            c.rect(bx - 1, eye_y + 1, bx + 1, eye_y + 2, fill=spec.accent[1])  # red tie
            c.px(bx, eye_y + 1, spec.accent[0])
            for k in range(3, 12, 2):
                c.rect(bx - 1, eye_y + k, bx + 1, eye_y + k + 1, fill=hr1 if (k % 4 == 3) else hr2)
                c.px(bx + side, eye_y + k, hr0)
    elif hs == "cap_worker":
        p0, p1, p2, p3 = spec.primary
        c.ellipse(cx, top_y + 3, 9.6, 4.4, fill=p2)
        c.ellipse(cx - 2, top_y + 2, 6.0, 2.5, fill=p3)
        c.hline(cx - 8, cx + 8, top_y + 6, p0)
        c.rect(cx - 7, top_y + 6, cx + 7, top_y + 7, fill=p1)  # cap visor
        c.hline(cx - 5, cx + 5, top_y + 7, OUT_INK)
    elif hs == "center_part":
        # 90s voluminous center-part curtains with natural crown tufts
        c.ellipse(cx, top_y + 3, 9.8, 4.8, fill=hr1)
        c.rect(cx - 9, top_y + 4, cx - 2, top_y + 8, fill=hr2)
        c.rect(cx + 2, top_y + 4, cx + 9, top_y + 8, fill=hr1)
        c.vline(cx, top_y + 2, top_y + 7, hr0)
        c.px(cx - 5, top_y - 1, hr2)
        c.px(cx + 4, top_y - 1, hr1)
        c.px(cx - 8, top_y + 8, hr1)
        c.px(cx + 8, top_y + 8, hr1)
    elif hs == "elder_recede":
        # High forehead, receding silver hairline on sides
        c.ellipse(cx, top_y + 2, 7.6, 3.0, fill=hr2)
        c.hline(cx - 5, cx + 3, top_y + 1, hr3)
        c.rect(cx - 9, top_y + 4, cx - 7, eye_y + 1, fill=hr2)
        c.rect(cx + 7, top_y + 4, cx + 9, eye_y + 1, fill=hr1)
        # Clear high forehead
        c.rect(cx - 6, top_y + 4, cx + 6, top_y + 7, fill=spec.skin[2])
        c.hline(cx - 5, cx + 3, top_y + 5, spec.skin[3])
    elif hs == "straw_hat":
        st0, st1, st2 = spec.accent[0], spec.accent[1], spec.accent[-1]
        c.ellipse(cx, top_y + 2, 8.2, 3.8, fill=st1)
        c.ellipse(cx - 1, top_y + 1, 5.5, 2.2, fill=st2)
        c.hline(cx - 8, cx + 8, top_y + 5, st0)  # hat band
        c.rect(cx - 13, top_y + 6, cx + 13, top_y + 7, fill=st2)  # wide straw brim
        c.hline(cx - 12, cx + 12, top_y + 7, st1)
        c.hline(cx - 10, cx + 10, top_y + 8, st0)
    elif hs == "bun_grandma":
        # Neat parted silver-grey hair + top/back bun peek
        c.ellipse(cx, top_y + 3, 9.2, 4.4, fill=hr2)
        c.hline(cx - 6, cx + 4, top_y + 1, hr3)
        c.rect(cx - 9, top_y + 5, cx - 7, eye_y + 2, fill=hr2)
        c.rect(cx + 7, top_y + 5, cx + 9, eye_y + 2, fill=hr1)
        c.px(cx, top_y + 4, hr0)
    elif hs == "bob_hairpin":
        # Shoulder-length bob with side bangs & red hairpin
        c.rect(cx - 9, top_y + 4, cx - 7, eye_y + 7, fill=hr1)
        c.rect(cx + 7, top_y + 4, cx + 9, eye_y + 7, fill=hr0)
        c.rect(cx - 7, top_y + 5, cx + 7, top_y + 7, fill=hr1)
        c.hline(cx - 5, cx + 4, top_y + 5, hr2)
        c.hline(cx + 3, cx + 6, top_y + 6, spec.accent[1])  # hairpin
    elif hs == "perm_curly":
        # Fluffy 90s short curly perm
        for ox, oy in ((-7, 3), (-3, 1), (2, 1), (7, 3), (-9, 7), (9, 7)):
            c.disc(cx + ox, top_y + oy + 2, 3.2, hr1)
        c.disc(cx - 3, top_y + 2, 2.5, hr2)
        c.disc(cx + 2, top_y + 2, 2.0, hr2)
        c.rect(cx - 9, top_y + 6, cx - 7, eye_y + 3, fill=hr1)
        c.rect(cx + 7, top_y + 6, cx + 9, eye_y + 3, fill=hr0)
    elif hs == "sleek_bob":
        # Sleek chestnut bob framing jaw
        c.ellipse(cx, top_y + 4, 9.8, 4.6, fill=hr1)
        c.hline(cx - 6, cx + 3, top_y + 2, hr2)
        c.rect(cx - 10, top_y + 5, cx - 8, eye_y + 6, fill=hr1)
        c.rect(cx + 8, top_y + 5, cx + 10, eye_y + 6, fill=hr0)
        c.rect(cx - 7, top_y + 5, cx + 4, top_y + 7, fill=hr1)
        c.px(cx + 4, top_y + 6, hr2)
    elif hs == "inspector_cap":
        p0, p1, p2, p3 = spec.primary
        # Rigid peaked uniform cap with gold emblem
        c.rect(cx - 10, top_y + 1, cx + 10, top_y + 5, fill=p2)
        c.hline(cx - 9, cx + 9, top_y, p3)
        c.hline(cx - 10, cx + 10, top_y + 5, OUT_INK)  # cap band
        c.rect(cx - 8, top_y + 6, cx + 8, top_y + 7, fill=OUT_INK)  # glossy dark visor
        c.hline(cx - 6, cx + 4, top_y + 6, OUT_CHARCOAL)
        c.rect(cx - 1, top_y + 2, cx + 1, top_y + 4, fill=spec.accent[2])  # gold badge


def _draw_hair_right(
    c: ArtCanvas, spec: CharacterSpec, cx: int, top_y: int, eye_y: int, chin_y: int,
    hr0: str, hr1: str, hr2: str, hr3: str
) -> None:
    hs = spec.hair_style
    # Side crown + back of skull hair
    c.ellipse(cx - 1, top_y + 5, 8.6, 5.2, fill=hr1)
    c.rect(cx - 9, top_y + 5, cx - 2, chin_y - 2, fill=hr1)
    c.vline(cx - 9, top_y + 6, chin_y - 3, hr0)
    c.rect(cx - 6, top_y + 2, cx + 2, top_y + 4, fill=hr2)

    if hs == "parted_salt":
        c.px(cx - 6, top_y + 9, hr3)
        c.px(cx - 5, top_y + 10, hr3)
        c.rect(cx + 1, top_y + 5, cx + 6, top_y + 7, fill=hr2)
    elif hs == "twin_braids":
        c.rect(cx - 6, top_y + 5, cx + 6, top_y + 7, fill=hr1)
        # Hanging braid down back of shoulder
        c.rect(cx - 8, eye_y + 1, cx - 6, eye_y + 2, fill=spec.accent[1])
        for k in range(3, 12, 2):
            c.rect(cx - 8, eye_y + k, cx - 6, eye_y + k + 1, fill=hr2 if (k % 4 == 3) else hr1)
    elif hs == "cap_worker":
        p0, p1, p2, p3 = spec.primary
        c.ellipse(cx - 1, top_y + 3, 8.8, 4.2, fill=p2)
        c.hline(cx - 7, cx + 5, top_y + 1, p3)
        c.rect(cx + 2, top_y + 6, cx + 11, top_y + 7, fill=p0)  # side visor pointing right
        c.hline(cx - 8, cx + 10, top_y + 6, p1)
    elif hs == "center_part":
        c.ellipse(cx - 1, top_y + 3, 9.2, 4.6, fill=hr1)
        c.rect(cx + 1, top_y + 4, cx + 7, top_y + 8, fill=hr2)
    elif hs == "elder_recede":
        c.rect(cx + 2, top_y + 4, cx + 6, top_y + 7, fill=spec.skin[2])
        c.rect(cx - 9, top_y + 5, cx - 3, chin_y - 2, fill=hr2)
        c.hline(cx - 7, cx, top_y + 2, hr3)
    elif hs == "straw_hat":
        st0, st1, st2 = spec.accent[0], spec.accent[1], spec.accent[-1]
        c.ellipse(cx - 1, top_y + 2, 7.6, 3.6, fill=st1)
        c.hline(cx - 8, cx + 7, top_y + 5, st0)
        c.rect(cx - 12, top_y + 6, cx + 12, top_y + 7, fill=st2)
        c.hline(cx - 11, cx + 11, top_y + 7, st1)
    elif hs == "bun_grandma":
        # Silver bun protruding at back-left
        c.rect(cx - 9, top_y + 5, cx - 2, chin_y - 2, fill=hr2)
        c.disc(cx - 10, eye_y, 3.2, hr2)
        c.disc(cx - 10, eye_y - 1, 2.0, hr3)
    elif hs == "bob_hairpin":
        c.rect(cx - 9, top_y + 5, cx - 2, chin_y + 2, fill=hr1)
        c.rect(cx + 1, top_y + 5, cx + 6, top_y + 7, fill=hr1)
        c.hline(cx + 1, cx + 4, top_y + 6, spec.accent[1])
    elif hs == "perm_curly":
        for ox, oy in ((-6, 3), (-1, 1), (4, 3), (-8, 8)):
            c.disc(cx + ox, top_y + oy + 2, 3.2, hr1)
        c.disc(cx - 2, top_y + 2, 2.2, hr2)
    elif hs == "sleek_bob":
        c.rect(cx - 9, top_y + 5, cx - 2, chin_y + 1, fill=hr1)
        c.vline(cx - 6, top_y + 5, chin_y, hr2)
    elif hs == "inspector_cap":
        p0, p1, p2, p3 = spec.primary
        c.rect(cx - 9, top_y + 1, cx + 8, top_y + 5, fill=p2)
        c.hline(cx - 8, cx + 7, top_y, p3)
        c.hline(cx - 9, cx + 8, top_y + 5, OUT_INK)
        c.rect(cx + 3, top_y + 6, cx + 11, top_y + 7, fill=OUT_INK)  # visor right
        c.rect(cx + 6, top_y + 2, cx + 7, top_y + 4, fill=spec.accent[2])


def _draw_hair_up(
    c: ArtCanvas, spec: CharacterSpec, cx: int, top_y: int, eye_y: int, chin_y: int,
    hr0: str, hr1: str, hr2: str, hr3: str
) -> None:
    hs = spec.hair_style
    c.ellipse(cx, top_y + 9, 9.2, 8.2, fill=hr1)
    c.ellipse(cx - 2, top_y + 5, 6.2, 4.0, fill=hr2)
    c.hline(cx - 5, cx + 2, top_y + 2, hr3)
    c.rect(cx - 7, chin_y - 5, cx + 7, chin_y - 2, fill=hr0)

    if hs == "parted_salt":
        c.px(cx - 7, top_y + 11, hr3)
        c.px(cx + 7, top_y + 11, hr3)
    elif hs == "twin_braids":
        for side in (-1, 1):
            bx = cx + side * 8
            c.rect(bx - 1, eye_y + 2, bx + 1, eye_y + 3, fill=spec.accent[1])
            for k in range(4, 13, 2):
                c.rect(bx - 1, eye_y + k, bx + 1, eye_y + k + 1, fill=hr2 if (k % 4 == 0) else hr1)
    elif hs == "cap_worker":
        p0, p1, p2, p3 = spec.primary
        c.ellipse(cx, top_y + 4, 9.4, 4.8, fill=p2)
        c.hline(cx - 7, cx + 7, top_y + 8, p0)
        c.hline(cx - 3, cx + 3, top_y + 7, SPEC_CREAM)  # back cap strap
    elif hs == "elder_recede":
        c.ellipse(cx, top_y + 9, 8.8, 7.6, fill=hr2)
        c.ellipse(cx - 1, top_y + 4, 5.5, 3.0, fill=hr3)
    elif hs == "straw_hat":
        st0, st1, st2 = spec.accent[0], spec.accent[1], spec.accent[-1]
        c.ellipse(cx, top_y + 2, 8.2, 3.8, fill=st1)
        c.hline(cx - 8, cx + 8, top_y + 5, st0)
        c.rect(cx - 13, top_y + 6, cx + 13, top_y + 7, fill=st2)
        c.hline(cx - 12, cx + 12, top_y + 7, st1)
    elif hs == "bun_grandma":
        c.ellipse(cx, top_y + 9, 8.8, 7.6, fill=hr2)
        c.disc(cx, eye_y + 1, 3.6, hr2)
        c.disc(cx - 1, eye_y, 2.0, hr3)
        c.hline(cx - 2, cx + 2, eye_y + 1, spec.accent[1])
    elif hs in ("bob_hairpin", "sleek_bob"):
        c.rect(cx - 9, top_y + 6, cx + 9, chin_y, fill=hr1)
        c.hline(cx - 7, cx + 7, chin_y, hr0)
    elif hs == "perm_curly":
        for ox, oy in ((-6, 3), (0, 2), (6, 3), (-7, 9), (7, 9)):
            c.disc(cx + ox, top_y + oy + 2, 3.6, hr1)
        c.disc(cx - 2, top_y + 4, 2.5, hr2)
    elif hs == "inspector_cap":
        p0, p1, p2, p3 = spec.primary
        c.rect(cx - 10, top_y + 1, cx + 10, top_y + 6, fill=p2)
        c.hline(cx - 9, cx + 9, top_y, p3)
        c.hline(cx - 10, cx + 10, top_y + 6, OUT_INK)


def _draw_body_and_limbs(
    c: ArtCanvas, spec: CharacterSpec, direction: str, frame_idx: int,
    cx: int, collar_y: int, waist_y: int, foot_y: int, is_run: bool = False
) -> None:
    """Draws neck, torso, outfit details, arms, legs, boots, and carried props."""
    p0, p1, p2, p3 = spec.primary
    s0 = spec.secondary[0]
    s1 = spec.secondary[min(1, len(spec.secondary) - 1)]
    s2 = spec.secondary[-1]
    b0, b1, b2 = spec.bottom[0], spec.bottom[min(1, len(spec.bottom) - 1)], spec.bottom[-1]
    sh0, sh1 = spec.shoes[0], spec.shoes[-1]
    sk0, sk1, sk2, sk3 = spec.skin

    # Bob & stride offsets
    bob = 0
    if is_run:
        bob = -1 if frame_idx in (0, 2) else 0
    else:
        bob = -1 if frame_idx in (1, 3) else 0

    cy = collar_y + bob
    wy = waist_y + bob
    sw = spec.shoulder_w

    # Neck
    c.rect(cx - 3, cy - 2, cx + 3, cy + 1, fill=sk1)
    c.hline(cx - 2, cx + 2, cy - 2, sk0)

    if direction in ("down", "up"):
        # Left/Right stride offsets for Down/Up
        l_lift = 0
        r_lift = 0
        l_arm_dy = 0
        r_arm_dy = 0
        if is_run:
            if frame_idx == 1:
                l_lift = 3
                r_arm_dy = -2
                l_arm_dy = 2
            elif frame_idx == 3:
                r_lift = 3
                l_arm_dy = -2
                r_arm_dy = 2
        else:
            if frame_idx == 1:
                l_lift = 2
                r_arm_dy = -1
                l_arm_dy = 1
            elif frame_idx == 3:
                r_lift = 2
                l_arm_dy = -1
                r_arm_dy = 1

        # Legs & Feet (y = wy .. foot_y)
        leg_top = wy + 1
        is_skirt = spec.outfit_style in ("cardigan_skirt", "blazer_skirt")
        if is_skirt:
            # Pleated skirt down to foot_y - 7
            skirt_bot = foot_y - 7
            c.polygon([
                (cx - sw + 1, leg_top),
                (cx + sw - 1, leg_top),
                (cx + sw + 2, skirt_bot),
                (cx - sw - 2, skirt_bot),
            ], b1)
            for px in range(cx - sw + 1, cx + sw, 3):
                c.vline(px, leg_top + 1, skirt_bot, b0)
            c.hline(cx - sw - 2, cx + sw + 2, skirt_bot, b0)
            # Lower legs / socks
            lx0, lx1 = cx - 4, cx - 2
            rx0, rx1 = cx + 2, cx + 4
            leg_col = s2 if spec.npc_id == "daughter" else sk2
            c.rect(lx0, skirt_bot + 1, lx1, foot_y - 3 - l_lift, fill=leg_col)
            c.rect(rx0, skirt_bot + 1, rx1, foot_y - 3 - r_lift, fill=leg_col)
        else:
            # Trousers with crisp central dark seam
            c.rect(cx - 5, leg_top, cx - 1, foot_y - 3 - l_lift, fill=b1)
            c.rect(cx + 1, leg_top, cx + 5, foot_y - 3 - r_lift, fill=b1)
            c.vline(cx - 4, leg_top, foot_y - 3 - l_lift, b2)
            c.vline(cx + 2, leg_top, foot_y - 3 - r_lift, b2)
            c.vline(cx, leg_top, min(foot_y - 3 - l_lift, foot_y - 3 - r_lift), OUT_INK)
            if direction == "down":
                c.rect(cx - 5, leg_top, cx + 5, leg_top + 2, fill=b0)

        # Boots / Shoes
        c.rect(cx - 6, foot_y - 2 - l_lift, cx - 1, foot_y - l_lift, fill=sh0)
        c.hline(cx - 5, cx - 2, foot_y - 2 - l_lift, sh1)
        c.rect(cx + 1, foot_y - 2 - r_lift, cx + 6, foot_y - r_lift, fill=sh0)
        c.hline(cx + 2, cx + 5, foot_y - 2 - r_lift, sh1)
        if direction == "up" and (l_lift > 0 or r_lift > 0):
            if l_lift > 0:
                c.hline(cx - 5, cx - 2, foot_y - l_lift, OUT_BLACK)
            if r_lift > 0:
                c.hline(cx + 2, cx + 5, foot_y - r_lift, OUT_BLACK)

        # Torso block
        c.rect(cx - sw, cy + 1, cx + sw, wy, fill=p2)
        c.vline(cx - sw, cy + 2, wy, p3)
        c.vline(cx + sw, cy + 2, wy, p1)
        c.hline(cx - sw + 1, cx + sw - 1, cy + 1, p3)
        c.hline(cx - sw, cx + sw, wy, p0)

        # Outfit-specific chest & waist detail
        if direction == "down":
            _draw_outfit_down(c, spec, cx, cy, wy, sw)
        else:
            # Up back yoke seam
            c.hline(cx - sw + 1, cx + sw - 1, cy + 5, p1)
            c.vline(cx, cy + 5, wy - 1, p1)
            if spec.outfit_style in ("vest_apron", "quilted_apron", "blouse_basket"):
                c.hline(cx - sw + 1, cx + sw - 1, wy - 2, s1)  # apron tie string

        # Arms & Hands
        arm_len = 11 if not is_run else 9
        for side, dy in ((-1, l_arm_dy), (1, r_arm_dy)):
            ax0 = cx + side * (sw + 1)
            ax1 = cx + side * (sw + 3)
            ax_min, ax_max = min(ax0, ax1), max(ax0, ax1)
            ay_top = cy + 2 + dy
            ay_bot = min(wy + 2 + dy, ay_top + arm_len)
            sleeve_col = s1 if spec.outfit_style == "vest_shirt" else (s2 if spec.outfit_style == "baseball_jacket" else p2)
            c.rect(ax_min, ay_top, ax_max, ay_bot - 3, fill=sleeve_col)
            c.vline(cx + side * sw, ay_top, ay_bot - 1, OUT_INK)  # arm/torso crease
            # Hand
            c.rect(ax_min, ay_bot - 2, ax_max, ay_bot, fill=sk2)
            c.px(ax_min, ay_bot, sk1)
            # Inspector red armband on left arm (viewer right)
            if spec.outfit_style == "uniform_armband" and side == 1:
                c.rect(ax_min, ay_top + 2, ax_max, ay_top + 4, fill=spec.accent[1])
                c.hline(ax_min, ax_max, ay_top + 2, spec.accent[0])
            # Props in hand
            if spec.outfit_style == "zhongshan_cane" and side == 1 and direction == "down":
                c.vline(ax_max + 1, ay_bot - 1, foot_y, spec.accent[0])
                c.hline(ax_max, ax_max + 2, ay_bot - 1, spec.accent[1])
            if spec.outfit_style == "blouse_basket" and side == -1:
                c.rect(ax_min - 2, ay_bot - 2, ax_max + 1, ay_bot + 4, fill=spec.accent[1])
                c.hline(ax_min - 2, ax_max + 1, ay_bot - 2, spec.accent[2])
                c.hline(ax_min - 2, ax_max + 1, ay_bot + 1, spec.accent[0])
            if spec.outfit_style == "blazer_skirt" and side == 1:
                c.rect(ax_min - 1, ay_bot, ax_max + 1, ay_bot + 5, fill=spec.accent[1])
                c.hline(ax_min - 1, ax_max + 1, ay_bot, spec.accent[0])

    elif direction == "right":
        # Side-profile walk or run facing right
        lean_x = 2 if is_run else 0
        tx = cx + lean_x

        # Compute front/back leg & arm swing
        if is_run:
            # Dynamic athletic run matching player_run_sheet.png
            poses = [
                (8, -9, 1, 3, -6, 7),    # F0: near lunge forward, far heel kicked up behind
                (3, -5, 0, 2, -3, 4),    # F1: near contact, far recovering
                (-9, 8, 3, 1, 7, -6),    # F2: near heel kicked up behind, far lunge forward
                (-5, 3, 2, 0, 4, -3),    # F3: near recovering, far contact
            ]
            f_dx, b_dx, f_lift, b_lift, fa_dx, ba_dx = poses[frame_idx]
        else:
            poses = [
                (0, 0, 0, 0, 0, 0),     # F0: upright standing
                (6, -6, 0, 1, -5, 5),   # F1: right leg forward, left trailing
                (1, -1, 0, 0, 1, -1),   # F2: passing
                (-6, 6, 1, 0, 5, -5),   # F3: left leg forward, right trailing
            ]
            f_dx, b_dx, f_lift, b_lift, fa_dx, ba_dx = poses[frame_idx]

        # Back arm (drawn behind torso)
        if is_run:
            b_elb_x = tx + ba_dx // 2
            b_elb_y = cy + 7
            b_hnd_x = tx + ba_dx + 1
            b_hnd_y = cy + 5
            c.line(tx + 1, cy + 3, b_elb_x, b_elb_y, p1, thickness=3)
            c.line(b_elb_x, b_elb_y, b_hnd_x, b_hnd_y, p1, thickness=2)
            c.rect(b_hnd_x - 1, b_hnd_y - 1, b_hnd_x + 1, b_hnd_y + 1, fill=sk1)
        else:
            c.line(tx, cy + 3, tx + ba_dx, cy + 11, p1, thickness=2)
            c.rect(tx + ba_dx - 1, cy + 11, tx + ba_dx + 1, cy + 13, fill=sk1)

        # Back leg (with kicked knee bend during run)
        leg_top = wy
        knee_y = (leg_top + foot_y) // 2 - (1 if is_run else 0)
        bx_foot = cx + b_dx
        b_knee_x = (cx + bx_foot) // 2 + (3 if b_dx > 0 else (-1 if is_run else 1))
        c.line(cx, leg_top, b_knee_x, knee_y, b0, thickness=3)
        c.line(b_knee_x, knee_y, bx_foot, foot_y - 2 - b_lift, b0, thickness=3)
        c.rect(bx_foot - 2, foot_y - 2 - b_lift, bx_foot + 3, foot_y - b_lift, fill=sh0)

        # Front leg
        fx_foot = cx + f_dx
        f_knee_x = (cx + fx_foot) // 2 + (3 if f_dx > 0 else (-1 if is_run else 1))
        c.line(cx, leg_top, f_knee_x, knee_y, b1, thickness=3)
        c.line(f_knee_x, knee_y, fx_foot, foot_y - 2 - f_lift, b1, thickness=3)
        c.rect(fx_foot - 2, foot_y - 2 - f_lift, fx_foot + 3, foot_y - f_lift, fill=sh0)
        c.hline(fx_foot - 1, fx_foot + 2, foot_y - 2 - f_lift, sh1)

        # Side skirt for female skirt outfits
        if spec.outfit_style in ("cardigan_skirt", "blazer_skirt"):
            c.polygon([
                (tx - 6, wy),
                (tx + 6, wy),
                (tx + 8, foot_y - 7),
                (tx - 8, foot_y - 7),
            ], b1)
            c.vline(tx - 2, wy + 1, foot_y - 7, b0)
            c.vline(tx + 2, wy + 1, foot_y - 7, b0)

        # Side torso (fuller chest & back matching player_walk_sheet.png)
        c.rect(tx - 6, cy + 1, tx + 6, wy, fill=p2)
        c.vline(tx - 6, cy + 2, wy, p1)
        c.vline(tx + 5, cy + 2, wy, p3)
        c.hline(tx - 6, tx + 6, wy, p0)

        # Side outfit accents (collar, apron, schoolbag, armband)
        if spec.outfit_style in ("vest_apron", "quilted_apron", "blouse_basket"):
            c.rect(tx + 1, wy - 5, tx + 6, wy + 4, fill=s1)
        if spec.outfit_style == "tracksuit_bag":
            # Crossbody schoolbag on hip
            c.rect(tx - 6, wy - 4, tx - 1, wy + 2, fill=spec.accent[2])
            c.line(tx + 4, cy + 2, tx - 4, wy - 3, spec.accent[2], thickness=1)
        if spec.outfit_style == "vest_shirt":
            c.rect(tx + 2, cy + 1, tx + 6, cy + 3, fill=s2)
        if spec.outfit_style == "uniform_armband":
            c.rect(tx - 2, cy + 2, tx + 2, cy + 4, fill=spec.accent[1])

        # Front arm (90-degree bent pump in run, natural swing in walk + internal seam)
        sleeve_col = s1 if spec.outfit_style == "vest_shirt" else (s2 if spec.outfit_style == "baseball_jacket" else p2)
        if is_run:
            elbow_x = tx + fa_dx // 2 - 1
            elbow_y = cy + 7
            hand_x = tx + fa_dx + 2
            hand_y = cy + 5
            c.line(tx, cy + 3, elbow_x, elbow_y, sleeve_col, thickness=3)
            c.line(elbow_x, elbow_y, hand_x, hand_y, sleeve_col, thickness=2)
            c.rect(hand_x - 1, hand_y - 1, hand_x + 1, hand_y + 1, fill=sk2)
            c.px(tx - 1, cy + 4, OUT_INK)
            if spec.outfit_style == "uniform_armband":
                c.rect(tx - 1, cy + 4, tx + 1, cy + 6, fill=spec.accent[1])
        else:
            c.line(tx, cy + 3, tx + fa_dx, cy + 11, sleeve_col, thickness=3)
            c.rect(tx + fa_dx - 1, cy + 11, tx + fa_dx + 1, cy + 13, fill=sk2)
            c.vline(tx - 2, cy + 3, cy + 9, OUT_INK)  # sleeve separation crease
            if spec.outfit_style == "uniform_armband":
                c.rect(tx - 1, cy + 4, tx + 2, cy + 6, fill=spec.accent[1])
            if spec.outfit_style == "zhongshan_cane":
                cx_cane = tx + fa_dx + 2
                c.vline(cx_cane, cy + 11, foot_y, spec.accent[0])
                c.hline(cx_cane - 1, cx_cane + 1, cy + 11, spec.accent[1])
            if spec.outfit_style == "blouse_basket":
                bx = tx + fa_dx
                c.rect(bx - 1, cy + 11, bx + 4, cy + 16, fill=spec.accent[1])
                c.hline(bx - 1, bx + 4, cy + 11, spec.accent[2])
                c.hline(bx - 1, bx + 4, cy + 14, spec.accent[0])


def _draw_outfit_down(c: ArtCanvas, spec: CharacterSpec, cx: int, cy: int, wy: int, sw: int) -> None:
    os_name = spec.outfit_style
    p0, p1, p2, p3 = spec.primary
    s0 = spec.secondary[0]
    s1 = spec.secondary[min(1, len(spec.secondary) - 1)]
    s2 = spec.secondary[-1]

    if os_name == "vest_shirt":
        # Beige shirt collar + V-neck knit vest
        c.rect(cx - 4, cy + 1, cx + 4, cy + 3, fill=s2)
        c.rect(cx - 2, cy + 3, cx + 2, cy + 6, fill=s1)
        c.vline(cx, cy + 3, wy - 1, p0)
        for by in (cy + 8, cy + 11):
            c.px(cx, by, spec.accent[1])
    elif os_name == "cardigan_skirt":
        # White Peter-Pan collar + buttons on ochre cardigan
        c.rect(cx - 4, cy + 1, cx + 4, cy + 3, fill=s2)
        c.px(cx, cy + 2, p1)
        c.vline(cx, cy + 3, wy - 1, p0)
        c.px(cx - 1, cy + 6, s2)
        c.px(cx - 1, cy + 9, s2)
    elif os_name == "work_jacket":
        # Open blue work jacket showing white undershirt + chest pockets + wrench
        c.rect(cx - 2, cy + 1, cx + 2, wy - 2, fill=s2)
        c.rect(cx - sw + 1, cy + 5, cx - 3, cy + 8, fill=p1)
        c.rect(cx + 3, cy + 5, cx + sw - 1, cy + 8, fill=p1)
        c.hline(cx - sw + 1, cx + sw - 1, wy - 1, spec.accent[2])  # belt
        c.px(cx, wy - 1, spec.accent[1])  # belt buckle
    elif os_name == "baseball_jacket":
        # Crimson jacket with cream chest stripe & inner tee
        c.rect(cx - 2, cy + 1, cx + 2, wy - 1, fill=s2)
        c.hline(cx - sw + 1, cx - 3, cy + 3, s1)
        c.hline(cx + 3, cx + sw - 1, cy + 3, s1)
        c.hline(cx - sw, cx + sw, wy, s1)  # ribbed hem
    elif os_name == "zhongshan_cane":
        # 4-pocket Zhongshan jacket with collar & brass buttons
        c.rect(cx - 3, cy + 1, cx + 3, cy + 2, fill=s1)
        c.vline(cx, cy + 2, wy - 1, p0)
        for by in (cy + 4, cy + 7, cy + 10):
            c.px(cx, by, p3)
        c.rect(cx - sw + 1, cy + 9, cx - 3, cy + 12, fill=p1)
        c.rect(cx + 3, cy + 9, cx + sw - 1, cy + 12, fill=p1)
    elif os_name in ("vest_apron", "quilted_apron"):
        # Waist apron with front pocket
        c.rect(cx - 4, cy + 1, cx + 4, cy + 3, fill=p1)
        c.rect(cx - sw + 1, wy - 5, cx + sw - 1, wy + 5, fill=s2)
        c.hline(cx - sw + 1, cx + sw - 1, wy - 5, s0)
        c.rect(cx - 3, wy - 2, cx + 3, wy + 2, fill=s1)
    elif os_name == "tracksuit_bag":
        # White tracksuit V-stripe + red neck scarf + bag strap
        c.rect(cx - 2, cy + 1, cx + 2, cy + 4, fill=spec.accent[1])  # red scarf
        c.px(cx, cy + 5, spec.accent[0])
        c.hline(cx - sw + 1, cx + sw - 1, cy + 6, s2)
        c.line(cx - sw + 1, cy + 2, cx + sw - 1, wy, spec.accent[2], thickness=1)
    elif os_name == "blouse_basket":
        # Collar + mustard market apron
        c.rect(cx - 3, cy + 1, cx + 3, cy + 3, fill=p3)
        c.rect(cx - sw + 2, wy - 5, cx + sw - 2, wy + 4, fill=s1)
        c.hline(cx - sw + 2, cx + sw - 2, wy - 5, s0)
        c.hline(cx - 3, cx + 3, wy - 1, s2)
    elif os_name == "blazer_skirt":
        # Tailored plum blazer over cream V-blouse
        c.polygon([(cx - 3, cy + 1), (cx + 3, cy + 1), (cx, cy + 8)], s2)
        c.vline(cx, cy + 8, wy - 1, p0)
        c.px(cx - 1, cy + 9, p3)
    elif os_name == "uniform_armband":
        # Crisp enforcement uniform with tie, brass buttons, belt, and clipboard
        c.rect(cx - 2, cy + 1, cx + 2, cy + 4, fill=s2)
        c.vline(cx, cy + 2, cy + 7, OUT_INK)
        for by in (cy + 5, cy + 8, cy + 11):
            c.px(cx + 1, by, spec.accent[2])
        c.hline(cx - sw, cx + sw, wy - 1, OUT_INK)
        c.px(cx, wy - 1, spec.accent[2])


def render_cell(spec: CharacterSpec, direction: str, frame_idx: int, is_run: bool = False) -> Image.Image:
    c = ArtCanvas(64, 64)
    pal = build_palette(spec)

    cx = 32
    top_y = spec.head_top
    collar_y = top_y + 21
    waist_y = spec.waist_y
    foot_y = 59  # +1px dark boot sole outline lands at art_y=60 (PNG row 240..243) matching player_walk_sheet.png

    # Subtle vertical bob in run/walk head height matching body
    bob = -1 if (is_run and frame_idx in (0, 2)) or (not is_run and frame_idx in (1, 3)) else 0
    head_cx = cx + (2 if (is_run and direction == "right") else 0)

    _draw_body_and_limbs(c, spec, direction, frame_idx, cx, collar_y, waist_y, foot_y, is_run=is_run)
    _draw_head(c, spec, direction, head_cx, top_y + bob)

    # Apply crisp 1-art-px dark outline on the full character silhouette
    c.apply_outline(OUT_BLACK, connectivity=4)

    # Safety guarantee for R7-04: verify centerline x=31..32 has opaque coverage
    return c.finalize(upscale=4, palette_hex=pal, run_fringe_purify=False)


def build_sheet(spec: CharacterSpec, is_run: bool = False) -> tuple[str, dict]:
    sheet = Image.new("RGBA", (1024, 768), (0, 0, 0, 0))
    dirs = ["down", "right", "up"]
    for r, d in enumerate(dirs):
        for col_idx in range(4):
            cell_img = render_cell(spec, d, col_idx, is_run=is_run)
            sheet.paste(cell_img, (col_idx * 256, r * 256))

    fname = "inspector_run_sheet.png" if is_run else f"{spec.npc_id}_sheet.png"
    out_path = os.path.join(NPCS_DIR, fname)
    os.makedirs(NPCS_DIR, exist_ok=True)
    sheet.save(out_path, format="PNG")
    res = audit_png(out_path, expected_size=(1024, 768), expected_block=4, max_colors=32)
    if not res["ok"]:
        raise RuntimeError(f"NPC sheet audit failed for {out_path}: {res['errors']}")
    return out_path, res


def write_sprite_frames_tres(spec: CharacterSpec) -> str:
    has_run = spec.npc_id == "inspector"
    sheet_res = f"res://assets/sprites_2d/npcs/{spec.npc_id}_sheet.png"
    lines: list[str] = []

    if has_run:
        lines.append('[gd_resource type="SpriteFrames" load_steps=27 format=3]')
        lines.append("")
        lines.append(f'[ext_resource type="Texture2D" path="{sheet_res}" id="1_sheet"]')
        lines.append('[ext_resource type="Texture2D" path="res://assets/sprites_2d/npcs/inspector_run_sheet.png" id="2_run_sheet"]')
    else:
        lines.append('[gd_resource type="SpriteFrames" load_steps=14 format=3]')
        lines.append("")
        lines.append(f'[ext_resource type="Texture2D" path="{sheet_res}" id="1_sheet"]')

    lines.append("")

    for r_idx, d_name in enumerate(("down", "right", "up")):
        y = r_idx * 256
        for c_idx in range(4):
            x = c_idx * 256
            lines.append(f'[sub_resource type="AtlasTexture" id="Atlas_walk_{d_name}_{c_idx}"]')
            lines.append('atlas = ExtResource("1_sheet")')
            lines.append(f'region = Rect2({x}, {y}, 256, 256)')
            lines.append("")

    if has_run:
        for r_idx, d_name in enumerate(("down", "right", "up")):
            y = r_idx * 256
            for c_idx in range(4):
                x = c_idx * 256
                lines.append(f'[sub_resource type="AtlasTexture" id="Atlas_run_{d_name}_{c_idx}"]')
                lines.append('atlas = ExtResource("2_run_sheet")')
                lines.append(f'region = Rect2({x}, {y}, 256, 256)')
                lines.append("")

    def _frame_entry(sub_id: str) -> str:
        return '{\n"duration": 1.0,\n"texture": SubResource("' + sub_id + '")\n}'

    anim_blocks: list[str] = []

    # 4-dir idle (1 frame each; idle_left aliases right for has_animation compatibility while runtime uses flip_h)
    for anim_name, sub_id in (
        ("idle_down", "Atlas_walk_down_0"),
        ("idle_right", "Atlas_walk_right_0"),
        ("idle_left", "Atlas_walk_right_0"),
        ("idle_up", "Atlas_walk_up_0"),
    ):
        anim_blocks.append(
            '{\n"frames": [' + _frame_entry(sub_id) + '],\n'
            '"loop": false,\n'
            f'"name": &"{anim_name}",\n'
            '"speed": 1.0\n}'
        )

    # 4-dir walk (4 frames each)
    for anim_name, src_dir in (
        ("walk_down", "down"),
        ("walk_right", "right"),
        ("walk_left", "right"),
        ("walk_up", "up"),
    ):
        frames_str = ", ".join(_frame_entry(f"Atlas_walk_{src_dir}_{i}") for i in range(4))
        anim_blocks.append(
            '{\n"frames": [' + frames_str + '],\n'
            '"loop": true,\n'
            f'"name": &"{anim_name}",\n'
            f'"speed": {spec.fps:.1f}\n}}'
        )

    # 4-dir run for inspector
    if has_run:
        for anim_name, src_dir in (
            ("run_down", "down"),
            ("run_right", "right"),
            ("run_left", "right"),
            ("run_up", "up"),
        ):
            frames_str = ", ".join(_frame_entry(f"Atlas_run_{src_dir}_{i}") for i in range(4))
            anim_blocks.append(
                '{\n"frames": [' + frames_str + '],\n'
                '"loop": true,\n'
                f'"name": &"{anim_name}",\n'
                '"speed": 11.0\n}'
            )

    lines.append("[resource]")
    lines.append("animations = [" + ", ".join(anim_blocks) + "]")
    lines.append("")

    tres_path = os.path.join(NPCS_DIR, f"{spec.npc_id}_sprite_frames.tres")
    with open(tres_path, "w", encoding="utf-8") as f:
        f.write("\n".join(lines))
    return tres_path


def main() -> int:
    print("=== Building M3 11 NPC Sprite Sheets, Inspector Run Sheet & .tres ===")
    for spec in NPC_SPECS:
        out_path, res = build_sheet(spec, is_run=False)
        tres_path = write_sprite_frames_tres(spec)
        print(
            f"[OK] {spec.npc_id:12s} sheet={os.path.basename(out_path):24s} "
            f"cols={res['uniq_colors']:2d} semi={res['semi_alpha']} pale={res['outer_pale']} "
            f"block={res['block_scale']}x tres={os.path.basename(tres_path)}"
        )
        if spec.npc_id == "inspector":
            r_path, r_res = build_sheet(spec, is_run=True)
            print(
                f"[OK] {'inspector_run':12s} sheet={os.path.basename(r_path):24s} "
                f"cols={r_res['uniq_colors']:2d} semi={r_res['semi_alpha']} pale={r_res['outer_pale']} "
                f"block={r_res['block_scale']}x"
            )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
