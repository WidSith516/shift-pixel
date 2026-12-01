extends SceneTree
## 六名真实角色在 v2 归一化下的决策对比（不是单一人格探针）。
## 输出：每个角色在「无防御」与「配防御」两种状态下的选择。

const SIM = preload("res://sim.gd")
const DL = preload("res://decision_layer.gd")

const ACTION_ZH := {"assigned": "上班", "rest": "休息", "aid": "互助", "claim": "自取", "refuse": "拒绝"}

# 与角色 coping 风格匹配的防御（沿用前几轮的人工配置）
const MATCH := {
	"lin": "intellectualizing",
	"qiao": "omnipotence",
	"cen": "reaction_formation",
	"wen": "avoidance",
	"ji": "denial",
	"xu": "projection",
}

func _initialize() -> void:
	call_deferred("run")

func _pick(dl, person: Dictionary, assignment: Dictionary, board: Dictionary) -> Dictionary:
	var legal: Dictionary = dl.legal_candidates(person, assignment, board)
	var res: Dictionary = dl.score(person, assignment, board, legal, {})
	var best := ""
	var bestv := -1.0
	for c in ["assigned", "rest", "aid", "claim", "refuse"]:
		if res.scores.has(c) and float(res.scores[c]) > bestv:
			bestv = float(res.scores[c])
			best = c
	return {"action": best, "score": snappedf(bestv, 0.001), "scores": res.scores}

func run() -> void:
	var dl = DL.new()
	dl.setup()
	var sim = SIM.new()
	sim.new_game(24680)

	var assignment := {"task": "ration", "approach": "order"}
	# 模拟「场上有人没被供给」——这是互助可发生的前提（Q2）
	var board := {"records": "preserve", "isolate": "", "unserved": 2}

	print("=== 六名角色：无防御 vs 配防御 ===")
	var rows: Array = []
	var changed := 0
	var actions_with := {}
	for p in sim.state.residents:
		var pid := str(p.id)
		# 注意：必须用 sim.new_game() 生成过的角色（含运行时注入的 solidarity/unmet 等），
		# 不能直接读 data/residents.json 的原始条目——那里面只有作者字段。
		var person: Dictionary = p.duplicate(true)
		person["psyche"] = {"defense_id": "", "condition_id": ""}
		var no_def: Dictionary = _pick(dl, person, assignment, board)

		var person2: Dictionary = p.duplicate(true)
		person2["psyche"] = {"defense_id": str(MATCH.get(pid, "")), "condition_id": ""}
		# 防御激活需要 defense_state；这里模拟「已被点燃」
		var dstate := {"active": {str(MATCH.get(pid, "")): {"intensity": 0.8}}}
		var legal2: Dictionary = dl.legal_candidates(person2, assignment, board)
		var res2: Dictionary = dl.score(person2, assignment, board, legal2, dstate)
		var best := ""
		var bestv := -1.0
		for c in ["assigned", "rest", "aid", "claim", "refuse"]:
			if res2.scores.has(c) and float(res2.scores[c]) > bestv:
				bestv = float(res2.scores[c])
				best = c
		var with_def := {"action": best, "score": snappedf(bestv, 0.001)}
		var did := str(MATCH.get(pid, ""))
		var label: String = str((dl.defences[did] as Dictionary).get("label", did)) if dl.defences.has(did) else "—"
		if no_def.action != with_def.action:
			changed += 1
		actions_with[with_def.action] = int(actions_with.get(with_def.action, 0)) + 1
		rows.append({"id": pid, "name": str(p.name), "defence": did, "defence_label": label,
			"no_defence": no_def.action, "with_defence": with_def.action,
			"score_no": no_def.score, "score_with": with_def.score})
		print("  %-4s %-12s  %-6s -> %-6s   (%.3f -> %.3f) %s" %
			[str(p.name), label, ACTION_ZH.get(no_def.action, no_def.action),
			 ACTION_ZH.get(with_def.action, with_def.action), no_def.score, with_def.score,
			 "改变" if no_def.action != with_def.action else ""])

	print("=== 汇总 ===")
	print("  changed=%d/6, distinct_actions=%d" % [changed, actions_with.size()])
	var parts: Array = []
	for a in actions_with:
		parts.append("%s×%d" % [ACTION_ZH.get(a, a), int(actions_with[a])])
	print("  配防御后动作分布: ", ", ".join(parts))

	var out := {
		"schema": "SHIFT-v2-residents",
		"assignment": assignment,
		"rows": rows,
		"summary": {"changed": changed, "total": rows.size(),
			"distinct_actions": actions_with.size(), "action_counts": actions_with},
	}
	var f := FileAccess.open("user://v2_residents.json", FileAccess.WRITE)
	if f != null:
		f.store_string(JSON.stringify(out, "  "))
		f.close()
		print("wrote ", ProjectSettings.globalize_path("user://v2_residents.json"))
	quit(0)
