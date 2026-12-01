extends Control
## 入局编排器：标题页 → 剧本选择 → 捏人 → 从 PCG 入口节点进楼。
##
## 设计依据（用户已确认）：
##  - 标题页直接用剧本名
##  - 入口链必须整条跑通
##  - 玩家作为管理者报到入职，接交班
##  - 从 PCG 骨架的 entrance 节点进

const TITLE = preload("res://title_screen.gd")
const MAIN_MENU = preload("res://main_menu.gd")
const GAMEPLAY = preload("res://game_shell.gd")
const CREATOR = preload("res://resident_creator.gd")
const SCEN = preload("res://scenario_library.gd")
const HABITAT = preload("res://pcg_habitat.gd")
const UITHEME = preload("res://ui_theme.gd")
const LOCALE = preload("res://locale_service.gd")
var locale = LOCALE.new()

func _tr(key:String, fallback:String="") -> String:
	return locale.lookup(key, fallback)

signal entry_ready(payload: Dictionary)

var main_menu
var title_screen
var creator
var _selected_scenario: Dictionary = {}
var _world_seed: int = 0
var _roster: Array = []
var _run_kind := "normal"
var _tutorial_scenario_id := "tutorial_handover"
var _tutorial_seed := 20261201
var _loading_layer: Control
var _loading_title: Label
var _loading_detail: Label
var _loading_bar: ProgressBar

func begin(world_seed: int = 0) -> void:
	_world_seed = world_seed if world_seed != 0 else int(Time.get_unix_time_from_system())
	_build_main_menu()

func _build_main_menu() -> void:
	main_menu = MAIN_MENU.new()
	main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(main_menu)
	main_menu.start_new_requested.connect(_on_start_new_requested)
	main_menu.tutorial_requested.connect(_on_tutorial_requested)
	main_menu.continue_requested.connect(_on_continue_requested)

func _on_start_new_requested() -> void:
	_run_kind = "normal"
	if is_instance_valid(main_menu):
		main_menu.hide()
	_build_title(false)

func _on_tutorial_requested() -> void:
	_run_kind = "tutorial"
	_world_seed = _tutorial_seed
	if is_instance_valid(main_menu):
		main_menu.hide()
	_build_title(true)

func _build_title(tutorial_mode: bool = false) -> void:
	if is_instance_valid(main_menu):
		main_menu.hide()
	if is_instance_valid(title_screen) and bool(title_screen.tutorial_mode) == tutorial_mode:
		title_screen.show()
		return
	if is_instance_valid(title_screen):
		title_screen.queue_free()
	title_screen = TITLE.new()
	title_screen.tutorial_mode = tutorial_mode
	title_screen.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(title_screen)
	title_screen.scenario_chosen.connect(_on_scenario_chosen)
	title_screen.back_requested.connect(_on_back_to_main_menu)

func _on_back_to_main_menu() -> void:
	_run_kind = "normal"
	if creator != null and is_instance_valid(creator):
		creator.queue_free()
		creator = null
	if is_instance_valid(title_screen):
		title_screen.hide()
	if is_instance_valid(main_menu):
		main_menu.refresh_save_state()
		main_menu.show()

func _on_continue_requested() -> void:
	if not is_instance_valid(main_menu) or not main_menu.has_saved_run():
		if is_instance_valid(main_menu):
			main_menu.refresh_save_state()
		return
	main_menu.hide()
	var shell = GAMEPLAY.new()
	shell.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(shell)
	await get_tree().process_frame
	if is_instance_valid(shell) and shell.has_method("_load_run"):
		shell.call("_load_run")

func finish_tutorial(shell:Node) -> void:
	if _run_kind != "tutorial":
		return
	show()
	_run_kind = "normal"
	_world_seed = int(Time.get_unix_time_from_system())
	if creator != null and is_instance_valid(creator):
		creator.queue_free()
		creator = null
	if is_instance_valid(title_screen):
		title_screen.queue_free()
		title_screen = null
	if is_instance_valid(shell):
		shell.queue_free()
	_build_title(false)

func _on_scenario_chosen(scenario: Dictionary) -> void:
	_selected_scenario = scenario
	_build_creator()

func _build_creator() -> void:
	creator = CREATOR.new()
	creator.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	creator.setup(_selected_scenario, _world_seed, _run_kind == "tutorial")
	add_child(creator)
	creator.roster_confirmed.connect(_on_roster_confirmed)
	creator.back_requested.connect(_on_creator_back)

func _on_creator_back() -> void:
	if creator != null and is_instance_valid(creator):
		creator.queue_free()
	creator = null
	if title_screen != null and is_instance_valid(title_screen):
		title_screen.show()

func _show_loading() -> void:
	if is_instance_valid(_loading_layer):
		return
	_loading_layer=Control.new()
	_loading_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_layer.mouse_filter=Control.MOUSE_FILTER_STOP
	var dim:=ColorRect.new()
	dim.color=Color(0.04,0.055,0.065,0.94)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_loading_layer.add_child(dim)
	var box:=PanelContainer.new()
	box.custom_minimum_size=Vector2(620,220)
	box.set_anchors_preset(Control.PRESET_CENTER)
	box.position=Vector2(-310,-110)
	_loading_layer.add_child(box)
	var content:=VBoxContainer.new()
	content.add_theme_constant_override("separation",12)
	box.add_child(content)
	_loading_title=Label.new()
	_loading_title.text=_tr("entry.loading.title", "正在准备设施")
	_loading_title.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_loading_title.add_theme_font_size_override("font_size",24)
	content.add_child(_loading_title)
	_loading_detail=Label.new()
	_loading_detail.text=_tr("entry.loading.detail", "请稍候，正在建立本局空间。")
	_loading_detail.horizontal_alignment=HORIZONTAL_ALIGNMENT_CENTER
	_loading_detail.autowrap_mode=TextServer.AUTOWRAP_WORD_SMART
	content.add_child(_loading_detail)
	_loading_bar=ProgressBar.new()
	_loading_bar.min_value=0
	_loading_bar.max_value=100
	_loading_bar.value=0
	_loading_bar.show_percentage=true
	content.add_child(_loading_bar)
	add_child(_loading_layer)

func _set_loading(value: float, title: String, detail: String) -> void:
	if not is_instance_valid(_loading_layer):
		_show_loading()
	_loading_bar.value=value
	_loading_title.text=title
	_loading_detail.text=detail
	await get_tree().process_frame

func _finish_loading() -> void:
	if is_instance_valid(_loading_layer):
		_loading_layer.queue_free()
		_loading_layer=null

func _on_roster_confirmed(roster: Array) -> void:
	_roster = roster
	if creator != null and is_instance_valid(creator):
		_world_seed = int(creator.world_seed)
	await _set_loading(8,_tr("entry.loading.roster", "正在读取名单"),_tr("entry.loading.roster_detail", "已确认居民名单，准备生成本局设施。"))
	var habitat = HABITAT.new()
	await _set_loading(25,_tr("entry.loading.habitat", "正在生成设施"),_tr("entry.loading.habitat_detail", "正在检查房间、楼层、入口和连通关系。"))
	var habitat_ok: bool = habitat.setup(_world_seed)
	var manifest: Dictionary = habitat.manifest.duplicate(true) if habitat_ok else {}
	manifest["valid"] = habitat_ok
	await _set_loading(68,_tr("entry.loading.space", "正在建立空间"),_tr("entry.loading.space_detail", "正在准备可行走地块、楼梯和岗位节点。"))
	var entrance := Vector2.ZERO
	var entrance_floor := 1
	if habitat_ok:
		var entry_node: Dictionary = {}
		for node_id in habitat.manifest.get("nodes", {}):
			var node: Dictionary = habitat.manifest.nodes[node_id]
			if str(node.get("kind", "")) in ["entry", "entrance"]:
				entry_node = node
				break
		var cell: Array = entry_node.get("cell", [])
		if cell.size() == 2:
			entrance = habitat.nearest((Vector2(float(cell[0]), float(cell[1])) + Vector2.ONE * 0.5) * float(habitat.manifest.get("cell_m", 0.5)))
		else:
			entrance = habitat.start_position(0)
		entrance_floor = int(entry_node.get("floor", 1))
	await _set_loading(86,_tr("entry.loading.resources", "正在准备资源"),_tr("entry.loading.resources_detail", "正在建立起始物资、目标和叙事参数。"))
	var payload := {
		"scenario": _selected_scenario,
		"roster": _roster,
		"world_seed": _world_seed,
		"manifest": manifest,
		"entrance": entrance,
		"entrance_floor": entrance_floor,
		"starting_supplies": SCEN.starting_supplies(_selected_scenario),
		"objectives": _selected_scenario.get("objectives", []),
		"narrator": _selected_scenario.get("narrator", {}),
		"run_kind": _run_kind,
	}
	await _set_loading(100,_tr("entry.loading.enter", "进入设施"),_tr("entry.loading.enter_detail", "准备完成，正在打开第一段简报。"))
	entry_ready.emit(payload)
	_finish_loading()
	hide()
