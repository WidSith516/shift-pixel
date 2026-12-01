extends SceneTree
## 实测 v2 归一化制下的防御主导力。
##
## 回答三个问题：
##   1. 在 0–1 分值制下，防御能把候选推进多少？（不再依赖乘数）
##   2. 不同防御是否导致不同动作？（分化度）
##   3. 与制度压力相比，防御的相对权重是否真的占主导？
##
## 输出 JSON 到 user://defence_v2_impact.json，同时打印便于人工核对。

const SIM = preload("res://sim.gd")
const DL = preload("res://decision_layer.gd")

const ACTIONS := ["assigned", "rest", "aid", "claim", "refuse"]
const ACTION_ZH := {"assigned": "上班", "rest": "休息", "aid": "互助", "claim": "自取", "refuse": "拒绝"}

var results: Array = []

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var dl = DL.new()
	dl.setup()

	# 六个场景：固定世界状态，只换防御
	# 用一份「中性」快照，避免其它因素主导
	var base_person := {
		"id": "probe", "name": "测试", "dead": false,
		"fatigue": 45, "trust": 50, "anger": 25, "solidarity": 50,
		"self_interest": 40, "unmet": 2, "fear": "privacy",
		"psyche": {"defense_id": "", "condition_id": ""},
	}
	var assignment := {"task": "ration", "approach": "order"}
	var board := {"records": "preserve", "isolate": ""}
	var legal: Dictionary = dl.legal_candidates(base_person, assignment, board)

	var defence_ids: Array = dl.defences.keys()
	defence_ids.sort()

	print("=== 每个防御机制的最高分动作（固定世界状态）===")
	var picked: Dictionary = {}
	for did in defence_ids:
		var p: Dictionary = base_person.duplicate(true)
		p["psyche"] = {"defense_id": str(did), "condition_id": ""}
		var res: Dictionary = dl.score(p, assignment, board, legal, {})
		var scores: Dictionary = res.scores
		var best := ""
		var bestv := -1.0
		for c in ACTIONS:
			if scores.has(c) and float(scores[c]) > bestv:
				bestv = float(scores[c])
				best = c
		var all_scored := {}
		for c in scores:
			all_scored[c] = snappedf(float(scores[c]), 0.001)
		picked[str(did)] = {"action": best, "score": snappedf(bestv, 0.001), "all": all_scored}
		var label: String = str((dl.defences[did] as Dictionary).get("label", did))
		print("  %-22s %-16s -> %-6s %.3f" % [str(did), label, ACTION_ZH.get(best, best), bestv])

	# 统计分化度
	var action_counts: Dictionary = {}
	for did in picked:
		var a: String = str(picked[did].action)
		action_counts[a] = int(action_counts.get(a, 0)) + 1
	print("=== 防御导致的动作分布 ===")
	for a in action_counts:
		print("  %-6s %d 个防御" % [ACTION_ZH.get(a, a), int(action_counts[a])])

	# 无防御基线
	var p_none: Dictionary = base_person.duplicate(true)
	var r_none: Dictionary = dl.score(p_none, assignment, board, legal, {})
	var best_none := ""
	var best_none_v := -1.0
	for c in ACTIONS:
		if r_none.scores.has(c) and float(r_none.scores[c]) > best_none_v:
			best_none_v = float(r_none.scores[c])
			best_none = c
	print("=== 无防御基线 ===")
	print("  -> %s %.3f" % [ACTION_ZH.get(best_none, best_none), best_none_v])

	var changed := 0
	for did in picked:
		if str(picked[did].action) != best_none:
			changed += 1

	print("=== 汇总 ===")
	print("  defences=%d, distinct_actions=%d, changed_vs_no_defence=%d" %
		[defence_ids.size(), action_counts.size(), changed])

	var out := {
		"schema": "SHIFT-v2-defence-impact",
		"world": base_person,
		"assignment": assignment,
		"weights": dl.cfg.get("scoring", {}).get("weights", {}),
		"baseline": {"action": best_none, "score": snappedf(best_none_v, 0.001)},
		"by_defence": picked,
		"summary": {
			"defences": defence_ids.size(),
			"distinct_actions": action_counts.size(),
			"changed_vs_baseline": changed,
			"action_counts": action_counts,
		},
	}
	# Godot 在 headless 下无法写绝对路径到工作区（err=12 权限），
	# 所以写到 user://，再由外部脚本拷贝到 research/。
	var path := "user://defence_v2_impact.json"
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "  "))
		f.close()
		print("wrote ", ProjectSettings.globalize_path(path))
	else:
		printerr("could not write ", path, " err=", FileAccess.get_open_error())
	quit(0)
