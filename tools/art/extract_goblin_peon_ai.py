#!/usr/bin/env python3
"""Extract animations from the AI-generated goblin peon sheet (peon.png, 1024x1024).

Source: art/concepts/goblin_peon_ai/source_sheet.png (user file peon.png).
4 rows x 4 columns, thin dark grid lines at 255/511/767 px.

Rows:
  0: idle   — standing idle, subtle breathing
  1: walk   — walking cycle
  2: attack — guard/crouch -> punch
  3: rest   — second standing/rest pose, subtle sway

Outputs in assets/sprites/goblin_peon_ai/:
  frames/<anim>_<i>.png    transparent frames, 232x272, ground-aligned
  strips/<anim>.png        horizontal strip
  preview/<anim>.gif       animated preview on dark background
  preview/contact.png      contact sheet
  goblin_peon_ai_sheet.png 4x4 transparent sheet (original row order)
  goblin_peon_ai.json      metadata

Requirements: Pillow, numpy, opencv-python-headless.
"""
from __future__ import annotations

import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art/concepts/goblin_peon_ai/source_sheet.png"
OUT_DIR = ROOT / "assets/sprites/goblin_peon_ai"
CELL_W, CELL_H = 232, 272
BASELINE_Y = 260

# Cell interiors (grid lines at 255-256, 511-512, 767-768 excluded).
COLS = [(2, 254), (258, 510), (514, 766), (770, 1022)]
ROWS = [
    ("idle", 2, 254),
    ("walk", 258, 510),
    ("attack", 514, 766),
    ("rest", 770, 1022),
]
FPS = {"idle": 4.0, "walk": 8.0, "attack": 8.0, "rest": 4.0}
LOOP = {"idle": True, "walk": True, "attack": True, "rest": True}
DESCRIPTIONS = {
    "idle": "Стойка: лёгкое покачивание и дыхание (4 кадра)",
    "walk": "Ходьба: 4 фазы шага (4 кадра)",
    "attack": "Атака: стойка/замах → удар кулаком (4 кадра)",
    "rest": "Спокойная стойка/отдых: второй вариант idle (4 кадра)",
}


def remove_background(cell: np.ndarray, bg_threshold: float = 130.0,
                      enclosed_bg_min: int = 150, min_component: int = 24) -> np.ndarray:
    arr = cell.astype(np.float32)
    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    br = arr.mean(axis=2)
    bgish = ((mx - mn) < 30) & (br > bg_threshold)
    h, w = bgish.shape

    n, labels, stats, _ = cv2.connectedComponentsWithStats(bgish.astype(np.uint8), 4)
    bg_mask = np.zeros((h, w), dtype=bool)
    for i in range(1, n):
        left = stats[i, cv2.CC_STAT_LEFT]
        top = stats[i, cv2.CC_STAT_TOP]
        width = stats[i, cv2.CC_STAT_WIDTH]
        height = stats[i, cv2.CC_STAT_HEIGHT]
        area = stats[i, cv2.CC_STAT_AREA]
        touches = left == 0 or top == 0 or left + width == w or top + height == h
        if touches or area >= enclosed_bg_min:
            bg_mask |= labels == i

    mask = ~bg_mask
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    clean = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= min_component:
            clean |= labels == i
    mask = clean

    bg_pixels = cell[bg_mask]
    bg = np.median(bg_pixels, axis=0).astype(np.float32) if len(bg_pixels) else np.array([162, 162, 151], np.float32)

    alpha = cv2.GaussianBlur(mask.astype(np.uint8) * 255, (0, 0), 0.55).astype(np.float32) / 255.0
    alpha[alpha < 0.03] = 0.0
    alpha[alpha > 0.97] = 1.0
    rgb = arr.copy()
    edge = (alpha > 0.03) & (alpha < 0.97)
    a3 = alpha[edge][:, None]
    rgb[edge] = np.clip((rgb[edge] - (1.0 - a3) * bg) / np.maximum(a3, 0.05), 0, 255)
    return np.dstack([rgb, alpha * 255.0]).astype(np.uint8)


def trim_alpha(rgba: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.where(rgba[:, :, 3] > 8)
    return int(xs.min()), int(ys.min()), int(xs.max()), int(ys.max())


def main() -> None:
    img = Image.open(SRC).convert("RGB")
    arr = np.array(img)
    print(f"Source: {SRC} {img.size}")
    frames_dir = OUT_DIR / "frames"
    strips_dir = OUT_DIR / "strips"
    preview_dir = OUT_DIR / "preview"
    for d in (frames_dir, strips_dir, preview_dir):
        d.mkdir(parents=True, exist_ok=True)

    frames_by_anim: dict[str, list[Image.Image]] = {}
    meta_anims: dict[str, dict] = {}

    for row_idx, (anim, y0, y1) in enumerate(ROWS):
        raw_cells = [arr[y0:y1, x0:x1].copy() for x0, x1 in COLS]
        rgba_cells = [remove_background(c) for c in raw_cells]
        bottom = max(trim_alpha(c)[3] for c in rgba_cells)
        shift_y = BASELINE_Y - bottom
        print(f"  {anim}: cell={rgba_cells[0].shape[1]}x{rgba_cells[0].shape[0]} bottom={bottom} shift_y={shift_y}")

        frames: list[Image.Image] = []
        for i, rgba in enumerate(rgba_cells):
            canvas = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            canvas.alpha_composite(Image.fromarray(rgba, "RGBA"), (0, shift_y))
            bbox = canvas.getbbox()
            assert bbox is not None, f"empty frame peon/{anim}_{i}"
            assert bbox[0] >= 0 and bbox[1] >= 0 and bbox[2] <= CELL_W and bbox[3] <= CELL_H, (anim, i, bbox)
            canvas.save(frames_dir / f"{anim}_{i}.png")
            frames.append(canvas)
        frames_by_anim[anim] = frames

        strip = Image.new("RGBA", (CELL_W * len(frames), CELL_H), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.alpha_composite(f, (i * CELL_W, 0))
        strip.save(strips_dir / f"{anim}.png")

        fps = FPS[anim]
        loop = LOOP[anim]
        gif_frames = []
        for f in frames:
            bg = Image.new("RGBA", (CELL_W, CELL_H), (38, 42, 36, 255))
            bg.alpha_composite(f)
            gif_frames.append(bg.convert("P", palette=Image.Palette.ADAPTIVE, colors=128))
        gif_frames[0].save(
            preview_dir / f"{anim}.gif",
            save_all=True,
            append_images=gif_frames[1:],
            duration=int(1000 / fps),
            loop=0 if loop else 1,
            disposal=2,
            optimize=False,
        )

        meta_anims[anim] = {
            "row": row_idx,
            "frames": len(frames),
            "fps": fps,
            "loop": loop,
            "description": DESCRIPTIONS[anim],
            "files": [f"frames/{anim}_{i}.png" for i in range(len(frames))],
            "strip": f"strips/{anim}.png",
            "gif": f"preview/{anim}.gif",
            "frame_bboxes": [list(f.getbbox()) for f in frames],
        }

    # 4x4 transparent sheet in original row order.
    sheet = Image.new("RGBA", (CELL_W * 4, CELL_H * len(ROWS)), (0, 0, 0, 0))
    for r, (anim, _, _) in enumerate(ROWS):
        for c, f in enumerate(frames_by_anim[anim]):
            sheet.alpha_composite(f, (c * CELL_W, r * CELL_H))
    sheet.save(OUT_DIR / "goblin_peon_ai_sheet.png")

    # Contact sheet on dark checkerboard.
    pad = 16
    label_w = 100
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
            for cy in range(0, CELL_H, 16):
                for cx in range(0, CELL_W, 16):
                    color = (52, 56, 48) if ((cx // 16 + cy // 16) % 2 == 0) else (44, 48, 41)
                    draw.rectangle([x + cx, y + cy, x + cx + 15, y + cy + 15], fill=color)
            contact.paste(f, (x, y), f)
    contact.save(preview_dir / "contact.png")

    meta = {
        "name": "goblin_peon_ai",
        "style": "AI-generated cartoon (same family as goblin_warrior_ai / archer / drummer)",
        "source": str(SRC.relative_to(ROOT)),
        "source_grid": {"rows": 4, "cols": 4},
        "cell": [CELL_W, CELL_H],
        "pivot": "bottom-center",
        "pivot_ratio": [0.5, round(BASELINE_Y / CELL_H, 4)],
        "transparent": True,
        "watermark_removed": [],
        "animations": meta_anims,
        "limitations": [
            "В исходнике нет анимации смерти и переноски: только idle, walk, attack и второй вариант стойки (rest).",
            "Кадры ряда attack: три кадра стойки/замаха и один удар кулаком — удар приходится на последний кадр.",
            "Персонаж смотрит в 3/4 влево-вперёд; для движения вправо спрайт нужно зеркалить.",
        ],
        "order": "row-major, column = frame",
    }
    (OUT_DIR / "goblin_peon_ai.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Done: {OUT_DIR}")
    for anim, m in meta_anims.items():
        print(f"  {anim}: {m['frames']} frames @ {m['fps']} fps loop={m['loop']} bboxes={m['frame_bboxes']}")


if __name__ == "__main__":
    main()
