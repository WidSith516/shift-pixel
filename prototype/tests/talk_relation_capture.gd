extends SceneTree
## talk_relation_capture — 笔录顶部的「他对你」与一次往来后的记录
const TW = preload("res://talk_window.gd")

func _initialize() -> void:
	var root := get_root()
	root.size = Vector2i(1000, 760)
	var bg := ColorRect.new()
	bg.color = Color("101820")
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(bg)
	var w = TW.new()
	w.setup({"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.72, "rationalization": 0.40}},
		{"fatigue": 62, "trust": 38, "anger": 55, "sick": true,
		 "last_goal": "把责任推给夜班"}, 0.35,
		["上一段被要求重做班表", "在走廊被当众点名"], null)
	root.add_child(w)
	for i in range(3):
		await process_frame
	w.set_their_view("他对你：他躲着你")
	w._select_family("forceful")
	w._apply("forceful", "威胁")
	for i in range(3):
		await process_frame
	w._select_family("gentle")
	w._apply("gentle", "倾听")
	for i in range(3):
		await process_frame
	await RenderingServer.frame_post_draw
	var img: Image = root.get_texture().get_image()
	print("PAYLOAD talk_relation %s" % Marshalls.raw_to_base64(img.save_png_to_buffer()))
	quit(0)
