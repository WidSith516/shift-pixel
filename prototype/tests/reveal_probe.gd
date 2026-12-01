extends SceneTree
## reveal_probe — 回话上屏的节奏（等待点 → 逐字 → 标点停顿）
##
## 固定用例验"节奏表本身"：逗号慢于普通字、句号慢于逗号、省略号更长、点数循环。
## 随机用例验"推进器不会坏"——随机文本 × 随机 dt × 随机速度，四条不变量：
##   ① 任何时刻可见内容都是原文的前缀（不乱序、不吞字、不插字）
##   ② 可见长度单调不减
##   ③ 有限步内一定结束（不会卡在半句）
##   ④ 结束时可见内容与原文逐字相同
## 随机种子会打印出来，失败可照着复现。

const RR = preload("res://reply_reveal.gd")

var passes := 0
var failures: Array = []


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("RV PASS | ", label)
	else:
		failures.append(label)
		printerr("RV FAIL | ", label)


func _rand_text(rng: RandomNumberGenerator, max_len: int) -> String:
	var pool := "都行我没事水班表记不清说不清你们定，。？！…—、；：ABC123 "
	var n := rng.randi_range(0, max_len)
	var s := ""
	for i in n:
		var at := rng.randi_range(0, pool.length() - 1)
		s += pool.substr(at, 1)
	return s


func _initialize() -> void:
	# ① 节奏表：标点比字慢，长标点更慢
	check(RR.char_delay("，") > RR.char_delay("字"), "comma_slower_than_char")
	check(RR.char_delay("。") > RR.char_delay("，"), "period_slower_than_comma")
	check(RR.char_delay("？") > RR.char_delay("。"), "question_slowest_of_sentence")
	check(absf(RR.char_delay("字") - RR.BASE) < 0.0001, "plain_char_is_base")

	# ② 等待点：1→2→3 个点循环，且不会为空
	check(RR.waiting(0.0) == "…", "wait_one_dot_at_zero")
	check(RR.waiting(0.40).length() == 2, "wait_two_dots_at_0_4")
	check(RR.waiting(0.80).length() == 3, "wait_three_dots_at_0_8")
	check(RR.waiting(1.20).length() == 1, "wait_cycle_back_to_one")
	check(RR.waiting(-5.0) == "…", "wait_negative_safe")
	check(RR.waiting_note(0.2).find("斟酌") >= 0, "note_starts_hesitating")
	check(RR.waiting_note(1.5).find("没开口") >= 0, "note_then_silent")
	check(RR.waiting_note(3.5).find("沉默") >= 0, "note_then_long_silence")

	# ③ 空串：立即完成，不显示任何字
	var empty = RR.new()
	empty.begin("")
	check(empty.is_done(), "empty_done_immediately")
	check(empty.shown() == "", "empty_shown_blank")

	# ④ 速度为 2 时总时长约减半
	var a = RR.new()
	a.begin("都行，你们定。")
	var b = RR.new()
	b.begin("都行，你们定。", 2.0)
	check(a.total_time() > b.total_time() * 1.8, "speed_2_roughly_halves")
	check(a.total_time() > 0.0, "total_time_positive")

	# ⑤ dt=0 不推进（避免 0 帧把整句一次跳过去）
	var z = RR.new()
	z.begin("水没了。")
	var moved: bool = z.step(0.0)
	check(not moved and z.shown() == "", "zero_dt_does_not_advance")

	# ⑥ 一次大步直接走完，且文字完整
	var big = RR.new()
	big.begin("记不清了。")
	big.step(99.0)
	check(big.is_done() and big.shown() == "记不清了。", "big_dt_finishes_exactly")

	# ⑦ 随机推进
	var rng := RandomNumberGenerator.new()
	var seed_v := int(Time.get_ticks_usec() % 1000000000)
	rng.seed = seed_v
	var bad_prefix := 0
	var bad_monotone := 0
	var not_done := 0
	var bad_final := 0
	var overlong := 0
	for i in 60:
		var t := _rand_text(rng, 22)
		var sp := rng.randf_range(0.5, 2.5)
		var rev = RR.new()
		rev.begin(t, sp)
		var prev_len := 0
		var steps := 0
		while not rev.is_done() and steps < 40000:
			var dt := rng.randf_range(0.0, 0.05)
			# 每隔几步插一帧 0 dt：真实里掉帧会给出 0 或极小的 delta
			if i % 11 == 0 and steps % 7 == 0:
				dt = 0.0
			rev.step(dt)
			var now := rev.shown()
			if now.length() < prev_len:
				bad_monotone += 1
			if t.substr(0, now.length()) != now:
				bad_prefix += 1
			prev_len = now.length()
			steps += 1
		if not rev.is_done():
			not_done += 1
		elif rev.shown() != t:
			bad_final += 1
		# 一个字的停顿不该超过整句上限太多：总时长必须有限且合理
		if rev.total_time() > 12.0:
			overlong += 1
	check(bad_prefix == 0, "random_prefix_always:%d" % bad_prefix)
	check(bad_monotone == 0, "random_monotone:%d" % bad_monotone)
	check(not_done == 0, "random_always_finishes:%d" % not_done)
	check(bad_final == 0, "random_final_text_exact:%d" % bad_final)
	check(overlong == 0, "random_total_time_bounded:%d" % overlong)

	print("RV seed=%d" % seed_v)
	print("RV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("RV FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
