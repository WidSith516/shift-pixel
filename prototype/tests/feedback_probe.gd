extends SceneTree
## 反馈播放器探针：事件链播放、提示条生成、脉冲、清理。
const FB = preload("res://feedback_player.gd")
const GF = preload("res://game_feel.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("FB PASS | ", label)
	else:
		failures.append(label)
		printerr("FB FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var player = FB.new()
	root.add_child(player)
	await process_frame

	check(player._toast_layer != null, "toast_layer_exists")
	check(player._pulse != null, "pulse_exists")
	check(player.mouse_filter == Control.MOUSE_FILTER_IGNORE, "does_not_block_input")

	# 1. 播一段任务反馈
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(4, 20261108)
	var p: Dictionary = roster[0]
	var script_events: Array = GF.task_script(p, "ration", Vector2(1, 2), 2.0, "completed")
	check(script_events.size() == 4, "script_has_4_events")
	player.play(script_events)
	check(player._playing, "playing_started")

	# 2. 推进时间：事件应按顺序触发
	var before: int = player._toast_layer.get_child_count()
	for i in range(140):
		player._process(0.05)
	await process_frame
	var after: int = player._toast_layer.get_child_count()
	check(after > before, "toasts_appeared:%d->%d" % [before, after])
	check(not player._playing, "playback_finished")

	# 3. 短缺脉冲
	player.play_shortage("food", 3)
	check(player._playing, "shortage_playing")
	player._process(0.01)
	check(player._pulse_alpha > 0.0, "pulse_raised:%.2f" % player._pulse_alpha)

	# 4. 拒绝脉冲
	player.play_refuse("老许", "我不干。")
	check(player._playing, "refuse_playing")
	player._process(0.01)

	# 5. 提示条不会无限增长
	for i in range(30):
		player._toast("测试 %d" % i, Color.WHITE, 0.1)
	await process_frame
	check(player._toast_layer.get_child_count() <= 6, "toast_capped:%d" % player._toast_layer.get_child_count())

	# 6. 空事件不崩
	player.play([])
	check(not player._playing, "empty_play_ok")

	# 7. play_task 快捷方式
	player.play_task(p, "archive", Vector2(3, 3), 2.0, "partial")
	check(player._playing, "play_task_works")

	print("FB_SUMMARY_JSON ", JSON.stringify({
		"toasts_after": after,
		"capped": player._toast_layer.get_child_count(),
	}))
	print("FB SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)