extends PanelContainer
const LOCALE=preload("res://locale_service.gd")
var locale=LOCALE.new()
func _tr(key:String,fallback:String="") -> String:
	return locale.lookup(key,fallback)
## Draggable, resizable, non-modal in-game tool window.
signal close_requested(frame: Control)
signal focus_requested(frame: Control)

var window_id := ""
var title_label: Label
var content: VBoxContainer
var _dragging := false
var _resizing := false
var _drag_origin := Vector2.ZERO
var _start_position := Vector2.ZERO
var _start_size := Vector2.ZERO

func setup(id: String, title: String, initial_position: Vector2, initial_size: Vector2) -> VBoxContainer:
	window_id = id
	custom_minimum_size = Vector2(320, 260)
	size = initial_size
	position = initial_position
	mouse_filter = Control.MOUSE_FILTER_STOP
	var panel := StyleBoxFlat.new()
	panel.bg_color = Color("111c23")
	panel.border_color = Color("607c7c")
	panel.set_border_width_all(1)
	panel.set_corner_radius_all(8)
	panel.content_margin_left = 10
	panel.content_margin_right = 10
	panel.content_margin_top = 8
	panel.content_margin_bottom = 8
	add_theme_stylebox_override("panel", panel)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	add_child(column)
	var header := HBoxContainer.new()
	header.mouse_filter = Control.MOUSE_FILTER_STOP
	header.gui_input.connect(_on_header_input)
	column.add_child(header)
	title_label = Label.new()
	title_label.text = title
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	title_label.add_theme_font_size_override("font_size", 16)
	title_label.add_theme_color_override("font_color", Color("a4c6a8"))
	header.add_child(title_label)
	var close_button := Button.new()
	close_button.text = "×"
	close_button.tooltip_text = _tr("ui.window.close", "关闭")
	close_button.custom_minimum_size = Vector2(36, 36)
	close_button.pressed.connect(func(): close_requested.emit(self))
	header.add_child(close_button)
	var rule := HSeparator.new()
	column.add_child(rule)
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 8)
	scroll.add_child(content)
	var footer := HBoxContainer.new()
	column.add_child(footer)
	var hint := Label.new()
	hint.text = ""
	hint.add_theme_font_size_override("font_size", 10)
	hint.add_theme_color_override("font_color", Color("7f9390"))
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	footer.add_child(hint)
	var grip := Control.new()
	grip.custom_minimum_size = Vector2(22, 20)
	grip.mouse_filter = Control.MOUSE_FILTER_STOP
	grip.tooltip_text = _tr("ui.window.resize_hint", "拖动以调整窗口尺寸")
	grip.draw.connect(func():
		for i in range(3):
			var p := Vector2(7.0 + i * 5.0, 15.0 - i * 5.0)
			grip.draw_line(p, p + Vector2(7.0, -7.0), Color("9bafad"), 1.5))
	grip.gui_input.connect(_on_grip_input)
	footer.add_child(grip)
	mouse_entered.connect(func(): focus_requested.emit(self))
	return content

func _on_header_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_dragging = true
			_drag_origin = get_global_mouse_position()
			_start_position = position
			focus_requested.emit(self)
		else:
			_dragging = false
		accept_event()
	elif event is InputEventMouseMotion and _dragging:
		position = _clamp_position(_start_position + get_global_mouse_position() - _drag_origin)
		accept_event()

func _on_grip_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			_resizing = true
			_drag_origin = get_global_mouse_position()
			_start_size = size
			focus_requested.emit(self)
		else:
			_resizing = false
		accept_event()
	elif event is InputEventMouseMotion and _resizing:
		var limit := get_viewport_rect().size
		size = Vector2(clampf(_start_size.x + get_global_mouse_position().x - _drag_origin.x, 320.0, maxf(320.0, limit.x - position.x)),
			clampf(_start_size.y + get_global_mouse_position().y - _drag_origin.y, 260.0, maxf(260.0, limit.y - position.y)))
		accept_event()

func _clamp_position(value: Vector2) -> Vector2:
	var bounds := get_viewport_rect().size
	return Vector2(clampf(value.x, 0.0, maxf(0.0, bounds.x - size.x)), clampf(value.y, 0.0, maxf(0.0, bounds.y - size.y)))
