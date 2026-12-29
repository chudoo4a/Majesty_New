extends RefCounted
## Этап 9: фасад «мир для гоблина» — явная публичная поверхность мира
## (main или стабы), доступная `goblin.gd`. Все обращения goblin→world идут
## через этот модуль: здесь зафиксирован контракт и живёт единственная точка
## адаптации duck-typing (`has_method`/`has_prop`). Функции — тонкие
## passthrough: поведение, порядок вызовов и RNG не меняются; охраны на сайтах
## `goblin.gd` сохранены побитово (подтверждено A/B 30/30 и регрессией).
## Модуль без `class_name` (только preload), как и остальные новые модули.

## Проверка возможности мира по методу (прежде на сайтах было
## `world != null and world.has_method(...)` — семантика идентична).
static func world_has_method(world, method: String) -> bool:
	return world != null and world.has_method(method)


## Проверка возможности мира по свойству (прежне `"x" in world`).
static func has_prop(world, prop: String) -> bool:
	return world != null and prop in world


# --- Свойства мира ---

static func camera(world):
	return world.camera


static func king(world):
	return world.king


static func world_pressure_level(world):
	return world.world_pressure_level


static func goblins(world):
	return world.goblins


static func policy_tree_enabled(world):
	return world.policy_tree_enabled


static func expedition(world):
	return world.expedition


static func verbose_logs(world):
	return world.verbose_logs


static func _world_time(world):
	return world._world_time


static func debug_draw(world):
	return world.debug_draw


# --- Журналы и телеметрия ---

static func inc_stat(world, name: String, v: int = 1) -> void:
	world.inc_stat(name, v)


static func add_shop_tax(world, amount: int) -> int:
	return world.add_shop_tax(amount)


static func record_world_event(world, event: String, meta: Dictionary = {}) -> void:
	world.record_world_event(event, meta)


static func record_decision(world, d: Dictionary) -> void:
	world.record_decision(d)


static func log_event(world, msg: String) -> void:
	world.log_event(msg)


static func _show_note(world, msg: String) -> void:
	world._show_note(msg)


# --- Запросы мира ---

static func get_goblins(world):
	return world.get_goblins()


static func get_enemies(world):
	return world.get_enemies()


static func get_villages(world):
	return world.get_villages()


static func get_lairs(world):
	return world.get_lairs()


static func get_stimuli(world, kind: String):
	return world.get_stimuli(kind)


static func get_active_camp(world):
	return world.get_active_camp()


static func get_camp(world):
	return world.get_camp()


static func get_hostile_targets_cached(world):
	return world.get_hostile_targets_cached()


static func find_threat(world, pos: Vector2, radius: float = 320.0, hostile_only: bool = true):
	return world.find_threat(pos, radius, hostile_only)


static func find_threats(world, pos: Vector2, radius: float = 320.0, hostile_only: bool = true):
	return world.find_threats(pos, radius, hostile_only)


static func get_human_combatants(world):
	return world.get_human_combatants()


static func is_sim_active(world):
	return world.is_sim_active()


# --- Экономика/прогрессия гоблина (делегаты мира) ---

static func goblin_shop_price_mult(world):
	return world.goblin_shop_price_mult()


static func add_gold(world, amount: int) -> void:
	world.add_gold(amount)


static func max_potion_slots(world):
	return world.max_potion_slots()


static func potion_tier_unlocked(world, tier: int):
	return world.potion_tier_unlocked(tier)


static func gear_tier_unlocked(world, tier: int):
	return world.gear_tier_unlocked(tier)


static func has_king_upgrade(world, id: String):
	return world.has_king_upgrade(id)


static func get_carry_drain_multiplier(world):
	return world.get_carry_drain_multiplier()


static func get_food_upgrade_multiplier(world):
	return world.get_food_upgrade_multiplier()


static func get_drum_radius_bonus(world):
	return world.get_drum_radius_bonus()


static func get_drum_power_bonus(world):
	return world.get_drum_power_bonus()


# --- События жизни гоблина ---

static func on_food_eaten(world, g: Node, kind: String, base_nutrition: float, gain: float, source_type: String) -> void:
	world.on_food_eaten(g, kind, base_nutrition, gain, source_type)


static func on_goblin_died(world, g: Node, attacker: Node = null) -> void:
	world.on_goblin_died(g, attacker)


static func note_king_defense_incident(world) -> void:
	world.note_king_defense_incident()


# --- Визуал и подсказки ---

static func spawn_float_text(world, pos: Vector2, text: String, color: Color = Color(1, 1, 1)) -> void:
	world.spawn_float_text(pos, text, color)


static func spawn_drum_call(world, pos: Vector2, source: Node = null) -> void:
	world.spawn_drum_call(pos, source)
