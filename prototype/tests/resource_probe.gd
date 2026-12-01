extends SceneTree
## 资源系统探针：验证投放、采集、变质、登记差异、消耗与可追溯短缺。
const RES = preload("res://resource_system.gd")
const GEN = preload("res://room_graph_generator.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RES PASS | ", label)
	else:
		failures.append(label)
		printerr("RES FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)
	check(bool(manifest.get("valid", false)), "manifest_valid")

	# 1. 投放
	var rs = RES.new()
	rs.setup(20261108)
	rs.seed_from_manifest(manifest)
	var total_stacks: int = rs.stacks.size()
	check(total_stacks > 0, "stacks_seeded:%d" % total_stacks)
	var rooms_with: Dictionary = {}
	for s in rs.stacks:
		rooms_with[str(s.room_id)] = true
	check(rooms_with.size() >= 5, "stacks_spread_rooms:%d" % rooms_with.size())
	# 每种堆都有坐标
	var all_positioned := true
	for s in rs.stacks:
		if (s.position as Array).size() != 2:
			all_positioned = false
	check(all_positioned, "all_stacks_have_position")

	# 2. 确定性
	var rs2 = RES.new()
	rs2.setup(20261108)
	rs2.seed_from_manifest(manifest)
	var same: bool = rs.stacks.size() == rs2.stacks.size()
	if same:
		for i in range(rs.stacks.size()):
			if str(rs.stacks[i].kind) != str(rs2.stacks[i].kind):
				same = false
				break
	check(same, "seeding_deterministic")

	# 3. 变质：逐堆计时
	var food_stacks: Array = []
	for s in rs.stacks:
		if str(s.kind) in ["food", "raw_food", "processed_food"]:
			food_stacks.append(s)
	check(not food_stacks.is_empty(), "perishable_kinds_present")
	if not food_stacks.is_empty():
		var sample: Dictionary = food_stacks[0]
		var before := float(sample.freshness)
		rs.tick(10.0, 1.0)
		var after := float(sample.freshness)
		check(after < before, "spoilage_progresses:%.3f->%.3f" % [before, after])
		# 非变质物品不受影响
		for s in rs.stacks:
			if float(s.spoil_per_hour) <= 0.0:
				check(absf(float(s.freshness) - 1.0) < 0.0001, "non_perishable_unchanged:%s" % str(s.kind))
				break

	# 4. 采集：容量限制
	var room_id := ""
	for s in rs.stacks:
		if str(s.kind) == "parts":
			room_id = str(s.room_id)
			break
	check(room_id != "", "parts_stack_exists")
	if room_id != "":
		var plan: Dictionary = rs.plan_collection("resident_01", room_id, "parts", 6.0)
		check(bool(plan.get("ok", false)), "collection_plan_ok")
		check(float(plan.get("carried_kg", 0.0)) <= 6.0 + 0.01, "capacity_respected:%.2f" % float(plan.get("carried_kg", 0.0)))
		var before_counts: Dictionary = {}
		for p in plan.picked:
			var st: Dictionary = rs.stack_by_id(str(p.stack_id))
			if not st.is_empty():
				before_counts[str(p.stack_id)] = int(st.amount)
		var result: Dictionary = rs.execute_collection(plan, 1.5, 0.0)
		check(bool(result.get("ok", false)) and not result.get("harvested", []).is_empty(), "collection_executes")
		var decreased := false
		for sid in before_counts:
			var st2: Dictionary = rs.stack_by_id(str(sid))
			var now_amount := 0 if st2.is_empty() or str(st2.get("state", "")) != "in_place" else int(st2.amount)
			if now_amount < int(before_counts[sid]):
				decreased = true
				break
		check(decreased, "source_stack_decreases")
		# 入库
		var reg_before := rs.registered_totals()
		rs.store_harvest(result, room_id, 1)
		check(rs.stacks.size() > total_stacks, "harvest_stored")

	# 5. 登记与实际不一致
	var actual: Dictionary = rs.actual_totals()
	var registered: Dictionary = rs.registered_totals()
	var has_delta := false
	for k in actual:
		if int(actual.get(k, 0)) != int(registered.get(k, 0)):
			has_delta = true
			break
	check(has_delta, "registered_differs_from_actual")

	# 6. 藏匿造成差异
	var hide_target := ""
	for s in rs.stacks:
		if str(s.get("state", "")) == "in_place" and int(s.amount) > 0:
			hide_target = str(s.id)
			break
	if hide_target != "":
		var pre := rs.actual_totals()
		rs.hide_stack(hide_target, "resident_03")
		var post := rs.actual_totals()
		var kind := str(rs.stack_by_id(hide_target).kind)
		check(int(post.get(kind, 0)) < int(pre.get(kind, 0)) or int(pre.get(kind, 0)) == 0, "hidden_stack_not_counted")

	# 7. 消耗与短缺
	var consume_result: Dictionary = rs.consume("food", 9999)
	check(int(consume_result.get("taken", 0)) >= 0, "consume_runs")
	check(int(consume_result.get("shortfall", 0)) > 0, "shortfall_reported:%d" % int(consume_result.get("shortfall", 0)))
	var rec := rs.shortage_record([{"stage": "collection", "ok": true}], "food", 9999, int(consume_result.get("taken", 0)))
	check(int(rec.get("shortfall", 0)) > 0 and not rec.get("cause_chain", []).is_empty(), "shortage_traceable")

	# 8. 路途事件
	var incident_seen := false
	for i in range(120):
		var probe_plan: Dictionary = rs.plan_collection("resident_02", room_id, "", 20.0)
		if not bool(probe_plan.get("ok", false)):
			continue
		var r: Dictionary = rs.execute_collection(probe_plan, 1.0, 1.0)
		if not str(r.get("incident", "")).is_empty():
			incident_seen = true
			break
	check(incident_seen, "route_incident_can_occur")

	var summary := {
		"stacks": rs.stacks.size(),
		"kinds": _kind_counts(rs.stacks),
		"actual": rs.actual_totals(),
		"registered": rs.registered_totals(),
		"discrepancy": rs.discrepancy(),
	}
	print("RES_SUMMARY_JSON ", JSON.stringify(summary))
	print("RES SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)

func _kind_counts(stacks: Array) -> Dictionary:
	var out := {}
	for s in stacks:
		out[str(s.kind)] = int(out.get(str(s.kind), 0)) + int(s.amount)
	return out