extends SceneTree
const RES = preload("res://resource_system.gd")
var failures: Array = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)
func _initialize() -> void:
	var r = RES.new()
	r.setup(42)
	r.add_units("food", 5, "room_a")
	var id := str(r.stacks[0].id)
	var plan: Dictionary = r.plan_collection("person", "room_a", "food", 8.0)
	check(bool(plan.ok), "initial plan available")
	r.stacks[0].room_id = "room_b"
	var moved: Dictionary = r.execute_collection(plan, 1.0)
	check(not bool(moved.ok) and str(moved.reason) == "no_available_stacks", "moved stack not collected")
	check(int(r.stack_by_id(id).amount) == 5, "moved stack unchanged")
	r.stacks[0].room_id = "room_a"
	r.stacks[0].hidden = true
	var hidden: Dictionary = r.execute_collection(plan, 1.0)
	check(not bool(hidden.ok) and int(r.stack_by_id(id).amount) == 5, "hidden stack not collected")
	r.stacks[0].hidden = false
	var invalid: Dictionary = plan.duplicate(true)
	invalid.picked[0].take = -3
	var negative: Dictionary = r.execute_collection(invalid, 1.0)
	check(not bool(negative.ok) and int(r.stack_by_id(id).amount) == 5, "negative pick cannot create units")
	var done: Dictionary = r.execute_collection(plan, 1.0)
	check(bool(done.ok) and int(r.stack_by_id(id).amount) == 0, "valid plan still collects")
	var repeat: Dictionary = r.execute_collection(plan, 1.0)
	check(not bool(repeat.ok), "depleted plan cannot be replayed")
	print("STALE COLLECTION SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
