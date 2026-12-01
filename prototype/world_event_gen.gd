extends RefCounted
## 世界事件：阈值闸门 + 每段最多 1 条 + 模型只写"发生了什么"这一句。
##
## 用户的三个决定（已确认）：
##   ① 频率：混合——每段上限 1 条，平静段可以是 0 条，由阈值闸门决定开不开
##   ② 粒度：模型只生成一句"发生了什么"；涉事人、地点、严重度由代码从模块状态取
##   ③ 台词池不扩，力气放在生成质量
##
## 为什么不让模型挑人：0.5B 会编出名册里没有的名字。凡是要落到状态里的字段
## （谁、在哪、多严重）都由本模块从 state 取，模型只负责把它写成一句人话。
## 模型失败或不守约束时退回确定性模板，绝不产出空事件。

## 闸门事实：id / 触发条件 / 权重（权重用于选出"这几件里最该发生的一件"）
const GP = preload("res://gen_params.gd")
const LOCALE = preload("res://locale_service.gd")
static var _locale = null
static func _t(key:String,fallback:String="") -> String:
	if _locale == null:
		_locale = LOCALE.new()
	return _locale.lookup(key,fallback)
const FACTS := [
	{"id": "water", "label": "断水", "weight": 0.90},
	{"id": "food", "label": "断粮", "weight": 0.85},
	{"id": "reliability", "label": "设备停摆", "weight": 0.80},
	{"id": "pollution", "label": "污染扩散", "weight": 0.75},
	{"id": "crowd", "label": "拥挤", "weight": 0.70},
	{"id": "order", "label": "秩序松动", "weight": 0.65},
	{"id": "scrutiny", "label": "监察加压", "weight": 0.60},
	{"id": "conflict", "label": "冲突", "weight": 0.55},
]

## 事实 → 中文标签（事件卡上显示用）
const FACT_LABEL := {
	"water": "饮水将尽", "food": "配给告急", "reliability": "水泵停转",
	"pollution": "通风迟滞", "crowd": "空间拥挤", "order": "通道滞留",
	"scrutiny": "记录复核", "conflict": "言语冲突",
}


## 读真实状态，返回本次闸门结论。
## 返回 {open, facts:[id...], top, severity, why}
static func gate(state: Dictionary, emergence_severity: float = 0.0, narrator: Dictionary = {}) -> Dictionary:
	var stock: Dictionary = state.get("stock", {})
	var tripped: Array = []
	if int(stock.get("water", 99)) <= 2:
		tripped.append("water")
	if int(stock.get("food", 99)) <= 2:
		tripped.append("food")
	if int(state.get("reliability", 100)) <= 30:
		tripped.append("reliability")
	if int(state.get("pollution", 0)) >= 55:
		tripped.append("pollution")
	if int(state.get("order", 100)) <= 30:
		tripped.append("order")
	if int(state.get("scrutiny", 0)) >= 60:
		tripped.append("scrutiny")
	if crowd_of(state) >= 3:
		tripped.append("crowd")
	if emergence_severity >= 0.6:
		tripped.append("conflict")
	var top := ""
	var best := -1.0
	for f in FACTS:
		if not tripped.has(str(f["id"])):
			continue
		var candidate_weight := narrator_weight(str(f["id"]), float(f["weight"]), narrator)
		if candidate_weight > best:
			best = candidate_weight
			top = str(f["id"])
	return {"open": not tripped.is_empty(), "facts": tripped, "top": top,
		"severity": snappedf(clampf(best, 0.0, 1.0), 0.01),
		"base_severity": snappedf(clampf(best, 0.0, 1.0), 0.01),
		"narrator": narrator.duplicate(true)}

## 讲解员只改变同一批合法事实的排序，不改变阈值命中。
static func narrator_weight(fact: String, base: float, narrator: Dictionary) -> float:
	if narrator.is_empty():
		return base
	var weights: Dictionary = narrator.get("weights", narrator.get("params", {}))
	var key := ""
	match fact:
		"water", "food": key = "shortage"
		"reliability", "pollution": key = "institution"
		"crowd", "conflict": key = "conflict"
		"order", "scrutiny": key = "institution"
		_: key = "care"
	var pressure := float(weights.get(key, weights.get(key + "_pressure", 0.5)))
	return clampf(base * (0.72 + pressure * 0.56), 0.0, 1.0)


## 拥挤度：只数真正分了区的人，默认区 0 不算"挤"（那是未知，不是挤）
static func crowd_of(state: Dictionary) -> int:
	var counts: Dictionary = {}
	for p in state.get("residents", []):
		var d: Dictionary = p
		if bool(d.get("dead", false)):
			continue
		var z := int(d.get("last_zone", 0))
		counts[z] = int(counts.get(z, 0)) + 1
	var maxv := 0
	var zones := 0
	for k in counts:
		if int(counts[k]) > 0:
			zones += 1
		maxv = maxi(maxv, int(counts[k]))
	if zones < 2:
		return 0
	return maxv


## 选涉事人：优先与这件事直接相关的人（岗位/病情/情绪），否则取最疲劳的一个。
static func pick_people(state: Dictionary, fact: String) -> Dictionary:
	var alive: Array = []
	for p in state.get("residents", []):
		var d: Dictionary = p
		if not bool(d.get("dead", false)):
			alive.append(d)
	if alive.size() < 2:
		return {}
	var want_task: String = str({
		"water": "water", "reliability": "maintenance",
		"pollution": "maintenance", "food": "ration",
	}.get(fact, ""))
	var a: Dictionary = {}
	if want_task != "":
		var board: Dictionary = state.get("last_board", {})
		var assigns: Dictionary = board.get("assignments", {})
		for d in alive:
			var row: Dictionary = assigns.get(str(d.get("id", "")), {})
			if str(row.get("task", "")) == want_task:
				a = d
				break
	if a.is_empty():
		# 没有对应岗位就取最疲劳的：事件落在最撑不住的人身上
		var worst := -1
		for d in alive:
			var f := int((d as Dictionary).get("fatigue", 0))
			if f > worst:
				worst = f
				a = d
	var b: Dictionary = {}
	# 关系分默认给 1000（"没有记录"），best 必须比它大，否则永远不会选中任何人
	var best := 10000
	for d in alive:
		if str(d.get("id", "")) == str(a.get("id", "")):
			continue
		# 同行者：取"关系最近"的一个，冲突才有来由
		var rel := 1000
		var rels: Dictionary = state.get("relationships", {})
		if rels.has(str(a.get("id", ""))):
			var row2: Dictionary = rels[str(a.get("id", ""))]
			if row2.has(str(d.get("id", ""))):
				rel = int(row2[str(d.get("id", ""))])
		if rel < best:
			best = rel
			b = d
	if b.is_empty():
		return {}
	return {"a": str(a.get("id", "")), "b": str(b.get("id", "")),
		"a_name": str(a.get("name", "")), "b_name": str(b.get("name", "")),
		"a_zone": int(a.get("last_zone", 0))}


## 确定性模板：模型不可用或没通过校验时用。读起来必须像"发生了什么"，不是数据播报。
static func template_line(fact: String, who: String, other: String, place: String) -> String:
	match fact:
		"water":
			return "%s在%s接水。桶里响了一声，之后只剩滴答。" % [who, place]
		"food":
			return "%s在%s打开配给箱。纸条还在，里面空了。" % [who, place]
		"reliability":
			return "%s守着%s的水泵。指针停在原处。" % [who, place]
		"pollution":
			return "%s在%s把门留了一线。气味还是过不去。" % [who, place]
		"crowd":
			return "%s和%s留在%s。两个人都等对方先走。" % [who, other, place]
		"order":
			return "人群停在%s。%s从中间穿过去，又退了回来。" % [place, who]
		"scrutiny":
			return "核查的人来过两次。第二次，%s没有再解释。" % who
		"conflict":
			return "%s和%s在%s各说了一遍。旁人没有接话。" % [who, other, place]
	return "%s在%s待了很久。记录没有写下原因。" % [who, place]


## 每类事实的"这件事该有的词"。用来判断模型那句话有没有落在题上。
const KEYWORDS := {
	"water": ["水", "桶", "接", "喝"],
	"food": ["配给", "粮", "餐", "箱", "饭"],
	"reliability": ["泵", "设备", "停", "压力", "修"],
	"pollution": ["味", "污染", "气", "通风", "脏"],
	"crowd": ["挤", "同", "空间", "让"],
	"order": ["堵", "吵", "秩序", "拦"],
	"scrutiny": ["核", "记录", "问", "查", "签字"],
	"conflict": ["吵", "争", "推", "拦", "动"],
}


## 备选句：同一件事的另两种写法。让「择句」有得选，而不是每次都同一句。
const ALT := {
	"water": ["桶底只剩一层水，{who}把桶倒过来，又放回地上。", "{place}的水龙头空转几下，没人再去拧。"],
	"food": ["{who}掀开箱盖看了一眼，又合上。", "配给单还压在箱盖上，{who}没有签名。"],
	"reliability": ["{place}的泵停了，{who}拿扳手敲了两下。", "{who}守在{place}，等指针动起来。"],
	"pollution": ["{place}的通风扇卡住了，{who}把窗推开一条缝。", "{who}在{place}待了一会儿就出来，说气味不对。"],
	"crowd": ["{who}和{other}站在同一张床边，谁都没坐下。", "{place}只剩一块空地，{who}让给了{other}。"],
	"order": ["两拨人在{place}各站一边，{who}来回走了两趟。", "{who}喊了一声。没人应，他就不喊了。"],
	"scrutiny": ["{who}被叫去核记录，回来时没有说话。", "记录本被人翻过，{who}发现少了一页。"],
	"conflict": ["{who}和{other}在{place}顶上了一句，有人把两人拉开。", "{place}传来摔东西的声音，{who}没有出来。"],
}


## 同一件事的 3 种写法（第 1 条是主模板）
static func template_variants(fact: String, who: String, other: String, place: String) -> Array:
	var out: Array = [template_line(fact, who, other, place)]
	for t in (ALT.get(fact, []) as Array):
		var line := str(t)
		line = line.replace("{who}", who).replace("{other}", other).replace("{place}", place)
		out.append(line)
	return out


## 用候选打分器择句。打分器只排序不生成，正好适合"从三种写法里选最贴合的一种"。
## 失败返回 ""，由调用方退回确定性选择。
static func pick_by_score(client, variants: Array, fact: String, who: String,
		place: String) -> String:
	if client == null or variants.is_empty():
		return ""
	if not client.has_method("score_candidates") or str(client.status()) != "local-onnx":
		return ""
	var ctx := {"fact": fact, "who": who, "place": place,
		"label": fact_label(fact)}
	var prompt := "事件：%s；地点：%s；人：%s。" % [fact_label(fact), place, who]
	var res: Dictionary = client.score_candidates(variants, prompt, ctx, 0)
	if not bool(res.get("ok", false)):
		return ""
	var logs: Array = res.get("logits", [])
	if logs.size() != variants.size():
		return ""
	var best := 0
	var bv := -1e9
	for i in range(logs.size()):
		var v := float(logs[i])
		if v > bv:
			bv = v
			best = i
	return str(variants[best])
## 0.5B 常见的两种坏输出：① 复读同一段话 ② 跑题到跟这件事无关的领域。
static func validate(text: String, who: String = "", place: String = "",
		fact: String = "") -> Dictionary:
	var t := text.strip_edges()
	t = t.replace("\n", " ").replace("\r", " ")
	for q in ["「", "」", "“", "”", "\"", "'"]:
		t = t.replace(q, "")
	t = t.strip_edges()
	if t.length() < 6:
		return {"ok": false, "reason": "太短", "text": t}
	if t.length() > 40:
		return {"ok": false, "reason": "太长", "text": t}
	for ch in t:
		if (ch >= "0" and ch <= "9") or (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z"):
			return {"ok": false, "reason": "含数字或字母", "text": t}
	if t.find("我") >= 0:
		return {"ok": false, "reason": "用了第一人称", "text": t}
	if t.find("作为") >= 0 or t.find("总之") >= 0:
		return {"ok": false, "reason": "像在解释", "text": t}
	# 复述输入：0.5B 常把「事实：…」原样吐回来，那不是句子
	if t.begins_with("事实") or t.find("：") >= 0 or t.find("；") >= 0:
		return {"ok": false, "reason": "复述了输入", "text": t}
	if _repeats(t):
		return {"ok": false, "reason": "复读", "text": t}
	# 必须落到这件事上：句子里要出现涉事人、地点，或这类事该有的词。
	# 只要求"人"太严——"配给箱空了"本身已经是合格的一句。
	if who != "" or place != "" or fact != "":
		var hit := (who != "" and t.find(who) >= 0) or (place != "" and t.find(place) >= 0)
		if not hit and fact != "":
			for kw in (KEYWORDS.get(fact, []) as Array):
				if t.find(str(kw)) >= 0:
					hit = true
					break
		if not hit:
			return {"ok": false, "reason": "没落到这件事上", "text": t}
	return {"ok": true, "reason": "", "text": t}


## 复读检测：任意 2–6 字片段出现 3 次以上就判为复读
static func _repeats(t: String) -> bool:
	if t.length() < 8:
		return false
	for n in [2, 3, 4, 5, 6]:
		var counts: Dictionary = {}
		var i := 0
		while i + n <= t.length():
			var frag := t.substr(i, n)
			counts[frag] = int(counts.get(frag, 0)) + 1
			if int(counts[frag]) >= 3:
				return true
			i += 1
	return false


## 生成"发生了什么"这一句。client 为 null 或失败 → 模板。
## 返回 {text, source, is_model, rejected}
static func compose(fact: String, who: String, other: String, place: String,
		client = null, narrator: Dictionary = {}) -> Dictionary:
	var fallback := template_line(fact, who, other, place)
	var variants: Array = template_variants(fact, who, other, place)
	if client == null:
		return {"text": fallback, "source": "模板（未接入模型）", "is_model": false,
			"rejected": "", "picked": 0}
	var rejected := ""
	# ① 让对话模型真的写一句
	if client.has_method("generate") and ((client.has_method("can_generate") and client.can_generate()) or str(client.status()) == "local-chat"):
		var style := str(narrator.get("style", "先说事实，再说代价；少替玩家下结论。"))
		var prompt := "你是封闭设施的值班记录员。用一句不超过二十字的中文写出发生了什么。只输出句子本身。\n"
		prompt += "语气要求：%s\n" % style
		prompt += "例：输入「水；净水间；李长治」，答「净水间的桶空了，李长治还站在那里等」。\n"
		prompt += "不要复述输入，不要解释。"
		var user := "事实：%s；地点：%s；人：%s。" % [
			fact_label(fact), place, who]
		var res: Dictionary = {}
		if client.has_method("generate_params"):
			res = client.generate_params(prompt, user, GP.payload("event"))
		else:
			res = client.generate(prompt, user, 48, 0.4)
		if bool(res.get("ok", false)):
			var chk: Dictionary = validate(str(res.get("text", "")), who, place, fact)
			if bool(chk.get("ok", false)):
				return {"text": str(chk["text"]), "source": "本地对话模型",
					"is_model": true, "rejected": "", "picked": -1}
			rejected = str(chk.get("reason", ""))
		else:
			rejected = str(res.get("reason", "模型无输出"))
	# ② 模型那句不合格：让打分器在几种写法里挑最贴合的一种
	var picked := pick_by_score(client, variants, fact, who, place)
	if picked != "":
		var src := "打分器择句"
		if rejected != "":
			src = "打分器择句（模型那句被拦下：%s）" % rejected
		return {"text": picked, "source": src, "is_model": true,
			"rejected": rejected, "picked": variants.find(picked)}
	# ③ 都没有：确定性选择（换着来，别每次同一句）
	var idx := absi((fact + who + place).hash()) % variants.size()
	return {"text": str(variants[idx]),
		"source": "模板兜底：%s" % (rejected if rejected != "" else "无可用模型"),
		"is_model": false, "rejected": rejected, "picked": idx}


## 组装一个能被现有事件系统接住的事件字典（字段与 emergence 一致）
static func make_event(state: Dictionary, fact: String, people: Dictionary,
		text: String, source: String, report_turn: int, narrator: Dictionary = {}) -> Dictionary:
	var place := zone_label(int(people.get("a_zone", 0)))
	var id := "world_%d_%d" % [report_turn, absi((fact + str(people.get("a", ""))).hash()) % 1000]
	return {
		"id": id,
		"template": "world_" + fact,
		"a": str(people.get("a", "")),
		"b": str(people.get("b", "")),
		"label": fact_label(fact),
		"text": text,
		"situation": text,
		"cause": "%s越过了阈值；涉事人和地点来自本段真实状态。" % fact_label(fact),
		"decision_hint": "选择一个应对后，结果会写回关系、秩序或下一段风险；不处理也会留下代价。",
		"narrator_id": str(narrator.get("id", "")),
		"severity": 0.55 if fact in ["crowd", "conflict"] else 0.62,
		"tension": 0.55,
		"dominant": fact,
		"age": 0,
		"state": "pending",
		"report_turn": report_turn,
		"zone": int(people.get("a_zone", 0)),
		"source": "世界事件 · %s" % source,
		"basis": "设施状态越过阈值，涉事人与地点由模块状态确定",
		"limit": "这句话只负责表达现场；事实、人物、地点和后果以规则记录与原始回执为准。",
	}


## 分区中文名（与界面一致：0 休息 / 1 配给 / 2 净水维护 / 3 档案 / 4 隔离 / 5 公共）
static func zone_label(z: int) -> String:
	var key_map: Dictionary = {0:"rest",1:"ration",2:"water",3:"archive",4:"isolation",5:"common"}
	var id:=str(key_map.get(z,"common"))
	return _t("ui.zone."+id,{"rest":"休息区","ration":"配给工作台","water":"净水与维护间","archive":"档案室","isolation":"隔离室","common":"公共区"}.get(z,"室内"))

static func fact_label(fact:String) -> String:
	return _t("ui.event.fact."+fact,str(FACT_LABEL.get(fact,fact)))
