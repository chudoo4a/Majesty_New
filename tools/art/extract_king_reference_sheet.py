#!/usr/bin/env python3
"""Extract the Goblin King reference sheet into a clean transparent sprite sheet.

The AI image model is unavailable (empty OpenCode API balance), so this script
performs the "artist" step procedurally: cuts the 3x2 reference sheet
(art/references/king/01_reference.jpeg) into six 256x256 RGBA frames, removes
the sage-green background and writes a labelled preview plus metadata.

Outputs:
  art/generated/king/frames/<name>.png
  art/generated/king/king_sheet_from_reference.png
  art/generated/king/king_sheet_from_reference.json
  art/generated/king/king_sheet_from_reference_preview.png
"""
from __future__ import annotations

import json
import statistics
from collections import deque
from pathlib import Path

from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "references" / "king" / "01_reference.jpeg"
OUT_DIR = ROOT / "art" / "generated" / "king"
FRAMES_DIR = OUT_DIR / "frames"

GRID_COLS = 3
GRID_ROWS = 2
CELL = 256

# Row-major frame ids matching the 3x2 reference (top: cushion, bottom: stretcher)
FRAME_NAMES = [
    "cushion_calm",
    "cushion_cheer",
    "cushion_smug",
    "stretcher_angry",
    "stretcher_smug",
    "stretcher_happy",
]
FRAME_POSES = [
    "seated on cushion, content smile",
    "seated on cushion, raised fist cheer",
    "seated on cushion, hands clasped, smug smile",
    "on wooden stretcher with goblin bearers, angry grimace",
    "on wooden stretcher with goblin bearers, smug grin",
    "on wooden stretcher with goblin bearers, happy smile",
]

BG_TOL = 38        # exterior flood-fill tolerance (Manhattan RGB distance)
INNER_TOL = 28     # enclosed shadow/bg blobs left inside the silhouette
INNER_MIN_AREA = 80


def _median_bg(panel: Image.Image) -> tuple[int, int, int]:
    px = panel.load()
    w, h = panel.size
    samples: list[tuple[int, int, int]] = []
    for x in range(0, w, 3):
        for y in (0, 1, 2, 3, h - 4, h - 3, h - 2, h - 1):
            samples.append(px[x, y])
    for y in range(0, h, 3):
        for x in (0, 1, 2, 3, w - 4, w - 3, w - 2, w - 1):
            samples.append(px[x, y])
    # Sage-green background is bright and green-dominant; ignore dark props/skin edges
    bg = [s for s in samples if s[1] >= 120 and s[0] >= 100 and s[1] > s[2]]
    if not bg:
        bg = samples
    return (
        int(round(statistics.median(s[0] for s in bg))),
        int(round(statistics.median(s[1] for s in bg))),
        int(round(statistics.median(s[2] for s in bg))),
    )


def remove_background(panel: Image.Image) -> Image.Image:
    w, h = panel.size
    px = panel.load()
    bg = _median_bg(panel)

    def dist(x: int, y: int) -> int:
        r, g, b = px[x, y]
        return abs(r - bg[0]) + abs(g - bg[1]) + abs(b - bg[2])

    def is_bg_like(x: int, y: int) -> bool:
        # Either close to the sampled background colour, or a soft ground
        # shadow: same desaturated green-grey hue, just darker (sage * ~0.8).
        if dist(x, y) <= BG_TOL:
            return True
        r, g, b = px[x, y]
        if g < 50 or g < r or g <= b:
            return False
        sat = (g - b) / max(1, g)
        return sat <= 0.33 and abs(r - g) <= 0.16 * g and g <= bg[1] + 8

    bgmask = bytearray(w * h)
    q: deque[tuple[int, int]] = deque()

    def seed(x: int, y: int) -> None:
        if not bgmask[y * w + x] and is_bg_like(x, y):
            bgmask[y * w + x] = 1
            q.append((x, y))

    for x in range(w):
        seed(x, 0)
        seed(x, h - 1)
    for y in range(h):
        seed(0, y)
        seed(w - 1, y)
    while q:
        x, y = q.popleft()
        if x > 0:
            seed(x - 1, y)
        if x + 1 < w:
            seed(x + 1, y)
        if y > 0:
            seed(x, y - 1)
        if y + 1 < h:
            seed(x, y + 1)

    # Remove enclosed bg-like blobs (soft ground shadows that the exterior fill
    # cannot reach because a darker gradient ring surrounds them).
    seen = bytearray(w * h)
    for y in range(h):
        for x in range(w):
            i = y * w + x
            if bgmask[i] or seen[i] or not is_bg_like(x, y):
                continue
            comp: list[tuple[int, int]] = []
            cq: deque[tuple[int, int]] = deque([(x, y)])
            seen[i] = 1
            while cq:
                cx, cy = cq.popleft()
                comp.append((cx, cy))
                for nx, ny in ((cx - 1, cy), (cx + 1, cy), (cx, cy - 1), (cx, cy + 1)):
                    if 0 <= nx < w and 0 <= ny < h:
                        ni = ny * w + nx
                        if not seen[ni] and not bgmask[ni] and is_bg_like(nx, ny):
                            seen[ni] = 1
                            cq.append((nx, ny))
            if len(comp) >= INNER_MIN_AREA:
                for cx, cy in comp:
                    bgmask[cy * w + cx] = 1

    alpha = Image.new("L", (w, h), 255)
    ap = alpha.load()
    for y in range(h):
        row = y * w
        for x in range(w):
            if bgmask[row + x]:
                ap[x, y] = 0
    out = panel.convert("RGBA")
    out.putalpha(alpha)
    return out


def preview_font(size: int, bold: bool = False):
    candidates = [
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf" if bold else "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
        "C:/Windows/Fonts/arialbd.ttf" if bold else "C:/Windows/Fonts/arial.ttf",
        "C:/Windows/Fonts/segoeui.ttf",
    ]
    for path in candidates:
        try:
            return ImageFont.truetype(path, size)
        except Exception:
            continue
    return ImageFont.load_default()


def main() -> None:
    if not SRC.exists():
        raise SystemExit(f"reference not found: {SRC}")
    im = Image.open(SRC).convert("RGB")
    W, H = im.size
    pw, ph = W // GRID_COLS, H // GRID_ROWS
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    FRAMES_DIR.mkdir(parents=True, exist_ok=True)

    sheet = Image.new("RGBA", (CELL * GRID_COLS, CELL * GRID_ROWS), (0, 0, 0, 0))
    frames_meta = []
    for idx, name in enumerate(FRAME_NAMES):
        r, c = divmod(idx, GRID_COLS)
        panel = im.crop((c * pw, r * ph, (c + 1) * pw, (r + 1) * ph))
        cutout = remove_background(panel)
        # Keep the original framing so all six poses share one scale/pivot.
        cell_img = cutout.resize((CELL, CELL), Image.LANCZOS)
        cell_img.save(FRAMES_DIR / f"{name}.png")
        sheet.alpha_composite(cell_img, (c * CELL, r * CELL))
        frames_meta.append({
            "index": idx,
            "row": r,
            "col": c,
            "name": name,
            "pose": FRAME_POSES[idx],
        })

    sheet_path = OUT_DIR / "king_sheet_from_reference.png"
    sheet.save(sheet_path)

    meta = {
        "name": "king_reference_sheet",
        "source": "extracted procedurally from reference (AI image generation unavailable: empty OpenCode API balance)",
        "source_reference": "art/references/king/01_reference.jpeg",
        "category": "king",
        "cell": [CELL, CELL],
        "grid": [GRID_COLS, GRID_ROWS],
        "columns": [f"col_{i}" for i in range(GRID_COLS)],
        "rows": ["cushion", "stretcher"],
        "pivot": "bottom-center",
        "pivot_ratio": [0.5, 0.95],
        "transparent": True,
        "order": "row-major",
        "frames": frames_meta,
    }
    (OUT_DIR / "king_sheet_from_reference.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )

    # Labelled preview on the project's dark-green backdrop (2x cells).
    scale = 2
    cs = CELL * scale
    margin_left = 130
    margin_top = 46
    margin_right = 24
    margin_bottom = 28
    pw2 = margin_left + GRID_COLS * cs + margin_right
    ph2 = margin_top + GRID_ROWS * cs + margin_bottom
    prev = Image.new("RGBA", (pw2, ph2), (30, 38, 32, 255))
    pd = ImageDraw.Draw(prev)
    for r in range(GRID_ROWS):
        for c in range(GRID_COLS):
            x0 = margin_left + c * cs
            y0 = margin_top + r * cs
            if (r + c) % 2 == 0:
                pd.rectangle((x0, y0, x0 + cs, y0 + cs), fill=(39, 48, 41, 255))
    big = sheet.resize((GRID_COLS * cs, GRID_ROWS * cs), Image.LANCZOS)
    prev.alpha_composite(big, (margin_left, margin_top))
    pd = ImageDraw.Draw(prev)
    f_title = preview_font(17, bold=True)
    f_small = preview_font(14, bold=True)
    for idx, name in enumerate(FRAME_NAMES):
        r, c = divmod(idx, GRID_COLS)
        x0 = margin_left + c * cs
        y0 = margin_top + r * cs
        pd.rectangle((x0, y0, x0 + cs, y0 + 26), fill=(22, 28, 24, 200))
        pd.text((x0 + 8, y0 + 5), name, fill=(235, 225, 190, 255), font=f_small)
    for c in range(GRID_COLS + 1):
        x = margin_left + c * cs
        pd.line((x, margin_top, x, margin_top + GRID_ROWS * cs), fill=(70, 86, 72, 255), width=1)
    for r in range(GRID_ROWS + 1):
        y = margin_top + r * cs
        pd.line((margin_left, y, margin_left + GRID_COLS * cs, y), fill=(70, 86, 72, 255), width=1)
    pd.text((margin_left, 14), "King reference sheet  -  3x2 frames, 256x256 cells, RGBA transparent", fill=(235, 235, 210, 255), font=f_title)
    for r, row_name in enumerate(("cushion", "stretcher")):
        cy = margin_top + r * cs + cs // 2
        pd.text((margin_left // 2, cy), row_name, fill=(230, 235, 210, 255), font=f_small, anchor="mm")
    prev.convert("RGB").save(OUT_DIR / "king_sheet_from_reference_preview.png")

    print(f"saved sheet: {sheet_path} ({sheet.size[0]}x{sheet.size[1]})")
    print(f"saved frames: {FRAMES_DIR} ({len(FRAME_NAMES)})")
    print(f"saved preview: {OUT_DIR / 'king_sheet_from_reference_preview.png'} ({prev.size[0]}x{prev.size[1]})")


if __name__ == "__main__":
    main()
