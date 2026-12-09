#!/usr/bin/env python3
"""
Backwards-compatible facade around `tools/art/pixel_profile.py` for Shuangqiao's active pixel profile.

Default behavior resolves `data/pixel_profiles/active.json` (`scheme_a_64` -> `data/palette_master_64.json`),
while every helper accepts an optional `profile_id` or `profile` override.
"""

from __future__ import annotations

import os
import sys
from typing import Any

from PIL import Image

ART_DIR = os.path.dirname(os.path.abspath(__file__))
TOOLS_DIR = os.path.dirname(ART_DIR)
ROOT_DIR = os.path.dirname(TOOLS_DIR)
SPRITES_ROOT = os.path.join(ROOT_DIR, "assets", "sprites_2d")
MASTER_PALETTE_JSON_PATH = os.path.join(ROOT_DIR, "data", "palette_master_64.json")

if ART_DIR not in sys.path:
    sys.path.insert(0, ART_DIR)

from pixel_profile import (  # noqa: E402
    audit_palette_compliance as _pp_audit_palette_compliance,
    get_allowed_palette_for_asset as _pp_get_allowed_palette_for_asset,
    get_asset_category as _pp_get_asset_category,
    get_outline_rule as _pp_get_outline_rule,
    get_registered_exceptions as _pp_get_registered_exceptions,
    get_subset_limit as _pp_get_subset_limit,
    is_outer_pale_rgb,
    is_outlined_asset as _pp_is_outlined_asset,
    load_profile,
    normalize_rel_path,
)


def load_master_palette_config(profile_id: str | None = None) -> dict[str, Any]:
    return dict(load_profile(profile_id)["palette_cfg"])


_DEFAULT_PROFILE = load_profile()
_CFG = dict(_DEFAULT_PROFILE["palette_cfg"])
PALETTE_GROUPS: list[dict[str, Any]] = list(_CFG.get("groups", []))
PALETTE_MASTER_64: list[str] = list(_CFG["colors"])
PALETTE_MASTER_64_SET: frozenset[str] = frozenset(PALETTE_MASTER_64)
SUBSET_LIMITS: dict[str, int] = {str(k): int(v) for k, v in _CFG.get("subset_limits", {}).items()}
SMALL_PROP_PATHS: frozenset[str] = frozenset(str(p) for p in _CFG.get("small_prop_paths", []))
CHARACTER_TOOL_PATHS: frozenset[str] = frozenset(str(p) for p in _CFG.get("character_tool_paths", []))
OUTLINE_EXEMPT_PATHS: frozenset[str] = frozenset(str(p) for p in _CFG.get("outline_exempt_paths", []))
WALKABLE_GROUND_TILES: tuple[str, ...] = tuple(str(p) for p in _CFG.get("walkable_ground_tiles", []))
MAX_EXCEPTIONS_PER_ASSET: int = int(_CFG.get("max_exceptions_per_asset", 6))
EXCEPTION_THEMES: dict[str, dict[str, Any]] = dict(_CFG.get("exception_themes", {}))
ASSET_EXCEPTIONS: dict[str, dict[str, Any]] = dict(_CFG.get("asset_exceptions", {}))


def _resolve_profile(profile_id: str | None = None, profile: dict[str, Any] | None = None) -> dict[str, Any]:
    if profile is not None:
        return profile
    if profile_id is not None:
        return load_profile(profile_id)
    return load_profile()


def is_outlined_asset(rel_path: str, profile_id: str | None = None, profile: dict[str, Any] | None = None) -> bool:
    return _pp_is_outlined_asset(rel_path, _resolve_profile(profile_id, profile))


def get_outline_rule(rel_path: str, profile_id: str | None = None, profile: dict[str, Any] | None = None) -> dict[str, Any]:
    return _pp_get_outline_rule(rel_path, _resolve_profile(profile_id, profile))


def get_asset_category(rel_path: str, profile_id: str | None = None, profile: dict[str, Any] | None = None) -> str:
    return _pp_get_asset_category(rel_path, _resolve_profile(profile_id, profile))


def get_subset_limit(rel_path: str, profile_id: str | None = None, profile: dict[str, Any] | None = None) -> int:
    return _pp_get_subset_limit(rel_path, _resolve_profile(profile_id, profile))


def get_registered_exceptions(rel_path: str, profile_id: str | None = None, profile: dict[str, Any] | None = None) -> list[str]:
    return _pp_get_registered_exceptions(rel_path, _resolve_profile(profile_id, profile))


def get_allowed_palette_for_asset(
    rel_path: str,
    extra_exceptions: list[str] | None = None,
    profile_id: str | None = None,
    profile: dict[str, Any] | None = None,
) -> list[str]:
    return _pp_get_allowed_palette_for_asset(rel_path, _resolve_profile(profile_id, profile), extra_exceptions=extra_exceptions)


def audit_palette_compliance(
    path_or_img: str | Image.Image,
    rel_path: str | None = None,
    profile_id: str | None = None,
    profile: dict[str, Any] | None = None,
) -> dict[str, Any]:
    return _pp_audit_palette_compliance(path_or_img, rel_path=rel_path, profile=_resolve_profile(profile_id, profile))
