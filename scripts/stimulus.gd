extends Node2D

class_name Stimulus
const RunMetrics = preload("res://scripts/run_metrics.gd")

# WHIP (id=3) сохранён для совместимости ввода/сейвов, но сейчас это «Флаг сбора» (collection flag).
enum StimulusType { GOLD, FOOD, DRUM, WHIP, FLAG, BOUNTY, STONE, EXPLORE, VILLAGE_RAID }

const ART_GOLD_PILE := preload("res://assets/textures/items/gold_pile.png")
const ART_GOLD_COIN := preload("res://assets/textures/items/gold_coin.png")
const ART_DRUM := preload("res://assets/textures/items/drum.png")
const ART_MEAT := preload("res://assets/textures/items/meat.png")
const ART_RATION := preload("res://assets/textures/items/ration.png")
const ART_WILD_HERB := preload("res://assets/textures/items/wild_herb.png")
const ART_WILD_MUSHROOM := preload("res://assets/textures/items/wild_mushroom.png")
const ART_STONE := preload("res://assets/textures/items/stone.png")
const ART_BOUNTY := preload("res://assets/textures/items/bounty.png")
const ART_BOUNTY_LAIR := preload("res://assets/textures/items/bounty_lair.png")
const ART_EXPLORE_FLAG := preload("res://assets/textures/items/explore_flag.png")
const ART_VILLAGE_RAID := preload("res://assets/textures/items/village_raid.png")

@export var stimulus_type: StimulusType = StimulusType.GOLD
@export var amount: int = 5
@export var power: float = 1.0
@export var radius: float = 180.0

var _t: float = 0.0
var lifetime: float = -1.0 # -1 = infinite
var taken: bool = false
var reward_gold: int = 0
var reward_exp: int = 0
var paid_gold: int = 0 # фактически уплачено казной за установку и усиления (для возврата при отмене)
var is_lure: bool = false # приманка игрока (G): не даёт казне золота и опыта при подборе
var target_enemy: Node = null
var target_lair: int = -1
var target_village: int = -1
var is_loot: bool = false
# M1: мясо переиспользует FOOD, но хранит вид, питательность и источник.
var food_kind: String = "" # "meat" | "ration" | "wild" | ""
var portion: String = "" # "small" | "medium" | "large" | ""
var nutrition: float = 0.0 # базовая сытость до аппетита уровня (0 => 70)
var source_type: String = ""
var world: Node = null

func _ready() -> void:
	# Для постоянных ресурсов кадр нужен только анимации. У золота
	# возраст влияет на падальщиков, а у меток обновляется цель.
	if RunMetrics.data_only and lifetime < 0.0:
		if stimulus_type == StimulusType.STONE or (stimulus_type == StimulusType.FOOD and food_kind == "wild"):
			set_process(false)

func take() -> bool:
	if taken:
		return false
	taken = true
	visible = false
	queue_free()
	return true

func _process(delta: float) -> void:
	if taken:
		return
	if world != null and world.has_method("is_sim_active") and not world.is_sim_active():
		return
	_t += delta
	if lifetime > 0:
		lifetime -= delta
		if lifetime <= 0:
			taken = true
			if world != null and world.has_method("on_stimulus_expired"):
				world.on_stimulus_expired(self)
			queue_free()
			return
	# Attached attack bounty follows target
	if stimulus_type == StimulusType.BOUNTY:
		if target_lair >= 0:
			var found: Node = null
			if world != null and world.has_method("get_lairs"):
				for l: Variant in world.get_lairs():
					if is_instance_valid(l) and int(l.lair_id) == target_lair and bool(l.alive):
						found = l
						break
			if found != null:
				global_position = found.global_position + Vector2(0, -28)
			else:
				# Логово разрушено/удалено: осиротевший баунти снимается с возвратом уплаченного.
				if world != null and world.has_method("_cancel_reward_marker"):
					world._cancel_reward_marker(self)
				else:
					take()
				return
		elif target_enemy != null:
			if is_instance_valid(target_enemy) and (not ("alive" in target_enemy) or bool(target_enemy.alive)):
				global_position = target_enemy.global_position + Vector2(0, -18)
			else:
				# Цель мертва/невалидна и не была снята обработчиком награды — снять маркер с возвратом уплаченного.
				target_enemy = null
				if world != null and world.has_method("_cancel_reward_marker"):
					world._cancel_reward_marker(self)
				else:
					take()
				return
	elif stimulus_type == StimulusType.VILLAGE_RAID:
		if target_village >= 0 and world != null and world.has_method("get_villages"):
			var found_v: Node = null
			for v: Variant in world.get_villages():
				if is_instance_valid(v) and int(v.village_id) == target_village:
					found_v = v
					break
			if found_v == null or (found_v.has_method("has_loot") and not found_v.has_loot()):
				take()
				return
			global_position = found_v.global_position + Vector2(0, -42)
	# Анимируем/перерисовываем только стимулы в кадре (или при отсутствии камеры, напр. в тестах).
	# 70+ далёких стимулов раньше перестраивали draw-команды каждый кадр и съедали ~3 мс.
	if not RunMetrics.data_only and _is_near_camera():
		queue_redraw()

func _is_near_camera() -> bool:
	var w: Variant = world
	if w == null:
		w = get_parent()
	if w == null or not ("camera" in w):
		return true
	var cam: Variant = w.camera
	if cam == null or not is_instance_valid(cam) or not (cam is Node2D):
		return true
	var cam_pos: Vector2 = (cam as Node2D).global_position
	var zoom: Vector2 = (cam as Camera2D).zoom if cam is Camera2D else Vector2.ONE
	var half: Vector2 = get_viewport_rect().size * 0.5 / Vector2(maxf(zoom.x, 0.01), maxf(zoom.y, 0.01)) + Vector2(120.0, 120.0)
	return absf(global_position.x - cam_pos.x) <= half.x and absf(global_position.y - cam_pos.y) <= half.y

func _art_tex() -> Texture2D:
	match stimulus_type:
		StimulusType.GOLD:
			return ART_GOLD_COIN if is_lure else ART_GOLD_PILE
		StimulusType.FOOD:
			if food_kind == "meat":
				return ART_MEAT
			if food_kind == "wild":
				if source_type == "herb" or name.begins_with("ResHerb"):
					return ART_WILD_HERB
				return ART_WILD_MUSHROOM
			return ART_RATION
		StimulusType.DRUM:
			return ART_DRUM
		StimulusType.STONE:
			return ART_STONE
		StimulusType.BOUNTY:
			return ART_BOUNTY_LAIR if target_lair >= 0 else ART_BOUNTY
		StimulusType.EXPLORE:
			return ART_EXPLORE_FLAG
		StimulusType.VILLAGE_RAID:
			return ART_VILLAGE_RAID
		_:
			return null

func _draw_art(tex: Texture2D) -> void:
	var bob: float = sin(_t * 2.8) * 1.5
	var sz: float = 34.0
	match stimulus_type:
		StimulusType.FOOD:
			sz = 30.0 if food_kind == "meat" else 28.0
		StimulusType.GOLD:
			sz = 30.0 if is_lure else 38.0
		StimulusType.DRUM:
			sz = 36.0
		StimulusType.STONE:
			sz = 28.0
		StimulusType.BOUNTY:
			sz = 38.0
		StimulusType.EXPLORE:
			sz = 38.0
		StimulusType.VILLAGE_RAID:
			sz = 38.0
	draw_texture_rect(tex, Rect2(Vector2(-sz * 0.5, -sz * 0.55 + bob), Vector2(sz, sz)), false)
	var f: Font = ThemeDB.fallback_font
	if f == null:
		return
	if stimulus_type == StimulusType.BOUNTY and reward_gold > 0:
		_draw_reward_text(f, str(reward_gold), Color(1.0, 0.95, 0.5), -sz * 0.55 - 6.0 + bob)
	elif stimulus_type == StimulusType.EXPLORE and reward_gold > 0:
		_draw_reward_text(f, str(reward_gold), Color(0.7, 0.9, 1.0), -sz * 0.55 - 6.0 + bob)

func _draw_reward_text(f: Font, txt: String, col: Color, y: float) -> void:
	draw_string_outline(f, Vector2(-16, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 32, 10, 3, Color(0.08, 0.06, 0.04, 0.9))
	draw_string(f, Vector2(-16, y), txt, HORIZONTAL_ALIGNMENT_CENTER, 32, 10, col)

func _draw() -> void:
	if RunMetrics.data_only:
		return
	var art_tex: Texture2D = _art_tex()
	if art_tex != null:
		_draw_art(art_tex)
		return
	match stimulus_type:
		StimulusType.GOLD:
			var bob := sin(_t * 3.0) * 2.0
			draw_circle(Vector2(0, bob), 7, Color(0.95, 0.8, 0.2))
			draw_arc(Vector2(0, bob), 7, 0, TAU, 16, Color(0.7, 0.5, 0.05), 2.0)
			draw_circle(Vector2(-2, -2 + bob), 2, Color(1.0, 0.95, 0.6, 0.8))
		StimulusType.FOOD:
			var bob := sin(_t * 2.5) * 1.5
			# meat/food: мясо краснее, рацион — более коричневый
			if food_kind == "meat":
				draw_circle(Vector2(0, bob), 7.5, Color(0.78, 0.24, 0.22))
				draw_circle(Vector2(4, -1 + bob), 4, Color(0.58, 0.16, 0.15))
				draw_circle(Vector2(-2, -3 + bob), 2, Color(0.95, 0.72, 0.66, 0.6))
			else:
				draw_circle(Vector2(0, bob), 7, Color(0.7, 0.35, 0.25))
				draw_circle(Vector2(4, -1 + bob), 4, Color(0.55, 0.25, 0.18))
				draw_circle(Vector2(-2, -3 + bob), 2, Color(0.9, 0.75, 0.6, 0.6))
			# bone
			draw_line(Vector2(-8, 4 + bob), Vector2(8, -4 + bob), Color(0.9, 0.85, 0.75), 2.0)
		StimulusType.DRUM:
			var pulse := 1.0 + sin(_t * 6.0) * 0.08
			draw_circle(Vector2(0, 0), 10 * pulse, Color(0.55, 0.35, 0.2))
			draw_arc(Vector2(0, 0), 10 * pulse, 0, TAU, 18, Color(0.35, 0.2, 0.1), 2.0)
			draw_line(Vector2(-6, -6), Vector2(6, 6), Color(0.8, 0.7, 0.5), 1.5)
			draw_line(Vector2(6, -6), Vector2(-6, 6), Color(0.8, 0.7, 0.5), 1.5)
			# sound waves
			draw_arc(Vector2(0, 0), 16 + sin(_t * 6.0) * 2.0, -0.8, 0.8, 8, Color(1, 0.9, 0.5, 0.5), 1.5)
			draw_arc(Vector2(0, 0), 16 + sin(_t * 6.0) * 2.0, PI - 0.8, PI + 0.8, 8, Color(1, 0.9, 0.5, 0.5), 1.5)
		StimulusType.WHIP:
			# «Флаг сбора» (внутренний id WHIP=3): янтарное знамя и спокойное кольцо сбора, без мотива страха.
			var wave := sin(_t * 4.0) * 2.0
			var pulse := 0.5 + 0.5 * sin(_t * 3.0)
			draw_circle(Vector2(0, 6), 34.0 + pulse * 3.0, Color(1.0, 0.78, 0.25, 0.08))
			draw_arc(Vector2(0, 6), 34.0 + pulse * 3.0, 0, TAU, 32, Color(1.0, 0.78, 0.25, 0.42), 1.5)
			draw_circle(Vector2(0, 11), 4.5, Color(0.45, 0.34, 0.2, 0.85))
			# древко
			draw_line(Vector2(0, 11), Vector2(0, -28), Color(0.78, 0.68, 0.5), 2.2)
			draw_circle(Vector2(0, -28), 2.2, Color(1.0, 0.88, 0.45))
			# развевающееся полотнище
			var pts := PackedVector2Array([
				Vector2(1, -26), Vector2(15, -24 + wave * 0.5), Vector2(23, -20 + wave),
				Vector2(14, -15 + wave * 0.4), Vector2(1, -14),
			])
			draw_colored_polygon(pts, Color(0.96, 0.73, 0.2, 0.96))
			pts.append(pts[0])
			draw_polyline(pts, Color(0.42, 0.27, 0.08, 0.95), 1.3)
			draw_circle(Vector2(9, -20 + wave * 0.4), 2.5, Color(1.0, 0.95, 0.75, 0.95))
		StimulusType.FLAG:
			draw_line(Vector2(0, 10), Vector2(0, -22), Color(0.7, 0.6, 0.45), 2.0)
			var pts := PackedVector2Array([Vector2(0, -22), Vector2(18, -16), Vector2(0, -10)])
			draw_colored_polygon(pts, Color(0.2, 0.85, 0.3, 0.9))
			draw_polyline(pts, Color(0.1, 0.4, 0.15), 1.5)
			draw_circle(Vector2(0, 10), 4, Color(0.5, 0.4, 0.3, 0.7))
		StimulusType.BOUNTY:
			# attack reward marker
			draw_circle(Vector2(0, 0), 10, Color(0.95, 0.75, 0.15))
			draw_arc(Vector2(0, 0), 10, 0, TAU, 18, Color(0.7, 0.45, 0.05), 2.0)
			draw_line(Vector2(-4, -4), Vector2(4, 4), Color(0.7, 0.1, 0.1), 2.0)
			draw_line(Vector2(4, -4), Vector2(-4, 4), Color(0.7, 0.1, 0.1), 2.0)
			if target_lair >= 0:
				draw_arc(Vector2(0, 0), 14, 0, TAU, 20, Color(1.0, 0.4, 0.2, 0.8), 2.0)
			if reward_gold > 0:
				var f := ThemeDB.fallback_font
				if f != null:
					draw_string(f, Vector2(-6, -14), str(reward_gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(1,0.95,0.5))
		StimulusType.EXPLORE:
			# exploration flag reward
			draw_line(Vector2(0, 10), Vector2(0, -20), Color(0.75, 0.7, 0.55), 2.0)
			var pts := PackedVector2Array([Vector2(0, -20), Vector2(16, -14), Vector2(0, -8)])
			draw_colored_polygon(pts, Color(0.2, 0.6, 1.0, 0.9))
			draw_polyline(pts, Color(0.1, 0.25, 0.5), 1.5)
			draw_circle(Vector2(0, 10), 4, Color(0.5, 0.4, 0.3, 0.7))
			if reward_gold > 0:
				var f2 := ThemeDB.fallback_font
				if f2 != null:
					draw_string(f2, Vector2(-6, -24), str(reward_gold), HORIZONTAL_ALIGNMENT_LEFT, -1, 10, Color(0.7,0.9,1.0))
		StimulusType.STONE:
			draw_circle(Vector2(0, 1), 5, Color(0.55, 0.55, 0.58))
			draw_circle(Vector2(-3, 0), 3, Color(0.6, 0.6, 0.62))
			draw_circle(Vector2(3, 2), 2.5, Color(0.45, 0.45, 0.48))
			draw_circle(Vector2(-1, -2), 1.5, Color(0.75, 0.75, 0.78, 0.7))
		StimulusType.VILLAGE_RAID:
			# Метка «награда за грабёж»: красный мешок с монетой.
			draw_circle(Vector2(0, 0), 11, Color(0.35, 0.12, 0.10, 0.9))
			draw_arc(Vector2(0, 0), 11, 0, TAU, 20, Color(1.0, 0.72, 0.2), 2.0)
			draw_circle(Vector2(0, 1), 6.5, Color(0.86, 0.68, 0.28))
			draw_arc(Vector2(0, 1), 6.5, 0, TAU, 16, Color(0.38, 0.24, 0.08), 1.5)
			draw_line(Vector2(-4, -6), Vector2(4, -6), Color(0.36, 0.22, 0.1), 2.0)
			draw_line(Vector2(-3, -2), Vector2(3, 4), Color(0.45, 0.16, 0.12), 1.6)
			draw_line(Vector2(3, -2), Vector2(-3, 4), Color(0.45, 0.16, 0.12), 1.6)
