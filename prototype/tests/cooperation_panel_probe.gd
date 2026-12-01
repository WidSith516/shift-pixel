extends SceneTree
## 协作面板探针：实例化、防御展示、应对切换、结果变化。
const PANEL = preload("res://cooperation_panel.gd")
const FACTORY = preload("res://resident_factory.gd")
const COOP = preload("res://cooperation_layer.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("COP PASS | ", label)
	else:
		failures.append(label)
		printerr("COP FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)

	var panel = PANEL.new()
	panel.setup(roster)
	root.add_child(panel)
	await process_frame
	check(panel.get_child_count() > 0, "panel_builds")
	check(panel._a_opt != null and panel._a_opt.item_count == 8, "a_list:%d" % (panel._a_opt.item_count if panel._a_opt else -1))
	check(panel._b_opt != null and panel._b_opt.item_count == 8, "b_list")
	check(panel._canvas != null, "canvas_exists")
	check(not panel._current.is_empty(), "current_computed")
	check(panel._current.has("info_accuracy"), "has_info_accuracy")
	check(panel._current.has("blockers"), "has_blockers")
	check(panel._detail.text.length() > 20, "detail_text:%d" % panel._detail.text.length())
	check(panel._result.text.length() > 10, "result_text")

	# 每个角色都被种了防御
	var seeded := 0
	for p in roster:
		if p.has("defense_state") and not (p.defense_state.get("active", {}) as Dictionary).is_empty():
			seeded += 1
	check(seeded == 8, "all_seeded:%d" % seeded)

	# 切换人
	panel._a_opt.select(2)
	panel._a_opt.emit_signal("item_selected", 2)
	await process_frame
	check(panel._current.has("info_accuracy"), "switch_a_ok")

	# 切换应对：有效应对应提升准确度
	var base_acc := float(panel._current.get("info_accuracy", 0.0))
	var idx := -1
	for i in range(panel._approach_opt.item_count):
		if panel._approach_opt.get_item_text(i) == "给具体任务":
			idx = i
			break
	check(idx > 0, "found_approach:%d" % idx)
	if idx > 0:
		panel._approach_opt.select(idx)
		panel._approach_opt.emit_signal("item_selected", idx)
		await process_frame
		var with_acc := float(panel._current.get("info_accuracy", 0.0))
		check(with_acc >= base_acc, "approach_affects:%.2f>=%.2f" % [with_acc, base_acc])

	# 协作层总览可用
	var ov: Array = COOP.overview()
	check(ov.size() >= 18, "overview:%d" % ov.size())
	# 每个都有 block_kind
	var with_block := 0
	for e in ov:
		if str(e.block_kind) != "":
			with_block += 1
	check(with_block >= 18, "all_block_kinds:%d" % with_block)

	print("COP_SUMMARY_JSON ", JSON.stringify({
		"residents": roster.size(),
		"seeded": seeded,
		"info_accuracy": panel._current.get("info_accuracy", 0),
	}))
	print("COP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)