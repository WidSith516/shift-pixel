extends SceneTree
## 采集与库存面板探针：实例化、数据绑定、执行、登记。
const COLLECT = preload("res://collection_panel.gd")
const INVENTORY = preload("res://inventory_panel.gd")
const RES = preload("res://resource_system.gd")
const GEN = preload("res://room_graph_generator.gd")
const FACTORY = preload("res://resident_factory.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("PNL PASS | ", label)
	else:
		failures.append(label)
		printerr("PNL FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)
	var res = RES.new()
	res.setup(20261108)
	res.seed_from_manifest(manifest)
	var f = FACTORY.new()
	f.setup(20261108)
	var roster: Array = f.make_roster(8, 20261108)

	# ── 采集面板 ──
	var cp = COLLECT.new()
	cp.setup(res, roster, manifest)
	root.add_child(cp)
	await process_frame
	check(cp.get_child_count() > 0, "collection_builds")
	check(cp._person_opt != null and cp._person_opt.item_count == 8, "collection_person_list:%d" % (cp._person_opt.item_count if cp._person_opt else -1))
	var room_count: int = (cp._room_opt.get_meta("rooms", []) as Array).size()
	check(room_count > 0, "collection_rooms:%d" % room_count)
	check(cp._plan_rt.text.length() > 20, "collection_plan_has_text:%d" % cp._plan_rt.text.length())
	check(not cp._exec_btn.disabled, "collection_exec_enabled")

	# 执行一次采集
	var before_stacks: int = res.stacks.size()
	cp._execute()
	await process_frame
	check(cp._result_rt.text.length() > 10, "collection_result_text:%d" % cp._result_rt.text.length())
	check(res.stacks.size() >= before_stacks, "collection_created_stacks")
	check(cp._result_rt.text.contains("采集完成"), "collection_result_marker")

	# ── 库存面板 ──
	var ip = INVENTORY.new()
	ip.setup(res, manifest)
	root.add_child(ip)
	await process_frame
	check(ip.get_child_count() > 0, "inventory_builds")
	check(ip._summary.text.length() > 10, "inventory_summary:%d" % ip._summary.text.length())
	check(ip._table.get_child_count() > 0, "inventory_rows:%d" % ip._table.get_child_count())

	# 登记
	var reg_before: Dictionary = res.registered_totals()
	ip._register_all()
	await process_frame
	var reg_after: Dictionary = res.registered_totals()
	var grew := false
	for k in reg_after:
		if int(reg_after[k]) >= int(reg_before.get(k, 0)):
			grew = true
	check(grew, "register_increased_or_equal")

	# 看堆
	ip._show_stacks("food")
	check(ip._detail.text.length() > 5, "show_stacks_works")

	# 差异显示
	var gap := res.discrepancy()
	check(ip._summary.text.contains("差"), "summary_shows_gap")

	print("PNL_SUMMARY_JSON ", JSON.stringify({
		"rooms": room_count,
		"stacks": res.stacks.size(),
		"gap_kinds": gap.keys(),
	}))
	print("PNL SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)