extends SceneTree
## 激活区审计探针：
##  A. 词表逐条点燃——每个标签喂给真实 defense_engine（fresh 状态 ×6 次），
##     记录哪些防御被它点燃；任何"死标签"（点不燃任何东西）都算失败。
##  B. 真实游玩观察——3 个种子 × 12 段、四种排班风格轮换，
##     收集实际激活过的防御（active 扫描 + 记忆事件双通道）。
##  C. 输出 AVZJSON：zones（防御→可点燃它的标签）、activatable、never_activated、observed。
## 图谱布局按 activation_zones.json 剔除从未激活的防御。

const SIM = preload("res://sim.gd")
const DE = preload("res://defense_engine.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("AVZ PASS | ", label)
	else:
		failures.append(label)
		printerr("AVZ FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var de = DE.new()
	de.setup()
	var vocab: Array = SIM.DEFENCE_TAG_VOCABULARY
	check(vocab.size() >= 50, "vocabulary_size:%d" % vocab.size())

	# ── A. 逐条点燃 ──
	var zones := {}
	var dead_tags: Array = []
	for tag in vocab:
		var st: Dictionary = de.init_state()
		var hits: Array = []
		for i in range(6):
			for tid in de.feed_event(st, [str(tag)], {"segment": i, "intensity": 1.0}):
				if not hits.has(str(tid)):
					hits.append(str(tid))
		if hits.is_empty():
			dead_tags.append(str(tag))
		for h in hits:
			if not zones.has(h):
				zones[h] = []
			zones[h].append(str(tag))
	check(dead_tags.is_empty(), "no_dead_tags:%s" % str(dead_tags.slice(0, 6)))

	var all_ids: Array = de.all_ids()
	var activatable: Array = zones.keys()
	activatable.sort()
	var never: Array = []
	for id in all_ids:
		if not zones.has(str(id)):
			never.append(str(id))
	check(activatable.size() >= 24, "activatable_24:%d" % activatable.size())
	print("AVZ INFO | activatable=%d never=%d %s" % [activatable.size(), never.size(), str(never)])

	# ── B. 真实游玩观察 ──
	var label_to_id := {}
	for id in all_ids:
		label_to_id[str(de.get_defense(str(id)).get("label", ""))] = str(id)
	var observed := {}
	var variants := [
		{"approach": "offer", "records": "preserve"},
		{"approach": "order", "records": "audit"},
		{"approach": "force", "records": "publish"},
		{"approach": "negotiate", "records": "audit"},
	]
	for seed_v in [20261108, 777, 4242]:
		var sim = SIM.new()
		sim.new_game(seed_v)
		for i in range(12):
			if str(sim.state.phase) == "review":
				sim.acknowledge_review()
			if bool(sim.state.get("finished", false)):
				break
			var board = sim.default_board()
			var v: Dictionary = variants[i % variants.size()]
			for pid in board.assignments:
				board.assignments[pid].approach = v.approach
			board["records"] = v.records
			sim.execute(board)
			for p in sim.state.residents:
				var act: Dictionary = (p.get("defense_state", {}) as Dictionary).get("active", {})
				for did in act:
					observed[str(did)] = true
				for m in p.get("memory", []):
					if m is Dictionary and str((m as Dictionary).get("event", "")).begins_with("防御激活："):
						var lbl := str((m as Dictionary).get("event", "")).replace("防御激活：", "")
						if label_to_id.has(lbl):
							observed[str(label_to_id[lbl])] = true
	var obs: Array = observed.keys()
	obs.sort()
	check(obs.size() >= 12, "observed_in_playthroughs:%d" % obs.size())

	var payload := {
		"schema": "shift-activation-zones-v1",
		"generated": "2026-11-11",
		"method": "defense_engine.feed_event per tag x6 + 3 seeds x 12 segments playthrough",
		"vocabulary": vocab,
		"zones": zones,
		"activatable": activatable,
		"never_activated": never,
		"observed_in_playthroughs": obs,
		"defense_count": all_ids.size(),
	}
	print("AVZJSON " + JSON.stringify(payload))

	print("AVZ SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
