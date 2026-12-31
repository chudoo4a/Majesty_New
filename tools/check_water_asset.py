#!/usr/bin/env python3
"""Проверка ассета воды (река): assets/textures/biomes/water_v1.png (+ опц. water_v2.png).

Проверяет: наличие, размер 256x256, формат RGB без альфы, бесшовность краёв,
палитру (тёмная приглушённая сине-зелёная вода). Использование:
    python3 tools/check_water_asset.py [path.png ...]
"""
from __future__ import annotations

import colorsys
import sys
from pathlib import Path

try:
    import numpy as np
    from PIL import Image
except Exception as exc:  # pragma: no cover
    print(f"FAIL: нужны Pillow и numpy ({exc})")
    sys.exit(1)

ROOT = Path(__file__).resolve().parents[1]
DEFAULT = [
    ROOT / "assets/textures/biomes/water_v1.png",          # река (обязательный)
    ROOT / "assets/textures/biomes/water_shallow_v1.png",  # мелководье/озёра (обязательный)
    ROOT / "assets/textures/biomes/water_v2.png",          # опциональный второй вариант реки
]
SIZE = (256, 256)


def seam_stats(arr: np.ndarray, axis: int) -> tuple[float, float]:
    """Средний перепад на шве (wrap) и внутри текстуры (среднее по соседним строкам/столбцам)."""
    a = arr.astype(np.float32)
    if axis == 1:  # горизонтальный шов: левый край против правого
        seam = float(np.mean(np.abs(a[:, 0] - a[:, -1])))
        interior = float(np.mean(np.abs(a[:, 1:] - a[:, :-1])))
    else:  # вертикальный шов: верх против низа
        seam = float(np.mean(np.abs(a[0, :] - a[-1, :])))
        interior = float(np.mean(np.abs(a[1:, :] - a[:-1, :])))
    return seam, interior


def check_file(path: Path, required: bool) -> bool:
    if not path.exists():
        if required:
            print(f"FAIL {path.relative_to(ROOT)}: файл не найден (загрузите ассет по ТЗ docs/prompts/world/water.md)")
            return False
        print(f"SKIP {path.relative_to(ROOT)}: опционального файла нет")
        return True
    ok = True
    with Image.open(path) as im:
        mode = im.mode
        size = im.size
        rgb = im.convert("RGB")
        arr = np.asarray(rgb, dtype=np.float32)
    print(f"FILE {path.relative_to(ROOT)}: {size[0]}x{size[1]} {mode}")
    if size != SIZE:
        print(f"  FAIL размер {size[0]}x{size[1]} (нужно {SIZE[0]}x{SIZE[1]})")
        ok = False
    if mode == "RGBA":
        with Image.open(path) as im2:
            alpha = np.asarray(im2.getchannel("A"))
        if int(alpha.min()) < 255:
            print(f"  WARN есть прозрачность (alpha min={int(alpha.min())}); для воды альфа не нужна")
        else:
            print("  WARN RGBA с полностью непрозрачной альфой — лучше сохранить как RGB")
    elif mode != "RGB":
        print(f"  WARN режим {mode} (ожидается RGB)")
    h_seam, h_int = seam_stats(arr, axis=1)
    v_seam, v_int = seam_stats(arr, axis=0)
    h_limit = max(h_int * 2.0, h_int + 6.0)
    v_limit = max(v_int * 2.0, v_int + 6.0)
    h_ok = h_seam <= h_limit
    v_ok = v_seam <= v_limit
    print(f"  шов L/R: {h_seam:.2f} (внутри {h_int:.2f}, порог {h_limit:.2f}) {'OK' if h_ok else 'FAIL'}")
    print(f"  шов T/B: {v_seam:.2f} (внутри {v_int:.2f}, порог {v_limit:.2f}) {'OK' if v_ok else 'FAIL'}")
    ok = ok and h_ok and v_ok
    mean = arr.reshape(-1, 3).mean(axis=0)
    lum = float(0.299 * mean[0] + 0.587 * mean[1] + 0.114 * mean[2])
    sat = float(np.mean([colorsys.rgb_to_hsv(*(c / 255.0))[1] for c in arr.reshape(-1, 3)[::97]]))
    print(f"  цвет RGB=({mean[0]:.0f},{mean[1]:.0f},{mean[2]:.0f}) яркость={lum:.0f} насыщенность={sat:.2f}")
    if lum > 165:
        print("  WARN слишком светлая для тёмной воды (ожидается ~40–120)")
    if lum < 25:
        print("  WARN слишком тёмная, детали потеряются")
    if sat > 0.65:
        print("  WARN слишком насыщенная (неоновая); нужна приглушённая гамма")
    if mean[2] < mean[0] - 4 and "shallow" not in path.name:
        print("  WARN тон уходит в бурый/красный; вода ожидается сине-зелёной (B >= R)")
    if "shallow" in path.name and mean[0] < mean[2] - 10:
        print("  WARN мелководье ожидалось песчаным/тёплым (R >= B)")
    print(f"  => {'OK' if ok else 'FAIL'}")
    return ok


def main() -> int:
    args = [Path(a) for a in sys.argv[1:]]
    paths = args if args else DEFAULT
    required = len(args) > 0
    all_ok = True
    for i, p in enumerate(paths):
        is_req = required or i <= 1
        all_ok = check_file(p if p.is_absolute() else ROOT / p, is_req) and all_ok
    return 0 if all_ok else 1


if __name__ == "__main__":
    sys.exit(main())
