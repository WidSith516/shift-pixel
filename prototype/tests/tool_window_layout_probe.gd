extends SceneTree
## Focused workspace probe: main scene remains visible while three non-modal tool windows coexist.
const SHELL=preload("res://game_shell.gd")
var passes:=0
var failures:Array=[]
func check(ok:bool,label:String)->void:
	if ok:passes+=1
	else:failures.append(label);printerr("TW FAIL | ",label)
	if ok:print("TW PASS | ",label)
func _initialize()->void:
	call_deferred("run")
func run()->void:
	var sh=SHELL.new();root.add_child(sh);await process_frame
	sh._close_modal();await process_frame
	check(sh.tool_layer!=null,"tool_layer_exists")
	check(sh.main_tabs!=null and sh.world!=null,"main_scene_still_exists")
	check(not sh.main_tabs.tabs_visible,"value_desk_is_only_visible_page")
	sh._show_toolbox_window();await process_frame
	sh._show_resident_inspector();await process_frame
	sh._show_event_tool();await process_frame
	check(sh.tool_windows.size()==3,"three_windows_coexist")
	check(sh.modal==null,"non_modal_windows_do_not_use_modal")
	check(not sh.ecology.paused,"tool_windows_do_not_pause_world")
	sh._show_report_tool();await process_frame
	check(sh.tool_windows.size()==3,"fourth_window_is_capped")
	sh._close_top_tool_window();await process_frame
	check(sh.tool_windows.size()==2,"esc_equivalent_closes_top_window")
	var first=sh.tool_windows[0]
	first.position=Vector2(300,140);first.size=Vector2(500,380)
	var id:=str(first.get_meta("tool_id",""));sh._close_tool_window(first);await process_frame
	sh._tool_window(id,"恢复测试",Vector2(10,10),Vector2(460,300),func(_c):pass);await process_frame
	var restored=sh.tool_windows[-1]
	check(absf(restored.position.x-300.0)<2.0 and absf(restored.size.x-500.0)<2.0,"window_position_size_remembered")
	print("TW SUMMARY | passes=%d failures=%d"%[passes,failures.size()])
	quit(0 if failures.is_empty() else 1)
