extends SceneTree
## Export a real world-change fixture for the charted AI/world evidence page.
const SIM=preload("res://sim.gd")
const HAB=preload("res://pcg_habitat.gd")
const ECO=preload("res://ecology_runtime.gd")
const BRIDGE=preload("res://edge_ai_bridge.gd")
func _initialize()->void:call_deferred("run")
func _actor_view(a:Dictionary)->Dictionary:
 return {"station":str(a.get("station","")),"status":str(a.get("status","")),"action":str(a.get("action","")),"label":str(a.get("label","")),"target":[float(a.get("target",Vector2.ZERO).x),float(a.get("target",Vector2.ZERO).y)]}
func _event_view(e:Dictionary)->Dictionary:
 return {"kind":str(e.get("kind","")),"text":str(e.get("text","")),"station":str(e.get("station","")),"time":float(e.get("time",0.0)),"people":e.get("people",[])}
func _candidate_view(c:Dictionary)->Dictionary:
 return {"id":str(c.get("id","")),"legal":bool(c.get("legal",false)),"score":float(c.get("score",0.0)),"blocked_by":str(c.get("blocked_by",""))}
func run()->void:
 var sm=SIM.new()
 var h=HAB.new()
 h.setup(20261108)
 sm._layout_override=h
 sm.new_game(20261108,[],2)
 var eco=ECO.new();eco.attach_layout(h);eco.setup(sm)
 var maint_id:=str(sm.state.residents[0].id)
 var water_id:=str(sm.state.residents[1].id)
 var board:Dictionary=sm.default_board()
 board.assignments[maint_id]={"task":"maintenance","approach":"offer"}
 board.assignments[water_id]={"task":"water","approach":"offer"}
 for p in sm.state.residents:sm.decision_overrides[str(p.id)]="assigned"
 eco.begin(board)
 var candidates_before:Array=sm.decision_candidates(water_id,{"task":"water","approach":"offer"},board)
 var observable_before:Dictionary={"fatigue_band":2,"wellness_band":0,"unmet_band":0,"environment":{"pollution_band":0,"blocked":false,"facility_fault":false,"resource_shortage":"none"},"public_goal":""}
 var bridge=BRIDGE.new()
 var root:=ProjectSettings.globalize_path("res://../deliverables/SHIFT_Windows_v0.4")
 bridge.setup(root.path_join("runtime/python.exe"),root.path_join("tools/onnx_sidecar.py"),ProjectSettings.globalize_path("res://../research/chinese-jev/deploy/laya.dyn.int8.onnx"),root.path_join("models/tokenizer"))
 var model_before:Dictionary=bridge.choose(candidates_before,observable_before,20261108,water_id)
 var before_actor:Dictionary=_actor_view(eco.actors[water_id])
 var before_summary:Dictionary=sm.environment_public_summary().duplicate(true)
 var before_revision:=int(sm.state.environment_revision)
 var raised:Dictionary=sm.raise_facility_fault("water","chart_fixture",20)
 eco.advance(0.05)
 var after_actor:Dictionary=_actor_view(eco.actors[water_id])
 var candidates_after:Array=sm.decision_candidates(water_id,{"task":"water","approach":"offer"},board)
 var after_summary:Dictionary=sm.environment_public_summary().duplicate(true)
 var fault_events:Array=[]
 for e in eco.events:
  if str(e.get("kind","")) in ["facility_fault","replan"]:fault_events.append(_event_view(e))
 var updates:Array=[]
 for u in sm.public_goal_updates():updates.append(u.duplicate(true))
 for i in range(1000):
  if not eco.running:break
  eco.advance(0.05)
 var final_summary:Dictionary=sm.environment_public_summary()
 var debug:Array=sm.state.get("debug_events",[])
 var outputs:Dictionary=debug[-1].get("outputs",{}) if not debug.is_empty() else {}
 var final_events:Array=[]
 for e in sm.environment_events():final_events.append(e.duplicate(true))
 var report:Dictionary={
  "schema":"SHIFT-world-change-evidence-v0.6",
  "seed":20261108,
  "fixture":"water_facility_fault_mid_segment",
  "player_visible":{
   "fault_notice":str(fault_events[0].get("text","")) if not fault_events.is_empty() else "",
   "replan_notice":str(fault_events[1].get("text","")) if fault_events.size()>1 else "",
   "restore_notice":sm.latest_public_environment_notice(),
   "goal_updates":updates,
   "no_fake_water_output":int(outputs.get("water",0))==0
  },
  "before":{"environment":before_summary,"actor":before_actor,"candidates":candidates_before.map(_candidate_view),"model":model_before,"revision":before_revision},
  "fault":{"raised":raised,"environment":after_summary,"actor":after_actor,"candidates":candidates_after.map(_candidate_view),"events":fault_events},
  "after_restore":{"environment":final_summary,"environment_events":final_events,"outputs":outputs,"actor":_actor_view(eco.actors[water_id])}
 }
 var path:=ProjectSettings.globalize_path("res://../deliverables/AI_WORLD_CHANGE_EVIDENCE_v0.6.json")
 var file=FileAccess.open(path,FileAccess.WRITE)
 if file!=null:file.store_string(JSON.stringify(report,"  "));file.close()
 print("WORLD EVIDENCE JSON ",JSON.stringify(report))
 quit(0 if file!=null else 1)
