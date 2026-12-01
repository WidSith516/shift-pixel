extends RefCounted
## 分层精神图谱布局 v2（strata-v2）：三层网络 + 情绪散点场，紧凑版。
##
## 语义来自两张参考图（已完整阅览确认）：
##   01DCC（三层网络）：顶层 3 整合模式；中层 6 决策因素；底层 28 防御。
##     同层边红/绿=负/正相关、粗细∝强度；跨层是灰色虚线（多对多归属）。
##   B167（情绪散点）：情绪族按 效价×唤起 铺在黑底上，每族一个色相。
##
## v2 规则（用户 2026-11-11 要求）：
##   ① 紧凑：半径/层高整体收紧约 25%。
##   ② 色相与谱系只在激活时染色：休眠防御退回中性灰蓝；情绪族 heat=0 时不亮色相；
##      同层符号边只有两端都激活才带红/绿，否则灰。
##   ③ 每个人的分形规则不一样：分支角、衰减、深度、密度、环半径
##      由这个人的愤怒/健康/疲劳/防御构成/经历数决定（fractal 块，确定性）。
##   ④ 同一情绪族色相跨人恒定：FAMILIES 是常量，谁看都一样。
##   ⑤ 剔除：activation_zones.json 的 never_activated 防御不进图。

const WEIGHTS_PATH := "res://data/psyche/decision_weights_v2.json"
const DEF_PATH := "res://data/psyche/defenses.json"
const COND_PATH := "res://data/psyche/conditions.json"
const ZONES_PATH := "res://data/psyche/activation_zones.json"
const CBT_PATH := "res://data/psyche/cbt.json"

const FACTORS := ["defence", "condition", "need", "boundary", "relation", "institution"]
const FACTOR_LABEL := {
	"defence": "防御", "condition": "状态", "need": "需求",
	"boundary": "边界", "relation": "关系", "institution": "制度",
}
const FACTOR_COLOR := {
	"defence": Color("c9503f"), "condition": Color("8f466b"),
	"need": Color("d9a441"), "boundary": Color("437688"),
	"relation": Color("44813f"), "institution": Color("5a5f8f"),
}

const MODES := [
	{"id": "stability", "label": "支撑", "color": Color("5a4a7e")},
	{"id": "plasticity", "label": "弹性", "color": Color("d97b3f")},
	{"id": "disinhibition", "label": "失禁", "color": Color("4f83b8")},
]

const NEUTRAL := Color("50585c")

## 8 个情绪族（B167 归并）。val=效价→X，aro=唤起→Z。色相跨人恒定。
const FAMILY_ORDER := ["fear", "anger", "shame", "sad", "numb", "calm", "joy", "tender"]
const FAMILIES := {
	"fear": {"label": "惧", "hue": 222, "val": -0.78, "aro": 0.62,
		"kw": ["突袭", "困住", "再次受伤", "失控", "控制不了", "质疑", "追问", "矛盾", "被指出"]},
	"anger": {"label": "怒", "hue": 12, "val": -0.50, "aro": -0.42,
		"kw": ["恨", "生气", "冲突", "不公平", "反击", "伤人", "敌人", "被当", "嘲笑"]},
	"shame": {"label": "耻", "hue": 292, "val": -0.32, "aro": 0.70,
		"kw": ["表扬", "当众", "点名", "注视", "被看见", "暴露", "期待", "信任"]},
	"sad": {"label": "悲", "hue": 258, "val": -0.62, "aro": 0.40,
		"kw": ["哭", "痛苦", "哀", "脆弱", "难受", "受伤了", "严重性", "担心"]},
	"numb": {"label": "木", "hue": 206, "val": 0.18, "aro": -0.72,
		"kw": ["淹没", "崩", "倒下", "撑不住", "失控的人", "搁置", "抱怨"]},
	"calm": {"label": "静", "hue": 168, "val": 0.52, "aro": -0.48,
		"kw": ["休息", "安稳", "安全", "允许", "平静"]},
	"joy": {"label": "乐", "hue": 105, "val": 0.62, "aro": 0.52,
		"kw": ["意义", "能力", "做成", "做好", "骄傲", "有能力"]},
	"tender": {"label": "恋", "hue": 336, "val": 0.82, "aro": 0.08,
		"kw": ["需要他", "需要别人", "想靠近", "靠近", "亲近", "照顾", "孤独", "依赖", "被关心", "关系", "那个人", "在场"]},
}

const TARGET_FACTOR := {
	"any_authority": "institution", "environment": "institution",
	"specific_person": "relation", "weaker_person": "relation", "group": "relation",
	"self": "need", "specific_place": "boundary",
}

const MODE_AFFINITY := {
	"stability": {"boundary": 0.5, "institution": 0.5, "condition": 0.4},
	"plasticity": {"relation": 0.5, "need": 0.4, "condition": 0.3},
	"disinhibition": {"defence": 0.6, "need": 0.5, "boundary": 0.3},
}

const ACT_LABEL := {
	"assigned": "上岗", "rest": "休息", "aid": "照料",
	"claim": "自取", "refuse": "拒令申诉", "blocked": "受阻",
}

## 层高（v5：再压 40%，并插入认知歪曲层——总跨度仍小于 v4）
const Y_MODE := 0.78
const Y_FACTOR := 0.30
const Y_DIST := 0.02
const Y_DEFENSE := -0.24
const Y_FIELD := -0.58

## v5：表层（模式/因素）一律灰阶——"外显无彩"；深层（歪曲/防御/情绪）才显族色相。
static func _surface(gray: Color) -> Color:
	var h := gray.h
	var v := gray.v
	return Color.from_hsv(h, 0.10, v)

var defenses_by_id: Dictionary = {}
var defense_list: Array = []
var weights: Dictionary = {}
var condition_to_defence: Dictionary = {}
var zones: Dictionary = {}          # activation_zones.json
var cbt_table: Dictionary = {}      # cbt.json：Beck 歪曲表（顺序/家族/配对防御/思维模板）
var never_activated: Array = []
var loaded := false


func setup() -> void:
	var w = JSON.parse_string(FileAccess.get_file_as_string(WEIGHTS_PATH))
	if w is Dictionary:
		weights = (w as Dictionary).get("scoring", {}).get("weights", {})
		condition_to_defence = (w as Dictionary).get("condition_to_defence", {})
	var d = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
	if d is Dictionary:
		defense_list = (d as Dictionary).get("defenses", [])
		for item in defense_list:
			defenses_by_id[str(item.get("id", ""))] = item
	var z = JSON.parse_string(FileAccess.get_file_as_string(ZONES_PATH))
	if z is Dictionary:
		zones = (z as Dictionary).get("zones", {})
		never_activated = (z as Dictionary).get("never_activated", [])
	var c = JSON.parse_string(FileAccess.get_file_as_string(CBT_PATH))
	if c is Dictionary:
		for item5 in (c as Dictionary).get("distortions", []):
			cbt_table[str(item5.get("id", ""))] = item5
	loaded = not defense_list.is_empty() and not weights.is_empty()


## live = {condition_id, defense_id, active, parts, chosen, confidence,
##         collapse_state, wellness, person:{id,anger,fatigue,trust,history}}
func build(live: Dictionary = {}) -> Dictionary:
	if not loaded:
		setup()
	var nodes: Array = []
	var links: Array = []
	var by_id: Dictionary = {}

	var parts: Dictionary = live.get("parts", {})
	var chosen := str(live.get("chosen", ""))
	var cond_id := str(live.get("condition_id", ""))
	var own_defense := str(live.get("defense_id", ""))
	var active: Dictionary = live.get("active", {})
	var fractal := _fractal_rules(live)

	# ── 第三层：整合模式 ──
	var mode_vals := _mode_values(live)
	for i in range(MODES.size()):
		var m: Dictionary = MODES[i]
		var ang := -PI * 0.5 + float(i) * TAU / 3.0 + 0.35
		var pos := Vector3(cos(ang) * 0.44, Y_MODE, sin(ang) * 0.35)
		var v: float = float(mode_vals.get(str(m.get("id", "")), 0.4))
		_add_node(nodes, by_id, "mode_" + str(m.get("id", "")), "mode", pos,
			0.12 + 0.08 * v, _surface(Color(m.get("color", Color.GRAY))), 0.28 + 0.65 * v,
			str(m.get("label", "")), {"tier": 4, "value": v})
	_add_link(links, "mode_stability", "mode_plasticity", "co", 0.5)
	_add_link(links, "mode_plasticity", "mode_disinhibition", "conflict", 0.62)
	_add_link(links, "mode_stability", "mode_disinhibition", "conflict", 0.72)

	# ── 第二层：六个决策因素 ──
	var max_w := 0.001
	for f in FACTORS:
		max_w = maxf(max_w, float(weights.get(f, 0.0)))
	for i in range(FACTORS.size()):
		var f: String = FACTORS[i]
		var ang2 := float(i) * TAU / 6.0 + 0.26
		var live_v := _factor_live(parts, f)
		var wnorm: float = float(weights.get(f, 0.0)) / max_w
		var pos2 := Vector3(cos(ang2) * 0.68, Y_FACTOR, sin(ang2) * 0.68)
		_add_node(nodes, by_id, "factor_" + f, "factor", pos2,
			0.075 + 0.065 * wnorm + 0.05 * live_v,
			_surface(Color(FACTOR_COLOR[f])), 0.22 + 0.55 * live_v + 0.20 * wnorm,
			str(FACTOR_LABEL[f]), {"tier": 3, "factor": f, "live": live_v,
				"weight": float(weights.get(f, 0.0))})
		for m in MODES:
			var aff: float = float(MODE_AFFINITY[str(m.get("id", ""))].get(f, 0.0))
			if aff > 0.0:
				_add_link(links, "factor_" + f, "mode_" + str(m.get("id", "")),
					"dashed", aff * (0.35 + 0.65 * live_v))

	# ── 第一层：防御（剔除 never_activated），挂在各自「目标因素」枢纽下方 ──
	# v4：不再整环扇形。防御按 TARGET_FACTOR 聚簇，簇心=因素枢纽角——
	# 过渡虚线从 1.5+ 单位的斜长裙摆变成 ~0.8 的短"悬挂"连接线。
	var ring_r: float = float(fractal["ring_r"])
	var fam_of: Dictionary = {}
	var by_factor: Dictionary = {}
	for d0 in defense_list:
		var did0 := str((d0 as Dictionary).get("id", ""))
		if never_activated.has(did0):
			continue
		fam_of[did0] = _family_for(d0)
		var tf0: String = TARGET_FACTOR.get(str((d0 as Dictionary).get("target", "self")), "need")
		if not by_factor.has(tf0):
			by_factor[tf0] = []
		(by_factor[tf0] as Array).append(did0)
	var factor_ang: Dictionary = {}
	for fi0 in range(FACTORS.size()):
		factor_ang[str(FACTORS[fi0])] = float(fi0) * TAU / 6.0 + 0.26
	var defense_pos: Dictionary = {}
	var fam_sources: Dictionary = {}
	for fi in range(FACTORS.size()):
		var fac: String = str(FACTORS[fi])
		if not by_factor.has(fac):
			continue
		var ids: Array = by_factor[fac]
		# 簇内按情绪族排序：同族相邻，色相在簇里也成小扇区
		ids.sort_custom(func(x, y):
			var fx := FAMILY_ORDER.find(str(fam_of[str(x)]))
			var fy := FAMILY_ORDER.find(str(fam_of[str(y)]))
			if fx != fy:
				return fx < fy
			return str(x) < str(y))
		var arc := clampf(float(ids.size()) * 0.17, 0.0, 1.55)
		var rr := ring_r + (0.08 if fi % 2 == 0 else -0.04)
		for k in range(ids.size()):
			var ang3 := float(factor_ang[fac]) + (float(k) / float(maxi(ids.size() - 1, 1)) - 0.5) * arc
			var pos3 := Vector3(cos(ang3) * rr, Y_DEFENSE, sin(ang3) * rr)
			var did3 := str(ids[k])
			var ddef: Dictionary = defenses_by_id[did3]
			var inten: float = clampf(float(ddef.get("params", {}).get("intensity", 0.5)), 0.0, 1.0)
			var relief: float = clampf(float(ddef.get("params", {}).get("relief", 0.3)), 0.0, 1.0)
			var act := _activation(did3, active, cond_id, own_defense == did3)
			var hue: float = float(FAMILIES[str(fam_of[did3])].get("hue", 0)) / 360.0
			# 色相只在激活时染色：休眠 = 中性灰蓝、低辉光
			var col := Color.from_hsv(hue, 0.62, 0.88) if act > 0.05 else NEUTRAL
			var glow := 0.30 + 0.62 * act * inten if act > 0.05 else 0.08
			_add_node(nodes, defense_pos, did3, "defense", pos3,
				0.040 + 0.070 * inten * (0.35 + 0.65 * act), col, glow,
				str(ddef.get("label", did3)),
				{"tier": 2, "family": str(fam_of[did3]), "activation": act, "intensity": inten,
					"relief": relief, "target": str(ddef.get("target", "self"))})
			# 主悬挂线：防御 → 目标因素枢纽（短、近垂直）
			_add_link(links, did3, "factor_" + fac, "dashed", 0.25 + 0.55 * act * inten, "hang", true)
			# 压制/缓解长边：只给被点燃的防御画
			if act > 0.05:
				var fam2 := str(fam_of[did3])
				if not fam_sources.has(fam2):
					fam_sources[fam2] = []
				(fam_sources[fam2] as Array).append([str(ddef.get("label", did3)), act])
				if fam2 != "calm":
					_add_link(links, did3, "emo_" + fam2, "suppress",
						0.22 + 0.45 * inten * (0.3 + 0.7 * act))
				_add_link(links, did3, "emo_calm", "relief",
					0.15 + 0.5 * relief * (0.25 + 0.75 * act))
	# 防御状态枢纽与防御层的连接：最近两条恒在 + 每个被点燃的防御一条
	# （取代 v3 的 28 条裙摆——"防御在管事"只在该说的时候说）
	var hub_a := float(factor_ang.get("defence", 0.26))
	var nearest: Array = []
	for nid0 in defense_pos:
		var nd0: Dictionary = defense_pos[nid0]
		var p0: Vector3 = nd0.get("pos", Vector3.ZERO)
		nearest.append([nid0, absf(wrapf(atan2(p0.z, p0.x) - hub_a, -PI, PI)),
			float(nd0.get("activation", 0.0))])
	nearest.sort_custom(func(x, y): return float(x[1]) < float(y[1]))
	var bus_done: Dictionary = {}
	for q in range(mini(2, nearest.size())):
		_add_link(links, str(nearest[q][0]), "factor_defence", "dashed", 0.16)
		bus_done[str(nearest[q][0])] = true
	for e in nearest:
		if float(e[2]) > 0.05 and not bus_done.has(str(e[0])):
			_add_link(links, str(e[0]), "factor_defence", "dashed", 0.20 + 0.4 * float(e[2]))
			bus_done[str(e[0])] = true

	# ── v5 新增：认知歪曲层（Beck）——夹在因素与防御之间 ──
	# 数据来自 cbt_engine 快照：歪曲强度由真实玩法事件印证/反驳而来，
	# 自动思维是长出来的节点卫星。深层：激活显族色相，休眠灰。
	var cbt: Dictionary = live.get("cbt", {})
	var distortions: Dictionary = cbt.get("distortions", {})
	var thoughts_all: Array = cbt.get("thoughts", [])
	var dist_pos: Dictionary = {}
	var dist_order: Array = []
	for did in cbt_table:
		dist_order.append(did)
	dist_order.sort()
	for di in range(dist_order.size()):
		var did5 := str(dist_order[di])
		var dt: Dictionary = cbt_table[did5]
		var ds: Dictionary = distortions.get(did5, {})
		var s: float = clampf(float(ds.get("strength", 0.0)), 0.0, 1.0)
		var ang5 := float(di) * TAU / maxf(float(dist_order.size()), 1.0) + 0.42
		var pos5 := Vector3(cos(ang5) * 0.52, Y_DIST, sin(ang5) * 0.52)
		var fam5 := str(dt.get("family", "fear"))
		var hue5: float = float(FAMILIES[fam5].get("hue", 0)) / 360.0
		var col5 := Color.from_hsv(hue5, 0.62, 0.90) if s > 0.05 else NEUTRAL
		var glow5 := 0.25 + 0.65 * s if s > 0.05 else 0.08
		var th_texts: Array = []
		for th in thoughts_all:
			if str((th as Dictionary).get("distortion", "")) == did5:
				th_texts.append(str((th as Dictionary).get("text", "")))
		_add_node(nodes, dist_pos, "dist_" + did5, "distortion", pos5,
			0.045 + 0.075 * s, col5, glow5, str(dt.get("label", did5)),
			{"tier": 6, "distortion": did5, "family": fam5, "strength": s,
				"thoughts": th_texts})
		# 沟回带：歪曲 → 它借以运作的防御（深层-深层，蜿蜒带）
		for pd in dt.get("paired_defenses", []):
			var pds := str(pd)
			if not defense_pos.has(pds):
				continue
			var dact: float = float((defense_pos[pds] as Dictionary).get("activation", 0.0))
			if s <= 0.05 and dact <= 0.05:
				continue
			_add_link(links, "dist_" + did5, pds, "gyrus", 0.18 + 0.5 * maxf(s, dact) * (0.4 + 0.6 * s))
		# 歪曲压着的情绪族（深层-末端）
		if s > 0.05:
			_add_link(links, "dist_" + did5, "emo_" + fam5, "gyrus", 0.15 + 0.4 * s)
		# 强歪曲才渗到表层判断（深层→表层：灰-色渐变带）
		if s > 0.25:
			_add_link(links, "dist_" + did5, "factor_condition", "dashed", 0.12 + 0.3 * s)

	# ── 同条件：共激活（绿）/ 成熟度冲突（红）；谱系只在激活时染色 ──
	var seen_pair: Dictionary = {}
	for cid in condition_to_defence:
		var mapping: Dictionary = condition_to_defence[cid]
		var present: Array = []
		for did3 in mapping:
			if defense_pos.has(str(did3)):
				present.append([str(did3), float(mapping[did3])])
		if present.size() < 2:
			continue
		var ranked: Array = present.duplicate(true)
		ranked.sort_custom(func(x, y): return _maturity(str(x[0])) > _maturity(str(y[0])))
		var a_id := str(ranked[0][0])
		var b_id := str(ranked[1][0])
		var z_id := str(ranked[ranked.size() - 1][0])
		var key_g := _pair_key(a_id, b_id)
		var w_g: float = 0.22 + 0.35 * minf(float(ranked[0][1]), float(ranked[1][1]))
		if not seen_pair.has(key_g) or seen_pair[key_g].w < w_g:
			seen_pair[key_g] = {"a": a_id, "b": b_id, "w": w_g, "kind": "co"}
		var diff: float = _maturity(a_id) - _maturity(z_id)
		if ranked.size() >= 3 and diff >= 0.35:
			var key_r := _pair_key(a_id, z_id)
			var w_r: float = 0.25 + 0.3 * diff
			if not seen_pair.has(key_r) or seen_pair[key_r].w < w_r:
				seen_pair[key_r] = {"a": a_id, "b": z_id, "w": w_r, "kind": "conflict"}
	for key in seen_pair:
		var e: Dictionary = seen_pair[key]
		var lit_a: float = float((defense_pos.get(str(e.a), {}) as Dictionary).get("activation", 0.0))
		var lit_b: float = float((defense_pos.get(str(e.b), {}) as Dictionary).get("activation", 0.0))
		_add_link(links, str(e.a), str(e.b), str(e.kind), float(e.w),
			"lit", lit_a > 0.05 and lit_b > 0.05)

	# ── 散点场：8 情绪族锚点（B167 布局）；heat=0 不亮色相 ──
	var fam_heat: Dictionary = {}
	for fi2 in range(FAMILY_ORDER.size()):
		var fam3: String = FAMILY_ORDER[fi2]
		var fd: Dictionary = FAMILIES[fam3]
		var pos4 := Vector3(float(fd.val) * 1.35, Y_FIELD, -float(fd.aro) * 1.08)
		var hot := 0.0
		var n2 := 0
		for nid in defense_pos:
			var nd: Dictionary = defense_pos[nid]
			if str((nd as Dictionary).get("family", "")) == fam3:
				hot += float((nd as Dictionary).get("activation", 0.0))
				n2 += 1
		var heat: float = clampf(hot / maxf(float(n2), 1.0), 0.0, 1.0)
		fam_heat[fam3] = heat
		var hue3: float = float(fd.get("hue", 0)) / 360.0
		var acol := Color.from_hsv(hue3, 0.68, 0.95) if heat > 0.03 else NEUTRAL
		_add_node(nodes, by_id, "emo_" + fam3, "emotion", pos4,
			0.065 + 0.045 * heat, acol,
			0.40 + 0.55 * heat if heat > 0.03 else 0.07,
			str(fd.get("label", fam3)),
			{"tier": 1, "family": fam3, "heat": heat, "dots": 72})

	# ── 末端心理状态提点：哪族在攒着、是谁在替他挡 ──
	var field_notes: Array = []
	for fam4 in FAMILY_ORDER:
		var h4: float = float(fam_heat.get(fam4, 0.0))
		if h4 <= 0.05:
			continue
		var sa: Array = fam_sources.get(fam4, []).duplicate(true)
		sa.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
		var srcs: Array = []
		for s in sa.slice(0, 2):
			srcs.append(str((s as Array)[0]))
		field_notes.append({"family": fam4, "label": str(FAMILIES[fam4].get("label", "")),
			"heat": h4, "sources": srcs})
	field_notes.sort_custom(func(x, y): return float(x["heat"]) > float(y["heat"]))
	var mood_line := ""
	if field_notes.is_empty():
		mood_line = "情绪场还是暗的——这一段没有事真正碰到他。"
	else:
		var top: Dictionary = field_notes[0]
		var tval: float = float(FAMILIES[str(top.get("family", ""))].get("val", 0.0))
		var src_txt := "、".join(PackedStringArray(top.get("sources", [])))
		if src_txt == "":
			src_txt = "积压的琐事"
		if str(top.get("family", "")) == "calm" or tval > 0.3:
			mood_line = "情绪落在「%s」上：%s 让他松下来了。" % [str(top.get("label", "")), src_txt]
		else:
			mood_line = "在图谱末端攒着的是「%s」：%s 在替他挡着。" % [str(top.get("label", "")), src_txt]
	# v5：最强的自动思维放在最前面——先讲他脑子里反复过的那句话
	var top_th := ""
	var top_ts := 0.0
	for th in thoughts_all:
		var thd: Dictionary = th
		if float(thd.get("strength", 0.0)) > top_ts:
			top_ts = float(thd.get("strength", 0.0))
			top_th = str(thd.get("text", ""))
	if top_th != "" and top_ts >= 0.3:
		mood_line = "他反复想到：「%s」。%s" % [top_th, mood_line]

	# ── 行动节点 ──
	if chosen != "" and ACT_LABEL.has(chosen):
		var contrib: Array = []
		for f2 in FACTORS:
			var cw: float = float(weights.get(f2, 0.0))
			var cv: float = float((parts.get(f2, {}) as Dictionary).get(chosen, 0.0))
			contrib.append([f2, cw * cv])
		contrib.sort_custom(func(x, y): return float(x[1]) > float(y[1]))
		var conf := clampf(float(live.get("confidence", 0.5)), 0.0, 1.0)
		var apos := Vector3(0.0, 0.28, 0.0)
		_add_node(nodes, by_id, "act_" + chosen, "act", apos,
			0.08 + 0.06 * conf, Color("d8d2bc"), 0.5 + 0.45 * conf,
			str(ACT_LABEL[chosen]), {"tier": 5, "chosen": chosen, "confidence": conf})
		for c2 in range(mini(2, contrib.size())):
			if float(contrib[c2][1]) > 0.02:
				_add_link(links, "act_" + chosen, "factor_" + str(contrib[c2][0]),
					"dashed", 0.3 + 0.6 * clampf(float(contrib[c2][1]) * 2.0, 0.0, 1.0))

	var stats := {
		"layout": "strata-v5",
		"tiers": {"mode": Y_MODE, "factor": Y_FACTOR, "distortion": Y_DIST,
			"defense": Y_DEFENSE, "field": Y_FIELD},
		"nodes": nodes.size(), "links": links.size(),
		"defenses": defense_pos.size(), "families": FAMILY_ORDER.size(),
		"weights": weights.duplicate(true),
		"chosen": chosen,
		"fractal": fractal,
		"pruned": never_activated.duplicate(true),
		"field_notes": field_notes,
		"mood_line": mood_line,
	}
	return {"nodes": nodes, "links": links, "fractal": fractal, "stats": stats,
		"field_notes": field_notes, "mood_line": mood_line}


# ───────────────────────── 规则工具 ─────────────────────────

## 每个人的分形规则不一样：全部由本人可观察数据推出，确定性的。
##  spread 分支张角 ← 湍流（愤怒+低健康+失调节防御激活）
##  decay 子枝衰减   ← 控制型防御（越控制，枝越短越整齐）
##  depth 递归深度   ← 经历条数（记得多的人结构更深）
##  step 链密度      ← 疲劳（越疲惫，链越粗疏）
##  ring_r 防御环    ← 警觉外扩 vs 退缩内收
func _fractal_rules(live: Dictionary) -> Dictionary:
	var person: Dictionary = live.get("person", {})
	var active: Dictionary = live.get("active", {})
	var anger := clampf(float(person.get("anger", 20)) / 100.0, 0.0, 1.0)
	var wellness := clampf(float(person.get("wellness", 60)) / 100.0, 0.0, 1.0)
	var fatigue := clampf(float(person.get("fatigue", 30)) / 100.0, 0.0, 1.0)
	var hist := int(person.get("history", 0))
	var dys := 0.0
	var vigil := 0.0
	var withdraw := 0.0
	var control := 0.0
	for did in active:
		var inten := clampf(float((active[did] as Dictionary).get("intensity", 0.4)), 0.0, 1.0)
		if str(did) in ["splitting", "acting_out", "turning_against_self",
				"passive_aggression", "identification_aggressor"]:
			dys = maxf(dys, inten)
		var tgt := str((defenses_by_id.get(str(did), {}) as Dictionary).get("target", ""))
		if tgt in ["environment", "specific_place"]:
			vigil = maxf(vigil, inten)
		if str(did) in ["numbing", "distancing", "avoidance", "dissociative_denial"]:
			withdraw = maxf(withdraw, inten)
		if str(did) in ["checking", "intellectualizing", "omnipotence", "sublimation", "suppression"]:
			control = maxf(control, inten)
	var turbulence := clampf(0.45 * anger + 0.30 * (1.0 - wellness) + 0.45 * dys, 0.0, 1.0)
	var ring_r := clampf(1.14 + 0.28 * vigil - 0.22 * withdraw, 0.92, 1.22)
	return {
		"seed": absi(hash(str(person.get("id", "anon")))),
		"turbulence": turbulence,
		"spread": 0.45 + 0.62 * turbulence,
		"decay": 0.52 - 0.20 * control,
		"depth": 3 if hist >= 6 else 2,
		"step": 0.028 + 0.012 * fatigue,
		"ring_r": ring_r,
		"vigilance": vigil, "withdrawal": withdraw, "control": control,
	}


func _add_node(nodes: Array, by_id: Dictionary, id: String, kind: String,
		pos: Vector3, size: float, col: Color, glow: float, label: String,
		extra: Dictionary = {}) -> void:
	var nd := {"id": id, "kind": kind, "pos": pos, "size": size,
		"color": col, "glow": clampf(glow, 0.0, 1.0), "label": label}
	for k in extra:
		nd[k] = extra[k]
	nodes.append(nd)
	by_id[id] = nd


func _add_link(links: Array, a: String, b: String, kind: String, w: float,
		flag := "", flag_val = null) -> void:
	var ld := {"a": a, "b": b, "kind": kind, "w": clampf(w, 0.02, 1.0)}
	if flag != "":
		ld[flag] = flag_val
	links.append(ld)


func _factor_live(parts: Dictionary, f: String) -> float:
	var vals: Dictionary = parts.get(f, {})
	if vals.is_empty():
		return clampf(0.35 + 0.65 * float(weights.get(f, 0.0)), 0.0, 1.0)
	var hi := 0.0
	for c in vals:
		hi = maxf(hi, float(vals[c]))
	return clampf(hi, 0.0, 1.0)


func _maturity(did: String) -> float:
	var d: Dictionary = defenses_by_id.get(did, {})
	return float(d.get("params", {}).get("relief", 0.3)) \
		- float(d.get("params", {}).get("intensity", 0.5))


func _activation(did: String, active: Dictionary, cond_id: String, is_own: bool) -> float:
	if active.has(did):
		return clampf(float((active[did] as Dictionary).get("intensity", 0.5)), 0.15, 1.0)
	if is_own:
		return 0.7
	if cond_id != "" and condition_to_defence.has(cond_id):
		var m: Dictionary = condition_to_defence[cond_id]
		if m.has(did):
			return clampf(float(m[did]), 0.1, 0.85)
	return 0.0


func _family_for(d: Dictionary) -> String:
	var text_prot := " ".join(PackedStringArray(d.get("protects", [])))
	var text_other := " ".join(PackedStringArray(d.get("triggers", []))) \
		+ " " + str(d.get("cost", "")) + " " + str(d.get("label", ""))
	var best := ""
	var best_score := 0
	for fam in FAMILY_ORDER:
		var score := 0
		for kw in (FAMILIES[fam] as Dictionary).kw:
			var kws := str(kw)
			if text_prot.find(kws) >= 0:
				score += 2
			if text_other.find(kws) >= 0:
				score += 1
		if score > best_score:
			best_score = score
			best = fam
	if best == "":
		best = {
			"any_authority": "fear", "environment": "fear", "specific_place": "fear",
			"group": "shame", "self": "numb",
			"specific_person": "tender", "weaker_person": "anger",
		}.get(str(d.get("target", "self")), "numb")
	return best


func _pair_key(a: String, b: String) -> String:
	return a + "|" + b if a < b else b + "|" + a


func _mode_values(live: Dictionary) -> Dictionary:
	var st := str(live.get("collapse_state", ""))
	match st:
		"stable":
			return {"stability": 0.85, "plasticity": 0.35, "disinhibition": 0.06}
		"warning":
			return {"stability": 0.45, "plasticity": 0.7, "disinhibition": 0.22}
		"critical":
			return {"stability": 0.2, "plasticity": 0.4, "disinhibition": 0.75}
		"collapsed":
			return {"stability": 0.05, "plasticity": 0.15, "disinhibition": 1.0}
		_:
			pass
	var wellness := clampf(float(live.get("wellness", 60.0)) / 100.0, 0.0, 1.0)
	return {"stability": wellness * 0.8, "plasticity": 0.35 + 0.3 * (1.0 - wellness),
		"disinhibition": (1.0 - wellness) * 0.85}
