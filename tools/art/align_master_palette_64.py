#!/usr/bin/env python3
"""
Shuangqiao 1998 — 64-Color Master Palette Migration, Preview & Compliance Audit Tool.

Modes:
  --preview  Quantizes non-player assets in-memory and writes 5 Before/After contact sheets
             to scratch/palette64_preview/ without touching assets/sprites_2d/.
  --apply    Backs up originals to scratch/backup_pre_palette64/ and snaps non-player assets
             onto the 64-color master palette (+ registered <=6 exceptions) cleanly on their
             native block grid (`player/*.png` remain 100% protected & untouched).
  --audit    Verifies ALL PNGs under assets/sprites_2d/ against exact 4x/2x block grids,
             semi_alpha==0, outer_pale==0, subset caps (<=12 / <=24 / <=32), master-64 +
             registered exception budget (0 unregistered, <=6), and cloth/paver texture stddev.
"""

from __future__ import annotations

import argparse
import glob
import os
import shutil
import sys
from collections import defaultdict

import numpy as np
from PIL import Image, ImageDraw, ImageFont

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)
SPRITES_ROOT = os.path.join(ROOT_DIR, "assets", "sprites_2d")

for p in (TOOLS_DIR, ART_DIR):
    if p not in sys.path:
        sys.path.insert(0, p)

from master_palette_64 import (  # noqa: E402
    WALKABLE_GROUND_TILES,
    audit_palette_compliance,
    get_allowed_palette_for_asset,
    get_subset_limit,
    is_outlined_asset,
    normalize_rel_path,
)
from pixel_profile import (  # noqa: E402
    audit_asset_file,
    load_profile,
)
from perfect_pixel import (  # noqa: E402
    _srgb_to_lab,
    count_missing_outline_gaps,
    seal_missing_outline,
    seal_missing_outline_sheet,
    snap_to_master_subset,
)
from pixel_common import count_outer_pale_pixels, detect_exact_block_scale  # noqa: E402

DEFAULT_SCRATCH_DIR = (
    "/Users/zhangcong/.gemini/antigravity/brain/"
    "cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch"
)
PREVIEW_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "palette64_preview")
BACKUP_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "backup_pre_palette64")
OUTLINE_BACKUP_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "backup_pre_outline_seal")
OUTLINE_PREVIEW_PATH = os.path.join(DEFAULT_SCRATCH_DIR, "outline_seal_preview.png")
OBJ_OUTLINE_PREVIEW_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "object_outline_preview")
OBJ_OUTLINE_BACKUP_DIR = os.path.join(DEFAULT_SCRATCH_DIR, "backup_pre_object_outline_seal")

DIRS_4X = {"player", "npcs"}
DIRS_2X = {"maps/tiles", "town/tiles", "farm", "yard", "house", "mountain", "brick_yard", "town"}
VARIANCE_CHECK_FILES = {
    "ui/blanket_grid_cloth.png": 0.015,
    "town/prop_stall_blanket.png": 0.015,
    "town/tiles/tile_outer_paver.png": 0.010,
}


def _expected_block(rel_path: str) -> int | None:
    parts = rel_path.split("/")
    top = parts[0]
    sub2 = "/".join(parts[:2]) if len(parts) >= 2 else top
    if top in DIRS_4X:
        return 4
    if sub2 in DIRS_2X or top in DIRS_2X:
        return 2
    return None


def _all_sprite_paths() -> list[tuple[str, str]]:
    files = sorted(glob.glob(os.path.join(SPRITES_ROOT, "**", "*.png"), recursive=True))
    return [(normalize_rel_path(fp), fp) for fp in files]


def _compute_mean_de(orig_rgba: Image.Image, new_rgba: Image.Image) -> float:
    a0 = np.array(orig_rgba.convert("RGBA"), dtype=np.uint8)
    a1 = np.array(new_rgba.convert("RGBA"), dtype=np.uint8)
    fg = (a0[:, :, 3] == 255) & (a1[:, :, 3] == 255)
    if not np.any(fg):
        return 0.0
    l0 = _srgb_to_lab(a0[:, :, :3][fg])
    l1 = _srgb_to_lab(a1[:, :, :3][fg])
    return float(np.mean(np.linalg.norm(l0 - l1, axis=1)))


def _compute_luma_stddev(img: Image.Image) -> float:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] == 255
    if not np.any(fg):
        return 0.0
    rgb = arr[:, :, :3][fg].astype(np.float32) / 255.0
    luma = 0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]
    return float(np.std(luma))


def _quantize_asset_in_memory(abs_path: str, rel_path: str) -> tuple[Image.Image, dict]:
    with Image.open(abs_path) as im:
        orig = im.convert("RGBA")
    w, h = orig.size
    block = detect_exact_block_scale(orig)
    art_w = max(1, w // block)
    art_h = max(1, h // block)
    art = orig.resize((art_w, art_h), Image.Resampling.NEAREST) if block > 1 else orig.copy()

    arr_orig = np.array(orig, dtype=np.uint8)
    orig_fg = arr_orig[:, :, 3] == 255
    orig_colors = int(len(np.unique(arr_orig[:, :, :3][orig_fg], axis=0))) if np.any(orig_fg) else 0
    has_alpha = bool((arr_orig[:, :, 3] < 255).any())

    limit = get_subset_limit(rel_path)
    allowed = get_allowed_palette_for_asset(rel_path)
    face_weight = rel_path.startswith(("npcs/", "portraits/"))

    snapped_art, used_hex = snap_to_master_subset(
        art,
        max_colors=limit,
        allowed_palette=allowed,
        protect_outer_pale=has_alpha,
        face_weight=face_weight,
    )
    out = snapped_art.resize((w, h), Image.Resampling.NEAREST) if block > 1 else snapped_art
    mean_de = _compute_mean_de(orig, out)
    outer_pale = count_outer_pale_pixels(out) if has_alpha else 0
    return out, {
        "rel_path": rel_path,
        "block": block,
        "orig_colors": orig_colors,
        "new_colors": len(used_hex),
        "limit": limit,
        "mean_de": mean_de,
        "outer_pale": outer_pale,
        "luma_stddev": _compute_luma_stddev(out),
    }


def _thumb_for_preview(img: Image.Image, rel_path: str, box: int = 128) -> Image.Image:
    im = img.convert("RGBA")
    if rel_path.startswith("npcs/") and im.width >= 256 and im.height >= 256:
        im = im.crop((0, 0, 256, 256))
    w, h = im.size
    if w <= box and h <= box:
        scale = min(box // max(1, w), box // max(1, h))
        scale = max(1, scale)
        nw, nh = w * scale, h * scale
        resized = im.resize((nw, nh), Image.Resampling.NEAREST)
    else:
        sc = min(box / float(w), box / float(h))
        nw, nh = max(8, int(round(w * sc))), max(8, int(round(h * sc)))
        resized = im.resize((nw, nh), Image.Resampling.NEAREST)
    tile = Image.new("RGBA", (box, box), (34, 38, 46, 255))
    # Checker behind transparent regions for crisp silhouette check
    td = ImageDraw.Draw(tile)
    for yy in range(0, box, 16):
        for xx in range(0, box, 16):
            if (xx // 16 + yy // 16) % 2 == 1:
                td.rectangle([xx, yy, xx + 15, yy + 15], fill=(44, 48, 58, 255))
    tile.paste(resized, ((box - nw) // 2, (box - nh) // 2), resized)
    return tile


def _render_preview_sheet(title: str, rows: list[tuple[str, Image.Image, Image.Image, dict]], out_path: str) -> None:
    box = 128
    pair_w = box * 2 + 12
    cols = 2 if len(rows) > 6 else 1
    n_rows = (len(rows) + cols - 1) // cols
    cell_w = pair_w + 36
    cell_h = box + 34
    head_h = 34
    pad = 14
    sheet = Image.new("RGB", (pad * 2 + cols * cell_w, head_h + pad + n_rows * cell_h), (20, 22, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((pad, 10), f"{title}  (LEFT: Original -> RIGHT: 64-Color Master Subset)", fill=(242, 236, 228), font=font)

    for idx, (rel, orig_im, new_im, stats) in enumerate(rows):
        cx = pad + (idx % cols) * cell_w
        cy = head_h + pad + (idx // cols) * cell_h
        t_orig = _thumb_for_preview(orig_im, rel, box=box).convert("RGB")
        t_new = _thumb_for_preview(new_im, rel, box=box).convert("RGB")
        sheet.paste(t_orig, (cx, cy))
        sheet.paste(t_new, (cx + box + 8, cy))
        draw.rectangle([cx, cy, cx + box - 1, cy + box - 1], outline=(72, 78, 92))
        draw.rectangle([cx + box + 8, cy, cx + box * 2 + 7, cy + box - 1], outline=(98, 178, 128))
        lbl = f"{os.path.basename(rel)} | {stats['orig_colors']}->{stats['new_colors']}/{stats['limit']}c | dE={stats['mean_de']:.1f}"
        draw.text((cx, cy + box + 6), lbl, fill=(215, 220, 230), font=font)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    sheet.save(out_path)


def cmd_preview() -> None:
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    results_map: dict[str, tuple[Image.Image, Image.Image, dict]] = {}
    by_dir: dict[str, list[dict]] = defaultdict(list)

    for rel, fp in _all_sprite_paths():
        if rel.startswith("player/"):
            continue
        with Image.open(fp) as im:
            orig = im.convert("RGBA")
        new_im, st = _quantize_asset_in_memory(fp, rel)
        results_map[rel] = (orig, new_im, st)
        top = rel.split("/")[0]
        sub2 = "/".join(rel.split("/")[:2]) if "/" in rel else top
        key = sub2 if sub2 in ("maps/tiles", "town/tiles") else top
        by_dir[key].append(st)

    print("=== Phase 4 --preview Summary (No workspace files modified) ===")
    all_stats = []
    for d, sts in sorted(by_dir.items()):
        des = [s["mean_de"] for s in sts]
        ncs = [s["new_colors"] for s in sts]
        pales = sum(s["outer_pale"] for s in sts)
        all_stats.extend(sts)
        print(
            f"  {d:14s}: n={len(sts):2d} | mean_dE={np.mean(des):5.2f} | max_dE={np.max(des):5.2f} "
            f"| colors=[{min(ncs)}..{max(ncs)}] | outer_pale_sum={pales}"
        )

    for rel_chk, min_std in VARIANCE_CHECK_FILES.items():
        if rel_chk in results_map:
            std_v = results_map[rel_chk][2]["luma_stddev"]
            print(f"  [variance] {rel_chk}: luma_stddev={std_v:.4f} (min={min_std})")

    print("\nTop 12 highest mean_dE assets:")
    for s in sorted(all_stats, key=lambda x: x["mean_de"], reverse=True)[:12]:
        print(f"  dE={s['mean_de']:5.2f} | {s['orig_colors']:2d}->{s['new_colors']:2d}/{s['limit']:2d}c | {s['rel_path']}")

    groups = {
        "preview_01_tiles.png": (
            "Sheet 1: Ground & Canal Tiles",
            [r for r in sorted(results_map) if r.startswith(("maps/tiles/", "town/tiles/"))],
        ),
        "preview_02_buildings.png": (
            "Sheet 2: Architecture & Town Buildings",
            [
                "yard/yard_chen_cottage.png", "yard/yard_tool_shed.png",
                "town/bldg_supply_coop.png", "town/bldg_noodle_shop.png",
                "town/bldg_barber_photo.png", "town/bldg_town_gov.png",
                "town/bldg_clinic.png", "town/bldg_cinema.png",
                "town/bldg_grocery_shop.png", "town/bldg_post_office.png",
                "town/bldg_grain_depot.png", "town/bldg_hardware_shop.png",
            ],
        ),
        "preview_03_props_interiors.png": (
            "Sheet 3: Props, Nature, Interiors & UI",
            [
                "town/prop_wooden_bench.png", "town/prop_stall_blanket.png",
                "town/prop_phone_booth.png", "town/prop_newsstand.png",
                "town/prop_willow_tree.png", "town/prop_osmanthus_tree.png",
                "town/prop_mailbox.png", "house/furn_brick_hearth.png",
                "house/furn_study_desk.png", "mountain/mtn_maple_tree.png",
                "mountain/mtn_ginkgo_tree.png", "yard/yard_water_vat.png",
                "brick_yard/yard_scaffold_wall.png", "ui/blanket_grid_cloth.png",
                "ui/hud_wooden_ledger.png", "maps/map_town_market.png",
            ],
        ),
        "preview_04_items_farm.png": (
            "Sheet 4: Items, Fish, Fruits & Crops",
            [
                "items/apple.png", "items/grape.png", "items/plum.png", "items/peach.png",
                "items/orange.png", "items/persimmon.png", "items/cabbage.png", "items/study_book.png",
                "items/grass_carp.png", "items/brook_perch.png", "items/wild_hare.png", "items/pheasant.png",
                "farm/crop_mature_apple.png", "farm/crop_mature_cabbage.png",
                "farm/crop_mature_grape.png", "farm/crop_mature_banana.png",
                "farm/soil_tilled.png", "farm/soil_wet.png",
            ],
        ),
        "preview_05_npcs_portraits.png": (
            "Sheet 5: NPCs (frame0) & Dialogue Portraits",
            [
                "npcs/father_sheet.png", "npcs/daughter_sheet.png",
                "npcs/inspector_sheet.png", "npcs/foreman_sheet.png",
                "npcs/auntie_sheet.png", "npcs/office_lady_sheet.png",
                "npcs/student_sheet.png", "npcs/youth_sheet.png",
                "portraits/portrait_daughter.png", "portraits/portrait_father.png",
                "portraits/portrait_foreman.png", "portraits/portrait_inspector.png",
            ],
        ),
    }
    for fname, (title, rels) in groups.items():
        rows = [(r, *results_map[r]) for r in rels if r in results_map]
        out_p = os.path.join(PREVIEW_DIR, fname)
        _render_preview_sheet(title, rows, out_p)
        print(f"Wrote preview sheet: {out_p} ({len(rows)} items)")


def cmd_apply(filter_dirs: list[str] | None = None) -> None:
    os.makedirs(BACKUP_DIR, exist_ok=True)
    updated = 0
    for rel, fp in _all_sprite_paths():
        if rel.startswith("player/"):
            continue
        if filter_dirs:
            top = rel.split("/")[0]
            sub2 = "/".join(rel.split("/")[:2]) if "/" in rel else top
            if top not in filter_dirs and sub2 not in filter_dirs:
                continue

        bk_path = os.path.join(BACKUP_DIR, rel)
        if not os.path.isfile(bk_path):
            os.makedirs(os.path.dirname(bk_path), exist_ok=True)
            shutil.copy2(fp, bk_path)

        new_im, st = _quantize_asset_in_memory(fp, rel)
        tmp = fp + ".tmp.png"
        new_im.save(tmp)
        os.replace(tmp, fp)
        updated += 1
        if st["outer_pale"] > 0:
            raise RuntimeError(f"Unexpected outer_pale after apply on {rel}: {st}")
    print(f"Applied 64-color master palette alignment to {updated} PNGs (player/*.png untouched; backup in {BACKUP_DIR})")


def _character_sheet_paths() -> list[tuple[str, str]]:
    return [(rel, fp) for rel, fp in _all_sprite_paths() if rel.startswith(("player/", "npcs/"))]


def _seal_character_sheet_in_memory(abs_path: str) -> tuple[Image.Image, Image.Image, int, int]:
    with Image.open(abs_path) as im:
        orig_rgba = im.convert("RGBA")
    w, h = orig_rgba.size
    art_orig = orig_rgba.resize((w // 4, h // 4), Image.Resampling.NEAREST)
    before_gaps = count_missing_outline_gaps(art_orig, cell_size=(64, 64))["gap_count"]
    art_sealed = seal_missing_outline_sheet(art_orig, cell_w=64, cell_h=64)
    after_gaps = count_missing_outline_gaps(art_sealed, cell_size=(64, 64))["gap_count"]
    out_rgba = art_sealed.resize((w, h), Image.Resampling.NEAREST)
    return orig_rgba, out_rgba, before_gaps, after_gaps


def cmd_preview_outlines() -> None:
    char_paths = _character_sheet_paths()
    cached: dict[str, tuple[Image.Image, Image.Image, int, int]] = {}
    print(f"=== Outline Seal Preview ({len(char_paths)} character sheets) ===")
    for rel, fp in char_paths:
        orig_im, new_im, gb, ga = _seal_character_sheet_in_memory(fp)
        cached[rel] = (orig_im, new_im, gb, ga)
        print(f"  {rel:34s}: gaps {gb:3d} -> {ga:2d}")
        if ga != 0:
            raise RuntimeError(f"Non-zero gaps remain after seal preview on {rel}: {ga}")

    samples = [
        ("player/player_walk_sheet.png", 0, 0, "walk front (0,0)"),
        ("player/player_walk_sheet.png", 0, 2, "walk side (2,0)"),
        ("player/player_water_sheet.png", 0, 2, "water front (2,0)"),
        ("player/player_water_sheet.png", 2, 2, "water side (2,2)"),
        ("player/player_sit_sheet.png", 0, 0, "sit (0,0)"),
        ("player/player_till_sheet.png", 0, 1, "till (1,0)"),
        ("npcs/auntie_sheet.png", 0, 0, "auntie (0,0)"),
        ("npcs/daughter_sheet.png", 0, 0, "daughter (0,0)"),
        ("npcs/elder_man_sheet.png", 0, 0, "elder_man (0,0)"),
        ("npcs/foreman_sheet.png", 0, 0, "foreman (0,0)"),
        ("npcs/office_lady_sheet.png", 0, 0, "office_lady (0,0)"),
        ("npcs/vendor_man_sheet.png", 0, 0, "vendor_man (0,0)"),
    ]
    cell_box = 256
    cols = 2
    rows = (len(samples) + cols - 1) // cols
    pair_w = cell_box * 2 + 10
    cell_w = pair_w + 36
    cell_h = cell_box + 34
    pad = 16
    head_h = 36
    sheet = Image.new("RGB", (pad * 2 + cols * cell_w, head_h + pad + rows * cell_h), (20, 22, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((pad, 10), "Outline Seal 4x Zoom Preview (LEFT: Before -> RIGHT: After 1px Conditional #14151B Seal)", fill=(242, 236, 228), font=font)

    def _checker_tile(crop_rgba: Image.Image) -> Image.Image:
        bg = Image.new("RGBA", (cell_box, cell_box), (34, 38, 46, 255))
        d = ImageDraw.Draw(bg)
        for yy in range(0, cell_box, 16):
            for xx in range(0, cell_box, 16):
                if (xx // 16 + yy // 16) % 2 == 1:
                    d.rectangle([xx, yy, xx + 15, yy + 15], fill=(44, 48, 58, 255))
        bg.paste(crop_rgba, (0, 0), crop_rgba)
        return bg.convert("RGB")

    for idx, (rel, fr_r, fr_c, label) in enumerate(samples):
        orig_im, new_im, gb, ga = cached[rel]
        box = (fr_c * 256, fr_r * 256, (fr_c + 1) * 256, (fr_r + 1) * 256)
        cx = pad + (idx % cols) * cell_w
        cy = head_h + pad + (idx // cols) * cell_h
        sheet.paste(_checker_tile(orig_im.crop(box)), (cx, cy))
        sheet.paste(_checker_tile(new_im.crop(box)), (cx + cell_box + 10, cy))
        draw.rectangle([cx, cy, cx + cell_box - 1, cy + cell_box - 1], outline=(78, 84, 98))
        draw.rectangle([cx + cell_box + 10, cy, cx + cell_box * 2 + 9, cy + cell_box - 1], outline=(98, 178, 128))
        draw.text((cx, cy + cell_box + 6), f"{label} | gaps {gb}->{ga}", fill=(215, 220, 230), font=font)

    os.makedirs(os.path.dirname(OUTLINE_PREVIEW_PATH), exist_ok=True)
    sheet.save(OUTLINE_PREVIEW_PATH)
    print(f"Wrote outline preview sheet: {OUTLINE_PREVIEW_PATH}")


def cmd_seal_characters() -> None:
    os.makedirs(OUTLINE_BACKUP_DIR, exist_ok=True)
    char_paths = _character_sheet_paths()
    sealed_count = 0
    for rel, fp in char_paths:
        bk = os.path.join(OUTLINE_BACKUP_DIR, rel)
        if not os.path.isfile(bk):
            os.makedirs(os.path.dirname(bk), exist_ok=True)
            shutil.copy2(fp, bk)
        _, new_im, gb, ga = _seal_character_sheet_in_memory(fp)
        if ga != 0:
            raise RuntimeError(f"Post-seal gaps remained on {rel}: {ga}")
        tmp = fp + ".tmp.png"
        new_im.save(tmp)
        os.replace(tmp, fp)
        sealed_count += 1
        print(f"  [sealed] {rel:34s}: {gb:3d} -> {ga:2d}")

    # Verify player_run_sheet.png (4f) matches cols [0, 1, 3, 4] of player_run_6f_sheet.png
    run4 = Image.open(os.path.join(SPRITES_ROOT, "player/player_run_sheet.png")).convert("RGBA")
    run6 = Image.open(os.path.join(SPRITES_ROOT, "player/player_run_6f_sheet.png")).convert("RGBA")
    for r in range(4):
        for dst_c, src_c in enumerate((0, 1, 3, 4)):
            c4 = np.array(run4.crop((dst_c * 256, r * 256, (dst_c + 1) * 256, (r + 1) * 256)))
            c6 = np.array(run6.crop((src_c * 256, r * 256, (src_c + 1) * 256, (r + 1) * 256)))
            if not np.array_equal(c4, c6):
                raise RuntimeError(f"player_run_sheet mismatch at row {r} col {dst_c} vs run_6f col {src_c}")
    print(f"Sealed {sealed_count} character sheets cleanly (backup in {OUTLINE_BACKUP_DIR})")


def _outlined_object_paths() -> list[tuple[str, str]]:
    return [
        (rel, fp)
        for rel, fp in _all_sprite_paths()
        if is_outlined_asset(rel) and not rel.startswith(("player/", "npcs/"))
    ]


def _seal_object_in_memory(abs_path: str, rel_path: str) -> tuple[Image.Image, Image.Image, dict]:
    with Image.open(abs_path) as im:
        orig_rgba = im.convert("RGBA")
    w, h = orig_rgba.size
    blk = detect_exact_block_scale(orig_rgba)
    art_orig = orig_rgba.resize((w // blk, h // blk), Image.Resampling.NEAREST) if blk > 1 else orig_rgba.copy()
    before_gaps = count_missing_outline_gaps(art_orig)["gap_count"]
    limit = get_subset_limit(rel_path)
    if before_gaps == 0:
        art_sealed = art_orig
        after_gaps = 0
    else:
        art_sealed = seal_missing_outline(art_orig, outline_hex="auto", max_colors_cap=limit)
        after_gaps = count_missing_outline_gaps(art_sealed)["gap_count"]
    out_rgba = art_sealed.resize((w, h), Image.Resampling.NEAREST) if blk > 1 else art_sealed
    comp = audit_palette_compliance(out_rgba, rel_path=rel_path)
    has_alpha = bool((np.array(out_rgba)[:, :, 3] < 255).any())
    outer_pale = count_outer_pale_pixels(out_rgba) if has_alpha else 0
    return orig_rgba, out_rgba, {
        "rel_path": rel_path,
        "block": blk,
        "before_gaps": before_gaps,
        "after_gaps": after_gaps,
        "colors": comp["unique_colors"],
        "limit": limit,
        "compliant": comp["compliant"],
        "outer_pale": outer_pale,
        "top_left_a": int(out_rgba.getpixel((0, 0))[3]),
    }


def _render_obj_preview_sheet(title: str, rows: list[tuple[str, Image.Image, Image.Image, dict]], out_path: str) -> None:
    box = 160
    pair_w = box * 2 + 12
    cols = 2
    n_rows = (len(rows) + cols - 1) // cols
    cell_w = pair_w + 36
    cell_h = box + 34
    head_h = 34
    pad = 14
    sheet = Image.new("RGB", (pad * 2 + cols * cell_w, head_h + pad + n_rows * cell_h), (20, 22, 28))
    draw = ImageDraw.Draw(sheet)
    font = ImageFont.load_default()
    draw.text((pad, 10), f"{title}  (LEFT: Before -> RIGHT: After Auto 1px Outline Seal)", fill=(242, 236, 228), font=font)

    for idx, (rel, orig_im, new_im, st) in enumerate(rows):
        cx = pad + (idx % cols) * cell_w
        cy = head_h + pad + (idx // cols) * cell_h
        sheet.paste(_thumb_for_preview(orig_im, rel, box=box).convert("RGB"), (cx, cy))
        sheet.paste(_thumb_for_preview(new_im, rel, box=box).convert("RGB"), (cx + box + 10, cy))
        draw.rectangle([cx, cy, cx + box - 1, cy + box - 1], outline=(76, 82, 96))
        draw.rectangle([cx + box + 10, cy, cx + box * 2 + 9, cy + box - 1], outline=(98, 178, 128))
        lbl = f"{os.path.basename(rel)} | gaps {st['before_gaps']}->{st['after_gaps']} | {st['colors']}/{st['limit']}c"
        draw.text((cx, cy + box + 6), lbl, fill=(215, 220, 230), font=font)

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    sheet.save(out_path)


def cmd_preview_objects() -> None:
    os.makedirs(OBJ_OUTLINE_PREVIEW_DIR, exist_ok=True)
    obj_paths = _outlined_object_paths()
    by_dir: dict[str, list[dict]] = defaultdict(list)
    cache: dict[str, tuple[Image.Image, Image.Image, dict]] = {}
    problems: list[str] = []

    for rel, fp in obj_paths:
        orig_im, new_im, st = _seal_object_in_memory(fp, rel)
        cache[rel] = (orig_im, new_im, st)
        top = rel.split("/")[0]
        by_dir[top].append(st)
        if st["after_gaps"] != 0:
            problems.append(f"{rel}: after_gaps={st['after_gaps']}")
        if not st["compliant"]:
            problems.append(f"{rel}: non_compliant {st['colors']}/{st['limit']}")
        if st["outer_pale"] != 0:
            problems.append(f"{rel}: outer_pale={st['outer_pale']}")
        if top in ("items", "farm") and st["top_left_a"] != 0:
            problems.append(f"{rel}: top_left_alpha={st['top_left_a']} != 0")

    print(f"=== Object Outline Seal Preview ({len(obj_paths)} outlined non-character assets) ===")
    for d, sts in sorted(by_dir.items()):
        gb = sum(s["before_gaps"] for s in sts)
        ga = sum(s["after_gaps"] for s in sts)
        print(f"  {d:12s}: files={len(sts):2d} | gaps {gb:4d} -> {ga:2d}")
    if problems:
        raise RuntimeError(f"Object outline preview found problems: {problems[:10]}")

    groups = {
        "obj_preview_01_buildings_props.png": (
            "Objects Sheet 1: Buildings, Trees, Bridges, Fences & Furniture",
            [
                "town/bldg_post_office.png", "town/bldg_noodle_shop.png",
                "town/bldg_grocery_shop.png", "town/prop_stone_bridge.png",
                "town/prop_willow_tree.png", "town/prop_osmanthus_tree.png",
                "town/prop_street_lamp.png", "town/prop_newsstand.png",
                "yard/yard_bamboo_fence_h.png", "yard/yard_bamboo_fence_v.png",
                "yard/yard_laundry_rack.png", "house/furn_washstand.png",
                "house/furn_wooden_bed.png", "mountain/mtn_timber_bridge.png",
                "mountain/mtn_bamboo_clump.png", "mountain/mtn_ginkgo_tree.png",
            ],
        ),
        "obj_preview_02_items_farm.png": (
            "Objects Sheet 2: Items, Seeds, Crops, Soils, Hunting Animals & Brick Yard",
            [
                "items/apple.png", "items/orange_seed.png",
                "items/peach_seed.png", "items/hairy_crab.png",
                "items/earthworm_bait.png", "items/loquat.png",
                "farm/crop_mature_tomato.png", "farm/crop_mature_banana.png",
                "farm/crop_mature_cucumber.png", "farm/crop_growing.png",
                "farm/soil_tilled.png", "farm/soil_wet.png",
                "mountain/hunt_hare.png", "mountain/hunt_pheasant.png",
                "mountain/mtn_trap_armed.png", "brick_yard/yard_brick_pallet.png",
            ],
        ),
        "obj_preview_03_portraits.png": (
            "Objects Sheet 3: Dialogue Portraits",
            sorted(r for r in cache if r.startswith("portraits/")),
        ),
    }
    for fname, (title, rels) in groups.items():
        rows = [(r, *cache[r]) for r in rels if r in cache]
        out_p = os.path.join(OBJ_OUTLINE_PREVIEW_DIR, fname)
        _render_obj_preview_sheet(title, rows, out_p)
        print(f"Wrote object preview sheet: {out_p} ({len(rows)} items)")


def cmd_seal_objects() -> None:
    os.makedirs(OBJ_OUTLINE_BACKUP_DIR, exist_ok=True)
    obj_paths = _outlined_object_paths()
    sealed_cnt = 0
    for rel, fp in obj_paths:
        orig_im, new_im, st = _seal_object_in_memory(fp, rel)
        if st["after_gaps"] != 0 or not st["compliant"] or st["outer_pale"] != 0:
            raise RuntimeError(f"Object seal gate failed on {rel}: {st}")
        if st["before_gaps"] == 0:
            continue
        bk = os.path.join(OBJ_OUTLINE_BACKUP_DIR, rel)
        if not os.path.isfile(bk):
            os.makedirs(os.path.dirname(bk), exist_ok=True)
            shutil.copy2(fp, bk)
        tmp = fp + ".tmp.png"
        new_im.save(tmp)
        os.replace(tmp, fp)
        sealed_cnt += 1
    print(f"Sealed {sealed_cnt} outlined object PNGs with gaps (out of {len(obj_paths)} checked; backup in {OBJ_OUTLINE_BACKUP_DIR})")


def cmd_audit(profile_id: str | None = None, audit_file: str | None = None, rel_path: str | None = None) -> int:
    prof = load_profile(profile_id)
    failures: list[str] = []
    distinct_colors: set[str] = set()
    by_dir_summary: dict[str, list[int]] = defaultdict(list)

    if audit_file:
        abs_fp = os.path.abspath(audit_file)
        inferred_rel = normalize_rel_path(rel_path or os.path.basename(abs_fp))
        paths = [(inferred_rel, abs_fp)]
    else:
        paths = _all_sprite_paths()

    for rel, fp in paths:
        res = audit_asset_file(fp, rel, profile=prof)
        failures.extend(res["failures"])
        comp = res["compliance"]
        distinct_colors.update(comp["in_master_colors"])
        distinct_colors.update(comp["registered_exception_colors"])
        distinct_colors.update(comp["unregistered_colors"])

        top = rel.split("/")[0]
        sub2 = "/".join(rel.split("/")[:2]) if "/" in rel else top
        key = sub2 if sub2 in ("maps/tiles", "town/tiles") else top
        by_dir_summary[key].append(comp["unique_colors"])

    print(f"=== Palette & Block Audit [{prof['id']}] ({len(paths)} PNGs) ===")
    for d, cnts in sorted(by_dir_summary.items()):
        print(f"  {d:14s}: n={len(cnts):2d}, colors min={min(cnts):2d}, max={max(cnts):2d}")
    print(f"Total distinct opaque colors project-wide: {len(distinct_colors)}")
    print(f"AUDIT FAILURES ({len(failures)}):")
    for f in failures:
        print("  FAIL:", f)
    return 0 if not failures else 1


def main(argv: list[str] | None = None) -> None:
    parser = argparse.ArgumentParser(description="Profile-Driven Master Palette Migration & Audit")
    group = parser.add_mutually_exclusive_group(required=True)
    group.add_argument("--preview", action="store_true")
    group.add_argument("--apply", action="store_true")
    group.add_argument("--preview-outlines", action="store_true")
    group.add_argument("--seal-characters", action="store_true")
    group.add_argument("--preview-objects", action="store_true")
    group.add_argument("--seal-objects", action="store_true")
    group.add_argument("--audit", action="store_true")
    group.add_argument("--audit-file", default=None, help="Audit a single PNG file without touching assets/sprites_2d/")
    parser.add_argument("--profile", default=None, help="Profile id in data/pixel_profiles/ (default: active.json)")
    parser.add_argument("--rel-path", default=None, help="Logical assets/sprites_2d relative path when using --audit-file")
    parser.add_argument("--dirs", nargs="*", default=None, help="Optional dir filter for --apply")
    args = parser.parse_args(argv)

    if args.preview:
        cmd_preview()
    elif args.apply:
        cmd_apply(args.dirs)
    elif args.preview_outlines:
        cmd_preview_outlines()
    elif args.seal_characters:
        cmd_seal_characters()
    elif args.preview_objects:
        cmd_preview_objects()
    elif args.seal_objects:
        cmd_seal_objects()
    elif args.audit or args.audit_file:
        sys.exit(cmd_audit(profile_id=args.profile, audit_file=args.audit_file, rel_path=args.rel_path))


if __name__ == "__main__":
    main()
