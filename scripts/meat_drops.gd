extends RefCounted
## Мясные дропы и аппетит по уровню (варианты M1 + A).
## Чистые правила без зависимостей от сцены: таблица источников, шанс, порча, аппетит.

const APPETITE_PER_LEVEL := 0.10
const APPETITE_MAX_LEVEL_STEPS := 12
const APPETITE_MAX_MULT := 2.2
const MEAT_LIFETIME := 90.0
const LAIR_BOUND_MEAT_MULT := 0.6
const FOOD_DEFAULT_NUTRITION := 70.0
const FOOD_UPGRADE_MULT := 1.4

# Кто даёт мясо. Пауки, крысы лагеря и гоблины отсутствуют в таблице намеренно.
const SOURCE_TABLE := {
	"rat": {"chance": 0.30, "nutrition": 12.0, "portion": "small"},
	"wild_boar": {"chance": 0.85, "nutrition": 35.0, "portion": "large"},
	"brute": {"chance": 0.65, "nutrition": 35.0, "portion": "large"},
	"archer": {"chance": 0.50, "nutrition": 25.0, "portion": "medium"},
	"road_raider": {"chance": 0.55, "nutrition": 25.0, "portion": "medium"},
	"peasant": {"chance": 0.45, "nutrition": 24.0, "portion": "medium"},
	"elder": {"chance": 0.45, "nutrition": 24.0, "portion": "medium"},
	"soldier_melee": {"chance": 0.55, "nutrition": 28.0, "portion": "medium"},
	"crossbowman": {"chance": 0.55, "nutrition": 28.0, "portion": "medium"},
	"standard": {"chance": 0.55, "nutrition": 28.0, "portion": "medium"},
	"captain": {"chance": 0.75, "nutrition": 40.0, "portion": "large"},
}

# Enemy.EnemyType: RAT=0, ARCHER=1, BRUTE=2, WILD_BOAR=3, FOREST_SPIDER=4, ROAD_RAIDER=5.
# Паук (4) намеренно без мяса; крысы стоянки отсекаются в main.on_enemy_died до дропа.
const ENEMY_SOURCE_BY_TYPE := {
	0: "rat",
	1: "archer",
	2: "brute",
	3: "wild_boar",
	4: "",
	5: "road_raider",
}

static func source_config(source_key: String) -> Dictionary:
	return SOURCE_TABLE.get(source_key, {})

static func enemy_source_key(enemy_type: int) -> String:
	return str(ENEMY_SOURCE_BY_TYPE.get(enemy_type, ""))

static func villager_source_key(role: String) -> String:
	return "elder" if role == "elder" else "peasant"

static func soldier_source_key(role_key: String) -> String:
	match role_key:
		"captain": return "captain"
		"crossbowman": return "crossbowman"
		"standard": return "standard"
		_: return "soldier_melee"

static func get_config() -> Dictionary:
	return {
		"mode": "M1+A",
		"appetite_per_level": APPETITE_PER_LEVEL,
		"appetite_max_level_steps": APPETITE_MAX_LEVEL_STEPS,
		"appetite_max_mult": APPETITE_MAX_MULT,
		"meat_lifetime": MEAT_LIFETIME,
		"lair_bound_mult": LAIR_BOUND_MEAT_MULT,
		"food_default_nutrition": FOOD_DEFAULT_NUTRITION,
		"food_upgrade_mult": FOOD_UPGRADE_MULT,
		"sources": SOURCE_TABLE.duplicate(true),
	}

static func drop_chance(source_key: String, lair_bound: bool = false) -> float:
	var cfg: Dictionary = source_config(source_key)
	if cfg.is_empty():
		return 0.0
	var chance: float = float(cfg.get("chance", 0.0))
	if lair_bound:
		chance *= LAIR_BOUND_MEAT_MULT
	return clampf(chance, 0.0, 1.0)

static func roll_drop(source_key: String, rng: RandomNumberGenerator, lair_bound: bool = false) -> Dictionary:
	var cfg: Dictionary = source_config(source_key)
	var chance: float = drop_chance(source_key, lair_bound)
	var roll: float = rng.randf() if rng != null else 1.0
	var dropped: bool = chance > 0.0 and roll < chance
	return {
		"dropped": dropped,
		"chance": chance,
		"roll": roll,
		"nutrition": float(cfg.get("nutrition", 0.0)),
		"portion": str(cfg.get("portion", "")),
		"source": source_key,
		"lair_bound": lair_bound,
	}

static func appetite_mult(level: int) -> float:
	var steps: int = clampi(level - 1, 0, APPETITE_MAX_LEVEL_STEPS)
	return 1.0 + APPETITE_PER_LEVEL * float(steps)

static func food_base_nutrition(food_node: Variant) -> float:
	if food_node != null:
		var n: float = 0.0
		if "nutrition" in food_node:
			n = float(food_node.nutrition)
		if n > 0.0:
			return n
	return FOOD_DEFAULT_NUTRITION

static func food_gain(base_nutrition: float, level: int, upgrade_mult: float = 1.0) -> float:
	return maxf(0.0, base_nutrition * maxf(0.0, upgrade_mult) / appetite_mult(level))
