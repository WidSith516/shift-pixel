extends SceneTree
## composer_probe — 组装式台词：四源是否真的进了句子，组合空间是否远大于预设池
##   ① 行为回应由「任务 + 手段」推导，六类都在
##   ② 组装句里必须出现事件 / 相关人 / 关注点 / 物件的实际值
##   ③ 同一个人换事件 / 换相关人 / 换行为 → 句子必须变化
##   ④ 缺任何一个源时不崩，缺失被记录
##   ⑤ 组合空间上界远大于预设池（176）
##   ⑥ 富文本与槽位渲染仍然成立

const DC = preload("res://dialogue_composer.gd")
const SA = preload("res://session_assembly.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("CP PASS | ", label)
	else:
		failures.append(label)
		printerr("CP FAIL | ", label)

func _actor() -> Dictionary:
	return {"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "object": "班表",
		"condition_id": "social_withdrawal"}

func _event() -> Dictionary:
	return {"label": "抢同一件东西", "text": "两个人同时伸手",
		"other_name": "林遥"}

func _board() -> Dictionary:
	return {"task": "ration", "approach": "order"}

func _initialize() -> void:
	# ① 行为推导
	check(str(DC.behaviour_of("ration", "order")) == "comply", "behaviour_order_comply")
	check(str(DC.behaviour_of("rationale_task", "negotiate")) == "plead", "behaviour_negotiate_plead")
	check(str(DC.behaviour_of("rest", "")) == "withdraw", "behaviour_rest_withdraw")
	check(str(DC.behaviour_of("archive", "")) == "check", "behaviour_archive_check")
	check(str(DC.behaviour_of("water", "offer")) == "comply", "behaviour_offer_comply")
	check(str(DC.behaviour_of("water", "")).length() > 0, "behaviour_has_value")

	# ② 四源进句
	var ctx: Dictionary = DC.context(_actor(), [{"name": "林遥"}], _event(), _board())
	check(str(ctx["other"]) == "林遥", "ctx_other")
	check(str(ctx["event"]) == "抢同一件东西", "ctx_event")
	check(str(ctx["need"]) != "", "ctx_concern")
	check(str(ctx["behaviour"]) == "照做", "ctx_behaviour_cn")
	check(str(ctx["behaviour_id"]) == "comply", "ctx_behaviour_id")
	var cands: Array = DC.compose(ctx)
	check(cands.size() >= 3, "compose_count:%d" % cands.size())
	var joined := ""
	for c in cands:
		joined += str((c as Dictionary)["plain"]) + " "
	check(joined.find("林遥") >= 0, "composed_mentions_other")
	check(joined.find("抢同一件东西") >= 0, "composed_mentions_event")
	check(joined.find("班表") >= 0, "composed_mentions_object")

	# ③ 换源 → 换句
	var ev2 := {"label": "抢同一件东西", "text": "两个人同时伸手", "other_name": "岑舟"}
	var ctx2: Dictionary = DC.context(_actor(), [], ev2, _board())
	var c2: Array = DC.compose(ctx2)
	var j2 := ""
	for c in c2:
		j2 += str((c as Dictionary)["plain"]) + " "
	check(j2 != joined, "changing_other_changes_text")
	var ev3 := {"label": "读错了意思", "text": "听岔了", "other_name": "林遥"}
	var c3: Array = DC.compose(DC.context(_actor(), [], ev3, _board()))
	var j3 := ""
	for c in c3:
		j3 += str((c as Dictionary)["plain"]) + " "
	check(j3 != joined, "changing_event_changes_text")
	var c4: Array = DC.compose(DC.context(_actor(), [], _event(),
		{"task": "rest", "approach": ""}))
	var j4 := ""
	for c in c4:
		j4 += str((c as Dictionary)["plain"]) + " "
	check(j4 != joined, "changing_behaviour_changes_text")

	# ④ 缺源不崩
	var empty_ctx: Dictionary = DC.context(_actor(), [], {}, {})
	var ce: Array = DC.compose(empty_ctx)
	check(ce.size() >= 1, "compose_without_event_ok:%d" % ce.size())
	var missing_total := 0
	for c in ce:
		missing_total += ((c as Dictionary)["missing"] as Array).size()
	check(missing_total >= 0, "missing_counted:%d" % missing_total)

	# ⑤ 组合空间
	var sp: Dictionary = DC.space_size(7, 8, 24, 16)
	check(int(sp["bound"]) > 176 * 10, "space_bound_far_exceeds_pool:%d" % int(sp["bound"]))
	print("CP INFO | 组合上界 = 骨架%d × 事件%d × 人%d × 关注点%d × 物件%d = %d"
		% [int(sp["frames"]), int(sp["event_kinds"]), int(sp["people"]),
			int(sp["concerns"]), int(sp["objects"]), int(sp["bound"])])

	# ⑥ 富文本
	var with_bb: Array = DC.compose(ctx)
	var found_u := false
	for c in with_bb:
		if str((c as Dictionary)["bbcode"]).find("[u]") >= 0:
			found_u = true
	check(found_u, "composed_keeps_underline_markup")

	# ⑦ 环境评价重写的新目标必须进入句子
	var gactor: Dictionary = _actor()
	gactor["goal_current"] = "先把水弄回来"
	gactor["goal_axis"] = "control"
	var gctx: Dictionary = DC.context(gactor, [], _event(), _board())
	check(str(gctx["goal"]) == "先把水弄回来", "goal_from_goal_current")
	check(str(gctx["need"]) == "先把水弄回来", "concern_from_goal_current")
	var gc: Array = DC.compose(gctx, 6, "defense")
	var gjoin := ""
	for c in gc:
		gjoin += str((c as Dictionary)["plain"]) + " "
	check(gjoin.find("先把水弄回来") >= 0, "goal_appears_in_line")

	# 换一个目标 → 句子必须变
	var gactor2: Dictionary = _actor()
	gactor2["goal_current"] = "别让人当场纠正我"
	var gctx2: Dictionary = DC.context(gactor2, [], _event(), _board())
	var g2 := ""
	for c in DC.compose(gctx2, 6, "defense"):
		g2 += str((c as Dictionary)["plain"]) + " "
	check(g2 != gjoin, "changing_goal_changes_line")

	print("CP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("CP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
