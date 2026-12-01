extends Control
## 捏人界面：左侧名单，右侧可旋转 3D 体素预览 + 可观察行为。
##
## 设计依据（用户已确认）：
##  - 名单 + 单体素预览
##  - 可旋转的 3D 预览
##  - 全随机，玩家可重抽可微调
##  - 心理层只展示可观察行为，不展示诊断名
##  - 外观全身分块：头/躯干/四肢/衣物/配件

const FACTORY = preload("res://resident_factory.gd")
const AVATAR = preload("res://voxel_avatar.gd")
const UITHEME = preload("res://ui_theme.gd")
const LOCALE = preload("res://locale_service.gd")
var locale = LOCALE.new()

func _tr(key:String, fallback:String="") -> String:
	return locale.lookup(key, fallback)

signal roster_confirmed(roster: Array)
signal back_requested

var scenario: Dictionary = {}
var world_seed: int = 0
var tutorial_mode := false
var tutorial_selection_made := false
var _tutorial_hint: Label
var _confirm_button: Button
var roster: Array = []
var factory

var _list: VBoxContainer
var _preview_root: Node3D
var _avatar_builder
var _camera: Camera3D
var _detail: RichTextLabel
var _name_edit: LineEdit
var _selected_index := 0
var _cam_yaw := 0.35
var _cam_pitch := 0.18
var _cam_dist := 4.2
var _last_preview_signature := ""

func setup(sc: Dictionary, seed_value: int, teach_mode: bool = false) -> void:
	scenario = sc
	world_seed = seed_value
	tutorial_mode = teach_mode
	factory = FACTORY.new()
	factory.setup(seed_value)
	roster = factory.make_roster(SCEN_COUNT(), seed_value)

func SCEN_COUNT() -> int:
	return _scenario_count()

func _scenario_count() -> int:
	var roster_cfg: Dictionary = scenario.get("roster", {})
	return clampi(int(roster_cfg.get("count", 8)),
		int(roster_cfg.get("min_count", 1)), int(roster_cfg.get("max_count", 12)))

func _ready() -> void:
	UITHEME.set_locale_code(locale.locale)
	UITHEME.apply(self)
	_build_ui()
	_refresh_list()
	_select(0)

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 10)
	margin.add_child(root)

	# 顶栏
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 12)
	root.add_child(top)
	var back := Button.new()
	back.name = "BackButton"
	back.text = _tr("creator.back", "← 返回场景")
	back.pressed.connect(func(): back_requested.emit())
	top.add_child(back)
	var title := Label.new()
	var scenario_id:=str(scenario.get("id", ""))
	title.text = _tr("creator.roster_title", "本班次名单") + " · " + locale.lookup("scenario." + scenario_id + ".label", str(scenario.get("label", "")))
	title.add_theme_font_size_override("font_size", 25)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(title)
	var reroll_all := Button.new()
	reroll_all.text = _tr("creator.reroll_all", "全班重抽")
	reroll_all.pressed.connect(_reroll_all)
	top.add_child(reroll_all)
	var confirm := Button.new()
	confirm.name = "ConfirmRoster"
	confirm.text = _tr("creator.confirm", "进楼 →")
	if tutorial_mode:
		confirm.text = _tr("tutorial.roster.confirm", "确认教学名单，进楼 →")
		confirm.disabled = true
	_confirm_button = confirm
	confirm.custom_minimum_size = Vector2(120, 0)
	confirm.pressed.connect(_on_confirm)
	top.add_child(confirm)

	if tutorial_mode:
		_tutorial_hint = Label.new()
		_tutorial_hint.name = "TutorialRosterHint"
		_tutorial_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_tutorial_hint.custom_minimum_size.y = 42
		_tutorial_hint.add_theme_color_override("font_color", Color("d9b983"))
		_tutorial_hint.text = _tr("tutorial.roster.select", "选择一位居民，并阅读右侧的能力、观察、需要与压力边界。读完后再确认名单。")
		root.add_child(_tutorial_hint)

	var body := HSplitContainer.new()
	body.split_offset = 300
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# 左：名单
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(290, 0)
	body.add_child(scroll)
	_list = VBoxContainer.new()
	_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_list.add_theme_constant_override("separation", 4)
	scroll.add_child(_list)

	# 中：3D 预览
	var preview_panel := SubViewportContainer.new()
	preview_panel.custom_minimum_size = Vector2(440, 0)
	preview_panel.stretch = true
	body.add_child(preview_panel)

	var vp := SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = false
	vp.handle_input_locally = false
	vp.msaa_3d = Viewport.MSAA_2X
	preview_panel.add_child(vp)

	_preview_root = Node3D.new()
	vp.add_child(_preview_root)

	var env := WorldEnvironment.new()
	var e := Environment.new()
	e.background_mode = Environment.BG_COLOR
	e.background_color = Color("15222b")
	e.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	e.ambient_light_color = Color("9bb0b5")
	e.ambient_light_energy = 0.85
	env.environment = e
	_preview_root.add_child(env)

	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-42, -34, 0)
	sun.light_energy = 1.15
	sun.shadow_enabled = true
	_preview_root.add_child(sun)
	var fill := DirectionalLight3D.new()
	fill.rotation_degrees = Vector3(-18, 150, 0)
	fill.light_color = Color("87a5b5")
	fill.light_energy = 0.3
	_preview_root.add_child(fill)

	_camera = Camera3D.new()
	_camera.fov = 34.0
	_preview_root.add_child(_camera)

	_avatar_builder = AVATAR.new()
	_preview_root.add_child(_avatar_builder)

	# 地面阴影参照
	var floor_mi := MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(0.9, 0.9)
	floor_mi.mesh = pm
	var fmat := StandardMaterial3D.new()
	fmat.albedo_color = Color("16242c")
	floor_mi.material_override = fmat
	floor_mi.position = Vector3(0.0, -0.004, -0.02)
	_preview_root.add_child(floor_mi)
	_floor_mi = floor_mi

	# 右：详情
	var detail_scroll := ScrollContainer.new()
	detail_scroll.custom_minimum_size = Vector2(360, 0)
	body.add_child(detail_scroll)
	_detail = RichTextLabel.new()
	_detail.bbcode_enabled = true
	_detail.fit_content = true
	_detail.scroll_active = false
	_detail.custom_minimum_size = Vector2(340, 0)
	_detail.add_theme_font_size_override("normal_font_size", 16)
	detail_scroll.add_child(_detail)

	# 底栏：微调
	var bottom := HBoxContainer.new()
	bottom.add_theme_constant_override("separation", 8)
	root.add_child(bottom)

	var name_label := Label.new()
	name_label.text = _tr("creator.name", "名字")
	bottom.add_child(name_label)
	_name_edit = LineEdit.new()
	_name_edit.custom_minimum_size = Vector2(140, 0)
	_name_edit.text_submitted.connect(_on_rename)
	bottom.add_child(_name_edit)
	var apply_name := Button.new()
	apply_name.text = _tr("creator.apply", "应用")
	apply_name.pressed.connect(func(): _on_rename(_name_edit.text))
	bottom.add_child(apply_name)

	var reroll_one := Button.new()
	reroll_one.text = _tr("creator.reroll_one", "换一个人")
	reroll_one.pressed.connect(_reroll_selected)
	bottom.add_child(reroll_one)
	var reroll_avatar := Button.new()
	reroll_avatar.text = _tr("creator.reroll_avatar", "换外观")
	reroll_avatar.pressed.connect(_reroll_avatar)
	bottom.add_child(reroll_avatar)
	var reroll_psyche := Button.new()
	reroll_psyche.text = _tr("creator.reroll_behavior", "换行为侧写")
	reroll_psyche.pressed.connect(_reroll_psyche)
	bottom.add_child(reroll_psyche)

	_update_camera()

var _floor_mi: MeshInstance3D

func _refresh_list() -> void:
	for c in _list.get_children():
		c.queue_free()
	for i in range(roster.size()):
		var p: Dictionary = roster[i]
		var btn := Button.new()
		btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
		btn.toggle_mode = true
		btn.button_pressed = (i == _selected_index)
		btn.custom_minimum_size = Vector2(0, 46)
		# 不显示文化族/人种标签。名单上只有名字。
		btn.text = str(p.name)
		btn.pressed.connect(_select.bind(i, true))
		_list.add_child(btn)

func _select(index: int, user_action: bool = false) -> void:
	if roster.is_empty():
		return
	_selected_index = clampi(index, 0, roster.size() - 1)
	for i in range(_list.get_child_count()):
		var b := _list.get_child(i) as Button
		if b != null:
			b.button_pressed = (i == _selected_index)
	var p: Dictionary = roster[_selected_index]
	_name_edit.text = str(p.name)
	var preview_signature := JSON.stringify({"avatar":p.get("avatar",{}),"fatigue":p.get("fatigue",0),"wellness":p.get("wellness",100),"sick":p.get("sick",false),"injured":p.get("injured",false),"anger":p.get("anger",20)})
	if preview_signature != _last_preview_signature:
		_avatar_builder.build_rig(p.avatar, {
			"fatigue": int(p.get("fatigue", 0)),
			"wellness": int(p.get("wellness", 100)),
			"sick": bool(p.get("sick", false)),
			"injured": bool(p.get("injured", false)),
			"anger": int(p.get("anger", 20)),
		}, "idle", 0.030)
		_last_preview_signature = preview_signature
	# 相机按身高对齐
	var bounds: Vector3 = _avatar_builder.bounds()
	_cam_target_y = bounds.y * 0.48
	_update_camera()
	_refresh_detail()
	if tutorial_mode and user_action:
		tutorial_selection_made = true
		if is_instance_valid(_tutorial_hint):
			_tutorial_hint.text = _tr("tutorial.roster.read", "已选择居民。请读完右侧「能做的 / 你观察到的 / 需要 / 受不了」，再确认名单。")
		if is_instance_valid(_confirm_button):
			_confirm_button.disabled = false

var _cam_target_y := 0.9

func _refresh_detail() -> void:
	var p: Dictionary = roster[_selected_index]
	var obs: Dictionary = factory.observable_only(p)
	var lines: Array = []
	lines.append("[font_size=20][color=#e1e3d6]%s[/color][/font_size]" % str(p.name))
	var nd: Dictionary = p.get("name_data", {})
	var titles: Dictionary = nd.get("titles", {})
	var tline: Array = []
	for layer in ["institution", "peer", "formal"]:
		if titles.has(layer):
			tline.append(str(titles[layer]))
	if not tline.is_empty():
		lines.append("[color=#8fa3a0]%s [b]%s[/b][/color]" % [_tr("creator.titles", "别人这样叫她/他："), " · ".join(tline)])
	if str(nd.get("call_sign", "")) != "":
		lines.append("[color=#8fa3a0]%s %s[/color]" % [_tr("creator.callsign", "呼号"), str(nd.call_sign)])
	lines.append("")
	lines.append("[color=#a4c6a8]%s[/color]" % _tr("creator.can_do", "能做的"))
	lines.append("  " + str(p.get("skill_note", "")))
	lines.append("")
	lines.append("[color=#d9b983]%s[/color]" % _tr("creator.observed", "你观察到的"))
	for o in obs.get("observable", []):
		lines.append("  · %s" % str(o))
	if not (obs.get("defense_observable", []) as Array).is_empty():
		lines.append("")
		lines.append("[color=#d9b983]%s[/color]" % _tr("creator.under_pressure", "压力下的样子"))
		for o in obs.defense_observable:
			lines.append("  · %s" % str(o))
		lines.append("  [color=#8fa3a0]%s %s[/color]" % [_tr("creator.cost", "代价："), str(obs.get("defense_cost", ""))])
	lines.append("")
	lines.append("[color=#8fa3a0]%s[/color]  " % _tr("creator.needs", "需要") + "、".join(obs.get("needs", [])))
	lines.append("[color=#8fa3a0]%s[/color]  " % _tr("creator.stressors", "受不了") + "、".join(obs.get("stressors", [])))
	lines.append("")
	lines.append("[color=#8fa3a0]%s[/color]" % _tr("creator.boundary", "除此之外的猜测都是猜测。名单上不会写诊断。"))
	_detail.text = "\n".join(lines)

func _on_rename(value: String) -> void:
	if value.strip_edges().is_empty():
		return
	roster[_selected_index] = factory.tweak(roster[_selected_index], "name", value.strip_edges())
	_refresh_list()
	_select(_selected_index)

func _reroll_selected() -> void:
	var used: Dictionary = {}
	for i in range(roster.size()):
		if i != _selected_index:
			used[str(roster[i].name)] = true
	roster[_selected_index] = factory.make_resident(_selected_index, world_seed, used)
	_refresh_list()
	_select(_selected_index)

func _reroll_avatar() -> void:
	roster[_selected_index] = factory.tweak(roster[_selected_index], "reroll_avatar", null)
	_select(_selected_index)

func _reroll_psyche() -> void:
	roster[_selected_index] = factory.tweak(roster[_selected_index], "reroll_psyche", null)
	_select(_selected_index)

func _reroll_all() -> void:
	world_seed += 1
	factory.setup(world_seed)
	roster = factory.make_roster(_scenario_count(), world_seed)
	_refresh_list()
	_select(0)

func _on_confirm() -> void:
	if tutorial_mode and not tutorial_selection_made:
		if is_instance_valid(_tutorial_hint):
			_tutorial_hint.text = _tr("tutorial.roster.select", "选择一位居民，并阅读右侧的能力、观察、需要与压力边界。读完后再确认名单。")
		return
	roster_confirmed.emit(roster)
	hide()

# ─── 鼠标旋转/缩放 ───
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and (event.button_mask & MOUSE_BUTTON_MASK_LEFT) != 0:
		_cam_yaw -= event.relative.x * 0.01
		_cam_pitch = clampf(_cam_pitch + event.relative.y * 0.008, -0.4, 0.9)
		_update_camera()
	elif event is InputEventMouseButton and event.pressed:
		if event.button_index == MOUSE_BUTTON_WHEEL_UP:
			_cam_dist = clampf(_cam_dist - 0.18, 1.2, 5.0)
			_update_camera()
		elif event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_cam_dist = clampf(_cam_dist + 0.18, 1.2, 5.0)
			_update_camera()

func _update_camera() -> void:
	if _camera == null:
		return
	var offset := Vector3(
		sin(_cam_yaw) * _cam_dist * cos(_cam_pitch),
		_cam_target_y + _cam_dist * 0.30 + sin(_cam_pitch) * _cam_dist,
		cos(_cam_yaw) * _cam_dist * cos(_cam_pitch))
	_camera.position = offset
	_camera.look_at(Vector3(0.0, _cam_target_y, 0.0), Vector3.UP)


## 预览姿态：按岗位挑一个能看出"这人在干什么"的姿势。
## 不做成随机——否则同一个角色每次打开都不一样，没法比较。
func _pose_for(p: Dictionary) -> String:
	var role := str(p.get("role", ""))
	match role:
		"maintenance", "engineer":
			return "reach"
		"quartermaster", "logistics":
			return "carry"
		"medic":
			return "lean"
		"keeper", "archivist":
			return "sit"
		_:
			return "idle"
