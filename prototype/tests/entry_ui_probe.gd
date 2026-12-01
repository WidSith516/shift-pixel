extends SceneTree
## 入局链实机探针：真的建出标题页、捏人页、3D 预览与入口坐标。
## 与 entry_chain_probe 的区别：那个只测数据层，这个测 UI 节点能不能实例化。
const ENTRY = preload("res://entry_flow.gd")
const TITLE = preload("res://title_screen.gd")
const CREATOR = preload("res://resident_creator.gd")
const AVATAR = preload("res://voxel_avatar.gd")
const SCEN = preload("res://scenario_library.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("UI PASS | ", label)
	else:
		failures.append(label)
		printerr("UI FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 标题页能实例化并列出剧本
	var title = TITLE.new()
	root.add_child(title)
	await process_frame
	check(title.get_child_count() > 0, "title_builds:%d" % title.get_child_count())
	var scenarios: Array = SCEN.load_all()
	check(scenarios.size() >= 3, "title_has_scenarios:%d" % scenarios.size())
	# 找卡片容器里的按钮
	var buttons_found := _count_buttons(title)
	check(buttons_found >= scenarios.size(), "title_buttons:%d" % buttons_found)
	check(title._enter_button.disabled, "enter_disabled_without_scenario")
	check(title._empty_hint.visible, "empty_state_explains_selection")
	var tutorial_title = TITLE.new()
	tutorial_title.tutorial_mode = true
	root.add_child(tutorial_title)
	await process_frame
	check(not tutorial_title._story_panel.visible, "tutorial_narration_controls_hidden")
	check(str(tutorial_title._selected.get("id", "")) == "tutorial_handover", "tutorial_scenario_locked")

	# 2. 选中剧本 → 详情填充
	title._on_pick(scenarios[0])
	await process_frame
	check(str(title._detail.text).length() > 40, "detail_filled:%d chars" % str(title._detail.text).length())
	if not scenarios[0].get("objectives", []).is_empty():
		var first_objective: Dictionary = scenarios[0].objectives[0]
		var detail_key := "scenario.%s.objective.%s.detail" % [str(scenarios[0].get("id", "")), str(first_objective.get("id", ""))]
		var objective_detail: String = title.locale.lookup(detail_key, str(first_objective.get("detail", "")))
		check(objective_detail.is_empty() or str(title._detail.text).contains(objective_detail), "objective_details_preserved_in_scroll_view")
	check(not title._selected.is_empty(), "scenario_selected")
	check(not title._enter_button.disabled, "enter_enabled_after_selection")

	# 3. 捏人页能实例化，人数按剧本
	var creator = CREATOR.new()
	creator.setup(scenarios[0], 20261108)
	root.add_child(creator)
	await process_frame
	var expected := SCEN.resident_count(scenarios[0])
	check(creator.roster.size() == expected, "creator_roster:%d/%d" % [creator.roster.size(), expected])
	check(creator._list.get_child_count() == expected, "creator_list_rows:%d" % creator._list.get_child_count())
	check(creator._preview_root != null and creator._camera != null, "creator_has_3d_preview")
	check(creator._avatar_builder != null, "creator_has_avatar_builder")
	check(_find_named(creator, "BackButton") or _find_button_text(creator, "← 返回场景") or _find_button_text(creator, "← Back"), "creator_has_back_navigation")
	# 角色已改为细体素管线：不再是几十个 BoxMesh，而是 1 个 MultiMesh。
	# 因此判据从"网格节点数"改为"体素格数 + MultiMesh 存在"。
	var builder = creator._avatar_builder
	var stats: Dictionary = builder.last_stats if builder != null else {}
	check(not stats.is_empty(), "avatar_builder_stats_present")
	var cell_count := int(stats.get("surface_cells", stats.get("cells", 0)))
	check(cell_count > 100, "avatar_voxel_cells:%d" % cell_count)
	if stats.has("bones"):
		check(int(stats.get("bones", 0)) >= 17, "avatar_rig_bones:%d" % int(stats.get("bones", 0)))
	var mm := 0
	var bx := 0
	if builder != null:
		var parts_root = builder.get_node_or_null("Parts")
		if parts_root != null:
			mm = _count_kind(parts_root, true) + _count_kind(parts_root, false, true)
			bx = _count_kind(parts_root, false)
	# 体素块现在烘成每个骨节一张 ArrayMesh（不再是 MultiMesh），
	# 判据改为"存在合批网格、且没有遗留的 BoxMesh 拼件"。
	check(mm >= 1, "avatar_has_batched_mesh:%d" % mm)
	check(bx == 0, "avatar_no_legacy_boxes:%d" % bx)

	# 4. 切换选中人 → 预览与详情都变
	var first_detail := str(creator._detail.text)
	creator._select(1)
	await process_frame
	check(str(creator._detail.text) != first_detail, "detail_changes_on_select")

	# 5. 详情不含诊断词
	var detail_text := str(creator._detail.text)
	check(not detail_text.contains("障碍"), "detail_no_disorder")
	check(not detail_text.contains("诊断后"), "detail_no_diagnosis_label")
	check(detail_text.contains("你观察到的") or detail_text.contains("What you observe"), "detail_has_observation_section")

	# 6. 换外观与换侧写都生效
	var before_avatar := str(creator.roster[1].avatar)
	creator._reroll_avatar()
	await process_frame
	check(str(creator.roster[1].avatar) != before_avatar, "reroll_avatar_effective")
	# 换行为侧写：曾经在 defenses 为权重字典时按数组下标访问而闪退
	var before_psyche := str(creator.roster[1].psyche)
	creator._reroll_psyche()
	await process_frame
	check(str(creator.roster[1].psyche) != before_psyche, "reroll_psyche_effective")
	check(not str(creator.roster[1].psyche.get("observable", [])).is_empty(),
		"reroll_psyche_keeps_observables")

	# 7. 全班重抽
	var before_names: Array = []
	for p in creator.roster:
		before_names.append(str(p.name))
	creator._reroll_all()
	await process_frame
	var changed := false
	for i in range(mini(before_names.size(), creator.roster.size())):
		if str(creator.roster[i].name) != str(before_names[i]):
			changed = true
			break
	check(changed, "reroll_all_changes_names")

	# 8. 入口编排器：走到进楼并给出坐标
	var entry = ENTRY.new()
	entry.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(entry)
	entry.begin(20261108)
	await process_frame
	check(entry.main_menu != null and entry.main_menu.visible, "entry_shows_main_menu")
	check(_find_named(entry.main_menu, "StartNew"), "main_menu_has_start_command")
	check(entry.main_menu.continue_button.disabled == not entry.main_menu.has_saved_run(), "continue_reflects_actual_save_state")
	entry.main_menu._show_about()
	await process_frame
	check(_find_named(entry.main_menu, "ContentNotesModal"), "main_menu_opens_content_and_ai_notes")
	entry.main_menu._about_layer.queue_free()
	entry.main_menu._about_layer = null
	entry._on_start_new_requested()
	await process_frame
	check(entry.title_screen != null and entry.title_screen.visible, "entry_opens_scenario_picker")
	entry._on_scenario_chosen(scenarios[0])
	await process_frame
	check(entry.creator != null, "entry_shows_creator")
	var payload_received: Array = []
	entry.entry_ready.connect(func(p): payload_received.append(p))
	entry._on_roster_confirmed(entry.creator.roster)
	for wait_frame in range(8):
		await process_frame
		if payload_received.size() == 1:
			break

	check(payload_received.size() == 1, "entry_emits_payload")
	if not payload_received.is_empty():
		var payload: Dictionary = payload_received[0]
		check(payload.has("entrance") and payload.entrance is Vector2, "payload_has_entrance")
		check(payload.manifest.valid, "payload_manifest_valid")
		check((payload.entrance as Vector2) != Vector2.ZERO, "payload_entrance_not_origin")
		check(int(payload.world_seed) == int(entry.creator.world_seed), "payload_uses_final_creator_seed")
		check((payload.roster as Array).size() == expected, "payload_roster_size")
		check(not (payload.starting_supplies as Dictionary).is_empty(), "payload_has_supplies")
		check(not (payload.objectives as Array).is_empty(), "payload_has_objectives")
		print("UI_ENTRY_JSON ", JSON.stringify({
			"entrance": [payload.entrance.x, payload.entrance.y],
			"floor": payload.entrance_floor,
			"roster": (payload.roster as Array).size(),
			"scenario": str(payload.scenario.label),
			"supplies": payload.starting_supplies,
		}))

	print("UI SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _find_named(node: Node, target: String) -> bool:
	if node.name == target:
		return true
	for c in node.get_children():
		if _find_named(c, target):
			return true
	return false

func _find_button_text(node: Node, text: String) -> bool:
	if node is Button and str((node as Button).text) == text:
		return true
	for c in node.get_children():
		if _find_button_text(c, text):
			return true
	return false

func _count_buttons(node: Node) -> int:
	var n := 0
	if node is Button:
		n += 1
	for c in node.get_children():
		n += _count_buttons(c)
	return n


func _count_kind(node: Node, want_multimesh: bool, any_mesh := false) -> int:
	var n := 0
	if want_multimesh and node is MultiMeshInstance3D:
		n += 1
	if any_mesh and node is MeshInstance3D and not (node is MultiMeshInstance3D):
		n += 1
	if (not want_multimesh) and not any_mesh and node is MeshInstance3D and not (node is MultiMeshInstance3D):
		if (node as MeshInstance3D).mesh is BoxMesh:
			n += 1
	for c in node.get_children():
		n += _count_kind(c, want_multimesh, any_mesh)
	return n
