extends Control

const SIM_SCRIPT = preload("res://sim.gd")
const WORLD_SCRIPT = preload("res://world_view.gd")
const GRAPH_SCRIPT = preload("res://profile_graph.gd")
const BAILIAN_SCRIPT = preload("res://bailian_adapter.gd")
const GALLERY_SCRIPT = preload("res://asset_gallery.gd")
const VISUAL_LAB_SCRIPT = preload("res://visual_lab.gd")
const COLORS = {
	"bg":Color("10161c"),"panel":Color("1a232b"),"panel2":Color("202c36"),"line":Color("344550"),
	"text":Color("ddd7cb"),"muted":Color("9babae"),"accent":Color("89b8aa"),"warn":Color("c89b76"),"bad":Color("bf786e")
}

var sim
var model_adapter: Node
var plan_rows: Dictionary = {}
var current_board: Dictionary = {}
var selected_id: String = "lin"
var selected_override: String = ""
var seed_edit: LineEdit
var reason_edit: LineEdit
var route_option: OptionButton
var allocation_option: OptionButton
var records_option: OptionButton
var attribution_option: OptionButton
var isolation_option: OptionButton
var planning_panel: PanelContainer
var review_panel: PanelContainer
var main_split: HSplitContainer
var world
var status_label: Label
var progress_label: Label
var seed_label: Label
var report_list: VBoxContainer
var report_filter: OptionButton
var profile_header: Label
var profile_text: RichTextLabel
var graph
var history_text: RichTextLabel
var ending_text: RichTextLabel
var model_status: Label
var model_button: Button
var apply_model_button: Button
var sim_tab: TabContainer
var help_label: Label
var low_effects := false
var clinical_terms := true
var ending_shown := false
var last_reports: Array = []

func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	get_window().title = "耗竭线 / EXHAUSTION LINE"
	get_window().min_size = Vector2i(1180,760)
	_build_theme()
	_build_ui()
	_connect_services()
	_new_run(177162)
	_show_intro()
	if OS.get_cmdline_user_args().has("--smoke-test"):
		var runner = preload("res://runtime_smoke.gd").new()
		await runner.run(self)

func _show_intro() -> void:
	if intro_panel:
		intro_panel.visible = true

func _build_theme() -> void:
	var th = Theme.new()
	var font = SystemFont.new()
	font.font_names = PackedStringArray(["Microsoft YaHei UI","Microsoft YaHei","Noto Sans CJK SC","SimHei"])
	th.default_font = font
	th.default_font_size = 15
	th.set_color("font_color","Label",COLORS.text)
	th.set_color("font_color","Button",COLORS.text)
	th.set_color("font_hover_color","Button",Color.WHITE)
	th.set_color("font_pressed_color","Button",Color.WHITE)
	th.set_color("font_color","OptionButton",COLORS.text)
	th.set_color("font_color","LineEdit",COLORS.text)
	th.set_color("font_color","RichTextLabel",COLORS.text)
	th.set_color("font_selected_color","RichTextLabel",Color.WHITE)
	th.set_stylebox("normal","Button",_style(COLORS.panel2,COLORS.line,6))
	th.set_stylebox("hover","Button",_style(Color("33434b"),COLORS.accent,6))
	th.set_stylebox("pressed","Button",_style(Color("40544f"),COLORS.accent,6))
	th.set_stylebox("focus","Button",_style(COLORS.panel2,COLORS.accent,6))
	th.set_stylebox("panel","PanelContainer",_style(COLORS.panel,COLORS.line,8))
	th.set_stylebox("normal","LineEdit",_style(COLORS.panel2,COLORS.line,5))
	th.set_stylebox("normal","OptionButton",_style(COLORS.panel2,COLORS.line,5))
	th.set_stylebox("focus","LineEdit",_style(COLORS.panel2,COLORS.accent,5))
	theme = th

func _style(fill: Color,border: Color,radius: int=6) -> StyleBoxFlat:
	var s = StyleBoxFlat.new()
	s.bg_color = fill
	s.border_color = border
	s.set_border_width_all(1)
	s.set_corner_radius_all(radius)
	s.content_margin_left = 9
	s.content_margin_right = 9
	s.content_margin_top = 6
	s.content_margin_bottom = 6
	return s

func _build_ui() -> void:
	var bg = ColorRect.new()
	bg.color = COLORS.bg
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left",16)
	margin.add_theme_constant_override("margin_right",16)
	margin.add_theme_constant_override("margin_top",12)
	margin.add_theme_constant_override("margin_bottom",12)
	add_child(margin)
	var root = VBoxContainer.new()
	root.add_theme_constant_override("separation",10)
	margin.add_child(root)
	root.add_child(_build_topbar())
	main_split = HSplitContainer.new()
	main_split.size_flags_vertical = Control.SIZE_EXPAND_FILL
	main_split.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	main_split.split_offset = 660
	root.add_child(main_split)
	main_split.add_child(_build_world_panel())
	main_split.add_child(_build_inspector_panel())
	var lower = HSplitContainer.new()
	lower.custom_minimum_size.y = 310
	lower.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lower.split_offset = 760
	root.add_child(lower)
	lower.add_child(_build_planner_panel())
	lower.add_child(_build_report_panel())
	_build_overlays()

func _build_topbar() -> Control:
	var bar = HBoxContainer.new()
	bar.add_theme_constant_override("separation",12)
	var title = Label.new()
	title.text = "耗竭线  ·  EXHAUSTION LINE"
	title.add_theme_font_size_override("font_size",24)
	title.add_theme_color_override("font_color",Color("c2d7ce"))
	bar.add_child(title)
	var subtitle = Label.new()
	subtitle.text = "安排 → 执行（不可见）→ 多源复盘"
	subtitle.add_theme_color_override("font_color",COLORS.muted)
	bar.add_child(subtitle)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.add_child(spacer)
	var seed_caption = Label.new()
	seed_caption.text = "新生态种子"
	bar.add_child(seed_caption)
	seed_edit = LineEdit.new()
	seed_edit.custom_minimum_size.x = 100
	seed_edit.placeholder_text = "数字"
	seed_edit.text = "177162"
	bar.add_child(seed_edit)
	var new_button = Button.new()
	new_button.text = "重新生成生态"
	new_button.pressed.connect(func(): _new_run(int(seed_edit.text) if seed_edit.text.is_valid_int() else int(Time.get_unix_time_from_system())))
	bar.add_child(new_button)
	var save_button = Button.new()
	save_button.text = "保存本流程"
	save_button.pressed.connect(_save_run)
	bar.add_child(save_button)
	var load_button = Button.new()
	load_button.text = "继续存档"
	load_button.pressed.connect(_load_run)
	bar.add_child(load_button)
	return bar

func _build_world_panel() -> Control:
	var panel = PanelContainer.new()
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col = VBoxContainer.new()
	col.add_theme_constant_override("separation",6)
	panel.add_child(col)
	var row = HBoxContainer.new()
	var heading = Label.new()
	heading.text = "基地 / 段末体素切片"
	heading.add_theme_font_size_override("font_size",18)
	row.add_child(heading)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	seed_label = Label.new()
	seed_label.add_theme_color_override("font_color",COLORS.muted)
	row.add_child(seed_label)
	col.add_child(row)
	var review_bar=HBoxContainer.new()
	var lab_button=Button.new()
	lab_button.text="全屏材质 / 空间审阅"
	lab_button.pressed.connect(_open_visual_lab)
	review_bar.add_child(lab_button)
	var reference_button=Button.new()
	reference_button.text="筛选后的参考图"
	reference_button.pressed.connect(_open_asset_gallery)
	review_bar.add_child(reference_button)
	col.add_child(review_bar)
	world = SubViewportContainer.new()
	world.set_script(WORLD_SCRIPT)
	world.size_flags_vertical = Control.SIZE_EXPAND_FILL
	world.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	world.custom_minimum_size.y = 250
	col.add_child(world)
	var footer = Label.new()
	footer.text = "拖动旋转 · 滚轮缩放 · 仅显示位置与残留状态；不渲染不可见执行过程"
	footer.add_theme_color_override("font_color",COLORS.muted)
	footer.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	col.add_child(footer)
	return panel

func _build_inspector_panel() -> Control:
	var panel = PanelContainer.new()
	panel.custom_minimum_size.x = 360
	var col = VBoxContainer.new()
	panel.add_child(col)
	var line = HBoxContainer.new()
	progress_label = Label.new()
	progress_label.add_theme_font_size_override("font_size",18)
	line.add_child(progress_label)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	line.add_child(spacer)
	status_label = Label.new()
	line.add_child(status_label)
	col.add_child(line)
	sim_tab = TabContainer.new()
	sim_tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	sim_tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(sim_tab)
	_build_profile_tab()
	_build_history_tab()
	_build_model_tab()
	_build_settings_tab()
	return panel

func _build_profile_tab() -> void:
	var page = VBoxContainer.new()
	page.name = "人物图谱"
	sim_tab.add_child(page)
	profile_header = Label.new()
	profile_header.add_theme_font_size_override("font_size",17)
	page.add_child(profile_header)
	graph = Control.new()
	graph.set_script(GRAPH_SCRIPT)
	graph.custom_minimum_size = Vector2(250,170)
	graph.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_child(graph)
	profile_text = RichTextLabel.new()
	profile_text.bbcode_enabled = true
	profile_text.fit_content = false
	profile_text.scroll_active = true
	profile_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(profile_text)
	var row = HBoxContainer.new()
	var inspect = Button.new()
	inspect.text = "基线决策建议"
	inspect.tooltip_text = "只显示离线规则模型的候选动作与分数，不直接执行。"
	inspect.pressed.connect(_show_candidates)
	row.add_child(inspect)
	var test_override = Button.new()
	test_override.text = "测试选中动作"
	test_override.pressed.connect(_apply_override)
	row.add_child(test_override)
	page.add_child(row)

func _build_history_tab() -> void:
	var page = VBoxContainer.new()
	page.name = "评审 / 过往"
	sim_tab.add_child(page)
	history_text = RichTextLabel.new()
	history_text.bbcode_enabled = true
	history_text.scroll_active = true
	history_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(history_text)
	var line = HBoxContainer.new()
	var attribution = Label.new()
	attribution.text = "本班归因"
	line.add_child(attribution)
	attribution_option = OptionButton.new()
	attribution_option.add_item("暂不裁决",0)
	attribution_option.add_item("个体原因",1)
	attribution_option.add_item("制度 / 环境",2)
	line.add_child(attribution_option)
	page.add_child(line)
	var note = Label.new()
	note.text = "归因会改评审、证据、监督等轴；没有隐性道德总分。"
	note.add_theme_color_override("font_color",COLORS.muted)
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)

func _build_model_tab() -> void:
	var page = VBoxContainer.new()
	page.name = "决策模型"
	sim_tab.add_child(page)
	var intro = Label.new()
	intro.text = "离线规则为默认决策。百炼 decision-model-preview 只可从合法候选中建议动作，不写入世界事实。请求会包含合成角色状态，请勿放真实病例或私密资料。"
	intro.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(intro)
	model_status = Label.new()
	model_status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(model_status)
	model_button = Button.new()
	model_button.text = "显式启用本流程百炼测试"
	model_button.toggle_mode = true
	model_button.toggled.connect(_toggle_model)
	page.add_child(model_button)
	var test = Button.new()
	test.text = "向模型请求选中人物建议（需运行中）"
	test.pressed.connect(_request_model_test)
	page.add_child(test)
	var budget = Label.new()
	budget.text = "调用预算：本次进程最多 3 次；必须同时配置 DASHSCOPE_API_KEY 与 SHIFT_BAILIAN_BASE_URL（HTTPS）。新开局关闭远程调用。失败时保持离线规则。"
	budget.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	budget.add_theme_color_override("font_color",COLORS.muted)
	page.add_child(budget)

func _build_settings_tab() -> void:
	var page = VBoxContainer.new()
	page.name = "可读性设置"
	sim_tab.add_child(page)
	var low = CheckButton.new()
	low.text = "降低侧写分形细节"
	low.toggled.connect(func(v): low_effects=v; _update_profile())
	page.add_child(low)
	var clinical = CheckButton.new()
	clinical.text = "显示档案中的临床术语"
	clinical.button_pressed = true
	clinical.toggled.connect(func(v): clinical_terms=v; _update_profile())
	page.add_child(clinical)
	var fade = CheckButton.new()
	fade.text = "强制处置仅以记录 / 空间结果表现（默认）"
	fade.button_pressed = true
	fade.disabled = true
	page.add_child(fade)
	var note = Label.new()
	note.text = "自述、角色目标与岗位能力不由诊断标签替代。设置不移除决定及其后果。"
	note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	page.add_child(note)

func _build_planner_panel() -> Control:
	planning_panel = PanelContainer.new()
	planning_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col = VBoxContainer.new()
	planning_panel.add_child(col)
	var header = HBoxContainer.new()
	var label = Label.new()
	label.text = "排班 / 配给 / 权限棋盘"
	label.add_theme_font_size_override("font_size",18)
	header.add_child(label)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(spacer)
	var hint = Label.new()
	hint.text = "已知拒绝提前显示 · 履行仍不保证"
	hint.add_theme_color_override("font_color",COLORS.muted)
	header.add_child(hint)
	col.add_child(header)
	var board_options = HBoxContainer.new()
	board_options.add_child(_label("窗口"))
	route_option = OptionButton.new()
	for text in SIM_SCRIPT.new().ROUTE_LABELS:
		route_option.add_item(text)
	board_options.add_child(route_option)
	board_options.add_child(_label("配给"))
	allocation_option = OptionButton.new()
	for text in SIM_SCRIPT.new().ALLOCATION_LABELS:
		allocation_option.add_item(text)
	board_options.add_child(allocation_option)
	board_options.add_child(_label("记录"))
	records_option = OptionButton.new()
	for text in SIM_SCRIPT.new().RECORD_LABELS:
		records_option.add_item(text)
	board_options.add_child(records_option)
	col.add_child(board_options)
	var isolation_row = HBoxContainer.new()
	isolation_row.add_child(_label("限期隔离申请"))
	isolation_option = OptionButton.new()
	isolation_option.add_item("不申请",0)
	isolation_row.add_child(isolation_option)
	reason_edit = LineEdit.new()
	reason_edit.placeholder_text = "申请理由（选择对象后必填）；下段强制复核"
	reason_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	isolation_row.add_child(reason_edit)
	col.add_child(isolation_row)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	var rows = VBoxContainer.new()
	rows.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rows.add_theme_constant_override("separation",4)
	scroll.add_child(rows)
	for task_row in ["居民兼任岗位 · 每人每段一项主要安排"]:
		var lh = Label.new()
		lh.text = task_row
		lh.add_theme_color_override("font_color",COLORS.muted)
		rows.add_child(lh)
	var headerline = HBoxContainer.new()
	for pair in [["选择对象",220],["安排任务",188],["传达方式",164],["已知条件",300]]:
		var cell = Label.new()
		cell.text = pair[0]
		cell.custom_minimum_size.x = pair[1]
		cell.add_theme_color_override("font_color",COLORS.muted)
		headerline.add_child(cell)
	rows.add_child(headerline)
	for p in sim_resident_definitions():
		var line = HBoxContainer.new()
		line.add_theme_constant_override("separation",5)
		line.custom_minimum_size.y = 43
		var person_button = Button.new()
		person_button.text = p.name+" · "+p.role
		person_button.custom_minimum_size.x = 220
		person_button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		person_button.pressed.connect(func(): _select_person(p.id))
		line.add_child(person_button)
		var task = OptionButton.new()
		task.custom_minimum_size.x = 188
		for key in SIM_SCRIPT.new().TASK_ORDER:
			task.add_item(str(SIM_SCRIPT.new().TASKS[key].label),SIM_SCRIPT.new().TASK_ORDER.find(key))
		line.add_child(task)
		var approach = OptionButton.new()
		approach.custom_minimum_size.x = 164
		for label_text in SIM_SCRIPT.new().APPROACH_LABELS:
			approach.add_item(label_text)
		line.add_child(approach)
		var known = Label.new()
		known.custom_minimum_size.x = 300
		known.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		known.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		known.add_theme_font_size_override("font_size",12)
		line.add_child(known)
		rows.add_child(line)
		plan_rows[p.id] = {"task":task,"approach":approach,"hint":known,"person":person_button}
	var bottom = HBoxContainer.new()
	var count = Label.new()
	count.text = "工时 2/人；任务批次化，不做自由建设。拒绝、休息、照料与自利行动都占用同一段时间。"
	count.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	count.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bottom.add_child(count)
	var execute = Button.new()
	execute.text = "锁定安排并执行（段末揭示）"
	execute.pressed.connect(_execute_plan)
	bottom.add_child(execute)
	var next = Button.new()
	next.text = "读完报告 / 进入下一段"
	next.pressed.connect(_next_segment)
	bottom.add_child(next)
	col.add_child(bottom)
	return planning_panel

func _build_report_panel() -> Control:
	review_panel = PanelContainer.new()
	review_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var col = VBoxContainer.new()
	review_panel.add_child(col)
	var head = HBoxContainer.new()
	var title = Label.new()
	title.text = "多源交班 / 因果复盘"
	title.add_theme_font_size_override("font_size",18)
	head.add_child(title)
	var spacer = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(spacer)
	report_filter = OptionButton.new()
	for f in ["全部来源","本人陈述","机构 / 上级","关系 / 冲突","物资 / 设备","过往片段","外部社区"]:
		report_filter.add_item(f)
	report_filter.item_selected.connect(func(_i): _render_reports())
	head.add_child(report_filter)
	col.add_child(head)
	var phase = Label.new()
	phase.text = "报告注明来源、依据与限制。相互矛盾的说法不会被一个全知裁判合并。"
	phase.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	phase.add_theme_color_override("font_color",COLORS.muted)
	col.add_child(phase)
	var scroll = ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_child(scroll)
	report_list = VBoxContainer.new()
	report_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(report_list)
	return review_panel

func _build_overlays() -> void:
	var overlay = PanelContainer.new()
	overlay.set_anchors_preset(Control.PRESET_CENTER)
	overlay.position = Vector2(-300,-150)
	overlay.custom_minimum_size = Vector2(600,300)
	overlay.visible = false
	add_child(overlay)
	ending_text = RichTextLabel.new()
	ending_text.bbcode_enabled = true
	ending_text.scroll_active = true
	ending_text.fit_content = true
	ending_text.custom_minimum_size = Vector2(570,280)
	overlay.add_child(ending_text)
	ending_panel = overlay
	help_label = Label.new()
	help_label.visible = false
	add_child(help_label)

	var intro = PanelContainer.new()
	intro.set_anchors_preset(Control.PRESET_CENTER)
	intro.position = Vector2(-330,-230)
	intro.custom_minimum_size = Vector2(660,460)
	add_child(intro)
	var intro_box = VBoxContainer.new()
	intro_box.add_theme_constant_override("separation",10)
	intro.add_child(intro_box)
	var intro_title = Label.new()
	intro_title.text = "耗竭线 / EXHAUSTION LINE · 原型说明"
	intro_title.add_theme_font_size_override("font_size",24)
	intro_box.add_child(intro_title)
	var intro_copy = RichTextLabel.new()
	intro_copy.bbcode_enabled = true
	intro_copy.fit_content = true
	intro_copy.custom_minimum_size = Vector2(620,300)
	intro_copy.text = "[b]这是一份可运行的设计原型。[/b]\n\n你将担任机构评估与协调员，在一座将居民称作‘试剂’的基地中安排岗位、配给、记录权限和限期隔离。居民同时承担岗位，也拥有自己的关系、边界、自述与过往。\n\n本原型包含：社会排斥、精神健康/诊断档案语言、机构分类、强制处置后果、资源不足、隐私和迁徙意象。强制过程不以具体暴力镜头呈现；执行阶段不会播放全知实时过程；报告会保留来源、冲突与未知。\n\n请注意：档案中的临床术语属于机构记录，不是游戏对人物的诊断；侧写图不是读心工具。设置中可弱化术语与分形细节。\n\n[font_color=#9babae]本流程没有中途 Game Over；班次会交接到终局。重新生成生态不会继承旧流程。[/font_color]"
	intro_box.add_child(intro_copy)
	var intro_button = Button.new()
	intro_button.text = "我已了解，开始这一班"
	intro_button.pressed.connect(func(): intro.visible=false)
	intro_box.add_child(intro_button)
	intro_panel = intro

var ending_panel: PanelContainer
var intro_panel: PanelContainer
var overlay_layer: CanvasLayer
var previous_mode = ""

func _connect_services() -> void:
	sim = SIM_SCRIPT.new()
	model_adapter = BAILIAN_SCRIPT.new()
	add_child(model_adapter)
	model_adapter.result_ready.connect(_model_result)

func sim_resident_definitions() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://data/residents.json"))
	return parsed if parsed is Array else []

func _label(text: String) -> Label:
	var l = Label.new()
	l.text = text
	return l

func _new_run(seed: int) -> void:
	ending_panel.visible = false
	if intro_panel:
		intro_panel.visible = false
	ending_shown = false
	model_button.button_pressed = false
	model_adapter.enabled = false
	model_adapter.used_requests = 0
	current_board.clear()
	sim.new_game(seed)
	seed_edit.text = str(seed)
	seed_label.text = "生态 Seed %d" % seed
	_reset_board()
	_set_review_mode(false)
	_refresh_all()
	_set_status("开局生态生成；新流程不继承旧进度。")

func _reset_board() -> void:
	current_board = sim.default_board()
	_reset_isolation()
	for p in sim.state.residents:
		var widgets: Dictionary = plan_rows[p.id]
		var task_index = SIM_SCRIPT.new().TASK_ORDER.find(current_board.assignments[p.id].task)
		widgets.task.select(maxi(0,task_index))
		widgets.approach.select(0)
	route_option.select(1)
	allocation_option.select(0)
	records_option.select(0)
	attribution_option.select(0)
	reason_edit.text = ""

func _collect_board() -> Dictionary:
	var board = current_board.duplicate(true)
	for p in sim.state.residents:
		var widgets: Dictionary = plan_rows[p.id]
		var task_id = str(SIM_SCRIPT.new().TASK_ORDER[widgets.task.selected])
		board.assignments[p.id] = {"task":task_id,"approach":str(SIM_SCRIPT.new().APPROACHES[widgets.approach.selected])}
	board.route = str(SIM_SCRIPT.new().ROUTES[route_option.selected])
	board.allocation = str(SIM_SCRIPT.new().ALLOCATIONS[allocation_option.selected])
	board.records = str(SIM_SCRIPT.new().RECORDS[records_option.selected])
	board.isolate = ""
	if isolation_option.selected>0:
		board.isolate = sim.state.residents[isolation_option.selected-1].id
	board.reason = reason_edit.text.strip_edges()
	var attr_index = attribution_option.selected
	board.attribution = ["unknown","individual","system"][clampi(attr_index,0,2)]
	return board

func _execute_plan() -> void:
	if sim.state.phase != "planning":
		_set_status("先读完多源报告，再进入下一段。")
		return
	var board = _collect_board()
	var errors = sim.validate_board(board)
	if not errors.is_empty():
		_set_status(" / ".join(errors))
		return
	current_board = board
	for p in sim.state.residents:
		var a = board.assignments[p.id]
		plan_rows[p.id].hint.text = sim.known_hint(p.id,a.task,a.approach,board)
	var result = sim.execute(board)
	if not result.get("ok",false):
		_set_status(" / ".join(result.get("errors",[])))
		return
	last_reports = result.reports
	_set_review_mode(true)
	_refresh_all()
	_render_reports()
	_set_status("執行已結束。有限切片已到達，執行過程不回放。")
	if result.get("finished",false):
		_show_ending()

func _next_segment() -> void:
	if sim.state.phase != "review":
		_set_status("先完成规划并执行当前段。")
		return
	if sim.state.finished:
		_show_ending()
		return
	sim.acknowledge_review()
	current_board = sim.default_board()
	for p in sim.state.residents:
		var widgets: Dictionary = plan_rows[p.id]
		var previous = sim.state.last_board.get("assignments",{}).get(p.id,{"task":current_board.assignments[p.id].task,"approach":"offer"})
		var next_task = previous.get("task",current_board.assignments[p.id].task)
		var idx = SIM_SCRIPT.new().TASK_ORDER.find(next_task)
		widgets.task.select(maxi(0,idx))
		widgets.approach.select(0)
		reason_edit.text = ""
	_reset_isolation()
	_set_review_mode(false)
	_refresh_all()
	_set_status("交班状态延续。本流程未结束；此段计划可自由调整。")

func _reset_isolation() -> void:
	isolation_option.clear()
	isolation_option.add_item("不申请",0)
	for i in range(sim.state.residents.size()):
		isolation_option.add_item(sim.state.residents[i].name,i+1)
	isolation_option.select(0)

func _set_review_mode(review: bool) -> void:
	planning_panel.modulate = Color(1,1,1,0.85 if review else 1.0)
	for row in plan_rows.values():
		row.task.disabled = review or sim.state.finished
		row.approach.disabled = review or sim.state.finished
	route_option.disabled = review or sim.state.finished
	allocation_option.disabled = review or sim.state.finished
	records_option.disabled = review or sim.state.finished
	isolation_option.disabled = review or sim.state.finished
	reason_edit.editable = not review and not sim.state.finished
	if sim.state.finished:
		for row in plan_rows.values():
			row.task.disabled = true
			row.approach.disabled = true

func _refresh_all() -> void:
	if sim.state.is_empty():
		return
	progress_label.text = sim.turn_label()
	status_label.text = "规划中" if sim.state.phase=="planning" else ("终局" if sim.state.finished else "待复盘")
	status_label.add_theme_color_override("font_color",COLORS.accent if sim.state.phase=="planning" else COLORS.warn)
	seed_label.text = "Seed %d" % int(sim.state.seed)
	for p in sim.state.residents:
		var widgets: Dictionary = plan_rows[p.id]
		widgets.person.text = "%s · %s · 疲劳 %d" % [p.name,p.role,int(p.fatigue)]
		if sim.state.phase == "planning":
			var task_id = SIM_SCRIPT.new().TASK_ORDER[widgets.task.selected]
			var approach = SIM_SCRIPT.new().APPROACHES[widgets.approach.selected]
			widgets.hint.text = sim.known_hint(p.id,task_id,approach,_collect_board())
	world.refresh(sim.state)
	_update_profile()
	_update_history()
	_refresh_model_status()
	_set_review_mode(sim.state.phase=="review")

func _select_person(person_id: String) -> void:
	selected_id = person_id
	selected_override = ""
	_update_profile()

func _update_profile() -> void:
	if sim == null or sim.state.is_empty():
		return
	var p = sim.visible_profile(selected_id)
	if p.is_empty():
		return
	profile_header.text = "%s  /  %s" % [p.name,p.role]
	graph.set_profile(p,low_effects)
	var output = "[b]可见的有限读数[/b]\n疲劳估计：%d/100（%s）\n本段行动：%s\n待满足供给记录：%d\n能力说明：%s\n边界：%s\n应对方式（非诊断标签）：%s\n" % [p.fatigue,p.fatigue_source,p.last_action,p.unmet,p.skill_note,p.boundary,p.coping]
	if clinical_terms:
		output += "\n[b]机构档案（带来源，不是行为脚本）[/b]\n%s\n" % p.institution_note
	output += "\n[b]已核查的过往片段[/b]\n"
	for fragment in p.history:
		output += "• %s\n" % fragment
	output += "\n图谱只提示可比较的关系/经历线索；不能读取完整动机或诊断。"
	profile_text.text = output

func _update_history() -> void:
	var content = "[b]当前焦点[/b] %s\n\n" % sim.current_focus()
	content += "[b]评审进度：%d[/b]   证据：%d   命令审查：%d   自主路径：%d\n" % [sim.state.assessment,sim.state.evidence,sim.state.scrutiny,sim.state.autonomy]
	content += "制度版本："+(" / ".join(sim.state.classification) if not sim.state.classification.is_empty() else "当前标准：参与＝同时到岗")+"\n\n"
	content += "[b]基地资源（实际可用库存）[/b]\n餐食 %d · 清水 %d · 维护件 %d · 可靠性 %d · 污染 %d\n\n" % [sim.state.stock.food,sim.state.stock.water,sim.state.stock.parts,sim.state.reliability,sim.state.pollution]
	content += "[b]关系与互助状态[/b]\n"
	for from_id in sim.state.relationships:
		for to_id in sim.state.relationships[from_id]:
			if sim.state.known_links.has(str(from_id)+":"+str(to_id)):
				content += "%s → %s：%d（方向性记录，不等于共同解释）\n" % [sim.resident(from_id).name,sim.resident(to_id).name,sim.state.relationships[from_id][to_id]]
	content += "\n[center]转运表、锁住的处理设施与档案中尚未出现的内容，都不会因为玩家点击一个按钮就自动成为已知。[/center]"
	history_text.text = content

func _render_reports() -> void:
	if report_list == null:
		return
	for child in report_list.get_children():
		child.queue_free()
	if last_reports.is_empty():
		var empty = Label.new()
		empty.text = "尚无执行切片。排班在左侧；点击锁定后，基地模拟运行一段。"
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		report_list.add_child(empty)
		return
	var filter_index = report_filter.selected if report_filter else 0
	for r in last_reports:
		if not _matches_filter(r,filter_index):
			continue
		var card = PanelContainer.new()
		card.add_theme_stylebox_override("panel",_style(COLORS.panel2,COLORS.line,6))
		var box = VBoxContainer.new()
		box.add_theme_constant_override("separation",3)
		card.add_child(box)
		var head = HBoxContainer.new()
		var source = Label.new()
		source.text = str(r.source)
		source.add_theme_color_override("font_color",_kind_color(str(r.kind)))
		source.add_theme_font_size_override("font_size",15)
		head.add_child(source)
		var spacer = Control.new()
		spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		head.add_child(spacer)
		var kind = Label.new()
		kind.text = str(r.kind)+" · 第%d段" % int(r.turn)
		kind.add_theme_color_override("font_color",COLORS.muted)
		head.add_child(kind)
		box.add_child(head)
		var body = Label.new()
		body.text = str(r.text)
		body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		box.add_child(body)
		var provenance = Label.new()
		provenance.text = "依据：%s\n边界：%s" % [r.basis,r.limit]
		provenance.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		provenance.add_theme_font_size_override("font_size",12)
		provenance.add_theme_color_override("font_color",COLORS.muted)
		box.add_child(provenance)
		report_list.add_child(card)

func _matches_filter(r: Dictionary,index: int) -> bool:
	if index==0:
		return true
	var kind = str(r.kind)
	match index:
		1: return kind=="self"
		2: return kind in ["institution","restriction","archive","handover"]
		3: return kind in ["relation","conflict"]
		4: return kind in ["inventory","environment"]
		5: return kind=="history"
		6: return kind=="external"
	return true

func _kind_color(kind: String) -> Color:
	if kind in ["self","relation"]: return Color("91bdac")
	if kind in ["conflict","restriction"]: return COLORS.warn
	if kind in ["history","archive"]: return Color("b29bc1")
	if kind in ["external","environment"]: return Color("88b5c4")
	return COLORS.text

func _show_candidates() -> void:
	var board = _collect_board()
	var assignment = board.assignments[selected_id]
	var options = sim.decision_candidates(selected_id,assignment,board)
	options.sort_custom(func(a,b): return float(a.score)>float(b.score))
	selected_override = str(options[0].id)
	var text = "[b]%s 的离线候选（仅建议，不读心）[/b]\n" % sim.resident(selected_id).name
	for option in options:
		text += "%s  ·  候选权重 %.1f  ·  %s\n" % [option.label,option.score," / ".join(option.tags)]
	text += "\n选择‘测试选中动作’可在本地覆盖规则一次。仅用于小规模调参，执行后即清除。"
	profile_text.text = text

func _apply_override() -> void:
	if selected_override.is_empty():
		_set_status("先生成该人物的离线候选列表。")
		return
	if sim.state.phase!="planning":
		_set_status("只有规划阶段可设置测试动作。")
		return
	sim.decision_overrides[selected_id] = selected_override
	_set_status("已给 %s 添加一次本地测试覆盖：%s。不会写入其人格或诊断。" % [sim.resident(selected_id).name,selected_override])

func _toggle_model(enabled: bool) -> void:
	model_adapter.enabled = enabled
	_refresh_model_status()

func _request_model_test() -> void:
	if sim.state.phase!="planning":
		model_status.text = "当前不在规划段；没有发送请求。"
		return
	var board = _collect_board()
	var a: Dictionary = board.assignments[selected_id]
	var candidates = sim.decision_candidates(selected_id,a,board)
	var p = sim.resident(selected_id)
	var context = {"round":int(sim.state.turn)+1,"fatigue_estimate":p.fatigue,"known_boundary":p.boundary,"current_task":a.task,"approach":a.approach,"private_history":"未发送","diagnosis":"未发送","human_message":"不发送，避免把玩家自由文本上传。"}
	var error_code = model_adapter.test_candidate(selected_id,context,candidates)
	if error_code!=OK:
		model_status.text = "未发请求。需显式启用、配置HTTPS端点与DASHSCOPE_API_KEY，且调用数不超预算。"
		return
	model_status.text = "已发送一条合成状态 / 合法候选请求。等待返回；规则系统仍是权威。"

func _model_result(result: Dictionary) -> void:
	if result.get("ok",false):
		selected_override = str(result.action_id)
		model_status.text = "百炼建议：%s。仅建议，不自动改变世界；可点击‘测试选中动作’一次性验证。标签：%s" % [selected_override," / ".join(result.get("rationale_tags",[]))]
	else:
		model_status.text = str(result.get("message","请求失败；继续离线规则。"))

func _refresh_model_status() -> void:
	if model_status == null or model_adapter == null:
		return
	var configured = model_adapter.configured()
	if not model_adapter.enabled:
		model_status.text = "远程测试关闭。离线规则/GOAP候选完整可玩。"
	elif not configured:
		model_status.text = "已启用，但未配置两个环境变量；不会发请求。"
	else:
		model_status.text = "已显式启用HTTPS测试；已用 %d / %d 次。请求不包含自由文本、诊断或私密历史。" % [model_adapter.used_requests,model_adapter.request_limit]

func _save_run() -> void:
	var error_code = sim.save_game()
	_set_status("本流程已保存到本机应用数据目录。" if error_code==OK else "存档失败：%s" % error_string(error_code))

func _load_run() -> void:
	var error_code = sim.load_game()
	if error_code!=OK:
		_set_status("无法读取本机流程存档：%s" % error_string(error_code))
		return
	model_adapter.enabled = false
	model_button.button_pressed = false
	current_board = sim.default_board()
	_reset_board()
	last_reports = sim.state.get("reports",[])
	_set_review_mode(sim.state.phase!="planning")
	_refresh_all()
	_render_reports()
	_set_status("已继续本流程存档；没有导入其他开局的进度。")

func _set_status(text: String) -> void:
	if status_label:
		status_label.tooltip_text = text
		status_label.text = text.left(24)

func _show_ending() -> void:
	if not sim.state.finished:
		return
	ending_panel.visible = true
	ending_shown = true
	var e = sim.state.ending
	var ax: Dictionary = e.axes
	ending_text.text = "[center][b][font_size=26]%s[/font_size][/b][/center]\n\n" % e.title
	ending_text.text += "[b]职称与身份[/b]\n%s\n\n[b]互助与社区[/b]\n%s\n\n[b]记录与责任[/b]\n%s\n\n" % [e.career,e.community,e.testimony]
	ending_text.text += "[b]分轴结算（不合并道德总分）[/b]\n评审 %d · 证据 %d · 秩序 %d · 自主 %d · 外部关系 %d · 审查 %d · 平均信任 %d\n未满足供给记录 %d · 互助行动 %d · 污染负担 %d\n\n" % [ax.assessment,ax.evidence,ax.order,ax.autonomy,ax.external,ax.scrutiny,ax.trust,ax.unserved,ax.mutual_aid,ax.pollution]
	ending_text.text += "[i]%s[/i]\n\n[center]新开局重新生成生态，不继承本流程进度。[/center]" % e.fixed

func _open_visual_lab() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var lab=VISUAL_LAB_SCRIPT.new()
	lab.theme = theme
	lab.state_data=sim.state.duplicate(true)
	layer.add_child(lab)
	lab.closed.connect(func():layer.queue_free())

func _open_asset_gallery() -> void:
	var layer = CanvasLayer.new()
	layer.layer = 20
	add_child(layer)
	var gallery=GALLERY_SCRIPT.new()
	gallery.theme = theme
	layer.add_child(gallery)
	gallery.closed.connect(func():layer.queue_free())

func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode==KEY_F6:
			_open_visual_lab()
		if event.keycode==KEY_F7:
			_open_asset_gallery()
		if event.keycode==KEY_ESCAPE and ending_panel and ending_panel.visible:
			ending_panel.visible = false
			get_viewport().set_input_as_handled()
