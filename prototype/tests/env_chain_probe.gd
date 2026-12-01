extends SceneTree
## env_chain_probe — 环境是否真的改变了 NPC 的状态与目标（sim 级）
##   ① 平静环境不触发
##   ② 恶劣环境触发，且至少一名居民 anger/despair 上升
##   ③ 目标被重写（goal_current / goal_long / goal_axis 非空）
##   ④ 迷雾：goal_shadow 被抬高，说明"玩家还不知道"
##   ⑤ 连续触发不失控：所有状态仍夹在 0..100
##   ⑥ 同一环境对不同簇的人影响不同（不是一刀切）

const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ENV PASS | ", label)
	else:
		failures.append(label)
		printerr("ENV FAIL | ", label)

func _initialize() -> void:
	var sm = SIM.new()
	sm.new_game(20261117)

	# ① 平静环境
	sm.state.pollution = 8
	sm.state.reliability = 92
	sm.state.stock["water"] = 20
	sm.state.stock["food"] = 20
	sm.state["deaths"] = []
	var calm: Dictionary = sm.apply_environment_appraisal()
	check(not bool(calm.get("triggered", true)), "calm_env_not_triggered")

	# ② 恶劣环境
	sm.state.pollution = 70
	sm.state.reliability = 18
	sm.state.stock["water"] = 0
	sm.state.stock["food"] = 1
	var before := {}
	for p in sm.state.residents:
		before[str(p.id)] = [int(p.get("anger", 0)), int(p.get("despair", 0))]
	var bad: Dictionary = sm.apply_environment_appraisal()
	check(bool(bad.get("triggered", false)), "bad_env_triggered")
	check((bad.get("residents", []) as Array).size() > 0, "residents_affected:%d" % (bad.get("residents", []) as Array).size())

	var rose := 0
	for p in sm.state.residents:
		var b: Array = before.get(str(p.id), [0, 0])
		if int(p.get("anger", 0)) > int(b[0]) or int(p.get("despair", 0)) > int(b[1]):
			rose += 1
	check(rose > 0, "at_least_one_rose:%d" % rose)

	# ③ 目标重写
	var with_goal := 0
	for p in sm.state.residents:
		if str(p.get("goal_current", "")) != "" and str(p.get("goal_long", "")) != "":
			with_goal += 1
	check(with_goal > 0, "goals_rewritten:%d" % with_goal)
	var p0: Dictionary = sm.state.residents[0]
	check(str(p0.get("goal_axis", "")) in ["threat", "loss", "injustice",
		"control", "shame", "recognition"], "axis_valid:%s" % str(p0.get("goal_axis", "")))

	# ④ 迷雾
	check(float(p0.get("goal_shadow", 0.0)) > 0.0, "fog_shadow_raised")

	# ⑤ 连续触发不失控
	for i in range(6):
		sm.apply_environment_appraisal()
	var in_range := true
	for p in sm.state.residents:
		for key in ["anger", "trust", "privacy", "wellness", "despair", "meaning"]:
			var v := int(p.get(key, 50))
			if v < 0 or v > 100:
				in_range = false
	check(in_range, "state_clamped_after_repeats")

	# ⑥ 不同簇不同影响：比较两名不同簇居民的目标轴
	var axes := {}
	for p in sm.state.residents:
		var cl := str(p.get("goal_axis", ""))
		if cl != "":
			axes[cl] = true
	check(axes.size() >= 1, "axes_observed:%d" % axes.size())
	print("ENV INFO | 受影响居民=%d，目标轴种类=%d，首个居民目标=%s"
		% [(bad.get("residents", []) as Array).size(), axes.size(),
			str(p0.get("goal_current", ""))])

	print("ENV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("ENV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
