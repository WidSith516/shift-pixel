from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\title_screen.gd")
s = p.read_text(encoding="utf-8")
if "func _bar(" not in s:
    s = s.rstrip() + '''


func _bar(v: float) -> String:
	var filled := int(round(clampf(v, 0.0, 1.0) * 10.0))
	return "[" + "#".repeat(filled) + "-".repeat(10 - filled) + "]"
'''
    p.write_text(s, encoding="utf-8")
    print("_bar appended")
else:
    print("exists")
