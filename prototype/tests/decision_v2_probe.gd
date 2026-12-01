extends SceneTree
## v2 决策层 + NPC 独立线程 + 反馈组装 的验收。
## 运行：godot --headless --path . --script tests/decision_v2_probe.gd

const SIM = preload("res://sim.gd")
const DL = preload("res://decision_layer.gd")
const POOL = preload("res://npc_decision_pool.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("V2 PASS | ", label)
	else:
		failures.append(label)
		printerr("V2 FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var dl = DL.new()
	dl.setup()
	check(dl.loaded, "weights_v2_loaded")
	# 数据已扩到 28 防御 / 24 障碍（defenses_v2.json），只要求不低于基线 18/8
	check(dl.defences.size() >= 18, "defences:%d" % dl.defences.size())
	check(dl.conditions.size() >= 8, "conditions:%d" % dl.conditions.size())

	# 1. 权重和必须为 1
	var w: Dictionary = dl.cfg.get("scoring", {}).get("weights", {})
	var s := 0.0
	for k in w:
		s += float(w[k])
	check(absf(s - 1.0) < 1e-6, "weight_sum_is_1:%.6f" % s)

	# 2. 归一化函数
	var norm: Dictionary = DL.normalise({"a": 10.0, "b": 20.0, "c": 30.0})
	check(absf(float(norm["a"]) - 0.0) < 1e-6, "norm_min_is_0")
	check(absf(float(norm["c"]) - 1.0) < 1e-6, "norm_max_is_1")
	check(absf(float(norm["b"]) - 0.5) < 1e-6, "norm_mid_is_half")
	var flat: Dictionary = DL.normalise({"x": 5.0, "y": 5.0})
	check(absf(float(flat["x"]) - 0.5) < 1e-6, "norm_flat_is_half")

	# 3. 分数必须在 [0,1]
	var sim = SIM.new()
	sim.new_game(24680)
	var p = sim.state.residents[0]
	var legal: Dictionary = dl.legal_candidates(p, {"task": "archive", "approach": "order"}, {"records": "audit"})
	var res: Dictionary = dl.score(p, {"task": "archive", "approach": "order"}, {"records": "audit"}, legal, {})
	var all_in_range := true
	for c in res.scores:
		var v := float(res.scores[c])
		if v < 0.0 or v > 1.0:
			all_in_range = false
			printerr("  out of range: %s=%.4f" % [c, v])
	check(all_in_range, "all_scores_in_0_1")
	check(not res.scores.is_empty(), "scores_not_empty:%d" % res.scores.size())

	# 4. 防御是主导：改防御应显著改分数，改制度压力应改得少
	var p2: Dictionary = p.duplicate(true)
	p2["psyche"] = {"defense_id": "somatizing", "condition_id": ""}
	var r_def: Dictionary = dl.score(p2, {"task": "ration", "approach": "offer"}, {"records": "preserve"}, legal, {})
	var p3: Dictionary = p.duplicate(true)
	p3["psyche"] = {"defense_id": "sublimation", "condition_id": ""}
	var r_def2: Dictionary = dl.score(p3, {"task": "ration", "approach": "offer"}, {"records": "preserve"}, legal, {})
	var delta_def := absf(float(r_def.scores.get("rest", 0)) - float(r_def2.scores.get("rest", 0)))
	check(delta_def > 0.05, "defence_moves_score:%.3f" % delta_def)

	# 5. 合法性：边界命中让 assigned 不可行
	var pb: Dictionary = {"id": "b1", "name": "边界", "dead": false, "fear": "privacy",
		"unmet": 0, "solidarity": 50, "fatigue": 30, "psyche": {"defense_id": "", "condition_id": ""}}
	var lg: Dictionary = dl.legal_candidates(pb, {"task": "archive", "approach": "order"}, {"records": "audit"})
	check(not bool(lg["assigned"]["legal"]), "boundary_blocks_assigned")
	check(bool(lg["refuse"]["legal"]), "refuse_always_legal")

	# 6. 反馈只含后果，不含权重/防御名（N2）
	var fb: Dictionary = dl.public_result(p, "refuse", res.scores, legal)
	var keys := fb.keys()
	check(keys.has("consequence"), "feedback_has_consequence")
	var has_leak := false
	for forbidden in ["weights", "parts", "defence", "defense", "score_parts"]:
		if keys.has(forbidden):
			has_leak = true
	check(not has_leak, "feedback_no_weight_leak:%s" % str(keys))

	# 7. NPC 独立线程池：结果完整、按输入顺序、可复现
	var pool = POOL.new()
	var roster: Array = []
	for r in sim.state.residents:
		roster.append(r.duplicate(true))
	var states := {}
	for r in sim.state.residents:
		states[r.id] = r.get("defense_state", {})
	var out1: Dictionary = pool.decide_all(roster, func(rid): return {"task": "ration", "approach": "offer"},
		{"records": "preserve"}, dl, states)
	check(out1.size() == roster.size(), "pool_returned_all:%d" % out1.size())
	var out2: Dictionary = pool.decide_all(roster, func(rid): return {"task": "ration", "approach": "offer"},
		{"records": "preserve"}, dl, states)
	var same := true
	for rid in out1:
		if str(out1[rid].get("chosen", "")) != str(out2[rid].get("chosen", "")):
			same = false
	check(same, "pool_deterministic")
	print("V2 INFO | pool timing: ", JSON.stringify(pool.last_timing))

	# 8. 反馈组装
	var composed: Dictionary = pool.compose_feedback(out1)
	check(composed.items.size() == roster.size(), "compose_items:%d" % composed.items.size())
	check(composed.has("by_action"), "compose_by_action")

	# 9. 生存对齐：决策只改 wellness（正值=恢复，负值=消耗）
	var wd_rest: int = dl.wellness_delta("rest")
	var wd_aid: int = dl.wellness_delta("aid")
	check(wd_rest > 0, "rest_heals_wellness:%d" % wd_rest)
	check(wd_aid < 0, "aid_costs_wellness:%d" % wd_aid)

	# 10. sim 端到端仍可用
	var sim2 = SIM.new()
	sim2.new_game(24680)
	var rep = sim2.execute(sim2.default_board())
	check(rep.ok, "sim_execute_ok")
	var has_zero_wellness := false
	for r in sim2.state.residents:
		if int(r.get("wellness", 100)) == 0:
			has_zero_wellness = true
	check(not has_zero_wellness, "wellness_not_zeroed_in_one_turn")

	print("V2_SUMMARY_JSON ", JSON.stringify({"passes": passes, "failures": failures.size(),
		"timing": pool.last_timing}))
	print("V2 SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
