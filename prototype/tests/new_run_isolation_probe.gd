extends SceneTree
const SHELL = preload("res://game_shell.gd")
var failures: Array = []
func check(ok: bool, name: String) -> void:
	print(("PASS " if ok else "FAIL ") + name)
	if not ok: failures.append(name)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var shell = SHELL.new()
	root.add_child(shell)
	for i in range(4): await process_frame
	shell._close_modal()
	var old_survival = shell.survival
	var count: int = shell.sim.state.residents.size()
	old_survival.resource.add_units("raw_food", 123, "legacy")
	shell.sim.state.locked_rooms = {"legacy_room":true}
	old_survival.resource.set_blocked_rooms({"legacy_room":true})
	var seed := 773154
	shell._new_run(seed)
	check(int(shell.sim.state.seed) == seed, "new run seed applied")
	check(shell.sim.state.residents.size() == count, "roster size preserved for controls")
	check(shell.survival != old_survival and shell.sim._survival_res == shell.survival, "fresh shared resource instance")
	check(int(shell.survival.seed_text) == seed, "resource seed matches run")
	check(int(shell.survival.stocks_actual().get("raw_food",0)) == 0, "old resources do not carry over")
	check(shell.sim.state.locked_rooms.is_empty() and shell.survival.resource.blocked_rooms.is_empty(), "old locks removed")
	check(shell.sim._layout_override == shell._pcg_habitat and shell.ecology.layout == shell._pcg_habitat, "simulation and actors share rebuilt habitat")
	check(shell.sim.state.get("manifest", {}) == shell._pcg_habitat.manifest, "state manifest matches rebuilt habitat")
	var valid := true
	for id in shell.ecology.actors:
		if not shell._pcg_habitat.walkable(shell.ecology.actors[id].position): valid = false
	check(valid, "resident positions are on new map")
	print("NEW RUN ISOLATION SUMMARY | failures=%d" % failures.size())
	shell.queue_free()
	quit(0 if failures.is_empty() else 1)
