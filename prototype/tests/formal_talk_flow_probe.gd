extends SceneTree
const SHELL = preload("res://game_shell.gd")

var passes := 0
var failures: Array = []
func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("TALKFLOW PASS | ", label)
	else:
		failures.append(label)
		printerr("TALKFLOW FAIL | ", label)
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var shell = SHELL.new()
	root.add_child(shell)
	for i in range(16):
		await process_frame
	var habitat = shell._pcg_habitat
	var sim = shell.sim
	var ecology = shell.ecology
	check(habitat!=null and habitat.ready_ok, "shell_habitat_ready")
	if habitat==null or not habitat.ready_ok:
		quit(1)
		return
	var target_room:Dictionary={}
	for room in habitat.rooms_virtual:
		if str(room.get("archetype", ""))=="interview_a":
			target_room=room
			break
	check(not target_room.is_empty(), "interview_room_exists")
	if target_room.is_empty():
		quit(1)
		return
	shell.selected_id=str(sim.state.residents[0].id)
	var interview_cells:Array=target_room.get("cells_v",[])
	var target:Vector2=habitat._cell_world(interview_cells[0]) if not interview_cells.is_empty() else (target_room.get("rect_v",Rect2()) as Rect2).get_center()
	target=habitat.nearest(target)
	ecology.actors[shell.selected_id]["position"]=target
	sim.state.phase="planning"
	var before_children:=shell.get_child_count()
	shell._open_talk()
	await process_frame
	var talk_window:Node=null
	for child in shell.get_children():
		if child.get_script()!=null and str(child.get_script().resource_path).ends_with("talk_window.gd"):
			talk_window=child
	check(talk_window!=null, "arrival_allows_formal_talk")
	if talk_window==null:
		print("TALKFLOW BLOCKED notice=", shell.notice.text, " room=", shell._actor_room_id(shell.selected_id), " target=", target_room.get("archetype", ""))
		quit(1)
		return
	var reports_before:int=sim.state.reports.size()
	var hours_before:int=sim.hours_left(shell.selected_id,4)
	shell._on_talk_exchange({"family":"gentle","verb":"倾听","reply":"这份水我没有领到。"},talk_window)
	var person:Dictionary=sim.resident(shell.selected_id)
	check(int(person.get("hours_used",0))==1, "talk_consumes_one_hour")
	check(sim.hours_left(shell.selected_id,4)==hours_before-1, "hour_budget_updated")
	check(sim.state.reports.size()==reports_before+1, "talk_writes_persistent_report")
	var report:Dictionary=sim.state.reports[-1]
	check(str(report.get("kind", ""))=="self" and report.get("people",[]).has(shell.selected_id), "report_has_resident_source")
	check(str(report.get("basis", "")).find("实际到达")>=0, "report_marks_arrival_basis")
	var room_id:=str(target_room.get("id", ""))
	var locks:Dictionary=sim.state.get("locked_rooms",{})
	locks[room_id]=true
	sim.state["locked_rooms"]=locks
	habitat.set_room_locked(room_id,true)
	shell._sync_room_access()
	var children_before:=shell.get_child_count()
	shell._open_talk()
	await process_frame
	check(shell.get_child_count()==children_before, "locked_interview_room_denies_entry")
	print("TALKFLOW SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
