extends SceneTree
const SHELL=preload("res://game_shell.gd")
var fails:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("AI UI PASS | ",label)
 else:fails.append(label);printerr("AI UI FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var app=SHELL.new()
 app.apply_entry_payload({"world_seed":20261108,"starting_supplies":{"food":24,"water":24,"parts":4}})
 root.add_child(app)
 await process_frame
 await process_frame
 app.test_mode=true
 app._close_modal()
 var pid:=str(app.selected_id)
 check(not pid.is_empty() and app.sim.state.phase=="planning","selected_person_in_planning")
 app._request_native_decision()
 var deadline:=Time.get_ticks_msec()+90000
 while app.native_thread!=null and Time.get_ticks_msec()<deadline:
  app._poll_native_decision()
  await process_frame
 check(app.native_thread==null,"async_request_finishes")
 var records:Array=app.sim.state.get("native_decisions",[])
 check(not records.is_empty() and str(records[-1].get("source",""))=="edge_onnx","real_model_decision_recorded")
 if not records.is_empty():
  var action:=str(records[-1].action_id)
  app._begin_segment()
  check(app.ecology.running and str(app.ecology.actors[pid].action)==action,"ui_model_result_applied_to_live_actor")
 print("AI UI SUMMARY | failures=",fails.size())
 app.queue_free()
 quit(0 if fails.is_empty() else 1)
