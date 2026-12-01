extends SceneTree
## AI native end-to-end: real ONNX weight ranks only legal NPC candidates.
const SIM=preload("res://sim.gd")
const HAB=preload("res://pcg_habitat.gd")
const BRIDGE=preload("res://edge_ai_bridge.gd")
var passes:=0
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:passes+=1;print("NATIVE PASS | ",label)
 else:failures.append(label);printerr("NATIVE FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var root:=ProjectSettings.globalize_path("res://../deliverables/SHIFT_Windows_v0.4")
 var py:=root.path_join("runtime/python.exe")
 var side:=root.path_join("tools/onnx_sidecar.py")
 var model:=ProjectSettings.globalize_path("res://../research/chinese-jev/deploy/laya.dyn.int8.onnx")
 var tok:=root.path_join("models/tokenizer")
 var bridge=BRIDGE.new()
 check(bridge.setup(py,side,model,tok),"native_bridge_configures_from_pack_runtime")
 check(bridge.native_ready(),"native_bridge_reports_real_onnx_transport")
 var sm=SIM.new();sm.new_game(20261108,[],2)
 var person:Dictionary=sm.state.residents[0]
 var board:Dictionary=sm.default_board()
 var pid:=str(person.id)
 var candidates:Array=sm.decision_candidates(pid,{"task":"maintenance","approach":"offer"},board)
 var observable:Dictionary={"fatigue_band":2,"wellness_band":0,"unmet_band":0,"environment":{"pollution_band":0,"blocked":false,"facility_fault":false,"resource_shortage":"none"},"public_goal":str(person.get("goal_public",""))}
 var first:Dictionary=bridge.choose(candidates,observable,20261108,pid)
 check(bool(first.ok) and str(first.source)=="edge_onnx","native_weight_returns_legal_candidate_proposal")
 var legal_ids:Array=[]
 for c in candidates:
  if bool(c.legal):legal_ids.append(str(c.id))
 check(legal_ids.has(str(first.action_id)),"native_output_stays_inside_rule_legal_candidates")
 check(bool(first.audit.enabled) and int(first.audit.seed)==20261108 and first.audit.has("logits") and int(first.audit.n_tokens)>0,"native_result_contains_auditable_seed_logits_and_token_count")
 var second:Dictionary=bridge.choose(candidates,observable,20261108,pid)
 check(str(first.action_id)==str(second.action_id) and JSON.stringify(first.logits)==JSON.stringify(second.logits),"same_seed_native_score_replays_identically")
 var fallback=BRIDGE.new()
 var fallback_result:Dictionary=fallback.choose(candidates,observable,20261108,pid)
 check(bool(fallback_result.ok) and str(fallback_result.source)=="rule_fallback" and legal_ids.has(str(fallback_result.action_id)),"missing_native_runtime_falls_back_to_rules")
 var blocked_candidates:Array=[]
 for c in candidates:
  var copy:Dictionary=c.duplicate(true)
  if str(copy.id)=="assigned":copy.legal=false
  blocked_candidates.append(copy)
 var blocked_result:Dictionary=bridge.choose(blocked_candidates,observable,20261108,pid)
 check(str(blocked_result.action_id)!="assigned","native_bridge_cannot_restore_illegal_candidate")
 var h=HAB.new()
 check(h.setup(20261108),"native_gameplay_layout_ready")
 var gameplay=SIM.new();gameplay._layout_override=h;gameplay.new_game(20261108,[],2)
 var gp_id:=str(gameplay.state.residents[0].id)
 var gp_board:Dictionary=gameplay.default_board()
 var gp_assignment:Dictionary=gameplay.effective_assignment(gp_id,gp_board)
 var gp_candidates:Array=gameplay.decision_candidates(gp_id,gp_assignment,gp_board)
 var gp_observable:Dictionary=gameplay.observable_npc_state(gp_id,gp_assignment,gp_board,{"blocked":false,"locked_target":false},{})
 var gp_suggestion:Dictionary=bridge.choose(gp_candidates,gp_observable,20261108,gp_id)
 var accepted:Dictionary=gameplay.apply_native_suggestion(gp_id,gp_board,gp_suggestion)
 var eco=preload("res://ecology_runtime.gd").new();eco.attach_layout(h);eco.setup(gameplay)
 var begin_errors:Array=eco.begin(gp_board)
 check(bool(accepted.get("ok",false)) and begin_errors.is_empty() and str(eco.actors[gp_id].action)==str(gp_suggestion.get("action_id","")),"real_native_proposal_changes_live_actor_action")
 check((gameplay.state.get("native_decisions",[]) as Array).size()==1,"accepted_native_action_has_audit_record")
 print("NATIVE SUMMARY | passes=%d failures=%d"%[passes,failures.size()])
 quit(0 if failures.is_empty() else 1)
