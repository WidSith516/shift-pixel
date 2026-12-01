extends SceneTree
## 验证：角色名来自 name_pack（四套文化包），不是硬编码名单。

const SIM = preload("res://sim.gd")

func _initialize() -> void:
	call_deferred("run")

func run() -> void:
	print("=== seed=24680 生成的名单 ===")
	var sim = SIM.new()
	sim.new_game(24680)
	for p in sim.state.residents:
		var nd: Dictionary = p.get("name_data", {})
		print("  id=%-12s 姓名=%-6s 文化=%-12s 呼号=%-8s 条件=%-22s 防御=%s" % [
			str(p.id), str(p.name), str(nd.get("culture", "?")),
			str(nd.get("call_sign", "")),
			str((p.get("psyche", {}) as Dictionary).get("condition_id", "")),
			str((p.get("psyche", {}) as Dictionary).get("defense_id", ""))])
	print("  past 条数:", sim.state.residents.map(func(p): return (p.get("past", []) as Array).size()))

	print("=== seed=999 生成的名单（应完全不同）===")
	var sim2 = SIM.new()
	sim2.new_game(999)
	for p in sim2.state.residents:
		var nd: Dictionary = p.get("name_data", {})
		print("  id=%-12s 姓名=%-6s 文化=%-12s" % [str(p.id), str(p.name), str(nd.get("culture", "?"))])

	# 检查是否还残留硬编码 id
	var hard := ["lin", "qiao", "cen", "wen", "ji", "xu"]
	var leaked := 0
	for p in sim.state.residents:
		if str(p.id) in hard:
			leaked += 1
	print("=== 硬编码 id 残留: %d/6 ===" % leaked)
	print("=== 不同文化数: %d ===" % _distinct_cultures(sim.state.residents))
	quit(0)

func _distinct_cultures(rs: Array) -> int:
	var s := {}
	for p in rs:
		s[str((p.get("name_data", {}) as Dictionary).get("culture", "?"))] = true
	return s.size()
