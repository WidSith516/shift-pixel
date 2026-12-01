extends Control
## 库存盘点面板：登记量 vs 实际量并排，差异高亮，可点开看具体堆。
##
## 设计依据（用户确认）：
##  - 登记量与实际量并排
##  - 差异高亮
##  - 按品类分组
##  - 支持"登记本房间"

signal closed
signal registered(result: Dictionary)

const RES = preload("res://resource_system.gd")
const UITHEME = preload("res://ui_theme.gd")
const LOCALE = preload("res://locale_service.gd")
var locale = LOCALE.new()
func _tr(key:String,fallback:String="") -> String:
	return locale.lookup(key,fallback)

var resource = null
var manifest: Dictionary = {}
var can_register := true

var _table: VBoxContainer
var _detail: RichTextLabel
var _summary: RichTextLabel

func setup(res_instance, room_manifest: Dictionary, registration_allowed: bool = true) -> void:
	resource = res_instance
	manifest = room_manifest
	can_register = registration_allowed

func _ready() -> void:
	UITHEME.set_locale_code(locale.locale)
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
	var title := Label.new()
	title.text = _tr("inventory.title", "库存")
	title.add_theme_font_size_override("font_size", 22)
	head.add_child(title)
	var spacer := Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	var register_button := _btn(_tr("inventory.register", "登记已入库物资"), _register_all)
	register_button.name = "RegisterKnownStock"
	register_button.disabled = not can_register
	head.add_child(register_button)
	head.add_child(_btn(_tr("ui.window.close", "关闭"), func(): closed.emit()))

	_summary = RichTextLabel.new()
	_summary.bbcode_enabled = true
	_summary.custom_minimum_size.y = 54
	_summary.add_theme_font_size_override("normal_font_size", 14)
	col.add_child(_summary)

	var split := HSplitContainer.new()
	split.split_offset = 620
	split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(split)

	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 6)
	split.add_child(left)
	left.add_child(_label(_tr("inventory.category_registered", "品类 · 登记量"), 13))
	_table = VBoxContainer.new()
	_table.add_theme_constant_override("separation", 4)
	left.add_child(_table)

	var right := VBoxContainer.new()
	split.add_child(right)
	right.add_child(_label(_tr("inventory.stacks", "具体堆"), 13))
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 13)
	right.add_child(_detail)

	_refresh()

func _refresh() -> void:
	for c in _table.get_children():
		c.queue_free()
	if resource == null:
		_summary.text = "[color=#7f9390]" + _tr("inventory.no_resource_layer", "没有资源层。") + "[/color]"
		return
	var registered: Dictionary = resource.registered_totals()
	var pending: Array = []
	for s in resource.stacks:
		if s.has("field_point_id") and s.state == "in_place" and not bool(s.registered) and not bool(s.hidden):
			pending.append("%s ×%d%s" % [_kind_label(str(s.kind)),int(s.amount),_tr("inventory.locked", "（门禁锁定）") if resource.blocked_rooms.has(s.room_id) else ""])
	_summary.text = "[color=#8fa5a3]" + _tr("inventory.registered_summary", "机构登记量") + "[/color]；" + _tr("inventory.unknown_summary", "未搜查物资与全场实际量未知。")
	if not pending.is_empty():_summary.text += "\n[color=#d9b983]" + _tr("inventory.pending_register", "已送达，待登记：") + "[/color]" + "、".join(pending)
	var kinds: Array = registered.keys()
	kinds.sort()
	for k in kinds:
		_table.add_child(_registered_row(str(k), int(registered[k])))

func _registered_row(kind: String, amount: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name := _label(_kind_label(kind), 14)
	name.custom_minimum_size.x = 110
	row.add_child(name)
	row.add_child(_label(_tr("inventory.registered_unknown", "登记 %d · 实际未知") % amount, 14))
	row.add_child(_btn(_tr("inventory.view_stacks", "查看登记堆"), func(): _show_stacks(kind)))
	return row

func _row(kind: String, reg: int, act: int, gap: int) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	var name := _label(_kind_label(kind), 14)
	name.custom_minimum_size.x = 110
	row.add_child(name)
	var reg_l := _label("%d" % reg, 14)
	reg_l.custom_minimum_size.x = 44
	row.add_child(reg_l)
	var bar := ProgressBar.new()
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(120, 12)
	bar.max_value = maxf(1.0, float(maxi(reg, act)))
	bar.value = float(act)
	row.add_child(bar)
	var act_l := _label("%d" % act, 14)
	act_l.custom_minimum_size.x = 44
	row.add_child(act_l)
	var gap_l := Label.new()
	gap_l.add_theme_font_size_override("font_size", 13)
	if gap == 0:
		gap_l.text = "—"
		gap_l.add_theme_color_override("font_color", Color("5f7271"))
	else:
		gap_l.text = "%+d" % gap
		gap_l.add_theme_color_override("font_color", Color("e39a86") if gap > 0 else Color("9ed3b4"))
	gap_l.custom_minimum_size.x = 52
	row.add_child(gap_l)
	var btn := _btn(_tr("inventory.inspect", "看堆"), func(): _show_stacks(kind))
	btn.custom_minimum_size.x = 60
	row.add_child(btn)
	return row

func _show_stacks(kind: String) -> void:
	if resource == null:
		return
	var lines: Array = []
	lines.append("[color=#a4c6a8]%s[/color]" % (_tr("inventory.all_stacks", "%s 的所有堆") % _kind_label(kind)))
	lines.append("")
	var found := 0
	for s in resource.stacks:
		if str(s.kind) != kind:
			continue
		if str(s.get("state", "")) != "in_place" or not bool(s.get("registered", false)) or bool(s.get("hidden", false)):
			continue
		found += 1
		lines.append("  " + (_tr("inventory.stack_line", "%s ×%d · %s · 品质未核实") % [
			str(s.id), int(s.amount), _room_label(str(s.get("room_id", "")))]))
	if found == 0:
		lines.append("[color=#7f9390]" + _tr("inventory.no_stacks", "没有在库的堆。") + "[/color]")
	_detail.text = "\n".join(lines)

func _register_all() -> void:
	if resource == null or not can_register:
		return
	var rooms: Array = []
	for room in manifest.get("rooms", []):
		rooms.append(str(room.get("id", "")))
	var total := {"registered_stacks": 0, "registered_units": 0}
	for rid in rooms:
		var r: Dictionary = resource.register_room(rid, "manager", true)
		total.registered_stacks += int(r.get("registered_stacks", 0))
		total.registered_units += int(r.get("registered_units", 0))
	_refresh()
	_summary.text += "\n[color=#9ed3b4]" + (_tr("inventory.register_result", "本次登记 %d 堆 / %d 件") % [
		int(total.registered_stacks), int(total.registered_units)]) + "[/color]"
	registered.emit(total)

func _room_label(rid: String) -> String:
	var labels := {
		"dining_kitchen": "餐厨", "storage": "储物", "maintenance": "维护",
		"archive": "档案", "display": "展示", "maker": "制作", "lounge": "会客",
		"reading": "阅读", "movement": "活动", "common_court": "公共厅",
		"interview_a": "访谈 A", "interview_b": "访谈 B",
	}
	return str(labels.get(rid, rid))

func _kind_label(k: String) -> String:
	var labels := {
		"food": "即食", "processed_food": "加工食品", "raw_food": "食材",
		"parts": "零件", "filter": "滤材", "tool": "工具", "water": "清水", "water_untreated": "待处理水",
	}
	return locale.lookup("entry.supply." + k, str(labels.get(k, k)))

func _bar(v: float) -> String:
	var filled := int(round(clampf(v, 0.0, 1.0) * 6.0))
	return "[" + "#".repeat(filled) + "-".repeat(6 - filled) + "]"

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