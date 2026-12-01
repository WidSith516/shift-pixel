from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")
old = '''	var defenses: Array = condition.get("defenses", [])
	if defenses.is_empty():
		return "说不清，先看着。"
	var d := str(defenses[0])'''
new = '''	var defenses = condition.get("defenses", {})
	if defenses is Dictionary:
		if (defenses as Dictionary).is_empty():
			return "说不清，先看着。"
		var d := str((defenses as Dictionary).keys()[0])
		return _coping_label(d)
	if defenses is Array:
		if (defenses as Array).is_empty():
			return "说不清，先看着。"
		return _coping_label(str((defenses as Array)[0]))
	return "说不清，先看着。"

func _coping_label(d: String) -> String:'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("coping fixed")
else:
    print("NOT FOUND")
