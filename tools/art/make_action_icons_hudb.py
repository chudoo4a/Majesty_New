#!/usr/bin/env python3
"""Перерисовка иконок действий HUD B («Военный планшет») в читаемом пиксель-стиле.

Концептные иконки `assets/ui/icons/action_*.png` частично нечитаемы: тёмные
заливки, обрезанные силуэты, мусор от подписей концепта внутри кадра. Этот
скрипт рисует 8 иконок действий заново — единый chunky-пиксель-стиль с тёмным
контуром и тёплой палитрой HUD B, прозрачный фон, без текста и рамок — и
собирает из них 8-кадровые полосы `*_idle_strip.png`.

Иконки (64×64 RGBA):
    action_food         — окорок на кости
    action_drum         — боевой барабан с киянками
    action_whip         — свёрнутый кнут (fallback для «Кнута»)
    action_gold_lure    — золотая монета (крутится вокруг вертикальной оси)
    action_bounty       — звезда награды (пульсирует)
    action_explore      — глаз разведки (моргает)
    action_collect_flag — флаг сбора: штандарт на древке (новый)
    action_village_raid — мешок добычи (новый, по мотивам
                          assets/textures/items/village_raid.png)

Полосы (512×64, 8 кадров 64×64, кадр i в Rect2(i*64, 0, 64, 64)) пишутся в
`assets/ui/anim/`. Имена и fps прежних анимаций не меняются — существующие
анимации в игре не ломаются.

Запуск из корня репозитория:
    python3 tools/art/make_action_icons_hudb.py
"""
from __future__ import annotations

import math
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
ICONS = ROOT / "assets" / "ui" / "icons"
ANIM = ROOT / "assets" / "ui" / "anim"

S = 64
FRAMES = 8

# --- Палитра HUD B -----------------------------------------------------------
OUT = (26, 17, 9, 255)        # тёмный контур
GOLD = (230, 178, 60, 255)
GOLD_L = (255, 226, 140, 255)
GOLD_D = (166, 116, 32, 255)
CREAM = (243, 232, 204, 255)
CREAM_D = (206, 190, 154, 255)
RED = (178, 60, 48, 255)
RED_L = (206, 92, 74, 255)
RED_D = (116, 34, 28, 255)
BROWN = (140, 92, 44, 255)
BROWN_L = (190, 138, 76, 255)
BROWN_D = (88, 56, 26, 255)
MEAT = (172, 104, 62, 255)
MEAT_L = (202, 142, 92, 255)
MEAT_D = (126, 72, 42, 255)
GREEN = (60, 122, 78, 255)
GREEN_L = (112, 192, 124, 255)
WHITE = (248, 246, 240, 255)


def _layer() -> Image.Image:
    return Image.new("RGBA", (S, S), (0, 0, 0, 0))


def _clip(layer: Image.Image, mask: Image.Image) -> Image.Image:
    """Обрезает layer по непрозрачной области mask."""
    la = np.array(layer)
    ma = np.array(mask)[..., 3] > 0
    la[..., 3] = np.where(ma, la[..., 3], 0)
    return Image.fromarray(la)


def _outline(img: Image.Image, color=OUT) -> Image.Image:
    """Добавляет тёмный контур по внешнему краю непрозрачной области."""
    a = np.array(img)
    op = a[..., 3] > 0
    nb = np.zeros_like(op)
    nb[1:, :] |= op[:-1, :]
    nb[:-1, :] |= op[1:, :]
    nb[:, 1:] |= op[:, :-1]
    nb[:, :-1] |= op[:, 1:]
    a[nb & ~op] = color
    return Image.fromarray(a)


def _shift(img: Image.Image, dx: int = 0, dy: int = 0) -> Image.Image:
    if dx == 0 and dy == 0:
        return img
    out = _layer()
    out.paste(img, (dx, dy))
    return out


def _squeeze(img: Image.Image, s: float) -> Image.Image:
    """Горизонтальное сжатие вокруг центра (имитация вращения монеты)."""
    if s >= 0.999:
        return img
    w = max(3, int(round(S * s)))
    small = img.resize((w, S), Image.NEAREST)
    out = _layer()
    out.paste(small, ((S - w) // 2, 0))
    return out


# --- Иконки ------------------------------------------------------------------

def _render_food(dy: int = 0) -> Image.Image:
    """Окорок: мясная часть под углом сверху-слева, кость с лопастями снизу-справа."""
    # мясо: вытянутый эллипс, повёрнутый на 45° вдоль оси кости
    meat = _layer()
    dm = ImageDraw.Draw(meat)
    dm.ellipse([11, 21, 43, 43], fill=MEAT)
    shade = _layer()
    ImageDraw.Draw(shade).ellipse([11, 31, 43, 47], fill=MEAT_D)
    meat = _composite(meat, _clip(shade, meat))
    hi = _layer()
    ImageDraw.Draw(hi).ellipse([15, 23, 33, 33], fill=MEAT_L)
    meat = _composite(meat, _clip(hi, meat))
    meat = meat.rotate(-45, resample=Image.NEAREST, center=(27, 32))
    meat = _shift(meat, -4, -6 + dy)

    # кость: короткая, той же осью, с двумя лопастями на конце
    bone = _layer()
    db = ImageDraw.Draw(bone)
    db.line([(35, 35 + dy), (47, 47 + dy)], fill=CREAM_D, width=6)
    db.line([(35, 35 + dy), (46, 46 + dy)], fill=CREAM, width=3)
    db.ellipse([39, 45 + dy, 49, 55 + dy], fill=CREAM)   # лопасть 1
    db.ellipse([45, 39 + dy, 55, 49 + dy], fill=CREAM)   # лопасть 2

    return _composite(meat, bone)


def _composite(base: Image.Image, top: Image.Image) -> Image.Image:
    out = base.copy()
    out.alpha_composite(top)
    return out


def _render_drum(dy: int = 0) -> Image.Image:
    """Боевой барабан: бочка, кожаная голова, золотые полосы и киянки сверху."""
    body = _layer()
    d = ImageDraw.Draw(body)
    d.rounded_rectangle([12, 26 + dy, 52, 57 + dy], radius=6, fill=RED)
    shade = _layer()
    ImageDraw.Draw(shade).rounded_rectangle([40, 26 + dy, 52, 57 + dy], radius=6, fill=RED_D)
    body = _composite(body, _clip(shade, body))

    head = _layer()
    dh = ImageDraw.Draw(head)
    dh.ellipse([9, 17 + dy, 55, 35 + dy], fill=CREAM)
    dh.ellipse([9, 17 + dy, 55, 35 + dy], outline=GOLD_D, width=2)
    dh.ellipse([17, 21 + dy, 47, 31 + dy], outline=CREAM_D, width=1)

    bands = _layer()
    db = ImageDraw.Draw(bands)
    db.rounded_rectangle([12, 36 + dy, 52, 40 + dy], radius=2, fill=GOLD_D)
    db.rounded_rectangle([12, 50 + dy, 52, 54 + dy], radius=2, fill=GOLD_D)
    for x in (18, 27, 36, 45):
        db.ellipse([x - 2, 35 + dy, x + 2, 39 + dy], fill=GOLD)
    for x in (18, 27, 36, 45):
        db.ellipse([x - 2, 49 + dy, x + 2, 53 + dy], fill=GOLD)
    bands = _clip(bands, body)

    sticks = _layer()
    dst = ImageDraw.Draw(sticks)
    dst.line([(14, 11 + dy), (29, 24 + dy)], fill=BROWN_L, width=4)
    dst.line([(50, 11 + dy), (35, 24 + dy)], fill=BROWN_L, width=4)
    dst.ellipse([9, 5 + dy, 19, 15 + dy], fill=CREAM)
    dst.ellipse([45, 5 + dy, 55, 15 + dy], fill=CREAM)

    img = _composite(body, head)
    img = _composite(img, bands)
    img = _composite(img, sticks)
    return img


def _render_whip(dy: int = 0) -> Image.Image:
    """Кнут (fallback): золотая рукоять сверху-справа, свитая лаша ниже."""
    img = _layer()
    d = ImageDraw.Draw(img)
    # свитая лаша: два концентрических витка + хвост к рукояти
    d.ellipse([6, 30 + dy, 46, 55 + dy], outline=BROWN, width=5)
    d.ellipse([16, 38 + dy, 40, 50 + dy], outline=BROWN_D, width=4)
    d.line([(36, 27 + dy), (26, 36 + dy)], fill=BROWN_D, width=5)
    # рукоять
    d.line([(48, 13 + dy), (37, 27 + dy)], fill=BROWN, width=7)
    d.line([(47, 14 + dy), (38, 26 + dy)], fill=BROWN_L, width=3)
    d.ellipse([44, 5 + dy, 56, 17 + dy], fill=GOLD)
    d.ellipse([47, 8 + dy, 53, 14 + dy], fill=GOLD_L)
    return img


def _render_gold(dy: int = 0) -> Image.Image:
    """Золотая монета с ромбовидным клеймом и бликом."""
    img = _layer()
    d = ImageDraw.Draw(img)
    d.ellipse([9, 9 + dy, 55, 55 + dy], fill=GOLD)
    d.ellipse([15, 15 + dy, 49, 49 + dy], outline=GOLD_D, width=2)
    d.polygon(
        [(32, 19 + dy), (44, 32 + dy), (32, 45 + dy), (20, 32 + dy)],
        fill=GOLD_D,
    )
    d.polygon(
        [(32, 23 + dy), (39, 32 + dy), (32, 41 + dy), (25, 32 + dy)],
        fill=GOLD,
    )
    hi = _layer()
    ImageDraw.Draw(hi).ellipse([15, 13 + dy, 31, 25 + dy], fill=GOLD_L)
    img = _composite(img, _clip(hi, img))
    d = ImageDraw.Draw(img)
    d.ellipse([9, 9 + dy, 55, 55 + dy], outline=GOLD_D, width=3)
    return img


def _star_points(cx: float, cy: float, r: float, inner: float = 0.47):
    pts = []
    for i in range(10):
        ang = math.radians(-90 + i * 36)
        rr = r if i % 2 == 0 else r * inner
        pts.append((cx + rr * math.cos(ang), cy + rr * math.sin(ang)))
    return pts


def _render_bounty(scale: float = 1.0, dy: int = 0) -> Image.Image:
    """Звезда награды с пульсацией."""
    cx, cy = 32, 32 + dy
    img = _layer()
    d = ImageDraw.Draw(img)
    d.polygon(_star_points(cx, cy, 24 * scale), fill=GOLD)
    inner = _layer()
    ImageDraw.Draw(inner).polygon(_star_points(cx, cy, 14 * scale), fill=GOLD_L)
    img = _composite(img, _clip(inner, img))
    d = ImageDraw.Draw(img)
    d.polygon(_star_points(cx, cy, 6 * scale), fill=GOLD_D)
    # искра-ромб сверху справа
    sx = int(50 - 6 * (scale - 1))
    sy = int(12 + dy)
    d.polygon([(sx, sy - 4), (sx + 4, sy), (sx, sy + 4), (sx - 4, sy)], fill=WHITE)
    d.polygon([(sx, sy - 2), (sx + 2, sy), (sx, sy + 2), (sx - 2, sy)], fill=GOLD_L)
    return img


def _render_explore(k: float = 1.0, dy: int = 0) -> Image.Image:
    """Глаз разведки; k — степень раскрытия (1 — открыт, 0 — закрыт)."""
    cy = 32 + dy
    pts_top = []
    pts_bot = []
    for x in range(6, 58):
        t = math.sin(math.pi * (x - 6) / 52.0)
        pts_top.append((x, cy - 17 * k * t))
    for x in range(57, 5, -1):
        t = math.sin(math.pi * (x - 6) / 52.0)
        pts_bot.append((x, cy + 13 * k * t))

    mask = _layer()
    ImageDraw.Draw(mask).polygon(pts_top + pts_bot, fill=(255, 255, 255, 255))

    sclera = _layer()
    ImageDraw.Draw(sclera).polygon(pts_top + pts_bot, fill=CREAM)

    img = sclera
    if k > 0.35:
        iris = _layer()
        di = ImageDraw.Draw(iris)
        r = 10 * min(1.0, k + 0.2)
        di.ellipse([32 - r, cy - r, 32 + r, cy + r], fill=GREEN)
        di.ellipse([32 - r, cy - r, 32 + r, cy + r], outline=GREEN_L, width=1)
        di.ellipse([27, cy - 5, 37, cy + 5], fill=(38, 84, 54, 255))
        di.ellipse([29, cy - 4, 35, cy - 1], fill=WHITE)
        img = _composite(img, _clip(iris, mask))
    return img


def _render_collect_flag(phase: float = 0.0, dy: int = 0) -> Image.Image:
    """Флаг сбора: древко с золотым навершием, стяг с волной, каменный опор."""
    pole = _layer()
    dp = ImageDraw.Draw(pole)
    dp.rectangle([17, 10 + dy, 21, 56 + dy], fill=BROWN_L)
    dp.rectangle([20, 10 + dy, 21, 56 + dy], fill=BROWN_D)
    dp.ellipse([14, 4 + dy, 24, 14 + dy], fill=GOLD)
    dp.ellipse([16, 6 + dy, 22, 12 + dy], fill=GOLD_L)
    # опора — каменная насыпь у основания
    dp.polygon([(5, 58), (34, 58), (29, 52), (10, 52)], fill=BROWN_D)
    dp.polygon([(9, 54), (30, 54), (27, 52), (12, 52)], fill=BROWN)

    banner = _layer()
    db = ImageDraw.Draw(banner)
    pts = [(22, 11), (55, 11), (46, 26), (55, 41), (22, 41)]
    db.polygon(pts, fill=RED)
    db.polygon([(22, 11), (55, 11), (54, 15), (22, 15)], fill=GOLD)
    db.polygon([(22, 37), (54, 37), (55, 41), (22, 41)], fill=GOLD)
    db.polygon([(22, 22), (34, 22), (34, 30), (22, 30)], fill=GOLD_D)
    db.polygon([(22, 24), (31, 24), (31, 28), (22, 28)], fill=GOLD_L)

    # волна стяга: сдвиг каждого столбца по синусу
    a = np.array(banner)
    out = np.zeros_like(a)
    for x in range(S):
        s = int(round(2.0 * math.sin(phase + (x - 22) * 0.30))) if x >= 20 else 0
        out[:, x] = np.roll(a[:, x], s, axis=0)
    banner = Image.fromarray(out)

    img = _composite(pole, banner)
    return img


def _render_village_raid(dy: int = 0) -> Image.Image:
    """Мешок добычи: широкий кошелёк, горлышко с перевязью, золото у подножия."""
    sack = _layer()
    d = ImageDraw.Draw(sack)
    # широкое дно + сужающиеся плечи к горлышку + завязанный узел сверху
    d.ellipse([9, 30 + dy, 55, 58 + dy], fill=RED)
    d.polygon([(26, 18 + dy), (38, 18 + dy), (53, 44 + dy), (11, 44 + dy)], fill=RED)
    d.ellipse([25, 8 + dy, 37, 22 + dy], fill=RED)   # сборка ткани слева
    d.ellipse([31, 10 + dy, 42, 23 + dy], fill=RED)  # сборка ткани справа

    shade = _layer()
    ImageDraw.Draw(shade).polygon(
        [(44, 18 + dy), (57, 46 + dy), (57, 60 + dy), (44, 60 + dy)], fill=RED_D
    )
    sack = _composite(sack, _clip(shade, sack))

    hi = _layer()
    ImageDraw.Draw(hi).ellipse([16, 38 + dy, 31, 52 + dy], fill=RED_L)
    sack = _composite(sack, _clip(hi, _sack_mask(dy)))

    # перевязь на горлышке
    rope = _layer()
    dr = ImageDraw.Draw(rope)
    dr.rounded_rectangle([24, 23 + dy, 40, 28 + dy], radius=2, fill=BROWN_D)
    dr.ellipse([37, 21 + dy, 46, 30 + dy], fill=BROWN_D)
    dr.ellipse([39, 23 + dy, 44, 28 + dy], fill=BROWN_L)
    sack = _composite(sack, rope)

    # рассыпанное золото у подножия
    coins = _layer()
    dc = ImageDraw.Draw(coins)
    for (x0, y0, x1, y1) in ((6, 46, 22, 60), (44, 48, 58, 60)):
        dc.ellipse([x0, y0 + dy, x1, y1 + dy], fill=GOLD)
        cx, cy = (x0 + x1) / 2, (y0 + y1) / 2 + dy
        rr = (x1 - x0) / 2 - 3
        dc.ellipse([cx - rr, cy - rr, cx + rr, cy + rr], outline=GOLD_D, width=1)
    img = _composite(sack, coins)
    return img


def _sack_mask(dy: int) -> Image.Image:
    m = _layer()
    d = ImageDraw.Draw(m)
    d.ellipse([9, 30 + dy, 55, 58 + dy], fill=(255, 255, 255, 255))
    d.polygon([(26, 18 + dy), (38, 18 + dy), (53, 44 + dy), (11, 44 + dy)], fill=(255, 255, 255, 255))
    d.ellipse([25, 8 + dy, 37, 22 + dy], fill=(255, 255, 255, 255))
    d.ellipse([31, 10 + dy, 42, 23 + dy], fill=(255, 255, 255, 255))
    return m


# --- Сборка ------------------------------------------------------------------

def _bobs(seq):
    return [{"dy": v} for v in seq]


def _build(name: str, frames: list[dict], fps: float, icon_params: dict, draw) -> None:
    strip = Image.new("RGBA", (S * FRAMES, S), (0, 0, 0, 0))
    for i, p in enumerate(frames):
        frame = _outline(draw(**p))
        strip.paste(frame, (i * S, 0))
    strip.save(ANIM / f"{name}_idle_strip.png")

    icon = _outline(draw(**icon_params))
    icon.save(ICONS / f"{name}.png")
    print(f"  {name}: icon + strip (fps={fps})")


def _update_manifest() -> None:
    """Обновляет assets/ui/ui_manifest.json: перерисованные и новые иконки/анимации."""
    import json

    path = ROOT / "assets" / "ui" / "ui_manifest.json"
    data = json.loads(path.read_text(encoding="utf-8"))

    src_old = "ingame_variant_b.png"
    src_redraw = "ingame_variant_b.png → перерисовано в стиле HUD B (tools/art/make_action_icons_hudb.py)"
    src_new = "новый ассет в стиле HUD B (tools/art/make_action_icons_hudb.py)"

    icons = {
        "action_food": {
            "path": "icons/action_food.png",
            "size": [64, 64],
            "alt": "Еда (H) — окорок на кости",
            "game_element": "Стимул «Еда» (H), покупной рацион; иконка кнопки/маркера еды",
            "source": src_redraw,
        },
        "action_drum": {
            "path": "icons/action_drum.png",
            "size": [64, 64],
            "alt": "Барабан (B) — боевой барабан с киянками",
            "game_element": "Стимул «Барабан» (B), гоблинский боевой барабан; иконка кнопки/маркера",
            "source": src_redraw,
        },
        "action_whip": {
            "path": "icons/action_whip.png",
            "size": [64, 64],
            "alt": "Кнут (V) — свёрнутый кнут (fallback)",
            "game_element": "Стимул «Кнут» (V); запасная иконка, основная кнопка заменена на «Флаг сбора»",
            "source": src_redraw,
        },
        "action_gold_lure": {
            "path": "icons/action_gold_lure.png",
            "size": [64, 64],
            "alt": "Золото-приманка (G) — золотая монета",
            "game_element": "Стимул «Золото-приманка» (G), золотая монета; иконка кнопки/маркера",
            "source": src_redraw,
        },
        "action_bounty": {
            "path": "icons/action_bounty.png",
            "size": [64, 64],
            "alt": "Награда (T) — звезда награды",
            "game_element": "Награда/баунти (T), звезда награды; иконка кнопки/маркера",
            "source": src_redraw,
        },
        "action_explore": {
            "path": "icons/action_explore.png",
            "size": [64, 64],
            "alt": "Разведка (E) — глаз",
            "game_element": "Разведка (E); глаз разведки в HUD — отличим от «Флага сбора»",
            "source": src_redraw,
        },
        "action_collect_flag": {
            "path": "icons/action_collect_flag.png",
            "size": [64, 64],
            "alt": "Флаг сбора — штандарт на древке",
            "game_element": "Флаг сбора/сборный пункт; замена «Кнута» в нижнем меню, отличим от глаза разведки и золота",
            "source": src_new,
        },
        "action_village_raid": {
            "path": "icons/action_village_raid.png",
            "size": [64, 64],
            "alt": "Разорить деревню — мешок добычи",
            "game_element": "Разорение деревни/набег: кошелёк с добычей (по мотивам assets/textures/items/village_raid.png); отличим от золотой монеты по силуэту и цвету",
            "source": src_new,
        },
    }
    for key, meta in icons.items():
        if key in data.get("icons", {}):
            data["icons"][key].update(meta)
        else:
            data.setdefault("icons", {})[key] = meta

    anims = {
        "action_food_idle": ("action_food_idle_strip.png", 6.0,
                             "Окорок слегка покачивается вверх-вниз"),
        "action_drum_idle": ("action_drum_idle_strip.png", 10.0,
                             "Боевой барабан покачивается в такт ударам"),
        "action_whip_idle": ("action_whip_idle_strip.png", 10.0,
                             "Свёрнутый кнут покачивается (fallback-анимация)"),
        "action_gold_lure_idle": ("action_gold_lure_idle_strip.png", 6.0,
                                  "Монета крутится вокруг вертикальной оси с бликом"),
        "action_bounty_idle": ("action_bounty_idle_strip.png", 6.0,
                               "Звезда награды пульсирует и переливается искрой"),
        "action_explore_idle": ("action_explore_idle_strip.png", 6.0,
                                "Глаз разведки моргает"),
        "action_collect_flag_idle": ("action_collect_flag_idle_strip.png", 6.0,
                                     "Стяг флага сбора расходится волной"),
        "action_village_raid_idle": ("action_village_raid_idle_strip.png", 6.0,
                                     "Мешок добычи слегка покачивается"),
    }
    for key, (strip, fps, desc) in anims.items():
        entry = data.setdefault("animations", {}).setdefault(key, {})
        entry.update({
            "strip": f"anim/{strip}",
            "frames": 8,
            "cell": [64, 64],
            "fps": fps,
            "loop": True,
            "kind": "ui_hover_idle",
            "game_element": desc,
        })

    data["icon_generator"] = "tools/art/make_action_icons_hudb.py"
    data["icon_style"] = (
        "Все иконки действий — единый читаемый пиксель-стиль HUD B: "
        "64×64 RGBA, прозрачный фон, тёмный контур, без текста и рамок"
    )
    data["redrawn_from_concept"] = sorted(
        k for k, v in data["icons"].items()
        if k.startswith("action_") and src_redraw in str(v.get("source", ""))
    )
    # исходники концептов не менялись — хеши остаются валидными
    path.write_text(json.dumps(data, ensure_ascii=False, indent=2) + "\n", encoding="utf-8")
    print("  ui_manifest.json обновлён")


def _build_preview() -> None:
    """Контактный лист assets/ui/preview.png: иконки, полосы, декор меню."""
    from PIL import ImageFont

    def _font(size: int):
        for p in (
            "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
            "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
            "/usr/share/fonts/dejavu/DejaVuSans.ttf",
        ):
            try:
                return ImageFont.truetype(p, size)
            except OSError:
                continue
        return ImageFont.load_default()

    actions = [
        ("action_food", "Еда"),
        ("action_drum", "Барабан"),
        ("action_whip", "Кнут (fallback)"),
        ("action_gold_lure", "Золото-приманка"),
        ("action_bounty", "Награда"),
        ("action_explore", "Разведка"),
        ("action_collect_flag", "Флаг сбора"),
        ("action_village_raid", "Разорить деревню"),
    ]
    f_title = _font(20)
    f_sub = _font(13)
    f_label = _font(13)
    f_small = _font(12)

    bg = (30, 22, 14, 255)
    gold = (235, 186, 74, 255)
    cream = (238, 226, 200, 255)

    W = 1280
    icons_row_h = 128 + 46
    strip_row_h = 64 + 26
    H = 96 + icons_row_h + strip_row_h * 4 + 14 + 130 + 160 + 60
    sheet = Image.new("RGBA", (W, H), bg)
    d = ImageDraw.Draw(sheet)

    d.text((16, 12), "UI-спрайты из концептов «Король Гоблинов» (assets/ui)", font=f_title, fill=gold)
    d.text((16, 44), "Иконки действий 64×64 (увеличены ×2), полосы анимаций 8×64×64 (×1)", font=f_sub, fill=cream)
    d.text((16, 64), "Единый пиксель-стиль HUD B («Военный планшет»): RGBA, прозрачный фон, без текста и рамок", font=f_sub, fill=cream)

    y_icons = 96
    for i, (name, label) in enumerate(actions):
        x = 16 + i * 156
        icon = Image.open(ICONS / f"{name}.png").convert("RGBA").resize((128, 128), Image.NEAREST)
        sheet.alpha_composite(icon, (x, y_icons))
        tw = d.textlength(label, font=f_label)
        d.text((x + (128 - tw) / 2, y_icons + 132), label, font=f_label, fill=cream)

    y_strips = y_icons + icons_row_h + 8
    for i, (name, label) in enumerate(actions):
        col, row = i % 2, i // 2
        x = 16 + col * 640
        y = y_strips + row * strip_row_h
        d.text((x, y), f"{name}_idle  ({label})", font=f_small, fill=gold)
        strip = Image.open(ANIM / f"{name}_idle_strip.png").convert("RGBA")
        sheet.alpha_composite(strip, (x, y + 18))

    y_dec = y_strips + strip_row_h * 4 + 14
    crown = Image.open(ICONS / "crown_emblem.png").convert("RGBA")
    sheet.alpha_composite(crown, (16, y_dec))
    d.text((16, y_dec + 100), "crown_emblem (96×96)", font=f_small, fill=cream)
    crown_strip = Image.open(ANIM / "crown_idle_strip.png").convert("RGBA")
    crown_strip = crown_strip.resize((crown_strip.width // 2, crown_strip.height // 2), Image.NEAREST)
    sheet.alpha_composite(crown_strip, (140, y_dec + 30))
    d.text((540, y_dec + 30), "crown_idle (96×96, 8 кадров)", font=f_small, fill=gold)

    y_dec2 = y_dec + 130
    fire = Image.open(ICONS / "campfire.png").convert("RGBA")
    sheet.alpha_composite(fire, (16, y_dec2 - 16))
    d.text((16, y_dec2 + 110), "campfire (128×128)", font=f_small, fill=cream)
    fire_strip = Image.open(ANIM / "campfire_loop_strip.png").convert("RGBA")
    fire_strip = fire_strip.resize((fire_strip.width // 2, fire_strip.height // 2), Image.NEAREST)
    sheet.alpha_composite(fire_strip, (160, y_dec2 + 30))
    d.text((700, y_dec2 + 30), "campfire_loop (128×128, 8 кадров)", font=f_small, fill=gold)

    y_foot = y_dec2 + 160
    for line in (
        "Анимации: 8 кадров в ряд, ячейка 64×64 (иконки), 96×96 (корона), 128×128 (костёр).",
        "Число кадров, fps и цикл — в assets/ui/ui_manifest.json; концепты — docs/wiki/UIAssets.md.",
        "Иконки действий: tools/art/make_action_icons_hudb.py; корона, костёр и фоны: extract_ui_concepts.py.",
    ):
        d.text((16, y_foot), line, font=f_sub, fill=cream)
        y_foot += 22

    sheet.crop((0, 0, W, y_foot + 12)).convert("RGB").save(ROOT / "assets" / "ui" / "preview.png")
    print("  preview.png обновлён")


def main() -> None:
    ICONS.mkdir(parents=True, exist_ok=True)
    ANIM.mkdir(parents=True, exist_ok=True)
    print("Перерисовка иконок действий HUD B…")

    _build(
        "action_food",
        _bobs([0, -1, -2, -1, 0, 1, 2, 1]),
        6.0,
        {"dy": 0},
        _render_food,
    )
    _build(
        "action_drum",
        _bobs([0, -1, -1, 0, 0, 1, 1, 0]),
        10.0,
        {"dy": 0},
        _render_drum,
    )
    _build(
        "action_whip",
        _bobs([0, -1, -1, 0, 0, 1, 1, 0]),
        10.0,
        {"dy": 0},
        _render_whip,
    )
    _build(
        "action_gold_lure",
        [{"dy": 0, "s": s} for s in (1.0, 0.78, 0.5, 0.28, 0.5, 0.78, 1.0, 1.0)],
        6.0,
        {"dy": 0},
        lambda dy=0, s=1.0: _squeeze(_render_gold(dy), s),
    )
    _build(
        "action_bounty",
        [{"dy": 0, "scale": v} for v in (1.0, 1.05, 1.1, 1.05, 1.0, 0.96, 0.94, 0.96)],
        6.0,
        {"dy": 0},
        lambda dy=0, scale=1.0: _render_bounty(scale, dy),
    )
    _build(
        "action_explore",
        [{"dy": 0, "k": v} for v in (1.0, 1.0, 1.0, 0.8, 0.12, 0.8, 1.0, 1.0)],
        6.0,
        {"dy": 0},
        lambda dy=0, k=1.0: _render_explore(k, dy),
    )
    _build(
        "action_collect_flag",
        [{"dy": 0, "phase": 2 * math.pi * i / FRAMES} for i in range(FRAMES)],
        6.0,
        {"dy": 0, "phase": 0.0},
        _render_collect_flag,
    )
    _build(
        "action_village_raid",
        _bobs([0, -1, -1, 0, 0, 1, 1, 0]),
        6.0,
        {"dy": 0},
        _render_village_raid,
    )
    _update_manifest()
    _build_preview()
    print("Готово.")


if __name__ == "__main__":
    main()
