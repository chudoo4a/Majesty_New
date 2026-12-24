#!/usr/bin/env python3
"""Extract animations from the AI-generated goblin warrior sheet.

Source: art/concepts/goblin_warrior_ai/source_sheet.jpg
(original user file: get_preview_url.jpeg, 880x1168, 4 rows x 4 columns).

Outputs (assets/sprites/goblin_warrior_ai/):
  frames/<anim>_<0..3>.png    transparent frames, 208x256, ground-aligned
  strips/<anim>.png           4-frame horizontal strip (832x256)
  goblin_warrior_ai_sheet.png 4x4 transparent sheet (832x1024) + json
  preview/<anim>.gif          animated preview
  preview/contact.png         contact sheet on dark background
  goblin_warrior_ai.json      metadata (fps, loop, frame count, cell size)

Requirements: Pillow, numpy, opencv-python-headless.
"""
from __future__ import annotations

import json
import shutil
from collections import deque
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC_ORIGINAL = Path("/mnt/c/Users/Grodon/Desktop/goblin_variants/get_preview_url.jpeg")
SRC_LOCAL = ROOT / "art/concepts/goblin_warrior_ai/source_sheet.jpg"
OUT_DIR = ROOT / "assets/sprites/goblin_warrior_ai"

# Grid interior rectangles measured on the 880x1168 source sheet.
# (x0, x1) in source pixels, border lines excluded.
COLS = [(37, 240), (243, 448), (450, 655), (658, 861)]
# (name, y0, y1)
ROWS = [
    ("idle", 25, 274),
    ("walk", 318, 570),
    ("attack", 617, 866),
    ("death", 909, 1145),
]

ANIM_META = {
    "idle": {"fps": 4, "loop": True},
    "walk": {"fps": 8, "loop": True},
    "attack": {"fps": 10, "loop": False},
    "death": {"fps": 6, "loop": False},
}

CELL_W, CELL_H = 208, 256
BASELINE_Y = 244  # ground line inside the output cell


def ensure_source() -> Path:
    if SRC_LOCAL.exists():
        return SRC_LOCAL
    if SRC_ORIGINAL.exists():
        SRC_LOCAL.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(SRC_ORIGINAL, SRC_LOCAL)
        return SRC_LOCAL
    raise FileNotFoundError(f"Source sheet not found: {SRC_ORIGINAL}")


def remove_watermark(cell: np.ndarray) -> np.ndarray:
    """Remove the 'алиса ai' watermark in the bottom-right death frame."""
    hsv = cv2.cvtColor(cell, cv2.COLOR_RGB2HSV)
    v = hsv[:, :, 2].astype(np.int32)
    s = hsv[:, :, 1].astype(np.int32)
    h, w = cell.shape[:2]
    region = np.zeros((h, w), dtype=bool)
    region[186:222, 18:198] = True
    mask = region & (
        ((v > 212) & (s < 28))
        | ((v > 175) & (s < 80) & (cell[:, :, 2] > 110))
    )
    if not mask.any():
        return cell
    m8 = (mask.astype(np.uint8)) * 255
    m8 = cv2.dilate(m8, np.ones((3, 3), np.uint8), iterations=1)
    return cv2.inpaint(cell, m8, 3, cv2.INPAINT_TELEA)


def remove_background(cell: np.ndarray, shadow_threshold: float = 130.0, min_component: int = 24) -> np.ndarray:
    """Flood-fill the flat gray background from the cell border, return RGBA."""
    arr = cell.astype(np.float32)
    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    br = arr.mean(axis=2)
    bgish = ((mx - mn) < 30) & (br > shadow_threshold)
    h, w = bgish.shape

    visited = np.zeros((h, w), dtype=bool)
    dq: deque[tuple[int, int]] = deque()
    for x in range(w):
        for y in (0, h - 1):
            if bgish[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    for y in range(h):
        for x in (0, w - 1):
            if bgish[y, x] and not visited[y, x]:
                visited[y, x] = True
                dq.append((y, x))
    while dq:
        y, x = dq.popleft()
        for dy, dx in ((1, 0), (-1, 0), (0, 1), (0, -1)):
            ny, nx = y + dy, x + dx
            if 0 <= ny < h and 0 <= nx < w and bgish[ny, nx] and not visited[ny, nx]:
                visited[ny, nx] = True
                dq.append((ny, nx))

    mask = ~visited
    # Drop tiny isolated JPEG-noise specks.
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    clean = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= min_component:
            clean |= labels == i
    mask = clean

    # Estimate background color from the reachable gray area.
    bg_pixels = cell[visited]
    bg = np.median(bg_pixels, axis=0).astype(np.float32) if len(bg_pixels) else np.array([205, 206, 200], np.float32)

    # Soft anti-aliased alpha + color decontamination on the boundary.
    alpha = cv2.GaussianBlur(mask.astype(np.uint8) * 255, (0, 0), 0.55).astype(np.float32) / 255.0
    alpha[alpha < 0.03] = 0.0
    alpha[alpha > 0.97] = 1.0
    rgb = arr.copy()
    edge = (alpha > 0.03) & (alpha < 0.97)
    a3 = alpha[edge][:, None]
    rgb[edge] = np.clip((rgb[edge] - (1.0 - a3) * bg) / np.maximum(a3, 0.05), 0, 255)

    rgba = np.dstack([rgb, alpha * 255.0]).astype(np.uint8)
    return rgba


def trim_alpha(rgba: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.where(rgba[:, :, 3] > 8)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def main() -> None:
    src = ensure_source()
    img = Image.open(src).convert("RGB")
    arr = np.array(img)
    print(f"Source: {src} {img.size}")

    frames_dir = OUT_DIR / "frames"
    strips_dir = OUT_DIR / "strips"
    preview_dir = OUT_DIR / "preview"
    for d in (frames_dir, strips_dir, preview_dir):
        d.mkdir(parents=True, exist_ok=True)

    frames_by_anim: dict[str, list[Image.Image]] = {}
    meta_anims: dict[str, dict] = {}

    for row_idx, (anim, y0, y1) in enumerate(ROWS):
        raw_cells: list[np.ndarray] = []
        for col_idx, (x0, x1) in enumerate(COLS):
            cell = arr[y0:y1, x0:x1].copy()
            if anim == "death" and col_idx == 3:
                cell = remove_watermark(cell)
            raw_cells.append(cell)

        # Process background removal first to compute ground line.
        # The last death frame has a dark baked shadow and no visible gray blade,
        # so use a lower threshold there to strip the shadow cleanly.
        if anim == "death":
            rgba_cells = [
                remove_background(c, shadow_threshold=(95.0 if i == 3 else 130.0),
                                  min_component=(80 if i == 3 else 24))
                for i, c in enumerate(raw_cells)
            ]
        else:
            rgba_cells = [remove_background(c) for c in raw_cells]
        bottom = max(trim_alpha(c)[3] for c in rgba_cells)
        shift_y = BASELINE_Y - bottom
        print(f"{anim}: cell={rgba_cells[0].shape[1]}x{rgba_cells[0].shape[0]} bottom={bottom} shift_y={shift_y}")

        frames: list[Image.Image] = []
        for i, rgba in enumerate(rgba_cells):
            canvas = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            frame = Image.fromarray(rgba, "RGBA")
            canvas.alpha_composite(frame, (0, shift_y))
            # Ensure nothing is clipped by the canvas.
            bbox = canvas.getbbox()
            assert bbox is not None, f"empty frame {anim}_{i}"
            assert bbox[0] >= 0 and bbox[1] >= 0 and bbox[2] <= CELL_W and bbox[3] <= CELL_H, bbox
            out_path = frames_dir / f"{anim}_{i}.png"
            canvas.save(out_path)
            frames.append(canvas)

        frames_by_anim[anim] = frames

        # Horizontal strip (same canvas, all 4 frames).
        strip = Image.new("RGBA", (CELL_W * len(frames), CELL_H), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.alpha_composite(f, (i * CELL_W, 0))
        strip.save(strips_dir / f"{anim}.png")

        # Animated preview (disposal=2 so transparency doesn't smear).
        fps = ANIM_META[anim]["fps"]
        loop = 0 if ANIM_META[anim]["loop"] else 1
        gif_frames = []
        for f in frames:
            # Composite onto a neutral light background for the preview.
            bg = Image.new("RGBA", (CELL_W, CELL_H), (38, 42, 36, 255))
            bg.alpha_composite(f)
            gif_frames.append(bg.convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        gif_frames[0].save(
            preview_dir / f"{anim}.gif",
            save_all=True,
            append_images=gif_frames[1:],
            duration=int(1000 / fps),
            loop=loop,
            disposal=2,
            optimize=False,
        )

        meta_anims[anim] = {
            "row": row_idx,
            "frames": len(frames),
            "fps": fps,
            "loop": bool(ANIM_META[anim]["loop"]),
            "files": [f"frames/{anim}_{i}.png" for i in range(len(frames))],
            "strip": f"strips/{anim}.png",
            "gif": f"preview/{anim}.gif",
            "frame_bboxes": [list(f.getbbox()) for f in frames],
        }

    # 4x4 transparent sheet, same layout as the source (rows = animations).
    sheet = Image.new("RGBA", (CELL_W * 4, CELL_H * len(ROWS)), (0, 0, 0, 0))
    for r, (anim, _, _) in enumerate(ROWS):
        for c, f in enumerate(frames_by_anim[anim]):
            sheet.alpha_composite(f, (c * CELL_W, r * CELL_H))
    sheet.save(OUT_DIR / "goblin_warrior_ai_sheet.png")

    # Contact sheet on dark checkerboard.
    pad = 16
    label_w = 90
    contact_w = label_w + 4 * CELL_W + pad
    contact_h = pad + len(ROWS) * CELL_H + pad
    contact = Image.new("RGB", (contact_w, contact_h), (30, 32, 28))
    draw = ImageDraw.Draw(contact)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    except OSError:
        font = ImageFont.load_default()
    for r, (anim, _, _) in enumerate(ROWS):
        y = pad + r * CELL_H
        draw.text((10, y + CELL_H // 2 - 12), anim.upper(), fill=(240, 236, 214), font=font)
        for c, f in enumerate(frames_by_anim[anim]):
            x = label_w + c * CELL_W
            # checkerboard cell background
            for cy in range(0, CELL_H, 16):
                for cx in range(0, CELL_W, 16):
                    color = (52, 56, 48) if ((cx // 16 + cy // 16) % 2 == 0) else (44, 48, 41)
                    draw.rectangle([x + cx, y + cy, x + cx + 15, y + cy + 15], fill=color)
            contact.paste(f, (x, y), f)
    contact.save(preview_dir / "contact.png")

    meta = {
        "name": "goblin_warrior_ai",
        "style": "AI-generated cartoon (source: get_preview_url.jpeg)",
        "source": str(SRC_LOCAL.relative_to(ROOT)),
        "source_grid": {"rows": 4, "cols": 4},
        "cell": [CELL_W, CELL_H],
        "pivot": "bottom-center",
        "pivot_ratio": [0.5, round(BASELINE_Y / CELL_H, 4)],
        "facing": "3/4 front-left (single direction; mirror horizontally for right)",
        "transparent": True,
        "watermark_removed": ["death_3"],
        "animations": meta_anims,
        "order": "row-major, column = frame",
    }
    (OUT_DIR / "goblin_warrior_ai.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Done: {OUT_DIR}")
    for anim, m in meta_anims.items():
        print(f"  {anim}: {m['frames']} frames @ {m['fps']} fps loop={m['loop']} bboxes={m['frame_bboxes']}")


if __name__ == "__main__":
    main()
