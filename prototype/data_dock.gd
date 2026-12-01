extends VBoxContainer

signal route_requested
## 右侧数据栏：一屏铺开 8 个关键数字 + 居民表 + 房间表。
##
## 设计依据（用户对齐结论）：
##   - "更直白的框体" → 左右分栏的表格化
##   - "常驻 6–8 个关键数字" → 8 格 KPI
##   - "带交互" → 居民行可拖到房间行，直接完成分配
##
## 宽度默认 40%：45% 会把 3D 场景压到 55% 以下，与"场景是主区域"的验收冲突。
## 需要更宽时用户可拖动中缝（见 game_shell 的 split 句柄）。

signal assign_requested(resident_id: String, room_id: String)
signal resident_picked(resident_id: String)

const T = preload("res://ui_theme.gd")

var kpi_values: Dictionary = {}
var kpi_bands: Dictionary = {}          # key -> Label（大数字）
var resident_rows: Dictionary = {}
var resident_rail: Dictionary = {}   # slot -> 轨内贴纸容器       # id -> Button
var resident_cells: Dictionary = {}      # id -> {role, room, status, fatigue, trust}
var room_rows: Array = []                # [{id, button, count_label}]
var rooms: Array = []                    # [{id, name}]
var _drag_id: String = ""

var C := {
	"bg": Color("0f1a1f"),
	"panel": Color("16242b"),
	"line": Color("3b565d"),
	"text": Color("e1e3d6"),
	"muted": Color("9bafad"),
	"accent": Color("a4c6a8"),
	"amber": Color("d9b983"),
	"warn": Color("c98b6b"),
}


func _ready() -> void:
	add_theme_constant_override("separation", 6)
	custom_minimum_size.x = 520


# ─────────────────────────── 构建 ───────────────────────────

func build(room_defs: Array) -> void:
	rooms = room_defs
	_build_kpis()
	_build_resident_table()
	_build_room_table()


## 机构五指标：三档阈值带。lower_better=true 表示数值越高越危险。
const KPI_DEFS := [
	{"key": "assessment", "name": "评估分", "lo": 35, "hi": 60, "lower_better": false},
	{"key": "order", "name": "秩序", "lo": 30, "hi": 55, "lower_better": false},
	{"key": "scrutiny", "name": "监察压力", "lo": 26, "hi": 56, "lower_better": true},
	{"key": "reliability", "name": "设备可靠性", "lo": 30, "hi": 60, "lower_better": false},
	{"key": "pollution", "name": "环境污染", "lo": 31, "hi": 61, "lower_better": true},
]

const BAND_SAFE := Color("5fbf8a")
const BAND_WARN := Color("e0b24a")
const BAND_BAD := Color("d9564e")


func _band_of(v: int, lo: int, hi: int, lower_better: bool) -> int:
	# 0 安全 / 1 警戒 / 2 危险
	if lower_better:
		if v < lo:
			return 0
		return 1 if v < hi else 2
	if v >= hi:
		return 0
	return 1 if v >= lo else 2


func _build_kpis() -> void:
	add_child(_row_header("指标", "第一优先级"))
	kpi_values.clear()
	kpi_bands.clear()
	for def in KPI_DEFS:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 6)
		add_child(row)
		var nm := Label.new()
		nm.text = str(def.name)
		nm.custom_minimum_size.x = 68
		nm.add_theme_font_size_override("font_size", 11)
		nm.add_theme_color_override("font_color", Color(0.62, 0.70, 0.74))
		row.add_child(nm)

		var band := ColorRect.new()
		band.custom_minimum_size = Vector2(46, 10)
		band.size_flags_vertical = SIZE_SHRINK_CENTER
		band.color = BAND_SAFE
		row.add_child(band)

		var val := Label.new()
		val.custom_minimum_size.x = 30
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 12)
		row.add_child(val)
		kpi_values[str(def.key)] = val
		kpi_bands[str(def.key)] = band

	# 评估分拆项 + 进化入口
	var sub := _row_header("评估拆分", "本段")
	add_child(sub)
	kpi_values["attendance"] = _cell_label(self, 0, 11)
	(kpi_values["attendance"] as Label).text = "出勤率 —"

	var entry := Button.new()
	entry.text = "生产力 / 进化路线 ▸"
	entry.alignment = HORIZONTAL_ALIGNMENT_LEFT
	entry.add_theme_font_size_override("font_size", 12)
	entry.pressed.connect(func():
		if has_signal("route_requested"):
			route_requested.emit())
	add_child(entry)


func _build_resident_table() -> void:
	add_child(_row_header("居民", "8 人"))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style())
	add_child(panel)
	var outer := HBoxContainer.new()
	outer.add_theme_constant_override("separation", 2)
	panel.add_child(outer)

	# 左：贴纸轨（在表格外部，没有表头）
	var rail := VBoxContainer.new()
	rail.add_theme_constant_override("separation", 1)
	rail.custom_minimum_size.x = W_STICKER
	outer.add_child(rail)
	var spacer := Control.new()
	spacer.custom_minimum_size = Vector2(W_STICKER, 20)
	rail.add_child(spacer)

	# 右：表格本体
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 1)
	col.size_flags_horizontal = SIZE_EXPAND_FILL
	outer.add_child(col)
	var head := _table_head_row()
	head.custom_minimum_size.y = 20
	col.add_child(head)

	resident_rows.clear()
	resident_cells.clear()
	resident_rail.clear()
	for i in range(8):
		# —— 轨内的贴纸 ——
		var slot := Control.new()
		slot.custom_minimum_size = Vector2(W_STICKER, 26)
		slot.mouse_filter = MOUSE_FILTER_IGNORE
		rail.add_child(slot)
		var sticker := TextureRect.new()          # 等级形状
		sticker.custom_minimum_size = Vector2(18, 18)
		sticker.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		sticker.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		sticker.position = Vector2(2, 4)
		sticker.mouse_filter = MOUSE_FILTER_IGNORE
		slot.add_child(sticker)
		var glyph := TextureRect.new()             # 形状内部的类型图标
		glyph.custom_minimum_size = Vector2(9, 9)
		glyph.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		glyph.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		glyph.position = Vector2(6.5, 8.5)
		glyph.mouse_filter = MOUSE_FILTER_IGNORE
		slot.add_child(glyph)
		var badge := Label.new()
		badge.add_theme_font_size_override("font_size", 9)
		badge.position = Vector2(13, 15)
		badge.mouse_filter = MOUSE_FILTER_IGNORE
		slot.add_child(badge)

		# —— 表格行 ——
		var holder := Control.new()
		holder.custom_minimum_size.y = 26
		holder.size_flags_horizontal = SIZE_EXPAND_FILL
		col.add_child(holder)

		# 行底：按危害等级做适应性染色（Label 没有底色，只能铺一层）
		var rowbg := ColorRect.new()
		rowbg.color = Color(0, 0, 0, 0)
		rowbg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		rowbg.mouse_filter = MOUSE_FILTER_IGNORE
		holder.add_child(rowbg)

		var btn := Button.new()
		btn.flat = true
		btn.focus_mode = Control.FOCUS_NONE
		btn.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		btn.mouse_filter = MOUSE_FILTER_STOP
		btn.set_meta("hit_only", true)
		holder.add_child(btn)

		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		row.mouse_filter = MOUSE_FILTER_IGNORE
		row.add_theme_constant_override("separation", 4)
		holder.add_child(row)

		var cell := {"sticker": sticker, "glyph": glyph, "badge": badge,
			"rowbg": rowbg}
		cell["name"] = _cell_label(row, W_NAME, 12)
		cell["role"] = _cell_label(row, W_ROLE, 11)
		cell["room"] = _cell_label(row, W_ROOM, 11)
		cell["status"] = _cell_label(row, W_STATUS, 11)
		var f := _cell_gauge(row, W_GAUGE, Color("d8b46a"))
		cell["fatigue_bar"] = f["bar"]
		cell["fatigue_val"] = f["val"]
		var t := _cell_gauge(row, W_GAUGE, Color("7fb6d8"))
		cell["trust_bar"] = t["bar"]
		cell["trust_val"] = t["val"]

		resident_rows["slot_%d" % i] = btn
		resident_cells["slot_%d" % i] = cell
		resident_rail["slot_%d" % i] = slot


## 固定列宽：中文是全角，printf 的 %-4s 补不出对齐
## 单行染色：只染姓名底，强度随等级递增
const TINT_BY_SEV := {
	1: Color(0.91, 0.77, 0.36, 0.10),
	2: Color(0.90, 0.58, 0.24, 0.14),
	3: Color(0.85, 0.31, 0.28, 0.18),
	4: Color(0.41, 0.42, 0.46, 0.30),
}

const W_STICKER := 22
const W_NAME := 84
const W_ROLE := 46
const W_ROOM := 54
const W_STATUS := 62
const W_GAUGE := 60


func _cell_label(parent: Control, w: int, fs: int) -> Label:
	var l := Label.new()
	l.custom_minimum_size.x = w
	l.clip_text = true
	l.add_theme_font_size_override("font_size", fs)
	l.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(l)
	return l


func _cell_gauge(parent: Control, w: int, col: Color) -> Dictionary:
	var box := HBoxContainer.new()
	box.custom_minimum_size.x = w
	box.add_theme_constant_override("separation", 3)
	box.mouse_filter = MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(w - 22, 6)
	bar.size_flags_vertical = SIZE_SHRINK_CENTER
	bar.mouse_filter = MOUSE_FILTER_IGNORE
	var fill := StyleBoxFlat.new()
	fill.bg_color = col
	fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.09)
	bg.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bg)
	box.add_child(bar)
	var val := Label.new()
	val.custom_minimum_size.x = 20
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_font_size_override("font_size", 10)
	val.mouse_filter = MOUSE_FILTER_IGNORE
	box.add_child(val)
	return {"bar": bar, "val": val}


func _table_head_row() -> Control:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 4)
	# 贴纸轨在表格列之外，表头不能再放 22px 空列，否则整行右移
	var pads := [W_NAME, W_ROLE, W_ROOM, W_STATUS, W_GAUGE, W_GAUGE]
	var names := ["姓名", "岗位", "所在", "状态", "疲劳", "信任"]
	for i in range(names.size()):
		var l := Label.new()
		l.text = str(names[i])
		l.custom_minimum_size.x = int(pads[i])
		l.add_theme_font_size_override("font_size", 11)
		l.add_theme_color_override("font_color", Color(0.48, 0.58, 0.63))
		head.add_child(l)
	return head


const ICON_DATA = preload("res://icon_data.gd")
var _sticker_cache: Dictionary = {}


func _type_texture(kind: String) -> Texture2D:
	if _sticker_cache.has(kind):
		return _sticker_cache[kind]
	var b64 := str(ICON_DATA.TYPES.get(kind, ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_sticker_cache[kind] = tex
	return tex


func _sticker_texture(level: int) -> Texture2D:
	if _sticker_cache.has(level):
		return _sticker_cache[level]
	var b64 := str(ICON_DATA.STICKERS.get(str(level), ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_sticker_cache[level] = tex
	return tex


## 把一行数据写进结构化格子：贴纸（姓名前）+ 固定宽度列 + 两条量表
func _render_row(i: int, r: Dictionary) -> void:
	var cell: Dictionary = resident_cells.get("slot_%d" % i, {})
	if cell.is_empty():
		return
	var sev := int(r.get("sev", 0))
	var sticker: TextureRect = cell["sticker"]
	var badge: Label = cell["badge"]
	var glyph: TextureRect = cell["glyph"]
	if sev <= 0:
		sticker.texture = null
		glyph.texture = null
		badge.text = ""
	else:
		sticker.texture = _sticker_texture(sev)
		glyph.texture = _type_texture(str(r.get("sev_type", "conflict")))
		glyph.modulate = Color(0.10, 0.11, 0.13, 1.0)
		sticker.modulate = Color(1, 1, 1,
			1.0 if bool(r.get("sev_fresh", false)) else 0.45)
		var n := int(r.get("sev_count", 0))
		badge.text = ("+%d" % n) if n > 1 else ""
	var nm: Label = cell["name"]
	nm.text = str(r.get("name", ""))
	# 单行适应性染色：按等级给姓名一层很淡的底，不整行涂色（避免噪音）
	nm.add_theme_color_override("font_color", _row_color(r))
	var tint: Color = TINT_BY_SEV.get(sev, Color(0, 0, 0, 0))
	var rowbg: ColorRect = cell.get("rowbg", null)
	if rowbg != null:
		rowbg.color = tint
	(cell["role"] as Label).text = str(r.get("role_short", r.get("role", "")))
	(cell["room"] as Label).text = str(r.get("room", ""))
	(cell["status"] as Label).text = str(r.get("status", ""))
	var fat := clampf(float(r.get("fatigue", 0)), 0.0, 100.0)
	(cell["fatigue_bar"] as ProgressBar).value = fat
	(cell["fatigue_val"] as Label).text = "%d" % int(fat)
	var tru := clampf(float(r.get("trust", 0)), 0.0, 100.0)
	(cell["trust_bar"] as ProgressBar).value = tru
	(cell["trust_val"] as Label).text = "%d" % int(tru)

func _build_room_table() -> void:
	add_child(_row_header("房间  放下居民即分配", "%d 区" % rooms.size()))
	var panel := PanelContainer.new()
	panel.add_theme_stylebox_override("panel", _style())
	add_child(panel)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 2)
	panel.add_child(col)
	col.add_child(_table_head(["房间", "人数", "状态"]))
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 1)
	col.add_child(list)
	room_rows.clear()
	for r in rooms:
		var rid := str(r.get("id", ""))
		var rname := str(r.get("name", ""))
		var row := Button.new()
		row.flat = true
		row.custom_minimum_size.y = 24
		row.add_theme_font_size_override("font_size", 12)
		row.alignment = HORIZONTAL_ALIGNMENT_LEFT
		row.size_flags_horizontal = SIZE_EXPAND_FILL
		row.text = rname
		row.set_meta("room_id", rid)
		row.set_meta("room_name", rname)
		row.set_drag_forwarding(
			func(_p): return null,
			func(_p, d): return d is Dictionary and str((d as Dictionary).get("type", "")) == "resident",
			func(_p, d):
				if d is Dictionary and str((d as Dictionary).get("type", "")) == "resident":
					assign_requested.emit(str((d as Dictionary).get("id", "")), rid))
		row.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		list.add_child(row)
		room_rows.append({"id": rid, "name": rname, "button": row})


# ─────────────────────── 拖拽：居民 → 房间 ───────────────────────

func _drag_from_row(row: Button) -> Variant:
	var id := str(row.get_meta("resident_id", ""))
	if id == "":
		return null
	_drag_id = id
	var preview := Label.new()
	preview.text = "  %s → 拖到房间  " % str(row.get_meta("resident_name", id))
	preview.add_theme_color_override("font_color", C.accent)
	preview.add_theme_font_size_override("font_size", 14)
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _style())
	p.add_child(preview)
	set_drag_preview(p)
	return {"type": "resident", "id": id}


# ─────────────────────────── 刷新 ───────────────────────────

func refresh(view: Dictionary) -> void:
	var kpis: Dictionary = view.get("kpis", {})
	for def in KPI_DEFS:
		var key := str(def.key)
		var v = kpis.get(key, null)
		var lab: Label = kpi_values.get(key, null)
		var band: ColorRect = kpi_bands.get(key, null)
		if lab == null:
			continue
		if v == null:
			lab.text = "—"
			if band != null:
				band.color = Color(1, 1, 1, 0.12)
			continue
		var iv := int(v)
		lab.text = str(iv)
		var b := _band_of(iv, int(def.lo), int(def.hi), bool(def.lower_better))
		if band != null:
			band.color = [BAND_SAFE, BAND_WARN, BAND_BAD][b]
		lab.add_theme_color_override("font_color", [BAND_SAFE, BAND_WARN, BAND_BAD][b])
	var att = kpis.get("attendance", null)
	var att_lab: Label = kpi_values.get("attendance", null)
	if att_lab != null:
		att_lab.text = "出勤率 —" if att == null else ("出勤率 %d%%" % int(att))
	# 居民表
	var rows: Array = view.get("residents", [])
	for i in range(resident_rows.size()):
		var btn: Button = resident_rows["slot_%d" % i]
		if i >= rows.size():
			btn.visible = false
			continue
		var r: Dictionary = rows[i]
		btn.visible = true
		btn.set_meta("resident_id", str(r.get("id", "")))
		btn.set_meta("resident_name", str(r.get("name", "")))
		btn.set_drag_forwarding(
			func(_p): return _drag_from_row(btn),
			func(_p, d): return d is Dictionary and str((d as Dictionary).get("type", "")) == "resident",
			func(_p, _d): return false)
		_render_row(i, r)
		btn.add_theme_color_override("font_color", Color(0, 0, 0, 0))
	# 房间表
	var room_counts: Dictionary = view.get("rooms", {})
	for entry in room_rows:
		var rid: String = str(entry["id"])
		var rname: String = str(entry.get("name", ""))
		var btn2: Button = entry["button"]
		var n: int = int(room_counts.get(rid, 0))
		btn2.text = "%-10s  %d 人  %s" % [rname, n, "使用中" if n > 0 else "空闲"]


func _row_color(r: Dictionary) -> Color:
	if bool(r.get("dead", false)):
		return C.muted
	if int(r.get("fatigue", 0)) >= 80:
		return C.warn
	if bool(r.get("sick", false)):
		return C.amber
	return C.text


# ─────────────────────────── 小部件 ───────────────────────────

func _row_header(title: String, badge: String) -> HBoxContainer:
	var row := HBoxContainer.new()
	var t := Label.new()
	t.text = title
	t.add_theme_font_size_override("font_size", 13)
	t.add_theme_color_override("font_color", C.text)
	row.add_child(t)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(spacer)
	var b := Label.new()
	b.text = badge
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_color_override("font_color", C.muted)
	row.add_child(b)
	return row


func _table_head(cols: Array) -> Label:
	var l := Label.new()
	l.text = " ".join(cols)
	l.add_theme_font_size_override("font_size", 11)
	l.add_theme_color_override("font_color", C.muted)
	return l


func _style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = C.panel
	s.border_color = C.line
	s.set_border_width_all(1)
	s.set_corner_radius_all(3)
	s.content_margin_left = 6
	s.content_margin_right = 6
	s.content_margin_top = 4
	s.content_margin_bottom = 4
	return s