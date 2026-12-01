extends SceneTree
const RES = preload("res://resource_system.gd")
var failures: Array = []
func check(ok: bool, label: String) -> void:
	print(("PASS " if ok else "FAIL ") + label)
	if not ok: failures.append(label)
func _initialize() -> void:
	var r = RES.new()
	r.setup(8)
	r.stacks = [
		{"id":"unknown", "kind":"food", "amount":5, "state":"in_place", "room_id":"production", "registered":false, "hidden":false},
		{"id":"hidden", "kind":"food", "amount":7, "state":"in_place", "room_id":"production", "registered":false, "hidden":true},
	]
	r.add_units("food", 3, "production")
	check(int(r.stack_by_id("unknown").amount) == 5, "production does not merge into unregistered stack")
	check(int(r.stack_by_id("hidden").amount) == 7, "production does not merge into hidden stack")
	check(int(r.registered_totals().get("food", 0)) == 3, "production appears in registered total")
	var registration: Dictionary = r.register_room("production", "clerk")
	check(int(registration.registered_units) == 5, "only accessible unregistered units are registered")
	check(not bool(r.stack_by_id("hidden").registered), "hidden stack remains undiscovered")
	check(int(r.registered_totals().get("food", 0)) == 8, "registered total excludes hidden units")
	print("RESOURCE REGISTRATION SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
