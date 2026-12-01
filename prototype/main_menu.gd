extends Control
## First-launch title menu. The existing scenario picker remains the new-run flow.

const UITHEME = preload("res://ui_theme.gd")
const LOCALE = preload("res://locale_service.gd")
const HERO_PATH := "res://art/branding/title_diorama.jpg"
const SAVE_PATH := "user://shift_save.json"
const COLORS := {
	"ink": Color("0b141a"),
	"paper": Color("e1e3d6"),
	"muted": Color("9bafad"),
	"mint": Color("a4c6a8"),
	"amber": Color("d9b983"),
	"line": Color("3b565d"),
}

signal start_new_requested
signal tutorial_requested
signal continue_requested

var locale = LOCALE.new()
var continue_button: Button
var _about_layer: Control
var _margin: MarginContainer

func _ready() -> void:
	UITHEME.set_locale_code(locale.locale)
	UITHEME.apply(self)
	locale.changed.connect(_on_locale_changed)
	_build()
	get_viewport().size_changed.connect(_update_margins)

func _text(zh: String, en: String) -> String:
	return en if locale.locale == "en" else zh

func _build() -> void:
	var view_size := get_viewport_rect().size
	var compact := view_size.x < 560
	var menu_width := minf(440.0, maxf(220.0, view_size.x - (84.0 if view_size.x >= 1024 else 56.0) - 28.0))
	var backdrop := TextureRect.new()
	backdrop.name = "TripoBackdrop"
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	backdrop.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	backdrop.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if ResourceLoader.exists(HERO_PATH):
		backdrop.texture = load(HERO_PATH) as Texture2D
	add_child(backdrop)

	var dim := ColorRect.new()
	dim.color = Color(0.025, 0.04, 0.045, 0.24)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dim)

	var gradient := Gradient.new()
	gradient.set_color(0, Color(0.025, 0.04, 0.045, 0.94))
	gradient.set_color(1, Color(0.025, 0.04, 0.045, 0.04))
	var gradient_texture := GradientTexture2D.new()
	gradient_texture.gradient = gradient
	gradient_texture.width = 1024
	gradient_texture.height = 4
	gradient_texture.fill_from = Vector2.ZERO
	gradient_texture.fill_to = Vector2(1, 0)
	var left_shade := TextureRect.new()
	left_shade.texture = gradient_texture
	left_shade.stretch_mode = TextureRect.STRETCH_SCALE
	left_shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	left_shade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(left_shade)

	_margin = MarginContainer.new()
	_margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_margin)
	_update_margins()

	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_margin.add_child(page)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	page.add_child(top)
	var edition := Label.new()
	edition.text = "SHIFT" if compact else "SHIFT  /  FACILITY RECORD"
	edition.add_theme_font_size_override("font_size", 12)
	edition.add_theme_color_override("font_color", COLORS.muted)
	top.add_child(edition)
	var top_spacer := Control.new()
	top_spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(top_spacer)
	var language_button := _quiet_button(_text("简体中文", "English"), "LanguageToggle")
	language_button.pressed.connect(locale.toggle_locale)
	top.add_child(language_button)

	var center := HBoxContainer.new()
	center.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center.add_theme_constant_override("separation", 28)
	page.add_child(center)

	var column := VBoxContainer.new()
	column.name = "MenuColumn"
	column.custom_minimum_size.x = menu_width
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 10)
	center.add_child(column)
	var upper_space := Control.new()
	upper_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(upper_space)

	var title := Label.new()
	title.name = "GameTitle"
	title.text = _text("耗竭线", "EXHAUSTION LINE")
	title.add_theme_font_size_override("font_size", 28 if compact else (52 if view_size.x >= 900 else 38))
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if compact else TextServer.AUTOWRAP_OFF
	title.add_theme_color_override("font_color", COLORS.paper)
	column.add_child(title)

	var english := Label.new()
	english.text = "封闭设施管理原型  /  交班模拟" if locale.locale == "zh_CN" else "EXHAUSTION LINE  /  SHIFT SIMULATION"
	english.add_theme_font_size_override("font_size", 13)
	english.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	english.custom_minimum_size.x = menu_width
	english.add_theme_color_override("font_color", COLORS.amber)
	column.add_child(english)

	var tagline := Label.new()
	tagline.text = _text("在资源、职责与记忆之间，安排下一次交班。", "Schedule the next shift between resources, duty and memory.")
	tagline.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tagline.custom_minimum_size.x = menu_width
	tagline.add_theme_font_size_override("font_size", 17)
	tagline.add_theme_color_override("font_color", COLORS.paper)
	column.add_child(tagline)

	var gap := Control.new()
	gap.custom_minimum_size.y = 12
	column.add_child(gap)

	var start_button := _command_button(_text("开始新班次", "Start a New Shift"), true, "StartNew")
	start_button.pressed.connect(func(): start_new_requested.emit())
	column.add_child(start_button)

	var tutorial_button := _command_button(_text("开始新手教学", "Start Tutorial"), false, "StartTutorial")
	tutorial_button.pressed.connect(func(): tutorial_requested.emit())
	column.add_child(tutorial_button)

	continue_button = _command_button(_text("继续上次档案", "Continue Previous Record"), false, "ContinueRun")
	continue_button.pressed.connect(func(): continue_requested.emit())
	column.add_child(continue_button)

	var options: BoxContainer = VBoxContainer.new() if compact else HBoxContainer.new()
	options.add_theme_constant_override("separation", 8 if compact else 10)
	column.add_child(options)
	var about_button := _quiet_button(_text("内容与 AI 说明", "Content & AI Notes"), "ContentNotes")
	about_button.pressed.connect(_show_about)
	options.add_child(about_button)
	var quit_button := _quiet_button(_text("退出", "Quit"), "QuitGame")
	quit_button.pressed.connect(func(): get_tree().quit())
	options.add_child(quit_button)

	var lower_space := Control.new()
	lower_space.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(lower_space)

	var empty_visual_space := Control.new()
	empty_visual_space.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center.add_child(empty_visual_space)

	var footer := HBoxContainer.new()
	page.add_child(footer)
	var footer_text := Label.new()
	footer_text.text = _text("每次安排都会留下记录。", "Every assignment leaves a record.")
	footer_text.add_theme_font_size_override("font_size", 12)
	footer_text.add_theme_color_override("font_color", COLORS.muted)
	footer.add_child(footer_text)

	refresh_save_state()

func _command_button(text: String, primary: bool, stable_name: String) -> Button:
	var button := Button.new()
	button.name = stable_name
	button.text = text
	button.alignment = HORIZONTAL_ALIGNMENT_LEFT
	button.custom_minimum_size = Vector2(0, 50 if primary else 44)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17 if primary else 15)
	if primary:
		button.add_theme_stylebox_override("normal", _style(COLORS.mint, COLORS.mint))
		button.add_theme_stylebox_override("hover", _style(Color("bbd8bc"), Color("e1e3d6")))
		button.add_theme_stylebox_override("pressed", _style(Color("7f9f8b"), COLORS.mint))
		button.add_theme_color_override("font_color", COLORS.ink)
		button.add_theme_color_override("font_hover_color", COLORS.ink)
	else:
		button.add_theme_stylebox_override("normal", _style(Color(0.06, 0.09, 0.10, 0.72), Color(0.45, 0.62, 0.61, 0.75)))
		button.add_theme_stylebox_override("hover", _style(Color(0.12, 0.20, 0.20, 0.92), COLORS.mint))
		button.add_theme_stylebox_override("pressed", _style(Color("263c3b"), COLORS.mint))
	return button

func _quiet_button(text: String, stable_name: String) -> Button:
	var button := Button.new()
	button.name = stable_name
	button.text = text
	button.custom_minimum_size = Vector2(185 if text.length() > 12 else 120, 36)
	button.add_theme_font_size_override("font_size", 13)
	button.add_theme_stylebox_override("normal", _style(Color(0.06, 0.09, 0.10, 0.52), Color(0.45, 0.62, 0.61, 0.58)))
	button.add_theme_stylebox_override("hover", _style(Color(0.12, 0.20, 0.20, 0.88), COLORS.mint))
	return button

func _style(fill: Color, border: Color) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = fill
	style.border_color = border
	style.set_border_width_all(1)
	style.set_corner_radius_all(3)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 8
	style.content_margin_bottom = 8
	return style

func _update_margins() -> void:
	if _margin == null:
		return
	var width := get_viewport_rect().size.x
	var horizontal := 28 if width < 760 else (42 if width < 1024 else 68)
	var vertical := 28 if get_viewport_rect().size.y < 620 else 42
	_margin.add_theme_constant_override("margin_left", horizontal)
	_margin.add_theme_constant_override("margin_right", horizontal)
	_margin.add_theme_constant_override("margin_top", vertical)
	_margin.add_theme_constant_override("margin_bottom", vertical)

func has_saved_run() -> bool:
	if FileAccess.file_exists(SAVE_PATH):
		return true
	var portable := OS.get_executable_path().get_base_dir().path_join("shift-data").path_join("shift_save.json")
	return FileAccess.file_exists(portable)

func refresh_save_state() -> void:
	if is_instance_valid(continue_button):
		continue_button.disabled = not has_saved_run()

func _show_about() -> void:
	if is_instance_valid(_about_layer):
		_about_layer.queue_free()
	_about_layer = Control.new()
	_about_layer.name = "ContentNotesModal"
	_about_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_about_layer.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_about_layer)
	var shade := ColorRect.new()
	shade.color = Color(0.015, 0.025, 0.03, 0.78)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_about_layer.add_child(shade)
	var panel := PanelContainer.new()
	panel.name = "NotesPanel"
	var dialog_width := minf(590.0, maxf(260.0, get_viewport_rect().size.x - 32.0))
	panel.custom_minimum_size = Vector2(dialog_width, 0)
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.position = Vector2(-dialog_width * 0.5, -205)
	_about_layer.add_child(panel)
	var content := VBoxContainer.new()
	content.add_theme_constant_override("separation", 14)
	panel.add_child(content)
	var heading := Label.new()
	heading.text = _text("內容提示與 AI 邊界", "Content & AI Boundaries")
	heading.add_theme_font_size_override("font_size", 22)
	heading.add_theme_color_override("font_color", COLORS.amber)
	content.add_child(heading)
	var notes := Label.new()
	notes.text = _text(
		"內容涉及社會排斥、資源短缺、心理健康檔案語言、機構分類與強制處置後果；不呈現具體暴力過程。臨床詞彙是機構檔案用語，不是遊戲對人物的診斷。\n\nWindows 本地雙模型版可在玩家主動請求時使用 Laya 為規則允許的候選排序，並使用 Qwen 生成訪談、事件短句與交接草稿。行動是否合法、資源如何結算仍由規則系統決定。Web 版不含本地模型權重與側車，使用規則及模板回退，不執行本地 AI 推理。",
		"Themes include exclusion, scarcity, institutional labels, mental-health records and coercive outcomes; no explicit violence is shown. Clinical language belongs to institutional records, not diagnoses made by the game.\n\nThe local Windows package can use Laya to rank rule-legal options on request and Qwen to draft interviews, event text and handovers. Rules still determine legality and simulation outcomes. The Web build does not include local model weights or sidecars and uses rule/template fallbacks rather than local AI inference.")
	notes.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	notes.custom_minimum_size = Vector2(dialog_width - 44.0, 0)
	content.add_child(notes)
	var close_button := _quiet_button(_text("返回主菜单", "Back to Main Menu"), "CloseNotes")
	close_button.pressed.connect(func(): _about_layer.queue_free(); _about_layer = null)
	content.add_child(close_button)

func _on_locale_changed() -> void:
	UITHEME.set_locale_code(locale.locale)
	theme = UITHEME.build()
	for child in get_children():
		remove_child(child)
		child.queue_free()
	_about_layer = null
	_margin = null
	continue_button = null
	_build()
