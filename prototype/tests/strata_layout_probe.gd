extends SceneTree
## 分层图谱布局探针（headless 可跑）。
##
## 断言（对应两张参考图的语义落地）：
##  1. 三层 + 散点场：mode=3 / factor=6 / defense=28 / emotion=8，层高度严格递减
##  2. 同层符号边两种颜色都有：co(绿) > 0、conflict(红) > 0
##  3. 跨层虚线存在且只出现在层间（01DCC 的灰虚线语言）
##  4. 防御→情绪族的压制边（红）与缓解边（绿）来自 defenses.json 数据
##  5. condition_to_defence 驱动激活度（hypervigilance → scanning 亮）
##  6. live parts 驱动因素节点尺寸（防御 live 高 → 大于制度）
##  7. NPC 行动节点：chosen=assigned → 连到贡献最大的因素
##  8. 确定性：同输入两次 build 完全一致
##  9. 情绪族色相覆盖 ≥ 6 个族；所有链路端点可解析；无 NaN

const LAYOUT = preload("res://psyche_strata_layout.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SL PASS | ", label)
	else:
		failures.append(label)
		printerr("SL FAIL | ", label)


func _initialize() -> void:
	call_deferred("run")


func run() -> void:
	var layout = LAYOUT.new()
	layout.setup()
	check(layout.loaded, "data_loaded(28defenses+weights)")

	var live := _demo_live()
	var spec: Dictionary = layout.build(live)
	var nodes: Array = spec.get("nodes", [])
	var links: Array = spec.get("links", [])
	var by_id: Dictionary = {}
	for n in nodes:
		by_id[str((n as Dictionary).get("id", ""))] = n

	# 1. 三层 + 场
	var kinds := {}
	for n in nodes:
		var k := str((n as Dictionary).get("kind", ""))
		kinds[k] = int(kinds.get(k, 0)) + 1
	check(int(kinds.get("mode", 0)) == 3, "tier3_modes=3")
	check(int(kinds.get("factor", 0)) == 6, "tier2_factors=6")
	check(int(kinds.get("defense", 0)) == 28, "tier1_defenses=28")
	check(int(kinds.get("emotion", 0)) == 8, "field_families=8")
	var y_mode := float((by_id["mode_stability"].get("pos", Vector3.ZERO) as Vector3).y)
	var y_factor := float((by_id["factor_defence"].get("pos", Vector3.ZERO) as Vector3).y)
	var y_defense := float((by_id["numbing"].get("pos", Vector3.ZERO) as Vector3).y)
	var y_emo := float((by_id["emo_fear"].get("pos", Vector3.ZERO) as Vector3).y)
	check(y_mode > y_factor and y_factor > y_defense and y_defense > y_emo,
		"tiers_strictly_ordered(%.2f>%.2f>%.2f>%.2f)" % [y_mode, y_factor, y_defense, y_emo])

	# 2. 符号边两种颜色
	var lk := {}
	for l in links:
		var kt := str((l as Dictionary).get("kind", ""))
		lk[kt] = int(lk.get(kt, 0)) + 1
	check(int(lk.get("co", 0)) > 0, "green_co_edges=%d" % int(lk.get("co", 0)))
	check(int(lk.get("conflict", 0)) > 0, "red_conflict_edges=%d" % int(lk.get("conflict", 0)))

	# 3. 虚线跨层：两端 tier 必须不同
	var dashed := 0
	var dashed_same_tier := 0
	for l in links:
		var ld: Dictionary = l
		if str(ld.get("kind", "")) != "dashed":
			continue
		dashed += 1
		var ta: int = int(by_id.get(str(ld.get("a", "")), {}).get("tier", -1))
		var tb: int = int(by_id.get(str(ld.get("b", "")), {}).get("tier", -1))
		if ta == tb:
			dashed_same_tier += 1
	check(dashed >= 40, "dashed_cross_links=%d" % dashed)
	check(dashed_same_tier == 0, "dashed_only_between_tiers")

	# 4. 防御→情绪：压制(红)与缓解(绿)——只有被点燃的防御才画这两类长边
	var suppress := int(lk.get("suppress", 0))
	var relief := int(lk.get("relief", 0))
	check(suppress >= 2 and suppress <= 10, "suppress_edges_active_only=%d" % suppress)
	check(relief >= 2 and relief <= 10, "relief_edges_active_only=%d" % relief)
	# 数据一致性：numbing 的 protects 含「被情绪淹没」→ 应属 numb 族
	var numbing_fam := str(by_id.get("numbing", {}).get("family", ""))
	check(numbing_fam == "numb", "numbing_family=%s(expect numb)" % numbing_fam)

	# 色相只在激活时染色：休眠防御=中性灰（饱和低），激活防御=族色相（饱和高）
	var scan_col: Color = by_id.get("scanning", {}).get("color", Color.BLACK)
	var num_col: Color = by_id.get("numbing", {}).get("color", Color.BLACK)
	check(scan_col.s > 0.3, "active_defense_hued(s=%.2f)" % scan_col.s)
	check(num_col.s < 0.2, "dormant_defense_neutral(s=%.2f)" % num_col.s)
	# 情绪族同理：heat=0 不亮色相
	var joy_heat := float(by_id.get("emo_joy", {}).get("heat", 1.0))
	var joy_col: Color = by_id.get("emo_joy", {}).get("color", Color.WHITE)
	if joy_heat <= 0.03:
		check(joy_col.s < 0.2, "cold_family_neutral(heat=%.2f)" % joy_heat)
	else:
		check(joy_col.s > 0.3, "hot_family_hued(heat=%.2f)" % joy_heat)
	# 谱系边：两端都激活才带色，否则 lit=false
	var lit_co := 0
	var unlit_co := 0
	for l in links:
		var ld4: Dictionary = l
		if str(ld4.get("kind", "")) in ["co", "conflict"] and ld4.has("lit"):
			if bool(ld4.get("lit")):
				lit_co += 1
			else:
				unlit_co += 1
	check(lit_co >= 1 and unlit_co >= 3, "lineage_lit_split %d/%d" % [lit_co, unlit_co])
	# 压制边必须连到本族锚点
	var sup_ok := true
	for l in links:
		var ld2: Dictionary = l
		if str(ld2.get("kind", "")) != "suppress":
			continue
		var dn: Dictionary = by_id.get(str(ld2.get("a", "")), {})
		if dn.is_empty() or str(dn.get("kind", "")) != "defense":
			sup_ok = false
			break
		if str(ld2.get("b", "")) != "emo_" + str(dn.get("family", "")):
			sup_ok = false
			break
	check(sup_ok, "suppress_targets_own_family_anchor")

	# 5. condition_to_defence 驱动激活
	var scan: Dictionary = by_id.get("scanning", {})
	check(float(scan.get("activation", 0.0)) > 0.3,
		"hypervigilance_boosts_scanning(%.2f)" % float(scan.get("activation", 0.0)))
	var joy_def: Dictionary = by_id.get("identification_aggressor", {})
	check(float(joy_def.get("activation", 1.0)) < 0.1,
		"unrelated_defense_dormant(%.2f)" % float(joy_def.get("activation", 1.0)))

	# 6. live parts 驱动因素尺寸
	var fd: Dictionary = by_id.get("factor_defence", {})
	var fi: Dictionary = by_id.get("factor_institution", {})
	check(float(fd.get("size", 0.0)) > float(fi.get("size", 0.0)),
		"live_defence_bigger_than_institution(%.3f>%.3f)" % [float(fd.get("size", 0.0)), float(fi.get("size", 0.0))])

	# 7. 行动节点
	var actn: Dictionary = by_id.get("act_assigned", {})
	check(not actn.is_empty() and str(actn.get("label", "")) == "上岗", "act_node_present")
	var act_links := 0
	for l in links:
		if str((l as Dictionary).get("a", "")) == "act_assigned" or str((l as Dictionary).get("b", "")) == "act_assigned":
			act_links += 1
	check(act_links >= 1 and act_links <= 2, "act_links_to_top_factors=%d" % act_links)

	# 8. 确定性
	var spec2: Dictionary = layout.build(_demo_live())
	var nodes2: Array = spec2.get("nodes", [])
	var same := nodes2.size() == nodes.size()
	var n0a: Vector3 = (nodes[0] as Dictionary).get("pos", Vector3.ZERO)
	var n0b: Vector3 = (nodes2[0] as Dictionary).get("pos", Vector3.ZERO)
	same = same and n0a.distance_to(n0b) < 0.0001
	check(same, "deterministic_build")

	# 9. 色相覆盖 / 端点可解析 / 无 NaN
	var hues := {}
	for n in nodes:
		var nd2: Dictionary = n
		if str(nd2.get("kind", "")) == "defense":
			hues[str(nd2.get("family", ""))] = true
	check(hues.size() >= 6, "family_hue_coverage=%d" % hues.size())
	var endpoints_ok := true
	for l in links:
		var ld3: Dictionary = l
		if not by_id.has(str(ld3.get("a", ""))) or not by_id.has(str(ld3.get("b", ""))):
			endpoints_ok = false
			break
	check(endpoints_ok, "all_link_endpoints_resolve")
	var nan_ok := true
	for n in nodes:
		var p: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		if not (is_finite(p.x) and is_finite(p.y) and is_finite(p.z)):
			nan_ok = false
			break
	check(nan_ok, "no_nan_positions")
	check(str(spec.get("stats", {}).get("layout", "")) == "strata-v5", "layout_id_strata_v5")

	# 10. 紧凑（v4）：层距收紧
	var lo := Vector3(9, 9, 9)
	var hi := Vector3(-9, -9, -9)
	for n in nodes:
		var p3: Vector3 = (n as Dictionary).get("pos", Vector3.ZERO)
		lo = Vector3(minf(lo.x, p3.x), minf(lo.y, p3.y), minf(lo.z, p3.z))
		hi = Vector3(maxf(hi.x, p3.x), maxf(hi.y, p3.y), maxf(hi.z, p3.z))
	var span := hi - lo
	check(span.y < 2.9 and span.x < 3.1 and span.z < 2.9,
		"compact_bounds_v4:%.2f/%.2f/%.2f" % [span.x, span.y, span.z])

	# 10b. v4：防御挂在目标因素簇下——防御↔因素悬挂线必须短（≤1.25），
	# 不再是横跨整环的 1.5+ 裙摆
	var hang_max := 0.0
	var hang_n := 0
	for l in links:
		var ld4: Dictionary = l
		if str(ld4.get("kind", "")) != "dashed" or not bool(ld4.get("hang", false)):
			continue
		var na4: Dictionary = by_id.get(str(ld4.get("a", "")), {})
		var nb4: Dictionary = by_id.get(str(ld4.get("b", "")), {})
		if str(na4.get("kind", "")) == "defense" and str(nb4.get("kind", "")) == "factor":
			hang_n += 1
			hang_max = maxf(hang_max, (na4.get("pos", Vector3.ZERO) as Vector3)
				.distance_to(nb4.get("pos", Vector3.ZERO) as Vector3))
	check(hang_n == 28 and hang_max <= 1.25,
		"defense_hangs_short:%d max=%.2f" % [hang_n, hang_max])

	# 10c. 末端心理状态提点：情绪场攒着的东西必须被说出来
	var notes: Array = spec.get("field_notes", [])
	var mood := str(spec.get("mood_line", ""))
	var note_ok := not notes.is_empty() and mood != ""
	if note_ok:
		var top4: Dictionary = notes[0]
		note_ok = str(top4.get("family", "")) == "fear" and (top4.get("sources", []) as Array).size() >= 1
	check(note_ok, "field_notes_mood_line(%d notes)" % notes.size())
	# 空场时也要有兜底文案
	var live_cold := _demo_live()
	live_cold["condition_id"] = ""
	live_cold["defense_id"] = ""
	live_cold["active"] = {}
	var spec_cold: Dictionary = layout.build(live_cold)
	check(str(spec_cold.get("mood_line", "")) != "", "mood_line_dark_state")

	# 11. 每个人的分形规则不一样（湍流/经历/疲劳驱动）
	var live_a := _demo_live()
	live_a["person"] = {"id": "r_a", "anger": 8, "fatigue": 12, "wellness": 92, "history": 2}
	var live_b := _demo_live()
	live_b["person"] = {"id": "r_b", "anger": 88, "fatigue": 90, "wellness": 18, "history": 9}
	var specA: Dictionary = layout.build(live_a)
	var specB: Dictionary = layout.build(live_b)
	var fa: Dictionary = specA.get("fractal", {})
	var fb: Dictionary = specB.get("fractal", {})
	check(absf(float(fa.get("spread", 0)) - float(fb.get("spread", 0))) > 0.10,
		"per_person_fractal_spread:%.2f/%.2f" % [float(fa.get("spread", 0)), float(fb.get("spread", 0))])
	check(absf(float(fa.get("step", 0)) - float(fb.get("step", 0))) > 0.001
		or int(fa.get("depth", 0)) != int(fb.get("depth", 0)),
		"per_person_fractal_step_or_depth:%.3f/%.3f d%d/d%d" % [
			float(fa.get("step", 0)), float(fb.get("step", 0)),
			int(fa.get("depth", 0)), int(fb.get("depth", 0))])
	# 色相跨人恒定：scanning 在两个版本里都被条件易感点亮 → 颜色完全相同
	var col_a := Color.BLACK
	var col_b := Color.BLACK
	for n in specA.get("nodes", []):
		if str((n as Dictionary).get("id", "")) == "scanning":
			col_a = (n as Dictionary).get("color", Color.BLACK)
	for n in specB.get("nodes", []):
		if str((n as Dictionary).get("id", "")) == "scanning":
			col_b = (n as Dictionary).get("color", Color.BLACK)
	check(col_a.s > 0.3 and absf(col_a.h - col_b.h) < 0.001,
		"family_hue_constant_across_people:%.4f/%.4f" % [col_a.h, col_b.h])

	# 12. v5：认知歪曲层 + 表层灰阶 + 沟回带
	var dist_n := 0
	var dist_hued := 0
	var gyrus_n := 0
	var surface_ok := true
	for n in nodes:
		var nd5: Dictionary = n
		var k5 := str(nd5.get("kind", ""))
		if k5 == "distortion":
			dist_n += 1
			if float(nd5.get("strength", 0.0)) > 0.05 and (nd5.get("color", Color.BLACK) as Color).s > 0.3:
				dist_hued += 1
		if k5 == "mode" or k5 == "factor":
			if (nd5.get("color", Color.BLACK) as Color).s > 0.2:
				surface_ok = false
	for l in links:
		if str((l as Dictionary).get("kind", "")) == "gyrus":
			gyrus_n += 1
	check(dist_n == 8, "distortion_layer_8:%d" % dist_n)
	check(surface_ok, "surface_layer_grayscale")
	check(dist_hued >= 2, "active_distortions_hued:%d" % dist_hued)
	check(gyrus_n >= 4, "gyrus_bands_present:%d" % gyrus_n)
	# 自动思维卫星：demo live 给了 2 条思维
	var th_total := 0
	for n in nodes:
		var nd6: Dictionary = n
		if str(nd6.get("kind", "")) == "distortion":
			th_total += (nd6.get("thoughts", []) as Array).size()
	check(th_total == 2, "thought_satellites:%d" % th_total)
	# 层序：mode > factor > dist > defense > field
	var ym: float = (by_id.get("mode_stability", {}) as Dictionary).get("pos", Vector3.ZERO).y
	var yf: float = (by_id.get("factor_defence", {}) as Dictionary).get("pos", Vector3.ZERO).y
	var yd: float = (by_id.get("dist_catastrophizing", {}) as Dictionary).get("pos", Vector3.ZERO).y
	var ydef: float = (by_id.get("scanning", {}) as Dictionary).get("pos", Vector3.ZERO).y
	var yfl: float = (by_id.get("emo_fear", {}) as Dictionary).get("pos", Vector3.ZERO).y
	check(ym > yf and yf > yd and yd > ydef and ydef > yfl, "five_tiers_ordered")

	print("STRATA_LAYOUT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("STRATA_LAYOUT FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)


func _demo_live() -> Dictionary:
	## 模拟一个 hypervigilance 居民：scanning/checking 被点燃，
	## decision_layer.score 的 parts（defence 主导），本段选择 assigned。
	return {
		"condition_id": "hypervigilance",
		"defense_id": "scanning",
		"active": {"scanning": {"intensity": 0.7}, "checking": {"intensity": 0.5}},
		"parts": {
			"defence": {"assigned": 0.62, "rest": 0.4, "refuse": 0.5},
			"condition": {"assigned": 0.55},
			"need": {"assigned": 0.7},
			"boundary": {"assigned": 0.5},
			"relation": {"assigned": 0.5},
			"institution": {"assigned": 0.9},
		},
		"chosen": "assigned",
		"confidence": 0.71,
		"collapse_state": "warning",
		"wellness": 58,
		"cbt": {
			"distortions": {
				"mind_reading": {"strength": 0.55, "confirm": 4, "rebut": 1},
				"personalization": {"strength": 0.4, "confirm": 3, "rebut": 0},
				"should_statements": {"strength": 0.2, "confirm": 1, "rebut": 0},
			},
			"thoughts": [
				{"id": "t1", "distortion": "mind_reading", "text": "他不说就是在怪我", "strength": 0.55, "last_turn": 2},
				{"id": "t2", "distortion": "personalization", "text": "出事总是我的锅", "strength": 0.4, "last_turn": 2},
			],
		},
	}
