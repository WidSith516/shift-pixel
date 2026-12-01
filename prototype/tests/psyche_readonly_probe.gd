extends SceneTree
## 心理侧栏只读契约：查看只呈现有来源材料，不改变居民持久模拟状态。
const PANEL = preload("res://psyche_panel.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PSYSAFE PASS | ", label)
	else:
		failures.append(label)
		printerr("PSYSAFE FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var factory = FACTORY.new()
	factory.setup(20261108)
	var roster: Array = factory.make_roster(2, 20261108)
	var resident_before: Array = roster.duplicate(true)
	var reports: Array = [
		{"turn": 3, "source": "居民甲 / 领取反馈", "kind": "self", "text": "我没收到那份水。", "people": [str(roster[0].id)], "basis": "本人反馈", "limit": "不能说明所有人的领取情况。"},
		{"turn": 3, "source": "配给台", "kind": "inventory", "text": "登记数量与本人反馈不符。", "people": [str(roster[0].id)], "basis": "物资登记", "limit": "登记不等于送达。"},
	]
	var state := {"reports": reports}
	var panel = PANEL.new()
	panel.sidebar_mode = true
	panel.setup(roster, state)
	root.add_child(panel)
	for i in range(4):
		await process_frame
	var first_id: String = str(roster[0].id)
	check(panel._obs_rt.text.contains("居民甲 / 领取反馈"), "actual_source_label_visible")
	check(panel._obs_rt.text.contains("本人反馈"), "basis_visible")
	check(panel._obs_rt.text.contains("不能说明所有人的领取情况"), "limitation_visible")
	check(panel._obs_rt.text.contains("第 3"), "turn_visible")
	check(panel._talk_rt != null and panel._talk_rt.text.is_empty(), "no_fabricated_dialogue")
	check(not panel._status_label.text.contains("激活强度") and not panel._status_label.text.contains("分析"), "no_internal_strength_or_analysis_score")
	var after_open: Array = roster.duplicate(true)
	panel._ask("recent")
	panel._ask("relation")
	panel._analyze()
	check(roster == after_open, "legacy_interaction_calls_are_read_only")
	panel._select(1)
	panel._select(0)
	panel.queue_free()
	await process_frame
	var reopened = PANEL.new()
	reopened.sidebar_mode = true
	reopened.setup(roster, state)
	root.add_child(reopened)
	for j in range(3):
		await process_frame
	check(roster == resident_before, "viewing_and_reopening_preserves_resident_state")
	check(reopened._obs_rt.text.contains("居民甲 / 领取反馈"), "reopen_reloads_persistent_source_report")
	print("PSYSAFE SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
