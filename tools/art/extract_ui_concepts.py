#!/usr/bin/env python3
"""Нарезка UI-спрайтов и анимаций из концептов art/concepts/ui_menu/.

Берёт лучшие концепты меню и HUD, вырезает иконки действий, эмблему короны и
костёр, собирает из них спрайты с прозрачностью, генерирует петли анимаций
(8 кадров) и пишет манифест assets/ui/ui_manifest.json.

Запуск из корня репозитория:
    python3 tools/art/extract_ui_concepts.py
"""
from __future__ import annotations

import json
import hashlib
import math
import os
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "concepts" / "ui_menu"
OUT = ROOT / "assets" / "ui"
ICONS = OUT / "icons"
ANIM = OUT / "anim"
BG = OUT / "backgrounds"

ICON_SIZE = 64
CROWN_SIZE = 96
FIRE_SIZE = 128
FRAMES = 8


def _sha(path: Path) -> str:
    h = hashlib.sha256()
    h.update(path.read_bytes())
    return h.hexdigest()[:16]


def _load_rgb(name: str) -> np.ndarray:
    return np.array(Image.open(SRC / name).convert("RGB")).astype(np.float32)


def _alpha_from_bg(crop: np.ndarray, box_border: int = 2) -> np.ndarray:
    """Альфа-маска объекта на однотонном/слабоградиентном фоне по краям кропа."""
    h, w = crop.shape[:2]
    b = max(1, box_border)
    border = np.concatenate(
        [
            crop[:b].reshape(-1, 3),
            crop[-b:].reshape(-1, 3),
            crop[:, :b].reshape(-1, 3),
            crop[:, -b:].reshape(-1, 3),
        ],
        axis=0,
    )
    bg = np.median(border, axis=0)
    diff = np.linalg.norm(crop - bg, axis=2)
    return diff, bg


def _clean_icon(
    crop: np.ndarray,
    t0: float,
    t1: float,
    min_area: int = 20,
    keep_fill: bool = True,
) -> Image.Image:
    """Вырезает иконку с прозрачным фоном, чистит мелкий шум и центрирует в 64×64."""
    diff, _ = _alpha_from_bg(crop)
    raw_alpha = np.clip((diff - t0) / max(1.0, t1 - t0), 0.0, 1.0)

    mask = (diff > t0 + 2.0).astype(np.uint8) * 255
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
    kept = np.zeros_like(mask)
    for i in range(1, n):
        if int(stats[i, cv2.CC_STAT_AREA]) >= min_area:
            kept[labels == i] = 255

    # Заливаем внутренние тёмные детали (контур, зрачок, перекладины), чтобы они были непрозрачными.
    filled = np.zeros_like(mask)
    if keep_fill:
        contours, _ = cv2.findContours(kept, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cv2.drawContours(filled, contours, -1, 255, thickness=-1)

    alpha = np.maximum(raw_alpha, (filled.astype(np.float32) / 255.0) * 0.92)
    alpha = np.clip(alpha, 0.0, 1.0)
    # Лёгкое размытие края убирает «лесенку».
    alpha = cv2.GaussianBlur(alpha, (3, 3), 0.45)
    alpha[filled == 0] *= 0.9

    ys, xs = np.where(alpha > 0.18)
    if len(xs) == 0:
        raise RuntimeError("no foreground pixels in icon crop")
    x0, x1 = max(0, int(xs.min()) - 1), min(crop.shape[1], int(xs.max()) + 2)
    y0, y1 = max(0, int(ys.min()) - 1), min(crop.shape[0], int(ys.max()) + 2)
    rgb = np.clip(crop[y0:y1, x0:x1], 0, 255).astype(np.uint8)
    a = (alpha[y0:y1, x0:x1] * 255).astype(np.uint8)
    rgba = np.dstack([rgb, a])

    im = Image.fromarray(rgba, "RGBA")
    scale = min((ICON_SIZE - 8) / im.width, (ICON_SIZE - 8) / im.height)
    size = (max(1, int(round(im.width * scale))), max(1, int(round(im.height * scale))))
    im = im.resize(size, Image.LANCZOS)
    canvas = Image.new("RGBA", (ICON_SIZE, ICON_SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((ICON_SIZE - im.width) // 2, (ICON_SIZE - im.height) // 2))
    return canvas


def _warp(im: Image.Image, matrix: np.ndarray, size: tuple[int, int], brightness: float = 1.0) -> Image.Image:
    arr = np.array(im.convert("RGBA")).astype(np.float32)
    if brightness != 1.0:
        arr[..., :3] = np.clip(arr[..., :3] * brightness, 0, 255)
    warped = cv2.warpAffine(
        arr,
        matrix.astype(np.float32),
        size,
        flags=cv2.INTER_LINEAR,
        borderMode=cv2.BORDER_CONSTANT,
        borderValue=(0, 0, 0, 0),
    )
    return Image.fromarray(np.clip(warped, 0, 255).astype(np.uint8), "RGBA")


def _affine_about(cx: float, cy: float, sx: float, sy: float, angle_deg: float, tx: float = 0.0, ty: float = 0.0, shear_x: float = 0.0) -> np.ndarray:
    a = math.radians(angle_deg)
    ca, sa = math.cos(a), math.sin(a)
    # T(cx+tx, cy+ty) * R * Shear * Scale * T(-cx, -cy)
    sx = max(0.05, sx)
    sy = max(0.05, sy)
    m = np.array([[ca * sx, -sa * sy, 0.0], [sa * sx, ca * sy, 0.0], [0.0, 0.0, 1.0]], dtype=np.float64)
    shear = np.array([[1.0, shear_x, 0.0], [0.0, 1.0, 0.0], [0.0, 0.0, 1.0]], dtype=np.float64)
    m = m @ shear
    t1 = np.array([[1.0, 0.0, -cx], [0.0, 1.0, -cy], [0.0, 0.0, 1.0]])
    t2 = np.array([[1.0, 0.0, cx + tx], [0.0, 1.0, cy + ty], [0.0, 0.0, 1.0]])
    return (t2 @ m @ t1)[:2]


def _make_strip(frames: list[Image.Image], cell_w: int, cell_h: int) -> Image.Image:
    strip = Image.new("RGBA", (cell_w * len(frames), cell_h), (0, 0, 0, 0))
    for i, fr in enumerate(frames):
        strip.alpha_composite(fr.convert("RGBA"), (i * cell_w, 0))
    return strip


def _animate_icon(kind: str, icon: Image.Image) -> list[Image.Image]:
    w, h = icon.size
    cx, cy = w / 2.0, h / 2.0
    frames: list[Image.Image] = []
    for i in range(FRAMES):
        ph = 2.0 * math.pi * i / FRAMES
        if kind == "action_food":
            m = _affine_about(cx, cy, 1.0 + 0.025 * math.sin(ph), 1.0 + 0.025 * math.sin(ph), 8.0 * math.sin(ph), 0.0, 1.5 * math.sin(ph))
            frames.append(_warp(icon, m, (w, h)))
        elif kind == "action_drum":
            pulse = 1.0 + 0.09 * abs(math.sin(ph))
            m = _affine_about(cx, cy, pulse, pulse, 0.0, 0.0, -1.5 * (pulse - 1.0) * 10.0)
            frames.append(_warp(icon, m, (w, h), 1.0 + 0.04 * abs(math.sin(ph))))
        elif kind == "action_whip":
            m = _affine_about(cx, cy, 1.0, 1.0, 12.0 * math.sin(ph), 2.0 * math.sin(ph), -0.5 * abs(math.sin(ph)))
            frames.append(_warp(icon, m, (w, h)))
        elif kind == "action_gold_lure":
            ang = 2.0 * math.pi * i / FRAMES
            sx = max(0.26, abs(math.cos(ang)))
            bright = 0.82 + 0.18 * sx
            m = _affine_about(cx, cy, sx, 1.0, 0.0, 0.0, 1.2 * math.sin(ph))
            frames.append(_warp(icon, m, (w, h), bright))
        elif kind == "action_bounty":
            sc = 1.0 + 0.07 * math.sin(ph) + 0.02 * math.sin(2.0 * ph)
            m = _affine_about(cx, cy, sc, sc, 9.0 * math.sin(ph))
            frames.append(_warp(icon, m, (w, h), 1.0 + 0.05 * math.sin(ph)))
        elif kind == "action_explore":
            blink = [1.0, 0.78, 0.42, 0.12, 0.12, 0.42, 0.78, 1.0][i]
            m = _affine_about(cx, cy, 1.0, blink, 0.0)
            frames.append(_warp(icon, m, (w, h)))
        else:
            raise ValueError(kind)
    return frames


def extract_action_icons() -> dict[str, Image.Image]:
    rgb = _load_rgb("ingame_variant_b.png")
    # Координаты (x, y, w, h) в исходнике 1920×1080; кропы не включают рамки, тексты и хоткеи.
    specs = {
        "action_food": ((550, 964, 48, 46), 18.0, 60.0, 30),
        "action_drum": ((708, 967, 32, 35), 22.0, 80.0, 20),
        "action_whip": ((858, 976, 48, 34), 20.0, 58.0, 8),
        "action_gold_lure": ((1018, 964, 48, 44), 18.0, 70.0, 30),
        "action_bounty": ((1176, 964, 48, 44), 18.0, 70.0, 30),
        "action_explore": ((1338, 978, 38, 20), 18.0, 70.0, 20),
    }
    out: dict[str, Image.Image] = {}
    for name, (box, t0, t1, min_area) in specs.items():
        x, y, w, h = box
        crop = rgb[y : y + h, x : x + w]
        out[name] = _clean_icon(crop, t0, t1, min_area)
    return out


def extract_crown() -> Image.Image:
    rgb = _load_rgb("menu_variant_a.png")
    x, y, w, h = 1490, 22, 140, 90
    crop = rgb[y : y + h, x : x + w]
    diff, _ = _alpha_from_bg(crop, box_border=3)
    raw = np.clip((diff - 10.0) / 28.0, 0.0, 1.0)
    mask = (diff > 14.0).astype(np.uint8) * 255
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
    kept = np.zeros_like(mask)
    for i in range(1, n):
        if int(stats[i, cv2.CC_STAT_AREA]) >= 60:
            kept[labels == i] = 255
    filled = np.zeros_like(mask)
    contours, _ = cv2.findContours(kept, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    cv2.drawContours(filled, contours, -1, 255, thickness=-1)
    alpha = np.maximum(raw, (filled.astype(np.float32) / 255.0) * 0.95)
    alpha = cv2.GaussianBlur(np.clip(alpha, 0, 1), (3, 3), 0.5)
    ys, xs = np.where(alpha > 0.2)
    x0, x1 = max(0, int(xs.min()) - 2), min(w, int(xs.max()) + 3)
    y0, y1 = max(0, int(ys.min()) - 2), min(h, int(ys.max()) + 3)
    rgba = np.dstack([np.clip(crop[y0:y1, x0:x1], 0, 255).astype(np.uint8), (alpha[y0:y1, x0:x1] * 255).astype(np.uint8)])
    im = Image.fromarray(rgba, "RGBA")
    scale = min((CROWN_SIZE - 10) / im.width, (CROWN_SIZE - 10) / im.height)
    im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    canvas = Image.new("RGBA", (CROWN_SIZE, CROWN_SIZE), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((CROWN_SIZE - im.width) // 2, (CROWN_SIZE - im.height) // 2))
    return canvas


def extract_campfire() -> Image.Image:
    rgb = _load_rgb("menu_variant_b.png")
    x, y, w, h = 860, 665, 160, 210
    crop = rgb[y : y + h, x : x + w]
    r, g, b = crop[..., 0], crop[..., 1], crop[..., 2]
    mask = ((r > 170) & (g > 85) & (r - b > 62) & (g - b > 28)).astype(np.uint8) * 255
    # Оставляем только крупное пламя, отсекая искры и блики монет.
    n, labels, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
    if n <= 1:
        raise RuntimeError("campfire flame not found")
    best = 1 + int(np.argmax(stats[1:, cv2.CC_STAT_AREA]))
    flame = (labels == best).astype(np.uint8) * 255
    contours, _ = cv2.findContours(flame, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
    filled = np.zeros_like(flame)
    cv2.drawContours(filled, contours, -1, 255, thickness=-1)
    alpha = cv2.GaussianBlur(filled.astype(np.float32) / 255.0, (5, 5), 0.8)
    ys, xs = np.where(alpha > 0.1)
    x0, x1 = max(0, int(xs.min()) - 2), min(w, int(xs.max()) + 3)
    y0, y1 = max(0, int(ys.min()) - 2), min(h, int(ys.max()) + 3)
    rgba = np.dstack([np.clip(crop[y0:y1, x0:x1], 0, 255).astype(np.uint8), (alpha[y0:y1, x0:x1] * 255).astype(np.uint8)])
    im = Image.fromarray(rgba, "RGBA")
    scale = min((FIRE_SIZE - 12) / im.width, (FIRE_SIZE - 12) / im.height)
    im = im.resize((int(im.width * scale), int(im.height * scale)), Image.LANCZOS)
    canvas = Image.new("RGBA", (FIRE_SIZE, FIRE_SIZE), (0, 0, 0, 0))
    # Якорь — нижний центр: пламя «растёт» из одной линии основания.
    canvas.alpha_composite(im, ((FIRE_SIZE - im.width) // 2, FIRE_SIZE - im.height - 6))
    return canvas


def animate_campfire(fire: Image.Image) -> list[Image.Image]:
    w, h = fire.size
    cx = w / 2.0
    base_y = h - 6.0
    frames: list[Image.Image] = []
    for i in range(FRAMES):
        ph = 2.0 * math.pi * i / FRAMES
        sy = 1.0 + 0.085 * math.sin(ph) + 0.03 * math.sin(2.0 * ph + 0.6)
        sx = 1.0 + 0.055 * math.sin(ph + 1.1)
        shear = 0.045 * math.sin(ph + 0.4)
        # Масштабируем от основания, а не от центра.
        a = math.radians(0.0)
        m = np.array(
            [
                [sx, shear * sy, cx - sx * cx - shear * sy * base_y],
                [0.0, sy, base_y - sy * base_y],
                [0.0, 0.0, 1.0],
            ],
            dtype=np.float64,
        )[:2]
        frames.append(_warp(fire, m, (w, h), 0.97 + 0.05 * math.sin(ph)))
    return frames


def animate_crown(crown: Image.Image) -> list[Image.Image]:
    w, h = crown.size
    cx, cy = w / 2.0, h / 2.0
    frames: list[Image.Image] = []
    for i in range(FRAMES):
        ph = 2.0 * math.pi * i / FRAMES
        sc = 1.0 + 0.035 * math.sin(ph)
        m = _affine_about(cx, cy, sc, sc, 3.5 * math.sin(ph), 0.0, -1.5 + 1.5 * math.cos(ph))
        frames.append(_warp(crown, m, (w, h), 1.0 + 0.04 * math.sin(ph + 0.7)))
    return frames


def extract_backgrounds() -> dict[str, dict]:
    rgb_a = _load_rgb("menu_variant_a.png")
    rgb_b = _load_rgb("menu_variant_b.png")
    out: dict[str, dict] = {}
    plates = {
        "menu_road_art": (rgb_a, (0, 0, 1250, 1080), "menu_variant_a.png", "Левая иллюстрация меню A (король на дороге) без панели и текста"),
        "menu_camp_art": (rgb_b, (0, 0, 1200, 1080), "menu_variant_b.png", "Левая иллюстрация меню B (лагерь у костра) без панели и текста"),
    }
    for name, (rgb, (x0, y0, x1, y1), source, desc) in plates.items():
        im = Image.fromarray(np.clip(rgb[y0:y1, x0:x1], 0, 255).astype(np.uint8), "RGB")
        path = BG / f"{name}.png"
        im.save(path, optimize=True)
        out[name] = {
            "path": f"backgrounds/{name}.png",
            "size": [im.width, im.height],
            "source": source,
            "description": desc,
            "usage": "фон/иллюстрация главного меню (слева), поверх — меню и логотип",
        }
    # Актуальный фон стартовой страницы v2 (готовится tools/art/make_start_bg.py,
    # не из старых menu_variant_*): сохраняем запись и файл при перегенерации манифеста.
    start_path = BG / "menu_start_art.png"
    if start_path.exists():
        start_im = Image.open(start_path)
        out = {
            "menu_start_art": {
                "path": "backgrounds/menu_start_art.png",
                "size": [start_im.width, start_im.height],
                "source": "cab6fdd1-0ac8-45d0-9af3-834dbdfcdb36.png; tools/art/make_start_bg.py",
                "description": "Фон стартовой страницы v2: король на носилках с четырьмя носильщиками, свита, стоянка, деревня и логово; 16:9, без текста и UI",
                "usage": "фон экрана «Выбор похода» (scripts/game.gd START_BG); левая треть затемнена под панель",
            },
            **out,
        }
    return out


def build_preview(icons: dict[str, Image.Image], crown: Image.Image, fire: Image.Image, icon_anims: dict[str, list[Image.Image]], fire_frames: list[Image.Image], crown_frames: list[Image.Image]) -> None:
    W, H = 1280, 760
    sheet = Image.new("RGB", (W, H), (28, 24, 20))
    draw = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 18)
        small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 13)
    except Exception:
        font = ImageFont.load_default()
        small = font
    draw.text((18, 12), "UI-спрайты из концептов «Король Гоблинов» (assets/ui)", font=font, fill=(245, 225, 160))
    draw.text((18, 40), "Статичные иконки 64×64 (увеличены ×2); стрелки действий — 8-кадровые петли", font=small, fill=(190, 180, 160))
    x = 20
    for name, ic in icons.items():
        big = ic.resize((128, 128), Image.LANCZOS)
        tile = Image.new("RGB", (128, 128), (52, 40, 28))
        tile.paste(big, (0, 0), big)
        sheet.paste(tile, (x, 72))
        draw.text((x, 204), name.replace("action_", ""), font=small, fill=(235, 220, 180))
        # Полоса кадров под иконкой (8 маленьких кадров)
        frames = icon_anims[name]
        for j, fr in enumerate(frames):
            small_im = fr.resize((36, 36), Image.LANCZOS)
            sheet.paste(small_im, (x + (j % 4) * 30, 228 + (j // 4) * 34), small_im)
        x += 156
    # Корона и костёр
    crown_big = crown.resize((144, 144), Image.LANCZOS)
    ctile = Image.new("RGB", (144, 144), (52, 40, 28))
    ctile.paste(crown_big, (0, 0), crown_big)
    sheet.paste(ctile, (20, 324))
    draw.text((20, 472), "crown_emblem (96×96) + crown_idle", font=small, fill=(235, 220, 180))
    for j, fr in enumerate(crown_frames):
        s = fr.resize((48, 48), Image.LANCZOS)
        sheet.paste(s, (28 + j * 44, 496), s)
    fire_big = fire.resize((160, 160), Image.LANCZOS)
    ftile = Image.new("RGB", (160, 160), (52, 40, 28))
    ftile.paste(fire_big, (0, 0), fire_big)
    sheet.paste(ftile, (540, 312))
    draw.text((540, 476), "campfire (128×128) + campfire_loop", font=small, fill=(235, 220, 180))
    for j, fr in enumerate(fire_frames):
        s = fr.resize((56, 56), Image.LANCZOS)
        sheet.paste(s, (536 + j * 62, 502), s)
    draw.text((20, 600), "Анимации: 8 кадров, ячейки 64×64 (иконки), 96×96 (корона), 128×128 (костёр); полосы — assets/ui/anim/*_strip.png", font=small, fill=(190, 180, 160))
    draw.text((20, 628), "Источники: ingame_variant_b.png (иконки действий), menu_variant_a.png (корона, фон-пластина), menu_variant_b.png (костёр, фон-пластина).", font=small, fill=(190, 180, 160))
    draw.text((20, 656), "Полное соответствие 8 концептов игровым элементам — assets/ui/ui_manifest.json и docs/wiki/UIAssets.md.", font=small, fill=(190, 180, 160))
    sheet.save(OUT / "preview.png", optimize=True)


def main() -> None:
    for d in (OUT, ICONS, ANIM, BG):
        d.mkdir(parents=True, exist_ok=True)

    icons = extract_action_icons()
    crown = extract_crown()
    fire = extract_campfire()

    icon_map = {
        "action_food": {"source": "ingame_variant_b.png", "game_element": "Стимул «Еда» (H), покупной рацион; иконка кнопки/маркера еды", "alt": "Еда (H) — окорок"},
        "action_drum": {"source": "ingame_variant_b.png", "game_element": "Стимул «Барабан» (B), гоблинский боевой барабан; иконка кнопки/маркера", "alt": "Барабан (B)"},
        "action_whip": {"source": "ingame_variant_b.png", "game_element": "Стимул «Кнут» (V); иконка кнопки/маркера", "alt": "Кнут (V)"},
        "action_gold_lure": {"source": "ingame_variant_b.png", "game_element": "Стимул «Золото-приманка» (G), золотая монета; иконка кнопки/маркера", "alt": "Золото-приманка (G)"},
        "action_bounty": {"source": "ingame_variant_b.png", "game_element": "Награда/баунти (T), звезда награды; иконка кнопки/маркера", "alt": "Награда (T)"},
        "action_explore": {"source": "ingame_variant_b.png", "game_element": "Разведка/флаг разведки (E); иконка-глаз в HUD", "alt": "Разведка (E)"},
    }

    manifest = {
        "schema": 1,
        "root": "res://assets/ui",
        "generated_by": "tools/art/extract_ui_concepts.py",
        "source_dir": "art/concepts/ui_menu",
        "source_of_truth": "Последние версии 8 концептов из art/concepts/ui_menu/ (menu_variant_a..d, ingame_variant_a..d)",
        "concepts": {
            "menu_variant_a.png": {
                "game_element": "Главное меню, вариант A — «Король на дороге»",
                "description": "Король на носилках на сумеречной лесной дороге, меню справа; используется для эмблемы короны и фоновой пластины.",
                "extracted": ["icons/crown_emblem.png", "anim/crown_idle_strip.png", "backgrounds/menu_road_art.png"],
            },
            "menu_variant_b.png": {
                "game_element": "Главное меню, вариант B — «Лагерь гоблинов»",
                "description": "Лагерь у палатки и костра, король на подушках, меню-пергамент справа; используется для костра и фоновой пластины.",
                "extracted": ["icons/campfire.png", "anim/campfire_loop_strip.png", "backgrounds/menu_camp_art.png"],
            },
            "menu_variant_c.png": {
                "game_element": "Главное меню, вариант C — «Трон из коряг»",
                "description": "Крупный план короля на троне, меню снизу по центру; самостоятельный концепт, спрайты не вырезались.",
                "extracted": [],
            },
            "menu_variant_d.png": {
                "game_element": "Главное меню, вариант D — «Карта похода»",
                "description": "Пергаментная карта с маршрутом старт→финиш, фигурками короля и гоблинов, меню слева; самостоятельный концепт.",
                "extracted": [],
            },
            "ingame_variant_a.png": {
                "game_element": "Игровой HUD, вариант A — «Классика»",
                "description": "Верхняя полоса ресурсов на всю ширину, инспектор справа, отряд и мини-карта слева, события снизу, действия по центру.",
                "extracted": [],
            },
            "ingame_variant_b.png": {
                "game_element": "Игровой HUD, вариант B — «Военный планшет»",
                "description": "Верхняя панель с портретом короля, левая колонка отряда и целей, инспектор справа, быстрые действия внизу; источник самых чётких иконок действий.",
                "extracted": [f"icons/{n}.png" for n in icons] + [f"anim/{n}_idle_strip.png" for n in icons],
            },
            "ingame_variant_c.png": {
                "game_element": "Игровой HUD, вариант C — «Пергамент и дерево»",
                "description": "Угловые панели-карточки, крупная шкала злости сверху, мини-карта справа снизу; самостоятельный концепт.",
                "extracted": [],
            },
            "ingame_variant_d.png": {
                "game_element": "Игровой HUD, вариант D — «Компактный рейнджер»",
                "description": "Тонкая верхняя строка, раскрывающиеся карточки отряда/инспектора, крупные иконки действий внизу, максимум обзора карты.",
                "extracted": [],
            },
        },
        "icons": {},
        "animations": {},
        "backgrounds": {},
    }
    for name, im in icons.items():
        im.save(ICONS / f"{name}.png", optimize=True)
        meta = icon_map[name]
        manifest["icons"][name] = {
            "path": f"icons/{name}.png",
            "size": [ICON_SIZE, ICON_SIZE],
            "alt": meta["alt"],
            "game_element": meta["game_element"],
            "source": meta["source"],
        }
    crown.save(ICONS / "crown_emblem.png", optimize=True)
    fire.save(ICONS / "campfire.png", optimize=True)
    manifest["icons"]["crown_emblem"] = {
        "path": "icons/crown_emblem.png",
        "size": [CROWN_SIZE, CROWN_SIZE],
        "alt": "Эмблема короны короля гоблинов",
        "game_element": "Логотип/эмблема короны в меню (варианты A–C) и декаль короля",
        "source": "menu_variant_a.png",
    }
    manifest["icons"]["campfire"] = {
        "path": "icons/campfire.png",
        "size": [FIRE_SIZE, FIRE_SIZE],
        "alt": "Костёр гоблинского лагеря (меню B)",
        "game_element": "Костёр лагеря на экране меню (вариант B) и возможный декор стоянки",
        "source": "menu_variant_b.png",
    }

    icon_anims: dict[str, list[Image.Image]] = {}
    for name, im in icons.items():
        frames = _animate_icon(name, im)
        icon_anims[name] = frames
        strip = _make_strip(frames, ICON_SIZE, ICON_SIZE)
        strip.save(ANIM / f"{name}_idle_strip.png", optimize=True)
        manifest["animations"][f"{name}_idle"] = {
            "strip": f"anim/{name}_idle_strip.png",
            "frames": FRAMES,
            "cell": [ICON_SIZE, ICON_SIZE],
            "fps": 10.0 if name in ("action_drum", "action_whip") else 6.0,
            "loop": True,
            "kind": "ui_hover_idle",
            "game_element": icon_map[name]["game_element"],
        }

    crown_frames = animate_crown(crown)
    _make_strip(crown_frames, CROWN_SIZE, CROWN_SIZE).save(ANIM / "crown_idle_strip.png", optimize=True)
    manifest["animations"]["crown_idle"] = {
        "strip": "anim/crown_idle_strip.png",
        "frames": FRAMES,
        "cell": [CROWN_SIZE, CROWN_SIZE],
        "fps": 6.0,
        "loop": True,
        "kind": "logo_idle",
        "game_element": "Эмблема короны в главном меню",
    }

    fire_frames = animate_campfire(fire)
    _make_strip(fire_frames, FIRE_SIZE, FIRE_SIZE).save(ANIM / "campfire_loop_strip.png", optimize=True)
    manifest["animations"]["campfire_loop"] = {
        "strip": "anim/campfire_loop_strip.png",
        "frames": FRAMES,
        "cell": [FIRE_SIZE, FIRE_SIZE],
        "fps": 8.0,
        "loop": True,
        "kind": "prop_loop",
        "game_element": "Костёр лагеря в главном меню (вариант B)",
    }

    manifest["backgrounds"] = extract_backgrounds()
    manifest["source_sha256_16"] = {n: _sha(SRC / n) for n in sorted(manifest["concepts"].keys()) if (SRC / n).exists()}
    (OUT / "ui_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    build_preview(icons, crown, fire, icon_anims, fire_frames, crown_frames)
    print("UI assets written:", OUT)
    print("icons:", len(manifest["icons"]), "animations:", len(manifest["animations"]), "backgrounds:", len(manifest["backgrounds"]))


if __name__ == "__main__":
    main()
