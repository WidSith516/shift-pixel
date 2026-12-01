extends RefCounted
## Release acceptance from the default game entry with --smoke-dual.
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("PACK DUAL PASS | ",label)
 else:failures.append(label);printerr("PACK DUAL FAIL | ",label)
func run(app) -> void:
 app.test_mode=true
 app._close_modal()
 var pid:=str(app.selected_id)
 var client=app._make_client()
 check(client!=null and client.can_score() and client.can_generate(),"extracted_runtime_both_models_configured")
 app._request_native_decision()
 var deadline:=Time.get_ticks_msec()+120000
 while app.native_thread!=null and Time.get_ticks_msec()<deadline:
  app._poll_native_decision()
  await app.get_tree().process_frame
 var rows:Array=app.sim.state.get("native_decisions",[])
 check(not rows.is_empty() and str(rows[-1].get("source",""))=="edge_onnx","extracted_laya_real_decision")
 if not rows.is_empty():
  var action:=str(rows[-1].action_id)
  app._begin_segment()
  check(app.ecology.running and str(app.ecology.actors[pid].action)==action,"extracted_decision_enters_actor")
  app.ecology.finish()
 else:
  check(false,"extracted_decision_enters_actor")
 var dialogue:Dictionary=client.generate_params("你是设施居民，只根据已知情况简短回答。","设备故障，我们应该怎么办？",{"max_tokens":32,"temp":0.2,"seed":42})
 check(bool(dialogue.get("ok",false)) and str(dialogue.get("model","")).begins_with("qwen2.5-1.5b"),"extracted_qwen_generates")
 var actor:Dictionary=app.sim.state.residents[0]
 var talk=preload("res://talk_window.gd").new()
 talk.setup(actor,{"fatigue":int(actor.get("fatigue",0)),"trust":int(actor.get("trust",0))},0.2,[],client)
 app.add_child(talk)
 await app.get_tree().process_frame
 talk.set_animate(false)
 var before_talk_sent:int=int(client.sent)
 talk._apply("gentle","倾听")
 var turn:Dictionary=talk.last_turn()
 check(int(client.sent)>before_talk_sent and not str(turn.get("reply","")).is_empty(),"extracted_dialogue_window_calls_model")
 talk.queue_free()
 var before_event_sent:int=int(client.sent)
 var event:Dictionary=preload("res://world_event_gen.gd").compose("water",str(actor.get("name","居民")),"","净水间",client)
 check(int(client.sent)>before_event_sent and not str(event.get("text","")).is_empty() and not str(event.get("source","")).is_empty(),"extracted_world_event_calls_model_or_fallback")
 print("PACK DUAL EVENT | ",JSON.stringify(event))
 print("PACK DUAL DEVICE | ",JSON.stringify({"available_devices":dialogue.get("available_devices",[]),"gpu_attempted":dialogue.get("gpu_attempted",false),"gpu_fallback":dialogue.get("gpu_fallback",false)}))
 if app.sim.state.phase=="review":
  var save_path := "user://dual_acceptance_%d.json" % int(Time.get_ticks_usec())
  var acceptance_dir := OS.get_environment("SHIFT_ACCEPTANCE_PORTABLE_DIR")
  if not acceptance_dir.is_empty():app.sim.portable_save_directory=acceptance_dir
  var save_error: int = app.sim.save_game(save_path, true)
  print("PACK DUAL SAVE | preferred=",ProjectSettings.globalize_path(save_path)," actual=",app.sim.last_save_path," error=",save_error)
  check(save_error==OK,"extracted_user_data_save_or_portable_fallback")
  var restored=preload("res://sim.gd").new()
  if not acceptance_dir.is_empty():restored.portable_save_directory=acceptance_dir
  var load_error: int = restored.load_game(save_path, true) if save_error==OK else ERR_FILE_NOT_FOUND
  check(load_error==OK and int(restored.state.get("turn",-1))==int(app.sim.state.turn) and (restored.state.get("native_decisions",[]) as Array).size()>0,"extracted_save_load_preserves_model_audit")
  app._request_summary_draft()
  deadline=Time.get_ticks_msec()+120000
  while app.summary_thread!=null and Time.get_ticks_msec()<deadline:
   app._poll_summary_draft()
   await app.get_tree().process_frame
  check(app.sim.state.reports.any(func(r):return str(r.get("kind",""))=="handover_draft"),"extracted_qwen_summary_visible")
 else:check(false,"extracted_qwen_summary_visible")
 print("PACK DUAL SUMMARY | failures=",failures.size())
 var tree=app.get_tree()
 tree.call_deferred("quit",0 if failures.is_empty() else 1)
 app.queue_free()
