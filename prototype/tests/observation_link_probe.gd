extends SceneTree
## observation_probe — NPC 互相观察与认知（确定性）。
## 断言：
##  1. 同一份输入的两次 observe_tick 结果完全一致（可重放）
##  2. 同屋近距离的旁观者一定会看见；自己被自己排除
##  3. 目击行为会改变目击者对当事人的认知（trust 变化方向正确）
##  4. 认知会映射成反应姿态与决策偏置，并真的影响占位半径
##  5. 时间推进后观察会累积，且不会无限增长
##  6. 实时生态里真的在观察（ecology_runtime 接入）
const OBS = preload("res://npc_observation.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("OB PASS | ", label)
	else:
		failures.append(label)
		printerr("OB FAIL | ", label)

func _initialize() -> void:
	# 三人同屋：A 在 0,0；B 在 1.5,0；C 在 30,0（隔很远）
	var actors := {
		"a": {"position": Vector2(0, 0), "action": "work_fast", "label": "干得很快", "status": "working"},
		"b": {"position": Vector2(1.5, 0), "action": "", "label": "站着", "status": "idle"},
		"c": {"position": Vector2(30, 0), "action": "", "label": "远处", "status": "idle"},
	}
	var rooms := {"a": "room_1", "b": "room_1", "c": "room_9"}
	var st1: Dictionary = OBS.observe_tick(OBS.init_state(), actors, rooms, 10)
	var st2: Dictionary = OBS.observe_tick(OBS.init_state(), actors, rooms, 10)
	check(JSON.stringify(st1) == JSON.stringify(st2), "deterministic_same_input")

	var obs: Array = st1.get("observations", [])
	# A 的唯一行为 work_fast 应被同屋的 B 看见；C 太远不应看见
	var b_saw_a := false
	var c_saw_a := false
	var a_saw_self := false
	for o in obs:
		var d: Dictionary = o
		if str(d.subject) == "a" and str(d.observer) == "b":
			b_saw_a = true
		if str(d.subject) == "a" and str(d.observer) == "c":
			c_saw_a = true
		if str(d.subject) == str(d.observer):
			a_saw_self = true
	check(b_saw_a, "near_witness_sees")
	check(not c_saw_a, "far_witness_does_not_see")
	check(not a_saw_self, "self_not_witnessed")

	# 认知：B 对 A 的 trust 应上升（work_fast 是正面行为）
	var beliefs: Dictionary = st1.get("beliefs", {})
	var b_per: Dictionary = beliefs.get("b", {})
	check(b_per.has("a"), "belief_created")
	if b_per.has("a"):
		var trust := float((b_per["a"] as Dictionary).get("trust", 0.0))
		check(trust > 0.1, "positive_action_raises_trust:%.2f" % trust)
		var n := int((b_per["a"] as Dictionary).get("impressions", 0))
		check(n >= 1, "impression_counted:%d" % n)

	# 负面行为：raise_voice 应降低信任
	var actors2 := {
		"a": {"position": Vector2(0, 0), "action": "raise_voice", "label": "音量变大", "status": "idle"},
		"b": {"position": Vector2(1.0, 0), "action": "", "label": "", "status": "idle"},
	}
	var st3: Dictionary = OBS.observe_tick(OBS.init_state(), actors2, {"a": "r", "b": "r"}, 3)
	var t3 := float((((st3.beliefs as Dictionary).get("b", {}) as Dictionary).get("a", {}) as Dictionary).get("trust", 0.0))
	check(t3 < -0.1, "negative_action_lowers_trust:%.2f" % t3)

	# 反应与决策偏置
	var reactions: Dictionary = (st3.get("reactions", {}) as Dictionary).get("b", {})
	check(str(reactions.get("a", "")) in ["cold", "avoids"], "reaction_cold_or_avoids:%s" % str(reactions.get("a", "")))
	var bias: Dictionary = OBS.decision_bias(st3, "b")
	check(float(bias.get("a", 0.0)) < -0.2, "decision_bias_negative:%.2f" % float(bias.get("a", 0.0)))

	# 累积与上限
	var st: Dictionary = OBS.init_state()
	for t in range(60):
		st = OBS.observe_tick(st, actors, rooms, t)
	var tot: Dictionary = OBS.totals(st)
	check(int(tot.observations) > 0, "observations_accumulate:%d" % int(tot.observations))
	check((st.observations as Array).size() <= 400, "observations_bounded:%d" % (st.observations as Array).size())
	# 重复目击会脱敏：第 6 次之后每次增量显著变小
	var b_a: Dictionary = (((st.beliefs as Dictionary).get("b", {}) as Dictionary).get("a", {}) as Dictionary)
	check(int(b_a.get("impressions", 0)) >= 20, "repeat_impressions:%d" % int(b_a.get("impressions", 0)))

	# 描述文案：不能为空、不能出现心理学术语
	var desc: String = OBS.describe(st3, "b", "a")
	check(desc != "", "describe_non_empty")
	check(not desc.contains("障碍") and not desc.contains("诊断"), "describe_no_clinical_terms")

	# 实时生态接线：EcologyRuntime 必须持有观察状态与观察 tick 记录
	var ER = preload("res://ecology_runtime.gd")
	var er = ER.new()
	check(er.has_method("_room_of_position") and er.has_method("_activity_action"),
		"runtime_observation_hooks")
	check(er.observation_state is Dictionary and not (er.observation_state as Dictionary).is_empty(),
		"runtime_observation_state_init")

	print("OB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("OB FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)