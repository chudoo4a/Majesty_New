#!/usr/bin/env python3
"""Procedural rock/cliff textures, lair icons and camp props for «Король Гоблинов».

Run: python3 tools/art/generate_procedural_props.py
Outputs:
  assets/textures/biomes/rock_cliff_v{1,2}.png
  assets/textures/lairs/lair_{rat_nest,bandit_camp,brute_den,destroyed}.png
  assets/textures/props/{camp_tent,camp_pile}.png
  + 1024px sources for rocks in art/generated_procedural/rocks/
"""
import math
import random
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

sys.path.insert(0, str(Path(__file__).resolve().parent))
import generate_procedural_biomes as gpb

ROOT = Path(__file__).resolve().parents[2]
BIOME_OUT = ROOT / "assets" / "textures" / "biomes"
LAIR_OUT = ROOT / "assets" / "textures" / "lairs"
PROP_OUT = ROOT / "assets" / "textures" / "props"
ROCK_SRC = ROOT / "art" / "generated_procedural" / "rocks"

OUTLINE = (47, 42, 28, 255)
OUTLINE_DARK = (32, 27, 18, 255)


def rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


def poly(d, pts, fill, outline=OUTLINE, width=6):
    d.polygon(pts, fill=fill)
    if outline is not None and width > 0:
        d.line(list(pts) + [pts[0]], fill=outline, width=width, joint="curve")


def ell(d, box, fill, outline=OUTLINE, width=6):
    d.ellipse(box, fill=fill, outline=outline, width=width)


def ln(d, pts, fill, width=5):
    d.line(pts, fill=fill, width=width, joint="curve")


def grain_rgba(img, seed, amount=5.0):
    a = np.asarray(img.convert("RGBA"), dtype=np.float32).copy()
    rng = np.random.default_rng(seed)
    noise = rng.normal(0.0, amount, (a.shape[0], a.shape[1], 1)).astype(np.float32)
    a[..., :3] = np.clip(a[..., :3] + noise, 0, 255)
    return Image.fromarray(a.astype(np.uint8), "RGBA")


def down(img, size=256, seed=1, grain=5.0, blur=0.0):
    im = img.resize((size, size), Image.LANCZOS)
    if blur > 0:
        im = im.filter(ImageFilter.GaussianBlur(blur))
    return grain_rgba(im, seed, grain)


# ---------------------------------------------------------------- rock / cliff

def rock_cliff(seed):
    rng = random.Random(seed)
    n1 = gpb.fbm(gpb.SIZE, 4, 5, rng)
    n2 = gpb.fbm(gpb.SIZE, 12, 4, rng)
    mix = np.clip(0.6 * n1 + 0.4 * n2, 0, 1)
    arr = gpb.colorize(mix, [
        (0.0, (38, 34, 30)), (0.28, (58, 53, 47)), (0.55, (80, 73, 64)),
        (0.78, (56, 50, 44)), (1.0, (98, 90, 78)),
    ])
    # lighter rock faces / darker crevices
    arr = gpb.blend(arr, (112, 104, 90), gpb.smoothstep(0.62, 0.82, gpb.fbm(gpb.SIZE, 5, 4, rng)) * 0.35)
    arr = gpb.blend(arr, (26, 24, 22), gpb.smoothstep(0.58, 0.8, gpb.fbm(gpb.SIZE, 3, 4, rng)) * 0.45)
    arr = gpb.blend(arr, (70, 88, 52), gpb.smoothstep(0.66, 0.84, gpb.fbm(gpb.SIZE, 6, 3, rng)) * 0.25)
    ov = gpb.Overlay()
    palette = [(52, 48, 42), (84, 77, 67), (104, 96, 82), (38, 34, 30), (68, 62, 54)]
    gpb.brush_strokes(ov, rng, palette, 650)
    # angular rock plates (faceted look)
    for _ in range(36):
        cx, cy = rng.uniform(0, gpb.SIZE), rng.uniform(0, gpb.SIZE)
        r = rng.uniform(34, 96)
        k = rng.randint(4, 6)
        pts = []
        for i in range(k):
            a = math.tau * i / k + rng.uniform(-0.35, 0.35)
            rr = r * rng.uniform(0.65, 1.15)
            pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * rng.uniform(0.6, 0.95)))
        col = rng.choice([(74, 68, 60), (88, 80, 70), (60, 55, 49), (100, 92, 80), (52, 47, 42)])
        ov.polygon(pts, fill=rgba(col, 105), outline=rgba((26, 23, 20), 185), width=2.6)
        hi = [pts[0], pts[1], ((pts[0][0] + pts[1][0]) * 0.5 + rng.uniform(-10, 10), (pts[0][1] + pts[1][1]) * 0.5 - rng.uniform(6, 16)), (cx + rng.uniform(-8, 8), cy + rng.uniform(-8, 8))]
        ov.polygon(hi, fill=rgba((142, 132, 114), 60), outline=None)
    # deep cracks
    for _ in range(38):
        x, y = rng.uniform(0, gpb.SIZE), rng.uniform(0, gpb.SIZE)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for _s in range(rng.randint(4, 8)):
            ang += rng.uniform(-0.65, 0.65)
            ln_ = rng.uniform(16, 34)
            px, py = pts[-1]
            pts.append((px + math.cos(ang) * ln_, py + math.sin(ang) * ln_))
        ov.line(pts, rgba((24, 21, 18), 220), rng.uniform(2.6, 4.2))
        ov.line([(px + 2.0, py + 2.0) for px, py in pts], rgba((132, 122, 106), 70), 1.4)
    # moss / lichen patches
    for _ in range(55):
        x, y = rng.uniform(0, gpb.SIZE), rng.uniform(0, gpb.SIZE)
        col = rng.choice([(68, 88, 50), (84, 102, 58), (106, 118, 68), (56, 72, 44)])
        for _k in range(rng.randint(3, 6)):
            ov.ellipse(x + rng.uniform(-14, 14), y + rng.uniform(-10, 10), rng.uniform(4, 11), rng.uniform(3, 7), fill=rgba(col, rng.randint(70, 140)))
    # small stones / debris
    for _ in range(130):
        x, y = rng.uniform(0, gpb.SIZE), rng.uniform(0, gpb.SIZE)
        rx, ry = rng.uniform(2, 6), rng.uniform(1.6, 4.5)
        ov.ellipse(x, y, rx, ry, fill=rgba(rng.choice([(86, 80, 70), (62, 57, 50), (112, 104, 90)]), 205), outline=rgba((26, 23, 20), 150), width=1.1)
    base = gpb.finish(arr, rng, 5.0)
    return ov.composite(base, 0.0)


# ---------------------------------------------------------------- lair icons

def _shadow(d, cx=256, cy=432, rx=165, ry=36):
    d.ellipse([cx - rx, cy - ry, cx + rx, cy + ry], fill=(0, 0, 0, 70))


def draw_rat_nest():
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _shadow(d, 256, 430, 175, 34)
    # dirt mound
    mound = [(64, 408), (82, 344), (126, 296), (180, 262), (232, 246), (292, 248), (350, 266), (398, 304), (436, 356), (448, 410), (420, 438), (256, 448), (92, 438)]
    poly(d, mound, (118, 94, 62, 255), OUTLINE, 7)
    # lighter top / darker base
    poly(d, [(126, 334), (182, 286), (244, 264), (300, 268), (356, 292), (398, 330), (330, 312), (256, 302), (186, 314)], (148, 120, 80, 255), None, 0)
    poly(d, [(110, 404), (210, 420), (310, 424), (416, 404), (424, 430), (256, 444), (100, 432)], (86, 66, 44, 255), None, 0)
    # straw strands
    rng = random.Random(7101)
    for _ in range(70):
        x = rng.uniform(100, 420)
        y = rng.uniform(286, 420)
        ang = rng.uniform(-0.9, 0.9)
        ln_ = rng.uniform(10, 26)
        col = rng.choice([(186, 152, 86), (156, 124, 68), (206, 176, 104), (132, 102, 58)])
        ln(d, [(x, y), (x + math.cos(ang) * ln_, y + math.sin(ang) * ln_)], rgba(col, 220), 3)
    # roots
    for pts in [
        [(150, 318), (188, 300), (214, 280), (238, 270)],
        [(362, 322), (338, 300), (316, 286), (300, 276)],
        [(110, 380), (150, 364), (176, 344)],
        [(408, 384), (372, 366), (350, 346)],
    ]:
        ln(d, pts, OUTLINE_DARK, 11)
        ln(d, pts, (104, 76, 46, 255), 6)
    # burrow entrance
    ell(d, [176, 302, 336, 438], (30, 25, 20, 255), OUTLINE, 8)
    ell(d, [196, 330, 316, 428], (12, 10, 9, 255), None, 0)
    # entrance rim highlight
    ln(d, [(186, 356), (196, 330), (224, 312)], (132, 104, 68, 255), 5)
    # red eyes
    for ex, ey, r in [(238, 372, 8), (274, 372, 8)]:
        ell(d, [ex - r, ey - r, ex + r, ey + r], (206, 48, 34, 255), OUTLINE_DARK, 3)
        ell(d, [ex - r * 0.4, ey - r * 0.4, ex - r * 0.1, ey - r * 0.1], (255, 190, 150, 255), None, 0)
    # bones & wooden scraps
    for bx, by, ang in [(150, 412, -0.3), (372, 418, 0.25), (348, 392, 1.0)]:
        c, s = math.cos(ang), math.sin(ang)
        ln(d, [(bx - 22 * c, by - 22 * s), (bx + 22 * c, by + 22 * s)], OUTLINE, 11)
        ln(d, [(bx - 22 * c, by - 22 * s), (bx + 22 * c, by + 22 * s)], (226, 214, 184, 255), 6)
        for sx in (-22, 22):
            ell(d, [bx + sx * c - 6, by + sx * s - 6, bx + sx * c + 6, by + sx * s + 6], (226, 214, 184, 255), OUTLINE, 3)
    poly(d, [(300, 414), (346, 400), (356, 416), (310, 432)], (132, 96, 58, 255), OUTLINE, 5)
    poly(d, [(122, 392), (160, 376), (168, 390), (130, 406)], (150, 112, 68, 255), OUTLINE, 5)
    return down(img, 256, 7201, 5.0)


def draw_bandit_camp():
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _shadow(d, 256, 434, 190, 32)
    # palisade stakes behind
    for i, x in enumerate([102, 140, 178, 334, 372, 410]):
        top = 190 + (i % 2) * 16
        pts = [(x - 13, 400), (x - 13, top + 18), (x, top), (x + 13, top + 18), (x + 13, 400)]
        poly(d, pts, (118, 84, 50, 255), OUTLINE, 6)
        ln(d, [(x - 5, top + 26), (x - 5, 380)], (148, 108, 64, 255), 4)
        ell(d, [x - 7, top + 2, x + 7, top + 22], (150, 112, 66, 255), None, 0)
    # tent body
    tent = [(256, 96), (104, 384), (408, 384)]
    poly(d, tent, (172, 136, 88, 255), OUTLINE, 8)
    # shaded side
    poly(d, [(256, 96), (408, 384), (256, 384)], (140, 108, 68, 255), None, 0)
    # patches
    poly(d, [(160, 300), (220, 270), (238, 330), (176, 350)], (196, 160, 108, 255), OUTLINE, 4)
    poly(d, [(286, 250), (344, 280), (328, 336), (272, 306)], (116, 88, 58, 255), OUTLINE, 4)
    ln(d, [(256, 96), (256, 384)], OUTLINE, 5)
    # entrance flap
    poly(d, [(256, 226), (196, 384), (316, 384)], (42, 34, 26, 255), OUTLINE, 6)
    poly(d, [(256, 226), (226, 384), (256, 384)], (70, 52, 36, 255), None, 0)
    ln(d, [(256, 96), (256, 70)], OUTLINE, 6)
    poly(d, [(256, 70), (326, 84), (300, 104), (256, 98)], (146, 62, 46, 255), OUTLINE, 5)
    # bow & arrows leaning left
    ln(d, [(96, 356), (72, 300), (86, 244), (128, 210)], OUTLINE, 10)
    ln(d, [(96, 356), (72, 300), (86, 244), (128, 210)], (156, 112, 62, 255), 5)
    ln(d, [(128, 210), (96, 356)], (220, 208, 178, 255), 3)
    for k in range(3):
        ax = 100 + k * 10
        ln(d, [(ax, 356), (ax + 26, 224 + k * 6)], OUTLINE, 6)
        ln(d, [(ax, 356), (ax + 26, 224 + k * 6)], (176, 140, 84, 255), 3)
        poly(d, [(ax + 26, 224 + k * 6), (ax + 40, 220 + k * 6), (ax + 34, 238 + k * 6)], (214, 204, 180, 255), OUTLINE, 3)
    # archery target right front
    tx, ty = 404, 344
    ln(d, [(tx, ty + 36), (tx - 26, 430)], OUTLINE, 8)
    ln(d, [(tx, ty + 36), (tx + 26, 430)], OUTLINE, 8)
    ln(d, [(tx, ty + 36), (tx - 26, 430)], (128, 94, 56, 255), 4)
    ln(d, [(tx, ty + 36), (tx + 26, 430)], (128, 94, 56, 255), 4)
    ell(d, [tx - 48, ty - 48, tx + 48, ty + 48], (196, 170, 112, 255), OUTLINE, 7)
    ell(d, [tx - 34, ty - 34, tx + 34, ty + 34], (162, 92, 62, 255), OUTLINE, 4)
    ell(d, [tx - 22, ty - 22, tx + 22, ty + 22], (208, 184, 126, 255), OUTLINE, 4)
    ell(d, [tx - 10, ty - 10, tx + 10, ty + 10], (146, 60, 44, 255), OUTLINE, 3)
    # arrow stuck in target
    ln(d, [(tx + 10, ty - 8), (tx + 46, ty - 46)], OUTLINE, 6)
    ln(d, [(tx + 10, ty - 8), (tx + 46, ty - 46)], (200, 174, 116, 255), 3)
    # campfire front left
    fx, fy = 160, 420
    ln(d, [(fx - 26, fy + 8), (fx + 26, fy - 8)], OUTLINE, 9)
    ln(d, [(fx - 26, fy + 8), (fx + 26, fy - 8)], (118, 82, 48, 255), 5)
    ln(d, [(fx - 26, fy - 8), (fx + 26, fy + 8)], OUTLINE, 9)
    ln(d, [(fx - 26, fy - 8), (fx + 26, fy + 8)], (118, 82, 48, 255), 5)
    poly(d, [(fx - 18, fy - 6), (fx - 8, fy - 42), (fx, fy - 24), (fx + 10, fy - 52), (fx + 20, fy - 10)], (236, 120, 42, 255), OUTLINE, 5)
    poly(d, [(fx - 8, fy - 10), (fx, fy - 34), (fx + 10, fy - 12)], (250, 198, 76, 255), None, 0)
    return down(img, 256, 7202, 5.0)


def draw_brute_den():
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _shadow(d, 256, 438, 190, 32)
    # rocky mound
    mound = [(58, 412), (70, 336), (104, 276), (148, 230), (196, 188), (250, 156), (310, 160), (364, 190), (408, 238), (444, 300), (458, 374), (440, 424), (330, 444), (256, 448), (160, 444), (84, 430)]
    poly(d, mound, (96, 90, 82, 255), OUTLINE, 8)
    # rock facets
    for pts, col in [
        ([(80, 360), (126, 286), (190, 236), (214, 306), (150, 370)], (122, 114, 102, 255)),
        ([(250, 160), (330, 172), (392, 224), (356, 282), (286, 250)], (110, 104, 94, 255)),
        ([(330, 392), (420, 330), (440, 402), (372, 436)], (78, 72, 66, 255)),
        ([(92, 402), (166, 376), (214, 414), (140, 436)], (72, 66, 60, 255)),
    ]:
        poly(d, pts, col, OUTLINE, 5)
    # moss patches
    for _ in range(28):
        rng = random.Random(7300 + _)
        x = rng.uniform(96, 420); y = rng.uniform(190, 400)
        col = rng.choice([(74, 96, 52), (90, 110, 58), (62, 82, 44)])
        ell(d, [x - 10, y - 6, x + 10, y + 6], rgba(col, 190), None, 0)
    # cave mouth
    cave = [(188, 420), (188, 332), (212, 280), (256, 258), (300, 280), (324, 332), (324, 420)]
    poly(d, cave, (30, 26, 22, 255), OUTLINE, 8)
    poly(d, [(206, 416), (206, 338), (224, 300), (256, 284), (288, 300), (306, 338), (306, 416)], (12, 10, 9, 255), None, 0)
    # rock teeth around cave top
    for tx, ty, s in [(214, 304, 1.0), (256, 280, 1.2), (298, 304, 1.0)]:
        poly(d, [(tx - 12 * s, ty + 10), (tx, ty - 20 * s), (tx + 12 * s, ty + 10)], (112, 104, 94, 255), OUTLINE, 4)
    # huge club leaning right
    ln(d, [(412, 430), (446, 170)], OUTLINE, 28)
    ln(d, [(412, 430), (446, 170)], (132, 92, 54, 255), 18)
    ell(d, [404, 100, 488, 214], (146, 102, 60, 255), OUTLINE, 8)
    for k in range(5):
        ang = -0.9 + k * 0.45
        bx, by = 446 + math.cos(ang) * 36, 156 + math.sin(ang) * 36
        ln(d, [(bx, by), (bx + math.cos(ang) * 18, by + math.sin(ang) * 18)], OUTLINE, 9)
        ln(d, [(bx, by), (bx + math.cos(ang) * 18, by + math.sin(ang) * 18)], (196, 190, 172, 255), 4)
    # skulls on stakes left
    for sx, sy in [(96, 250), (132, 314)]:
        ln(d, [(sx, sy + 30), (sx, 420)], OUTLINE, 11)
        ln(d, [(sx, sy + 30), (sx, 420)], (112, 80, 48, 255), 6)
        ell(d, [sx - 24, sy - 22, sx + 24, sy + 26], (224, 214, 188, 255), OUTLINE, 6)
        ell(d, [sx - 14, sy - 8, sx - 4, sy + 4], (34, 28, 22, 255), None, 0)
        ell(d, [sx + 4, sy - 8, sx + 14, sy + 4], (34, 28, 22, 255), None, 0)
        ln(d, [(sx - 8, sy + 14), (sx + 8, sy + 14)], OUTLINE, 4)
    # cooking pot front left
    px, py = 150, 404
    ln(d, [(px - 38, py - 22), (px + 38, py - 22)], OUTLINE, 8)
    poly(d, [(px - 36, py - 12), (px + 36, py - 12), (px + 28, py + 36), (px - 28, py + 36)], (52, 48, 46, 255), OUTLINE, 7)
    ell(d, [px - 34, py - 24, px + 34, py - 4], (92, 78, 58, 255), OUTLINE, 6)
    for k in range(3):
        cx = px - 14 + k * 14
        d.arc([cx - 12, py - 64, cx + 12, py - 28], 200, 340, fill=(210, 206, 196, 210), width=5)
    # fur pelt and chain
    poly(d, [(330, 396), (372, 366), (414, 390), (388, 436), (336, 428)], (110, 78, 48, 255), OUTLINE, 6)
    for k in range(3):
        ln(d, [(346 + k * 18, 390), (340 + k * 18, 428)], (78, 54, 34, 255), 4)
    for k in range(4):
        ell(d, [356 + k * 12, 404 + (k % 2) * 4, 370 + k * 12, 418 + (k % 2) * 4], (120, 120, 116, 255), OUTLINE, 4)
    return down(img, 256, 7203, 5.0)


def draw_destroyed():
    img = Image.new("RGBA", (512, 512), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    _shadow(d, 256, 420, 170, 30)
    # ash pile
    poly(d, [(96, 408), (150, 366), (220, 384), (270, 356), (346, 378), (416, 410), (350, 442), (180, 444)], (72, 66, 60, 255), OUTLINE, 7)
    # broken beams
    ln(d, [(130, 396), (350, 302)], OUTLINE, 20)
    ln(d, [(130, 396), (350, 302)], (116, 82, 50, 255), 11)
    ln(d, [(212, 430), (386, 354)], OUTLINE, 16)
    ln(d, [(212, 430), (386, 354)], (92, 64, 40, 255), 8)
    # rubble stones
    for cx, cy, r, col in [(148, 386, 34, (104, 98, 88)), (232, 412, 30, (84, 78, 70)), (314, 394, 38, (112, 104, 92)), (376, 418, 26, (74, 68, 62)), (200, 356, 24, (94, 88, 78))]:
        pts = []
        for i in range(6):
            a = math.tau * i / 6 + 0.3
            pts.append((cx + math.cos(a) * r * (0.8 + 0.25 * ((i * 7) % 3) / 2), cy + math.sin(a) * r * 0.72))
        poly(d, pts, col, OUTLINE, 6)
        poly(d, [pts[0], pts[1], (cx - 4, cy - 4)], (140, 132, 116, 255), None, 0)
    # skull and embers
    ell(d, [230, 300, 286, 354], (222, 212, 186, 255), OUTLINE, 6)
    ell(d, [240, 316, 252, 330], (34, 28, 22, 255), None, 0)
    ell(d, [264, 316, 276, 330], (34, 28, 22, 255), None, 0)
    ln(d, [(248, 338), (268, 338)], OUTLINE, 4)
    for ex, ey in [(300, 380), (332, 366), (176, 404)]:
        ell(d, [ex - 7, ey - 5, ex + 7, ey + 5], (224, 112, 44, 255), None, 0)
    return down(img, 256, 7204, 5.0)


# ---------------------------------------------------------------- camp props

def draw_camp_tent():
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([34, 210, 222, 240], fill=(0, 0, 0, 60))
    # tent
    tent = [(128, 34), (34, 210), (222, 210)]
    poly(d, tent, (176, 142, 92, 255), OUTLINE, 7)
    poly(d, [(128, 34), (222, 210), (128, 210)], (142, 110, 68, 255), None, 0)
    poly(d, [(70, 160), (106, 144), (118, 178), (84, 194)], (204, 170, 116, 255), OUTLINE, 4)
    poly(d, [(150, 120), (184, 136), (174, 172), (142, 154)], (118, 88, 58, 255), OUTLINE, 4)
    ln(d, [(128, 34), (128, 210)], OUTLINE, 5)
    poly(d, [(128, 118), (96, 210), (160, 210)], (44, 34, 26, 255), OUTLINE, 5)
    ln(d, [(128, 34), (128, 12)], OUTLINE, 5)
    poly(d, [(128, 12), (172, 22), (154, 36), (128, 30)], (150, 64, 46, 255), OUTLINE, 4)
    return down(img, 128, 7401, 4.0)


def draw_camp_pile():
    img = Image.new("RGBA", (256, 256), (0, 0, 0, 0))
    d = ImageDraw.Draw(img)
    d.ellipse([28, 200, 228, 238], fill=(0, 0, 0, 60))
    poly(d, [(40, 206), (64, 160), (108, 132), (154, 146), (202, 166), (220, 208), (160, 232), (84, 228)], (96, 80, 58, 255), OUTLINE, 7)
    poly(d, [(74, 182), (110, 148), (150, 158), (128, 190)], (130, 108, 76, 255), None, 0)
    # scraps: plank, bone, cloth, tin
    poly(d, [(58, 190), (120, 170), (126, 186), (66, 206)], (142, 104, 62, 255), OUTLINE, 4)
    ln(d, [(140, 196), (196, 172)], OUTLINE, 8)
    ln(d, [(140, 196), (196, 172)], (222, 212, 186, 255), 4)
    ell(d, [134, 188, 146, 200], (222, 212, 186, 255), OUTLINE, 3)
    ell(d, [190, 164, 202, 176], (222, 212, 186, 255), OUTLINE, 3)
    poly(d, [(150, 206), (188, 190), (202, 208), (166, 224)], (118, 88, 74, 255), OUTLINE, 4)
    ell(d, [88, 156, 122, 184], (126, 126, 120, 255), OUTLINE, 4)
    ell(d, [94, 160, 116, 180], (88, 88, 84, 255), None, 0)
    return down(img, 128, 7402, 4.0)


def main():
    for d in (BIOME_OUT, LAIR_OUT, PROP_OUT, ROCK_SRC):
        d.mkdir(parents=True, exist_ok=True)
    for i, seed in enumerate([6101, 6102], start=1):
        rock = rock_cliff(seed)
        rock.save(ROCK_SRC / f"rock_cliff_v{i}.png")
        rock.resize((256, 256), Image.LANCZOS).save(BIOME_OUT / f"rock_cliff_v{i}.png")
        print("saved rock", i, flush=True)
    lairs = {
        "rat_nest": draw_rat_nest(),
        "bandit_camp": draw_bandit_camp(),
        "brute_den": draw_brute_den(),
        "destroyed": draw_destroyed(),
    }
    for name, im in lairs.items():
        im.save(LAIR_OUT / f"lair_{name}.png")
        print("saved lair", name, im.size, flush=True)
    t = draw_camp_tent()
    t.save(PROP_OUT / "camp_tent.png")
    p = draw_camp_pile()
    p.save(PROP_OUT / "camp_pile.png")
    print("saved camp props", t.size, p.size, flush=True)


if __name__ == "__main__":
    main()
