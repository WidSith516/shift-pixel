extends SceneTree
const SIM=preload("res://sim.gd")
const ECO=preload("res://ecology_runtime.gd")
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("LIVE AI PASS | ",label)
 else:failures.append(label);printerr("LIVE AI FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var s=SIM.new();s.new_game(24680,[],2)
 var pid:=str(s.state.residents[0].id)
 var plan:Dictionary=s.default_board()
 plan.assignments[pid]={"task":"water","approach":"offer"}
 var rest:Dictionary={"ok":true,"source":"edge_onnx","action_id":"rest","audit":{}}
 var accepted:Dictionary=s.apply_native_suggestion(pid,plan,rest)
 var eco=ECO.new();eco.setup(s)
 var errors:Array=eco.begin(plan)
 check(bool(accepted.ok) and errors.is_empty() and eco.actors[pid].action=="rest","accepted_suggestion_reaches_actor")
 var s2=SIM.new();s2.new_game(24680,[],2)
 var plan2:Dictionary=s2.default_board()
 plan2.assignments[pid]={"task":"water","approach":"offer"}
 s2.apply_native_suggestion(pid,plan2,rest)
 plan2.records="audit"
 var eco2=ECO.new();eco2.setup(s2);eco2.begin(plan2)
 check(not s2.decision_overrides.has(pid),"changed_plan_invalidates_old_suggestion")
 var s3=SIM.new();s3.new_game(24680,[],2)
 var plan3:Dictionary=s3.default_board()
 plan3.assignments[pid]={"task":"water","approach":"offer"}
 s3.raise_facility_fault("water","probe")
 var bad:Dictionary=s3.apply_native_suggestion(pid,plan3,{"ok":true,"source":"edge_onnx","action_id":"assigned"})
 check(not bool(bad.ok) and str(bad.reason)=="candidate_no_longer_legal","fault_prevents_illegal_suggestion")
 var fallback:Dictionary=s3.apply_native_suggestion(pid,plan3,{"ok":true,"source":"rule_fallback","action_id":"rest"})
 check(not bool(fallback.ok),"fallback_is_not_recorded_as_model")
 print("LIVE AI SUMMARY | failures=",failures.size())
 quit(0 if failures.is_empty() else 1)
