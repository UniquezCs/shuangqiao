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
PLAYER_DIR = os.path.join(ROOT, "assets/sprites_2d/player")
NPC_DIR = os.path.join(ROOT, "assets/sprites_2d/npcs")
HTML_PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "pixel_sprite_editor.html")
YARD_EARTH_PATH = os.path.join(ROOT, "assets/sprites_2d/maps/tiles/tile_yard_earth.png")
BACKUP_DIR = "/Users/zhangcong/.gemini/antigravity/brain/cd32d313-bb6d-4cb4-a6e0-f3e14e47bb30/scratch/editor_backups"

CELL_PX = 256
ART_SIZE = 64
UPSCALE = CELL_PX // ART_SIZE  # 4x exact integer NEAREST

LABELS = {
    "player_walk_sheet.png": "主角 · 站立与行走 (Idle + Walk 6f)",
    "player_run_6f_sheet.png": "主角 · 奔跑 (Run 6f, 自动同步 4f)",
    "player_sit_sheet.png": "主角 · 坐姿 (Sit 4向)",
    "player_till_sheet.png": "主角 · 挥锄耕地 (Till 6f)",
    "player_water_sheet.png": "主角 · 铁壶浇水 (Water 6f)",
    "player_harvest_sheet.png": "主角 · 弯镰收割 (Harvest 6f)",
    "father_sheet.png": "NPC · 老陈 (父亲)",
    "sister_sheet.png": "NPC · 陈小雨 (妹妹)",
    "inspector_sheet.png": "NPC · 市容检查员",
    "grandma_sheet.png": "NPC · 王大娘",
    "worker_sheet.png": "NPC · 工人",
    "student_sheet.png": "NPC · 学生",
    "youth_sheet.png": "NPC · 青年",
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


def _extract_palette(art_img: Image.Image, max_colors: int = 28) -> list[str]:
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
        crop = im.convert("RGBA").crop((0, 0, 256, 256)).resize((ART_SIZE, ART_SIZE), Image.Resampling.NEAREST)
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


class SpriteEditorHandler(BaseHTTPRequestHandler):
    def log_message(self, format: str, *args) -> None:  # noqa: A002
        return

    def _send_json(self, code: int, payload: dict) -> None:
        raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(code)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def _send_html(self, path: str) -> None:
        with open(path, "rb") as f:
            raw = f.read()
        self.send_response(HTTPStatus.OK)
        self.send_header("Content-Type", "text/html; charset=utf-8")
        self.send_header("Content-Length", str(len(raw)))
        self.send_header("Cache-Control", "no-store")
        self.end_headers()
        self.wfile.write(raw)

    def do_GET(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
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

        if parsed.path == "/api/sheet":
            qs = urllib.parse.parse_qs(parsed.query)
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
                "art_png_b64": _img_to_b64_png(art_img),
                "palette": _extract_palette(art_img),
                "yard_bg_b64": _get_yard_bg_b64(),
            }
            self._send_json(HTTPStatus.OK, payload)
            return

        self._send_json(HTTPStatus.NOT_FOUND, {"error": "Not found"})

    def do_POST(self) -> None:  # noqa: N802
        parsed = urllib.parse.urlparse(self.path)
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
            if span < 190:
                resp["warning"] = f"注意：Sit 首帧像素高度 {span}px < 190px，可能导致布局测试警告。"

        self._send_json(HTTPStatus.OK, resp)


def main() -> None:
    parser = argparse.ArgumentParser(description="Shuangqiao 1998 Local Pixel Sprite Editor")
    parser.add_argument("--port", type=int, default=8766)
    parser.add_argument("--no-open", action="store_true")
    args = parser.parse_args()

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
