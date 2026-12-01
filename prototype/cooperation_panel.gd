extends Control
## 协作面板：可视化两个人协作时的信息传递与阻碍。
##
## 图形语言优先：
##  - 中间一条信息通道，两侧是两个人
##  - 每个防御显示为一个"阻碍块"，卡在通道上
##  - 信息损失用通道变窄表示
##  - 确认轮次用往返箭头表示
##  - 应对方式可点选，实时看通道变化

signal closed

const COOP = preload("res://cooperation_layer.gd")
const DEF = preload("res://defense_engine.gd")
const UITHEME = preload("res://ui_theme.gd")

var residents: Array = []
var a_index := 0
var b_index := 1
var _a_opt: OptionButton
var _b_opt: OptionButton
var _approach_opt: OptionButton
var _canvas: Control
var _detail: RichTextLabel
var _result: RichTextLabel
var _current: Dictionary = {}
var _approaches: Array = []

func setup(roster: Array) -> void:
	residents = roster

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
		margin.add_theme_constant_override("margin_" + side, 20)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 16)
	add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 10)
	margin.add_child(col)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	col.add_child(head)
	var t := Label.new()
	t.text = "协作"
	t.add_theme_font_size_override("font_size", 22)
	head.add_child(t)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	head.add_child(_btn("关闭", func(): closed.emit()))

	var pick := HBoxContainer.new()
	pick.add_theme_constant_override("separation", 8)
	col.add_child(pick)
	pick.add_child(_label("甲", 13))
	_a_opt = OptionButton.new()
	for p in residents:
		_a_opt.add_item(str(p.name))
	_a_opt.item_selected.connect(func(i): a_index = i; _refresh())
	pick.add_child(_a_opt)
	pick.add_child(_label("乙", 13))
	_b_opt = OptionButton.new()
	for p in residents:
		_b_opt.add_item(str(p.name))
	_b_opt.select(1 if residents.size() > 1 else 0)
	_b_opt.item_selected.connect(func(i): b_index = i; _refresh())
	pick.add_child(_b_opt)
	pick.add_child(_label("应对", 13))
	_approach_opt = OptionButton.new()
	_approach_opt.custom_minimum_size.x = 200
	_approach_opt.add_item("（不干预）")
	for s in ["给具体任务", "不争辩", "不站队", "不点破", "给替代路径", "相信他的疼", "给一次明确的确认", "把任务写清楚"]:
		_approach_opt.add_item(s)
	_approach_opt.item_selected.connect(func(i): _refresh())
	pick.add_child(_approach_opt)

	var body := HSplitContainer.new()
	body.split_offset = 700
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(body)

	var left := VBoxContainer.new()
	body.add_child(left)
	left.add_child(_label("信息通道", 13))
	_canvas = Control.new()
	_canvas.custom_minimum_size = Vector2(680, 380)
	_canvas.draw.connect(_draw_channel)
	left.add_child(_canvas)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)
	right.add_child(_label("卡在哪", 13))
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.custom_minimum_size.y = 200
	_detail.add_theme_font_size_override("normal_font_size", 13)
	right.add_child(_detail)
	right.add_child(_label("结果", 13))
	_result = RichTextLabel.new()
	_result.bbcode_enabled = true
	_result.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result.add_theme_font_size_override("normal_font_size", 13)
	right.add_child(_result)

	# 初始化：给每个人一个防御状态（演示用）
	_seed_defenses()
	_refresh()

func _seed_defenses() -> void:
	var de = DEF.new()
	de.setup()
	for i in range(residents.size()):
		var p: Dictionary = residents[i]
		if not p.has("defense_state"):
			var st: Dictionary = DEF.init_state()
			# 每人给一个随机防御（演示）
			var ids := de.all_ids()
			if not ids.is_empty():
				var did := str(ids[(i * 7) % ids.size()])
				st["active"] = {did: {"started": 0, "remaining": 3,
					"intensity": 0.5 + float(i % 4) * 0.12,
					"target_type": "specific_person", "protects": []}}
			p["defense_state"] = st

func _refresh() -> void:
	if residents.size() < 2:
		return
	a_index = clampi(a_index, 0, residents.size() - 1)
	b_index = clampi(b_index, 0, residents.size() - 1)
	if a_index == b_index:
		b_index = (a_index + 1) % residents.size()
	var a: Dictionary = residents[a_index]
	var b: Dictionary = residents[b_index]
	var approach := ""
	if _approach_opt.selected > 0:
		approach = _approach_opt.get_item_text(_approach_opt.selected)
	_current = COOP.collaborate(a, b, "ration", approach)
	_canvas.queue_redraw()
	_render_detail(a, b)
	_render_result()

func _draw_channel() -> void:
	if residents.size() < 2:
		return
	var a: Dictionary = residents[a_index]
	var b: Dictionary = residents[b_index]
	var w := _canvas.size.x
	var h := _canvas.size.y
	var cy := h * 0.5
	# 两侧人物
	_draw_person(Vector2(80, cy), str(a.name), Color("9ed3b4"), a)
	_draw_person(Vector2(w - 80, cy), str(b.name), Color("e0bd7c"), b)
	# 通道：宽度按信息准确度
	var acc := float(_current.get("info_accuracy", 1.0))
	var channel_h := 6.0 + acc * 48.0
	var x0 := 140.0
	var x1 := w - 140.0
	var ch_col := Color("9ed3b4") if acc > 0.7 else (Color("e0bd7c") if acc > 0.45 else Color("e39a86"))
	_canvas.draw_rect(Rect2(x0, cy - channel_h * 0.5, x1 - x0, channel_h), ch_col * Color(1, 1, 1, 0.35))
	# 阻碍块
	var blockers: Array = _current.get("blockers", [])
	var bx := x0 + 30.0
	for blk in blockers:
		var bh := 40.0 + float(blk.intensity) * 50.0
		var col := Color("e39a86") if str(blk.who) == "a" else Color("d9b983")
		_canvas.draw_rect(Rect2(bx, cy - bh * 0.5, 26, bh), col)
		_draw_text_rot(str(blk.label), Vector2(bx + 4, cy - bh * 0.5 - 8), col)
		bx += 44.0
	# 确认轮次：往返箭头
	var rounds := int(_current.get("extra_rounds", 0))
	for i in range(rounds):
		var ax_y := cy - channel_h * 0.5 - 26 - i * 18
		_canvas.draw_line(Vector2(x0 + 60, ax_y), Vector2(x1 - 60, ax_y), Color("7fb2c9"), 2.0)
		_canvas.draw_circle(Vector2(x1 - 60, ax_y), 4.0, Color("7fb2c9"))
		_canvas.draw_circle(Vector2(x0 + 60, ax_y), 4.0, Color("7fb2c9"))
	# 底部刻度
	_canvas.draw_string(ThemeDB.fallback_font, Vector2(x0, h - 24),
		"信息准确 %.0f%% · 冲突 %.0f%% · 额外确认 %d 轮" % [acc * 100.0,
		float(_current.get("conflict_chance", 0)) * 100.0, rounds],
		HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color("8fa5a3"))

func _draw_person(pos: Vector2, name: String, col: Color, person: Dictionary) -> void:
	_canvas.draw_circle(pos, 34.0, col * Color(1, 1, 1, 0.18))
	_canvas.draw_arc(pos, 34.0, 0, TAU, 32, col, 2.0)
	_canvas.draw_string(ThemeDB.fallback_font, pos + Vector2(-28, 5), name,
		HORIZONTAL_ALIGNMENT_CENTER, 56, 13, Color("e1e3d6"))
	# 防御标记
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var i := 0
	for did in active:
		_canvas.draw_circle(pos + Vector2(0, 46 + i * 18), 5.0, Color("e39a86"))
		i += 1

func _draw_text_rot(text: String, pos: Vector2, col: Color) -> void:
	_canvas.draw_string(ThemeDB.fallback_font, pos, text,
		HORIZONTAL_ALIGNMENT_LEFT, -1, 11, col)

func _render_detail(a: Dictionary, b: Dictionary) -> void:
	var lines: Array = []
	var blockers: Array = _current.get("blockers", [])
	if blockers.is_empty():
		lines.append("[color=#9ed3b4]没有阻碍。两个人能直接说上话。[/color]")
	else:
		for blk in blockers:
			var nm := str(a.name) if str(blk.who) == "a" else str(b.name)
			lines.append("[color=#e39a86]%s · %s[/color]" % [nm, str(blk.label)])
			lines.append("  [color=#d9b983]%s[/color]" % str(blk.block_kind))
			lines.append("  [color=#8fa5a3]%s[/color]" % str(blk.detail))
			lines.append("")
	# 应对建议
	if not blockers.is_empty():
		var first := str(blockers[0].defense_id)
		var rec: Dictionary = COOP.recommend_counter(first)
		if not rec.is_empty():
			lines.append("[color=#9ed3b4]可以试[/color]")
			for s in rec.effective:
				lines.append("  · %s" % str(s))
			lines.append("[color=#e39a86]不要[/color]")
			for s in rec.ineffective:
				lines.append("  · %s" % str(s))
			lines.append("")
			lines.append("[color=#7f9390]%s[/color]" % str(rec.why))
	_detail.text = "\n".join(lines)

func _render_result() -> void:
	var lines: Array = []
	var ok := bool(_current.get("success", false))
	lines.append("[color=#9ed3b4]谈成了[/color]" if ok else "[color=#e39a86]没谈成[/color]")
	lines.append("")
	lines.append("信息准确 %.0f%%" % (float(_current.get("info_accuracy", 0)) * 100.0))
	lines.append("质量 %.0f%%" % (float(_current.get("quality", 0)) * 100.0))
	if int(_current.get("extra_rounds", 0)) > 0:
		lines.append("要多谈 %d 轮" % int(_current.get("extra_rounds", 0)))
	if bool(_current.get("needs_second_talk", false)):
		lines.append("[color=#d9b983]还得再谈一次[/color]")
	var note := str(_current.get("counter_note", ""))
	if note != "":
		lines.append("")
		lines.append("[color=#8fa5a3]%s[/color]" % note)
	_result.text = "\n".join(lines)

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