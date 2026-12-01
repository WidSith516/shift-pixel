extends SceneTree
## talk_reveal_probe — 实机那条路径：等待点 → 逐字 → 标点停顿 → 落地
##
## 无头环境里 talk_window 默认走同步（探针要能立刻读到记录），
## 所以这里先 set_animate(true) 再手动推 _process，验的就是实机那一套：
##   ① 按下手段后只写管理者那一行，对方那行先是"他在斟酌…"（不是空白，也不是假回话）
##   ② 等待点的点数会变（不是静态三个点）
##   ③ 子线程回话后，正文逐字出现，且**任何时刻都是整句的前缀**
##   ④ 推够时间后逐字结束、正文等于整句、队列清空（不漏线程、不留残影）
##   ⑤ 生成失败时也走完同一套：兜底句上屏，来源写明原因
##
## 注意：一次 _process 的 delta 不能太大，否则逐字会被一帧走完（那是真实行为，
## 但那样就测不到"中间态"了）。这里固定 0.05s/帧。

const TW = preload("res://talk_window.gd")


class Stub:
	var text := "我不该改班表。"
	var ok := true
	## 线程里先睡一会儿：好让"等待点会变"这一段真的能被看到
	var delay_ms := 800

	func status() -> String:
		return "local-chat"

	func generate_params(_sys: String, _user: String, _params: Dictionary = {}) -> Dictionary:
		if delay_ms > 0:
			OS.delay_msec(delay_ms)
		if not ok:
			return {"ok": false, "reason": "stub 失败", "text": ""}
		return {"ok": true, "text": text, "ms": 0}

	func generate(_s: String, _u: String, _n: int = 64, _t: float = 0.8) -> Dictionary:
		return generate_params(_s, _u, {})

	func request(_p: String, _v: String = "") -> Dictionary:
		return {"ok": false, "reason": "stub 无模板"}

	func score_candidates(_c: Array, _p: String, _c2: Dictionary, _q: int = 0) -> Dictionary:
		return {"ok": false, "reason": "stub 无打分"}


var passes := 0
var failures: Array = []


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("TR PASS | ", label)
	else:
		failures.append(label)
		printerr("TR FAIL | ", label)


func _actor() -> Dictionary:
	return {"id": "r1", "name": "李长治", "goal": "把班表换掉",
		"tension": "被点名时说不出话", "diagnosis": "回避型人格", "severity": 0.62,
		"defenses": {"denial": 0.72}}


## 等线程交回结果（entries 从 1 变 2）。返回推了多少帧
func _pump_to_reply(w) -> int:
	var n := 0
	while w._entries.size() < 2 and n < 600:
		w._process(0.05)
		OS.delay_msec(2)
		n += 1
	return n


## 把逐字推完
func _pump_reveal(w) -> int:
	var n := 0
	while not w._reveals.is_empty() and n < 400:
		w._process(0.05)
		n += 1
	return n


func _initialize() -> void:
	# ① 等待点先出现，对方那行还不能有"回话"
	var c := Stub.new()
	var w = TW.new()
	w.setup(_actor(), {"fatigue": 62, "anger": 55}, 0.2, ["上一段被要求重做班表"], c)
	get_root().add_child(w)
	await process_frame
	w.set_animate(true)
	w._apply("defense", "戳穿")
	check(w._entries.size() == 1, "player_line_only_before_reply:%d" % w._entries.size())
	check(not w._wait.is_empty(), "wait_state_started")
	var wait_lab = w._wait.get("label", null)
	var first_txt := ""
	if wait_lab is RichTextLabel:
		first_txt = (wait_lab as RichTextLabel).text
	check(first_txt.find("…") >= 0, "waiting_has_dots:%s" % first_txt)

	# ② 等待点会变
	w._process(0.4)
	var second_txt := ""
	if wait_lab is RichTextLabel:
		second_txt = (wait_lab as RichTextLabel).text
	check(second_txt != first_txt, "waiting_dots_animate")

	# ③ 逐字：先拿到中间态，再验每一帧都是前缀
	var full := str(c.text)
	var n1 := _pump_to_reply(w)
	check(n1 < 600, "reply_arrives:%d" % n1)
	check(w._entries.size() == 2, "entry_written_when_thread_returns:%d" % w._entries.size())
	check(not w._reveals.is_empty(), "reveal_started")
	var lab = null
	if not w._reveals.is_empty():
		lab = (w._reveals[0] as Dictionary).get("label", null)
	var t0 := ""
	if lab is RichTextLabel:
		t0 = (lab as RichTextLabel).text
	check(full.begins_with(t0), "reveal_first_frame_is_prefix:%s" % t0)
	check(t0.length() < full.length(), "reveal_shows_partial_text:%d/%d" % [t0.length(), full.length()])
	var prefix_ok := true
	for i in 40:
		if w._reveals.is_empty():
			break
		w._process(0.05)
		if w._reveals.is_empty():
			break
		var l2 = (w._reveals[0] as Dictionary).get("label", null)
		if l2 is RichTextLabel:
			if not full.begins_with((l2 as RichTextLabel).text):
				prefix_ok = false
	check(prefix_ok, "reveal_is_always_prefix")

	# ④ 收尾
	var n2 := _pump_reveal(w)
	check(n2 < 400, "reveal_pumps_bounded:%d" % n2)
	check(w._reveals.is_empty(), "reveal_queue_cleared")
	check(w._wait.is_empty(), "no_thread_left")
	var last_row = w._transcript.get_child(w._transcript.get_child_count() - 1)
	var lab2 = last_row.get_child(1)
	var final_txt := ""
	if lab2 is RichTextLabel:
		final_txt = (lab2 as RichTextLabel).text
	check(final_txt == full, "final_text_exact:%s" % final_txt)
	check(str(w.last_turn().get("source", "")).find("本地对话模型") >= 0,
		"source_is_model:%s" % str(w.last_turn().get("source", "")))

	# ⑤ 失败路径：兜底句照样走完等待 → 逐字
	var c2 := Stub.new()
	c2.ok = false
	var w2 = TW.new()
	w2.setup(_actor(), {"fatigue": 62, "anger": 55}, 0.2, [], c2)
	get_root().add_child(w2)
	await process_frame
	w2.set_animate(true)
	w2._apply("forceful", "施压")
	check(not w2._wait.is_empty(), "fail_path_starts_waiting")
	_pump_to_reply(w2)
	_pump_reveal(w2)
	check(w2._entries.size() == 2, "fail_path_has_reply:%d" % w2._entries.size())
	check(str(w2.last_turn().get("reply", "")) != "", "fail_path_reply_not_empty")
	check(str(w2.last_turn().get("source", "")).find("兜底") >= 0,
		"fail_path_source_says_fallback:%s" % str(w2.last_turn().get("source", "")))
	check(w2._wait.is_empty() and w2._reveals.is_empty(), "fail_path_clean")

	print("TR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("TR FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
