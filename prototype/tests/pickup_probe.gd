extends SceneTree
## pickup_probe — 异常收集品确认卡
##   ① 调用顺序：game_shell 是「先 setup 再 add_child」，卡片必须能撑住这个顺序
##   ② 四块内容齐全：本体 / 来源与时机 / 异常理由 / 代价
##   ③ 收下与留在原地分别发 decided(id, true|false)
##   ④ 多件时逐件推进，最后一件处理完自行关闭
##   ⑤ 空列表进来直接关闭，不显示空卡

const CARD = preload("res://pickup_card.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PU PASS | ", label)
	else:
		failures.append(label)
		printerr("PU FAIL | ", label)


func _rows() -> Array:
	return [
		{"id": "key_ring", "name": "钥匙串", "room": "门厅", "turn": 2,
			"rarity": "anomaly", "stack_used": 0, "stack_cap": 1},
		{"id": "radio_bits", "name": "电台残件", "room": "档案室", "turn": 2,
			"rarity": "anomaly", "stack_used": 0, "stack_cap": 1},
	]


func _initialize() -> void:
	# ① 复现 game_shell 的真实顺序：setup 在 add_child 之前
	var got: Array = []
	var c = CARD.new()
	c.setup(_rows())
	c.decided.connect(func(id: String, accept: bool):
		got.append({"id": id, "accept": accept}))
	get_root().add_child(c)
	await process_frame
	await process_frame

	check(is_instance_valid(c), "card_alive")
	check(c._name.text == "钥匙串", "name_after_ready:%s" % str(c._name.text))
	# ② 四块
	check(str(c._meta.text).find("门厅") >= 0, "meta_has_room")
	check(str(c._meta.text).find("2") >= 0, "meta_has_turn")
	check(str(c._counter.text).find("1 / 2") >= 0, "counter_first:%s" % str(c._counter.text))
	check(str(c._reason.text) != "", "reason_not_empty")
	check(str(c._cost.text).find("堆叠") >= 0, "cost_mentions_stack")
	check(c._icon.texture != null, "icon_decoded")

	# ③ 收下
	c._decide(true)
	await process_frame
	check(got.size() == 1, "decided_once:%d" % got.size())
	if got.size() == 1:
		check(str(got[0]["id"]) == "key_ring", "decided_id")
		check(bool(got[0]["accept"]), "decided_accept_true")

	# ④ 第二件：留在原地，然后卡应自行关闭
	check(c._name.text == "电台残件", "advanced_to_second:%s" % str(c._name.text))
	c._decide(false)
	await process_frame
	check(got.size() == 2, "decided_twice:%d" % got.size())
	if got.size() == 2:
		check(not bool(got[1]["accept"]), "decided_accept_false")
	await process_frame
	check(not is_instance_valid(c), "card_closes_after_last")

	# ⑤ 空列表
	var e = CARD.new()
	e.setup([])
	get_root().add_child(e)
	await process_frame
	await process_frame
	check(not is_instance_valid(e), "empty_closes_itself")

	print("PU SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("PU FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
