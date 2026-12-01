extends RefCounted
## 分形体素精神图谱：用色相 + 分形表达心理状态。
##
## 设计依据（参考图 R01–R06 + 用户确认）：
##  - R05 情绪族连续色域（不是离散标签）
##  - R03 拉康图式作为构图语法
##  - R01 三层特征节点与连线可读性
##  - R04 灰阶像素人像的轮廓破碎感
##  - R06 被观看/被遮蔽的层次
##  - **不是诊断，不是数值条**
##  - 用色相与分形表达，玩家自己读
##
## 核心设计：
##   每个角色是一团体素分形
##   色相 = 情绪族（连续色域，不是红黄蓝绿标签）
##   分形结构 = 心理状态的复杂度
##   破碎度 = 防御的强度
##   亮度 = 可见度（被遮蔽的程度）

## 情绪族连续色域（参考 R05）
## 不是「愤怒=红」这种离散映射，是连续过渡
const HUE_FAMILIES := [
	{"id": "cold_still", "label": "冷·静", "hue": 0.52, "sat": 0.18, "note": "灰蓝，低饱和，像水"},
	{"id": "cold_tense", "label": "冷·紧", "hue": 0.48, "sat": 0.32, "note": "青灰，收紧"},
	{"id": "warm_low", "label": "暖·低", "hue": 0.09, "sat": 0.22, "note": "土黄，沉"},
	{"id": "warm_open", "label": "暖·开", "hue": 0.11, "sat": 0.38, "note": "琥珀，开"},
	{"id": "neutral", "label": "中性", "hue": 0.33, "sat": 0.12, "note": "灰绿，不动"},
	{"id": "drained", "label": "耗尽", "hue": 0.08, "sat": 0.06, "note": "几乎无彩"},
	{"id": "sharp", "label": "锐", "hue": 0.95, "sat": 0.30, "note": "暗红，刺"},
	{"id": "deep", "label": "深", "hue": 0.72, "sat": 0.24, "note": "暗紫，沉底"},
]

## 从多个状态量算出一个色相（连续插值，不是分类）
## 返回 {h, s, v, family}
static func compute_hue(state: Dictionary) -> Dictionary:
	var tension := clampf(float(state.get("tension", 0.3)), 0.0, 1.0)
	var fatigue := clampf(float(state.get("fatigue", 30)) / 100.0, 0.0, 1.0)
	var trust := clampf(float(state.get("trust", 50)) / 100.0, 0.0, 1.0)
	var anger := clampf(float(state.get("anger", 20)) / 100.0, 0.0, 1.0)
	var warmth := clampf(float(state.get("solidarity", 50)) / 100.0, 0.0, 1.0)

	# 色相：加权平均，不是链式 lerp（链式会互相抵消）
	# 冷 = 0.55（蓝绿），暖 = 0.08（橙），锐 = 0.95（红），深 = 0.75（紫）
	var weights := {
		"cold": tension * 1.2,
		"warm": warmth * 0.9,
		"sharp": anger * 1.0,
		"neutral": maxf(0.1, 1.0 - tension - warmth - anger),
	}
	var hues := {"cold": 0.55, "warm": 0.08, "sharp": 0.95, "neutral": 0.33}
	var wsum := 0.0
	var hsum := 0.0
	for k in weights:
		wsum += float(weights[k])
		hsum += float(weights[k]) * float(hues[k])
	var h: float = hsum / maxf(0.001, wsum)
	h = fmod(h, 1.0)
	# 疲劳往耗尽（去饱和）
	var s := 0.20 + warmth * 0.18 + anger * 0.12 - fatigue * 0.14
	s = clampf(s, 0.04, 0.55)
	var v := 0.55 + trust * 0.25 - fatigue * 0.20
	v = clampf(v, 0.28, 0.92)
	return {
		"h": snappedf(h, 0.001),
		"s": snappedf(s, 0.001),
		"v": snappedf(v, 0.001),
		"hex": _hsv_to_hex(h, s, v),
		"family": _nearest_family(h, s),
	}

static func _nearest_family(h: float, s: float) -> String:
	var best := ""
	var best_d := 99.0
	for f in HUE_FAMILIES:
		var dh := absf(float(f.hue) - h)
		if dh > 0.5:
			dh = 1.0 - dh
		var ds := absf(float(f.sat) - s)
		var d := dh * 0.8 + ds * 0.2
		if d < best_d:
			best_d = d
			best = str(f.id)
	return best

static func _hsv_to_hex(h: float, s: float, v: float) -> String:
	var c := Color.from_hsv(h, s, v)
	return "#" + c.to_html(false)

## ─────────── 分形结构 ───────────

## 分形参数：由心理状态决定
## 不是「好看的分形」，是「可读的结构」
static func compute_fractal(state: Dictionary) -> Dictionary:
	var defense_intensity := clampf(float(state.get("defense_intensity", 0.0)), 0.0, 1.5)
	var complexity := clampf(float(state.get("complexity", 0.5)), 0.0, 1.0)
	var coherence := clampf(float(state.get("coherence", 0.7)), 0.0, 1.0)
	var openness := clampf(float(state.get("openness", 0.6)), 0.0, 1.0)
	return {
		# 分支数：心理越复杂，分支越多
		"branches": 2 + int(round(complexity * 6.0)),
		# 递归深度：越防御越深（层层包裹）
		"depth": 2 + int(round(defense_intensity * 4.0)),
		# 破碎度：防御越强越破碎
		"fragmentation": snappedf(clampf(defense_intensity * 0.7, 0.0, 1.0), 0.01),
		# 连贯度：越一致越连贯
		"coherence": snappedf(coherence, 0.01),
		# 开放度：越愿意被看见越大
		"openness": snappedf(openness, 0.01),
		# 遮蔽：防御越强遮得越多
		"occlusion": snappedf(clampf(defense_intensity * 0.6, 0.0, 0.9), 0.01),
	}

## ─────────── 三层节点（参考 R01）───────────

## 生成三层特征节点
## 层 1：可观察行为（外层，所有人可见）
## 层 2：关系与情境（中层，需要接触）
## 层 3：内在状态（内层，永不直接可见）
static func build_layers(person: Dictionary, state: Dictionary) -> Dictionary:
	var obs: Array = (person.get("psyche", {}) as Dictionary).get("observable", [])
	var defenses: Array = []
	var st: Dictionary = person.get("defense_state", {})
	var active: Dictionary = st.get("active", {})
	for did in active:
		defenses.append({"id": str(did), "intensity": float((active[did] as Dictionary).get("intensity", 0.0))})

	var layer1: Array = []
	for i in range(mini(5, obs.size())):
		layer1.append({"kind": "observable", "text": str(obs[i]), "visible": true})

	var layer2: Array = []
	for d in defenses:
		layer2.append({"kind": "defense", "id": str(d.id), "intensity": float(d.intensity), "visible": false})
	layer2.append({"kind": "relation", "text": "关系状态", "visible": false})

	var layer3: Array = []
	layer3.append({"kind": "internal", "text": "（永不直接可见）", "visible": false})

	return {
		"layer1_observable": layer1,
		"layer2_relational": layer2,
		"layer3_internal": layer3,
		"note": "只有第一层是别人能直接看到的。第二层要接触才知道。第三层永远看不到。",
	}

## ─────────── 完整图谱 ───────────

## 生成一个角色的完整精神图谱数据
static func build_graph(person: Dictionary, state: Dictionary) -> Dictionary:
	var hue: Dictionary = compute_hue(state)
	var fractal: Dictionary = compute_fractal(state)
	var layers: Dictionary = build_layers(person, state)
	return {
		"person_id": str(person.get("id", "")),
		"person_name": str(person.get("name", "")),
		"hue": hue,
		"fractal": fractal,
		"layers": layers,
		"drawn_at_tick": int(state.get("tick", 0)),
	}

## ─────────── 视觉描述（给渲染器用）───────────

## 生成一段可渲染的描述（不是文本说明，是给渲染器的参数）
static func visual_params(graph: Dictionary) -> Dictionary:
	var hue: Dictionary = graph.hue
	var fractal: Dictionary = graph.fractal
	return {
		"base_color": str(hue.hex),
		"hue": float(hue.h),
		"saturation": float(hue.s),
		"value": float(hue.v),
		"branch_count": int(fractal.branches),
		"recursion_depth": int(fractal.depth),
		"fragmentation": float(fractal.fragmentation),
		"coherence": float(fractal.coherence),
		"occlusion": float(fractal.occlusion),
		# 体素化参数
		"voxel_size": snappedf(0.04 + float(fractal.fragmentation) * 0.06, 0.001),
		"jitter": snappedf(float(fractal.fragmentation) * 0.8, 0.01),
	}

## 计算两人之间的色相关系（不是数值，是视觉关系）
static func pair_visual_relation(g1: Dictionary, g2: Dictionary) -> Dictionary:
	var h1 := float(g1.hue.h)
	var h2 := float(g2.hue.h)
	var dh := absf(h1 - h2)
	if dh > 0.5:
		dh = 1.0 - dh
	var kind := ""
	var note := ""
	if dh < 0.08:
		kind = "same_hue"
		note = "两个人在同一个色域里。不用解释就懂，但也可能一起沉。"
	elif dh < 0.2:
		kind = "near_hue"
		note = "颜色接近，能说上话。"
	elif dh < 0.4:
		kind = "distant_hue"
		note = "颜色差得远，要说清楚得多花力气。"
	else:
		kind = "opposed_hue"
		note = "几乎是对比色，放在一起会刺眼。"
	return {"kind": kind, "hue_delta": snappedf(dh, 0.001), "note": note}

## ─────────── 时间变化 ───────────

## 比较两个时刻的图谱，看变化
static func diff_graphs(before: Dictionary, after: Dictionary) -> Dictionary:
	var h1 := float(before.hue.h)
	var h2 := float(after.hue.h)
	var dh := h2 - h1
	if dh > 0.5:
		dh -= 1.0
	elif dh < -0.5:
		dh += 1.0
	return {
		"hue_shift": snappedf(dh, 0.001),
		"fragmentation_delta": snappedf(float(after.fractal.fragmentation) - float(before.fractal.fragmentation), 0.01),
		"occlusion_delta": snappedf(float(after.fractal.occlusion) - float(before.fractal.occlusion), 0.01),
		"branches_delta": int(after.fractal.branches) - int(before.fractal.branches),
		"note": _diff_note(dh, float(after.fractal.fragmentation) - float(before.fractal.fragmentation)),
	}

static func _diff_note(dh: float, d_frag: float) -> String:
	if absf(dh) < 0.03 and absf(d_frag) < 0.05:
		return "几乎没变。"
	if d_frag > 0.15:
		return "碎得更厉害了。"
	if d_frag < -0.15:
		return "松开了一些。"
	if dh > 0.05:
		return "颜色往暖那边走了。"
	if dh < -0.05:
		return "颜色往冷那边走了。"
	return "有变化，但不大。"