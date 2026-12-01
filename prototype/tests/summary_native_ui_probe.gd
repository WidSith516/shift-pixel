extends SceneTree
const SHELL=preload("res://game_shell.gd")
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("SUMMARY PASS | ",label)
 else:failures.append(label);printerr("SUMMARY FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var app=SHELL.new()
 app.apply_entry_payload({"world_seed":20261108,"starting_supplies":{"food":24,"water":24,"parts":4}})
 root.add_child(app)
 await process_frame
 await process_frame
 app.test_mode=true
 app._close_modal()
 var result:Dictionary=app.sim.execute(app.board)
 check(bool(result.get("ok",false)) and app.sim.state.phase=="review","real_segment_enters_review")
 var count_before:int=app.sim.state.reports.size()
 app._request_summary_draft()
 check(app.summary_thread!=null,"draft_starts_background_thread")
 var deadline:=Time.get_ticks_msec()+100000
 while app.summary_thread!=null and Time.get_ticks_msec()<deadline:
  app._poll_summary_draft()
  await process_frame
 check(app.summary_thread==null,"draft_completes")
 var found:=false
 for report in app.sim.state.reports:
  if str(report.get("kind",""))=="handover_draft" and not str(report.get("text","")).is_empty():found=true
 check(found and app.sim.state.reports.size()==count_before+1,"qwen_draft_added_with_source")
 print("SUMMARY RESULT | failures=",failures.size())
 app.queue_free()
 quit(0 if failures.is_empty() else 1)
