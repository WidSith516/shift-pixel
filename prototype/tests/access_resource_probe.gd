extends SceneTree
## 门禁与采集入口探针：锁定房间时新计划和旧计划都必须被拒绝。
const RES = preload("res://resource_system.gd")
const HABITAT = preload("res://pcg_habitat.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("ACCESS PASS | ", label)
	else:
		failures.append(label)
		printerr("ACCESS FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var habitat = HABITAT.new()
	check(habitat.setup(20261108), "habitat_ready")
	var rs = RES.new()
	rs.setup(20261108)
	rs.seed_from_manifest(habitat.manifest)
	var target := ""
	for stack in rs.stacks:
		if int(stack.get("amount", 0)) > 0:
			target = str(stack.get("room_id", ""))
			break
	check(target != "", "resource_room_found")
	var open_plan: Dictionary = rs.plan_collection("resident_01", target, "", 8.0)
	check(bool(open_plan.get("ok", false)), "open_room_collection_planned")
	rs.set_blocked_rooms({target: true})
	var plan: Dictionary = rs.plan_collection("resident_01", target, "", 8.0)
	check(not bool(plan.get("ok", false)), "locked_resource_room_blocks_collection")
	check(str(plan.get("reason", "")) == "room_locked", "collection_reports_room_locked")
	var before: Dictionary = rs.actual_totals().duplicate(true)
	var stale_result: Dictionary = rs.execute_collection(open_plan, 1.0, 0.0)
	check(not bool(stale_result.get("ok", true)) and str(stale_result.get("reason", "")) == "room_locked", "stale_plan_rechecked_at_execution")
	check(rs.actual_totals() == before, "stale_plan_preserves_inventory")
	rs.set_blocked_rooms({})
	check(bool(rs.plan_collection("resident_01", target, "", 8.0).get("ok", false)), "unlock_restores_collection")
	print("ACCESS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
