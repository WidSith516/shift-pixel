extends SceneTree
const PANEL = preload("res://inventory_panel.gd")
const LOCALE = preload("res://locale_service.gd")
var failures: Array = []
class FakeResource:
	var stacks: Array = [{"id":"stack-1", "kind":"water", "amount":4, "state":"in_place", "registered":true, "hidden":false, "room_id":"storage"}]
	var blocked_rooms: Dictionary = {}
	func registered_totals() -> Dictionary:
		return {"water":4}
func check(value: bool, label: String) -> void:
	print(("PASS " if value else "FAIL ") + label)
	if not value: failures.append(label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	LOCALE._session_initialized = true
	LOCALE._session_locale = "en"
	var panel = PANEL.new()
	panel.setup(FakeResource.new(), {}, false)
	root.add_child(panel)
	await process_frame
	check(panel.locale.locale == "en", "inventory inherits active locale")
	check(panel._summary.text.contains("Institutional ledger"), "inventory uses English summary")
	check(panel._table.get_child_count() == 1, "registered stock row appears")
	var row: Node = panel._table.get_child(0)
	check(str(row.get_child(0).text) == "Water", "resource kind localized")
	check(str(row.get_child(1).text).contains("Actual unknown"), "actual stock remains unknown")
	panel._show_stacks("water")
	check(panel._detail.text.contains("Quality unverified"), "stack quality limitation localized")
	panel._show_stacks("food")
	check(panel._detail.text.contains("No stacks in storage"), "empty stack state localized")
	print("INVENTORY_LOCALE | failures=", failures)
	quit(0 if failures.is_empty() else 1)
