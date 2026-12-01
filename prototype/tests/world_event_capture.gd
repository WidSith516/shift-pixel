extends SceneTree
## world_event_capture — 用**当前模型**真跑一次世界事件（两条路各跑一次）
##   ① 对话模型（HakuChat 0.5B）：让模型自己写那句
##   ② 打分器（laya）：模型写不出来时，在几种写法里挑一种
const SIM = preload("res://sim.gd")
const IC = preload("res://inference_client.gd")

func _run(tag: String, configure: Callable) -> void:
	var c = IC.new()
	configure.call(c)
	print("CAP[", tag, "] status=", c.status())
	var sm = SIM.new()
	sm.new_game(20261123)
	sm.set_chat_client(c)
	sm.state.stock["water"] = 0
	sm.state.stock["food"] = 0
	sm.state.reliability = 26
	var t0 := Time.get_ticks_msec()
	sm.execute(sm.default_board())
	var dt := Time.get_ticks_msec() - t0
	var ev: Dictionary = {}
	for e in sm.pending_events():
		if str((e as Dictionary).get("template", "")).begins_with("world_"):
			ev = e
	print("CAP[", tag, "] text=", ev.get("text", "<none>"))
	print("CAP[", tag, "] source=", ev.get("source", ""))
	print("CAP[", tag, "] label=", ev.get("label", ""), " sev=", ev.get("severity", 0.0))
	print("CAP[", tag, "] ms=", dt)


func _initialize() -> void:
	_run("chat", func(c):
		c.configure_chat("C:/Program Files/Python312/python.exe",
			ProjectSettings.globalize_path("res://../tools/chat_sidecar.py")))
	_run("scorer", func(c):
		c.configure_onnx(
			ProjectSettings.globalize_path("res://../research/chinese-jev/.venv-laya/Scripts/python.exe"),
			ProjectSettings.globalize_path("res://../tools/onnx_sidecar.py"),
			ProjectSettings.globalize_path("res://../research/chinese-jev/deploy/laya.dyn.int8.onnx"),
			ProjectSettings.globalize_path("res://../research/chinese-jev/models/CJ-Medical/tokenizer"))
		c.set_transport("local-onnx"))
	quit(0)
