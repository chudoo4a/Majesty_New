extends RefCounted
## П.4: настраиваемые пресеты характеров гоблинов (normal / brave / greedy / coward).
## Пресеты задают веса драйвов/действий и имена кривых отклика из goblin_curves.gd.
## Значения по умолчанию совпадают с текущей логикой (бит-в-бит), тюнинг — через таблицу.

const DEFAULT_PERSONALITY := "normal"
const PRESET_NAMES := ["normal", "brave", "greedy", "coward"]

const PRESETS := {
	"normal": {
		"greed_base": 0.3,
		"loyalty_mult": 1.0,
		"flee_hp_delta": 0.0,
		"flee_morale_delta": 0.0,
		"carry_weight": 1.0,
		"raid_weight": 1.0,
		"loot_weight": 1.0,
		"bravado_weight": 1.0,
		"curves": {"fear": "exp_decay", "hunger": "inverse", "greed": "threshold", "work": "threshold"},
	},
	"brave": {
		"greed_base": 0.2,
		"loyalty_mult": 1.0,
		"flee_hp_delta": -0.08,
		"flee_morale_delta": -0.08,
		"carry_weight": 1.0,
		"raid_weight": 1.05,
		"loot_weight": 1.0,
		"bravado_weight": 1.15,
		"curves": {"fear": "quadratic", "hunger": "inverse", "greed": "threshold", "work": "threshold"},
	},
	"greedy": {
		"greed_base": 0.7,
		"loyalty_mult": 1.0,
		"flee_hp_delta": 0.0,
		"flee_morale_delta": 0.0,
		"carry_weight": 0.9,
		"raid_weight": 1.15,
		"loot_weight": 1.2,
		"bravado_weight": 1.0,
		"curves": {"fear": "exp_decay", "hunger": "inverse", "greed": "linear", "work": "threshold"},
	},
	"coward": {
		"greed_base": 0.3,
		"loyalty_mult": 0.8,
		"flee_hp_delta": 0.05,
		"flee_morale_delta": 0.10,
		"carry_weight": 1.1,
		"raid_weight": 0.7,
		"loot_weight": 0.8,
		"bravado_weight": 0.8,
		"curves": {"fear": "exp_decay", "hunger": "threshold", "greed": "threshold", "work": "threshold"},
	},
}

static func normalize(personality: String) -> String:
	return personality if PRESETS.has(personality) else DEFAULT_PERSONALITY

static func for_personality(personality: String) -> Dictionary:
	return PRESETS[normalize(personality)]

static func get_value(personality: String, key: String, default_value: Variant = 0.0) -> Variant:
	var p: Dictionary = for_personality(personality)
	return p.get(key, default_value)
