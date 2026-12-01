extends Control
## 标题页：列出剧本（数据包自动扫描），选一个进入捏人。
##
## 设计依据（用户已确认）：
##  - 标题页直接用剧本名，不另起名字
##  - 入口链：标题页 → 剧本选择 → 捏人 → 从 PCG 入口节点进楼
##  - 文本：数据中性，人物与制度文本有立场

const SCEN = preload("res://scenario_library.gd")
const STORYTELLER = preload("res://storyteller_profile.gd")
const LOCALE = preload("res://locale_service.gd")
var locale = LOCALE.new()
var tutorial_mode := false
var tutorial_scenario_id := "tutorial_handover"

signal scenario_chosen(scenario: Dictionary)
signal back_requested

var _cards: VBoxContainer
const UITHEME = preload("res://ui_theme.gd")

var _selected: Dictionary = {}
var _detail: RichTextLabel
var _enter_button: Button
var _empty_hint: Label
var _story_panel: PanelContainer
var _story_preset: OptionButton
var _story_rate: HSlider
var _story_intensity: HSlider
var _story_rate_label: Label
var _story_intensity_label: Label
var _story_hint: Label

func _ready() -> void:
	UITHEME.set_locale_code(locale.locale)
	UITHEME.apply(self)
	locale.changed.connect(_on_locale_changed)
	_build_ui()

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 64)
	margin.add_theme_constant_override("margin_right", 64)
	margin.add_theme_constant_override("margin_top", 48)
	margin.add_theme_constant_override("margin_bottom", 48)
	add_child(margin)

	var split := HSplitContainer.new()
	split.split_offset = 460
	margin.add_child(split)

	# 左：剧本列表
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size = Vector2(420, 0)
	split.add_child(left)

	var heading := Label.new()
	heading.text = locale.lookup("entry.title")
	heading.add_theme_font_size_override("font_size", 30)
	heading.add_theme_color_override("font_color", Color("e1e3d6"))
	left.add_child(heading)

	var hint := Label.new()
	hint.text = locale.lookup("entry.title.hint")
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint.add_theme_font_size_override("font_size", 16)
	hint.add_theme_color_override("font_color", Color("9bafad"))
	left.add_child(hint)

	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(scroll)

	_cards = VBoxContainer.new()
	_cards.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_cards.add_theme_constant_override("separation", 10)
	scroll.add_child(_cards)

	_populate_scenarios()

	# 右：详情
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 10)
	split.add_child(right)

	_empty_hint = Label.new()
	_empty_hint.text = locale.lookup("entry.title.empty")
	_empty_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_empty_hint.add_theme_color_override("font_color", Color("9bafad"))
	right.add_child(_empty_hint)

	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = false
	_detail.scroll_active = true
	_detail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_theme_font_size_override("normal_font_size", 17)
	_detail.visible = false
	right.add_child(_detail)

	_story_panel = PanelContainer.new()
	_story_panel.visible = false
	_story_panel.custom_minimum_size.y = 156
	right.add_child(_story_panel)
	var story_col := VBoxContainer.new()
	story_col.add_theme_constant_override("separation", 5)
	_story_panel.add_child(story_col)
	var story_title := Label.new()
	story_title.text = locale.lookup("entry.title.settings")
	story_title.add_theme_color_override("font_color", Color("d9b983"))
	story_col.add_child(story_title)
	var preset_row := HBoxContainer.new()
	story_col.add_child(preset_row)
	var preset_label := Label.new()
	preset_label.text = locale.lookup("entry.title.style")
	preset_label.custom_minimum_size.x = 92
	preset_row.add_child(preset_label)
	_story_preset = OptionButton.new()
	_story_preset.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for preset in STORYTELLER.presets():
		var preset_id:=str(preset.get("id", "steady"))
		_story_preset.add_item(locale.lookup("entry.narrator." + preset_id + ".label", str(preset.get("label", "预设"))))
		_story_preset.set_item_metadata(_story_preset.item_count - 1, preset_id)
	_story_preset.item_selected.connect(_on_story_preset)
	preset_row.add_child(_story_preset)
	var rate_row := HBoxContainer.new()
	story_col.add_child(rate_row)
	var rate_name := Label.new()
	rate_name.text = locale.lookup("entry.title.rate")
	rate_name.custom_minimum_size.x = 92
	rate_row.add_child(rate_name)
	_story_rate = HSlider.new()
	_story_rate.min_value = 15
	_story_rate.max_value = 95
	_story_rate.step = 5
	_story_rate.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_rate.value_changed.connect(_on_story_rate)
	rate_row.add_child(_story_rate)
	_story_rate_label = Label.new()
	_story_rate_label.custom_minimum_size.x = 52
	rate_row.add_child(_story_rate_label)
	var intensity_row := HBoxContainer.new()
	story_col.add_child(intensity_row)
	var intensity_name := Label.new()
	intensity_name.text = locale.lookup("entry.title.intensity")
	intensity_name.custom_minimum_size.x = 92
	intensity_row.add_child(intensity_name)
	_story_intensity = HSlider.new()
	_story_intensity.min_value = 20
	_story_intensity.max_value = 95
	_story_intensity.step = 5
	_story_intensity.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_story_intensity.value_changed.connect(_on_story_intensity)
	intensity_row.add_child(_story_intensity)
	_story_intensity_label = Label.new()
	_story_intensity_label.custom_minimum_size.x = 52
	intensity_row.add_child(_story_intensity_label)
	_story_hint = Label.new()
	_story_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_story_hint.add_theme_font_size_override("font_size", 12)
	_story_hint.add_theme_color_override("font_color", Color("9bafad"))
	story_col.add_child(_story_hint)

	_enter_button = Button.new()
	_enter_button.text = locale.lookup("entry.title.empty")
	_enter_button.custom_minimum_size = Vector2(0, 44)
	_enter_button.add_theme_font_size_override("font_size", 18)
	_enter_button.disabled = true
	_enter_button.pressed.connect(_on_enter)
	right.add_child(_enter_button)

	var back_button := Button.new()
	back_button.name = "BackToMainMenu"
	back_button.text = locale.lookup("entry.title.back", "返回主菜单")
	back_button.custom_minimum_size = Vector2(0, 34)
	back_button.pressed.connect(func(): back_requested.emit(); hide())
	right.add_child(back_button)
	if tutorial_mode:
		var tutorial_scenario := SCEN.by_id(tutorial_scenario_id)
		if not tutorial_scenario.is_empty():
			_on_pick(tutorial_scenario)
			_enter_button.text = locale.lookup("tutorial.entry.read_brief", "读完简报，继续选择居民 →")

func _populate_scenarios() -> void:
	for scenario in SCEN.load_all():
		var scenario_id := str(scenario.get("id", ""))
		if tutorial_mode and scenario_id != tutorial_scenario_id:
			continue
		if not tutorial_mode and scenario_id == tutorial_scenario_id:
			continue
		var btn := Button.new()
		btn.custom_minimum_size = Vector2(0, 76)
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var count := SCEN.resident_count(scenario)
		var visible_count := 0

		for objective in scenario.get("objectives", []):
			if bool((objective as Dictionary).get("visible", true)):
				visible_count += 1
		btn.text = "%s\n%s" % [locale.lookup("scenario." + scenario_id + ".label", str(scenario.label)), locale.lookup("entry.title.counts") % [count, visible_count]]
		btn.add_theme_font_size_override("font_size", 17)
		btn.pressed.connect(_on_pick.bind(scenario))
		_cards.add_child(btn)

func _on_pick(scenario: Dictionary) -> void:
	_selected = scenario.duplicate(true)
	_empty_hint.visible = false
	_detail.visible = true
	_story_panel.visible = not tutorial_mode
	_enter_button.disabled = false
	_enter_button.text = locale.lookup("entry.title.continue")
	var lines: Array = []
	var scenario_id := str(scenario.get("id", ""))
	lines.append("[font_size=22][color=#e1e3d6]%s[/color][/font_size]" % locale.lookup("scenario." + scenario_id + ".label", str(scenario.label)))
	lines.append("[color=#9bafad]%s[/color]" % locale.lookup("scenario." + scenario_id + ".summary", str(scenario.get("summary", ""))))
	lines.append("[color=#a4c6a8]%s[/color]  %d" % [locale.lookup("entry.title.people"), SCEN.resident_count(scenario)])
	var supplies: Dictionary = SCEN.starting_supplies(scenario)
	var bits: Array = []
	for k in supplies:
		bits.append("%s %d" % [_kind_label(str(k)), int(supplies[k])])
	lines.append("[color=#a4c6a8]%s[/color]  " % locale.lookup("entry.title.supplies") + " · ".join(bits))
	lines.append("[color=#d9b983]%s[/color]" % locale.lookup("entry.title.objectives"))
	var objective_details: Array = []
	for obj in scenario.objectives:
		if not bool(obj.get("visible", true)):
			continue
		var objective_key := "scenario." + scenario_id + ".objective." + str(obj.get("id", ""))
		lines.append("  ● %s" % locale.lookup(objective_key + ".label", str(obj.get("label", ""))))
		var detail := locale.lookup(objective_key + ".detail", str(obj.get("detail", "")))
		if not detail.is_empty():
			objective_details.append("• " + detail)
	if not objective_details.is_empty():
		lines.append("[font_size=13][color=#8fa3a0]%s[/color][/font_size]" % "\n".join(objective_details))
	# Narration profile, event frequency, and pressure intensity are editable in the
	# adjacent settings panel; do not repeat them here and push objectives below the fold.
	_detail.text = "\n".join(lines)
	_sync_story_controls()

func _sync_story_controls() -> void:
	if _story_preset == null or _selected.is_empty():
		return
	var profile: Dictionary = STORYTELLER.from_scenario(_selected.get("narrator", {}), int(_selected.get("world_seed", 0)))
	var preset_id := str(profile.get("id", "steady"))
	for i in range(_story_preset.item_count):
		if str(_story_preset.get_item_metadata(i)) == preset_id:
			_story_preset.select(i)
			break
	_story_rate.set_value_no_signal(float(profile.get("event_rate", 0.45)) * 100.0)
	_story_intensity.set_value_no_signal(float(profile.get("intensity", 0.5)) * 100.0)
	_update_story_labels(profile)

func _update_story_labels(profile: Dictionary) -> void:
	if _story_rate_label == null:
		return
	_story_rate_label.text = "%d%%" % int(round(float(profile.get("event_rate", 0.45)) * 100.0))
	_story_intensity_label.text = "%d%%" % int(round(float(profile.get("intensity", 0.5)) * 100.0))
	var narrator_id:=str(profile.get("id", "steady"))
	_story_hint.text = "%s  %s" % [locale.lookup("entry.narrator." + narrator_id + ".label", str(profile.get("label", "讲解员"))), locale.lookup("entry.narrator." + narrator_id + ".style", str(profile.get("style", "")))]

func _write_story_profile() -> void:
	if _selected.is_empty():
		return
	var profile: Dictionary = STORYTELLER.from_scenario(_selected.get("narrator", {}), 0)
	profile["id"] = str(_story_preset.get_item_metadata(_story_preset.selected))
	profile["event_rate"] = float(_story_rate.value) / 100.0
	profile["intensity"] = float(_story_intensity.value) / 100.0
	_selected["narrator"] = STORYTELLER.normalize(profile)
	_update_story_labels(_selected["narrator"])

func _on_story_preset(index: int) -> void:
	if _selected.is_empty():
		return
	var preset_id := str(_story_preset.get_item_metadata(index))
	var profile: Dictionary = STORYTELLER.from_scenario(STORYTELLER.PRESETS.get(preset_id, {}), 0)
	_selected["narrator"] = profile
	_sync_story_controls()

func _on_story_rate(_value: float) -> void:
	_write_story_profile()

func _on_story_intensity(_value: float) -> void:
	_write_story_profile()

func _on_locale_changed() -> void:
	UITHEME.set_locale_code(locale.locale)
	var fresh:=UITHEME.build()
	theme=fresh
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_detail=null
	_enter_button=null
	_empty_hint=null
	_story_panel=null
	_cards=null
	_build_ui()
	if not _selected.is_empty():
		_on_pick(_selected)

func _on_enter() -> void:
	if _selected.is_empty():
		_empty_hint.text = locale.lookup("entry.title.required")
		_empty_hint.visible = true
		return
	scenario_chosen.emit(_selected)
	hide()

func _kind_label(kind: String) -> String:
	var labels := {
		"food": "即食", "processed_food": "加工食品", "raw_food": "食材",
		"filter": "滤材", "parts": "零件", "tool": "工具", "water": "水",
	}
	return locale.lookup("entry.supply." + kind, str(labels.get(kind, kind)))


func _bar(v: float) -> String:
	var filled := int(round(clampf(v, 0.0, 1.0) * 10.0))
	return "[" + "#".repeat(filled) + "-".repeat(10 - filled) + "]"
