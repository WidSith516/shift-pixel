extends SceneTree

const SIM = preload("res://sim.gd")
var failures: Array = []
var passes := 0

func _initialize() -> void:
	call_deferred("run_tests")

func check(condition: bool, message: String) -> void:
	if condition:
		passes += 1
		print("PASS | "+message)
	else:
		failures.append(message)
		push_error("FAIL | "+message)

func run_tests() -> void:
	var a = SIM.new()
	a.new_game(24680)
	# 人数由配置/剧本决定（默认 8，与 PCG 契约 resident_count 对齐），不再写死 6。
	var expect_n: int = int(a.config.get("resident_count", 8))
	check(a.state.residents.size()==expect_n,"开局按配置生成居民：%d 人" % expect_n)
	check(a.state.phase=="planning","新流程以规划段开始")
	var board = a.default_board()
	check(a.validate_board(board).is_empty(),"默认排班符合权限和数据结构")
	var report = a.execute(board)
	check(report.ok and a.state.turn==1,"一段规划—执行后推进一次，未展示执行过程")
	check(a.state.phase=="review" and report.reports.size()>=expect_n,"执行产出有限的多来源报告")
	check(a.state.relationships.size()==expect_n,"关系状态跨段保留")
	check(a.state.stock.food>=0 and a.state.stock.water>=0,"配给库存不出现负数")
	check(not a.state.finished,"中途评审失败不提前Game Over")
	a.acknowledge_review()
	var second = a.default_board()
	second.route="standard"
	second.allocation="equal"
	second.records="publish"
	for p in a.state.residents:
		second.assignments[p.id]={"task":"archive","approach":"offer"}
	# No prior archive evidence: publishing cannot invent an original.
	var second_result = a.execute(second)
	check(second_result.ok,"第二段档案指令可完成")
	check(a.state.residents.size()==expect_n,"居民安排的岗位并未创建第二套工作人员人口")
	# A deliberately strained ecology must expose self-interest or refusal rather than always completing work.
	var pressure = SIM.new()
	pressure.new_game(777)
	for p in pressure.state.residents:
		p.fatigue = 92
		p.unmet = 3
		p.trust = 18
		p.anger = 64
	var pressure_board = pressure.default_board()
	pressure_board.records = "publish"
	pressure_board.route = "standard"
	for p in pressure.state.residents:
		pressure_board.assignments[p.id] = {"task":"archive","approach":"order"}
	var pressure_result = pressure.execute(pressure_board)
	check(pressure_result.ok and pressure.last_debug.any(func(e): return str(e.selected) in ["claim","refuse","rest"]),"压力条件能生成自利、拒绝或后撤，不总是服从")
	check(pressure.state.overreach>0 or pressure.state.privacy_breaches>0 or pressure.state.unserved>0,"压力行动改变资源、隐私或供给状态")
	# A fresh run with no archive evidence cannot invent original material.
	var clean = SIM.new()
	clean.new_game(124)
	var publish_board = clean.default_board()
	publish_board.records = "publish"
	for p in clean.state.residents:
		publish_board.assignments[p.id] = {"task":"rest","approach":"offer"}
	var before_privacy = int(clean.state.privacy_breaches)
	var publish_result = clean.execute(publish_board)
	check(publish_result.ok and int(clean.state.privacy_breaches)==before_privacy,"没有证据来源时公开不能凭空生成材料")
	check(clean.state.reports.any(func(r): return str(r.text).contains("无法凭空公开")),"缺乏来源时公开申请留下流程记录")
	# Force one override to demonstrate visible rights / privacy breach after known evidence.
	a.acknowledge_review()
	var third = a.default_board()
	third.records="audit"
	third.route="staggered"
	for p in a.state.residents:
		third.assignments[p.id]={"task":"archive","approach":"offer"}
	for p in a.state.residents:
		a.decision_overrides[p.id]="assigned"
	var third_result = a.execute(third)
	check(third_result.ok and int(a.state.evidence)>0,"档案核查产生来源明确的可见经历片段")
	check(a.state.residents.any(func(p): return int(p.history_level)>0),"经历逐步揭露而非开局全知")
	# Access routes materially alter basic-ration delivery; base survival remains protected on paper.
	var standard = SIM.new()
	standard.new_game(312)
	var standard_board = standard.default_board()
	standard_board.route="standard"
	for p in standard.state.residents:
		standard_board.assignments[p.id]={"task":"rest","approach":"offer"}
	standard.execute(standard_board)
	var staggered = SIM.new()
	staggered.new_game(312)
	var staggered_board = staggered.default_board()
	staggered_board.route="staggered"
	for p in staggered.state.residents:
		staggered_board.assignments[p.id]={"task":"rest","approach":"offer"}
	staggered.execute(staggered_board)
	check(staggered.state.unserved<standard.state.unserved,"错峰窗口改善安静空间居民的实际领取")
	check(staggered.state.reports.any(func(r): return str(r.text).contains("错峰后完成")),"错峰改善仍有本人可见的时间/疲劳代价")
	# Determinism: identical seed and orders produce identical opening and segment state.
	var deterministic_a = SIM.new()
	deterministic_a.new_game(24680)
	var deterministic_ra = deterministic_a.execute(deterministic_a.default_board())
	var b = SIM.new()
	b.new_game(24680)
	var rb = b.execute(b.default_board())
	check(deterministic_ra.ok and rb.ok and deterministic_a.state.seed==b.state.seed and int(deterministic_a.state.residents[0].fatigue)==int(b.state.residents[0].fatigue) and deterministic_a.state.stock==b.state.stock,"相同seed、相同安排产生可复现的开局与段末核心状态")
	check(a.state.turn==3,"多个班次只在同一流程内累计")
	# Finish through all nine segments.
	var finish_sim = SIM.new()
	finish_sim.new_game(999)
	for i in range(9):
		if finish_sim.state.phase=="review":
			finish_sim.acknowledge_review()
		var next_board = finish_sim.default_board()
		for p in finish_sim.state.residents:
			next_board.assignments[p.id]={"task":"rest" if i%4==3 else str(finish_sim.TASK_ORDER[(i+finish_sim.state.residents.find(p))%finish_sim.TASK_ORDER.size()]),"approach":"offer"}
		var r = finish_sim.execute(next_board)
		check(r.ok,"流程段 %d 执行成功" % (i+1))
	check(finish_sim.state.finished and finish_sim.state.phase=="ending","九段流程保证到达终局")
	# 死亡不再是"预设不会发生"：终局必须如实报告死亡人数与可追溯的归因。
	check(finish_sim.state.ending.has("survival") and finish_sim.state.ending.survival.has("any_death"),"终局报告生存结果")
	check(not str(finish_sim.state.ending.fixed).contains("不预设居民全灭"),"终局不再宣称居民必然全活")
	check(finish_sim.state.ending.axes.has("autonomy") and finish_sim.state.ending.axes.has("evidence"),"终局显示独立的多轴结算")
	print("TEST SUMMARY | passes=%d failures=%d" % [passes,failures.size()])
	quit(0 if failures.is_empty() else 1)
