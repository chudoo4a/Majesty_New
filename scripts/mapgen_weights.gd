extends RefCounted
## Этап1 MapgenSpecReview.md (диагностика, генерация НЕ меняется):
## чистые поля весов биомов по спецификации mapgen_spec_v1 §1-2.
## - F1 влажность (частота 0.02, 3 октавы), F2 лесистость (0.015, 3), F3 каменистость (0.03, 2)
##   через FastNoiseLite SIMPLEX_SMOOTH с фиксированными seed'ами от map_seed;
## - веса meadow/dark_forest/bog/rocky_ridge, нормализация, гауссово сглаживание r=3 (5 проходов box).
## Только для диагностики: биомы/сетка/дороги/объекты здесь не переписываются.
## Модуль без class_name (preload), без состояния, детерминирован по seed.

const BIOMES := ["meadow", "dark_forest", "bog", "rocky_ridge"]
const GAUSS_RADIUS := 3
const GAUSS_PASSES := 5  # box-блюр в 3 прохода ≈ гауссов купол; 5 — ближе к r=3

static func noise_field(w: int, h: int, seed_base: int, freq: float, octaves: int) -> PackedFloat32Array:
	var out := PackedFloat32Array()
	out.resize(maxi(0, w * h))
	if w <= 0 or h <= 0:
		return out
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n.seed = seed_base
	n.frequency = freq
	n.fractal_octaves = octaves
	for y in range(h):
		for x in range(w):
			out[y * w + x] = n.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
	return out

## Веса биомов по §2 (стартовые пороги спецификации; числа — стартовые, не догма).
## Возвращает массив 4-х PackedFloat32Array в порядке BIOMES (до сглаживания).
static func raw_weights(f1: PackedFloat32Array, f2: PackedFloat32Array, f3: PackedFloat32Array) -> Array:
	var n: int = f1.size()
	var meadow := PackedFloat32Array()
	var forest := PackedFloat32Array()
	var bog := PackedFloat32Array()
	var rocky := PackedFloat32Array()
	for a: PackedFloat32Array in [meadow, forest, bog, rocky]:
		a.resize(n)
	for i in range(n):
		var m: float = f1[i]
		var fr: float = f2[i]
		var rk: float = f3[i]
		# Правка порогов по правилу автора спеки (первая генерация: meadow 68% >60, bog 3% <10):
		# F2-0.42 ×3.0 / F1-0.48 ×5.0 / F3-0.45 ×4.0 (перебор V8 по 12 сидам: 35/25/14/26).
		var w_forest: float = clampf((fr - 0.42) * 3.0, 0.0, 1.0)
		# сырость вытесняет густой лес: ослабить при F1>0.7
		if m > 0.7:
			w_forest *= clampf(1.0 - (m - 0.7) * 2.0, 0.0, 1.0)
		var w_bog: float = clampf((m - 0.48) * 5.0, 0.0, 1.0) * clampf(1.2 - rk, 0.0, 1.0)
		var w_rocky: float = clampf((rk - 0.45) * 4.0, 0.0, 1.0) * clampf(1.3 - m, 0.0, 1.0)
		var w_meadow: float = maxf(0.0, 1.0 - (w_forest + w_bog + w_rocky))
		var total: float = w_meadow + w_forest + w_bog + w_rocky
		if total <= 0.000001:
			meadow[i] = 1.0
			forest[i] = 0.0
			bog[i] = 0.0
			rocky[i] = 0.0
		else:
			meadow[i] = w_meadow / total
			forest[i] = w_forest / total
			bog[i] = w_bog / total
			rocky[i] = w_rocky / total
	return [meadow, forest, bog, rocky]

## Гауссово сглаживание: GAUSS_PASSES проходов box-радиуса GAUSS_RADIUS (≈ гаусс r=3).
static func smooth_gauss(src: PackedFloat32Array, w: int, h: int) -> PackedFloat32Array:
	var cur: PackedFloat32Array = src.duplicate()
	if w <= 0 or h <= 0 or cur.is_empty():
		return cur
	var r: int = GAUSS_RADIUS
	# горизонтальный проход box-фильтром
	for _p in range(GAUSS_PASSES):
		var tmp := PackedFloat32Array()
		tmp.resize(cur.size())
		for y in range(h):
			var row: int = y * w
			for x in range(w):
				var acc: float = 0.0
				var cnt: int = 0
				var x0: int = maxi(0, x - r)
				var x1: int = mini(w - 1, x + r)
				for xx in range(x0, x1 + 1):
					acc += cur[row + xx]
					cnt += 1
				tmp[row + x] = acc / float(cnt)
		# вертикальный проход
		var out := PackedFloat32Array()
		out.resize(cur.size())
		for y in range(h):
			var y0: int = maxi(0, y - r)
			var y1: int = mini(h - 1, y + r)
			for x in range(w):
				var acc2: float = 0.0
				var cnt2: int = 0
				for yy in range(y0, y1 + 1):
					acc2 += tmp[yy * w + x]
					cnt2 += 1
				out[y * w + x] = acc2 / float(cnt2)
		cur = out
	return cur

## Полный расчёт весов для карты w×h с seed (3 поля → raw → normalize → gauss).
static func compute(w: int, h: int, map_seed: int) -> Dictionary:
	var f1: PackedFloat32Array = noise_field(w, h, map_seed * 7919 + 101, 0.02, 3)
	var f2: PackedFloat32Array = noise_field(w, h, map_seed * 7919 + 202, 0.015, 3)
	var f3: PackedFloat32Array = noise_field(w, h, map_seed * 7919 + 303, 0.03, 2)
	var raw: Array = raw_weights(f1, f2, f3)
	var sm: Array = []
	for a: PackedFloat32Array in raw:
		sm.append(smooth_gauss(a, w, h))
	return {"f1": f1, "f2": f2, "f3": f3, "raw": raw, "weights": sm}

## Доминирующий биом (argmax) для каждой клетки и доли биомов (диагностика §9).
static func dominance_and_shares(weights: Array, n: int) -> Dictionary:
	var dom := PackedInt32Array()
	dom.resize(n)
	var counts: Array = [0, 0, 0, 0]
	for i in range(n):
		var best: int = 0
		var bw: float = float(weights[0][i])
		for k in range(1, 4):
			if float(weights[k][i]) > bw:
				bw = float(weights[k][i])
				best = k
		dom[i] = best
		counts[best] += 1
	var shares := {}
	var total: float = float(maxi(1, n))
	for k in range(4):
		shares[BIOMES[k]] = float(counts[k]) / total
	return {"dominant": dom, "shares": shares}

static func count_single_islands(dom: PackedInt32Array, w: int, h: int) -> int:
	## Число клеток-«островков»: все 4 соседа — другой доминирующий биом (страховка сглаживания).
	var n: int = 0
	for y in range(1, h - 1):
		for x in range(1, w - 1):
			var d: int = dom[y * w + x]
			if dom[y * w + x - 1] != d and dom[y * w + x + 1] != d and dom[(y - 1) * w + x] != d and dom[(y + 1) * w + x] != d:
				n += 1
	return n
