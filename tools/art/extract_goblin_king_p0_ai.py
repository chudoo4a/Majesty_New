#!/usr/bin/env python3
"""Extract the new P0 goblin sheets from GoblinKing-assets.zip into AI animation frames.

Sources:
  art/concepts/GoblinKing/P0/goblin_carrier.png  -> assets/sprites/goblin_peon_ai/
      (по решению пользователя это внешность пеона; 4x4, 1254x1254, серый фон + сетка)
      rows: idle, walk, carry, rest
  art/concepts/GoblinKing/P0/goblin_gatherer.png -> assets/sprites/goblin_gatherer_ai/
      rows: idle, walk, gather, rest

Grid lines are at 0 / 313 / 627 / 940 / 1254 px. Each cell is cut inside the grid
(5 px interior margin, 304x304), background is flood-filled from the border and
decontaminated on edges, then frames are scaled to the project's 232x272 cell with
the ground line at y=260 (bottom-center pivot, 3/4 left view).

Outputs per character:
  frames/<anim>_<0..3>.png, strips/<anim>.png, preview/<anim>.gif,
  preview/contact.png, <id>_ai_sheet.png, <id>_ai.json
"""
from __future__ import annotations

import json
import shutil
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC_DIR = ROOT / "art" / "concepts" / "GoblinKing" / "P0"

BOUNDS = [0, 313, 627, 940, 1254]
MARGIN = 5
INNER = 304
CELL_W, CELL_H = 232, 272
BASELINE_Y = 260

CHARACTERS = [
    {
        "id": "goblin_peon_ai",
        "source": "goblin_carrier.png",
        "name": "goblin_peon_ai",
        "rows": [("idle", 4.0), ("walk", 8.0), ("carry", 6.0), ("rest", 4.0)],
        "note": "goblin_carrier.png используется как внешность пеона (решение пользователя).",
        "limitations": [
            "В исходнике нет анимаций атаки, смерти и бегства: только idle, walk, carry и rest.",
            "Кадры даны в одном ракурсе 3/4 влево-вперёд; для движения вправо спрайт зеркалится.",
            "Носильщик (CARRIER) использует те же кадры, что и пеон.",
        ],
    },
    {
        "id": "goblin_gatherer_ai",
        "source": "goblin_gatherer.png",
        "name": "goblin_gatherer_ai",
        "rows": [("idle", 4.0), ("walk", 8.0), ("gather", 6.0), ("rest", 4.0)],
        "note": "Новый собиратель из P0-комплекта GoblinKing.",
        "limitations": [
            "В исходнике нет анимаций атаки, смерти и бега: только idle, walk, gather и rest.",
            "Кадры даны в одном ракурсе 3/4 влево-вперёд; для движения вправо спрайт зеркалится.",
        ],
    },
]


def slice_raw_sheet(path: Path) -> np.ndarray:
    """Return [4 rows, 4 cols, 304, 304, 3] RGB uint8 cells without grid lines."""
    arr = np.array(Image.open(path).convert("RGB"))
    cells = np.zeros((4, 4, INNER, INNER, 3), dtype=np.uint8)
    for r in range(4):
        y0 = BOUNDS[r] + MARGIN
        for c in range(4):
            x0 = BOUNDS[c] + MARGIN
            cells[r, c] = arr[y0:y0 + INNER, x0:x0 + INNER]
    return cells


def remove_background(cell: np.ndarray) -> np.ndarray:
    """Flood-fill the neutral grey backdrop + enclosed flat-grey holes, return RGBA."""
    arr = cell.astype(np.float32)
    h, w, _ = arr.shape
    # Estimate backdrop color from the outer 3px frame of the cell interior.
    border = np.concatenate([
        arr[:3].reshape(-1, 3), arr[-3:].reshape(-1, 3),
        arr[:, :3].reshape(-1, 3), arr[:, -3:].reshape(-1, 3),
    ])
    bg = np.median(border, axis=0)
    dist = np.abs(arr - bg).max(axis=2)
    mx = arr.max(axis=2)
    mn = arr.min(axis=2)
    br = arr.mean(axis=2)
    bgish = (dist < 30.0) & ((mx - mn) < 34.0) & (br > 95.0)

    n, labels, stats, _ = cv2.connectedComponentsWithStats(bgish.astype(np.uint8), 4)
    bg_mask = np.zeros((h, w), dtype=bool)
    for i in range(1, n):
        x = stats[i, cv2.CC_STAT_LEFT]
        y = stats[i, cv2.CC_STAT_TOP]
        bw = stats[i, cv2.CC_STAT_WIDTH]
        bh = stats[i, cv2.CC_STAT_HEIGHT]
        area = stats[i, cv2.CC_STAT_AREA]
        touches = x <= 1 or y <= 1 or x + bw >= w - 1 or y + bh >= h - 1
        comp = labels == i
        if touches:
            bg_mask |= comp
        elif area >= 110:
            # Enclosed hole: only if it is very close to the backdrop color.
            mean_col = arr[comp].mean(axis=0)
            if np.abs(mean_col - bg).max() < 12.0:
                bg_mask |= comp

    mask = ~bg_mask
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    clean = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= 24:
            clean |= labels == i
    mask = clean

    bg_pixels = arr[bg_mask]
    bg_est = np.median(bg_pixels, axis=0).astype(np.float32) if len(bg_pixels) else bg
    alpha = cv2.GaussianBlur(mask.astype(np.uint8) * 255, (0, 0), 0.55).astype(np.float32) / 255.0
    alpha[alpha < 0.03] = 0.0
    alpha[alpha > 0.97] = 1.0
    rgb = arr.copy()
    edge = (alpha > 0.03) & (alpha < 0.97)
    a3 = alpha[edge][:, None]
    rgb[edge] = np.clip((rgb[edge] - (1.0 - a3) * bg_est) / np.maximum(a3, 0.05), 0, 255)
    return np.dstack([rgb, alpha * 255.0]).astype(np.uint8)


def bbox_of(rgba: np.ndarray) -> tuple[int, int, int, int]:
    ys, xs = np.where(rgba[:, :, 3] > 16)
    return int(xs.min()), int(ys.min()), int(xs.max()) + 1, int(ys.max()) + 1


def extract_character(spec: dict) -> None:
    src = SRC_DIR / spec["source"]
    if not src.exists():
        raise FileNotFoundError(src)
    cells = slice_raw_sheet(src)
    rgba_cells: list[list[np.ndarray]] = []
    boxes: list[list[tuple[int, int, int, int]]] = []
    max_h = 1
    max_halfw = 1.0
    cx = INNER / 2.0
    for r in range(4):
        row_rgba: list[np.ndarray] = []
        row_boxes: list[tuple[int, int, int, int]] = []
        for c in range(4):
            rgba = remove_background(cells[r, c])
            x0, y0, x1, y1 = bbox_of(rgba)
            row_rgba.append(rgba)
            row_boxes.append((x0, y0, x1, y1))
            max_h = max(max_h, y1 - y0)
            max_halfw = max(max_halfw, cx - x0, x1 - cx)
        rgba_cells.append(row_rgba)
        boxes.append(row_boxes)

    scale = min(1.0, float(BASELINE_Y - 10) / float(max_h), float(CELL_W / 2 - 6) / max_halfw)
    print(f"{spec['id']}: src={src.name} inner={INNER}x{INNER} max_h={max_h} max_halfw={max_halfw:.1f} scale={scale:.3f}")

    out_dir = ROOT / "assets" / "sprites" / spec["id"]
    if out_dir.exists():
        shutil.rmtree(out_dir)
    frames_dir = out_dir / "frames"
    strips_dir = out_dir / "strips"
    preview_dir = out_dir / "preview"
    for d in (frames_dir, strips_dir, preview_dir):
        d.mkdir(parents=True, exist_ok=True)

    frames_by_anim: dict[str, list[Image.Image]] = {}
    meta_anims: dict[str, dict] = {}

    for r, (anim, fps) in enumerate(spec["rows"]):
        row_bottom = max(b[3] for b in boxes[r])
        frames: list[Image.Image] = []
        for c in range(4):
            raw = Image.fromarray(rgba_cells[r][c], "RGBA")
            new_w = max(1, int(round(INNER * scale)))
            new_h = max(1, int(round(INNER * scale)))
            scaled = raw.resize((new_w, new_h), Image.Resampling.LANCZOS)
            canvas = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            px = int(round(CELL_W * 0.5 - (INNER * 0.5) * scale))
            py = int(round(BASELINE_Y - row_bottom * scale))
            canvas.alpha_composite(scaled, (px, py))
            bbox = canvas.getbbox()
            if bbox is None:
                raise RuntimeError(f"empty frame {spec['id']}/{anim}_{c}")
            frames.append(canvas)
            canvas.save(frames_dir / f"{anim}_{c}.png")
        frames_by_anim[anim] = frames

        strip = Image.new("RGBA", (CELL_W * 4, CELL_H), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.alpha_composite(f, (i * CELL_W, 0))
        strip.save(strips_dir / f"{anim}.png")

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
            loop=0,
            disposal=2,
            optimize=False,
        )

        meta_anims[anim] = {
            "row": r,
            "frames": 4,
            "fps": fps,
            "loop": True,
            "description": f"{anim}: 4 фазы из P0-листа {spec['source']}",
            "files": [f"frames/{anim}_{i}.png" for i in range(4)],
            "strip": f"strips/{anim}.png",
            "gif": f"preview/{anim}.gif",
            "frame_bboxes": [list(f.getbbox()) for f in frames],
        }

    # 4x4 transparent sheet in original row order.
    sheet = Image.new("RGBA", (CELL_W * 4, CELL_H * 4), (0, 0, 0, 0))
    for r, (anim, _fps) in enumerate(spec["rows"]):
        for c, f in enumerate(frames_by_anim[anim]):
            sheet.alpha_composite(f, (c * CELL_W, r * CELL_H))
    sheet.save(out_dir / f"{spec['id']}_sheet.png")

    # Contact sheet on dark checkerboard.
    pad = 16
    label_w = 100
    contact_w = label_w + 4 * CELL_W + pad
    contact_h = pad + 4 * CELL_H + pad
    contact = Image.new("RGB", (contact_w, contact_h), (30, 32, 28))
    draw = ImageDraw.Draw(contact)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    except OSError:
        font = ImageFont.load_default()
    for r, (anim, _fps) in enumerate(spec["rows"]):
        y = pad + r * CELL_H
        draw.text((10, y + CELL_H // 2 - 12), anim.upper(), fill=(240, 236, 214), font=font)
        for c, f in enumerate(frames_by_anim[anim]):
            x = label_w + c * CELL_W
            for cy in range(0, CELL_H, 16):
                for cx2 in range(0, CELL_W, 16):
                    color = (52, 56, 48) if ((cx2 // 16 + cy // 16) % 2 == 0) else (44, 48, 41)
                    draw.rectangle([x + cx2, y + cy, x + cx2 + 15, y + cy + 15], fill=color)
            contact.paste(f, (x, y), f)
    contact.save(preview_dir / "contact.png")

    meta = {
        "name": spec["name"],
        "style": "AI-generated cartoon (GoblinKing P0-комплект, 25.12.2026)",
        "source": str(src.relative_to(ROOT)),
        "source_grid": {"rows": 4, "cols": 4, "bounds": BOUNDS, "inner": INNER},
        "cell": [CELL_W, CELL_H],
        "pivot": "bottom-center",
        "pivot_ratio": [0.5, round(BASELINE_Y / CELL_H, 4)],
        "transparent": True,
        "watermark_removed": [],
        "animations": meta_anims,
        "note": spec["note"],
        "limitations": spec["limitations"],
        "order": "row-major, column = frame",
    }
    (out_dir / f"{spec['id']}.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"  -> {out_dir.relative_to(ROOT)} ({sum(len(v) for v in meta_anims.values())} frames)")


def main() -> None:
    for spec in CHARACTERS:
        extract_character(spec)


if __name__ == "__main__":
    main()
