extends RefCounted
## Общие метрики осцилляций решений и метаданные прогонов для SIM_JSON и живых прогонов.

const TELEMETRY_SCHEMA_VERSION := 2

static func read_git_short_sha() -> String:
	var env_sha: String = OS.get_environment("GOBLIN_GIT_SHA")
	if env_sha != "":
		return env_sha.substr(0, 12)
	var rev_abs: String = ProjectSettings.globalize_path("res://.git_revision")
	if FileAccess.file_exists(rev_abs):
		var rev_txt: String = FileAccess.get_file_as_string(rev_abs).strip_edges()
		if rev_txt.length() >= 7:
			return rev_txt.substr(0, 12)
	var head_abs: String = ProjectSettings.globalize_path("res://.git/HEAD")
	if FileAccess.file_exists(head_abs):
		var txt: String = FileAccess.get_file_as_string(head_abs).strip_edges()
		if txt.begins_with("ref:"):
			var ref: String = txt.substr(4).strip_edges()
			var ref_abs: String = ProjectSettings.globalize_path("res://.git/" + ref)
			if FileAccess.file_exists(ref_abs):
				var sha: String = FileAccess.get_file_as_string(ref_abs).strip_edges()
				if sha.length() >= 7:
					return sha.substr(0, 12)
		elif txt.length() >= 7:
			return txt.substr(0, 12)
	return "unknown"

static func godot_version_string() -> String:
	var info: Dictionary = Engine.get_version_info()
	var s: String = str(info.get("string", ""))
	if s != "":
		return s
	return "%d.%d.%d" % [int(info.get("major", 0)), int(info.get("minor", 0)), int(info.get("patch", 0))]

static func compute_osc_metrics(decisions_in: Array) -> Dictionary:
	var event_actions := ["damage_taken", "attack_hit", "throw_hit", "carry_attach", "detach", "pickup_gold", "claim_explore", "dead", "path_fail", "stuck", "no_attack", "loot", "loot_abort"]
	var hist: Dictionary = {}
	var total: int = 0
	var choices: int = 0
	var switches: int = 0
	var aba: int = 0
	var close_gap: int = 0
	var pt_total: int = 0
	var pt_mismatch: int = 0
	var carry_escort: int = 0
	for d_in: Variant in decisions_in:
		if not (d_in is Dictionary):
			continue
		var d: Dictionary = d_in
		if str(d.get("team", "")) != "goblin":
			continue
		total += 1
		var act: String = str(d.get("action", ""))
		var extra: Dictionary = d.get("extra", {}) if d.get("extra", {}) is Dictionary else {}
		var pt: String = str(extra.get("policy_action", ""))
		if pt != "":
			pt_total += 1
			if pt != act and pt not in ["flee", "defend_king", "escort"]:
				pt_mismatch += 1
		if event_actions.has(act):
			continue
		choices += 1
		var uid: String = str(d.get("unit_id", "")) + "|" + str(d.get("unit_name", ""))
		if not hist.has(uid):
			hist[uid] = []
		var arr: Array = hist[uid]
		var t: float = float(d.get("t", 0.0))
		var score: float = float(d.get("score", 0.0))
		var alt1: String = str(d.get("alt1_action", ""))
		if alt1 != "" and absf(score - float(d.get("alt1_score", 0.0))) < 0.1:
			close_gap += 1
		if not arr.is_empty():
			var last: Dictionary = arr[arr.size() - 1]
			var last_act: String = str(last.get("action", ""))
			if last_act != act:
				switches += 1
				if (last_act == "carry" and act == "escort") or (last_act == "escort" and act == "carry"):
					carry_escort += 1
				if arr.size() >= 2:
					var prev2: Dictionary = arr[arr.size() - 2]
					if str(prev2.get("action", "")) == act and t - float(last.get("t", -999.0)) <= 10.0:
						aba += 1
		arr.append({"action": act, "t": t})
	var osc_index: float = 100.0 * float(aba) / float(maxi(1, choices))
	return {
		"goblin_decisions": total,
		"choice_decisions": choices,
		"action_switches": switches,
		"aba_10s": aba,
		"osc_index": snappedf(osc_index, 0.01),
		"close_gap": close_gap,
		"policy_decisions": pt_total,
		"policy_mismatch": pt_mismatch,
		"carry_escort_switches": carry_escort,
	}
