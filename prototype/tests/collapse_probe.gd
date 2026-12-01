extends SceneTree
## 防御失效状态机探针：四阶段、驱动、干预、触发、恢复。
const CS = preload("res://collapse_system.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
		printerr("CS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 四状态定义
	check(CS.STATES.size() == 4, "four_states:%d" % CS.STATES.size())
	check(CS.COLLAPSE_PATTERNS.size() >= 20, "patterns:%d" % CS.COLLAPSE_PATTERNS.size())

	# 2. 初始状态
	var st: Dictionary = CS.init_collapse_state()
	check(str(st.state) == "stable", "init_stable")
	check(float(st.stress) == 0.0, "init_zero_stress")

	# 3. tick 累积 stress
	var st2: Dictionary = CS.init_collapse_state()
	for i in range(5):
		CS.tick(st2, 0.8, 0.0)
	check(float(st2.stress) > 0.0, "stress_accumulates:%.2f" % float(st2.stress))

	# 4. 到达 warning
	var st3: Dictionary = CS.init_collapse_state()
	var reached_warning := false
	for i in range(20):
		var r: Dictionary = CS.tick(st3, 1.0, 0.0)
		if str(r.to) == "warning":
			reached_warning = true
			break
	check(reached_warning, "reaches_warning")

	# 5. 继续到 critical
	var st4: Dictionary = CS.init_collapse_state()
	var reached_critical := false
	for i in range(40):
		var r: Dictionary = CS.tick(st4, 1.0, 0.0)
		if str(r.to) == "critical":
			reached_critical = true
			break
	check(reached_critical, "reaches_critical")

	# 6. 继续到 collapsed
	var st5: Dictionary = CS.init_collapse_state()
	var reached_collapsed := false
	for i in range(60):
		var r: Dictionary = CS.tick(st5, 1.0, 0.0)
		if str(r.to) == "collapsed":
			reached_collapsed = true
			break
	check(reached_collapsed, "reaches_collapsed")
	check(int(st5.episodes) >= 1, "episode_counted:%d" % int(st5.episodes))

	# 7. 外部压力加速
	var a: Dictionary = CS.init_collapse_state()
	var b: Dictionary = CS.init_collapse_state()
	for i in range(5):
		CS.tick(a, 0.5, 0.0)
		CS.tick(b, 0.5, 0.8)
	check(float(b.stress) > float(a.stress), "pressure_speeds:%.2f>%.2f" % [float(b.stress), float(a.stress)])

	# 8. 干预降低
	var st6: Dictionary = CS.init_collapse_state()
	for i in range(12):
		CS.tick(st6, 1.0, 0.0)
	var before := float(st6.stress)
	var iv: Dictionary = CS.intervene(st6, 0.3)
	check(bool(iv.get("ok", false)), "intervene_ok")
	check(float(st6.stress) < before, "intervene_reduces:%.2f->%.2f" % [before, float(st6.stress)])
	check(str(iv.state) in CS.STATES, "intervene_state_valid")

	# 9. 崩溃后不可干预
	var st7: Dictionary = CS.init_collapse_state()
	st7["state"] = "collapsed"
	var iv2: Dictionary = CS.intervene(st7, 0.5)
	check(not bool(iv2.get("ok", true)), "cannot_intervene_collapsed")
	check(str(iv2.get("reason", "")) == "already_collapsed", "reason_correct")

	# 10. 触发
	var st8: Dictionary = CS.init_collapse_state()
	var tg: Dictionary = CS.trigger(st8, 0.8)
	check(bool(tg.get("ok", false)), "trigger_ok")
	check(float(st8.stress) >= 0.78, "trigger_adds_stress:%.2f" % float(st8.stress))
	check(str(st8.state) == "critical", "trigger_to_critical:%s" % str(st8.state))

	# 11. 恢复
	var st9: Dictionary = CS.init_collapse_state()
	st9["state"] = "collapsed"
	st9["stress"] = 1.3
	var rc: Dictionary = CS.recover(st9, 0.6)
	check(bool(rc.get("ok", false)), "recover_ok")
	check(str(st9.state) == "critical", "recover_to_critical:%s" % str(st9.state))

	# 12. 可观察前兆
	var st10: Dictionary = CS.init_collapse_state()
	st10["state"] = "warning"
	var obs: Array = CS.observable(st10, "denial")
	check(obs.size() > 0, "warning_observable:%d" % obs.size())
	# stable 无可观察
	var st11: Dictionary = CS.init_collapse_state()
	check(CS.observable(st11, "denial").is_empty(), "stable_no_observable")

	# 13. 每个阶段的可观察不同
	var w: Array = CS.observable({"state": "warning"}, "splitting")
	var c: Array = CS.observable({"state": "critical"}, "splitting")
	var cl: Array = CS.observable({"state": "collapsed"}, "splitting")
	check(w.size() > 0 and c.size() > 0 and cl.size() > 0, "all_phases_have_observable")
	check(str(w[0]) != str(c[0]), "warning_differs_critical")

	# 14. 引导：触发与修复
	var g: Dictionary = CS.guidance("denial")
	check(str(g.get("trigger", "")) != "", "has_trigger")
	check(str(g.get("repair", "")) != "", "has_repair")

	# 15. observe：只给信号不给数值
	var person := {
		"id": "p1", "name": "甲",
		"defense_state": {"active": {"denial": {"intensity": 0.8,
			"collapse": {"state": "critical", "stress": 0.85, "age_in_state": 3, "episodes": 0}}}}
	}
	var ob: Dictionary = CS.observe(person)
	check((ob.signals as Array).size() == 1, "observe_one_signal")
	var text := JSON.stringify(ob)
	check(not text.contains("0.85"), "observe_no_stress_value")
	check(not text.contains("stress"), "observe_no_stress_key")
	check(str((ob.get("signals", []) as Array)[0].state_hint) != "", "observe_has_hint")

	# 16. tick_person 推进所有活跃防御
	var person2 := {
		"id": "p2", "name": "乙",
		"defense_state": {"active": {"denial": {"intensity": 1.0}, "projection": {"intensity": 1.0}}}
	}
	CS.init_person(person2)
	var changes: Array = []
	for i in range(20):
		changes.append_array(CS.tick_person(person2, 0.0))
	check(changes.size() > 0, "tick_person_changes:%d" % changes.size())

	# 17. 状态只能单向推进（不能自动从 collapsed 回到 stable）
	var st12: Dictionary = CS.init_collapse_state()
	st12["state"] = "collapsed"
	CS.tick(st12, 0.1, 0.0)
	check(str(st12.state) == "collapsed", "collapsed_stays")

	print("CS_SUMMARY_JSON ", JSON.stringify({
		"states": CS.STATES,
		"patterns": CS.COLLAPSE_PATTERNS.size(),
		"st5_state": st5.state,
		"st5_episodes": st5.episodes,
	}))
	print("CS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("CS FAILS | ", JSON.stringify(failures.slice(0, 6)))
	quit(0 if failures.is_empty() else 1)