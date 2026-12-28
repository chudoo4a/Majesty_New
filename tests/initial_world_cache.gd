extends RefCounted
## Только для бота. В файле нет состояния текущей вылазки или сохранений игрока.
const Journey = preload("res://scripts/journey.gd")
const DIR := "user://bot_worlds/"
const LIMIT := 1024 * 1024
const SOURCES := [
	"res://scripts/map_generator.gd", "res://scripts/map_profile.gd",
	"res://scripts/world/world_generator.gd", "res://scripts/world/village_layout.gd",
	"res://scripts/world/world_state.gd", "res://scripts/world/world_save.gd",
	"res://scripts/world/balance.gd",
	"res://data/balance/world_balance.tres", "res://scripts/campaign_definition.gd",
	"res://scripts/journey.gd",
]

static func key_for(run: Journey) -> String:
	# Размеры и настройки Terrain.new() заданы в map_generator.gd и map_profile.gd.
	var parts := ["v1", Engine.get_version_info().string, run.arc, run.world_seed]
	for path in SOURCES + [run.story.resource_path]:
		var digest := FileAccess.get_sha256(path)
		if digest.is_empty():
			return ""
		parts.append(digest)
	for id in range(1, run.nodes.size()):
		var node := run.nodes[id]
		parts.append([node.map_seed, node.biome, node.title, run.goal(id)])
	return JSON.stringify(parts).sha256_text()

static func prepare(run: Journey, refresh := false) -> void:
	if run.living != null:
		return
	var start := Time.get_ticks_usec()
	var key := key_for(run)
	var path := DIR + str(run.world_seed) + ".bin"
	if not refresh and not key.is_empty():
		run.living = read_world(path, key, run.nodes)
	var hit := run.living != null
	if not hit:
		run.living = generate_world(run)
		if not key.is_empty() and DirAccess.make_dir_recursive_absolute(DIR) == OK:
			write_world(path, key, run.living.snapshot())
	print("[WORLD_CACHE] hit=", hit, " usec=", Time.get_ticks_usec() - start)

# Только независимые карты одного запуска. Рабочие задачи не меняют Journey.
static func generate_world(run: Journey) -> Journey.State:
	var jobs: Array[Callable] = []
	for id in range(1, run.nodes.size()):
		var node := run.nodes[id]
		if node.map_seed == 0:
			return Journey.Generator.campaign(run)
		var crossing := run.goal(id) == Journey.Generator.Goal.CROSSING
		jobs.append(Journey.Generator.generate_region.bind(node.map_seed, node.biome, crossing, node.title))

	# У каждого задания свой слот. Порядок вставки в словарь влияет на ход мира.
	var regions: Array[Journey.State.Region] = []
	regions.resize(jobs.size())
	var build := func(index: int) -> void:
		regions[index] = jobs[index].call()
	var group := WorkerThreadPool.add_group_task(build, jobs.size())
	WorkerThreadPool.wait_for_group_task_completion(group)
	var world := Journey.State.new()
	for i in range(jobs.size()):
		if regions[i] == null:
			return Journey.Generator.campaign(run)
		world.regions[i + 1] = regions[i]
	return world

static func read_world(path: String, key: String, nodes: Array) -> Journey.State:
	if not FileAccess.file_exists(path):
		return null
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null or file.get_length() <= 96 or file.get_length() > LIMIT:
		return null
	if file.get_buffer(64).get_string_from_ascii() != key:
		return null
	var checksum := file.get_buffer(32)
	var payload := file.get_buffer(file.get_length() - 96)
	if checksum != _digest(payload):
		return null
	var data: Variant = bytes_to_var(payload)
	if not Journey.WorldSave.valid(data, nodes) or data.turn != 0 or data.elapsed != 0.0 or not data.trips.is_empty():
		return null
	var result := Journey.State.new()
	result.load_snapshot(data)
	return result

static func _digest(payload: PackedByteArray) -> PackedByteArray:
	var ctx := HashingContext.new()
	ctx.start(HashingContext.HASH_SHA256)
	ctx.update(payload)
	return ctx.finish()

static func write_world(path: String, key: String, snapshot: Dictionary) -> void:
	var tmp := path + ".tmp-%d-%d" % [OS.get_process_id(), OS.get_thread_caller_id()]
	var file := FileAccess.open(tmp, FileAccess.WRITE)
	if file == null:
		return
	var payload := var_to_bytes(snapshot)
	file.store_buffer(key.to_ascii_buffer())
	file.store_buffer(_digest(payload))
	file.store_buffer(payload)
	file.flush()
	var ok := file.get_error() == OK
	file.close()
	if not ok or DirAccess.rename_absolute(tmp, path) != OK:
		DirAccess.remove_absolute(tmp)
