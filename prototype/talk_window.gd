extends Control
## 访谈笔录：对话的包装层是一张纸质页面，每次沟通都归档在上面。
##
## 三条硬规则（用户确认）：
##   · 不显示任何"了解程度"数值，判断只写**看到的动作**
##   · 五族手段是左侧边栏的方形主题图标，选中后从边栏应用
##   · 每次沟通都以一条记录写进纸面，成为笔录的一部分

const SA = preload("res://session_assembly.gd")
const SS = preload("res://speech_style.gd")
const SP = preload("res://scene_prompt.gd")
const SV = preload("res://subjective_view.gd")
const DT = preload("res://dialogue_text.gd")
const DC = preload("res://dialogue_composer.gd")
const DD = preload("res://dialogue_driver.gd")
const GP = preload("res://gen_params.gd")
const RR = preload("res://reply_reveal.gd")
const ICON_DATA = preload("res://icon_data.gd")

signal closed
## 一次往来结束：把「他说了什么 + 用的哪种应对」交给外层，由 sim 改关系维度并留记忆。
## 窗口本身不碰存档，保持纯展示 + 生成。
signal exchanged(turn: Dictionary)

const C_PAPER := Color(0.905, 0.878, 0.800)
const C_PAPER_DARK := Color(0.855, 0.823, 0.735)
const C_INK := Color(0.145, 0.145, 0.165)
const C_INK_DIM := Color(0.40, 0.395, 0.375)
const C_RULE := Color(0.68, 0.645, 0.560)

var actor: Dictionary = {}
var ai_state: Dictionary = {}
var relation := 0.0
var memories: Array = []
## 场景上下文（处境 + 身边人）。空 = 只有人物卡，没有世界。
var world: Dictionary = {}
var understanding := 0.12
var client = null
## 由 game_shell 传入：为什么用了/没用模型
var client_note := ""

var _sv = SV.new()
var _picked_family := "gentle"
var _entries: Array = []
## 本次会话已经说过的句子：避免同一个人连续两次读到同一句
var _used_plains: Dictionary = {}
## 池子展平后的集合：用来判断"这句是不是预设内容被原样吐出来"
var _pool_flat: Dictionary = {}
## 玩家刚说过的话，用于让 NPC 回应它
var _last_said := ""
var _last: Dictionary = {}
## 实机才有动画：无头（探针 / 抓帧）里没有帧循环可推，
## 必须保持"调用 _apply 即落地"的语义，否则读不到记录。
var _anim := false
## 正在生成的那一轮 {data, label, elapsed, thread}
var _wait: Dictionary = {}
## 正在逐字上屏的行 [{label, reveal, bbcode}]
var _reveals: Array = []

var _note: Label = null
var _their_view: Label = null
var _tip: Label = null
var _transcript: VBoxContainer = null
var _verb_row: HFlowContainer = null
var _side_buttons: Dictionary = {}
var _icon_cache: Dictionary = {}
var _seg := 1


func setup(p_actor: Dictionary, p_ai: Dictionary, p_relation: float = 0.0,
		p_memories: Array = [], p_client = null, p_world: Dictionary = {}) -> void:
	actor = p_actor
	ai_state = p_ai
	relation = p_relation
	memories = p_memories
	client = p_client
	world = p_world


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = MOUSE_FILTER_STOP
	# 实机：生成时先出等待点、回话逐字上屏。无头：一步到位。
	_anim = DisplayServer.get_name() != "headless"
	set_process(true)
	_build()


## 抓帧 / 对照实验用：关掉动画，让一次 _apply 立即落地
func set_animate(v: bool) -> void:
	_anim = v


func _move_tex(kind: String) -> Texture2D:
	if _icon_cache.has(kind):
		return _icon_cache[kind]
	var b64 := str(ICON_DATA.MOVES.get(kind, ""))
	if b64 == "":
		return null
	var img := Image.new()
	if img.load_png_from_buffer(Marshalls.base64_to_raw(b64)) != OK:
		return null
	var tex := ImageTexture.create_from_image(img)
	_icon_cache[kind] = tex
	return tex


func _build() -> void:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.045, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(dim)

	# 纸面
	var paper := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = C_PAPER
	sb.border_color = Color(0.55, 0.52, 0.44)
	sb.set_border_width_all(1)
	sb.set_content_margin_all(0)
	paper.add_theme_stylebox_override("panel", sb)
	paper.custom_minimum_size = Vector2(820, 580)
	add_child(paper)
	paper.anchor_left = 0.5
	paper.anchor_right = 0.5
	paper.anchor_top = 0.5
	paper.anchor_bottom = 0.5
	paper.offset_left = -410
	paper.offset_right = 410
	paper.offset_top = -290
	paper.offset_bottom = 290

	var grid := HBoxContainer.new()
	grid.add_theme_constant_override("separation", 0)
	paper.add_child(grid)

	# ── 左边栏：五族方形图标 ──
	var rail := PanelContainer.new()
	var rsb := StyleBoxFlat.new()
	rsb.bg_color = C_PAPER_DARK
	rsb.set_border_width_all(0)
	rsb.border_color = C_RULE
	rsb.border_width_right = 1
	rsb.set_content_margin_all(10)
	rail.add_theme_stylebox_override("panel", rsb)
	rail.custom_minimum_size.x = 132
	grid.add_child(rail)
	var rail_col := VBoxContainer.new()
	rail_col.add_theme_constant_override("separation", 6)
	rail.add_child(rail_col)
	var rail_title := Label.new()
	rail_title.text = "应对方式"
	rail_title.add_theme_font_size_override("font_size", 12)
	rail_title.add_theme_color_override("font_color", C_INK_DIM)
	rail_col.add_child(rail_title)

	for f in SA.options_for([]):
		var fam: Dictionary = f
		var key := str(fam["family"])
		var plate := Button.new()
		plate.flat = true
		plate.custom_minimum_size = Vector2(108, 76)
		plate.pressed.connect(_select_family.bind(key))
		var box := VBoxContainer.new()
		box.mouse_filter = MOUSE_FILTER_IGNORE
		box.set_anchors_preset(Control.PRESET_FULL_RECT)
		box.add_theme_constant_override("separation", 2)
		plate.add_child(box)
		var tr := TextureRect.new()
		tr.texture = _move_tex(key)
		tr.custom_minimum_size = Vector2(40, 40)
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		tr.size_flags_horizontal = SIZE_SHRINK_CENTER
		box.add_child(tr)
		var lab := Label.new()
		lab.text = str(fam["label"])
		lab.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		lab.add_theme_font_size_override("font_size", 12)
		lab.add_theme_color_override("font_color", C_INK)
		box.add_child(lab)
		rail_col.add_child(plate)
		_side_buttons[key] = plate

	var spacer := Control.new()
	spacer.size_flags_vertical = SIZE_EXPAND_FILL
	rail_col.add_child(spacer)
	var close_btn := Button.new()
	close_btn.text = "归档并关闭"
	close_btn.add_theme_font_size_override("font_size", 11)
	close_btn.pressed.connect(func():
		closed.emit()
		queue_free())
	rail_col.add_child(close_btn)

	# ── 右侧：笔录正文 ──
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", 8)
	var bb := StyleBoxFlat.new()
	bb.bg_color = Color(0, 0, 0, 0)
	bb.set_content_margin_all(16)
	body.add_theme_stylebox_override("panel", bb)
	var body_panel := PanelContainer.new()
	body_panel.add_theme_stylebox_override("panel", bb)
	body_panel.size_flags_horizontal = SIZE_EXPAND_FILL
	grid.add_child(body_panel)
	body_panel.add_child(body)

	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 10)
	body.add_child(head)
	var h1 := Label.new()
	h1.text = "访 谈 笔 录"
	h1.add_theme_font_size_override("font_size", 16)
	h1.add_theme_color_override("font_color", C_INK)
	head.add_child(h1)
	var sp := Control.new()
	sp.size_flags_horizontal = SIZE_EXPAND_FILL
	head.add_child(sp)
	var h2 := Label.new()
	h2.text = "姓名：%s　　事由：%s　　第 %d 段" % [
		str(actor.get("name", "—")), str(actor.get("goal", "日常谈话")), _seg]
	h2.add_theme_font_size_override("font_size", 11)
	h2.add_theme_color_override("font_color", C_INK_DIM)
	head.add_child(h2)

	var rule := ColorRect.new()
	rule.color = C_RULE
	rule.custom_minimum_size.y = 1
	body.add_child(rule)

	var obs := Label.new()
	obs.text = "观察"
	obs.add_theme_font_size_override("font_size", 11)
	obs.add_theme_color_override("font_color", C_INK_DIM)
	body.add_child(obs)
	_note = Label.new()
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size.y = 34
	_note.add_theme_font_size_override("font_size", 13)
	_note.add_theme_color_override("font_color", C_INK)
	body.add_child(_note)

	# 他对你的态度：一句评价，等级由五维推出。数值不上屏，但每次往来都会变。
	_their_view = Label.new()
	_their_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_their_view.add_theme_font_size_override("font_size", 12)
	_their_view.add_theme_color_override("font_color", C_INK_DIM)
	body.add_child(_their_view)

	var rule2 := ColorRect.new()
	rule2.color = C_RULE
	rule2.custom_minimum_size.y = 1
	body.add_child(rule2)

	# 记录区（可滚动）
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	_transcript = VBoxContainer.new()
	_transcript.size_flags_horizontal = SIZE_EXPAND_FILL
	_transcript.add_theme_constant_override("separation", 6)
	scroll.add_child(_transcript)

	var rule3 := ColorRect.new()
	rule3.color = C_RULE
	rule3.custom_minimum_size.y = 1
	body.add_child(rule3)

	var pick := Label.new()
	pick.text = "措辞"
	pick.add_theme_font_size_override("font_size", 11)
	pick.add_theme_color_override("font_color", C_INK_DIM)
	body.add_child(pick)
	_tip = Label.new()
	_tip.visible = false
	_tip.add_theme_font_size_override("font_size", 11)
	_tip.add_theme_color_override("font_color", C_INK_DIM)
	body.add_child(_tip)

	_verb_row = HFlowContainer.new()
	_verb_row.add_theme_constant_override("h_separation", 6)
	_verb_row.add_theme_constant_override("v_separation", 4)
	body.add_child(_verb_row)

	_refresh()


func _select_family(fam: String) -> void:
	_picked_family = fam
	_refresh()


func _refresh() -> void:
	var stack: Array = SA.defense_stack(actor)
	var note: Dictionary = _sv.behaviour_note(actor, ai_state, understanding, stack)
	_note.text = str(note["line"])

	for key in _side_buttons:
		var b: Button = _side_buttons[key]
		b.modulate = Color(1, 1, 1, 1.0) if str(key) == _picked_family else Color(1, 1, 1, 0.55)

	for c in _verb_row.get_children():
		c.queue_free()
	var opts: Array = SA.options_for([_picked_family])
	if opts.is_empty():
		return
	for v in ((opts[0] as Dictionary)["verbs"] as Array):
		var vd: Dictionary = v
		var b := Button.new()
		b.text = str(vd["verb"])
		b.add_theme_font_size_override("font_size", 12)
		b.pressed.connect(_apply.bind(str(vd["family"]), str(vd["verb"])))
		_verb_row.add_child(b)


## 一行记录的外壳（序号 + 说话方 + 正文）。返回正文标签，便于之后逐字改写。
func _new_row(tag_text: String, is_reply: bool = false) -> RichTextLabel:
	var row := VBoxContainer.new()
	row.add_theme_constant_override("separation", 1)
	var tag := Label.new()
	tag.text = tag_text
	tag.add_theme_font_size_override("font_size", 10)
	tag.add_theme_color_override("font_color", C_INK_DIM)
	row.add_child(tag)
	# 记录行用 RichTextLabel：代入值带下划线与 hover 载荷
	var line := RichTextLabel.new()
	line.bbcode_enabled = true
	line.fit_content = true
	line.scroll_active = false
	line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	line.custom_minimum_size = Vector2(540, 18)
	line.add_theme_font_size_override("normal_font_size", 12)
	line.add_theme_color_override("default_color", C_INK if is_reply else C_INK_DIM)
	line.meta_hover_started.connect(_on_slot_hover)
	line.meta_hover_ended.connect(func(_m): _hide_tip())
	row.add_child(line)
	_transcript.add_child(row)
	return line


func _append_entry(text: String, is_reply: bool, bbcode: String = "") -> RichTextLabel:
	var line := _new_row("%02d　%s" % [_entries.size() + 1, "对方" if is_reply else "管理者"], is_reply)
	line.text = bbcode if bbcode != "" else text
	_entries.append({"text": text, "from": "npc" if is_reply else "player"})
	return line


## 从边栏选区应用一个手段：写一条管理者记录 → 得到回话 → 写一条对方记录
## 本次候选：由 composer 从四源组装，而不是从固定池取
func _composed() -> Array:
	var dc_ctx: Dictionary = DC.context(
		actor,
		(actor.get("others", []) as Array),
		(actor.get("event", {}) as Dictionary),
		(actor.get("board_row", {}) as Dictionary),
		(actor.get("conditions", {}) as Dictionary))
	return DC.compose(dc_ctx, 6, _picked_family)


func _composed_context() -> Dictionary:
	var a := actor.duplicate(true)
	if _last_said != "":
		a["event_text"] = _last_said
	var c: Dictionary = DC.context(
		a,
		(actor.get("others", []) as Array),
		(actor.get("event", {}) as Dictionary),
		(actor.get("board_row", {}) as Dictionary),
		(actor.get("conditions", {}) as Dictionary))
	if _last_said != "":
		c["event_text"] = _last_said
	return c

func _apply(family: String, verb: String) -> void:
	_picked_family = family
	var stack: Array = SA.defense_stack(actor)
	# 先把这个意图翻成管理者真正说出口的话
	var pc: Dictionary = _composed_context()
	var said: String = DC.player_line(family, verb, pc)
	_last_said = said
	_append_entry(said, false)

	var reply := ""
	var src := "本地模板（未接入模型）"
	if client_note != "":
		src = client_note
	var is_model := false

	if client != null:
		var ctx: Dictionary = SA.build_context(actor, relation, memories, ai_state)
		var prompt: String = SA.render_prompt(ctx, str(actor.get("event_text", "")))
		var cands: Array = []
		for c in _composed():
			cands.append(str((c as Dictionary)["plain"]))
		var res: Dictionary = {}
		if client.has_method("score_candidates") and str(client.status()) == "local-onnx":
			res = client.score_candidates(cands, prompt, ctx, 0)
		if bool(res.get("ok", false)):
			var logs: Array = (res.get("logits", []) as Array)
			var seed_txt := "%s|%s|%s|%s" % [str(actor.get("id", "")), family, verb,
				str(_composed_context().get("event", ""))]
			var picked: Dictionary = DD.choose(logs, seed_txt)
			var idx: int = clampi(int(picked.get("index", 0)), 0, maxi(0, cands.size() - 1))
			reply = str(cands[idx]) if not cands.is_empty() else ""
			var mode := str(picked.get("mode", "argmax"))
			src = "本地 ONNX 决策模型 · logits 已排序" if mode == "argmax" \
				else "本地 ONNX 决策模型 · 近分择一"
			is_model = true
		else:
			var r2: Dictionary = client.request(prompt, verb)
			if bool(r2.get("ok", false)):
				reply = str(r2["text"])
				src = "本地模板（未接入模型）"
		if reply == "":
			var cc: Array = _composed()
			reply = str((cc[0] as Dictionary)["plain"]) if not cc.is_empty() else _pick_local(family, verb)
			src = "本地模板（%s）" % str(res.get("reason", "客户端不可用")).substr(0, 40)
	else:
		# 无模型时也从组装候选里取一句，并按"手段+措辞"散列挑选，
		# 否则换一个应对方式会读到同一句话
		var ce: Array = _composed()
		if not ce.is_empty():
			var pick_i := absi((family + verb + str(actor.get("id", ""))).hash()) % ce.size()
			# 从散列位置起找一句这次还没说过的；全都说过就重头再来
			var chosen := ""
			for k in range(ce.size()):
				var cand_txt := str((ce[(pick_i + k) % ce.size()] as Dictionary)["plain"])
				if not _used_plains.has(cand_txt):
					chosen = cand_txt
					break
			if chosen == "":
				_used_plains.clear()
				chosen = str((ce[pick_i] as Dictionary)["plain"])
			_used_plains[chosen] = true
			reply = chosen
		else:
			reply = _pick_local(family, verb)

	reply = DD.apply_voice(reply, DD.voice_of(actor), _stage_of())
	# 一轮往来的"底子"：骨架回话 + 来源。生成成功就盖掉它，失败就留着当兜底。
	var d := {"family": family, "verb": verb, "said": said, "reply": reply,
		"src": src, "is_model": is_model}
	# 优先用本地对话模型生成他的回话；失败再走组装骨架
	if client != null and ((client.has_method("can_generate") and client.can_generate()) or str(client.status()) == "local-chat"):
		# 给生成模型的是**人物卡**，不是给打分器看的标签行：
		# 标签行会被模型当成待复述的内容（实测 0.5B 会吐出 "不超过30字"）。
		# 有场景上下文就走完整组装（处境 + 身边人 + 说话方式）；
		# 没有（老探针/纯人物）就退回人物卡。
		var style := SS.resolve(actor)
		var samples: Array = style.get("samples", []) if not world.is_empty() else _card_samples()
		var sys := ""
		if not world.is_empty():
			sys = SP.build(actor, ai_state, memories, relation, world)
		else:
			sys = SA.persona_card(actor, ai_state, memories, relation, samples)
		# 命令行传参不能带换行：压成单行，否则 llama-cli 收不到参数
		sys = sys.replace("\n", "。")
		d["sys"] = sys
		d["samples"] = samples
		# 采样参数由 gen_params 按"任务"合成；权重档案与运行时能力由侧车补。
		# 对话要 0.7（要有反应），重抽要 0.55（要更确定），世界事件 0.45。
		d["params"] = GP.payload("talk")
		if _anim:
			# 实机：先落等待点，生成放子线程，回话逐字上屏（见 _process）
			_begin_wait(d)
			return
		d["gen"] = client.generate_params(sys, _last_said, d["params"])
		_finish(d)
		return
	_finish(d)


## 实机的一段往来：先写一行"他在斟酌…"，把生成丢进子线程。
## 为什么要线程：OS.execute 会阻塞，阻塞在主线程就是画面冻 3 秒然后整句弹出。
func _begin_wait(d: Dictionary) -> void:
	var line := _new_row("%02d　对方" % (_entries.size() + 1), true)
	line.text = RR.waiting_note(0.0)
	d["row"] = line
	var th := Thread.new()
	var err := th.start(Callable(self, "_gen_worker").bind(
		str(d.get("sys", "")), str(d.get("said", "")), d.get("params", {})))
	if err != OK:
		# 起不了线程就同步跑：宁可卡一下，也不能没有回话
		printerr("TW WAIT | 线程启动失败(%d)，本轮同步生成" % err)
		d["gen"] = client.generate_params(str(d.get("sys", "")), str(d.get("said", "")),
			d.get("params", {}))
		_finish(d)
		return
	_wait = {"data": d, "label": line, "elapsed": 0.0, "thread": th}


func _gen_worker(sys: String, said: String, params: Dictionary) -> Dictionary:
	return client.generate_params(sys, said, params)


func _process(delta: float) -> void:
	if not _wait.is_empty():
		_pump_wait(delta)
	if not _reveals.is_empty():
		_pump_reveals(delta)


func _pump_wait(delta: float) -> void:
	_wait["elapsed"] = float(_wait["elapsed"]) + delta
	var th = _wait.get("thread", null)
	var data: Dictionary = _wait["data"]
	var elapsed := float(_wait["elapsed"])
	if th is Thread and not (th as Thread).is_alive():
		var res = (th as Thread).wait_to_finish()
		_wait = {}
		data["gen"] = res if res is Dictionary else {}
		_finish(data)
		return
	# 兜底：线程卡住 20 秒就按失败收场，不能让人对着"他在斟酌"一直等
	if elapsed > 20.0:
		if th is Thread:
			(th as Thread).wait_to_finish()
		_wait = {}
		data["gen"] = {"ok": false, "reason": "生成超时"}
		_finish(data)
		return
	var lab = _wait.get("label", null)
	if lab is RichTextLabel:
		(lab as RichTextLabel).text = RR.waiting_note(elapsed)


## 逐字上屏：标点处停顿由 reply_reveal 决定，这里只管把可见前缀写进标签。
func _pump_reveals(delta: float) -> void:
	var still: Array = []
	for it in _reveals:
		var row: Dictionary = it
		var rev = row.get("reveal", null)
		var lab = row.get("label", null)
		if rev == null:
			continue
		if rev.step(delta) and lab is RichTextLabel:
			(lab as RichTextLabel).text = rev.shown()
		if rev.is_done():
			# 收尾换成带下划线的 bbcode：逐字期间只显示纯文本，避免标签被截断
			if lab is RichTextLabel:
				(lab as RichTextLabel).text = str(row.get("bbcode", rev.shown()))
		else:
			still.append(row)
	_reveals = still


## 结果落地：门禁 → 兜底 → 写下记录 → （实机）逐字上屏
func _finish(d: Dictionary) -> void:
	var said := str(d.get("said", ""))
	var samples: Array = d.get("samples", [])
	var reply := str(d.get("reply", ""))
	var src := str(d.get("src", ""))
	var is_model := bool(d.get("is_model", false))
	var gen: Dictionary = {}
	if d.get("gen") is Dictionary:
		gen = d["gen"]
	var got := ""
	if not gen.is_empty() and bool(gen.get("ok", false)):
		got = str(gen.get("text", ""))
		# 回声门禁：模型照抄示例句 / 冒出元话术时重抽一次
		if _is_echo(got, samples, said):
			# 重抽指令放 user，不要放 system：小模型会把 system 里的指令一起吐出来
			var retry: Dictionary = client.generate_params(str(d.get("sys", "")),
				said + "（换一种说法，别重复刚才那句）", GP.payload("retry"))
			if bool(retry.get("ok", false)) and not _is_echo(str(retry.get("text", "")), samples, said):
				gen = retry
				got = str(retry.get("text", ""))
	if not gen.is_empty():
		if bool(gen.get("ok", false)) and got != "" and not _is_echo(got, samples, said) \
				and not _is_preset(got) and got.strip_edges().length() <= 40:
			reply = got
			src = "本地对话模型 · %dms" % int(gen.get("ms", 0))
			is_model = true
		else:
			var why := "无输出"
			if _is_echo(got, samples, said):
				why = "模型复述了例句或你的原话"
			elif _is_preset(got):
				why = "模型吐出的是池子里的现成句子"
			elif got.strip_edges().length() > 40:
				why = "太长，像在解释"
			elif str(gen.get("reason", "")) != "":
				why = str(gen.get("reason", ""))
			src = "组装骨架兜底：%s" % why
	var vals := _slot_values()
	var rendered: Dictionary = DT.render(reply, vals)
	var plain := str(DT.plain(reply, vals))
	var row_v = d.get("row", null)
	var line: RichTextLabel = null
	if row_v is RichTextLabel:
		line = row_v
	if line == null:
		line = _new_row("%02d　对方" % (_entries.size() + 1), true)
	_entries.append({"text": plain, "from": "npc"})
	if _anim:
		var rev = RR.new()
		rev.begin(plain, 1.0)
		line.text = rev.shown()
		_reveals.append({"label": line, "reveal": rev, "bbcode": str(rendered["bbcode"])})
	else:
		line.text = str(rendered["bbcode"])
	_last = {"family": str(d.get("family", "")), "verb": str(d.get("verb", "")),
		"reply": reply, "source": src, "is_model": is_model,
		"entries": _entries.size(), "said": said}
	understanding = _sv.learn(understanding, 0.10)
	exchanged.emit(_last)
	_refresh_after()


## 关窗时子线程可能还在跑：不等它就会漏一个 llama-cli 进程
func _exit_tree() -> void:
	if not _wait.is_empty():
		var th = _wait.get("thread", null)
		if th is Thread:
			(th as Thread).wait_to_finish()
		_wait = {}


## 人物卡里的"三句示例"：取本簇现有的手写句，只给语域，不给答案。
func _card_samples() -> Array:
	var out: Array = []
	for fam in ["gentle", "probe"]:
		for row in _lines_for(fam):
			var line := str((row as Dictionary).get("line", ""))
			if line != "" and not out.has(line):
				out.append(line)
			if out.size() >= 3:
				return out
	return out


## 回声门禁：照抄例句、复述玩家刚说的话、或冒出元话术，都算不合格。
## 实测：1.5B 会复述示例与玩家原句，0.5B 会复述整段提示，所以这道门必须有。
func _is_echo(text: String, samples: Array, said: String = "") -> bool:
	var t := text.strip_edges()
	if t == "":
		return false
	if said.strip_edges() != "" and (t == said.strip_edges() or t.find(said.strip_edges()) >= 0):
		return true
	for s in samples:
		if str(s) != "" and (t == str(s) or t.find(str(s)) >= 0):
			return true
	for bad in ["对不起，我刚才", "对不起，我刚刚", "作为", "不超过", "diagnosis",
			"instruction", "defence", "【人物】", "【最在意】", "<|system|>", "<|user|>"]:
		if t.find(bad) >= 0:
			return true
	# 旁白：他说的话不该以第三人称代词开头，也不该用引号把台词包起来
	if t.begins_with("他") or t.begins_with("她") or t.begins_with("对方"):
		return true
	if t.find("“") >= 0 or t.find("”") >= 0:
		return true
	return false


## 池子里的句子是"预设内容"。模型真在哪一句上复读，就说明它没在反应。
func _is_preset(text: String) -> bool:
	var t := text.strip_edges()
	if t == "":
		return false
	_load_pool()
	if _pool_flat.is_empty():
		for cl in _pool:
			var by_fam = (_pool as Dictionary)[cl]
			if not (by_fam is Dictionary):
				continue
			for fam in (by_fam as Dictionary):
				var by_st = (by_fam as Dictionary)[fam]
				if not (by_st is Dictionary):
					continue
				for st in (by_st as Dictionary):
					for r in ((by_st as Dictionary)[st] as Array):
						var l := str((r as Dictionary).get("line", "")).strip_edges()
						if l != "":
							_pool_flat[l] = true
	return _pool_flat.has(t)


func _refresh_after() -> void:
	# 只更新观察行，不重排记录
	var stack: Array = SA.defense_stack(actor)
	var note: Dictionary = _sv.behaviour_note(actor, ai_state, understanding, stack)
	_note.text = str(note["line"])


func fam_key(f: String) -> String:
	return f if SA.MOVE_FAMILIES.has(f) else "gentle"


func last_turn() -> Dictionary:
	return _last


## 「他对你」这句话由外层（sim 的关系五维）算，窗口只负责显示。
## 不在这里再算一遍，否则两处口径迟早不一致。
func set_their_view(text: String) -> void:
	if _their_view != null:
		_their_view.text = text


func entries() -> Array:
	return _entries


## ---------- 台词池 ----------

var _pool: Dictionary = {}
var _pool_loaded := false


func _load_pool() -> void:
	_load_primer()


var _primer: Dictionary = {}
var _primer_loaded := false


func _load_primer() -> void:
	if _primer_loaded:
		return
	_primer_loaded = true
	var path := "res://data/dialogue/lines.json"
	if not FileAccess.file_exists(path):
		return
	var doc = JSON.parse_string(FileAccess.get_file_as_string(path))
	if doc is Dictionary:
		_primer = doc
		_pool = (doc as Dictionary).get("pool", {})


## 诊断标签 → 8 簇（conditions.json 的 label，不是 id）
func _cluster_of() -> String:
	_load_primer()
	var labels = _primer.get("label_cluster", {})
	var d := str(actor.get("diagnosis", ""))
	if labels is Dictionary and (labels as Dictionary).has(d):
		return str((labels as Dictionary)[d])
	return str(_primer.get("default_cluster", "avoidance"))


## 自身状态 → 4 情绪档。关系差会让整体更差一档。
func _stage_of() -> String:
	var fatigue := int(ai_state.get("fatigue", 0))
	var anger := int(ai_state.get("anger", 0))
	var worse := 1 if relation <= -0.30 else 0
	var lvl := 0
	if anger >= 70 or fatigue >= 80:
		lvl = 3
	elif anger >= 50 or fatigue >= 60:
		lvl = 2
	elif anger >= 30 or fatigue >= 40:
		lvl = 1
	lvl = clampi(lvl + worse, 0, 3)
	return ["steady", "tense", "edge", "collapse"][lvl]


## 候选：本簇 × 本族 × 本档；不足则向相邻档扩散，再不足则跨簇
func _lines_for(family: String) -> Array:
	_load_pool()
	var out: Array = []
	if _pool.is_empty():
		return out
	var cluster := _cluster_of()
	var stage := _stage_of()
	var order: Array = [stage]
	match stage:
		"steady":
			order += ["tense"]
		"tense":
			order += ["edge", "steady"]
		"edge":
			order += ["collapse", "tense"]
		_:
			order += ["edge"]
	var by_fam = _pool.get(cluster, null)
	if by_fam is Dictionary:
		for st in order:
			var rows = (by_fam as Dictionary).get(family, null)
			if rows is Dictionary and (rows as Dictionary).has(st):
				for r in ((rows as Dictionary)[st] as Array):
					var rd: Dictionary = r
					out.append({"cluster": cluster, "stage": st,
						"verb": str(rd.get("verb", "")),
						"line": str(rd.get("line", "")),
						"hollow": bool(rd.get("hollow", false))})
			if out.size() >= 6:
				break
	if out.is_empty():
		# 跨簇兜底：任何簇的同族同档都行，保证不会哑
		for cl in _pool.keys():
			var bf = (_pool as Dictionary)[cl]
			if not (bf is Dictionary):
				continue
			var rr = (bf as Dictionary).get(family, null)
			if rr is Dictionary and (rr as Dictionary).has(stage):
				for r in ((rr as Dictionary)[stage] as Array):
					out.append({"cluster": str(cl), "stage": stage,
						"verb": str((r as Dictionary).get("verb", "")),
						"line": str((r as Dictionary).get("line", "")),
						"hollow": false})
			if out.size() >= 4:
				break
	return out


func _pick_local(family: String, verb: String) -> String:
	var cands: Array = _lines_for(family)
	if cands.is_empty():
		return "他没有回应。"
	var idx := absi((verb + family).hash()) % cands.size()
	return str((cands[idx] as Dictionary)["line"])


## 台词里的槽位取值：来自本次组装上下文，而不是预设文本
func _slot_values() -> Dictionary:
	var c := _composed_context()
	return {
		"need": str(c.get("need", "")),
		"stressor": str(c.get("stressor", "")),
		"goal": str(actor.get("goal", "")),
		"object": str(c.get("object", "")),
		"other": str(c.get("other", "")),
		"event": str(c.get("event", "")),
		"behaviour": str(c.get("behaviour_cn", c.get("behaviour", ""))),
	}


func _on_slot_hover(meta) -> void:
	var t := DT.tooltip_for(str(meta))
	if t == "":
		_hide_tip()
		return
	if _tip != null:
		_tip.text = t
		_tip.visible = true


func _hide_tip() -> void:
	if _tip != null:
		_tip.visible = false

