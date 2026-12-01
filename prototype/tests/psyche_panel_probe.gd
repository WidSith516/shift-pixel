extends SceneTree
## 心理材料侧栏探针：只显示来源材料，不读取或修改隐藏心理状态。
const PANEL = preload("res://psyche_panel.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)
		printerr("PP FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(2, 20261108)
	var pid := str(roster[0].get("id", ""))
	var before: Array = roster.duplicate(true)
	var state := {"reports": [{"turn": 2, "source": "本人自述", "kind": "self", "text": "我这段没有收到水。", "people": [pid], "basis": "本人反馈", "limit": "不覆盖其他人的领取情况。"}], "journal": []}
	var panel = PANEL.new()
	panel.sidebar_mode = true
	panel.setup(roster, state)
	root.add_child(panel)
	await process_frame
	await process_frame
	check(panel.get_child_count() > 0, "panel_builds")
	check(panel._obs_rt != null, "source_view_exists")
	check(panel._obs_rt.text.contains("本人自述"), "source_label_visible")
	check(panel._obs_rt.text.contains("本人反馈"), "basis_visible")
	check(panel._obs_rt.text.contains("不覆盖其他人的领取情况"), "limit_visible")
	check(panel._obs_rt.text.contains("第 2"), "turn_visible")
	check(not panel._status_label.text.contains("激活强度"), "no_hidden_strength")
	check(panel._talk_rt.text.is_empty(), "no_fabricated_dialogue")
	panel._ask("recent")
	panel._analyze()
	check(roster == before, "legacy_interactions_do_not_change_state")
	print("PP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
