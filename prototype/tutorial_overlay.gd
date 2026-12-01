extends CanvasLayer

const CANVAS = preload("res://tutorial_overlay_canvas.gd")

var host
var guide
var canvas: Control
var card: PanelContainer
var title_label: Label
var body_label: Label
var progress_label: Label
var close_button: Button
var skip_button: Button
var advance_button: Button
var checkpoint_button: Button

func setup(owner, flow) -> void:
	host = owner
	guide = flow
	layer = 40
	_build()
	guide.changed.connect(refresh)
	refresh()

func _build() -> void:
	canvas = CANVAS.new()
	canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	if is_instance_valid(host) and host is Control:
		canvas.theme = (host as Control).theme
	add_child(canvas)
	var safe := MarginContainer.new()
	safe.mouse_filter = Control.MOUSE_FILTER_IGNORE
	safe.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	safe.add_theme_constant_override("margin_left", 32)
	safe.add_theme_constant_override("margin_right", 32)
	safe.add_theme_constant_override("margin_top", 28)
	safe.add_theme_constant_override("margin_bottom", 28)
	canvas.add_child(safe)
	var close_row := HBoxContainer.new()
	close_row.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	close_row.position = Vector2(-56, 0)
	canvas.add_child(close_row)
	close_button = Button.new()
	close_button.text = "×"
	close_button.tooltip_text = "关闭引导"
	close_button.custom_minimum_size = Vector2(42, 42)
	close_button.pressed.connect(_close)
	close_row.add_child(close_button)
	card = PanelContainer.new()
	card.custom_minimum_size = Vector2(470, 286)
	card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	card.offset_left = -486
	card.offset_top = -310
	card.offset_right = -16
	card.offset_bottom = -16
	canvas.add_child(card)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 10)
	card.add_child(box)
	var top := HBoxContainer.new()
	box.add_child(top)
	progress_label = Label.new()
	progress_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(progress_label)
	skip_button = Button.new()
	skip_button.text = "跳过"
	skip_button.pressed.connect(_close)
	top.add_child(skip_button)
	title_label = Label.new()
	title_label.add_theme_font_size_override("font_size", 22)
	box.add_child(title_label)
	body_label = Label.new()
	body_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body_label.custom_minimum_size.y = 90
	box.add_child(body_label)
	var hint := Label.new()
	hint.name = "TutorialModeHint"
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_color_override("font_color", Color("9bafad"))
	box.add_child(hint)
	var actions := HBoxContainer.new()
	actions.add_theme_constant_override("separation", 8)
	box.add_child(actions)
	checkpoint_button = Button.new()
	checkpoint_button.text = "返回本段保护点"
	checkpoint_button.pressed.connect(_restore_checkpoint)
	actions.add_child(checkpoint_button)
	advance_button = Button.new()
	advance_button.text = "继续"
	advance_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	advance_button.pressed.connect(_advance)
	actions.add_child(advance_button)
	hint.set_meta("mandatory_hint", true)

func refresh() -> void:
	if not is_instance_valid(guide):
		return
	visible = guide.enabled and not guide.completed
	if not visible:
		return
	var current: Dictionary = guide.current()
	if current.is_empty():
		return
	var progress: Vector2i = guide.progress()
	progress_label.text = "%d / %d" % [progress.x + 1, progress.y]
	if is_instance_valid(host) and host.has_method("_tr"):
		var prefix: String = host._guide_key_prefix(progress.x + 1)
		title_label.text = host._tr(prefix + "title", str(current.get("title", "")))
		body_label.text = host._tr(prefix + "body", str(current.get("body", "")))
		skip_button.text = host._tr("tutorial.skip", "跳过")
		close_button.tooltip_text = host._tr("tutorial.close", "关闭引导")
	else:
		title_label.text = str(current.get("title", "当前步骤"))
		body_label.text = str(current.get("body", ""))
	var mandatory: bool = bool(guide.mandatory)
	var event_name := str(current.get("event", ""))
	if mandatory and event_name == "respond_event":
		card.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
		card.offset_left = 16
		card.offset_top = -310
		card.offset_right = 486
		card.offset_bottom = -16
	else:
		card.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
		card.offset_left = -486
		card.offset_top = -310
		card.offset_right = -16
		card.offset_bottom = -16
	close_button.visible = not mandatory
	skip_button.visible = not mandatory
	checkpoint_button.visible = mandatory
	checkpoint_button.disabled = not host.has_tutorial_checkpoint() if mandatory and is_instance_valid(host) else true
	advance_button.visible = mandatory and guide.is_ack_step()
	advance_button.disabled = not guide.can_advance()
	if mandatory:
		var hint_label := _find_named(canvas, "TutorialModeHint") as Label
		if hint_label != null:
			hint_label.text = host._tr("tutorial.mandatory_hint", "教学必须完成。退出后再次从菜单选择教学，将从第一步重新开始。")
		advance_button.text = host._tr("tutorial.finish", "完成教学，进入正式开局 →") if event_name == "finish_tutorial" else host._tr("tutorial.confirm_plan", "完成开放安排 →")
	call_deferred("_resolve_target", guide.current_target())

func _resolve_target(target_text: String) -> void:
	if not is_instance_valid(canvas):
		return
	var target := _find_target(host, target_text)
	var event_name := str(guide.current().get("event", ""))
	if event_name == "finish_tutorial" or (event_name == "ack_open_plan" and guide.can_advance()):
		target = advance_button
	if target_text == "物资入口" and is_instance_valid(host) and host.has_method("_find_tool_window"):
		if is_instance_valid(host._find_tool_window("inventory_tool")):
			target = _find_target(host, "打开完整物资账")
	if target_text == "轮盘安排" and is_instance_valid(host.resident_wheel) and host.resident_wheel.submenu:
		var hovered: String = str(host.resident_wheel.hover_id)
		if host.resident_wheel.task_buttons.has(hovered):
			target = host.resident_wheel.task_buttons[hovered]
		else:
			target = _find_target(host.resident_wheel, "行为选项")
	if target == null and target_text == "轮盘安排":
		target = _find_target(host, "主要安排")
	if target == null and target_text == "调度里的领取窗口":
		target = _find_target(host, "打开调度")
	if target == null:
		canvas.target_rect = Rect2()
		canvas.arrow_start = Vector2.ZERO
		canvas.arrow_end = Vector2.ZERO
		return
	var scroll_parent: Node = target.get_parent()
	while scroll_parent != null and not (scroll_parent is ScrollContainer):
		scroll_parent = scroll_parent.get_parent()
	if scroll_parent is ScrollContainer:
		(scroll_parent as ScrollContainer).ensure_control_visible(target)
		await get_tree().process_frame
	var rect := target.get_global_rect()
	canvas.target_rect = rect
	var card_center := card.get_global_rect().get_center()
	var target_center := rect.get_center()
	var direction := (target_center - card_center).normalized()
	canvas.arrow_start = target_center - direction * maxf(rect.size.x, rect.size.y) * 0.45
	canvas.arrow_end = card_center + direction * 170.0
	canvas.queue_redraw()

func _find_target(node: Node, target_text: String) -> Control:
	if node is Control and node.is_visible_in_tree():
		var id := str(node.get_meta("tutorial_id", ""))
		if id == target_text or (node is Button and str((node as Button).text).find(target_text) >= 0):
			return node
	for child in node.get_children():
		var found := _find_target(child, target_text)
		if found != null:
			return found
	return null

func _advance() -> void:
	if not is_instance_valid(guide) or not guide.is_ack_step() or not guide.can_advance():
		return
	var event_name := str(guide.current().get("event", ""))
	if guide.accept(event_name) and is_instance_valid(host):
		if event_name == "finish_tutorial":
			host._request_tutorial_finish()
		elif event_name == "ack_open_plan":
			host._close_modal()
			host._refresh_all()

func _restore_checkpoint() -> void:
	if is_instance_valid(host) and host.has_method("restore_tutorial_checkpoint"):
		host.restore_tutorial_checkpoint()

func _find_named(node: Node, target_name: String) -> Node:
	if node.name == target_name:
		return node
	for child in node.get_children():
		var found := _find_named(child, target_name)
		if found != null:
			return found
	return null

func _close() -> void:
	if is_instance_valid(guide) and guide.mandatory:
		return
	if is_instance_valid(guide):
		guide.skip()
	visible = false

func _unhandled_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE):
		return
	if is_instance_valid(guide) and guide.mandatory:
		get_viewport().set_input_as_handled()
		return
	_close()
	get_viewport().set_input_as_handled()
