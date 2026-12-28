extends RefCounted
## Инвентарь гоблина: слоты снаряжения (правая рука, левая рука, броня), двуручные предметы,
## бонусы экипировки, стаки зелий и операции покупки/продажи/использования.
## Не использует class_name (только preload), чтобы не ломать кэш глобальных классов.

const Shop = preload("res://scripts/camp_shop.gd")

const SLOTS := ["right", "left", "armor"]
const TIER_MIN := 1
const TIER_MAX := 3


static func _def(id: String) -> Dictionary:
	return Shop.item_def(id)


static func _is_known(id: String) -> bool:
	return not _def(id).is_empty()


static func _is_two_handed(id: String) -> bool:
	return Shop.item_slots(id).size() > 1


static func _slot_allows(id: String, slot: String) -> bool:
	return Shop.item_slots(id).has(slot)


static func _clamped_tier(value: Variant) -> int:
	if typeof(value) not in [TYPE_INT, TYPE_FLOAT]:
		return 0
	return clampi(int(value), TIER_MIN, TIER_MAX)


static func slot_item(slots: Dictionary, slot: String) -> Dictionary:
	if not SLOTS.has(slot):
		return {}
	var raw: Variant = slots.get(slot, null)
	if not (raw is Dictionary):
		return {}
	var it: Dictionary = raw
	var id: String = str(it.get("id", ""))
	if not _is_known(id) or not _slot_allows(id, slot):
		return {}
	var tier: int = _clamped_tier(it.get("tier", 0))
	if tier <= 0:
		return {}
	return {"id": id, "tier": tier}


## Нормализация слотов для загрузки/миграции: отбрасывает неизвестные предметы и чужие слоты,
## чинит или убирает неполную/противоречивую пару двуручного предмета (лук).
static func normalize_slots(raw: Variant) -> Dictionary:
	var out: Dictionary = {}
	if not (raw is Dictionary):
		return out
	var src: Dictionary = raw
	for slot: String in SLOTS:
		if not src.has(slot):
			continue
		var it: Variant = src.get(slot)
		if not (it is Dictionary):
			continue
		var nd: Dictionary = it
		var id: String = str(nd.get("id", ""))
		if not _is_known(id) or not _slot_allows(id, slot):
			continue
		var tier: int = _clamped_tier(nd.get("tier", 0))
		if tier <= 0:
			continue
		out[slot] = {"id": id, "tier": tier}
	# Двуручный предмет обязан занимать все свои слоты с одинаковым тиром.
	var two_handed: Array = []
	for slot2: String in SLOTS:
		if out.has(slot2):
			var iid: String = str((out[slot2] as Dictionary)["id"])
			if _is_two_handed(iid) and not two_handed.has(iid):
				two_handed.append(iid)
	for th_v: Variant in two_handed:
		var th_id: String = str(th_v)
		var req: Array = Shop.item_slots(th_id)
		var best_tier: int = 0
		var conflict: bool = false
		for r_v: Variant in req:
			var rs: String = str(r_v)
			if out.has(rs):
				var e: Dictionary = out[rs]
				if str(e.get("id", "")) == th_id:
					best_tier = maxi(best_tier, int(e.get("tier", 1)))
				else:
					conflict = true
			elif rs in ["right", "left"]:
				# Пустая вторая рука: проверим, что она действительно пуста (не занята другим предметом).
				if out.has(rs):
					conflict = true
		if conflict or best_tier <= 0:
			for r_v: Variant in req:
				var rs: String = str(r_v)
				if out.has(rs) and str((out[rs] as Dictionary).get("id", "")) == th_id:
					out.erase(rs)
			continue
		for r_v: Variant in req:
			out[str(r_v)] = {"id": th_id, "tier": best_tier}
	return out


## Миграция снимка: новый формат gear_slots или старые gear_weapon_tier/gear_armor_tier.
static func from_snapshot(snap: Dictionary, goblin_type: int) -> Dictionary:
	var gs_src: Variant = snap.get("gear_slots", null)
	if gs_src is Dictionary:
		return normalize_slots(gs_src)
	var out: Dictionary = {}
	var old_w: int = clampi(int(snap.get("gear_weapon_tier", 0)), 0, TIER_MAX)
	var old_a: int = clampi(int(snap.get("gear_armor_tier", 0)), 0, TIER_MAX)
	if old_w > 0:
		var wid: String = Shop.item_for_class_default(goblin_type)
		for sl: Variant in Shop.item_slots(wid):
			out[str(sl)] = {"id": wid, "tier": old_w}
	if old_a > 0:
		out["armor"] = {"id": "armor", "tier": old_a}
	return normalize_slots(out)


## Строгая проверка слотов для сохранений (Journey._valid_leader): без «починки».
static func valid_slots(raw: Variant) -> bool:
	if not (raw is Dictionary):
		return false
	var src: Dictionary = raw
	for key: Variant in src.keys():
		if not (key is String) or not SLOTS.has(key):
			return false
	var bow_tiers: Array = []
	var non_bow_hands: Array = []
	for slot: String in SLOTS:
		if not src.has(slot):
			continue
		var it: Variant = src[slot]
		if not (it is Dictionary):
			return false
		var d: Dictionary = it
		if not (d.get("id") is String):
			return false
		var id: String = d.id
		if not _is_known(id) or not _slot_allows(id, slot):
			return false
		if not (d.get("tier") is int) or int(d.tier) < TIER_MIN or int(d.tier) > TIER_MAX:
			return false
		if _is_two_handed(id):
			if slot in ["right", "left"]:
				bow_tiers.append({"id": id, "tier": int(d.tier), "slot": slot})
		elif slot in ["right", "left"]:
			non_bow_hands.append({"id": id, "slot": slot})
	for th_v: Variant in bow_tiers:
		var th: Dictionary = th_v
		var req: Array = Shop.item_slots(str(th.id))
		for r_v: Variant in req:
			var rs: String = str(r_v)
			if not src.has(rs) or not (src[rs] is Dictionary):
				return false
			var other: Dictionary = src[rs]
			if str(other.get("id", "")) != str(th.id) or not (other.get("tier") is int) or int(other.tier) != int(th.tier):
				return false
	# Если есть двуручный предмет, руки не могут содержать другие предметы (уже проверено выше),
	# но нужно убедиться, что он не занимает только один слот и не смешан с одетым в руку.
	if not bow_tiers.is_empty() and not non_bow_hands.is_empty():
		return false
	return true


static func equipped_unique(slots: Dictionary) -> Array:
	var out: Array = []
	var seen: Dictionary = {}
	for slot: String in SLOTS:
		var it: Dictionary = slot_item(slots, slot)
		if it.is_empty():
			continue
		var id: String = str(it["id"])
		if seen.has(id):
			continue
		seen[id] = true
		out.append({"id": id, "tier": int(it["tier"]), "slot": slot})
	return out


static func bonus_sum(slots: Dictionary, goblin_type: int, kind: String) -> float:
	var total: float = 0.0
	for entry_v: Variant in equipped_unique(slots):
		var entry: Dictionary = entry_v
		var id: String = str(entry["id"])
		if not Shop.item_allowed(goblin_type, id):
			continue
		var def: Dictionary = _def(id)
		if str(def.get("bonus_kind", "")) == kind:
			total += Shop.item_bonus(id, int(entry["tier"]))
	return total


static func range_bonus(slots: Dictionary, goblin_type: int) -> float:
	var total: float = 0.0
	for entry_v: Variant in equipped_unique(slots):
		var entry: Dictionary = entry_v
		var id: String = str(entry["id"])
		if not Shop.item_allowed(goblin_type, id):
			continue
		total += Shop.item_range_bonus(id, int(entry["tier"]))
	return total


static func armor_extra(slots: Dictionary, goblin_type: int) -> int:
	var it: Dictionary = slot_item(slots, "armor")
	if it.is_empty():
		return 0
	if Shop.item_allowed(goblin_type, str(it["id"])) and int(it["tier"]) >= 3:
		return Shop.ARMOR_TIER3_ARMOR
	return 0


static func legacy_tiers(slots: Dictionary) -> Dictionary:
	var weapon: int = 0
	var r: Dictionary = slot_item(slots, "right")
	if not r.is_empty():
		weapon = int(r["tier"])
	else:
		var l: Dictionary = slot_item(slots, "left")
		if not l.is_empty():
			weapon = int(l["tier"])
	var a: Dictionary = slot_item(slots, "armor")
	return {"weapon": weapon, "armor": int(a["tier"]) if not a.is_empty() else 0}


## Продажа текущего предмета из слота за долю цены. Возвращает {sold, refund}; при продаже слот пустеет.
static func sell_slot(slots: Dictionary, slot: String, price_mult: float = 1.0) -> Dictionary:
	var it: Dictionary = slot_item(slots, slot)
	if it.is_empty():
		return {"sold": false, "refund": 0}
	var refund: int = int(round(float(Shop.item_price(str(it["id"]), int(it["tier"]), price_mult)) * Shop.SELL_REFUND_RATIO))
	slots.erase(slot)
	return {"sold": true, "refund": refund}


## Покупка зелья: проверяет деньги и вместимость стака/слота, меняет potion_slots только при успехе.
static func apply_potion_purchase(potion_slots: Array, personal_gold: int, cand: Dictionary, max_slots: int) -> Dictionary:
	if str(cand.get("kind", "")) != "potion":
		return {"ok": false}
	var pid: String = str(cand.get("id", ""))
	if Shop.potion_def(pid).is_empty():
		return {"ok": false}
	var ptier: int = int(cand.get("tier", 0))
	if ptier < TIER_MIN or ptier > TIER_MAX:
		return {"ok": false}
	var cost: int = int(cand.get("cost", 0))
	if cost <= 0 or personal_gold < cost:
		return {"ok": false}
	var idx: int = potion_index(potion_slots, pid)
	if idx >= 0:
		var stack: Dictionary = potion_slots[idx]
		var count: int = int(stack.get("count", 0))
		if count >= Shop.POTION_STACK_MAX:
			return {"ok": false}
		var cur_tier: int = clampi(int(stack.get("tier", 1)), TIER_MIN, TIER_MAX)
		if ptier < cur_tier:
			return {"ok": false}
		stack["count"] = count + 1
		stack["tier"] = maxi(cur_tier, ptier)
		return {"ok": true, "kind": "potion", "item": pid, "tier": ptier, "stack_tier": int(stack["tier"]), "count": int(stack["count"]), "cost": cost, "refund": 0, "gold_after": personal_gold - cost, "stacked": true}
	if potion_slots.size() >= maxi(0, max_slots):
		return {"ok": false}
	potion_slots.append({"kind": pid, "tier": ptier, "count": 1})
	return {"ok": true, "kind": "potion", "item": pid, "tier": ptier, "stack_tier": ptier, "count": 1, "cost": cost, "refund": 0, "gold_after": personal_gold - cost, "stacked": false}


## Покупка/апгрейд снаряжения: проверяет деньги, продаёт старое за 50%, меняет слоты.
## Возвращает {ok, item, tier, slot, cost, refund, gold_after, upgraded, prev_tier, sold_count}.
static func apply_gear_purchase(slots: Dictionary, personal_gold: int, cand: Dictionary, price_mult: float = 1.0) -> Dictionary:
	if str(cand.get("kind", "")) != "gear":
		return {"ok": false}
	var gid: String = str(cand.get("id", ""))
	var def: Dictionary = _def(gid)
	if def.is_empty():
		return {"ok": false}
	var g_tier: int = int(cand.get("tier", 0))
	if g_tier < TIER_MIN or g_tier > TIER_MAX:
		return {"ok": false}
	var g_cost: int = int(cand.get("cost", 0))
	if g_cost <= 0 or personal_gold < g_cost:
		return {"ok": false}
	var req: Array = Shop.item_slots(gid)
	if req.is_empty():
		return {"ok": false}
	var refund: int = 0
	var sold_count: int = 0
	var prev_tier: int = 0
	var first_slot: String = str(req[0])
	if _is_two_handed(gid):
		# Двуручный предмет (лук) занимает все свои слоты: старый такой же — апгрейд,
		# всё прочее в этих слотах продаётся за 50%.
		for sl_v: Variant in req:
			var sl: String = str(sl_v)
			var old_it: Dictionary = slot_item(slots, sl)
			if old_it.is_empty():
				continue
			if str(old_it.get("id", "")) == gid:
				prev_tier = maxi(prev_tier, int(old_it.get("tier", 0)))
				slots.erase(sl)
			else:
				var sres: Dictionary = sell_slot(slots, sl, price_mult)
				if bool(sres.get("sold", false)):
					refund += int(sres.get("refund", 0))
					sold_count += 1
		for sl_v: Variant in req:
			slots[str(sl_v)] = {"id": gid, "tier": g_tier}
	else:
		if req.size() != 1 or not SLOTS.has(first_slot):
			return {"ok": false}
		var old2: Dictionary = slot_item(slots, first_slot)
		if not old2.is_empty() and str(old2.get("id", "")) == gid:
			prev_tier = int(old2.get("tier", 0))
		elif not old2.is_empty():
			var sres2: Dictionary = sell_slot(slots, first_slot, price_mult)
			if bool(sres2.get("sold", false)):
				refund += int(sres2.get("refund", 0))
				sold_count += 1
		slots[first_slot] = {"id": gid, "tier": g_tier}
	return {"ok": true, "kind": "gear", "item": gid, "tier": g_tier, "slot": first_slot, "cost": g_cost, "refund": refund, "gold_after": personal_gold - g_cost + refund, "upgraded": prev_tier > 0, "prev_tier": prev_tier, "sold_count": sold_count}


# --- Зелья -----------------------------------------------------------------

static func potion_index(potion_slots: Array, kind: String) -> int:
	for i in range(potion_slots.size()):
		var p: Variant = potion_slots[i]
		if p is Dictionary and str((p as Dictionary).get("kind", "")) == kind:
			return i
	return -1


static func potion_count(potion_slots: Array, kind: String) -> int:
	var idx: int = potion_index(potion_slots, kind)
	if idx < 0:
		return 0
	return int((potion_slots[idx] as Dictionary).get("count", 0))


static func potion_tier(potion_slots: Array, kind: String) -> int:
	var idx: int = potion_index(potion_slots, kind)
	if idx < 0:
		return 0
	var p: Dictionary = potion_slots[idx]
	if int(p.get("count", 0)) <= 0:
		return 0
	return clampi(int(p.get("tier", 1)), TIER_MIN, TIER_MAX)


static func potion_total(potion_slots: Array) -> int:
	var n: int = 0
	for p_v: Variant in potion_slots:
		if p_v is Dictionary:
			n += int((p_v as Dictionary).get("count", 0))
	return n


## Стоимость покупки одной дозы `tier` для вида `kind` с учётом апгрейда всего стака.
## Возвращает 0, если покупка невозможна (неизвестный вид/тир, полный стак, понижение тира).
static func potion_purchase_cost(potion_slots: Array, kind: String, tier: int, price_mult: float = 1.0) -> int:
	if Shop.potion_def(kind).is_empty() or tier < TIER_MIN or tier > TIER_MAX:
		return 0
	var idx: int = potion_index(potion_slots, kind)
	if idx < 0:
		return Shop.potion_price(kind, tier, price_mult)
	var stack: Dictionary = potion_slots[idx]
	var count: int = int(stack.get("count", 0))
	if count <= 0 or count >= Shop.POTION_STACK_MAX:
		return 0
	var cur_tier: int = clampi(int(stack.get("tier", 1)), TIER_MIN, TIER_MAX)
	if tier < cur_tier:
		return 0
	var full: int = Shop.potion_price(kind, tier, price_mult)
	if tier == cur_tier:
		return full
	var cur_price: int = Shop.potion_price(kind, cur_tier, price_mult)
	return maxi(1, (full - cur_price) * count + full)


## Использование одной дозы: списывает 1 из стака (освобождает слот при нуле).
static func use_potion(potion_slots: Array, kind: String) -> Dictionary:
	var idx: int = potion_index(potion_slots, kind)
	if idx < 0:
		return {"ok": false}
	var entry: Dictionary = potion_slots[idx]
	var tier: int = clampi(int(entry.get("tier", 1)), TIER_MIN, TIER_MAX)
	if int(entry.get("count", 0)) <= 0:
		return {"ok": false}
	var val: float = Shop.potion_value(kind, tier)
	entry["count"] = int(entry.get("count", 0)) - 1
	if int(entry["count"]) <= 0:
		potion_slots.remove_at(idx)
	return {"ok": true, "kind": kind, "tier": tier, "value": val, "duration": Shop.potion_duration(kind, tier), "cooldown": Shop.potion_cooldown(kind, tier)}
