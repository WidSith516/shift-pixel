extends SceneTree
## talk_qwen_capture — 用 1.5B 走一遍真实对话窗（人物卡 + 回声门禁）
## 只用于出证据，不进回归：需要本机有权重。
const TW = preload("res://talk_window.gd")
const IC = preload("res://inference_client.gd")

func _initialize() -> void:
	# 侧车支持 SHIFT_CHAT_MODEL，这样不用改包也能换模型
	OS.set_environment("SHIFT_CHAT_MODEL",
		"D:/shift-pixel/deliverables/models_chat/qwen2.5-1.5b-instruct-q4_k_m.gguf")
	var c = IC.new()
	c.configure_chat("C:/Program Files/Python312/python.exe",
		ProjectSettings.globalize_path("res://../tools/chat_sidecar.py"))
	print("CAP status=", c.status())

	var w = TW.new()
	w.setup({"id": "resident_05", "name": "岑舟", "goal": "确认门到底锁没锁",
		"tension": "有人在夜里走过走廊", "diagnosis": "过度警觉", "severity": 0.71,
		"defenses": {"projection": 0.66, "denial": 0.31}},
		{"fatigue": 38, "trust": 18, "anger": 44, "sick": false,
		 "last_goal": "夜里起来看了两次门"},
		0.18, ["昨夜听见门响，起来看了两次", "他数过在册的人，比名单多一个"], c)
	get_root().add_child(w)
	for i in range(4):
		await process_frame
	for pick in [["gentle", "倾听"], ["defense", "戳穿"], ["forceful", "威胁"]]:
		w._select_family(str(pick[0]))
		w._apply(str(pick[0]), str(pick[1]))
		for i in range(3):
			await process_frame
		var t: Dictionary = w.last_turn()
		print("CAP ", pick[1], " | ", t.get("reply", ""), " | ", t.get("source", ""))
	quit(0)
