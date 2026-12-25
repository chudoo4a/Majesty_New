#!/usr/bin/env python3
"""Нарезка UI-скина из концепта ingame_variant_b.png («Военный планшет»).

Собирает 9-slice панели и кнопки из реальных углов/рамок концепта, градиентные
полосы, портреты, иконки ресурсов и уменьшенные портреты гоблинов для HUD.
Результат — assets/ui/skin/, манифест — assets/ui/skin/skin_manifest.json.

Запуск из корня репозитория:
    python3 tools/art/extract_hud_b_skin.py
"""
from __future__ import annotations

import hashlib
import json
from pathlib import Path

import cv2
import numpy as np
from PIL import Image, ImageDraw, ImageFont

ROOT = Path(__file__).resolve().parents[2]
SRC = ROOT / "art" / "concepts" / "ui_menu" / "ingame_variant_b.png"
OUT = ROOT / "assets" / "ui" / "skin"
UNITS = OUT / "units"

SRC_SHA = hashlib.sha256(SRC.read_bytes()).hexdigest()[:16]


def _load_rgb(path: Path) -> np.ndarray:
    return np.array(Image.open(path).convert("RGB")).astype(np.float32)


def _wood_tile(size: int, base: tuple[int, int, int], seed: int = 7, grain: float = 7.0) -> Image.Image:
    """Тёмная древесная текстура в цветах панелей концепта (детерминированная)."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    base_arr = np.zeros((size, size, 3), dtype=np.float32)
    base_arr[..., 0] = base[0]
    base_arr[..., 1] = base[1]
    base_arr[..., 2] = base[2]
    # Горизонтальные волокна + мелкий шум.
    wave = np.sin(y * 0.55 + np.sin(x * 0.12) * 1.7) * grain * 0.55
    streak = rng.normal(0.0, grain * 0.35, size=(size, size)).astype(np.float32)
    noise = cv2.GaussianBlur(rng.normal(0.0, 1.0, size=(size, size)).astype(np.float32), (5, 1), 0)
    arr = base_arr + wave[..., None] + streak[..., None] * 0.6 + noise[..., None] * grain * 1.4
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    rgba = np.dstack([arr, np.full((size, size), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def _tile_fill(canvas: Image.Image, tile: Image.Image, box: tuple[int, int, int, int]) -> None:
    x0, y0, x1, y1 = box
    tw, th = tile.size
    for yy in range(y0, y1, th):
        for xx in range(x0, x1, tw):
            part = tile.crop((0, 0, min(tw, x1 - xx), min(th, y1 - yy)))
            canvas.paste(part, (xx, yy))


def build_panel_9slice() -> Image.Image:
    rgb = _load_rgb(SRC)
    p = np.dstack([rgb, np.full(rgb.shape[:2], 255, dtype=np.float32)]).astype(np.uint8)
    im = Image.fromarray(p, "RGBA")
    # Геометрия панели «Цели» в исходнике 1920×1080: внешняя рамка x=14..470, y=480..770.
    # Кроп 44×44 (тень + золотая рамка + угол) → 28×28 при плотности 1280.
    corner = 44
    dst = 28
    tex_size = dst * 3
    canvas = Image.new("RGBA", (tex_size, tex_size), (0, 0, 0, 0))
    wood = _wood_tile(dst, (43, 32, 19), seed=11, grain=5.5)
    _tile_fill(canvas, wood, (0, 0, tex_size, tex_size))

    tl = im.crop((8, 474, 8 + corner, 474 + corner)).resize((dst, dst), Image.LANCZOS)
    tr = im.crop((432, 474, 432 + corner, 474 + corner)).resize((dst, dst), Image.LANCZOS)
    bl = im.crop((8, 732, 8 + corner, 732 + corner)).resize((dst, dst), Image.LANCZOS)
    br = im.crop((432, 732, 432 + corner, 732 + corner)).resize((dst, dst), Image.LANCZOS)
    canvas.paste(tl, (0, 0))
    canvas.paste(tr, (dst * 2, 0))
    canvas.paste(bl, (0, dst * 2))
    canvas.paste(br, (dst * 2, dst * 2))

    # Верхний край: чистый участок рамки без текста (x=300..344, y=474..518).
    top_src = im.crop((300, 474, 300 + corner, 474 + corner)).resize((dst, dst), Image.LANCZOS)
    # Из верхнего края получаем остальные: поворот на 90/180/270 сохраняет профиль рамки.
    top = top_src.copy()
    left = top_src.rotate(90, expand=True)   # внутренняя часть справа
    right = top_src.rotate(-90, expand=True)  # внутренняя часть слева
    bottom = top_src.rotate(180, expand=True)
    # Заменяем внутреннюю часть краёв на бесшовную древесную текстуру, оставляя профиль рамки.
    def clean_edge(edge: Image.Image, orient: str) -> Image.Image:
        e = edge.copy()
        tile = _tile_fill_tile(wood, dst)
        if orient == "top":
            e.paste(tile.crop((0, 0, dst, dst)), (0, 0))
            e.paste(edge.crop((0, 0, dst, 12)), (0, 0))
        elif orient == "bottom":
            e.paste(tile, (0, 0))
            e.paste(edge.crop((0, dst - 12, dst, dst)), (0, dst - 12))
        elif orient == "left":
            e.paste(tile, (0, 0))
            e.paste(edge.crop((0, 0, 12, dst)), (0, 0))
        elif orient == "right":
            e.paste(tile, (0, 0))
            e.paste(edge.crop((dst - 12, 0, dst, dst)), (dst - 12, 0))
        return e

    top_c = clean_edge(top, "top")
    bottom_c = clean_edge(bottom, "bottom")
    left_c = clean_edge(left, "left")
    right_c = clean_edge(right, "right")
    canvas.paste(top_c, (dst, 0))
    canvas.paste(bottom_c, (dst, dst * 2))
    canvas.paste(left_c, (0, dst))
    canvas.paste(right_c, (dst * 2, dst))
    return canvas


def _tile_fill_tile(tile: Image.Image, size: int) -> Image.Image:
    out = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    _tile_fill(out, tile, (0, 0, size, size))
    return out


def build_button_9slice() -> Image.Image:
    rgb = _load_rgb(SRC)
    p = np.dstack([rgb, np.full(rgb.shape[:2], 255, dtype=np.float32)]).astype(np.uint8)
    im = Image.fromarray(p, "RGBA")
    # Кнопка 1 («Еда») в исходнике: внешняя тёмная рамка x=485..645, y=934..1042.
    x0, y0, x1, y1 = 484, 934, 646, 1043
    dst = 24
    tex_size = dst * 3
    wood = _wood_tile(dst, (49, 35, 23), seed=23, grain=5.0)
    canvas = Image.new("RGBA", (tex_size, tex_size), (0, 0, 0, 0))
    _tile_fill(canvas, wood, (0, 0, tex_size, tex_size))

    c = 36
    # Все четыре угла получаем из чистого левого верхнего угла (без хоткея «H» в правом верхнем).
    tl = im.crop((x0, y0, x0 + c, y0 + c)).resize((dst, dst), Image.LANCZOS)
    tr = tl.transpose(Image.Transpose.FLIP_LEFT_RIGHT)
    bl = tl.transpose(Image.Transpose.FLIP_TOP_BOTTOM)
    br = tl.transpose(Image.Transpose.ROTATE_180)
    canvas.paste(tl, (0, 0))
    canvas.paste(tr, (dst * 2, 0))
    canvas.paste(bl, (0, dst * 2))
    canvas.paste(br, (dst * 2, dst * 2))

    # Профили рамки из чистых участков (без иконки/текста).
    top_px = im.crop((560, y0, 561, y0 + 24)).resize((1, 12), Image.LANCZOS)
    top_edge = Image.new("RGBA", (dst, dst), (0, 0, 0, 0))
    _tile_fill(top_edge, wood, (0, 0, dst, dst))
    top_edge.paste(top_px.resize((dst, 12), Image.NEAREST), (0, 0))
    # нижний/левый/правый края — повороты верхнего (рамка симметрична).
    bottom_edge = top_edge.rotate(180, expand=True)
    left_edge = top_edge.rotate(90, expand=True)
    right_edge = top_edge.rotate(-90, expand=True)
    canvas.paste(top_edge, (dst, 0))
    canvas.paste(bottom_edge, (dst, dst * 2))
    canvas.paste(left_edge, (0, dst))
    canvas.paste(right_edge, (dst * 2, dst))
    return canvas


def _variant(base: Image.Image, mul: float, sat: float = 1.0, alpha: int = 255) -> Image.Image:
    arr = np.array(base.convert("RGBA")).astype(np.float32)
    rgb = arr[..., :3]
    lum = rgb.mean(axis=2, keepdims=True)
    rgb = lum + (rgb - lum) * sat
    rgb = np.clip(rgb * mul, 0, 255)
    arr[..., :3] = rgb
    arr[..., 3] = np.clip(arr[..., 3] * (alpha / 255.0), 0, 255)
    return Image.fromarray(arr.astype(np.uint8), "RGBA")


def build_bars() -> dict[str, Image.Image]:
    # Фон полосы: 24×16, рамка 2 px, тёмный центр.
    bg = np.zeros((16, 24, 4), dtype=np.uint8)
    bg[..., 3] = 255
    bg[:, :] = (20, 13, 9, 255)
    bg[0:2, :] = (121, 86, 32, 255)
    bg[-2:, :] = (92, 64, 25, 255)
    bg[:, 0:2] = (121, 86, 32, 255)
    bg[:, -2:] = (92, 64, 25, 255)
    bg[1, 1:-1] = (176, 133, 58, 255)
    bg[2:-2, 2:-2] = (21, 14, 10, 255)
    bar_bg = Image.fromarray(bg, "RGBA")

    def gradient(top: tuple[int, int, int], mid: tuple[int, int, int], bottom: tuple[int, int, int], hi: tuple[int, int, int]) -> Image.Image:
        arr = np.zeros((16, 16, 4), dtype=np.uint8)
        arr[..., 3] = 255
        for y in range(16):
            t = y / 15.0
            if t < 0.5:
                k = t * 2.0
                col = [top[i] + (mid[i] - top[i]) * k for i in range(3)]
            else:
                k = (t - 0.5) * 2.0
                col = [mid[i] + (bottom[i] - mid[i]) * k for i in range(3)]
            arr[y, :, :3] = [int(c) for c in col]
        arr[0, :, :3] = hi
        arr[1, :, :3] = hi
        return Image.fromarray(arr, "RGBA")

    bar_green = gradient((65, 122, 48), (92, 169, 70), (55, 105, 40), (150, 211, 113))
    bar_gold = gradient((143, 107, 36), (216, 172, 67), (161, 119, 38), (250, 222, 132))
    # Шкала злости: зелёный → жёлтый → красный.
    anger = np.zeros((16, 256, 4), dtype=np.uint8)
    anger[..., 3] = 255
    for x in range(256):
        t = x / 255.0
        if t < 0.62:
            k = t / 0.62
            col = (105 + (190 - 105) * k, 170 + (168 - 170) * k, 60 + (58 - 60) * k)
        else:
            k = (t - 0.62) / 0.38
            col = (190 + (185 - 190) * k, 168 + (72 - 168) * k, 58 + (48 - 58) * k)
        for y in range(16):
            v = 0.82 + 0.18 * (1.0 - abs(y - 7.5) / 8.0)
            anger[y, x, :3] = [int(min(255, c * v)) for c in col]
    bar_anger = Image.fromarray(anger, "RGBA")
    return {"bar_bg": bar_bg, "bar_green": bar_green, "bar_gold": bar_gold, "bar_anger": bar_anger}


def extract_top_icons() -> dict[str, Image.Image]:
    rgb = _load_rgb(SRC)
    boxes = {
        "res_coin": (160, 54, 44, 42),
        "res_carriers": (393, 56, 38, 30),
        "res_king": (725, 54, 38, 42),
        "res_motivation": (1051, 54, 36, 40),
        "res_pressure": (1375, 54, 36, 38),
    }
    out: dict[str, Image.Image] = {}
    for name, (x, y, w, h) in boxes.items():
        c = rgb[y : y + h, x : x + w]
        border = np.concatenate([c[0:2].reshape(-1, 3), c[-2:].reshape(-1, 3), c[:, 0:2].reshape(-1, 3), c[:, -2:].reshape(-1, 3)])
        bg = np.median(border, axis=0)
        diff = np.linalg.norm(c - bg, axis=2)
        alpha = np.clip((diff - 18.0) / 30.0, 0.0, 1.0)
        mask = (diff > 22.0).astype(np.uint8) * 255
        n, labels, stats, _ = cv2.connectedComponentsWithStats(mask, 8)
        kept = np.zeros_like(mask)
        for i in range(1, n):
            if int(stats[i, cv2.CC_STAT_AREA]) >= 18:
                kept[labels == i] = 255
        filled = np.zeros_like(mask)
        contours, _ = cv2.findContours(kept, cv2.RETR_EXTERNAL, cv2.CHAIN_APPROX_SIMPLE)
        cv2.drawContours(filled, contours, -1, 255, thickness=-1)
        a = np.maximum(alpha, (filled.astype(np.float32) / 255.0) * 0.85)
        a = cv2.GaussianBlur(np.clip(a, 0, 1), (3, 3), 0.4)
        ys, xs = np.where(a > 0.2)
        if len(xs) == 0:
            raise RuntimeError("no pixels for " + name)
        x0, x1 = max(0, int(xs.min()) - 1), min(w, int(xs.max()) + 2)
        y0, y1 = max(0, int(ys.min()) - 1), min(h, int(ys.max()) + 2)
        rgba = np.dstack([np.clip(c[y0:y1, x0:x1], 0, 255).astype(np.uint8), (a[y0:y1, x0:x1] * 255).astype(np.uint8)])
        icon = Image.fromarray(rgba, "RGBA")
        scale = min(28.0 / icon.width, 28.0 / icon.height)
        icon = icon.resize((max(1, int(round(icon.width * scale))), max(1, int(round(icon.height * scale)))), Image.LANCZOS)
        canvas = Image.new("RGBA", (32, 32), (0, 0, 0, 0))
        canvas.alpha_composite(icon, ((32 - icon.width) // 2, (32 - icon.height) // 2))
        out[name] = canvas
    return out


def build_parchment() -> Image.Image:
    rng = np.random.default_rng(31)
    size = 64
    arr = np.zeros((size, size, 3), dtype=np.float32)
    base = np.array([190.0, 173.0, 135.0])
    arr[:] = base
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    arr += (np.sin(y * 0.7 + np.sin(x * 0.15)) * 2.5)[..., None]
    arr += rng.normal(0.0, 2.2, size=(size, size, 1))
    # Едва заметные горизонтальные волокна.
    for yy in (16, 32, 48):
        arr[yy, :, :] -= 5.0
    arr = np.clip(arr, 0, 255).astype(np.uint8)
    rgba = np.dstack([arr, np.full((size, size), 255, dtype=np.uint8)])
    return Image.fromarray(rgba, "RGBA")


def extract_portraits() -> dict[str, Image.Image]:
    im = Image.open(SRC).convert("RGB")
    out: dict[str, Image.Image] = {}
    out["portrait_king"] = im.crop((14, 12, 126, 124)).convert("RGBA")
    out["portrait_peon"] = im.crop((1488, 212, 1564, 288)).convert("RGBA")
    return out


def build_unit_portraits() -> dict[str, Image.Image]:
    paths = {
        "peon": "assets/sprites/goblin_peon_ai/frames/idle_0.png",
        "carrier": "assets/sprites/goblin_peon_ai/frames/idle_0.png",
        "warrior": "assets/sprites/goblin_warrior_ai/frames/idle_0.png",
        "gatherer": "assets/sprites/goblin_gatherer_ai/frames/idle_0.png",
        "archer": "assets/sprites/goblin_archer_ai/frames/idle_0.png",
        "drummer": "assets/sprites/goblin_drummer_ai/frames/idle_0.png",
    }
    out: dict[str, Image.Image] = {}
    for name, rel in paths.items():
        im = Image.open(ROOT / rel).convert("RGBA")
        bbox = im.getbbox()
        if bbox:
            im = im.crop(bbox)
        scale = min(82.0 / im.width, 82.0 / im.height)
        im = im.resize((max(1, int(im.width * scale)), max(1, int(im.height * scale))), Image.LANCZOS)
        canvas = Image.new("RGBA", (96, 96), (0, 0, 0, 0))
        canvas.alpha_composite(im, ((96 - im.width) // 2, (96 - im.height) // 2))
        out["unit_" + name] = canvas
    return out


def build_preview(panel: Image.Image, buttons: dict[str, Image.Image], bars: dict[str, Image.Image], top_icons: dict[str, Image.Image], portraits: dict[str, Image.Image], units: dict[str, Image.Image], parchment: Image.Image) -> None:
    W, H = 1280, 620
    sheet = Image.new("RGB", (W, H), (28, 24, 20))
    d = ImageDraw.Draw(sheet)
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 16)
        small = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf", 12)
    except Exception:
        font = ImageFont.load_default()
        small = font
    d.text((16, 10), "UI-скин из ingame_variant_b.png (assets/ui/skin)", font=font, fill=(240, 220, 160))
    # panel stretched as nine-slice-ish preview: tile corners not needed, show native 84x84 + stretched 300x150 via crop-resize approximation
    sheet.paste(panel.resize((168, 168), Image.NEAREST), (20, 50))
    d.text((20, 224), "panel.png 84×84 (margin 28)", font=small, fill=(220, 205, 175))
    pv = panel.resize((300, 150), Image.LANCZOS)
    sheet.paste(pv, (210, 50))
    d.text((210, 204), "панель в растяжке (9-slice)", font=small, fill=(220, 205, 175))
    # buttons
    bx = 540
    for i, (name, im) in enumerate(buttons.items()):
        sheet.paste(im.resize((120, 82), Image.LANCZOS), (bx + i * 132, 50))
        d.text((bx + i * 132, 136), name.replace("button_", ""), font=small, fill=(220, 205, 175))
    d.text((540, 170), "button.png / hover / pressed / disabled", font=small, fill=(220, 205, 175))
    # bars
    y = 230
    for name in ("bar_green", "bar_gold", "bar_anger"):
        b = bars[name].resize((220, 16), Image.LANCZOS) if name == "bar_anger" else bars[name].resize((32, 16), Image.LANCZOS)
        sheet.paste(b, (360, y), b)
        d.text((300, y), name, font=small, fill=(220, 205, 175))
        y += 24
    d.text((20, 270), "Полосы:", font=small, fill=(220, 205, 175))
    sheet.paste(bars["bar_bg"].resize((220, 16), Image.LANCZOS), (100, 270))
    d.text((20, 300), "Иконки ресурсов:", font=small, fill=(220, 205, 175))
    for i, (name, im) in enumerate(top_icons.items()):
        sheet.paste(im.resize((40, 40), Image.LANCZOS), (160 + i * 50, 278), im.resize((40, 40), Image.LANCZOS))
        d.text((156 + i * 50, 320), name.replace("res_", ""), font=small, fill=(190, 180, 160))
    # portraits
    sheet.paste(portraits["portrait_king"].resize((112, 112), Image.LANCZOS), (20, 370))
    d.text((20, 486), "portrait_king.png", font=small, fill=(220, 205, 175))
    sheet.paste(portraits["portrait_peon"].resize((96, 96), Image.LANCZOS), (150, 380))
    d.text((150, 486), "portrait_peon.png", font=small, fill=(220, 205, 175))
    # units
    ux = 280
    for name, im in units.items():
        sheet.paste(im.resize((84, 84), Image.LANCZOS), (ux, 380), im.resize((84, 84), Image.LANCZOS))
        d.text((ux, 470), name.replace("unit_", ""), font=small, fill=(220, 205, 175))
        ux += 92
    # parchment
    sheet.paste(parchment.resize((160, 96), Image.LANCZOS), (920, 380))
    d.text((920, 482), "parchment.png 64×64", font=small, fill=(220, 205, 175))
    d.text((16, 540), "Все элементы вырезаны/собраны из ingame_variant_b.png; портреты гоблинов уменьшены из игровых AI-кадров.", font=small, fill=(190, 180, 160))
    d.text((16, 562), "Манифест: assets/ui/skin/skin_manifest.json. Скрипт: tools/art/extract_hud_b_skin.py.", font=small, fill=(190, 180, 160))
    sheet.save(OUT / "preview.png", optimize=True)


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    UNITS.mkdir(parents=True, exist_ok=True)

    panel = build_panel_9slice()
    button_base = build_button_9slice()
    buttons = {
        "button": button_base,
        "button_hover": _variant(button_base, 1.14, 1.05, 255),
        "button_pressed": _variant(button_base, 0.80, 0.95, 255),
        "button_disabled": _variant(button_base, 0.70, 0.35, 205),
    }
    bars = build_bars()
    top_icons = extract_top_icons()
    portraits = extract_portraits()
    units = build_unit_portraits()
    parchment = build_parchment()

    panel.save(OUT / "panel.png", optimize=True)
    for name, im in buttons.items():
        im.save(OUT / f"{name}.png", optimize=True)
    for name, im in bars.items():
        im.save(OUT / f"{name}.png", optimize=True)
    for name, im in top_icons.items():
        im.save(OUT / f"{name}.png", optimize=True)
    for name, im in portraits.items():
        im.save(OUT / f"{name}.png", optimize=True)
    for name, im in units.items():
        im.save(UNITS / f"{name}.png", optimize=True)
    parchment.save(OUT / "parchment.png", optimize=True)

    manifest = {
        "schema": 1,
        "source": "art/concepts/ui_menu/ingame_variant_b.png",
        "source_sha256_16": SRC_SHA,
        "generated_by": "tools/art/extract_hud_b_skin.py",
        "skin_name": "ingame_variant_b",
        "game_element": "Игровой HUD, вариант B — «Военный планшет»",
        "preview": "preview.png",
        "in_game_preview": "live_preview.png",
        "panel": {"file": "panel.png", "size": [84, 84], "nine_slice_margin": 28, "usage": "фон панелей, топ-бара, тултипов"},
        "buttons": {name: {"file": f"{name}.png", "size": list(im.size), "nine_slice_margin": 24} for name, im in buttons.items()},
        "bars": {
            "bar_bg": {"file": "bar_bg.png", "size": [24, 16], "usage": "фон полос HP/мотивации/носильщиков/злости"},
            "bar_green": {"file": "bar_green.png", "size": [16, 16], "usage": "заполнение HP"},
            "bar_gold": {"file": "bar_gold.png", "size": [16, 16], "usage": "заполнение мотивации и носильщиков"},
            "bar_anger": {"file": "bar_anger.png", "size": [256, 16], "usage": "градиент шкалы злости людей (зелёный→жёлтый→красный)"},
        },
        "top_icons": {name: {"file": f"{name}.png", "size": [32, 32], "source_box": box} for name, box in zip(top_icons.keys(), [(160, 54, 44, 42), (393, 56, 38, 30), (725, 54, 38, 42), (1051, 54, 36, 40), (1375, 54, 36, 38)])},
        "portraits": {
            "portrait_king": {"file": "portrait_king.png", "size": [112, 112], "source": "топ-бар B (портрет короля в рамке)"},
            "portrait_peon": {"file": "portrait_peon.png", "size": [76, 76], "source": "инспектор B (портрет пеона в рамке)"},
        },
        "units": {name: {"file": f"units/{name}.png", "size": [96, 96], "source": "AI-кадр idle_0 соответствующего класса гоблинов"} for name in units},
        "parchment": {"file": "parchment.png", "size": [64, 64], "usage": "фон ленты событий"},
    }
    (OUT / "skin_manifest.json").write_text(json.dumps(manifest, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    build_preview(panel, buttons, bars, top_icons, portraits, units, parchment)
    print("HUD B skin written:", OUT)
    print("panel", panel.size, "buttons", len(buttons), "bars", len(bars), "icons", len(top_icons), "units", len(units))


if __name__ == "__main__":
    main()
