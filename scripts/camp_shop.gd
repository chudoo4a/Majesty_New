extends RefCounted
## Данные лавки и кузни на стоянке: зелья временного действия (стаки), снаряжение по слотам
## (правая рука / левая рука / броня), патенты короля.
## Цены зелий/снаряжения — в личных деньгах гоблина; патенты — в казне короля.

const POTION_ORDER := ["rage", "stoneskin", "swift", "vigor"]
const POTION_STACK_MAX := 10
const POTIONS := {
	"rage": {
		"name_ru": "Ярость", "icon": "rage",
		"desc": "+%d%% урона на %d с",
		"dur": [12.0, 15.0, 18.0], "cd": [45.0, 45.0, 45.0],
		"price": [18, 23, 28], "val": [0.20, 0.28, 0.35],
	},
	"stoneskin": {
		"name_ru": "Каменная кожа", "icon": "stoneskin",
		"desc": "−%d%% входящего урона на %d с",
		"dur": [10.0, 12.0, 15.0], "cd": [40.0, 40.0, 40.0],
		"price": [16, 20, 24], "val": [0.20, 0.27, 0.34],
	},
	"swift": {
		"name_ru": "Быстрота", "icon": "swift",
		"desc": "+%d%% скорости на %d с",
		"dur": [12.0, 14.0, 16.0], "cd": [30.0, 30.0, 30.0],
		"price": [14, 18, 22], "val": [0.25, 0.35, 0.45],
	},
	"vigor": {
		"name_ru": "Бодрость", "icon": "vigor",
		"desc": "+%d мотивации сразу",
		"dur": [0.0, 0.0, 0.0], "cd": [60.0, 60.0, 60.0],
		"price": [12, 15, 18], "val": [30.0, 45.0, 60.0],
	},
}
const POTION_GLOBAL_CD := 8.0

# Слоты предметов: right (правая рука), left (левая рука), armor (нательная броня).
# Лук занимает оба слота рук. Меч — правую руку. Щит — левую.
const GEAR_SLOTS := ["right", "left", "armor"]
const SLOT_NAMES_RU := {"right": "Правая рука", "left": "Левая рука", "armor": "Броня"}

const ARMOR_PRICES := [40, 85, 150]
const ARMOR_HP_BONUS := [0.08, 0.12, 0.16]
const ARMOR_TIER3_ARMOR := 1
const SHIELD_HP_BONUS := [0.02, 0.03, 0.04]

# id предмета -> слот(ы), классы (индексы Goblin.GoblinType: 0 PEON, 1 CARRIER, 2 WARRIOR,
# 3 GATHERER, 4 ARCHER, 5 DRUMMER), цены T1–T3, бонусы T1–T3.
const ITEMS := {
	"sword": {
		"name_ru": "Меч", "slots": ["right"], "classes": [0, 2],
		"prices": [45, 95, 170], "bonus": [0.06, 0.09, 0.12],
		"names": ["Короткий меч", "Стальной меч", "Королевский клинок"],
		"bonus_text": "+%d%% урона в ближнем бою", "bonus_kind": "melee_dmg",
	},
	"shield": {
		"name_ru": "Щит", "slots": ["left"], "classes": [0, 2],
		"prices": [35, 70, 120], "bonus": [0.02, 0.03, 0.04],
		"names": ["Деревянный щит", "Окованный щит", "Королевский щит"],
		"bonus_text": "+%d%% max HP", "bonus_kind": "hp",
	},
	"bow": {
		"name_ru": "Лук", "slots": ["right", "left"], "classes": [4],
		"prices": [55, 110, 190], "bonus": [0.05, 0.08, 0.12],
		"range_bonus": [10.0, 20.0, 30.0],
		"names": ["Короткий лук", "Длинный лук", "Королевский лук"],
		"bonus_text": "+%d%% урона, +%d px дальности", "bonus_kind": "ranged_dmg",
	},
	"sling": {
		"name_ru": "Праща", "slots": ["right"], "classes": [0],
		"prices": [45, 95, 170], "bonus": [0.08, 0.12, 0.16],
		"names": ["Кожаная праща", "Окольцованная праща", "Королевская праща"],
		"bonus_text": "+%d%% урона броском камня", "bonus_kind": "throw_dmg",
	},
	"yoke": {
		"name_ru": "Коромысло", "slots": ["right"], "classes": [1],
		"prices": [45, 95, 170], "bonus": [-0.08, -0.14, -0.20],
		"names": ["Простое коромысло", "Укреплённое коромысло", "Королевское коромысло"],
		"bonus_text": "−%d%% расхода мотивации при переноске", "bonus_kind": "carry_drain",
	},
	"pick": {
		"name_ru": "Кирка и мешок", "slots": ["right"], "classes": [3],
		"prices": [45, 95, 170], "bonus": [0.10, 0.15, 0.20],
		"names": ["Мешок сборщика", "Вместительный мешок", "Королевский мешок"],
		"bonus_text": "+%d%% скорости сбора", "bonus_kind": "gather_speed",
	},
	"drum": {
		"name_ru": "Боевой барабан", "slots": ["right"], "classes": [5],
		"prices": [45, 95, 170], "bonus": [0.08, 0.12, 0.16],
		"names": ["Простой барабан", "Боевой барабан", "Королевский барабан"],
		"bonus_text": "+%d%% радиуса ауры", "bonus_kind": "aura_radius",
	},
	"armor": {
		"name_ru": "Броня", "slots": ["armor"], "classes": [0, 1, 2, 3, 4, 5],
		"prices": [40, 85, 150], "bonus": [0.08, 0.12, 0.16],
		"names": ["Кожаный доспех", "Кольчуга", "Королевские латы"],
		"bonus_text": "+%d%% max HP", "bonus_kind": "armor_hp",
	},
}
const CLASS_DEFAULT_ITEM := {0: "sling", 2: "sword", 4: "bow", 1: "yoke", 3: "pick", 5: "drum"}
const SELL_REFUND_RATIO := 0.5
const ROMAN := ["I", "II", "III"]

const PATENT_TRADE_CHARTER := "trade_charter"
const PATENT_APOTHECARY := "apothecary_patent"
const PATENT_FORGE := "forge_patent"
const PATENT_ROYAL_WARRANT := "royal_warrant"
const PATENT_ORDER := [PATENT_TRADE_CHARTER, PATENT_APOTHECARY, PATENT_FORGE, PATENT_ROYAL_WARRANT]

const SHOP_OPEN_DELAY := 5.0
const FORGE_OPEN_DELAY := 15.0
const SHOP_INTERACT_RADIUS := 70.0
const SERVICE_TIME := 0.8
const SHOPPING_COOLDOWN := 8.0
const SHOP_TAX_RATE := 0.30
const ROYAL_WARRANT_DISCOUNT := 0.15


static func potion_def(kind: String) -> Dictionary:
	return POTIONS.get(kind, {})


static func potion_price(kind: String, tier: int, price_mult: float = 1.0) -> int:
	var d: Dictionary = POTIONS.get(kind, {})
	if d.is_empty():
		return 0
	var base_price: int = int((d["price"] as Array)[clampi(tier - 1, 0, 2)])
	return maxi(1, int(round(float(base_price) * price_mult)))


static func potion_value(kind: String, tier: int) -> float:
	var d: Dictionary = POTIONS.get(kind, {})
	if d.is_empty():
		return 0.0
	return float((d["val"] as Array)[clampi(tier - 1, 0, 2)])


static func potion_duration(kind: String, tier: int) -> float:
	var d: Dictionary = POTIONS.get(kind, {})
	if d.is_empty():
		return 0.0
	return float((d["dur"] as Array)[clampi(tier - 1, 0, 2)])


static func potion_cooldown(kind: String, tier: int) -> float:
	var d: Dictionary = POTIONS.get(kind, {})
	if d.is_empty():
		return 0.0
	return float((d["cd"] as Array)[clampi(tier - 1, 0, 2)])


static func potion_description(kind: String, tier: int) -> String:
	var d: Dictionary = POTIONS.get(kind, {})
	if d.is_empty():
		return ""
	var val: float = potion_value(kind, tier)
	var dur: float = potion_duration(kind, tier)
	if kind == "vigor":
		return str(d["desc"]) % int(round(val))
	return str(d["desc"]) % [int(round(val * 100.0)), int(round(dur))]


static func item_def(id: String) -> Dictionary:
	return ITEMS.get(id, {})


static func item_for_class_default(goblin_type: int) -> String:
	return str(CLASS_DEFAULT_ITEM.get(goblin_type, "sword"))


static func item_allowed(goblin_type: int, id: String) -> bool:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty():
		return false
	return (d["classes"] as Array).has(goblin_type)


static func item_slots(id: String) -> Array:
	var d: Dictionary = ITEMS.get(id, {})
	return (d["slots"] as Array) if not d.is_empty() else []


static func item_price(id: String, tier: int, price_mult: float = 1.0) -> int:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty():
		return 0
	return maxi(1, int(round(float((d["prices"] as Array)[clampi(tier - 1, 0, 2)]) * price_mult)))


static func item_bonus(id: String, tier: int) -> float:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0:
		return 0.0
	return float((d["bonus"] as Array)[clampi(tier - 1, 0, 2)])


static func item_range_bonus(id: String, tier: int) -> float:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0 or not d.has("range_bonus"):
		return 0.0
	return float((d["range_bonus"] as Array)[clampi(tier - 1, 0, 2)])


static func item_short_name(id: String, tier: int) -> String:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0:
		return "—"
	return "%s %s" % [str(d.get("name_ru", id)), str(ROMAN[clampi(tier - 1, 0, 2)])]


static func item_name(id: String, tier: int) -> String:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0:
		return "—"
	var names: Array = d.get("names", [])
	var roman: String = str(ROMAN[clampi(tier - 1, 0, 2)])
	if names.is_empty():
		return "%s %s" % [str(d.get("name_ru", id)), roman]
	return "%s %s" % [str(names[clampi(tier - 1, 0, 2)]), roman]


static func item_bonus_short(id: String, tier: int) -> String:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0:
		return ""
	var kind: String = str(d.get("bonus_kind", ""))
	var pct: int = int(round(absf(item_bonus(id, tier)) * 100.0))
	match kind:
		"melee_dmg": return "+%d%% ближ." % pct
		"ranged_dmg": return "+%d%% дальн." % pct
		"throw_dmg": return "+%d%% бросок" % pct
		"carry_drain": return "−%d%% расход" % pct
		"gather_speed": return "+%d%% сбор" % pct
		"aura_radius": return "+%d%% аура" % pct
		"hp": return "+%d%% HP" % pct
		"armor_hp": return "+%d%% HP" % pct
	return ""


static func potion_short_name(kind: String) -> String:
	match kind:
		"rage": return "Ярость"
		"stoneskin": return "Камен. кожа"
		"swift": return "Быстрота"
		"vigor": return "Бодрость"
	return kind


static func item_bonus_text(id: String, tier: int) -> String:
	var d: Dictionary = ITEMS.get(id, {})
	if d.is_empty() or tier <= 0:
		return ""
	var kind: String = str(d.get("bonus_kind", ""))
	var b: float = item_bonus(id, tier)
	match kind:
		"carry_drain":
			return str(d.get("bonus_text", "")) % int(round(-b * 100.0))
		"ranged_dmg":
			return str(d.get("bonus_text", "")) % [int(round(b * 100.0)), int(round(item_range_bonus(id, tier)))]
		_:
			var txt: String = str(d.get("bonus_text", "")) % int(round(absf(b) * 100.0))
			if id == "armor" and tier >= 3:
				txt += ", +1 броня"
			return txt


# Совместимость со старыми вызовами/тестами.
static func armor_price(tier: int, price_mult: float = 1.0) -> int:
	return item_price("armor", tier, price_mult)


static func armor_hp_bonus(tier: int) -> float:
	if tier <= 0:
		return 0.0
	return float(ARMOR_HP_BONUS[clampi(tier - 1, 0, 2)])


static func armor_name(tier: int) -> String:
	return item_name("armor", tier)


static func armor_bonus_text(tier: int) -> String:
	return item_bonus_text("armor", tier)
