extends RefCounted
## Контекст одного решения гоблина: кэширует враждебные цели, списки мира, стимулы
## и планы атаки/логова, чтобы не пересчитывать их многократно в _decide и PolicyTree.

var active: bool = false
var _hostile: Array = []
var _hostile_ready: bool = false
var _goblins: Array = []
var _goblins_ready: bool = false
var _enemies: Array = []
var _enemies_ready: bool = false
var _lairs: Array = []
var _lairs_ready: bool = false
var _stimuli: Dictionary = {}
var _attack_plans: Dictionary = {}
var _lair_plan: Dictionary = {}
var _lair_plan_ready: bool = false
var attack_plan_builds: int = 0
var hostile_builds: int = 0


func begin() -> void:
	active = true
	_hostile_ready = false
	_goblins_ready = false
	_enemies_ready = false
	_lairs_ready = false
	_hostile = []
	_goblins = []
	_enemies = []
	_lairs = []
	_stimuli.clear()
	_attack_plans.clear()
	_lair_plan = {}
	_lair_plan_ready = false
	attack_plan_builds = 0
	hostile_builds = 0


func end() -> void:
	active = false


func hostile_targets(g: Variant) -> Array:
	if not active:
		return g._hostile_targets()
	if not _hostile_ready:
		_hostile = g._hostile_targets()
		_hostile_ready = true
		hostile_builds += 1
	return _hostile


func goblins(g: Variant) -> Array:
	if not active:
		return g.world.get_goblins() if g.world != null and g.world.has_method("get_goblins") else []
	if not _goblins_ready:
		_goblins = g.world.get_goblins() if g.world != null and g.world.has_method("get_goblins") else []
		_goblins_ready = true
	return _goblins


func enemies(g: Variant) -> Array:
	if not active:
		return g.world.get_enemies() if g.world != null and g.world.has_method("get_enemies") else []
	if not _enemies_ready:
		_enemies = g.world.get_enemies() if g.world != null and g.world.has_method("get_enemies") else []
		_enemies_ready = true
	return _enemies


func lairs(g: Variant) -> Array:
	if not active:
		return g.world.get_lairs() if g.world != null and g.world.has_method("get_lairs") else []
	if not _lairs_ready:
		_lairs = g.world.get_lairs() if g.world != null and g.world.has_method("get_lairs") else []
		_lairs_ready = true
	return _lairs


func stimuli(g: Variant, kind: String) -> Array:
	if not active or g.world == null or not g.world.has_method("get_stimuli"):
		return g.world.get_stimuli(kind) if g.world != null and g.world.has_method("get_stimuli") else []
	if not _stimuli.has(kind):
		_stimuli[kind] = g.world.get_stimuli(kind)
	return _stimuli[kind]


func attack_plan(g: Variant, defend_king: bool, planner: Script) -> Dictionary:
	if not active:
		return planner.best_attack_plan(g, defend_king)
	var key: int = 1 if defend_king else 0
	if not _attack_plans.has(key):
		_attack_plans[key] = planner.best_attack_plan(g, defend_king, self)
		attack_plan_builds += 1
	return _attack_plans[key]


func lair_attack_plan(g: Variant, planner: Script) -> Dictionary:
	if not active:
		return planner.best_lair_attack_plan(g)
	if not _lair_plan_ready:
		_lair_plan = planner.best_lair_attack_plan(g, self)
		_lair_plan_ready = true
	return _lair_plan
