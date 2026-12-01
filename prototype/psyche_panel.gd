extends Control
## 精神分析面板：边栏观察区 + 可展开全屏。
##
## 设计依据（用户确认）：
##  - 独立边栏观察分形，可展开全屏
##  - 可主动分析并绘制图谱（花时间，基于部分信息）
##  - 通过沟通问近况与关系
##  - 只外显不阐释，不给数值
##
## 布局：
##   左：分形体素图（SVG 绘制）
##   中：可观察行为、前兆
##   右：对话（问近况 / 问关系 / 精神分析）

signal closed
signal request_talk(person_id: String, topic: String)
signal request_focus_zone(zone: int)

const GRAPHSPEC = preload("res://psyche_graph_spec.gd")
const STRATA_LAYOUT = preload("res://psyche_strata_layout.gd")
const STRATA_VIEW = preload("res://psyche_strata_view.gd")
const DE = preload("res://defense_engine.gd")
const CBTS = preload("res://cbt_engine.gd")
const PG = preload("res://psyche_graph.gd")
const CS = preload("res://collapse_system.gd")
const COOP = preload("res://cooperation_layer.gd")

var residents: Array = []
var run_state: Dictionary = {}
var selected_index := 0
var _expanded := false
var _graph_holder: SubViewportContainer
var _strata_view = null
var _strata_layout = null
var _engine = null
var _graph_note: RichTextLabel
var _obs_rt: RichTextLabel
var _talk_rt: RichTextLabel
var _name_label: Label
var _status_label: Label
var _analysis_rounds: Dictionary = {}
var _known: Dictionary = {}
var _live_t := 0.0
var _live_sig := ""
var _pending_animate := true
## 侧边栏观察模式：单列布局，停靠在场景旁边（不是模态弹窗）
var sidebar_mode := false
var _mood_rt: RichTextLabel
var _last_spec: Dictionary = {}

func setup(roster: Array, state_data: Dictionary = {}) -> void:
	residents = roster
	run_state = state_data

func _ready() -> void:
	set_process(true)
	_build()
	_refresh()

func _process(_delta: float) -> void:
	# 只读来源视图不轮询隐藏心理状态。
	return
func _sync_viewport_size() -> void:
	# 渲染目标跟随容器真实尺寸：避免 stretch 拉伸变形，相机按真实纵横比取景
	if _graph_holder == null or _graph_holder.size.x < 2.0 or _graph_holder.size.y < 2.0:
		return
	var want := Vector2i(int(_graph_holder.size.x), int(_graph_holder.size.y))
	for c in _graph_holder.get_children():
		if c is SubViewport and c.size != want:
			c.size = want

func _build() -> void:
	if sidebar_mode:
		# 给滚动容器一个真实的内容最小高度，否则 ScrollContainer 认为没有可滚内容
		custom_minimum_size = Vector2(438, 1150)
	var bg := ColorRect.new()
	bg.color = Color("0b141a")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 14)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# 顶栏
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	root.add_child(head)
	var t := Label.new()
	t.text = "精神分析"
	t.add_theme_font_size_override("font_size", 18)
	head.add_child(t)
	_name_label = Label.new()
	_name_label.add_theme_font_size_override("font_size", 14)
	_name_label.add_theme_color_override("font_color", Color("9ed3b4"))
	head.add_child(_name_label)
	var sp := Control.new()
	sp.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(sp)
	if not sidebar_mode:
		head.add_child(_btn("展开", func(): _toggle_expand()))
	head.add_child(_btn("关闭", func(): closed.emit()))

	# 人员选择
	var pick: Container = HFlowContainer.new() if sidebar_mode else HBoxContainer.new()
	pick.add_theme_constant_override("separation", 6)
	root.add_child(pick)
	for i in range(residents.size()):
		var b := Button.new()
		b.text = str(residents[i].get("name", ""))
		b.toggle_mode = true
		b.button_pressed = (i == 0)
		b.pressed.connect(func(): _select(i))
		pick.add_child(b)

	# 主体：侧边栏=单列纵向；模态=三列横排
	var body: Control = VBoxContainer.new() if sidebar_mode else HSplitContainer.new()
	if not sidebar_mode:
		(body as HSplitContainer).split_offset = 340
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root.add_child(body)

	# 左：分层图谱（真 3D：三层网络 + 情绪散点场，防御驱动）
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 400 if sidebar_mode else 320
	body.add_child(left)
	left.add_child(_label("精神图谱（三层：模式 / 因素 / 防御 · 底部为情绪场）", 11))
	_graph_holder = SubViewportContainer.new()
	_graph_holder.stretch = true
	_graph_holder.custom_minimum_size = Vector2(400, 430) if sidebar_mode else Vector2(320, 380)
	_graph_holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_graph_holder)
	var vp := SubViewport.new()
	vp.size = Vector2i(400, 430) if sidebar_mode else Vector2i(320, 380)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_graph_holder.add_child(vp)
	_strata_layout = STRATA_LAYOUT.new()
	_strata_layout.setup()
	_strata_view = STRATA_VIEW.new()
	vp.add_child(_strata_view)
	_strata_view.node_picked.connect(_on_graph_pick)
	_graph_note = RichTextLabel.new()
	_graph_note.bbcode_enabled = true
	_graph_note.custom_minimum_size = Vector2(320, 96)
	_graph_note.add_theme_font_size_override("normal_font_size", 11)
	left.add_child(_graph_note)
	# 末端心理状态提点：图谱底部情绪场攒着什么、是谁在替他挡
	left.add_child(_label("末端的心理状态", 11))
	_mood_rt = RichTextLabel.new()
	_mood_rt.bbcode_enabled = true
	_mood_rt.scroll_active = false
	_mood_rt.custom_minimum_size = Vector2(400 if sidebar_mode else 320, 76)
	_mood_rt.add_theme_font_size_override("normal_font_size", 12)
	left.add_child(_mood_rt)
	_status_label = Label.new()
	_status_label.add_theme_font_size_override("font_size", 11)
	_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD
	left.add_child(_status_label)

	left.visible = false
	# 中：来源材料与观察
	var mid := VBoxContainer.new()
	body.add_child(mid)
	mid.add_child(_label("能看到的", 12))
	_obs_rt = RichTextLabel.new()
	_obs_rt.bbcode_enabled = true
	_obs_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if sidebar_mode:
		_obs_rt.custom_minimum_size = Vector2(400, 150)
	_obs_rt.add_theme_font_size_override("normal_font_size", 12)
	mid.add_child(_obs_rt)
	var btns := HBoxContainer.new()
	btns.add_theme_constant_override("separation", 6)
	mid.add_child(btns)
	# 交互性问询/分析暂不从此侧栏触发：正式互动必须走有时间、权限和报告来源的流程。
	btns.add_child(_label("此处只显示已取得材料；问询与分析需从正式访谈流程进入。", 11))

	# 右：对话
	var right := VBoxContainer.new()
	right.custom_minimum_size.x = 280
	body.add_child(right)
	right.add_child(_label("对话", 12))
	_talk_rt = RichTextLabel.new()
	_talk_rt.bbcode_enabled = true
	_talk_rt.size_flags_vertical = Control.SIZE_EXPAND_FILL
	if sidebar_mode:
		_talk_rt.custom_minimum_size = Vector2(400, 110)
	_talk_rt.add_theme_font_size_override("normal_font_size", 12)
	right.add_child(_talk_rt)

func _select(i: int) -> void:
	selected_index = clampi(i, 0, maxi(0, residents.size() - 1))
	_pending_animate = true
	_refresh()

func _toggle_expand() -> void:
	if sidebar_mode:
		return
	_expanded = not _expanded
	if _expanded:
		set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		custom_minimum_size = Vector2(1100, 700)
		_graph_holder.custom_minimum_size = Vector2(520, 540)
		if _graph_note != null:
			_graph_note.custom_minimum_size = Vector2(520, 64)
	else:
		custom_minimum_size = Vector2(900, 520)
		_graph_holder.custom_minimum_size = Vector2(320, 380)
		if _graph_note != null:
			_graph_note.custom_minimum_size = Vector2(320, 96)
	for c in _graph_holder.get_children():
		if c is SubViewport:
			c.size = Vector2i(int(_graph_holder.custom_minimum_size.x),
				int(_graph_holder.custom_minimum_size.y))
	_refresh()

func _refresh() -> void:
	if residents.is_empty():
		return
	var p: Dictionary = residents[selected_index]
	_name_label.text = str(p.get("name", ""))
	_render_observation(p)
	_render_status(p)

## 把一个人映射成分层图谱：三层网络 + 情绪散点场。
## 数据全部来自 defenses.json / decision_weights_v2.json / activation_zones.json /
## 该角色本段的真实决策；分形规则由这个人的状态数据推出（每人不同）。
## 签名不变就不重建（持续动态输入，但只在数据真的变了时重画）。
func _push_fractal_profile(p: Dictionary) -> void:
	var psyche: Dictionary = p.get("psyche", {})
	var st: Dictionary = p.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var worst := ""
	var order := ["stable", "warning", "critical", "collapsed"]
	for did in active:
		var cst: Dictionary = (active[did] as Dictionary).get("collapse", {})
		if order.find(str(cst.get("state", ""))) > order.find(worst):
			worst = str(cst.get("state", ""))
	var chosen := str(p.get("last_chosen", ""))
	var parts: Dictionary = p.get("last_score_parts", {})
	# 数据签名：激活表 + 歪曲强度 + 选择 + 崩解档 + 健康/愤怒/疲劳 + 分析轮次
	var sig_parts: Array = []
	var keys: Array = active.keys()
	keys.sort()
	for k in keys:
		sig_parts.append("%s:%.2f" % [str(k), float((active[k] as Dictionary).get("intensity", 0.0))])
	var cbt: Dictionary = CBTS.snapshot(p)
	var dists: Dictionary = cbt.get("distortions", {})
	var dkeys: Array = dists.keys()
	dkeys.sort()
	for dk in dkeys:
		sig_parts.append("d%s:%.2f" % [str(dk), float((dists[dk] as Dictionary).get("strength", 0.0))])
	var pid := str(p.get("id", ""))
	var sig := "%s|%s|%s|%d|%d|%d|%d|%s" % [str(cond_of(p)), chosen, worst,
		int(p.get("wellness", 60)), int(p.get("anger", 20)), int(p.get("fatigue", 30)),
		int(_analysis_rounds.get(pid, 0)), ",".join(sig_parts)]
	if sig == _live_sig and not _pending_animate:
		return
	_live_sig = sig
	var live := {
		"condition_id": str(psyche.get("condition_id", "")),
		"defense_id": str(psyche.get("defense_id", "")),
		"active": active,
		"cbt": cbt,
		"parts": parts,
		"chosen": chosen,
		"confidence": _confidence_for(chosen, parts),
		"collapse_state": worst,
		"wellness": float(p.get("wellness", 60)),
		"person": {
			"id": pid,
			"anger": int(p.get("anger", 20)),
			"fatigue": int(p.get("fatigue", 30)),
			"wellness": int(p.get("wellness", 60)),
			"history": (p.get("memory", []) as Array).size()
				+ (p.get("history", []) as Array).size(),
		},
	}
	var spec: Dictionary = _strata_layout.build(live)
	if _strata_view != null:
		_strata_view.apply_layout(spec, _pending_animate)
	_pending_animate = false
	_last_spec = spec
	_render_mood(spec)

## 末端心理状态提点：只讲文字，不出数字
func _render_mood(spec: Dictionary) -> void:
	if _mood_rt == null:
		return
	var lines: Array = []
	var mood := str(spec.get("mood_line", ""))
	if mood != "":
		lines.append("[color=#d8d2bc]%s[/color]" % mood)
	for n in spec.get("field_notes", []):
		var nd: Dictionary = n
		var srcs: Array = nd.get("sources", [])
		var src_txt := ""
		for s in srcs.slice(0, 2):
			src_txt += "、" + str(s)
		if src_txt != "":
			src_txt = src_txt.substr(1)
		lines.append("[color=#8fa5a3]· %s[/color]：%s" % [str(nd.get("label", "")), src_txt])
	_mood_rt.text = "\n".join(lines)

## 场景里点了谁，侧边栏就观察谁
func select_by_id(pid: String) -> void:
	for i in range(residents.size()):
		if str(residents[i].get("id", "")) == pid:
			if i != selected_index:
				_select(i)
			return

func cond_of(p: Dictionary) -> String:
	return str((p.get("psyche", {}) as Dictionary).get("condition_id", ""))

func _confidence_for(chosen: String, parts: Dictionary) -> float:
	if chosen == "" or parts.is_empty():
		return 0.5
	var tot := 0.0
	var acc := 0.0
	for f in _strata_layout.weights:
		var w: float = float(_strata_layout.weights[f])
		tot += w
		acc += w * float((parts.get(f, {}) as Dictionary).get(chosen, 0.0))
	return clampf(acc / maxf(tot, 0.001), 0.0, 1.0)

func _on_graph_pick(node_id: String, kind: String, label: String) -> void:
	var p: Dictionary = residents[selected_index]
	var lines: Array = []
	match kind:
		"defense":
			var d: Dictionary = _strata_layout.defenses_by_id.get(node_id, {})
			lines.append("[b]%s[/b] [color=#5f7271]— 防御[/color]" % label)
			var obs: Array = d.get("observable", [])
			for i in range(mini(2, obs.size())):
				lines.append("  · %s" % str(obs[i]))
			if str(d.get("cost", "")) != "":
				lines.append("  [color=#a4685f]代价：%s[/color]" % str(d.get("cost", "")))
			if str(d.get("target", "")) == "specific_place" and int(p.get("last_zone", -1)) >= 0:
				lines.append("  他避开的是某一类地方。")
				request_focus_zone.emit(int(p.get("last_zone", -1)))
		"distortion":
			var dt: Dictionary = _strata_layout.cbt_table.get(
				node_id.replace("dist_", ""), {})
			lines.append("[b]%s[/b] [color=#5f7271]— 认知歪曲[/color]" % label)
			var dtexts: Array = dt.get("thoughts", [])
			if not dtexts.is_empty():
				lines.append("  他反复想到的是：「%s」" % str(dtexts[0]))
			var pds: Array = dt.get("paired_defenses", [])
			var dn: Array = []
			for pd in pds:
				var ddf: Dictionary = _strata_layout.defenses_by_id.get(str(pd), {})
				if ddf.has("label"):
					dn.append(str(ddf.get("label", "")))
			if not dn.is_empty():
				lines.append("  它借这些防御运作：%s" % "、".join(PackedStringArray(dn.slice(0, 3))))
			lines.append("  [color=#7fb2c9]被真实经历反驳后，这条沟回会自己变平——不需要你说服他。[/color]")
		"emotion":
			lines.append("[b]情绪簇：%s[/b]" % label)
			lines.append("  底部散点场。防御节点按它压住的情绪族染色——颜色不是装饰，是归属。")
			var fam_key := node_id.replace("emo_", "")
			for n in _last_spec.get("field_notes", []):
				var nd: Dictionary = n
				if str(nd.get("family", "")) == fam_key:
					var srcs: Array = nd.get("sources", [])
					if not srcs.is_empty():
						lines.append("  [color=#c9a37f]此刻正压着它的是：%s[/color]" % "、".join(PackedStringArray(srcs)))
					break
		"factor":
			lines.append("[b]决策因素：%s[/b]" % label)
			lines.append("  中间层。它的粗细与亮度来自这一段的决策里它实际说了多少话。")
		"mode":
			lines.append("[b]整合模式：%s[/b]" % label)
			lines.append("  最上层。他能撑成什么形状，是下面所有东西的总和。")
		"act":
			lines.append("[b]这一段的去向：%s[/b]" % label)
			if str(p.get("last_action", "")) != "":
				lines.append("  %s" % str(p.get("last_action", "")))
			var z := int(p.get("last_zone", -1))
			if z >= 0:
				lines.append("  [color=#7fb2c9]已把场景移到他最后在的位置[/color]")
				request_focus_zone.emit(z)
		_:
			lines.append(label)
	_graph_note.text = "\n".join(lines)

func _current_to_graph() -> Dictionary:
	var p: Dictionary = residents[selected_index]
	var state := {
		"tension": clampf(float(p.get("anger", 20)) / 100.0, 0.0, 1.0),
		"fatigue": int(p.get("fatigue", 30)),
		"trust": int(p.get("trust", 50)),
		"anger": int(p.get("anger", 20)),
		"solidarity": int(p.get("solidarity", 50)),
		"defense_intensity": _def_intensity(p),
		"complexity": 0.5,
		"coherence": 0.7,
		"openness": 0.6,
		"tick": 0,
	}
	return PG.build_graph(p, state)

func _def_intensity(p: Dictionary) -> float:
	var st: Dictionary = p.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var total := 0.0
	for did in active:
		total += float((active[did] as Dictionary).get("intensity", 0.0))
	return clampf(total, 0.0, 1.5)

func _render_observation(p: Dictionary) -> void:
	var lines: Array = []
	var pid := str(p.get("id", ""))
	lines.append("[color=#8fa5a3]来源材料[/color]")
	var initial: Array = (p.get("psyche", {}) as Dictionary).get("observable", [])
	if not initial.is_empty():
		lines.append("[color=#7f9390]角色初始资料（不是本段现场观察）[/color]")
		for item in initial.slice(0, 4):
			lines.append("  · %s" % str(item))
	var reports: Array = run_state.get("reports", []).duplicate(true)
	for handover in run_state.get("journal", []):
		for historical in handover.get("reports", []):
			var item: Dictionary = historical
			var signature := "%s|%s|%s|%s" % [str(item.get("turn", "")), str(item.get("source", "")), str(item.get("text", "")), str(item.get("people", []))]
			var duplicate := false
			for existing in reports:
				var e: Dictionary = existing
				var existing_sig := "%s|%s|%s|%s" % [str(e.get("turn", "")), str(e.get("source", "")), str(e.get("text", "")), str(e.get("people", []))]
				if existing_sig == signature:
					duplicate = true
					break
			if not duplicate:
				reports.append(item)
	var found := 0
	for report in reports:
		var people: Array = report.get("people", [])
		if not people.has(pid):
			continue
		found += 1
		lines.append("")
		lines.append("[color=#7fb2c9]第 %s · %s · %s[/color]" % [str(report.get("turn", "?")), str(report.get("source", "未知来源")), str(report.get("kind", "记录"))])
		lines.append("  %s" % str(report.get("text", "")))
		lines.append("  [color=#7f9390]依据：%s；局限：%s[/color]" % [str(report.get("basis", "未说明")), str(report.get("limit", "未知"))])
	if found == 0:
		lines.append("  （尚无与此人关联的本段报告）")
	_obs_rt.text = "\n".join(lines)

func _render_status(p: Dictionary) -> void:
	var pid := str(p.get("id", ""))
	var count := 0
	for report in run_state.get("reports", []):
		if (report.get("people", []) as Array).has(pid):
			count += 1
	_status_label.text = "已取得来源材料：%d 条 · 未记录的部分仍未知" % count

func _engine_ref():
	if _engine == null:
		_engine = DE.new()
		_engine.setup()
	return _engine

## 沟通/分析也是激活区：把对话翻译成触发语喂给该角色的防御状态。
func _feed_person(p: Dictionary, tags: Array, inten: float) -> void:
	var de = _engine_ref()
	if tags.is_empty():
		return
	if not p.has("defense_state"):
		p["defense_state"] = de.init_state()
	var trig: Array = de.feed_event(p.defense_state, tags, {"segment": int(p.get("turn", 0)), "intensity": inten})
	for tid in trig:
		var d: Dictionary = de.get_defense(str(tid))
		if not p.has("memory"):
			p["memory"] = []
		p.memory.append({"turn": int(p.get("turn", 0)), "event": "防御激活：" + str(d.get("label", tid))})
	# 对话同样进认知层：被看见/被理解是"反驳证据"，能真实削弱歪曲
	CBTS.update_person(p, tags, int(p.get("turn", 0)))

func _ask(_topic: String) -> void:
	# 心理互动必须进入正式访谈流程；此侧栏只读。
	return

func _analyze() -> void:
	# 不允许通过重复点击提升“分析准确度”或修改居民状态。
	return

func _main_defense(p: Dictionary) -> String:
	var st: Dictionary = p.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	var best := ""
	var bi := 0.0
	for did in active:
		var i := float((active[did] as Dictionary).get("intensity", 0.0))
		if i > bi:
			bi = i
			best = str(did)
	return best

func _label(text: String, size: int = 12) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", Color("5f7271"))
	return l

func _btn(text: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = text
	b.pressed.connect(cb)
	return b