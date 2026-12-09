#!/usr/bin/env python3
"""
Declarative Pixel Pipeline Profile Loader & Profile-Driven Asset Auditor.

Loads active or requested profiles from `data/pixel_profiles/<id>.json` and their
referenced palette JSON (`data/palette_master_64.json`, `data/palettes/jiangnan_chibi_48.json`,
or custom N-color palettes), decoupling all Python tools from hardcoded sizes, blocks,
outline thresholds, and color caps.
"""

from __future__ import annotations

import json
import os
import sys
from typing import Any

import numpy as np
from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)
SPRITES_ROOT = os.path.join(ROOT_DIR, "assets", "sprites_2d")
PROFILES_DIR = os.path.join(ROOT_DIR, "data", "pixel_profiles")
ACTIVE_PROFILE_JSON_PATH = os.path.join(PROFILES_DIR, "active.json")

for _p in (TOOLS_DIR, ART_DIR):
    if _p not in sys.path:
        sys.path.insert(0, _p)

_BG_CREAM = np.array([255.0, 248.0, 234.0], dtype=np.float32)

_OUTLINED_PREFIXES = (
    "player/",
    "npcs/",
    "items/",
    "farm/",
    "brick_yard/",
    "yard/",
    "house/",
    "mountain/",
    "town/",
    "portraits/",
)


def normalize_rel_path(path: str) -> str:
    """Normalizes res://, absolute, or relative sprite paths to `<dir>/<file>.png`."""
    p = str(path).strip().replace("\\", "/")
    if p.startswith("res://"):
        p = p[len("res://"):]
    marker = "assets/sprites_2d/"
    if marker in p:
        return p.split(marker, 1)[1].lstrip("/")
    return p.lstrip("/")


def get_active_profile_id() -> str:
    """Returns active profile id from `data/pixel_profiles/active.json`."""
    if not os.path.isfile(ACTIVE_PROFILE_JSON_PATH):
        return "scheme_a_64"
    with open(ACTIVE_PROFILE_JSON_PATH, "r", encoding="utf-8") as f:
        data = json.load(f)
    return str(data.get("active_profile", "scheme_a_64")).strip()


def _resolve_repo_path(rel_or_abs: str) -> str:
    if os.path.isabs(rel_or_abs):
        return rel_or_abs
    return os.path.join(ROOT_DIR, rel_or_abs)


def load_palette_config_for_profile(profile: dict[str, Any]) -> dict[str, Any]:
    """Loads & validates the palette JSON referenced by a profile."""
    pal_meta = dict(profile.get("palette", {}))
    pal_file = str(pal_meta.get("file", "data/palette_master_64.json"))
    pal_abs = _resolve_repo_path(pal_file)
    with open(pal_abs, "r", encoding="utf-8") as f:
        cfg = json.load(f)

    colors = [str(c).upper() for c in cfg.get("colors", [])]
    if len(colors) != len(set(colors)):
        raise ValueError(f"Palette {pal_file} contains duplicate colors")
    exp_cnt = pal_meta.get("expected_color_count")
    if exp_cnt is not None and len(colors) != int(exp_cnt):
        raise ValueError(f"Palette {pal_file} defines {len(colors)} colors, expected {exp_cnt}")

    cfg["colors"] = colors
    if "subset_limits" not in cfg and "subset_limits" in pal_meta:
        cfg["subset_limits"] = dict(pal_meta["subset_limits"])
    if "max_exceptions_per_asset" not in cfg and "max_exceptions_per_asset" in pal_meta:
        cfg["max_exceptions_per_asset"] = int(pal_meta["max_exceptions_per_asset"])
    return cfg


def load_profile(profile_id: str | None = None) -> dict[str, Any]:
    """Loads a profile JSON by id (or active.json when None) and resolves its palette."""
    pid = str(profile_id).strip() if profile_id else get_active_profile_id()
    prof_path = os.path.join(PROFILES_DIR, f"{pid}.json")
    if not os.path.isfile(prof_path):
        raise FileNotFoundError(f"Pixel profile not found: {prof_path}")
    with open(prof_path, "r", encoding="utf-8") as f:
        profile = json.load(f)
    profile.setdefault("id", pid)
    profile["_profile_path"] = prof_path
    profile["palette_cfg"] = load_palette_config_for_profile(profile)
    return profile


def get_asset_category(rel_path: str, profile: dict[str, Any] | None = None) -> str:
    """Maps a relative sprite path to its subset-limit category."""
    prof = profile or load_profile()
    pal_cfg = prof["palette_cfg"]
    rel = normalize_rel_path(rel_path)
    char_tools = {str(p) for p in pal_cfg.get("character_tool_paths", [])}
    small_props = {str(p) for p in pal_cfg.get("small_prop_paths", [])}
    if rel in char_tools:
        return "character_tool"
    if rel.startswith("player/") or rel.startswith("npcs/"):
        return "character_base"
    if rel.startswith("items/") or rel.startswith("farm/") or rel in small_props:
        return "small_item_crop"
    return "structure_tile_ui"


def get_subset_limit(rel_path: str, profile: dict[str, Any] | None = None) -> int:
    prof = profile or load_profile()
    cat = get_asset_category(rel_path, prof)
    limits = prof.get("palette_cfg", {}).get("subset_limits") or prof.get("palette", {}).get("subset_limits", {})
    return int(limits[cat])


def get_registered_exceptions(rel_path: str, profile: dict[str, Any] | None = None) -> list[str]:
    prof = profile or load_profile()
    pal_cfg = prof["palette_cfg"]
    rel = normalize_rel_path(rel_path)
    entry = pal_cfg.get("asset_exceptions", {}).get(rel)
    if not entry:
        return []
    cols = [str(c).upper() for c in entry.get("colors", [])]
    max_ex = int(pal_cfg.get("max_exceptions_per_asset", prof.get("palette", {}).get("max_exceptions_per_asset", 6)))
    if len(cols) > max_ex:
        raise ValueError(f"Asset {rel} exceeds max_exceptions_per_asset ({len(cols)} > {max_ex})")
    return cols


def get_allowed_palette_for_asset(
    rel_path: str,
    profile: dict[str, Any] | None = None,
    extra_exceptions: list[str] | None = None,
) -> list[str]:
    prof = profile or load_profile()
    pal_cfg = prof["palette_cfg"]
    master = list(pal_cfg["colors"])
    seen = set(master)
    combined = list(master)
    ex_list = list(get_registered_exceptions(rel_path, prof))
    max_ex = int(pal_cfg.get("max_exceptions_per_asset", prof.get("palette", {}).get("max_exceptions_per_asset", 6)))
    if extra_exceptions:
        norm_extra = [str(c).upper() for c in extra_exceptions if str(c).strip()]
        if len(norm_extra) > max_ex:
            raise ValueError(f"Requested {len(norm_extra)} extra exceptions > max {max_ex}")
        for hx in norm_extra:
            if hx not in ex_list:
                ex_list.append(hx)
        if len([c for c in ex_list if c not in seen]) > max_ex:
            raise ValueError(f"Total out-of-master exceptions for {rel_path} exceed {max_ex}")
    for hx in ex_list:
        if hx not in seen:
            seen.add(hx)
            combined.append(hx)
    return combined


def get_expected_block_scale(rel_path: str, profile: dict[str, Any] | None = None) -> int | None:
    prof = profile or load_profile()
    rel = normalize_rel_path(rel_path)
    blocks = prof.get("export_blocks", {})
    parts = rel.split("/")
    top = parts[0]
    sub2 = "/".join(parts[:2]) if len(parts) >= 2 else top
    if sub2 in blocks:
        return int(blocks[sub2])
    if top in blocks:
        return int(blocks[top])
    return None


def get_outline_bucket(rel_path: str) -> str | None:
    rel = normalize_rel_path(rel_path)
    if rel.startswith("player/") or rel.startswith("npcs/"):
        return "actors"
    if rel.startswith("portraits/"):
        return "portraits"
    if rel.startswith("items/") or rel.startswith("farm/"):
        return "items_crops"
    if rel.startswith(("brick_yard/", "yard/", "house/", "mountain/", "town/")):
        return "world_objects"
    return None


def is_outlined_asset(rel_path: str, profile: dict[str, Any] | None = None) -> bool:
    prof = profile or load_profile()
    pal_cfg = prof["palette_cfg"]
    rel = normalize_rel_path(rel_path)
    exempt = {str(p) for p in pal_cfg.get("outline_exempt_paths", [])}
    if rel in exempt or rel.startswith("town/tiles/") or rel.startswith("maps/tiles/"):
        return False
    if not rel.startswith(_OUTLINED_PREFIXES):
        return False
    rule = get_outline_rule(rel, prof)
    return bool(rule.get("enabled", True))


def get_outline_rule(rel_path: str, profile: dict[str, Any] | None = None) -> dict[str, Any]:
    prof = profile or load_profile()
    outline_cfg = prof.get("outline", {})
    bucket = get_outline_bucket(rel_path)
    by_cat = outline_cfg.get("rules_by_category", {})
    default_rule = {
        "enabled": True,
        "luma_max": 45.0,
        "seal_hex": str(outline_cfg.get("default_seal_hex", "#14151B")),
    }
    if bucket and bucket in by_cat:
        merged = dict(default_rule)
        merged.update(by_cat[bucket])
        merged["skip_hexes"] = list(outline_cfg.get("skip_hexes", ["#6BE0FF", "#2CA6DC", "#B4F0FF"]))
        return merged
    default_rule["skip_hexes"] = list(outline_cfg.get("skip_hexes", ["#6BE0FF", "#2CA6DC", "#B4F0FF"]))
    return default_rule


def is_outer_pale_rgb(r: int, g: int, b: int) -> bool:
    luma = 0.299 * r + 0.587 * g + 0.114 * b
    chroma = max(r, g, b) - min(r, g, b)
    dist = float(np.linalg.norm(np.array([r, g, b], dtype=np.float32) - _BG_CREAM))
    if luma >= 182.0 and chroma <= 34.0 and dist <= 80.0:
        return True
    if luma >= 205.0 and chroma <= 42.0:
        return True
    return False


def audit_palette_compliance(
    path_or_img: str | Image.Image,
    rel_path: str | None = None,
    profile: dict[str, Any] | None = None,
) -> dict[str, Any]:
    """Audits an image or path against the active or provided profile palette & caps."""
    prof = profile or load_profile()
    pal_cfg = prof["palette_cfg"]
    pal_mode = str(prof.get("palette", {}).get("mode", "strict_master"))
    master_set = set(pal_cfg["colors"])
    max_ex = int(pal_cfg.get("max_exceptions_per_asset", prof.get("palette", {}).get("max_exceptions_per_asset", 6)))

    if isinstance(path_or_img, str):
        inferred_rel = normalize_rel_path(path_or_img) if rel_path is None else normalize_rel_path(rel_path)
        with Image.open(path_or_img) as im:
            rgba = im.convert("RGBA")
    else:
        inferred_rel = normalize_rel_path(rel_path or "")
        rgba = path_or_img.convert("RGBA")

    arr = np.array(rgba, dtype=np.uint8)
    alpha = arr[:, :, 3]
    fg = alpha == 255
    if np.any(fg):
        uniq = np.unique(arr[:, :, :3][fg], axis=0)
        used_hex = [f"#{int(c[0]):02X}{int(c[1]):02X}{int(c[2]):02X}" for c in uniq]
    else:
        used_hex = []

    reg_ex = set(get_registered_exceptions(inferred_rel, prof)) if inferred_rel else set()
    in_master = [h for h in used_hex if h in master_set]
    reg_used = [h for h in used_hex if h not in master_set and h in reg_ex]
    unreg = [h for h in used_hex if h not in master_set and h not in reg_ex]
    out_of_master_count = len(reg_used) + len(unreg)

    cat = get_asset_category(inferred_rel, prof) if inferred_rel else "structure_tile_ui"
    limit = get_subset_limit(inferred_rel or "structure_tile_ui", prof)
    subset_ok = len(used_hex) <= limit
    if pal_mode == "per_asset_cap":
        exception_budget_ok = True
    else:
        exception_budget_ok = (len(unreg) == 0) and (len(reg_used) <= max_ex)
    compliant = subset_ok and exception_budget_ok

    return {
        "profile_id": prof["id"],
        "rel_path": inferred_rel,
        "category": cat,
        "unique_colors": len(used_hex),
        "subset_limit": limit,
        "subset_ok": subset_ok,
        "in_master_colors": in_master,
        "registered_exception_colors": reg_used,
        "unregistered_colors": unreg,
        "out_of_master_count": out_of_master_count,
        "max_exceptions": max_ex,
        "exception_budget_ok": exception_budget_ok,
        "compliant": compliant,
    }


def _compute_luma_stddev(img: Image.Image) -> float:
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] == 255
    if not np.any(fg):
        return 0.0
    rgb = arr[:, :, :3][fg].astype(np.float32) / 255.0
    luma = 0.299 * rgb[:, 0] + 0.587 * rgb[:, 1] + 0.114 * rgb[:, 2]
    return float(np.std(luma))


def audit_asset_file(abs_path: str, rel_path: str, profile: dict[str, Any] | None = None) -> dict[str, Any]:
    """Audits a single PNG file on disk against all profile rules; returns failures + metrics."""
    from perfect_pixel import count_missing_outline_gaps  # noqa: E402
    from pixel_common import count_outer_pale_pixels, detect_exact_block_scale  # noqa: E402

    prof = profile or load_profile()
    rel = normalize_rel_path(rel_path)
    failures: list[str] = []

    with Image.open(abs_path) as im:
        rgba = im.convert("RGBA")
    arr = np.array(rgba, dtype=np.uint8)
    alpha = arr[:, :, 3]

    semi_alpha = int(np.sum((alpha > 0) & (alpha < 255)))
    if semi_alpha != 0:
        failures.append(f"{rel}: semi_alpha={semi_alpha} != 0")

    has_alpha = bool((alpha < 255).any())
    outer_pale = count_outer_pale_pixels(rgba) if has_alpha else 0
    if outer_pale != 0:
        failures.append(f"{rel}: outer_pale={outer_pale} != 0")

    exp_blk = get_expected_block_scale(rel, prof)
    blk = detect_exact_block_scale(rgba)
    if exp_blk is not None and blk < exp_blk:
        failures.append(f"{rel}: block_scale={blk}x < {exp_blk}x")

    comp = audit_palette_compliance(rgba, rel_path=rel, profile=prof)
    if not comp["compliant"]:
        failures.append(
            f"{rel}: palette_non_compliant colors={comp['unique_colors']}/{comp['subset_limit']} "
            f"unreg={comp['unregistered_colors']} ex_cnt={comp['out_of_master_count']}"
        )

    variance_files = prof.get("audit_overrides", {}).get("variance_check_files", {})
    if rel in variance_files:
        min_std = float(variance_files[rel])
        std_v = _compute_luma_stddev(rgba)
        if std_v <= min_std:
            failures.append(f"{rel}: luma_stddev={std_v:.4f} <= {min_std}")

    if is_outlined_asset(rel, prof):
        rule = get_outline_rule(rel, prof)
        luma_max = float(rule.get("luma_max", 45.0))
        skip_hexes = tuple(rule.get("skip_hexes", ["#6BE0FF", "#2CA6DC", "#B4F0FF"]))
        char_cfg = prof.get("character", {})
        actor_cell = int(char_cfg.get("cell_art", 64))
        actor_exp_blk = int(char_cfg.get("export_scale", exp_blk or 1))
        if rel.startswith(("player/", "npcs/")):
            art_im = rgba.resize((max(1, rgba.width // actor_exp_blk), max(1, rgba.height // actor_exp_blk)), Image.Resampling.NEAREST) if actor_exp_blk > 1 else rgba
            gap_res = count_missing_outline_gaps(
                art_im,
                luma_thresh=luma_max,
                skip_hexes=skip_hexes,
                cell_size=(actor_cell, actor_cell),
            )
        else:
            art_im = rgba.resize((max(1, rgba.width // blk), max(1, rgba.height // blk)), Image.Resampling.NEAREST) if blk > 1 else rgba
            gap_res = count_missing_outline_gaps(art_im, luma_thresh=luma_max, skip_hexes=skip_hexes)
        if gap_res["gap_count"] > 0:
            failures.append(f"{rel}: outline_gaps={gap_res['gap_count']} samples={gap_res['samples'][:4]}")

    walkable_tiles = {str(t) for t in prof["palette_cfg"].get("walkable_ground_tiles", [])}
    if rel in walkable_tiles:
        wt_cfg = prof.get("walkable_tiles", {})
        max_cols = int(wt_cfg.get("max_colors", 6))
        std_min = float(wt_cfg.get("luma_std_min", 2.55))
        std_max = float(wt_cfg.get("luma_std_max", 15.0))
        dark_floor = float(wt_cfg.get("dark_luma_floor", 45.0))
        max_dark = int(wt_cfg.get("max_dark_pixels", 0))

        fg_mask = alpha == 255
        if np.any(fg_mask):
            fg_rgb = arr[:, :, :3][fg_mask].astype(np.float32)
            luma = 0.299 * fg_rgb[:, 0] + 0.587 * fg_rgb[:, 1] + 0.114 * fg_rgb[:, 2]
            std255 = float(np.std(luma))
            dark_cnt = int(np.sum(luma < dark_floor))
        else:
            std255 = 0.0
            dark_cnt = 0
        if comp["unique_colors"] > max_cols:
            failures.append(f"{rel}: walkable tile colors={comp['unique_colors']} > {max_cols}")
        if std255 > std_max or std255 <= std_min:
            failures.append(f"{rel}: walkable tile luma_std_255={std255:.2f} outside ({std_min}..{std_max}]")
        if dark_cnt > max_dark:
            failures.append(f"{rel}: walkable tile dark_lt{int(dark_floor)}={dark_cnt} > {max_dark}")

    return {
        "rel_path": rel,
        "failures": failures,
        "semi_alpha": semi_alpha,
        "outer_pale": outer_pale,
        "block_scale": blk,
        "compliance": comp,
    }
