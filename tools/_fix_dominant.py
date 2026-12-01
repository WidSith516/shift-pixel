from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\emergence_engine.gd")
src = p.read_text(encoding="utf-8")
old = '''	var dominant := "需求"
	if rel_factor > need_factor and rel_factor > prox:
		dominant = "关系"
	elif prox > need_factor and prox > rel_factor:
		dominant = "位置"'''
new = '''	# 位置只是门槛，不是主因：同房时 proxim>0 是必要条件，但不应成为 dominant。
	# dominant 只在需求与关系之间选：谁贡献的张力更大。
	var dominant := "需求"
	if rel_factor > need_factor:
		dominant = "关系"
	# 位置因子低（不同房/不同层）时，标记为空间阻隔
	if prox < 0.5:
		dominant = "空间"'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("dominant fixed")
else:
    print("NOT FOUND")
