extends SceneTree
## 生存层探针：投放→采集→入库→登记→分配→消耗→短缺→患病→死亡→追因。
const GEN = preload("res://room_graph_generator.gd")
const SURV = preload("res://survival_layer.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("SURV PASS | ", label)
	else:
		failures.append(label)
		printerr("SURV FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var manifest: Dictionary = GEN.new().generate_versioned(20261108)
	check(bool(manifest.get("valid", false)), "manifest_valid")

	var surv = SURV.new()
	surv.setup(20261108, manifest)
	check(surv.resource.stacks.size() > 0, "resources_seeded:%d" % surv.resource.stacks.size())

	# 主流程看到的库存是登记量
	var visible: Dictionary = surv.stocks_visible()
	var actual: Dictionary = surv.stocks_actual()
	check(not visible.is_empty(), "visible_stock_present")
	check(visible.keys().size() >= 3, "multiple_kinds:%s" % str(visible.keys()))

	# 构造 8 名居民
	var residents: Array = []
	for i in range(8):
		residents.append({
			"id": "resident_%02d" % (i + 1),
			"name": "居民%02d" % (i + 1),
			"fatigue": 30,
			"unmet": 0,
		})
		surv.resident_survival_init(residents[i])

	# 1. 正常一段：无短缺
	var board_ok := {"allocation": "equal", "route": "standard"}
	var r1: Dictionary = surv.settle_segment(residents, 6.0, board_ok)
	check(r1.outcomes.size() == 8, "eight_residents_settled")
	var deaths1: int = r1.deaths.size()
	check(deaths1 == 0, "no_death_when_supplied")

	# 2. 人口渴了：耗尽滤材，制造水短缺
	var filters: int = int(surv.stocks_actual().get("filter", 0))
	surv.resource.consume("filter", filters + 5)
	var r2: Dictionary = surv.settle_segment(residents, 6.0, board_ok)
	var any_shortage := false
	for o in r2.outcomes:
		for c in o.chain:
			if str(c.get("stage", "")) in ["water", "shortage"] and not bool(c.get("ok", true)):
				any_shortage = true
	check(any_shortage, "water_shortage_detected")

	# 3. 持续短缺 → 健康下降（同时累计任何死亡）
	var w_before := int(residents[0].wellness)
	var death_records: Array = []
	for i in range(10):
		var wr: Dictionary = surv.settle_segment(residents, 6.0, board_ok)
		for d in wr.deaths:
			death_records.append(d)
	var w_after := int(residents[0].wellness)
	check(w_after < w_before, "wellness_declines_under_shortage:%d->%d" % [w_before, w_after])

	# 4. 继续短缺直到死亡
	for round_index in range(40):
		if not death_records.is_empty():
			break
		var rr: Dictionary = surv.settle_segment(residents, 6.0, board_ok)
		for d in rr.deaths:
			death_records.append(d)
	check(not death_records.is_empty(), "hard_death_occurs:%d" % death_records.size())

	# 5. 死亡可追溯
	if not death_records.is_empty():
		var rec: Dictionary = death_records[0]
		check(rec.has("cause_chain") and not (rec.cause_chain as Array).is_empty(), "death_has_cause_chain")
		check(str(rec.get("decisive_stage", "")) != "", "death_has_decisive_stage:%s" % str(rec.get("decisive_stage", "")))
		check(str(rec.get("who_decided", "")) != "", "death_has_accountable_party:%s" % str(rec.get("who_decided", "")))
		check(int(rec.get("wellness", 99)) <= 0, "death_wellness_at_or_below_zero:%d" % int(rec.get("wellness", 99)))
		var chain_stages: Array = []
		for c in rec.cause_chain:
			chain_stages.append(str(c.get("stage", "")))
		check(chain_stages.size() >= 2, "chain_has_multiple_stages:%s" % str(chain_stages))

	# 6. 死亡总结不再宣称「不预设全灭」
	var summary: Dictionary = surv.death_summary(death_records, 8)
	check(bool(summary.get("any_death", false)), "death_summary_reports_death")
	check(not str(summary.get("text", "")).contains("不预设"), "death_text_does_not_deny_deaths")

	var report := {
		"seeded_stacks": surv.resource.stacks.size(),
		"visible": surv.stocks_visible(),
		"actual": surv.stocks_actual(),
		"discrepancy": surv.disconnect_report(),
		"deaths": death_records.size(),
		"death_sample": death_records[0] if not death_records.is_empty() else {},
		"summary": summary,
	}
	print("SURV_SUMMARY_JSON ", JSON.stringify(report))
	print("SURV SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)