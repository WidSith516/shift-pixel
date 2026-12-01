extends SceneTree
## dock_board_probe — 居民/房间接线的形状契约
##   ① sim.default_board() 是**段级设置**字典，居民行在 assignments 下
##   ② _board_set_row 只写 assignments，不能污染 route/allocation
##   ③ _board_row 读回同一条
##   ④ 场景能提供 zone_of_actor（房间人数来源）

const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const LIVE = preload("res://live_world.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DB PASS | ", label)
	else:
		failures.append(label)
		printerr("DB FAIL | ", label)

func _initialize() -> void:
	var sim = SIM.new()
	sim.new_game(20261114)
	var b: Dictionary = sim.default_board()

	# ① 形状
	check(b.has("assignments") and b.get("assignments", null) is Dictionary,
		"board_is_segment_settings")
	check(b.has("route") and b.has("allocation"), "board_has_segment_keys")
	var pid := str(sim.state.residents[0].id)
	check((b["assignments"] as Dictionary).has(pid),
		"assignment_row_per_resident:%s" % pid)
	check(not b.has(pid), "board_has_no_bare_resident_key")

	# ②③ 写读不污染
	var gs = SHELL.new()
	get_root().add_child(gs)
	gs.board = b
	var route_before := str(gs.board.get("route", ""))
	gs._board_set_row(pid, {"zone": "dining_kitchen", "task": "ration"})
	check(str((gs.board["assignments"] as Dictionary).get(pid, {}).get("zone", "")) == "dining_kitchen",
		"row_written_into_assignments")
	check(str(gs.board.get("route", "")) == route_before, "route_untouched")
	check(not gs.board.has(pid), "no_bare_key_after_write")
	var back: Dictionary = gs._board_row(pid)
	check(str(back.get("zone", "")) == "dining_kitchen", "row_reads_back")
	check(str(back.get("task", "")) == "ration", "task_preserved")

	# ④ 场景提供分区查询
	var w = LIVE.new()
	get_root().add_child(w)
	await process_frame
	check(w.has_method("zone_of_actor"), "world_has_zone_of_actor")
	# 没有 habitat/runtime 时必须安全返回 -1，而不是崩
	var zn: int = int(w.zone_of_actor("nobody"))
	check(zn == -1, "zone_of_actor_safe_without_habitat:%d" % zn)

	# ⑤ 任务 → 分区映射
	check(int(gs._task_zone("ration")) == 1, "task_zone_ration:1")
	check(int(gs._task_zone("archive")) == 3, "task_zone_archive:3")
	check(int(gs._task_zone("maintenance")) == 2, "task_zone_maintenance:2")
	check(int(gs._task_zone("liaison")) == 5, "task_zone_liaison:5")
	check(int(gs._task_zone("care")) == 0, "task_zone_care:0")
	check(int(gs._task_zone("unknown_thing")) == -1, "task_zone_unknown:-1")

	# ⑥ 一次真实排班后，房间分布不能全落在同一个区
	var zones := {}
	var sched: Dictionary = sim.default_board().get("assignments", {})
	for pid2 in sched:
		var t := str((sched[pid2] as Dictionary).get("task", ""))
		var zz := int(gs._task_zone(t))
		if zz >= 0:
			zones[zz] = int(zones.get(zz, 0)) + 1
	check(zones.size() >= 2, "roster_spreads_across_zones:%d" % zones.size())

	print("DB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("DB FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
