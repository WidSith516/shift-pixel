extends Control
## 设施工单：点击场景里的设施标记打开（第 2 层浮层）。
##
## 规则（用户确认过）：
##   · 只有**与本设施同室**的人才能开工 —— 面板会把原因写在每一行上
##   · 制作**即时完成**，但**占本段工时**；工尽后该行变成"工时不足"
##   · 列表**只列可做**，不可做的收进「还差什么」并写清缺哪一样
##     （空清单没有任何提示，等于把玩家关在门外）
##
## 视觉沿用纸质单据：设施 = 一张工单，与笔录、确认卡同一套纸面语言。

signal crafted(recipe_id: String, ok: bool, text: String)
signal closed

const C_PAPER := Color(0.905, 0.878, 0.800)
const C_INK := Color(0.145, 0.145, 0.165)
const C_INK_DIM := Color(0.40, 0.395, 0.375)
const C_RULE := Color(0.68, 0.645, 0.560)
const C_OK := Color(0.16, 0.34, 0.22)
const C_BAD := Color(0.60, 0.18, 0.16)
const C_STAMP := Color(0.55, 0.42, 0.22)
const LOCALE = preload("res://locale_service.gd")
var locale = LOCALE.new()
func _tr(key:String,fallback:String="") -> String:
	return locale.lookup(key,fallback)

var sim = null
var resident_id := ""
var resident_zone := -1
var station_id := ""
var who_name := ""

var _title: Label
var _sub: Label
var _list: VBoxContainer
var _blocked: VBoxContainer
var _blocked_head: Label
var _empty: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()


func setup(s, rid: String, zone: int, station: String, name_hint: String = "") -> void:
	sim = s
	resident_id = rid
	resident_zone = zone
	station_id = station
	who_name = name_hint


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.55)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	center.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(center)

	var card := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PAPER
	sb.border_color = C_RULE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(470, 0)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	col.add_child(head)
	_title = Label.new()
	_title.add_theme_font_size_override("font_size", 15)
	_title.add_theme_color_override("font_color", C_INK)
	_title.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(_title)
	var x := Button.new()
	x.text = _tr("ui.window.close", "关闭") + " ✕"
	x.flat = true
	x.add_theme_font_size_override("font_size", 11)
	x.add_theme_color_override("font_color", C_INK_DIM)
	x.pressed.connect(_close)
	head.add_child(x)

	_sub = Label.new()
	_sub.add_theme_font_size_override("font_size", 11)
	_sub.add_theme_color_override("font_color", C_INK_DIM)
	col.add_child(_sub)

	var rule := ColorRect.new()
	rule.color = C_RULE
	rule.custom_minimum_size.y = 1
	col.add_child(rule)

	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 6)
	col.add_child(_list)

	_empty = Label.new()
	_empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty.custom_minimum_size.x = 438
	_empty.add_theme_font_size_override("font_size", 12)
	_empty.add_theme_color_override("font_color", C_INK_DIM)
	col.add_child(_empty)

	_blocked_head = Label.new()
	_blocked_head.text = _tr("bench.missing", "还 差 什 么")
	_blocked_head.add_theme_font_size_override("font_size", 12)
	_blocked_head.add_theme_color_override("font_color", C_STAMP)
	col.add_child(_blocked_head)

	_blocked = VBoxContainer.new()
	_blocked.add_theme_constant_override("separation", 3)
	col.add_child(_blocked)

	var sp := Control.new()
	sp.custom_minimum_size.y = 2
	col.add_child(sp)


func _close() -> void:
	closed.emit()
	queue_free()


## 原料一行字：饮水×1 + 滤芯×1 → 饮水×2
func _io_text(row: Dictionary) -> String:
	var parts: Array = []
	var prim := str(row.get("primary", ""))
	if prim != "":
		parts.append("%s×%d" % [sim.material_label(prim), int(row.get("primary_qty", 0))])
	var aux := str(row.get("aux_tag", ""))
	if aux != "" and aux != "none":
		parts.append("%s×%d" % [sim.material_label(aux), int(row.get("aux_qty", 0))])
	var out := str(row.get("output", ""))
	var tail := "%s×%d" % [sim.material_label(out), int(row.get("output_qty", 0))]
	if parts.is_empty():
		return "→ " + tail
	return " + ".join(parts) + "  →  " + tail


func _row_ui(row: Dictionary) -> Control:
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 8)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.size_flags_horizontal = SIZE_EXPAND_FILL
	line.add_child(box)
	var nm := Label.new()
	nm.text = str(row.get("name", row.get("id", "")))
	nm.add_theme_font_size_override("font_size", 13)
	nm.add_theme_color_override("font_color", C_INK)
	box.add_child(nm)
	var io := Label.new()
	io.text = _io_text(row)
	io.add_theme_font_size_override("font_size", 11)
	io.add_theme_color_override("font_color", C_INK_DIM)
	box.add_child(io)
	var hrs := Label.new()
	hrs.text = _tr("bench.hours", "%d 小时") % int(row.get("hours", 1))
	hrs.custom_minimum_size.x = 48
	hrs.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	hrs.add_theme_font_size_override("font_size", 11)
	hrs.add_theme_color_override("font_color", C_INK_DIM)
	line.add_child(hrs)
	var go := Button.new()
	go.text = _tr("bench.craft", "制作")
	go.add_theme_font_size_override("font_size", 12)
	go.add_theme_color_override("font_color", Color(0.94, 0.92, 0.85))
	go.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	go.add_theme_stylebox_override("normal", _btn_style(Color(0.20, 0.27, 0.22)))
	go.add_theme_stylebox_override("hover", _btn_style(Color(0.26, 0.35, 0.28)))
	go.add_theme_stylebox_override("pressed", _btn_style(Color(0.15, 0.21, 0.17)))
	var rid := str(row.get("id", ""))
	go.pressed.connect(func(): _craft(rid))
	line.add_child(go)
	return line


func _btn_style(bg: Color) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.set_corner_radius_all(3)
	sb.set_content_margin_all(6)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	return sb


func _craft(rid: String) -> void:
	var r: Dictionary = sim.craft_at(rid, resident_id, resident_zone, station_id)
	if bool(r.get("ok", false)):
		var text := _tr("bench.done", "做好：%s×%d（余 %d 小时）") % [
			sim.material_label(str(r.get("output", ""))),
			int(r.get("qty", 0)), int(r.get("hours_left", 0))]
		crafted.emit(rid, true, text)
	else:
		crafted.emit(rid, false, str(r.get("reason", _tr("bench.cannot", "做不了"))))
	refresh()


func refresh() -> void:
	if sim == null:
		return
	_title.text = _tr("bench.title", "设 施 · ") + str(sim._station_label(station_id))
	var zone_ok: bool = resident_zone == int(sim.station_zone(station_id))
	_sub.text = _tr("bench.operator", "操作人 %s · 本段剩余 %d / 4 小时%s") % [
		who_name if who_name != "" else resident_id,
		int(sim.hours_left(resident_id)),
		"" if zone_ok else _tr("bench.not_adjacent", " · 他不在这台设施旁边")]
	for c in _list.get_children():
		c.queue_free()
	for c in _blocked.get_children():
		c.queue_free()
	var rows: Array = sim.station_recipes(resident_id, resident_zone, station_id)
	var ok_rows: Array = []
	var bad_rows: Array = []
	for r in rows:
		if bool((r as Dictionary).get("ok", false)):
			ok_rows.append(r)
		else:
			bad_rows.append(r)
	for r in ok_rows:
		_list.add_child(_row_ui(r))
	_empty.visible = ok_rows.is_empty()
	_blocked_head.visible = false
	if ok_rows.is_empty():
		if rows.is_empty():
			_empty.text = _tr("bench.no_recipe", "这台设施上没有登记过工序。")
		elif not zone_ok:
			# 不同室时不再逐条重复"需同室"，那句话已经在上面说过了。
			# 改成告诉他这台设施能做什么，好过一张空清单。
			var names: Array = []
			for r in rows:
				names.append(str((r as Dictionary).get("name", "")))
			_empty.text = _tr("bench.not_near", "他不在「%s」旁边。要动手，得先让他在这一段到这里来。\n这台设施能做：%s。") % [
				sim._station_label(station_id), "、".join(names)]
		else:
			_empty.text = _tr("bench.none_available", "眼下一样都做不了。下面写着差在哪。")
			_blocked_head.visible = not bad_rows.is_empty()
	if zone_ok:
		for r in bad_rows:
			var d: Dictionary = r
			var lab := Label.new()
			lab.text = "%s —— %s" % [str(d.get("name", d.get("id", ""))), str(d.get("reason", ""))]
			lab.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			lab.custom_minimum_size.x = 438
			lab.add_theme_font_size_override("font_size", 11)
			lab.add_theme_color_override("font_color", C_BAD)
			_blocked.add_child(lab)
