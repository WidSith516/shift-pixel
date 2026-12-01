extends RefCounted
## 可观测 NPC 转移契约：环境/社交/生存/制度变量只通过公开摘要影响规则转移。
## 不返回隐藏思维，不直接写权威 sim.state；用于无头 Markov 检验和未来模型候选评估。

const ACTIONS := ["assigned", "rest", "aid", "claim", "refuse"]

func observable_snapshot(person: Dictionary, environment: Dictionary, social: Dictionary, board: Dictionary) -> Dictionary:
	return {
		"person_id": str(person.get("id", "")),
		"fatigue_band": _band(float(person.get("fatigue", 0)), [30, 60, 80]),
		"wellness_band": _band(float(person.get("wellness", 100)), [25, 50, 75], true),
		"unmet_band": _band(float(person.get("unmet", 0)), [1, 2, 4]),
		"environment": {
			"pollution_band": _band(float(environment.get("pollution", 0)), [30, 60, 80]),
			"locked_target": bool(environment.get("locked_target", false)),
			"blocked": bool(environment.get("blocked", false)),
			"resource_shortage": str(environment.get("resource_shortage", "none")),
			"facility_fault": bool(environment.get("facility_fault", false)),
		},
		"social": {
			"relation_band": str(social.get("relation_band", "unknown")),
			"witnessed_action": str(social.get("witnessed_action", "")),
			"mutual_aid_available": bool(social.get("mutual_aid_available", false)),
		},
		"institution": {
			"approach": str(board.get("approach", "offer")),
			"records": str(board.get("records", "preserve")),
			"allocation": str(board.get("allocation", "equal")),
		},
		"public_goal": str(person.get("goal_public", "")),
	}

func legal_actions(snapshot: Dictionary, candidates: Array = ACTIONS) -> Array:
	var env: Dictionary = snapshot.get("environment", {})
	var out: Array = []
	for raw in candidates:
		var action := str(raw.get("id", raw)) if raw is Dictionary else str(raw)
		if action == "assigned" and bool(env.get("locked_target", false)):
			continue
		if action == "claim" and str(env.get("resource_shortage", "none")) == "critical":
			continue
		out.append(action)
	return out

func transition(snapshot: Dictionary, action: String, seed: int = 0) -> Dictionary:
	var env: Dictionary = snapshot.get("environment", {})
	var social: Dictionary = snapshot.get("social", {})
	var institution: Dictionary = snapshot.get("institution", {})
	var legal := legal_actions(snapshot)
	var chosen := action if legal.has(action) else "refuse"
	var status := "completed"
	var fatigue_delta := 0
	var public_goal := str(snapshot.get("public_goal", ""))
	var reasons: Array = []
	if not legal.has(action):
		status = "blocked"
		reasons.append("目标不可达或动作不合法")
		public_goal = "寻找可达替代目标"
	if bool(env.get("blocked", false)):
		status = "blocked"
		reasons.append("通路被阻断")
		public_goal = "等待通路恢复或改道"
	if bool(env.get("facility_fault", false)) and chosen == "assigned":
		status = "partial"
		fatigue_delta += 2
		reasons.append("设施故障降低完成度")
	if int(env.get("pollution_band", 0)) >= 2:
		fatigue_delta += 2
		if public_goal == "": public_goal = "寻找较低负荷的工作位"
		reasons.append("环境负荷升高")
	if str(env.get("resource_shortage", "none")) in ["warning", "critical"] and chosen != "rest":
		if public_goal == "": public_goal = "寻找可用供给"
		reasons.append("公开资源短缺")
	if str(social.get("relation_band", "unknown")) == "avoid" and chosen in ["aid", "assigned"]:
		fatigue_delta += 1
		if public_goal == "": public_goal = "减少直接接触"
		reasons.append("关系回避倾向")
	if bool(social.get("mutual_aid_available", false)) and chosen == "aid":
		status = "mutual_aid"
		fatigue_delta += 1
		reasons.append("互助机会可用")
	if str(institution.get("approach", "offer")) == "force" and chosen == "refuse" and legal.has("assigned"):
		chosen = "assigned"
		status = "forced"
		reasons.append("强制方式覆盖拒绝并留下责任")
	if public_goal == "":
		public_goal = "继续当前安排"
	return {
		"action": chosen,
		"status": status,
		"fatigue_delta": fatigue_delta,
		"public_goal": public_goal,
		"reasons": reasons,
		"next_state": {
			"public_goal": public_goal,
			"status": status,
			"fatigue_delta": fatigue_delta,
			"action": chosen,
		},
		"seed": seed,
	}

func public_result(result: Dictionary) -> Dictionary:
	return {
		"action": str(result.get("action", "")),
		"status": str(result.get("status", "")),
		"public_goal": str(result.get("public_goal", "")),
		"fatigue_delta": int(result.get("fatigue_delta", 0)),
		"reasons": (result.get("reasons", []) as Array).duplicate(),
	}

func fingerprint(result: Dictionary) -> String:
	return JSON.stringify(public_result(result), "", false)

func _band(value: float, thresholds: Array, inverse: bool = false) -> int:
	var out := 0
	for threshold in thresholds:
		var hit := value <= float(threshold) if inverse else value >= float(threshold)
		if hit:
			out += 1
	return out
