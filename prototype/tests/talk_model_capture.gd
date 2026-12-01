extends SceneTree
const TW = preload("res://talk_window.gd")
const IC = preload("res://inference_client.gd")
func _initialize() -> void:
	var root := get_root()
	var bg := ColorRect.new()
	bg.color = Color("101820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)

	var c = IC.new()
	var model := ProjectSettings.globalize_path("res://../research/chinese-jev/deploy/laya.dyn.int8.onnx")
	var py := ProjectSettings.globalize_path("res://../research/chinese-jev/.venv-laya/Scripts/python.exe")
	var side := ProjectSettings.globalize_path("res://../tools/onnx_sidecar.py")
	var tok := ProjectSettings.globalize_path("res://../research/chinese-jev/models/CJ-Medical/tokenizer")
	c.configure_onnx(py, side, model, tok)
	c.set_transport("local-onnx")
	print("CLIENT status=", c.status())

	var w = TW.new()
	w.setup({"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.72, "rationalization": 0.40}},
		{"fatigue": 62, "trust": 38, "anger": 55, "sick": true,
		 "last_goal": "把责任推给夜班"}, 0.35,
		["上一段被要求重做班表", "在走廊被当众点名"], c)
	root.add_child(w)
	for i in range(3):
		await process_frame
	w._select_family("defense")
	w._apply("defense", "戳穿")
	w._apply("gentle", "倾听")
	print("TURN source=", str(w.last_turn().get("source", "")))
	print("TURN reply=", str(w.last_turn().get("reply", "")).substr(0, 60))
	for i in range(6):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print("PAYLOAD talk_model %s" % Marshalls.raw_to_base64(img.save_png_to_buffer()))
	quit(0)
