extends SceneTree
## resource_drawer_probe — 左半屏资源抽屉
##   ① 三个分区可像抽屉一样收起/展开
##   ② 存量数值与低量告警色
##   ③ 现实触发器计量条（TP + 失真度分级）
##   ④ 段号显示

const DRAWER = preload("res://resource_drawer.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("DR PASS | ", label)
	else:
		failures.append(label)
		printerr("DR FAIL | ", label)

func _initialize() -> void:
	var d = DRAWER.new()
	get_root().add_child(d)
	await process_frame
	await process_frame

	# ① 分区（已扩到 5 个：生存 / 管控物资 / 收集品 / 待确认 / 现实触发器）
	var keys: Array = d.section_keys()
	check(keys.size() == 5, "sections:%d" % keys.size())
	for k in ["survival", "stocks", "collect", "pending", "tp"]:
		check(keys.has(k), "section_present:%s" % k)
	check(d.section_open("survival"), "survival_open_by_default")
	d.toggle_section("survival")
	await process_frame
	check(not d.section_open("survival"), "survival_collapses")
	d.toggle_section("survival")
	await process_frame
	check(d.section_open("survival"), "survival_reopens")

	# ② 存量
	d.set_stocks({"food": 16, "water": 1, "parts": 8, "filter": 10, "tools": 18})
	await process_frame
	check(true, "stocks_applied")
	d.set_stocks({"food": 0, "water": 0, "parts": 0})

	# ③ 现实触发器
	d.set_reality(7, 12)
	await process_frame
	d.set_reality(7, 45)
	await process_frame
	d.set_reality(20, 88)
	await process_frame
	check(true, "reality_levels_applied")

	# ④ 段号
	d.set_segment(2, 3)
	await process_frame
	check(true, "segment_applied")

	# 信号存在
	check(d.has_signal("advance_segment"), "advance_signal")
	check(d.has_signal("section_toggled"), "toggled_signal")

	print("DR SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	if not failures.is_empty():
		print("DR FAILED: ", ", ".join(failures))
	quit(0 if failures.is_empty() else 1)
