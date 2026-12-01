extends SceneTree
## inference_probe — 可插拔传输 + 延后重试
##   ① 默认 local-template，能出文本，且明确标记 is_model=false
##   ② http 缺端点/密钥时诚实 unavailable，不假装成功
##   ③ 失败的请求入队；retry_pending 会重试，最多 MAX_ATTEMPTS 次后标记 exhausted
##   ④ 队列在成功时被清空
##   ⑤ status() 三种取值正确

const IC = preload("res://inference_client.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("IN PASS | ", label)
	else:
		failures.append(label)
		printerr("IN FAIL | ", label)

func _initialize() -> void:
	# ① 本地
	var c = IC.new()
	check(str(c.status()) == "local-template", "default_status_local")
	var r: Dictionary = c.request("角色：李长治\n防御机制（叠加）：否认(0.70)", "戳穿")
	check(bool(r["ok"]), "local_ok")
	check(str(r["text"]).length() > 0, "local_has_text")
	check(r.has("is_model") and not bool(r["is_model"]), "local_not_a_model")
	check(str(r["text"]).find("离线模板") >= 0, "local_marked_offline")
	check(str(r["text"]).find("否认") >= 0, "local_reacts_to_defense")

	# ② http 未配置
	var c2 = IC.new()
	c2.set_transport("http")
	check(str(c2.status()) == "unavailable", "http_without_key_unavailable")
	var r2: Dictionary = c2.request("x", "安抚")
	check(not bool(r2["ok"]), "http_request_fails_honestly")
	check(str(r2["reason"]).find("不可用") >= 0, "http_reason_explains")
	c2.set_transport("http", "https://example.invalid/v1", "k")
	check(str(c2.status()) == "remote", "http_configured_is_remote")
	var r3: Dictionary = c2.request("x")
	check(not bool(r3["ok"]) and str(r3["reason"]).find("未实现") >= 0,
		"http_not_implemented_is_stated")

	# ③ 延后重试
	var c3 = IC.new()
	c3.set_transport("http")
	check(int(c3.pending_count()) == 0, "queue_starts_empty")
	c3.request_or_defer("p", "施压")
	check(int(c3.pending_count()) == 1, "failure_queued:%d" % c3.pending_count())
	var r4: Dictionary = c3.retry_pending()
	check(int(c3.pending_count()) == 1, "still_pending_after_one_retry")
	check((r4["resolved"] as Array).size() == 0, "nothing_resolved_yet")
	var r5: Dictionary = c3.retry_pending()
	check(int(c3.pending_count()) == 0, "exhausted_after_max")
	check((r5["resolved"] as Array).size() == 1, "exhausted_reported")
	var done: Array = r5["resolved"]
	check(bool((done[0] as Dictionary).get("exhausted", false)), "marked_exhausted")
	check(int(IC.MAX_ATTEMPTS) == 3, "max_attempts_is_3")

	# ④ 成功时清空
	var c4 = IC.new()
	c4.set_transport("http")
	c4.request_or_defer("p", "安抚")
	check(int(c4.pending_count()) == 1, "queued_before_switch")
	c4.set_transport("local")
	var r6: Dictionary = c4.retry_pending()
	check(int(c4.pending_count()) == 0, "cleared_on_success")
	check((r6["resolved"] as Array).size() == 1, "resolved_on_success")
	var d6: Array = r6["resolved"]
	check(not bool((d6[0] as Dictionary).get("exhausted", false)), "success_not_exhausted")

	# ④b local-chat：未配置要如实拒绝；配置后能真的生成一句话
	var cc = IC.new()
	cc.set_transport("local-chat")
	check(str(cc.status()) == "unavailable", "chat_unconfigured_unavailable")
	var g0: Dictionary = cc.generate("你是居民。", "你好。")
	check(not bool(g0["ok"]), "chat_unconfigured_fails")
	var py := ProjectSettings.globalize_path("res://../deliverables/SHIFT_Windows_v0.4/runtime/python.exe")
	if not FileAccess.file_exists(py):
		py = "python"
	var side := ProjectSettings.globalize_path("res://../tools/chat_sidecar.py")
	var gguf := ProjectSettings.globalize_path("res://../deliverables/models_chat/HakuChat-0.5B-CoT-Q4_K_M.gguf")
	cc.configure_chat(py, side)
	check(str(cc.status()) == "local-chat", "chat_configured_status")
	if FileAccess.file_exists(gguf):
		var g1: Dictionary = cc.generate("你是李长治，地下设施的居民。只回一句话，第一人称，不超过20字。", "我听说你昨晚不在岗。", 32, 0.8)
		check(bool(g1["ok"]), "chat_generates:%s" % str(g1.get("reason", "")))
		if bool(g1["ok"]):
			check(str(g1["text"]).length() >= 2, "chat_text_nonempty:%d" % str(g1["text"]).length())
			check(str(g1["text"]).find("Loading model") < 0, "chat_text_no_banner")
	else:
		check(true, "chat_weights_absent_skipped")

	# ⑤ local-onnx：未配置 → unavailable；缺文件 → 如实报错；不冒充模板
	var c5 = IC.new()
	c5.set_transport("local-onnx")
	check(str(c5.status()) == "unavailable", "onnx_unconfigured_unavailable")
	var r7: Dictionary = c5.score_candidates(["a", "b"], "pick", {})
	check(not bool(r7["ok"]), "onnx_unconfigured_fails")
	check(str(r7["reason"]).find("未配置") >= 0, "onnx_reason_says_unconfigured")

	c5.configure_onnx("C:/no/such/python.exe", "C:/no/sidecar.py",
		"C:/no/model.onnx", "C:/no/tok")
	check(str(c5.status()) == "local-onnx", "onnx_configured_status")
	check(str(c5.status()) != "local-template", "onnx_not_masquerading_as_template")

	var r8: Dictionary = c5.score_candidates(["a"], "pick", {})
	check(not bool(r8["ok"]), "onnx_needs_two_candidates")
	check(str(r8["reason"]).find("候选") >= 0, "onnx_says_candidate_shortfall")

	# 已知静态限制被记录在常量里（探测结论：只接受 53 个 token）
	check(int(IC.KNOWN_STATIC_SEQ) == 53, "lagacy_static_seq_remembered:53")
	# 运行时必须指向动态导出（patch_onnx_dynamic.py 的产物）
	check(str(IC.SUPPORTED_MODEL).find("dyn") >= 0,
		"supported_model_is_dynamic:%s" % str(IC.SUPPORTED_MODEL))

	print("IN SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("IN FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
