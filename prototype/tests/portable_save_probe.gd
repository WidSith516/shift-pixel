extends SceneTree
const SIM=preload("res://sim.gd")
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("SAVE PASS | ",label)
 else:failures.append(label);printerr("SAVE FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var name: String="portable_probe_%d.json" % int(Time.get_ticks_usec())
 var requested: String="user://"+name
 var portable_dir:=ProjectSettings.globalize_path("res://.godot/portable_save_test")
 var a=SIM.new();a.new_game(20261108,[],2);a.portable_save_directory=portable_dir
 a.state["native_decisions"]=[{"resident_id":str(a.state.residents[0].id),"source":"edge_onnx","action_id":"rest"}]
 var error:int=a.save_game(requested,true)
 check(error==OK and FileAccess.file_exists(a.last_save_path),"save_records_actual_existing_path")
 var b=SIM.new();b.portable_save_directory=portable_dir
 var result:int=b.load_game(requested,true)
 check(result==OK and int(b.state.seed)==20261108 and (b.state.get("native_decisions",[]) as Array).size()==1,"load_preserves_seed_and_audit")
 check(str(b.last_save_path)==str(a.last_save_path),"load_reports_same_actual_path")
 var missing: String="user://no_such_explicit_%d.json" % int(Time.get_ticks_usec())
 check(b.load_game(missing)==ERR_FILE_NOT_FOUND,"explicit_missing_path_does_not_silently_recover")
 print("SAVE SUMMARY | failures=",failures.size())
 quit(0 if failures.is_empty() else 1)
