extends Control
## Separate phase-two room-graph preview. The v0.3 gameplay entry remains untouched.
const GENERATOR=preload("res://room_graph_generator.gd")
const VALIDATOR=preload("res://room_graph_validator.gd")
const ACTIVE_SCENE="--room-graph-graybox"
const VIEW=preload("res://graybox_3d_view.gd")
var seed_input:SpinBox
var floor_toggle:OptionButton
var route_toggle:CheckButton
var privacy_toggle:CheckButton
var result_box:RichTextLabel
var view
var manifest:Dictionary={}
var generator
var validator
var preview_mode=false
var export_dialog:FileDialog

func _ready() -> void:
 get_window().title="耗竭线 / EXHAUSTION LINE · 双层 PCG 灰盒"
 get_window().min_size=Vector2i(1200,820)
 generator=GENERATOR.new()
 validator=VALIDATOR.new()
 _build_ui()
 _generate()
 if OS.get_cmdline_user_args().has("--smoke-graybox"):
  await get_tree().process_frame
  if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
  print("GRAYBOX_ACCEPT_JSON ",JSON.stringify({"schema":manifest.get("schema",""),"seed":manifest.get("seed_text",""),"major_rooms":manifest.get("major_room_count",0),"diagnostics":manifest.get("diagnostics",[]),"summary":manifest.get("route_summary",{}),"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}))
  if not manifest.get("diagnostics",[]).is_empty():get_tree().quit(1)
  else:get_tree().quit(0)

func _build_ui() -> void:
 var root=VBoxContainer.new();root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT);root.add_theme_constant_override("separation",8);add_child(root)
 var top=HBoxContainer.new();root.add_child(top)
 var title=Label.new();title.text="耗竭线 / EXHAUSTION LINE · 第二阶段 · 双层房间图灰盒";title.add_theme_font_size_override("font_size",22);title.size_flags_horizontal=Control.SIZE_EXPAND_FILL;top.add_child(title)
 top.add_child(_label("非正式建筑灰盒 · 不是美术或规范签核",13,Color("dfbd84")))
 var controls=HBoxContainer.new();controls.add_theme_constant_override("separation",8);root.add_child(controls)
 controls.add_child(_label("Seed",14,Color("a8c8a6")))
 seed_input=SpinBox.new();seed_input.min_value=0;seed_input.max_value=2147483647;seed_input.value=20261108;seed_input.custom_minimum_size.x=160;controls.add_child(seed_input)
 controls.add_child(_button("生成/重抽",_generate))
 controls.add_child(_label("楼层",14,Color("a8c8a6")))
 floor_toggle=OptionButton.new();floor_toggle.add_item("一层 · 公共/活动",1);floor_toggle.add_item("二层 · 私室/门槛",2);floor_toggle.add_item("双层剖切",3);floor_toggle.select(0);floor_toggle.item_selected.connect(_floor_changed);controls.add_child(floor_toggle)
 route_toggle=CheckButton.new();route_toggle.text="公共路线";route_toggle.button_pressed=true;route_toggle.toggled.connect(func(v):view.set_route_overlay(v));controls.add_child(route_toggle)
 privacy_toggle=CheckButton.new();privacy_toggle.text="私域/权限标记";privacy_toggle.button_pressed=true;privacy_toggle.toggled.connect(func(v):view.set_privacy_overlay(v));controls.add_child(privacy_toggle)
 controls.add_child(_button("改造草案（不提交）",_preview_expansion))
 controls.add_child(_button("导出 Seed JSON",_export_manifest))
 view=VIEW.new();view.size_flags_horizontal=Control.SIZE_EXPAND_FILL;view.size_flags_vertical=Control.SIZE_EXPAND_FILL;root.add_child(view)
 var bottom=HBoxContainer.new();bottom.add_theme_constant_override("separation",14);root.add_child(bottom)
 result_box=RichTextLabel.new();result_box.fit_content=true;result_box.scroll_active=false;result_box.size_flags_horizontal=Control.SIZE_EXPAND_FILL;result_box.custom_minimum_size.y=116;bottom.add_child(result_box)
 var note=RichTextLabel.new();note.fit_content=true;note.scroll_active=false;note.custom_minimum_size=Vector2(360,112);note.text="[color=#dfbd84]边界[/color]\n已与v0.3六人单层模拟隔离。房间图通过后仍需接每层导航、角色生成、碰撞/热区和内容审阅。当前检查不是ADA/建筑规范认证。";bottom.add_child(note)
 export_dialog=FileDialog.new();export_dialog.file_mode=FileDialog.FILE_MODE_SAVE_FILE;export_dialog.access=FileDialog.ACCESS_FILESYSTEM;export_dialog.add_filter("*.json ; SHIFT room graph seed manifest");export_dialog.current_file="SHIFT_seed_manifest.json";add_child(export_dialog)
 export_dialog.file_selected.connect(_on_export_selected)

func _label(text:String,size:int,color:Color) -> Label:
 var label=Label.new();label.text=text;label.add_theme_font_size_override("font_size",size);label.add_theme_color_override("font_color",color);return label
func _button(text:String,callback:Callable) -> Button:
 var button=Button.new();button.text=text;button.pressed.connect(callback);return button

func _generate() -> void:
 manifest=generator.generate_versioned(int(seed_input.value),false)
 _show_manifest()
 view.draw_graph(manifest)
 floor_toggle.select(2 if floor_toggle.selected==2 else 0)
 view.set_floor(1 if floor_toggle.selected!=1 else 2,floor_toggle.selected!=2)

func _floor_changed(index:int) -> void:
 match index:
  0:view.set_floor(1,true)
  1:view.set_floor(2,true)
  _:view.set_floor(1,false)

func _show_manifest() -> void:
 var summary:Dictionary=manifest.get("route_summary",{})
 var issues:Array=manifest.get("diagnostics",[])
 var lines=["[b]Schema[/b] "+str(manifest.get("schema",""))+" / "+str(manifest.get("generator_version","")),"[b]Seed[/b] "+str(manifest.get("seed_text","")),"[b]主要房间[/b] "+str(summary.get("room_count",manifest.get("major_room_count","?")))+" / 20 · 私室 "+str(summary.get("private_room_count","?"))+" / 8 · 前厅 "+str(summary.get("threshold_count","?"))+" / 4","[b]一端合法可达[/b] "+str(summary.get("entrance_reachable_public_rooms","?"))+" / "+str(summary.get("public_room_total","?"))+" · A楼梯封闭后 "+("PASS" if summary.get("all_public_rooms_reachable_with_stair_a_closed",false) else "FAIL")+" · B楼梯封闭后 "+("PASS" if summary.get("all_public_rooms_reachable_with_stair_b_closed",false) else "FAIL")]
 if issues.is_empty():lines.append("[color=#a8c8a6][b]验证通过[/b][/color] · 未发现硬约束错误")
 else:lines.append("[color=#e1a28f][b]已拒绝此Seed[/b][/color] · "+" / ".join(issues))
 if manifest.get("expansion",{}).get("status","")=="preview_only":lines.append("[color=#dfbd84]改造草案[/color] · "+str(manifest.expansion.get("event_id",""))+" · 未提交")
 result_box.text="\n".join(lines)

func _preview_expansion() -> void:
 manifest=generator.preview_alteration(manifest,"event_maintenance_wait_backlog",1)
 _show_manifest()
 view.draw_graph(manifest)

func _export_manifest() -> void:
 export_dialog.popup_centered_ratio(.72)
func _on_export_selected(path:String) -> void:
 var file=FileAccess.open(path,FileAccess.WRITE)
 if file==null:
  result_box.text+="\n[color=#e1a28f]导出失败："+error_string(FileAccess.get_open_error())+"[/color]"
  return
 file.store_string(validator.canonical_json(manifest))
 file.close()
 result_box.text+="\n[color=#a8c8a6]已导出："+path+"[/color]"
