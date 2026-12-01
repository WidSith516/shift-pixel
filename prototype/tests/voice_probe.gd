extends SceneTree
## 发言人系统探针：同一件事的多套说法并存、有署名、可并排渲染、不被合并。
const VOICE = preload("res://voice_system.gd")
const SIM = preload("res://sim.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("VOICE PASS | ", label)
	else:
		failures.append(label)
		printerr("VOICE FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var v = VOICE.new()
	v.setup()

	# 1. 数据包加载
	check(v.pair_ids().size() >= 6, "pairs_loaded:%d" % v.pair_ids().size())
	check(v.speaker_kinds().size() >= 3, "speakers_loaded:%d" % v.speaker_kinds().size())

	# 2. 每对都有两面，且用词不同
	var same_term := 0
	for pid in v.pair_ids():
		var pr: Dictionary = v.get_pair(str(pid))
		check(not pr.is_empty(), "pair_readable:%s" % pid)
		var inst_term := str(pr.institution.get("term", ""))
		var lived_term := str(pr.lived.get("term", ""))
		check(inst_term != "" and lived_term != "", "both_sides_have_term:%s" % pid)
		if inst_term == lived_term:
			same_term += 1
		check(str(pr.get("fact", "")) != "", "pair_has_fact:%s" % pid)
	check(same_term == 0, "all_pairs_use_different_words:%d conflicts" % same_term)

	# 3. 并排渲染包含两侧
	var rendered := v.render_pair("assessment")
	check(rendered.contains("评审"), "render_has_institution_term")
	check(rendered.contains("上面来查"), "render_has_lived_term")
	# 两侧的话都原样保留，没有被合并成一句折中表述
	check(rendered.contains(str(v.get_pair("assessment").institution.line)), "render_keeps_institution_verbatim")
	check(rendered.contains(str(v.get_pair("assessment").lived.line)), "render_keeps_lived_verbatim")
	var lines := rendered.split("\n")
	check(lines.size() >= 5, "render_is_multi_line:%d" % lines.size())

	# 4. 每条文本都有署名：attribution 必须带 speaker
	var att: Dictionary = v.attribute("测试文本", "institution")
	check(str(att.get("speaker_display", "")) != "", "attribution_has_speaker")
	check(str(att.get("limits", "")) != "", "attribution_has_limits")

	# 5. 报告系统带上 speaker_kind 与 pair_id
	var sim = SIM.new()
	sim.new_game(20261108)
	if str(sim.state.phase) == "review":
		sim.acknowledge_review()
	var board: Dictionary = sim.default_board()
	sim.execute(board)
	var reports: Array = sim.state.reports
	check(reports.size() > 0, "reports_generated:%d" % reports.size())
	var with_speaker := 0
	var with_pair := 0
	for r in reports:
		if str(r.get("speaker_kind", "")) != "":
			with_speaker += 1
		if str(r.get("pair_id", "")) != "":
			with_pair += 1
	check(with_speaker == reports.size(), "every_report_has_speaker:%d/%d" % [with_speaker, reports.size()])
	check(with_pair > 0, "some_reports_have_pair:%d" % with_pair)

	# 6. 有 pair 的报告能对上数据包
	var matched := 0
	for r in reports:
		var pid := str(r.get("pair_id", ""))
		if pid != "" and v.has_pair(pid):
			matched += 1
	check(matched == with_pair, "all_pair_ids_resolve:%d/%d" % [matched, with_pair])

	# 7. 同一条事实的两个说法都存在，且互相矛盾之处可见
	var iso: Dictionary = v.get_pair("isolation")
	check(str(iso.institution.line).contains("隔离观察"), "isolation_inst_wording")
	check(str(iso.lived.line).contains("关"), "isolation_lived_wording")
	check(str(iso.note) != "", "isolation_has_note")

	print("VOICE_SUMMARY_JSON ", JSON.stringify({
		"pairs": v.pair_ids().size(),
		"speakers": v.speaker_kinds(),
		"reports": reports.size(),
		"with_pair": with_pair,
	}))
	print("VOICE SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)