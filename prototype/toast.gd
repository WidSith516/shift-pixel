extends Control
## Toast：右下角短暂提示，1.8 秒淡出，多条向上堆叠。
## 制作失败、拾取、告警都走这里，避免静默或占满屏幕的模态框。

const C_BG := Color(0.10, 0.13, 0.16, 0.94)
const C_TEXT := Color(0.86, 0.90, 0.92)
const C_BAD := Color(0.90, 0.42, 0.38)
const C_OK := Color(0.45, 0.80, 0.62)

var _stack: VBoxContainer
var _items: Array = []


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stack = VBoxContainer.new()
	_stack.mouse_filter = MOUSE_FILTER_IGNORE
	_stack.add_theme_constant_override("separation", 6)
	_stack.alignment = BoxContainer.ALIGNMENT_END
	add_child(_stack)
	_stack.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	_stack.anchor_left = 1.0
	_stack.anchor_right = 1.0
	_stack.anchor_top = 1.0
	_stack.anchor_bottom = 1.0
	_stack.offset_left = -360
	_stack.offset_right = -18
	_stack.offset_top = -220
	_stack.offset_bottom = -18
	_stack.size_flags_vertical = SIZE_SHRINK_END


## kind: "info" | "ok" | "bad"
func toast(text: String, kind: String = "info") -> void:
	if _stack == null:
		return
	var box := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG
	sb.set_corner_radius_all(4)
	sb.set_border_width_all(0)
	sb.border_width_left = 3
	sb.border_color = C_BAD if kind == "bad" else (C_OK if kind == "ok" else C_TEXT)
	sb.set_content_margin_all(8)
	box.add_theme_stylebox_override("panel", sb)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	var lab := Label.new()
	lab.text = text
	lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lab.custom_minimum_size.x = 300
	lab.add_theme_font_size_override("font_size", 12)
	lab.add_theme_color_override("font_color", C_TEXT)
	box.add_child(lab)
	_stack.add_child(box)

	# 最多同时 4 条，超出先送走最旧的
	if _stack.get_child_count() > 4:
		var old = _stack.get_child(0)
		if old != null:
			old.queue_free()

	var tw := create_tween()
	tw.tween_interval(1.4)
	tw.tween_property(box, "modulate:a", 0.0, 0.4)
	tw.tween_callback(box.queue_free)
