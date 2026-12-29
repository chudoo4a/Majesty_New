#!/usr/bin/env python3
"""Готовит 16:9 фон стартовой страницы «Король Гоблинов» из квадратной иллюстрации.

Берёт квадратный арт (1024×1024+), сохраняет всю сцену справа без обрезки,
дополняет левую треть размытым затемнённым продолжением того же арта
(там в игре лежит панель «Выбор похода») и сохраняет PNG 1920×1080.
"""
import argparse
from pathlib import Path
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter

ROOT = Path(__file__).resolve().parents[2]
DEFAULT_OUT = ROOT / "assets" / "ui" / "backgrounds" / "menu_start_art.png"
W, H = 1920, 1080
FEATHER = 170
LEFT_DARK_END = 900


def make_start_bg(src_path: Path, out_path: Path = DEFAULT_OUT) -> Path:
    src = Image.open(src_path).convert("RGB")
    # Квадратная сцена целиком по высоте 1080, ставится в правую часть кадра.
    square = src.resize((H, H), Image.LANCZOS)
    # Мягкий атмосферный фон слева из той же иллюстрации.
    cover = src.resize((W, W), Image.LANCZOS)
    top = (cover.height - H) // 2
    ambient = cover.crop((0, top, W, top + H))
    ambient = ambient.filter(ImageFilter.GaussianBlur(radius=34))
    ambient = ImageEnhance.Brightness(ambient).enhance(0.58)
    ambient = ImageEnhance.Color(ambient).enhance(0.92)
    canvas = ambient.copy()
    x0 = W - square.width
    # Плавное вплавление левого края резкой сцены в размытый фон.
    mask = Image.new("L", (square.width, square.height), 255)
    md = ImageDraw.Draw(mask)
    for x in range(FEATHER):
        a = int(255 * (x / FEATHER) ** 1.4)
        md.line([(x, 0), (x, square.height)], fill=a)
    canvas.paste(square, (x0, 0), mask)
    # Затемнение левой зоны под панель выбора похода.
    grad = Image.new("L", (W, H), 0)
    gd = ImageDraw.Draw(grad)
    for x in range(LEFT_DARK_END):
        a = int(88 * (1.0 - x / LEFT_DARK_END) ** 1.6)
        if a > 0:
            gd.line([(x, 0), (x, H)], fill=a)
    shade = Image.new("RGB", (W, H), (10, 18, 15))
    canvas = Image.composite(shade, canvas, grad)
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, optimize=True)
    return out_path


def main() -> None:
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("src", type=Path, help="квадратный исходник PNG/JPG")
    ap.add_argument("out", type=Path, nargs="?", default=DEFAULT_OUT, help="куда сохранить 1920×1080 PNG")
    args = ap.parse_args()
    out = make_start_bg(args.src, args.out)
    im = Image.open(out)
    print(f"start bg -> {out} ({im.width}x{im.height}, {out.stat().st_size} bytes)")


if __name__ == "__main__":
    main()
