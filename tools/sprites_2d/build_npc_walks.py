#!/usr/bin/env python3
"""Slice, matte, align, and build 4x3 SpriteFrames sheets for Grandma and Xiaoyun NPCs."""
from pathlib import Path
from collections import deque
import numpy as np
from PIL import Image, ImageDraw
from scipy.ndimage import gaussian_filter, label

ROOT = Path("/Users/zhangcong/Project/shuangqiao-town-stories")
ART = Path("/Users/zhangcong/.gemini/antigravity/brain/838e6cd8-9164-4eb1-9300-8adbecd99adf")
OUT_NPCS = ROOT / "assets/sprites_2d/npcs"
OUT_REVIEW = ART / "sprites_2d_review"

CELL = 256
FOOT_Y = 240

SOURCES = {
    "grandma": {
        "idle_src": ART / "grandma_idle_down_strip_final_1796201264141.jpg",
        "idle_pick": [0, 0, 3, 3],
        "walk_src": ART / "grandma_walk_left_strip_1796201024288.jpg",
        "walk_pick": [0, 1, 2, 3],
        "walk_native_dir": "right",
        "target_h": 195,
        "idle_fps": 2.4,
        "walk_fps": 4.6,
        "sheet_name": "grandma_sheet.png",
        "tres_name": "grandma_sprite_frames.tres",
    },
    "student": {
        "idle_src": ART / "student_idle_front_sheet_v2_1796196309160.jpg",
        "idle_pick": [0, 2, 3, 2],
        "walk_src": ART / "student_walk_left_strip_v3_1796201253596.jpg",
        "walk_pick": [0, 1, 3, 1],
        "walk_native_dir": "right",
        "target_h": 182,
        "idle_fps": 2.8,
        "walk_fps": 5.2,
        "sheet_name": "student_sheet.png",
        "tres_name": "student_sprite_frames.tres",
    },
}


def flood_remove_bg(cell: Image.Image) -> Image.Image:
    """Clean outer neutral light-grey (#DCE0E3) flood-fill keying keeping interior eyes/shirt opaque."""
    rgb = np.asarray(cell.convert("RGB"), dtype=np.int16)
    h, w, _ = rgb.shape
    bg_samples = np.concatenate([
        rgb[0:6, 0:6].reshape(-1, 3),
        rgb[0:6, w - 6:w].reshape(-1, 3),
        rgb[h - 6:h, 0:6].reshape(-1, 3),
        rgb[h - 6:h, w - 6:w].reshape(-1, 3),
    ], axis=0)
    bg_med = np.median(bg_samples, axis=0)

    diff = np.linalg.norm(rgb.astype(np.float32) - bg_med[None, None, :], axis=2)
    chroma = rgb.max(axis=2) - rgb.min(axis=2)
    is_bg_cand = (diff < 34.0) & (chroma < 26)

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

    alpha = np.where(visited, 0.0, 255.0).astype(np.float32)
    # Soft 0.7px feather + crisp halo defringe on boundary only
    soft = gaussian_filter(alpha, sigma=0.6)
    alpha = np.where(visited, np.minimum(alpha, soft * 0.4), np.where(soft < 250.0, soft, 255.0))
    out = np.dstack([rgb.clip(0, 255).astype(np.uint8), np.clip(alpha, 0, 255).astype(np.uint8)])
    return Image.fromarray(out, "RGBA")


def split_strip(path: Path) -> list[Image.Image]:
    img = Image.open(path).convert("RGB")
    rgba = flood_remove_bg(img)
    arr = np.asarray(rgba)
    alpha = arr[:, :, 3]
    h, w = alpha.shape

    col_has_fg = (alpha > 28).any(axis=0)
    raw_spans: list[tuple[int, int]] = []
    in_span = False
    start_x = 0
    for x in range(w):
        if col_has_fg[x] and not in_span:
            in_span = True
            start_x = x
        elif not col_has_fg[x] and in_span:
            in_span = False
            raw_spans.append((start_x, x))
    if in_span:
        raw_spans.append((start_x, w))

    # Merge tiny <= 4px interior gaps
    merged_spans: list[tuple[int, int]] = []
    for sp in raw_spans:
        if merged_spans and sp[0] - merged_spans[-1][1] <= 4:
            merged_spans[-1] = (merged_spans[-1][0], sp[1])
        else:
            merged_spans.append(sp)

    # Filter spans and pick the 4 largest figures, sorted left-to-right
    scored: list[tuple[int, int, int]] = []
    for x0, x1 in merged_spans:
        if x1 - x0 < 25:
            continue
        mass = int((alpha[:, x0:x1] > 28).sum())
        if mass >= 1500:
            scored.append((mass, x0, x1))
    scored.sort(key=lambda t: t[0], reverse=True)
    top4 = sorted(scored[:4], key=lambda t: t[1])
    if len(top4) != 4:
        raise RuntimeError(f"Expected 4 separated figures in {path.name}, found {len(top4)}: {merged_spans}")

    frames: list[Image.Image] = []
    for _, x0, x1 in top4:
        sub = arr[:, x0:x1, :].copy()
        lbl, n_comp = label(sub[:, :, 3] > 28)
        if n_comp > 1:
            counts = np.bincount(lbl.ravel())
            keep_mask = counts >= 150
            keep_mask[0] = False
            cleaned = keep_mask[lbl]
            sub[~cleaned, 3] = 0
        frames.append(Image.fromarray(sub, "RGBA"))
    return frames


def tight_bbox(im: Image.Image) -> tuple[int, int, int, int]:
    arr = np.asarray(im)
    ys, xs = np.where(arr[:, :, 3] > 28)
    if len(xs) == 0:
        return (0, 0, im.width, im.height)
    return (int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1)


def fit_to_cell(im: Image.Image, scale: float) -> Image.Image:
    x0, y0, x1, y1 = tight_bbox(im)
    cropped = im.crop((x0, y0, x1, y1))
    nw = max(1, int(round(cropped.width * scale)))
    nh = max(1, int(round(cropped.height * scale)))
    resized = cropped.resize((nw, nh), Image.Resampling.LANCZOS)
    cell = Image.new("RGBA", (CELL, CELL), (0, 0, 0, 0))
    px = (CELL - nw) // 2
    py = FOOT_Y - nh
    cell.alpha_composite(resized, (px, max(4, py)))
    return cell


def write_sprite_frames_tres(path: Path, sheet_rel: str, idle_fps: float, walk_fps: float) -> None:
    lines = [
        '[gd_resource type="SpriteFrames" load_steps=14 format=3]',
        "",
        f'[ext_resource type="Texture2D" path="{sheet_rel}" id="1_sheet"]',
        "",
    ]
    rows = [("idle_down", 0), ("walk_left", 1), ("walk_right", 2)]
    for anim_name, r in rows:
        for c in range(4):
            aid = f"Atlas_{anim_name}_{c}"
            lines += [
                f'[sub_resource type="AtlasTexture" id="{aid}"]',
                'atlas = ExtResource("1_sheet")',
                f"region = Rect2({c * CELL}, {r * CELL}, {CELL}, {CELL})",
                "",
            ]
    lines.append("[resource]")
    anim_blocks = []
    for anim_name, _ in rows:
        fps = idle_fps if anim_name == "idle_down" else walk_fps
        frame_entries = []
        for c in range(4):
            aid = f"Atlas_{anim_name}_{c}"
            frame_entries.append('{\n"duration": 1.0,\n"texture": SubResource("%s")\n}' % aid)
        anim_blocks.append(
            '{\n"frames": ['
            + ", ".join(frame_entries)
            + f'],\n"loop": true,\n"name": &"{anim_name}",\n"speed": {fps:.1f}\n}}'
        )
    lines.append("animations = [" + ", ".join(anim_blocks) + "]")
    path.write_text("\n".join(lines) + "\n", encoding="utf-8")


def main() -> None:
    OUT_NPCS.mkdir(parents=True, exist_ok=True)
    OUT_REVIEW.mkdir(parents=True, exist_ok=True)

    review_sheets: list[tuple[str, Image.Image]] = []
    gif_frames_g: list[Image.Image] = []
    gif_frames_s: list[Image.Image] = []

    for key, cfg in SOURCES.items():
        idle_raw = split_strip(cfg["idle_src"])
        walk_raw = split_strip(cfg["walk_src"])

        # Measure reference standing height from idle frame 0 and walk frame 0 so both rows share coherent height
        ix0, iy0, ix1, iy1 = tight_bbox(idle_raw[cfg["idle_pick"][0]])
        idle_h = max(1, iy1 - iy0)
        idle_scale = cfg["target_h"] / float(idle_h)

        wx0, wy0, wx1, wy1 = tight_bbox(walk_raw[cfg["walk_pick"][0]])
        walk_h = max(1, wy1 - wy0)
        walk_scale = (cfg["target_h"] * 0.99) / float(walk_h)

        row_idle = [fit_to_cell(idle_raw[idx], idle_scale) for idx in cfg["idle_pick"]]
        walk_native = [fit_to_cell(walk_raw[idx], walk_scale) for idx in cfg["walk_pick"]]

        if cfg["walk_native_dir"] == "right":
            row_right = walk_native
            row_left = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in walk_native]
        else:
            row_left = walk_native
            row_right = [f.transpose(Image.Transpose.FLIP_LEFT_RIGHT) for f in walk_native]

        sheet = Image.new("RGBA", (CELL * 4, CELL * 3), (0, 0, 0, 0))
        for r, row_imgs in enumerate((row_idle, row_left, row_right)):
            for c, cell in enumerate(row_imgs):
                sheet.alpha_composite(cell, (c * CELL, r * CELL))

        sheet_path = OUT_NPCS / cfg["sheet_name"]
        sheet.save(sheet_path)
        tres_path = OUT_NPCS / cfg["tres_name"]
        write_sprite_frames_tres(
            tres_path,
            f"res://assets/sprites_2d/npcs/{cfg['sheet_name']}",
            cfg["idle_fps"],
            cfg["walk_fps"],
        )
        print(f"Built {key}: {sheet_path} & {tres_path}")
        review_sheets.append((key, sheet))
        if key == "grandma":
            gif_frames_g = row_left
        else:
            gif_frames_s = row_left

    # Render contact sheet on cream/dark dual checkboard cards
    contact = Image.new("RGBA", (1120, 1660), (244, 238, 228, 255))
    cdraw = ImageDraw.Draw(contact)
    y_cursor = 24
    for key, sheet in review_sheets:
        # Paste 4x3 on light cream card + foot baseline guides
        card = Image.new("RGBA", (1024, 768), (235, 228, 214, 255))
        card.alpha_composite(sheet, (0, 0))
        kdraw = ImageDraw.Draw(card)
        for r in range(3):
            y_base = r * CELL + FOOT_Y
            kdraw.line([(0, y_base), (1024, y_base)], fill=(184, 59, 42, 110), width=1)
        contact.alpha_composite(card, (48, y_cursor))
        cdraw.rectangle([47, y_cursor - 1, 48 + 1025, y_cursor + 769], outline=(44, 34, 30, 255), width=2)
        y_cursor += 810

    contact_out = OUT_REVIEW / "npc_walks_contact_sheet.png"
    contact.save(contact_out)
    print(f"Saved contact sheet: {contact_out}")

    # Side-by-side animated GIF preview (walk_left loop)
    if gif_frames_g and gif_frames_s:
        gif_imgs = []
        for i in range(4):
            fr = Image.new("RGBA", (540, 290), (238, 232, 218, 255))
            fr.alpha_composite(gif_frames_g[i], (12, 16))
            fr.alpha_composite(gif_frames_s[i], (272, 16))
            gif_imgs.append(fr.convert("P", palette=Image.Palette.ADAPTIVE))
        gif_path = OUT_REVIEW / "npc_walks_preview.gif"
        gif_imgs[0].save(gif_path, save_all=True, append_images=gif_imgs[1:], duration=200, loop=0)
        print(f"Saved animated GIF: {gif_path}")


if __name__ == "__main__":
    main()
