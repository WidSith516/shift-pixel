extends SceneTree
func _initialize()->void:
 var probe_id:=str(Time.get_ticks_usec())
 for path in ["user://dir_probe_"+probe_id+".txt", "C:/Users/admin/AppData/Roaming/ExhaustionLinePrototype/abs_probe_"+probe_id+".txt", "res://.godot/dir_probe_"+probe_id+".txt"]:
  var f:=FileAccess.open(path,FileAccess.WRITE)
  print("DIR PROBE | path=",ProjectSettings.globalize_path(path)," opened=",f!=null," error=",FileAccess.get_open_error())
  if f!=null:f.store_string("probe");f.close()
 quit()
