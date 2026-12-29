#!/usr/bin/env python3
"""Генерирует 9 PNG биомных объектов (64x64 RGBA) для assets/sprites/biome_objects.

Стиль: top-down 2D, приглушённая землистая палитра, тёмно-коричневый контур,
мягкая cel-заливка, без текста и без встроенной тени-плашки; якорь bottom-center.
Запуск: python3 tools/art/generate_biome_objects.py
"""
from __future__ import annotations
import math
import random
from pathlib import Path
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parents[2]
OUT = ROOT / "assets" / "sprites" / "biome_objects"
S = 8  # supersampling: 64 * 8 = 512

OUTLINE = (47, 42, 28, 255)
OUTLINE_DARK = (32, 27, 18, 255)
HILITE = (255, 255, 240, 80)


def rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def P(x, y):
    return (x * S, y * S)


def poly(d, pts, fill, outline=OUTLINE, width=1.5):
    pp = [P(x, y) for x, y in pts]
    d.polygon(pp, fill=fill)
    if outline is not None and width > 0:
        d.line(pp + [pp[0]], fill=outline, width=max(1, int(width * S)), joint="curve")


def ell(d, box, fill, outline=OUTLINE, width=1.5):
    x0, y0, x1, y1 = box
    bb = [x0 * S, y0 * S, x1 * S, y1 * S]
    d.ellipse(bb, fill=fill, outline=outline, width=max(1, int(width * S)))


def ln(d, pts, fill, width=1.5):
    pp = [P(x, y) for x, y in pts]
    d.line(pp, fill=fill, width=max(1, int(width * S)), joint="curve")


def blade(d, x0, y0, x1, y1, bend, fill, width=2.2, outline=OUTLINE):
    # изогнутая травинка-полигон с контуром
    mx, my = (x0 + x1) * 0.5 + bend, (y0 + y1) * 0.5
    w = width * 0.5
    dx, dy = x1 - x0, y1 - y0
    ln_ = max(1e-3, math.hypot(dx, dy))
    nx, ny = -dy / ln_ * w, dx / ln_ * w
    pts = [
        (x0 - nx * 0.6, y0 - ny * 0.6),
        (mx - nx, my - ny),
        (x1 - nx * 0.15, y1 - ny * 0.15),
        (x1 + nx * 0.15, y1 + ny * 0.15),
        (mx + nx, my + ny),
        (x0 + nx * 0.6, y0 + ny * 0.6),
    ]
    poly(d, pts, fill, outline, 1.15)


def grain(img, seed, amount=3.2):
    rng = random.Random(seed)
    px = img.load()
    w, h = img.size
    for y in range(h):
        for x in range(w):
            r, g, b, a = px[x, y]
            if a > 0:
                n = rng.randint(-int(amount), int(amount))
                px[x, y] = (max(0, min(255, r + n)), max(0, min(255, g + n)), max(0, min(255, b + n)), a)
    return img


def base_canvas():
    img = Image.new("RGBA", (64 * S, 64 * S), (0, 0, 0, 0))
    return img, ImageDraw.Draw(img, "RGBA")


def save(img, name, seed):
    img = img.resize((64, 64), Image.LANCZOS)
    img = grain(img, seed, 3.0)
    img.save(OUT / f"{name}.png")
    print("wrote", OUT / f"{name}.png")


def draw_tall_grass():
    img, d = base_canvas()
    rng = random.Random(1101)
    cols = [(86, 108, 56, 255), (108, 126, 64, 255), (128, 140, 74, 255), (72, 96, 50, 255)]
    # задние тёмные травинки
    for x, y, tx, ty, bend, c in [
        (22, 60, 12, 30, -5, cols[3]), (30, 61, 26, 16, -2, cols[0]),
        (34, 61, 42, 18, 3, cols[0]), (40, 60, 54, 28, 6, cols[3]),
        (26, 60, 18, 24, -3, cols[0]), (38, 60, 48, 22, 4, cols[0]),
    ]:
        blade(d, x, y, tx, ty, bend, c, 2.6)
    # передние светлые + сухие колоски
    for x, y, tx, ty, bend, c in [
        (28, 61, 22, 18, -4, cols[1]), (32, 61, 32, 12, 0, cols[2]),
        (36, 61, 44, 16, 4, cols[1]), (24, 61, 15, 38, -3, cols[2]),
        (41, 61, 51, 36, 4, cols[2]), (31, 61, 28, 28, -2, cols[1]),
    ]:
        blade(d, x, y, tx, ty, bend, c, 2.3)
    # сухие метёлки
    for tx, ty in [(20, 16), (33, 10), (45, 14)]:
        ell(d, [tx - 1.8, ty - 3.0, tx + 1.8, ty + 2.6], (190, 166, 98, 255), OUTLINE, 1.0)
    # пара мелких травинок у основания
    for _ in range(5):
        bx = rng.uniform(18, 46)
        blade(d, bx, 61.5, bx + rng.uniform(-5, 5), rng.uniform(40, 50), rng.uniform(-2, 2), cols[3], 1.8)
    save(img, "meadow_tall_grass", 1101)


def draw_haystack():
    img, d = base_canvas()
    rng = random.Random(1202)
    # стог-купол
    pts = [(10, 59), (11, 48), (17, 37), (25, 27), (32, 22), (39, 24), (47, 32), (53, 43), (55, 53), (53, 60), (32, 62)]
    poly(d, pts, (194, 160, 88, 255), OUTLINE, 1.6)
    # теневая правая часть
    poly(d, [(32, 22), (39, 24), (47, 32), (53, 43), (55, 53), (53, 60), (32, 62)], (154, 122, 68, 255), None, 0)
    # светлая верхушка
    poly(d, [(16, 39), (24, 28), (32, 23), (38, 26), (30, 36), (22, 48), (13, 52)], (220, 190, 120, 255), None, 0)
    # соломенные штрихи
    for _ in range(46):
        x = rng.uniform(13, 52)
        y = rng.uniform(29, 58)
        ang = rng.uniform(-0.8, 0.5)
        l = rng.uniform(2.5, 6.0)
        col = rng.choice([(156, 122, 66), (226, 198, 128), (134, 102, 56), (206, 174, 102)])
        ln(d, [(x, y), (x + math.cos(ang) * l, y + math.sin(ang) * l)], rgba(col, 230), 1.0)
    # перевязка-верёвка
    ln(d, [(19, 47), (32, 44), (48, 48)], (104, 76, 42, 255), 1.6)
    ln(d, [(20, 49), (32, 46), (47, 50)], (142, 108, 62, 255), 0.8)
    # деревянные вилы/палка у стога
    ln(d, [(44, 57), (50, 26)], OUTLINE_DARK, 2.2)
    ln(d, [(44.5, 56), (49.4, 27)], (146, 108, 64, 255), 1.0)
    poly(d, [(50, 26), (47.5, 22), (50, 23.5)], (170, 170, 158, 255), OUTLINE, 0.8)
    poly(d, [(50, 26), (52.8, 22.5), (51.5, 25)], (170, 170, 158, 255), OUTLINE, 0.8)
    save(img, "meadow_haystack", 1202)


def draw_forest_thicket():
    img, d = base_canvas()
    rng = random.Random(1303)
    # дальние ветки/листва
    branches = [(14, 58), (20, 42), (18, 28), (26, 18), (38, 14), (48, 24), (52, 40), (50, 56)]
    ln(d, branches[:4], OUTLINE_DARK, 3.0)
    ln(d, branches[4:], OUTLINE_DARK, 3.0)
    # кусты-кляксы
    blobs = [
        (19, 47, 11, 11, (48, 76, 46), (66, 96, 56)),
        (31, 50, 13, 11, (54, 86, 50), (76, 108, 62)),
        (44, 47, 12, 12, (48, 76, 46), (68, 98, 56)),
        (25, 35, 11, 10, (60, 92, 54), (84, 116, 66)),
        (39, 34, 12, 11, (56, 88, 52), (78, 110, 60)),
        (32, 42, 12, 10, (66, 98, 58), (92, 124, 70)),
    ]
    for cx, cy, rx, ry, dark, light in blobs:
        ell(d, [cx - rx, cy - ry, cx + rx, cy + ry], dark, OUTLINE, 1.5)
        ell(d, [cx - rx * 0.75, cy - ry * 0.85, cx + rx * 0.2, cy - ry * 0.05], light, None, 0)
        # листья-мазки
        for _ in range(5):
            a = rng.uniform(0, math.tau)
            lx, ly = cx + math.cos(a) * rx * 0.5, cy + math.sin(a) * ry * 0.5
            ell(d, [lx - 2.0, ly - 1.2, lx + 2.0, ly + 1.2], light, None, 0)
    # папоротники/трава снизу
    for x in [14, 20, 27, 45, 51, 57]:
        blade(d, x, 60, x + rng.uniform(-5, 5), rng.uniform(40, 48), rng.uniform(-2, 2), (62, 94, 52, 255), 2.0)
    # маленькие грибы
    for gx, gy in [(22, 50), (47, 42)]:
        ln(d, [(gx, gy), (gx, gy + 3)], (228, 214, 178, 255), 1.4)
        ell(d, [gx - 2.8, gy - 3.4, gx + 2.8, gy + 0.6], (152, 62, 48, 255), OUTLINE, 0.9)
        ell(d, [gx - 1.2, gy - 2.4, gx - 0.2, gy - 1.4], (238, 220, 180, 255), None, 0)
    save(img, "forest_thicket", 1303)


def draw_forest_windfall():
    img, d = base_canvas()
    rng = random.Random(1404)
    # корни слева снизу
    for pts, w in [
        ([(9, 55), (16, 51), (22, 50)], 2.6), ([(10, 60), (17, 55), (23, 54)], 2.2),
        ([(17, 46), (23, 44)], 2.0), ([(15, 59), (22, 58)], 2.0),
    ]:
        ln(d, pts, OUTLINE_DARK, w + 1.4)
        ln(d, pts, (106, 78, 48, 255), w)
    # поваленное бревно по диагонали
    body = [(16, 50), (45, 28), (51, 35), (24, 57)]
    poly(d, body, (112, 82, 50, 255), OUTLINE, 1.8)
    # верхняя светлая грань
    poly(d, [(18, 49), (45, 29), (47, 32), (21, 52)], (146, 112, 68, 255), None, 0)
    # торец справа
    ell(d, [44, 28, 53, 39], (172, 134, 82, 255), OUTLINE, 1.5)
    ell(d, [46.2, 30.2, 50.8, 36.8], (134, 100, 58, 255), OUTLINE, 0.8)
    # обломанная ветка сверху
    ln(d, [(32, 39), (39, 25), (44, 20)], OUTLINE_DARK, 2.6)
    ln(d, [(32, 39), (39, 25), (43, 21)], (126, 94, 58, 255), 1.3)
    # мох
    for cx, cy, rx, ry in [(24, 48, 6, 2.2), (34, 39, 7, 2.6), (42, 33, 4, 2.0)]:
        ell(d, [cx - rx, cy - ry, cx + rx, cy + ry], (78, 112, 58, 255), None, 0)
    # листья/щепки вокруг
    for _ in range(8):
        x, y = rng.uniform(10, 54), rng.uniform(40, 61)
        ln(d, [(x, y), (x + rng.uniform(-3, 3), y + rng.uniform(-1.5, 1.5))], (176, 140, 78, 255), 1.1)
    save(img, "forest_windfall", 1404)


def draw_bog_reeds():
    img, d = base_canvas()
    rng = random.Random(1505)
    cols = [(78, 96, 52, 255), (98, 112, 60, 255), (116, 124, 68, 255), (64, 82, 46, 255)]
    # основание-кочка
    ell(d, [20, 54, 44, 63], (82, 70, 46, 255), OUTLINE, 1.5)
    ell(d, [23, 55, 39, 60], (112, 96, 62, 255), None, 0)
    # стебли
    stems = [(24, 57, 20, 22), (28, 58, 29, 14), (32, 58, 36, 17), (36, 58, 43, 24),
             (40, 57, 48, 28), (26, 57, 23, 32), (38, 57, 41, 30)]
    for x0, y0, x1, y1 in stems:
        blade(d, x0, y0, x1, y1, rng.uniform(-1.5, 1.5), rng.choice(cols), 1.8)
    # рогоз-головки
    for tx, ty, ang in [(20, 22, -0.3), (29, 14, 0.05), (36, 17, 0.25), (43, 24, 0.35), (48, 28, 0.5)]:
        dx, dy = math.cos(ang), math.sin(ang)
        p0 = (tx - dx * 3.8, ty - dy * 3.8)
        p1 = (tx + dx * 3.8, ty + dy * 3.8)
        ln(d, [p0, p1], OUTLINE_DARK, 4.2)
        ln(d, [p0, p1], (116, 78, 46, 255), 2.4)
        ln(d, [(p0[0] - 0.5, p0[1] - 0.5), (p1[0] - 0.5, p1[1] - 0.5)], (156, 112, 68, 255), 0.8)
    # листья-дуги
    for x in [22, 34, 44]:
        blade(d, x, 59, x + rng.uniform(-8, 8), 40, rng.uniform(-3, 3), cols[3], 2.2)
    save(img, "bog_reeds", 1505)


def draw_bog_mire():
    img, d = base_canvas()
    rng = random.Random(1606)
    # илистая кромка
    rim = [(7, 47), (12, 34), (24, 27), (39, 26), (51, 32), (57, 44), (54, 55), (41, 62), (24, 62), (11, 57)]
    poly(d, rim, (104, 88, 56, 255), OUTLINE, 1.6)
    # тёмная вода
    water = [(11, 47), (16, 37), (26, 31), (39, 30), (49, 35), (53, 44), (50, 53), (40, 58), (25, 59), (14, 54)]
    poly(d, water, (56, 74, 58, 255), OUTLINE_DARK, 1.2)
    poly(d, [(18, 38), (27, 33), (39, 32), (47, 36), (36, 39), (24, 41)], (84, 104, 76, 255), None, 0)
    poly(d, [(16, 50), (26, 55), (40, 54), (49, 48), (43, 56), (31, 58), (20, 55)], (38, 52, 42, 255), None, 0)
    # блики/рябь
    for cx, cy, rx, ry in [(28, 43, 5, 1.4), (40, 46, 4, 1.2), (24, 50, 3, 1.0)]:
        ell(d, [cx - rx, cy - ry, cx + rx, cy + ry], None, (122, 142, 100, 220), 0.8)
    # пузыри
    for cx, cy, r in [(33, 46, 1.5), (45, 40, 1.2), (22, 43, 1.1)]:
        ell(d, [cx - r, cy - r, cx + r, cy + r], (34, 44, 38, 255), OUTLINE_DARK, 0.7)
        ell(d, [cx - r * 0.5, cy - r * 0.5, cx, cy], (150, 166, 126, 255), None, 0)
    # пара травинок/камыша по краю
    for x in [13, 50, 54]:
        blade(d, x, 54, x + rng.uniform(-2.5, 2.5), rng.uniform(35, 42), rng.uniform(-2, 2), (84, 102, 54, 255), 1.8)
    # кочки на кромке
    for cx, cy in [(14, 36), (45, 28), (49, 56)]:
        ell(d, [cx - 2.0, cy - 1.4, cx + 2.0, cy + 1.4], (78, 98, 54, 255), OUTLINE, 0.8)
    save(img, "bog_mire", 1606)


def draw_rocky_boulder():
    img, d = base_canvas()
    # основной валун
    pts = [(9, 51), (11, 40), (18, 30), (27, 24), (39, 24), (49, 30), (55, 41), (55, 52), (48, 60), (22, 61), (12, 57)]
    poly(d, pts, (124, 118, 106, 255), OUTLINE, 1.8)
    # освещённая верхняя грань
    poly(d, [(14, 39), (20, 30), (28, 25), (38, 25), (44, 29), (34, 34), (24, 41), (16, 47)], (166, 158, 142, 255), None, 0)
    # теневая нижняя часть
    poly(d, [(13, 54), (22, 58), (40, 58), (50, 55), (47, 61), (23, 62)], (86, 82, 74, 255), None, 0)
    # трещины
    ln(d, [(31, 25), (29, 36), (34, 43), (31, 52)], OUTLINE_DARK, 1.3)
    ln(d, [(34, 43), (43, 46), (48, 44)], OUTLINE_DARK, 1.1)
    ln(d, [(21, 38), (25, 44), (22, 51)], OUTLINE_DARK, 1.0)
    # мох сверху
    for cx, cy, rx, ry in [(24, 30, 5, 2.2), (42, 31, 4, 1.8), (18, 46, 3, 1.6)]:
        ell(d, [cx - rx, cy - ry, cx + rx, cy + ry], (82, 108, 60, 255), None, 0)
    # мелкие сколы
    for cx, cy, r in [(44, 53, 2.4), (18, 55, 2.0)]:
        poly(d, [(cx - r, cy), (cx - 0.5, cy - r), (cx + r, cy - 0.3), (cx + 0.5, cy + r * 0.8)], (138, 130, 116, 255), OUTLINE, 0.9)
    save(img, "rocky_boulder", 1707)


def draw_rocky_scree():
    img, d = base_canvas()
    rng = random.Random(1808)
    stones = [
        (31, 46, 10, 7, (118, 112, 100)), (19, 52, 7, 5, (142, 134, 118)),
        (43, 53, 8, 6, (102, 98, 88)), (25, 38, 7, 5, (132, 126, 112)),
        (40, 39, 7, 5, (110, 106, 94)), (32, 55, 8, 4.5, (122, 116, 102)),
        (50, 45, 5, 4, (146, 138, 122)), (12, 44, 5, 4, (108, 102, 90)),
        (27, 29, 5, 3.6, (136, 130, 114)), (47, 30, 4.5, 3.6, (116, 110, 98)),
    ]
    for cx, cy, rx, ry, col in stones:
        k = rng.randint(5, 7)
        pts = []
        for i in range(k):
            a = math.tau * i / k + rng.uniform(-0.25, 0.25)
            pts.append((cx + math.cos(a) * rx * rng.uniform(0.8, 1.05), cy + math.sin(a) * ry * rng.uniform(0.8, 1.05)))
        poly(d, pts, rgba(col), OUTLINE, 1.3)
        # блик
        hi = [(cx - rx * 0.45, cy - ry * 0.35), (cx + rx * 0.1, cy - ry * 0.55), (cx + rx * 0.25, cy - ry * 0.15), (cx - rx * 0.2, cy - ry * 0.05)]
        poly(d, hi, rgba((min(255, col[0] + 30), min(255, col[1] + 30), min(255, col[2] + 26)), 200), None, 0)
    # мелочь/гравий
    for _ in range(18):
        x, y = rng.uniform(8, 56), rng.uniform(26, 61)
        rx, ry = rng.uniform(1.0, 2.4), rng.uniform(0.8, 1.8)
        ell(d, [x - rx, y - ry, x + rx, y + ry], rgba(rng.choice([(120, 114, 102), (92, 88, 80), (146, 138, 122)])), OUTLINE, 0.7)
    save(img, "rocky_scree", 1808)


def draw_roadside_thicket():
    img, d = base_canvas()
    rng = random.Random(1909)
    # сухая трава у основания
    for x in [12, 18, 46, 52, 56]:
        blade(d, x, 60, x + rng.uniform(-4, 4), rng.uniform(42, 50), rng.uniform(-2, 2), (158, 136, 76, 255), 1.9)
    # ветви
    ln(d, [(22, 56), (18, 38), (22, 24), (32, 16)], OUTLINE_DARK, 2.6)
    ln(d, [(40, 56), (44, 38), (50, 28), (54, 24)], OUTLINE_DARK, 2.6)
    # кусты (пыльно-зелёные + осенние)
    clusters = [
        (22, 43, 11, 10, (74, 98, 52), (104, 124, 64)),
        (39, 42, 12, 11, (80, 102, 56), (116, 132, 72)),
        (31, 31, 11, 9, (88, 108, 58), (132, 144, 82)),
        (31, 46, 12, 9, (70, 94, 50), (102, 120, 62)),
    ]
    for cx, cy, rx, ry, dark, light in clusters:
        ell(d, [cx - rx, cy - ry, cx + rx, cy + ry], dark, OUTLINE, 1.4)
        ell(d, [cx - rx * 0.75, cy - ry * 0.8, cx + rx * 0.15, cy - ry * 0.05], light, None, 0)
    # сухие веточки/листья
    for _ in range(10):
        x, y = rng.uniform(14, 50), rng.uniform(24, 54)
        ln(d, [(x, y), (x + rng.uniform(-3, 3), y + rng.uniform(-2.5, 2.5))], (166, 140, 80, 255), 0.9)
    # ягоды шиповника
    for gx, gy in [(24, 39), (29, 33), (36, 35), (42, 43), (33, 46), (48, 37)]:
        ell(d, [gx - 1.8, gy - 1.8, gx + 1.8, gy + 1.8], (184, 68, 48, 255), OUTLINE_DARK, 0.8)
        ell(d, [gx - 0.9, gy - 0.9, gx - 0.1, gy - 0.1], (240, 180, 140, 220), None, 0)
    save(img, "old_road_roadside_thicket", 1909)


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    draw_tall_grass()
    draw_haystack()
    draw_forest_thicket()
    draw_forest_windfall()
    draw_bog_reeds()
    draw_bog_mire()
    draw_rocky_boulder()
    draw_rocky_scree()
    draw_roadside_thicket()


if __name__ == "__main__":
    main()
