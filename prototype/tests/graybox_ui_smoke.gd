extends SceneTree
var failures:Array=[]
var results:Dictionary={}
func check(ok:bool,key:String)->void:
 results[key]=ok
 if not ok:failures.append(key)
 print("GRAYBOX_UI ",key,"=",ok)
func _initialize()->void:
 call_deferred("run")
func run()->void:
 var packed:PackedScene=load("res://room_graph_graybox.tscn")
 check(packed!=null,"packed_scene_loads")
 if packed==null:quit(1);return
 var app=packed.instantiate()
 root.add_child(app)
 for _i in range(5):await process_frame
 check(app.manifest.get("valid",false),"seed_manifest_valid")
 check(app.view!=null and app.view.manifest.get("rooms",[]).size()==24,"renderer_receives_24_rooms")
 if app.view!=null:
  app._floor_changed(1)
  check(app.view.active_floor==2 and app.view.slice_mode,"floor_2_slice_control")
  app._floor_changed(2)
  check(not app.view.slice_mode,"two_floor_cutaway_control")
  app._generate()
  check(app.manifest.get("seed_text","")=="20261108","seed_control_determinism")
 if DisplayServer.get_name()!="headless":await RenderingServer.frame_post_draw
 if DisplayServer.get_name()!="headless":
  var image:Image=root.get_viewport().get_texture().get_image()
  print("GRAYBOX_PNG_BEGIN")
  print(Marshalls.raw_to_base64(image.save_png_to_buffer()))
  print("GRAYBOX_PNG_END")
 print("GRAYBOX_UI_JSON ",JSON.stringify({"checks":results,"failures":failures,"renderer":RenderingServer.get_current_rendering_method(),"display":DisplayServer.get_name()}))
 quit(1 if not failures.is_empty() else 0)
