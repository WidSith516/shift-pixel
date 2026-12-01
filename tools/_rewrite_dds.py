from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\disorder_social_probe.gd")
src = p.read_text(encoding="utf-8")
# 把 check 的 printerr 改成 print（printerr 在 headless 下可能阻塞）
src = src.replace('		printerr("DDS FAIL | ", label)', '		print("DDS FAIL | ", label)')
# 减少 check 数量：把 8 个 accommodations 检查合并
src = src.replace('''	# 10. 障碍层应对：8 种都有环境/沟通/避免
	var with_acc := 0
	for cid in DDS.DISORDER_PROFILES:
		var acc: Dictionary = DDS.disorder_accommodations(str(cid))
		if not acc.is_empty() and not (acc.environment as Array).is_empty() \\
			and not (acc.communication as Array).is_empty() and not (acc.avoid as Array).is_empty():
			with_acc += 1
	check(with_acc == 8, "all_have_accommodations:%d" % with_acc)''', '''	# 10. 障碍层应对：8 种都有环境/沟通/避免
	var with_acc := 0
	for cid in DDS.DISORDER_PROFILES:
		var acc: Dictionary = DDS.disorder_accommodations(str(cid))
		if acc.is_empty():
			continue
		if (acc.environment as Array).is_empty() or (acc.communication as Array).is_empty() or (acc.avoid as Array).is_empty():
			continue
		with_acc += 1
	check(with_acc == 8, "all_have_accommodations:%d" % with_acc)''')
p.write_text(src, encoding="utf-8")
print("rewritten")
