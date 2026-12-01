extends SceneTree
## 渲染分层图谱：不同居民 × 不同状态 × 生长 × 视角 × 点击。
## 输出 PAYLOAD base64 PNG，由 tools/capture_strata.py 解码成评审页。

const LAYOUT = preload("res://psyche_strata_layout.gd")
const VIEW = preload("res://psyche_strata_view.gd")

const W := 900
const H := 660

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	if DisplayServer.get_name() == "headless":
		print("STRATA_RENDER skipped: headless")
		quit(0)
		return
	root.size = Vector2i(W, H)

	var layout = LAYOUT.new()
	layout.setup()

	var scenarios := [
		{"id": "r_hypervigilance", "name": "过度警觉 · 选择休息", "live": _lv(
			"hypervigilance", "scanning",
			{"scanning": 0.72, "checking": 0.5}, "rest", 0.66, "warning", 54,
			"p_jia", 30, 55, _cbt([["mind_reading", 0.6, "他不说就是在怪我"],
				["catastrophizing", 0.42, "下次一定更糟"]]))},
		{"id": "r_social_withdrawal", "name": "社交回避 · 照常上岗", "live": _lv(
			"social_withdrawal", "avoidance",
			{"avoidance": 0.6, "humor": 0.35}, "assigned", 0.74, "stable", 71,
			"p_yi", 15, 40, _cbt([["personalization", 0.45, "出事总是我的锅"]]))},
		{"id": "r_collapsed", "name": "解离 · 防御失效", "live": _lv(
			"dissociation", "numbing",
			{"numbing": 0.85, "distancing": 0.7, "somatizing": 0.55}, "refuse", 0.41, "collapsed", 12,
			"p_bing", 70, 85, _cbt([["catastrophizing", 0.75, "再撑下去会出大事"],
				["emotional_reasoning", 0.5, "难受说明真的撑不住了"]]))},
		{"id": "r_helplessness", "name": "习得性无助 · 不再提问", "live": _lv(
			"learned_helplessness", "passive_aggression",
			{"numbing": 0.5, "passive_aggression": 0.66}, "rest", 0.58, "critical", 33,
			"p_ding", 55, 75, _cbt([["labeling", 0.55, "我就是个废物"],
				["discounting_positive", 0.3, ""]]))},
	]
	for sc in scenarios:
		var img: Image = await _shot(layout, sc["live"], 1.0, 0.0, "")
		if img != null:
			_emit(str(sc["id"]), img)

	# 生长阶梯：情绪场 → 防御 → 因素/行动 → 模式
	for i in range(5):
		var img2: Image = await _shot(layout, scenarios[0]["live"], 0.18 + 0.205 * float(i), 0.0, "")
		if img2 != null:
			_emit("growth_%d" % i, img2)

	# 视角（固定基准 ±偏航）
	for ang in [0.0, 0.35, -0.35]:
		var img3: Image = await _shot(layout, scenarios[1]["live"], 1.0, ang, "")
		if img3 != null:
			_emit("yaw_%d" % int(round(ang * 100.0)), img3)

	# 点击高亮：scanning
	var img4: Image = await _shot(layout, scenarios[0]["live"], 1.0, 0.0, "scanning")
	if img4 != null:
		_emit("picked_scanning", img4)

	print("STRATA_RENDER done")
	quit(0)


func _shot(layout, live: Dictionary, growth: float, yaw: float, pick_id: String) -> Image:
	var vp := SubViewport.new()
	vp.size = Vector2i(W, H)
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var view = VIEW.new()
	vp.add_child(view)
	await process_frame
	var spec: Dictionary = layout.build(live)
	view.apply_layout(spec)
	view.set_growth(growth)
	if yaw != 0.0:
		view.user_yaw = yaw
		view._refresh_camera()
	for i in range(45):
		await process_frame
	if pick_id != "":
		for n in spec.get("nodes", []):
			var nd: Dictionary = n
			if str(nd.get("id", "")) == pick_id:
				view._try_pick(view.camera.unproject_position(nd.get("pos", Vector3.ZERO)))
				break
		for i in range(6):
			await process_frame
	# 统计行
	var st: Dictionary = view.geometry_stats()
	print("STRATA_STATS %s growth=%.2f nodes=%d links=%d cubes=%d" % [
		str(live.get("condition_id", "")), growth, int(st.get("nodes", 0)),
		int(st.get("links", 0)), int(st.get("cubes", 0))])
	var img: Image = vp.get_texture().get_image()
	root.remove_child(vp)
	vp.queue_free()
	await process_frame
	return img


func _lv(cond: String, own: String, act: Dictionary, chosen: String,
		conf: float, collapse: String, wellness: float,
		pid: String, anger: float, fatigue: float,
		cbt: Dictionary = {}) -> Dictionary:
	var active := {}
	for k in act:
		active[k] = {"intensity": float(act[k])}
	# parts：让 chosen 在各因素上的取值有差异（模拟 decision_layer.score 输出）
	var parts := {
		"defence": {"assigned": 0.62, "rest": 0.44, "aid": 0.5, "claim": 0.4, "refuse": 0.58},
		"condition": {"assigned": 0.5, "rest": 0.66, "aid": 0.42, "claim": 0.4, "refuse": 0.55},
		"need": {"assigned": 0.35, "rest": 0.82, "aid": 0.5, "claim": 0.6, "refuse": 0.45},
		"boundary": {"assigned": 0.5, "rest": 0.5, "aid": 0.5, "claim": 0.4, "refuse": 0.7},
		"relation": {"assigned": 0.5, "rest": 0.5, "aid": 0.78, "claim": 0.3, "refuse": 0.5},
		"institution": {"assigned": 0.88, "rest": 0.4, "aid": 0.5, "claim": 0.3, "refuse": 0.2},
	}
	return {
		"condition_id": cond, "defense_id": own, "active": active,
		"parts": parts, "chosen": chosen, "confidence": conf,
		"collapse_state": collapse, "wellness": wellness,
		"cbt": cbt,
		"person": {"id": pid, "anger": anger, "fatigue": fatigue,
			"wellness": wellness, "history": int(anger / 20.0)},
	}


## 认知歪曲快照：[[id, strength, 自动思维文本(可空)], ...]
func _cbt(pairs: Array) -> Dictionary:
	var distortions := {}
	var thoughts: Array = []
	var idx := 0
	for pr in pairs:
		var p: Array = pr
		distortions[str(p[0])] = {"strength": float(p[1]), "confirm": 2, "rebut": 0}
		if p.size() > 2 and str(p[2]) != "":
			idx += 1
			thoughts.append({"id": "t%d" % idx, "distortion": str(p[0]),
				"text": str(p[2]), "strength": float(p[1]), "last_turn": 3})
	return {"distortions": distortions, "thoughts": thoughts}


func _emit(key: String, img: Image) -> void:
	if img == null:
		return
	var png := img.save_png_to_buffer()
	print("STRATAPNG %s %d" % [key, png.size()])
	print("PAYLOAD " + key + " " + Marshalls.raw_to_base64(png))
