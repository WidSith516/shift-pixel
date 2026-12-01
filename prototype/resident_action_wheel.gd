extends Control
## The center is projected from the resident; input outside buttons passes to the scene.
signal action_requested(action: String)
signal task_requested(task_id: String)
signal closed
signal submenu_opened
signal target_changed

const INNER_RADIUS := 68.0
const OUTER_RADIUS := 138.0
const HIT_RADIUS := 34.0
const DRAG_THRESHOLD := 15.0
const PRIMARY := ["focus", "assign", "record", "talk"]
const PRIMARY_ICONS := {"focus":"◎", "assign":"✎", "record":"▤", "talk":"◌"}
const TASK_ICONS := {"rest":"◴", "ration":"♨", "water":"◆", "maintenance":"⚒", "archive":"▤", "care":"✚", "liaison":"↗"}

var buttons: Dictionary = {}
var task_buttons: Dictionary = {}
var task_ids: Array = []
var center_label: Label
var center := Vector2.ZERO
var actor_point := Vector2.ZERO
var submenu := false
var dragging := false
var drag_origin := Vector2.ZERO
var drag_position := Vector2.ZERO
var hover_id := ""
var labels: Dictionary = {}
var enabled_actions: Dictionary = {}
var task_enabled := false
var _close_button: Button

func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_primary()

func _build_primary() -> void:
	for action in PRIMARY:
		var button := Button.new()
		button.name = "Action_" + action
		button.text = str(PRIMARY_ICONS[action])
		button.custom_minimum_size = Vector2(44, 44)
		button.size = Vector2(44, 44)
		button.focus_mode = Control.FOCUS_ALL
		if action == "assign":
			button.set_meta("tutorial_id", "轮盘安排")
		button.pressed.connect(_press_primary.bind(action))
		add_child(button)
		buttons[action] = button
	_close_button = Button.new()
	_close_button.name = "CloseWheel"
	_close_button.text = "×"
	_close_button.tooltip_text = "关闭 / Close"
	_close_button.custom_minimum_size = Vector2(30, 30)
	_close_button.size = Vector2(30, 30)
	_close_button.pressed.connect(func(): cancel_drag(); closed.emit())
	add_child(_close_button)
	center_label = Label.new()
	center_label.name = "WheelTargetLabel"
	center_label.custom_minimum_size = Vector2(132, 32)
	center_label.size = Vector2(132, 32)
	center_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	center_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	center_label.add_theme_font_size_override("font_size", 10)
	center_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center_label.z_index = 20
	center_label.visible = false
	add_child(center_label)

func configure(action_labels: Dictionary, available: Dictionary, reasons: Dictionary) -> void:
	labels = action_labels
	enabled_actions = available
	task_enabled = bool(available.get("assign", false))
	for action in buttons:
		var button: Button = buttons[action]
		button.disabled = not bool(available.get(action, false))
		button.tooltip_text = str(action_labels.get(action, action))
		if button.disabled and not str(reasons.get(action, "")).is_empty():
			button.tooltip_text += "\n" + str(reasons[action])
	for task_id in task_buttons:
		(task_buttons[task_id] as Button).disabled = not task_enabled
	if submenu and not task_enabled:
		set_submenu(false)

func configure_tasks(ids: Array, task_labels: Dictionary) -> void:
	if task_ids != ids:
		for button in task_buttons.values():
			remove_child(button)
			button.queue_free()
		task_buttons.clear()
		task_ids = ids.duplicate()
		for task_id in task_ids:
			var button := Button.new()
			button.name = "Task_" + str(task_id)
			button.set_meta("tutorial_id", "行为选项")
			button.text = str(TASK_ICONS.get(task_id, "•"))
			button.custom_minimum_size = Vector2(46, 46)
			button.size = Vector2(46, 46)
			button.focus_mode = Control.FOCUS_ALL
			button.pressed.connect(_press_task.bind(str(task_id)))
			add_child(button)
			task_buttons[str(task_id)] = button
	for task_id in task_buttons:
		var button: Button = task_buttons[task_id]
		button.tooltip_text = str(task_labels.get(task_id, task_id))
		button.disabled = not task_enabled
	_layout_buttons()

func set_wheel_anchor(point: Vector2, bounds: Vector2) -> void:
	actor_point = point
	var padding := OUTER_RADIUS + 26.0
	center = Vector2(clampf(point.x, minf(padding, bounds.x * 0.5), maxf(bounds.x - padding, bounds.x * 0.5)), clampf(point.y, minf(padding, bounds.y * 0.5), maxf(bounds.y - padding, bounds.y * 0.5)))
	_layout_buttons()
	queue_redraw()

func _layout_buttons() -> void:
	if buttons.is_empty():
		return
	for i in range(PRIMARY.size()):
		var button: Button = buttons[PRIMARY[i]]
		button.position = center + _direction(i, PRIMARY.size()) * INNER_RADIUS - button.size * 0.5
		button.visible = not submenu
	for i in range(task_ids.size()):
		var button: Button = task_buttons[str(task_ids[i])]
		button.position = center + _direction(i, task_ids.size()) * OUTER_RADIUS - button.size * 0.5
		button.visible = submenu
	if is_instance_valid(center_label) and not dragging:
		center_label.position = center + Vector2(-66, -16)
	if is_instance_valid(_close_button):
		_close_button.position = center + Vector2(OUTER_RADIUS - 12.0, -OUTER_RADIUS - 12.0)
	queue_redraw()

func _direction(index: int, count: int) -> Vector2:
	return Vector2.from_angle(-PI * 0.5 + TAU * float(index) / float(count))

func set_submenu(value: bool) -> void:
	if value and not task_enabled:
		return
	submenu = value
	hover_id = ""
	_layout_buttons()
	if value:
		submenu_opened.emit()

func _press_primary(action: String) -> void:
	if not bool(enabled_actions.get(action, false)):
		return
	if action == "assign":
		set_submenu(true)
	else:
		action_requested.emit(action)

func _press_task(task_id: String) -> void:
	if task_enabled and task_ids.has(task_id):
		task_requested.emit(task_id)

func begin_drag(scene_point: Vector2) -> void:
	dragging = true
	drag_origin = scene_point
	drag_position = center
	hover_id = ""
	queue_redraw()

func update_drag(scene_point: Vector2) -> void:
	if not dragging:
		return
	var displacement := scene_point - drag_origin
	drag_position = center + displacement
	if displacement.length() < DRAG_THRESHOLD:
		hover_id = ""
		center_label.text = ""
		queue_redraw()
		return
	if not submenu:
		hover_id = _hit_primary(drag_position)
		if hover_id == "assign" and task_enabled:
			set_submenu(true)
	else:
		hover_id = _hit_task(drag_position)
	if not hover_id.is_empty():
		if submenu:
			center_label.text = str(task_buttons[hover_id].tooltip_text)
		else:
			center_label.text = str(labels.get(hover_id, hover_id))
		center_label.visible = true
	else:
		center_label.text = ""
		center_label.visible = false
	var label_bounds:=get_viewport_rect().size
	var label_x:=drag_position.x+28.0
	if label_x+center_label.size.x>label_bounds.x:label_x=drag_position.x-center_label.size.x-28.0
	center_label.position=Vector2(clampf(label_x,0.0,maxf(0.0,label_bounds.x-center_label.size.x)),clampf(drag_position.y-center_label.size.y*0.5,0.0,maxf(0.0,label_bounds.y-center_label.size.y)))
	target_changed.emit()
	queue_redraw()

func end_drag(scene_point: Vector2) -> void:
	if not dragging:
		return
	update_drag(scene_point)
	dragging = false
	var chosen := hover_id
	hover_id = ""
	center_label.visible = false
	center_label.text = ""
	queue_redraw()
	if chosen.is_empty():
		if submenu:
			set_submenu(false)
		return
	if submenu:
		_press_task(chosen)
	else:
		_press_primary(chosen)

func cancel_drag() -> void:
	dragging = false
	hover_id = ""
	center_label.visible = false
	center_label.text = ""
	if submenu:set_submenu(false)
	queue_redraw()

func _hit_primary(point: Vector2) -> String:
	for action in PRIMARY:
		var button: Button = buttons[action]
		if not button.disabled and point.distance_to(button.position + button.size * 0.5) <= HIT_RADIUS:
			return action
	return ""

func _hit_task(point: Vector2) -> String:
	for task_id in task_ids:
		var button: Button = task_buttons[str(task_id)]
		if not button.disabled and point.distance_to(button.position + button.size * 0.5) <= HIT_RADIUS:
			return str(task_id)
	return ""

func _draw() -> void:
	if center == Vector2.ZERO:
		return
	if actor_point.distance_to(center) > 2.0:
		draw_line(actor_point, center, Color("9bafad"), 1.5, true)
	var radius := OUTER_RADIUS if submenu else INNER_RADIUS
	draw_arc(center, radius, 0.0, TAU, 64, Color(0.65, 0.78, 0.69, 0.8), 2.0, true)
	draw_arc(center, 25.0, 0.0, TAU, 40, Color(0.85, 0.73, 0.51, 0.8), 2.0, true)
	if dragging:
		draw_line(center, drag_position, Color("e8bd79"), 2.0, true)
	if not hover_id.is_empty():
		var button: Button = task_buttons.get(hover_id) if submenu else buttons.get(hover_id)
		if is_instance_valid(button):
			draw_arc(button.position + button.size * 0.5, 27.0, 0.0, TAU, 32, Color("e8bd79"), 3.0, true)
