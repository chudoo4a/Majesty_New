extends RefCounted
## Хранилище журналов телеметрии с ограничением размера.
## Хранит решения и мировые события, считает полные счётчики для флагов обрезки.


const DEFAULT_DECISION_MAX := 2000
const DEFAULT_WORLD_EVENT_MAX := 1000
const TRIM_MARGIN := 200

var decision_max: int = DEFAULT_DECISION_MAX
var world_event_max: int = DEFAULT_WORLD_EVENT_MAX
var decisions: Array = []
var events: Array = []
var decisions_total: int = 0
var events_total: int = 0
# Отдельное кольцо решений гоблинов: общий decisions-буфер забивается enemy state_transition,
# поэтому для live-анализа держим goblin-only кольцо (аддитивно, схема JSON не меняется).
var goblin_decisions: Array = []
var goblin_decisions_total: int = 0
var goblin_decision_max: int = DEFAULT_DECISION_MAX

func _init(decision_limit: int = DEFAULT_DECISION_MAX, event_limit: int = DEFAULT_WORLD_EVENT_MAX) -> void:
	decision_max = maxi(1, decision_limit)
	world_event_max = maxi(1, event_limit)
	goblin_decision_max = decision_max

func reset() -> void:
	decisions.clear()
	events.clear()
	decisions_total = 0
	events_total = 0
	goblin_decisions.clear()
	goblin_decisions_total = 0

func add_decision(entry: Dictionary, time_value: float) -> void:
	entry["t"] = time_value
	decisions.append(entry)
	decisions_total += 1
	# Обрезаем пачкой, а не копируем массив на каждую запись (важно для часового прогона).
	if decisions.size() > decision_max + TRIM_MARGIN:
		decisions = decisions.slice(decisions.size() - decision_max, decisions.size())
	if str(entry.get("team", "")) == "goblin":
		goblin_decisions.append(entry)
		goblin_decisions_total += 1
		if goblin_decisions.size() > goblin_decision_max + TRIM_MARGIN:
			goblin_decisions = goblin_decisions.slice(goblin_decisions.size() - goblin_decision_max, goblin_decisions.size())

func add_world_event(event_name: String, meta: Dictionary, time_value: float) -> void:
	events.append({"t": time_value, "event": event_name, "meta": meta})
	events_total += 1
	if events.size() > world_event_max + TRIM_MARGIN:
		events = events.slice(events.size() - world_event_max, events.size())

func decisions_exported() -> int:
	return decisions.size()

func world_events_exported() -> int:
	return events.size()

func decisions_truncated() -> bool:
	return decisions_total > decisions.size()

func world_events_truncated() -> bool:
	return events_total > events.size()

func goblin_decisions_exported() -> int:
	return goblin_decisions.size()

func goblin_decisions_truncated() -> bool:
	return goblin_decisions_total > goblin_decisions.size()

func export_counts() -> Dictionary:
	return {
		"decisions_total": decisions_total,
		"decisions_exported": decisions.size(),
		"decisions_truncated": decisions_truncated(),
		"world_events_total": events_total,
		"world_events_exported": events.size(),
		"world_events_truncated": world_events_truncated(),
		"goblin_decisions_total": goblin_decisions_total,
		"goblin_decisions_exported": goblin_decisions.size(),
		"goblin_decisions_truncated": goblin_decisions_truncated(),
	}
