extends CanvasLayer
## HUD и панели интерфейса, вынесенные из main.gd.
## Создаёт узлы UI и читает состояние мира через ссылку main (без изменения логики игры).


const Stimulus = preload("res://scripts/stimulus.gd")
const Goblin = preload("res://scripts/goblin.gd")
const CampaignScript = preload("res://scripts/campaign.gd")
const MeatDropsScript = preload("res://scripts/meat_drops.gd")

var main = null
var info_label: Label = null
var goblin_info_label: Label = null
var status_label: Label = null
var lair_mode_label: Label = null
var revive_panel: PanelContainer = null
var revive_info := Label.new()
var revive_empty := Label.new()
var revive_list: VBoxContainer = null
var upgrades_panel: PanelContainer = null
var upgrades_list: VBoxContainer = null

func setup(main_ref) -> void:
	main = main_ref
	name = "HUD"
	_build_info_panel()
	_build_controls_panel()
	_build_goblin_panel()
	_build_status_panel()
	_build_upgrades_panel()
	_build_revive_panel()

func _build_info_panel() -> void:
	var panel := PanelContainer.new()
	panel.name = "InfoPanel"
	panel.position = Vector2(10, 10)
	panel.scale = Vector2(1.0, 1.0)
	add_child(panel)
	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 5)
	panel.add_child(margin)
	info_label = Label.new()
	info_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	info_label.add_theme_font_size_override("font_size", 10)
	margin.add_child(info_label)

func _build_controls_panel() -> void:
	var controls_panel := PanelContainer.new()
	controls_panel.name = "ControlsPanel"
	controls_panel.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	controls_panel.offset_left = 8
	controls_panel.offset_top = -152
	controls_panel.offset_right = 480
	controls_panel.offset_bottom = -8
	controls_panel.scale = Vector2(1.0, 1.0)
	add_child(controls_panel)
	var cm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		cm.add_theme_constant_override(k, 4)
	controls_panel.add_child(cm)
	var controls_label := Label.new()
	controls_label.add_theme_font_size_override("font_size", 9)
	controls_label.text = "ПКМ цель | H еда B барабан V кнут G приманка-золото T награда E разведка (Ctrl+ЛКМ отмена)\n1-4 наём | 7-9 враги | U прокачка | R новый уровень | Z лазарет | L лидер\n2xЛКМ подгон короля | ЛКМ по награде — отмена/усиление | Esc — привал | F11 — экран/окно"
	if main.mission != null:
		controls_label.text = controls_label.text.replace("R новый уровень", "R повтор вылазки")
	cm.add_child(controls_label)

	var lair_box := VBoxContainer.new()
	lair_box.add_theme_constant_override("separation", 1)
	cm.add_child(lair_box)
	lair_mode_label = Label.new()
	lair_mode_label.add_theme_font_size_override("font_size", 9)
	lair_mode_label.text = "Логова (кнопка + клик по карте):"
	lair_box.add_child(lair_mode_label)
	var lair_row := HBoxContainer.new()
	lair_row.add_theme_constant_override("separation", 3)
	lair_box.add_child(lair_row)
	var b1 := Button.new(); b1.text = "Крысы"; b1.add_theme_font_size_override("font_size", 9); b1.pressed.connect(func(): main._set_poi_spawn_mode("rat_nest")); lair_row.add_child(b1)
	var b2 := Button.new(); b2.text = "Брут"; b2.add_theme_font_size_override("font_size", 9); b2.pressed.connect(func(): main._set_poi_spawn_mode("brute_den")); lair_row.add_child(b2)
	var b3 := Button.new(); b3.text = "Лучники"; b3.add_theme_font_size_override("font_size", 9); b3.pressed.connect(func(): main._set_poi_spawn_mode("bandit_camp")); lair_row.add_child(b3)
	var b4 := Button.new(); b4.text = "Отмена"; b4.add_theme_font_size_override("font_size", 9); b4.pressed.connect(func(): main._set_poi_spawn_mode("")); lair_row.add_child(b4)

func _build_goblin_panel() -> void:
	var gob_panel := PanelContainer.new()
	gob_panel.name = "GoblinInfoPanel"
	gob_panel.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	gob_panel.offset_left = -370
	gob_panel.offset_top = 10
	gob_panel.offset_right = -10
	gob_panel.offset_bottom = 285
	gob_panel.scale = Vector2(1.0, 1.0)
	add_child(gob_panel)
	var gm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		gm.add_theme_constant_override(k, 8)
	gob_panel.add_child(gm)
	goblin_info_label = Label.new()
	goblin_info_label.text = ""
	goblin_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	goblin_info_label.add_theme_font_size_override("font_size", 10)
	gm.add_child(goblin_info_label)
	gob_panel.visible = false

func _build_status_panel() -> void:
	var status_panel := PanelContainer.new()
	status_panel.name = "StatusPanel"
	status_panel.set_anchors_preset(Control.PRESET_CENTER_TOP)
	status_panel.offset_left = -260
	status_panel.offset_top = 12
	status_panel.offset_right = 260
	status_panel.offset_bottom = 90
	status_panel.visible = false
	add_child(status_panel)
	var sm := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		sm.add_theme_constant_override(k, 10)
	status_panel.add_child(sm)
	status_label = Label.new()
	status_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	sm.add_child(status_label)

func _build_upgrades_panel() -> void:
	upgrades_panel = PanelContainer.new()
	upgrades_panel.name = "UpgradesPanel"
	upgrades_panel.set_anchors_preset(Control.PRESET_CENTER)
	upgrades_panel.offset_left = -280
	upgrades_panel.offset_top = -220
	upgrades_panel.offset_right = 280
	upgrades_panel.offset_bottom = 220
	upgrades_panel.visible = false
	add_child(upgrades_panel)

	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 10)
	upgrades_panel.add_child(margin)

	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)

	var title := Label.new()
	title.text = "Прокачка короля (U — закрыть)"
	v.add_child(title)

	upgrades_list = VBoxContainer.new()
	upgrades_list.add_theme_constant_override("separation", 4)
	v.add_child(upgrades_list)

	refresh_upgrades_ui()

func _build_revive_panel() -> void:
	revive_panel = PanelContainer.new()
	revive_panel.name = "RevivePanel"
	revive_panel.set_anchors_preset(Control.PRESET_CENTER)
	revive_panel.offset_left = -310
	revive_panel.offset_top = -230
	revive_panel.offset_right = 310
	revive_panel.offset_bottom = 230
	revive_panel.visible = false
	add_child(revive_panel)
	var margin := MarginContainer.new()
	for k: String in ["margin_left","margin_right","margin_top","margin_bottom"]:
		margin.add_theme_constant_override(k, 10)
	revive_panel.add_child(margin)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	margin.add_child(v)
	var title := Label.new()
	title.text = "Лазарет: оживление павших (Z — закрыть)"
	v.add_child(title)
	var hint := Label.new()
	hint.text = "Цена растёт с уровнем и талантами; возвращаются вещи, личное золото, камни и таланты."
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	v.add_child(hint)
	revive_list = VBoxContainer.new()
	revive_list.add_theme_constant_override("separation", 4)
	v.add_child(revive_list)
	revive_list.add_child(revive_info)
	revive_empty.text = "Пока никто не погиб."
	revive_list.add_child(revive_empty)
	refresh_revive_ui()

func refresh_hud() -> void:
	if main == null or info_label == null or main.king == null or main.map == null:
		return
	var king = main.king
	var map = main.map
	var carriers: int = king.attached_carriers
	var dist := 0.0
	if king.has_target:
		dist = king.global_position.distance_to(king.target_position)
	var gc: Array = main._count_goblins()
	var ec: Array = main._count_enemies()
	var lairs_alive: int = 0
	var bound_total: int = 0
	for l: Variant in main.lairs:
		if not is_instance_valid(l): continue
		if l.alive:
			lairs_alive += 1
			bound_total += int(l.get_bound_count())
	var camp_txt := "нет"
	var camp = main.camp
	if camp != null and is_instance_valid(camp):
		camp_txt = "ур.%d палатки:%d крысы:%d/%d" % [camp.get_level(), camp.tents.size(), camp.get_vermin_count(), int(Camp.CONFIG["max_rats_total"])]
	var avg_mot: float = main._avg_carry_motivation()
	var blocker: String = main._stretcher_blocker_reason(avg_mot)
	var cd_h: int = int(ceil(float(main.stim_cd_left.get(Stimulus.StimulusType.FOOD, 0.0))))
	var cd_b: int = int(ceil(float(main.stim_cd_left.get(Stimulus.StimulusType.DRUM, 0.0))))
	var cd_v: int = int(ceil(float(main.stim_cd_left.get(Stimulus.StimulusType.WHIP, 0.0))))
	var cd_t: int = int(ceil(float(main.stim_cd_left.get(Stimulus.StimulusType.BOUNTY, 0.0))))
	var biome := "meadow"
	var biome_ru := "Луг"
	if map != null and map.has_method("get_biome_at_world"):
		biome = map.get_biome_at_world(king.global_position)
		biome_ru = map.get_biome_name_ru(biome) if map.has_method("get_biome_name_ru") else biome
	var leaders_n: int = 0
	for g: Variant in main.get_goblins():
		if is_instance_valid(g) and ("is_leader" in g) and bool(g.is_leader):
			leaders_n += 1
	info_label.text = "Король гоблинов (прототип)\n" \
		+ "HP короля: %d/%d | Казна: %d | Носильщики: %d/%d (нужно %d)\n" % [king.hp, king.max_hp, main.gold, carriers, king.max_carriers, king.carriers_needed] \
		+ "Средняя мотивация: %d%% | Статус: %s | Давление: %d | Биом: %s\n" % [int(avg_mot), blocker, main.world_pressure_level, biome_ru] \
		+ "Отряд: %d/%d | Павшие: %d | Лидеры: %d/%d | Оживление: Z\n" % [main.get_goblins().size(), main.MAX_GOBLINS, main.fallen_goblins.size(), leaders_n, main.MAX_LEADERS] \
		+ "Гоблины П/В/Л/Б: %d/%d/%d/%d | Враги К/Л/Бр/Каб/Паук/Рейд: %d/%d/%d/%d/%d/%d\n" % [gc[0],gc[1],gc[2],gc[3], ec[0],ec[1],ec[2],ec[3],ec[4],ec[5]] \
		+ "Логова: %d живых | Привязано: %d | Враги (автолимит): %d/%d\n" % [lairs_alive, bound_total, main.get_enemies().size(), main.global_auto_enemy_cap()] \
		+ "Стоянка: %s\n" % camp_txt \
		+ "Злость людей: %d/%d (%s) | Деревни: %d | Каратели: %s | T по деревне — грабёж\n" % [main.human_anger, main.HUMAN_ANGER_MAX, _human_anger_label(), main.get_villages().size(), main._punitive_status_text()] \
		+ "КД: Еда%d Барабан%d Кнут%d Награда%d | Цель: %s  Дист: %d  Seed: %d | Дебаг:%s" % [cd_h, cd_b, cd_v, cd_t, ("есть" if king.has_target else "нет"), int(dist), map.map_seed, ("ВКЛ" if main.debug_draw else "выкл")]
	if main.hud_note != "":
		info_label.text += "\n" + main.hud_note
	if revive_panel != null and revive_panel.visible:
		refresh_revive_ui()

func _human_anger_label() -> String:
	if main == null:
		return ""
	var a: int = main.human_anger
	if a >= main.HUMAN_ANGER_MAX: return "ярость"
	if a >= 70: return "тревога"
	if a >= 40: return "напряжение"
	return "спокойно"

func refresh_upgrades_ui() -> void:
	if main == null or upgrades_list == null:
		return
	for c in upgrades_list.get_children():
		c.queue_free()
	for id in main.king_upgrades_order:
		var up: Dictionary = main.king_upgrades[id]
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 8)
		upgrades_list.add_child(row)

		var owned: bool = main.owned_king_upgrades.has(id)
		var can_buy: bool = main._can_buy_king_upgrade(id)
		var prereq_ok: bool = main._prereqs_ok(id)
		var label := Label.new()
		var status: String = "[КУПЛЕНО]" if owned else ("[%dg]" % int(up["cost"]))
		label.text = "%s %s — %s" % [status, str(up["name"]), str(up["desc"])]
		label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		if not prereq_ok and not owned:
			label.text += " (нужен предыдущий апгрейд)"
		row.add_child(label)

		var btn := Button.new()
		btn.text = "Купить"
		btn.disabled = owned or not can_buy
		btn.pressed.connect(func(): main._buy_king_upgrade(id))
		row.add_child(btn)

func _goblin_type_ru(t: int) -> String:
	match t:
		0: return "Пеон"
		1: return "Носильщик"
		2: return "Воин"
		3: return "Собиратель"
		4: return "Лучник"
		5: return "Барабанщик"
	return "Гоблин"

func refresh_revive_ui() -> void:
	if main == null or revive_list == null:
		return
	var alive_n: int = main.get_goblins().size()
	var live_leaders: int = main._live_leaders_count()
	revive_info.text = "Отряд: %d/%d | Казна: %dg | Лидеры: %d/%d" % [alive_n, main.MAX_GOBLINS, main.gold, live_leaders, main.MAX_LEADERS]
	var count: int = main.fallen_goblins.size()
	revive_empty.visible = count == 0
	# Первые два элемента — сведения об отряде и сообщение о пустом списке.
	while revive_list.get_child_count() > count + 2:
		var removed := revive_list.get_child(-1)
		revive_list.remove_child(removed)
		removed.queue_free()
	for i in range(count):
		if revive_list.get_child_count() == i + 2:
			_add_revive_row(i)
		var row := revive_list.get_child(i + 2)
		var label := row.get_child(0) as Label
		var btn := row.get_child(1) as Button
		var snap: Dictionary = main.fallen_goblins[i]
		var lvl: int = int(snap.get("level", 1))
		var tal_src: Variant = snap.get("talents", [])
		var tal_n: int = (tal_src as Array).size() if tal_src is Array else 0
		var cost: int = main.revive_cost_for(snap)
		var leader_status: String = CampaignScript.revive_leader_status(snap, live_leaders, main.MAX_LEADERS)
		var leader_tag: String = ""
		if leader_status == CampaignScript.LEADER_DEMOTED:
			leader_tag = " ★лидер (оживёт без статуса: лимит лидеров %d/%d)" % [live_leaders, main.MAX_LEADERS]
		elif leader_status == CampaignScript.LEADER_ACTIVE:
			leader_tag = " ★лидер"
		label.text = "%s — %s, ур.%d, талантов: %d, кошелёк: %dg%s | Оживить: %dg" % [
			str(snap.get("name", "?")), _goblin_type_ru(int(snap.get("type", 0))), lvl, tal_n,
			int(snap.get("personal_gold", 0)), leader_tag, cost
		]
		btn.disabled = main.gold < cost or alive_n >= main.MAX_GOBLINS or not main.is_sim_active()

func _add_revive_row(index: int) -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	revive_list.add_child(row)
	var label := Label.new()
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	row.add_child(label)
	var btn := Button.new()
	btn.text = "Оживить"
	btn.pressed.connect(main.revive_goblin.bind(index))
	row.add_child(btn)

func _ru_action(a: String) -> String:
	return {
		"wander":"Бродит","carry":"Идёт к носилкам","carry_attach":"Взялся за носилки","detach":"Бросил носилки",
		"attack":"Атакует","attack_hit":"Удар/выстрел","no_attack":"Не атакует","flee":"Бежит","heal":"Лечится/отходит",
		"eat_food":"Идёт за едой","gold":"Идёт за золотом","stone":"Ищет камни","pickup_gold":"Подобрал золото",
		"explore":"Идёт к флагу разведки","claim_explore":"Забрал награду разведки","rally":"К барабану","drummer":"Поднимает мораль",
		"raid_village":"Идёт грабить деревню","loot":"Грабит деревню","loot_abort":"Бросил грабёж",
		"defend_king":"Защищает короля","attack_lair":"Атакует логово","lair_hit":"Удар по логову","defend_self":"Отбивается от угрозы","attack_rejected":"Атака отклонена","attack_lair_rejected":"Штурм логова отклонён","camp_tent_heal":"Лечится в палатке","path_fail":"Нет пути","stuck":"Застрял","damage_taken":"Получил урон","dead":"Погиб","escort":"Сопровождает короля","seek_ally":"Идёт к союзнику","follow_warrior":"Следует за воином","follow_pack":"Держится стаи"
	}.get(a, a)

func _ru_reason(r: String) -> String:
	return {
		"default":"обычное блуждание","carry_target":"есть цель переноски","at_stretcher":"дошёл до носилок","no_target":"нет цели",
		"no_motivation":"нет мотивации","defend_king":"король под угрозой","attack_plan":"выгодная цель","no_target_ratio":"нет выгодной цели",
		"camp_heal":"рядом палатка стоянки",
		"under_attack":"под атакой — переключился на угрозу",
		"low_hp_or_burst_or_morale":"мало HP / сильный урон / упала мораль",
		"danger":"рядом опасность",
		"attack_rejected":"атака отклонена",
		"attack_lair_rejected":"штурм логова отклонён",
		"too_risky_ratio":"слишком рискованно","out_of_range":"вне радиуса","plan_rejected":"план атаки отклонён",
		"gather_stone":"нужны камни","village_bounty":"метка грабежа деревни","greedy_raid":"жадность: можно пограбить","village_loot_start":"начал грабить","village_loot":"добыча из деревни","villager_interrupt":"жители помешали","target_lost":"цель грабежа потеряна","food_or_motivation":"нужна еда/мотивация","gold_nearby":"видит золото","explore_reward":"видит флаг разведки",
		"reward_taken":"награда получена","gold_taken":"золото подобрано","empty_path":"путь не найден","no_progress":"нет прогресса",
		"melee_hit":"удар в ближнем бою","throw_hit":"бросок камня","hit":"получил удар","killed":"погиб","state_transition":"смена состояния",
		"lair_bounty":"награда за логово","defend_lair":"защита логова","lair_destroyed":"логова разрушено","king_moving":"король движется","archer_seek_shield":"лучнику нужна защита","drum_support":"подбадривает воина","pack_follow":"держится вместе с группой"
	}.get(r, r)

func _ru_stim_name(t: int) -> String:
	match t:
		Stimulus.StimulusType.GOLD: return "Золото"
		Stimulus.StimulusType.FOOD: return "Еда"
		Stimulus.StimulusType.DRUM: return "Барабан"
		Stimulus.StimulusType.WHIP: return "Кнут"
		Stimulus.StimulusType.FLAG: return "Флаг"
		Stimulus.StimulusType.BOUNTY: return "Награда за врага или логово"
		Stimulus.StimulusType.STONE: return "Камни"
		Stimulus.StimulusType.EXPLORE: return "Флаг разведки"
		Stimulus.StimulusType.VILLAGE_RAID: return "Метка грабежа деревни"
		_: return "Стимул"

func update_goblin_info() -> void:
	if main == null or goblin_info_label == null:
		return
	var panel := goblin_info_label.get_parent().get_parent() as CanvasItem
	if main.selected_goblin == null or not is_instance_valid(main.selected_goblin):
		if panel: panel.visible = false
		return
	var g = main.selected_goblin
	var role := "Пеон"
	match g.goblin_type:
		Goblin.GoblinType.PEON: role = "Пеон"
		Goblin.GoblinType.WARRIOR: role = "Воин"
		Goblin.GoblinType.ARCHER: role = "Лучник"
		Goblin.GoblinType.DRUMMER: role = "Барабанщик"
		Goblin.GoblinType.CARRIER: role = "Носильщик"
		Goblin.GoblinType.GATHERER: role = "Собиратель"
	var pg: int = int(g.personal_gold) if "personal_gold" in g else 0
	var pers := str(g.personality) if "personality" in g else "normal"
	var pers_ru: String = str({"brave":"Храбрый","greedy":"Жадный","coward":"Трусливый"}.get(pers, "Обычный"))
	var why := _ru_action(str(g._last_logged_action)) if "_last_logged_action" in g else ""
	var why_reason := _ru_reason(str(g._last_logged_reason)) if "_last_logged_reason" in g else ""
	var why_target := str(g._last_logged_target) if "_last_logged_target" in g else ""
	var why_cands_raw := str(g._last_candidates_summary) if "_last_candidates_summary" in g else ""
	# translate candidate action names for UI
	var why_cands := why_cands_raw
	for k in ["wander","carry","attack","attack_lair","gold","stone","explore","eat_food","rally","drummer"]:
		why_cands = why_cands.replace(k + ":", _ru_action(k) + ":")
	if why_cands.length() > 220: why_cands = why_cands.substr(0, 220) + "..."
	var status_extra := ""
	if "slow_timer" in g and float(g.slow_timer) > 0.0:
		status_extra = "\nСтатус: ЗАМЕДЛЕН (%.1fс)" % float(g.slow_timer)
	var talents_txt: String = str(g._talent_names_ru()) if g.has_method("_talent_names_ru") else "нет"
	if main.policy_tree_enabled and "policy_path" in g and str(g.policy_path) != "":
		status_extra += "\nПолитика: " + str(g.policy_path)
	var eff_armor: int = int(g.armor) + int(g.armor_bonus) if "armor_bonus" in g else int(g.armor)
	var leader_tag: String = " [★ ЛИДЕР]" if ("is_leader" in g and bool(g.is_leader)) else ""
	var dev_txt: String = ""
	if g.has_method("development_summary_ru"):
		dev_txt = "\n" + str(g.development_summary_ru())
	var food_mult: float = 1.0
	if main != null and main.has_method("get_food_upgrade_multiplier"):
		food_mult = float(main.get_food_upgrade_multiplier())
	var g_lvl: int = int(g.level)
	var ration_gain: int = int(round(MeatDropsScript.food_gain(MeatDropsScript.FOOD_DEFAULT_NUTRITION, g_lvl, food_mult)))
	var small_gain: int = int(round(MeatDropsScript.food_gain(float(MeatDropsScript.source_config("rat").get("nutrition", 12.0)), g_lvl, food_mult)))
	var large_gain: int = int(round(MeatDropsScript.food_gain(float(MeatDropsScript.source_config("wild_boar").get("nutrition", 35.0)), g_lvl, food_mult)))
	var appet_txt: String = "Аппетит: ×%.2f  еда +%d  мясо +%d..+%d" % [MeatDropsScript.appetite_mult(g_lvl), ration_gain, small_gain, large_gain]
	var new_text: String = "%s — %s (ур.%d) [%s]%s\nHP: %d/%d  СИЛ:%d ЛОВ:%d БРОН:%d\nОпыт: %d/%d  Урон:%d  Скор:%d\nМотивация:%d  Камни:%d  Кошелёк:%dg%s\n%s\nТаланты: %s\nДействие: %s\nПричина: %s\nЦель: %s\nВарианты: %s%s" % [
		str(g.goblin_name), role, g.level, pers_ru, leader_tag, g.hp, g.max_hp, g.strength, g.agility, eff_armor,
		g.exp_points, g.exp_to_next, g.attack_damage, int(g.move_speed),
		int(g.carry_motivation), g.stones, pg, status_extra, appet_txt, talents_txt,
		why, why_reason, why_target, why_cands, dev_txt
	]
	var text_changed: bool = goblin_info_label.text != new_text
	goblin_info_label.text = new_text
	if panel:
		panel.visible = true
		if text_changed and panel is Control:
			_fit_goblin_panel.call_deferred(panel)

func _fit_goblin_panel(panel: Control) -> void:
	# Панель инспектора растёт вниз под длину текста (склонности, потенциал, ветка), но не выше 560 px.
	if panel == null or not is_instance_valid(panel) or goblin_info_label == null or not is_inside_tree():
		return
	# Ждём кадр разметки, чтобы Label пересчитал высоту с учётом переноса по ширине панели.
	await get_tree().process_frame
	if panel == null or not is_instance_valid(panel) or goblin_info_label == null or not is_instance_valid(goblin_info_label):
		return
	var need_h: float = goblin_info_label.get_minimum_size().y + 40.0
	panel.offset_bottom = panel.offset_top + clampf(maxf(need_h, 120.0), 120.0, 560.0)

func show_status(text: String) -> void:
	if status_label == null:
		return
	status_label.text = text
	var panel := status_label.get_parent().get_parent() as CanvasItem
	if panel:
		panel.visible = true

func clear_status() -> void:
	if status_label == null:
		return
	status_label.text = ""
	var panel := status_label.get_parent().get_parent() as CanvasItem
	if panel:
		panel.visible = false

func set_revive_open(open: bool) -> void:
	if revive_panel != null:
		revive_panel.visible = open
	if open:
		refresh_revive_ui()

func set_upgrades_open(open: bool) -> void:
	if upgrades_panel != null:
		upgrades_panel.visible = open
	if open:
		refresh_upgrades_ui()

func reset_lair_mode_label() -> void:
	if lair_mode_label != null:
		lair_mode_label.text = "Логова (кнопка + клик по карте):"

func set_lair_mode_label(mode: String) -> void:
	if lair_mode_label == null:
		return
	if mode == "":
		lair_mode_label.text = "Спавн логова (клик по карте):"
	else:
		lair_mode_label.text = "Режим: " + mode + " (кликни по карте)"
