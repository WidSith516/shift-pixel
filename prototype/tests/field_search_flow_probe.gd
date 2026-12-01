extends SceneTree
## 主界面真实按钮 + 固定步长运行链路；固定坐标用来隔离人群拥堵变量。
const SHELL = preload("res://game_shell.gd")
const SIM = preload("res://sim.gd")
const ECO = preload("res://ecology_runtime.gd")
const HAB = preload("res://pcg_habitat.gd")
const SURVIVAL = preload("res://survival_layer.gd")
const FIELD = preload("res://field_search.gd")
const CAPTURE_DIR := "res://../deliverables/资源系统展示_v0.3/screenshots/"
var capture := false
var failures := 0
var passes := 0

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("FIELD PASS | ", label)
	else:
		failures += 1
		printerr("FIELD FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func snap(stage: String) -> void:
	if not capture:return
	await RenderingServer.frame_post_draw
	var image := root.get_texture().get_image()
	if image == null or image.is_empty():
		printerr("CAPTURE FAILED | ",stage)
		return
	var result := image.save_png(ProjectSettings.globalize_path(CAPTURE_DIR+"field_20261108_"+stage+".png"))
	print("CAPTURE | ",stage," ",result)

func run() -> void:
	capture=DisplayServer.get_name() != "headless" and OS.get_cmdline_user_args().has("--capture-field")
	if capture:root.size=Vector2i(1440,900)
	var sh = SHELL.new()
	sh.apply_entry_payload({"world_seed":20261108,"starting_supplies":{"food":24,"water":24,"parts":4}})
	root.add_child(sh)
	await process_frame
	await process_frame
	sh.test_mode = true
	sh._close_modal()
	if capture:sh.guide.skip()
	var sm = sh.sim
	var habitat = sh._pcg_habitat
	var rows: Array = sm.field_search_rows()
	check(not rows.is_empty() and rows.all(func(row):return not row.has("kind") and not row.has("amount") and not row.has("container")), "public_site_list_does_not_expose_payload")
	if rows.is_empty():
		quit(1)
		return
	var selected := -1
	for i in range(rows.size()):
		if rows[i].room_id == "dining_kitchen":selected=i
	check(selected >= 0, "public_kitchen_reserve_generated")
	if selected < 0:
		quit(1)
		return
	var row: Dictionary = rows[selected]
	var p: Dictionary = sm.state.residents[0]
	var order := {"field_search":{"resident_id":str(p.id),"point_id":str(row.id)}}
	var spec: Dictionary = sm.field_search_spec(order)
	var source: Vector2 = habitat.content_target(row.room_id,spec.point.position)
	var receiving: Vector2 = habitat.content_target(str(spec.receiving.id),spec.receiving.position)
	var other_seed = HAB.new()
	other_seed.setup(20261109)
	var same_seed = HAB.new()
	same_seed.setup(20261108)
	var payloads := func(m: Dictionary) -> Dictionary:
		var out := {}
		for container in m.content_layer.containers:
			if container.has("supply"):out[container.id]=container.supply
		return out
	check(payloads.call(habitat.manifest) == payloads.call(same_seed.manifest) and payloads.call(habitat.manifest) != payloads.call(other_seed.manifest), "same_seed_replays_and_another_seed_changes_real_loot")
	check(habitat.room_at(source).id == row.room_id and habitat.room_at(receiving).id == spec.receiving.id, "both_anchors_land_in_the_correct_walkable_rooms")
	for id in sh.ecology.actors:
		sh.ecology.actors[id].position=habitat.station("rest")
		sh.board.assignments[id]={"task":"rest","approach":"offer"}
		sm.decision_overrides[id]="assigned"
	var route_origin: Vector2 = source
	if capture:
		for offset in [Vector2(-2,0),Vector2(0,2),Vector2(2,0),Vector2(0,-2)]:
			var candidate: Vector2 = habitat.nearest(source+offset)
			if candidate.distance_to(source)>1.0 and habitat.room_at(candidate).get("id","")==row.room_id:
				route_origin=candidate
				break
	sh.ecology.actors[p.id].position=route_origin
	sh.board.assignments[p.id]={"task":"water","approach":"offer"}
	sm.decision_overrides.erase(p.id)
	sh._select_person(str(p.id))
	var resource = sh.survival.resource
	var baseline: Dictionary = resource.registered_totals()
	sh.field_button.pressed.emit()
	var site: OptionButton = sh.modal.find_child("FieldSite",true,false)
	var submit: Button = sh.modal.find_child("FieldQueue",true,false)
	site.select(selected)
	habitat.set_room_locked(row.room_id,true)
	site.item_selected.emit(selected)
	check(submit.disabled,"locked_point_disables_dispatch")
	habitat.set_room_locked(row.room_id,false)
	site.item_selected.emit(selected)
	check(not submit.disabled,"legal_route_enables_dispatch")
	var route_status: Label = sh.modal.find_child("FieldRouteStatus",true,false)
	check(route_status.text.contains("预计占本段") and route_status.text.contains("供水值守") and route_status.text.contains("倾向接单"),"dispatch_exposes_forecast_replaced_work_and_response")
	var fatigue: int = int(p.fatigue)
	p.fatigue=95
	site.item_selected.emit(selected)
	check(not route_status.text.contains("倾向接单"),"exhausted_resident_retains_autonomy")
	p.fatigue=fatigue
	site.item_selected.emit(selected)
	await snap("plan")
	submit.pressed.emit()
	check(sh.world.route_node.mesh != null and sh.world.route_node.mesh.get_surface_count()==2,"world_previews_distinct_search_and_delivery_legs")
	await snap("route")
	check(sh.board.get("field_search",{}) == order.field_search and sh.field_button.text.contains("已排"),"real_button_queues_one_visible_order")
	check(resource.registered_totals() == baseline and sm.state.get("field_recovered",{}).is_empty(),"queue_does_not_move_or_register_resources")
	var natural_choice: Array = sm.decision_candidates(str(p.id),sm.effective_assignment(str(p.id),sh.board),sh.board)
	sh._begin_segment()
	if sh.ecology.actors[p.id].station != "survey":
		for option in natural_choice:print("FIELD RULE | ", option.id," ",option.score)
	check(sh.ecology.actors[p.id].station == "survey" and sm.state.turn == 0,"execution_replaces_water_job_with_search")
	var saw_return := false
	for step in range(640):
		if not sh.ecology.running:break
		sh.ecology.advance(0.05)
		if sh.ecology.actors[p.id].field_phase == "returning":saw_return=true
	check(saw_return and sh.ecology.events.any(func(e):return e.kind=="field_arrival"),"fixed_step_executes_search_then_return")
	var receipt: Dictionary = sm.state.get("field_receipt",{})
	var stack: Dictionary = resource.stack_by_id(str(receipt.get("stack_id","")))
	check(receipt.get("status","")=="delivered" and not stack.is_empty(),"settlement_commits_one_delivered_stack")
	if stack.is_empty():
		print("FIELD RECEIPT | ", receipt)
		quit(1)
		return
	check(not bool(stack.registered) and stack.room_id==spec.receiving.id and int(stack.amount)==int(spec.container.supply.amount),"physical_delivery_is_unregistered_and_seed_accurate")
	check(int(sm.state.debug_events[-1].outputs.water)==0,"original_post_does_not_generate_output")
	check(sh.field_report_bar.visible and sh.field_report_label.text.contains("尚未登记"),"receipt_visible_at_top_of_review")
	await snap("receipt")
	var path := ProjectSettings.globalize_path("res://.godot/field_probe_save.json")
	var clone = SIM.new()
	clone._layout_override=habitat
	var saved: bool = sm.save_game(path)==OK and clone.load_game(path)==OK
	check(saved and clone.field_search_spec(order).is_empty() and not clone._survival_res.resource.stack_by_id(str(stack.id)).registered,"save_persists_depletion_and_unregistered_stack")
	var before: int = int(resource.registered_totals().get(stack.kind,0))
	sh.field_register_button.pressed.emit()
	var registration: Button = sh.modal.find_child("RegisterKnownStock",true,false)
	await snap("inventory")
	registration.pressed.emit()
	check(bool(stack.registered) and int(resource.registered_totals().get(stack.kind,0))==before+int(stack.amount),"explicit_inventory_button_registers_only_delivered_amount")
	check(sh.field_report_label.text.contains("已登记"),"review_receipt_reconciles_after_registration")
	sh._close_modal()
	sh._next_segment()
	check(not sh.board.has("field_search") and sm.field_search_spec(order).is_empty(),"no_automatic_redispatch_or_duplicate_rewards")
	# A clipped segment allows outbound work but not delivery; the cache is not consumed.
	var sim2 = SIM.new()
	sim2._layout_override=habitat
	sim2.new_game(20261108,[],1)
	var supplies = SURVIVAL.new()
	supplies.setup(20261108,habitat.manifest)
	supplies.apply_starting_supplies(habitat.manifest,{"food":10,"water":10})
	sim2._survival_res=supplies
	var eco2 = ECO.new()
	eco2.attach_layout(habitat)
	eco2.setup(sim2)
	var pid: String = str(sim2.state.residents[0].id)
	var plan: Dictionary = sim2.default_board()
	plan["field_search"]={"point_id":row.id,"resident_id":pid}
	eco2.actors[pid].position=source
	sim2.decision_overrides[pid]="assigned"
	eco2.duration=2.25 * float(row.hours) + 0.3
	check(eco2.begin(plan).is_empty(),"short_segment_accepts_valid_order")
	while eco2.running:eco2.advance(0.05)
	check(sim2.state.field_receipt.status=="cargo_not_delivered" and sim2.state.get("field_recovered",{}).is_empty() and not sim2.field_search_spec(plan).is_empty(),"timeout_does_not_generate_or_use_up_sealed_supply")
	print("FIELD SUMMARY | passes=%d failures=%d" % [passes,failures])
	quit(0 if failures==0 else 1)
