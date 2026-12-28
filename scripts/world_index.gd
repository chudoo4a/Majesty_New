extends RefCounted
## Кэш живых сущностей мира (WorldIndex): пересобирает списки гоблинов/врагов/логов/деревень
## только при изменении состава или после явной инвалидации, а не filter-аллокацией на каждый запрос.

var _dirty: bool = true
var _goblins: Array = []
var _enemies: Array = []
var _lairs: Array = []
var _villages: Array = []
var _raw_goblins: Array = []
var _raw_enemies: Array = []
var _raw_lairs: Array = []
var _raw_villages: Array = []
var _sizes: PackedInt32Array = PackedInt32Array([-1, -1, -1, -1])
var rebuild_count: int = 0


func invalidate() -> void:
	_dirty = true


func _ensure(raw_goblins: Array, raw_enemies: Array, raw_lairs: Array, raw_villages: Array) -> void:
	var raw_changed: bool = false
	if not is_same(raw_goblins, _raw_goblins) or raw_goblins.size() != _sizes[0]:
		raw_changed = true
	if not is_same(raw_enemies, _raw_enemies) or raw_enemies.size() != _sizes[1]:
		raw_changed = true
	if not is_same(raw_lairs, _raw_lairs) or raw_lairs.size() != _sizes[2]:
		raw_changed = true
	if not is_same(raw_villages, _raw_villages) or raw_villages.size() != _sizes[3]:
		raw_changed = true
	if raw_changed:
		_dirty = true
	if not _dirty:
		return
	_dirty = false
	rebuild_count += 1
	_raw_goblins = raw_goblins
	_raw_enemies = raw_enemies
	_raw_lairs = raw_lairs
	_raw_villages = raw_villages
	_sizes = PackedInt32Array([raw_goblins.size(), raw_enemies.size(), raw_lairs.size(), raw_villages.size()])
	# Новые массивы на каждую пересборку: читатели со ссылкой на прошлый снимок не увидят мутаций.
	_goblins = []
	for g: Variant in raw_goblins:
		if is_instance_valid(g) and (not ("alive" in g) or bool(g.alive)):
			_goblins.append(g)
	_enemies = []
	for e: Variant in raw_enemies:
		if is_instance_valid(e) and (not ("alive" in e) or bool(e.alive)):
			_enemies.append(e)
	_lairs = []
	for l: Variant in raw_lairs:
		if is_instance_valid(l):
			_lairs.append(l)
	_villages = []
	for v: Variant in raw_villages:
		if is_instance_valid(v) and not (v is Node and (v as Node).is_queued_for_deletion()):
			_villages.append(v)


func goblins(raw_goblins: Array, raw_enemies: Array, raw_lairs: Array, raw_villages: Array) -> Array:
	_ensure(raw_goblins, raw_enemies, raw_lairs, raw_villages)
	return _goblins


func enemies(raw_goblins: Array, raw_enemies: Array, raw_lairs: Array, raw_villages: Array) -> Array:
	_ensure(raw_goblins, raw_enemies, raw_lairs, raw_villages)
	return _enemies


func lairs(raw_goblins: Array, raw_enemies: Array, raw_lairs: Array, raw_villages: Array) -> Array:
	_ensure(raw_goblins, raw_enemies, raw_lairs, raw_villages)
	return _lairs


func villages(raw_goblins: Array, raw_enemies: Array, raw_lairs: Array, raw_villages: Array) -> Array:
	_ensure(raw_goblins, raw_enemies, raw_lairs, raw_villages)
	return _villages
