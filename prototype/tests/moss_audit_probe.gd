extends SceneTree
## MOSS 审计层验收：结构化记录、符号检索、完整还原。

const SIM = preload("res://sim.gd")
const AUDIT = preload("res://moss_audit.gd")

var passes := 0
var failures: Array = []

func check(ok: bool, label: String) -> void:
	if ok:
		passes += 1
		print("MOSS PASS | ", label)
	else:
		failures.append(label)
		printerr("MOSS FAIL | ", label)

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	var sim = SIM.new()
	sim.new_game(24680)
	sim.audit.clear()

	var board = sim.default_board()
	var report = sim.execute(board)
	check(report.ok, "execute_ok")
	var n = sim.audit.records.size()
	# 人数由配置决定（默认 8），审计记录数应等于人数，而不是写死 6。
	var pop: int = sim.state.residents.size()
	check(n == pop, "records_per_segment:%d/%d" % [n, pop])

	var r0 = sim.audit.records[0]
	check(r0.has("schema"), "schema_present")
	check(str(r0.schema) == "SHIFT-audit-v1", "schema_version")
	check(r0.has("candidates") and r0.candidates.size() == 5, "candidates_in_record")
	check(r0.has("condition") and r0.has("defence_id"), "psyche_fields_present")

	# 符号检索：不经过任何模型
	var rid = str(r0.resident_id)
	var mine = sim.audit.by_resident(rid)
	check(mine.size() >= 1, "by_resident_query:%d" % mine.size())
	check(mine[0].resident_id == rid, "query_returns_correct_resident")

	var blocked = sim.audit.blocked_candidates()
	print("MOSS INFO | blocked candidate count = %d" % blocked.size())

	# 完整还原
	var rec = sim.audit.reconstruct(int(r0.turn), rid)
	check(not rec.is_empty(), "reconstruct_ok")
	check(rec.has("who") and rec.has("why") and rec.has("candidates"), "reconstruct_fields")
	check(str(rec.why.rule_pick) != "", "rule_pick_recorded:%s" % str(rec.why.rule_pick))

	# 摘要
	var s = sim.audit.summary()
	check(int(s.records) == pop, "summary_records:%d" % int(s.records))
	check(s.has("defence_active_rate"), "summary_defence_rate")

	# 多段累积
	sim.acknowledge_review()
	var b2 = sim.default_board()
	sim.execute(b2)
	check(sim.audit.records.size() == pop * 2, "records_accumulate:%d" % sim.audit.records.size())

	print("MOSS_SUMMARY_JSON ", JSON.stringify({"passes": passes, "failures": failures.size(),
		"blocked": blocked.size()}))
	print("MOSS SUMMARY | passes=%d failures=%d" % [passes, failures.size()])
	quit(0 if failures.is_empty() else 1)
