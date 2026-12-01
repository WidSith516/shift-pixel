from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")
fn = '''

func _coping_line(condition: Dictionary) -> String:
	var defenses: Array = condition.get("defenses", [])
	if defenses.is_empty():
		return "说不清，先看着。"
	var d := str(defenses[0])
	var lines := {
		"intellectualizing": "把事说成道理",
		"projection": "觉得别人在针对自己",
		"reaction_formation": "对最在意的人格外客气",
		"humor": "越难越讲冷笑话",
		"sublimation": "把手上的活做到极细",
		"denial": "说自己没事",
		"splitting": "把人分成可靠的与没救的",
		"numbing": "讲惨事时语气很平",
		"avoidance": "绕着走",
		"distancing": "用第三人称说自己",
		"checking": "反复确认",
		"somatizing": "身上先难受",
		"scanning": "进门先看出口",
	}
	return str(lines.get(d, "自己扛着"))
'''
src = src.rstrip() + fn + "\n"
p.write_text(src, encoding="utf-8")
print("appended")
