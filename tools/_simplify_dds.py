from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\disorder_social_probe.gd")
src = p.read_text(encoding="utf-8")
# 减少循环里的 check：改成聚合后一次 check
old = '''	# 2. 障碍对防御强度的加成（平行两层）
	for cid in DDS.DISORDER_PROFILES:
		var p: Dictionary = _make(str(cid), ["numbing"])
		var base: float = 0.5
		var eff: float = DDS.effective_defense_intensity(p, "numbing")
		check(eff > base, "boost_%s:%.2f>%.2f" % [str(cid), eff, base])'''
new = '''	# 2. 障碍对防御强度的加成（平行两层）：聚合检查
	var boost_ok := 0
	var boost_total := 0
	for cid in DDS.DISORDER_PROFILES:
		var p: Dictionary = _make(str(cid), ["numbing"])
		var eff: float = DDS.effective_defense_intensity(p, "numbing")
		boost_total += 1
		if eff > 0.5:
			boost_ok += 1
	check(boost_ok == boost_total, "all_boost:%d/%d" % [boost_ok, boost_total])'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("simplified")
else:
    print("NOT FOUND")
