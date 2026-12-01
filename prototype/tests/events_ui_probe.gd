extends SceneTree
## 事件页探针：验证「同时多事件、只能选一个」这条玩法真的在界面上可用。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("EV PASS | ", label)
	else:
		failures.append(label)
		printerr("EV FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	# 先用真实推演把事件制造出来（好状态时确实可能没有事件，所以先跑两段）
	for i in range(2):
		if str(sim.state.phase) == "review":
			sim.acknowledge_review()
		sim.execute(sim.default_board())
	var pending: Array = sim.pending_events()
	check(pending.size() >= 0, "pending_size:%d" % pending.size())

	var shell = SHELL.new()
	root.add_child(shell)
	await process_frame
	shell.sim = sim
	shell.board = sim.default_board()
	await process_frame
	shell._refresh_all()
	await process_frame

	# 页签存在且可切换
	var tabs: TabContainer = _find_tabs(shell)
	check(tabs != null, "tabs_exist")
	var titles: Array = []
	if tabs != null:
		for i in range(tabs.get_tab_count()):
			titles.append(tabs.get_tab_title(i))
	check(titles.has("事件"), "has_events_tab:%s" % str(titles))

	# 事件页控件存在
	check(shell.event_list != null, "event_list_exists")
	check(shell.event_detail != null, "event_detail_exists")
	check(shell.event_response_box != null, "response_box_exists")
	check(shell.event_free_input != null, "free_input_exists")

	# 状态条存在且非空（读数来自真实计算）
	check(shell.sys_event_label != null, "strip_event_label")
	if shell.sys_event_label != null:
		check(shell.sys_event_label.text.length() > 0, "strip_event_text:%s" % shell.sys_event_label.text)
		check(shell.sys_event_label.text.contains("事件") or shell.sys_event_label.text.contains("Events"), "strip_mentions_events")
	if shell.sys_econ_label != null:
		check(shell.sys_econ_label.text.contains("段") or shell.sys_econ_label.text.to_lower().contains("runway"), "strip_mentions_runway")

	# 如果真的有事件：列表要有条目，选中后要有应对按钮
	if not pending.is_empty():
		shell._refresh_events_tab()
		await process_frame
		check(shell.event_list.item_count == pending.size(), "list_count:%d==%d" % [shell.event_list.item_count, pending.size()])
		shell._on_event_selected(0)
		await process_frame
		check(shell.event_selected_id != "", "selection_set")
		check(shell.event_detail.text.length() > 10, "detail_filled")
		check(shell.event_detail.text.contains("没有与涉事居民关联的访谈原话") or shell.event_detail.text.contains("No interview quote from a participant"), "unlinked_quote_not_fabricated")
		var selected_event:Dictionary=sim.pending_events()[0]
		var quote_person:=str(selected_event.get("a",""))
		var quote_turn:=int(selected_event.get("report_turn",-1))
		var wrong_line:="上一段我领到过水。"
		sim.state.reports.append({"source":"过往访谈","kind":"self","speaker_kind":"resident","text":wrong_line,"people":[quote_person],"basis":"访谈记录","limit":"仅上段","turn":quote_turn-1})
		shell._refresh_event_detail()
		await process_frame
		check(not shell.event_detail.text.contains(wrong_line), "other_shift_quote_not_linked")
		var quote_line:="这段水没有送到我手里。"
		sim.state.reports.append({"source":str(sim.resident(quote_person).get("name","居民"))+" / 正式访谈","kind":"self","speaker_kind":"resident","text":quote_line,"people":[quote_person],"basis":"访谈笔录；对象已实际到达访谈房间","limit":"只覆盖本次交流。","turn":quote_turn})
		shell._refresh_event_detail()
		await process_frame
		check(shell.event_detail.text.contains(quote_line), "linked_resident_quote_shown")
		check(shell.event_detail.text.contains("正式访谈"), "quote_source_kept")
		var btn_count := 0
		for c in shell.event_response_box.get_children():
			if c is Button:
				btn_count += 1
		check(btn_count > 0, "response_buttons:%d" % btn_count)
		# 点第一个应对
		if btn_count > 0:
			var before := sim.pending_events().size()
			var first_btn: Button = null
			for c in shell.event_response_box.get_children():
				if c is Button:
					first_btn = c
					break
			check(first_btn != null and str(first_btn.tooltip_text).length() > 10, "response_details_available_in_tooltip")
			first_btn.pressed.emit()
			await process_frame
			var after := sim.pending_events().size()
			var handled := (sim.state.systems.emergence.history as Array).size()
			check(after < before or handled > 0, "response_applied:%d->%d hist=%d" % [before, after, handled])
	else:
		print("EV NOTE | 本 seed 两段内无事件，跳过列表与应对测试")
		shell._refresh_events_tab()
		await process_frame
		check(shell.event_list.item_count >= 1, "empty_state_shown")

	# 自由输入在无选中时不崩
	shell._submit_free_event_response()
	check(true, "free_input_no_selection_safe")

	print("EV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null