extends SceneTree
## 角色系统探针：技能成长、目标、加权调度、反馈接口、隐藏规则。
const SKILL = preload("res://skill_system.gd")
const DIRECTOR = preload("res://role_director.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ROLE PASS | ", label)
	else:
		failures.append(label)
		printerr("ROLE FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# ── 技能系统 ──
	var skills: Dictionary = SKILL.init_skills(["ration", "archive"], 12345)
	check(skills.size() == 6, "six_skills:%d" % skills.size())
	var ration_prof: float = float(skills["ration"].proficiency)
	var water_prof: float = float(skills["water"].proficiency)
	check(ration_prof > water_prof, "specialty_higher:%.1f>%.1f" % [ration_prof, water_prof])
	check(ration_prof >= 35.0 and ration_prof <= 60.0, "specialty_in_range:%.1f" % ration_prof)

	# 练习涨熟练度
	var before: float = float(skills["ration"].proficiency)
	var r1: Dictionary = SKILL.practice(skills, "ration", 2.0, 2.0)
	check(float(skills["ration"].proficiency) > before, "practice_increases:%.1f->%.1f" % [before, float(skills["ration"].proficiency)])
	check(int(skills["ration"].tasks_done) == 1, "tasks_done_counted")
	# 重复练习接近满级时变慢
	for i in range(40):
		SKILL.practice(skills, "ration", 2.0, float(i) * 2.0)
	var high: float = float(skills["ration"].proficiency)
	check(high > before, "many_practices_grow:%.1f" % high)
	check(high <= 100.0, "capped_at_100:%.1f" % high)

	# 等级与产出
	check(SKILL.level_of(0.0).name == "生手", "level_0_is_novice")
	check(SKILL.level_of(90.0).name == "行家", "level_90_is_expert")
	check(SKILL.output_multiplier(0.0) < SKILL.output_multiplier(100.0), "output_scales_with_skill")
	check(SKILL.error_rate(0.0) > SKILL.error_rate(100.0), "error_drops_with_skill")
	check(SKILL.error_rate(100.0) >= 0.01, "error_never_zero")

	# 退化
	var s2: Dictionary = SKILL.init_skills(["water"], 777)
	var prof_before: float = float(s2["water"].proficiency)
	var decayed: Array = SKILL.decay(s2, 100.0)
	check(float(s2["water"].proficiency) < prof_before, "decay_after_long_gap:%.1f" % float(s2["water"].proficiency))

	# 成长路径
	var path: Dictionary = SKILL.growth_path(25.0)
	check(not bool(path.at_max), "growth_path_not_max")
	check(str(path.next_name) != "", "growth_path_has_next:%s" % str(path.next_name))
	var maxpath: Dictionary = SKILL.growth_path(95.0)
	check(bool(maxpath.at_max), "growth_path_max")

	# ── 角色生成：技能 + 目标 ──
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)
	check(roster.size() == 8, "roster:%d" % roster.size())
	var with_skills := 0
	var with_goals := 0
	for p in roster:
		if p.has("skills_detail") and (p.skills_detail as Dictionary).size() == 6:
			with_skills += 1
		if p.has("goals") and not (p.goals as Array).is_empty():
			with_goals += 1
	check(with_skills == 8, "all_have_skills:%d" % with_skills)
	check(with_goals == 8, "all_have_goals:%d" % with_goals)
	# 目标进度可追踪
	var g0: Dictionary = roster[0].goals[0]
	check(g0.has("progress") and g0.has("target") and g0.has("done"), "goal_trackable")

	# ── 加权调度 ──
	var director = DIRECTOR.new()
	var capacity := {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
	var sched: Dictionary = director.schedule(roster, capacity, 0.0)
	check(sched.size() == 8, "scheduled_all:%d" % sched.size())
	# 熟练的人应该被排到对应岗位（至少有一个）
	var matched := 0
	for p in roster:
		var pid := str(p.id)
		if not sched.has(pid):
			continue
		var task := str(sched[pid].task)
		var prof := 0.0
		if (p.skills_detail as Dictionary).has(task):
			prof = float(p.skills_detail[task].proficiency)
		if prof >= 35.0:
			matched += 1
	check(matched >= 4, "skill_matched_slots:%d" % matched)
	# 不再轮转：不同人的任务应该有差异
	var tasks: Dictionary = {}
	for pid in sched:
		tasks[str(sched[pid].task)] = true
	check(tasks.size() >= 3, "task_variety:%d" % tasks.size())
	# 容量被遵守
	var used: Dictionary = {}
	for pid in sched:
		var t := str(sched[pid].task)
		used[t] = int(used.get(t, 0)) + 1
	var over := 0
	for t in used:
		if t != "rest" and int(used[t]) > int(capacity.get(t, 99)):
			over += 1
	check(over == 0, "capacity_respected")

	# ── 反馈接口 ──
	var fb_accept := 0
	var fb_bargain := 0
	var fb_refuse := 0
	var fb_forced := 0
	for p in roster:
		var task := str(sched[str(p.id)].task)
		var fb: Dictionary = director.feedback_for(p, task, "offer", 0.0)
		check(fb.has("decision") and fb.has("reason") and fb.has("utterance"), "feedback_structured:%s" % str(p.id))
		check(str(fb.utterance) != "", "feedback_has_utterance")
		match str(fb.decision):
			"accept": fb_accept += 1
			"bargain": fb_bargain += 1
			"refuse": fb_refuse += 1
			"forced": fb_forced += 1
	check(fb_accept + fb_bargain + fb_refuse + fb_forced == 8, "all_feedback_decided")
	check(fb_accept > 0, "some_accept:%d" % fb_accept)

	# 强制指派会产生 forced 或 refuse → forced
	var force_results := 0
	for p in roster:
		var fb2: Dictionary = director.feedback_for(p, "liaison", "force", 0.0)
		if str(fb2.decision) in ["forced", "refuse"]:
			force_results += 1
	check(force_results > 0, "force_has_consequence:%d" % force_results)

	# 汇总
	var summary := director.summarize(director.gather_feedback(roster, sched, "offer", 0.0))
	check(int(summary.accept) + int(summary.bargain) + int(summary.refuse) + int(summary.forced) == 8, "summary_counts")

	print("ROLE_SUMMARY_JSON ", JSON.stringify({
		"skills": 6, "roster": 8, "goals": with_goals,
		"tasks_used": tasks.keys(), "feedback": summary,
	}))
	print("ROLE SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)