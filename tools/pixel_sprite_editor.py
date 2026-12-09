#!/usr/bin/env python3
"""
Shuangqiao 1998 — Local 1:1 Art-Pixel Sprite Repair Tool (Backend Server).

Serves tools/pixel_sprite_editor.html on http://127.0.0.1:8765 and provides JSON+PNG APIs
for inspecting, editing, cleaning white/cream border specks, mirroring Right -> Left, and saving
player/NPC sprite sheets back to assets/sprites_2d/ with exact 4x NEAREST upscaling.

Usage:
  python3 tools/pixel_sprite_editor.py [--port 8765] [--no-open]
"""

from __future__ import annotations

import argparse
import base64
import datetime
import glob
import io
import json
import os
import sys
import urllib.parse
import webbrowser
from http import HTTPStatus
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer

import numpy as np
from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ART_TOOLS_DIR = os.path.join(ROOT, "tools/art")
if ART_TOOLS_DIR not in sys.path:
    sys.path.insert(0, ART_TOOLS_DIR)

from master_palette_64 import (  # noqa: E402
    audit_palette_compliance,
    load_master_palette_config,
)
from pixel_profile import load_profile  # noqa: E402
ASSETS_DIR = os.path.join(ROOT, "assets/sprites_2d")
PLAYER_DIR = os.path.join(ROOT, "assets/sprites_2d/player")
NPC_DIR = os.path.join(ROOT, "assets/sprites_2d/npcs")
HTML_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixel_sprite_editor.html")
YARD_EARTH_PATH = os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")
BRAIN_DIR = "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30"
SCRATCH_DIR = os.path.join(BRAIN_DIR, "scratch")
BACKUP_DIR = os.path.join(SCRATCH_DIR, "editor_backups")
REVIEW_STATE_PATH = os.path.join(SCRATCH_DIR, "asset_review_state.json")
REVIEW_REPORT_PATH = os.path.join(SCRATCH_DIR, "rejected_assets_report.md")
STYLE_REF_PATH = os.path.join(SCRATCH_DIR, "ref_v3_master_3view.png")
AB_DIR = os.path.join(SCRATCH_DIR, "xprite_ab")
AB_ASSETS = {
    "exp6_npc_auntie": {
        "label": "【人物】街坊大婶 (npc_auntie · 64×64)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp7_bldg_barber_photo": {
        "label": "【建筑1】理发照相馆 (bldg_barber_photo)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp8_bldg_grocery_shop": {
        "label": "【建筑2】杂货副食铺 (bldg_grocery_shop)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp9_prop_vintage_bicycle": {
        "label": "【物件1】二八大杠自行车 (prop_vintage_bicycle·镂空)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp10_yard_stone_well": {
        "label": "【物件2】小院青石古井 (yard_stone_well·镂空)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp3_bldg_factory_gate": {
        "label": "【新1】纺织厂大门 (只要门·镂空)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp4_prop_mailbox": {
        "label": "【新2】绿色铸铁邮筒 (prop_mailbox)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp5_furn_washstand": {
        "label": "【新3】老屋木脸盆架 (furn_washstand·镂空)",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp1_sideboard_hua_ref": {
        "label": "【实验1】餐边柜 · 主角参考图粗像素",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "exp2_sideboard_hd_cel": {
        "label": "【实验2】餐边柜 · 高清平涂插画转像素",
        "group_a": None,
        "a_in_ab_dir": True,
    },
    "bldg_supply_coop": {
        "label": "供销社 (bldg_supply_coop)",
        "group_a": "town/bldg_supply_coop.png",
    },
    "furn_ledger_sideboard": {
        "label": "账本餐边柜 (furn_ledger_sideboard · 旧源图)",
        "group_a": "house/furn_ledger_sideboard.png",
    },
    "prop_wooden_bench": {
        "label": "木长椅 (prop_wooden_bench · 镂空)",
        "group_a": "town/prop_wooden_bench.png",
    },
}

_ACTIVE_PROFILE_ID: str | None = None
_PROFILE = load_profile()
ART_SIZE = int(_PROFILE["character"]["cell_art"])
UPSCALE = int(_PROFILE["character"]["export_scale"])
CELL_PX = ART_SIZE * UPSCALE
SIT_MIN_SPAN_PX = int(_PROFILE.get("audit_overrides", {}).get("sit_col0_min_span_art", 47)) * UPSCALE


def apply_profile(profile_id: str | None = None) -> dict:
    global _ACTIVE_PROFILE_ID, _PROFILE, ART_SIZE, UPSCALE, CELL_PX, SIT_MIN_SPAN_PX
    _ACTIVE_PROFILE_ID = profile_id
    _PROFILE = load_profile(profile_id)
    ART_SIZE = int(_PROFILE["character"]["cell_art"])
    UPSCALE = int(_PROFILE["character"]["export_scale"])
    CELL_PX = ART_SIZE * UPSCALE
    SIT_MIN_SPAN_PX = int(_PROFILE.get("audit_overrides", {}).get("sit_col0_min_span_art", max(1, ART_SIZE - 17))) * UPSCALE
    return _PROFILE

LABELS = {
    "player_walk_sheet.png": "主角 · 站立与行走 (Idle + Walk 6f)",
    "player_run_6f_sheet.png": "主角 · 奔跑 (Run 6f, 自动同步 4f)",
    "player_sit_sheet.png": "主角 · 坐姿 (Sit 4向)",
    "player_till_sheet.png": "主角 · 挥锄耕地 (Till 6f)",
    "player_water_sheet.png": "主角 · 铁壶浇水 (Water 6f)",
    "player_harvest_sheet.png": "主角 · 弯镰收割 (Harvest 6f)",
    "father_sheet.png": "NPC · 老陈 (父亲)",
    "daughter_sheet.png": "NPC · 小女儿 (陈家闺女)",
    "sister_sheet.png": "NPC · 陈小雨 (旧)",
    "inspector_sheet.png": "NPC · 市容检查员 (行走)",
    "inspector_run_sheet.png": "NPC · 市容检查员 (追击奔跑)",
    "grandma_sheet.png": "NPC · 李奶奶 / 王大娘",
    "worker_sheet.png": "NPC · 纺织厂工人",
    "student_sheet.png": "NPC · 中学生",
    "youth_sheet.png": "NPC · 镇上青年",
    "elder_man_sheet.png": "NPC · 老大爷",
    "vendor_man_sheet.png": "NPC · 男摊贩",
    "auntie_sheet.png": "NPC · 街坊大婶",
    "office_lady_sheet.png": "NPC · 女职员",
}


def build_sheet_catalog() -> dict[str, dict]:
    catalog: dict[str, dict] = {}
    paths = sorted(glob.glob(os.path.join(PLAYER_DIR, "*.png"))) + sorted(glob.glob(os.path.join(NPC_DIR, "*.png")))
    for p in paths:
        fname = os.path.basename(p)
        if fname == "player_run_sheet.png":
            # Auto-synced 1024x1024 derived from player_run_6f_sheet.png (preserving R7-04 test invariant)
            continue
        with Image.open(p) as im:
            w, h = im.size
        if w % CELL_PX != 0 or h % CELL_PX != 0:
            continue
        cols = w // CELL_PX
        rows = h // CELL_PX
        rel = os.path.relpath(p, ROOT).replace("\\", "/")
        sid = fname if p.startswith(PLAYER_DIR) else f"npcs/{fname}"
        if fname == "player_sit_sheet.png":
            row_names = ["sit"]
            col_names = ["Down", "Left", "Right", "Up"]
        elif rows == 4:
            row_names = ["down", "left", "right", "up"]
            if fname == "player_walk_sheet.png":
                col_names = ["Idle"] + [f"F{i}" for i in range(1, cols)]
            else:
                col_names = [f"F{i}" for i in range(1, cols + 1)]
        else:
            row_names = [f"Row {r}" for r in range(rows)]
            col_names = [f"Col {c}" for c in range(cols)]

        catalog[sid] = {
            "id": sid,
            "filename": fname,
            "rel_path": rel,
            "abs_path": p,
            "label": LABELS.get(fname, rel),
            "cols": cols,
            "rows": rows,
            "cell_px": CELL_PX,
            "art_size": ART_SIZE,
            "upscale": UPSCALE,
            "row_names": row_names,
            "col_names": col_names,
            "has_lr_rows": (rows == 4),
            "is_sit": (fname == "player_sit_sheet.png"),
        }
    return catalog


def _img_to_b64_png(img: Image.Image) -> str:
    buf = io.BytesIO()
    img.save(buf, format="PNG")
    return base64.b64encode(buf.getvalue()).decode("ascii")


def _extract_palette(art_img: Image.Image, max_colors: int = 32) -> list[str]:
    arr = np.array(art_img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return ["#1C1A1E", "#242224", "#26344C", "#788292", "#82878C", "#D49B6A"]
    rgb = arr[:, :, :3].reshape(-1, 3)[fg.reshape(-1)]
    uniq, counts = np.unique(rgb, axis=0, return_counts=True)
    order = np.argsort(-counts)
    swatches: list[str] = []
    for col in uniq[order[:max_colors]]:
        swatches.append(f"#{int(col[0]):02x}{int(col[1]):02x}{int(col[2]):02x}")
    return swatches


def _get_yard_bg_b64() -> str:
    if not os.path.isfile(YARD_EARTH_PATH):
        fallback = Image.new("RGB", (64, 64), (118, 88, 56))
        return _img_to_b64_png(fallback)
    with Image.open(YARD_EARTH_PATH) as im:
        # 256x256 tile_yard_earth has 4x4 px blocks -> downsample 4x NEAREST to 64x64 art pixels matching character!
        crop = im.convert("RGBA").crop((0, 0, CELL_PX, CELL_PX)).resize((ART_SIZE, ART_SIZE), Image.Resampling.NEAREST)
        return _img_to_b64_png(crop)


def _sync_run_4f_from_6f(art_6f: Image.Image) -> str:
    """Regenerates 1024x1024 player_run_sheet.png from 384x256 (6x4 * 64) art sheet so R7-04 stays valid."""
    out_4f_art = Image.new("RGBA", (ART_SIZE * 4, ART_SIZE * 4), (0, 0, 0, 0))
    pick_cols = [0, 1, 3, 4]
    for r in range(4):
        for dst_c, src_c in enumerate(pick_cols):
            cell = art_6f.crop((src_c * ART_SIZE, r * ART_SIZE, (src_c + 1) * ART_SIZE, (r + 1) * ART_SIZE))
            out_4f_art.paste(cell, (dst_c * ART_SIZE, r * ART_SIZE), cell)
    out_4f_png = out_4f_art.resize((1024, 1024), Image.Resampling.NEAREST)
    dst_path = os.path.join(PLAYER_DIR, "player_run_sheet.png")
    tmp_path = dst_path + ".tmp.png"
    out_4f_png.save(tmp_path)
    os.replace(tmp_path, dst_path)
    return "assets/sprites_2d/player/player_run_sheet.png"


import functools
import subprocess

REVIEW_CAT_LABELS = {
    "npcs": "NPC 行走/奔跑表",
    "portraits": "对话半身像",
    "items": "物品与种子图标",
    "farm": "农田与成熟作物",
    "buildings": "城镇建筑",
    "town_props": "城镇街景物件",
    "house": "老屋室内家具",
    "yard": "农家小院设施",
    "brick_yard": "纺织厂工地设施",
    "mountain": "后山秋林物件",
    "tiles": "地表与水面地砖",
    "maps": "导览场景缩略图",
    "ui": "UI 框体与大地图",
    "player": "主角华 (基准参照)",
}
REVIEW_CAT_ORDER = list(REVIEW_CAT_LABELS.keys())

WORLD_WIDTH_TABLE = {
    # Town buildings (1.0x canonical base widths)
    "bldg_supply_coop.png": (340.0, "供销社（1.0x 基准 340px 宽）"),
    "bldg_grocery_shop.png": (280.0, "杂货铺（1.0x 基准 280px 宽）"),
    "bldg_dept_arcade.png": (310.0, "百货大楼（1.0x 基准 310px 宽）"),
    "bldg_noodle_shop.png": (300.0, "面馆（1.0x 基准 300px 宽）"),
    "bldg_barber_photo.png": (280.0, "理发照相馆（1.0x 基准 280px 宽）"),
    "bldg_lottery_kiosk.png": (250.0, "福彩亭（1.0x 基准 250px 宽）"),
    "bldg_clinic.png": (350.0, "卫生院（1.0x 基准 350px 宽）"),
    "bldg_post_office.png": (310.0, "双桥邮电（1.0x 基准 310px 宽）"),
    "bldg_school.png": (500.0, "大型教学楼（1.0x 基准 500px 宽）"),
    "bldg_town_gov.png": (440.0, "镇政府大院（1.0x 基准 440px 宽）"),
    "bldg_bus_station.png": (400.0, "双桥客运站（1.0x 基准 400px 宽）"),
    "bldg_factory_gate.png": (430.0, "纺织厂大门（1.0x 基准 430px 宽）"),
    "bldg_courtyard_house.png": (280.0, "民居小院（1.0x 基准 280px 宽）"),
    "bldg_apartment_stucco.png": (310.0, "单位灰白宿舍楼（1.0x 基准 310px 宽）"),
    "bldg_apartment_brick.png": (310.0, "红砖家属楼（1.0x 基准 310px 宽）"),
    # Town outdoor props (2x exact PNG = Scale 1.0)
    "prop_willow_tree.png": (220.0, "垂柳（1.0x = 220px 宽）"),
    "prop_osmanthus_tree.png": (220.0, "桂花树（1.0x = 220px 宽）"),
    "prop_flower_planter.png": (78.0, "花坛（1.0x = 78px 宽）"),
    "prop_wooden_bench.png": (108.0, "木长椅（1.0x = 108px 宽）"),
    "prop_cargo_crates.png": (112.0, "货箱（1.0x = 112px 宽）"),
    "prop_street_lamp.png": (56.0, "复古路灯（1.0x = 56px 宽）"),
    "prop_stone_bollard.png": (36.0, "石墩（1.0x = 36px 宽）"),
    "prop_mailbox.png": (44.0, "邮筒（1.0x = 44px 宽）"),
    "prop_trash_bin.png": (52.0, "垃圾桶（1.0x = 52px 宽）"),
    "prop_utility_pole.png": (72.0, "电线杆（1.0x = 72px 宽）"),
    "prop_notice_board.png": (124.0, "公告栏（1.0x = 124px 宽）"),
    "prop_phone_booth.png": (80.0, "公用电话亭（1.0x = 80px 宽）"),
    "prop_newsstand.png": (136.0, "报刊亭（1.0x = 136px 宽）"),
    "prop_fire_hydrant.png": (38.0, "消防栓（1.0x = 38px 宽）"),
    "prop_stone_lantern.png": (48.0, "石灯笼（1.0x = 48px 宽）"),
    "prop_water_pump.png": (58.0, "压水井（1.0x = 58px 宽）"),
    "prop_ceramic_jar.png": (48.0, "大水缸/陶罐（1.0x = 48px 宽）"),
    "prop_bamboo_drying_rack.png": (102.0, "晾晒竹架（1.0x = 102px 宽）"),
    "prop_stall_blanket.png": (168.0, "地上摊布（1.0x = 168px 宽）"),
    "prop_stone_bridge.png": (162.0, "运河石桥（162px 宽）"),
    # House furniture (2x exact PNG = Scale 1.0)
    "furn_wooden_bed.png": (250.0, "老木床（1.0x = 250px 宽）"),
    "furn_wardrobe.png": (146.0, "老衣柜（1.0x = 146px 宽）"),
    "furn_ledger_sideboard.png": (152.0, "斗柜账台（1.0x = 152px 宽）"),
    "furn_washstand.png": (96.0, "脸盆架（1.0x = 96px 宽）"),
    "furn_wood_screen.png": (176.0, "木隔断屏风（1.0x = 176px 宽）"),
    "furn_baxian_table.png": (156.0, "八仙桌（1.0x = 156px 宽）"),
    "furn_brick_hearth.png": (246.0, "砖砌灶台（1.0x = 246px 宽）"),
    "furn_study_desk.png": (206.0, "女儿书桌（1.0x = 206px 宽）"),
    "furn_woven_rug.png": (320.0, "客厅织花地毯（320px 宽）"),
    # Yard structures (2x exact PNG = Scale 1.0)
    "yard_chen_cottage.png": (640.0, "老陈家老屋立面（1.0x = 640px 宽）"),
    "yard_stone_well.png": (152.0, "石井（1.0x = 152px 宽）"),
    "yard_tool_shed.png": (236.0, "农具棚（1.0x = 236px 宽）"),
    "yard_water_vat.png": (116.0, "院落水缸（1.0x = 116px 宽）"),
    "yard_firewood_stack.png": (150.0, "柴火垛（1.0x = 150px 宽）"),
    "yard_bamboo_fence_h.png": (186.0, "横向竹篱（1.0x = 186px 宽）"),
    "yard_bamboo_fence_v.png": (64.0, "纵向竹篱（1.0x = 64px 宽）"),
    "yard_laundry_rack.png": (176.0, "晾衣架（1.0x = 176px 宽）"),
    # Mountain props (2x exact PNG = Scale 1.0)
    "mtn_maple_tree.png": (220.0, "红枫树（1.0x = 220px 宽）"),
    "mtn_ginkgo_tree.png": (220.0, "银杏树（1.0x = 220px 宽）"),
    "mtn_bamboo_clump.png": (200.0, "毛竹丛（1.0x = 200px 宽）"),
    "mtn_moss_boulder.png": (130.0, "苔石（1.0x = 130px 宽）"),
    "mtn_timber_bridge.png": (235.0, "木桥（235px 宽）"),
    "mtn_trail_sign.png": (92.0, "指路牌（1.0x = 92px 宽）"),
    "mtn_chestnut_full.png": (120.0, "栗子树丛-有栗（120px 宽）"),
    "mtn_chestnut_empty.png": (120.0, "栗子树丛-采空（120px 宽）"),
    "hunt_hare.png": (46.0, "后山活体野兔（46px 宽）"),
    "hunt_pheasant.png": (52.0, "后山活体山鸡（52px 宽）"),
    "hunt_turtledove.png": (40.0, "后山活体斑鸠（40px 宽）"),
    "mtn_trap_armed.png": (52.0, "竹捕兽夹-待机（52px 宽）"),
    "mtn_trap_caught.png": (52.0, "竹捕兽夹-中猎（52px 宽）"),
    # Brick yard props (2x exact PNG = Scale 1.0)
    "yard_brick_stack.png": (160.0, "工地红砖垛（1.0x = 160px 宽）"),
    "yard_mortar_pit.png": (156.0, "工地灰浆槽（1.0x = 156px 宽）"),
    "yard_scaffold_wall.png": (260.0, "工地竹脚手架砖墙（1.0x = 260px 宽）"),
    "yard_brick_pallet.png": (128.0, "工地捆扎砖托盘（1.0x = 128px 宽）"),
}

_ASSET_META_CACHE: dict[str, tuple[float, dict]] = {}
_SOURCE_MAP_CACHE: dict[str, dict] | None = None


def _categorize_asset(rel_path: str) -> str:
    parts = rel_path.split("/")
    top = parts[0] if parts else ""
    if top == "player":
        return "player"
    if top == "npcs":
        return "npcs"
    if top == "portraits":
        return "portraits"
    if top == "items":
        return "items"
    if top == "farm":
        return "farm"
    if top == "house":
        return "house"
    if top == "yard":
        return "yard"
    if top == "brick_yard":
        return "brick_yard"
    if top == "mountain":
        return "mountain"
    if top == "ui":
        return "ui"
    if top in ("maps", "town") and len(parts) >= 2 and parts[1] == "tiles":
        return "tiles"
    if top == "maps":
        return "maps"
    if top == "town":
        fname = os.path.basename(rel_path)
        return "buildings" if fname.startswith("bldg_") else "town_props"
    return "ui"


def _compute_scale_info(rel_path: str, cat: str, w: int, h: int) -> dict:
    fname = os.path.basename(rel_path)
    if cat in ("npcs", "player"):
        if w % CELL_PX == 0 and h % CELL_PX == 0:
            return {"mode": "world", "world_w": 97.3, "world_h": 97.3, "note": "精灵单帧 256×256 @0.38x = 97×97（与主角华 1:1 等高，身高~74px）"}
        return {"mode": "world", "world_w": float(w) * 0.38, "world_h": float(h) * 0.38, "note": "角色图"}
    if fname in WORLD_WIDTH_TABLE:
        tw, note = WORLD_WIDTH_TABLE[fname]
        return {"mode": "world", "world_w": tw, "world_h": round(tw * h / max(1, w), 1), "note": note}
    if cat == "farm":
        return {"mode": "world", "world_w": float(w), "world_h": float(h), "note": f"农田地格/作物 1.0x（{w}×{h}）"}
    if cat == "items":
        return {"mode": "world", "world_w": 34.0, "world_h": round(34.0 * h / max(1, w), 1), "note": f"摊位实物约 34px / UI 图标 32–44px（原图 {w}×{h}）"}
    if cat == "tiles":
        sc = 0.5 if w >= 512 else 1.0
        return {"mode": "tile", "world_w": round(w * sc, 1), "world_h": round(h * sc, 1), "note": f"地面平铺贴图（原图 {w}×{h}）"}
    return {"mode": "ui", "world_w": float(w), "world_h": float(h), "note": f"UI / 导览图界面元素（{w}×{h}）"}


def _inspect_png_cached(abs_path: str) -> dict:
    st = os.stat(abs_path)
    cached = _ASSET_META_CACHE.get(abs_path)
    if cached and cached[0] == st.st_mtime:
        return cached[1]
    with Image.open(abs_path) as im:
        rgba = im.convert("RGBA")
        w, h = rgba.size
        arr = np.array(rgba, dtype=np.uint8)
    alpha = arr[:, :, 3]
    opaque = alpha == 255
    semi = int(((alpha > 0) & (alpha < 255)).sum())
    colors = int(len(np.unique(arr[:, :, :3][opaque], axis=0))) if np.any(opaque) else 0
    is_sheet = (w % CELL_PX == 0 and h % CELL_PX == 0 and (w > CELL_PX or h > CELL_PX) and ("_sheet" in abs_path))
    pal_comp = audit_palette_compliance(rgba, rel_path=abs_path)
    info = {
        "width": int(w),
        "height": int(h),
        "colors": colors,
        "semi_alpha": semi,
        "has_alpha": bool((alpha < 255).any()),
        "is_sheet": bool(is_sheet),
        "cols": int(w // CELL_PX) if is_sheet else 1,
        "rows": int(h // CELL_PX) if is_sheet else 1,
        "subset_limit": int(pal_comp["subset_limit"]),
        "out_of_master_count": int(pal_comp["out_of_master_count"]),
        "unregistered_count": len(pal_comp["unregistered_colors"]),
        "palette_compliant": bool(pal_comp["compliant"]),
    }
    _ASSET_META_CACHE[abs_path] = (st.st_mtime, info)
    return info


@functools.lru_cache(maxsize=256)
def _git_orig_bytes(rel_path: str) -> bytes | None:
    try:
        return subprocess.check_output(
            ["git", "-C", ROOT, "show", f"origin/main:assets/sprites_2d/{rel_path}"],
            stderr=subprocess.DEVNULL,
        )
    except Exception:
        return None


@functools.lru_cache(maxsize=256)
def _git_orig_exists(rel_path: str) -> bool:
    return _git_orig_bytes(rel_path) is not None


def _build_source_mapping() -> dict[str, dict]:
    global _SOURCE_MAP_CACHE
    if _SOURCE_MAP_CACHE is not None:
        return _SOURCE_MAP_CACHE

    mapping: dict[str, dict] = {}

    def _spec(spec_name: str, jpg_name: str) -> None:
        sp_path = os.path.join(SCRATCH_DIR, spec_name)
        jpg_path = os.path.join(BRAIN_DIR, jpg_name)
        if not os.path.isfile(sp_path) or not os.path.isfile(jpg_path):
            return
        items = json.loads(open(sp_path, "r", encoding="utf-8").read())
        cols = max(int(x["col"]) for x in items) + 1
        rows = max(int(x["row"]) for x in items) + 1
        for x in items:
            out_rel = str(x["out"]).replace("\\", "/")
            if out_rel.startswith("assets/sprites_2d/"):
                out_rel = out_rel[len("assets/sprites_2d/"):]
            mapping[out_rel] = {
                "path": jpg_path,
                "label": jpg_name,
                "cols": cols,
                "rows": rows,
                "row": int(x["row"]),
                "col": int(x["col"]),
            }

    direct_single = {
        # NPC turnaround masters
        "npcs/father_sheet.png": "elderly_jiangnan_farmer_3view_final_1796358432592.jpg",
        "npcs/daughter_sheet.png": "npc_daughter_3view_v3_1796354494360.jpg",
        "npcs/inspector_sheet.png": "market_inspector_turnaround_3view_v2_1796358924784.jpg",
        "npcs/inspector_run_sheet.png": "npc_inspector_run_right_4f_final_1796359408875.jpg",
        "npcs/worker_sheet.png": "factory_worker_3view_v2_1796359712829.jpg",
        "npcs/youth_sheet.png": "town_youth_1998_3view_v2_1796360164942.jpg",
        "npcs/elder_man_sheet.png": "town_grandpa_3view_v3_1796360716045.jpg",
        "npcs/vendor_man_sheet.png": "market_vendor_man_3view_v3_1796361314719.jpg",
        "npcs/grandma_sheet.png": "jiangnan_grandma_3view_v3_1796372480457.jpg",
        "npcs/student_sheet.png": "highschool_girl_1998_3view_v3_1796373183882.jpg",
        "npcs/auntie_sheet.png": "npc_auntie_3view_1796374203417.jpg",
        "npcs/office_lady_sheet.png": "npc_office_lady_3view_1796374715574.jpg",
        "npcs/foreman_sheet.png": "b1_npc_foreman_3view_1796451793415.jpg",
        # Portraits
        "portraits/portrait_father.png": "npc_father_portrait_v3_1796358796681.jpg",
        "portraits/portrait_daughter.png": "portrait_daughter_smile_1796355327312.jpg",
        "portraits/portrait_inspector.png": "portrait_inspector_64x64_1796359575259.jpg",
        "portraits/portrait_worker.png": "npc_worker_portrait_64x64_clean_1796360086110.jpg",
        "portraits/portrait_youth.png": "npc_town_youth_portrait_1796360551263.jpg",
        "portraits/portrait_elder_man.png": "town_grandpa_portrait_1796361182954.jpg",
        "portraits/portrait_vendor_man.png": "portrait_npc_vendor_man_1796372345896.jpg",
        "portraits/portrait_grandma.png": "portrait_npc_grandma_v2_1796373062447.jpg",
        "portraits/portrait_student.png": "portrait_npc_student_v2_1796374008557.jpg",
        "portraits/portrait_auntie.png": "portrait_npc_auntie_1796374657359.jpg",
        "portraits/portrait_office_lady.png": "portrait_npc_office_lady_jpg_1796375305421.jpg",
        "portraits/portrait_foreman.png": "b1_portrait_foreman_1796451856753.jpg",
        "mountain/mtn_trap_caught.png": "b1_mtn_trap_caught_1796451688983.jpg",
        # Kept buildings & UI
        "town/bldg_school.png": "phase3_bldg_school_1796376333924.jpg",
        "town/bldg_town_gov.png": "phase3_bldg_town_gov_1796376390179.jpg",
        "ui/blanket_grid_cloth.png": "phase4_blanket_grid_cloth_v3_1796390556710.jpg",
        "ui/world_map_canvas.png": "phase4_world_map_canvas_1796390623568.jpg",
        # Verified earlier B1 winners + full B1 solo assets
        "town/bldg_factory_gate.png": "exp3_bldg_factory_gate_1796399615151.jpg",
        "town/bldg_barber_photo.png": "exp7_bldg_barber_photo_1796401671962.jpg",
        "town/bldg_grocery_shop.png": "exp8_bldg_grocery_shop_1796401804336.jpg",
        "town/prop_mailbox.png": "exp4_prop_mailbox_1796399735592.jpg",
        "house/furn_ledger_sideboard.png": "exp1_sideboard_hua_ref_1796399071644.jpg",
        "house/furn_washstand.png": "exp5_furn_washstand_1796399801226.jpg",
        "yard/yard_stone_well.png": "exp10_yard_stone_well_1796401978577.jpg",
        "house/furn_woven_rug.png": "b1_furn_woven_rug_1796446783557.jpg",
        "house/furn_wooden_bed.png": "b1_furn_wooden_bed_ortho_1796447804486.jpg",
        "house/furn_brick_hearth.png": "b1_furn_brick_hearth_1796447768479.jpg",
        "town/bldg_supply_coop.png": "b1_bldg_supply_coop_1796446895319.jpg",
        "town/bldg_noodle_shop.png": "b1_bldg_noodle_shop_1796446959614.jpg",
        "town/bldg_post_office.png": "b1_bldg_post_office_ortho_1796447046009.jpg",
        "town/bldg_dept_arcade.png": "b1_bldg_dept_arcade_1796447014512.jpg",
        "town/bldg_lottery_kiosk.png": "b1_bldg_lottery_kiosk_1796447079982.jpg",
        "town/bldg_clinic.png": "b1_bldg_clinic_1796447108618.jpg",
        "town/bldg_bus_station.png": "b1_bldg_bus_station_1796447140284.jpg",
        "town/bldg_courtyard_house.png": "b1_bldg_courtyard_house_1796447174921.jpg",
        "town/bldg_apartment_stucco.png": "b1_bldg_apartment_stucco_1796447241547.jpg",
        "town/bldg_apartment_brick.png": "b1_bldg_apartment_brick_1796447274543.jpg",
        "town/prop_willow_tree.png": "b1_prop_willow_tree_1796447328574.jpg",
        "town/prop_osmanthus_tree.png": "b1_prop_osmanthus_tree_1796447358971.jpg",
        "town/prop_stone_bridge.png": "b1_prop_stone_bridge_1796447394446.jpg",
        "town/prop_stall_blanket.png": "b1_prop_stall_blanket_1796447429498.jpg",
        "town/prop_street_lamp.png": "b1_prop_street_lamp_1796447459434.jpg",
        "town/prop_utility_pole.png": "b1_prop_utility_pole_1796447486613.jpg",
        "town/prop_ceramic_jar.png": "b1_prop_ceramic_jar_1796447623986.jpg",
        "yard/yard_chen_cottage.png": "b1_yard_chen_cottage_1796447872547.jpg",
        "yard/yard_tool_shed.png": "b1_yard_tool_shed_1796447906847.jpg",
        "yard/yard_bamboo_fence_v.png": "b1_yard_bamboo_fence_v_1796447976862.jpg",
        "mountain/mtn_ginkgo_tree.png": "b1_mtn_ginkgo_tree_1796448010498.jpg",
        "mountain/mtn_maple_tree.png": "b1_mtn_maple_tree_1796448040595.jpg",
        "mountain/mtn_bamboo_clump.png": "b1_mtn_bamboo_clump_1796448071217.jpg",
        "mountain/mtn_timber_bridge.png": "b1_mtn_timber_bridge_1796448102718.jpg",
        "maps/tiles/tile_autumn_grass.png": "b1_tile_autumn_grass_1796446381990.jpg",
        "maps/tiles/tile_hearth_brick.png": "b1_tile_hearth_brick_1796446406469.jpg",
        "maps/tiles/tile_mountain_trail.png": "b1_tile_mountain_trail_1796446430353.jpg",
        "maps/tiles/tile_wood_floor.png": "b1_tile_wood_floor_1796446454812.jpg",
        "maps/tiles/tile_yard_earth.png": "b1_tile_yard_earth_1796446477905.jpg",
        "town/tiles/tile_canal_water.png": "b1_tile_canal_water_1796446509061.jpg",
        "town/tiles/tile_outer_paver.png": "b1_tile_outer_paver_1796446533293.jpg",
        "town/tiles/tile_worn_asphalt.png": "b1_tile_worn_asphalt_1796446572444.jpg",
        "town/tiles/tile_organic_meadow.png": "b1_tile_organic_meadow_1796446597951.jpg",
        "town/tiles/tile_redbrick_paver.png": "b1_tile_redbrick_paver_1796446621840.jpg",
        "town/tiles/tile_canal_wall.png": "b1_tile_canal_wall_1796446650948.jpg",
        "town/tiles/tile_stone_curb.png": "b1_tile_stone_curb_1796446760233.jpg",
        "maps/map_house_interior.png": "b1_map_house_interior_1796448684247.jpg",
        "maps/map_home_yard.png": "b1_map_home_yard_1796448714181.jpg",
        "maps/map_mountain.png": "b1_map_mountain_1796448757516.jpg",
    }
    for rel, fname in direct_single.items():
        p = os.path.join(BRAIN_DIR, fname)
        if os.path.isfile(p):
            mapping[rel] = {"path": p, "label": fname, "cols": 1, "rows": 1, "row": 0, "col": 0}

    # B1 sliced grids (Props, House, Yard, Mountain, Farm, Items)
    b1_grids = [
        ("town/prop_newsstand.png", "b1_prop_sheet_a_1796447525687.jpg", 2, 2, 0, 0),
        ("town/prop_notice_board.png", "b1_prop_sheet_a_1796447525687.jpg", 2, 2, 0, 1),
        ("town/prop_phone_booth.png", "b1_prop_sheet_a_1796447525687.jpg", 2, 2, 1, 0),
        ("town/prop_wooden_bench.png", "b1_prop_sheet_a_1796447525687.jpg", 2, 2, 1, 1),
        ("town/prop_bamboo_drying_rack.png", "b1_prop_sheet_b_1796447554637.jpg", 2, 2, 0, 0),
        ("town/prop_cargo_crates.png", "b1_prop_sheet_b_1796447554637.jpg", 2, 2, 0, 1),
        ("town/prop_flower_planter.png", "b1_prop_sheet_b_1796447554637.jpg", 2, 2, 1, 0),
        ("town/prop_trash_bin.png", "b1_prop_sheet_b_1796447554637.jpg", 2, 2, 1, 1),
        ("town/prop_water_pump.png", "b1_prop_sheet_c_1796447587968.jpg", 2, 2, 0, 0),
        ("town/prop_fire_hydrant.png", "b1_prop_sheet_c_1796447587968.jpg", 2, 2, 0, 1),
        ("town/prop_stone_bollard.png", "b1_prop_sheet_c_1796447587968.jpg", 2, 2, 1, 0),
        ("town/prop_stone_lantern.png", "b1_prop_sheet_c_1796447587968.jpg", 2, 2, 1, 1),
        ("house/furn_baxian_table.png", "b1_house_sheet_1796447835434.jpg", 2, 2, 0, 0),
        ("house/furn_study_desk.png", "b1_house_sheet_1796447835434.jpg", 2, 2, 0, 1),
        ("house/furn_wardrobe.png", "b1_house_sheet_1796447835434.jpg", 2, 2, 1, 0),
        ("house/furn_wood_screen.png", "b1_house_sheet_1796447835434.jpg", 2, 2, 1, 1),
        ("yard/yard_laundry_rack.png", "b1_yard_sheet_1796447941847.jpg", 2, 2, 0, 0),
        ("yard/yard_firewood_stack.png", "b1_yard_sheet_1796447941847.jpg", 2, 2, 0, 1),
        ("yard/yard_water_vat.png", "b1_yard_sheet_1796447941847.jpg", 2, 2, 1, 0),
        ("yard/yard_bamboo_fence_h.png", "b1_yard_sheet_1796447941847.jpg", 2, 2, 1, 1),
        ("mountain/mtn_chestnut_full.png", "b1_mtn_sheet_1796448141299.jpg", 2, 2, 0, 0),
        ("mountain/mtn_chestnut_empty.png", "b1_mtn_sheet_1796448141299.jpg", 2, 2, 0, 1),
        ("mountain/mtn_moss_boulder.png", "b1_mtn_sheet_1796448141299.jpg", 2, 2, 1, 0),
        ("mountain/mtn_trail_sign.png", "b1_mtn_sheet_1796448141299.jpg", 2, 2, 1, 1),
        ("farm/soil_tilled.png", "b1_farm_soils_stages_1_1796448230076.jpg", 2, 2, 0, 0),
        ("farm/soil_wet.png", "b1_farm_soils_stages_1_1796448230076.jpg", 2, 2, 0, 1),
        ("farm/crop_seeds.png", "b1_farm_soils_stages_1_1796448230076.jpg", 2, 2, 1, 0),
        ("farm/crop_sprout.png", "b1_farm_soils_stages_1_1796448230076.jpg", 2, 2, 1, 1),
        ("farm/crop_growing.png", "b1_farm_soils_stages_2_1796448344895.jpg", 2, 1, 0, 0),
        ("farm/chestnut_bush.png", "b1_farm_soils_stages_2_1796448344895.jpg", 2, 1, 0, 1),
        ("farm/crop_mature_apple.png", "b1_crop_sheet_1_1796448378536.jpg", 2, 2, 0, 0),
        ("farm/crop_mature_banana.png", "b1_crop_sheet_1_1796448378536.jpg", 2, 2, 0, 1),
        ("farm/crop_mature_cabbage.png", "b1_crop_sheet_1_1796448378536.jpg", 2, 2, 1, 0),
        ("farm/crop_mature_cucumber.png", "b1_crop_sheet_1_1796448378536.jpg", 2, 2, 1, 1),
        ("farm/crop_mature_grape.png", "b1_crop_sheet_2_1796448413063.jpg", 2, 2, 0, 0),
        ("farm/crop_mature_loquat.png", "b1_crop_sheet_2_1796448413063.jpg", 2, 2, 0, 1),
        ("farm/crop_mature_orange.png", "b1_crop_sheet_2_1796448413063.jpg", 2, 2, 1, 0),
        ("farm/crop_mature_peach.png", "b1_crop_sheet_2_1796448413063.jpg", 2, 2, 1, 1),
        ("farm/crop_mature_pear.png", "b1_crop_sheet_3_1796448450089.jpg", 2, 2, 0, 0),
        ("farm/crop_mature_persimmon.png", "b1_crop_sheet_3_1796448450089.jpg", 2, 2, 0, 1),
        ("farm/crop_mature_plum.png", "b1_crop_sheet_3_1796448450089.jpg", 2, 2, 1, 0),
        ("farm/crop_mature_potato.png", "b1_crop_sheet_3_1796448450089.jpg", 2, 2, 1, 1),
        ("farm/crop_mature_tomato.png", "b1_crop_sheet_4_1796448485175.jpg", 3, 1, 0, 0),
        ("farm/crop_mature_veg.png", "b1_crop_sheet_4_1796448485175.jpg", 3, 1, 0, 1),
        ("farm/crop_mature_watermelon.png", "b1_crop_sheet_4_1796448485175.jpg", 3, 1, 0, 2),
        ("items/hoe.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 0, 0),
        ("items/sickle.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 0, 1),
        ("items/watering_can.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 0, 2),
        ("items/fertilizer.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 1, 0),
        ("items/breakfast_bun.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 1, 1),
        ("items/cassette_tape.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 1, 2),
        ("items/study_book.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 2, 0),
        ("items/chestnut.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 2, 1),
        ("items/apple.png", "b1_item_sheet_1_1796448517389.jpg", 3, 3, 2, 2),
        ("items/banana.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 0, 0),
        ("items/cabbage.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 0, 1),
        ("items/cucumber.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 0, 2),
        ("items/grape.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 1, 0),
        ("items/loquat.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 1, 1),
        ("items/orange.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 1, 2),
        ("items/peach.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 2, 0),
        ("items/pear.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 2, 1),
        ("items/persimmon.png", "b1_item_sheet_2_1796448556328.jpg", 3, 3, 2, 2),
        ("items/plum.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 0, 0),
        ("items/potato.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 0, 1),
        ("items/tomato.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 0, 2),
        ("items/watermelon.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 1, 0),
        ("items/apple_seed.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 1, 1),
        ("items/banana_seed.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 1, 2),
        ("items/cabbage_seed.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 2, 0),
        ("items/cucumber_seed.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 2, 1),
        ("items/grape_seed.png", "b1_item_sheet_3_1796448603484.jpg", 3, 3, 2, 2),
        ("items/loquat_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 0, 0),
        ("items/orange_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 0, 1),
        ("items/peach_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 0, 2),
        ("items/pear_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 1, 0),
        ("items/persimmon_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 1, 1),
        ("items/plum_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 1, 2),
        ("items/potato_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 2, 0),
        ("items/tomato_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 2, 1),
        ("items/watermelon_seed.png", "b1_item_sheet_4_1796448640611.jpg", 3, 3, 2, 2),
        ("items/slingshot.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 0, 0),
        ("items/snare_trap.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 0, 1),
        ("items/fishing_rod.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 0, 2),
        ("items/earthworm_bait.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 1, 0),
        ("items/wild_hare.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 1, 1),
        ("items/pheasant.png", "b1_earn_items_1_1796451557303.jpg", 3, 2, 1, 2),
        ("items/turtledove.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 0, 0),
        ("items/crucian_carp.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 0, 1),
        ("items/grass_carp.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 0, 2),
        ("items/river_shrimp.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 1, 0),
        ("items/brook_perch.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 1, 1),
        ("items/hairy_crab.png", "b1_earn_items_2_1796451610139.jpg", 3, 2, 1, 2),
        ("mountain/hunt_hare.png", "b1_mtn_hunt_sheet_1796451654431.jpg", 2, 2, 0, 0),
        ("mountain/hunt_pheasant.png", "b1_mtn_hunt_sheet_1796451654431.jpg", 2, 2, 0, 1),
        ("mountain/hunt_turtledove.png", "b1_mtn_hunt_sheet_1796451654431.jpg", 2, 2, 1, 0),
        ("mountain/mtn_trap_armed.png", "b1_mtn_hunt_sheet_1796451654431.jpg", 2, 2, 1, 1),
        ("brick_yard/yard_brick_stack.png", "b1_brick_yard_props_1796451724328.jpg", 2, 2, 0, 0),
        ("brick_yard/yard_mortar_pit.png", "b1_brick_yard_props_1796451724328.jpg", 2, 2, 0, 1),
        ("brick_yard/yard_scaffold_wall.png", "b1_brick_yard_props_1796451724328.jpg", 2, 2, 1, 0),
        ("brick_yard/yard_brick_pallet.png", "b1_brick_yard_props_1796451724328.jpg", 2, 2, 1, 1),
    ]
    for rel, fname, cols, rows, r, c in b1_grids:
        p = os.path.join(BRAIN_DIR, fname)
        if os.path.isfile(p):
            mapping[rel] = {"path": p, "label": fname, "cols": cols, "rows": rows, "row": r, "col": c}

    # UI crop PNGs + full sheet paths
    ui_crops = {
        "ui/panel_retro_wood.png": ("raw_slim_panel_retro_wood.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/hud_wooden_ledger.png": ("raw_slim_hud_wooden_ledger.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/hotbar_bar.png": ("raw_slim_hotbar_bar.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/btn_wood_normal.png": ("raw_slim_btn_wood_normal.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/btn_wood_green.png": ("raw_slim_btn_wood_green.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/btn_wood_red.png": ("raw_slim_btn_wood_red.png", "phase4_ui_slim_9slice_1796392636813.jpg"),
        "ui/hotbar_slot_normal.png": ("raw_hotbar_slot_normal.png", "phase4_ui_frames_3x2_1796390294378.jpg"),
        "ui/hotbar_slot_active.png": ("raw_hotbar_slot_active.png", "phase4_ui_frames_3x2_1796390294378.jpg"),
        "ui/seal_badge.png": ("raw_seal_badge.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
        "ui/world_map_hotspot_ring.png": ("raw_world_map_hotspot_ring.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
        "ui/world_map_pin_player.png": ("raw_world_map_pin_player.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
        "ui/world_map_icon_civic.png": ("raw_world_map_icon_civic.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
        "ui/world_map_icon_home.png": ("raw_world_map_icon_home.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
        "ui/world_map_icon_shop.png": ("raw_world_map_icon_shop.png", "phase4_ui_widgets_3x3_1796390404984.jpg"),
    }
    for rel, (crop_name, full_name) in ui_crops.items():
        cp = os.path.join(SCRATCH_DIR, crop_name)
        fp = os.path.join(BRAIN_DIR, full_name)
        if os.path.isfile(cp) or os.path.isfile(fp):
            mapping[rel] = {
                "path": cp if os.path.isfile(cp) else fp,
                "full_path": fp if os.path.isfile(fp) else cp,
                "label": full_name,
                "cols": 1,
                "rows": 1,
                "row": 0,
                "col": 0,
            }

    # Player style reference
    if os.path.isfile(STYLE_REF_PATH):
        for p_rel in ["player/player_walk_sheet.png", "player/player_run_6f_sheet.png", "player/player_run_sheet.png", "player/player_sit_sheet.png", "player/player_till_sheet.png", "player/player_water_sheet.png", "player/player_harvest_sheet.png"]:
            mapping[p_rel] = {"path": STYLE_REF_PATH, "label": "ref_v3_master_3view.png", "cols": 1, "rows": 1, "row": 0, "col": 0}

    _SOURCE_MAP_CACHE = mapping
    return mapping


def _load_review_state() -> dict[str, dict]:
    if not os.path.isfile(REVIEW_STATE_PATH):
        return {}
    try:
        data = json.loads(open(REVIEW_STATE_PATH, "r", encoding="utf-8").read())
        return data.get("reviews", data) if isinstance(data, dict) else {}
    except Exception:
        return {}


def _write_review_state_and_report(reviews: dict[str, dict], assets: list[dict]) -> dict[str, int]:
    os.makedirs(SCRATCH_DIR, exist_ok=True)
    tmp_state = REVIEW_STATE_PATH + ".tmp"
    with open(tmp_state, "w", encoding="utf-8") as f:
        json.dump({"updated_at": datetime.datetime.now().isoformat(timespec="seconds"), "reviews": reviews}, f, ensure_ascii=False, indent=2)
    os.replace(tmp_state, REVIEW_STATE_PATH)

    by_id = {a["id"]: a for a in assets}
    counts = {"total": len(assets), "pass": 0, "fail": 0, "pending": 0}
    grouped_fails: dict[str, list[tuple[dict, dict]]] = {}
    for a in assets:
        rv = reviews.get(a["id"], {})
        st = rv.get("status", "pending")
        if st == "pass":
            counts["pass"] += 1
        elif st == "fail":
            counts["fail"] += 1
            grouped_fails.setdefault(a["category_label"], []).append((a, rv))
        else:
            counts["pending"] += 1

    lines = [
        "# 双桥 1998 — 不合格美术素材审阅清单",
        f"- 更新时间：{datetime.datetime.now().strftime('%Y-%m-%d %H:%M:%S')}",
        f"- 审阅统计：共 {counts['total']} 项 | 合格 {counts['pass']} | 不合格 {counts['fail']} | 待审 {counts['pending']}",
        "",
    ]
    if not grouped_fails:
        lines.append("当前暂无标记为“不合格”的素材。")
    else:
        for cat_lbl, rows in grouped_fails.items():
            lines.append(f"## {cat_lbl} ({len(rows)})")
            for asset, rv in rows:
                tags = ", ".join(rv.get("tags") or [])
                reason = (rv.get("reason") or "").strip()
                tag_str = f"[{tags}] " if tags else ""
                lines.append(f"- `{asset['id']}` ({asset['width']}×{asset['height']}, 实机 {asset['scale_info']['world_w']}×{asset['scale_info']['world_h']}): {tag_str}{reason or '未填写具体文字意见'}")
            lines.append("")
    md_text = "\n".join(lines)
    tmp_rep = REVIEW_REPORT_PATH + ".tmp"
    with open(tmp_rep, "w", encoding="utf-8") as f:
        f.write(md_text)
    os.replace(tmp_rep, REVIEW_REPORT_PATH)
    return counts


def build_review_catalog() -> dict:
    src_map = _build_source_mapping()
    assets: list[dict] = []
    for dp, _, fns in os.walk(ASSETS_DIR):
        for fn in sorted(fns):
            if not fn.lower().endswith(".png"):
                continue
            abs_p = os.path.join(dp, fn)
            rel_p = os.path.relpath(abs_p, ASSETS_DIR).replace("\\", "/")
            cat = _categorize_asset(rel_p)
            meta = _inspect_png_cached(abs_p)
            scale = _compute_scale_info(rel_p, cat, meta["width"], meta["height"])
            raw_info = src_map.get(rel_p)
            assets.append({
                "id": rel_p,
                "name": fn,
                "category": cat,
                "category_label": REVIEW_CAT_LABELS.get(cat, cat),
                "display_label": LABELS.get(fn, rel_p),
                "width": meta["width"],
                "height": meta["height"],
                "colors": meta["colors"],
                "semi_alpha": meta["semi_alpha"],
                "has_alpha": meta["has_alpha"],
                "is_sheet": meta["is_sheet"],
                "cols": meta["cols"],
                "rows": meta["rows"],
                "subset_limit": meta.get("subset_limit", 32),
                "out_of_master_count": meta.get("out_of_master_count", 0),
                "unregistered_count": meta.get("unregistered_count", 0),
                "palette_compliant": meta.get("palette_compliant", True),
                "scale_info": scale,
                "orig_git_available": _git_orig_exists(rel_p),
                "ai_raw_info": {
                    "available": raw_info is not None,
                    "label": raw_info["label"] if raw_info else "",
                    "has_full": bool(raw_info and (raw_info.get("cols", 1) > 1 or raw_info.get("rows", 1) > 1 or "full_path" in raw_info)),
                },
            })
    order_idx = {c: i for i, c in enumerate(REVIEW_CAT_ORDER)}
    assets.sort(key=lambda a: (order_idx.get(a["category"], 99), a["id"]))
    reviews = _load_review_state()
    cats = [{"id": c, "label": REVIEW_CAT_LABELS[c]} for c in REVIEW_CAT_ORDER if any(a["category"] == c for a in assets)]
    return {"assets": assets, "reviews": reviews, "categories": cats, "report_path": REVIEW_REPORT_PATH}


def _png_bytes_from_file(abs_path: str, frame0: bool = False) -> bytes:
    with Image.open(abs_path) as im:
        rgba = im.convert("RGBA")
        if frame0 and rgba.width >= CELL_PX and rgba.height >= CELL_PX and rgba.width % CELL_PX == 0 and rgba.height % CELL_PX == 0:
            rgba = rgba.crop((0, 0, CELL_PX, CELL_PX))
        buf = io.BytesIO()
        rgba.save(buf, format="PNG")
        return buf.getvalue()


class SpriteEditorHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:  # noqa: A002
        return

    def _send_bytes(self, code: int, content_type: str, raw: bytes) -> None:
        self.send_response(code)
        self.send_header("Content-Type", content_type)
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def _send_json(self, code: int, payload: dict) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self._send_bytes(code, "application/json; charset=utf-8", raw)

    def _send_html(self, path: str) -> None:
        with open(path, "rb") as f:
            self._send_bytes(HTTPStatus.OK, "text/html; charset=utf-8", f.read())

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        qs = urllib.parse.parse_qs(parsed.query)
        if parsed.path in ("/", "/index.html"):
            if not os.path.isfile(HTML_PATH):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "HTML UI not found"})
                return
            self._send_html(HTML_PATH)
            return

        if parsed.path == "/api/sheets":
            cat = build_sheet_catalog()
            items = [{k: v for k, v in meta.items() if k != "abs_path"} for meta in cat.values()]
            self._send_json(HTTPStatus.OK, {"sheets": items})
            return

        if parsed.path == "/api/palette/master":
            self._send_json(HTTPStatus.OK, load_master_palette_config(profile_id=_ACTIVE_PROFILE_ID))
            return

        if parsed.path == "/api/sheet":
            sid = (qs.get("id") or [""])[0]
            cat = build_sheet_catalog()
            if sid not in cat:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Unknown sheet id: {sid}"})
                return
            meta = cat[sid]
            with Image.open(meta["abs_path"]) as im:
                rgba = im.convert("RGBA")
                art_w = meta["cols"] * ART_SIZE
                art_h = meta["rows"] * ART_SIZE
                art_img = rgba.resize((art_w, art_h), Image.Resampling.NEAREST)
            payload = {
                "sheet": {k: v for k, v in meta.items() if k != "abs_path"},
                "profile_id": _PROFILE["id"],
                "art_png_b64": _img_to_b64_png(art_img),
                "palette": _extract_palette(art_img, max_colors=32),
                "master_palette": load_master_palette_config(profile_id=_ACTIVE_PROFILE_ID),
                "palette_audit": audit_palette_compliance(art_img, rel_path=meta["abs_path"], profile_id=_ACTIVE_PROFILE_ID),
                "yard_bg_b64": _get_yard_bg_b64(),
            }
            self._send_json(HTTPStatus.OK, payload)
            return

        if parsed.path == "/api/review/catalog":
            self._send_json(HTTPStatus.OK, build_review_catalog())
            return

        if parsed.path == "/api/review/export":
            cat = build_review_catalog()
            counts = _write_review_state_and_report(cat["reviews"], cat["assets"])
            md = open(REVIEW_REPORT_PATH, "r", encoding="utf-8").read() if os.path.isfile(REVIEW_REPORT_PATH) else ""
            self._send_json(HTTPStatus.OK, {"markdown": md, "counts": counts, "report_path": REVIEW_REPORT_PATH})
            return

        if parsed.path == "/api/review/img/player_ref":
            p = os.path.join(PLAYER_DIR, "player_walk_sheet.png")
            self._send_bytes(HTTPStatus.OK, "image/png", _png_bytes_from_file(p, frame0=True))
            return

        if parsed.path == "/api/review/img/style_ref":
            if not os.path.isfile(STYLE_REF_PATH):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": "Style ref missing"})
                return
            self._send_bytes(HTTPStatus.OK, "image/png", _png_bytes_from_file(STYLE_REF_PATH, frame0=False))
            return

        if parsed.path == "/api/review/img/current":
            rel = (qs.get("id") or [""])[0].strip("/")
            frame0 = (qs.get("frame0") or ["0"])[0] == "1"
            abs_p = os.path.normpath(os.path.join(ASSETS_DIR, rel))
            if not abs_p.startswith(ASSETS_DIR + os.sep) or not os.path.isfile(abs_p):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Unknown asset id: {rel}"})
                return
            self._send_bytes(HTTPStatus.OK, "image/png", _png_bytes_from_file(abs_p, frame0=frame0))
            return

        if parsed.path == "/api/review/img/orig_git":
            rel = (qs.get("id") or [""])[0].strip("/")
            frame0 = (qs.get("frame0") or ["0"])[0] == "1"
            raw = _git_orig_bytes(rel)
            if raw is None:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"No origin/main baseline for: {rel}"})
                return
            if frame0:
                with Image.open(io.BytesIO(raw)) as im:
                    rgba = im.convert("RGBA")
                    if rgba.width >= CELL_PX and rgba.height >= CELL_PX and rgba.width % CELL_PX == 0:
                        rgba = rgba.crop((0, 0, CELL_PX, CELL_PX))
                    buf = io.BytesIO()
                    rgba.save(buf, format="PNG")
                    raw = buf.getvalue()
            self._send_bytes(HTTPStatus.OK, "image/png", raw)
            return

        if parsed.path == "/api/review/img/ai_raw":
            rel = (qs.get("id") or [""])[0].strip("/")
            mode = (qs.get("mode") or ["crop"])[0]
            src_map = _build_source_mapping()
            info = src_map.get(rel)
            if info is None:
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"No AI raw mapping for: {rel}"})
                return
            img_path = info.get("full_path", info["path"]) if mode == "full" else info["path"]
            if not os.path.isfile(img_path):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Missing raw file: {img_path}"})
                return
            with Image.open(img_path) as im:
                rgb = im.convert("RGB")
                cols = int(info.get("cols", 1))
                rows = int(info.get("rows", 1))
                if mode != "full" and (cols > 1 or rows > 1):
                    cw = rgb.width // cols
                    ch = rgb.height // rows
                    r = int(info.get("row", 0))
                    c = int(info.get("col", 0))
                    rgb = rgb.crop((c * cw, r * ch, (c + 1) * cw, (r + 1) * ch))
                buf = io.BytesIO()
                rgb.save(buf, format="PNG")
                self._send_bytes(HTTPStatus.OK, "image/png", buf.getvalue())
            return

        if parsed.path == "/api/ab/catalog":
            metrics_path = os.path.join(AB_DIR, "ab_metrics.json")
            metrics_map: dict[str, dict] = {}
            if os.path.isfile(metrics_path):
                try:
                    raw_m = json.loads(open(metrics_path, "r", encoding="utf-8").read())
                    if isinstance(raw_m, list):
                        for entry in raw_m:
                            if isinstance(entry, dict) and entry.get("id"):
                                metrics_map[str(entry["id"])] = entry
                except Exception:
                    pass
            items = []
            for pid, cfg in AB_ASSETS.items():
                items.append({
                    "id": pid,
                    "label": cfg["label"],
                    "group_a": cfg["group_a"],
                    "metrics": metrics_map.get(pid, {}),
                })
            self._send_json(HTTPStatus.OK, {"items": items})
            return

        if parsed.path == "/api/ab/img":
            pid = (qs.get("id") or [""])[0].strip("/")
            variant = (qs.get("variant") or [""])[0].strip("/")
            cfg = AB_ASSETS.get(pid)
            if cfg is None or variant not in ("raw", "a", "b1_fit", "b1_native", "b2", "c"):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Unknown A/B asset or variant: {pid}/{variant}"})
                return
            variant_paths = {
                "raw": os.path.join(AB_DIR, f"{pid}_raw_crop.png"),
                "a": os.path.join(AB_DIR, f"{pid}_a_final.png") if cfg.get("a_in_ab_dir") else os.path.join(ASSETS_DIR, cfg["group_a"]),
                "b1_fit": os.path.join(AB_DIR, f"{pid}_b1_final.png"),
                "b1_native": os.path.join(AB_DIR, f"{pid}_b1_native.png"),
                "b2": os.path.join(AB_DIR, f"{pid}_b2_final.png"),
                "c": os.path.join(AB_DIR, f"{pid}_c_final.png"),
            }
            img_path = variant_paths[variant]
            if not os.path.isfile(img_path):
                self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Missing image: {img_path}"})
                return
            with open(img_path, "rb") as f:
                self._send_bytes(HTTPStatus.OK, "image/png", f.read())
            return

        self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
        if parsed.path == "/api/review/save":
            length = int(self.headers.get("Content-Length", "0"))
            if length <= 0 or length > 2 * 1024 * 1024:
                self._send_json(HTTPStatus.BAD_REQUEST, {"error": "Invalid request body size"})
                return
            try:
                body = json.loads(self.rfile.read(length).decode("utf-8"))
            except Exception as exc:
                self._send_json(HTTPStatus.BAD_REQUEST, {"error": f"Bad JSON: {exc}"})
                return
            aid = str(body.get("id", "")).strip("/")
            status = str(body.get("status", "pending"))
            if status not in ("pending", "pass", "fail"):
                status = "pending"
            tags = [str(t) for t in (body.get("tags") or []) if str(t).strip()]
            reason = str(body.get("reason", ""))
            cat = build_review_catalog()
            reviews = cat["reviews"]
            if status == "pending" and not tags and not reason.strip():
                reviews.pop(aid, None)
            else:
                reviews[aid] = {
                    "status": status,
                    "tags": tags,
                    "reason": reason,
                    "updated_at": datetime.datetime.now().isoformat(timespec="seconds"),
                }
            counts = _write_review_state_and_report(reviews, cat["assets"])
            self._send_json(HTTPStatus.OK, {"ok": True, "entry": reviews.get(aid, {"status": "pending", "tags": [], "reason": ""}), "counts": counts})
            return

        if parsed.path != "/api/save":
            self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})
            return

        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0 or length > 20 * 1024 * 1024:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": "Invalid request body size"})
            return

        try:
            body = json.loads(self.rfile.read(length).decode("utf-8"))
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": f"Bad JSON: {exc}"})
            return

        sid = str(body.get("id", ""))
        b64 = str(body.get("art_png_b64", ""))
        if b64.startswith("data:image/png;base64,"):
            b64 = b64.split(",", 1)[1]

        cat = build_sheet_catalog()
        if sid not in cat:
            self._send_json(HTTPStatus.NOT_FOUND, {"error": f"Unknown sheet id: {sid}"})
            return
        meta = cat[sid]

        try:
            raw_png = base64.b64decode(b64)
            art_img = Image.open(io.BytesIO(raw_png)).convert("RGBA")
        except Exception as exc:
            self._send_json(HTTPStatus.BAD_REQUEST, {"error": f"Invalid PNG payload: {exc}"})
            return

        exp_w = meta["cols"] * ART_SIZE
        exp_h = meta["rows"] * ART_SIZE
        if art_img.size != (exp_w, exp_h):
            self._send_json(
                HTTPStatus.BAD_REQUEST,
                {"error": f"Expected art PNG size {(exp_w, exp_h)}, got {art_img.size}"},
            )
            return

        # 1. Timestamped backup outside repository
        os.makedirs(BACKUP_DIR, exist_ok=True)
        stamp = datetime.datetime.now().strftime("%Y%m%d_%H%M%S")
        backup_name = f"{stamp}_{meta['filename']}"
        backup_path = os.path.join(BACKUP_DIR, backup_name)
        with open(meta["abs_path"], "rb") as src_f, open(backup_path, "wb") as dst_f:
            dst_f.write(src_f.read())

        # 2. Upscale 4x NEAREST back to full game PNG and write atomically
        out_w = meta["cols"] * CELL_PX
        out_h = meta["rows"] * CELL_PX
        upscaled = art_img.resize((out_w, out_h), Image.Resampling.NEAREST)
        tmp_path = meta["abs_path"] + ".tmp.png"
        upscaled.save(tmp_path)
        os.replace(tmp_path, meta["abs_path"])

        synced_files: list[str] = []
        if sid == "player_run_6f_sheet.png":
            synced_files.append(_sync_run_4f_from_6f(art_img))

        resp: dict = {
            "ok": True,
            "saved_path": meta["rel_path"],
            "saved_size": [out_w, out_h],
            "backup_path": backup_path,
            "synced_files": synced_files,
        }

        if sid == "player_sit_sheet.png":
            col0 = np.array(upscaled.crop((0, 0, CELL_PX, CELL_PX)), dtype=np.uint8)
            ys = np.where(col0[:, :, 3] > 20)[0]
            span = int(ys.max() - ys.min()) if len(ys) else 0
            resp["sit_height_px"] = span
            if span < SIT_MIN_SPAN_PX:
                resp["warning"] = f"注意：Sit 首帧像素高度 {span}px < {SIT_MIN_SPAN_PX}px，可能导致布局测试警告。"

        self._send_json(HTTPStatus.OK, resp)


def main() -> None:
    parser = argparse.ArgumentParser(description="Shuangqiao 1998 Local Pixel Sprite Editor")
    parser.add_argument("--profile", default=None, help="Pixel profile id in data/pixel_profiles/ (default: active.json)")
    parser.add_argument("--port", type=int, default=8766)
    parser.add_argument("--no-open", action="store_true")
    args = parser.parse_args()
    apply_profile(args.profile)

    ThreadingHTTPServer.allow_reuse_address = True
    server = None
    bound_port = args.port
    for cand in range(args.port, args.port + 10):
        try:
            server = ThreadingHTTPServer(("127.0.0.1", cand), SpriteEditorHandler)
            bound_port = cand
            break
        except OSError:
            continue
    if server is None:
        raise OSError(f"No free port found in range {args.port}..{args.port + 9}")

    url = f"http://127.0.0.1:{bound_port}/"
    print(f"Shuangqiao Pixel Sprite Editor running at {url} (Ctrl+C to stop)")
    sys.stdout.flush()
    if not args.no_open:
        webbrowser.open(url)
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        print("\nStopped.")
        server.server_close()


if __name__ == "__main__":
    main()
