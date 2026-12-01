extends SceneTree
## scene_capture — 完整组装（人物+说话方式+处境+身边）在真实对话窗里跑 4 人 × 3 应对。
## 输出供 Python 统计通过率与口癖命中率；不进回归（需要本机有权重）。
const TW = preload("res://talk_window.gd")
const IC = preload("res://inference_client.gd")
const SS = preload("res://speech_style.gd")

var client = null

func _actors() -> Array:
	return [
		{"id": "r1", "name": "李长治", "diagnosis": "社交回避", "goal": "把班表换掉",
			"goal_current": "先把水弄回来", "tension": "被点名时说不出话",
			"defenses": {"denial": 0.72}},
		{"id": "r2", "name": "岑舟", "diagnosis": "过度警觉", "goal": "确认门到底锁没锁",
			"tension": "有人在夜里走过走廊", "defenses": {"projection": 0.66}},
		{"id": "r3", "name": "林遥", "diagnosis": "依恋焦虑", "goal": "别让这班人散掉",
			"tension": "没人跟她说话的时候", "defenses": {"rationalization": 0.58}},
		{"id": "r4", "name": "胡无咎", "diagnosis": "情感麻木", "goal": "别再被叫去核记录",
			"tension": "有人念他的编号", "defenses": {"avoidance": 0.70}},
	]

func _world() -> Dictionary:
	return {"stock": {"water": 0, "food": 4}, "pollution": 62, "reliability": 26,
		"order": 74, "scrutiny": 30,
		"present": [{"name": "林遥", "relation": "还算说得来", "state": "一脸疲色"},
			{"name": "岑舟", "relation": "不太对付", "state": "在生气"}]}

func _initialize() -> void:
	OS.set_environment("SHIFT_CHAT_MODEL",
		"D:/shift-pixel/deliverables/models_chat/qwen2.5-1.5b-instruct-q4_k_m.gguf")
	client = IC.new()
	client.configure_chat("C:/Program Files/Python312/python.exe",
		ProjectSettings.globalize_path("res://../tools/chat_sidecar.py"))
	print("SCENE status=", client.status())
	var moves := [["gentle", "倾听"], ["defense", "戳穿"], ["forceful", "威胁"]]
	for a in _actors():
		for m in moves:
			var w = TW.new()
			w.setup(a, {"fatigue": 60, "anger": 52, "sick": false, "trust": 40},
				0.35, ["上一段被要求重做班表"], client, _world())
			get_root().add_child(w)
			for i in range(3):
				await process_frame
			w._select_family(str(m[0]))
			w._apply(str(m[0]), str(m[1]))
			for i in range(2):
				await process_frame
			var t: Dictionary = w.last_turn()
			var style := SS.resolve(a)
			var reply := str(t.get("reply", ""))
			print("SCENE|%s|%s|%s|%d|%s" % [str(a["name"]), str(m[1]),
				str(t.get("source", "")), SS.tics_hit(style, reply), reply])
			w.queue_free()
			await process_frame
	quit(0)
