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
	var auto: Dictionary = shell.sim.focus_view()
	shell._toggle_focus_pin()
	check(not (shell.sim.state.get("focus_pin", {}) as Dictionary).is_empty(), "current focus pinned")
	var pinned_id := str(shell.sim.state.focus_pin.get("id", ""))
	var resource = shell.survival.resource
	for stack in resource.stacks:
		if str(stack.get("kind", "")) in ["food", "processed_food", "raw_food", "water", "water_untreated", "filter"]:
			stack["amount"] = 0
			stack["state"] = "consumed"
	shell.sim.state.residents[0]["sick"] = true
	shell.sim._sync_stock_from_resources()
	shell._refresh_focus_panel()
	check(str(shell.sim.state.focus_pin.get("id", "")) == pinned_id, "automatic focus does not replace pinned focus")
	check(shell.focus_danger.visible, "survival danger remains visible independently")
	check(shell.focus_copy.text.contains("风险已升级"), "locked focus explains separate danger")
	shell._toggle_focus_pin()
	check(not shell.sim.state.has("focus_pin"), "focus unlock clears pin")
	check(str(shell.sim.focus_view().get("id", "")) == "survival", "automatic survival focus resumes after unlock")
	print("FOCUS PIN SUMMARY | failures=%d" % failures.size())
	shell.queue_free()
	quit(0 if failures.is_empty() else 1)
