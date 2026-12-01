extends RefCounted
## 决策层 v2：满分 1 分的加权相对归一化制。
##
## 用户 2026-11-10 确认的三条设计决定：
##   N1  防御成为主导项（defence 权重最高，0.38）
##   N2  只输出「行为产生的后果」与报告，不向玩家展示权重或归因
##   归一化  所有因素先归一到 [0,1]，加权求和，满分 1.0；不再有乘数叠层
##
## 与生存管线对齐（survival_layer.gd）：
##   决策不直接改 dead，只改 wellness；wellness≤45→sick，≤0→dead 由 survival_layer 统一判定。
##
## 架构（用户要求）：每个 NPC 独立计算、独立反馈，不共享可变状态。
##   score() 是纯函数：同样的输入永远得到同样的输出，可以安全地在独立线程里跑。

const WEIGHTS_PATH := "res://data/psyche/decision_weights_v2.json"
const DEF_PATH := "res://data/psyche/defenses.json"
const COND_PATH := "res://data/psyche/conditions.json"

const CANDIDATES := ["assigned", "rest", "aid", "claim", "refuse"]

var cfg: Dictionary = {}
var defences: Dictionary = {}
var conditions: Dictionary = {}
var loaded := false


func setup() -> void:
	var w = JSON.parse_string(FileAccess.get_file_as_string(WEIGHTS_PATH))
	if w is Dictionary:
		cfg = w
	var d = JSON.parse_string(FileAccess.get_file_as_string(DEF_PATH))
	if d is Dictionary:
		for item in d.get("defenses", []):
			defences[str(item.get("id", ""))] = item
	var c = JSON.parse_string(FileAccess.get_file_as_string(COND_PATH))
	if c is Dictionary:
		for item in c.get("conditions", []):
			conditions[str(item.get("id", ""))] = item
	loaded = not cfg.is_empty() and not defences.is_empty()


## ─────────── 合法性（能不能做）───────────

func legal_candidates(p: Dictionary, assignment: Dictionary, board: Dictionary) -> Dictionary:
	var task := str(assignment.get("task", "rest"))
	var approach := str(assignment.get("approach", "offer"))
	var records := str(board.get("records", ""))
	var out := {}
	for c in CANDIDATES:
		out[c] = {"legal": true, "blocked_by": ""}

	if bool(p.get("dead", false)):
		for c in CANDIDATES:
			out[c] = {"legal": false, "blocked_by": "已死亡"}
		return out

	if str(board.get("isolate", "")) == str(p.get("id", "")):
		for c in ["assigned", "rest", "aid", "claim"]:
			out[c] = {"legal": false, "blocked_by": "隔离期内只能留下申诉"}

	var fear := str(p.get("fear", ""))
	if task == "archive" and fear in ["privacy", "exposure"] \
			and records in ["audit", "publish"] and approach != "negotiate":
		out["assigned"] = {"legal": false,
			"blocked_by": "记录处理越过授权边界，本段不可执行"}

	var ar: Dictionary = cfg.get("aid_rarity", {})
	# 互助门槛（Q2）：稀有，但不能「永远不可达」。
	# 原设计只查 unmet>=2，但开局所有人 unmet=0，导致互助在这套数据里永不发生。
	# 现在改为三个通道任一成立即可：
	#   (a) 本人有未被满足的需求 >= min_unmet
	#   (b) 场上有人的需求未被满足（board.unserved 或 board.others_unmet）
	#   (c) 本人已长期透支（fatigue > allow_when_self_fatigue_over）
	var other_unmet := int(board.get("unserved", 0)) > 0 \
		or int(board.get("others_unmet", 0)) >= int(ar.get("allow_when_others_unmet", 1))
	var self_depleted := int(p.get("fatigue", 0)) > int(ar.get("allow_when_self_fatigue_over", 70))
	var has_gap := int(p.get("unmet", 0)) >= int(ar.get("min_unmet", 2)) or other_unmet or self_depleted
	if not has_gap:
		out["aid"] = {"legal": false, "blocked_by": "本段没有需要照料的缺口"}
	elif float(p.get("solidarity", 0)) < float(ar.get("min_solidarity", 55)):
		out["aid"] = {"legal": false, "blocked_by": "互助倾向不足以主动承担额外负担"}

	return out


## ─────────── 归一化工具 ───────────

## 相对归一化：组内最优=1，最差=0。全等或空组时返回 0.5。
static func normalise(values: Dictionary) -> Dictionary:
	if values.is_empty():
		return {}
	var lo := 1e18
	var hi := -1e18
	for v in values.values():
		lo = minf(lo, float(v))
		hi = maxf(hi, float(v))
	var out := {}
	if is_equal_approx(hi, lo):
		for k in values:
			out[k] = 0.5
		return out
	for k in values:
		out[k] = clampf((float(values[k]) - lo) / (hi - lo), 0.0, 1.0)
	return out


## ─────────── 意愿层（满分 1 分）───────────

## 返回 {scores: {candidate: 0..1}, parts: {factor: {candidate: raw}}, trace: [...]}
## 纯函数：不读 state、不写 p，可安全并行。
func score(p: Dictionary, assignment: Dictionary, board: Dictionary,
		   legal: Dictionary, defence_state: Dictionary = {}) -> Dictionary:
	var weights: Dictionary = cfg.get("scoring", {}).get("weights", {})
	var live: Array = []
	for c in CANDIDATES:
		if bool((legal.get(c, {}) as Dictionary).get("legal", true)):
			live.append(c)
	if live.is_empty():
		return {"scores": {}, "parts": {}, "trace": [], "live": []}

	var task := str(assignment.get("task", "rest"))
	var approach := str(assignment.get("approach", "offer"))
	var records := str(board.get("records", ""))
	var fatigue := float(p.get("fatigue", 0))
	var unmet := float(p.get("unmet", 0))
	var trust := float(p.get("trust", 0))
	var anger := float(p.get("anger", 0))
	var solidarity := float(p.get("solidarity", 0))
	var self_interest := float(p.get("self_interest", 0))
	var fear := str(p.get("fear", ""))
	var psyche: Dictionary = p.get("psyche", {})
	var did := str(psyche.get("defense_id", ""))
	var cid := str(psyche.get("condition_id", ""))

	# ── 1. 各因素的原始值（每项都是 [0,1]）──
	var parts := {}

	# defence：主导项。防御是否激活决定它有多强：激活=全额，未激活=0.35
	var active_ids: Array = (defence_state.get("active", {}) as Dictionary).keys()
	var d_scale := 1.0 if (not active_ids.is_empty() and did in active_ids) else 0.35
	var dbias: Dictionary = cfg.get("defence_bias", {}).get(did, {})
	var p_def := {}
	for c in live:
		p_def[c] = clampf(0.5 + float(dbias.get(c, 0.0)) * 0.5 * d_scale, 0.0, 1.0)
	parts["defence"] = p_def

	# condition：疾病偏置
	var cbias: Dictionary = cfg.get("condition_bias", {}).get(cid, {})
	var p_cond := {}
	for c in live:
		p_cond[c] = clampf(0.5 + float(cbias.get(c, 0.0)) * 0.5, 0.0, 1.0)
	parts["condition"] = p_cond

	# need：生理需求（直接是 [0,1]）
	var p_need := {}
	for c in live:
		match c:
			"rest": p_need[c] = clampf(fatigue / 100.0, 0.0, 1.0)
			"claim": p_need[c] = clampf((1.0 - fatigue / 100.0) * minf(unmet / 4.0, 1.0), 0.0, 1.0)
			"assigned": p_need[c] = clampf(1.0 - fatigue / 100.0, 0.0, 1.0)
			"aid": p_need[c] = clampf(solidarity / 100.0, 0.0, 1.0)
			"refuse": p_need[c] = clampf(anger / 100.0, 0.0, 1.0)
	parts["need"] = p_need

	# boundary：边界触碰。只做「惩罚」，不做「奖励」——
	# 边界没被触碰时不应该给「上班」加分，那会让 assigned 凭空多出一个 1.0 的因素。
	# 未触碰时所有候选一律 0.5（中性）；触碰时只压低被侵犯的候选。
	var touch := 0.0
	if task == "archive" and fear in ["privacy", "exposure"] and approach != "negotiate":
		touch = 1.0 if records in ["audit", "publish"] else 0.6
	var p_bnd := {}
	for c in live:
		if touch > 0.0:
			match c:
				"assigned": p_bnd[c] = clampf(1.0 - touch, 0.0, 1.0)
				"refuse": p_bnd[c] = clampf(touch, 0.0, 1.0)
				_: p_bnd[c] = 0.5
		else:
			p_bnd[c] = 0.5
	parts["boundary"] = p_bnd

	# relation：关系倾向。只对「关系类」候选有意义；对 assigned 不给额外优势。
	var p_rel := {}
	for c in live:
		match c:
			"aid": p_rel[c] = clampf(solidarity / 100.0, 0.0, 1.0)
			"claim": p_rel[c] = clampf(self_interest / 100.0, 0.0, 1.0)
			"refuse": p_rel[c] = clampf(1.0 - trust / 100.0, 0.0, 1.0)
			_: p_rel[c] = 0.5
	parts["relation"] = p_rel

	# institution：制度压力。只惩罚「上班」与「拒绝」，不给任何人奖励。
	var p_inst := {}
	var refuse_press: float = {"force": 1.0, "order": 0.7, "negotiate": 0.2, "offer": 0.1}.get(approach, 0.1)
	var work_room: float = {"force": 0.1, "order": 0.3, "negotiate": 0.8, "offer": 0.9}.get(approach, 0.9)
	for c in live:
		match c:
			"refuse": p_inst[c] = refuse_press
			"assigned": p_inst[c] = work_room
			_: p_inst[c] = 0.5
	parts["institution"] = p_inst

	# ── 2. 加权求和（权重和为 1，所以结果天然 ∈ [0,1]）──
	var total_weight := 0.0
	for f in parts:
		total_weight += float(weights.get(f, 0.0))
	var scores := {}
	for c in live:
		scores[c] = 0.0
	for f in parts:
		var w := float(weights.get(f, 0.0))
		if w <= 0.0:
			continue
		for c in live:
			scores[c] += w * float(parts[f][c])
	# 归一化权重（防止配置写错导致总和≠1）
	if total_weight > 0.0 and not is_equal_approx(total_weight, 1.0):
		for c in live:
			scores[c] = scores[c] / total_weight

	# ── 3. 可审计 trace（只进日志，不进玩家界面；N2）──
	var trace: Array = []
	for f in parts:
		trace.append({"factor": f, "weight": float(weights.get(f, 0.0)),
					  "values": parts[f]})

	return {"scores": scores, "parts": parts, "trace": trace, "live": live,
			"defence_id": did, "condition_id": cid, "defence_active": d_scale >= 1.0}


## ─────────── 反馈组装（N2：只给后果与报告）───────────

## 把一个候选动作翻译成「行为后果」文本。玩家看到的是这个，不是权重。
func consequence_text(candidate: String, p: Dictionary) -> String:
	match candidate:
		"assigned":
			return "%s 按安排去了岗位；工时被记下，体力继续下降。" % str(p.get("name", ""))
		"rest":
			return "%s 没有完成安排，回到了休息区；本段工时为零，但身体得到缓和。" % str(p.get("name", ""))
		"aid":
			return "%s 把本段用来照料别人；自己的工时是零，体力与健康都付出了代价。" % str(p.get("name", ""))
		"claim":
			return "%s 绕过了配给流程，先行取用了资源；领取顺序因此改变。" % str(p.get("name", ""))
		"refuse":
			return "%s 当场拒绝了这项安排，并留下了一份书面异议。" % str(p.get("name", ""))
	return "%s 没有做出可记录的行动。" % str(p.get("name", ""))


## 对外的完整结果（UI / 报告用）。**不包含权重、不包含防御名**。
func public_result(p: Dictionary, chosen: String, scores: Dictionary, legal: Dictionary) -> Dictionary:
	var blocked: Array = []
	for c in legal:
		if not bool((legal[c] as Dictionary).get("legal", true)):
			blocked.append({"action": c, "reason": str((legal[c] as Dictionary).get("blocked_by", ""))})
	return {
		"resident": str(p.get("name", "")),
		"chosen": chosen,
		"consequence": consequence_text(chosen, p),
		"blocked": blocked,
		"confidence": snappedf(float(scores.get(chosen, 0.0)), 0.001) if scores.has(chosen) else 0.0,
	}


## 援助的实际代价（Q2：稀有但高代价）
func aid_cost() -> Dictionary:
	return cfg.get("aid_rarity", {})


## 生存对齐：把决策换算成 wellness 变化（由 survival_layer 统一结算 sick/dead）
## 配置约定：正值 = 恢复，负值 = 消耗。直接返回，不再取反。
func wellness_delta(candidate: String) -> int:
	var table: Dictionary = cfg.get("survival_alignment", {}).get("decision_wellness_cost", {})
	return int(table.get(candidate, 0))
