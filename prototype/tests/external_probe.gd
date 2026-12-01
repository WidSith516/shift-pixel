extends SceneTree
## 外部区域探针：生成、地图、采集、遭遇、往返。
const ZONE = preload("res://external_zone.gd")
const PANEL = preload("res://external_panel.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("EXT PASS | ", label)
	else:
		failures.append(label)
		printerr("EXT FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	# 1. 生成三个区域
	var zones: Array = ZONE.generate_set(20261108, 3)
	check(zones.size() == 3, "three_zones:%d" % zones.size())

	# 2. 每个区域都有完整结构
	for z in zones:
		var zid := str(z.id)
		check(z.has("grid_w") and z.has("grid_h"), "zone_has_grid:%s" % zid)
		check((z.get("cells", []) as Array).size() == int(z.grid_h), "zone_cells_rows:%s" % zid)
		check(int(z.grid_w) > 10 and int(z.grid_h) > 8, "zone_size_reasonable:%s %dx%d" % [zid, int(z.grid_w), int(z.grid_h)])
		check(float(z.risk) > 0.0 and float(z.risk) < 1.0, "zone_risk:%s %.2f" % [zid, float(z.risk)])
		check(float(z.hours) > 1.0, "zone_hours:%s %.1f" % [zid, float(z.hours)])

	# 3. 至少有一个区域有资源点
	var total_nodes := 0
	for z in zones:
		total_nodes += (z.get("nodes", []) as Array).size()
	check(total_nodes > 0, "zones_have_nodes:%d" % total_nodes)

	# 4. 确定性：同 seed 同结果
	var zones2: Array = ZONE.generate_set(20261108, 3)
	var same := true
	for i in range(3):
		if str(zones[i].id) != str(zones2[i].id) or int(zones[i].grid_w) != int(zones2[i].grid_w):
			same = false
	check(same, "zone_deterministic")

	# 5. 不同 seed 不同结果
	var zones3: Array = ZONE.generate_set(99999, 3)
	var differs := false
	for i in range(3):
		if int(zones[i].grid_w) != int(zones3[i].grid_w):
			differs = true
	check(differs, "zone_varies_by_seed")

	# 6. 外出采集
	var target: Dictionary = {}
	for z in zones:
		if not (z.get("nodes", []) as Array).is_empty():
			target = z
			break
	check(not target.is_empty(), "found_zone_with_nodes")
	if not target.is_empty():
		var r: Dictionary = ZONE.expedition(target, 8.0, 0.0)
		check(bool(r.get("ok", false)), "expedition_ok")
		check(not (r.get("picked", []) as Array).is_empty(), "expedition_picked:%d" % (r.get("picked", []) as Array).size())
		check(float(r.carried_kg) <= 8.05, "carry_limit_respected:%.2f" % float(r.carried_kg))
		check(float(r.hours) > 1.0, "expedition_hours:%.1f" % float(r.hours))
		# 遭遇标签
		var enc := str(r.get("encounter", ""))
		if enc != "":
			check(ZONE.encounter_label(enc) != "", "encounter_has_label:%s" % enc)

	# 7. 面板实例化
	var panel = PANEL.new()
	panel.setup(20261108)
	root.add_child(panel)
	await process_frame
	check(panel.get_child_count() > 0, "panel_builds")
	check(panel.zones.size() == 3, "panel_has_zones:%d" % panel.zones.size())
	check(panel._zone_btns.size() == 3, "panel_buttons:%d" % panel._zone_btns.size())
	check(panel._info.text.length() > 20, "panel_info:%d" % panel._info.text.length())

	# 8. 切换区域
	panel._select(1)
	await process_frame
	check(panel.selected == 1, "panel_switch")

	# 9. 出发
	panel._go()
	await process_frame
	check(panel._result.text.length() > 10, "panel_result:%d" % panel._result.text.length())

	print("EXT_SUMMARY_JSON ", JSON.stringify({
		"zones": zones.size(),
		"total_nodes": total_nodes,
		"types": zones.map(func(z): return str(z.type)),
	}))
	print("EXT SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)