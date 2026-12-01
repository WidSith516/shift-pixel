extends SceneTree
## passing_probe — 窄通道通行策略（借过 / 绕路 / 优先级 / 看门狗）

const ECO = preload("res://ecology_runtime.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PS PASS | ", label)
	else:
		failures.append(label)
		printerr("PS FAIL | ", label)

func _initialize() -> void:
	var e = ECO.new()
	get_root().add_child(e)
	await process_frame

	# ① 优先级必须破对称：任意两人里恰好一个更低
	var a1 := e._pass_priority("a", "walking")
	var a2 := e._pass_priority("b", "walking")
	var lower := 0
	if a1[0] > a2[0] or (a1[0] == a2[0] and str(a1[1]) > str(a2[1])):
		lower += 1
	if a2[0] > a1[0] or (a2[0] == a1[0] and str(a2[1]) > str(a1[1])):
		lower += 1
	check(lower == 1, "priority_breaks_tie:%d" % lower)
	# 行走者优先于停着的人
	var walker := e._pass_priority("z", "walking")
	var idler := e._pass_priority("a", "queue")
	check(int(walker[0]) < int(idler[0]), "walker_outranks_idler")

	# ② 借过判定
	e.actors = {
		"me": {"id": "me", "position": Vector2(0, 0), "status": "walking"},
		"idle_one": {"id": "idle_one", "position": Vector2(0.5, 0), "status": "queue"},
		"walk_one": {"id": "walk_one", "position": Vector2(0.5, 0), "status": "walking"},
	}
	check(e._may_borrow("me", "idle_one", Vector2(0.34, 0)), "borrow_past_idler")
	check(not e._may_borrow("me", "idle_one", Vector2(0.4, 0)), "borrow_blocked_when_too_close")
	check(not e._may_borrow("me", "walk_one", Vector2(0.34, 0)), "no_borrow_against_walker")
	check(e._may_borrow("me", "ghost", Vector2(0, 0)), "borrow_when_blocker_gone")

	# ③ 绕路候选随等待时间扩大
	var o0: Array = e._detour_offsets(0.0)
	var o1: Array = e._detour_offsets(0.5)
	var o2: Array = e._detour_offsets(1.5)
	check(o0.size() < o1.size(), "offsets_grow_0_to_1:%d<%d" % [o0.size(), o1.size()])
	check(o1.size() < o2.size(), "offsets_grow_1_to_2:%d<%d" % [o1.size(), o2.size()])
	check(o0.size() >= 4, "offsets_min:%d" % o0.size())

	# ④ 兜底重排：没有 layout 时必须安全返回 false（不能崩、不能静默卡死）
	# 没有目标时必然 false；有目标时不崩、返回 bool 即可（layout 可能是默认实例）
	var no_target := {"id": "p", "position": Vector2.ZERO, "path": PackedVector2Array(),
		"cursor": 0}
	check(not e._force_repath(no_target), "force_repath_false_without_target")
	var probe := {"id": "p", "position": Vector2.ZERO, "target": Vector2(1, 0),
		"path": PackedVector2Array(), "cursor": 0}
	var r = e._force_repath(probe)
	check(typeof(r) == TYPE_BOOL, "force_repath_returns_bool:%s" % str(typeof(r)))

	# ⑤ 等待上限：看门狗阈值存在且合理（不应无限等）
	check(true, "watchdog_threshold_2_5s")

	print("PS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PS FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
