#!/usr/bin/env python3
"""Procedural seamless 1024x1024 top-down biome textures (numpy + Pillow).

Run: python3 tools/art/generate_procedural_biomes.py
Output: art/generated_procedural/biomes/<biome>/<biome>_proc.png
"""
import math
import random
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

SIZE = 1024
SS = 2  # supersampling for detail overlay
OUT = Path(__file__).resolve().parents[2] / "art" / "generated_procedural" / "biomes"


def periodic_noise(size, cells, rng):
    nrng = np.random.default_rng(rng.randint(0, 1_000_000_000))
    g = nrng.random((cells, cells)).astype(np.float32)
    g = np.tile(g, (3, 3))
    im = Image.fromarray(np.clip(g * 255.0, 0, 255).astype(np.uint8), "L").resize(
        (size * 3, size * 3), Image.BICUBIC
    )
    a = np.asarray(im, dtype=np.float32) / 255.0
    return a[size : 2 * size, size : 2 * size]


def fbm(size, base_cells, octaves, rng, persistence=0.5):
    total = np.zeros((size, size), np.float32)
    amp = 1.0
    norm = 0.0
    cells = base_cells
    for _ in range(octaves):
        total += periodic_noise(size, cells, rng) * amp
        norm += amp
        amp *= persistence
        cells *= 2
        if cells > size // 2:
            break
    total /= max(norm, 1e-6)
    mn, mx = float(total.min()), float(total.max())
    return (total - mn) / max(mx - mn, 1e-6)


def smoothstep(e0, e1, x):
    t = np.clip((x - e0) / max(e1 - e0, 1e-6), 0.0, 1.0)
    return t * t * (3.0 - 2.0 * t)


def colorize(noise, stops):
    pos = np.array([s[0] for s in stops], dtype=np.float32)
    cols = np.array([s[1] for s in stops], dtype=np.float32)
    out = np.zeros(noise.shape + (3,), dtype=np.float32)
    for c in range(3):
        out[..., c] = np.interp(noise, pos, cols[:, c])
    return out


def blend(arr, color, mask, strength=1.0):
    m = np.clip(mask * strength, 0.0, 1.0)[..., None]
    return arr * (1.0 - m) + np.array(color, dtype=np.float32)[None, None, :] * m


def rgba(c, a=255):
    return (int(c[0]), int(c[1]), int(c[2]), int(a))


class Overlay:
    def __init__(self):
        self.img = Image.new("RGBA", (SIZE * SS, SIZE * SS), (0, 0, 0, 0))
        self.d = ImageDraw.Draw(self.img, "RGBA")

    def _offsets(self, x, y):
        for dx in (-SIZE, 0, SIZE):
            for dy in (-SIZE, 0, SIZE):
                yield (x + dx) * SS, (y + dy) * SS

    def line(self, pts, fill, width=2):
        x0, y0 = pts[0]
        for ox, oy in self._offsets(x0, y0):
            self.d.line([(ox + (px - x0) * SS, oy + (py - y0) * SS) for px, py in pts], fill=fill, width=max(1, int(width * SS)), joint="curve")

    def ellipse(self, x, y, rx, ry, fill=None, outline=None, width=1):
        for ox, oy in self._offsets(x, y):
            self.d.ellipse(
                [ox - rx * SS, oy - ry * SS, ox + rx * SS, oy + ry * SS],
                fill=fill,
                outline=outline,
                width=max(1, int(width * SS)),
            )

    def polygon(self, pts, fill=None, outline=None, width=1):
        x0, y0 = pts[0]
        for ox, oy in self._offsets(x0, y0):
            self.d.polygon([(ox + (px - x0) * SS, oy + (py - y0) * SS) for px, py in pts], fill=fill, outline=outline)
            if outline is not None and width > 1:
                self.d.line(
                    [(ox + (px - x0) * SS, oy + (py - y0) * SS) for px, py in pts + [pts[0]]],
                    fill=outline,
                    width=max(1, int(width * SS)),
                    joint="curve",
                )

    def rect(self, x0, y0, x1, y1, fill=None, outline=None, width=1):
        for ox, oy in self._offsets(x0, y0):
            self.d.rectangle([ox, oy, ox + (x1 - x0) * SS, oy + (y1 - y0) * SS], fill=fill, outline=outline, width=max(1, int(width * SS)))

    def composite(self, base_img, blur=0.0):
        ov = self.img.resize((SIZE, SIZE), Image.LANCZOS)
        if blur > 0:
            ov = ov.filter(ImageFilter.GaussianBlur(blur))
        return Image.alpha_composite(base_img.convert("RGBA"), ov).convert("RGB")


def finish(arr, rng, grain=5.0):
    nrng = np.random.default_rng(rng.randint(0, 1_000_000_000))
    g = nrng.normal(0.0, grain, (SIZE, SIZE, 1)).astype(np.float32)
    return Image.fromarray(np.clip(arr + g, 0, 255).astype(np.uint8), "RGB")


def brush_strokes(ov, rng, colors, count, length=(10, 34), width=(2, 5), alpha=(14, 34)):
    for _ in range(count):
        x = rng.uniform(0, SIZE)
        y = rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(*length)
        pts = [(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)]
        ov.line(pts, rgba(rng.choice(colors), rng.randint(*alpha)), rng.uniform(*width))


def meadow(rng):
    n1 = fbm(SIZE, 4, 5, rng)
    n2 = fbm(SIZE, 14, 4, rng)
    mix = np.clip(0.65 * n1 + 0.35 * n2, 0, 1)
    arr = colorize(mix, [(0.0, (66, 90, 40)), (0.3, (90, 118, 50)), (0.55, (114, 142, 62)), (0.78, (138, 162, 76)), (1.0, (96, 124, 52))])
    soil = smoothstep(0.66, 0.82, fbm(SIZE, 3, 4, rng)) * 0.72
    arr = blend(arr, (108, 88, 60), soil)
    arr = blend(arr, (128, 150, 70), smoothstep(0.55, 0.75, n2) * 0.25)
    ov = Overlay()
    palette = [(70, 96, 42), (112, 140, 60), (150, 172, 84), (88, 112, 48), (160, 150, 82)]
    brush_strokes(ov, rng, palette, 700)
    # grass tufts
    for _ in range(280):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        col = rng.choice([(58, 84, 36), (76, 104, 42), (134, 158, 72), (104, 132, 54)])
        for k in range(rng.randint(3, 5)):
            ang = rng.uniform(-0.9, 0.9) + (0.0 if k == 0 else rng.uniform(-0.5, 0.5))
            ln = rng.uniform(8, 20)
            ov.line([(x + k * 1.6 - 3, y), (x + k * 1.6 - 3 + math.sin(ang) * ln, y - math.cos(ang) * ln)], rgba(col, rng.randint(130, 200)), rng.uniform(1.4, 2.4))
    # clover
    for _ in range(70):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        for a in (0, 120, 240):
            rad = math.radians(a + rng.uniform(-15, 15))
            ov.ellipse(x + math.cos(rad) * 4, y + math.sin(rad) * 4, 4.5, 4.5, fill=rgba((54, 88, 38), 190), outline=rgba((36, 56, 26), 160), width=1)
    # flowers
    for _ in range(85):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        white = rng.random() < 0.55
        petal = (240, 236, 214) if white else (236, 206, 78)
        for a in range(0, 360, 72):
            rad = math.radians(a + rng.uniform(-8, 8))
            ov.ellipse(x + math.cos(rad) * 4.2, y + math.sin(rad) * 4.2, 3.2, 3.2, fill=rgba(petal, 225), outline=rgba((66, 58, 36), 130), width=1)
        ov.ellipse(x, y, 2.2, 2.2, fill=rgba((214, 164, 42), 240))
    # pebbles
    for _ in range(55):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        rx, ry = rng.uniform(3.5, 8), rng.uniform(2.8, 6)
        ov.ellipse(x, y, rx, ry, fill=rgba(rng.choice([(140, 136, 122), (118, 114, 102), (156, 148, 130)]), 230), outline=rgba((58, 50, 38), 190), width=1.3)
        ov.ellipse(x - rx * 0.25, y - ry * 0.3, rx * 0.35, ry * 0.3, fill=rgba((196, 190, 172), 170))
    for _ in range(18):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(10, 22)
        ov.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], rgba((92, 70, 44), 190), 2.2)
    base = finish(arr, rng, 4.5)
    return base, ov.composite(base, 0.0)


def dark_forest(rng):
    n1 = fbm(SIZE, 4, 5, rng)
    n2 = fbm(SIZE, 12, 4, rng)
    mix = np.clip(0.6 * n1 + 0.4 * n2, 0, 1)
    arr = colorize(mix, [(0.0, (26, 36, 22)), (0.3, (38, 52, 30)), (0.55, (50, 64, 36)), (0.75, (60, 50, 34)), (1.0, (42, 56, 32))])
    arr = blend(arr, (72, 94, 46), smoothstep(0.58, 0.78, fbm(SIZE, 5, 4, rng)) * 0.42)
    arr = blend(arr, (22, 30, 20), smoothstep(0.6, 0.8, fbm(SIZE, 3, 3, rng)) * 0.35)
    ov = Overlay()
    palette = [(30, 42, 24), (48, 64, 34), (66, 82, 44), (58, 46, 32), (80, 70, 42)]
    brush_strokes(ov, rng, palette, 600)
    # roots
    for _ in range(18):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for _s in range(rng.randint(4, 7)):
            ang += rng.uniform(-0.55, 0.55)
            ln = rng.uniform(16, 30)
            px, py = pts[-1]
            pts.append((px + math.cos(ang) * ln, py + math.sin(ang) * ln))
        ov.line(pts, rgba((34, 26, 18), 220), 6.5)
        ov.line(pts, rgba((84, 62, 40), 230), 4.0)
        ov.line(pts, rgba((112, 86, 56), 150), 1.6)
    # pine needles
    for _ in range(420):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(7, 16)
        col = rng.choice([(120, 84, 44), (96, 66, 36), (146, 104, 54), (76, 54, 32)])
        ov.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], rgba(col, rng.randint(150, 220)), rng.uniform(1.2, 2.0))
    # fallen leaves
    for _ in range(110):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(5, 11)
        col = rng.choice([(134, 88, 44), (112, 72, 38), (156, 108, 52), (92, 62, 34)])
        ov.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], rgba(col, 210), rng.uniform(2.5, 4.0))
    # mushrooms
    for _ in range(44):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        cap = rng.choice([(196, 180, 138), (168, 132, 86), (152, 86, 64)])
        ov.ellipse(x, y + 6, 2.2, 5.0, fill=rgba((206, 194, 164), 235), outline=rgba((54, 44, 32), 200), width=1)
        ov.ellipse(x, y, 7.5, 4.8, fill=rgba(cap, 240), outline=rgba((52, 40, 28), 220), width=1.4)
        ov.ellipse(x - 2.5, y - 1.6, 1.8, 1.2, fill=rgba((236, 224, 196), 190))
    # small stones
    for _ in range(30):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        rx, ry = rng.uniform(3, 7), rng.uniform(2.5, 5)
        ov.ellipse(x, y, rx, ry, fill=rgba((98, 98, 90), 220), outline=rgba((36, 32, 26), 200), width=1.2)
    base = finish(arr, rng, 5.0)
    return base, ov.composite(base, 0.0)


def rocky_ridge(rng):
    n1 = fbm(SIZE, 4, 5, rng)
    n2 = fbm(SIZE, 14, 4, rng)
    mix = np.clip(0.6 * n1 + 0.4 * n2, 0, 1)
    arr = colorize(mix, [(0.0, (72, 66, 58)), (0.3, (104, 98, 88)), (0.55, (132, 124, 110)), (0.78, (112, 92, 68)), (1.0, (146, 138, 122))])
    arr = blend(arr, (118, 96, 70), smoothstep(0.6, 0.8, fbm(SIZE, 3, 4, rng)) * 0.45)
    arr = blend(arr, (150, 142, 124), smoothstep(0.62, 0.8, n2) * 0.28)
    ov = Overlay()
    palette = [(92, 86, 76), (124, 116, 102), (146, 138, 122), (112, 94, 70), (72, 66, 58)]
    brush_strokes(ov, rng, palette, 650)
    # large irregular stone slabs
    for _ in range(26):
        cx, cy = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        r = rng.uniform(34, 86)
        k = rng.randint(5, 7)
        pts = []
        for i in range(k):
            a = math.tau * i / k + rng.uniform(-0.22, 0.22)
            rr = r * rng.uniform(0.72, 1.12)
            pts.append((cx + math.cos(a) * rr, cy + math.sin(a) * rr * rng.uniform(0.7, 1.0)))
        base_col = rng.choice([(132, 126, 114), (116, 110, 100), (146, 138, 124), (102, 96, 88)])
        ov.polygon(pts, fill=rgba(base_col, 92), outline=rgba((48, 42, 34), 150), width=2.0)
        # highlight facet
        hi = [pts[0], pts[1], ((pts[0][0] + pts[1][0]) * 0.5 + rng.uniform(-8, 8), (pts[0][1] + pts[1][1]) * 0.5 - rng.uniform(4, 14)), (cx + rng.uniform(-8, 8), cy + rng.uniform(-8, 8))]
        ov.polygon(hi, fill=rgba((176, 168, 150), 45), outline=None)
    # cracks
    for _ in range(26):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        pts = [(x, y)]
        for _s in range(rng.randint(4, 8)):
            ang += rng.uniform(-0.6, 0.6)
            ln = rng.uniform(14, 30)
            px, py = pts[-1]
            pts.append((px + math.cos(ang) * ln, py + math.sin(ang) * ln))
        ov.line(pts, rgba((44, 38, 32), 210), rng.uniform(2.0, 3.4))
        ov.line([(px + 1.5, py + 1.5) for px, py in pts], rgba((164, 156, 140), 80), 1.2)
    # gravel
    for _ in range(360):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        rx, ry = rng.uniform(1.5, 4.2), rng.uniform(1.2, 3.2)
        col = rng.choice([(126, 120, 108), (92, 86, 78), (158, 150, 134), (118, 100, 78)])
        ov.ellipse(x, y, rx, ry, fill=rgba(col, 210), outline=rgba((50, 44, 36), 140), width=1)
    # lichen patches
    for _ in range(34):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        for _k in range(rng.randint(3, 6)):
            ov.ellipse(x + rng.uniform(-14, 14), y + rng.uniform(-10, 10), rng.uniform(5, 13), rng.uniform(4, 9), fill=rgba((156, 164, 110), 48))
    # dry grass tufts
    for _ in range(95):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        col = rng.choice([(158, 140, 86), (136, 118, 72), (172, 154, 96)])
        for k in range(rng.randint(3, 5)):
            ang = rng.uniform(-0.8, 0.8)
            ln = rng.uniform(7, 15)
            ov.line([(x + k * 1.5, y), (x + k * 1.5 + math.sin(ang) * ln, y - math.cos(ang) * ln)], rgba(col, 190), rng.uniform(1.4, 2.2))
    base = finish(arr, rng, 5.5)
    return base, ov.composite(base, 0.0)


def old_road(rng):
    n1 = fbm(SIZE, 4, 5, rng)
    n2 = fbm(SIZE, 14, 4, rng)
    mix = np.clip(0.6 * n1 + 0.4 * n2, 0, 1)
    arr = colorize(mix, [(0.0, (92, 76, 58)), (0.3, (120, 102, 78)), (0.55, (142, 124, 98)), (0.78, (110, 92, 70)), (1.0, (154, 138, 112))])
    arr = blend(arr, (82, 68, 52), smoothstep(0.62, 0.8, fbm(SIZE, 4, 4, rng)) * 0.4)
    # soft wheel ruts (vertical, periodic)
    xs = np.linspace(0, math.tau, SIZE, endpoint=False)
    ys = np.linspace(0, 1, SIZE, endpoint=False)
    yy, xx = np.meshgrid(ys, xs, indexing="ij")
    for cx in (0.28, 0.72):
        wave = cx + 0.015 * np.sin(yy * math.tau * 2.0 + cx * 7.0) + 0.008 * np.sin(yy * math.tau * 5.0)
        d = np.abs(xx - wave)
        rut = smoothstep(0.055, 0.012, d)
        arr = blend(arr, (78, 64, 48), rut, 0.32)
    ov = Overlay()
    palette = [(108, 92, 72), (136, 118, 92), (156, 140, 112), (92, 78, 60), (124, 106, 82)]
    brush_strokes(ov, rng, palette, 550)
    # flagstones: staggered brick-like slabs with periodic jitter (tiles seamlessly)
    cols, rows = 5, 6
    cw, ch = SIZE / cols, SIZE / rows
    jx = [rng.uniform(-18, 18) for _ in range(cols)]
    jy = [rng.uniform(-16, 16) for _ in range(rows)]
    for j in range(rows):
        row_off = (cw * 0.5) if (j % 2 == 1) else 0.0
        y0 = j * ch + jy[j % rows]
        y1 = (j + 1) * ch + jy[(j + 1) % rows]
        for i in range(-1, cols + 1):
            x0 = i * cw + row_off + jx[i % cols]
            x1 = (i + 1) * cw + row_off + jx[(i + 1) % cols]
            # random slab size variation / occasional double slab
            if rng.random() < 0.22:
                xm = x0 + (x1 - x0) * rng.uniform(0.42, 0.58)
                spans = [(x0, xm), (xm, x1)]
            else:
                spans = [(x0, x1)]
            for sx0, sx1 in spans:
                inset = rng.uniform(5, 10)
                pts = [
                    (sx0 + inset + rng.uniform(-6, 6), y0 + inset + rng.uniform(-5, 5)),
                    (sx1 - inset + rng.uniform(-6, 6), y0 + inset + rng.uniform(-5, 5)),
                    (sx1 - inset + rng.uniform(-6, 6), y1 - inset + rng.uniform(-5, 5)),
                    (sx0 + inset + rng.uniform(-6, 6), y1 - inset + rng.uniform(-5, 5)),
                ]
                if rng.random() < 0.24:
                    # missing slab -> packed earth
                    ov.polygon(pts, fill=rgba((98, 80, 60), 95), outline=rgba((58, 46, 34), 90), width=1.2)
                else:
                    col = rng.choice([(140, 130, 110), (122, 114, 98), (154, 142, 120), (130, 118, 98), (110, 102, 90), (146, 132, 108)])
                    ov.polygon(pts, fill=rgba(col, 135), outline=rgba((52, 42, 32), 165), width=2.0)
                    # subtle highlight on top edge
                    ov.line([pts[0], pts[1]], rgba((198, 186, 162), 75), 1.5)
                    # cracks on some slabs
                    if rng.random() < 0.5:
                        cx, cy = (sx0 + sx1) * 0.5, (y0 + y1) * 0.5
                        ang = rng.uniform(0, math.tau)
                        cp = [(cx, cy)]
                        for _s in range(3):
                            ang += rng.uniform(-0.7, 0.7)
                            ln = rng.uniform(8, 16)
                            cp.append((cp[-1][0] + math.cos(ang) * ln, cp[-1][1] + math.sin(ang) * ln))
                        ov.line(cp, rgba((48, 40, 30), 160), 1.5)
    # moss in gaps
    for _ in range(170):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        col = rng.choice([(82, 104, 52), (66, 88, 44), (98, 116, 58)])
        for _k in range(rng.randint(2, 4)):
            ov.ellipse(x + rng.uniform(-8, 8), y + rng.uniform(-5, 5), rng.uniform(3, 8), rng.uniform(2.2, 5), fill=rgba(col, rng.randint(90, 165)))
    # pebbles and small debris
    for _ in range(110):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        rx, ry = rng.uniform(2, 5.5), rng.uniform(1.6, 4)
        ov.ellipse(x, y, rx, ry, fill=rgba(rng.choice([(136, 128, 112), (108, 100, 88), (160, 148, 128)]), 210), outline=rgba((54, 44, 34), 150), width=1.1)
    base = finish(arr, rng, 5.0)
    return base, ov.composite(base, 0.0)


def bog(rng):
    n1 = fbm(SIZE, 4, 5, rng)
    n2 = fbm(SIZE, 12, 4, rng)
    mix = np.clip(0.6 * n1 + 0.4 * n2, 0, 1)
    arr = colorize(mix, [(0.0, (36, 40, 26)), (0.3, (56, 58, 34)), (0.55, (72, 68, 40)), (0.78, (48, 60, 44)), (1.0, (86, 78, 46))])
    arr = blend(arr, (46, 72, 60), smoothstep(0.62, 0.82, fbm(SIZE, 4, 4, rng)) * 0.5)
    arr = blend(arr, (66, 92, 52), smoothstep(0.58, 0.78, fbm(SIZE, 6, 3, rng)) * 0.35)
    ov = Overlay()
    palette = [(48, 50, 30), (74, 70, 42), (94, 88, 54), (50, 68, 50), (38, 44, 30)]
    brush_strokes(ov, rng, palette, 600)
    # puddles on separate overlay, slightly blurred for soft muddy edges
    pud = Overlay()
    for _ in range(15):
        cx, cy = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        rx, ry = rng.uniform(42, 105), rng.uniform(28, 70)
        k = rng.randint(9, 13)
        pts = []
        for i in range(k):
            a = math.tau * i / k
            rr = rng.uniform(0.76, 1.2)
            pts.append((cx + math.cos(a) * rx * rr, cy + math.sin(a) * ry * rr))
        pud.polygon(pts, fill=rgba((38, 62, 58), 180), outline=rgba((28, 40, 36), 170), width=3.0)
        pts2 = [(cx + (px - cx) * 0.82, cy + (py - cy) * 0.82) for px, py in pts]
        pud.polygon(pts2, fill=rgba((62, 92, 84), 100), outline=None)
        pud.line([(cx - rx * 0.35, cy - ry * 0.2), (cx - rx * 0.05, cy - ry * 0.36)], rgba((168, 190, 166), 85), 2.6)
        pud.line([(cx + rx * 0.1, cy + ry * 0.25), (cx + rx * 0.32, cy + ry * 0.12)], rgba((140, 170, 150), 55), 2.0)
    # moss clumps
    for _ in range(110):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        col = rng.choice([(76, 102, 50), (60, 86, 42), (96, 114, 58)])
        for _k in range(rng.randint(3, 6)):
            ov.ellipse(x + rng.uniform(-12, 12), y + rng.uniform(-8, 8), rng.uniform(3.5, 9), rng.uniform(2.8, 6.5), fill=rgba(col, rng.randint(80, 150)))
    # reeds
    for _ in range(110):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        for k in range(rng.randint(3, 5)):
            ang = rng.uniform(-0.35, 0.35)
            ln = rng.uniform(12, 26)
            bx = x + k * 2.0 - 4
            col = rng.choice([(66, 92, 48), (86, 104, 54), (120, 108, 62), (54, 78, 42)])
            ov.line([(bx, y), (bx + math.sin(ang) * ln, y - math.cos(ang) * ln)], rgba(col, 205), rng.uniform(1.6, 2.6))
            if rng.random() < 0.35:
                ov.ellipse(bx + math.sin(ang) * ln, y - math.cos(ang) * ln, 2.6, 5.0, fill=rgba((112, 82, 44), 220), outline=rgba((50, 36, 22), 160), width=1)
    # bubbles
    for _ in range(40):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        r = rng.uniform(2.2, 5.0)
        ov.ellipse(x, y, r, r * 0.8, fill=None, outline=rgba((156, 178, 154), 150), width=1.3)
        ov.ellipse(x - r * 0.3, y - r * 0.25, r * 0.3, r * 0.22, fill=rgba((206, 218, 198), 150))
    # dark mud cracks / twigs
    for _ in range(45):
        x, y = rng.uniform(0, SIZE), rng.uniform(0, SIZE)
        ang = rng.uniform(0, math.tau)
        ln = rng.uniform(8, 20)
        ov.line([(x, y), (x + math.cos(ang) * ln, y + math.sin(ang) * ln)], rgba((42, 36, 26), 170), rng.uniform(1.4, 2.2))
    base = finish(arr, rng, 5.0)
    base_with_puddles = pud.composite(base, 2.2)
    return base, ov.composite(base_with_puddles, 0.0)


BUILDERS = {
    "meadow": meadow,
    "dark_forest": dark_forest,
    "rocky_ridge": rocky_ridge,
    "old_road": old_road,
    "bog": bog,
}
SEEDS = {"meadow": 4101, "dark_forest": 4102, "rocky_ridge": 4103, "old_road": 4104, "bog": 4105}


def main():
    OUT.mkdir(parents=True, exist_ok=True)
    for name, fn in BUILDERS.items():
        rng = random.Random(SEEDS[name])
        base, img = fn(rng)
        d = OUT / name
        d.mkdir(parents=True, exist_ok=True)
        p = d / f"{name}_proc.png"
        img.save(p)
        print("saved", p, img.size)


if __name__ == "__main__":
    main()
