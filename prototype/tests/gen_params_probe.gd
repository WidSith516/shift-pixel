extends SceneTree
## gen_params_probe — 采样参数合成（档案 ← 任务 ← 覆写）+ 随机化检验
##   ① 权重名决定档案：qwen / haku / 认不出的都落到各自那档
##   ② 任务预设压过档案，调用方覆写压过任务
##   ③ 不认识的键原样透传（换运行时后新参数不该被吃掉）
##   ④ 数值一律夹到合法区间（含字符串数字、负数、越界）
##   ⑤ 不带权重名时只有任务层：游戏侧不重复写一份权重档案，避免两边漂移
##   ⑥ 随机 150 组覆写：不崩、全部落在区间内、describe 恒可用
##
## 随机部分的种子会打印出来，失败可以照着复现（seed=...）。

const GP = preload("res://gen_params.gd")

var passes := 0
var failures: Array = []


func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("GP PASS | ", label)
	else:
		failures.append(label)
		printerr("GP FAIL | ", label)


func _limits(key: String) -> Array:
	var lim = GP.doc().get("limits", {}).get(key, null)
	if lim is Array and (lim as Array).size() >= 2:
		return [float(lim[0]), float(lim[1])]
	return []


func _initialize() -> void:
	var doc := GP.doc()
	check(doc.has("profiles") and doc.has("tasks"), "doc_loaded")

	# ① 档案按权重名走
	var q := GP.profile_of("qwen2.5-1.5b-instruct-q4_k_m.gguf")
	var h := GP.profile_of("HakuChat-0.5B-CoT-Q8_0.gguf")
	var g := GP.profile_of("totally-unknown.gguf")
	check(float(q["top_p"]) < float(h["top_p"]), "qwen_tighter_top_p_than_haku")
	check(absf(float(q["repeat_penalty"]) - 1.08) < 0.001, "qwen_repeat_1.08")
	check(absf(float(g["repeat_penalty"]) - 1.1) < 0.001, "unknown_uses_generic")
	check(GP.family_of("Qwen2.5-1.5B-Instruct") == "qwen2", "family_case_insensitive")
	check(GP.family_of("") == "generic", "family_empty_is_generic")

	# ② 三层优先级
	var t := GP.resolve("qwen2.5-1.5b-instruct-q4_k_m.gguf", "event", {})
	check(absf(float(t["temp"]) - 0.45) < 0.001, "task_overrides_profile_temp")
	check(int(t["max_tokens"]) == 40, "task_overrides_profile_len")
	check(absf(float(t["top_p"]) - float(q["top_p"])) < 0.001, "profile_survives_when_task_silent")
	var o := GP.resolve("qwen2.5-1.5b-instruct-q4_k_m.gguf", "event", {"temp": 1.2})
	check(absf(float(o["temp"]) - 1.2) < 0.001, "override_wins_over_task")

	# ③ 未知键透传
	var u := GP.resolve("", "talk", {"grammar": "x", "json_schema": "y", "stop": ["\n"]})
	check(str(u.get("grammar", "")) == "x", "unknown_key_passthrough")
	check(str(u.get("json_schema", "")) == "y", "unknown_key_passthrough_2")
	check((u.get("stop", []) as Array).size() == 1, "stop_list_passthrough")

	# ④ 夹取
	var c := GP.resolve("", "", {"temp": 9.0, "top_p": -1.0, "top_k": -9,
		"max_tokens": 1, "repeat_penalty": 5.0, "seed": -12})
	check(absf(float(c["temp"]) - 1.5) < 0.001, "clamp_temp_high")
	check(absf(float(c["top_p"])) < 0.001, "clamp_top_p_low")
	check(int(c["top_k"]) == -1, "clamp_top_k_floor")
	check(int(c["max_tokens"]) == 8, "clamp_max_tokens_floor")
	check(absf(float(c["repeat_penalty"]) - 2.0) < 0.001, "clamp_repeat_high")
	check(int(c["seed"]) == -1, "clamp_seed_floor")
	var s := GP.payload("talk", {"temp": "0.33", "top_k": "12"})
	check(absf(float(s["temp"]) - 0.33) < 0.001, "string_number_accepted")
	check(int(s["top_k"]) == 12, "string_int_accepted")

	# ⑤ 不带权重名 = 不夹带档案
	var p := GP.payload("talk")
	check(absf(float(p["temp"]) - 0.7) < 0.001, "payload_talk_temp")
	check(int(p["max_tokens"]) == 48, "payload_talk_len")
	check(not p.has("top_p") and not p.has("repeat_penalty"), "payload_has_no_profile_layer")
	check(GP.describe(p).find("temp 0.70") >= 0, "describe_has_temp")

	# ⑥ 随机覆写
	var rng := RandomNumberGenerator.new()
	var seed_v := int(Time.get_ticks_usec() % 1000000000)
	rng.seed = seed_v
	var keys := ["temp", "top_p", "top_k", "min_p", "repeat_penalty",
		"max_tokens", "seed", "n_samples"]
	var out_of_range := 0
	var empty_desc := 0
	var string_keys := 0
	for i in 150:
		var ov: Dictionary = {}
		for k in keys:
			match rng.randi_range(0, 2):
				0:
					pass
				1:
					ov[k] = rng.randf_range(-4.0, 4.0)
				2:
					ov[k] = rng.randi_range(-600, 600)
		if i % 7 == 0:
			ov["temp"] = "%.2f" % rng.randf_range(-1.0, 3.0)
			string_keys += 1
		var r := GP.resolve("qwen2.5-1.5b-instruct-q4_k_m.gguf", "talk", ov)
		for k in GP.NUM_KEYS:
			if not r.has(k):
				continue
			var lim := _limits(k)
			if lim.is_empty():
				continue
			var v := float(r[k])
			if v < float(lim[0]) - 0.0001 or v > float(lim[1]) + 0.0001:
				out_of_range += 1
		if GP.describe(r) == "":
			empty_desc += 1
	check(out_of_range == 0, "random_150_in_range:%d" % out_of_range)
	check(empty_desc == 0, "random_150_describe_nonempty:%d" % empty_desc)
	check(string_keys > 0, "random_included_string_numbers:%d" % string_keys)

	print("GP seed=%d" % seed_v)
	print("GP SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("GP FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
