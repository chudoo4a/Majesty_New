#!/usr/bin/env python3
"""Extract animations from the AI-generated goblin archer and drummer sheets.

Sources (user files, copied into art/concepts/):
  art/concepts/goblin_archer_ai/source_sheet.jpg   (Лучник.jpeg, 880x1184)
  art/concepts/goblin_drummer_ai/source_sheet.jpg  (Барабанщик.jpeg, 880x1184)

Outputs for each character in assets/sprites/<id>/:
  frames/<anim>_<i>.png    transparent frames, 232x272, ground-aligned
  strips/<anim>.png        horizontal strip
  preview/<anim>.gif       animated preview on dark background
  preview/contact.png      contact sheet
  <id>_sheet.png           4x4 transparent sheet (original row order)
  <id>.json                metadata (fps, loop, descriptions, limitations)

Requirements: Pillow, numpy, opencv-python-headless.
"""
from __future__ import annotations

import json
from collections import deque
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
CELL_W, CELL_H = 232, 272
BASELINE_Y = 260

CONFIGS = [
    {
        "id": "goblin_archer_ai",
        "source": ROOT / "art/concepts/goblin_archer_ai/source_sheet.jpg",
        "bg_threshold": 135.0,
        "enclosed_bg_min": 150,
        "watermark": {"row": 3, "col": 3, "mode": "color", "region": (175, 240, 15, 195)},
        "cols": [(6, 227), (230, 447), (450, 666), (669, 879)],
        "rows": [
            ("aim", 5, 257),
            ("draw", 305, 565),
            ("release", 614, 874),
            ("shoot", 921, 1176),
        ],
        "fps": {"aim": 4, "draw": 4, "release": 5, "shoot": 6},
        "loop": {"aim": True, "draw": True, "release": True, "shoot": False},
        "descriptions": {
            "aim": "Прицеливание: лук натянут, 4 кадра лёгкого покачивания",
            "draw": "Натяжение тетивы / удержание прицела (4 кадра)",
            "release": "Выпуск стрелы, последний кадр — опускание лука (4 кадра)",
            "shoot": "Выстрел с переходом в стойку: прицел → выпуск → стойка (4 кадра)",
            "idle": "Стойка без лука — 1 кадр из 4-го ряда (последний кадр shoot)",
        },
        "extra_idle_from": ("shoot", 3),
        "notes": [
            "В исходнике нет ходьбы и смерти: ряды 0–2 — варианты прицеливания, ряд 3 — выстрел с переходом в стойку.",
            "Стойка без лука существует только одним кадром (4-й ряд, 4-й столбец).",
            "Лук и стрела направлены вправо; для движения влево спрайт нужно зеркалить.",
        ],
    },
    {
        "id": "goblin_drummer_ai",
        "source": ROOT / "art/concepts/goblin_drummer_ai/source_sheet.jpg",
        "bg_threshold": 120.0,
        "enclosed_bg_min": 150,
        "watermark": {"row": 3, "col": 3, "mode": "tophat", "region": (180, 232, 25, 200)},
        "cols": [(11, 218), (223, 434), (438, 648), (653, 861)],
        "rows": [
            ("idle", 3, 261),
            ("drum", 308, 568),
            ("march", 618, 875),
            ("death", 922, 1166),
        ],
        "fps": {"idle": 4, "drum": 6, "march": 8, "death": 6},
        "loop": {"idle": True, "drum": True, "march": True, "death": False},
        "descriptions": {
            "idle": "Стойка с барабаном и палочкой, лёгкое покачивание (4 кадра)",
            "drum": "Барабанный бой палочками (4 кадра; в 4-м кадре в левой руке кинжал — особенность исходника)",
            "march": "Марш/бег с барабаном (4 кадра; в 1-м кадре вместо кинжала молоток — особенность исходника)",
            "death": "Удар кинжалом → падение → лежит (4 кадра; барабан исчезает в кадрах 2–4)",
        },
        "notes": [
            "Барабан и кинжал местами пропадают/меняются между кадрами — это артефакты исходной генерации.",
            "Отдельной атаки без падения нет: ряд 3 содержит удар, падение и лежачего гоблина.",
            "Персонаж смотрит в 3/4 влево-вперёд; для движения вправо спрайт нужно зеркалить.",
        ],
    },
]


def remove_watermark(cell: np.ndarray, mode: str, region: tuple[int, int, int, int]) -> np.ndarray:
    """Inpaint the 'алиса ai' watermark."""
    y0, y1, x0, x1 = region
    h, w = cell.shape[:2]
    reg = np.zeros((h, w), dtype=bool)
    reg[y0:y1, x0:x1] = True
    if mode == "color":
        hsv = cv2.cvtColor(cell, cv2.COLOR_RGB2HSV)
        v = hsv[:, :, 2].astype(np.int32)
        s = hsv[:, :, 1].astype(np.int32)
        mask = reg & (((v > 212) & (s < 28)) | ((v > 175) & (s < 80) & (cell[:, :, 2] > 110)))
        radius = 3
    else:
        gray = cv2.cvtColor(cell, cv2.COLOR_RGB2GRAY).astype(np.float32)
        bg = cv2.GaussianBlur(gray, (0, 0), 6)
        diff = gray - bg
        mask = reg & (diff > 7)
        radius = 2
    if not mask.any():
        return cell
    m8 = (mask.astype(np.uint8)) * 255
    # Expand to cover the soft gray drop-shadow around the white letters.
    if mode == "color":
        m8 = cv2.dilate(m8, np.ones((5, 5), np.uint8), iterations=2)
    else:
        m8 = cv2.dilate(m8, np.ones((3, 3), np.uint8), iterations=1)
    return cv2.inpaint(cell, m8, radius, cv2.INPAINT_TELEA)


def remove_background(
    cell: np.ndarray,
    bg_threshold: float,
    enclosed_bg_min: int = 150,
    min_component: int = 24,
) -> np.ndarray:
    """Remove gray background, including large enclosed holes (e.g. inside bowstring)."""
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
    # Drop tiny isolated foreground specks.
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask.astype(np.uint8), 8)
    clean = np.zeros_like(mask)
    for i in range(1, n):
        if stats[i, cv2.CC_STAT_AREA] >= min_component:
            clean |= labels == i
    mask = clean

    bg_pixels = cell[bg_mask]
    bg = np.median(bg_pixels, axis=0).astype(np.float32) if len(bg_pixels) else np.array([170, 170, 165], np.float32)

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


def extract_config(cfg: dict) -> None:
    cid: str = cfg["id"]
    src: Path = cfg["source"]
    out_dir = ROOT / "assets/sprites" / cid
    frames_dir = out_dir / "frames"
    strips_dir = out_dir / "strips"
    preview_dir = out_dir / "preview"
    for d in (frames_dir, strips_dir, preview_dir):
        d.mkdir(parents=True, exist_ok=True)

    img = Image.open(src).convert("RGB")
    arr = np.array(img)
    print(f"=== {cid}: {src.name} {img.size}")

    frames_by_anim: dict[str, list[Image.Image]] = {}
    meta_anims: dict[str, dict] = {}

    for row_idx, (anim, y0, y1) in enumerate(cfg["rows"]):
        raw_cells: list[np.ndarray] = []
        for col_idx, (x0, x1) in enumerate(cfg["cols"]):
            cell = arr[y0:y1, x0:x1].copy()
            wm = cfg.get("watermark")
            if wm and wm["row"] == row_idx and wm["col"] == col_idx:
                cell = remove_watermark(cell, wm["mode"], wm["region"])
            raw_cells.append(cell)

        rgba_cells = [
            remove_background(c, cfg["bg_threshold"], cfg["enclosed_bg_min"])
            for c in raw_cells
        ]
        bottom = max(trim_alpha(c)[3] for c in rgba_cells)
        shift_y = BASELINE_Y - bottom
        print(f"  {anim}: cell={rgba_cells[0].shape[1]}x{rgba_cells[0].shape[0]} bottom={bottom} shift_y={shift_y}")

        frames: list[Image.Image] = []
        for i, rgba in enumerate(rgba_cells):
            canvas = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
            canvas.alpha_composite(Image.fromarray(rgba, "RGBA"), (0, shift_y))
            bbox = canvas.getbbox()
            assert bbox is not None, f"empty frame {cid}/{anim}_{i}"
            assert bbox[0] >= 0 and bbox[1] >= 0 and bbox[2] <= CELL_W and bbox[3] <= CELL_H, (cid, anim, i, bbox)
            canvas.save(frames_dir / f"{anim}_{i}.png")
            frames.append(canvas)

        frames_by_anim[anim] = frames

        strip = Image.new("RGBA", (CELL_W * len(frames), CELL_H), (0, 0, 0, 0))
        for i, f in enumerate(frames):
            strip.alpha_composite(f, (i * CELL_W, 0))
        strip.save(strips_dir / f"{anim}.png")

        fps = float(cfg["fps"][anim])
        loop = bool(cfg["loop"][anim])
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
            "description": cfg["descriptions"][anim],
            "files": [f"frames/{anim}_{i}.png" for i in range(len(frames))],
            "strip": f"strips/{anim}.png",
            "gif": f"preview/{anim}.gif",
            "frame_bboxes": [list(f.getbbox()) for f in frames],
        }

    # Optional single-frame extra animation (archer idle).
    extra = cfg.get("extra_idle_from")
    if extra:
        src_anim, src_idx = extra
        idle_frame = frames_by_anim[src_anim][src_idx].copy()
        idle_frame.save(frames_dir / "idle_0.png")
        strip = Image.new("RGBA", (CELL_W, CELL_H), (0, 0, 0, 0))
        strip.alpha_composite(idle_frame, (0, 0))
        strip.save(strips_dir / "idle.png")
        bg = Image.new("RGBA", (CELL_W, CELL_H), (38, 42, 36, 255))
        bg.alpha_composite(idle_frame)
        bg.convert("P", palette=Image.Palette.ADAPTIVE, colors=128).save(
            preview_dir / "idle.gif", save_all=True, duration=500, loop=0
        )
        frames_by_anim["idle"] = [idle_frame]
        meta_anims["idle"] = {
            "row": 3,
            "source_frame": f"{src_anim}_{src_idx}",
            "frames": 1,
            "fps": 1.0,
            "loop": True,
            "description": cfg["descriptions"]["idle"],
            "files": ["frames/idle_0.png"],
            "strip": "strips/idle.png",
            "gif": "preview/idle.gif",
            "frame_bboxes": [list(idle_frame.getbbox())],
        }

    # 4x4 transparent sheet in original row order.
    rows_meta = cfg["rows"]
    sheet = Image.new("RGBA", (CELL_W * 4, CELL_H * len(rows_meta)), (0, 0, 0, 0))
    for r, (anim, _, _) in enumerate(rows_meta):
        for c, f in enumerate(frames_by_anim[anim]):
            sheet.alpha_composite(f, (c * CELL_W, r * CELL_H))
    sheet.save(out_dir / f"{cid}_sheet.png")

    # Contact sheet on dark checkerboard.
    pad = 16
    label_w = 100
    contact_w = label_w + 4 * CELL_W + pad
    contact_h = pad + len(rows_meta) * CELL_H + pad
    contact = Image.new("RGB", (contact_w, contact_h), (30, 32, 28))
    draw = ImageDraw.Draw(contact)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", 20)
    except OSError:
        font = ImageFont.load_default()
    for r, (anim, _, _) in enumerate(rows_meta):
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
        "name": cid,
        "style": "AI-generated cartoon (Alisa AI, same style as goblin_warrior_ai)",
        "source": str(src.relative_to(ROOT)),
        "source_grid": {"rows": 4, "cols": 4},
        "cell": [CELL_W, CELL_H],
        "pivot": "bottom-center",
        "pivot_ratio": [0.5, round(BASELINE_Y / CELL_H, 4)],
        "transparent": True,
        "watermark_removed": ["row3_col3"],
        "animations": meta_anims,
        "limitations": cfg["notes"],
        "order": "row-major, column = frame",
    }
    (out_dir / f"{cid}.json").write_text(
        json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8"
    )
    print(f"Done: {out_dir}")
    for anim, m in meta_anims.items():
        print(f"  {anim}: {m['frames']} frames @ {m['fps']} fps loop={m['loop']} bboxes={m['frame_bboxes']}")


def main() -> None:
    for cfg in CONFIGS:
        extract_config(cfg)


if __name__ == "__main__":
    main()
