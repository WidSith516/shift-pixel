extends SceneTree
const TRANS = preload("res://observable_transition.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	var t = TRANS.new()
	var person := {"id":"p1", "fatigue":35, "wellness":90, "unmet":0, "goal_public":"完成配给"}
	var base_env := {"pollution":0, "locked_target":false, "blocked":false, "resource_shortage":"none", "facility_fault":false}
	var social := {"relation_band":"neutral", "witnessed_action":"", "mutual_aid_available":false}
	var board := {"approach":"offer", "records":"preserve", "allocation":"equal"}
	var base := t.observable_snapshot(person, base_env, social, board)
	var base_result: Dictionary = t.transition(base, "assigned", 42)
	var locked := t.observable_snapshot(person, {"pollution":0,"locked_target":true,"blocked":true,"resource_shortage":"none","facility_fault":false}, social, board)
	var locked_result: Dictionary = t.transition(locked, "assigned", 42)
	check(str(locked_result.status) == "blocked" and str(locked_result.public_goal) != str(base_result.public_goal), "environment gate changes legal transition")
	var polluted := t.observable_snapshot(person, {"pollution":90,"locked_target":false,"blocked":false,"resource_shortage":"none","facility_fault":false}, social, board)
	var polluted_result: Dictionary = t.transition(polluted, "assigned", 42)
	check(int(polluted_result.fatigue_delta) > int(base_result.fatigue_delta), "pollution changes observable cost")
	var social_avoid := t.observable_snapshot(person, base_env, {"relation_band":"avoid","witnessed_action":"refuse_help","mutual_aid_available":false}, board)
	var social_result: Dictionary = t.transition(social_avoid, "aid", 42)
	check(str(social_result.public_goal).contains("接触") or social_result.reasons.size() > base_result.reasons.size(), "social state changes public transition")
	var shortage := t.observable_snapshot(person, {"pollution":0,"locked_target":false,"blocked":false,"resource_shortage":"critical","facility_fault":false}, social, board)
	var shortage_result: Dictionary = t.transition(shortage, "claim", 42)
	check(str(shortage_result.status) == "blocked" or str(shortage_result.action) == "refuse", "critical shortage blocks illegal claim")
	var force := t.observable_snapshot(person, base_env, social, {"approach":"force","records":"audit","allocation":"equal"})
	var force_result: Dictionary = t.transition(force, "refuse", 42)
	check(str(force_result.status) == "forced", "institutional force is explicit")
	check(t.fingerprint(base_result) == t.fingerprint(t.transition(base, "assigned", 42)), "same observable state and seed deterministic")
	check(not t.public_result(force_result).has("thought"), "public result does not expose hidden thought")
	print("OBSERVABLE TRANSITION SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
