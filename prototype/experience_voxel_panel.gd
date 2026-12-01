extends Control
## 体素经验图谱：只呈现存档经历、行为回执与关系材料。
const ROOT_VIEW = preload("res://psyche_root_view.gd")
const LAYOUT = preload("res://experience_voxel_layout.gd")
const ATLAS = preload("res://experience_atlas.gd")
const THEME = preload("res://ui_theme.gd")

signal closed
signal graph_expanded

var sim
var person_id := ""
var source_data: Dictionary = {}
var active_branch := ""
var selected_id := ""
var selected_part := ""
var expand_sources := false
var selected_turn := 0
var view
var viewport: SubViewport
var graph_holder: SubViewportContainer
var detail: RichTextLabel
var branch_hint: Label
var root_title: Label
var guide_label: Label
var turn_slider: HSlider
var turn_label: Label
var resident_picker: OptionButton
var branch_buttons: Dictionary = {}
var guide_step := 0

func setup(simulation, resident_id: String) -> void:
	sim = simulation
	person_id = resident_id
	selected_turn = int(sim.state.get("turn", 0)) if sim != null else 0

func _ready() -> void:
	THEME.apply(self)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	_rebuild()

func _label(text: String, size: int = 14, color: Color = Color("e1e3d6")) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", color)
	return l

func _button(text: String, callback: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size.y = 42
	b.pressed.connect(callback)
	return b

func _rich() -> RichTextLabel:
	var r := RichTextLabel.new()
	r.bbcode_enabled = true
	r.scroll_active = true
	r.fit_content = false
	r.add_theme_font_size_override("normal_font_size", 14)
	return r

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 16)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(scroll)
	var root := VBoxContainer.new()
	root.custom_minimum_size = Vector2(730, 820)
	root.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root.add_theme_constant_override("separation", 8)
	scroll.add_child(root)

	var head := HBoxContainer.new()
	root.add_child(head)
	root_title = _label("体素经验图谱", 22, Color("e1d4b2"))
	head.add_child(root_title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	resident_picker = OptionButton.new()
	resident_picker.custom_minimum_size = Vector2(170, 42)
	for resident in sim.state.get("residents", []):
		resident_picker.add_item(str(resident.get("name", "居民")))
		resident_picker.set_item_metadata(resident_picker.item_count - 1, str(resident.get("id", "")))
		if str(resident.get("id", "")) == person_id:
			resident_picker.select(resident_picker.item_count - 1)
	resident_picker.item_selected.connect(_on_resident_selected)
	head.add_child(resident_picker)
	head.add_child(_button("返回人物", func(): closed.emit()))
	var explanation := _label("根块对应一名居民。经历、行为、关系各自成枝；颜色只分材料类别，不是情绪或人格分数。", 13, Color("9bafad"))
	explanation.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	root.add_child(explanation)
	guide_label = _label("第 1 步：选择经历、行为或关系主枝。", 13, Color("d9b983"))
	root.add_child(guide_label)
	var branch_row := HBoxContainer.new()
	branch_row.add_theme_constant_override("separation", 8)
	root.add_child(branch_row)
	for key in ["experience", "behavior", "relationship"]:
		var label: String = str({"experience": "经历", "behavior": "行为", "relationship": "关系"}[key])
		var button := _button(label, _choose_branch.bind(key))
		button.custom_minimum_size.x = 118
		branch_buttons[key] = button
		branch_row.add_child(button)
	branch_hint = _label("点击体素主枝可展开子块；拖动旋转，滚轮缩放。", 12, Color("9bafad"))
	branch_row.add_child(branch_hint)

	var split := HSplitContainer.new()
	split.split_offset = 420
	split.custom_minimum_size.y = 430
	root.add_child(split)
	var graph_frame := PanelContainer.new()
	graph_frame.custom_minimum_size = Vector2(400, 420)
	split.add_child(graph_frame)
	graph_holder = SubViewportContainer.new()
	graph_holder.stretch = false
	graph_holder.mouse_filter = Control.MOUSE_FILTER_STOP
	graph_holder.custom_minimum_size = Vector2(390, 400)
	graph_frame.add_child(graph_holder)
	viewport = SubViewport.new()
	viewport.size = Vector2i(420, 400)
	viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	viewport.handle_input_locally = true
	graph_holder.add_child(viewport)
	view = ROOT_VIEW.new()
	viewport.add_child(view)
	view.node_picked.connect(_on_node_picked)
	graph_holder.resized.connect(_resize_viewport)

	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 285
	split.add_child(right)
	right.add_child(_label("块详情 / 来源 / 边界", 17, Color("a4c6a8")))
	detail = _rich()
	detail.custom_minimum_size = Vector2(270, 300)
	detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(detail)
	right.add_child(_button("展开 / 收起来源与边界块", _toggle_sources))
	right.add_child(_button("收回到根块", _back_to_root))

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 8)
	root.add_child(time_row)
	time_row.add_child(_label("段落回看", 13, Color("d9b983")))
	turn_slider = HSlider.new()
	turn_slider.min_value = 0
	turn_slider.max_value = maxi(1, _latest_turn())
	turn_slider.step = 1
	turn_slider.value = selected_turn
	turn_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	turn_slider.value_changed.connect(_on_turn_changed)
	time_row.add_child(turn_slider)
	turn_label = _label("第 %d 段" % selected_turn, 13, Color("e1e3d6"))
	time_row.add_child(turn_label)

func _resize_viewport() -> void:
	if graph_holder == null or viewport == null or graph_holder.size.x < 2.0 or graph_holder.size.y < 2.0:
		return
	viewport.size = Vector2i(maxi(1, int(graph_holder.size.x)), maxi(1, int(graph_holder.size.y)))

func _latest_turn() -> int:
	if sim == null:
		return 0
	var latest := int(sim.state.get("turn", 0))
	for row in sim.state.get("journal", []):
		latest = maxi(latest, int((row as Dictionary).get("turn", 0)))
	return latest

func _on_resident_selected(index: int) -> void:
	person_id = str(resident_picker.get_item_metadata(index))
	active_branch = ""
	selected_id = ""
	selected_part = ""
	expand_sources = false
	selected_turn = _latest_turn()
	turn_slider.set_value_no_signal(selected_turn)
	_rebuild()

func _on_turn_changed(value: float) -> void:
	selected_turn = int(round(value))
	active_branch = ""
	selected_id = ""
	selected_part = ""
	expand_sources = false
	_rebuild()

func _choose_branch(key: String) -> void:
	active_branch = "" if active_branch == key else key
	selected_id = ""
	selected_part = ""
	expand_sources = false
	if active_branch != "":
		guide_step = maxi(guide_step, 1)
	_rebuild()

func _toggle_sources() -> bool:
	if selected_id.is_empty():
		return false
	expand_sources = not expand_sources
	if expand_sources:
		guide_step = 3
		graph_expanded.emit()
	_rebuild()
	return expand_sources

func _back_to_root() -> void:
	active_branch = ""
	selected_id = ""
	selected_part = ""
	expand_sources = false
	_rebuild()

func _snapshot_for_turn() -> Dictionary:
	var snapshot: Dictionary = sim.state.duplicate(true)
	var reports: Array = []
	for row in sim.state.get("journal", []):
		var turn := int((row as Dictionary).get("turn", 0))
		if turn <= selected_turn:
			reports.append_array((row as Dictionary).get("reports", []))
	snapshot["reports"] = reports
	snapshot["turn"] = selected_turn
	var events: Array = []
	var ordinal := 0
	for report in reports:
		var r: Dictionary = report
		var people: Array = r.get("people", [])
		if not people.has(person_id):
			continue
		ordinal += 1
		var kind := str(r.get("kind", "action"))
		if kind not in ["relation", "conflict", "refusal", "blocked", "action", "queue", "encounter"]:
			kind = "action"
		events.append({"id": "journal_%d_%d" % [int(r.get("turn", 0)), ordinal],
			"turn": int(r.get("turn", 0)), "time": float(r.get("turn", 0)) * 3600.0,
			"kind": kind, "people": people, "text": str(r.get("text", "")),
			"source": str(r.get("source", "")), "basis": str(r.get("basis", "")),
			"limit": str(r.get("limit", ""))})
	snapshot["scene_events"] = events
	return snapshot

func _rebuild() -> void:
	if sim == null or view == null:
		return
	var snapshot := _snapshot_for_turn()
	source_data = ATLAS.new().build(snapshot, person_id)
	var person: Dictionary = sim.resident(person_id)
	root_title.text = "%s · 体素经验图谱" % str(person.get("name", "居民"))
	turn_label.text = "开局" if selected_turn <= 0 else "第 %d 段" % selected_turn
	var voxel_spec: Dictionary = LAYOUT.new().build(source_data, active_branch, selected_id, expand_sources)
	view.build(voxel_spec)
	view.set_growth(1.0)
	branch_hint.text = "当前显示：根块与三条主枝" if active_branch.is_empty() else "当前主枝：%s%s" % [{"experience": "经历", "behavior": "行为", "relationship": "关系"}.get(active_branch, active_branch), " · 已展开来源块" if expand_sources else ""]
	for key in branch_buttons:
		var b: Button = branch_buttons[key]
		b.modulate = Color("fff0c8") if key == active_branch else Color.WHITE
	if active_branch.is_empty():
		guide_label.text = "第 1 步：选择经历、行为或关系主枝。"
	elif selected_id.is_empty():
		guide_label.text = "第 2 步：点一个子块，查看具体材料。"
	elif not expand_sources:
		guide_label.text = "第 3 步：再点同一块，展开来源与解释边界。"
	else:
		guide_label.text = "已完成：来源与解释边界已展开。"
	_render_detail()

func _on_node_picked(node_id: String, _kind: String, _label: String) -> void:
	if node_id == "voxel_root":
		_back_to_root()
		return
	if node_id.begins_with("branch_"):
		_choose_branch(node_id.trim_prefix("branch_"))
		return
	if node_id.ends_with("__source") or node_id.ends_with("__limit"):
		selected_part = "source" if node_id.ends_with("__source") else "limit"
		selected_id = node_id.trim_suffix("__source").trim_suffix("__limit")
		expand_sources = true
		guide_step = 3
		_render_detail()
		return
	if selected_id == node_id and not expand_sources:
		expand_sources = true
		guide_step = 3
		graph_expanded.emit()
		_rebuild()
		return
	selected_id = node_id
	selected_part = ""
	expand_sources = false
	for raw in source_data.get("nodes", []):
		var node: Dictionary = raw
		if str(node.get("id", "")) == node_id:
			var branch := LAYOUT.new()._branch_for_node(node_id, _atlas_by_id(), str(source_data.get("root", "")))
			if branch != "":
				active_branch = branch
			break
	guide_step = maxi(guide_step, 2)
	guide_label.text = "第 3 步：再点同一块，展开来源与解释边界。"
	_render_detail()

func _atlas_by_id() -> Dictionary:
	var result: Dictionary = {}
	for raw in source_data.get("nodes", []):
		var node: Dictionary = raw
		result[str(node.get("id", ""))] = node
	return result

func _render_detail() -> void:
	if detail == null:
		return
	if selected_id.is_empty():
		detail.text = "[font_size=20][color=#e1d4b2]根块[/color][/font_size]\n\n选择“经历 / 行为 / 关系”主枝，或点击图中的主枝方块。\n\n[color=#9bafad]图谱只展示已进入存档的经历、真实行动和已记录关系。未知不会被补成性格，关系也不等于单一好感度。[/color]"
		return
	var found: Dictionary = {}
	for node in source_data.get("nodes", []):
		if str((node as Dictionary).get("id", "")) == selected_id:
			found = node
			break
	if found.is_empty():
		detail.text = "[color=#9bafad]已选择：%s[/color]" % selected_id
		return
	var title := str(found.get("label", "材料"))
	if selected_part == "source":
		detail.text = "[font_size=20][color=#e1d4b2]材料来源[/color][/font_size]\n\n" + str(found.get("source", "未知来源"))
		return
	if selected_part == "limit":
		detail.text = "[font_size=20][color=#d9b983]解释边界[/color][/font_size]\n\n来源：%s\n证据状态：%s\n\n%s\n\n共同出现不等于唯一因果；行为不等于固定人格。" % [str(found.get("source", "未知")), str(found.get("confidence", "未知")), str(found.get("detail", "未知不被补全。"))]
		return
	detail.text = "[font_size=20][color=#e1d4b2]%s[/color][/font_size]\n\n[color=#a4c6a8]材料类型[/color]  %s\n[color=#a4c6a8]来源[/color]  %s\n[color=#d9b983]证据状态[/color]  %s\n\n%s\n\n[color=#9bafad]解释边界[/color]\n%s" % [title, str(found.get("kind", "")), str(found.get("source", "未知")), str(found.get("confidence", "未知")), str(found.get("detail", "暂无详情。")), str(found.get("limit", "未知不被补全。"))]
