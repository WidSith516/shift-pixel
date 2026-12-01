extends SceneTree
## 游戏感探针：行动反馈脚本是否完整、按时间排序、每种结果都有明确反馈。
const GF = preload("res://game_feel.gd")
const FACTORY = preload("res://resident_factory.gd")
const DIRECTOR = preload("res://role_director.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("GF PASS | ", label)
	else:
		failures.append(label)
		printerr("GF FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var p: Dictionary = roster[0]

	# 1. 完成的任务：有移动、等待、工作、完成 4 类
	var script_done: Array = GF.task_script(p, "ration", Vector2(1, 2), 6.0, "completed")
	check(script_done.size() == 4, "completed_script_4_steps:%d" % script_done.size())
	var kinds: Dictionary = {}
	for s in script_done:
		kinds[str(s.kind)] = true
	check(kinds.has("move"), "has_move")
	check(kinds.has("wait"), "has_wait")
	check(kinds.has("work"), "has_work")
	check(kinds.has("done"), "has_done")

	# 2. 按时间排序
	var sorted_ok := true
	for i in range(1, script_done.size()):
		if float(script_done[i].at) < float(script_done[i-1].at):
			sorted_ok = false
	check(sorted_ok, "script_time_sorted")

	# 3. 每条都有文字与位置
	for s in script_done:
		check(str(s.text) != "", "step_has_text:%s" % str(s.kind))
		check((s.position as Array).size() == 2, "step_has_position:%s" % str(s.kind))

	# 4. 失败：有 fail 反馈且带原因
	var script_fail: Array = GF.task_script(p, "water", Vector2(0, 0), 6.0, "blocked", "没有滤材")
	var has_fail := false
	var fail_text := ""
	for s in script_fail:
		if str(s.kind) == "fail":
			has_fail = true
			fail_text = str(s.text)
	check(has_fail, "blocked_has_fail")
	check(fail_text.contains("没有滤材"), "fail_carries_reason")

	# 5. 部分完成：有 amber 色的 fail
	var script_partial: Array = GF.task_script(p, "archive", Vector2(0, 0), 6.0, "partial")
	var partial_kind := ""
	for s in script_partial:
		if str(s.kind) == "fail":
			partial_kind = str(s.color_key)
	check(partial_kind == "amber", "partial_is_amber_not_bad")

	# 6. 短缺脉冲
	var pulse: Dictionary = GF.shortage_pulse("food", 3)
	check(str(pulse.kind) == "shortage", "shortage_kind")
	check(float(pulse.intensity) > 0.0 and float(pulse.intensity) <= 1.0, "pulse_intensity:%.2f" % float(pulse.intensity))
	check(str(pulse.text).contains("不够"), "pulse_text")

	# 7. 拒绝脉冲
	var rp: Dictionary = GF.refuse_pulse("老许", "我不干。")
	check(str(rp.kind) == "refuse", "refuse_kind")
	check(str(rp.text).contains("老许"), "refuse_has_name")

	# 8. 整段汇总：8 人的反馈都进来，且排序
	var director = DIRECTOR.new()
	var capacity := {"ration": 2, "water": 2, "maintenance": 2, "archive": 2, "care": 2, "liaison": 1}
	var sched: Dictionary = director.schedule(roster, capacity, 0.0)
	var positions := {}
	var outcomes := {}
	for i in range(roster.size()):
		var pid := str(roster[i].id)
		positions[pid] = Vector2(float(i), float(i) * 0.5)
		outcomes[pid] = "completed" if i % 3 != 0 else "partial"
	var seg: Array = GF.segment_feedback(roster, sched, outcomes, positions, 6.0)
	check(seg.size() >= 12, "segment_has_events:%d" % seg.size())
	var seg_sorted := true
	for i in range(1, seg.size()):
		if float(seg[i].at) < float(seg[i-1].at):
			seg_sorted = false
	check(seg_sorted, "segment_sorted")
	var persons := {}
	for e in seg:
		persons[str(e.person_id)] = true
	check(persons.size() == 4, "all_persons_have_feedback:%d" % persons.size())

	print("GF SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)