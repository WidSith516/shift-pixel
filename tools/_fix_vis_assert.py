from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\tests\visibility_probe.gd")
src = p.read_text(encoding="utf-8")
old = '''	check(person_text.contains("距「") or person_text.contains("满级"), "person_panel_has_growth")'''
new = '''	# 成长路径：未满级显示「距…还差」，满级显示「满级」
	check(person_text.contains("距「") or person_text.contains("满级"), "person_panel_has_growth:%s" % ("距" if person_text.contains("距「") else "满级"))
	check(person_text.contains("熟") or person_text.contains("生手") or person_text.contains("上手") or person_text.contains("老手") or person_text.contains("行家"), "person_panel_has_level")'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("assert fixed")
else:
    print("ANCHOR NOT FOUND")
