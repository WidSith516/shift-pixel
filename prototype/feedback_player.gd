extends Control
## 游戏感反馈播放器：把 game_feel 的事件链真正播出来。
##
## 设计依据（用户确认）：
##  - 安排任务后，人真的走过去、有等待、完成时有明确反馈
##  - 短缺时画面有可感知的变化
##
## 这是一个覆盖层，不拦截输入。事件按时间播，播完自动清理。

const GF = preload("res://game_feel.gd")

var _queue: Array = []
var _elapsed := 0.0
var _playing := false
var _toast_layer: VBoxContainer
var _pulse: ColorRect
var _pulse_alpha := 0.0
var _pulse_color := Color("e1a28f")

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 提示条堆叠在右上
	_toast_layer = VBoxContainer.new()
	_toast_layer.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_toast_layer.position = Vector2(-340, 90)
	_toast_layer.custom_minimum_size = Vector2(320, 0)
	_toast_layer.add_theme_constant_override("separation", 6)
	_toast_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_toast_layer)
	# 屏幕脉冲
	_pulse = ColorRect.new()
	_pulse.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_pulse.color = Color(0, 0, 0, 0)
	_pulse.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_pulse)

## 播一段反馈
func play(events: Array) -> void:
	_queue = events.duplicate()
	_queue.sort_custom(func(a, b): return float(a.get("at", 0.0)) < float(b.get("at", 0.0)))
	_elapsed = 0.0
	_playing = not _queue.is_empty()

func _process(delta: float) -> void:
	# 脉冲衰减
	if _pulse_alpha > 0.0:
		_pulse_alpha = maxf(0.0, _pulse_alpha - delta * 1.6)
		_pulse.color = Color(_pulse_color.r, _pulse_color.g, _pulse_color.b, _pulse_alpha * 0.22)

	if not _playing:
		return
	_elapsed += delta
	while not _queue.is_empty() and float(_queue[0].get("at", 0.0)) <= _elapsed:
		var ev: Dictionary = _queue.pop_front()
		_emit_event(ev)
	if _queue.is_empty():
		_playing = false

func _emit_event(ev: Dictionary) -> void:
	var kind := str(ev.get("kind", ""))
	var text := str(ev.get("text", ""))
	if text == "":
		return
	match kind:
		GF.KIND_SHORTAGE:
			_pulse_color = Color("e1a28f")
			_pulse_alpha = clampf(float(ev.get("intensity", 0.5)), 0.2, 1.0)
			_toast(text, Color("e1a28f"), 1.8)
		GF.KIND_REFUSE:
			_pulse_color = Color("e0bd7c")
			_pulse_alpha = 0.5
			_toast(text, Color("e0bd7c"), 2.2)
		GF.KIND_DONE:
			_toast(text, Color("9ed3b4"), 1.4)
		GF.KIND_FAIL:
			_toast(text, Color("e39a86"), 1.8)
		GF.KIND_MOVE:
			_toast(text, Color("8fa5a3"), 1.2)
		GF.KIND_WAIT:
			_toast(text, Color("5f7271"), 1.0)
		GF.KIND_WORK:
			_toast(text, Color("a4c6a8"), 1.0)
		_:
			_toast(text, Color("e1e3d6"), 1.2)

func _toast(text: String, color: Color, life: float) -> void:
	var lbl := Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", color)
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.custom_minimum_size = Vector2(300, 0)
	lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
	# 背景
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(0.07, 0.12, 0.15, 0.88)
	sb.border_color = color
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(5)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	panel.add_theme_stylebox_override("panel", sb)
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(lbl)
	_toast_layer.add_child(panel)
	# 淡出
	var tw := create_tween()
	tw.tween_interval(life)
	tw.tween_property(panel, "modulate:a", 0.0, 0.45)
	tw.tween_callback(func(): panel.queue_free())
	# 最多保留 6 条
	while _toast_layer.get_child_count() > 6:
		var first := _toast_layer.get_child(0)
		_toast_layer.remove_child(first)
		first.queue_free()

func show_delta(text: String, positive: bool, at: Vector2) -> void:
	if text == "":
		return
	var label := Label.new()
	label.text = text
	label.position = at
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.add_theme_font_size_override("font_size", 18)
	label.add_theme_color_override("font_color", Color("9ed3b4") if positive else Color("e1a28f"))
	add_child(label)
	var tween := create_tween()
	tween.set_parallel(true)
	tween.tween_property(label, "position:y", at.y - 42.0, 1.15)
	tween.tween_property(label, "modulate:a", 0.0, 1.15)
	tween.chain().tween_callback(func(): label.queue_free())

func play_task(person: Dictionary, task_id: String, position: Vector2, duration: float,
		outcome: String, reason: String = "") -> void:
	play(GF.task_script(person, task_id, position, duration, outcome, reason))

## 快捷：短缺
func play_shortage(kind: String, shortfall: int) -> void:
	play([GF.shortage_pulse(kind, shortfall)])

## 快捷：拒绝
func play_refuse(name: String, utterance: String) -> void:
	play([GF.refuse_pulse(name, utterance)])