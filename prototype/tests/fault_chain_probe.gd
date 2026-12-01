extends SceneTree
## 真实运行时故障链：权威事件 → 受影响 NPC 合法改派 → 维护修复 → 回执。
const SIM=preload("res://sim.gd")
const HAB=preload("res://pcg_habitat.gd")
const ECO=preload("res://ecology_runtime.gd")
var passes:=0
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:passes+=1;print("FAULT PASS | ",label)
 else:failures.append(label);printerr("FAULT FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var sm=SIM.new()
 var h=HAB.new()
 check(h.setup(20261108),"habitat_ready")
 sm._layout_override=h
 sm.new_game(20261108,[],2)
 var eco=ECO.new();eco.attach_layout(h);eco.setup(sm)
 var maint_id:=str(sm.state.residents[0].id)
 var water_id:=str(sm.state.residents[1].id)
 var board:Dictionary=sm.default_board()
 board.assignments[maint_id]={"task":"maintenance","approach":"offer"}
 board.assignments[water_id]={"task":"water","approach":"offer"}
 for p in sm.state.residents:
  sm.decision_overrides[str(p.id)]="assigned"
 check(eco.begin(board).is_empty(),"runtime_begin_accepts_legal_plan")
 var before_revision:=int(sm.state.environment_revision)
 var raised:Dictionary=sm.raise_facility_fault("water","runtime_probe",20)
 check(bool(raised.changed) and bool(sm.environment_public_summary().facility_fault) and int(sm.state.environment_revision)==before_revision+1,"fault_writes_authoritative_environment_event")
 eco.advance(0.05)
 var water_actor:Dictionary=eco.actors[water_id]
 check(eco.events.any(func(e):return str(e.kind)=="facility_fault"),"fault_reaches_public_scene_event")
 check(eco.replan_events.any(func(e):return str(e.reason).contains("facility_fault") and str(e.resident_id)==water_id),"fault_replans_affected_npc_with_causal_reason")
 check(str(water_actor.station)!="water" or str(water_actor.status)=="blocked","fault_cannot_continue_into_failed_facility")
 var save_path:=ProjectSettings.globalize_path("res://.godot/fault_chain_save.json")
 var clone=SIM.new()
 var save_error:=sm.save_game(save_path)
 var load_error:=clone.load_game(save_path)
 var save_ok:=save_error==OK and load_error==OK
 check(save_ok and (clone.state.get("facility_faults",{}) as Dictionary).has("water") and (clone.environment_events().any(func(e):return str(e.kind)=="facility_fault")),"active_fault_persists_through_save_load")
 for i in range(1000):
  if not eco.running:break
  eco.advance(0.05)
 check(not eco.running,"fault_segment_reaches_settlement")
 check((sm.state.get("facility_faults",{}) as Dictionary).is_empty(),"completed_maintenance_resolves_active_fault")
 check(sm.environment_events().any(func(e):return str(e.kind)=="facility_fault_resolved"),"fault_resolution_is_recorded")
 check((sm.state.get("replan_events",[]) as Array).size()>0 and (sm.state.get("goal_updates",[]) as Array).size()>0,"fault_chain_persists_replan_and_public_goal")
 check(not sm.environment_public_summary().facility_fault,"resolved_fault_is_not_still_publicly_active")
 print("FAULT SUMMARY | passes=%d failures=%d"%[passes,failures.size()])
 quit(0 if failures.is_empty() else 1)
