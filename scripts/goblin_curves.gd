extends RefCounted
## П.3: чистые кривые отклика для Utility AI гоблинов.
## Все функции принимают x (обычно потребность/нормированная величина) и возвращают 0..1.
## Без class_name (preload), без состояния и без побочных эффектов — тестируются отдельно.

static func clamp01(x: float) -> float:
	return clampf(x, 0.0, 1.0)

## Линейная кривая: 0→y0, 1→y1 (по умолчанию 0→1).
static func linear(x: float, y0: float = 0.0, y1: float = 1.0) -> float:
	var t: float = clamp01(x)
	return lerpf(y0, y1, t)

## Степенная/квадратичная кривая (exponent > 1 — медленный старт, < 1 — ранний отклик).
static func quadratic(x: float, exponent: float = 2.0) -> float:
	var t: float = clamp01(x)
	return pow(t, maxf(0.05, exponent))

## Обратная кривая: 1 при x=0, 0 при x=1 (чем меньше запас/дистанция — тем выше отклик).
static func inverse(x: float, exponent: float = 1.0) -> float:
	var t: float = 1.0 - clamp01(x)
	return pow(maxf(0.0, t), maxf(0.05, exponent))

## Экспоненциальное затухание: 1 при x=0, exp(-rate) при x=1 (страх/срочность быстро оттаивают).
static func exp_decay(x: float, rate: float = 5.0) -> float:
	return clamp01(exp(-maxf(0.0, rate) * clamp01(x)))

## Колокол: 1 в midpoint, спад с шириной width (комфортная зона сна/отдыха/сытости).
static func bell(x: float, midpoint: float = 0.5, width: float = 0.2) -> float:
	if width <= 0.0001:
		return 1.0 if absf(clamp01(x) - midpoint) <= 0.0001 else 0.0
	var d: float = (clamp01(x) - midpoint) / width
	return clamp01(exp(-d * d))

## Порог с мягким фронтом: smoothstep(t-softness, t+softness, x); softness<=0 — ступенька.
static func threshold(x: float, t: float = 0.5, softness: float = 0.05) -> float:
	var v: float = clamp01(x)
	if softness <= 0.0:
		return 1.0 if v >= t else 0.0
	var a: float = t - softness
	var b: float = t + softness
	if b <= a:
		return 1.0 if v >= t else 0.0
	var u: float = clamp01((v - a) / (b - a))
	return u * u * (3.0 - 2.0 * u)
