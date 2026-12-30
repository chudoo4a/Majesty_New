#!/usr/bin/env python3
"""Процедурные спрайты декор-хуторов (этап 4б MapgenSpecReview, схема C).

3 варианта 96×96 RGBA в assets/textures/villages/:
  hutor_a.png — изба с двускатной крышей + сарай + забор;
  hutor_b.png — две избы + колодец + забор;
  hutor_c.png — руины (стены без крыши) + покосившийся забор.

Приглушённая землистая палитра в духе village_*.png, вид top-down 3/4 (крыши видны),
без текста и без подписей. Заменяются рисованными ассетами при их появлении.
"""
from pathlib import Path

from PIL import Image, ImageDraw

OUT = Path(__file__).resolve().parents[2] / "assets" / "textures" / "villages"

BG = (0, 0, 0, 0)
GRASS = (92, 122, 69, 255)
GRASS_D = (74, 102, 56, 255)
DIRT = (139, 116, 82, 255)
WALL = (184, 169, 138, 255)
WALL_D = (150, 136, 108, 255)
WALL_S = (96, 86, 68, 255)
ROOF = (107, 82, 56, 255)
ROOF_D = (82, 62, 42, 255)
ROOF_L = (140, 106, 68, 255)
WOOD = (139, 109, 70, 255)
WOOD_D = (104, 80, 52, 255)
DOOR = (74, 56, 38, 255)
WINDOW = (214, 190, 120, 255)
STONE = (150, 148, 140, 255)
STONE_D = (112, 110, 104, 255)
SHADOW = (40, 36, 28, 70)


def grass_base(d: ImageDraw.ImageDraw) -> None:
    d.ellipse([6, 62, 90, 92], fill=GRASS_D)
    d.ellipse([10, 64, 88, 90], fill=GRASS)


def house(d: ImageDraw.ImageDraw, x: int, y: int, w: int, h: int, wall=WALL, roof=ROOF) -> None:
    """Изба: стена + двускатная крыша сверху (top-down 3/4)."""
    d.rectangle([x, y + h // 2, x + w, y + h], fill=wall, outline=WALL_S)
    d.rectangle([x, y + h, x + w, y + h + 3], fill=SHADOW)
    # крыша-трапеция
    d.polygon([(x - 3, y + h // 2), (x + w // 2, y), (x + w + 3, y + h // 2), (x + w, y + h // 2 + 4), (x, y + h // 2 + 4)],
              fill=roof, outline=ROOF_D)
    d.line([(x + w // 2, y), (x + w // 2, y + h // 2)], fill=ROOF_L, width=1)
    # дверь и окно
    d.rectangle([x + w // 2 - 4, y + h - 11, x + w // 2 + 4, y + h - 1], fill=DOOR)
    d.rectangle([x + 5, y + h // 2 + 7, x + 12, y + h // 2 + 13], fill=WINDOW, outline=WOOD_D)


def barn(d: ImageDraw.ImageDraw, x: int, y: int, w: int, h: int) -> None:
    d.rectangle([x, y + 6, x + w, y + h], fill=WALL_D, outline=WALL_S)
    d.polygon([(x - 2, y + 6), (x + w // 2, y), (x + w + 2, y + 6)], fill=ROOF_D, outline=WALL_S)
    d.rectangle([x + w // 2 - 5, y + 10, x + w // 2 + 5, y + h - 1], fill=WOOD_D)


def fence(d: ImageDraw.ImageDraw, x0: int, y0: int, x1: int, y1: int, broken: bool = False) -> None:
    n = max(1, int(max(abs(x1 - x0), abs(y1 - y0)) / 6))
    for i in range(n + 1):
        t = i / n
        px = int(x0 + (x1 - x0) * t)
        py = int(y0 + (y1 - y0) * t)
        if broken and i % 3 == 1:
            continue
        h = 7 if not (broken and i % 3 == 2) else 4
        d.rectangle([px, py - h, px + 2, py], fill=WOOD)


def well(d: ImageDraw.ImageDraw, cx: int, cy: int) -> None:
    d.ellipse([cx - 7, cy - 5, cx + 7, cy + 5], fill=STONE, outline=STONE_D)
    d.ellipse([cx - 4, cy - 2, cx + 4, cy + 2], fill=(40, 60, 80, 255))
    d.rectangle([cx - 1, cy - 12, cx + 1, cy - 4], fill=WOOD_D)
    d.rectangle([cx - 6, cy - 13, cx + 6, cy - 10], fill=ROOF)


def shadow_blob(d: ImageDraw.ImageDraw, x: int, y: int, w: int, h: int) -> None:
    d.ellipse([x, y, x + w, y + h], fill=SHADOW)


def make_a() -> Image.Image:
    im = Image.new("RGBA", (96, 96), BG)
    d = ImageDraw.Draw(im)
    grass_base(d)
    shadow_blob(d, 14, 74, 66, 16)
    house(d, 20, 42, 38, 34)
    barn(d, 60, 58, 24, 20)
    fence(d, 12, 76, 72, 78)
    return im


def make_b() -> Image.Image:
    im = Image.new("RGBA", (96, 96), BG)
    d = ImageDraw.Draw(im)
    grass_base(d)
    shadow_blob(d, 10, 74, 70, 16)
    house(d, 14, 46, 30, 28)
    house(d, 50, 40, 26, 26, wall=WALL_D)
    well(d, 50, 78)
    fence(d, 8, 86, 78, 86)
    return im


def make_c() -> Image.Image:
    im = Image.new("RGBA", (96, 96), BG)
    d = ImageDraw.Draw(im)
    grass_base(d)
    # руины: стены без крыши, обломки
    d.polygon([(18, 62), (18, 40), (46, 36), (50, 60)], fill=WALL_D, outline=WALL_S)
    d.rectangle([22, 46, 44, 60], fill=DIRT)
    d.line([(20, 42), (32, 40)], fill=STONE_D, width=2)
    d.line([(36, 38), (46, 40)], fill=STONE_D, width=2)
    d.rectangle([54, 60, 60, 66], fill=STONE_D)
    d.rectangle([64, 56, 70, 60], fill=STONE_D)
    d.rectangle([30, 68, 36, 70], fill=WOOD_D)
    fence(d, 8, 82, 64, 84, broken=True)
    return im


def main() -> None:
    OUT.mkdir(parents=True, exist_ok=True)
    for name, img in (("hutor_a", make_a()), ("hutor_b", make_b()), ("hutor_c", make_c())):
        img.save(OUT / f"{name}.png")
        print("wrote", OUT / f"{name}.png", img.size)


if __name__ == "__main__":
    main()
