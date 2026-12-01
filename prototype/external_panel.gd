extends Control
## 外部区域面板：看地图、选区域、出发、带回东西。
##
## 设计依据（用户确认）：
##  - 外部是独立场景，可进可出
##  - 出去一次是一段时间
##  - 可采集、可交涉、可带回

signal closed
signal returned(result: Dictionary)

const ZONE = preload("res://external_zone.gd")
const UITHEME = preload("res://ui_theme.gd")

var world_seed := 0
var zones: Array = []
var selected := 0

var _map: Control
var _info: RichTextLabel
var _result: RichTextLabel
var _go_btn: Button
var _zone_btns: Array = []

func setup(seed_value: int) -> void:
	world_seed = seed_value
	zones = ZONE.generate_set(seed_value, 3)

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

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 12)
	col.add_child(head)
	var t := Label.new()
	t.text = "外面"
	t.add_theme_font_size_override("font_size", 22)
	head.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_btn("关闭", func(): closed.emit()))

	# 区域选择
	var zrow := HBoxContainer.new()
	zrow.add_theme_constant_override("separation", 10)
	col.add_child(zrow)
	for i in range(zones.size()):
		var z: Dictionary = zones[i]
		var b := Button.new()
		b.text = "%s\n%s" % [str(z.label), str(z.desc)]
		b.custom_minimum_size = Vector2(180, 56)
		b.toggle_mode = true
		b.button_pressed = (i == 0)
		b.pressed.connect(_select.bind(i))
		zrow.add_child(b)
		_zone_btns.append(b)

	var body := HSplitContainer.new()
	body.split_offset = 700
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := VBoxContainer.new()
	body.add_child(left)
	left.add_child(_label("地图", 13))
	_map = Control.new()
	_map.custom_minimum_size = Vector2(680, 460)
	_map.draw.connect(_draw_map)
	left.add_child(_map)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(_label("情况", 13))
	_info = RichTextLabel.new()
	_info.bbcode_enabled = true
	_info.custom_minimum_size.y = 200
	_info.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(_info)
	right.add_child(_label("带回", 13))
	_result = RichTextLabel.new()
	_result.bbcode_enabled = true
	_result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result.add_theme_font_size_override("normal_font_size", 14)
	right.add_child(_result)

	var foot := HBoxContainer.new()
	col.add_child(foot)
	_go_btn = _btn("出发", _go)
	foot.add_child(_go_btn)
	foot.add_child(_label("出去一次要好几个小时", 12))

	_select(0)

func _select(i: int) -> void:
	selected = clampi(i, 0, zones.size() - 1)
	for k in range(_zone_btns.size()):
		(_zone_btns[k] as Button).button_pressed = (k == selected)
	var z: Dictionary = zones[selected]
	var node_count: int = (z.get("nodes", []) as Array).size()
	var kinds: Dictionary = {}
	for n in z.get("nodes", []):
		kinds[str(n.kind)] = int(kinds.get(str(n.kind), 0)) + int(n.amount)
	var lines: Array = []
	lines.append("[color=#a4c6a8]%s[/color]" % str(z.label))
	lines.append("")
	lines.append("风险 %s %d%%" % [_bar(float(z.risk)), int(float(z.risk) * 100.0)])
	lines.append("耗时 %.1f 小时" % float(z.hours))
	lines.append("资源点 %d 处" % node_count)
	lines.append("")
	lines.append("[color=#d9b983]有什么[/color]")
	for k in kinds:
		lines.append("  %s ×%d" % [_kind_label(str(k)), int(kinds[k])])
	_info.text = "\n".join(lines)
	_result.text = ""
	_go_btn.disabled = node_count == 0
	_map.queue_redraw()

func _draw_map() -> void:
	if zones.is_empty():
		return
	var z: Dictionary = zones[selected]
	var gw := int(z.grid_w)
	var gh := int(z.grid_h)
	var cell := minf(_map.size.x / float(gw), _map.size.y / float(gh))
	var ox := (_map.size.x - cell * gw) * 0.5
	var oy := (_map.size.y - cell * gh) * 0.5
	var cells: Array = z.cells
	for y in range(gh):
		for x in range(gw):
			var v := int(cells[y][x])
			var col := Color("0d181e")
			match v:
				1: col = Color("2a4048")
				2: col = Color("3d6b58")
				3: col = Color("4a3a30")
			_map.draw_rect(Rect2(ox + x * cell, oy + y * cell, cell - 1, cell - 1), col)
	# 资源点高亮
	for n in z.get("nodes", []):
		var g: Array = n.grid
		var px := ox + (int(g[0]) + 0.5) * cell
		var py := oy + (int(g[1]) + 0.5) * cell
		_map.draw_circle(Vector2(px, py), cell * 0.22, Color("9ed3b4"))

func _go() -> void:
	if zones.is_empty():
		return
	var z: Dictionary = zones[selected]
	var r: Dictionary = ZONE.expedition(z, 8.0, 0.0)
	var lines: Array = []
	lines.append("[color=#a4c6a8]回来了[/color]")
	lines.append("")
	var total := 0
	for p in r.get("picked", []):
		var lost := int(p.get("lost", 0))
		total += int(p.amount) - lost
		lines.append("  %s ×%d%s" % [_kind_label(str(p.kind)), int(p.amount),
			("（丢 %d）" % lost) if lost > 0 else ""])
	lines.append("")
	var enc := str(r.get("encounter", ""))
	if enc != "":
		lines.append("[color=#e1a28f]%s[/color]" % ZONE.encounter_label(enc))
	else:
		lines.append("[color=#7f9390]没遇到人。[/color]")
	lines.append("")
	lines.append("带回 %d 件 · %.1f 小时" % [total, float(r.hours)])
	_result.text = "\n".join(lines)
	returned.emit(r)

func _kind_label(k: String) -> String:
	var labels := {"food": "即食", "processed_food": "加工食品", "raw_food": "食材",
		"parts": "零件", "filter": "滤材", "tool": "工具"}
	return str(labels.get(k, k))

func _bar(v: float) -> String:
	var f := int(round(clampf(v, 0.0, 1.0) * 8.0))
	return "[" + "#".repeat(f) + "-".repeat(8 - f) + "]"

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