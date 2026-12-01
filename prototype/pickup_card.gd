extends Control
## 异常收集品确认卡：第 2 层浮层，由抽屉红点打开（不阻塞流程）。
##
## 卡上四块（用户确认）：
##   物件本体：图标 + 名称 + 稀有度
##   来源与时机：房间 + 第几段
##   异常理由：为什么需要确认
##   操作与代价：收下（占 1 个堆叠位）/ 不收（留在原地）

signal decided(id: String, accept: bool)

const ICON_DATA = preload("res://icon_data.gd")

const C_PAPER := Color(0.905, 0.878, 0.800)
const C_INK := Color(0.145, 0.145, 0.165)
const C_INK_DIM := Color(0.40, 0.395, 0.375)
const C_RULE := Color(0.68, 0.645, 0.560)
const C_BAD := Color(0.72, 0.24, 0.22)

## 「为什么需要确认」——按稀有度与来源给一句，避免干巴巴的"未知物品"
const REASONS := [
	"它不在本设施的登记册上，编号对不上任何一条领用记录。",
	"来源写着这栋楼不存在的房间号。",
	"上一个经手人的名字被人用指甲刮掉了。",
	"它出现在本不该有人的时段。",
]

var _tex_cache: Dictionary = {}
var _rows: Array = []
var _index := 0
var _setup_done := false

var _icon: TextureRect
var _name: Label
var _meta: Label
var _reason: Label
var _cost: Label
var _counter: Label


func _ready() -> void:
	mouse_filter = MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build()
	# setup() 可能在 add_child 之前就被调用（_build 尚未跑），这里补一次渲染。
	# 只有「已经 setup 过」才渲染：否则会把"等 data"当成"没有数据"直接关掉。
	if _setup_done:
		_show()


func _tex(id: String) -> Texture2D:
	if _tex_cache.has(id):
		return _tex_cache[id]
	var b64 := str(ICON_DATA.COLLECT.get(id, ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	var t := ImageTexture.create_from_image(img)
	_tex_cache[id] = t
	return t


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.62)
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
	sb.set_corner_radius_all(4)
	sb.set_content_margin_all(16)
	card.add_theme_stylebox_override("panel", sb)
	card.custom_minimum_size = Vector2(430, 0)
	center.add_child(card)

	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var head := Label.new()
	head.text = "待 确 认 物 件"
	head.add_theme_font_size_override("font_size", 14)
	head.add_theme_color_override("font_color", C_INK)
	col.add_child(head)

	var body := HBoxContainer.new()
	body.add_theme_constant_override("separation", 12)
	col.add_child(body)

	_icon = TextureRect.new()
	_icon.custom_minimum_size = Vector2(72, 72)
	_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	body.add_child(_icon)

	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 2)
	body.add_child(right)
	_name = Label.new()
	_name.add_theme_font_size_override("font_size", 15)
	_name.add_theme_color_override("font_color", C_INK)
	right.add_child(_name)
	_meta = Label.new()
	_meta.add_theme_font_size_override("font_size", 11)
	_meta.add_theme_color_override("font_color", C_INK_DIM)
	right.add_child(_meta)
	_counter = Label.new()
	_counter.add_theme_font_size_override("font_size", 11)
	_counter.add_theme_color_override("font_color", C_INK_DIM)
	right.add_child(_counter)

	var rule := ColorRect.new()
	rule.color = C_RULE
	rule.custom_minimum_size.y = 1
	col.add_child(rule)

	_reason = Label.new()
	_reason.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_reason.custom_minimum_size.x = 396
	_reason.add_theme_font_size_override("font_size", 12)
	_reason.add_theme_color_override("font_color", C_BAD)
	col.add_child(_reason)

	_cost = Label.new()
	_cost.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_cost.custom_minimum_size.x = 396
	_cost.add_theme_font_size_override("font_size", 11)
	_cost.add_theme_color_override("font_color", C_INK_DIM)
	col.add_child(_cost)

	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 8)
	col.add_child(btns)
	var take := Button.new()
	take.text = "收下"
	_paint(take, Color(0.18, 0.30, 0.21))
	take.pressed.connect(func(): _decide(true))
	btns.add_child(take)
	var drop := Button.new()
	drop.text = "留在原地"
	_paint(drop, Color(0.34, 0.20, 0.18))
	drop.pressed.connect(func(): _decide(false))
	btns.add_child(drop)
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	btns.add_child(sp)
	var close := Button.new()
	close.text = "稍后再说"
	close.flat = true
	close.add_theme_font_size_override("font_size", 11)
	close.add_theme_color_override("font_color", C_INK_DIM)
	close.add_theme_color_override("font_hover_color", C_INK)
	close.pressed.connect(func(): queue_free())
	btns.add_child(close)


## 纸面上的按钮要自己上色：默认主题是深色底深色字，压在纸上几乎看不见。
func _paint(b: Button, bg: Color) -> void:
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_color_override("font_color", Color(0.95, 0.93, 0.86))
	b.add_theme_color_override("font_hover_color", Color(1, 1, 1))
	for state in ["normal", "hover", "pressed"]:
		var sb := StyleBoxFlat.new()
		var c := bg
		if state == "hover":
			c = bg.lightened(0.12)
		elif state == "pressed":
			c = bg.darkened(0.15)
		sb.bg_color = c
		sb.set_corner_radius_all(3)
		sb.set_content_margin_all(6)
		sb.content_margin_left = 10
		sb.content_margin_right = 10
		b.add_theme_stylebox_override(state, sb)


## rows = [{id, name, room, turn, rarity, stack_used, stack_cap}]
## 注意：调用方可能先 setup() 再 add_child()，此时控件还没建。这里只记录，_ready 会补渲染。
func setup(rows: Array) -> void:
	_rows = rows
	_index = 0
	_setup_done = true
	if is_node_ready():
		_show()


func _show() -> void:
	if _rows.is_empty():
		queue_free()
		return
	var r: Dictionary = _rows[_index]
	_icon.texture = _tex(str(r.get("id", "")))
	_name.text = str(r.get("name", r.get("id", "")))
	_meta.text = "来源：%s · 第 %d 段 · 异常级" % [
		str(r.get("room", "未知")), int(r.get("turn", 0))]
	_counter.text = "第 %d / %d 件" % [_index + 1, _rows.size()]
	var why: String = str(REASONS[absi(str(r.get("id", "")).hash()) % REASONS.size()])
	_reason.text = why
	var used := int(r.get("stack_used", 0))
	var cap := int(r.get("stack_cap", 1))
	_cost.text = "收下会占用 1 个堆叠位（当前 %d / %d）；不收则留在原地，本段结束后不再出现。" % [used, cap]


func _decide(accept: bool) -> void:
	if _rows.is_empty():
		return
	var r: Dictionary = _rows[_index]
	decided.emit(str(r.get("id", "")), accept)
	_rows.remove_at(_index)
	if _rows.is_empty():
		queue_free()
		return
	_index = clampi(_index, 0, _rows.size() - 1)
	_show()
