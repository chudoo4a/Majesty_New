#!/usr/bin/env python3
"""Нарезка артов из art/concepts/Картиночки в игровые ассеты.

- 7 листов персонажей 4×4 → assets/sprites/humans/<id>/ (512×512, клетка 128)
- 6 деревень → assets/textures/villages/*.png (384×384 RGBA)
- 12 предметов/маркеров → assets/textures/items/*.png (128×128 RGBA)
- обновляет assets/sprites/manifest.json и assets/kartinochki_manifest.json
- собирает превью для персонажей, деревень и предметов.

Запуск из корня репозитория:
    python3 tools/art/extract_kartinochki_art.py
"""
from __future__ import annotations

import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "concepts" / "Картиночки"
SPRITES = ROOT / "assets" / "sprites"
HUMANS = SPRITES / "humans"
VILLAGES = ROOT / "assets" / "textures" / "villages"
ITEMS = ROOT / "assets" / "textures" / "items"

CHAR_SHEET = 512
CHAR_CELL = 128
VILLAGE_SIZE = 384
ITEM_SIZE = 128

CHARACTERS = [
    # id, source file, role, rows
    ("royal_guard_swordsman", "cde4ca0a-9cf7-4043-b685-8ca9d38eb66d.png", "royal_guard", ["idle", "move", "attack", "hurt_death"]),
    ("royal_guard_captain", "78fa448c-f0c7-45ce-bfe4-9b2602cecaa2.png", "royal_guard", ["idle", "move", "attack", "hurt_death"]),
    ("royal_guard_crossbowman", "a348fb71-2b1d-4709-919a-0692e126c886.png", "royal_guard", ["idle", "move", "shoot", "hurt_death"]),
    ("royal_guard_standard_bearer", "1860876e-3c0f-4fac-a51a-b06d755db79c.png", "royal_guard", ["idle", "move", "attack", "hurt_death"]),
    ("villager_farmer", "38e321fb-ae60-4249-bb2d-3f7273a59b18.png", "villager", ["idle", "move", "work", "hurt_rest"]),
    ("villager_woman", "0b09975d-2f55-4032-ad7a-0ac8cb379488.png", "villager", ["idle", "move", "work", "hurt_down"]),
    ("villager_elder", "ea5707fb-c31e-4aab-bc44-426af53cc7c3.png", "villager", ["idle", "move", "staff_run", "hurt_down"]),
]

VILLAGE_FILES = [
    ("village_simple", "4572bf10-d7a0-4b1f-b5f6-e4fd2af1b5af.png", "Простая деревня (целая)"),
    ("village_rich", "d72628f0-b250-419e-8266-42d821697a47.png", "Богатая придорожная деревня (целая)"),
    ("village_forest", "f8f3a498-6c82-4cb0-bf08-9d7a077b216f.png", "Лесная заимка (целая)"),
    ("village_simple_destroyed", "b0648e73-a103-4d79-8e6d-e47f294d23db.png", "Разрушенная простая деревня"),
    ("village_rich_destroyed", "88762011-2a05-46be-bb7b-71960327b4b8.png", "Разрушенная богатая деревня"),
    ("village_forest_destroyed", "ca8bcef0-567a-4e54-a57a-fd3710d99804.png", "Разрушенная лесная заимка"),
]

ITEM_FILES = [
    ("gold_pile", "1252599c-b64f-434a-8340-1111524af0fe.png", "Горка золота с мешком"),
    ("gold_coin", "7a1c1f2a-9428-4dce-abb1-98cb981fbb2a.png", "Золотая монета с короной (приманка G)"),
    ("drum", "1cf74188-d66e-453e-ba8b-d5ab73ab158b.png", "Боевой барабан (DRUM)"),
    ("meat", "3cbc40bf-321d-4ad7-99cd-a25fe24c556a.png", "Мясо на косточке"),
    ("ration", "c035d1f4-c5fd-4924-b157-84303f5654c0.png", "Походный паёк (H)"),
    ("wild_herb", "66b0db4b-3e31-4289-b8d3-cbd7e683d2be.png", "Болотные травы"),
    ("wild_mushroom", "8f03dab4-995b-4ad7-8258-f58f4800386b.png", "Лесные грибы"),
    ("stone", "760df994-d99f-44a5-98bf-b918b5f82ff4.png", "Камни (STONE)"),
    ("bounty", "440bb87a-d415-42ef-8a8b-b94bfbf76f75.png", "Награда-звезда с печатью (враг)"),
    ("bounty_lair", "bef66fa9-5cc3-4125-8704-aa84cb640292.png", "Награда-звезда в кольце (логово)"),
    ("explore_flag", "9858d55a-8fb3-4789-9984-ace57df66c88.png", "Синий флаг разведки (E)"),
    ("village_raid", "5d836ee3-ff19-469a-a6ec-b9f75aca0265.png", "Красный мешок — метка грабежа"),
]


def _remove_bg(crop_rgb: np.ndarray, t0: float = 16.0, t1: float = 34.0, min_area: int = 24, border: int = 2) -> np.ndarray:
    """Возвращает RGBA-массив: серый фон концепта становится прозрачным, тёмные детали внутри заливаются."""
    crop = crop_rgb.astype(np.float32)
    h, w = crop.shape[:2]
    b = max(1, border)
    border_px = np.concatenate(
        [crop[:b].reshape(-1, 3), crop[-b:].reshape(-1, 3), crop[:, :b].reshape(-1, 3), crop[:, -b:].reshape(-1, 3)], axis=0
    )
    bg = np.median(border_px, axis=0)
    diff = np.linalg.norm(crop - bg, axis=2)
    raw = np.clip((diff - t0) / max(1.0, t1 - t0), 0.0, 1.0)
    mask = (diff > t0 + 2.0).astype(np.uint8) * 255
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
    kept = np.zeros_like(mask)
    for i in range(1, n):
        if int(stats[i, cv2.CC_STAT_AREA]) >= min_area:
            kept[labels == i] = 255
    # Убираем мелкие дырки/шум, заливаем внутренние контуры (глаза, блики, тёмные детали).
    contours, _ = cv2.findContours(kept, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    filled = np.zeros_like(mask)
    cv2.drawContours(filled, contours, -1, 255, thickness=-1)
    alpha = np.maximum(raw, (filled.astype(np.float32) / 255.0) * 0.93)
    alpha = cv2.GaussianBlur(np.clip(alpha, 0.0, 1.0), (3, 3), 0.45)
    alpha[filled == 0] *= 0.95
    rgb = np.clip(crop, 0, 255).astype(np.uint8)
    return np.dstack([rgb, (alpha * 255).astype(np.uint8)])


def _fit_rgba(im: Image.Image, canvas_size: int, margin: int) -> Image.Image:
    bbox = im.getbbox()
    if bbox:
        im = im.crop(bbox)
    scale = min((canvas_size - 2 * margin) / max(1, im.width), (canvas_size - 2 * margin) / max(1, im.height))
    im = im.resize((max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale)))), Image.LANCZOS)
    canvas = Image.new("RGBA", (canvas_size, canvas_size), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((canvas_size - im.width) // 2, (canvas_size - im.height) // 2))
    return canvas


def extract_character(char_id: str, src_name: str, role: str, rows: list[str]) -> tuple[Image.Image, dict]:
    src_path = SRC / src_name
    im = np.array(Image.open(src_path).convert("RGB"))
    sheet = Image.new("RGBA", (CHAR_SHEET, CHAR_SHEET), (0, 0, 0, 0))
    cell = CHAR_CELL
    for row in range(4):
        for col in range(4):
            # Исходная клетка 256×256; инсет 6 px убирает линии сетки по краям.
            x0, y0 = col * 256, row * 256
            crop = im[y0 + 6 : y0 + 250, x0 + 6 : x0 + 250]
            rgba = _remove_bg(crop, t0=17.0, t1=34.0, min_area=40, border=3)
            frame = Image.fromarray(rgba, "RGBA").resize((cell, cell), Image.LANCZOS)
            sheet.alpha_composite(frame, (col * cell, row * cell))
    meta = {
        "id": char_id,
        "role_group": role,
        "source": f"art/concepts/Картиночки/{src_name}",
        "grid": [4, 4],
        "cell": [CHAR_CELL, CHAR_CELL],
        "columns": ["frame_0", "frame_1", "frame_2", "frame_3"],
        "rows": rows,
        "fps": {"idle": 4.0, "move": 8.0, "action": 8.0, "hurt": 6.0},
        "pivot": "bottom-center",
    }
    return sheet, meta


def save_character(char_id: str, src_name: str, role: str, rows: list[str]) -> dict:
    out_dir = HUMANS / char_id
    out_dir.mkdir(parents=True, exist_ok=True)
    sheet, meta = extract_character(char_id, src_name, role, rows)
    sheet.save(out_dir / f"{char_id}_sheet.png", optimize=True)
    (out_dir / f"{char_id}_sheet.json").write_text(json.dumps(meta, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    # Превью на тёмном фоне (как в игре).
    prev = Image.new("RGB", (CHAR_SHEET, CHAR_SHEET), (42, 32, 22))
    prev.paste(sheet, (0, 0), sheet)
    prev.save(out_dir / f"{char_id}_preview.png", optimize=True)
    return {
        "id": char_id,
        "category": "humans",
        "dir": f"humans/{char_id}",
        "sheet": f"humans/{char_id}/{char_id}_sheet.png",
        "meta": f"humans/{char_id}/{char_id}_sheet.json",
        "preview": f"humans/{char_id}/{char_id}_preview.png",
        "grid": [4, 4],
        "cell": [CHAR_CELL, CHAR_CELL],
        "columns": ["frame_0", "frame_1", "frame_2", "frame_3"],
        "rows": rows,
        "source": "ai_kartinochki",
        "style": "Kartinochki generated cartoon (4×4 sheet)",
    }


def extract_village(name: str, src_name: str) -> Image.Image:
    im = np.array(Image.open(SRC / src_name).convert("RGB"))
    # У деревьев фон ровный серый по периметру; свечение/дым сохраняем мягкой альфой.
    rgba = _remove_bg(im, t0=15.0, t1=34.0, min_area=28, border=4)
    img = Image.fromarray(rgba, "RGBA")
    return _fit_rgba(img, VILLAGE_SIZE, 6)


def extract_item(name: str, src_name: str) -> Image.Image:
    im = np.array(Image.open(SRC / src_name).convert("RGB"))
    # min_area=6 сохраняет искры/блики; основной объект всё равно заливается контуром.
    rgba = _remove_bg(im, t0=15.0, t1=34.0, min_area=6, border=4)
    img = Image.fromarray(rgba, "RGBA")
    return _fit_rgba(img, ITEM_SIZE, 7)


def make_grid_preview(images: list[Image.Image], cols: int, cell: int, out_path: Path, bg: tuple[int, int, int]) -> None:
    rows = (len(images) + cols - 1) // cols
    sheet = Image.new("RGB", (cols * cell, rows * cell), bg)
    for i, im in enumerate(images):
        thumb = im.copy()
        thumb.thumbnail((cell - 4, cell - 4), Image.LANCZOS)
        x = (i % cols) * cell + (cell - thumb.width) // 2
        y = (i // cols) * cell + (cell - thumb.height) // 2
        sheet.paste(thumb, (x, y), thumb)
    sheet.save(out_path, optimize=True)


def main() -> None:
    HUMANS.mkdir(parents=True, exist_ok=True)
    VILLAGES.mkdir(parents=True, exist_ok=True)
    ITEMS.mkdir(parents=True, exist_ok=True)

    manifest = json.loads((SPRITES / "manifest.json").read_text(encoding="utf-8"))
    categories: list = manifest.get("categories", [])
    if "humans" not in categories:
        categories.append("humans")
    manifest["categories"] = categories
    chars: dict = manifest.setdefault("characters", {})

    out_manifest: dict = {
        "schema": 1,
        "source_dir": "art/concepts/Картиночки",
        "generated_by": "tools/art/extract_kartinochki_art.py",
        "characters": {},
        "villages": {},
        "items": {},
    }
    char_previews: list[Image.Image] = []
    for cid, src_name, role, rows in CHARACTERS:
        entry = save_character(cid, src_name, role, rows)
        chars[cid] = entry
        out_manifest["characters"][cid] = {
            "source": f"art/concepts/Картиночки/{src_name}",
            "sheet": f"assets/sprites/{entry['sheet']}",
            "meta": f"assets/sprites/{entry['meta']}",
            "preview": f"assets/sprites/{entry['preview']}",
            "role_group": role,
            "rows": rows,
        }
        char_previews.append(Image.open(HUMANS / cid / f"{cid}_sheet.png").convert("RGBA").resize((256, 256), Image.LANCZOS))
    (SPRITES / "manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    make_grid_preview(char_previews, 4, 256, HUMANS / "preview.png", (38, 30, 22))

    v_previews: list[Image.Image] = []
    for name, src_name, desc in VILLAGE_FILES:
        img = extract_village(name, src_name)
        img.save(VILLAGES / f"{name}.png", optimize=True)
        out_manifest["villages"][name] = {"source": f"art/concepts/Картиночки/{src_name}", "file": f"assets/textures/villages/{name}.png", "description": desc}
        v_previews.append(img)
    make_grid_preview(v_previews, 3, 256, VILLAGES / "preview.png", (44, 56, 40))

    i_previews: list[Image.Image] = []
    for name, src_name, desc in ITEM_FILES:
        img = extract_item(name, src_name)
        img.save(ITEMS / f"{name}.png", optimize=True)
        out_manifest["items"][name] = {"source": f"art/concepts/Картиночки/{src_name}", "file": f"assets/textures/items/{name}.png", "description": desc}
        i_previews.append(img)
    make_grid_preview(i_previews, 4, 160, ITEMS / "preview.png", (52, 42, 30))

    (ROOT / "assets" / "kartinochki_manifest.json").write_text(json.dumps(out_manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("Kartinochki assets written:", HUMANS, VILLAGES, ITEMS)


if __name__ == "__main__":
    main()
