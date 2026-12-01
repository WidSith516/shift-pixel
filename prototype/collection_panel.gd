extends Control
## 采集任务面板：选人 → 选房间 → 选物品 → 容量预览 → 执行。
##
## 设计依据（用户确认）：
##  - 走 resource_system.plan_collection / execute_collection
##  - 显示路途风险、预计耗时、携带上限、会拿哪些堆
##  - 执行结果显示争抢/洒落/延误/变质

signal closed
signal collection_done(result: Dictionary)

const RES = preload("res://resource_system.gd")
const UITHEME = preload("res://ui_theme.gd")

var resource = null          # resource_system 实例
var residents: Array = []    # 名单
var manifest: Dictionary = {} # 房间图（拿房间名）

var _person_opt: OptionButton
var _room_opt: OptionButton
var _kind_opt: OptionButton
var _cap_label: Label
var _plan_rt: RichTextLabel
var _result_rt: RichTextLabel
var _exec_btn: Button
var _current_plan: Dictionary = {}

func setup(res_instance, roster: Array, room_manifest: Dictionary) -> void:
	resource = res_instance
	residents = roster
	manifest = room_manifest

func _ready() -> void:
	UITHEME.apply(self)
	_build()

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 22)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	margin.add_child(col)

	# 顶栏
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var title := Label.new()
	title.text = "采集"
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	head.add_child(_btn("关闭", func(): closed.emit()))

	# 选择区
	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 10)
	col.add_child(pick)

	pick.add_child(_label("谁去", 13))
	_person_opt = OptionButton.new()
	_person_opt.custom_minimum_size.x = 150
	for p in residents:
		_person_opt.add_item(str(p.name))
	_person_opt.item_selected.connect(func(i): _refresh_plan())
	pick.add_child(_person_opt)

	pick.add_child(_label("去哪", 13))
	_room_opt = OptionButton.new()
	_room_opt.custom_minimum_size.x = 170
	var rooms: Array = _collect_rooms()
	for r in rooms:
		_room_opt.add_item(str(r.label))
	_room_opt.set_meta("rooms", rooms)
	_room_opt.item_selected.connect(func(i): _refresh_plan())
	pick.add_child(_room_opt)

	pick.add_child(_label("拿什么", 13))
	_kind_opt = OptionButton.new()
	_kind_opt.custom_minimum_size.x = 130
	_kind_opt.add_item("全部")
	for k in ["food", "processed_food", "raw_food", "parts", "filter", "tool"]:
		_kind_opt.add_item(_kind_label(k))
	_kind_opt.set_meta("kinds", ["", "food", "processed_food", "raw_food", "parts", "filter", "tool"])
	_kind_opt.item_selected.connect(func(i): _refresh_plan())
	pick.add_child(_kind_opt)

	pick.add_child(_label("携带上限", 13))
	_cap_label = _label("8 kg", 13)
	pick.add_child(_cap_label)

	# 主体：左计划 / 右结果
	var body := HSplitContainer.new()
	body.split_offset = 560
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)
	left.add_child(_label("计划", 14))
	_plan_rt = RichTextLabel.new()
	_plan_rt.bbcode_enabled = true
	_plan_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_plan_rt.add_theme_font_size_override("normal_font_size", 14)
	left.add_child(_plan_rt)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(_label("结果", 14))
	_result_rt = RichTextLabel.new()
	_result_rt.bbcode_enabled = true
	_result_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_rt.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(_result_rt)

	# 底栏
	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 10)
	col.add_child(foot)
	_exec_btn = _btn("执行采集", _execute)
	_exec_btn.disabled = true
	foot.add_child(_exec_btn)
	foot.add_child(_label("风险越高越容易出岔子", 12))

	_refresh_plan()

func _collect_rooms() -> Array:
	var out: Array = []
	for room in manifest.get("rooms", []):
		var rid := str(room.get("id", ""))
		if rid == "":
			continue
		var count := 0
		if resource != null:
			count = resource.stacks_in_room(rid).size()
		if count <= 0:
			continue
		out.append({"id": rid, "label": "%s（%d 堆）" % [_room_label(rid), count]})
	return out

func _room_label(rid: String) -> String:
	var labels := {
		"dining_kitchen": "餐厨", "storage": "储物", "maintenance": "维护",
		"archive": "档案", "display": "展示", "maker": "制作", "lounge": "会客",
		"reading": "阅读", "movement": "活动", "common_court": "公共厅",
		"interview_a": "访谈 A", "interview_b": "访谈 B",
	}
	return str(labels.get(rid, rid))

func _kind_label(k: String) -> String:
	var labels := {
		"food": "即食", "processed_food": "加工食品", "raw_food": "食材",
		"parts": "零件", "filter": "滤材", "tool": "工具",
	}
	return str(labels.get(k, k))

func _refresh_plan() -> void:
	_result_rt.text = ""
	if resource == null or residents.is_empty():
		_plan_rt.text = "[color=#7f9390]没有名单或资源层。[/color]"
		_exec_btn.disabled = true
		return
	var rooms: Array = _room_opt.get_meta("rooms", [])
	if rooms.is_empty():
		_plan_rt.text = "[color=#7f9390]没有可采集的房间。[/color]"
		_exec_btn.disabled = true
		return
	var room_index := clampi(_room_opt.selected, 0, rooms.size() - 1)
	var room: Dictionary = rooms[room_index]
	var kinds: Array = _kind_opt.get_meta("kinds", [""])
	var kind := str(kinds[clampi(_kind_opt.selected, 0, kinds.size() - 1)])
	var person_index := clampi(_person_opt.selected, 0, residents.size() - 1)
	var person: Dictionary = residents[person_index]
	var capacity := 8.0

	_current_plan = resource.plan_collection(str(person.id), str(room.id), kind, capacity)
	var lines: Array = []
	lines.append("[color=#a4c6a8]%s → %s[/color]" % [str(person.name), str(room.label)])
	lines.append("")
	if not bool(_current_plan.get("ok", false)):
		var reason := str(_current_plan.get("reason", ""))
		var reason_labels := {"room_locked": "房间已限制进出", "no_matching_stack": "房间内没有符合条件的物资", "capacity_too_small": "携带容量不足"}
		lines.append("[color=#e1a28f]无法采集：%s[/color]" % str(reason_labels.get(reason, reason)))
		_exec_btn.disabled = true
		_plan_rt.text = "\n".join(lines)
		return
	lines.append("携带 %.2f / %.1f kg" % [float(_current_plan.get("carried_kg", 0.0)), capacity])
	lines.append("")
	lines.append("[color=#d9b983]会拿这些[/color]")
	var total := 0
	for pick in _current_plan.picked:
		var st: Dictionary = resource.stack_by_id(str(pick.stack_id))
		var fresh := float(st.get("freshness", 1.0))
		var bar := _bar(fresh)
		lines.append("  %s ×%d  %s 新鲜 %.0f%%" % [
			_kind_label(str(pick.kind)), int(pick.take), bar, fresh * 100.0])
		total += int(pick.take)
	lines.append("")
	lines.append("[color=#7f9390]共 %d 件 · 优先拿不新鲜的[/color]" % total)
	_plan_rt.text = "\n".join(lines)
	_exec_btn.disabled = false

func _execute() -> void:
	if not bool(_current_plan.get("ok", false)):
		return
	# 风险：房间越远、人越累越高
	var person_index := clampi(_person_opt.selected, 0, residents.size() - 1)
	var person: Dictionary = residents[person_index]
	var fatigue := float(person.get("fatigue", 30))
	var risk := clampf(0.08 + fatigue / 100.0 * 0.25, 0.05, 0.45)
	var hours := 1.5 + fatigue / 100.0 * 0.5
	var result: Dictionary = resource.execute_collection(_current_plan, hours, risk)
	if not bool(result.get("ok", false)):
		_refresh_plan()
		_result_rt.text = "[color=#e1a28f]采集未执行：房间权限或物资状态已改变。[/color]"
		return
	var lines: Array = []
	lines.append("[color=#a4c6a8]采集完成[/color]")
	lines.append("")
	var got := 0
	for h in result.get("harvested", []):
		var lost := int(h.get("lost", 0))
		got += int(h.amount) - lost
		lines.append("  %s ×%d%s" % [_kind_label(str(h.kind)), int(h.amount),
			("（途中损失 %d）" % lost) if lost > 0 else ""])
	lines.append("")
	var incident := str(result.get("incident", ""))
	if incident != "":
		var labels := {"contested": "被人争抢", "spill": "洒落破损", "delay": "延误", "spoiled_on_route": "途中变质"}
		lines.append("[color=#e1a28f]路途事件：%s[/color]" % str(labels.get(incident, incident)))
	else:
		lines.append("[color=#7f9390]一路顺利。[/color]")
	lines.append("")
	lines.append("实际带回 %d 件 · 耗时 %.1f 小时" % [got, hours])
	# 先刷新计划（会清空结果区），再写结果，否则结果被覆盖
	var room_rows: Array = _room_opt.get_meta("rooms", [])
	var room_index := clampi(_room_opt.selected, 0, room_rows.size() - 1)
	var room_row: Dictionary = room_rows[room_index] if not room_rows.is_empty() else {}
	result["room"] = str(room_row.get("id", ""))
	result["floor"] = int(room_row.get("floor", 1))
	collection_done.emit(result)
	_refresh_plan()
	_result_rt.text = "\n".join(lines)

func _bar(v: float) -> String:
	var filled := int(round(clampf(v, 0.0, 1.0) * 8.0))
	return "[" + "#".repeat(filled) + "-".repeat(8 - filled) + "]"

func _label(text: String, size: int = 13) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	return l

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b