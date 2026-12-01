extends SceneTree
const CLIENT=preload("res://inference_client.gd")
const TALK=preload("res://talk_window.gd")
const EVENT=preload("res://world_event_gen.gd")
var failures:Array=[]
func check(ok:bool,label:String)->void:
 if ok:print("QWEN PASS | ",label)
 else:failures.append(label);printerr("QWEN FAIL | ",label)
func _initialize()->void:call_deferred("run")
func run()->void:
 var root_dir:=ProjectSettings.globalize_path("res://..")
 var client=CLIENT.new()
 client.configure_chat(root_dir.path_join("deliverables/SHIFT_Windows_v0.4/runtime/python.exe"),root_dir.path_join("tools/chat_sidecar.py"))
 client.configure_onnx(root_dir.path_join("deliverables/SHIFT_Windows_v0.4/runtime/python.exe"),root_dir.path_join("tools/onnx_sidecar.py"),root_dir.path_join("research/chinese-jev/deploy/laya.dyn.int8.onnx"),root_dir.path_join("deliverables/SHIFT_Windows_v0.4/models/tokenizer"))
 client.set_transport("local-onnx")
 check(client.can_generate() and client.can_score(),"both_capabilities_configured")
 var direct:Dictionary=client.generate_params("你是居民，简短回答。","净水设备故障，怎么办？",{"max_tokens":24,"temp":0.2,"seed":42})
 check(bool(direct.get("ok",false)) and str(direct.get("model","")).begins_with("qwen2.5-1.5b"),"selected_qwen_weight_actually_loaded")
 var actor:Dictionary={"id":"r1","name":"李长治","goal":"把班表换掉","tension":"被点名时说不出话","diagnosis":"回避型人格","severity":0.62,"defenses":{"denial":0.72,"rationalization":0.4}}
 var window=TALK.new();window.setup(actor,{"fatigue":40,"trust":40},0.2,[],client)
 root.add_child(window)
 await process_frame
 window._apply("forceful","施压")
 var turn:Dictionary=window.last_turn()
 check(bool(turn.get("is_model",false)) and str(turn.get("source","")).contains("本地对话模型"),"qwen_drives_actual_talk_window")
 var event:Dictionary=EVENT.compose("water","李长治","","净水间",client)
 check(not str(event.get("text","")).is_empty() and not str(event.get("source","")).is_empty(),"event_produces_attributed_text_or_explicit_fallback")
 print("QWEN EVENT | ",JSON.stringify(event))
 print("QWEN SUMMARY | failures=",failures.size())
 window.queue_free()
 quit(0 if failures.is_empty() else 1)
