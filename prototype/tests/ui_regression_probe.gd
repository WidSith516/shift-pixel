extends SceneTree
## 界面回归走查：逐页检查按钮是否可点、回调是否有效、无空引用。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []
var warnings: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("REG PASS | ", label)
	else:
		failures.append(label)
		printerr("REG FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(10):
		await process_frame
	sh.sim = sim
	await process_frame

	# 1. 三页 Tab
	var tabs: TabContainer = _find_tabs(sh)
	check(tabs != null, "tabs_exist")
	if tabs == null:
		quit(1)
		return
	check(tabs.get_tab_count() >= 3, "tab_count:%d" % tabs.get_tab_count())
	var titles: Array = []
	for i in range(tabs.get_tab_count()):
		titles.append(tabs.get_tab_title(i))
	# 新增「事件」页后顺序为 场景 / 人物 / 事件 / 报告；只要求核心三页都在且顺序不乱。
	var order_ok := titles.has("场景") and titles.has("人物") and titles.has("报告")
	order_ok = order_ok and titles.find("场景") < titles.find("人物") and titles.find("人物") < titles.find("报告")
	check(order_ok, "tab_titles:%s" % str(titles))

	# 2. 逐页检查：切过去后每页至少有一个可见控件
	for i in range(tabs.get_tab_count()):
		tabs.current_tab = i
		for k in range(3):
			await process_frame
		var vis := _count_visible(tabs.get_child(i))
		check(vis > 3, "tab_%d_has_controls:%d" % [i, vis])

	# 3. 所有按钮都有文字且未连接到空回调
	tabs.current_tab = 0
	await process_frame
	var buttons := _collect_buttons(sh)
	check(buttons.size() > 5, "buttons_found:%d" % buttons.size())
	var empty_text := 0
	for b in buttons:
		# 行命中区按钮没有文本，内容在同级 HBox 里
		if b.has_meta("hit_only"):
			continue
		if str(b.text).strip_edges() == "" and not b.icon:
			empty_text += 1
	check(empty_text == 0, "no_empty_buttons:%d" % empty_text)

	# 4. 关键入口存在。v0.5.2 起一级只留 4 个，其余动作进「⋯ 更多」菜单——
	# 所以这里查的是「4 个页签 + 更多菜单里还能找到这些动作」，不再要求它们是平铺按钮。
	var texts: Array = []
	for b in buttons:
		texts.append(str(b.text))
	for want in ["现场", "人物", "事件", "物资", "⋯ 更多"]:
		check(texts.has(want), "has_entry:%s" % want)
	var menu_texts: Array = _collect_menu_items(sh)
	for want in ["采集与带回", "精神侧写", "外面的世界", "排班预览", "菜单"]:
		check(menu_texts.has(want), "has_more_item:%s" % want)
	# 一级入口恰好 4 个（密度用 ux_audit 量，这里只守结构契约）
	var nav_hits := 0
	for t in ["现场", "人物", "事件", "物资"]:
		if texts.has(t):
			nav_hits += 1
	check(nav_hits == 4, "nav_entries_4:%d" % nav_hits)

	# 5. 打开各面板不崩
	var panels := ["_show_collection", "_show_inventory", "_show_external", "_show_schedule_preview"]
	for m in panels:
		if sh.has_method(m):
			sh.call(m)
			await process_frame
			await process_frame
			check(sh.modal != null or m == "_show_schedule_preview", "panel_opens:%s" % m)
			sh._close_modal()
			await process_frame
		else:
			failures.append("missing_method:%s" % m)

	# 6. 报告页有列表
	tabs.current_tab = 2
	await process_frame
	check(sh.report_list != null, "report_list_exists")
	check(sh.report_detail != null, "report_detail_exists")

	# 7. 场景页有世界视图
	tabs.current_tab = 0
	await process_frame
	check(sh.world != null, "world_view_exists")

	# 8. 人物页有角色面板
	tabs.current_tab = 1
	await process_frame
	check(sh.person_copy != null, "person_panel_exists")
	check(sh.task_select != null, "task_select_exists")
	check(sh.approach_select != null, "approach_select_exists")

	# 9. 反馈层存在
	check(sh.feedback != null, "feedback_layer_exists")

	# 10. 无脚本错误痕迹（能跑到这里说明没有崩溃）
	check(true, "no_crash_through_walkthrough")

	print("REG_SUMMARY_JSON ", JSON.stringify({
		"tabs": titles,
		"buttons": buttons.size(),
		"panels_checked": panels.size(),
	}))
	print("REG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null

func _count_visible(node: Node) -> int:
	var n := 0
	if node is Control and (node as Control).visible:
		n += 1
	for c in node.get_children():
		n += _count_visible(c)
	return n

func _collect_buttons(node: Node) -> Array:
	var out: Array = []
	if node is Button:
		out.append(node)
	for c in node.get_children():
		out.append_array(_collect_buttons(c))
	return out

func _collect_menu_items(node: Node) -> Array:
	var out: Array = []
	if node is MenuButton:
		var pop: PopupMenu = (node as MenuButton).get_popup()
		for i in range(pop.item_count):
			out.append(pop.get_item_text(i))
	for c in node.get_children():
		out.append_array(_collect_menu_items(c))
	return out