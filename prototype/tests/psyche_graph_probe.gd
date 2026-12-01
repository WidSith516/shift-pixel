extends SceneTree
## 精神图谱探针：色相连续、分形参数、三层节点、视觉关系。
const PG = preload("res://psyche_graph.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
	else:
		failures.append(label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 色相族
	check(PG.HUE_FAMILIES.size() == 8, "hue_families:%d" % PG.HUE_FAMILIES.size())

	# 2. 色相随状态连续变化（不是离散跳变）
	var calm := {"tension": 0.1, "fatigue": 20, "trust": 70, "anger": 10, "solidarity": 70}
	var tense := {"tension": 0.9, "fatigue": 80, "trust": 20, "anger": 70, "solidarity": 30}
	var h_calm: Dictionary = PG.compute_hue(calm)
	var h_tense: Dictionary = PG.compute_hue(tense)
	check(str(h_calm.hex) != str(h_tense.hex), "hue_differs:%s vs %s" % [str(h_calm.hex), str(h_tense.hex)])
	# 色相是连续值
	check(float(h_calm.h) >= 0.0 and float(h_calm.h) <= 1.0, "calm_hue_range:%.3f" % float(h_calm.h))
	check(float(h_tense.h) >= 0.0 and float(h_tense.h) <= 1.0, "tense_hue_range:%.3f" % float(h_tense.h))
	# 中间状态
	var mid := {"tension": 0.5, "fatigue": 50, "trust": 45, "anger": 40, "solidarity": 50}
	var h_mid: Dictionary = PG.compute_hue(mid)
	check(float(h_mid.h) != float(h_calm.h), "mid_differs_from_calm")
	check(str(h_mid.hex) != "", "mid_has_hex")

	# 3. 分形参数
	var f_low: Dictionary = PG.compute_fractal({"defense_intensity": 0.1, "complexity": 0.2, "coherence": 0.9})
	var f_high: Dictionary = PG.compute_fractal({"defense_intensity": 1.2, "complexity": 0.9, "coherence": 0.3})
	check(int(f_high.branches) > int(f_low.branches), "more_branches_when_complex:%d>%d" % [int(f_high.branches), int(f_low.branches)])
	check(int(f_high.depth) > int(f_low.depth), "deeper_when_defended:%d>%d" % [int(f_high.depth), int(f_low.depth)])
	check(float(f_high.fragmentation) > float(f_low.fragmentation), "more_fragmented:%0.2f>%0.2f" % [float(f_high.fragmentation), float(f_low.fragmentation)])
	check(float(f_high.occlusion) > float(f_low.occlusion), "more_occluded:%0.2f>%0.2f" % [float(f_high.occlusion), float(f_low.occlusion)])

	# 4. 三层
	var person := {
		"id": "p1", "name": "甲",
		"psyche": {"observable": ["走进门先看出口", "手在抖", "不说话", "重做一遍", "坐角落", "第六条不应出现"]},
		"defense_state": {"active": {"scanning": {"intensity": 0.7}, "checking": {"intensity": 0.5}}},
	}
	var layers: Dictionary = PG.build_layers(person, {})
	check((layers.layer1_observable as Array).size() == 5, "layer1_capped_5:%d" % (layers.layer1_observable as Array).size())
	check((layers.layer2_relational as Array).size() >= 2, "layer2_has_defenses")
	check((layers.layer3_internal as Array).size() == 1, "layer3_present")
	# 层可见性
	for l in layers.layer1_observable:
		check(bool(l.visible), "layer1_visible")
	for l in layers.layer2_relational:
		check(not bool(l.visible), "layer2_hidden")
	for l in layers.layer3_internal:
		check(not bool(l.visible), "layer3_hidden")

	# 5. 完整图谱
	var g: Dictionary = PG.build_graph(person, {"tension": 0.6, "fatigue": 60, "trust": 40, "anger": 50, "solidarity": 45, "defense_intensity": 0.7, "tick": 5})
	check(g.has("hue") and g.has("fractal") and g.has("layers"), "graph_structure")
	check(str(g.person_name) == "甲", "graph_has_name")

	# 6. 视觉参数
	var vp: Dictionary = PG.visual_params(g)
	check(str(vp.base_color).begins_with("#"), "visual_has_color:%s" % str(vp.base_color))
	check(int(vp.branch_count) > 0, "visual_branches")
	check(float(vp.voxel_size) > 0.0, "visual_voxel_size:%0.3f" % float(vp.voxel_size))
	check(float(vp.jitter) >= 0.0, "visual_jitter")

	# 7. 两人色相关系
	var g1: Dictionary = PG.build_graph(person, {"tension": 0.2, "trust": 70, "solidarity": 70, "tick": 5})
	var g2: Dictionary = PG.build_graph(person, {"tension": 0.2, "trust": 70, "solidarity": 70, "tick": 5})
	var rel_same: Dictionary = PG.pair_visual_relation(g1, g2)
	check(str(rel_same.kind) == "same_hue", "same_hue_detected")
	var g3: Dictionary = PG.build_graph(person, {"tension": 0.95, "trust": 10, "anger": 90, "solidarity": 10, "tick": 5})
	var rel_opp: Dictionary = PG.pair_visual_relation(g1, g3)
	check(str(rel_opp.kind) in ["distant_hue", "opposed_hue"], "opposed_detected:%s" % str(rel_opp.kind))
	check(str(rel_opp.note) != "", "relation_has_note")

	# 8. 时间变化
	var before: Dictionary = PG.build_graph(person, {"tension": 0.2, "defense_intensity": 0.2, "tick": 1})
	var after: Dictionary = PG.build_graph(person, {"tension": 0.9, "defense_intensity": 1.1, "tick": 9})
	var diff: Dictionary = PG.diff_graphs(before, after)
	check(float(diff.fragmentation_delta) > 0.0, "fragmentation_increased:%.2f" % float(diff.fragmentation_delta))
	check(str(diff.note) != "", "diff_has_note")
	check(str(diff.note).contains("碎"), "diff_note_mentions_fragmentation:%s" % str(diff.note))

	# 9. 确定性
	var r1: Dictionary = PG.compute_hue(calm)
	var r2: Dictionary = PG.compute_hue(calm)
	check(str(r1.hex) == str(r2.hex), "hue_deterministic")

	# 10. 不是诊断：输出里没有诊断词
	var all_text := JSON.stringify(g) + JSON.stringify(vp)
	var banned := ["抑郁","焦虑","障碍","诊断","症状","创伤后应激"]
	var found := 0
	for w in banned:
		if all_text.contains(w):
			found += 1
	check(found == 0, "no_diagnosis_words:%d" % found)

	print("PG_SUMMARY_JSON ", JSON.stringify({
		"hue_families": PG.HUE_FAMILIES.size(),
		"calm_hex": h_calm.hex,
		"tense_hex": h_tense.hex,
		"frag_low": f_low.fragmentation,
		"frag_high": f_high.fragmentation,
	}))
	print("PG SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PG FAILS | ", JSON.stringify(failures.slice(0, 6)))
	quit(0 if failures.is_empty() else 1)