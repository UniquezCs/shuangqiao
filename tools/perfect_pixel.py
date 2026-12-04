#!/usr/bin/env python3
"""
Local FrameRonin-inspired PerfectPixel engine:
1. Clean corner flood-fill + anti-fringe background removal (protecting dark outlines).
2. FFT + normalized gradient-autocorrelation native pseudo-pixel period estimation.
3. Phase-sweep + local gradient-peak snapping to lock onto exact AI pixel boundaries.
4. Interior-core cluster sampling (zero BILINEAR smearing) + gentle near-duplicate noise merge.
5. Onion-skin torso & foot baseline alignment + diagnostic overlay strip rendering.
"""

from __future__ import annotations

from collections import deque
from typing import Iterable

import numpy as np
from PIL import Image, ImageDraw


def _sample_border_bg(rgb: np.ndarray) -> np.ndarray:
    h, w, _ = rgb.shape
    pts = []
    for t in np.linspace(0.05, 0.95, 8):
        pts.append(rgb[2, int(t * (w - 1))])
        pts.append(rgb[h - 3, int(t * (w - 1))])
        pts.append(rgb[int(t * (h - 1)), 2])
        pts.append(rgb[int(t * (h - 1)), w - 3])
    return np.median(np.array(pts, dtype=np.float32), axis=0)


def filter_cell_components(
    img: Image.Image,
    keep_largest_cc: bool = True,
    keep_detached_near_dist: int = 0,
    min_detached_area: int = 18,
    min_cc_ratio: float = 0.04,
) -> Image.Image:
    """
    Filters connected components on existing alpha channel without altering background detection.
    When keep_detached_near_dist > 0, preserves non-border-touching droplets/particles within
    `keep_detached_near_dist` px of the main character CC bounding box (useful for water streams).
    """
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = rgba[:, :, 3] >= 120
    h, w = fg.shape
    comp_id = np.zeros((h, w), dtype=np.int32)
    comps: list[dict] = []
    cid = 0
    for y in range(h):
        for x in range(w):
            if fg[y, x] and comp_id[y, x] == 0:
                cid += 1
                cq: deque[tuple[int, int]] = deque([(y, x)])
                comp_id[y, x] = cid
                area = 0
                min_x, max_x = x, x
                min_y, max_y = y, y
                sum_x, sum_y = 0.0, 0.0
                while cq:
                    py, px = cq.popleft()
                    area += 1
                    sum_x += px
                    sum_y += py
                    if px < min_x:
                        min_x = px
                    if px > max_x:
                        max_x = px
                    if py < min_y:
                        min_y = py
                    if py > max_y:
                        max_y = py
                    for ny in range(max(0, py - 1), min(h, py + 2)):
                        for nx in range(max(0, px - 1), min(w, px + 2)):
                            if fg[ny, nx] and comp_id[ny, nx] == 0:
                                comp_id[ny, nx] = cid
                                cq.append((ny, nx))
                comps.append({
                    "id": cid,
                    "area": area,
                    "bbox": (min_x, min_y, max_x, max_y),
                    "cx": sum_x / max(1, area),
                    "cy": sum_y / max(1, area),
                    "touches_lr": (min_x <= 1 or max_x >= w - 2),
                })
    if comps:
        main = max(comps, key=lambda c: c["area"])
        max_area = main["area"]
        mx0, my0, mx1, my1 = main["bbox"]
        if keep_largest_cc:
            keep_ids = [main["id"]]
            if keep_detached_near_dist > 0:
                dlim = float(keep_detached_near_dist)
                for c in comps:
                    if c["id"] == main["id"]:
                        continue
                    if c["area"] < min_detached_area or c["touches_lr"]:
                        continue
                    # Distance from component centroid to main bounding box
                    dx = max(mx0 - c["cx"], 0.0, c["cx"] - mx1)
                    dy = max(my0 - c["cy"], 0.0, c["cy"] - my1)
                    if (dx * dx + dy * dy) ** 0.5 <= dlim:
                        keep_ids.append(c["id"])
        else:
            thresh = max(12, int(max_area * min_cc_ratio))
            keep_ids = [c["id"] for c in comps if c["area"] >= thresh]
        fg = np.isin(comp_id, keep_ids)
    rgba[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    return Image.fromarray(rgba)


def filter_alpha_cc(img: Image.Image, keep_largest_cc: bool = True, min_cc_ratio: float = 0.04) -> Image.Image:
    """Filters connected components on existing alpha channel without altering background detection."""
    return filter_cell_components(img, keep_largest_cc=keep_largest_cc, min_cc_ratio=min_cc_ratio)


def remove_bg_clean(
    img: Image.Image,
    tol: float = 48.0,
    bg_override: tuple[int, int, int] | None = None,
    keep_largest_cc: bool = False,
    min_cc_ratio: float = 0.02,
    remove_interior_holes: bool = True,
    hole_tol: float = 20.0,
    min_hole_area: int = 160,
) -> Image.Image:
    """Border BFS background removal + 1px anti-aliased fringe pruning while protecting dark outlines."""
    rgba = np.array(img.convert("RGBA"), dtype=np.uint8)
    rgb = rgba[:, :, :3].astype(np.float32)
    h, w = rgb.shape[:2]
    bg_col = np.array(bg_override, dtype=np.float32) if bg_override is not None else _sample_border_bg(rgb)

    dist = np.linalg.norm(rgb - bg_col[None, None, :], axis=2)
    luma = 0.299 * rgb[:, :, 0] + 0.587 * rgb[:, :, 1] + 0.114 * rgb[:, :, 2]
    chroma = np.max(rgb, axis=2) - np.min(rgb, axis=2)
    bg_luma = float(0.299 * bg_col[0] + 0.587 * bg_col[1] + 0.114 * bg_col[2])
    bg_chroma = float(np.max(bg_col) - np.min(bg_col))
    is_chroma_key_bg = (bg_chroma >= 80.0) and (bg_luma < 182.0)

    if is_chroma_key_bg:
        # Remove border-connected chroma-key AND enclosed interior chroma-key pockets (e.g. handle holes, foliage gaps)
        is_bg_cand = (dist <= max(tol, 78.0)) & (chroma >= 45.0)
    else:
        is_bg_cand = (dist <= tol) & (luma >= 182.0)

    visited = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if is_bg_cand[0, x]:
            visited[0, x] = True
            q.append((0, x))
        if is_bg_cand[h - 1, x] and not visited[h - 1, x]:
            visited[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if is_bg_cand[y, 0] and not visited[y, 0]:
            visited[y, 0] = True
            q.append((y, 0))
        if is_bg_cand[y, w - 1] and not visited[y, w - 1]:
            visited[y, w - 1] = True
            q.append((y, w - 1))

    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not visited[ny, nx] and is_bg_cand[ny, nx]:
                visited[ny, nx] = True
                q.append((ny, nx))

    if is_chroma_key_bg:
        # Always punch out any enclosed chroma-key background pockets (handle loops, bike spokes, tree canopies)
        visited |= (~visited) & (dist <= max(tol, 88.0)) & (chroma >= 55.0)
    elif remove_interior_holes:
        holes_cand = (~visited) & (dist <= hole_tol) & (luma >= 204.0)
        if min_hole_area <= 1:
            visited |= holes_cand
        else:
            seen_h = np.zeros((h, w), dtype=bool)
            hys, hxs = np.where(holes_cand)
            for sy, sx in zip(hys.tolist(), hxs.tolist()):
                if seen_h[sy, sx]:
                    continue
                hq: deque[tuple[int, int]] = deque([(sy, sx)])
                seen_h[sy, sx] = True
                pts: list[tuple[int, int]] = []
                while hq:
                    py, px = hq.popleft()
                    pts.append((py, px))
                    for ny, nx in ((py - 1, px), (py + 1, px), (py, px - 1), (py, px + 1)):
                        if 0 <= ny < h and 0 <= nx < w and not seen_h[ny, nx] and holes_cand[ny, nx]:
                            seen_h[ny, nx] = True
                            hq.append((ny, nx))
                # Preserve tiny interior whites such as eye sclera (< min_hole_area raw px)
                if len(pts) >= min_hole_area:
                    for py, px in pts:
                        visited[py, px] = True

    fg = ~visited

    # Prune 2 passes of 1px warm anti-aliased fringe pixels touching transparent pixels, protecting dark outlines
    for _pass in range(2):
        bg_mask = ~fg
        dilated_bg = bg_mask.copy()
        dilated_bg[1:, :] |= bg_mask[:-1, :]
        dilated_bg[:-1, :] |= bg_mask[1:, :]
        dilated_bg[:, 1:] |= bg_mask[:, :-1]
        dilated_bg[:, :-1] |= bg_mask[:, 1:]
        if is_chroma_key_bg:
            fringe = fg & dilated_bg & (dist <= max(tol * 1.5, 96.0)) & (luma >= 75.0) & (chroma >= 35.0)
        else:
            fringe = fg & dilated_bg & (dist <= tol * 1.24) & (luma >= 182.0)
        if not np.any(fringe):
            break
        fg[fringe] = False

    rgba[:, :, 3] = np.where(fg, 255, 0).astype(np.uint8)
    out = Image.fromarray(rgba)
    if keep_largest_cc or min_cc_ratio > 0.0:
        out = filter_alpha_cc(out, keep_largest_cc=keep_largest_cc, min_cc_ratio=min_cc_ratio)
    return out


def _crop_tight_rgba(img: Image.Image) -> Image.Image:
    bbox = img.getbbox()
    if bbox is None:
        return img
    return img.crop(bbox)


def _compute_grad_1d(rgb: np.ndarray, mask: np.ndarray | None = None) -> tuple[np.ndarray, np.ndarray]:
    """Computes horizontal (x-transition) and vertical (y-transition) edge energy profiles."""
    f = rgb.astype(np.float32)
    # Luma + color diff gives strong transitions along every pseudo-pixel boundary
    dx = np.linalg.norm(np.diff(f, axis=1, prepend=f[:, :1, :]), axis=2)
    dy = np.linalg.norm(np.diff(f, axis=0, prepend=f[:1, :, :]), axis=2)
    if mask is not None and np.any(mask):
        # Include 1px border around foreground so outer pixel silhouettes vote cleanly
        m = mask.astype(np.float32)
        m_dil = m.copy()
        m_dil[1:, :] = np.maximum(m_dil[1:, :], m[:-1, :])
        m_dil[:-1, :] = np.maximum(m_dil[:-1, :], m[1:, :])
        m_dil[:, 1:] = np.maximum(m_dil[:, 1:], m[:, :-1])
        m_dil[:, :-1] = np.maximum(m_dil[:, :-1], m[:, 1:])
        gx = (dx * m_dil).sum(axis=0) / np.maximum(1.0, m_dil.sum(axis=0))
        gy = (dy * m_dil).sum(axis=1) / np.maximum(1.0, m_dil.sum(axis=1))
    else:
        gx = dx.mean(axis=0)
        gy = dy.mean(axis=1)
    return gx, gy


def _detect_1d_period(
    g: np.ndarray,
    min_p: float = 2.5,
    max_p: float = 16.0,
    prior_p: float | None = None,
) -> float:
    """Combines normalized autocorrelation and FFT magnitude spectrum with optional standing-height prior."""
    n = len(g)
    if n < 16:
        return prior_p if prior_p is not None else 4.0
    z = g - np.mean(g)
    std = float(np.std(z))
    if std < 1e-5:
        return prior_p if prior_p is not None else 4.0
    z = z / std

    # 1. Normalized autocorrelation
    max_lag = min(n - 2, int(np.ceil(max_p)) + 3)
    ac = np.correlate(z, z, mode="full")[n - 1 : n - 1 + max_lag]
    if ac[0] > 1e-6:
        ac = ac / ac[0]

    # 2. FFT power spectrum scored at candidate periods
    fft_len = max(256, 1 << int(np.ceil(np.log2(n * 4))))
    spec = np.abs(np.fft.rfft(z, n=fft_len))

    hi_p = min(max_p, n / 4.0)
    if hi_p <= min_p:
        return prior_p if prior_p is not None else min_p
    best_p = prior_p if prior_p is not None else 4.0
    best_score = -1e9
    for p in np.linspace(min_p, hi_p, max(8, int((hi_p - min_p) * 10) + 1)):
        # Comb harmonic score on autocorrelation (lags k=1,2,3)
        comb = 0.0
        w_sum = 0.0
        for k, wt in ((1, 1.0), (2, 0.45), (3, 0.2)):
            lag = k * p
            if lag < len(ac) - 1:
                i0 = int(np.floor(lag))
                frac = lag - i0
                val = (1.0 - frac) * ac[i0] + frac * ac[i0 + 1]
                comb += wt * val
                w_sum += wt
        comb_score = comb / max(1e-6, w_sum)

        # Evaluate FFT fundamental frequency f = 1/p
        idx_f = int(round((1.0 / p) * fft_len))
        fft_val = float(spec[min(len(spec) - 1, max(1, idx_f))]) / max(1.0, float(np.max(spec[1:])))
        # Mild preference for natural fundamental period vs doubled harmonic (2p)
        half_lag = p * 0.5
        half_pen = 0.0
        if half_lag >= min_p and half_lag < len(ac) - 1:
            hi = int(round(half_lag))
            if ac[hi] > 0.42:
                half_pen = 0.35 * ac[hi]

        prior_bonus = 0.0
        if prior_p is not None and prior_p > 0.5:
            prior_bonus = 0.20 * float(np.exp(-(((p - prior_p) / (0.10 * prior_p)) ** 2)))

        score = comb_score + 0.35 * fft_val - half_pen + prior_bonus
        if score > best_score:
            best_score = score
            best_p = float(p)
    return best_p


def estimate_pixel_period(
    rgb_arr: np.ndarray,
    fg_mask: np.ndarray | None = None,
    min_p: float = 2.5,
    max_p: float = 16.0,
    prior_p: float | None = None,
) -> tuple[float, float]:
    """Estimates horizontal and vertical native pseudo-pixel block sizes (px, py)."""
    gx, gy = _compute_grad_1d(rgb_arr, fg_mask)
    px = _detect_1d_period(gx, min_p=min_p, max_p=max_p, prior_p=prior_p)
    py = _detect_1d_period(gy, min_p=min_p, max_p=max_p, prior_p=prior_p)
    # AI square pixel art usually has near-isotropic pixels (within ~25% of each other)
    if abs(px - py) <= 0.65:
        avg = 0.5 * (px + py)
        return avg, avg
    return px, py


def build_refined_grid(grad_1d: np.ndarray, length: int, period: float) -> list[int]:
    """
    Finds optimal global phase offset phi in [0, period) maximizing edge energy,
    then locally snaps each cell boundary within +/-1 px onto the strongest local gradient peak.
    """
    period = max(2.0, float(period))
    best_phi = 0.0
    best_e = -1e9
    steps = max(8, int(round(period * 4)))
    for s in range(steps):
        phi = (s / steps) * period
        pos = phi
        e = 0.0
        while pos < length:
            idx = min(length - 1, max(0, int(round(pos))))
            e += float(grad_1d[idx])
            pos += period
        if e > best_e:
            best_e = e
            best_phi = phi

    # Walk forward emitting grid coordinates starting at <= 0 up to >= length
    start_k = int(np.floor((0.0 - best_phi) / period))
    bounds: list[int] = [0]
    k = start_k + 1
    while True:
        nom = best_phi + k * period
        if nom >= length - 0.35 * period:
            break
        if nom > 0.35 * period:
            c0 = int(round(nom))
            lo = max(bounds[-1] + 1, c0 - 1)
            hi = min(length - 1, c0 + 1)
            if lo <= hi:
                win = grad_1d[lo : hi + 1]
                snap = lo + int(np.argmax(win))
                # Only deviate from uniform grid if peak clearly outweighs nominal spot
                if float(grad_1d[snap]) > float(grad_1d[min(length - 1, max(0, c0))]) * 1.15:
                    c0 = snap
            if c0 > bounds[-1] and c0 < length:
                bounds.append(c0)
        k += 1
    if bounds[-1] < length:
        bounds.append(length)
    return bounds


def _sample_cell_core_color(cell_rgb: np.ndarray, cell_fg: np.ndarray) -> tuple[int, int, int]:
    """
    Samples the interior core of a pseudo-pixel cell (ignoring outer 20% anti-aliased boundary pixels
    when cell >= 4px), preserving razor-sharp dark pixel outlines via two-cluster majority median.
    """
    ch, cw = cell_fg.shape
    y0 = 1 if ch >= 4 else 0
    y1 = ch - 1 if ch >= 4 else ch
    x0 = 1 if cw >= 4 else 0
    x1 = cw - 1 if cw >= 4 else cw

    core_fg = cell_fg[y0:y1, x0:x1]
    core_rgb = cell_rgb[y0:y1, x0:x1]
    if not np.any(core_fg):
        core_fg = cell_fg
        core_rgb = cell_rgb

    pts = core_rgb[core_fg].astype(np.float32)
    if len(pts) == 0:
        return (0, 0, 0)
    if len(pts) <= 2:
        med = np.median(pts, axis=0)
        return (int(round(med[0])), int(round(med[1])), int(round(med[2])))

    luma = 0.299 * pts[:, 0] + 0.587 * pts[:, 1] + 0.114 * pts[:, 2]
    # Split high-contrast edge/feature boundary cleanly into dark cluster vs light cluster
    if float(np.max(luma) - np.min(luma)) > 48.0:
        thresh = 0.5 * (float(np.max(luma)) + float(np.min(luma)))
        dark_pts = pts[luma <= thresh]
        light_pts = pts[luma > thresh]
        chosen = dark_pts if len(dark_pts) >= len(light_pts) else light_pts
    else:
        chosen = pts
    med = np.median(chosen, axis=0)
    return (
        int(np.clip(round(med[0]), 0, 255)),
        int(np.clip(round(med[1]), 0, 255)),
        int(np.clip(round(med[2]), 0, 255)),
    )


def _merge_near_duplicate_colors(img: Image.Image, dist_thresh: float = 14.0) -> Image.Image:
    """Greedily merges near-identical JPEG compression colors by pixel frequency while keeping sharp contrast."""
    if dist_thresh <= 0.0:
        return img
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return img
    rgb = arr[:, :, :3].reshape(-1, 3)[fg.reshape(-1)]
    uniq, counts = np.unique(rgb, axis=0, return_counts=True)
    order = np.argsort(-counts)
    uniq = uniq[order].astype(np.float32)

    reps: list[np.ndarray] = []
    lut: dict[tuple[int, int, int], tuple[int, int, int]] = {}
    for col in uniq:
        key = (int(col[0]), int(col[1]), int(col[2]))
        matched = None
        for r in reps:
            if float(np.linalg.norm(col - r)) <= dist_thresh:
                matched = r
                break
        if matched is None:
            reps.append(col)
            lut[key] = key
        else:
            lut[key] = (int(matched[0]), int(matched[1]), int(matched[2]))

    h, w, _ = arr.shape
    out = arr.copy()
    ys, xs = np.where(fg)
    for y, x in zip(ys.tolist(), xs.tolist()):
        r, g, b = lut[(int(out[y, x, 0]), int(out[y, x, 1]), int(out[y, x, 2]))]
        out[y, x, 0] = r
        out[y, x, 1] = g
        out[y, x, 2] = b
    return Image.fromarray(out)


def _exterior_mask(fg: np.ndarray) -> np.ndarray:
    """4-connected flood fill from image borders over ~fg to distinguish exterior background from interior holes."""
    h, w = fg.shape
    trans = ~fg
    ext = np.zeros((h, w), dtype=bool)
    q: deque[tuple[int, int]] = deque()
    for x in range(w):
        if trans[0, x] and not ext[0, x]:
            ext[0, x] = True
            q.append((0, x))
        if trans[h - 1, x] and not ext[h - 1, x]:
            ext[h - 1, x] = True
            q.append((h - 1, x))
    for y in range(h):
        if trans[y, 0] and not ext[y, 0]:
            ext[y, 0] = True
            q.append((y, 0))
        if trans[y, w - 1] and not ext[y, w - 1]:
            ext[y, w - 1] = True
            q.append((y, w - 1))
    while q:
        cy, cx = q.popleft()
        for ny, nx in ((cy - 1, cx), (cy + 1, cx), (cy, cx - 1), (cy, cx + 1)):
            if 0 <= ny < h and 0 <= nx < w and not ext[ny, nx] and trans[ny, nx]:
                ext[ny, nx] = True
                q.append((ny, nx))
    return ext


def purify_outer_fringe(
    img: Image.Image,
    bg_rgb: tuple[int, int, int] = (255, 248, 234),
    max_passes: int = 3,
    preserve_interior: bool = False,
) -> Image.Image:
    """
    Iteratively removes stray exterior-contour cream/white/pale-gray anti-aliased fringe pixels on the 1:1
    art-pixel grid while strictly protecting interior eye whites, dark outlines, skin tones, and cool water/metal.
    """
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    bg_vec = np.array(bg_rgb, dtype=np.float32)
    for _pass in range(max_passes):
        fg = arr[:, :, 3] > 0
        if not np.any(fg):
            break
        ext = _exterior_mask(fg)
        adj_bg = np.zeros_like(fg)
        adj_bg[1:, :] |= ext[:-1, :]
        adj_bg[:-1, :] |= ext[1:, :]
        adj_bg[:, 1:] |= ext[:, :-1]
        adj_bg[:, :-1] |= ext[:, 1:]
        # Image outer edges also count as exterior contour
        adj_bg[0, :] = True
        adj_bg[-1, :] = True
        adj_bg[:, 0] = True
        adj_bg[:, -1] = True

        rgb_f = arr[:, :, :3].astype(np.float32)
        luma = 0.299 * rgb_f[:, :, 0] + 0.587 * rgb_f[:, :, 1] + 0.114 * rgb_f[:, :, 2]
        dist_bg = np.linalg.norm(rgb_f - bg_vec[None, None, :], axis=2)
        chroma = np.max(rgb_f, axis=2) - np.min(rgb_f, axis=2)
        not_cool = rgb_f[:, :, 2] <= (rgb_f[:, :, 0] + 15.0)

        is_cream_fringe = (luma >= 158.0) & (dist_bg <= 90.0) & not_cool
        is_neutral_fringe = (luma >= 150.0) & (dist_bg <= 122.0) & (chroma <= 40.0) & not_cool
        is_white_fringe = (luma >= 195.0) & (chroma <= 38.0) & not_cool

        # Also catch trapped pale-cream/neutral compression specks not touching peach face skin
        is_skin = fg & ((rgb_f[:, :, 0] - rgb_f[:, :, 2]) >= 32.0) & (rgb_f[:, :, 0] >= 165.0) & (luma <= 212.0)
        near_skin = np.zeros_like(fg)
        for dy in (-1, 0, 1):
            for dx in (-1, 0, 1):
                if dy == 0 and dx == 0:
                    continue
                ys0 = max(0, dy)
                ys1 = fg.shape[0] + min(0, dy)
                xs0 = max(0, dx)
                xs1 = fg.shape[1] + min(0, dx)
                near_skin[ys0:ys1, xs0:xs1] |= is_skin[ys0 - dy : ys1 - dy, xs0 - dx : xs1 - dx]
        is_pale_spec = (luma >= 182.0) & (chroma <= 34.0) & (dist_bg <= 80.0) & (~near_skin)
        trapped_cream = (
            np.zeros_like(fg)
            if preserve_interior
            else (fg & (dist_bg <= 64.0) & (luma >= 198.0) & (chroma <= 34.0) & (~near_skin))
        )

        drop = (fg & adj_bg & (is_cream_fringe | is_neutral_fringe | is_white_fringe | is_pale_spec)) | trapped_cream
        if not np.any(drop):
            break
        arr[:, :, 3] = np.where(fg & (~drop), 255, 0).astype(np.uint8)
    return Image.fromarray(arr)


def perfect_pixelize(
    rgba_img: Image.Image,
    forced_period: tuple[float, float] | None = None,
    palette_merge_dist: float = 14.0,
    min_p: float = 2.5,
    max_p: float = 16.0,
    bg_rgb: tuple[int, int, int] = (255, 248, 234),
    preserve_interior: bool = False,
    skip_fringe: bool = False,
) -> tuple[Image.Image, dict]:
    """
    Converts a tight-cropped RGBA AI pixel-art sprite cleanly onto its true native 1:1 pixel grid.
    Returns (1:1 RGBA art-pixel Image, diagnostics dict).
    """
    tight = _crop_tight_rgba(rgba_img.convert("RGBA"))
    arr = np.array(tight, dtype=np.uint8)
    rgb = arr[:, :, :3]
    fg = arr[:, :, 3] >= 120
    h, w = fg.shape

    gx, gy = _compute_grad_1d(rgb, fg)
    if forced_period is not None:
        px, py = forced_period
    else:
        px, py = estimate_pixel_period(rgb, fg, min_p=min_p, max_p=max_p)

    xs = build_refined_grid(gx, w, px)
    ys = build_refined_grid(gy, h, py)

    aw = max(1, len(xs) - 1)
    ah = max(1, len(ys) - 1)
    out = np.zeros((ah, aw, 4), dtype=np.uint8)

    for j in range(ah):
        y0, y1 = ys[j], ys[j + 1]
        for i in range(aw):
            x0, x1 = xs[i], xs[i + 1]
            cell_fg = fg[y0:y1, x0:x1]
            if cell_fg.size == 0:
                continue
            # Use interior coverage when cell >= 4px wide
            ch, cw = cell_fg.shape
            cy0 = 1 if ch >= 4 else 0
            cy1 = ch - 1 if ch >= 4 else ch
            cx0 = 1 if cw >= 4 else 0
            cx1 = cw - 1 if cw >= 4 else cw
            core_fg = cell_fg[cy0:cy1, cx0:cx1]
            cov = float(np.mean(core_fg if core_fg.size > 0 else cell_fg))
            if cov >= 0.48:
                r, g, b = _sample_cell_core_color(rgb[y0:y1, x0:x1], cell_fg)
                out[j, i] = [r, g, b, 255]

    out_img = _crop_tight_rgba(Image.fromarray(out))
    if not skip_fringe:
        out_img = purify_outer_fringe(out_img, bg_rgb=bg_rgb, max_passes=2, preserve_interior=preserve_interior)
    # Remove single isolated pale fringe pixel specks (<= 1 orthogonal foreground neighbor & pale luma >= 175)
    o_arr = np.array(out_img, dtype=np.uint8)
    o_fg = o_arr[:, :, 3] > 0
    orth_cnt = np.zeros(o_fg.shape, dtype=np.int32)
    orth_cnt[1:, :] += o_fg[:-1, :]
    orth_cnt[:-1, :] += o_fg[1:, :]
    orth_cnt[:, 1:] += o_fg[:, :-1]
    orth_cnt[:, :-1] += o_fg[:, 1:]
    o_luma = 0.299 * o_arr[:, :, 0] + 0.587 * o_arr[:, :, 1] + 0.114 * o_arr[:, :, 2]
    speck = o_fg & (orth_cnt <= 1) & (o_luma >= 175.0)
    o_arr[:, :, 3] = np.where(o_fg & (~speck), 255, 0).astype(np.uint8)
    out_img = _crop_tight_rgba(Image.fromarray(o_arr))
    out_img = _merge_near_duplicate_colors(out_img, dist_thresh=palette_merge_dist)
    info = {
        "raw_size": (w, h),
        "detected_period": (round(px, 2), round(py, 2)),
        "art_size": out_img.size,
    }
    return out_img, info


def estimate_sheet_period(
    frames: Iterable[Image.Image],
    min_p: float = 2.5,
    max_p: float = 12.0,
    expected_art_h: float | None = None,
    height_percentile: float = 50.0,
) -> tuple[float, float]:
    """
    Computes a robust median (px, py) across multiple frames of the same generated sheet.
    When expected_art_h is supplied, tightens search around `p0 = percentile(raw_h) / expected_art_h`
    with prior_p=p0 to prevent half-harmonic traps.
    """
    frame_list = list(frames)
    tights: list[Image.Image] = []
    hs: list[int] = []
    for f in frame_list:
        tight = _crop_tight_rgba(f.convert("RGBA"))
        if tight.height >= 40 and tight.width >= 16:
            tights.append(tight)
            hs.append(tight.height)
    if not tights:
        return (4.0, 4.0)

    prior_p: float | None = None
    lo_p, hi_p = min_p, max_p
    if expected_art_h is not None and expected_art_h > 0.0:
        ref_h = float(np.percentile(hs, height_percentile))
        prior_p = ref_h / float(expected_art_h)
        lo_p = max(min_p, prior_p * 0.985)
        hi_p = min(max_p, prior_p * 1.015)
        if lo_p >= hi_p:
            lo_p, hi_p = min_p, max_p

    pxs, pys = [], []
    for tight in tights:
        arr = np.array(tight, dtype=np.uint8)
        fg = arr[:, :, 3] >= 120
        if not np.any(fg):
            continue
        gx, gy = _compute_grad_1d(arr[:, :, :3], fg)
        px = _detect_1d_period(gx, min_p=lo_p, max_p=hi_p, prior_p=prior_p)
        py = _detect_1d_period(gy, min_p=lo_p, max_p=hi_p, prior_p=prior_p)
        pxs.append(px)
        pys.append(py)
    if not pxs:
        return (prior_p, prior_p) if prior_p is not None else (4.0, 4.0)
    med = float(np.median(pxs + pys))
    return (med, med)


def snap_height_nearest(img: Image.Image, target_art_h: int) -> Image.Image:
    """Only adjusts height via pure NEAREST (never BILINEAR!) if needed to align sheets cleanly."""
    if target_art_h <= 0 or img.height == target_art_h:
        return img
    new_w = max(1, int(round(img.width * (target_art_h / max(1, img.height)))))
    return img.resize((new_w, target_art_h), Image.Resampling.NEAREST)


def align_frames_onionskin(
    frames: Iterable[Image.Image],
    canvas_art: int = 64,
    foot_y: int = 60,
    target_art_h: int | None = None,
    allow_nearest_resize: bool = False,
) -> list[Image.Image]:
    """
    Anchors each 1:1 art-pixel frame onto a (canvas_art x canvas_art) canvas so the character's
    torso X is centered (at canvas_art//2) and feet stay locked cleanly at foot_y.
    By default allow_nearest_resize=False so native 1:1 pixel spacing is never distorted.
    """
    frame_list = list(frames)
    if allow_nearest_resize and target_art_h is not None and frame_list:
        med_h = float(np.median([f.height for f in frame_list if f.height > 8]))
        ratio = target_art_h / max(1.0, med_h)
        if abs(ratio - 1.0) > 0.07:
            resized = []
            for f in frame_list:
                nw = max(1, int(round(f.width * ratio)))
                nh = max(1, int(round(f.height * ratio)))
                resized.append(f.resize((nw, nh), Image.Resampling.NEAREST))
            frame_list = resized

    aligned: list[Image.Image] = []
    for idx, f in enumerate(frame_list):
        arr = np.array(f.convert("RGBA"), dtype=np.uint8)
        fg = arr[:, :, 3] > 0
        if not np.any(fg):
            aligned.append(Image.new("RGBA", (canvas_art, canvas_art), (0, 0, 0, 0)))
            continue
        fh, fw = fg.shape
        # Compute torso center from upper-mid rows (22%..64%) so extended tools don't drag center off
        r0 = int(fh * 0.22)
        r1 = max(r0 + 2, int(fh * 0.64))
        _, txs = np.where(fg[r0:r1, :])
        if len(txs) == 0:
            _, txs = np.where(fg)
        torso_x = float(np.median(txs))

        # Foot baseline: bottom-most pixel near torso column [torso_x - 10 .. torso_x + 10]
        x_lo = max(0, int(round(torso_x)) - 10)
        x_hi = min(fw, int(round(torso_x)) + 11)
        fys, _ = np.where(fg[:, x_lo:x_hi])
        if len(fys) == 0:
            fys, _ = np.where(fg)
        bottom_y = int(np.max(fys))

        can = Image.new("RGBA", (canvas_art, canvas_art), (0, 0, 0, 0))
        dx = int(round(canvas_art * 0.5 - torso_x))
        dy = foot_y - bottom_y

        if fw <= canvas_art:
            dx = max(0, min(canvas_art - fw, dx))
        else:
            print(f"[WARN align_frames_onionskin] frame {idx} width {fw} > canvas {canvas_art}")
            dx = (canvas_art - fw) // 2

        if fh <= canvas_art:
            if dy < 0:
                dy = 0
            elif dy + fh > canvas_art:
                dy = canvas_art - fh
        else:
            print(f"[WARN align_frames_onionskin] frame {idx} height {fh} > canvas {canvas_art}")
            dy = max(canvas_art - fh, min(0, dy))

        can.paste(f, (dx, dy), f)
        aligned.append(can)
    return aligned


def render_onionskin_strip(frames: list[Image.Image], foot_y: int = 60, zoom: int = 5) -> Image.Image:
    """
    Renders a 2-row diagnostic strip:
    Top row = clean crisp frames at exact zoom× nearest
    Bottom row = FrameRonin-style onion-skin overlay (Red prev frame, Blue next frame, Cyan foot baseline)
    """
    if not frames:
        return Image.new("RGB", (256, 256), (36, 40, 48))
    cw, ch = frames[0].size
    zw, zh = cw * zoom, ch * zoom
    n = len(frames)
    out = Image.new("RGB", (n * zw, zh * 2), (38, 42, 50))
    draw = ImageDraw.Draw(out)

    for i, fr in enumerate(frames):
        ox = i * zw
        # Checker tile background for top row
        for yy in range(0, zh, 16):
            for xx in range(ox, ox + zw, 16):
                col = (52, 56, 66) if ((xx // 16 + yy // 16) % 2 == 0) else (62, 66, 76)
                draw.rectangle([xx, yy, min(ox + zw - 1, xx + 15), min(zh - 1, yy + 15)], fill=col)

        fr_z = fr.resize((zw, zh), Image.Resampling.NEAREST)
        out.paste(fr_z, (ox, 0), fr_z)

        # Bottom row onion skin: prev in translucent red, next in translucent blue, current opaque on top
        onion = Image.new("RGBA", (cw, ch), (28, 30, 38, 255))
        prev_f = frames[(i - 1) % n]
        next_f = frames[(i + 1) % n]
        p_arr = np.array(prev_f, dtype=np.uint8)
        n_arr = np.array(next_f, dtype=np.uint8)
        red = np.zeros_like(p_arr)
        red[:, :, 0] = 245
        red[:, :, 1] = 70
        red[:, :, 2] = 70
        red[:, :, 3] = np.where(p_arr[:, :, 3] > 0, 95, 0)
        blue = np.zeros_like(n_arr)
        blue[:, :, 0] = 70
        blue[:, :, 1] = 155
        blue[:, :, 2] = 250
        blue[:, :, 3] = np.where(n_arr[:, :, 3] > 0, 95, 0)
        onion = Image.alpha_composite(onion, Image.fromarray(red))
        onion = Image.alpha_composite(onion, Image.fromarray(blue))
        onion = Image.alpha_composite(onion, fr)
        on_z = onion.resize((zw, zh), Image.Resampling.NEAREST).convert("RGB")
        out.paste(on_z, (ox, zh))

        # Cyan foot baseline ruler
        fy = zh + foot_y * zoom
        draw.line([(ox, fy), (ox + zw - 1, fy)], fill=(70, 230, 220), width=1)
        draw.rectangle([ox, 0, ox + zw - 1, zh * 2 - 1], outline=(88, 94, 108))

    return out


def _hex_to_rgb(hx: str) -> tuple[int, int, int]:
    h = hx.lstrip("#")
    return (int(h[0:2], 16), int(h[2:4], 16), int(h[4:6], 16))


def _srgb_to_lab(rgb: np.ndarray) -> np.ndarray:
    """Converts (..., 3) uint8/float32 sRGB [0..255] to CIE-Lab perceptually uniform space."""
    c = np.clip(rgb.astype(np.float32) / 255.0, 0.0, 1.0)
    lin = np.where(c <= 0.04045, c / 12.92, ((c + 0.055) / 1.055) ** 2.4)
    m = np.array(
        [
            [0.4124564, 0.3575761, 0.1804375],
            [0.2126729, 0.7151522, 0.0721750],
            [0.0193339, 0.1191920, 0.9503041],
        ],
        dtype=np.float32,
    )
    xyz = lin @ m.T
    xyz_ref = np.array([0.95047, 1.00000, 1.08883], dtype=np.float32)
    xr = xyz / xyz_ref
    eps = 216.0 / 24389.0
    kap = 24389.0 / 27.0
    f = np.where(xr > eps, np.cbrt(xr), (kap * xr + 16.0) / 116.0)
    L = 116.0 * f[..., 1] - 16.0
    a = 500.0 * (f[..., 0] - f[..., 1])
    b = 200.0 * (f[..., 1] - f[..., 2])
    return np.stack([L, a, b], axis=-1)


def snap_to_palette(img: Image.Image, palette_hex: list[str]) -> Image.Image:
    """Projects all opaque pixels onto the nearest CIE-Lab color in palette_hex; transparent pixels stay zeroed."""
    arr = np.array(img.convert("RGBA"), dtype=np.uint8)
    fg = arr[:, :, 3] > 0
    if not np.any(fg):
        return Image.fromarray(np.zeros_like(arr))
    pal_rgb = np.array([_hex_to_rgb(hx) for hx in palette_hex], dtype=np.uint8)
    pal_lab = _srgb_to_lab(pal_rgb)

    src_lab = _srgb_to_lab(arr[:, :, :3][fg])
    dists = np.linalg.norm(src_lab[:, None, :] - pal_lab[None, :, :], axis=2)
    idx = np.argmin(dists, axis=1)

    out = np.zeros_like(arr)
    out[:, :, :3][fg] = pal_rgb[idx]
    out[:, :, 3][fg] = 255
    return Image.fromarray(out)
