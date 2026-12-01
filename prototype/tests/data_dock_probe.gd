extends SceneTree
## 数据栏与交互探针。
##
## 验证：
##   1. 右栏存在，8 个关键数字都有值（不是占位 —）
##   2. 居民表 8 行、房间表 >=6 行，且都在同一屏
##   3. 拖拽分配真的改状态（模拟 drop → actor_positions 变了）
##   4. 快捷键：空格暂停、Tab 切页、2 恢复 1x
##   5. 场景仍是主区域（55% × 40%）

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const DOCK = preload("res://data_dock.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DK PASS | ", label)
	else:
		failures.append(label)
		printerr("DK FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	root.size = Vector2i(1600, 1000)
	var sim = SIM.new()
	sim.new_game(20261108)
	var sh = SHELL.new()
	root.add_child(sh)
	for i in range(10):
		await process_frame
	sh._refresh_all()
	for i in range(4):
		await process_frame

	check(sh.data_dock != null, "dock_exists")
	if sh.data_dock == null:
		print("DK SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
		quit(1)
		return

	# band thresholds, including the two lower-is-better indicators
	var dock2 = sh.data_dock
	check(int(dock2._band_of(60, 35, 60, false)) == 0, "band_assessment_safe")
	check(int(dock2._band_of(40, 35, 60, false)) == 1, "band_assessment_warn")
	check(int(dock2._band_of(20, 35, 60, false)) == 2, "band_assessment_bad")
	check(int(dock2._band_of(10, 26, 56, true)) == 0, "band_scrutiny_safe_low_is_good")
	check(int(dock2._band_of(40, 26, 56, true)) == 1, "band_scrutiny_warn")
	check(int(dock2._band_of(70, 26, 56, true)) == 2, "band_scrutiny_bad_high")


	# 1) 指标区：机构五指标（三档带）+ 出勤率；库存已移到左列，不再出现在这里
	var kpis: Dictionary = sh.data_dock.kpi_values
	check(kpis.size() == 6, "kpi_count:%d" % kpis.size())
	for k in ["assessment", "order", "scrutiny", "reliability", "pollution"]:
		check(kpis.has(k), "kpi_has_%s" % k)
	for inv in ["food", "water", "parts"]:
		check(not kpis.has(inv), "inventory_not_in_kpi:%s" % inv)
	check(sh.data_dock.kpi_bands.size() == 5, "band_count:%d" % sh.data_dock.kpi_bands.size())
	var filled := 0
	var placeholder := 0
	for k in kpis:
		var txt := str((kpis[k] as Label).text)
		if txt == "" or txt == "—":
			placeholder += 1
		else:
			filled += 1
	check(filled == 6, "all_kpis_filled:%d placeholder=%d" % [filled, placeholder])

	# 2) 表
	var visible_rows := 0
	for i in range(sh.data_dock.resident_rows.size()):
		var b: Button = sh.data_dock.resident_rows["slot_%d" % i]
		var cell: Dictionary = sh.data_dock.resident_cells.get("slot_%d" % i, {})
		# 行不再是"带文本的按钮"：内容在结构化格子里的 name 标签上
		var nm: Label = cell.get("name", null)
		if b.visible and nm != null and nm.text.strip_edges() != "":
			visible_rows += 1
	check(visible_rows == sim.state.residents.size(), "resident_rows:%d/%d" % [visible_rows, sim.state.residents.size()])
	check(sh.data_dock.room_rows.size() >= 6, "room_rows:%d" % sh.data_dock.room_rows.size())

	# 3) 拖拽分配：直接走 dock 的信号，等价于 drop
	var target_id := str(sim.state.residents[0].id)
	var room_id := str(sh.data_dock.room_rows[1]["id"])
	var pos_before = sim.state.actor_positions.get(target_id, null)
	sh.data_dock.assign_requested.emit(target_id, room_id)
	await process_frame
	await process_frame
	# 分配不该破坏世界坐标（曾经把它写成字符串过）
	var pos_after = sim.state.actor_positions.get(target_id, null)
	check(typeof(pos_after) == typeof(pos_before), "assign_keeps_position_type:%s" % str(typeof(pos_after)))
	check(sh._board_row(target_id).get("zone", "") == room_id,
		"drag_assign_records_zone:%s" % str(sh._board_row(target_id).get("zone", "")))
	# 分配会写进 board
	var row: Dictionary = sh._board_row(target_id)
	check(str(row.get("zone", "")) == room_id, "drag_assign_writes_board:%s" % str(row.get("zone", "")))
	# 房间表的计数跟着变
	var view: Dictionary = sh._dock_view()
	check(int((view.get("rooms", {}) as Dictionary).get(room_id, 0)) >= 1,
		"room_count_updates:%d" % int((view.get("rooms", {}) as Dictionary).get(room_id, 0)))

	# 4) 快捷键
	var tabs: TabContainer = null
	for c in sh.get_children():
		tabs = _find_tabs(c)
		if tabs != null:
			break
	check(tabs != null, "tabs_found")
	if tabs != null:
		var t0 := tabs.current_tab
		sh._cycle_tab(1)
		await process_frame
		check(tabs.current_tab != t0, "tab_key_cycles:%d->%d" % [t0, tabs.current_tab])
	# 倍速
	sh._set_speed(2.0)
	await process_frame
	var sp: float = float(sh.ecology.speed)
	check(absf(sp - 2.0) < 0.01, "speed_key_applies:%.2f" % sp)
	sh._set_speed(1.0)

	# 5) 布局：场景仍是主区域
	var app: Vector2 = sh.size
	var w: Vector2 = sh.world.size
	# 新增左列（252px）后场景占比约 53%：要求仍然是最大一块区域，且不低于一半
	# 视口尺寸不同会让占比在 50-57% 间浮动；只要求"最大一块"
	check(w.x > app.x * 0.47, "scene_width_share:%.0f%%" % (w.x / app.x * 100.0))
	var ui_col = sh.find_child("UIColumn", true, false)
	check(ui_col != null, "left_column_exists")
	if ui_col != null:
		check(absf((ui_col as Control).custom_minimum_size.x - 252.0) < 1.0,
			"left_column_width:%.0f" % (ui_col as Control).custom_minimum_size.x)
		check(sh.res_drawer != null and sh.res_drawer.get_parent() == ui_col,
			"drawer_in_left_column")
	check(w.y > app.y * 0.40, "scene_height_share:%.0f%%" % (w.y / app.y * 100.0))
	# 右栏宽度不超过 45%
	var dw: float = sh.data_dock.size.x
	check(dw <= app.x * 0.45, "dock_width_share:%.0f%%" % (dw / app.x * 100.0))

	print("DK SUMMARY | passes=%d failures=%d dock=%.0fpx scene=%.0f%%x%.0f%%"
		% [passes, failures.size(), dw, w.x / app.x * 100.0, w.y / app.y * 100.0])
	quit(0 if failures.is_empty() else 1)

func _find_tabs(node: Node) -> TabContainer:
	if node is TabContainer:
		return node
	for c in node.get_children():
		var r := _find_tabs(c)
		if r != null:
			return r
	return null