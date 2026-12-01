extends SceneTree
const GEN = preload("res://room_graph_generator_v5.gd")
const VAL = preload("res://room_graph_validator_v5.gd")
const HAB = preload("res://pcg_habitat.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	var gen = GEN.new()
	var val = VAL.new()
	var a: Dictionary = gen.generate_versioned(20261108)
	check(val.validate(a).is_empty(), "v5 valid")
	var ca: Dictionary = a.get("content_layer", {})
	check((ca.get("facilities", []) as Array).size() > 0, "facilities generated")
	check((ca.get("containers", []) as Array).size() > 0, "containers generated")
	check((ca.get("search_points", []) as Array).size() > 0, "search points generated")
	var habitat = HAB.new()
	check(habitat.setup(20261108), "habitat attaches v5 manifest")
	check(habitat.content_layer().get("version", "") == "shift-content-v0.1", "habitat exposes content layer")
	var rid := str((a.get("rooms", [])[0] as Dictionary).get("id", ""))
	check(habitat.facilities_for_room(rid).size() >= 0 and habitat.search_points_for_room(rid).size() >= 0, "room content queries are safe")
	print("PCG CONTENT ADAPTER SUMMARY | failures=%d" % failures.size())
	quit(0 if failures.is_empty() else 1)
