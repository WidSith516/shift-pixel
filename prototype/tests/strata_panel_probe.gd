extends SceneTree
## 精神分析面板 × 分层图谱 集成探针（headless）。
##
## 断言：
##  1. 面板左列现在是 SubViewportContainer + 真 3D strata view（替换旧 2D 分形）
##  2. 图谱由该角色的实时数据构建：28 防御 + 6 因素 + 3 模式 + 8 情绪 + 行动节点
##  3. 行动节点来自 last_chosen（真实决策），不是静态配置
##  4. 点击防御 → 报告只有行为描述与代价，没有任何数字/权重（N2）
##  5. 点击行动节点 → request_focus_zone 发出且等于 last_zone（热点跳转）
##  6. 切换人员 → 图谱随之改变（每人独立）

const PANEL = preload("res://psyche_panel.gd")
const CBTS = preload("res://cbt_engine.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SP PASS | ", label)
	else:
		failures.append(label)
		printerr("SP FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var roster: Array = [_resident("r1", "甲", "hypervigilance", "scanning", "rest", 2),
		_resident("r2", "乙", "social_withdrawal", "avoidance", "assigned", 4)]
	var panel = PANEL.new()
	root.add_child(panel)
	panel.setup(roster)
	panel._refresh()
	await process_frame

	# 1. 3D 容器
	check(panel._graph_holder is SubViewportContainer, "graph_holder_is_viewport_container")
	var has_vp := false
	for c in panel._graph_holder.get_children():
		if c is SubViewport:
			has_vp = true
	check(has_vp, "subviewport_present")
	check(panel._strata_view != null, "strata_view_exists")

	# 2/3. 实时数据构建
	var st: Dictionary = panel._strata_view.geometry_stats()
	print("SP GEO ", st)
	var kinds: Dictionary = st.get("node_kinds", {})
	check(int(kinds.get("defense", 0)) == 28, "defenses_28")
	check(int(kinds.get("factor", 0)) == 6 and int(kinds.get("mode", 0)) == 3
		and int(kinds.get("emotion", 0)) == 8, "tiers_complete")
	check(int(kinds.get("act", 0)) == 1, "act_node_from_live_choice")
	var act_id := ""
	for n in panel._strata_view.spec.get("nodes", []):
		if str((n as Dictionary).get("kind", "")) == "act":
			act_id = str((n as Dictionary).get("id", ""))
	check(act_id == "act_rest", "act_is_residents_real_choice:%s" % act_id)

	# hypervigilance 的易感表应点亮 scanning（数据驱动，不是哈希）
	var scan_hot := 0.0
	for n in panel._strata_view.spec.get("nodes", []):
		var nd: Dictionary = n
		if str(nd.get("id", "")) == "scanning":
			scan_hot = float(nd.get("activation", 0.0))
	check(scan_hot > 0.5, "condition_susceptibility_lit:%.2f" % scan_hot)

	# 4. 防御点击 → 无数字报告（剥掉 bbcode 标签后检查正文）
	panel._on_graph_pick("numbing", "defense", "情感隔离")
	var note := _strip_bb(str(panel._graph_note.text))
	check(note.find("情感隔离") >= 0, "defense_note_shows_label")
	check(note.find("别人以为他不在乎") >= 0, "defense_note_shows_cost")
	check(_no_digits(note), "defense_note_no_numbers")

	# 5. 行动点击 → 热点跳转
	var got := {"z": -99}
	panel.request_focus_zone.connect(func(z: int): got["z"] = z)
	panel._on_graph_pick("act_rest", "act", "休息")
	check(int(got["z"]) == 2, "act_click_focuses_zone:%d" % int(got["z"]))

	# 6. 切换人员
	panel._select(1)
	await process_frame
	var act2 := ""
	for n in panel._strata_view.spec.get("nodes", []):
		if str((n as Dictionary).get("kind", "")) == "act":
			act2 = str((n as Dictionary).get("id", ""))
	check(act2 == "act_assigned", "per_resident_graph:%s" % act2)
	var av: float = 0.0
	for n in panel._strata_view.spec.get("nodes", []):
		var nd2: Dictionary = n
		if str(nd2.get("id", "")) == "avoidance":
			av = float(nd2.get("activation", 0.0))
	check(av > 0.5, "second_resident_avoidance_lit:%.2f" % av)

	# 7. 持续动态输入：决策变了 → 签名变 → 图自动重建（无需手动刷新）
	var r0: Dictionary = roster[0]
	r0["last_chosen"] = "refuse"
	panel._push_fractal_profile(r0)
	var act3 := ""
	for n in panel._strata_view.spec.get("nodes", []):
		if str((n as Dictionary).get("kind", "")) == "act":
			act3 = str((n as Dictionary).get("id", ""))
	check(act3 == "act_refuse", "live_refresh_on_decision:%s" % act3)

	# 8. 沟通是激活区：连问三次「近况」→ 被问状态累积过阈值 → social_smiling 点燃
	panel._select(0)
	await process_frame
	for i in range(3):
		panel._ask("recent")
	var st0: Dictionary = (roster[0].get("defense_state", {}) as Dictionary).get("active", {})
	check(st0.has("social_smiling"), "conversation_ignites_defense")

	# 9. 每人的分形规则不同：两个居民的 fractal 参数不一致
	var fr_a: Dictionary = panel._strata_view.spec.get("fractal", {})
	panel._select(1)
	await process_frame
	var fr_b: Dictionary = panel._strata_view.spec.get("fractal", {})
	check(str(fr_a.get("seed", "")) != str(fr_b.get("seed", "")), "per_person_fractal_seed")

	# 10. 侧边栏观察模式：单列、无展开按钮、末端心理状态提点、选人同步
	var side = PANEL.new()
	side.sidebar_mode = true
	root.add_child(side)
	side.setup(roster)
	side._refresh()
	await process_frame
	check(side._graph_holder is SubViewportContainer, "sidebar_graph_holder")
	check(side._graph_holder.custom_minimum_size.x >= 400, "sidebar_wide_viewport")
	check(side._mood_rt != null and str(side._mood_rt.text) != "", "sidebar_mood_notes")
	check(_no_digits(_strip_bb(str(side._mood_rt.text))), "mood_text_no_numbers")
	var no_expand := true
	for c in side.find_children("*", "Button", true, false):
		if str(c.text) == "展开":
			no_expand = false
	check(no_expand, "sidebar_no_expand_button")
	side.select_by_id("r2")
	await process_frame
	var act_s := ""
	for n in side._strata_view.spec.get("nodes", []):
		if str((n as Dictionary).get("kind", "")) == "act":
			act_s = str((n as Dictionary).get("id", ""))
	check(act_s == "act_assigned", "sidebar_select_by_id:%s" % act_s)
	side.queue_free()

	# 11. v5 认知行为闭环：事件长出歪曲与自动思维 → 对话反驳 → 重构变平
	var r1: Dictionary = roster[1]
	CBTS.update_person(r1, ["背后有人", "对方沉默", "有人对自己冷淡"], 3)
	var st1: Dictionary = (r1.get("cbt_state", {}) as Dictionary).get("distortions", {})
	var mr := float((st1.get("mind_reading", {}) as Dictionary).get("strength", 0.0))
	check(mr >= 0.35, "cbt_grows_from_events:%.2f" % mr)
	var th_n := ((r1.get("cbt_state", {}) as Dictionary).get("thoughts", []) as Array).size()
	check(th_n >= 1, "cbt_thought_grown:%d" % th_n)
	panel._select(1)
	await process_frame
	var dist_lit := 0
	for n in panel._strata_view.spec.get("nodes", []):
		var nd5: Dictionary = n
		if str(nd5.get("kind", "")) == "distortion" and float(nd5.get("strength", 0.0)) > 0.05:
			dist_lit += 1
	check(dist_lit >= 1, "graph_shows_distortions:%d" % dist_lit)
	# 被看见/被理解/关系变近 = 反驳证据：NPC 自己完成认知重构
	CBTS.update_person(r1, ["被对方看见", "被理解的感觉", "关系变近"], 4)
	var st2: Dictionary = (r1.get("cbt_state", {}) as Dictionary).get("distortions", {})
	var mr2 := float((st2.get("mind_reading", {}) as Dictionary).get("strength", 0.0))
	check(mr2 < mr, "cbt_restructured_by_dialogue:%.2f<%.2f" % [mr2, mr])
	# 表层灰阶：面板图里的模式/因素节点饱和度必须低
	var gray_ok := true
	for n in panel._strata_view.spec.get("nodes", []):
		var nd6: Dictionary = n
		if str(nd6.get("kind", "")) in ["mode", "factor"]:
			if (nd6.get("color", Color.WHITE) as Color).s > 0.2:
				gray_ok = false
	check(gray_ok, "panel_surface_grayscale")

	print("SP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("SP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)


func _strip_bb(s: String) -> String:
	# 去掉 [tag]...[/tag] 结构，只留正文
	var re := RegEx.create_from_string("\\[[^\\]]*\\]")
	return re.sub(s, "", true)


func _no_digits(s: String) -> bool:
	for i in range(s.length()):
		var c := s[i]
		if c >= "0" and c <= "9":
			return false
	return true


func _resident(id: String, name: String, cond: String, own_def: String,
		chosen: String, zone: int) -> Dictionary:
	var parts := {
		"defence": {chosen: 0.62}, "condition": {chosen: 0.55},
		"need": {chosen: 0.7}, "boundary": {chosen: 0.5},
		"relation": {chosen: 0.5}, "institution": {chosen: 0.9},
	}
	return {
		"id": id, "name": name, "anger": 30, "fatigue": 55, "trust": 40,
		"solidarity": 60, "wellness": 52, "unmet": 1,
		"psyche": {"condition_id": cond, "defense_id": own_def},
		"defense_state": {"active": {own_def: {"intensity": 0.7,
			"collapse": {"state": "warning"}}}},
		"last_score_parts": parts,
		"last_chosen": chosen,
		"last_zone": zone,
		"last_action": "后撤 / 休息" if chosen == "rest" else "按安排去了岗位",
		"memory": [], "history": [],
	}
