from pathlib import Path
p = Path(r"D:\shift-pixel\prototype\resident_factory.gd")
src = p.read_text(encoding="utf-8")
old = '''		"boundary": _boundary_line(condition),
		"fear": _fear_from(condition),'''
new = '''		"boundary": _boundary_line(condition),
		# 旧流程需要的字段：工厂生成的角色必须补齐，否则 visible_profile 会因缺键返回空
		"coping": _coping_line(condition),
		"institution_note": "档案里写着一段旧记录，来源与授权状态未核。",
		"fear": _fear_from(condition),'''
if old in src:
    src = src.replace(old, new, 1)
    p.write_text(src, encoding="utf-8")
    print("fields added")
else:
    print("ANCHOR NOT FOUND")

# 加 _coping_line
if "_coping_line" not in src:
    src = p.read_text(encoding="utf-8")
    anchor = "func _boundary_line(condition: Dictionary) -> String:"
    fn = '''func _coping_line(condition: Dictionary) -> String:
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

func _boundary_line(condition: Dictionary) -> String:'''
    src = src.replace(anchor, fn, 1)
    p.write_text(src, encoding="utf-8")
    print("coping helper added")
