extends PanelContainer
## 左半屏资源抽屉：生存资源 / 管控物资 / 现实触发器。
## 三块都可以像抽屉一样收起；现实触发器给一条全局计量条（含失真度）。
## 跳段按钮交给外部处理（时间仍然自动跑，这里只是"加快到下一段"）。

signal advance_segment
signal pickups_requested(id: String)
signal section_toggled(key: String, open: bool)

const C_BG := Color(0.055, 0.075, 0.095, 0.92)
const C_LINE := Color(0.20, 0.30, 0.36, 0.85)
const C_TEXT := Color(0.76, 0.83, 0.86)
const C_DIM := Color(0.48, 0.58, 0.63)
const C_ACCENT := Color(0.42, 0.78, 0.62)
const C_WARN := Color(0.93, 0.72, 0.31)
const C_DANGER := Color(0.90, 0.36, 0.32)
const C_TP := Color(0.55, 0.62, 0.95)

var _sections: Dictionary = {}      # key -> {body: Control, head: Button, open: bool}
var _bars: Dictionary = {}          # key -> ProgressBar
var _labels: Dictionary = {}        # key -> Label
var _tp_value := 0
var _collect_body: VBoxContainer = null
var _collect_cache: Dictionary = {}
var _pending: Array = []
var _tp_distortion := 0
var _tp_bar: ProgressBar
var _tp_text: Label
var _dist_text: Label
var _seg_text: Label
var _survival_brief: Label
var _feedback_line: Label


func _ready() -> void:
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_BG
	sb.border_color = C_LINE
	sb.set_border_width_all(1)
	sb.set_corner_radius_all(8)
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	add_theme_stylebox_override("panel", sb)
	custom_minimum_size = Vector2(248, 0)
	size_flags_vertical = SIZE_SHRINK_BEGIN
	mouse_filter = MOUSE_FILTER_STOP
	_build()



const ICON_DATA = preload("res://icon_data.gd")

var _tex_cache: Dictionary = {}


## 资源图标：生图管线产出的产品图（白底抠图后内嵌为 base64）。
## 不走 Godot 导入，运行时解码一次并缓存纹理。
func _icon_texture(key: String) -> Texture2D:
	if _tex_cache.has(key):
		return _tex_cache[key]
	var b64 := str(ICON_DATA.DATA.get(key, ""))
	if b64 == "":
		return null
	var bytes := Marshalls.base64_to_raw(b64)
	var img := Image.new()
	if img.load_png_from_buffer(bytes) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_tex_cache[key] = tex
	return tex


func _icon_for(key: String, px: int = 22) -> TextureRect:
	var tr := TextureRect.new()
	tr.custom_minimum_size = Vector2(px, px)
	tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	tr.texture_filter = CanvasItem.TEXTURE_FILTER_LINEAR
	var tex := _icon_texture(key)
	if tex != null:
		tr.texture = tex
	return tr


func _build() -> void:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	add_child(col)

	var title := Label.new()
	title.text = "设施登记存量 · 实际待核实"
	title.add_theme_font_size_override("font_size", 14)
	title.add_theme_color_override("font_color", C_TEXT)
	col.add_child(title)

	# ── 生存资源 ──
	_add_section(col, "survival", "生存资源", [
		["food", "食物", Color("d8b46a")],
		["water", "饮水", Color("7fb6d8")],
	])
	var survival_body: VBoxContainer = (_sections["survival"] as Dictionary)["body"]
	_survival_brief = Label.new()
	_survival_brief.text = "本段需求等待同步"
	_survival_brief.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_survival_brief.add_theme_font_size_override("font_size", 11)
	_survival_brief.add_theme_color_override("font_color", C_DIM)
	survival_body.add_child(_survival_brief)
	_feedback_line = Label.new()
	_feedback_line.text = "上一段结果：尚未执行"
	_feedback_line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_line.add_theme_font_size_override("font_size", 11)
	_feedback_line.add_theme_color_override("font_color", C_DIM)
	survival_body.add_child(_feedback_line)
	# ── 管控物资 ──
	_add_section(col, "stocks", "管控物资", [
		["water_untreated", "原水", Color("819fb0")],
		["parts", "零件", Color("a8b0c0")],
		["filter", "滤材", Color("9ec9a6")],
		["tools", "工具", Color("c2a98e")],
	])
	# ── 收集品（动态）──
	_add_section(col, "collect", "收集品", [])
	var _cb = _sections.get("collect", null)
	if _cb != null:
		_collect_body = (_cb as Dictionary)["body"]
	# ── 现实触发器 ──
	_add_section(col, "pending", "待确认", [])
	_add_section(col, "tp", "现实触发器", [])
	_build_tp(col)

	# ── 跳段 ──
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	col.add_child(row)
	_seg_text = Label.new()
	_seg_text.text = "本段 —"
	_seg_text.add_theme_font_size_override("font_size", 12)
	_seg_text.add_theme_color_override("font_color", C_DIM)
	_seg_text.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(_seg_text)
	var skip := Button.new()
	skip.text = "跳到下一段 ▸"
	skip.tooltip_text = "时间会自己跑；这个按钮只是把时钟推到下一段边界"
	skip.add_theme_font_size_override("font_size", 12)
	skip.pressed.connect(func(): advance_segment.emit())
	row.add_child(skip)


func _add_section(parent: Control, key: String, label_text: String,
		items: Array) -> void:
	var head := Button.new()
	head.text = "▾ " + label_text
	head.alignment = HORIZONTAL_ALIGNMENT_LEFT
	head.flat = true
	head.add_theme_font_size_override("font_size", 13)
	head.add_theme_color_override("font_color", C_ACCENT)
	parent.add_child(head)

	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 3)
	parent.add_child(body)

	for it in items:
		var k := str(it[0])
		var nm := str(it[1])
		var col: Color = it[2]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		body.add_child(line)
		line.add_child(_icon_for(k))
		var nm_lab := Label.new()
		nm_lab.text = nm
		nm_lab.custom_minimum_size.x = 44
		nm_lab.add_theme_font_size_override("font_size", 12)
		nm_lab.add_theme_color_override("font_color", C_DIM)
		line.add_child(nm_lab)
		var bar := ProgressBar.new()
		bar.min_value = 0
		bar.max_value = 100
		bar.value = 0
		bar.show_percentage = false
		bar.custom_minimum_size = Vector2(0, 8)
		bar.size_flags_horizontal = SIZE_EXPAND_FILL
		var fill := StyleBoxFlat.new()
		fill.bg_color = col
		fill.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("fill", fill)
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(1, 1, 1, 0.08)
		bg.set_corner_radius_all(4)
		bar.add_theme_stylebox_override("background", bg)
		line.add_child(bar)
		_bars[k] = bar
		var val := Label.new()
		val.text = "—"
		val.custom_minimum_size.x = 40
		val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		val.add_theme_font_size_override("font_size", 12)
		val.add_theme_color_override("font_color", C_TEXT)
		line.add_child(val)
		_labels[k] = val

	_sections[key] = {"body": body, "head": head, "open": true}
	head.pressed.connect(func():
		var st: Dictionary = _sections[key]
		var now := not bool(st.open)
		st.open = now
		(st.body as Control).visible = now
		(head as Button).text = ("▾ " if now else "▸ ") + label_text
		section_toggled.emit(key, now))


func _build_tp(parent: Control) -> void:
	var body: Control = _sections["tp"]["body"]
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 6)
	body.add_child(line)
	line.add_child(_icon_for("tp", 20))
	var nm := Label.new()
	nm.text = "TP"
	nm.custom_minimum_size.x = 44
	nm.add_theme_font_size_override("font_size", 12)
	nm.add_theme_color_override("font_color", C_TP)
	line.add_child(nm)
	_tp_bar = ProgressBar.new()
	_tp_bar.min_value = 0
	_tp_bar.max_value = 20
	_tp_bar.value = 0
	_tp_bar.show_percentage = false
	_tp_bar.custom_minimum_size = Vector2(0, 8)
	_tp_bar.size_flags_horizontal = SIZE_EXPAND_FILL
	var fill := StyleBoxFlat.new()
	fill.bg_color = C_TP
	fill.set_corner_radius_all(4)
	_tp_bar.add_theme_stylebox_override("fill", fill)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(1, 1, 1, 0.08)
	bg.set_corner_radius_all(4)
	_tp_bar.add_theme_stylebox_override("background", bg)
	line.add_child(_tp_bar)
	_tp_text = Label.new()
	_tp_text.text = "0"
	_tp_text.custom_minimum_size.x = 40
	_tp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tp_text.add_theme_font_size_override("font_size", 12)
	_tp_text.add_theme_color_override("font_color", C_TEXT)
	line.add_child(_tp_text)

	var line2 := HBoxContainer.new()
	line2.add_theme_constant_override("separation", 6)
	body.add_child(line2)
	var nm2 := Label.new()
	nm2.text = "失真"
	nm2.custom_minimum_size.x = 44
	nm2.add_theme_font_size_override("font_size", 12)
	nm2.add_theme_color_override("font_color", C_DIM)
	line2.add_child(nm2)
	_dist_text = Label.new()
	_dist_text.text = "0 / 100"
	_dist_text.add_theme_font_size_override("font_size", 12)
	_dist_text.add_theme_color_override("font_color", C_TEXT)
	line2.add_child(_dist_text)


## 更新本段供给摘要：brief = focus_system.resource_brief() 的结果
func set_survival_brief(brief: Dictionary) -> void:
	if _survival_brief == null:
		return
	var food := int(brief.get("food", 0))
	var water := int(brief.get("water", 0))
	var food_need := int(brief.get("food_need", 0))
	var water_need := int(brief.get("water_need", 0))
	var food_runway := int(brief.get("food_runway", 0))
	var water_runway := int(brief.get("water_runway", 0))
	var gap_text := "登记量可覆盖本段需求；实际待核实"
	if bool(brief.get("has_gap", false)):
		gap_text = "登记估算缺口：餐食 %d · 清水 %d" % [int(brief.get("food_gap", 0)), int(brief.get("water_gap", 0))]
	var forecast := str(brief.get("forecast_band", "安全"))
	_survival_brief.text = "本段最低需求：餐食 %d / 清水 %d\n不计产出结算后：饭 %d · 水 %d\n安全线：饭 %d 段 · 水 %d 段\n%s · %s" % [food_need, water_need,
		int(brief.get("food_after_need", food - food_need)),int(brief.get("water_after_need", water - water_need)),food_runway,water_runway,forecast,gap_text]
	_survival_brief.add_theme_color_override("font_color", C_DANGER if bool(brief.get("has_gap", false)) or forecast == "本段会短缺" else (C_WARN if forecast == "下一段需补给" else C_DIM))


## 更新存量：values = {"food": 16, "water": 22, "parts": 8, "filter": 0, "tools": 18}
func set_stocks(values: Dictionary) -> void:
	for k in _bars:
		# 该资源这一局没有相关数据时显示 "—"，不要误报成"低量告警 0"
		if not values.has(k) or values[k] == null:
			var bar0: ProgressBar = _bars[k]
			bar0.value = 0.0
			var lab0: Label = _labels[k]
			lab0.text = "—"
			lab0.add_theme_color_override("font_color", C_DIM)
			continue
		var v := float(values.get(k, 0))
		var bar: ProgressBar = _bars[k]
		# 进度条按"相对 40 单位"缩放，超过就满格；数值仍显示真实值
		bar.max_value = 40.0
		bar.value = clampf(v, 0.0, 40.0)
		(_labels[k] as Label).text = str(int(v))
		(_labels[k] as Label).add_theme_color_override("font_color",
			C_DANGER if v <= 2.0 else C_TEXT)


## 上一段结算回执：只读真实结算结果，不把预测冒充保证。
func set_feedback(feedback: Dictionary) -> void:
	if _feedback_line == null:
		return
	if feedback.is_empty():
		_feedback_line.text = "上一段结果：尚未执行"
		_feedback_line.add_theme_color_override("font_color", C_DIM)
		return
	var delta: Dictionary = feedback.get("stock_delta", {})
	var survival: Dictionary = feedback.get("survival", {})
	var text := "上一段：饭 %+d · 水 %+d · 完成 %d 人" % [int(delta.get("food", 0)), int(delta.get("water", 0)), int((feedback.get("outputs", {}) as Dictionary).get("worked", 0))]
	if int(survival.get("sick", 0)) > 0:
		text += " · 病弱 %d" % int(survival.get("sick", 0))
	if int(survival.get("deaths", 0)) > 0:
		text += " · 死亡 %d" % int(survival.get("deaths", 0))
	_feedback_line.text = text
	_feedback_line.add_theme_color_override("font_color", C_DANGER if int(survival.get("deaths", 0)) > 0 or int(survival.get("sick", 0)) > 0 else C_ACCENT)


func set_reality(tp: int, distortion: int, tp_max: int = 20) -> void:
	_tp_value = tp
	_tp_distortion = distortion
	_tp_bar.max_value = float(maxi(1, tp_max))
	_tp_bar.value = float(clampi(tp, 0, tp_max))
	_tp_text.text = "%d" % tp
	_dist_text.text = "%d / 100" % distortion
	_dist_text.add_theme_color_override("font_color",
		C_DANGER if distortion >= 60 else (C_WARN if distortion >= 30 else C_TEXT))


func set_segment(seg: int, total: int, clock: String = "") -> void:
	if _seg_text == null:
		return
	_seg_text.text = ("本段 %d/%d" % [seg, total]) + ("  " + clock if clock != "" else "")


## 抽屉开合状态（探针用）
func section_open(key: String) -> bool:
	if not _sections.has(key):
		return false
	return bool((_sections[key] as Dictionary).get("open", true))


func toggle_section(key: String) -> void:
	if not _sections.has(key):
		return
	(_sections[key]["head"] as Button).pressed.emit()


func section_keys() -> Array:
	return _sections.keys()


## 收集品图标（ICON_DATA.COLLECT）：与资源图标分开的命名空间
func _collect_texture(id: String) -> Texture2D:
	if _collect_cache.has(id):
		return _collect_cache[id]
	var b64 := str(ICON_DATA.COLLECT.get(id, ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_collect_cache[id] = tex
	return tex


## 整节显隐：空节不该占位，也不该写"没有东西"这种零信息量的句子。
## 左列原本固定五行标题 + 两行"没有…"，一屏里 7 行在说"什么都没发生"。
func _show_section(key: String, on: bool) -> void:
	var sec = _sections.get(key, null)
	if sec == null:
		return
	var d: Dictionary = sec
	if d.get("head") is Control:
		(d["head"] as Control).visible = on
	if d.get("body") is Control:
		(d["body"] as Control).visible = on and bool(d.get("open", true))


## 重建收集品列表。rows = [{id, name, count, rarity}]
func set_collectibles(rows: Array) -> void:
	if _collect_body == null:
		return
	for c in _collect_body.get_children():
		c.queue_free()
	_show_section("collect", not rows.is_empty())
	if rows.is_empty():
		return
	for r in rows:
		var d: Dictionary = r
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		_collect_body.add_child(line)
		var tex := _collect_texture(str(d.get("id", "")))
		var tr := TextureRect.new()
		tr.texture = tex
		tr.custom_minimum_size = Vector2(20, 20)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		line.add_child(tr)
		var nm := Label.new()
		nm.text = str(d.get("name", d.get("id", "")))
		nm.custom_minimum_size.x = 62
		nm.add_theme_font_size_override("font_size", 12)
		nm.add_theme_color_override("font_color", C_TEXT)
		line.add_child(nm)
		var cnt := Label.new()
		cnt.text = "×%d" % int(d.get("count", 1))
		cnt.custom_minimum_size.x = 28
		cnt.add_theme_font_size_override("font_size", 11)
		cnt.add_theme_color_override("font_color", C_DIM)
		line.add_child(cnt)
		var rar := ColorRect.new()
		rar.custom_minimum_size = Vector2(6, 6)
		rar.size_flags_vertical = SIZE_SHRINK_CENTER
		var rr := str(d.get("rarity", "common"))
		rar.color = Color("d8b46a") if rr == "common" else (
			Color("7fb6d8") if rr == "uncommon" else Color("d9564e"))
		line.add_child(rar)


func set_pickups(rows: Array) -> void:
	_pending = rows
	var sec = _sections.get("pending", null)
	if sec == null:
		return
	var head: Button = (sec as Dictionary)["head"]
	var body: VBoxContainer = (sec as Dictionary)["body"]
	if rows.is_empty():
		head.text = "▾ 待确认"
		head.add_theme_color_override("font_color", C_ACCENT)
	else:
		head.text = "▾ 待确认（%d）●" % rows.size()
		head.add_theme_color_override("font_color", C_DANGER)
	for c in body.get_children():
		c.queue_free()
	# 没有待确认项时整节收起：标题本身（待确认 0）也是噪声
	_show_section("pending", not rows.is_empty())
	if rows.is_empty():
		return
	for r in rows:
		var d: Dictionary = r
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 6)
		body.add_child(line)
		var dot := ColorRect.new()
		dot.color = C_DANGER
		dot.custom_minimum_size = Vector2(6, 6)
		dot.size_flags_vertical = SIZE_SHRINK_CENTER
		line.add_child(dot)
		var nm := Label.new()
		nm.text = str(d.get("name", d.get("id", "")))
		nm.custom_minimum_size.x = 92
		nm.add_theme_font_size_override("font_size", 11)
		nm.add_theme_color_override("font_color", C_TEXT)
		line.add_child(nm)
		var b := Button.new()
		b.text = "查看"
		b.flat = true
		b.add_theme_font_size_override("font_size", 11)
		var pid := str(d.get("id", ""))
		b.pressed.connect(func(): pickups_requested.emit(pid))
		line.add_child(b)
