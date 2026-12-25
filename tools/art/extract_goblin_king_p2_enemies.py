#!/usr/bin/env python3
"""Extract P2 enemy concepts from GoblinKing-assets.zip into 4x8 enemy sprite sheets.

Sources: art/concepts/GoblinKing/P2/{giant_rat,bandit_archer,brute,wild_boar,forest_spider,road_raider}.png
Outputs: assets/sprites/enemies/<enemy_id>/<enemy_id>_sheet.png (+ preview and JSON metadata update)

The P2 files are single 1254x1254 concept illustrations on a flat grey backdrop,
not animation sheets. Each concept is cut out, scaled to the cell size and placed
into all 32 cells (4 directions x 8 action rows) so the game's existing enemy
renderer uses the new art. Right-facing column is mirrored; the other columns use
the original front/left-facing concept.
"""
from __future__ import annotations

import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = ROOT / "art" / "concepts" / "GoblinKing" / "P2"
ENEMY_ROOT = ROOT / "assets" / "sprites" / "enemies"

ENEMIES = [
    ("giant_rat", "enemy_rat", 64),
    ("bandit_archer", "enemy_archer", 64),
    ("brute", "enemy_brute", 80),
    ("wild_boar", "enemy_wild_boar", 64),
    ("forest_spider", "enemy_forest_spider", 64),
    ("road_raider", "enemy_road_raider", 64),
]
COLS = ["down", "left", "right", "up"]
ROWS = ["idle", "move", "run", "attack", "shot", "sniff", "flee", "rest"]


def remove_background(img: Image.Image) -> Image.Image:
    arr = np.array(img.convert("RGB")).astype(np.float32)
    h, w, _ = arr.shape
    border = np.concatenate([
        arr[:6].reshape(-1, 3), arr[-6:].reshape(-1, 3),
        arr[:, :6].reshape(-1, 3), arr[:, -6:].reshape(-1, 3),
    ])
    bg = np.median(border, axis=0)
    dist = np.abs(arr - bg).max(axis=2)
    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    br = arr.mean(axis=2)
    bgish = (dist < 32.0) & ((mx - mn) < 34.0) & (br > 105.0)

    n, labels, stats, _ = cv2.connectedComponentsWithStats(bgish.astype(np.uint8), 4)
    bg_mask = np.zeros((h, w), dtype=bool)
    for i in range(1, n):
        x = stats[i, cv2.CC_STAT_LEFT]
        y = stats[i, cv2.CC_STAT_TOP]
        bw = stats[i, cv2.CC_STAT_WIDTH]
        bh = stats[i, cv2.CC_STAT_HEIGHT]
        area = stats[i, cv2.CC_STAT_AREA]
        comp = labels == i
        touches = x <= 2 or y <= 2 or x + bw >= w - 2 or y + bh >= h - 2
        if touches:
            bg_mask |= comp
        elif area >= 120:
            mean_col = arr[comp].mean(axis=0)
            if np.abs(mean_col - bg).max() < 14.0:
                bg_mask |= comp

    mask = ~bg_mask
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    clean = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= 40:
            clean |= labels == i
    mask = clean

    bg_pixels = arr[bg_mask]
    bg_est = np.median(bg_pixels, axis=0).astype(np.float32) if len(bg_pixels) else bg
    alpha = cv2.GaussianBlur(mask.astype(np.uint8) * 255, (0, 0), 0.7).astype(np.float32) / 255.0
    alpha[alpha < 0.03] = 0.0
    alpha[alpha > 0.97] = 1.0
    rgb = arr.copy()
    edge = (alpha > 0.03) & (alpha < 0.97)
    a3 = alpha[edge][:, None]
    rgb[edge] = np.clip((rgb[edge] - (1.0 - a3) * bg_est) / np.maximum(a3, 0.05), 0, 255)
    return Image.fromarray(np.dstack([rgb, alpha * 255.0]).astype(np.uint8), "RGBA")


def make_cell(sprite: Image.Image, cell: int) -> Image.Image:
    bbox = sprite.getbbox()
    if bbox is not None:
        sprite = sprite.crop(bbox)
    bottom_y = int(round(cell * 0.90))
    max_w = cell - 6
    max_h = max(8, bottom_y - 3)
    scale = min(float(max_w) / sprite.width, float(max_h) / sprite.height)
    nw = max(1, int(round(sprite.width * scale)))
    nh = max(1, int(round(sprite.height * scale)))
    scaled = sprite.resize((nw, nh), Image.Resampling.LANCZOS)
    canvas = Image.new("RGBA", (cell, cell), (0, 0, 0, 0))
    x = (cell - nw) // 2
    y = bottom_y - nh
    canvas.alpha_composite(scaled, (x, y))
    return canvas


def build_preview(sheet: Image.Image, cell: int, enemy_id: str) -> Image.Image:
    cell2 = cell * 2
    left = 80
    top = 40
    w = left + 4 * cell2
    h = top + 8 * cell2
    prev = Image.new("RGB", (w, h), (34, 38, 32))
    draw = ImageDraw.Draw(prev)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 16)
    except OSError:
        font = ImageFont.load_default()
    for c, name in enumerate(COLS):
        draw.text((left + c * cell2 + cell2 // 2 - 28, 10), name, fill=(230, 226, 204), font=font)
    for r, name in enumerate(ROWS):
        draw.text((8, top + r * cell2 + cell2 // 2 - 8), name, fill=(230, 226, 204), font=font)
        for c in range(4):
            src = sheet.crop((c * cell, r * cell, (c + 1) * cell, (r + 1) * cell))
            enlarged = src.resize((cell2, cell2), Image.Resampling.NEAREST)
            prev.paste(enlarged, (left + c * cell2, top + r * cell2), enlarged)
    return prev


def main() -> None:
    for src_name, enemy_id, cell in ENEMIES:
        src = SRC_DIR / f"{src_name}.png"
        if not src.exists():
            raise FileNotFoundError(src)
        cut = remove_background(Image.open(src))
        cell_img = make_cell(cut, cell)
        mirrored = cell_img.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
        # columns: down, left, right (mirrored), up
        col_imgs = [cell_img, cell_img, mirrored, cell_img]
        sheet = Image.new("RGBA", (cell * 4, cell * 8), (0, 0, 0, 0))
        for c in range(4):
            for r in range(8):
                sheet.alpha_composite(col_imgs[c], (c * cell, r * cell))
        out_dir = ENEMY_ROOT / enemy_id
        out_dir.mkdir(parents=True, exist_ok=True)
        sheet.save(out_dir / f"{enemy_id}_sheet.png")
        prev = build_preview(sheet, cell, enemy_id)
        prev.save(out_dir / f"{enemy_id}_preview.png")
        meta_path = out_dir / f"{enemy_id}_sheet.json"
        meta: dict = {}
        if meta_path.exists():
            meta = json.loads(meta_path.read_text(encoding="utf-8"))
        meta.update({
            "name": enemy_id,
            "category": "enemies",
            "style": "AI-generated cartoon (GoblinKing P2 concept)",
            "source": f"art/concepts/GoblinKing/P2/{src_name}.png",
            "cell": [cell, cell],
            "columns": COLS,
            "rows": ROWS,
            "grid": [4, 8],
            "pivot": "bottom-center",
            "pivot_ratio": [0.5, 0.89],
            "transparent": True,
            "order": "row-major, column = facing, row = action",
            "notes": "Single-view concept cutout repeated across cells; right column is mirrored. Replace with generated animation frames later if needed.",
        })
        meta_path.write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
        print(f"{enemy_id}: {src_name} -> {cell}x{cell} cell, sheet {sheet.size}")


if __name__ == "__main__":
    main()
