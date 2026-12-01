extends SceneTree
## 默认玩家启动语境中的 run context 一致性探针。
const SHELL = preload("res://game_shell.gd")
const SCEN = preload("res://scenario_library.gd")
const FACTORY = preload("res://resident_factory.gd")
const HABITAT = preload("res://pcg_habitat.gd")

var failures: Array = []
var passes := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RUNCTX PASS | ", label)
	else:
		failures.append(label)
		printerr("RUNCTX FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var seed := 20261108
	var scenario: Dictionary = SCEN.load_all()[0]
	var factory = FACTORY.new()
	factory.setup(seed)
	var roster: Array = factory.make_roster(SCEN.resident_count(scenario), seed)
	var habitat = HABITAT.new()
	var habitat_ok: bool = habitat.setup(seed)
	check(habitat_ok, "payload_habitat_valid")
	if not habitat_ok:
		quit(1)
		return
	var entry_node: Dictionary = {}
	for node_id in habitat.manifest.get("nodes", {}):
		var node: Dictionary = habitat.manifest.nodes[node_id]
		if str(node.get("kind", "")) in ["entry", "entrance"]:
			entry_node = node
			break
	var cell: Array = entry_node.get("cell", [])
	var entrance := habitat.start_position(0)
	if cell.size() == 2:
		entrance = habitat.nearest((Vector2(float(cell[0]), float(cell[1])) + Vector2.ONE * 0.5) * float(habitat.manifest.get("cell_m", 0.5)))
	var manifest: Dictionary = habitat.manifest.duplicate(true)
	manifest["valid"] = true
	var payload := {
		"world_seed": seed,
		"scenario": scenario,
		"roster": roster,
		"manifest": manifest,
		"entrance": entrance,
		"entrance_floor": int(entry_node.get("floor", 1)),
		"starting_supplies": SCEN.starting_supplies(scenario),
		"objectives": scenario.get("objectives", []),
		"narrator": scenario.get("narrator", {}),
	}
	var shell = SHELL.new()
	shell.apply_entry_payload(payload)
	root.add_child(shell)
	for i in range(18):
		await process_frame
	check(int(shell.sim.state.seed) == seed, "sim_uses_payload_seed")
	check(shell.sim.state.residents.size() == roster.size(), "sim_uses_payload_roster")
	check(shell._pcg_habitat != null and int(shell._pcg_habitat.seed_used) >= seed, "shell_constructs_habitat_from_run_seed")
	check(int(shell.sim._survival_res.seed_text) == seed, "sim_survival_uses_run_seed")
	check(shell.sim._survival_res == shell.survival, "ui_and_sim_share_survival_object")
	check(shell.sim.state.get("manifest", {}) == shell._pcg_habitat.manifest, "state_manifest_matches_runtime_habitat")
	check(shell.world.habitat == shell._pcg_habitat and shell.ecology.layout == shell._pcg_habitat, "renderer_and_navigation_share_habitat_instance")
	check(int(shell._pcg_habitat.manifest.get("seed_text", "0")) == int(shell._pcg_habitat.seed_used), "manifest_records_effective_seed")
	var content: Dictionary = shell._pcg_habitat.content_layer() if shell._pcg_habitat.has_method("content_layer") else {}
	check(str(content.get("version", "")) == "shift-content-v0.1", "run_context_attaches_v5_content_layer")
	check((content.get("facilities", []) as Array).size() > 0 and (content.get("search_points", []) as Array).size() > 0, "run_context_has_functional_content")
	var expected: Dictionary = payload.starting_supplies
	var actual: Dictionary = shell.survival.stocks_actual()
	var supplies_match := true
	for kind in expected:
		if int(expected[kind]) != int(actual.get(kind, 0)):
			supplies_match = false
			break
	check(supplies_match, "scenario_supplies_match_physical_resource_totals")
	check(shell.sim.state.get("objectives", []).size() == (scenario.get("objectives", []) as Array).size(), "scenario_objectives_attached_to_run")
	print("RUNCTX SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
