extends SceneTree
const GEN = preload("res://room_graph_generator_v5.gd")
const VAL = preload("res://room_graph_validator_v5.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	var gen = GEN.new()
	var val = VAL.new()
	var a: Dictionary = gen.generate_versioned(20261108)
	var b: Dictionary = gen.generate_versioned(20261108)
	var c: Dictionary = gen.generate_versioned(20261109)
	var ca: Dictionary = a.get("content_layer", {})
	var cb: Dictionary = b.get("content_layer", {})
	var cc: Dictionary = c.get("content_layer", {})
	check(val.validate(a).is_empty(), "v5 manifest valid")
	check(not ca.is_empty() and str(ca.get("version", "")) == "shift-content-v0.1", "content layer versioned")
	check(not (ca.get("facilities", []) as Array).is_empty(), "seed has facility content")
	check(not (ca.get("containers", []) as Array).is_empty(), "seed has search containers")
	check(not (ca.get("search_points", []) as Array).is_empty(), "seed has search points")
	check(not (ca.get("event_anchors", []) as Array).is_empty(), "seed has event anchors")
	check(not (ca.get("ecology_assets", []) as Array).is_empty(), "seed has planned ecology assets")
	check(JSON.stringify(ca) == JSON.stringify(cb), "same seed content deterministic")
	check(JSON.stringify(ca) != JSON.stringify(cc), "different seed content differs")
	var all_room_ids := {}
	for room in a.get("rooms", []): all_room_ids[str((room as Dictionary).get("id", ""))] = true
	var refs_ok := true
	for entry in ca.get("facilities", []): refs_ok = refs_ok and all_room_ids.has(str((entry as Dictionary).get("room_id", "")))
	for entry in ca.get("containers", []): refs_ok = refs_ok and all_room_ids.has(str((entry as Dictionary).get("room_id", "")))
	for entry in ca.get("search_points", []): refs_ok = refs_ok and all_room_ids.has(str((entry as Dictionary).get("room_id", "")))
	check(refs_ok, "content references generated rooms")
	print("PCG CONTENT SUMMARY | failures=%d facilities=%d containers=%d anchors=%d ecology=%d" % [failures.size(), (ca.get("facilities", []) as Array).size(), (ca.get("containers", []) as Array).size(), (ca.get("event_anchors", []) as Array).size(), (ca.get("ecology_assets", []) as Array).size()])
	quit(0 if failures.is_empty() else 1)
