extends SceneTree
## 用 resident_factory 生成的**真实**角色测 v2 防御影响（不再用硬编码名单）。
## 每个角色按其 condition 关联的防御运行；对比「无防御」与「防御激活」。

const SIM = preload("res://sim.gd")
const DL = preload("res://decision_layer.gd")

const ACTION_ZH := {"assigned": "上班", "rest": "休息", "aid": "互助", "claim": "自取", "refuse": "拒绝"}

func _initialize() -> void:
	call_deferred("run")

func _best(scores: Dictionary) -> Dictionary:
	var best := ""
	var bestv := -1.0
	for c in ["assigned", "rest", "aid", "claim", "refuse"]:
		if scores.has(c) and float(scores[c]) > bestv:
			bestv = float(scores[c])
			best = c
	return {"action": best, "score": snappedf(bestv, 0.001)}

func run() -> void:
	var dl = DL.new()
	dl.setup()
	var sim = SIM.new()
	sim.new_game(24680)

	var assignment := {"task": "ration", "approach": "order"}
	var board := {"records": "preserve", "isolate": "", "unserved": 2}

	print("=== 工厂生成角色：无防御 vs 防御激活 ===")
	var rows: Array = []
	var changed := 0
	var with_counts := {}
	var no_counts := {}
	for p in sim.state.residents:
		var psyche: Dictionary = p.get("psyche", {})
		var did := str(psyche.get("defense_id", ""))
		var dlabel: String = str((dl.defences[did] as Dictionary).get("label", did)) if dl.defences.has(did) else "—"

		var no_def_p: Dictionary = p.duplicate(true)
		no_def_p["psyche"] = {"defense_id": "", "condition_id": str(psyche.get("condition_id", ""))}
		var lg1: Dictionary = dl.legal_candidates(no_def_p, assignment, board)
		var r1: Dictionary = dl.score(no_def_p, assignment, board, lg1, {})
		var pick_no := _best(r1.scores)

		var def_p: Dictionary = p.duplicate(true)
		var lg2: Dictionary = dl.legal_candidates(def_p, assignment, board)
		var dstate := {"active": {did: {"intensity": 1.0}}} if not did.is_empty() else {}
		var r2: Dictionary = dl.score(def_p, assignment, board, lg2, dstate)
		var pick_def := _best(r2.scores)

		var is_changed: bool = str(pick_no.action) != str(pick_def.action)
		if is_changed:
			changed += 1
		with_counts[pick_def.action] = int(with_counts.get(pick_def.action, 0)) + 1
		no_counts[pick_no.action] = int(no_counts.get(pick_no.action, 0)) + 1
		rows.append({
			"id": str(p.id), "name": str(p.name),
			"culture": str((p.get("name_data", {}) as Dictionary).get("culture", "")),
			"condition": str(psyche.get("condition_id", "")),
			"defence": did, "defence_label": dlabel,
			"no_defence": pick_no.action, "with_defence": pick_def.action,
			"score_no": pick_no.score, "score_with": pick_def.score,
			"changed": is_changed,
		})
		print("  %-14s %-12s %-10s  %-4s -> %-4s  (%.3f -> %.3f) %s" % [
			str(p.name), dlabel, str(psyche.get("condition_id", "")),
			ACTION_ZH.get(pick_no.action, pick_no.action),
			ACTION_ZH.get(pick_def.action, pick_def.action),
			pick_no.score, pick_def.score, "改变" if is_changed else ""])

	print("=== 汇总 ===")
	print("  changed=%d/%d  distinct_with=%d  distinct_no=%d" %
		[changed, rows.size(), with_counts.size(), no_counts.size()])
	var parts: Array = []
	for a in with_counts:
		parts.append("%s×%d" % [ACTION_ZH.get(a, a), int(with_counts[a])])
	print("  配防御后: ", ", ".join(parts))
	var parts2: Array = []
	for a in no_counts:
		parts2.append("%s×%d" % [ACTION_ZH.get(a, a), int(no_counts[a])])
	print("  无防御:   ", ", ".join(parts2))
	quit(0)
